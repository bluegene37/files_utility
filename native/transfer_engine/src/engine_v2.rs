// Gene - Dec, 28, 2026: Unified v2 native engine supporting Transfer, Copy, Delete, and Retry-Failed
// with dry-run simulation, conflict policies, SHA-256/FNV-1a verification, bandwidth throttling,
// size/glob/category filters, safe delete quarantine, structured failed-item ledger, and live byte telemetry.

use std::collections::{HashSet, VecDeque};
use std::ffi::{CString, OsString};
use std::fmt::Write as _;
use std::fs::{self, Metadata};
use std::os::raw::c_char;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicI32, AtomicU64, AtomicU8, Ordering};
use std::sync::{Arc, Condvar, Mutex};
use std::thread::{self, JoinHandle};
use std::time::{Instant, SystemTime};

use crate::common::{
    c_str_to_string, clear_readonly_if_needed, finish_handle_nonblocking, io_worker_count,
    lexical_equal_or_within, normalize_lexical, path_basename, push_json_escaped,
    resolve_canonical_within_root, system_time_to_epoch_ms, MoveOutcome, MAX_QUEUED_LOGS,
    MAX_QUEUE_CAPACITY,
};
use crate::copy::CopyConfigC;
use crate::delete::DeleteConfigC;
use crate::filter::{FileFilterSpec, CAT_ALL};
use crate::hash::VerifyMode;
use crate::quarantine::{move_file_to_quarantine, write_quarantine_manifest, QuarantineEntry};
use crate::throttle::{
    copy_to_part_and_swap_v2, move_file_v2, resolve_conflict, BandwidthLimiter, ConflictPolicy,
    ConflictResolution,
};
use crate::transfer::TransferConfigC;

const MAX_PREVIEW_ITEMS: usize = 500;
const MAX_FAILED_ITEMS: usize = 500;

const PHASE_SCANNING: u8 = 1;
const PHASE_WORKING: u8 = 2;
const PHASE_DONE: u8 = 4;

#[repr(C)]
pub struct EngineOptionsV2C {
    pub dry_run: u8,
    pub conflict_policy: u8,
    pub verify_mode: u8,
    pub max_bytes_per_sec: u64,
    pub min_size_bytes: u64,
    pub max_size_bytes: u64,
    pub include_patterns: *const c_char,
    pub exclude_patterns: *const c_char,
    pub category_mask: u32,
    pub worker_count: u32,
    pub quarantine_dir: *const c_char,
    pub run_id: *const c_char,
}

#[derive(Clone)]
struct EngineOptionsV2 {
    dry_run: bool,
    conflict_policy: ConflictPolicy,
    verify_mode: VerifyMode,
    max_bytes_per_sec: u64,
    filter: FileFilterSpec,
    worker_count: usize,
    quarantine_dir: Option<PathBuf>,
    run_id: String,
}

impl EngineOptionsV2 {
    unsafe fn from_c(ptr: *const EngineOptionsV2C) -> Self {
        if ptr.is_null() {
            return Self {
                dry_run: false,
                conflict_policy: ConflictPolicy::Skip,
                verify_mode: VerifyMode::None,
                max_bytes_per_sec: 0,
                filter: FileFilterSpec::default(),
                worker_count: io_worker_count(),
                quarantine_dir: None,
                run_id: String::new(),
            };
        }
        let raw = &*ptr;
        let inc = c_str_to_string(raw.include_patterns);
        let exc = c_str_to_string(raw.exclude_patterns);
        let mask = if raw.category_mask == 0 {
            CAT_ALL
        } else {
            raw.category_mask
        };
        let workers = if raw.worker_count == 0 {
            io_worker_count()
        } else {
            (raw.worker_count as usize).clamp(1, 32)
        };
        let quarantine_dir = c_str_to_string(raw.quarantine_dir)
            .filter(|s| !s.is_empty())
            .map(PathBuf::from);
        let run_id = c_str_to_string(raw.run_id).unwrap_or_default();

        Self {
            dry_run: raw.dry_run != 0,
            conflict_policy: ConflictPolicy::from_u8(raw.conflict_policy),
            verify_mode: VerifyMode::from_u8(raw.verify_mode),
            max_bytes_per_sec: raw.max_bytes_per_sec,
            filter: FileFilterSpec::from_raw(
                raw.min_size_bytes,
                raw.max_size_bytes,
                inc.as_deref(),
                exc.as_deref(),
                mask,
            ),
            worker_count: workers,
            quarantine_dir,
            run_id,
        }
    }
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum OpMode {
    Transfer,
    Copy,
    Delete,
}

#[derive(Clone)]
struct PreviewItem {
    src: String,
    dest: String,
    size_bytes: u64,
    action: &'static str,
}

#[derive(Clone)]
struct FailedItem {
    src: String,
    dest: String,
    reason: String,
}

struct V2UiState {
    current_dir_name: String,
    latest_file_name: String,
    critical_error: Option<String>,
    quarantine_manifest_path: Option<String>,
    logs: VecDeque<String>,
    error_logs: VecDeque<String>,
    preview_items: Vec<PreviewItem>,
    preview_sent: bool,
    failed_items: Vec<FailedItem>,
    failed_sent: bool,
}

struct V2SharedState {
    phase: AtomicU8,
    dry_run: bool,
    started_at: Instant,
    files_scanned: AtomicU64,
    dirs_scanned: AtomicU64,
    files_processed: AtomicU64,
    files_skipped: AtomicU64,
    files_already_exist: AtomicU64,
    skipped_by_filter: AtomicU64,
    conflict_count: AtomicU64,
    verified_files: AtomicU64,
    errors: AtomicU64,
    bytes_scanned: AtomicU64,
    bytes_processed: AtomicU64,
    stop_requested: AtomicBool,
    cancel_flag: AtomicI32,
    done: AtomicBool,
    pause_lock: Mutex<bool>,
    pause_cvar: Condvar,
    ui: Mutex<V2UiState>,
}

impl V2SharedState {
    fn new(dry_run: bool) -> Self {
        Self {
            phase: AtomicU8::new(PHASE_SCANNING),
            dry_run,
            started_at: Instant::now(),
            files_scanned: AtomicU64::new(0),
            dirs_scanned: AtomicU64::new(0),
            files_processed: AtomicU64::new(0),
            files_skipped: AtomicU64::new(0),
            files_already_exist: AtomicU64::new(0),
            skipped_by_filter: AtomicU64::new(0),
            conflict_count: AtomicU64::new(0),
            verified_files: AtomicU64::new(0),
            errors: AtomicU64::new(0),
            bytes_scanned: AtomicU64::new(0),
            bytes_processed: AtomicU64::new(0),
            stop_requested: AtomicBool::new(false),
            cancel_flag: AtomicI32::new(0),
            done: AtomicBool::new(false),
            pause_lock: Mutex::new(false),
            pause_cvar: Condvar::new(),
            ui: Mutex::new(V2UiState {
                current_dir_name: String::new(),
                latest_file_name: String::new(),
                critical_error: None,
                quarantine_manifest_path: None,
                logs: VecDeque::with_capacity(256),
                error_logs: VecDeque::with_capacity(64),
                preview_items: Vec::new(),
                preview_sent: false,
                failed_items: Vec::new(),
                failed_sent: false,
            }),
        }
    }

    fn is_stopped(&self) -> bool {
        self.stop_requested.load(Ordering::Acquire)
    }

    fn request_stop(&self) {
        self.stop_requested.store(true, Ordering::Release);
        self.cancel_flag.store(1, Ordering::Release);
        if let Ok(mut paused) = self.pause_lock.lock() {
            *paused = false;
            self.pause_cvar.notify_all();
        }
    }

    fn set_paused(&self, paused: bool) {
        if let Ok(mut g) = self.pause_lock.lock() {
            *g = paused;
            if !paused {
                self.pause_cvar.notify_all();
            }
        }
    }

    fn wait_if_paused(&self) -> bool {
        let mut g = match self.pause_lock.lock() {
            Ok(guard) => guard,
            Err(p) => p.into_inner(),
        };
        while *g && !self.is_stopped() {
            g = match self.pause_cvar.wait(g) {
                Ok(guard) => guard,
                Err(p) => p.into_inner(),
            };
        }
        !self.is_stopped()
    }

    fn push_log(&self, line: String) {
        if let Ok(mut ui) = self.ui.lock() {
            if ui.logs.len() >= MAX_QUEUED_LOGS {
                ui.logs.pop_front();
            }
            ui.logs.push_back(line);
        }
    }

    fn push_error(&self, src: &Path, dest: Option<&Path>, reason: String) {
        self.errors.fetch_add(1, Ordering::Relaxed);
        let name = path_basename(src);
        if let Ok(mut ui) = self.ui.lock() {
            if ui.error_logs.len() >= MAX_QUEUED_LOGS {
                ui.error_logs.pop_front();
            }
            ui.error_logs.push_back(format!("✗ {name}: {reason}"));
            if ui.failed_items.len() < MAX_FAILED_ITEMS {
                ui.failed_items.push(FailedItem {
                    src: src.to_string_lossy().into_owned(),
                    dest: dest
                        .map(|d| d.to_string_lossy().into_owned())
                        .unwrap_or_default(),
                    reason,
                });
            }
        }
    }

    fn push_preview(&self, src: &Path, dest: Option<&Path>, size_bytes: u64, action: &'static str) {
        if let Ok(mut ui) = self.ui.lock() {
            if ui.preview_items.len() < MAX_PREVIEW_ITEMS {
                ui.preview_items.push(PreviewItem {
                    src: src.to_string_lossy().into_owned(),
                    dest: dest
                        .map(|d| d.to_string_lossy().into_owned())
                        .unwrap_or_default(),
                    size_bytes,
                    action,
                });
            }
        }
    }

    fn set_dir(&self, dir_name: &str) {
        if let Ok(mut ui) = self.ui.try_lock() {
            ui.current_dir_name.clear();
            ui.current_dir_name.push_str(dir_name);
        }
    }

    fn set_latest_file(&self, file_name: &str) {
        if let Ok(mut ui) = self.ui.try_lock() {
            ui.latest_file_name.clear();
            ui.latest_file_name.push_str(file_name);
        }
    }

    fn set_critical_error(&self, err: String) {
        if let Ok(mut ui) = self.ui.lock() {
            ui.critical_error = Some(err);
        }
    }
}

struct WorkTask {
    src: PathBuf,
    dest: Option<PathBuf>,
    size_bytes: u64,
    modified: Option<SystemTime>,
    file_name: String,
}

struct WorkQueueInner {
    tasks: VecDeque<WorkTask>,
    closed: bool,
}

struct WorkQueue {
    inner: Mutex<WorkQueueInner>,
    not_empty: Condvar,
    not_full: Condvar,
}

impl WorkQueue {
    fn new() -> Self {
        Self {
            inner: Mutex::new(WorkQueueInner {
                tasks: VecDeque::with_capacity(MAX_QUEUE_CAPACITY),
                closed: false,
            }),
            not_empty: Condvar::new(),
            not_full: Condvar::new(),
        }
    }

    fn push(&self, task: WorkTask, state: &V2SharedState) -> bool {
        let mut g = match self.inner.lock() {
            Ok(guard) => guard,
            Err(p) => p.into_inner(),
        };
        while g.tasks.len() >= MAX_QUEUE_CAPACITY && !g.closed && !state.is_stopped() {
            g = match self.not_full.wait(g) {
                Ok(guard) => guard,
                Err(p) => p.into_inner(),
            };
        }
        if g.closed || state.is_stopped() {
            return false;
        }
        g.tasks.push_back(task);
        self.not_empty.notify_one();
        true
    }

    fn pop(&self, state: &V2SharedState) -> Option<WorkTask> {
        let mut g = match self.inner.lock() {
            Ok(guard) => guard,
            Err(p) => p.into_inner(),
        };
        while g.tasks.is_empty() && !g.closed && !state.is_stopped() {
            g = match self.not_empty.wait(g) {
                Ok(guard) => guard,
                Err(p) => p.into_inner(),
            };
        }
        if state.is_stopped() || (g.closed && g.tasks.is_empty()) {
            return None;
        }
        let task = g.tasks.pop_front();
        self.not_full.notify_one();
        task
    }

    fn close(&self, clear: bool) {
        let mut g = match self.inner.lock() {
            Ok(guard) => guard,
            Err(p) => p.into_inner(),
        };
        g.closed = true;
        if clear {
            g.tasks.clear();
        }
        self.not_empty.notify_all();
        self.not_full.notify_all();
    }
}

pub struct EngineV2Job {
    state: Arc<V2SharedState>,
    queue: Arc<WorkQueue>,
    handle: Option<JoinHandle<()>>,
}

struct RunPlan {
    mode: OpMode,
    source_root: PathBuf,
    dest_root: Option<PathBuf>,
    enable_age_filter: bool,
    age_threshold_epoch_ms: i64,
    enable_date_range: bool,
    from_inclusive_epoch_ms: i64,
    to_exclusive_epoch_ms: i64,
    exclude_subfolders: bool,
    delete_ranges: Vec<(i64, i64)>,
    log_interval: u64,
    explicit_pairs: Option<Vec<(PathBuf, Option<PathBuf>)>>,
    opts: EngineOptionsV2,
}

fn normalize_delete_ranges(mut ranges: Vec<(i64, i64)>) -> Vec<(i64, i64)> {
    ranges.retain(|&(start, end)| start < end);
    ranges.sort_unstable_by_key(|&(start, _)| start);
    let mut merged: Vec<(i64, i64)> = Vec::with_capacity(ranges.len());
    for (s, e) in ranges {
        if let Some(last) = merged.last_mut() {
            if s <= last.1 {
                if e > last.1 {
                    last.1 = e;
                }
                continue;
            }
        }
        merged.push((s, e));
    }
    merged
}

fn matches_delete_ranges(epoch_ms: i64, ranges: &[(i64, i64)]) -> bool {
    if ranges.is_empty() {
        return false;
    }
    let idx = ranges.partition_point(|&(start, _)| start <= epoch_ms);
    if idx == 0 {
        return false;
    }
    let (s, e) = ranges[idx - 1];
    epoch_ms >= s && epoch_ms < e
}

#[allow(clippy::too_many_arguments)]
fn execute_single_task(
    task: WorkTask,
    mode: OpMode,
    target_root: &Path,
    opts: &EngineOptionsV2,
    limiter: &BandwidthLimiter,
    log_interval: u64,
    quarantine_run_dir: Option<&Path>,
    quarantine_entries: &Mutex<Vec<QuarantineEntry>>,
    state: &V2SharedState,
) {
    state.phase.store(PHASE_WORKING, Ordering::Relaxed);
    state.set_latest_file(&task.file_name);

    match mode {
        OpMode::Transfer | OpMode::Copy => {
            let Some(ref raw_dest) = task.dest else {
                state.push_error(&task.src, None, "Missing destination path".to_string());
                return;
            };
            let resolution =
                resolve_conflict(task.size_bytes, task.modified, raw_dest, opts.conflict_policy);
            let (final_dest, allow_overwrite) = match resolution {
                ConflictResolution::Skip => {
                    state.conflict_count.fetch_add(1, Ordering::Relaxed);
                    state.files_already_exist.fetch_add(1, Ordering::Relaxed);
                    if opts.dry_run {
                        state.push_preview(&task.src, Some(raw_dest), task.size_bytes, "conflict_skip");
                    }
                    return;
                }
                ConflictResolution::WriteTo {
                    dest_path,
                    allow_overwrite,
                } => {
                    if dest_path != *raw_dest || fs::symlink_metadata(raw_dest).is_ok() {
                        state.conflict_count.fetch_add(1, Ordering::Relaxed);
                    }
                    (dest_path, allow_overwrite)
                }
            };

            if opts.dry_run {
                state.files_processed.fetch_add(1, Ordering::Relaxed);
                state
                    .bytes_processed
                    .fetch_add(task.size_bytes, Ordering::Relaxed);
                let action = if mode == OpMode::Transfer {
                    if final_dest != *raw_dest {
                        "move_rename"
                    } else {
                        "move"
                    }
                } else if final_dest != *raw_dest {
                    "copy_rename"
                } else {
                    "copy"
                };
                state.push_preview(&task.src, Some(&final_dest), task.size_bytes, action);
                return;
            }

            if let Some(parent) = final_dest.parent() {
                if let Err(e) = fs::create_dir_all(parent) {
                    state.push_error(
                        &task.src,
                        Some(&final_dest),
                        format!("create destination folder: {e}"),
                    );
                    return;
                }
            }

            let op_res = if mode == OpMode::Transfer {
                move_file_v2(
                    &task.src,
                    &final_dest,
                    task.size_bytes,
                    task.modified,
                    &state.stop_requested,
                    &state.cancel_flag,
                    allow_overwrite,
                    opts.verify_mode,
                    Some(limiter),
                    &state.bytes_processed,
                    || state.wait_if_paused(),
                )
                .map(|outcome| {
                    if let MoveOutcome::CopiedSourceDeleteFailed(err) = outcome {
                        state.push_error(
                            &task.src,
                            Some(&final_dest),
                            format!("copied but source delete failed: {err}"),
                        );
                    }
                })
            } else {
                copy_to_part_and_swap_v2(
                    &task.src,
                    &final_dest,
                    task.size_bytes,
                    task.modified,
                    &state.stop_requested,
                    &state.cancel_flag,
                    allow_overwrite,
                    opts.verify_mode,
                    Some(limiter),
                    &state.bytes_processed,
                    || state.wait_if_paused(),
                )
                .map(|_| ())
            };

            match op_res {
                Ok(()) => {
                    let count = state.files_processed.fetch_add(1, Ordering::Relaxed) + 1;
                    if opts.verify_mode != VerifyMode::None {
                        state.verified_files.fetch_add(1, Ordering::Relaxed);
                    }
                    if log_interval == 1 || (log_interval > 0 && count.is_multiple_of(log_interval)) {
                        let verb = if mode == OpMode::Transfer {
                            "Moved"
                        } else {
                            "Copied"
                        };
                        state.push_log(format!("✓ {verb} {count} files (latest: {})", task.file_name));
                    }
                }
                Err(err) if err == "__STOPPED__" => {}
                Err(err) if err == "__EXISTS__" => {
                    state.conflict_count.fetch_add(1, Ordering::Relaxed);
                    state.files_already_exist.fetch_add(1, Ordering::Relaxed);
                }
                Err(err) => {
                    state.push_error(&task.src, Some(&final_dest), err);
                }
            }
        }
        OpMode::Delete => {
            if opts.dry_run {
                state.files_processed.fetch_add(1, Ordering::Relaxed);
                state
                    .bytes_processed
                    .fetch_add(task.size_bytes, Ordering::Relaxed);
                let action = if quarantine_run_dir.is_some() {
                    "quarantine"
                } else {
                    "delete"
                };
                state.push_preview(&task.src, None, task.size_bytes, action);
                return;
            }

            if let Some(q_dir) = quarantine_run_dir {
                match move_file_to_quarantine(
                    &task.src,
                    target_root,
                    q_dir,
                    task.size_bytes,
                    task.modified,
                    &state.stop_requested,
                    &state.cancel_flag,
                ) {
                    Ok(entry) => {
                        if let Ok(mut guard) = quarantine_entries.lock() {
                            guard.push(entry);
                        }
                        let count = state.files_processed.fetch_add(1, Ordering::Relaxed) + 1;
                        state
                            .bytes_processed
                            .fetch_add(task.size_bytes, Ordering::Relaxed);
                        if log_interval == 1
                            || (log_interval > 0 && count.is_multiple_of(log_interval))
                        {
                            state.push_log(format!(
                                "✓ Quarantined {count} files (latest: {})",
                                task.file_name
                            ));
                        }
                    }
                    Err(err) if err == "__STOPPED__" => {}
                    Err(err) => state.push_error(&task.src, None, err),
                }
            } else {
                let remove_res = match fs::remove_file(&task.src) {
                    Ok(()) => Ok(()),
                    Err(_) => {
                        clear_readonly_if_needed(&task.src);
                        fs::remove_file(&task.src)
                    }
                };
                match remove_res {
                    Ok(()) => {
                        let count = state.files_processed.fetch_add(1, Ordering::Relaxed) + 1;
                        state
                            .bytes_processed
                            .fetch_add(task.size_bytes, Ordering::Relaxed);
                        if log_interval == 1
                            || (log_interval > 0 && count.is_multiple_of(log_interval))
                        {
                            state.push_log(format!(
                                "✓ Deleted {count} files (latest: {})",
                                task.file_name
                            ));
                        }
                    }
                    Err(e) => state.push_error(&task.src, None, e.to_string()),
                }
            }
        }
    }
}

fn evaluate_file_metadata(
    file_path: &Path,
    file_name_os: &OsString,
    known_meta: Option<Metadata>,
    plan: &RunPlan,
    state: &V2SharedState,
) -> Option<(u64, Option<SystemTime>, String)> {
    state.files_scanned.fetch_add(1, Ordering::Relaxed);
    let file_name = file_name_os.to_string_lossy().into_owned();
    let meta = match known_meta {
        Some(m) => m,
        None => match fs::metadata(file_path) {
            Ok(m) => m,
            Err(e) => {
                state.push_error(file_path, None, format!("stat failed: {e}"));
                return None;
            }
        },
    };
    let size = meta.len();
    state.bytes_scanned.fetch_add(size, Ordering::Relaxed);

    if !plan.opts.filter.matches(&file_name, size) {
        state.skipped_by_filter.fetch_add(1, Ordering::Relaxed);
        state.files_skipped.fetch_add(1, Ordering::Relaxed);
        return None;
    }

    let modified = meta.modified().ok();
    let need_mtime = plan.mode == OpMode::Delete
        || plan.enable_age_filter
        || plan.enable_date_range
        || plan.opts.conflict_policy == ConflictPolicy::KeepNewer;

    if need_mtime {
        let Some(mtime) = modified else {
            state.push_error(file_path, None, "cannot read modified time".to_string());
            return None;
        };
        let ms = system_time_to_epoch_ms(mtime);
        if plan.mode == OpMode::Delete {
            if !matches_delete_ranges(ms, &plan.delete_ranges) {
                state.files_skipped.fetch_add(1, Ordering::Relaxed);
                return None;
            }
        } else {
            if plan.enable_age_filter && ms > plan.age_threshold_epoch_ms {
                state.files_skipped.fetch_add(1, Ordering::Relaxed);
                return None;
            }
            if plan.enable_date_range
                && (ms < plan.from_inclusive_epoch_ms || ms >= plan.to_exclusive_epoch_ms)
            {
                state.files_skipped.fetch_add(1, Ordering::Relaxed);
                return None;
            }
        }
    }

    Some((size, modified, file_name))
}

fn run_engine_v2(plan: RunPlan, state: Arc<V2SharedState>, queue: Arc<WorkQueue>) {
    let limiter = Arc::new(BandwidthLimiter::new(plan.opts.max_bytes_per_sec));
    let quarantine_entries: Arc<Mutex<Vec<QuarantineEntry>>> = Arc::new(Mutex::new(Vec::new()));
    let quarantine_run_dir: Option<PathBuf> = if plan.mode == OpMode::Delete {
        plan.opts.quarantine_dir.as_ref().map(|base| {
            let folder_name = if plan.opts.run_id.is_empty() {
                format!("run_{}", system_time_to_epoch_ms(SystemTime::now()))
            } else {
                plan.opts.run_id.clone()
            };
            base.join(folder_name)
        })
    } else {
        None
    };

    let worker_count = plan.opts.worker_count;
    let mut workers = Vec::with_capacity(worker_count);
    for _ in 0..worker_count {
        let q = Arc::clone(&queue);
        let s = Arc::clone(&state);
        let lim = Arc::clone(&limiter);
        let opts_clone = plan.opts.clone();
        let mode = plan.mode;
        let root_clone = plan.source_root.clone();
        let q_dir_clone = quarantine_run_dir.clone();
        let q_entries = Arc::clone(&quarantine_entries);
        let log_interval = plan.log_interval;
        if let Ok(h) = thread::Builder::new()
            .name("engine_v2_worker".to_string())
            .spawn(move || {
                while let Some(task) = q.pop(&s) {
                    if !s.wait_if_paused() || s.is_stopped() {
                        break;
                    }
                    execute_single_task(
                        task,
                        mode,
                        &root_clone,
                        &opts_clone,
                        &lim,
                        log_interval,
                        q_dir_clone.as_deref(),
                        &q_entries,
                        &s,
                    );
                }
            })
        {
            workers.push(h);
        }
    }

    if workers.is_empty() {
        state.set_critical_error("Failed to spawn v2 worker threads".to_string());
        queue.close(true);
        state.phase.store(PHASE_DONE, Ordering::Release);
        state.done.store(true, Ordering::Release);
        return;
    }

    let mut candidate_empty_dirs: Vec<PathBuf> = Vec::new();

    if let Some(ref pairs) = plan.explicit_pairs {
        // Explicit retry list mode: enqueue each exact (src, dest) pair directly.
        for (src, dest) in pairs {
            if state.is_stopped() || !state.wait_if_paused() {
                break;
            }
            state.files_scanned.fetch_add(1, Ordering::Relaxed);
            match fs::metadata(src) {
                Ok(meta) => {
                    let size = meta.len();
                    state.bytes_scanned.fetch_add(size, Ordering::Relaxed);
                    let file_name = path_basename(src);
                    let ok = queue.push(
                        WorkTask {
                            src: src.clone(),
                            dest: dest.clone(),
                            size_bytes: size,
                            modified: meta.modified().ok(),
                            file_name,
                        },
                        &state,
                    );
                    if !ok {
                        break;
                    }
                }
                Err(e) => {
                    state.push_error(src, dest.as_deref(), format!("source unavailable: {e}"));
                }
            }
        }
    } else {
        let canonical_root = match fs::canonicalize(&plan.source_root) {
            Ok(p) => p,
            Err(e) => {
                state.set_critical_error(format!(
                    "Failed to access source directory {}: {e}",
                    plan.source_root.display()
                ));
                queue.close(true);
                for w in workers {
                    let _ = w.join();
                }
                state.phase.store(PHASE_DONE, Ordering::Release);
                state.done.store(true, Ordering::Release);
                return;
            }
        };

        let norm_dest = plan.dest_root.as_ref().map(|d| normalize_lexical(d));
        let canon_dest = plan.dest_root.as_ref().and_then(|d| fs::canonicalize(d).ok());
        let norm_quar = plan.opts.quarantine_dir.as_ref().map(|q| normalize_lexical(q));
        let norm_source_root = normalize_lexical(&plan.source_root);
        let recursive = !plan.exclude_subfolders;

        let mut visited_symlinks: HashSet<PathBuf> = HashSet::new();
        let mut dirs: VecDeque<PathBuf> = VecDeque::new();
        dirs.push_back(plan.source_root.clone());

        while let Some(dir) = dirs.pop_front() {
            if state.is_stopped() || !state.wait_if_paused() {
                break;
            }

            let dir_name = path_basename(&dir);
            if let Some(ref nd) = norm_dest {
                if lexical_equal_or_within(nd, &dir) {
                    continue;
                }
            }
            if let Some(ref nq) = norm_quar {
                if lexical_equal_or_within(nq, &dir) {
                    continue;
                }
            }

            state.dirs_scanned.fetch_add(1, Ordering::Relaxed);
            state.set_dir(&dir_name);

            if plan.mode == OpMode::Delete
                && normalize_lexical(&dir) != norm_source_root
                && fs::symlink_metadata(&dir)
                    .map(|m| m.is_dir())
                    .unwrap_or(false)
            {
                candidate_empty_dirs.push(dir.clone());
            }

            let entries = match fs::read_dir(&dir) {
                Ok(iter) => iter,
                Err(e) => {
                    state.push_error(&dir, None, format!("read dir failed: {e}"));
                    continue;
                }
            };

            let rel_dir = dir
                .strip_prefix(&plan.source_root)
                .unwrap_or_else(|_| Path::new(""));
            let dest_dir = plan.dest_root.as_ref().map(|root| {
                if rel_dir.as_os_str().is_empty() {
                    root.clone()
                } else {
                    root.join(rel_dir)
                }
            });

            let mut subdirs: Vec<PathBuf> = Vec::new();
            for entry_res in entries {
                if state.is_stopped() || !state.wait_if_paused() {
                    break;
                }
                let entry = match entry_res {
                    Ok(e) => e,
                    Err(e) => {
                        state.push_error(&dir, None, format!("dir entry error: {e}"));
                        continue;
                    }
                };
                let entry_path = entry.path();
                let Ok(ft) = entry.file_type() else {
                    continue;
                };

                if ft.is_file() {
                    let name_os = entry.file_name();
                    if let Some((size, modified, file_name)) = evaluate_file_metadata(
                        &entry_path,
                        &name_os,
                        entry.metadata().ok(),
                        &plan,
                        &state,
                    ) {
                        let dest_file = dest_dir.as_ref().map(|d| d.join(&name_os));
                        if !queue.push(
                            WorkTask {
                                src: entry_path,
                                dest: dest_file,
                                size_bytes: size,
                                modified,
                                file_name,
                            },
                            &state,
                        ) {
                            break;
                        }
                    }
                } else if ft.is_dir() {
                    if recursive {
                        subdirs.push(entry_path);
                    }
                } else if ft.is_symlink() {
                    let Some(canon_target) =
                        resolve_canonical_within_root(&canonical_root, &entry_path)
                    else {
                        state.push_log(format!(
                            "ℹ Skipped link pointing outside root: {}",
                            path_basename(&entry_path)
                        ));
                        continue;
                    };
                    if let Some(ref cd) = canon_dest {
                        if canon_target == *cd || canon_target.starts_with(cd) {
                            continue;
                        }
                    }
                    if let Ok(meta) = fs::metadata(&entry_path) {
                        if meta.is_dir() {
                            if recursive && visited_symlinks.insert(canon_target) {
                                subdirs.push(entry_path);
                            }
                        } else if meta.is_file() {
                            let name_os = entry.file_name();
                            if let Some((size, modified, file_name)) = evaluate_file_metadata(
                                &entry_path,
                                &name_os,
                                Some(meta),
                                &plan,
                                &state,
                            ) {
                                let dest_file = dest_dir.as_ref().map(|d| d.join(&name_os));
                                if !queue.push(
                                    WorkTask {
                                        src: entry_path,
                                        dest: dest_file,
                                        size_bytes: size,
                                        modified,
                                        file_name,
                                    },
                                    &state,
                                ) {
                                    break;
                                }
                            }
                        }
                    }
                }
            }

            if recursive && !subdirs.is_empty() && !state.is_stopped() {
                subdirs.sort_unstable_by_key(|p| path_basename(p));
                for sub in subdirs {
                    dirs.push_back(sub);
                }
            }
        }
    }

    queue.close(state.is_stopped());
    for w in workers {
        let _ = w.join();
    }

    // Write quarantine manifest even on stop so any quarantined files can be restored cleanly.
    if let Some(ref q_dir) = quarantine_run_dir {
        if !plan.opts.dry_run {
            let entries = match quarantine_entries.lock() {
                Ok(mut g) => std::mem::take(&mut *g),
                Err(p) => std::mem::take(&mut *p.into_inner()),
            };
            if !entries.is_empty() {
                let run_label = if plan.opts.run_id.is_empty() {
                    path_basename(q_dir)
                } else {
                    plan.opts.run_id.clone()
                };
                match write_quarantine_manifest(q_dir, &run_label, &plan.source_root, &entries) {
                    Ok(manifest_path) => {
                        if let Ok(mut ui) = state.ui.lock() {
                            ui.quarantine_manifest_path =
                                Some(manifest_path.to_string_lossy().into_owned());
                        }
                    }
                    Err(e) => {
                        state.push_error(q_dir, None, format!("manifest write failed: {e}"));
                    }
                }
            }
        }
    }

    // Prune newly emptied subfolders after Delete (non-dry-run only).
    if plan.mode == OpMode::Delete && !plan.opts.dry_run && !state.is_stopped() {
        candidate_empty_dirs.sort_unstable_by_key(|p| std::cmp::Reverse(p.components().count()));
        for dir in candidate_empty_dirs {
            if state.is_stopped() {
                break;
            }
            let is_empty = fs::read_dir(&dir)
                .map(|mut it| it.next().is_none())
                .unwrap_or(false);
            if is_empty {
                let _ = fs::remove_dir(&dir);
            }
        }
    }

    state.phase.store(PHASE_DONE, Ordering::Release);
    state.done.store(true, Ordering::Release);
}

fn spawn_engine_v2(plan: RunPlan) -> *mut EngineV2Job {
    let state = Arc::new(V2SharedState::new(plan.opts.dry_run));
    let queue = Arc::new(WorkQueue::new());
    let worker_state = Arc::clone(&state);
    let worker_queue = Arc::clone(&queue);

    let handle = thread::Builder::new()
        .name("engine_v2_coordinator".to_string())
        .spawn(move || {
            let panic_state = Arc::clone(&worker_state);
            let panic_queue = Arc::clone(&worker_queue);
            let res = catch_unwind(AssertUnwindSafe(|| {
                run_engine_v2(plan, worker_state, worker_queue);
            }));
            if res.is_err() {
                panic_queue.close(true);
                panic_state.set_critical_error("Engine v2 coordinator panicked".to_string());
                panic_state.phase.store(PHASE_DONE, Ordering::Release);
                panic_state.done.store(true, Ordering::Release);
            }
        })
        .ok();

    match handle {
        Some(h) => Box::into_raw(Box::new(EngineV2Job {
            state,
            queue,
            handle: Some(h),
        })),
        None => std::ptr::null_mut(),
    }
}

fn build_v2_poll_json(state: &V2SharedState) -> String {
    let phase = state.phase.load(Ordering::Acquire);
    let files_scanned = state.files_scanned.load(Ordering::Relaxed);
    let dirs_scanned = state.dirs_scanned.load(Ordering::Relaxed);
    let files_processed = state.files_processed.load(Ordering::Relaxed);
    let files_skipped = state.files_skipped.load(Ordering::Relaxed);
    let files_already_exist = state.files_already_exist.load(Ordering::Relaxed);
    let skipped_by_filter = state.skipped_by_filter.load(Ordering::Relaxed);
    let conflict_count = state.conflict_count.load(Ordering::Relaxed);
    let verified_files = state.verified_files.load(Ordering::Relaxed);
    let errors = state.errors.load(Ordering::Relaxed);
    let bytes_scanned = state.bytes_scanned.load(Ordering::Relaxed);
    let bytes_processed = state.bytes_processed.load(Ordering::Relaxed);
    let is_done = state.done.load(Ordering::Acquire);
    let elapsed_secs = state.started_at.elapsed().as_secs_f64();
    let bytes_per_sec = if elapsed_secs > 0.05 {
        (bytes_processed as f64 / elapsed_secs) as u64
    } else {
        0
    };

    let (
        current_dir_name,
        latest_file_name,
        critical_error,
        quarantine_manifest_path,
        logs,
        error_logs,
        preview_items,
        failed_items,
    ) = match state.ui.lock() {
        Ok(mut ui) => {
            let previews = if is_done && !ui.preview_sent {
                ui.preview_sent = true;
                std::mem::take(&mut ui.preview_items)
            } else {
                Vec::new()
            };
            let failed = if is_done && !ui.failed_sent {
                ui.failed_sent = true;
                std::mem::take(&mut ui.failed_items)
            } else {
                Vec::new()
            };
            (
                ui.current_dir_name.clone(),
                ui.latest_file_name.clone(),
                ui.critical_error.take(),
                ui.quarantine_manifest_path.clone(),
                ui.logs.drain(..).collect::<Vec<_>>(),
                ui.error_logs.drain(..).collect::<Vec<_>>(),
                previews,
                failed,
            )
        }
        Err(_) => (
            String::new(),
            String::new(),
            None,
            None,
            Vec::new(),
            Vec::new(),
            Vec::new(),
            Vec::new(),
        ),
    };

    let mut json = String::with_capacity(
        512 + logs.len() * 64
            + error_logs.len() * 64
            + preview_items.len() * 128
            + failed_items.len() * 128,
    );
    let _ = write!(
        json,
        "{{\"phase\":{phase},\"dryRun\":{},\"filesScanned\":{files_scanned},\"dirsScanned\":{dirs_scanned},\"filesProcessed\":{files_processed},\"filesSkipped\":{files_skipped},\"filesAlreadyExist\":{files_already_exist},\"skippedByFilter\":{skipped_by_filter},\"conflictCount\":{conflict_count},\"verifiedFiles\":{verified_files},\"errors\":{errors},\"bytesScanned\":{bytes_scanned},\"bytesProcessed\":{bytes_processed},\"bytesPerSec\":{bytes_per_sec},\"currentDirName\":",
        state.dry_run
    );
    push_json_escaped(&mut json, &current_dir_name);
    json.push_str(",\"latestFileName\":");
    push_json_escaped(&mut json, &latest_file_name);
    let _ = write!(json, ",\"isDone\":{is_done},\"criticalError\":");
    match critical_error {
        Some(ref c) => push_json_escaped(&mut json, c),
        None => json.push_str("null"),
    }
    json.push_str(",\"quarantineManifestPath\":");
    match quarantine_manifest_path {
        Some(ref m) => push_json_escaped(&mut json, m),
        None => json.push_str("null"),
    }
    json.push_str(",\"logs\":[");
    for (idx, line) in logs.iter().enumerate() {
        if idx > 0 {
            json.push(',');
        }
        push_json_escaped(&mut json, line);
    }
    json.push_str("],\"errorLogs\":[");
    for (idx, line) in error_logs.iter().enumerate() {
        if idx > 0 {
            json.push(',');
        }
        push_json_escaped(&mut json, line);
    }
    json.push_str("],\"previewItems\":[");
    for (idx, item) in preview_items.iter().enumerate() {
        if idx > 0 {
            json.push(',');
        }
        json.push_str("{\"src\":");
        push_json_escaped(&mut json, &item.src);
        json.push_str(",\"dest\":");
        push_json_escaped(&mut json, &item.dest);
        let _ = write!(json, ",\"sizeBytes\":{},\"action\":", item.size_bytes);
        push_json_escaped(&mut json, item.action);
        json.push('}');
    }
    json.push_str("],\"failedItems\":[");
    for (idx, item) in failed_items.iter().enumerate() {
        if idx > 0 {
            json.push(',');
        }
        json.push_str("{\"src\":");
        push_json_escaped(&mut json, &item.src);
        json.push_str(",\"dest\":");
        push_json_escaped(&mut json, &item.dest);
        json.push_str(",\"reason\":");
        push_json_escaped(&mut json, &item.reason);
        json.push('}');
    }
    json.push_str("]}");
    json
}

/// Starts a Transfer job using v2 options (dry-run, conflict policy, verify, throttle, filters).
///
/// # Safety
/// `cfg` must be non-null and valid; `opts` may be null for defaults.
#[no_mangle]
pub unsafe extern "C" fn transfer_engine_start_v2(
    cfg: *const TransferConfigC,
    opts: *const EngineOptionsV2C,
) -> *mut EngineV2Job {
    let res = catch_unwind(AssertUnwindSafe(|| {
        if cfg.is_null() {
            return std::ptr::null_mut();
        }
        let raw = &*cfg;
        let Some(src) = c_str_to_string(raw.source_path).filter(|s| !s.is_empty()) else {
            return std::ptr::null_mut();
        };
        let Some(dst) = c_str_to_string(raw.dest_path).filter(|s| !s.is_empty()) else {
            return std::ptr::null_mut();
        };
        let plan = RunPlan {
            mode: OpMode::Transfer,
            source_root: PathBuf::from(src),
            dest_root: Some(PathBuf::from(dst)),
            enable_age_filter: raw.enable_age_filter != 0,
            age_threshold_epoch_ms: raw.age_threshold_epoch_ms,
            enable_date_range: raw.enable_date_range != 0,
            from_inclusive_epoch_ms: raw.from_inclusive_epoch_ms,
            to_exclusive_epoch_ms: raw.to_exclusive_epoch_ms,
            exclude_subfolders: raw.exclude_subfolders != 0,
            delete_ranges: Vec::new(),
            log_interval: if raw.log_interval == 0 {
                100
            } else {
                raw.log_interval
            },
            explicit_pairs: None,
            opts: EngineOptionsV2::from_c(opts),
        };
        spawn_engine_v2(plan)
    }));
    res.unwrap_or(std::ptr::null_mut())
}

/// Starts a Copy job using v2 options (dry-run, conflict policy, verify, throttle, filters).
///
/// # Safety
/// `cfg` must be non-null and valid; `opts` may be null for defaults.
#[no_mangle]
pub unsafe extern "C" fn copy_engine_start_v2(
    cfg: *const CopyConfigC,
    opts: *const EngineOptionsV2C,
) -> *mut EngineV2Job {
    let res = catch_unwind(AssertUnwindSafe(|| {
        if cfg.is_null() {
            return std::ptr::null_mut();
        }
        let raw = &*cfg;
        let Some(src) = c_str_to_string(raw.source_path).filter(|s| !s.is_empty()) else {
            return std::ptr::null_mut();
        };
        let Some(dst) = c_str_to_string(raw.dest_path).filter(|s| !s.is_empty()) else {
            return std::ptr::null_mut();
        };
        let plan = RunPlan {
            mode: OpMode::Copy,
            source_root: PathBuf::from(src),
            dest_root: Some(PathBuf::from(dst)),
            enable_age_filter: raw.enable_age_filter != 0,
            age_threshold_epoch_ms: raw.age_threshold_epoch_ms,
            enable_date_range: raw.enable_date_range != 0,
            from_inclusive_epoch_ms: raw.from_inclusive_epoch_ms,
            to_exclusive_epoch_ms: raw.to_exclusive_epoch_ms,
            exclude_subfolders: false,
            delete_ranges: Vec::new(),
            log_interval: if raw.log_interval == 0 {
                100
            } else {
                raw.log_interval
            },
            explicit_pairs: None,
            opts: EngineOptionsV2::from_c(opts),
        };
        spawn_engine_v2(plan)
    }));
    res.unwrap_or(std::ptr::null_mut())
}

/// Starts a Delete job using v2 options (dry-run, safe quarantine staging, size/glob/category filters).
///
/// # Safety
/// `cfg` must be non-null and valid; `opts` may be null for defaults.
#[no_mangle]
pub unsafe extern "C" fn delete_engine_start_v2(
    cfg: *const DeleteConfigC,
    opts: *const EngineOptionsV2C,
) -> *mut EngineV2Job {
    let res = catch_unwind(AssertUnwindSafe(|| {
        if cfg.is_null() {
            return std::ptr::null_mut();
        }
        let raw = &*cfg;
        let Some(target) = c_str_to_string(raw.target_path).filter(|s| !s.is_empty()) else {
            return std::ptr::null_mut();
        };
        let mut raw_ranges = Vec::with_capacity(raw.ranges_len);
        if !raw.ranges_ptr.is_null() && raw.ranges_len > 0 {
            let slice = std::slice::from_raw_parts(raw.ranges_ptr, raw.ranges_len * 2);
            let (pairs, _) = slice.as_chunks::<2>();
            for pair in pairs {
                raw_ranges.push((pair[0], pair[1]));
            }
        }
        let plan = RunPlan {
            mode: OpMode::Delete,
            source_root: PathBuf::from(target),
            dest_root: None,
            enable_age_filter: false,
            age_threshold_epoch_ms: 0,
            enable_date_range: false,
            from_inclusive_epoch_ms: 0,
            to_exclusive_epoch_ms: 0,
            exclude_subfolders: false,
            delete_ranges: normalize_delete_ranges(raw_ranges),
            log_interval: if raw.log_interval == 0 {
                100
            } else {
                raw.log_interval
            },
            explicit_pairs: None,
            opts: EngineOptionsV2::from_c(opts),
        };
        spawn_engine_v2(plan)
    }));
    res.unwrap_or(std::ptr::null_mut())
}

/// Retries an explicit newline-separated list of `src\tdest` pairs (or `src` for delete).
/// `op_code`: `0=Transfer`, `1=Copy`, `2=Delete`.
///
/// # Safety
/// `pairs_serialized` must be a valid NUL-terminated UTF-8 string; `opts` may be null.
#[no_mangle]
pub unsafe extern "C" fn engine_v2_start_retry_list(
    op_code: u8,
    pairs_serialized: *const c_char,
    opts: *const EngineOptionsV2C,
) -> *mut EngineV2Job {
    let res = catch_unwind(AssertUnwindSafe(|| {
        let Some(raw_pairs) = c_str_to_string(pairs_serialized) else {
            return std::ptr::null_mut();
        };
        let mode = match op_code {
            0 => OpMode::Transfer,
            1 => OpMode::Copy,
            2 => OpMode::Delete,
            _ => return std::ptr::null_mut(),
        };
        let mut pairs = Vec::new();
        for line in raw_pairs.lines() {
            let trimmed = line.trim();
            if trimmed.is_empty() {
                continue;
            }
            if let Some((src, dst)) = trimmed.split_once('\t') {
                let d = if dst.is_empty() {
                    None
                } else {
                    Some(PathBuf::from(dst))
                };
                pairs.push((PathBuf::from(src), d));
            } else {
                pairs.push((PathBuf::from(trimmed), None));
            }
        }
        if pairs.is_empty() {
            return std::ptr::null_mut();
        }
        let first_parent = pairs[0]
            .0
            .parent()
            .map(Path::to_path_buf)
            .unwrap_or_else(|| PathBuf::from("."));
        let plan = RunPlan {
            mode,
            source_root: first_parent,
            dest_root: None,
            enable_age_filter: false,
            age_threshold_epoch_ms: 0,
            enable_date_range: false,
            from_inclusive_epoch_ms: 0,
            to_exclusive_epoch_ms: 0,
            exclude_subfolders: false,
            delete_ranges: Vec::new(),
            log_interval: 1,
            explicit_pairs: Some(pairs),
            opts: EngineOptionsV2::from_c(opts),
        };
        spawn_engine_v2(plan)
    }));
    res.unwrap_or(std::ptr::null_mut())
}

/// Pauses a running v2 engine job.
///
/// # Safety
/// `job` must be null or a valid live `EngineV2Job` pointer.
#[no_mangle]
pub unsafe extern "C" fn engine_v2_pause(job: *mut EngineV2Job) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if !job.is_null() {
            (*job).state.set_paused(true);
        }
    }));
}

/// Resumes a paused v2 engine job.
///
/// # Safety
/// `job` must be null or a valid live `EngineV2Job` pointer.
#[no_mangle]
pub unsafe extern "C" fn engine_v2_resume(job: *mut EngineV2Job) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if !job.is_null() {
            (*job).state.set_paused(false);
        }
    }));
}

/// Requests cancellation of a running v2 engine job.
///
/// # Safety
/// `job` must be null or a valid live `EngineV2Job` pointer.
#[no_mangle]
pub unsafe extern "C" fn engine_v2_stop(job: *mut EngineV2Job) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if !job.is_null() {
            let j = &*job;
            j.state.request_stop();
            j.queue.close(true);
        }
    }));
}

/// Polls a v2 engine job and returns JSON (caller frees via `transfer_engine_free_string`).
///
/// # Safety
/// `job` must be null or a valid live `EngineV2Job` pointer.
#[no_mangle]
pub unsafe extern "C" fn engine_v2_poll(job: *mut EngineV2Job) -> *mut c_char {
    let res = catch_unwind(AssertUnwindSafe(|| {
        if job.is_null() {
            return std::ptr::null_mut();
        }
        let json = build_v2_poll_json(&(*job).state);
        CString::new(json)
            .map(CString::into_raw)
            .unwrap_or(std::ptr::null_mut())
    }));
    res.unwrap_or(std::ptr::null_mut())
}

/// Destroys a v2 engine job without blocking the UI thread.
///
/// # Safety
/// `job` must be null or a valid pointer returned by `*_start_v2` / `engine_v2_start_retry_list`.
#[no_mangle]
pub unsafe extern "C" fn engine_v2_destroy(job: *mut EngineV2Job) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if !job.is_null() {
            let mut boxed = Box::from_raw(job);
            boxed.state.request_stop();
            boxed.queue.close(true);
            if let Some(h) = boxed.handle.take() {
                finish_handle_nonblocking(h);
            }
        }
    }));
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::quarantine::restore_quarantine_run;
    use std::time::{Duration, UNIX_EPOCH};

    fn make_temp_dir(name: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let dir = std::env::temp_dir().join(format!("fu_v2_{name}_{nanos}"));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    unsafe fn wait_done(job: *mut EngineV2Job) -> String {
        for _ in 0..300 {
            let ptr = engine_v2_poll(job);
            assert!(!ptr.is_null());
            let json = CString::from_raw(ptr).into_string().unwrap();
            if json.contains("\"isDone\":true") {
                return json;
            }
            thread::sleep(Duration::from_millis(10));
        }
        panic!("v2 engine job timed out");
    }

    #[test]
    fn copy_v2_dry_run_leaves_disk_untouched_and_reports_preview() {
        let root = make_temp_dir("dryrun_copy");
        let src = root.join("src");
        let dst = root.join("dst");
        fs::create_dir_all(&src).unwrap();
        fs::write(src.join("report.pdf"), b"pdf-content").unwrap();
        fs::write(src.join("temp.tmp"), b"skip-me").unwrap();

        let src_c = CString::new(src.to_string_lossy().as_ref()).unwrap();
        let dst_c = CString::new(dst.to_string_lossy().as_ref()).unwrap();
        let exc_c = CString::new("*.tmp").unwrap();

        let cfg = CopyConfigC {
            source_path: src_c.as_ptr(),
            dest_path: dst_c.as_ptr(),
            progress_file_path: std::ptr::null(),
            completed_dirs_serialized: std::ptr::null(),
            last_processed_serialized: std::ptr::null(),
            enable_age_filter: 0,
            age_threshold_epoch_ms: 0,
            enable_date_range: 0,
            from_inclusive_epoch_ms: 0,
            to_exclusive_epoch_ms: 0,
            initial_copied: 0,
            initial_skipped: 0,
            initial_already_exist: 0,
            initial_errors: 0,
            initial_inspected: 0,
            log_interval: 1,
        };
        let opts = EngineOptionsV2C {
            dry_run: 1,
            conflict_policy: ConflictPolicy::AutoRename as u8,
            verify_mode: VerifyMode::Sha256 as u8,
            max_bytes_per_sec: 0,
            min_size_bytes: 0,
            max_size_bytes: 0,
            include_patterns: std::ptr::null(),
            exclude_patterns: exc_c.as_ptr(),
            category_mask: CAT_ALL,
            worker_count: 2,
            quarantine_dir: std::ptr::null(),
            run_id: std::ptr::null(),
        };

        unsafe {
            let job = copy_engine_start_v2(&cfg, &opts);
            let json = wait_done(job);
            engine_v2_destroy(job);

            assert!(json.contains("\"dryRun\":true"), "{json}");
            assert!(json.contains("\"filesProcessed\":1"), "{json}");
            assert!(json.contains("\"skippedByFilter\":1"), "{json}");
            assert!(json.contains("report.pdf"), "{json}");
            assert!(!dst.exists(), "dry-run must not create destination folder");
        }

        let _ = fs::remove_dir_all(root);
    }

    #[test]
    fn transfer_v2_auto_rename_and_sha256_verify_work_together() {
        let root = make_temp_dir("transfer_rename");
        let src = root.join("src");
        let dst = root.join("dst");
        fs::create_dir_all(&src).unwrap();
        fs::create_dir_all(&dst).unwrap();
        fs::write(src.join("data.csv"), b"new-payload-12345").unwrap();
        fs::write(dst.join("data.csv"), b"existing-payload").unwrap();

        let src_c = CString::new(src.to_string_lossy().as_ref()).unwrap();
        let dst_c = CString::new(dst.to_string_lossy().as_ref()).unwrap();
        let cfg = TransferConfigC {
            source_path: src_c.as_ptr(),
            dest_path: dst_c.as_ptr(),
            last_scanned_dir: std::ptr::null(),
            enable_age_filter: 0,
            age_threshold_epoch_ms: 0,
            enable_date_range: 0,
            from_inclusive_epoch_ms: 0,
            to_exclusive_epoch_ms: 0,
            exclude_subfolders: 0,
            initial_files_moved: 0,
            initial_errors: 0,
            log_interval: 1,
        };
        let opts = EngineOptionsV2C {
            dry_run: 0,
            conflict_policy: ConflictPolicy::AutoRename as u8,
            verify_mode: VerifyMode::Sha256 as u8,
            max_bytes_per_sec: 0,
            min_size_bytes: 0,
            max_size_bytes: 0,
            include_patterns: std::ptr::null(),
            exclude_patterns: std::ptr::null(),
            category_mask: CAT_ALL,
            worker_count: 2,
            quarantine_dir: std::ptr::null(),
            run_id: std::ptr::null(),
        };

        unsafe {
            let job = transfer_engine_start_v2(&cfg, &opts);
            let json = wait_done(job);
            engine_v2_destroy(job);

            assert!(json.contains("\"filesProcessed\":1"), "{json}");
            assert!(json.contains("\"verifiedFiles\":1"), "{json}");
            assert!(json.contains("\"conflictCount\":1"), "{json}");
            assert!(!src.join("data.csv").exists());
            assert_eq!(fs::read(dst.join("data.csv")).unwrap(), b"existing-payload");
            assert_eq!(
                fs::read(dst.join("data (1).csv")).unwrap(),
                b"new-payload-12345"
            );
        }

        let _ = fs::remove_dir_all(root);
    }

    #[test]
    fn delete_v2_quarantine_creates_restorable_manifest() {
        let root = make_temp_dir("delete_quar");
        let target = root.join("target");
        let quar = root.join("quarantine");
        fs::create_dir_all(&target).unwrap();
        let file = target.join("old.log");
        fs::write(&file, b"archived log bytes").unwrap();

        let target_c = CString::new(target.to_string_lossy().as_ref()).unwrap();
        let quar_c = CString::new(quar.to_string_lossy().as_ref()).unwrap();
        let run_c = CString::new("run_test_quar").unwrap();
        let ranges: [i64; 2] = [0, i64::MAX / 2];

        let cfg = DeleteConfigC {
            target_path: target_c.as_ptr(),
            log_interval: 1,
            ranges_ptr: ranges.as_ptr(),
            ranges_len: 1,
        };
        let opts = EngineOptionsV2C {
            dry_run: 0,
            conflict_policy: 0,
            verify_mode: 0,
            max_bytes_per_sec: 0,
            min_size_bytes: 0,
            max_size_bytes: 0,
            include_patterns: std::ptr::null(),
            exclude_patterns: std::ptr::null(),
            category_mask: CAT_ALL,
            worker_count: 2,
            quarantine_dir: quar_c.as_ptr(),
            run_id: run_c.as_ptr(),
        };

        unsafe {
            let job = delete_engine_start_v2(&cfg, &opts);
            let json = wait_done(job);
            engine_v2_destroy(job);

            assert!(json.contains("\"filesProcessed\":1"), "{json}");
            assert!(json.contains("manifest.json"), "{json}");
            assert!(!file.exists());

            let manifest = quar.join("run_test_quar").join("manifest.json");
            assert!(manifest.exists());
            let restored = restore_quarantine_run(&manifest, false);
            assert_eq!(restored.processed, 1);
            assert!(file.exists());
            assert_eq!(fs::read(&file).unwrap(), b"archived log bytes");
        }

        let _ = fs::remove_dir_all(root);
    }

    #[test]
    fn retry_list_copies_only_explicit_pairs() {
        let root = make_temp_dir("retry_list");
        let s1 = root.join("a.txt");
        let d1 = root.join("out").join("a.txt");
        fs::write(&s1, b"retry-ok").unwrap();

        let pairs_str = format!("{}\t{}", s1.display(), d1.display());
        let pairs_c = CString::new(pairs_str).unwrap();

        unsafe {
            let job = engine_v2_start_retry_list(1, pairs_c.as_ptr(), std::ptr::null());
            let json = wait_done(job);
            engine_v2_destroy(job);

            assert!(json.contains("\"filesProcessed\":1"), "{json}");
            assert_eq!(fs::read(&d1).unwrap(), b"retry-ok");
        }

        let _ = fs::remove_dir_all(root);
    }
}

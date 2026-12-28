// Gene - Dec, 28, 2026: Parallel 3-stage exact duplicate file scanner (size -> partial hash -> SHA-256).

use std::collections::{HashMap, HashSet, VecDeque};
use std::ffi::CString;
use std::fmt::Write as _;
use std::fs;
use std::os::raw::c_char;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, AtomicU64, AtomicU8, Ordering};
use std::sync::{Arc, Condvar, Mutex};
use std::thread::{self, JoinHandle};

use crate::common::{
    c_str_to_string, finish_handle_nonblocking, io_worker_count, path_basename, push_json_escaped,
    resolve_canonical_within_root, system_time_to_epoch_ms,
};
use crate::filter::{FileFilterSpec, CAT_ALL};
use crate::hash::{bytes_to_hex, partial_head_tail_hash, sha256_file};

const PHASE_SCANNING: u8 = 1;
const PHASE_PARTIAL_HASH: u8 = 2;
const PHASE_FULL_HASH: u8 = 3;
const PHASE_DONE: u8 = 4;

#[repr(C)]
pub struct DuplicateConfigC {
    pub roots_serialized: *const c_char,
    pub min_size_bytes: u64,
    pub max_size_bytes: u64,
    pub include_patterns: *const c_char,
    pub exclude_patterns: *const c_char,
    pub include_mask: u32,
    pub include_empty_files: u8,
    pub worker_count: u32,
}

#[derive(Clone)]
struct ScannedFile {
    path: PathBuf,
    size: u64,
    modified_ms: i64,
}

#[derive(Clone)]
struct DuplicateGroup {
    sha256_hex: String,
    size_bytes: u64,
    reclaimable_bytes: u64,
    files: Vec<ScannedFile>,
}

struct DuplicateUiState {
    current_dir_name: String,
    critical_error: Option<String>,
    groups: Vec<DuplicateGroup>,
    groups_sent: bool,
}

struct DuplicateSharedState {
    phase: AtomicU8,
    files_scanned: AtomicU64,
    dirs_scanned: AtomicU64,
    candidate_files: AtomicU64,
    hashed_files: AtomicU64,
    bytes_scanned: AtomicU64,
    duplicate_group_count: AtomicU64,
    duplicate_file_count: AtomicU64,
    reclaimable_bytes: AtomicU64,
    errors: AtomicU64,
    stop_requested: AtomicBool,
    done: AtomicBool,
    ui: Mutex<DuplicateUiState>,
}

impl DuplicateSharedState {
    fn new() -> Self {
        Self {
            phase: AtomicU8::new(PHASE_SCANNING),
            files_scanned: AtomicU64::new(0),
            dirs_scanned: AtomicU64::new(0),
            candidate_files: AtomicU64::new(0),
            hashed_files: AtomicU64::new(0),
            bytes_scanned: AtomicU64::new(0),
            duplicate_group_count: AtomicU64::new(0),
            duplicate_file_count: AtomicU64::new(0),
            reclaimable_bytes: AtomicU64::new(0),
            errors: AtomicU64::new(0),
            stop_requested: AtomicBool::new(false),
            done: AtomicBool::new(false),
            ui: Mutex::new(DuplicateUiState {
                current_dir_name: String::new(),
                critical_error: None,
                groups: Vec::new(),
                groups_sent: false,
            }),
        }
    }

    fn is_stopped(&self) -> bool {
        self.stop_requested.load(Ordering::Acquire)
    }

    fn set_current_dir(&self, name: String) {
        if let Ok(mut ui) = self.ui.lock() {
            ui.current_dir_name = name;
        }
    }

    fn set_critical_error(&self, err: String) {
        if let Ok(mut ui) = self.ui.lock() {
            ui.critical_error = Some(err);
        }
    }
}

type PartialHashBuckets = HashMap<(u64, u64), Vec<ScannedFile>>;
type FullHashBuckets = HashMap<(u64, String), Vec<ScannedFile>>;

pub struct DuplicateJob {
    state: Arc<DuplicateSharedState>,
    dir_queue: Arc<Mutex<Option<Arc<DirQueue>>>>,
    handle: Option<JoinHandle<()>>,
}

struct DirQueueInner {
    pending: VecDeque<(PathBuf, PathBuf)>,
    active: usize,
    visited_canon_dirs: HashSet<PathBuf>,
}

struct DirQueue {
    inner: Mutex<DirQueueInner>,
    cvar: Condvar,
}

impl DirQueue {
    fn new(roots: Vec<(PathBuf, PathBuf)>) -> Self {
        let mut pending = VecDeque::new();
        let mut visited = HashSet::new();
        for (dir, canon_root) in roots {
            if visited.insert(canon_root.clone()) {
                pending.push_back((dir, canon_root));
            }
        }
        Self {
            inner: Mutex::new(DirQueueInner {
                pending,
                active: 0,
                visited_canon_dirs: visited,
            }),
            cvar: Condvar::new(),
        }
    }

    fn pop(&self, stop: &AtomicBool) -> Option<(PathBuf, PathBuf)> {
        let mut g = match self.inner.lock() {
            Ok(guard) => guard,
            Err(p) => p.into_inner(),
        };
        loop {
            if stop.load(Ordering::Acquire) {
                return None;
            }
            if let Some(item) = g.pending.pop_front() {
                g.active += 1;
                return Some(item);
            }
            if g.active == 0 {
                return None;
            }
            g = match self.cvar.wait(g) {
                Ok(guard) => guard,
                Err(p) => p.into_inner(),
            };
        }
    }

    fn push_and_finish(&self, new_dirs: Vec<(PathBuf, PathBuf)>) {
        let mut g = match self.inner.lock() {
            Ok(guard) => guard,
            Err(p) => p.into_inner(),
        };
        for item in new_dirs {
            g.pending.push_back(item);
        }
        g.active = g.active.saturating_sub(1);
        self.cvar.notify_all();
    }

    fn mark_visited_symlink(&self, canon: PathBuf) -> bool {
        let mut g = match self.inner.lock() {
            Ok(guard) => guard,
            Err(p) => p.into_inner(),
        };
        g.visited_canon_dirs.insert(canon)
    }

    fn wake_all(&self) {
        self.cvar.notify_all();
    }
}

fn run_duplicate_scan(
    roots: Vec<PathBuf>,
    filter: FileFilterSpec,
    include_empty: bool,
    worker_count: usize,
    state: Arc<DuplicateSharedState>,
    dir_queue_slot: Arc<Mutex<Option<Arc<DirQueue>>>>,
) {
    let mut valid_roots = Vec::new();
    for root in roots {
        if !root.is_dir() {
            continue;
        }
        if let Ok(canon) = fs::canonicalize(&root) {
            valid_roots.push((root, canon));
        }
    }

    if valid_roots.is_empty() {
        state.set_critical_error("No valid directories provided for duplicate scan".to_string());
        state.phase.store(PHASE_DONE, Ordering::Release);
        state.done.store(true, Ordering::Release);
        return;
    }

    // Stage 1: Parallel directory traversal + size grouping.
    state.phase.store(PHASE_SCANNING, Ordering::Release);
    let dir_queue = Arc::new(DirQueue::new(valid_roots));
    if let Ok(mut slot) = dir_queue_slot.lock() {
        *slot = Some(Arc::clone(&dir_queue));
    }
    let collected_files: Arc<Mutex<Vec<ScannedFile>>> = Arc::new(Mutex::new(Vec::new()));
    let filter_arc = Arc::new(filter);

    let mut scan_workers = Vec::with_capacity(worker_count);
    for _ in 0..worker_count {
        let q = Arc::clone(&dir_queue);
        let s = Arc::clone(&state);
        let out = Arc::clone(&collected_files);
        let flt = Arc::clone(&filter_arc);
        if let Ok(h) = thread::Builder::new()
            .name("duplicate_scan_worker".to_string())
            .spawn(move || {
                let mut local_files = Vec::new();
                while let Some((dir, canon_root)) = q.pop(&s.stop_requested) {
                    s.dirs_scanned.fetch_add(1, Ordering::Relaxed);
                    s.set_current_dir(path_basename(&dir));
                    let mut subdirs = Vec::new();
                    match fs::read_dir(&dir) {
                        Ok(entries) => {
                            for entry in entries.flatten() {
                                if s.is_stopped() {
                                    break;
                                }
                                let p = entry.path();
                                let Ok(ft) = entry.file_type() else {
                                    continue;
                                };
                                if ft.is_dir() {
                                    subdirs.push((p, canon_root.clone()));
                                } else if ft.is_file() {
                                    if let Ok(meta) = entry.metadata() {
                                        let size = meta.len();
                                        s.files_scanned.fetch_add(1, Ordering::Relaxed);
                                        s.bytes_scanned.fetch_add(size, Ordering::Relaxed);
                                        if !include_empty && size == 0 {
                                            continue;
                                        }
                                        let name = entry.file_name().to_string_lossy().into_owned();
                                        if !flt.matches(&name, size) {
                                            continue;
                                        }
                                        let modified_ms = meta
                                            .modified()
                                            .map(system_time_to_epoch_ms)
                                            .unwrap_or(0);
                                        local_files.push(ScannedFile {
                                            path: p,
                                            size,
                                            modified_ms,
                                        });
                                    }
                                } else if ft.is_symlink() {
                                    let Some(canon_target) =
                                        resolve_canonical_within_root(&canon_root, &p)
                                    else {
                                        continue;
                                    };
                                    if let Ok(meta) = fs::metadata(&p) {
                                        if meta.is_dir() {
                                            if q.mark_visited_symlink(canon_target) {
                                                subdirs.push((p, canon_root.clone()));
                                            }
                                        } else if meta.is_file() {
                                            let size = meta.len();
                                            s.files_scanned.fetch_add(1, Ordering::Relaxed);
                                            s.bytes_scanned.fetch_add(size, Ordering::Relaxed);
                                            if !include_empty && size == 0 {
                                                continue;
                                            }
                                            let name =
                                                entry.file_name().to_string_lossy().into_owned();
                                            if flt.matches(&name, size) {
                                                let modified_ms = meta
                                                    .modified()
                                                    .map(system_time_to_epoch_ms)
                                                    .unwrap_or(0);
                                                local_files.push(ScannedFile {
                                                    path: p,
                                                    size,
                                                    modified_ms,
                                                });
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Err(_) => {
                            s.errors.fetch_add(1, Ordering::Relaxed);
                        }
                    }
                    q.push_and_finish(subdirs);
                }
                if !local_files.is_empty() {
                    if let Ok(mut g) = out.lock() {
                        g.extend(local_files);
                    }
                }
            })
        {
            scan_workers.push(h);
        }
    }

    for w in scan_workers {
        let _ = w.join();
    }

    if state.is_stopped() {
        state.phase.store(PHASE_DONE, Ordering::Release);
        state.done.store(true, Ordering::Release);
        return;
    }

    // Deduplicate file paths across overlapping root inputs and bucket by exact size.
    let all_files = match collected_files.lock() {
        Ok(mut g) => std::mem::take(&mut *g),
        Err(p) => std::mem::take(&mut *p.into_inner()),
    };
    let mut seen_paths: HashSet<PathBuf> = HashSet::with_capacity(all_files.len());
    let mut by_size: HashMap<u64, Vec<ScannedFile>> = HashMap::new();
    for file in all_files {
        let canon_or_orig = fs::canonicalize(&file.path).unwrap_or_else(|_| file.path.clone());
        if !seen_paths.insert(canon_or_orig) {
            continue;
        }
        by_size.entry(file.size).or_default().push(file);
    }

    let size_candidates: Vec<ScannedFile> = by_size
        .into_values()
        .filter(|bucket| bucket.len() >= 2)
        .flatten()
        .collect();

    state
        .candidate_files
        .store(size_candidates.len() as u64, Ordering::Relaxed);

    if size_candidates.is_empty() {
        state.phase.store(PHASE_DONE, Ordering::Release);
        state.done.store(true, Ordering::Release);
        return;
    }

    // Stage 2: Parallel partial head+tail hash.
    state.phase.store(PHASE_PARTIAL_HASH, Ordering::Release);
    let partial_work = Arc::new(Mutex::new(VecDeque::from(size_candidates)));
    let partial_results: Arc<Mutex<PartialHashBuckets>> = Arc::new(Mutex::new(HashMap::new()));

    let mut partial_workers = Vec::with_capacity(worker_count);
    for _ in 0..worker_count {
        let q = Arc::clone(&partial_work);
        let out = Arc::clone(&partial_results);
        let s = Arc::clone(&state);
        if let Ok(h) = thread::Builder::new()
            .name("duplicate_partial_worker".to_string())
            .spawn(move || {
                let mut local_map: HashMap<(u64, u64), Vec<ScannedFile>> = HashMap::new();
                loop {
                    if s.is_stopped() {
                        break;
                    }
                    let next = match q.lock() {
                        Ok(mut g) => g.pop_front(),
                        Err(p) => p.into_inner().pop_front(),
                    };
                    let Some(file) = next else {
                        break;
                    };
                    match partial_head_tail_hash(&file.path, file.size, Some(&s.stop_requested)) {
                        Ok(ph) => {
                            local_map.entry((file.size, ph)).or_default().push(file);
                        }
                        Err(err) if err == "__STOPPED__" => break,
                        Err(_) => {
                            s.errors.fetch_add(1, Ordering::Relaxed);
                        }
                    }
                }
                if !local_map.is_empty() {
                    if let Ok(mut g) = out.lock() {
                        for (k, v) in local_map {
                            g.entry(k).or_default().extend(v);
                        }
                    }
                }
            })
        {
            partial_workers.push(h);
        }
    }

    for w in partial_workers {
        let _ = w.join();
    }

    if state.is_stopped() {
        state.phase.store(PHASE_DONE, Ordering::Release);
        state.done.store(true, Ordering::Release);
        return;
    }

    let full_candidates: Vec<ScannedFile> = {
        let map = match partial_results.lock() {
            Ok(mut g) => std::mem::take(&mut *g),
            Err(p) => std::mem::take(&mut *p.into_inner()),
        };
        map.into_values()
            .filter(|bucket| bucket.len() >= 2)
            .flatten()
            .collect()
    };

    if full_candidates.is_empty() {
        state.phase.store(PHASE_DONE, Ordering::Release);
        state.done.store(true, Ordering::Release);
        return;
    }

    // Stage 3: Parallel full SHA-256 verification.
    state.phase.store(PHASE_FULL_HASH, Ordering::Release);
    let full_work = Arc::new(Mutex::new(VecDeque::from(full_candidates)));
    let full_results: Arc<Mutex<FullHashBuckets>> = Arc::new(Mutex::new(HashMap::new()));

    let mut full_workers = Vec::with_capacity(worker_count);
    for _ in 0..worker_count {
        let q = Arc::clone(&full_work);
        let out = Arc::clone(&full_results);
        let s = Arc::clone(&state);
        if let Ok(h) = thread::Builder::new()
            .name("duplicate_sha256_worker".to_string())
            .spawn(move || {
                let mut local_map: HashMap<(u64, String), Vec<ScannedFile>> = HashMap::new();
                loop {
                    if s.is_stopped() {
                        break;
                    }
                    let next = match q.lock() {
                        Ok(mut g) => g.pop_front(),
                        Err(p) => p.into_inner().pop_front(),
                    };
                    let Some(file) = next else {
                        break;
                    };
                    s.set_current_dir(path_basename(&file.path));
                    match sha256_file(&file.path, Some(&s.stop_requested)) {
                        Ok(digest) => {
                            s.hashed_files.fetch_add(1, Ordering::Relaxed);
                            let hex = bytes_to_hex(&digest);
                            local_map.entry((file.size, hex)).or_default().push(file);
                        }
                        Err(err) if err == "__STOPPED__" => break,
                        Err(_) => {
                            s.errors.fetch_add(1, Ordering::Relaxed);
                        }
                    }
                }
                if !local_map.is_empty() {
                    if let Ok(mut g) = out.lock() {
                        for (k, v) in local_map {
                            g.entry(k).or_default().extend(v);
                        }
                    }
                }
            })
        {
            full_workers.push(h);
        }
    }

    for w in full_workers {
        let _ = w.join();
    }

    if !state.is_stopped() {
        let map = match full_results.lock() {
            Ok(mut g) => std::mem::take(&mut *g),
            Err(p) => std::mem::take(&mut *p.into_inner()),
        };
        let mut groups: Vec<DuplicateGroup> = map
            .into_iter()
            .filter(|(_, files)| files.len() >= 2)
            .map(|((size_bytes, sha256_hex), mut files)| {
                files.sort_by(|a, b| a.path.cmp(&b.path));
                let reclaimable_bytes = size_bytes.saturating_mul((files.len() - 1) as u64);
                DuplicateGroup {
                    sha256_hex,
                    size_bytes,
                    reclaimable_bytes,
                    files,
                }
            })
            .collect();

        groups.sort_by(|a, b| {
            b.reclaimable_bytes
                .cmp(&a.reclaimable_bytes)
                .then_with(|| a.sha256_hex.cmp(&b.sha256_hex))
        });

        let group_count = groups.len() as u64;
        let dup_file_count: u64 = groups.iter().map(|g| g.files.len() as u64).sum();
        let reclaimable: u64 = groups.iter().map(|g| g.reclaimable_bytes).sum();

        state
            .duplicate_group_count
            .store(group_count, Ordering::Relaxed);
        state
            .duplicate_file_count
            .store(dup_file_count, Ordering::Relaxed);
        state
            .reclaimable_bytes
            .store(reclaimable, Ordering::Relaxed);

        if let Ok(mut ui) = state.ui.lock() {
            ui.groups = groups;
            ui.current_dir_name.clear();
        }
    }

    state.phase.store(PHASE_DONE, Ordering::Release);
    state.done.store(true, Ordering::Release);
}

fn build_duplicate_poll_json(state: &DuplicateSharedState) -> String {
    let phase = state.phase.load(Ordering::Acquire);
    let files_scanned = state.files_scanned.load(Ordering::Relaxed);
    let dirs_scanned = state.dirs_scanned.load(Ordering::Relaxed);
    let candidate_files = state.candidate_files.load(Ordering::Relaxed);
    let hashed_files = state.hashed_files.load(Ordering::Relaxed);
    let bytes_scanned = state.bytes_scanned.load(Ordering::Relaxed);
    let duplicate_group_count = state.duplicate_group_count.load(Ordering::Relaxed);
    let duplicate_file_count = state.duplicate_file_count.load(Ordering::Relaxed);
    let reclaimable_bytes = state.reclaimable_bytes.load(Ordering::Relaxed);
    let errors = state.errors.load(Ordering::Relaxed);
    let is_done = state.done.load(Ordering::Acquire);

    let (current_dir_name, critical_error, groups) = match state.ui.lock() {
        Ok(mut ui) => {
            let emitted_groups = if is_done && !ui.groups_sent {
                ui.groups_sent = true;
                std::mem::take(&mut ui.groups)
            } else {
                Vec::new()
            };
            (
                ui.current_dir_name.clone(),
                ui.critical_error.take(),
                emitted_groups,
            )
        }
        Err(_) => (String::new(), None, Vec::new()),
    };

    let mut json = String::with_capacity(512 + groups.len() * 256);
    let _ = write!(
        json,
        "{{\"phase\":{phase},\"filesScanned\":{files_scanned},\"dirsScanned\":{dirs_scanned},\"candidateFiles\":{candidate_files},\"hashedFiles\":{hashed_files},\"bytesScanned\":{bytes_scanned},\"duplicateGroupCount\":{duplicate_group_count},\"duplicateFileCount\":{duplicate_file_count},\"reclaimableBytes\":{reclaimable_bytes},\"errors\":{errors},\"currentDirName\":"
    );
    push_json_escaped(&mut json, &current_dir_name);
    let _ = write!(json, ",\"isDone\":{is_done},\"criticalError\":");
    match critical_error {
        Some(ref c) => push_json_escaped(&mut json, c),
        None => json.push_str("null"),
    }
    json.push_str(",\"groups\":[");
    for (g_idx, grp) in groups.iter().enumerate() {
        if g_idx > 0 {
            json.push(',');
        }
        json.push_str("{\"sha256\":");
        push_json_escaped(&mut json, &grp.sha256_hex);
        let _ = write!(
            json,
            ",\"sizeBytes\":{},\"reclaimableBytes\":{},\"files\":[",
            grp.size_bytes, grp.reclaimable_bytes
        );
        for (f_idx, f) in grp.files.iter().enumerate() {
            if f_idx > 0 {
                json.push(',');
            }
            json.push_str("{\"path\":");
            push_json_escaped(&mut json, &f.path.to_string_lossy());
            let _ = write!(json, ",\"modifiedMs\":{}}}", f.modified_ms);
        }
        json.push_str("]}");
    }
    json.push_str("]}");
    json
}

/// Starts an asynchronous native duplicate-file scan across one or more newline-separated roots.
///
/// # Safety
/// `cfg` must be null or point to a valid `DuplicateConfigC`.
#[no_mangle]
pub unsafe extern "C" fn duplicate_engine_start(cfg: *const DuplicateConfigC) -> *mut DuplicateJob {
    let res = catch_unwind(AssertUnwindSafe(|| {
        if cfg.is_null() {
            return std::ptr::null_mut();
        }
        let raw = &*cfg;
        let roots_raw = c_str_to_string(raw.roots_serialized).unwrap_or_default();
        let roots: Vec<PathBuf> = roots_raw
            .lines()
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(PathBuf::from)
            .collect();
        if roots.is_empty() {
            return std::ptr::null_mut();
        }

        let inc = c_str_to_string(raw.include_patterns);
        let exc = c_str_to_string(raw.exclude_patterns);
        let mask = if raw.include_mask == 0 {
            CAT_ALL
        } else {
            raw.include_mask
        };
        let filter = FileFilterSpec::from_raw(
            raw.min_size_bytes,
            raw.max_size_bytes,
            inc.as_deref(),
            exc.as_deref(),
            mask,
        );
        let include_empty = raw.include_empty_files != 0;
        let workers = if raw.worker_count == 0 {
            io_worker_count()
        } else {
            (raw.worker_count as usize).clamp(1, 32)
        };

        let state = Arc::new(DuplicateSharedState::new());
        let dir_queue_slot: Arc<Mutex<Option<Arc<DirQueue>>>> = Arc::new(Mutex::new(None));
        let worker_state = Arc::clone(&state);
        let worker_slot = Arc::clone(&dir_queue_slot);
        let handle = thread::Builder::new()
            .name("duplicate_engine_coordinator".to_string())
            .spawn(move || {
                let panic_state = Arc::clone(&worker_state);
                let run_res = catch_unwind(AssertUnwindSafe(|| {
                    run_duplicate_scan(
                        roots,
                        filter,
                        include_empty,
                        workers,
                        worker_state,
                        worker_slot,
                    );
                }));
                if run_res.is_err() {
                    panic_state.set_critical_error("Duplicate scan worker panicked".to_string());
                    panic_state.phase.store(PHASE_DONE, Ordering::Release);
                    panic_state.done.store(true, Ordering::Release);
                }
            })
            .ok();

        match handle {
            Some(h) => Box::into_raw(Box::new(DuplicateJob {
                state,
                dir_queue: dir_queue_slot,
                handle: Some(h),
            })),
            None => std::ptr::null_mut(),
        }
    }));
    res.unwrap_or(std::ptr::null_mut())
}

/// Polls duplicate scan state and returns JSON (caller must free via `transfer_engine_free_string`).
///
/// # Safety
/// `job` must be null or a valid live `DuplicateJob` pointer.
#[no_mangle]
pub unsafe extern "C" fn duplicate_engine_poll(job: *mut DuplicateJob) -> *mut c_char {
    let res = catch_unwind(AssertUnwindSafe(|| {
        if job.is_null() {
            return std::ptr::null_mut();
        }
        let j = &*job;
        let json = build_duplicate_poll_json(&j.state);
        CString::new(json)
            .map(CString::into_raw)
            .unwrap_or(std::ptr::null_mut())
    }));
    res.unwrap_or(std::ptr::null_mut())
}

/// Requests cancellation of a running duplicate scan.
///
/// # Safety
/// `job` must be null or a valid live `DuplicateJob` pointer.
#[no_mangle]
pub unsafe extern "C" fn duplicate_engine_stop(job: *mut DuplicateJob) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if !job.is_null() {
            let j = &*job;
            j.state.stop_requested.store(true, Ordering::Release);
            if let Ok(slot) = j.dir_queue.lock() {
                if let Some(ref q) = *slot {
                    q.wake_all();
                }
            }
        }
    }));
}

/// Destroys a duplicate scan job handle without blocking the UI thread.
///
/// # Safety
/// `job` must be null or a live pointer returned by `duplicate_engine_start`.
#[no_mangle]
pub unsafe extern "C" fn duplicate_engine_destroy(job: *mut DuplicateJob) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if !job.is_null() {
            let mut boxed = Box::from_raw(job);
            boxed.state.stop_requested.store(true, Ordering::Release);
            if let Ok(slot) = boxed.dir_queue.lock() {
                if let Some(ref q) = *slot {
                    q.wake_all();
                }
            }
            if let Some(h) = boxed.handle.take() {
                finish_handle_nonblocking(h);
            }
        }
    }));
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{Duration, SystemTime, UNIX_EPOCH};

    fn make_temp_dir(name: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let dir = std::env::temp_dir().join(format!("fu_dup_{name}_{nanos}"));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn duplicate_scanner_finds_exact_sha256_groups_and_ignores_same_size_diffs() {
        let root = make_temp_dir("exact");
        let sub = root.join("sub");
        fs::create_dir_all(&sub).unwrap();

        let payload_a = vec![b'A'; 12_000];
        let mut payload_same_size_diff = vec![b'A'; 12_000];
        payload_same_size_diff[6000] = b'Z'; // middle byte differs -> passes stage 2, caught by stage 3 SHA-256

        fs::write(root.join("dup1.bin"), &payload_a).unwrap();
        fs::write(sub.join("dup2.bin"), &payload_a).unwrap();
        fs::write(root.join("same_size_diff.bin"), &payload_same_size_diff).unwrap();
        fs::write(root.join("unique.txt"), b"unique file").unwrap();

        let roots_c = CString::new(root.to_string_lossy().as_ref()).unwrap();
        let cfg = DuplicateConfigC {
            roots_serialized: roots_c.as_ptr(),
            min_size_bytes: 0,
            max_size_bytes: 0,
            include_patterns: std::ptr::null(),
            exclude_patterns: std::ptr::null(),
            include_mask: CAT_ALL,
            include_empty_files: 0,
            worker_count: 4,
        };

        unsafe {
            let job = duplicate_engine_start(&cfg);
            assert!(!job.is_null());

            let mut final_json = String::new();
            for _ in 0..200 {
                let ptr = duplicate_engine_poll(job);
                assert!(!ptr.is_null());
                let text = CString::from_raw(ptr).into_string().unwrap();
                if text.contains("\"isDone\":true") {
                    final_json = text;
                    break;
                }
                thread::sleep(Duration::from_millis(10));
            }
            duplicate_engine_destroy(job);

            assert!(final_json.contains("\"duplicateGroupCount\":1"), "{final_json}");
            assert!(final_json.contains("\"duplicateFileCount\":2"), "{final_json}");
            assert!(final_json.contains("\"reclaimableBytes\":12000"), "{final_json}");
            assert!(final_json.contains("dup1.bin"), "{final_json}");
            assert!(final_json.contains("dup2.bin"), "{final_json}");
            assert!(!final_json.contains("same_size_diff.bin"), "{final_json}");
        }

        let _ = fs::remove_dir_all(root);
    }
}

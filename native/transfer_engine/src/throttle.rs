// Gene - Dec, 28, 2026: Token-bucket bandwidth limiter, conflict policy resolution, and chunked verified copy/move helpers.

use std::fs::{self, File, OpenOptions};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicI32, AtomicU64, Ordering};
use std::sync::Mutex;
use std::thread;
use std::time::{Duration, Instant, SystemTime};

use crate::common::{
    append_part_extension, clear_readonly_if_needed, fast_copy_to_part_and_swap, MoveOutcome,
};
use crate::hash::{verify_digest_matches_file, StreamingHasher, VerifyMode};

const CHUNK_COPY_BUF_SIZE: usize = 256 * 1024;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ConflictPolicy {
    Skip = 0,
    Overwrite = 1,
    KeepNewer = 2,
    KeepLarger = 3,
    AutoRename = 4,
}

impl ConflictPolicy {
    pub fn from_u8(raw: u8) -> Self {
        match raw {
            1 => Self::Overwrite,
            2 => Self::KeepNewer,
            3 => Self::KeepLarger,
            4 => Self::AutoRename,
            _ => Self::Skip,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ConflictResolution {
    Skip,
    WriteTo {
        dest_path: PathBuf,
        allow_overwrite: bool,
    },
}

/// Evaluates how an incoming file should handle an existing destination file.
pub fn resolve_conflict(
    src_len: u64,
    src_mtime: Option<SystemTime>,
    dest_file: &Path,
    policy: ConflictPolicy,
) -> ConflictResolution {
    let dest_meta = match fs::symlink_metadata(dest_file) {
        Ok(meta) => meta,
        Err(_) => {
            return ConflictResolution::WriteTo {
                dest_path: dest_file.to_path_buf(),
                allow_overwrite: policy == ConflictPolicy::Overwrite,
            };
        }
    };

    match policy {
        ConflictPolicy::Skip => ConflictResolution::Skip,
        ConflictPolicy::Overwrite => ConflictResolution::WriteTo {
            dest_path: dest_file.to_path_buf(),
            allow_overwrite: true,
        },
        ConflictPolicy::KeepNewer => {
            let dest_mtime = dest_meta.modified().ok();
            match (src_mtime, dest_mtime) {
                (Some(s), Some(d)) if s > d => ConflictResolution::WriteTo {
                    dest_path: dest_file.to_path_buf(),
                    allow_overwrite: true,
                },
                _ => ConflictResolution::Skip,
            }
        }
        ConflictPolicy::KeepLarger => {
            if src_len > dest_meta.len() {
                ConflictResolution::WriteTo {
                    dest_path: dest_file.to_path_buf(),
                    allow_overwrite: true,
                }
            } else {
                ConflictResolution::Skip
            }
        }
        ConflictPolicy::AutoRename => {
            let renamed = find_non_conflicting_path(dest_file);
            ConflictResolution::WriteTo {
                dest_path: renamed,
                allow_overwrite: false,
            }
        }
    }
}

pub fn find_non_conflicting_path(dest_file: &Path) -> PathBuf {
    let parent = dest_file.parent().unwrap_or_else(|| Path::new(""));
    let stem = dest_file
        .file_stem()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_else(|| "file".to_string());
    let ext = dest_file
        .extension()
        .map(|e| format!(".{}", e.to_string_lossy()))
        .unwrap_or_default();

    for idx in 1u32..=10_000 {
        let candidate = parent.join(format!("{stem} ({idx}){ext}"));
        if fs::symlink_metadata(&candidate).is_err() {
            return candidate;
        }
    }
    parent.join(format!("{stem}_copy{ext}"))
}

struct BucketState {
    tokens: f64,
    last_refill: Instant,
}

/// Shared atomic-friendly token-bucket bandwidth limiter across worker threads.
pub struct BandwidthLimiter {
    max_bytes_per_sec: u64,
    burst_bytes: f64,
    state: Mutex<BucketState>,
}

impl BandwidthLimiter {
    pub fn new(max_bytes_per_sec: u64) -> Self {
        let burst = if max_bytes_per_sec == 0 {
            0.0
        } else {
            (max_bytes_per_sec as f64 * 0.25).max(65_536.0)
        };
        Self {
            max_bytes_per_sec,
            burst_bytes: burst,
            state: Mutex::new(BucketState {
                tokens: burst,
                last_refill: Instant::now(),
            }),
        }
    }

    pub fn is_limited(&self) -> bool {
        self.max_bytes_per_sec > 0
    }

    pub fn acquire(&self, bytes: u64, stop_requested: &AtomicBool) -> bool {
        if self.max_bytes_per_sec == 0 || bytes == 0 {
            return !stop_requested.load(Ordering::Acquire);
        }

        let mut remaining = bytes as f64;
        let rate = self.max_bytes_per_sec as f64;

        while remaining > 0.0 {
            if stop_requested.load(Ordering::Acquire) {
                return false;
            }
            let wait_dur = {
                let mut guard = match self.state.lock() {
                    Ok(g) => g,
                    Err(p) => p.into_inner(),
                };
                let now = Instant::now();
                let elapsed = now.duration_since(guard.last_refill).as_secs_f64();
                guard.last_refill = now;
                guard.tokens = (guard.tokens + elapsed * rate).min(self.burst_bytes);

                if guard.tokens >= remaining {
                    guard.tokens -= remaining;
                    remaining = 0.0;
                    Duration::ZERO
                } else if guard.tokens > 0.0 {
                    remaining -= guard.tokens;
                    guard.tokens = 0.0;
                    let needed_secs = (remaining / rate).min(0.025);
                    Duration::from_secs_f64(needed_secs.max(0.002))
                } else {
                    let needed_secs = (remaining / rate).min(0.025);
                    Duration::from_secs_f64(needed_secs.max(0.002))
                }
            };

            if !wait_dur.is_zero() {
                thread::sleep(wait_dur);
            }
        }
        !stop_requested.load(Ordering::Acquire)
    }
}

fn remove_temp_force(path: &Path) {
    if fs::remove_file(path).is_err() {
        clear_readonly_if_needed(path);
        let _ = fs::remove_file(path);
    }
}

/// Copies `src_file` to `dest_file` with optional chunked bandwidth limiting, live byte progress,
/// pause awareness, and post-copy hash verification.
#[allow(clippy::too_many_arguments)]
pub fn copy_to_part_and_swap_v2<F>(
    src_file: &Path,
    dest_file: &Path,
    src_len: u64,
    modified: Option<SystemTime>,
    stop_requested: &AtomicBool,
    cancel_flag: &AtomicI32,
    allow_overwrite: bool,
    verify_mode: VerifyMode,
    limiter: Option<&BandwidthLimiter>,
    bytes_counter: &AtomicU64,
    wait_if_paused: F,
) -> Result<u64, String>
where
    F: Fn() -> bool,
{
    let throttled = limiter.is_some_and(BandwidthLimiter::is_limited);
    let needs_hash = matches!(verify_mode, VerifyMode::FastHash64 | VerifyMode::Sha256);

    // Fast path: keep OS kernel offload (CopyFileExW / fcopyfile) when unthrottled and no hash is needed.
    if !throttled && !needs_hash && src_len <= 16 * 1024 * 1024 {
        fast_copy_to_part_and_swap(
            src_file,
            dest_file,
            modified,
            stop_requested,
            cancel_flag,
            allow_overwrite,
        )?;
        if verify_mode == VerifyMode::SizeOnly {
            let dst_len = fs::metadata(dest_file)
                .map_err(|e| format!("stat dest for size verify: {e}"))?
                .len();
            if dst_len != src_len {
                return Err(format!(
                    "Size verification failed (expected {src_len}, got {dst_len})"
                ));
            }
        }
        bytes_counter.fetch_add(src_len, Ordering::Relaxed);
        return Ok(src_len);
    }

    if stop_requested.load(Ordering::Acquire) {
        return Err("__STOPPED__".to_string());
    }

    let temp_path = append_part_extension(dest_file);
    if fs::symlink_metadata(&temp_path).is_ok() {
        remove_temp_force(&temp_path);
    }

    let res: Result<u64, String> = (|| {
        let mut reader = File::open(src_file).map_err(|e| format!("open source: {e}"))?;
        let mut writer = OpenOptions::new()
            .write(true)
            .create(true)
            .truncate(true)
            .open(&temp_path)
            .map_err(|e| format!("create temp file: {e}"))?;

        let mut hasher = StreamingHasher::for_mode(verify_mode);
        let mut buf = vec![0u8; CHUNK_COPY_BUF_SIZE];
        let mut total_copied: u64 = 0;

        loop {
            if !wait_if_paused() || stop_requested.load(Ordering::Acquire) {
                return Err("__STOPPED__".to_string());
            }
            let n = reader
                .read(&mut buf)
                .map_err(|e| format!("read source chunk: {e}"))?;
            if n == 0 {
                break;
            }
            if let Some(lim) = limiter {
                if !lim.acquire(n as u64, stop_requested) {
                    return Err("__STOPPED__".to_string());
                }
            }
            writer
                .write_all(&buf[..n])
                .map_err(|e| format!("write temp chunk: {e}"))?;
            hasher.update(&buf[..n]);
            total_copied = total_copied.saturating_add(n as u64);
            bytes_counter.fetch_add(n as u64, Ordering::Relaxed);
        }

        writer.flush().map_err(|e| format!("flush temp file: {e}"))?;
        if let Some(mtime) = modified {
            let _ = writer.set_modified(mtime);
        }
        drop(writer);

        if total_copied != src_len {
            if let Ok(actual_src_meta) = fs::metadata(src_file) {
                if total_copied != actual_src_meta.len() {
                    return Err(format!(
                        "Incomplete copy ({total_copied} of {} bytes)",
                        actual_src_meta.len()
                    ));
                }
            }
        }

        if needs_hash {
            let digest = hasher.finalize();
            verify_digest_matches_file(&temp_path, &digest, Some(stop_requested))?;
        }

        if !allow_overwrite && fs::symlink_metadata(dest_file).is_ok() {
            return Err("__EXISTS__".to_string());
        }

        if allow_overwrite && fs::symlink_metadata(dest_file).is_ok() {
            clear_readonly_if_needed(dest_file);
        }

        fs::rename(&temp_path, dest_file).or_else(|first_err| {
            if allow_overwrite {
                clear_readonly_if_needed(dest_file);
                let _ = fs::remove_file(dest_file);
                fs::rename(&temp_path, dest_file)
                    .map_err(|e| format!("replace dest file: {e}"))
            } else {
                Err(format!("rename temp to dest: {first_err}"))
            }
        })?;

        Ok(total_copied)
    })();

    if res.is_err() {
        remove_temp_force(&temp_path);
    }

    res
}

/// Moves `src_file` to `dest_file` honoring conflict policy, bandwidth cap, and optional hash verify.
#[allow(clippy::too_many_arguments)]
pub fn move_file_v2<F>(
    src_file: &Path,
    dest_file: &Path,
    src_len: u64,
    modified: Option<SystemTime>,
    stop_requested: &AtomicBool,
    cancel_flag: &AtomicI32,
    allow_overwrite: bool,
    verify_mode: VerifyMode,
    limiter: Option<&BandwidthLimiter>,
    bytes_counter: &AtomicU64,
    wait_if_paused: F,
) -> Result<MoveOutcome, String>
where
    F: Fn() -> bool,
{
    if stop_requested.load(Ordering::Acquire) {
        return Err("__STOPPED__".to_string());
    }

    let throttled = limiter.is_some_and(BandwidthLimiter::is_limited);
    let needs_hash = matches!(verify_mode, VerifyMode::FastHash64 | VerifyMode::Sha256);

    // Same-volume atomic rename is safe when no hash check or rate limit forces a read-copy.
    if !throttled && !needs_hash {
        if !allow_overwrite && fs::symlink_metadata(dest_file).is_ok() {
            return Err("__EXISTS__".to_string());
        }
        if allow_overwrite && fs::symlink_metadata(dest_file).is_ok() {
            clear_readonly_if_needed(dest_file);
            #[cfg(windows)]
            {
                let _ = fs::remove_file(dest_file);
            }
        }
        if fs::rename(src_file, dest_file).is_ok() {
            bytes_counter.fetch_add(src_len, Ordering::Relaxed);
            return Ok(MoveOutcome::Moved);
        }
    }

    copy_to_part_and_swap_v2(
        src_file,
        dest_file,
        src_len,
        modified.or_else(|| fs::metadata(src_file).and_then(|m| m.modified()).ok()),
        stop_requested,
        cancel_flag,
        allow_overwrite,
        verify_mode,
        limiter,
        bytes_counter,
        wait_if_paused,
    )?;

    if fs::remove_file(src_file).is_err() {
        clear_readonly_if_needed(src_file);
        if let Err(del_err) = fs::remove_file(src_file) {
            return Ok(MoveOutcome::CopiedSourceDeleteFailed(del_err.to_string()));
        }
    }

    Ok(MoveOutcome::Moved)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::UNIX_EPOCH;

    fn make_temp_dir(name: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let dir = std::env::temp_dir().join(format!("fu_throttle_{name}_{nanos}"));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn conflict_policies_resolve_correctly() {
        let dir = make_temp_dir("conflicts");
        let existing = dir.join("doc.txt");
        fs::write(&existing, b"12345").unwrap();

        let t_old = UNIX_EPOCH + Duration::from_secs(1_700_000_000);
        let t_new = UNIX_EPOCH + Duration::from_secs(1_700_010_000);
        let f = OpenOptions::new().write(true).open(&existing).unwrap();
        f.set_modified(t_old).unwrap();
        drop(f);

        assert_eq!(
            resolve_conflict(10, Some(t_new), &existing, ConflictPolicy::Skip),
            ConflictResolution::Skip
        );
        assert_eq!(
            resolve_conflict(10, Some(t_new), &existing, ConflictPolicy::Overwrite),
            ConflictResolution::WriteTo {
                dest_path: existing.clone(),
                allow_overwrite: true
            }
        );
        assert_eq!(
            resolve_conflict(3, Some(t_new), &existing, ConflictPolicy::KeepNewer),
            ConflictResolution::WriteTo {
                dest_path: existing.clone(),
                allow_overwrite: true
            }
        );
        assert_eq!(
            resolve_conflict(3, Some(t_old), &existing, ConflictPolicy::KeepNewer),
            ConflictResolution::Skip
        );
        assert_eq!(
            resolve_conflict(10, Some(t_old), &existing, ConflictPolicy::KeepLarger),
            ConflictResolution::WriteTo {
                dest_path: existing.clone(),
                allow_overwrite: true
            }
        );
        assert_eq!(
            resolve_conflict(3, Some(t_old), &existing, ConflictPolicy::KeepLarger),
            ConflictResolution::Skip
        );
        assert_eq!(
            resolve_conflict(5, Some(t_old), &existing, ConflictPolicy::AutoRename),
            ConflictResolution::WriteTo {
                dest_path: dir.join("doc (1).txt"),
                allow_overwrite: false
            }
        );

        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn chunked_copy_with_sha256_and_throttle_copies_accurately() {
        let dir = make_temp_dir("verified_copy");
        let src = dir.join("src.bin");
        let dst = dir.join("dst.bin");
        let payload = vec![0xABu8; 200_000];
        fs::write(&src, &payload).unwrap();

        let stop = AtomicBool::new(false);
        let cancel = AtomicI32::new(0);
        let bytes = AtomicU64::new(0);
        let limiter = BandwidthLimiter::new(2_000_000); // 2 MB/s cap

        let copied = copy_to_part_and_swap_v2(
            &src,
            &dst,
            payload.len() as u64,
            None,
            &stop,
            &cancel,
            false,
            VerifyMode::Sha256,
            Some(&limiter),
            &bytes,
            || true,
        )
        .unwrap();

        assert_eq!(copied, payload.len() as u64);
        assert_eq!(bytes.load(Ordering::Relaxed), payload.len() as u64);
        assert_eq!(fs::read(&dst).unwrap(), payload);

        let _ = fs::remove_dir_all(dir);
    }
}

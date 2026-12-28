// Gene - Dec, 28, 2026: Safe Delete quarantine staging, JSON manifest persistence, and restore/purge helpers.

use std::ffi::CString;
use std::fmt::Write as _;
use std::fs;
use std::os::raw::c_char;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicI32};
use std::time::SystemTime;

use crate::common::{
    c_str_to_string, clear_readonly_if_needed, fast_move_no_overwrite, path_basename,
    push_json_escaped, system_time_to_epoch_ms, MoveOutcome,
};
use crate::throttle::find_non_conflicting_path;

#[derive(Debug, Clone)]
pub struct QuarantineEntry {
    pub original_path: String,
    pub quarantined_path: String,
    pub size_bytes: u64,
    pub deleted_at_ms: i64,
}

#[derive(Debug, Clone, Default)]
pub struct QuarantineActionReport {
    pub processed: u64,
    pub skipped: u64,
    pub errors: u64,
    pub bytes_affected: u64,
    pub error_logs: Vec<String>,
}

impl QuarantineActionReport {
    pub fn to_json(&self) -> String {
        let mut out = String::with_capacity(256 + self.error_logs.len() * 64);
        let _ = write!(
            out,
            "{{\"processed\":{},\"skipped\":{},\"errors\":{},\"bytesAffected\":{},\"errorLogs\":[",
            self.processed, self.skipped, self.errors, self.bytes_affected
        );
        for (i, line) in self.error_logs.iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            push_json_escaped(&mut out, line);
        }
        out.push_str("]}");
        out
    }
}

/// Moves a matched file into `quarantine_run_dir` preserving its relative path under `target_root`.
pub fn move_file_to_quarantine(
    src_file: &Path,
    target_root: &Path,
    quarantine_run_dir: &Path,
    size_bytes: u64,
    modified: Option<SystemTime>,
    stop_requested: &AtomicBool,
    cancel_flag: &AtomicI32,
) -> Result<QuarantineEntry, String> {
    let rel = src_file
        .strip_prefix(target_root)
        .map(Path::to_path_buf)
        .unwrap_or_else(|_| PathBuf::from(path_basename(src_file)));

    let mut dst = quarantine_run_dir.join(rel);
    if let Some(parent) = dst.parent() {
        fs::create_dir_all(parent)
            .map_err(|e| format!("create quarantine folder {}: {e}", parent.display()))?;
    }
    if fs::symlink_metadata(&dst).is_ok() {
        dst = find_non_conflicting_path(&dst);
    }

    match fast_move_no_overwrite(src_file, &dst, modified, stop_requested, cancel_flag)? {
        MoveOutcome::Moved => {}
        MoveOutcome::CopiedSourceDeleteFailed(err) => {
            return Err(format!("quarantined copy kept but source delete failed: {err}"));
        }
    }

    Ok(QuarantineEntry {
        original_path: src_file.to_string_lossy().into_owned(),
        quarantined_path: dst.to_string_lossy().into_owned(),
        size_bytes,
        deleted_at_ms: system_time_to_epoch_ms(SystemTime::now()),
    })
}

/// Writes `manifest.json` inside `quarantine_run_dir` atomically via `.tmp` swap.
pub fn write_quarantine_manifest(
    quarantine_run_dir: &Path,
    run_id: &str,
    target_root: &Path,
    entries: &[QuarantineEntry],
) -> Result<PathBuf, String> {
    fs::create_dir_all(quarantine_run_dir)
        .map_err(|e| format!("create quarantine dir: {e}"))?;

    let created_at_ms = system_time_to_epoch_ms(SystemTime::now());
    let total_bytes: u64 = entries.iter().map(|e| e.size_bytes).sum();

    let mut json = String::with_capacity(256 + entries.len() * 192);
    json.push_str("{\"version\":1,\"runId\":");
    push_json_escaped(&mut json, run_id);
    json.push_str(",\"targetRoot\":");
    push_json_escaped(&mut json, &target_root.to_string_lossy());
    let _ = write!(
        json,
        ",\"createdAtMs\":{created_at_ms},\"totalBytes\":{total_bytes},\"entryCount\":{},\"entries\":[",
        entries.len()
    );
    for (idx, entry) in entries.iter().enumerate() {
        if idx > 0 {
            json.push(',');
        }
        json.push_str("{\"originalPath\":");
        push_json_escaped(&mut json, &entry.original_path);
        json.push_str(",\"quarantinedPath\":");
        push_json_escaped(&mut json, &entry.quarantined_path);
        let _ = write!(
            json,
            ",\"sizeBytes\":{},\"deletedAtMs\":{}}}",
            entry.size_bytes, entry.deleted_at_ms
        );
    }
    json.push_str("]}");

    let manifest_path = quarantine_run_dir.join("manifest.json");
    let tmp_path = quarantine_run_dir.join("manifest.json.tmp");
    fs::write(&tmp_path, json.as_bytes()).map_err(|e| format!("write quarantine manifest: {e}"))?;
    fs::rename(&tmp_path, &manifest_path)
        .map_err(|e| format!("commit quarantine manifest: {e}"))?;
    Ok(manifest_path)
}

fn parse_json_string_at(bytes: &[u8], start: usize) -> Option<(String, usize)> {
    if start >= bytes.len() || bytes[start] != b'"' {
        return None;
    }
    let mut out = String::new();
    let mut i = start + 1;
    while i < bytes.len() {
        match bytes[i] {
            b'"' => return Some((out, i + 1)),
            b'\\' => {
                i += 1;
                if i >= bytes.len() {
                    return None;
                }
                match bytes[i] {
                    b'"' => out.push('"'),
                    b'\\' => out.push('\\'),
                    b'/' => out.push('/'),
                    b'n' => out.push('\n'),
                    b'r' => out.push('\r'),
                    b't' => out.push('\t'),
                    b'u' if i + 4 < bytes.len() => {
                        let hex = std::str::from_utf8(&bytes[i + 1..i + 5]).ok()?;
                        if let Ok(code) = u32::from_str_radix(hex, 16) {
                            if let Some(ch) = char::from_u32(code) {
                                out.push(ch);
                            }
                        }
                        i += 4;
                    }
                    other => out.push(other as char),
                }
                i += 1;
            }
            _ => {
                let s = std::str::from_utf8(&bytes[i..]).ok()?;
                let ch = s.chars().next()?;
                out.push(ch);
                i += ch.len_utf8();
            }
        }
    }
    None
}

fn extract_manifest_entries(raw: &str) -> Vec<(String, String)> {
    let mut pairs = Vec::new();
    let bytes = raw.as_bytes();
    let mut pos = 0;

    while let Some(rel_orig) = raw[pos..].find("\"originalPath\":") {
        let orig_key_end = pos + rel_orig + "\"originalPath\":".len();
        let Some(orig_quote) = raw[orig_key_end..].find('"') else {
            break;
        };
        let Some((orig_path, after_orig)) = parse_json_string_at(bytes, orig_key_end + orig_quote)
        else {
            break;
        };

        let Some(rel_quar) = raw[after_orig..].find("\"quarantinedPath\":") else {
            break;
        };
        let quar_key_end = after_orig + rel_quar + "\"quarantinedPath\":".len();
        let Some(quar_quote) = raw[quar_key_end..].find('"') else {
            break;
        };
        let Some((quar_path, after_quar)) = parse_json_string_at(bytes, quar_key_end + quar_quote)
        else {
            break;
        };

        pairs.push((orig_path, quar_path));
        pos = after_quar;
    }

    pairs
}

/// Restores all quarantined files referenced by `manifest_path` back to their original paths.
pub fn restore_quarantine_run(manifest_path: &Path, overwrite: bool) -> QuarantineActionReport {
    let mut report = QuarantineActionReport::default();
    let content = match fs::read_to_string(manifest_path) {
        Ok(c) => c,
        Err(e) => {
            report.errors += 1;
            report
                .error_logs
                .push(format!("Failed to read manifest {}: {e}", manifest_path.display()));
            return report;
        }
    };

    let entries = extract_manifest_entries(&content);
    let stop = AtomicBool::new(false);
    let cancel = AtomicI32::new(0);

    for (orig_str, quar_str) in &entries {
        let orig = PathBuf::from(orig_str);
        let quar = PathBuf::from(quar_str);

        if !quar.exists() {
            report.skipped += 1;
            continue;
        }

        if orig.exists() {
            if !overwrite {
                report.skipped += 1;
                continue;
            }
            clear_readonly_if_needed(&orig);
            if let Err(e) = fs::remove_file(&orig) {
                report.errors += 1;
                report
                    .error_logs
                    .push(format!("Cannot replace {}: {e}", orig.display()));
                continue;
            }
        }

        if let Some(parent) = orig.parent() {
            if let Err(e) = fs::create_dir_all(parent) {
                report.errors += 1;
                report
                    .error_logs
                    .push(format!("Cannot create folder {}: {e}", parent.display()));
                continue;
            }
        }

        let size_bytes = fs::metadata(&quar).map(|m| m.len()).unwrap_or(0);
        match fast_move_no_overwrite(&quar, &orig, None, &stop, &cancel) {
            Ok(MoveOutcome::Moved) => {
                report.processed += 1;
                report.bytes_affected = report.bytes_affected.saturating_add(size_bytes);
            }
            Ok(MoveOutcome::CopiedSourceDeleteFailed(err)) => {
                report.processed += 1;
                report.bytes_affected = report.bytes_affected.saturating_add(size_bytes);
                report
                    .error_logs
                    .push(format!("Restored {} but quarantine cleanup failed: {err}", orig.display()));
            }
            Err(err) => {
                report.errors += 1;
                report
                    .error_logs
                    .push(format!("Failed to restore {}: {err}", orig.display()));
            }
        }
    }

    // If every entry was restored with zero skips/errors, remove the now-empty quarantine run folder.
    if report.errors == 0 && report.skipped == 0 {
        if let Some(run_dir) = manifest_path.parent() {
            let _ = fs::remove_dir_all(run_dir);
        }
    }

    report
}

/// Permanently purges a quarantined run folder after verifying it contains a `manifest.json`.
pub fn purge_quarantine_run(run_dir: &Path) -> QuarantineActionReport {
    let mut report = QuarantineActionReport::default();
    let manifest = run_dir.join("manifest.json");
    if !manifest.is_file() {
        report.errors += 1;
        report.error_logs.push(format!(
            "Refusing to purge {}: manifest.json not found",
            run_dir.display()
        ));
        return report;
    }

    let mut stack = vec![run_dir.to_path_buf()];
    let mut files = Vec::new();
    let mut dirs = Vec::new();
    while let Some(cur) = stack.pop() {
        dirs.push(cur.clone());
        if let Ok(entries) = fs::read_dir(&cur) {
            for entry in entries.flatten() {
                let p = entry.path();
                if let Ok(ft) = entry.file_type() {
                    if ft.is_dir() && !ft.is_symlink() {
                        stack.push(p);
                    } else {
                        files.push(p);
                    }
                }
            }
        }
    }

    for f in files {
        let size = fs::metadata(&f).map(|m| m.len()).unwrap_or(0);
        if fs::remove_file(&f).is_err() {
            clear_readonly_if_needed(&f);
            if let Err(e) = fs::remove_file(&f) {
                report.errors += 1;
                report
                    .error_logs
                    .push(format!("Failed to purge {}: {e}", f.display()));
                continue;
            }
        }
        if f != manifest {
            report.processed += 1;
            report.bytes_affected = report.bytes_affected.saturating_add(size);
        }
    }

    dirs.sort_unstable_by_key(|p| std::cmp::Reverse(p.components().count()));
    for d in dirs {
        if let Err(e) = fs::remove_dir(&d) {
            if d.exists() {
                report.errors += 1;
                report
                    .error_logs
                    .push(format!("Failed to remove dir {}: {e}", d.display()));
            }
        }
    }

    report
}

/// Restores a quarantined Delete run from its `manifest.json`.
/// Caller must free the returned JSON pointer via `transfer_engine_free_string`.
///
/// # Safety
/// `manifest_path` must be null or point to a valid NUL-terminated UTF-8 string.
#[no_mangle]
pub unsafe extern "C" fn quarantine_restore_run(
    manifest_path: *const c_char,
    overwrite: u8,
) -> *mut c_char {
    let res = catch_unwind(AssertUnwindSafe(|| {
        let Some(path_str) = c_str_to_string(manifest_path) else {
            return std::ptr::null_mut();
        };
        let report = restore_quarantine_run(Path::new(&path_str), overwrite != 0);
        CString::new(report.to_json())
            .map(CString::into_raw)
            .unwrap_or(std::ptr::null_mut())
    }));
    res.unwrap_or(std::ptr::null_mut())
}

/// Permanently purges a quarantined Delete run folder.
/// Caller must free the returned JSON pointer via `transfer_engine_free_string`.
///
/// # Safety
/// `run_dir` must be null or point to a valid NUL-terminated UTF-8 string.
#[no_mangle]
pub unsafe extern "C" fn quarantine_purge_run(run_dir: *const c_char) -> *mut c_char {
    let res = catch_unwind(AssertUnwindSafe(|| {
        let Some(path_str) = c_str_to_string(run_dir) else {
            return std::ptr::null_mut();
        };
        let report = purge_quarantine_run(Path::new(&path_str));
        CString::new(report.to_json())
            .map(CString::into_raw)
            .unwrap_or(std::ptr::null_mut())
    }));
    res.unwrap_or(std::ptr::null_mut())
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
        let dir = std::env::temp_dir().join(format!("fu_quar_{name}_{nanos}"));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn quarantine_write_restore_and_purge_round_trip() {
        let root = make_temp_dir("roundtrip");
        let sub = root.join("nested");
        fs::create_dir_all(&sub).unwrap();
        let f1 = sub.join("report.txt");
        fs::write(&f1, b"important financial data").unwrap();

        let q_run = root.join(".files_utility_quarantine").join("run_001");
        let stop = AtomicBool::new(false);
        let cancel = AtomicI32::new(0);

        let entry = move_file_to_quarantine(&f1, &root, &q_run, 24, None, &stop, &cancel).unwrap();
        assert!(!f1.exists());
        assert!(Path::new(&entry.quarantined_path).exists());

        let manifest = write_quarantine_manifest(&q_run, "run_001", &root, &[entry]).unwrap();
        assert!(manifest.exists());

        let restore = restore_quarantine_run(&manifest, false);
        assert_eq!(restore.processed, 1);
        assert_eq!(restore.errors, 0);
        assert!(f1.exists());
        assert_eq!(fs::read(&f1).unwrap(), b"important financial data");
        assert!(!q_run.exists());

        // Now quarantine again and verify purge refuses without manifest and succeeds with manifest.
        let non_quar = root.join("not_quarantine");
        fs::create_dir_all(&non_quar).unwrap();
        let bad_purge = purge_quarantine_run(&non_quar);
        assert_eq!(bad_purge.errors, 1);
        assert!(non_quar.exists());

        let entry2 = move_file_to_quarantine(&f1, &root, &q_run, 24, None, &stop, &cancel).unwrap();
        let _ = write_quarantine_manifest(&q_run, "run_002", &root, &[entry2]).unwrap();
        let purged = purge_quarantine_run(&q_run);
        assert_eq!(purged.processed, 1);
        assert_eq!(purged.errors, 0);
        assert!(!q_run.exists());

        let _ = fs::remove_dir_all(root);
    }
}

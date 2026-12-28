// Gene - Dec, 28, 2026: Pure-std cross-platform destination free disk space queries for pre-flight checks.

use std::os::raw::c_char;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::{Path, PathBuf};

use crate::common::c_str_to_string;

fn nearest_existing_dir(path: &Path) -> Option<PathBuf> {
    let mut cur = path.to_path_buf();
    loop {
        if cur.exists() {
            if cur.is_dir() {
                return Some(cur);
            }
            return cur.parent().map(Path::to_path_buf);
        }
        if !cur.pop() {
            return None;
        }
    }
}

#[cfg(windows)]
pub fn disk_free_bytes(path: &Path) -> Result<u64, String> {
    use std::os::windows::ffi::OsStrExt;

    #[link(name = "kernel32")]
    extern "system" {
        fn GetDiskFreeSpaceExW(
            lpDirectoryName: *const u16,
            lpFreeBytesAvailableToCaller: *mut u64,
            lpTotalNumberOfBytes: *mut u64,
            lpTotalNumberOfFreeBytes: *mut u64,
        ) -> i32;
    }

    let target = nearest_existing_dir(path)
        .ok_or_else(|| format!("No existing parent directory for {}", path.display()))?;
    let wide: Vec<u16> = target
        .as_os_str()
        .encode_wide()
        .chain(std::iter::once(0))
        .collect();
    let mut avail: u64 = 0;
    let mut total: u64 = 0;
    let mut free: u64 = 0;
    let ok = unsafe { GetDiskFreeSpaceExW(wide.as_ptr(), &mut avail, &mut total, &mut free) };
    if ok == 0 {
        return Err(format!(
            "GetDiskFreeSpaceExW failed: {}",
            std::io::Error::last_os_error()
        ));
    }
    Ok(avail)
}

#[cfg(not(windows))]
pub fn disk_free_bytes(path: &Path) -> Result<u64, String> {
    use std::process::Command;

    let target = nearest_existing_dir(path)
        .ok_or_else(|| format!("No existing parent directory for {}", path.display()))?;

    let output = Command::new("df")
        .arg("-k")
        .arg("-P")
        .arg(&target)
        .output()
        .map_err(|e| format!("df failed: {e}"))?;

    if !output.status.success() {
        return Err(format!(
            "df exited with status {}: {}",
            output.status,
            String::from_utf8_lossy(&output.stderr)
        ));
    }

    let stdout = String::from_utf8_lossy(&output.stdout);
    parse_posix_df_available_bytes(&stdout)
        .ok_or_else(|| format!("Could not parse df output: {stdout}"))
}

#[cfg(any(not(windows), test))]
pub fn parse_posix_df_available_bytes(stdout: &str) -> Option<u64> {
    let data_line = stdout.lines().skip(1).find(|l| !l.trim().is_empty())?;
    let parts: Vec<&str> = data_line.split_whitespace().collect();
    // POSIX `df -k -P` columns from the end: ... <blocks> <used> <avail> <capacity%> <mount...>
    // Parsing from the capacity% token avoids breaking on filesystem names containing spaces.
    let pct_idx = parts.iter().rposition(|p| p.ends_with('%'))?;
    if pct_idx == 0 {
        return None;
    }
    let avail_kb: u64 = parts[pct_idx - 1].parse().ok()?;
    avail_kb.checked_mul(1024)
}

/// Returns free bytes available to the current user at `path`, or `-1` on error.
///
/// # Safety
/// `path` must be null or point to a valid NUL-terminated UTF-8 string.
#[no_mangle]
pub unsafe extern "C" fn native_disk_free_bytes(path: *const c_char) -> i64 {
    let res = catch_unwind(AssertUnwindSafe(|| {
        let Some(path_str) = c_str_to_string(path) else {
            return -1;
        };
        if path_str.is_empty() {
            return -1;
        }
        match disk_free_bytes(Path::new(&path_str)) {
            Ok(bytes) => i64::try_from(bytes).unwrap_or(i64::MAX),
            Err(_) => -1,
        }
    }));
    res.unwrap_or(-1)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn disk_free_bytes_succeeds_for_temp_dir_and_missing_child() {
        let base = std::env::temp_dir();
        let avail = disk_free_bytes(&base).expect("temp_dir free space should succeed");
        assert!(avail > 0);

        let nested = base.join("fu_nonexistent_sub_a").join("sub_b");
        let avail_nested = disk_free_bytes(&nested).expect("missing child should use parent");
        assert!(avail_nested > 0);
    }

    #[test]
    fn parse_posix_df_handles_spaces_in_device_and_mount() {
        let sample = "Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/disk3s5 971350180 512000000 459350180 53% /Volumes/My Backup Drive\n";
        assert_eq!(
            parse_posix_df_available_bytes(sample),
            Some(459_350_180u64 * 1024)
        );
    }
}

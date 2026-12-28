// Gene - Nov, 25, 2026: Crate root exposing native Rust engines (transfer, copy, count, delete, ftp_scan) over C-ABI.

use std::ffi::CString;
use std::os::raw::c_char;
use std::panic::{catch_unwind, AssertUnwindSafe};

// pub mod common;
// pub mod copy;
// pub mod count;
// pub mod delete;
// pub mod ftp_scan;
// pub mod transfer;
// Gene - Dec, 28, 2026: Register pure-std v2 modules for hashing, filtering, throttling, preflight, quarantine, and duplicate scanning.
pub mod common;
pub mod copy;
pub mod count;
pub mod delete;
pub mod duplicate;
pub mod engine_v2;
pub mod filter;
pub mod ftp_scan;
pub mod hash;
pub mod preflight;
pub mod quarantine;
pub mod throttle;
pub mod transfer;

pub use duplicate::{
    duplicate_engine_destroy, duplicate_engine_poll, duplicate_engine_start, duplicate_engine_stop,
    DuplicateConfigC, DuplicateJob,
};
pub use engine_v2::{
    copy_engine_start_v2, delete_engine_start_v2, engine_v2_destroy, engine_v2_pause,
    engine_v2_poll, engine_v2_resume, engine_v2_start_retry_list, engine_v2_stop,
    transfer_engine_start_v2, EngineOptionsV2C, EngineV2Job,
};
pub use hash::native_hash_file;
pub use preflight::native_disk_free_bytes;
pub use quarantine::{quarantine_purge_run, quarantine_restore_run};

pub use copy::{
    copy_engine_destroy, copy_engine_pause, copy_engine_poll, copy_engine_resume,
    copy_engine_start, copy_engine_stop, CopyConfigC, CopyJob,
};
pub use count::{
    count_engine_destroy, count_engine_poll, count_engine_start, count_engine_stop, CountConfigC,
    CountJob,
};
pub use delete::{
    delete_engine_destroy, delete_engine_poll, delete_engine_start, delete_engine_stop,
    DeleteConfigC, DeleteJob,
};
pub use ftp_scan::{
    ftp_scan_destroy, ftp_scan_poll, ftp_scan_start, native_file_creation_ms, FtpScanJob,
};
pub use transfer::{
    transfer_engine_destroy, transfer_engine_pause, transfer_engine_poll, transfer_engine_resume,
    transfer_engine_start, transfer_engine_stop, TransferConfigC, TransferJob,
};

/// Frees a C string previously returned by this library.
///
/// # Safety
/// `ptr` must be null or a pointer returned by a `*_poll` function in this
/// library that has not already been freed.
#[no_mangle]
pub unsafe extern "C" fn transfer_engine_free_string(ptr: *mut c_char) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        if !ptr.is_null() {
            drop(CString::from_raw(ptr));
        }
    }));
}

// Gene - Dec, 28, 2026: Pure-std SHA-256 and FNV-1a 64-bit file hashing for integrity verification and duplicate scanning.

use std::ffi::CString;
use std::fmt::Write as _;
use std::fs::File;
use std::io::{Read, Seek, SeekFrom};
use std::os::raw::c_char;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::Path;
use std::sync::atomic::{AtomicBool, Ordering};

use crate::common::c_str_to_string;

const HASH_BUF_SIZE: usize = 64 * 1024;
const PARTIAL_CHUNK_BYTES: usize = 4096;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum VerifyMode {
    None = 0,
    SizeOnly = 1,
    FastHash64 = 2,
    Sha256 = 3,
}

impl VerifyMode {
    pub fn from_u8(raw: u8) -> Self {
        match raw {
            1 => Self::SizeOnly,
            2 => Self::FastHash64,
            3 => Self::Sha256,
            _ => Self::None,
        }
    }
}

#[derive(Debug, Clone)]
pub struct Fnv1a64 {
    state: u64,
}

impl Default for Fnv1a64 {
    fn default() -> Self {
        Self::new()
    }
}

impl Fnv1a64 {
    const OFFSET_BASIS: u64 = 0xcbf2_9ce4_8422_2325;
    const PRIME: u64 = 0x0000_0100_0000_01b3;

    pub fn new() -> Self {
        Self {
            state: Self::OFFSET_BASIS,
        }
    }

    pub fn update(&mut self, bytes: &[u8]) {
        let mut h = self.state;
        for &b in bytes {
            h ^= u64::from(b);
            h = h.wrapping_mul(Self::PRIME);
        }
        self.state = h;
    }

    pub fn finish(&self) -> u64 {
        self.state
    }
}

const SHA256_K: [u32; 64] = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

#[derive(Debug, Clone)]
pub struct Sha256 {
    state: [u32; 8],
    buf: [u8; 64],
    buf_len: usize,
    total_bytes: u64,
}

impl Default for Sha256 {
    fn default() -> Self {
        Self::new()
    }
}

impl Sha256 {
    pub fn new() -> Self {
        Self {
            state: [
                0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab,
                0x5be0cd19,
            ],
            buf: [0u8; 64],
            buf_len: 0,
            total_bytes: 0,
        }
    }

    pub fn update(&mut self, mut data: &[u8]) {
        self.total_bytes = self.total_bytes.wrapping_add(data.len() as u64);

        if self.buf_len > 0 {
            let take = (64 - self.buf_len).min(data.len());
            self.buf[self.buf_len..self.buf_len + take].copy_from_slice(&data[..take]);
            self.buf_len += take;
            data = &data[take..];
            if self.buf_len == 64 {
                let block = self.buf;
                self.compress(&block);
                self.buf_len = 0;
            }
        }

        while data.len() >= 64 {
            let mut block = [0u8; 64];
            block.copy_from_slice(&data[..64]);
            self.compress(&block);
            data = &data[64..];
        }

        if !data.is_empty() {
            self.buf[..data.len()].copy_from_slice(data);
            self.buf_len = data.len();
        }
    }

    pub fn finalize(mut self) -> [u8; 32] {
        let bit_len = self.total_bytes.wrapping_mul(8);
        self.buf[self.buf_len] = 0x80;
        self.buf_len += 1;

        if self.buf_len > 56 {
            for b in &mut self.buf[self.buf_len..64] {
                *b = 0;
            }
            let block = self.buf;
            self.compress(&block);
            self.buf = [0u8; 64];
            self.buf_len = 0;
        } else {
            for b in &mut self.buf[self.buf_len..56] {
                *b = 0;
            }
        }

        self.buf[56..64].copy_from_slice(&bit_len.to_be_bytes());
        let block = self.buf;
        self.compress(&block);

        let mut out = [0u8; 32];
        for (idx, word) in self.state.iter().enumerate() {
            out[idx * 4..idx * 4 + 4].copy_from_slice(&word.to_be_bytes());
        }
        out
    }

    fn compress(&mut self, block: &[u8; 64]) {
        let mut w = [0u32; 64];
        for i in 0..16 {
            w[i] = u32::from_be_bytes([
                block[i * 4],
                block[i * 4 + 1],
                block[i * 4 + 2],
                block[i * 4 + 3],
            ]);
        }
        for i in 16..64 {
            let s0 = w[i - 15].rotate_right(7) ^ w[i - 15].rotate_right(18) ^ (w[i - 15] >> 3);
            let s1 = w[i - 2].rotate_right(17) ^ w[i - 2].rotate_right(19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16]
                .wrapping_add(s0)
                .wrapping_add(w[i - 7])
                .wrapping_add(s1);
        }

        let [mut a, mut b, mut c, mut d, mut e, mut f, mut g, mut h] = self.state;

        for i in 0..64 {
            let s1 = e.rotate_right(6) ^ e.rotate_right(11) ^ e.rotate_right(25);
            let ch = (e & f) ^ ((!e) & g);
            let temp1 = h
                .wrapping_add(s1)
                .wrapping_add(ch)
                .wrapping_add(SHA256_K[i])
                .wrapping_add(w[i]);
            let s0 = a.rotate_right(2) ^ a.rotate_right(13) ^ a.rotate_right(22);
            let maj = (a & b) ^ (a & c) ^ (b & c);
            let temp2 = s0.wrapping_add(maj);

            h = g;
            g = f;
            f = e;
            e = d.wrapping_add(temp1);
            d = c;
            c = b;
            b = a;
            a = temp1.wrapping_add(temp2);
        }

        self.state[0] = self.state[0].wrapping_add(a);
        self.state[1] = self.state[1].wrapping_add(b);
        self.state[2] = self.state[2].wrapping_add(c);
        self.state[3] = self.state[3].wrapping_add(d);
        self.state[4] = self.state[4].wrapping_add(e);
        self.state[5] = self.state[5].wrapping_add(f);
        self.state[6] = self.state[6].wrapping_add(g);
        self.state[7] = self.state[7].wrapping_add(h);
    }
}

pub fn sha256_bytes(data: &[u8]) -> [u8; 32] {
    let mut hasher = Sha256::new();
    hasher.update(data);
    hasher.finalize()
}

pub fn bytes_to_hex(bytes: &[u8]) -> String {
    let mut out = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        let _ = write!(out, "{b:02x}");
    }
    out
}

pub enum StreamingHasher {
    None,
    FastHash64(Fnv1a64),
    Sha256(Box<Sha256>),
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum FileDigest {
    None,
    FastHash64(u64),
    Sha256([u8; 32]),
}

impl StreamingHasher {
    pub fn for_mode(mode: VerifyMode) -> Self {
        match mode {
            VerifyMode::None | VerifyMode::SizeOnly => Self::None,
            VerifyMode::FastHash64 => Self::FastHash64(Fnv1a64::new()),
            VerifyMode::Sha256 => Self::Sha256(Box::default()),
        }
    }

    pub fn update(&mut self, data: &[u8]) {
        match self {
            Self::None => {}
            Self::FastHash64(h) => h.update(data),
            Self::Sha256(h) => h.update(data),
        }
    }

    pub fn finalize(self) -> FileDigest {
        match self {
            Self::None => FileDigest::None,
            Self::FastHash64(h) => FileDigest::FastHash64(h.finish()),
            Self::Sha256(h) => FileDigest::Sha256(h.finalize()),
        }
    }
}

pub fn fnv1a64_file(path: &Path, stop: Option<&AtomicBool>) -> Result<u64, String> {
    let mut file = File::open(path).map_err(|e| format!("open for fast hash: {e}"))?;
    let mut hasher = Fnv1a64::new();
    let mut buf = vec![0u8; HASH_BUF_SIZE];
    loop {
        if let Some(flag) = stop {
            if flag.load(Ordering::Acquire) {
                return Err("__STOPPED__".to_string());
            }
        }
        let n = file
            .read(&mut buf)
            .map_err(|e| format!("read for fast hash: {e}"))?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
    }
    Ok(hasher.finish())
}

pub fn sha256_file(path: &Path, stop: Option<&AtomicBool>) -> Result<[u8; 32], String> {
    let mut file = File::open(path).map_err(|e| format!("open for sha256: {e}"))?;
    let mut hasher = Sha256::new();
    let mut buf = vec![0u8; HASH_BUF_SIZE];
    loop {
        if let Some(flag) = stop {
            if flag.load(Ordering::Acquire) {
                return Err("__STOPPED__".to_string());
            }
        }
        let n = file
            .read(&mut buf)
            .map_err(|e| format!("read for sha256: {e}"))?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
    }
    Ok(hasher.finalize())
}

/// Fast 4 KB head + 4 KB tail + size fingerprint used in duplicate scanning stage 2.
pub fn partial_head_tail_hash(
    path: &Path,
    file_size: u64,
    stop: Option<&AtomicBool>,
) -> Result<u64, String> {
    if let Some(flag) = stop {
        if flag.load(Ordering::Acquire) {
            return Err("__STOPPED__".to_string());
        }
    }
    let mut file = File::open(path).map_err(|e| format!("open for partial hash: {e}"))?;
    let mut hasher = Fnv1a64::new();
    hasher.update(&file_size.to_le_bytes());

    let mut buf = [0u8; PARTIAL_CHUNK_BYTES];
    if file_size <= (PARTIAL_CHUNK_BYTES as u64) * 2 {
        loop {
            let n = file
                .read(&mut buf)
                .map_err(|e| format!("read partial hash: {e}"))?;
            if n == 0 {
                break;
            }
            hasher.update(&buf[..n]);
        }
        return Ok(hasher.finish());
    }

    let mut remaining = PARTIAL_CHUNK_BYTES;
    while remaining > 0 {
        let n = file
            .read(&mut buf[..remaining])
            .map_err(|e| format!("read head chunk: {e}"))?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
        remaining -= n;
    }

    file.seek(SeekFrom::Start(file_size - PARTIAL_CHUNK_BYTES as u64))
        .map_err(|e| format!("seek tail chunk: {e}"))?;
    remaining = PARTIAL_CHUNK_BYTES;
    while remaining > 0 {
        let n = file
            .read(&mut buf[..remaining])
            .map_err(|e| format!("read tail chunk: {e}"))?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
        remaining -= n;
    }

    Ok(hasher.finish())
}

pub fn verify_digest_matches_file(
    dst_path: &Path,
    expected: &FileDigest,
    stop: Option<&AtomicBool>,
) -> Result<(), String> {
    match expected {
        FileDigest::None => Ok(()),
        FileDigest::FastHash64(expected_hash) => {
            let actual = fnv1a64_file(dst_path, stop)?;
            if actual != *expected_hash {
                return Err(format!(
                    "FastHash64 mismatch (expected {expected_hash:016x}, got {actual:016x})"
                ));
            }
            Ok(())
        }
        FileDigest::Sha256(expected_digest) => {
            let actual = sha256_file(dst_path, stop)?;
            if actual != *expected_digest {
                return Err(format!(
                    "SHA-256 mismatch (expected {}, got {})",
                    bytes_to_hex(expected_digest),
                    bytes_to_hex(&actual)
                ));
            }
            Ok(())
        }
    }
}

pub fn verify_files_match(
    src_path: &Path,
    dst_path: &Path,
    mode: VerifyMode,
    stop: Option<&AtomicBool>,
) -> Result<(), String> {
    if mode == VerifyMode::None {
        return Ok(());
    }
    let src_len = std::fs::metadata(src_path)
        .map_err(|e| format!("stat source for verify: {e}"))?
        .len();
    let dst_len = std::fs::metadata(dst_path)
        .map_err(|e| format!("stat dest for verify: {e}"))?
        .len();
    if src_len != dst_len {
        return Err(format!(
            "Size verification failed (source {src_len} bytes, dest {dst_len} bytes)"
        ));
    }
    match mode {
        VerifyMode::None | VerifyMode::SizeOnly => Ok(()),
        VerifyMode::FastHash64 => {
            let src_hash = fnv1a64_file(src_path, stop)?;
            let dst_hash = fnv1a64_file(dst_path, stop)?;
            if src_hash != dst_hash {
                return Err(format!(
                    "FastHash64 mismatch (source {src_hash:016x}, dest {dst_hash:016x})"
                ));
            }
            Ok(())
        }
        VerifyMode::Sha256 => {
            let src_hash = sha256_file(src_path, stop)?;
            let dst_hash = sha256_file(dst_path, stop)?;
            if src_hash != dst_hash {
                return Err(format!(
                    "SHA-256 mismatch (source {}, dest {})",
                    bytes_to_hex(&src_hash),
                    bytes_to_hex(&dst_hash)
                ));
            }
            Ok(())
        }
    }
}

/// Computes a file digest as a newly allocated hex C string (`mode`: 2=FNV-1a64, 3=SHA-256).
/// Caller must free the returned pointer via `transfer_engine_free_string`.
///
/// # Safety
/// `path` must be null or point to a valid NUL-terminated UTF-8 string.
#[no_mangle]
pub unsafe extern "C" fn native_hash_file(path: *const c_char, mode: u8) -> *mut c_char {
    let res = catch_unwind(AssertUnwindSafe(|| {
        let Some(path_str) = c_str_to_string(path) else {
            return std::ptr::null_mut();
        };
        if path_str.is_empty() {
            return std::ptr::null_mut();
        }
        let p = Path::new(&path_str);
        let hex = match VerifyMode::from_u8(mode) {
            VerifyMode::FastHash64 => match fnv1a64_file(p, None) {
                Ok(h) => format!("{h:016x}"),
                Err(_) => return std::ptr::null_mut(),
            },
            VerifyMode::Sha256 => match sha256_file(p, None) {
                Ok(digest) => bytes_to_hex(&digest),
                Err(_) => return std::ptr::null_mut(),
            },
            _ => return std::ptr::null_mut(),
        };
        CString::new(hex)
            .map(CString::into_raw)
            .unwrap_or(std::ptr::null_mut())
    }));
    res.unwrap_or(std::ptr::null_mut())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn temp_file(name: &str, data: &[u8]) -> std::path::PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let path = std::env::temp_dir().join(format!("fu_hash_{name}_{nanos}.bin"));
        std::fs::write(&path, data).unwrap();
        path
    }

    #[test]
    fn sha256_matches_nist_test_vectors() {
        assert_eq!(
            bytes_to_hex(&sha256_bytes(b"")),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        );
        assert_eq!(
            bytes_to_hex(&sha256_bytes(b"abc")),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
        assert_eq!(
            bytes_to_hex(&sha256_bytes(
                b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
            )),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        );
        // Streaming update across block boundaries matches single-shot digest.
        let payload = vec![b'a'; 100_000];
        let mut streaming = Sha256::new();
        for chunk in payload.chunks(137) {
            streaming.update(chunk);
        }
        assert_eq!(streaming.finalize(), sha256_bytes(&payload));
    }

    #[test]
    fn verify_files_match_catches_single_byte_flip() {
        let a = temp_file("a", b"hello files utility verification test payload");
        let b = temp_file("b", b"hello files utility verification test payload");
        let c = temp_file("c", b"hello files utility verification test payloaD");

        assert!(verify_files_match(&a, &b, VerifyMode::SizeOnly, None).is_ok());
        assert!(verify_files_match(&a, &b, VerifyMode::FastHash64, None).is_ok());
        assert!(verify_files_match(&a, &b, VerifyMode::Sha256, None).is_ok());

        // Same size, single bit flip: SizeOnly passes, FastHash64 and Sha256 catch it.
        assert!(verify_files_match(&a, &c, VerifyMode::SizeOnly, None).is_ok());
        assert!(verify_files_match(&a, &c, VerifyMode::FastHash64, None).is_err());
        assert!(verify_files_match(&a, &c, VerifyMode::Sha256, None).is_err());

        let _ = std::fs::remove_file(a);
        let _ = std::fs::remove_file(b);
        let _ = std::fs::remove_file(c);
    }

    #[test]
    fn partial_head_tail_hash_distinguishes_tail_differences() {
        let mut data1 = vec![0x42u8; 20_000];
        let mut data2 = data1.clone();
        data1[19_990] = 0x01;
        data2[19_990] = 0x02;

        let p1 = temp_file("p1", &data1);
        let p2 = temp_file("p2", &data2);

        let h1 = partial_head_tail_hash(&p1, data1.len() as u64, None).unwrap();
        let h2 = partial_head_tail_hash(&p2, data2.len() as u64, None).unwrap();
        assert_ne!(h1, h2);

        let _ = std::fs::remove_file(p1);
        let _ = std::fs::remove_file(p2);
    }
}

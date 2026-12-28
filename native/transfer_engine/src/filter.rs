// Gene - Dec, 28, 2026: Shared size, glob pattern, and file-type category filters for native engines.

use std::path::Path;

pub const CAT_IMAGES: u32 = 1 << 0;
pub const CAT_DOCUMENTS: u32 = 1 << 1;
pub const CAT_VIDEOS: u32 = 1 << 2;
pub const CAT_AUDIO: u32 = 1 << 3;
pub const CAT_ARCHIVES: u32 = 1 << 4;
pub const CAT_OTHERS: u32 = 1 << 5;
pub const CAT_ALL: u32 = CAT_IMAGES | CAT_DOCUMENTS | CAT_VIDEOS | CAT_AUDIO | CAT_ARCHIVES | CAT_OTHERS;

#[derive(Debug, Clone, Default)]
pub struct FileFilterSpec {
    pub min_size_bytes: u64,
    pub max_size_bytes: u64,
    pub include_patterns: Vec<String>,
    pub exclude_patterns: Vec<String>,
    pub category_mask: u32,
}

impl FileFilterSpec {
    pub fn from_raw(
        min_size_bytes: u64,
        max_size_bytes: u64,
        include_raw: Option<&str>,
        exclude_raw: Option<&str>,
        category_mask: u32,
    ) -> Self {
        Self {
            min_size_bytes,
            max_size_bytes,
            include_patterns: parse_patterns(include_raw),
            exclude_patterns: parse_patterns(exclude_raw),
            category_mask,
        }
    }

    pub fn is_active(&self) -> bool {
        self.min_size_bytes > 0
            || self.max_size_bytes > 0
            || !self.include_patterns.is_empty()
            || !self.exclude_patterns.is_empty()
            || (self.category_mask != 0 && (self.category_mask & CAT_ALL) != CAT_ALL)
    }

    pub fn matches(&self, file_name: &str, file_size: u64) -> bool {
        if self.min_size_bytes > 0 && file_size < self.min_size_bytes {
            return false;
        }
        if self.max_size_bytes > 0 && file_size > self.max_size_bytes {
            return false;
        }
        if self.category_mask != 0 && (self.category_mask & CAT_ALL) != CAT_ALL {
            let cat = classify_file_category(file_name);
            if (self.category_mask & cat) == 0 {
                return false;
            }
        }
        if !self.exclude_patterns.is_empty()
            && self
                .exclude_patterns
                .iter()
                .any(|pat| glob_match_ci(pat, file_name))
        {
            return false;
        }
        if !self.include_patterns.is_empty()
            && !self
                .include_patterns
                .iter()
                .any(|pat| glob_match_ci(pat, file_name))
        {
            return false;
        }
        true
    }
}

pub fn parse_patterns(raw: Option<&str>) -> Vec<String> {
    let Some(text) = raw else {
        return Vec::new();
    };
    text.split([';', ',', '\n'])
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_lowercase)
        .collect()
}

/// Case-insensitive glob matcher supporting `*` (0+ chars) and `?` (single char).
pub fn glob_match_ci(pattern: &str, text: &str) -> bool {
    let pat: Vec<char> = pattern.to_lowercase().chars().collect();
    let txt: Vec<char> = text.to_lowercase().chars().collect();
    let (mut p_idx, mut t_idx) = (0usize, 0usize);
    let mut star_idx: Option<usize> = None;
    let mut match_idx: usize = 0;

    while t_idx < txt.len() {
        if p_idx < pat.len() && (pat[p_idx] == '?' || pat[p_idx] == txt[t_idx]) {
            p_idx += 1;
            t_idx += 1;
        } else if p_idx < pat.len() && pat[p_idx] == '*' {
            star_idx = Some(p_idx);
            match_idx = t_idx;
            p_idx += 1;
        } else if let Some(star) = star_idx {
            p_idx = star + 1;
            match_idx += 1;
            t_idx = match_idx;
        } else {
            return false;
        }
    }

    while p_idx < pat.len() && pat[p_idx] == '*' {
        p_idx += 1;
    }
    p_idx == pat.len()
}

pub fn classify_file_category(file_name: &str) -> u32 {
    let ext = match Path::new(file_name).extension().and_then(|e| e.to_str()) {
        Some(e) if !e.is_empty() && e.is_ascii() && e.len() <= 8 => e,
        _ => return CAT_OTHERS,
    };

    let mut buf = [0u8; 8];
    let len = ext.len();
    for (i, b) in ext.as_bytes().iter().enumerate() {
        buf[i] = b.to_ascii_lowercase();
    }

    match &buf[..len] {
        b"jpg" | b"jpeg" | b"png" | b"gif" | b"bmp" | b"webp" | b"svg" | b"tif" | b"tiff"
        | b"heic" | b"heif" | b"ico" | b"jfif" | b"avif" | b"raw" | b"cr2" | b"nef" | b"arw"
        | b"dng" | b"psd" | b"ai" | b"eps" => CAT_IMAGES,
        b"pdf" | b"doc" | b"docx" | b"xls" | b"xlsx" | b"ppt" | b"pptx" | b"txt" | b"rtf"
        | b"csv" | b"tsv" | b"odt" | b"ods" | b"odp" | b"md" | b"epub" | b"pages"
        | b"numbers" | b"key" | b"wps" => CAT_DOCUMENTS,
        b"mp4" | b"mov" | b"avi" | b"mkv" | b"wmv" | b"flv" | b"webm" | b"m4v" | b"mpg"
        | b"mpeg" | b"3gp" | b"mts" | b"m2ts" | b"vob" | b"ogv" => CAT_VIDEOS,
        b"mp3" | b"wav" | b"flac" | b"aac" | b"ogg" | b"m4a" | b"wma" | b"aiff" | b"aif"
        | b"opus" | b"amr" | b"mid" | b"midi" | b"alac" => CAT_AUDIO,
        b"zip" | b"rar" | b"7z" | b"tar" | b"gz" | b"bz2" | b"xz" | b"tgz" | b"iso" | b"dmg"
        | b"cab" | b"zst" | b"lz4" => CAT_ARCHIVES,
        _ => CAT_OTHERS,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn glob_match_handles_wildcards_and_case() {
        assert!(glob_match_ci("*.pdf", "REPORT_2026.PDF"));
        assert!(glob_match_ci("inv_????.csv", "INV_2026.csv"));
        assert!(!glob_match_ci("inv_????.csv", "INV_20260.csv"));
        assert!(glob_match_ci("~*", "~$Budget.xlsx"));
        assert!(glob_match_ci("*backup*.tar.*", "nightly_BACKUP_01.tar.gz"));
        assert!(!glob_match_ci("*.tmp", "notes.txt"));
    }

    #[test]
    fn filter_spec_enforces_size_patterns_and_category() {
        let spec = FileFilterSpec::from_raw(
            1024,
            10 * 1024,
            Some("*.pdf;*.docx"),
            Some("~*;*draft*"),
            CAT_DOCUMENTS,
        );
        assert!(spec.is_active());
        assert!(spec.matches("invoice.pdf", 2048));
        assert!(!spec.matches("invoice.pdf", 512));
        assert!(!spec.matches("invoice.pdf", 20 * 1024));
        assert!(!spec.matches("~$invoice.docx", 2048));
        assert!(!spec.matches("invoice_draft.pdf", 2048));
        assert!(!spec.matches("photo.jpg", 2048));
    }

    #[test]
    fn empty_filter_spec_matches_everything() {
        let spec = FileFilterSpec::default();
        assert!(!spec.is_active());
        assert!(spec.matches("anything.bin", 0));
        assert!(spec.matches("huge.mkv", u64::MAX));
    }
}

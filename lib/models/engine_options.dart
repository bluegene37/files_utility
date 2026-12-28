// Gene - Dec, 28, 2026: Shared v2 engine models for conflict policies, integrity verification, filters, dry-run previews, failed-item retries, quarantine runs, and duplicates.

enum ConflictPolicy {
  skip(0, 'Skip Existing', 'skip', 'Keep existing destination file untouched'),
  overwrite(1, 'Overwrite', 'overwrite', 'Replace destination file'),
  keepNewer(
    2,
    'Keep Newer',
    'keep_newer',
    'Replace destination only if source is newer',
  ),
  keepLarger(
    3,
    'Keep Larger',
    'keep_larger',
    'Replace destination only if source is larger',
  ),
  autoRename(
    4,
    'Auto-Rename',
    'auto_rename',
    'Keep both files by adding (1), (2), ...',
  );

  final int code;
  final String label;
  final String storageKey;
  final String description;

  const ConflictPolicy(
    this.code,
    this.label,
    this.storageKey,
    this.description,
  );

  static ConflictPolicy fromStorage(String? raw) {
    for (final v in values) {
      if (v.storageKey == raw || v.name == raw) return v;
    }
    return ConflictPolicy.skip;
  }
}

enum VerifyMode {
  none(0, 'Off', 'none', 'Skip post-transfer integrity check'),
  sizeOnly(
    1,
    'Size Match',
    'size_only',
    'Confirm destination byte count matches',
  ),
  fastHash64(
    2,
    'Fast Hash (64-bit)',
    'fast_hash64',
    'Verify with streaming 64-bit FNV-1a checksum',
  ),
  sha256(
    3,
    'SHA-256',
    'sha256',
    'Cryptographic SHA-256 verification after write',
  );

  final int code;
  final String label;
  final String storageKey;
  final String description;

  const VerifyMode(this.code, this.label, this.storageKey, this.description);

  static VerifyMode fromStorage(String? raw) {
    for (final v in values) {
      if (v.storageKey == raw || v.name == raw) return v;
    }
    return VerifyMode.none;
  }
}

class EngineV2Options {
  static const int allCategoriesMask = 0x3F;

  final bool dryRun;
  final ConflictPolicy conflictPolicy;
  final VerifyMode verifyMode;
  final int maxBytesPerSec;
  final int minSizeBytes;
  final int maxSizeBytes;
  final String includePatterns;
  final String excludePatterns;
  final int categoryMask;
  final int workerCount;
  final String? quarantineDir;
  final String? runId;

  const EngineV2Options({
    this.dryRun = false,
    this.conflictPolicy = ConflictPolicy.skip,
    this.verifyMode = VerifyMode.none,
    this.maxBytesPerSec = 0,
    this.minSizeBytes = 0,
    this.maxSizeBytes = 0,
    this.includePatterns = '',
    this.excludePatterns = '',
    this.categoryMask = allCategoriesMask,
    this.workerCount = 0,
    this.quarantineDir,
    this.runId,
  });

  bool get hasAdvancedFilter =>
      minSizeBytes > 0 ||
      maxSizeBytes > 0 ||
      includePatterns.trim().isNotEmpty ||
      excludePatterns.trim().isNotEmpty ||
      (categoryMask != 0 &&
          (categoryMask & allCategoriesMask) != allCategoriesMask);

  bool get requiresV2Engine =>
      dryRun ||
      conflictPolicy != ConflictPolicy.skip ||
      verifyMode != VerifyMode.none ||
      maxBytesPerSec > 0 ||
      workerCount > 0 ||
      hasAdvancedFilter ||
      (quarantineDir != null && quarantineDir!.trim().isNotEmpty);

  EngineV2Options copyWith({
    bool? dryRun,
    ConflictPolicy? conflictPolicy,
    VerifyMode? verifyMode,
    int? maxBytesPerSec,
    int? minSizeBytes,
    int? maxSizeBytes,
    String? includePatterns,
    String? excludePatterns,
    int? categoryMask,
    int? workerCount,
    String? quarantineDir,
    bool clearQuarantineDir = false,
    String? runId,
  }) {
    return EngineV2Options(
      dryRun: dryRun ?? this.dryRun,
      conflictPolicy: conflictPolicy ?? this.conflictPolicy,
      verifyMode: verifyMode ?? this.verifyMode,
      maxBytesPerSec: maxBytesPerSec ?? this.maxBytesPerSec,
      minSizeBytes: minSizeBytes ?? this.minSizeBytes,
      maxSizeBytes: maxSizeBytes ?? this.maxSizeBytes,
      includePatterns: includePatterns ?? this.includePatterns,
      excludePatterns: excludePatterns ?? this.excludePatterns,
      categoryMask: categoryMask ?? this.categoryMask,
      workerCount: workerCount ?? this.workerCount,
      quarantineDir: clearQuarantineDir
          ? null
          : (quarantineDir ?? this.quarantineDir),
      runId: runId ?? this.runId,
    );
  }

  Map<String, dynamic> toJson() => {
    'dryRun': dryRun,
    'conflictPolicy': conflictPolicy.storageKey,
    'verifyMode': verifyMode.storageKey,
    'maxBytesPerSec': maxBytesPerSec,
    'minSizeBytes': minSizeBytes,
    'maxSizeBytes': maxSizeBytes,
    'includePatterns': includePatterns,
    'excludePatterns': excludePatterns,
    'categoryMask': categoryMask,
    'workerCount': workerCount,
    if (quarantineDir != null) 'quarantineDir': quarantineDir,
  };

  factory EngineV2Options.fromJson(Map<String, dynamic> json) {
    return EngineV2Options(
      dryRun: json['dryRun'] == true,
      conflictPolicy: ConflictPolicy.fromStorage(
        json['conflictPolicy'] as String?,
      ),
      verifyMode: VerifyMode.fromStorage(json['verifyMode'] as String?),
      maxBytesPerSec: (json['maxBytesPerSec'] as num?)?.toInt() ?? 0,
      minSizeBytes: (json['minSizeBytes'] as num?)?.toInt() ?? 0,
      maxSizeBytes: (json['maxSizeBytes'] as num?)?.toInt() ?? 0,
      includePatterns: json['includePatterns'] as String? ?? '',
      excludePatterns: json['excludePatterns'] as String? ?? '',
      categoryMask:
          (json['categoryMask'] as num?)?.toInt() ?? allCategoriesMask,
      workerCount: (json['workerCount'] as num?)?.toInt() ?? 0,
      quarantineDir: json['quarantineDir'] as String?,
    );
  }
}

class DryRunPreviewItem {
  final String src;
  final String dest;
  final int sizeBytes;
  final String action;

  const DryRunPreviewItem({
    required this.src,
    required this.dest,
    required this.sizeBytes,
    required this.action,
  });

  factory DryRunPreviewItem.fromJson(Map<String, dynamic> json) {
    return DryRunPreviewItem(
      src: json['src'] as String? ?? '',
      dest: json['dest'] as String? ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      action: json['action'] as String? ?? 'unknown',
    );
  }
}

class FailedFileItem {
  final String src;
  final String dest;
  final String reason;

  const FailedFileItem({
    required this.src,
    this.dest = '',
    required this.reason,
  });

  Map<String, dynamic> toJson() => {'src': src, 'dest': dest, 'reason': reason};

  factory FailedFileItem.fromJson(Map<String, dynamic> json) {
    return FailedFileItem(
      src: json['src'] as String? ?? '',
      dest: json['dest'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
    );
  }
}

class QuarantineRunSummary {
  final String runId;
  final String manifestPath;
  final String runDir;
  final String targetRoot;
  final DateTime createdAt;
  final int totalBytes;
  final int entryCount;

  const QuarantineRunSummary({
    required this.runId,
    required this.manifestPath,
    required this.runDir,
    required this.targetRoot,
    required this.createdAt,
    required this.totalBytes,
    required this.entryCount,
  });
}

class QuarantineActionResult {
  final int processed;
  final int skipped;
  final int errors;
  final int bytesAffected;
  final List<String> errorLogs;

  const QuarantineActionResult({
    required this.processed,
    required this.skipped,
    required this.errors,
    required this.bytesAffected,
    required this.errorLogs,
  });

  factory QuarantineActionResult.fromJson(Map<String, dynamic> json) {
    final rawErrs = json['errorLogs'];
    return QuarantineActionResult(
      processed: (json['processed'] as num?)?.toInt() ?? 0,
      skipped: (json['skipped'] as num?)?.toInt() ?? 0,
      errors: (json['errors'] as num?)?.toInt() ?? 0,
      bytesAffected: (json['bytesAffected'] as num?)?.toInt() ?? 0,
      errorLogs: rawErrs is List
          ? rawErrs.map((e) => e.toString()).toList()
          : const <String>[],
    );
  }
}

class DuplicateFileEntry {
  final String path;
  final int modifiedMs;

  const DuplicateFileEntry({required this.path, required this.modifiedMs});

  DateTime get modifiedAt =>
      DateTime.fromMillisecondsSinceEpoch(modifiedMs, isUtc: false);

  factory DuplicateFileEntry.fromJson(Map<String, dynamic> json) {
    return DuplicateFileEntry(
      path: json['path'] as String? ?? '',
      modifiedMs: (json['modifiedMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class DuplicateFileGroup {
  final String sha256;
  final int sizeBytes;
  final int reclaimableBytes;
  final List<DuplicateFileEntry> files;

  const DuplicateFileGroup({
    required this.sha256,
    required this.sizeBytes,
    required this.reclaimableBytes,
    required this.files,
  });

  factory DuplicateFileGroup.fromJson(Map<String, dynamic> json) {
    final rawFiles = json['files'];
    final parsed = rawFiles is List
        ? rawFiles
              .whereType<Map<String, dynamic>>()
              .map(DuplicateFileEntry.fromJson)
              .toList()
        : const <DuplicateFileEntry>[];
    return DuplicateFileGroup(
      sha256: json['sha256'] as String? ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      reclaimableBytes: (json['reclaimableBytes'] as num?)?.toInt() ?? 0,
      files: parsed,
    );
  }
}

String formatBytesHuman(int bytes) {
  if (bytes < 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  double value = bytes.toDouble();
  int unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  if (unit == 0) return '$bytes B';
  return '${value.toStringAsFixed(value >= 100 ? 0 : 1)} ${units[unit]}';
}

String formatSpeedHuman(int bytesPerSec) {
  if (bytesPerSec <= 0) return '0 B/s';
  return '${formatBytesHuman(bytesPerSec)}/s';
}

// Gene - Dec, 28, 2026: High-level Dart wrappers for Rust engine_v2, disk preflight, and native file hashing.
import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';

import '../models/engine_options.dart';
import 'rust_transfer_bindings.dart';

class NativeDiskPreflight {
  NativeDiskPreflight._();

  /// Returns free bytes available on the volume hosting [path], or null on failure.
  static int? getFreeBytes(String path) {
    if (path.trim().isEmpty) return null;
    final ptr = path.toNativeUtf8();
    try {
      final result = nativeDiskFreeBytes(ptr);
      return result >= 0 ? result : null;
    } catch (_) {
      return null;
    } finally {
      calloc.free(ptr);
    }
  }

  /// Computes a hex file digest using Rust (`VerifyMode.fastHash64` or `VerifyMode.sha256`).
  static String? hashFile(String path, VerifyMode mode) {
    if (path.trim().isEmpty) return null;
    if (mode != VerifyMode.fastHash64 && mode != VerifyMode.sha256) return null;
    final ptr = path.toNativeUtf8();
    try {
      final resPtr = nativeHashFile(ptr, mode.code);
      if (resPtr == nullptr) return null;
      try {
        return resPtr.toDartString();
      } finally {
        transferEngineFreeString(resPtr);
      }
    } catch (_) {
      return null;
    } finally {
      calloc.free(ptr);
    }
  }
}

class RustV2Snapshot {
  final int phase;
  final bool dryRun;
  final int filesScanned;
  final int dirsScanned;
  final int filesProcessed;
  final int filesSkipped;
  final int filesAlreadyExist;
  final int skippedByFilter;
  final int conflictCount;
  final int verifiedFiles;
  final int errors;
  final int bytesScanned;
  final int bytesProcessed;
  final int bytesPerSec;
  final String currentDirName;
  final String latestFileName;
  final bool isDone;
  final String? criticalError;
  final String? quarantineManifestPath;
  final List<String> logs;
  final List<String> errorLogs;
  final List<DryRunPreviewItem> previewItems;
  final List<FailedFileItem> failedItems;

  const RustV2Snapshot({
    required this.phase,
    required this.dryRun,
    required this.filesScanned,
    required this.dirsScanned,
    required this.filesProcessed,
    required this.filesSkipped,
    required this.filesAlreadyExist,
    required this.skippedByFilter,
    required this.conflictCount,
    required this.verifiedFiles,
    required this.errors,
    required this.bytesScanned,
    required this.bytesProcessed,
    required this.bytesPerSec,
    required this.currentDirName,
    required this.latestFileName,
    required this.isDone,
    required this.criticalError,
    required this.quarantineManifestPath,
    required this.logs,
    required this.errorLogs,
    required this.previewItems,
    required this.failedItems,
  });

  factory RustV2Snapshot.fromJson(Map<String, dynamic> json) {
    List<String> decodeStrings(dynamic raw) =>
        raw is List ? raw.map((e) => e.toString()).toList() : const <String>[];

    final rawPreview = json['previewItems'];
    final previewItems = rawPreview is List
        ? rawPreview
              .whereType<Map<String, dynamic>>()
              .map(DryRunPreviewItem.fromJson)
              .toList()
        : const <DryRunPreviewItem>[];

    final rawFailed = json['failedItems'];
    final failedItems = rawFailed is List
        ? rawFailed
              .whereType<Map<String, dynamic>>()
              .map(FailedFileItem.fromJson)
              .toList()
        : const <FailedFileItem>[];

    return RustV2Snapshot(
      phase: (json['phase'] as num?)?.toInt() ?? 1,
      dryRun: json['dryRun'] == true,
      filesScanned: (json['filesScanned'] as num?)?.toInt() ?? 0,
      dirsScanned: (json['dirsScanned'] as num?)?.toInt() ?? 0,
      filesProcessed: (json['filesProcessed'] as num?)?.toInt() ?? 0,
      filesSkipped: (json['filesSkipped'] as num?)?.toInt() ?? 0,
      filesAlreadyExist: (json['filesAlreadyExist'] as num?)?.toInt() ?? 0,
      skippedByFilter: (json['skippedByFilter'] as num?)?.toInt() ?? 0,
      conflictCount: (json['conflictCount'] as num?)?.toInt() ?? 0,
      verifiedFiles: (json['verifiedFiles'] as num?)?.toInt() ?? 0,
      errors: (json['errors'] as num?)?.toInt() ?? 0,
      bytesScanned: (json['bytesScanned'] as num?)?.toInt() ?? 0,
      bytesProcessed: (json['bytesProcessed'] as num?)?.toInt() ?? 0,
      bytesPerSec: (json['bytesPerSec'] as num?)?.toInt() ?? 0,
      currentDirName: json['currentDirName'] as String? ?? '',
      latestFileName: json['latestFileName'] as String? ?? '',
      isDone: json['isDone'] == true,
      criticalError: json['criticalError'] as String?,
      quarantineManifestPath: json['quarantineManifestPath'] as String?,
      logs: decodeStrings(json['logs']),
      errorLogs: decodeStrings(json['errorLogs']),
      previewItems: previewItems,
      failedItems: failedItems,
    );
  }
}

class _AllocatedOptionsV2 {
  final Pointer<EngineOptionsV2C> ptr;
  final List<Pointer<NativeType>> allocs;

  _AllocatedOptionsV2(this.ptr, this.allocs);

  void free() {
    for (final p in allocs) {
      if (p != nullptr) calloc.free(p);
    }
    calloc.free(ptr);
  }
}

_AllocatedOptionsV2 _allocOptionsV2(EngineV2Options options) {
  final optsPtr = calloc<EngineOptionsV2C>();
  final allocs = <Pointer<NativeType>>[];

  Pointer<Utf8> optStr(String? value) {
    if (value == null || value.trim().isEmpty) return nullptr;
    final p = value.trim().toNativeUtf8();
    allocs.add(p);
    return p;
  }

  optsPtr.ref.dryRun = options.dryRun ? 1 : 0;
  optsPtr.ref.conflictPolicy = options.conflictPolicy.code;
  optsPtr.ref.verifyMode = options.verifyMode.code;
  optsPtr.ref.maxBytesPerSec = options.maxBytesPerSec < 0
      ? 0
      : options.maxBytesPerSec;
  optsPtr.ref.minSizeBytes = options.minSizeBytes < 0
      ? 0
      : options.minSizeBytes;
  optsPtr.ref.maxSizeBytes = options.maxSizeBytes < 0
      ? 0
      : options.maxSizeBytes;
  optsPtr.ref.includePatterns = optStr(options.includePatterns);
  optsPtr.ref.excludePatterns = optStr(options.excludePatterns);
  optsPtr.ref.categoryMask = options.categoryMask;
  optsPtr.ref.workerCount = options.workerCount < 0 ? 0 : options.workerCount;
  optsPtr.ref.quarantineDir = optStr(options.quarantineDir);
  optsPtr.ref.runId = optStr(options.runId);

  return _AllocatedOptionsV2(optsPtr, allocs);
}

class RustV2Job {
  Pointer<Void>? _handle;
  bool _disposed = false;

  RustV2Job._(this._handle);

  static RustV2Job startTransfer({
    required String sourcePath,
    required String destPath,
    required bool enableAgeFilter,
    required int ageThresholdEpochMs,
    required bool enableDateRange,
    required int fromInclusiveEpochMs,
    required int toExclusiveEpochMs,
    required bool excludeSubfolders,
    int logInterval = 100,
    EngineV2Options options = const EngineV2Options(),
  }) {
    final cfg = calloc<TransferConfigC>();
    final srcPtr = sourcePath.toNativeUtf8();
    final dstPtr = destPath.toNativeUtf8();
    final opts = _allocOptionsV2(options);

    try {
      cfg.ref.sourcePath = srcPtr;
      cfg.ref.destPath = dstPtr;
      cfg.ref.lastScannedDir = nullptr;
      cfg.ref.enableAgeFilter = enableAgeFilter ? 1 : 0;
      cfg.ref.ageThresholdEpochMs = ageThresholdEpochMs;
      cfg.ref.enableDateRange = enableDateRange ? 1 : 0;
      cfg.ref.fromInclusiveEpochMs = fromInclusiveEpochMs;
      cfg.ref.toExclusiveEpochMs = toExclusiveEpochMs;
      cfg.ref.excludeSubfolders = excludeSubfolders ? 1 : 0;
      cfg.ref.initialFilesMoved = 0;
      cfg.ref.initialErrors = 0;
      cfg.ref.logInterval = logInterval <= 0 ? 100 : logInterval;

      final handle = transferEngineStartV2(cfg, opts.ptr);
      if (handle == nullptr) {
        throw StateError('Failed to start native Rust transfer v2 engine');
      }
      return RustV2Job._(handle);
    } finally {
      opts.free();
      calloc.free(srcPtr);
      calloc.free(dstPtr);
      calloc.free(cfg);
    }
  }

  static RustV2Job startCopy({
    required String sourcePath,
    required String destPath,
    required bool enableAgeFilter,
    required int ageThresholdEpochMs,
    required bool enableDateRange,
    required int fromInclusiveEpochMs,
    required int toExclusiveEpochMs,
    int logInterval = 100,
    EngineV2Options options = const EngineV2Options(),
  }) {
    final cfg = calloc<CopyConfigC>();
    final srcPtr = sourcePath.toNativeUtf8();
    final dstPtr = destPath.toNativeUtf8();
    final opts = _allocOptionsV2(options);

    try {
      cfg.ref.sourcePath = srcPtr;
      cfg.ref.destPath = dstPtr;
      cfg.ref.progressFilePath = nullptr;
      cfg.ref.completedDirsSerialized = nullptr;
      cfg.ref.lastProcessedSerialized = nullptr;
      cfg.ref.enableAgeFilter = enableAgeFilter ? 1 : 0;
      cfg.ref.ageThresholdEpochMs = ageThresholdEpochMs;
      cfg.ref.enableDateRange = enableDateRange ? 1 : 0;
      cfg.ref.fromInclusiveEpochMs = fromInclusiveEpochMs;
      cfg.ref.toExclusiveEpochMs = toExclusiveEpochMs;
      cfg.ref.initialCopied = 0;
      cfg.ref.initialSkipped = 0;
      cfg.ref.initialAlreadyExist = 0;
      cfg.ref.initialErrors = 0;
      cfg.ref.initialInspected = 0;
      cfg.ref.logInterval = logInterval <= 0 ? 100 : logInterval;

      final handle = copyEngineStartV2(cfg, opts.ptr);
      if (handle == nullptr) {
        throw StateError('Failed to start native Rust copy v2 engine');
      }
      return RustV2Job._(handle);
    } finally {
      opts.free();
      calloc.free(srcPtr);
      calloc.free(dstPtr);
      calloc.free(cfg);
    }
  }

  static RustV2Job startDelete({
    required String targetPath,
    required List<int> flatEpochRangesMs,
    int logInterval = 100,
    EngineV2Options options = const EngineV2Options(),
  }) {
    final cfg = calloc<DeleteConfigC>();
    final targetPtr = targetPath.toNativeUtf8();
    final pairCount = flatEpochRangesMs.length ~/ 2;
    final Pointer<Int64> rangesPtr = pairCount > 0
        ? calloc<Int64>(pairCount * 2)
        : nullptr;
    final opts = _allocOptionsV2(options);

    try {
      if (pairCount > 0) {
        for (int i = 0; i < pairCount * 2; i++) {
          rangesPtr[i] = flatEpochRangesMs[i];
        }
      }
      cfg.ref.targetPath = targetPtr;
      cfg.ref.logInterval = logInterval <= 0 ? 100 : logInterval;
      cfg.ref.rangesPtr = rangesPtr;
      cfg.ref.rangesLen = pairCount;

      final handle = deleteEngineStartV2(cfg, opts.ptr);
      if (handle == nullptr) {
        throw StateError('Failed to start native Rust delete v2 engine');
      }
      return RustV2Job._(handle);
    } finally {
      opts.free();
      if (rangesPtr != nullptr) calloc.free(rangesPtr);
      calloc.free(targetPtr);
      calloc.free(cfg);
    }
  }

  /// Retries an explicit list of failed files (`opCode`: 0=Transfer, 1=Copy, 2=Delete).
  static RustV2Job startRetryList({
    required int opCode,
    required List<FailedFileItem> items,
    EngineV2Options options = const EngineV2Options(),
  }) {
    final serialized = items
        .map((e) => e.dest.isEmpty ? e.src : '${e.src}\t${e.dest}')
        .join('\n');
    final pairsPtr = serialized.toNativeUtf8();
    final opts = _allocOptionsV2(options);

    try {
      final handle = engineV2StartRetryList(opCode, pairsPtr, opts.ptr);
      if (handle == nullptr) {
        throw StateError('Failed to start native Rust retry job');
      }
      return RustV2Job._(handle);
    } finally {
      opts.free();
      calloc.free(pairsPtr);
    }
  }

  bool get isDisposed => _disposed;

  RustV2Snapshot poll() {
    final handle = _handle;
    if (_disposed || handle == null || handle == nullptr) {
      throw StateError('RustV2Job has been disposed');
    }
    final jsonPtr = engineV2Poll(handle);
    if (jsonPtr == nullptr) {
      throw StateError('engine_v2_poll returned null');
    }
    try {
      final decoded =
          jsonDecode(jsonPtr.toDartString()) as Map<String, dynamic>;
      return RustV2Snapshot.fromJson(decoded);
    } finally {
      transferEngineFreeString(jsonPtr);
    }
  }

  void pause() {
    final handle = _handle;
    if (!_disposed && handle != null && handle != nullptr) {
      engineV2Pause(handle);
    }
  }

  void resume() {
    final handle = _handle;
    if (!_disposed && handle != null && handle != nullptr) {
      engineV2Resume(handle);
    }
  }

  void stop() {
    final handle = _handle;
    if (!_disposed && handle != null && handle != nullptr) {
      engineV2Stop(handle);
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final handle = _handle;
    _handle = null;
    if (handle != null && handle != nullptr) {
      engineV2Destroy(handle);
    }
  }
}

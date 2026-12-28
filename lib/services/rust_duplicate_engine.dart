// Gene - Dec, 28, 2026: High-level Dart wrapper for the native 3-stage Rust duplicate file scanner.
import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';

import '../models/engine_options.dart';
import 'rust_transfer_bindings.dart';

class RustDuplicateSnapshot {
  final int phase;
  final int filesScanned;
  final int dirsScanned;
  final int candidateFiles;
  final int hashedFiles;
  final int bytesScanned;
  final int duplicateGroupCount;
  final int duplicateFileCount;
  final int reclaimableBytes;
  final int errors;
  final String currentDirName;
  final bool isDone;
  final String? criticalError;
  final List<DuplicateFileGroup> groups;

  const RustDuplicateSnapshot({
    required this.phase,
    required this.filesScanned,
    required this.dirsScanned,
    required this.candidateFiles,
    required this.hashedFiles,
    required this.bytesScanned,
    required this.duplicateGroupCount,
    required this.duplicateFileCount,
    required this.reclaimableBytes,
    required this.errors,
    required this.currentDirName,
    required this.isDone,
    required this.criticalError,
    required this.groups,
  });

  String get phaseLabel {
    switch (phase) {
      case 1:
        return 'Scanning folders & sizes';
      case 2:
        return 'Computing fast partial hashes';
      case 3:
        return 'Verifying SHA-256 matches';
      case 4:
        return 'Done';
      default:
        return 'Preparing';
    }
  }

  factory RustDuplicateSnapshot.fromJson(Map<String, dynamic> json) {
    final rawGroups = json['groups'];
    final groups = rawGroups is List
        ? rawGroups
              .whereType<Map<String, dynamic>>()
              .map(DuplicateFileGroup.fromJson)
              .toList()
        : const <DuplicateFileGroup>[];

    return RustDuplicateSnapshot(
      phase: (json['phase'] as num?)?.toInt() ?? 1,
      filesScanned: (json['filesScanned'] as num?)?.toInt() ?? 0,
      dirsScanned: (json['dirsScanned'] as num?)?.toInt() ?? 0,
      candidateFiles: (json['candidateFiles'] as num?)?.toInt() ?? 0,
      hashedFiles: (json['hashedFiles'] as num?)?.toInt() ?? 0,
      bytesScanned: (json['bytesScanned'] as num?)?.toInt() ?? 0,
      duplicateGroupCount: (json['duplicateGroupCount'] as num?)?.toInt() ?? 0,
      duplicateFileCount: (json['duplicateFileCount'] as num?)?.toInt() ?? 0,
      reclaimableBytes: (json['reclaimableBytes'] as num?)?.toInt() ?? 0,
      errors: (json['errors'] as num?)?.toInt() ?? 0,
      currentDirName: json['currentDirName'] as String? ?? '',
      isDone: json['isDone'] == true,
      criticalError: json['criticalError'] as String?,
      groups: groups,
    );
  }
}

class RustDuplicateJob {
  Pointer<Void>? _handle;
  bool _disposed = false;

  RustDuplicateJob._(this._handle);

  static RustDuplicateJob start({
    required List<String> roots,
    int minSizeBytes = 0,
    int maxSizeBytes = 0,
    String includePatterns = '',
    String excludePatterns = '',
    int includeMask = EngineV2Options.allCategoriesMask,
    bool includeEmptyFiles = false,
    int workerCount = 0,
  }) {
    final serialized = roots
        .map((r) => r.trim())
        .where((r) => r.isNotEmpty)
        .join('\n');
    if (serialized.isEmpty) {
      throw ArgumentError('At least one root directory is required');
    }

    final cfg = calloc<DuplicateConfigC>();
    final rootsPtr = serialized.toNativeUtf8();
    final incPtr = includePatterns.trim().isNotEmpty
        ? includePatterns.trim().toNativeUtf8()
        : nullptr;
    final excPtr = excludePatterns.trim().isNotEmpty
        ? excludePatterns.trim().toNativeUtf8()
        : nullptr;

    try {
      cfg.ref.rootsSerialized = rootsPtr;
      cfg.ref.minSizeBytes = minSizeBytes < 0 ? 0 : minSizeBytes;
      cfg.ref.maxSizeBytes = maxSizeBytes < 0 ? 0 : maxSizeBytes;
      cfg.ref.includePatterns = incPtr;
      cfg.ref.excludePatterns = excPtr;
      cfg.ref.includeMask = includeMask;
      cfg.ref.includeEmptyFiles = includeEmptyFiles ? 1 : 0;
      cfg.ref.workerCount = workerCount < 0 ? 0 : workerCount;

      final handle = duplicateEngineStart(cfg);
      if (handle == nullptr) {
        throw StateError('Failed to start native Rust duplicate scanner');
      }
      return RustDuplicateJob._(handle);
    } finally {
      calloc.free(rootsPtr);
      if (incPtr != nullptr) calloc.free(incPtr);
      if (excPtr != nullptr) calloc.free(excPtr);
      calloc.free(cfg);
    }
  }

  bool get isDisposed => _disposed;

  RustDuplicateSnapshot poll() {
    final handle = _handle;
    if (_disposed || handle == null || handle == nullptr) {
      throw StateError('RustDuplicateJob has been disposed');
    }
    final ptr = duplicateEnginePoll(handle);
    if (ptr == nullptr) {
      throw StateError('duplicate_engine_poll returned null');
    }
    try {
      final decoded = jsonDecode(ptr.toDartString()) as Map<String, dynamic>;
      return RustDuplicateSnapshot.fromJson(decoded);
    } finally {
      transferEngineFreeString(ptr);
    }
  }

  void stop() {
    final handle = _handle;
    if (!_disposed && handle != null && handle != nullptr) {
      duplicateEngineStop(handle);
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final handle = _handle;
    _handle = null;
    if (handle != null && handle != nullptr) {
      duplicateEngineDestroy(handle);
    }
  }
}

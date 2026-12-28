// Gene - Dec, 28, 2026: Quarantine run discovery, restore, and purge service backed by native Rust FFI.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import '../models/engine_options.dart';
import 'global_db_service.dart';
import 'rust_transfer_bindings.dart';

class QuarantineService {
  static final QuarantineService _instance = QuarantineService._internal();
  factory QuarantineService() => _instance;
  QuarantineService._internal();

  static const String folderName = '.files_utility_quarantine';

  String defaultQuarantineRoot({String? targetDir}) {
    if (targetDir != null && targetDir.trim().isNotEmpty) {
      return p.join(targetDir.trim(), folderName);
    }
    final appDir =
        GlobalDbService().appDirPath ??
        p.join(Directory.systemTemp.path, 'files_utility');
    return p.join(appDir, 'quarantine');
  }

  /// Lists all quarantine runs containing a valid `manifest.json` under [quarantineRoots].
  Future<List<QuarantineRunSummary>> listRuns({
    List<String> extraRoots = const [],
  }) async {
    final roots = <String>{
      defaultQuarantineRoot(),
      ...extraRoots.map((e) => e.trim()).where((e) => e.isNotEmpty),
    };

    final runs = <QuarantineRunSummary>[];
    for (final rootPath in roots) {
      final dir = Directory(rootPath);
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! Directory) continue;
        final manifestFile = File(p.join(entity.path, 'manifest.json'));
        if (!await manifestFile.exists()) continue;
        try {
          final decoded =
              jsonDecode(await manifestFile.readAsString())
                  as Map<String, dynamic>;
          final createdAtMs = (decoded['createdAtMs'] as num?)?.toInt() ?? 0;
          runs.add(
            QuarantineRunSummary(
              runId: decoded['runId'] as String? ?? p.basename(entity.path),
              manifestPath: manifestFile.path,
              runDir: entity.path,
              targetRoot: decoded['targetRoot'] as String? ?? '',
              createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
              totalBytes: (decoded['totalBytes'] as num?)?.toInt() ?? 0,
              entryCount: (decoded['entryCount'] as num?)?.toInt() ?? 0,
            ),
          );
        } catch (_) {}
      }
    }

    runs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return runs;
  }

  /// Restores all files in a quarantined run back to their original paths.
  QuarantineActionResult restoreRun(
    String manifestPath, {
    bool overwrite = false,
  }) {
    final ptr = manifestPath.toNativeUtf8();
    try {
      final resPtr = quarantineRestoreRun(ptr, overwrite ? 1 : 0);
      if (resPtr == nullptr) {
        return const QuarantineActionResult(
          processed: 0,
          skipped: 0,
          errors: 1,
          bytesAffected: 0,
          errorLogs: ['Native restore call returned null'],
        );
      }
      try {
        final decoded =
            jsonDecode(resPtr.toDartString()) as Map<String, dynamic>;
        return QuarantineActionResult.fromJson(decoded);
      } finally {
        transferEngineFreeString(resPtr);
      }
    } finally {
      calloc.free(ptr);
    }
  }

  /// Permanently purges a quarantined run folder.
  QuarantineActionResult purgeRun(String runDir) {
    final ptr = runDir.toNativeUtf8();
    try {
      final resPtr = quarantinePurgeRun(ptr);
      if (resPtr == nullptr) {
        return const QuarantineActionResult(
          processed: 0,
          skipped: 0,
          errors: 1,
          bytesAffected: 0,
          errorLogs: ['Native purge call returned null'],
        );
      }
      try {
        final decoded =
            jsonDecode(resPtr.toDartString()) as Map<String, dynamic>;
        return QuarantineActionResult.fromJson(decoded);
      } finally {
        transferEngineFreeString(resPtr);
      }
    } finally {
      calloc.free(ptr);
    }
  }
}

// Gene - Dec, 28, 2026: End-to-end Dart FFI tests for Rust engine_v2, disk preflight, hashing, quarantine, and duplicate scanning.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:files_utility/models/engine_options.dart';
import 'package:files_utility/services/quarantine_service.dart';
import 'package:files_utility/services/rust_duplicate_engine.dart';
import 'package:files_utility/services/rust_v2_engine.dart';

Future<RustV2Snapshot> _waitV2(RustV2Job job) async {
  for (int i = 0; i < 300; i++) {
    final snap = job.poll();
    if (snap.isDone) return snap;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  throw StateError('Timed out waiting for RustV2Job');
}

Future<RustDuplicateSnapshot> _waitDup(RustDuplicateJob job) async {
  for (int i = 0; i < 300; i++) {
    final snap = job.poll();
    if (snap.isDone) return snap;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  throw StateError('Timed out waiting for RustDuplicateJob');
}

void main() {
  late Directory tempRoot;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('fu_v2_ffi_test_');
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('NativeDiskPreflight returns free bytes and SHA-256 digest', () async {
    final freeBytes = NativeDiskPreflight.getFreeBytes(tempRoot.path);
    expect(freeBytes, isNotNull);
    expect(freeBytes!, greaterThan(0));

    final sample = File(p.join(tempRoot.path, 'abc.txt'));
    await sample.writeAsString('abc');

    final sha = NativeDiskPreflight.hashFile(sample.path, VerifyMode.sha256);
    expect(
      sha,
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
    final fnv = NativeDiskPreflight.hashFile(
      sample.path,
      VerifyMode.fastHash64,
    );
    expect(fnv, isNotNull);
    expect(fnv!.length, 16);
  });

  test(
    'RustV2Job Copy dry-run simulates filters without touching disk',
    () async {
      final src = Directory(p.join(tempRoot.path, 'src'));
      final dst = Directory(p.join(tempRoot.path, 'dst'));
      await src.create(recursive: true);
      await File(
        p.join(src.path, 'keep.pdf'),
      ).writeAsBytes(List.filled(2048, 7));
      await File(
        p.join(src.path, 'small.pdf'),
      ).writeAsBytes(List.filled(100, 1));
      await File(
        p.join(src.path, 'skip.tmp'),
      ).writeAsBytes(List.filled(2048, 2));

      final job = RustV2Job.startCopy(
        sourcePath: src.path,
        destPath: dst.path,
        enableAgeFilter: false,
        ageThresholdEpochMs: 0,
        enableDateRange: false,
        fromInclusiveEpochMs: 0,
        toExclusiveEpochMs: 0,
        options: const EngineV2Options(
          dryRun: true,
          minSizeBytes: 1024,
          excludePatterns: '*.tmp',
        ),
      );
      try {
        final snap = await _waitV2(job);
        expect(snap.dryRun, isTrue);
        expect(snap.filesProcessed, 1);
        expect(snap.skippedByFilter, 2);
        expect(snap.bytesProcessed, 2048);
        expect(snap.previewItems.length, 1);
        expect(snap.previewItems.first.action, 'copy');
        expect(await dst.exists(), isFalse);
      } finally {
        job.dispose();
      }
    },
  );

  test(
    'RustV2Job Transfer supports AutoRename, SHA-256 verify, and byte telemetry',
    () async {
      final src = Directory(p.join(tempRoot.path, 'src'));
      final dst = Directory(p.join(tempRoot.path, 'dst'));
      await src.create(recursive: true);
      await dst.create(recursive: true);
      await File(p.join(src.path, 'doc.txt')).writeAsString('incoming-content');
      await File(p.join(dst.path, 'doc.txt')).writeAsString('old-content');

      final job = RustV2Job.startTransfer(
        sourcePath: src.path,
        destPath: dst.path,
        enableAgeFilter: false,
        ageThresholdEpochMs: 0,
        enableDateRange: false,
        fromInclusiveEpochMs: 0,
        toExclusiveEpochMs: 0,
        excludeSubfolders: false,
        options: const EngineV2Options(
          conflictPolicy: ConflictPolicy.autoRename,
          verifyMode: VerifyMode.sha256,
        ),
      );
      try {
        final snap = await _waitV2(job);
        expect(snap.errors, 0);
        expect(snap.filesProcessed, 1);
        expect(snap.verifiedFiles, 1);
        expect(snap.conflictCount, 1);
        expect(snap.bytesProcessed, 'incoming-content'.length);
        expect(await File(p.join(src.path, 'doc.txt')).exists(), isFalse);
        expect(
          await File(p.join(dst.path, 'doc.txt')).readAsString(),
          'old-content',
        );
        expect(
          await File(p.join(dst.path, 'doc (1).txt')).readAsString(),
          'incoming-content',
        );
      } finally {
        job.dispose();
      }
    },
  );

  test(
    'RustV2Job Delete quarantine stages files and QuarantineService restores and purges',
    () async {
      final target = Directory(p.join(tempRoot.path, 'target'));
      final quarBase = Directory(
        p.join(tempRoot.path, '.files_utility_quarantine'),
      );
      await target.create(recursive: true);
      final doomed = File(p.join(target.path, 'nested', 'old.log'));
      await doomed.parent.create(recursive: true);
      await doomed.writeAsString('recoverable-log');

      final job = RustV2Job.startDelete(
        targetPath: target.path,
        flatEpochRangesMs: [
          0,
          DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch,
        ],
        options: EngineV2Options(
          quarantineDir: quarBase.path,
          runId: 'run_ffi_001',
        ),
      );
      late RustV2Snapshot snap;
      try {
        snap = await _waitV2(job);
      } finally {
        job.dispose();
      }

      expect(snap.filesProcessed, 1);
      expect(snap.quarantineManifestPath, isNotNull);
      expect(await doomed.exists(), isFalse);

      final svc = QuarantineService();
      final runs = await svc.listRuns(extraRoots: [quarBase.path]);
      expect(runs.length, 1);
      expect(runs.first.runId, 'run_ffi_001');
      expect(runs.first.entryCount, 1);

      final restore = svc.restoreRun(runs.first.manifestPath);
      expect(restore.processed, 1);
      expect(restore.errors, 0);
      expect(await doomed.exists(), isTrue);
      expect(await doomed.readAsString(), 'recoverable-log');
    },
  );

  test(
    'RustDuplicateJob finds exact SHA-256 duplicates across folders',
    () async {
      final dirA = Directory(p.join(tempRoot.path, 'a'));
      final dirB = Directory(p.join(tempRoot.path, 'b'));
      await dirA.create(recursive: true);
      await dirB.create(recursive: true);

      final dupData = List<int>.generate(10000, (i) => i % 251);
      final diffData = List<int>.from(dupData)..[5000] = 255;

      await File(p.join(dirA.path, 'one.dat')).writeAsBytes(dupData);
      await File(p.join(dirB.path, 'two.dat')).writeAsBytes(dupData);
      await File(p.join(dirB.path, 'diff.dat')).writeAsBytes(diffData);

      final job = RustDuplicateJob.start(roots: [dirA.path, dirB.path]);
      try {
        final snap = await _waitDup(job);
        expect(snap.criticalError, isNull);
        expect(snap.duplicateGroupCount, 1);
        expect(snap.duplicateFileCount, 2);
        expect(snap.reclaimableBytes, 10000);
        expect(snap.groups.length, 1);
        expect(snap.groups.first.files.length, 2);
      } finally {
        job.dispose();
      }
    },
  );
}

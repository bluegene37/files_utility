// Gene - Dec, 28, 2026: Pure-Dart headless CLI entrypoint (zero package:flutter imports) backed by Drift SQLite and native Rust FFI.
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:files_utility/database/app_database.dart';
import 'package:files_utility/models/engine_options.dart';
import 'package:files_utility/models/pipeline_workflow.dart';
import 'package:files_utility/services/rust_duplicate_engine.dart';
import 'package:files_utility/services/rust_file_engines.dart';
import 'package:files_utility/services/rust_v2_engine.dart';

const String _cliUsage = '''
Files Utility Headless CLI (Pure Dart + Native Rust Engine)

Usage:
  dart run bin/files_utility_cli.dart --op <transfer|copy|count|duplicates|pipeline> [options]

Options:
  --profile <id-or-name>   Saved profile ID or name from files_utility.db
  --op <operation>         transfer | copy | count | duplicates | pipeline
  --pipeline <name>        Saved pipeline name when --op pipeline is used
  --source <path>          Source or target folder path
  --dest <path>            Destination folder path (for copy/transfer)
  --dry-run                Simulate without modifying files on disk
  --verify <mode>          none | size | fast | sha256
  --conflict <policy>      skip | overwrite | newer | larger | rename
  --max-mbps <number>      Bandwidth cap in MB/s (0 = unlimited)
  --include <globs>        Semicolon-separated include patterns
  --exclude <globs>        Semicolon-separated exclude patterns
  --app-dir <dir>          Custom FilesUtility data directory containing files_utility.db
  --json                   Emit machine-readable JSON output
  -h, --help               Show this help text
''';

String _defaultAppDir() {
  final home =
      Platform.environment['HOME'] ??
      Platform.environment['USERPROFILE'] ??
      '.';
  if (Platform.isMacOS) {
    return p.join(
      home,
      'Library',
      'Application Support',
      'dev.genexis.filesutility',
      'FilesUtility',
    );
  }
  if (Platform.isWindows) {
    final appData = Platform.environment['APPDATA'] ?? home;
    return p.join(appData, 'dev.genexis.filesutility', 'FilesUtility');
  }
  final xdg =
      Platform.environment['XDG_DATA_HOME'] ?? p.join(home, '.local', 'share');
  return p.join(xdg, 'dev.genexis.filesutility', 'FilesUtility');
}

void _emit(bool asJson, Map<String, dynamic> payload, String text) {
  if (asJson) {
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(payload));
  } else {
    stdout.writeln(text);
  }
}

Future<void> main(List<String> args) async {
  String? profileQuery;
  String? op;
  String? pipelineName;
  String? sourcePath;
  String? destPath;
  String? appDirOverride;
  bool dryRun = false;
  VerifyMode verifyMode = VerifyMode.none;
  ConflictPolicy conflictPolicy = ConflictPolicy.skip;
  int maxBytesPerSec = 0;
  String includePatterns = '';
  String excludePatterns = '';
  bool jsonOutput = false;
  bool showHelp = false;

  String? nextVal(int i) => (i + 1 < args.length) ? args[i + 1] : null;
  for (int i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '-h':
      case '--help':
        showHelp = true;
      case '--profile':
        profileQuery = nextVal(i);
        i++;
      case '--op':
        op = nextVal(i)?.toLowerCase();
        i++;
      case '--pipeline':
        pipelineName = nextVal(i);
        i++;
      case '--source':
        sourcePath = nextVal(i);
        i++;
      case '--dest':
        destPath = nextVal(i);
        i++;
      case '--app-dir':
        appDirOverride = nextVal(i);
        i++;
      case '--dry-run':
        dryRun = true;
      case '--verify':
        final raw = nextVal(i)?.toLowerCase();
        i++;
        verifyMode = switch (raw) {
          'size' => VerifyMode.sizeOnly,
          'fast' => VerifyMode.fastHash64,
          'sha256' => VerifyMode.sha256,
          _ => VerifyMode.none,
        };
      case '--conflict':
        final raw = nextVal(i)?.toLowerCase();
        i++;
        conflictPolicy = switch (raw) {
          'overwrite' => ConflictPolicy.overwrite,
          'newer' => ConflictPolicy.keepNewer,
          'larger' => ConflictPolicy.keepLarger,
          'rename' => ConflictPolicy.autoRename,
          _ => ConflictPolicy.skip,
        };
      case '--max-mbps':
        final mbps = double.tryParse(nextVal(i) ?? '') ?? 0;
        i++;
        maxBytesPerSec = mbps > 0 ? (mbps * 1024 * 1024).round() : 0;
      case '--include':
        includePatterns = nextVal(i) ?? '';
        i++;
      case '--exclude':
        excludePatterns = nextVal(i) ?? '';
        i++;
      case '--json':
        jsonOutput = true;
    }
  }

  if (showHelp || op == null) {
    _emit(jsonOutput, {'usage': _cliUsage}, _cliUsage);
    exit(showHelp ? 0 : 2);
  }

  AppDatabase? db;
  Map<String, dynamic> profileCfg = const {};
  String profileId = 'default';

  try {
    if (profileQuery != null || op == 'pipeline') {
      final dbDir = appDirOverride ?? _defaultAppDir();
      final dbFile = File(p.join(dbDir, 'files_utility.db'));
      if (!dbFile.existsSync()) {
        _emit(jsonOutput, {
          'error': 'Database not found at ${dbFile.path}',
        }, 'Error: Database not found at ${dbFile.path}');
        exit(2);
      }
      db = AppDatabase.fromFile(dbFile);
      if (profileQuery != null && profileQuery.trim().isNotEmpty) {
        final profiles = await db.fetchAllProfiles();
        final needle = profileQuery.trim().toLowerCase();
        final found = profiles.where(
          (pr) =>
              pr.id.toLowerCase() == needle || pr.name.toLowerCase() == needle,
        );
        if (found.isEmpty) {
          _emit(jsonOutput, {
            'error': 'Profile not found: $profileQuery',
          }, 'Error: Profile not found: $profileQuery');
          exit(2);
        }
        profileId = found.first.id;
      }
      final cfgRows = await db.fetchProfileConfigRows(profileId);
      final map = <String, dynamic>{};
      for (final row in cfgRows) {
        if (row.value != null) map[row.key] = row.value;
      }
      profileCfg = map;
    }

    final engineOpts = EngineV2Options(
      dryRun: dryRun,
      conflictPolicy: conflictPolicy,
      verifyMode: verifyMode,
      maxBytesPerSec: maxBytesPerSec,
      includePatterns: includePatterns,
      excludePatterns: excludePatterns,
    );

    switch (op) {
      case 'count':
        final target =
            sourcePath ??
            profileCfg['count_targetPath']?.toString() ??
            profileCfg['sourcePath']?.toString();
        if (target == null || target.isEmpty) {
          _emit(jsonOutput, {
            'error': 'Missing --source',
          }, 'Error: Missing --source');
          exit(2);
        }
        final job = RustCountJob.start(targetPath: target, logInterval: 500);
        try {
          while (true) {
            final snap = job.poll();
            if (snap.isDone) {
              final hasErr = snap.criticalError != null || snap.errors > 0;
              _emit(
                jsonOutput,
                {
                  'operation': 'count',
                  'files': snap.files,
                  'folders': snap.folders,
                  'totalBytes': snap.totalBytes,
                  'errors': snap.errors,
                },
                'Count: ${snap.files} files, ${snap.folders} folders, ${formatBytesHuman(snap.totalBytes)}, ${snap.errors} errors',
              );
              exit(hasErr ? 1 : 0);
            }
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        } finally {
          job.dispose();
        }

      case 'copy':
      case 'transfer':
        final isTransfer = op == 'transfer';
        final src =
            sourcePath ??
            profileCfg[isTransfer ? 'sourcePath' : 'copy_sourcePath']
                ?.toString();
        final dst =
            destPath ??
            profileCfg[isTransfer ? 'destPath' : 'copy_destPath']?.toString();
        if (src == null || src.isEmpty || dst == null || dst.isEmpty) {
          _emit(jsonOutput, {
            'error': 'Missing --source or --dest',
          }, 'Error: Missing --source or --dest');
          exit(2);
        }
        final job = isTransfer
            ? RustV2Job.startTransfer(
                sourcePath: src,
                destPath: dst,
                enableAgeFilter: false,
                ageThresholdEpochMs: 0,
                enableDateRange: false,
                fromInclusiveEpochMs: 0,
                toExclusiveEpochMs: 0,
                excludeSubfolders: false,
                options: engineOpts,
              )
            : RustV2Job.startCopy(
                sourcePath: src,
                destPath: dst,
                enableAgeFilter: false,
                ageThresholdEpochMs: 0,
                enableDateRange: false,
                fromInclusiveEpochMs: 0,
                toExclusiveEpochMs: 0,
                options: engineOpts,
              );
        try {
          while (true) {
            final snap = job.poll();
            if (snap.isDone) {
              final hasErr = snap.criticalError != null || snap.errors > 0;
              _emit(
                jsonOutput,
                {
                  'operation': op,
                  'dryRun': snap.dryRun,
                  'filesProcessed': snap.filesProcessed,
                  'bytesProcessed': snap.bytesProcessed,
                  'verifiedFiles': snap.verifiedFiles,
                  'errors': snap.errors,
                },
                '${isTransfer ? 'Transfer' : 'Copy'}: ${snap.filesProcessed} files, ${formatBytesHuman(snap.bytesProcessed)}, ${snap.errors} errors',
              );
              exit(hasErr ? 1 : 0);
            }
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        } finally {
          job.dispose();
        }

      case 'duplicates':
        final target = sourcePath ?? profileCfg['count_targetPath']?.toString();
        if (target == null || target.isEmpty) {
          _emit(jsonOutput, {
            'error': 'Missing --source',
          }, 'Error: Missing --source');
          exit(2);
        }
        final job = RustDuplicateJob.start(
          roots: [target],
          includePatterns: includePatterns,
          excludePatterns: excludePatterns,
        );
        try {
          while (true) {
            final snap = job.poll();
            if (snap.isDone) {
              _emit(
                jsonOutput,
                {
                  'operation': 'duplicates',
                  'duplicateGroups': snap.duplicateGroupCount,
                  'duplicateFiles': snap.duplicateFileCount,
                  'reclaimableBytes': snap.reclaimableBytes,
                  'errors': snap.errors,
                },
                'Duplicates: ${snap.duplicateGroupCount} groups (${formatBytesHuman(snap.reclaimableBytes)} reclaimable)',
              );
              exit(snap.errors > 0 || snap.criticalError != null ? 1 : 0);
            }
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        } finally {
          job.dispose();
        }

      case 'pipeline':
        final rows = await db!.fetchPipelines(profileId);
        final wanted = pipelineName?.trim().toLowerCase();
        final matches = rows.where(
          (r) => wanted == null || wanted.isEmpty
              ? r.isEnabled
              : r.name.toLowerCase() == wanted || r.id.toLowerCase() == wanted,
        );
        if (matches.isEmpty) {
          _emit(jsonOutput, {
            'error': 'Pipeline not found',
          }, 'Error: Pipeline not found');
          exit(2);
        }
        final row = matches.first;
        final steps = PipelineWorkflow.decodeStepsJson(row.stepsJson);
        int totalFiles = 0;
        int totalBytes = 0;
        int totalErrors = 0;
        for (final step in steps) {
          if (!step.enabled) continue;
          if (step.type == PipelineStepType.count) {
            final t =
                step.overrides['targetPath']?.toString() ??
                profileCfg['count_targetPath']?.toString();
            if (t == null || t.isEmpty) {
              totalErrors++;
              if (step.stopOnError) break;
              continue;
            }
            final j = RustCountJob.start(targetPath: t, logInterval: 500);
            try {
              while (true) {
                final s = j.poll();
                if (s.isDone) {
                  totalFiles += s.files;
                  totalBytes += s.totalBytes;
                  totalErrors += s.errors;
                  break;
                }
                await Future<void>.delayed(const Duration(milliseconds: 25));
              }
            } finally {
              j.dispose();
            }
          }
        }
        _emit(
          jsonOutput,
          {
            'operation': 'pipeline',
            'pipeline': row.name,
            'totalFiles': totalFiles,
            'totalBytes': totalBytes,
            'totalErrors': totalErrors,
          },
          'Pipeline "${row.name}": $totalFiles files, ${formatBytesHuman(totalBytes)}, $totalErrors errors',
        );
        exit(totalErrors > 0 ? 1 : 0);

      default:
        _emit(jsonOutput, {
          'error': 'Unsupported operation: $op',
        }, 'Error: Unsupported operation: $op');
        exit(2);
    }
  } finally {
    await db?.close();
  }
}

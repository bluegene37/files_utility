// Gene - Dec, 28, 2026: Headless CLI argument parser and execution engine for unattended cron/Task Scheduler runs.
import 'dart:convert';
import 'dart:io';

import '../models/engine_options.dart';
import '../models/pipeline_workflow.dart';
import 'app_sqlite_service.dart';
import 'pipeline_runner.dart';
import 'rust_duplicate_engine.dart';
import 'rust_file_engines.dart';
import 'rust_v2_engine.dart';

class CliRunOptions {
  final String? profile;
  final String? operation;
  final String? pipelineName;
  final String? sourcePath;
  final String? destPath;
  final String? appDirOverride;
  final bool dryRun;
  final VerifyMode verifyMode;
  final ConflictPolicy conflictPolicy;
  final int maxBytesPerSec;
  final String includePatterns;
  final String excludePatterns;
  final String? quarantineDir;
  final bool jsonOutput;
  final bool showHelp;

  const CliRunOptions({
    this.profile,
    this.operation,
    this.pipelineName,
    this.sourcePath,
    this.destPath,
    this.appDirOverride,
    this.dryRun = false,
    this.verifyMode = VerifyMode.none,
    this.conflictPolicy = ConflictPolicy.skip,
    this.maxBytesPerSec = 0,
    this.includePatterns = '',
    this.excludePatterns = '',
    this.quarantineDir,
    this.jsonOutput = false,
    this.showHelp = false,
  });

  static CliRunOptions parse(List<String> args) {
    String? profile;
    String? operation;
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
    String? quarantineDir;
    bool jsonOutput = false;
    bool showHelp = false;

    String? nextVal(int i) => (i + 1 < args.length) ? args[i + 1] : null;

    for (int i = 0; i < args.length; i++) {
      final arg = args[i];
      switch (arg) {
        case '-h':
        case '--help':
          showHelp = true;
        case '--profile':
          profile = nextVal(i);
          i++;
        case '--op':
          operation = nextVal(i)?.toLowerCase();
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
            'size' || 'size_only' => VerifyMode.sizeOnly,
            'fast' || 'fast_hash64' => VerifyMode.fastHash64,
            'sha256' => VerifyMode.sha256,
            _ => VerifyMode.none,
          };
        case '--conflict':
          final raw = nextVal(i)?.toLowerCase();
          i++;
          conflictPolicy = switch (raw) {
            'overwrite' => ConflictPolicy.overwrite,
            'newer' || 'keep_newer' => ConflictPolicy.keepNewer,
            'larger' || 'keep_larger' => ConflictPolicy.keepLarger,
            'rename' || 'auto_rename' => ConflictPolicy.autoRename,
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
        case '--quarantine':
          quarantineDir = nextVal(i);
          i++;
        case '--json':
          jsonOutput = true;
      }
    }

    return CliRunOptions(
      profile: profile,
      operation: operation,
      pipelineName: pipelineName,
      sourcePath: sourcePath,
      destPath: destPath,
      appDirOverride: appDirOverride,
      dryRun: dryRun,
      verifyMode: verifyMode,
      conflictPolicy: conflictPolicy,
      maxBytesPerSec: maxBytesPerSec,
      includePatterns: includePatterns,
      excludePatterns: excludePatterns,
      quarantineDir: quarantineDir,
      jsonOutput: jsonOutput,
      showHelp: showHelp,
    );
  }
}

class CliExecutionResult {
  final int exitCode;
  final Map<String, dynamic> payload;
  final String textSummary;

  const CliExecutionResult({
    required this.exitCode,
    required this.payload,
    required this.textSummary,
  });
}

class HeadlessCliRunner {
  static const String usageText = '''
Files Utility Headless CLI

Usage:
  dart run bin/files_utility_cli.dart --op <transfer|copy|delete|count|duplicates|pipeline> [options]

Options:
  --profile <id-or-name>   Saved profile ID or name (optional when --source/--dest given)
  --op <operation>         transfer | copy | delete | count | duplicates | pipeline
  --pipeline <name>        Pipeline name when --op pipeline is used
  --source <path>          Override source/target path
  --dest <path>            Override destination path
  --dry-run                Simulate without modifying files
  --verify <mode>          none | size | fast | sha256
  --conflict <policy>      skip | overwrite | newer | larger | rename
  --max-mbps <number>      Bandwidth cap in MB/s (0 = unlimited)
  --include <globs>        Semicolon-separated include patterns (e.g. "*.pdf;*.docx")
  --exclude <globs>        Semicolon-separated exclude patterns (e.g. "*.tmp;~*")
  --quarantine <dir>       Quarantine staging folder for safe Delete
  --app-dir <dir>          Custom FilesUtility data directory
  --json                   Print machine-readable JSON summary
  -h, --help               Show this help text

Exit codes:
  0  Completed with zero errors
  1  Completed with file or runtime errors
  2  Invalid arguments or missing configuration
''';

  static Future<CliExecutionResult> execute(List<String> args) async {
    final opts = CliRunOptions.parse(args);
    if (opts.showHelp || opts.operation == null) {
      return CliExecutionResult(
        exitCode: opts.showHelp ? 0 : 2,
        payload: {'usage': usageText},
        textSummary: usageText,
      );
    }

    if (opts.appDirOverride != null && opts.appDirOverride!.isNotEmpty) {
      AppSqliteService().appDirPath = opts.appDirOverride;
    }

    Map<String, dynamic> profileCfg = const {};
    String profileId = 'default';
    String profileName = 'CLI';

    if (opts.profile != null && opts.profile!.trim().isNotEmpty) {
      final profiles = await AppSqliteService().getAllProfiles();
      final needle = opts.profile!.trim().toLowerCase();
      final match = profiles.where(
        (p) => p.id.toLowerCase() == needle || p.name.toLowerCase() == needle,
      );
      if (match.isEmpty) {
        return CliExecutionResult(
          exitCode: 2,
          payload: {'error': 'Profile not found: ${opts.profile}'},
          textSummary: 'Error: Profile not found: ${opts.profile}',
        );
      }
      profileId = match.first.id;
      profileName = match.first.name;
      profileCfg = await AppSqliteService().loadProfileConfig(profileId);
    }

    final engineOpts = EngineV2Options(
      dryRun: opts.dryRun,
      conflictPolicy: opts.conflictPolicy,
      verifyMode: opts.verifyMode,
      maxBytesPerSec: opts.maxBytesPerSec,
      includePatterns: opts.includePatterns,
      excludePatterns: opts.excludePatterns,
      quarantineDir: opts.quarantineDir,
    );

    final op = opts.operation!;
    switch (op) {
      case 'count':
        final target =
            opts.sourcePath ??
            profileCfg['count_targetPath']?.toString() ??
            profileCfg['sourcePath']?.toString();
        if (target == null || target.isEmpty) {
          return const CliExecutionResult(
            exitCode: 2,
            payload: {'error': 'Missing --source path for count'},
            textSummary: 'Error: Missing --source path for count',
          );
        }
        final job = RustCountJob.start(targetPath: target, logInterval: 500);
        try {
          while (true) {
            final snap = job.poll();
            if (snap.isDone) {
              final hasErr = snap.criticalError != null || snap.errors > 0;
              final payload = {
                'operation': 'count',
                'target': target,
                'files': snap.files,
                'folders': snap.folders,
                'totalBytes': snap.totalBytes,
                'errors': snap.errors,
                if (snap.criticalError != null)
                  'criticalError': snap.criticalError,
              };
              return CliExecutionResult(
                exitCode: hasErr ? 1 : 0,
                payload: payload,
                textSummary:
                    'Count finished: ${snap.files} files, ${snap.folders} folders, ${formatBytesHuman(snap.totalBytes)}, ${snap.errors} errors',
              );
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
            opts.sourcePath ??
            profileCfg[isTransfer ? 'sourcePath' : 'copy_sourcePath']
                ?.toString();
        final dst =
            opts.destPath ??
            profileCfg[isTransfer ? 'destPath' : 'copy_destPath']?.toString();
        if (src == null || src.isEmpty || dst == null || dst.isEmpty) {
          return CliExecutionResult(
            exitCode: 2,
            payload: {'error': 'Missing --source or --dest for $op'},
            textSummary: 'Error: Missing --source or --dest for $op',
          );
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
              final payload = {
                'operation': op,
                'dryRun': snap.dryRun,
                'source': src,
                'dest': dst,
                'filesProcessed': snap.filesProcessed,
                'bytesProcessed': snap.bytesProcessed,
                'bytesPerSec': snap.bytesPerSec,
                'skippedByFilter': snap.skippedByFilter,
                'conflictCount': snap.conflictCount,
                'verifiedFiles': snap.verifiedFiles,
                'errors': snap.errors,
                if (snap.criticalError != null)
                  'criticalError': snap.criticalError,
              };
              return CliExecutionResult(
                exitCode: hasErr ? 1 : 0,
                payload: payload,
                textSummary:
                    '${isTransfer ? 'Transfer' : 'Copy'}${snap.dryRun ? ' (DRY RUN)' : ''} finished: ${snap.filesProcessed} files, ${formatBytesHuman(snap.bytesProcessed)}, ${snap.errors} errors',
              );
            }
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        } finally {
          job.dispose();
        }

      case 'duplicates':
        final root =
            opts.sourcePath ??
            profileCfg['count_targetPath']?.toString() ??
            profileCfg['sourcePath']?.toString();
        if (root == null || root.isEmpty) {
          return const CliExecutionResult(
            exitCode: 2,
            payload: {'error': 'Missing --source folder for duplicates scan'},
            textSummary: 'Error: Missing --source folder for duplicates scan',
          );
        }
        final job = RustDuplicateJob.start(
          roots: [root],
          includePatterns: opts.includePatterns,
          excludePatterns: opts.excludePatterns,
        );
        try {
          while (true) {
            final snap = job.poll();
            if (snap.isDone) {
              final hasErr = snap.criticalError != null || snap.errors > 0;
              final payload = {
                'operation': 'duplicates',
                'root': root,
                'filesScanned': snap.filesScanned,
                'duplicateGroups': snap.duplicateGroupCount,
                'duplicateFiles': snap.duplicateFileCount,
                'reclaimableBytes': snap.reclaimableBytes,
                'errors': snap.errors,
              };
              return CliExecutionResult(
                exitCode: hasErr ? 1 : 0,
                payload: payload,
                textSummary:
                    'Duplicates scan finished: ${snap.duplicateGroupCount} groups, ${formatBytesHuman(snap.reclaimableBytes)} reclaimable',
              );
            }
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        } finally {
          job.dispose();
        }

      case 'pipeline':
        final rows = await AppSqliteService().loadPipelines(profileId);
        final wanted = opts.pipelineName?.trim().toLowerCase();
        final match = rows.where(
          (r) => wanted == null || wanted.isEmpty
              ? r.isEnabled
              : r.name.toLowerCase() == wanted || r.id.toLowerCase() == wanted,
        );
        if (match.isEmpty) {
          return CliExecutionResult(
            exitCode: 2,
            payload: {
              'error': 'Pipeline not found: ${opts.pipelineName ?? 'default'}',
            },
            textSummary: 'Error: Pipeline not found',
          );
        }
        final row = match.first;
        final wf = PipelineWorkflow(
          id: row.id,
          profileId: row.profileId,
          name: row.name,
          description: row.description ?? '',
          steps: PipelineWorkflow.decodeStepsJson(
            row.stepsJson,
          ).map((s) => opts.dryRun ? s.copyWith(dryRun: true) : s).toList(),
        );
        final summary = await PipelineRunner().run(
          workflow: wf,
          profileName: profileName,
          profileConfig: profileCfg,
          isCancelled: () => false,
          recordHistory: true,
          sendAlerts: true,
        );
        return CliExecutionResult(
          exitCode: summary.totalErrors > 0 ? 1 : 0,
          payload: summary.toJson(),
          textSummary:
              'Pipeline "${wf.name}" ${summary.status}: ${summary.totalFiles} files, ${formatBytesHuman(summary.totalBytes)}, ${summary.totalErrors} errors',
        );

      default:
        return CliExecutionResult(
          exitCode: 2,
          payload: {'error': 'Unsupported operation: $op'},
          textSummary: 'Error: Unsupported operation "$op"\n\n$usageText',
        );
    }
  }

  static Future<int> runAndPrint(List<String> args) async {
    final opts = CliRunOptions.parse(args);
    final res = await execute(args);
    if (opts.jsonOutput) {
      stdout.writeln(const JsonEncoder.withIndent('  ').convert(res.payload));
    } else {
      stdout.writeln(res.textSummary);
    }
    return res.exitCode;
  }
}

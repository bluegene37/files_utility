// Gene - Dec, 28, 2026: Sequential multi-step pipeline execution engine with stop-on-error, idle gating, history recording, and alerts.
import 'dart:async';

import 'package:uuid/uuid.dart';

import '../models/engine_options.dart';
import '../models/pipeline_workflow.dart';
import '../models/run_record.dart';
import 'app_sqlite_service.dart';
import 'history_service.dart';
import 'notification_service.dart';
import 'rust_duplicate_engine.dart';
import 'rust_file_engines.dart';
import 'rust_v2_engine.dart';
import 'server_activity_monitor.dart';

typedef PipelineStepExecutor =
    Future<PipelineStepRunResult> Function(
      PipelineStep step,
      Map<String, dynamic> profileConfig,
      bool Function() isCancelled,
      void Function(String log) onLog,
    );

class PipelineRunner {
  final PipelineStepExecutor stepExecutor;
  final ServerIdleGate? idleGate;
  final NotificationService notificationService;

  PipelineRunner({
    PipelineStepExecutor? stepExecutor,
    this.idleGate,
    NotificationService? notificationService,
  }) : stepExecutor = stepExecutor ?? executeNativeStep,
       notificationService = notificationService ?? NotificationService();

  Future<PipelineRunSummary> run({
    required PipelineWorkflow workflow,
    required String profileName,
    required Map<String, dynamic> profileConfig,
    required bool Function() isCancelled,
    void Function(int stepIndex, PipelineStepStatus status)? onStepStatus,
    void Function(String log)? onLog,
    bool recordHistory = true,
    bool sendAlerts = true,
  }) async {
    final runId = const Uuid().v4().substring(0, 8).toUpperCase();
    final startTime = DateTime.now();
    final results = <PipelineStepRunResult>[];
    String finalStatus = 'Completed';

    onLog?.call(
      '▶ Starting pipeline "${workflow.name}" (${workflow.steps.length} steps, RunID: $runId)',
    );

    if (workflow.waitForServerIdle && idleGate != null) {
      while (!isCancelled()) {
        final eval = await idleGate!.evaluate(
          idleMinutes: 2,
          sensitivity: ServerActivitySensitivity.normal,
        );
        if (!eval.shouldPause) break;
        onLog?.call(ServerIdleGate.formatWaitingStatus(eval, idleMinutes: 2));
        await Future<void>.delayed(const Duration(seconds: 5));
      }
    }

    for (int i = 0; i < workflow.steps.length; i++) {
      final step = workflow.steps[i];
      if (isCancelled()) {
        finalStatus = 'Stopped';
        results.add(
          PipelineStepRunResult(
            stepId: step.id,
            type: step.type,
            label: step.label,
            status: PipelineStepStatus.stopped,
            message: 'Cancelled before step started',
          ),
        );
        onStepStatus?.call(i, PipelineStepStatus.stopped);
        continue;
      }

      if (!step.enabled) {
        results.add(
          PipelineStepRunResult(
            stepId: step.id,
            type: step.type,
            label: step.label,
            status: PipelineStepStatus.skipped,
            message: 'Step disabled',
          ),
        );
        onStepStatus?.call(i, PipelineStepStatus.skipped);
        onLog?.call('⏭ Skipping disabled step: ${step.label}');
        continue;
      }

      onStepStatus?.call(i, PipelineStepStatus.running);
      onLog?.call('• Step ${i + 1}/${workflow.steps.length}: ${step.label}');

      final stepStart = DateTime.now();
      PipelineStepRunResult stepRes;
      try {
        stepRes = await stepExecutor(
          step,
          profileConfig,
          isCancelled,
          (line) => onLog?.call('  $line'),
        );
      } catch (e) {
        stepRes = PipelineStepRunResult(
          stepId: step.id,
          type: step.type,
          label: step.label,
          status: PipelineStepStatus.failed,
          errors: 1,
          duration: DateTime.now().difference(stepStart),
          message: e.toString(),
        );
      }

      results.add(stepRes);
      onStepStatus?.call(i, stepRes.status);

      if (stepRes.status == PipelineStepStatus.stopped) {
        finalStatus = 'Stopped';
        break;
      }

      final stepFailed =
          stepRes.status == PipelineStepStatus.failed || stepRes.errors > 0;
      if (stepFailed) {
        finalStatus = 'Error';
        onLog?.call(
          '✗ Step "${step.label}" reported errors: ${stepRes.message}',
        );
        if (step.stopOnError) {
          onLog?.call('⛔ Stopping pipeline because stopOnError is enabled.');
          break;
        }
      } else {
        onLog?.call(
          '✓ Step "${step.label}" finished (${stepRes.filesProcessed} files, ${formatBytesHuman(stepRes.bytesProcessed)})',
        );
      }
    }

    final endTime = DateTime.now();
    final summary = PipelineRunSummary(
      runId: runId,
      pipelineId: workflow.id,
      pipelineName: workflow.name,
      startTime: startTime,
      endTime: endTime,
      status: finalStatus,
      stepResults: results,
    );

    if (recordHistory) {
      final elapsedSec = endTime.difference(startTime).inMilliseconds / 1000.0;
      final avgSpeed = elapsedSec > 0.05
          ? (summary.totalBytes / elapsedSec).round()
          : 0;
      await HistoryService().saveRecord(
        RunRecord(
          id: runId,
          operation: 'Pipeline',
          startTime: startTime,
          endTime: endTime,
          filesProcessed: summary.totalFiles,
          errors: summary.totalErrors,
          status: finalStatus,
          configSummary:
              '${workflow.name} (${results.length}/${workflow.steps.length} steps)',
          bytesProcessed: summary.totalBytes,
          avgBytesPerSec: avgSpeed,
        ),
      );
    }

    if (sendAlerts) {
      await notificationService.dispatch(
        JobAlertPayload(
          profileName: profileName,
          operation: 'Pipeline: ${workflow.name}',
          status: finalStatus,
          filesProcessed: summary.totalFiles,
          bytesProcessed: summary.totalBytes,
          errors: summary.totalErrors,
          duration: endTime.difference(startTime),
          summary: '${results.length}/${workflow.steps.length} steps executed',
        ),
      );
    }

    return summary;
  }

  /// Default executor translating a [PipelineStep] into native Rust v2 engine execution.
  static Future<PipelineStepRunResult> executeNativeStep(
    PipelineStep step,
    Map<String, dynamic> cfg,
    bool Function() isCancelled,
    void Function(String log) onLog,
  ) async {
    final started = DateTime.now();
    final ov = step.overrides;

    String? pickStr(String ovKey, String cfgKey) {
      final fromOv = ov[ovKey]?.toString().trim();
      if (fromOv != null && fromOv.isNotEmpty) return fromOv;
      final fromCfg = cfg[cfgKey]?.toString().trim();
      return (fromCfg != null && fromCfg.isNotEmpty) ? fromCfg : null;
    }

    final opts = EngineV2Options(
      dryRun: step.dryRun || ov['dryRun'] == true,
      conflictPolicy: ConflictPolicy.fromStorage(
        ov['conflictPolicy'] as String?,
      ),
      verifyMode: VerifyMode.fromStorage(ov['verifyMode'] as String?),
      maxBytesPerSec: (ov['maxBytesPerSec'] as num?)?.toInt() ?? 0,
      minSizeBytes: (ov['minSizeBytes'] as num?)?.toInt() ?? 0,
      maxSizeBytes: (ov['maxSizeBytes'] as num?)?.toInt() ?? 0,
      includePatterns: ov['includePatterns'] as String? ?? '',
      excludePatterns: ov['excludePatterns'] as String? ?? '',
      quarantineDir: ov['quarantineDir'] as String?,
    );

    switch (step.type) {
      case PipelineStepType.count:
        final target =
            pickStr('targetPath', 'count_targetPath') ??
            pickStr('sourcePath', 'sourcePath');
        if (target == null) {
          return PipelineStepRunResult(
            stepId: step.id,
            type: step.type,
            label: step.label,
            status: PipelineStepStatus.failed,
            errors: 1,
            duration: DateTime.now().difference(started),
            message: 'Count target path is not configured',
          );
        }
        final job = RustCountJob.start(targetPath: target, logInterval: 500);
        try {
          while (true) {
            if (isCancelled()) job.stop();
            final snap = job.poll();
            if (snap.isDone) {
              return PipelineStepRunResult(
                stepId: step.id,
                type: step.type,
                label: step.label,
                status: isCancelled()
                    ? PipelineStepStatus.stopped
                    : (snap.criticalError != null
                          ? PipelineStepStatus.failed
                          : PipelineStepStatus.completed),
                filesProcessed: snap.files,
                bytesProcessed: snap.totalBytes,
                errors: snap.errors + (snap.criticalError != null ? 1 : 0),
                duration: DateTime.now().difference(started),
                message:
                    snap.criticalError ??
                    '${snap.files} files in ${snap.folders} folders (${formatBytesHuman(snap.totalBytes)})',
              );
            }
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        } finally {
          job.dispose();
        }

      case PipelineStepType.copy:
      case PipelineStepType.transfer:
        final isTransfer = step.type == PipelineStepType.transfer;
        final src = pickStr(
          'sourcePath',
          isTransfer ? 'sourcePath' : 'copy_sourcePath',
        );
        final dst = pickStr(
          'destPath',
          isTransfer ? 'destPath' : 'copy_destPath',
        );
        if (src == null || dst == null) {
          return PipelineStepRunResult(
            stepId: step.id,
            type: step.type,
            label: step.label,
            status: PipelineStepStatus.failed,
            errors: 1,
            duration: DateTime.now().difference(started),
            message: 'Source or destination path is not configured',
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
                excludeSubfolders: ov['excludeSubfolders'] == true,
                options: opts,
              )
            : RustV2Job.startCopy(
                sourcePath: src,
                destPath: dst,
                enableAgeFilter: false,
                ageThresholdEpochMs: 0,
                enableDateRange: false,
                fromInclusiveEpochMs: 0,
                toExclusiveEpochMs: 0,
                options: opts,
              );
        try {
          while (true) {
            if (isCancelled()) job.stop();
            final snap = job.poll();
            for (final l in snap.logs) {
              onLog(l);
            }
            if (snap.isDone) {
              if (snap.failedItems.isNotEmpty && !opts.dryRun) {
                await AppSqliteService().saveFailedFiles(
                  runId: 'pipe_${started.millisecondsSinceEpoch}',
                  profileId: 'default',
                  operation: isTransfer ? 'Transfer' : 'Copy',
                  items: snap.failedItems
                      .map(
                        (f) => {
                          'src': f.src,
                          'dest': f.dest,
                          'reason': f.reason,
                        },
                      )
                      .toList(),
                );
              }
              return PipelineStepRunResult(
                stepId: step.id,
                type: step.type,
                label: step.label,
                status: isCancelled()
                    ? PipelineStepStatus.stopped
                    : ((snap.criticalError != null || snap.errors > 0)
                          ? PipelineStepStatus.failed
                          : PipelineStepStatus.completed),
                filesProcessed: snap.filesProcessed,
                bytesProcessed: snap.bytesProcessed,
                errors: snap.errors + (snap.criticalError != null ? 1 : 0),
                duration: DateTime.now().difference(started),
                message:
                    snap.criticalError ??
                    '${snap.filesProcessed} files (${formatBytesHuman(snap.bytesProcessed)})',
              );
            }
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        } finally {
          job.dispose();
        }

      case PipelineStepType.delete:
        final target = pickStr('targetPath', 'delete_targetPath');
        if (target == null) {
          return PipelineStepRunResult(
            stepId: step.id,
            type: step.type,
            label: step.label,
            status: PipelineStepStatus.failed,
            errors: 1,
            duration: DateTime.now().difference(started),
            message: 'Delete target path is not configured',
          );
        }
        final rawRanges = ov['rangesEpochMs'];
        final ranges = rawRanges is List
            ? rawRanges.whereType<num>().map((n) => n.toInt()).toList()
            : <int>[];
        if (ranges.length < 2) {
          return PipelineStepRunResult(
            stepId: step.id,
            type: step.type,
            label: step.label,
            status: PipelineStepStatus.skipped,
            duration: DateTime.now().difference(started),
            message: 'No date range supplied for delete step (skipped safely)',
          );
        }
        final job = RustV2Job.startDelete(
          targetPath: target,
          flatEpochRangesMs: ranges,
          options: opts,
        );
        try {
          while (true) {
            if (isCancelled()) job.stop();
            final snap = job.poll();
            if (snap.isDone) {
              return PipelineStepRunResult(
                stepId: step.id,
                type: step.type,
                label: step.label,
                status: isCancelled()
                    ? PipelineStepStatus.stopped
                    : ((snap.criticalError != null || snap.errors > 0)
                          ? PipelineStepStatus.failed
                          : PipelineStepStatus.completed),
                filesProcessed: snap.filesProcessed,
                bytesProcessed: snap.bytesProcessed,
                errors: snap.errors + (snap.criticalError != null ? 1 : 0),
                duration: DateTime.now().difference(started),
                message:
                    snap.criticalError ??
                    '${snap.filesProcessed} files (${formatBytesHuman(snap.bytesProcessed)})',
              );
            }
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        } finally {
          job.dispose();
        }

      case PipelineStepType.duplicates:
        final root =
            pickStr('targetPath', 'count_targetPath') ??
            pickStr('sourcePath', 'sourcePath');
        if (root == null) {
          return PipelineStepRunResult(
            stepId: step.id,
            type: step.type,
            label: step.label,
            status: PipelineStepStatus.failed,
            errors: 1,
            duration: DateTime.now().difference(started),
            message: 'Duplicate scan folder is not configured',
          );
        }
        final job = RustDuplicateJob.start(roots: [root]);
        try {
          while (true) {
            if (isCancelled()) job.stop();
            final snap = job.poll();
            if (snap.isDone) {
              return PipelineStepRunResult(
                stepId: step.id,
                type: step.type,
                label: step.label,
                status: isCancelled()
                    ? PipelineStepStatus.stopped
                    : (snap.criticalError != null
                          ? PipelineStepStatus.failed
                          : PipelineStepStatus.completed),
                filesProcessed: snap.duplicateFileCount,
                bytesProcessed: snap.reclaimableBytes,
                errors: snap.errors + (snap.criticalError != null ? 1 : 0),
                duration: DateTime.now().difference(started),
                message:
                    snap.criticalError ??
                    '${snap.duplicateGroupCount} groups (${formatBytesHuman(snap.reclaimableBytes)} reclaimable)',
              );
            }
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        } finally {
          job.dispose();
        }

      case PipelineStepType.ftp:
        return PipelineStepRunResult(
          stepId: step.id,
          type: step.type,
          label: step.label,
          status: PipelineStepStatus.skipped,
          duration: DateTime.now().difference(started),
          message:
              'FTP step requires interactive or configured FTP runner binding',
        );
    }
  }
}

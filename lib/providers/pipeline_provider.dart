// Gene - Dec, 28, 2026: ChangeNotifier provider managing per-profile multi-step pipelines, scheduling, and live execution state.
import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../models/pipeline_workflow.dart';
import '../services/app_sqlite_service.dart';
import '../services/global_db_service.dart';
import '../services/local_db_service.dart';
import '../services/pipeline_runner.dart';
import '../services/server_activity_monitor.dart';

class PipelineProvider extends ChangeNotifier {
  final PipelineRunner _runner;
  final List<PipelineWorkflow> _pipelines = [];
  final List<String> _logs = [];
  final Map<int, PipelineStepStatus> _liveStepStatuses = {};

  bool _isRunning = false;
  bool _stopRequested = false;
  String? _activePipelineId;
  String? _activePipelineName;
  PipelineRunSummary? _lastSummary;
  Timer? _scheduleTimer;
  final Map<String, String> _lastScheduledMinuteTriggered = {};

  // Gene - Dec, 28, 2026: Allow disabling auto-load and schedule watcher in widget tests to avoid FakeAsync hangs.
  PipelineProvider({
    PipelineRunner? runner,
    bool loadOnInit = true,
    bool enableScheduleWatcher = true,
  }) : _runner = runner ?? PipelineRunner(idleGate: ServerIdleGate()) {
    if (loadOnInit) {
      loadForCurrentProfile();
    }
    if (enableScheduleWatcher) {
      _startScheduleWatcher();
    }
  }

  List<PipelineWorkflow> get pipelines => List.unmodifiable(_pipelines);
  List<String> get logs => List.unmodifiable(_logs);
  Map<int, PipelineStepStatus> get liveStepStatuses =>
      Map.unmodifiable(_liveStepStatuses);
  bool get isRunning => _isRunning;
  String? get activePipelineId => _activePipelineId;
  String? get activePipelineName => _activePipelineName;
  PipelineRunSummary? get lastSummary => _lastSummary;

  void _startScheduleWatcher() {
    _scheduleTimer?.cancel();
    _scheduleTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkScheduledPipelines(DateTime.now());
    });
  }

  void _checkScheduledPipelines(DateTime now) {
    if (_isRunning) return;
    final minuteKey =
        '${now.year}-${now.month}-${now.day}-${now.hour}:${now.minute}';
    for (final wf in _pipelines) {
      if (!wf.isEnabled || !wf.scheduleEnabled) continue;
      if (!wf.scheduleDays.contains(now.weekday)) continue;
      if (wf.scheduleHour != now.hour || wf.scheduleMinute != now.minute) {
        continue;
      }
      if (_lastScheduledMinuteTriggered[wf.id] == minuteKey) continue;
      _lastScheduledMinuteTriggered[wf.id] = minuteKey;
      unawaited(runPipeline(wf));
      break;
    }
  }

  Future<void> loadForCurrentProfile() async {
    final profileId = LocalDbService().currentProfileId;
    try {
      final rows = await AppSqliteService().loadPipelines(profileId);
      _pipelines
        ..clear()
        ..addAll(rows.map(_rowToWorkflow));
      notifyListeners();
    } catch (_) {}
  }

  PipelineWorkflow _rowToWorkflow(PipelineRow row) {
    Map<String, dynamic> sched = const {};
    if (row.scheduleJson != null && row.scheduleJson!.isNotEmpty) {
      try {
        final decoded = jsonDecode(row.scheduleJson!);
        if (decoded is Map) sched = Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    final rawDays = sched['scheduleDays'];
    final days = rawDays is List
        ? rawDays.whereType<num>().map((n) => n.toInt().clamp(1, 7)).toList()
        : const [1, 2, 3, 4, 5];

    return PipelineWorkflow(
      id: row.id,
      profileId: row.profileId,
      name: row.name,
      description: row.description ?? '',
      steps: PipelineWorkflow.decodeStepsJson(row.stepsJson),
      isEnabled: row.isEnabled,
      scheduleEnabled: sched['scheduleEnabled'] == true,
      scheduleDays: days,
      scheduleHour: ((sched['scheduleHour'] as num?)?.toInt() ?? 2).clamp(
        0,
        23,
      ),
      scheduleMinute: ((sched['scheduleMinute'] as num?)?.toInt() ?? 0).clamp(
        0,
        59,
      ),
      waitForServerIdle: sched['waitForServerIdle'] == true,
      lastRunAt: row.lastRunAt != null
          ? DateTime.tryParse(row.lastRunAt!)
          : null,
      updatedAt: row.updatedAt != null
          ? DateTime.tryParse(row.updatedAt!)
          : null,
    );
  }

  Future<PipelineWorkflow> savePipeline(PipelineWorkflow workflow) async {
    final profileId = LocalDbService().currentProfileId;
    final now = DateTime.now().toUtc();
    final id = workflow.id.trim().isEmpty ? const Uuid().v4() : workflow.id;
    final normalized = workflow.copyWith(
      id: id,
      profileId: profileId,
      updatedAt: now,
    );

    await AppSqliteService().savePipelineRow(
      PipelinesCompanion.insert(
        id: normalized.id,
        profileId: normalized.profileId,
        name: normalized.name,
        description: Value(normalized.description),
        stepsJson: normalized.encodeStepsJson(),
        scheduleJson: Value(normalized.encodeScheduleJson()),
        isEnabled: Value(normalized.isEnabled),
        lastRunAt: Value(normalized.lastRunAt?.toUtc().toIso8601String()),
        updatedAt: Value(now.toIso8601String()),
      ),
    );

    final idx = _pipelines.indexWhere((p) => p.id == normalized.id);
    if (idx >= 0) {
      _pipelines[idx] = normalized;
    } else {
      _pipelines.add(normalized);
    }
    notifyListeners();
    return normalized;
  }

  Future<void> deletePipeline(String pipelineId) async {
    await AppSqliteService().deletePipeline(pipelineId);
    _pipelines.removeWhere((p) => p.id == pipelineId);
    notifyListeners();
  }

  Future<PipelineRunSummary?> runPipeline(PipelineWorkflow workflow) async {
    if (_isRunning) return null;
    _isRunning = true;
    _stopRequested = false;
    _activePipelineId = workflow.id;
    _activePipelineName = workflow.name;
    _logs.clear();
    _liveStepStatuses.clear();
    for (int i = 0; i < workflow.steps.length; i++) {
      _liveStepStatuses[i] = PipelineStepStatus.pending;
    }
    notifyListeners();

    final profileId = LocalDbService().currentProfileId;
    final profile = GlobalDbService().profiles.firstWhere(
      (p) => p.id == profileId,
      orElse: () => GlobalDbService().profiles.first,
    );
    final profileConfig = await AppSqliteService().loadProfileConfig(profileId);

    try {
      final summary = await _runner.run(
        workflow: workflow,
        profileName: profile.name,
        profileConfig: profileConfig,
        isCancelled: () => _stopRequested,
        onStepStatus: (idx, status) {
          _liveStepStatuses[idx] = status;
          notifyListeners();
        },
        onLog: (line) {
          if (_logs.length >= 1000) _logs.removeAt(0);
          _logs.add(line);
          notifyListeners();
        },
      );
      _lastSummary = summary;
      await savePipeline(workflow.copyWith(lastRunAt: summary.endTime));
      return summary;
    } finally {
      _isRunning = false;
      _activePipelineId = null;
      _activePipelineName = null;
      notifyListeners();
    }
  }

  void stop() {
    if (_isRunning) {
      _stopRequested = true;
      notifyListeners();
    }
  }

  void clearLogs() {
    _logs.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _scheduleTimer?.cancel();
    super.dispose();
  }
}

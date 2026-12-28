// Gene - Dec, 28, 2026: Models for multi-step automation pipelines and step execution summaries.
import 'dart:convert';

enum PipelineStepType {
  count('count', 'Count & Audit'),
  copy('copy', 'Copy Files'),
  transfer('transfer', 'Transfer (Move)'),
  ftp('ftp', 'FTP Upload'),
  delete('delete', 'Delete Files'),
  duplicates('duplicates', 'Duplicate Scan');

  final String key;
  final String label;

  const PipelineStepType(this.key, this.label);

  static PipelineStepType fromKey(String? raw) {
    for (final v in values) {
      if (v.key == raw || v.name == raw) return v;
    }
    return PipelineStepType.count;
  }
}

class PipelineStep {
  final String id;
  final PipelineStepType type;
  final String label;
  final bool enabled;
  final bool stopOnError;
  final bool dryRun;
  final Map<String, dynamic> overrides;

  const PipelineStep({
    required this.id,
    required this.type,
    required this.label,
    this.enabled = true,
    this.stopOnError = true,
    this.dryRun = false,
    this.overrides = const {},
  });

  PipelineStep copyWith({
    String? id,
    PipelineStepType? type,
    String? label,
    bool? enabled,
    bool? stopOnError,
    bool? dryRun,
    Map<String, dynamic>? overrides,
  }) {
    return PipelineStep(
      id: id ?? this.id,
      type: type ?? this.type,
      label: label ?? this.label,
      enabled: enabled ?? this.enabled,
      stopOnError: stopOnError ?? this.stopOnError,
      dryRun: dryRun ?? this.dryRun,
      overrides: overrides ?? this.overrides,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.key,
    'label': label,
    'enabled': enabled,
    'stopOnError': stopOnError,
    'dryRun': dryRun,
    if (overrides.isNotEmpty) 'overrides': overrides,
  };

  factory PipelineStep.fromJson(Map<String, dynamic> json) {
    final type = PipelineStepType.fromKey(json['type'] as String?);
    final rawOverrides = json['overrides'];
    return PipelineStep(
      id: json['id'] as String? ?? 'step_${type.key}',
      type: type,
      label: json['label'] as String? ?? type.label,
      enabled: json['enabled'] != false,
      stopOnError: json['stopOnError'] != false,
      dryRun: json['dryRun'] == true,
      overrides: rawOverrides is Map
          ? Map<String, dynamic>.from(rawOverrides)
          : const {},
    );
  }
}

class PipelineWorkflow {
  final String id;
  final String profileId;
  final String name;
  final String description;
  final List<PipelineStep> steps;
  final bool isEnabled;
  final bool scheduleEnabled;
  final List<int> scheduleDays; // 1=Mon .. 7=Sun
  final int scheduleHour;
  final int scheduleMinute;
  final bool waitForServerIdle;
  final DateTime? lastRunAt;
  final DateTime? updatedAt;

  const PipelineWorkflow({
    required this.id,
    required this.profileId,
    required this.name,
    this.description = '',
    required this.steps,
    this.isEnabled = true,
    this.scheduleEnabled = false,
    this.scheduleDays = const [1, 2, 3, 4, 5],
    this.scheduleHour = 2,
    this.scheduleMinute = 0,
    this.waitForServerIdle = false,
    this.lastRunAt,
    this.updatedAt,
  });

  PipelineWorkflow copyWith({
    String? id,
    String? profileId,
    String? name,
    String? description,
    List<PipelineStep>? steps,
    bool? isEnabled,
    bool? scheduleEnabled,
    List<int>? scheduleDays,
    int? scheduleHour,
    int? scheduleMinute,
    bool? waitForServerIdle,
    DateTime? lastRunAt,
    DateTime? updatedAt,
  }) {
    return PipelineWorkflow(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      name: name ?? this.name,
      description: description ?? this.description,
      steps: steps ?? this.steps,
      isEnabled: isEnabled ?? this.isEnabled,
      scheduleEnabled: scheduleEnabled ?? this.scheduleEnabled,
      scheduleDays: scheduleDays ?? this.scheduleDays,
      scheduleHour: scheduleHour ?? this.scheduleHour,
      scheduleMinute: scheduleMinute ?? this.scheduleMinute,
      waitForServerIdle: waitForServerIdle ?? this.waitForServerIdle,
      lastRunAt: lastRunAt ?? this.lastRunAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  String encodeStepsJson() => jsonEncode(steps.map((s) => s.toJson()).toList());

  String encodeScheduleJson() => jsonEncode({
    'scheduleEnabled': scheduleEnabled,
    'scheduleDays': scheduleDays,
    'scheduleHour': scheduleHour,
    'scheduleMinute': scheduleMinute,
    'waitForServerIdle': waitForServerIdle,
  });

  static List<PipelineStep> decodeStepsJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((m) => PipelineStep.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'profileId': profileId,
    'name': name,
    'description': description,
    'steps': steps.map((s) => s.toJson()).toList(),
    'isEnabled': isEnabled,
    'scheduleEnabled': scheduleEnabled,
    'scheduleDays': scheduleDays,
    'scheduleHour': scheduleHour,
    'scheduleMinute': scheduleMinute,
    'waitForServerIdle': waitForServerIdle,
  };

  factory PipelineWorkflow.fromJson(
    Map<String, dynamic> json, {
    String? overrideProfileId,
  }) {
    final rawSteps = json['steps'];
    final parsedSteps = rawSteps is List
        ? rawSteps
              .whereType<Map>()
              .map((m) => PipelineStep.fromJson(Map<String, dynamic>.from(m)))
              .toList()
        : const <PipelineStep>[];
    final rawDays = json['scheduleDays'];
    final parsedDays = rawDays is List
        ? rawDays
              .whereType<num>()
              .map((n) => n.toInt().clamp(1, 7))
              .toSet()
              .toList()
        : const [1, 2, 3, 4, 5];

    return PipelineWorkflow(
      id: json['id'] as String? ?? 'pipeline_1',
      profileId:
          overrideProfileId ?? (json['profileId'] as String? ?? 'default'),
      name: json['name'] as String? ?? 'Untitled Pipeline',
      description: json['description'] as String? ?? '',
      steps: parsedSteps,
      isEnabled: json['isEnabled'] != false,
      scheduleEnabled: json['scheduleEnabled'] == true,
      scheduleDays: parsedDays,
      scheduleHour: ((json['scheduleHour'] as num?)?.toInt() ?? 2).clamp(0, 23),
      scheduleMinute: ((json['scheduleMinute'] as num?)?.toInt() ?? 0).clamp(
        0,
        59,
      ),
      waitForServerIdle: json['waitForServerIdle'] == true,
    );
  }
}

enum PipelineStepStatus {
  pending,
  running,
  completed,
  skipped,
  failed,
  stopped,
}

class PipelineStepRunResult {
  final String stepId;
  final PipelineStepType type;
  final String label;
  final PipelineStepStatus status;
  final int filesProcessed;
  final int bytesProcessed;
  final int errors;
  final Duration duration;
  final String message;

  const PipelineStepRunResult({
    required this.stepId,
    required this.type,
    required this.label,
    required this.status,
    this.filesProcessed = 0,
    this.bytesProcessed = 0,
    this.errors = 0,
    this.duration = Duration.zero,
    this.message = '',
  });

  Map<String, dynamic> toJson() => {
    'stepId': stepId,
    'type': type.key,
    'label': label,
    'status': status.name,
    'filesProcessed': filesProcessed,
    'bytesProcessed': bytesProcessed,
    'errors': errors,
    'durationMs': duration.inMilliseconds,
    'message': message,
  };
}

class PipelineRunSummary {
  final String runId;
  final String pipelineId;
  final String pipelineName;
  final DateTime startTime;
  final DateTime endTime;
  final String status; // Completed, Error, Stopped
  final List<PipelineStepRunResult> stepResults;

  const PipelineRunSummary({
    required this.runId,
    required this.pipelineId,
    required this.pipelineName,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.stepResults,
  });

  int get totalFiles =>
      stepResults.fold<int>(0, (sum, r) => sum + r.filesProcessed);
  int get totalBytes =>
      stepResults.fold<int>(0, (sum, r) => sum + r.bytesProcessed);
  int get totalErrors => stepResults.fold<int>(0, (sum, r) => sum + r.errors);

  Map<String, dynamic> toJson() => {
    'runId': runId,
    'pipelineId': pipelineId,
    'pipelineName': pipelineName,
    'startTime': startTime.toIso8601String(),
    'endTime': endTime.toIso8601String(),
    'status': status,
    'totalFiles': totalFiles,
    'totalBytes': totalBytes,
    'totalErrors': totalErrors,
    'steps': stepResults.map((s) => s.toJson()).toList(),
  };
}

class RunRecord {
  final String id;
  // final String operation; // 'Transfer', 'Copy', 'Delete', 'Count'
  // Gene - Nov, 21, 2026: Document 'FTP' as a supported RunRecord operation type
  // final String operation; // 'Transfer', 'Copy', 'Delete', 'Count', 'FTP'
  // Gene - Dec, 28, 2026: Add Pipeline/Duplicates operation types and byte throughput metrics.
  final String
  operation; // 'Transfer', 'Copy', 'Delete', 'Count', 'FTP', 'Pipeline', 'Duplicates'
  final DateTime startTime;
  final DateTime endTime;
  final int filesProcessed;
  final int foldersProcessed;
  final int errors;
  final String status; // 'Completed', 'Stopped', 'Error'
  final String configSummary;
  final String? sourcePath;
  final String? destPath;
  final int? bytesProcessed;
  final int? avgBytesPerSec;

  RunRecord({
    required this.id,
    required this.operation,
    required this.startTime,
    required this.endTime,
    required this.filesProcessed,
    this.foldersProcessed = 0,
    required this.errors,
    required this.status,
    required this.configSummary,
    this.sourcePath,
    this.destPath,
    this.bytesProcessed,
    this.avgBytesPerSec,
  });

  Duration get duration => endTime.difference(startTime);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'operation': operation,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime.toIso8601String(),
      'filesProcessed': filesProcessed,
      'foldersProcessed': foldersProcessed,
      'errors': errors,
      'status': status,
      'configSummary': configSummary,
      if (sourcePath != null) 'sourcePath': sourcePath,
      if (destPath != null) 'destPath': destPath,
      if (bytesProcessed != null) 'bytesProcessed': bytesProcessed,
      if (avgBytesPerSec != null) 'avgBytesPerSec': avgBytesPerSec,
    };
  }

  factory RunRecord.fromJson(Map<String, dynamic> json) {
    return RunRecord(
      id: json['id'] as String? ?? 'UNKNOWN',
      operation: json['operation'] as String? ?? 'Unknown',
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: DateTime.parse(json['endTime'] as String),
      filesProcessed: json['filesProcessed'] as int? ?? 0,
      foldersProcessed: json['foldersProcessed'] as int? ?? 0,
      errors: json['errors'] as int? ?? 0,
      status: json['status'] as String? ?? 'Unknown',
      configSummary: json['configSummary'] as String? ?? '',
      sourcePath: json['sourcePath'] as String?,
      destPath: json['destPath'] as String?,
      bytesProcessed: (json['bytesProcessed'] as num?)?.toInt(),
      avgBytesPerSec: (json['avgBytesPerSec'] as num?)?.toInt(),
    );
  }
}

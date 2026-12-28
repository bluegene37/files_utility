// Gene - Dec, 28, 2026: Export RunRecord history to RFC 4180 CSV and structured JSON audit reports.
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart';

import '../models/engine_options.dart';
import '../models/run_record.dart';

class AuditExportService {
  AuditExportService._();

  static String _csvEscape(String value) {
    final needsQuote =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuote) return value;
    return '"${value.replaceAll('"', '""')}"';
  }

  static String buildCsv(List<RunRecord> records) {
    final buf = StringBuffer();
    buf.writeln(
      'RunID,Operation,Status,StartTime,EndTime,DurationSeconds,'
      'FilesProcessed,FoldersProcessed,BytesProcessed,AvgBytesPerSec,'
      'Errors,SourcePath,DestPath,ConfigSummary',
    );
    for (final r in records) {
      final cols = [
        r.id,
        r.operation,
        r.status,
        r.startTime.toIso8601String(),
        r.endTime.toIso8601String(),
        r.duration.inSeconds.toString(),
        r.filesProcessed.toString(),
        r.foldersProcessed.toString(),
        (r.bytesProcessed ?? 0).toString(),
        (r.avgBytesPerSec ?? 0).toString(),
        r.errors.toString(),
        r.sourcePath ?? '',
        r.destPath ?? '',
        r.configSummary,
      ];
      buf.writeln(cols.map(_csvEscape).join(','));
    }
    return buf.toString();
  }

  static String buildJson(
    List<RunRecord> records, {
    String? profileName,
    String? filterOperation,
  }) {
    final totalFiles = records.fold<int>(0, (s, r) => s + r.filesProcessed);
    final totalBytes = records.fold<int>(
      0,
      (s, r) => s + (r.bytesProcessed ?? 0),
    );
    final totalErrors = records.fold<int>(0, (s, r) => s + r.errors);

    final payload = {
      'reportType': 'files_utility_audit_report',
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'profile': ?profileName,
      'filterOperation': ?filterOperation,
      'summary': {
        'totalRuns': records.length,
        'totalFilesProcessed': totalFiles,
        'totalBytesProcessed': totalBytes,
        'totalBytesHuman': formatBytesHuman(totalBytes),
        'totalErrors': totalErrors,
      },
      'runs': records.map((r) => r.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static Future<String?> exportToDisk({
    required List<RunRecord> records,
    required bool asCsv,
    String? profileName,
    String? filterOperation,
  }) async {
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final ext = asCsv ? 'csv' : 'json';
    final location = await getSaveLocation(
      suggestedName: 'files_utility_audit_$stamp.$ext',
      acceptedTypeGroups: [
        XTypeGroup(
          label: asCsv ? 'CSV Audit Report' : 'JSON Audit Report',
          extensions: [ext],
        ),
      ],
    );
    if (location == null) return null;

    final content = asCsv
        ? buildCsv(records)
        : buildJson(
            records,
            profileName: profileName,
            filterOperation: filterOperation,
          );
    await File(location.path).writeAsString(content);
    return location.path;
  }
}

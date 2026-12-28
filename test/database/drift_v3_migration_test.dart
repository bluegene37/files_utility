// Gene - Dec, 28, 2026: Drift v2 -> v3 migration and CRUD tests for Pipelines, FailedFileEntries, and run_history throughput columns.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:files_utility/database/app_database.dart';
import 'package:files_utility/models/run_record.dart';
import 'package:files_utility/services/app_sqlite_service.dart';
import 'package:files_utility/services/global_db_service.dart';
import 'package:files_utility/services/history_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    await HistoryService().close();
    await AppSqliteService().close();
    GlobalDbService().resetForTesting();
    tempDir = Directory.systemTemp.createTempSync('fu_drift_v3_test_');
    AppSqliteService().appDirPath = tempDir.path;
  });

  tearDown(() async {
    await HistoryService().close();
    await AppSqliteService().close();
    GlobalDbService().resetForTesting();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test(
    'migrates v2 SQLite database to v3 cleanly while preserving rows',
    () async {
      final dbPath = p.join(tempDir.path, 'files_utility.db');
      final raw = sqlite.sqlite3.open(dbPath);
      raw.execute('PRAGMA user_version = 2;');
      raw.execute('''
      CREATE TABLE profiles (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT,
        is_pinned INTEGER NOT NULL DEFAULT 0,
        last_used_at TEXT,
        created_at TEXT,
        updated_at TEXT
      );
      CREATE TABLE profile_configs (
        profile_id TEXT NOT NULL,
        key TEXT NOT NULL,
        value_type TEXT NOT NULL,
        value TEXT,
        PRIMARY KEY (profile_id, key)
      );
      CREATE TABLE global_settings (
        key TEXT PRIMARY KEY,
        value TEXT
      );
      CREATE TABLE run_history (
        id TEXT PRIMARY KEY,
        profile_id TEXT NOT NULL DEFAULT 'default',
        operation TEXT NOT NULL,
        start_time TEXT NOT NULL,
        end_time TEXT NOT NULL,
        files_processed INTEGER NOT NULL,
        folders_processed INTEGER NOT NULL DEFAULT 0,
        errors INTEGER NOT NULL,
        status TEXT NOT NULL,
        config_summary TEXT,
        source_path TEXT,
        dest_path TEXT
      );
      INSERT INTO profiles (id, name, is_pinned) VALUES ('default', 'Default', 1);
      INSERT INTO run_history (id, profile_id, operation, start_time, end_time, files_processed, folders_processed, errors, status)
        VALUES ('old-run', 'default', 'Transfer', '2026-12-01T00:00:00Z', '2026-12-01T00:01:00Z', 12, 1, 0, 'Completed');
    ''');
      raw.dispose();

      // Opening via AppSqliteService triggers Drift v2 -> v3 upgrade.
      final historyBefore = await AppSqliteService().loadRunHistory(
        profileId: 'default',
      );
      expect(historyBefore, hasLength(1));
      expect(historyBefore.first.id, 'old-run');
      expect(historyBefore.first.bytesProcessed, isNull);

      // Save v3 RunRecord with byte throughput metrics.
      await AppSqliteService().saveRunRecord(
        'default',
        RunRecord(
          id: 'new-run',
          operation: 'Copy',
          startTime: DateTime.utc(2026, 12, 28, 1, 0),
          endTime: DateTime.utc(2026, 12, 28, 1, 1),
          filesProcessed: 50,
          errors: 1,
          status: 'Error',
          configSummary: 'V2 verified copy',
          bytesProcessed: 52428800,
          avgBytesPerSec: 873813,
        ),
      );
      final historyAfter = await AppSqliteService().loadRunHistory(
        profileId: 'default',
      );
      expect(historyAfter, hasLength(2));
      final v3Row = historyAfter.firstWhere((r) => r.id == 'new-run');
      expect(v3Row.bytesProcessed, 52428800);
      expect(v3Row.avgBytesPerSec, 873813);

      // CRUD on Pipelines table.
      await AppSqliteService().savePipelineRow(
        PipelinesCompanion.insert(
          id: 'pipe-1',
          profileId: 'default',
          name: 'Nightly Backup',
          description: const Value('Copy then verify'),
          stepsJson: '[]',
        ),
      );
      final pipes = await AppSqliteService().loadPipelines('default');
      expect(pipes, hasLength(1));
      expect(pipes.first.name, 'Nightly Backup');

      // CRUD on FailedFileEntries table.
      await AppSqliteService().saveFailedFiles(
        runId: 'new-run',
        profileId: 'default',
        operation: 'Copy',
        items: const [
          {
            'src': '/a/locked.dat',
            'dest': '/b/locked.dat',
            'reason': 'Permission denied',
          },
        ],
      );
      final failed = await AppSqliteService().loadFailedFilesForRun('new-run');
      expect(failed, hasLength(1));
      expect(failed.first.sourcePath, '/a/locked.dat');
      expect(failed.first.reason, 'Permission denied');

      await AppSqliteService().clearFailedFilesForRun('new-run');
      expect(
        await AppSqliteService().loadFailedFilesForRun('new-run'),
        isEmpty,
      );
    },
  );
}

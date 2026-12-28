// Gene - Dec, 3, 2026: Drift database schema and typed queries for profiles, configs, settings, and run history.
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part 'app_database.g.dart';

@DataClassName('ProfileRow')
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  TextColumn get lastUsedAt => text().nullable()();
  TextColumn get createdAt => text().nullable()();
  TextColumn get updatedAt => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ProfileConfigRow')
class ProfileConfigs extends Table {
  TextColumn get profileId => text()();
  TextColumn get key => text()();
  TextColumn get valueType => text()();
  TextColumn get value => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {profileId, key};
}

@DataClassName('GlobalSettingRow')
class GlobalSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DataClassName('RunHistoryRow')
@TableIndex(name: 'idx_run_history_profile', columns: {#profileId})
@TableIndex(name: 'idx_run_history_operation', columns: {#operation})
@TableIndex(name: 'idx_run_history_start_time', columns: {#startTime})
class RunHistoryEntries extends Table {
  @override
  String get tableName => 'run_history';

  TextColumn get id => text()();
  TextColumn get profileId => text().withDefault(const Constant('default'))();
  TextColumn get operation => text()();
  TextColumn get startTime => text()();
  TextColumn get endTime => text()();
  IntColumn get filesProcessed => integer()();
  IntColumn get foldersProcessed => integer().withDefault(const Constant(0))();
  IntColumn get errors => integer()();
  TextColumn get status => text()();
  TextColumn get configSummary => text().nullable()();
  TextColumn get sourcePath => text().nullable()();
  TextColumn get destPath => text().nullable()();
  // Gene - Dec, 28, 2026: Record byte throughput metrics for v2 runs.
  IntColumn get bytesProcessed => integer().nullable()();
  IntColumn get avgBytesPerSec => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

// Gene - Dec, 28, 2026: Store per-profile multi-step automation pipelines and failed-file retry records in Drift v3.
@DataClassName('PipelineRow')
@TableIndex(name: 'idx_pipelines_profile', columns: {#profileId})
class Pipelines extends Table {
  TextColumn get id => text()();
  TextColumn get profileId => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get stepsJson => text()();
  TextColumn get scheduleJson => text().nullable()();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
  TextColumn get lastRunAt => text().nullable()();
  TextColumn get updatedAt => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('FailedFileRow')
@TableIndex(name: 'idx_failed_files_run', columns: {#runId})
@TableIndex(name: 'idx_failed_files_profile', columns: {#profileId})
class FailedFileEntries extends Table {
  @override
  String get tableName => 'failed_file_entries';

  TextColumn get id => text()();
  TextColumn get runId => text()();
  TextColumn get profileId => text()();
  TextColumn get operation => text()();
  TextColumn get sourcePath => text()();
  TextColumn get destPath => text().nullable()();
  TextColumn get reason => text()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

// @DriftDatabase(
//   tables: [Profiles, ProfileConfigs, GlobalSettings, RunHistoryEntries],
// )
@DriftDatabase(
  tables: [
    Profiles,
    ProfileConfigs,
    GlobalSettings,
    RunHistoryEntries,
    Pipelines,
    FailedFileEntries,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase.fromFile(File file)
    : super(
        NativeDatabase(
          file,
          setup: (rawDb) {
            rawDb.execute('PRAGMA busy_timeout = 5000;');
          },
        ),
      );

  AppDatabase.forTesting(super.e);

  // @override
  // int get schemaVersion => 2;
  // Gene - Dec, 28, 2026: Bump schemaVersion to 3 for Pipelines, FailedFileEntries, and run_history byte metrics.
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        final profileCols = await customSelect(
          'PRAGMA table_info(profiles)',
        ).get();
        final existingCols = profileCols
            .map((row) => row.read<String>('name'))
            .toSet();

        if (!existingCols.contains('is_pinned')) {
          await m.addColumn(profiles, profiles.isPinned);
        }
        if (!existingCols.contains('last_used_at')) {
          await m.addColumn(profiles, profiles.lastUsedAt);
        }
        if (!existingCols.contains('created_at')) {
          await m.addColumn(profiles, profiles.createdAt);
        }
        if (!existingCols.contains('updated_at')) {
          await m.addColumn(profiles, profiles.updatedAt);
        }

        await customStatement('''
          CREATE TABLE IF NOT EXISTS global_settings (
            key TEXT PRIMARY KEY,
            value TEXT
          )
        ''');

        final historyTable = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'run_history'",
        ).get();
        if (historyTable.isEmpty) {
          await m.createTable(runHistoryEntries);
        }
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_run_history_profile ON run_history (profile_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_run_history_operation ON run_history (operation)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_run_history_start_time ON run_history (start_time)',
        );
      }
      if (from < 3) {
        final historyCols = await customSelect(
          'PRAGMA table_info(run_history)',
        ).get();
        final existingHistoryCols = historyCols
            .map((row) => row.read<String>('name'))
            .toSet();
        if (!existingHistoryCols.contains('bytes_processed')) {
          await m.addColumn(
            runHistoryEntries,
            runHistoryEntries.bytesProcessed,
          );
        }
        if (!existingHistoryCols.contains('avg_bytes_per_sec')) {
          await m.addColumn(
            runHistoryEntries,
            runHistoryEntries.avgBytesPerSec,
          );
        }

        final pipelinesTable = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'pipelines'",
        ).get();
        if (pipelinesTable.isEmpty) {
          await m.createTable(pipelines);
        }
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_pipelines_profile ON pipelines (profile_id)',
        );

        final failedTable = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'failed_file_entries'",
        ).get();
        if (failedTable.isEmpty) {
          await m.createTable(failedFileEntries);
        }
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_failed_files_run ON failed_file_entries (run_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_failed_files_profile ON failed_file_entries (profile_id)',
        );
      }
    },
  );

  // --- Profile Operations ---

  Future<List<ProfileRow>> fetchAllProfiles() {
    return select(profiles).get();
  }

  Future<ProfileRow?> fetchProfileById(String profileId) {
    return (select(
      profiles,
    )..where((t) => t.id.equals(profileId))).getSingleOrNull();
  }

  Future<void> upsertProfileRow(ProfilesCompanion entry) async {
    await into(profiles).insertOnConflictUpdate(entry);
  }

  Future<void> upsertProfilesBatch(List<ProfilesCompanion> entries) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(profiles, entries);
    });
  }

  Future<void> deleteProfileAndConfigs(String profileId) async {
    await transaction(() async {
      await (delete(profiles)..where((t) => t.id.equals(profileId))).go();
      await (delete(
        profileConfigs,
      )..where((t) => t.profileId.equals(profileId))).go();
      // Gene - Dec, 28, 2026: Cascade-delete pipelines and failed-file entries tied to the removed profile.
      await (delete(
        pipelines,
      )..where((t) => t.profileId.equals(profileId))).go();
      await (delete(
        failedFileEntries,
      )..where((t) => t.profileId.equals(profileId))).go();
    });
  }

  // --- Profile Config Operations ---

  Future<List<ProfileConfigRow>> fetchProfileConfigRows(String profileId) {
    return (select(
      profileConfigs,
    )..where((t) => t.profileId.equals(profileId))).get();
  }

  Future<void> upsertProfileConfigRow(ProfileConfigsCompanion entry) async {
    await into(profileConfigs).insertOnConflictUpdate(entry);
  }

  Future<void> upsertProfileConfigsBatch(
    List<ProfileConfigsCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(profileConfigs, entries);
    });
  }

  Future<void> deleteProfileConfigRow(String profileId, String key) async {
    await (delete(
      profileConfigs,
    )..where((t) => t.profileId.equals(profileId) & t.key.equals(key))).go();
  }

  Future<void> replaceProfileConfigRows(
    String profileId,
    List<ProfileConfigsCompanion> entries,
  ) async {
    await transaction(() async {
      await (delete(
        profileConfigs,
      )..where((t) => t.profileId.equals(profileId))).go();
      if (entries.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(profileConfigs, entries);
        });
      }
    });
  }

  // --- Global Settings Operations ---

  Future<String?> fetchGlobalSetting(String key) async {
    final row = await (select(
      globalSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> upsertGlobalSetting(String key, String value) async {
    await into(globalSettings).insertOnConflictUpdate(
      GlobalSettingsCompanion.insert(key: key, value: Value(value)),
    );
  }

  // --- Run History Operations ---

  Future<List<RunHistoryRow>> fetchRunHistory({
    String? profileId,
    String operation = 'All',
  }) {
    final query = select(runHistoryEntries);
    if (profileId != null && operation != 'All') {
      query.where(
        (t) => t.profileId.equals(profileId) & t.operation.equals(operation),
      );
    } else if (profileId != null) {
      query.where((t) => t.profileId.equals(profileId));
    } else if (operation != 'All') {
      query.where((t) => t.operation.equals(operation));
    }
    query.orderBy([(t) => OrderingTerm.desc(t.startTime)]);
    return query.get();
  }

  Future<void> upsertRunHistoryRow(RunHistoryEntriesCompanion entry) async {
    await into(runHistoryEntries).insertOnConflictUpdate(entry);
  }

  Future<void> upsertRunHistoryBatch(
    List<RunHistoryEntriesCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    await batch((b) {
      b.insertAllOnConflictUpdate(runHistoryEntries, entries);
    });
  }

  Future<void> deleteRunHistory({
    String? profileId,
    String operation = 'All',
  }) async {
    final query = delete(runHistoryEntries);
    if (profileId != null && operation != 'All') {
      query.where(
        (t) => t.profileId.equals(profileId) & t.operation.equals(operation),
      );
    } else if (profileId != null) {
      query.where((t) => t.profileId.equals(profileId));
    } else if (operation != 'All') {
      query.where((t) => t.operation.equals(operation));
    }
    await query.go();
  }

  // Gene - Dec, 28, 2026: Pipeline and FailedFileEntries queries for Drift v3.

  Future<List<PipelineRow>> fetchPipelines(String profileId) {
    return (select(pipelines)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<void> upsertPipelineRow(PipelinesCompanion entry) async {
    await into(pipelines).insertOnConflictUpdate(entry);
  }

  Future<void> deletePipelineRow(String pipelineId) async {
    await (delete(pipelines)..where((t) => t.id.equals(pipelineId))).go();
  }

  Future<List<FailedFileRow>> fetchFailedFilesForRun(String runId) {
    return (select(
      failedFileEntries,
    )..where((t) => t.runId.equals(runId))).get();
  }

  Future<void> replaceFailedFilesForRun(
    String runId,
    List<FailedFileEntriesCompanion> entries,
  ) async {
    await transaction(() async {
      await (delete(
        failedFileEntries,
      )..where((t) => t.runId.equals(runId))).go();
      if (entries.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(failedFileEntries, entries);
        });
      }
    });
  }

  Future<void> deleteFailedFilesForRun(String runId) async {
    await (delete(failedFileEntries)..where((t) => t.runId.equals(runId))).go();
  }
}

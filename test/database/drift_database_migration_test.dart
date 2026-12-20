// Gene - Dec, 3, 2026: Unit and migration tests for Drift AppDatabase, AppSqliteService, HistoryService, and GlobalDbService.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:files_utility/database/app_database.dart';
import 'package:files_utility/models/app_profile.dart';
import 'package:files_utility/models/ftp_upload_source.dart';
import 'package:files_utility/models/run_record.dart';
import 'package:files_utility/services/app_sqlite_service.dart';
import 'package:files_utility/services/credential_obfuscator.dart';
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
    tempDir = Directory.systemTemp.createTempSync('files_utility_drift_test_');
    AppSqliteService().appDirPath = tempDir.path;
  });

  tearDown(() async {
    await HistoryService().close();
    await AppSqliteService().close();
    GlobalDbService().resetForTesting();
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } on FileSystemException catch (_) {}
  });

  group('AppDatabase CRUD (in-memory)', () {
    test(
      'supports profiles, configs, global settings, and run history',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        await db.upsertProfileRow(
          ProfilesCompanion.insert(
            id: 'p1',
            name: 'Alpha',
            description: const Value('Primary job'),
            isPinned: const Value(true),
            lastUsedAt: const Value('2026-12-03T01:00:00Z'),
          ),
        );
        final profiles = await db.fetchAllProfiles();
        expect(profiles, hasLength(1));
        expect(profiles.first.name, 'Alpha');
        expect(profiles.first.isPinned, isTrue);

        await db.upsertProfileConfigRow(
          ProfileConfigsCompanion.insert(
            profileId: 'p1',
            key: 'transfer_logInterval',
            valueType: 'int',
            value: const Value('250'),
          ),
        );
        final cfgRows = await db.fetchProfileConfigRows('p1');
        expect(cfgRows, hasLength(1));
        expect(cfgRows.first.value, '250');

        await db.upsertGlobalSetting('app_theme_mode', 'dark');
        expect(await db.fetchGlobalSetting('app_theme_mode'), 'dark');

        await db.upsertRunHistoryRow(
          RunHistoryEntriesCompanion.insert(
            id: 'run-1',
            profileId: const Value('p1'),
            operation: 'Transfer',
            startTime: '2026-12-03T01:00:00Z',
            endTime: '2026-12-03T01:01:00Z',
            filesProcessed: 42,
            foldersProcessed: const Value(3),
            errors: 0,
            status: 'Completed',
            configSummary: const Value('Source -> Dest'),
            sourcePath: const Value('/tmp/src'),
            destPath: const Value('/tmp/dst'),
          ),
        );
        final history = await db.fetchRunHistory(
          profileId: 'p1',
          operation: 'Transfer',
        );
        expect(history, hasLength(1));
        expect(history.first.filesProcessed, 42);
        expect(history.first.foldersProcessed, 3);

        await db.deleteProfileAndConfigs('p1');
        expect(await db.fetchAllProfiles(), isEmpty);
        expect(await db.fetchProfileConfigRows('p1'), isEmpty);
      },
    );
  });

  group('SQLite v1 -> Drift v2 migration', () {
    test(
      'preserves v1 profiles (with null descriptions), configs, global settings, and adds v2 columns',
      () async {
        final dbPath = p.join(tempDir.path, 'files_utility.db');
        final rawDb = sqlite.sqlite3.open(dbPath);
        rawDb.execute('''
          CREATE TABLE profiles (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            description TEXT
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
        ''');
        rawDb.execute(
          "INSERT INTO profiles (id, name, description) VALUES ('default', 'Default Run', NULL);",
        );
        rawDb.execute(
          "INSERT INTO profiles (id, name, description) VALUES ('p2', 'Nightly NAS', 'Nightly sync');",
        );
        rawDb.execute(
          "INSERT INTO profile_configs VALUES ('p2', 'copy_logInterval', 'int', '50');",
        );
        rawDb.execute(
          "INSERT INTO profile_configs VALUES ('p2', 'ftp_host', 'string', 'ftp.example.com');",
        );
        rawDb.execute(
          "INSERT INTO profile_configs VALUES ('p2', 'delete_validMonths', 'json', '[\"Jan\",\"Feb\"]');",
        );
        rawDb.execute(
          "INSERT INTO global_settings VALUES ('app_theme_mode', 'dark');",
        );
        rawDb.execute('PRAGMA user_version = 1;');
        rawDb.close();

        await GlobalDbService().init();

        final profiles = GlobalDbService().profiles;
        expect(profiles.map((p) => p.id), containsAll(['default', 'p2']));
        final def = profiles.firstWhere((p) => p.id == 'default');
        expect(def.description, '');
        expect(def.isPinned, isFalse);

        final p2 = profiles.firstWhere((p) => p.id == 'p2');
        expect(p2.name, 'Nightly NAS');
        expect(p2.description, 'Nightly sync');

        final p2Cfg = await AppSqliteService().loadProfileConfig('p2');
        expect(p2Cfg['copy_logInterval'], 50);
        expect(p2Cfg['ftp_host'], 'ftp.example.com');
        expect(p2Cfg['delete_validMonths'], ['Jan', 'Feb']);
        expect(
          await AppSqliteService().getGlobalSetting('app_theme_mode'),
          'dark',
        );

        final driftDb = await AppSqliteService().database;
        final cols = await driftDb
            .customSelect('PRAGMA table_info(profiles)')
            .get();
        final colNames = cols.map((r) => r.read<String>('name')).toSet();
        expect(
          colNames,
          containsAll([
            'is_pinned',
            'last_used_at',
            'created_at',
            'updated_at',
          ]),
        );

        HistoryService().init('p2');
        await HistoryService().saveRecord(
          RunRecord(
            id: 'RUN-V2',
            operation: 'Copy',
            startTime: DateTime(2026, 12, 3, 9, 0),
            endTime: DateTime(2026, 12, 3, 9, 5),
            filesProcessed: 10,
            foldersProcessed: 2,
            errors: 0,
            status: 'Completed',
            configSummary: 'v2 test',
          ),
        );
        final history = await HistoryService().loadHistory(allProfiles: false);
        expect(history, hasLength(1));
        expect(history.first.id, 'RUN-V2');
      },
    );

    test(
      'migrates legacy database/history_<id>.db into Drift run_history and renames to .bak',
      () async {
        final legacyDbDir = Directory(p.join(tempDir.path, 'database'))
          ..createSync(recursive: true);
        final legacyPath = p.join(legacyDbDir.path, 'history_prof_legacy.db');
        final legacyDb = sqlite.sqlite3.open(legacyPath);
        legacyDb.execute('''
          CREATE TABLE run_history (
            id TEXT PRIMARY KEY,
            operation TEXT NOT NULL,
            startTime TEXT NOT NULL,
            endTime TEXT NOT NULL,
            filesProcessed INTEGER NOT NULL,
            foldersProcessed INTEGER NOT NULL,
            errors INTEGER NOT NULL,
            status TEXT NOT NULL,
            configSummary TEXT,
            sourcePath TEXT,
            destPath TEXT
          );
        ''');
        legacyDb.execute('''
          INSERT INTO run_history VALUES (
            'LEGACY-1',
            'Transfer',
            '2026-12-01T10:00:00.000',
            '2026-12-01T10:02:00.000',
            125,
            8,
            0,
            'Completed',
            'Legacy transfer',
            '/tmp/legacy_src',
            '/tmp/legacy_dst'
          );
        ''');
        legacyDb.execute('''
          INSERT INTO run_history VALUES (
            'LEGACY-2',
            'FTP',
            '2026-12-02T11:00:00.000',
            '2026-12-02T11:05:00.000',
            30,
            2,
            1,
            'Error',
            'Legacy FTP',
            '/tmp/legacy_ftp',
            '/remote'
          );
        ''');
        legacyDb.close();

        HistoryService().init('prof_legacy');
        final scoped = await HistoryService().loadHistory(allProfiles: false);
        expect(scoped, hasLength(2));
        expect(scoped.first.id, 'LEGACY-2');
        expect(scoped.last.id, 'LEGACY-1');
        expect(scoped.last.filesProcessed, 125);
        expect(scoped.last.sourcePath, '/tmp/legacy_src');

        expect(File(legacyPath).existsSync(), isFalse);
        expect(File('$legacyPath.bak').existsSync(), isTrue);
      },
    );
  });

  group('GlobalDbService profile management', () {
    test(
      'creates, renames, pins/sorts, tracks last used, duplicates with re-encoded password, and guards last delete',
      () async {
        await GlobalDbService().init();
        expect(GlobalDbService().profiles, hasLength(1));

        // Guard: cannot delete when only 1 profile exists
        await GlobalDbService().deleteProfile('default');
        expect(GlobalDbService().profiles, hasLength(1));

        final alpha = await GlobalDbService().createProfile(
          'Alpha Sync',
          'Initial desc',
        );
        final beta = await GlobalDbService().createProfile(
          'Beta Sync',
          'Second desc',
          isPinned: true,
        );

        // Pinned profile comes first
        expect(GlobalDbService().profiles.first.id, beta.id);

        // Rename alpha
        final renamed = await GlobalDbService().updateProfile(
          alpha.id,
          name: 'Alpha Renamed',
          description: 'Updated desc',
        );
        expect(renamed.name, 'Alpha Renamed');
        expect(renamed.description, 'Updated desc');

        // Reload from disk to verify persistence
        GlobalDbService().resetForTesting();
        await GlobalDbService().init();
        final reloadedAlpha = GlobalDbService().profiles.firstWhere(
          (p) => p.id == alpha.id,
        );
        expect(reloadedAlpha.name, 'Alpha Renamed');
        expect(reloadedAlpha.description, 'Updated desc');

        // Mark alpha as recently used
        await GlobalDbService().markProfileUsed(alpha.id);
        expect(await GlobalDbService().getLastUsedProfileId(), alpha.id);

        // Populate sensitive + runtime configs on alpha and duplicate
        await AppSqliteService().setProfileConfigValue(
          alpha.id,
          'ftp_host',
          'ftp.example.com',
        );
        await AppSqliteService().setProfileConfigValue(
          alpha.id,
          'ftp_password',
          CredentialObfuscator.encode('example-pass-123', profileId: alpha.id),
        );
        await AppSqliteService().setProfileConfigValue(
          alpha.id,
          'copy_sourcePath',
          '/tmp/copy_src',
        );
        await AppSqliteService().setProfileConfigValue(
          alpha.id,
          'ftp_uploadSources',
          jsonEncode([
            const FtpUploadSource(
              name: 'Daily',
              localPath: '/tmp/daily',
              lastCompletedMonth: '2026-12',
              lastCompletedAt: '2026-12-01T10:00:00Z',
            ).toJson(),
          ]),
        );

        final copy = await GlobalDbService().duplicateProfile(alpha.id);
        expect(copy.name, 'Alpha Renamed (Copy)');
        final copyConfigs = await AppSqliteService().loadProfileConfig(copy.id);
        final sourceConfigs = await AppSqliteService().loadProfileConfig(
          alpha.id,
        );
        expect(copyConfigs['copy_sourcePath'], '/tmp/copy_src');
        expect(
          copyConfigs['ftp_password'],
          isNot(sourceConfigs['ftp_password']),
        );
        expect(
          CredentialObfuscator.decode(
            copyConfigs['ftp_password'] as String,
            profileId: copy.id,
          ),
          'example-pass-123',
        );

        final decodedSources =
            jsonDecode(copyConfigs['ftp_uploadSources'] as String)
                as List<dynamic>;
        final srcMap = decodedSources.first as Map<String, dynamic>;
        expect(srcMap.containsKey('lastCompletedMonth'), isFalse);
        expect(srcMap.containsKey('lastCompletedAt'), isFalse);

        // Toggle pin on beta to false
        final unpinnedBeta = await GlobalDbService().togglePin(beta.id);
        expect(unpinnedBeta.isPinned, isFalse);

        // Delete copy cleanly
        await GlobalDbService().deleteProfile(copy.id);
        expect(GlobalDbService().profiles.any((p) => p.id == copy.id), isFalse);
      },
    );

    test('AppProfile JSON serialization handles camelCase and snake_case', () {
      final profile = AppProfile.fromJson({
        'id': 'p-snake',
        'name': 'Snake Profile',
        'description': 'From legacy',
        'is_pinned': 1,
        'last_used_at': '2026-12-03T05:00:00Z',
      });
      expect(profile.isPinned, isTrue);
      expect(profile.lastUsedAt, isNotNull);
    });

    // Gene - Dec, 20, 2026: Verify legacy Documents/FilesUtility DB migrates into Application Support on first open.
    test(
      'AppSqliteService migrates legacy Documents/FilesUtility DB into support dir',
      () async {
        final isolatedRoot = Directory.systemTemp.createTempSync(
          'files_utility_support_mig_',
        );
        addTearDown(() {
          try {
            isolatedRoot.deleteSync(recursive: true);
          } catch (_) {}
        });

        final docsDir = Directory(p.join(isolatedRoot.path, 'Docs'))
          ..createSync(recursive: true);
        final legacyAppDir = Directory(p.join(docsDir.path, 'FilesUtility'))
          ..createSync(recursive: true);
        final supportDir = Directory(p.join(isolatedRoot.path, 'Support'))
          ..createSync(recursive: true);

        final legacyDbFile = File(
          p.join(legacyAppDir.path, 'files_utility.db'),
        );
        final legacyDb = AppDatabase.fromFile(legacyDbFile);
        await legacyDb.upsertProfileRow(
          ProfilesCompanion.insert(id: 'legacy_1', name: 'Migrated Profile'),
        );
        await legacyDb.close();

        final prevAppDir = AppSqliteService().appDirPath;
        final prevSupport = AppSqliteService().supportDirProvider;
        final prevDocs = AppSqliteService().legacyDocumentsDirProvider;
        addTearDown(() async {
          await AppSqliteService().close();
          AppSqliteService().appDirPath = prevAppDir;
          AppSqliteService().supportDirProvider = prevSupport;
          AppSqliteService().legacyDocumentsDirProvider = prevDocs;
        });

        await AppSqliteService().close();
        AppSqliteService().appDirPath = null;
        AppSqliteService().supportDirProvider = () async => supportDir;
        AppSqliteService().legacyDocumentsDirProvider = () async => docsDir;

        final migratedDb = await AppSqliteService().database;
        final row = await migratedDb.fetchProfileById('legacy_1');
        expect(AppSqliteService().appDirPath, supportDir.path);
        expect(
          File(p.join(supportDir.path, 'files_utility.db')).existsSync(),
          isTrue,
        );
        expect(row?.name, 'Migrated Profile');
      },
    );
  });
}

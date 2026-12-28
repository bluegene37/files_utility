// Gene - Dec, 3, 2026: Switch AppSqliteService from sqflite_common_ffi to Drift + sqlite3
// import 'dart:convert';
// import 'dart:io';
// import 'package:path_provider/path_provider.dart';
// import 'package:path/path.dart' as p;
// import 'package:sqflite_common_ffi/sqflite_ffi.dart';
// import '../models/app_profile.dart';
//
// class AppSqliteService {
//   static final AppSqliteService _instance = AppSqliteService._internal();
//   factory AppSqliteService() => _instance;
//   AppSqliteService._internal();
//
//   Database? _db;
//   Future<Database>? _openingDb;
//   String? appDirPath;
//
//   Future<String> _getAppDirPath() async {
//     if (appDirPath != null) return appDirPath!;
//     final docsDir = await getApplicationDocumentsDirectory();
//     final appDir = Directory(p.join(docsDir.path, 'FilesUtility'));
//     if (!await appDir.exists()) {
//       await appDir.create(recursive: true);
//     }
//     appDirPath = appDir.path;
//     return appDirPath!;
//   }
//
//   Future<Database> get database {
//     if (_db != null && _db!.isOpen) return Future.value(_db);
//     // Share one opening future so concurrent callers don't race to open
//     // the database twice.
//     return _openingDb ??= _openDatabase().whenComplete(() => _openingDb = null);
//   }
//
//   Future<Database> _openDatabase() async {
//     final dirPath = await _getAppDirPath();
//     final dbPath = p.join(dirPath, 'files_utility.db');
//     _db = await openDatabase(
//       dbPath,
//       version: 1,
//       onCreate: (db, version) async {
//         // Global Profiles table
//         await db.execute('''
//             CREATE TABLE profiles (
//               id TEXT PRIMARY KEY,
//               name TEXT NOT NULL,
//               description TEXT
//             )
//           ''');
//
//         // Profile-specific configurations, templates, and settings table
//         await db.execute('''
//             CREATE TABLE profile_configs (
//               profile_id TEXT NOT NULL,
//               key TEXT NOT NULL,
//               value_type TEXT NOT NULL,
//               value TEXT,
//               PRIMARY KEY (profile_id, key)
//             )
//           ''');
//
//         // App-wide global settings table (e.g. theme mode)
//         await db.execute('''
//             CREATE TABLE IF NOT EXISTS global_settings (
//               key TEXT PRIMARY KEY,
//               value TEXT
//             )
//           ''');
//       },
//       onOpen: (db) async {
//         await db.execute('''
//             CREATE TABLE IF NOT EXISTS global_settings (
//               key TEXT PRIMARY KEY,
//               value TEXT
//             )
//           ''');
//       },
//     );
//
//     // Automatically migrate legacy JSON files if present
//     await _migrateLegacyGlobalProfiles(_db!);
//     return _db!;
//   }
//
//   /// Automatically migrates legacy global_profiles.json to SQLite database.
//   Future<void> _migrateLegacyGlobalProfiles(Database db) async {
//     try {
//       final dirPath = await _getAppDirPath();
//       final legacyFile = File(p.join(dirPath, 'global_profiles.json'));
//       if (await legacyFile.exists()) {
//         final contents = await legacyFile.readAsString();
//         if (contents.trim().isNotEmpty) {
//           final List<dynamic> jsonList = jsonDecode(contents);
//           final batch = db.batch();
//           for (final json in jsonList) {
//             final profile = AppProfile.fromJson(json as Map<String, dynamic>);
//             batch.insert(
//               'profiles',
//               profile.toJson(),
//               conflictAlgorithm: ConflictAlgorithm.replace,
//             );
//           }
//           await batch.commit(noResult: true);
//         }
//         await legacyFile.rename('${legacyFile.path}.bak');
//       }
//     } catch (_) {}
//   }
//
//   /// Automatically migrates legacy config files to SQLite database.
//   Future<void> migrateLegacyProfileConfig(String profileId) async {
//     try {
//       final db = await database;
//       final dirPath = await _getAppDirPath();
//       final legacyFile = File(p.join(dirPath, 'config_$profileId.json'));
//       if (await legacyFile.exists()) {
//         final contents = await legacyFile.readAsString();
//         if (contents.trim().isNotEmpty) {
//           final Map<String, dynamic> config =
//               jsonDecode(contents) as Map<String, dynamic>;
//           final batch = db.batch();
//           config.forEach((key, val) {
//             String valueType = 'string';
//             String valStr = val.toString();
//
//             if (val is int) {
//               valueType = 'int';
//             } else if (val is bool) {
//               valueType = 'bool';
//             } else if (val is List || val is Map) {
//               valueType = 'json';
//               valStr = jsonEncode(val);
//             }
//
//             batch.insert('profile_configs', {
//               'profile_id': profileId,
//               'key': key,
//               'value_type': valueType,
//               'value': valStr,
//             }, conflictAlgorithm: ConflictAlgorithm.replace);
//           });
//           await batch.commit(noResult: true);
//         }
//         await legacyFile.rename('${legacyFile.path}.bak');
//       }
//     } catch (_) {}
//   }
//
//   // --- Profile Operations ---
//
//   Future<List<AppProfile>> getAllProfiles() async {
//     final db = await database;
//     final maps = await db.query('profiles');
//     return maps.map((json) => AppProfile.fromJson(json)).toList();
//   }
//
//   Future<void> saveProfile(AppProfile profile) async {
//     final db = await database;
//     await db.insert(
//       'profiles',
//       profile.toJson(),
//       conflictAlgorithm: ConflictAlgorithm.replace,
//     );
//   }
//
//   Future<void> deleteProfile(String profileId) async {
//     final db = await database;
//     await db.delete('profiles', where: 'id = ?', whereArgs: [profileId]);
//     await db.delete(
//       'profile_configs',
//       where: 'profile_id = ?',
//       whereArgs: [profileId],
//     );
//   }
//
//   // --- Profile Config / Template Operations ---
//
//   Future<Map<String, dynamic>> loadProfileConfig(String profileId) async {
//     await migrateLegacyProfileConfig(profileId);
//     final db = await database;
//     final rows = await db.query(
//       'profile_configs',
//       where: 'profile_id = ?',
//       whereArgs: [profileId],
//     );
//
//     final Map<String, dynamic> result = {};
//     for (final row in rows) {
//       final key = row['key'] as String;
//       final type = row['value_type'] as String;
//       final valStr = row['value'] as String?;
//
//       if (valStr == null) continue;
//
//       if (type == 'int') {
//         result[key] = int.tryParse(valStr);
//       } else if (type == 'bool') {
//         result[key] = valStr.toLowerCase() == 'true';
//       } else if (type == 'json') {
//         try {
//           result[key] = jsonDecode(valStr);
//         } catch (_) {
//           result[key] = valStr;
//         }
//       } else {
//         result[key] = valStr;
//       }
//     }
//     return result;
//   }
//
//   Future<void> setProfileConfigValue(
//     String profileId,
//     String key,
//     dynamic value,
//   ) async {
//     final db = await database;
//     if (value == null) {
//       await db.delete(
//         'profile_configs',
//         where: 'profile_id = ? AND key = ?',
//         whereArgs: [profileId, key],
//       );
//       return;
//     }
//
//     String valueType = 'string';
//     String valStr = value.toString();
//
//     if (value is int) {
//       valueType = 'int';
//     } else if (value is bool) {
//       valueType = 'bool';
//     } else if (value is List || value is Map) {
//       valueType = 'json';
//       valStr = jsonEncode(value);
//     }
//
//     await db.insert('profile_configs', {
//       'profile_id': profileId,
//       'key': key,
//       'value_type': valueType,
//       'value': valStr,
//     }, conflictAlgorithm: ConflictAlgorithm.replace);
//   }
//
//   Future<void> removeProfileConfigValue(String profileId, String key) async {
//     final db = await database;
//     await db.delete(
//       'profile_configs',
//       where: 'profile_id = ? AND key = ?',
//       whereArgs: [profileId, key],
//     );
//   }
//
//   // --- Global Settings Operations ---
//
//   Future<String?> getGlobalSetting(String key) async {
//     final db = await database;
//     final rows = await db.query(
//       'global_settings',
//       where: 'key = ?',
//       whereArgs: [key],
//     );
//     if (rows.isNotEmpty) {
//       return rows.first['value'] as String?;
//     }
//     return null;
//   }
//
//   Future<void> setGlobalSetting(String key, String value) async {
//     final db = await database;
//     await db.insert('global_settings', {
//       'key': key,
//       'value': value,
//     }, conflictAlgorithm: ConflictAlgorithm.replace);
//   }
//
//   // Gene - Nov, 22, 2026: Expose close() so Windows tests and shutdown paths can release SQLite file locks before deleting temp directories
//   Future<void> close() async {
//     if (_openingDb != null) {
//       try {
//         await _openingDb;
//       } catch (_) {}
//     }
//     final db = _db;
//     _db = null;
//     if (db != null && db.isOpen) {
//       await db.close();
//     }
//   }
// }

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../database/app_database.dart';
import '../models/app_profile.dart';
import '../models/run_record.dart';

class AppSqliteService {
  static final AppSqliteService _instance = AppSqliteService._internal();
  factory AppSqliteService() => _instance;
  AppSqliteService._internal();

  AppDatabase? _db;
  Future<AppDatabase>? _openingDb;
  Future<void>? _migratingHistory;
  String? _openedDirPath;
  String? appDirPath;

  // Gene - Dec, 20, 2026: Allow tests to swap app support and legacy Documents resolvers.
  @visibleForTesting
  Future<Directory> Function()? supportDirProvider;
  @visibleForTesting
  Future<Directory> Function()? legacyDocumentsDirProvider;

  // Future<String> _getAppDirPath() async {
  //   if (appDirPath != null) return appDirPath!;
  //   final docsDir = await getApplicationDocumentsDirectory();
  //   final appDir = Directory(p.join(docsDir.path, 'FilesUtility'));
  //   if (!await appDir.exists()) {
  //     await appDir.create(recursive: true);
  //   }
  //   appDirPath = appDir.path;
  //   return appDirPath!;
  // }
  // Gene - Dec, 20, 2026: Move DB, logs, and checkpoints to Application Support so OneDrive Documents sync doesn't lock SQLite.
  Future<String> _getAppDirPath() async {
    if (appDirPath != null) return appDirPath!;
    final resolveSupport = supportDirProvider ?? getApplicationSupportDirectory;
    final supportDir = await resolveSupport();
    if (!await supportDir.exists()) {
      await supportDir.create(recursive: true);
    }

    final targetDb = File(p.join(supportDir.path, 'files_utility.db'));
    if (!await targetDb.exists()) {
      final fallbackPath = await _migrateFromLegacyDocumentsDirIfNeeded(
        supportDir,
      );
      if (fallbackPath != null) {
        appDirPath = fallbackPath;
        return appDirPath!;
      }
    }

    appDirPath = supportDir.path;
    return appDirPath!;
  }

  Future<String?> _migrateFromLegacyDocumentsDirIfNeeded(
    Directory supportDir,
  ) async {
    try {
      final resolveDocs =
          legacyDocumentsDirProvider ?? getApplicationDocumentsDirectory;
      final docsDir = await resolveDocs();
      final legacyDir = Directory(p.join(docsDir.path, 'FilesUtility'));
      if (!await legacyDir.exists()) return null;

      final hasLegacyDb = await File(
        p.join(legacyDir.path, 'files_utility.db'),
      ).exists();
      final hasLegacyProfiles = await File(
        p.join(legacyDir.path, 'global_profiles.json'),
      ).exists();
      final hasLegacyHistory = await File(
        p.join(legacyDir.path, 'run_history.db'),
      ).exists();
      if (!hasLegacyDb && !hasLegacyProfiles && !hasLegacyHistory) return null;

      // Copy SQLite files first so a copy failure can fall back to the legacy folder safely.
      if (hasLegacyDb) {
        for (final name in [
          'files_utility.db',
          'files_utility.db-wal',
          'files_utility.db-shm',
        ]) {
          final src = File(p.join(legacyDir.path, name));
          final dst = File(p.join(supportDir.path, name));
          if (await src.exists() && !await dst.exists()) {
            try {
              await src.copy(dst.path);
            } catch (_) {
              if (name == 'files_utility.db') return legacyDir.path;
            }
          }
        }
      }

      // Copy remaining legacy json files, old history db, logs, and checkpoints.
      await for (final entity in legacyDir.list(followLinks: false)) {
        final base = p.basename(entity.path);
        if (base == 'files_utility.db' ||
            base == 'files_utility.db-wal' ||
            base == 'files_utility.db-shm') {
          continue;
        }
        if (entity is File &&
            (base.endsWith('.json') || base == 'run_history.db')) {
          final dst = File(p.join(supportDir.path, base));
          if (!await dst.exists()) {
            try {
              await entity.copy(dst.path);
            } catch (_) {}
          }
        } else if (entity is Directory &&
            (base == 'logs' || base == 'progress')) {
          await _copyDirectoryNonDestructive(
            entity,
            Directory(p.join(supportDir.path, base)),
          );
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _copyDirectoryNonDestructive(
    Directory srcDir,
    Directory dstDir,
  ) async {
    if (!await dstDir.exists()) {
      await dstDir.create(recursive: true);
    }
    await for (final entity in srcDir.list(followLinks: false)) {
      final dstPath = p.join(dstDir.path, p.basename(entity.path));
      if (entity is File) {
        final dstFile = File(dstPath);
        if (!await dstFile.exists()) {
          try {
            await entity.copy(dstPath);
          } catch (_) {}
        }
      } else if (entity is Directory) {
        await _copyDirectoryNonDestructive(entity, Directory(dstPath));
      }
    }
  }

  Future<AppDatabase> get database {
    if (_db != null && (_openedDirPath == appDirPath || appDirPath == null)) {
      return Future.value(_db!);
    }
    return _openingDb ??= _openDatabase().whenComplete(() => _openingDb = null);
  }

  Future<AppDatabase> _openDatabase() async {
    if (_db != null && _openedDirPath != appDirPath) {
      await _db!.close();
      _db = null;
      _openedDirPath = null;
    }

    final dirPath = await _getAppDirPath();
    final dbFile = File(p.join(dirPath, 'files_utility.db'));
    final db = AppDatabase.fromFile(dbFile);
    _db = db;
    _openedDirPath = dirPath;

    await _migrateLegacyGlobalProfiles(db, dirPath);
    await _migrateLegacyHistoryFiles(db, dirPath);
    return db;
  }

  Future<void> _renameToBackup(File file) async {
    final bakFile = File('${file.path}.bak');
    if (await bakFile.exists()) {
      await bakFile.delete();
    }
    await file.rename(bakFile.path);
  }

  /// Automatically migrates legacy global_profiles.json to Drift database.
  Future<void> _migrateLegacyGlobalProfiles(
    AppDatabase db,
    String dirPath,
  ) async {
    try {
      final legacyFile = File(p.join(dirPath, 'global_profiles.json'));
      if (await legacyFile.exists()) {
        final contents = await legacyFile.readAsString();
        if (contents.trim().isNotEmpty) {
          final List<dynamic> jsonList = jsonDecode(contents) as List<dynamic>;
          final entries = <ProfilesCompanion>[];
          for (final json in jsonList) {
            final profile = AppProfile.fromJson(
              Map<String, dynamic>.from(json as Map),
            );
            entries.add(_profileToCompanion(profile));
          }
          await db.upsertProfilesBatch(entries);
        }
        await _renameToBackup(legacyFile);
      }
    } catch (_) {}
  }

  /// Automatically migrates legacy config files to Drift database.
  Future<void> migrateLegacyProfileConfig(String profileId) async {
    try {
      final db = await database;
      final dirPath = await _getAppDirPath();
      final legacyFile = File(p.join(dirPath, 'config_$profileId.json'));
      if (await legacyFile.exists()) {
        final contents = await legacyFile.readAsString();
        if (contents.trim().isNotEmpty) {
          final Map<String, dynamic> config =
              jsonDecode(contents) as Map<String, dynamic>;
          final entries = <ProfileConfigsCompanion>[];
          config.forEach((key, val) {
            if (val == null) return;
            entries.add(_configToCompanion(profileId, key, val));
          });
          await db.upsertProfileConfigsBatch(entries);
        }
        await _renameToBackup(legacyFile);
      }
    } catch (_) {}
  }

  /// Migrates legacy per-profile `history_<id>.db` and `run_history_<id>.json` files.
  Future<void> migrateLegacyHistoryFiles() async {
    final inFlight = _migratingHistory;
    if (inFlight != null) {
      await inFlight;
      return;
    }
    final db = await database;
    final dirPath = await _getAppDirPath();
    await _migrateLegacyHistoryFiles(db, dirPath);
  }

  Future<void> _migrateLegacyHistoryFiles(AppDatabase db, String dirPath) {
    final existing = _migratingHistory;
    if (existing != null) return existing;

    final future = _runLegacyHistoryMigration(
      db,
      dirPath,
    ).whenComplete(() => _migratingHistory = null);
    _migratingHistory = future;
    return future;
  }

  Future<void> _runLegacyHistoryMigration(
    AppDatabase db,
    String dirPath,
  ) async {
    try {
      final dbDir = Directory(p.join(dirPath, 'database'));
      if (await dbDir.exists()) {
        final entities = await dbDir.list().toList();
        for (final entity in entities) {
          if (entity is! File) continue;
          final filename = p.basename(entity.path);
          if (!filename.startsWith('history_') || !filename.endsWith('.db')) {
            continue;
          }
          final profileId = filename.substring(
            'history_'.length,
            filename.length - '.db'.length,
          );
          if (profileId.isEmpty) continue;

          bool migratedOk = false;
          try {
            final legacyDb = sqlite.sqlite3.open(
              entity.path,
              mode: sqlite.OpenMode.readOnly,
            );
            try {
              final tables = legacyDb.select(
                "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'run_history'",
              );
              if (tables.isNotEmpty) {
                final rows = legacyDb.select('SELECT * FROM run_history');
                final entries = <RunHistoryEntriesCompanion>[];
                for (final row in rows) {
                  final id = (row['id'] ?? '').toString();
                  if (id.isEmpty) continue;
                  final startStr = (row['startTime'] ?? row['start_time'] ?? '')
                      .toString();
                  final endStr = (row['endTime'] ?? row['end_time'] ?? '')
                      .toString();
                  entries.add(
                    RunHistoryEntriesCompanion.insert(
                      id: id,
                      profileId: Value(profileId),
                      operation: (row['operation'] ?? 'Unknown').toString(),
                      startTime: startStr,
                      endTime: endStr,
                      filesProcessed: _asInt(
                        row['filesProcessed'] ?? row['files_processed'],
                      ),
                      foldersProcessed: Value(
                        _asInt(
                          row['foldersProcessed'] ?? row['folders_processed'],
                        ),
                      ),
                      errors: _asInt(row['errors']),
                      status: (row['status'] ?? 'Unknown').toString(),
                      configSummary: Value(
                        (row['configSummary'] ?? row['config_summary'])
                            ?.toString(),
                      ),
                      sourcePath: Value(
                        (row['sourcePath'] ?? row['source_path'])?.toString(),
                      ),
                      destPath: Value(
                        (row['destPath'] ?? row['dest_path'])?.toString(),
                      ),
                    ),
                  );
                }
                await db.upsertRunHistoryBatch(entries);
              }
              migratedOk = true;
            } finally {
              legacyDb.close();
            }
          } catch (_) {}

          if (migratedOk) {
            try {
              await _renameToBackup(entity);
            } catch (_) {}
          }
        }
      }
    } catch (_) {}

    try {
      final logsDir = Directory(p.join(dirPath, 'logs'));
      if (await logsDir.exists()) {
        final entities = await logsDir.list().toList();
        for (final entity in entities) {
          if (entity is! File) continue;
          final filename = p.basename(entity.path);
          if (!filename.startsWith('run_history_') ||
              !filename.endsWith('.json')) {
            continue;
          }
          final profileId = filename.substring(
            'run_history_'.length,
            filename.length - '.json'.length,
          );
          if (profileId.isEmpty) continue;

          bool migratedOk = false;
          try {
            final content = await entity.readAsString();
            if (content.trim().isNotEmpty) {
              final jsonList = jsonDecode(content) as List<dynamic>;
              final entries = <RunHistoryEntriesCompanion>[];
              for (final item in jsonList) {
                final record = RunRecord.fromJson(
                  Map<String, dynamic>.from(item as Map),
                );
                entries.add(_runRecordToCompanion(profileId, record));
              }
              await db.upsertRunHistoryBatch(entries);
            }
            migratedOk = true;
          } catch (_) {}

          if (migratedOk) {
            try {
              await _renameToBackup(entity);
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
  }

  int _asInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw) ?? 0;
    return 0;
  }

  AppProfile _rowToProfile(ProfileRow row) {
    return AppProfile(
      id: row.id,
      name: row.name,
      description: row.description ?? '',
      isPinned: row.isPinned,
      lastUsedAt: row.lastUsedAt == null
          ? null
          : DateTime.tryParse(row.lastUsedAt!),
      createdAt: row.createdAt == null
          ? null
          : DateTime.tryParse(row.createdAt!),
      updatedAt: row.updatedAt == null
          ? null
          : DateTime.tryParse(row.updatedAt!),
    );
  }

  ProfilesCompanion _profileToCompanion(AppProfile profile) {
    return ProfilesCompanion.insert(
      id: profile.id,
      name: profile.name,
      description: Value(profile.description),
      isPinned: Value(profile.isPinned),
      lastUsedAt: Value(profile.lastUsedAt?.toUtc().toIso8601String()),
      createdAt: Value(profile.createdAt?.toUtc().toIso8601String()),
      updatedAt: Value(profile.updatedAt?.toUtc().toIso8601String()),
    );
  }

  ProfileConfigsCompanion _configToCompanion(
    String profileId,
    String key,
    dynamic value,
  ) {
    String valueType = 'string';
    String valStr = value.toString();

    if (value is int) {
      valueType = 'int';
    } else if (value is bool) {
      valueType = 'bool';
    } else if (value is List || value is Map) {
      valueType = 'json';
      valStr = jsonEncode(value);
    }

    return ProfileConfigsCompanion.insert(
      profileId: profileId,
      key: key,
      valueType: valueType,
      value: Value(valStr),
    );
  }

  RunHistoryEntriesCompanion _runRecordToCompanion(
    String profileId,
    RunRecord record,
  ) {
    return RunHistoryEntriesCompanion.insert(
      id: record.id,
      profileId: Value(profileId),
      operation: record.operation,
      startTime: record.startTime.toIso8601String(),
      endTime: record.endTime.toIso8601String(),
      filesProcessed: record.filesProcessed,
      foldersProcessed: Value(record.foldersProcessed),
      errors: record.errors,
      status: record.status,
      configSummary: Value(record.configSummary),
      sourcePath: Value(record.sourcePath),
      destPath: Value(record.destPath),
      bytesProcessed: Value(record.bytesProcessed),
      avgBytesPerSec: Value(record.avgBytesPerSec),
    );
  }

  RunRecord _rowToRunRecord(RunHistoryRow row) {
    return RunRecord(
      id: row.id,
      operation: row.operation,
      startTime:
          DateTime.tryParse(row.startTime) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      endTime:
          DateTime.tryParse(row.endTime) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      filesProcessed: row.filesProcessed,
      foldersProcessed: row.foldersProcessed,
      errors: row.errors,
      status: row.status,
      configSummary: row.configSummary ?? '',
      sourcePath: row.sourcePath,
      destPath: row.destPath,
      bytesProcessed: row.bytesProcessed,
      avgBytesPerSec: row.avgBytesPerSec,
    );
  }

  // --- Profile Operations ---

  Future<List<AppProfile>> getAllProfiles() async {
    final db = await database;
    final rows = await db.fetchAllProfiles();
    return rows.map(_rowToProfile).toList();
  }

  Future<void> saveProfile(AppProfile profile) async {
    final db = await database;
    await db.upsertProfileRow(_profileToCompanion(profile));
  }

  Future<void> updateProfile(AppProfile profile) async {
    await saveProfile(profile);
  }

  Future<void> touchProfileLastUsed(String profileId, DateTime when) async {
    final db = await database;
    final existing = await db.fetchProfileById(profileId);
    if (existing == null) return;
    final updated = _rowToProfile(
      existing,
    ).copyWith(lastUsedAt: when, updatedAt: when);
    await db.upsertProfileRow(_profileToCompanion(updated));
  }

  Future<void> deleteProfile(String profileId) async {
    final db = await database;
    await db.deleteProfileAndConfigs(profileId);
  }

  // --- Profile Config / Template Operations ---

  Future<Map<String, dynamic>> loadProfileConfig(String profileId) async {
    await migrateLegacyProfileConfig(profileId);
    final db = await database;
    final rows = await db.fetchProfileConfigRows(profileId);

    final Map<String, dynamic> result = {};
    for (final row in rows) {
      final key = row.key;
      final type = row.valueType;
      final valStr = row.value;

      if (valStr == null) continue;

      if (type == 'int') {
        result[key] = int.tryParse(valStr);
      } else if (type == 'bool') {
        result[key] = valStr.toLowerCase() == 'true';
      } else if (type == 'json') {
        try {
          result[key] = jsonDecode(valStr);
        } catch (_) {
          result[key] = valStr;
        }
      } else {
        result[key] = valStr;
      }
    }
    return result;
  }

  Future<void> setProfileConfigValue(
    String profileId,
    String key,
    dynamic value,
  ) async {
    final db = await database;
    if (value == null) {
      await db.deleteProfileConfigRow(profileId, key);
      return;
    }

    await db.upsertProfileConfigRow(_configToCompanion(profileId, key, value));
  }

  Future<void> removeProfileConfigValue(String profileId, String key) async {
    final db = await database;
    await db.deleteProfileConfigRow(profileId, key);
  }

  Future<void> replaceProfileConfigs(
    String profileId,
    Map<String, dynamic> configs,
  ) async {
    final db = await database;
    final entries = <ProfileConfigsCompanion>[];
    configs.forEach((key, value) {
      if (value == null) return;
      entries.add(_configToCompanion(profileId, key, value));
    });
    await db.replaceProfileConfigRows(profileId, entries);
  }

  // --- Global Settings Operations ---

  Future<String?> getGlobalSetting(String key) async {
    final db = await database;
    return db.fetchGlobalSetting(key);
  }

  Future<void> setGlobalSetting(String key, String value) async {
    final db = await database;
    await db.upsertGlobalSetting(key, value);
  }

  // --- Run History Operations ---

  Future<List<RunRecord>> loadRunHistory({
    String? profileId,
    String operation = 'All',
  }) async {
    await migrateLegacyHistoryFiles();
    final db = await database;
    final rows = await db.fetchRunHistory(
      profileId: profileId,
      operation: operation,
    );
    final records = rows.map(_rowToRunRecord).toList();
    records.sort((a, b) => b.startTime.compareTo(a.startTime));
    return records;
  }

  Future<void> saveRunRecord(String profileId, RunRecord record) async {
    final db = await database;
    await db.upsertRunHistoryRow(_runRecordToCompanion(profileId, record));
  }

  Future<void> clearRunHistory({
    String? profileId,
    String operation = 'All',
  }) async {
    await migrateLegacyHistoryFiles();
    final db = await database;
    await db.deleteRunHistory(profileId: profileId, operation: operation);
  }

  // Gene - Dec, 28, 2026: Drift v3 helpers for multi-step pipelines and persistent failed-file retry lists.
  Future<List<PipelineRow>> loadPipelines(String profileId) async {
    final db = await database;
    return db.fetchPipelines(profileId);
  }

  Future<void> savePipelineRow(PipelinesCompanion entry) async {
    final db = await database;
    await db.upsertPipelineRow(entry);
  }

  Future<void> deletePipeline(String pipelineId) async {
    final db = await database;
    await db.deletePipelineRow(pipelineId);
  }

  Future<void> saveFailedFiles({
    required String runId,
    required String profileId,
    required String operation,
    required List<Map<String, String>> items,
  }) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final rows = <FailedFileEntriesCompanion>[];
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      rows.add(
        FailedFileEntriesCompanion.insert(
          id: '${runId}_$i',
          runId: runId,
          profileId: profileId,
          operation: operation,
          sourcePath: item['src'] ?? '',
          destPath: Value(item['dest']),
          reason: item['reason'] ?? '',
          createdAt: nowIso,
        ),
      );
    }
    await db.replaceFailedFilesForRun(runId, rows);
  }

  Future<List<FailedFileRow>> loadFailedFilesForRun(String runId) async {
    final db = await database;
    return db.fetchFailedFilesForRun(runId);
  }

  Future<void> clearFailedFilesForRun(String runId) async {
    final db = await database;
    await db.deleteFailedFilesForRun(runId);
  }

  Future<void> close() async {
    if (_openingDb != null) {
      try {
        await _openingDb;
      } catch (_) {}
    }
    if (_migratingHistory != null) {
      try {
        await _migratingHistory;
      } catch (_) {}
    }
    final db = _db;
    _db = null;
    _openedDirPath = null;
    if (db != null) {
      await db.close();
    }
  }
}

// Gene - Dec, 3, 2026: Scoped profile export/import service excluding credentials and runtime state.
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;

import '../models/app_profile.dart';
import '../models/ftp_upload_source.dart';
import '../providers/copy_files_provider.dart';
import 'app_sqlite_service.dart';
import 'global_db_service.dart';
import 'local_db_service.dart';

class ProfileImportResult {
  final AppProfile profile;
  final int importedKeyCount;
  final List<String> modulesIncluded;
  final bool needsFtpCredentials;
  final String message;

  const ProfileImportResult({
    required this.profile,
    required this.importedKeyCount,
    required this.modulesIncluded,
    required this.needsFtpCredentials,
    required this.message,
  });
}

class _ParsedProfileBundle {
  final String profileName;
  final String profileDescription;
  final bool isPinned;
  final Map<String, dynamic> configs;
  final List<String> modulesIncluded;

  const _ParsedProfileBundle({
    required this.profileName,
    required this.profileDescription,
    required this.isPinned,
    required this.configs,
    required this.modulesIncluded,
  });
}

class ProfileBundleService {
  static final ProfileBundleService _instance =
      ProfileBundleService._internal();
  factory ProfileBundleService() => _instance;
  ProfileBundleService._internal();

  static const String bundleType = 'profile_bundle';
  static const int schemaVersion = 1;

  static const Set<String> _excludedExactKeys = {
    'ftp_username',
    'ftp_password',
    'recent_directories',
  };

  // Gene - Dec, 28, 2026: Also strip webhook URLs and SSH passphrases from exported profile bundles.
  // static const List<String> _blockedSubstrings = [
  //   'password',
  //   'secret',
  //   'token',
  //   'credential',
  //   'api_key',
  //   'private_key',
  //   'username',
  // ];
  static const List<String> _blockedSubstrings = [
    'password',
    'secret',
    'token',
    'credential',
    'api_key',
    'private_key',
    'passphrase',
    'webhook',
    'username',
  ];

  static bool isSensitiveOrTransientKey(String key) {
    final lower = key.trim().toLowerCase();
    if (_excludedExactKeys.contains(lower)) return true;
    return _blockedSubstrings.any(lower.contains);
  }

  static String? _sanitizePath(String? raw) {
    if (raw == null) return null;
    final clean = raw.replaceAll('"', '').replaceAll("'", '').trim();
    return clean.isEmpty ? null : clean;
  }

  static List<Map<String, dynamic>> _parseSanitizedDirectoryPairs(
    dynamic rawValue,
  ) {
    dynamic decoded = rawValue;
    if (rawValue is String) {
      if (rawValue.trim().isEmpty) return const [];
      try {
        decoded = jsonDecode(rawValue);
      } catch (_) {
        return const [];
      }
    }
    if (decoded is! List) return const [];

    final result = <Map<String, dynamic>>[];
    for (final entry in decoded) {
      if (entry is! Map) continue;
      final pair = DirectoryPair.fromJson(Map<String, dynamic>.from(entry));
      result.add(
        DirectoryPair(
          sourcePath: _sanitizePath(pair.sourcePath),
          destPath: _sanitizePath(pair.destPath),
          runOrder: pair.runOrder.clamp(1, 10),
        ).toJson(),
      );
    }
    return result;
  }

  static List<Map<String, dynamic>> _parseSanitizedUploadSources(
    dynamic rawValue,
  ) {
    dynamic decoded = rawValue;
    if (rawValue is String) {
      if (rawValue.trim().isEmpty) return const [];
      try {
        decoded = jsonDecode(rawValue);
      } catch (_) {
        return const [];
      }
    }
    if (decoded is! List) return const [];

    final result = <Map<String, dynamic>>[];
    for (final entry in decoded) {
      if (entry is! Map) continue;
      final src = FtpUploadSource.fromJson(Map<String, dynamic>.from(entry));
      result.add(src.toJson(includeRuntimeState: false));
    }
    return result;
  }

  String _sectionForKey(String key) {
    if (key == 'sourcePath' ||
        key == 'destPath' ||
        key.startsWith('transfer_')) {
      return 'transfer';
    }
    if (key.startsWith('copy_')) return 'copy';
    if (key.startsWith('delete_')) return 'delete';
    if (key.startsWith('count_')) return 'count';
    if (key.startsWith('ftp_')) return 'ftp';
    return 'other';
  }

  String _moduleLabelForSection(String section) {
    switch (section) {
      case 'transfer':
        return 'Transfer';
      case 'copy':
        return 'Copy';
      case 'delete':
        return 'Delete';
      case 'count':
        return 'Count';
      case 'ftp':
        return 'FTP';
      default:
        return 'Other';
    }
  }

  Future<Map<String, dynamic>> exportProfileJson(
    AppProfile profile, {
    DateTime? now,
  }) async {
    final configs = await AppSqliteService().loadProfileConfig(profile.id);

    final sections = <String, Map<String, dynamic>>{
      'transfer': <String, dynamic>{},
      'copy': <String, dynamic>{},
      'delete': <String, dynamic>{},
      'count': <String, dynamic>{},
      'ftp': <String, dynamic>{},
      'other': <String, dynamic>{},
    };

    final sortedKeys = configs.keys.toList()..sort();
    for (final key in sortedKeys) {
      if (isSensitiveOrTransientKey(key)) continue;
      final rawValue = configs[key];
      if (rawValue == null) continue;

      dynamic exportValue = rawValue;
      if (key == 'copy_directoryPairs') {
        exportValue = _parseSanitizedDirectoryPairs(rawValue);
      } else if (key == 'ftp_uploadSources') {
        exportValue = _parseSanitizedUploadSources(rawValue);
      }

      final section = _sectionForKey(key);
      sections[section]![key] = exportValue;
    }

    return {
      'app': 'Files Utility',
      'type': bundleType,
      'schemaVersion': schemaVersion,
      'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'profile': {
        'name': profile.name,
        'description': profile.description,
        'isPinned': profile.isPinned,
      },
      'settings': sections,
    };
  }

  Future<String> exportProfileJsonString(
    AppProfile profile, {
    DateTime? now,
  }) async {
    final map = await exportProfileJson(profile, now: now);
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  _ParsedProfileBundle _parseBundle(String jsonStr) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonStr);
    } on FormatException catch (e) {
      throw FormatException('Invalid JSON file: ${e.message}');
    }

    if (decoded is! Map) {
      throw const FormatException('Invalid profile bundle format.');
    }

    final map = Map<String, dynamic>.from(decoded);
    final rawType = map['type'] as String?;
    if (rawType == 'ftp_settings' ||
        rawType == 'ftp_sources' ||
        rawType == 'copy_settings' ||
        rawType == 'copy_pairs') {
      throw FormatException(
        'This file is a module-only export ($rawType), not a Profile Bundle.',
      );
    }
    if (rawType != bundleType) {
      throw FormatException(
        'Unsupported export file type: ${rawType ?? 'unknown'}. Expected $bundleType.',
      );
    }

    final profileMap = map['profile'] is Map
        ? Map<String, dynamic>.from(map['profile'] as Map)
        : <String, dynamic>{};
    final rawName = (profileMap['name'] as String? ?? '').trim();
    final profileName = rawName.isEmpty ? 'Imported Profile' : rawName;
    final profileDescription = (profileMap['description'] as String? ?? '')
        .trim();
    final isPinned = profileMap['isPinned'] == true;

    final rawSettings = map['settings'];
    if (rawSettings is! Map) {
      throw const FormatException(
        'Missing "settings" object in profile bundle.',
      );
    }

    final settingsMap = Map<String, dynamic>.from(rawSettings);
    final configs = <String, dynamic>{};
    final modulesIncluded = <String>[];

    const orderedSections = [
      'transfer',
      'copy',
      'delete',
      'count',
      'ftp',
      'other',
    ];

    for (final sectionName in orderedSections) {
      final rawSection = settingsMap[sectionName];
      if (rawSection is! Map) continue;
      final sectionEntries = Map<String, dynamic>.from(rawSection);
      bool addedForSection = false;

      for (final entry in sectionEntries.entries) {
        final key = entry.key;
        final val = entry.value;
        if (isSensitiveOrTransientKey(key) || val == null) continue;

        if (key == 'copy_directoryPairs') {
          final pairs = _parseSanitizedDirectoryPairs(val);
          configs[key] = jsonEncode(pairs);
          addedForSection = true;
          continue;
        }
        if (key == 'ftp_uploadSources') {
          final sources = _parseSanitizedUploadSources(val);
          configs[key] = jsonEncode(sources);
          addedForSection = true;
          continue;
        }

        if (val is bool || val is int || val is String) {
          configs[key] = val;
          addedForSection = true;
        } else if (val is num) {
          configs[key] = val.toInt();
          addedForSection = true;
        } else if (val is List) {
          configs[key] = val.map((e) => e.toString()).toList();
          addedForSection = true;
        } else if (val is Map) {
          configs[key] = Map<String, dynamic>.from(val);
          addedForSection = true;
        }
      }

      if (addedForSection) {
        modulesIncluded.add(_moduleLabelForSection(sectionName));
      }
    }

    return _ParsedProfileBundle(
      profileName: profileName,
      profileDescription: profileDescription,
      isPinned: isPinned,
      configs: configs,
      modulesIncluded: modulesIncluded,
    );
  }

  Future<ProfileImportResult> importBundleIntoProfile(
    String targetProfileId,
    String jsonStr,
  ) async {
    final parsed = _parseBundle(jsonStr);

    final profiles = GlobalDbService().profiles.isNotEmpty
        ? GlobalDbService().profiles
        : await AppSqliteService().getAllProfiles();
    final targetProfile = profiles.firstWhere(
      (p) => p.id == targetProfileId,
      orElse: () =>
          throw StateError('Target profile not found: $targetProfileId'),
    );

    final existingConfig = await AppSqliteService().loadProfileConfig(
      targetProfileId,
    );
    final mergedConfig = Map<String, dynamic>.from(parsed.configs);

    final prevHost = (existingConfig['ftp_host'] as String? ?? '')
        .trim()
        .toLowerCase();
    final importedHost = (mergedConfig['ftp_host'] as String? ?? '')
        .trim()
        .toLowerCase();
    final sameHost =
        prevHost.isNotEmpty &&
        importedHost.isNotEmpty &&
        prevHost == importedHost;

    if (sameHost) {
      final prevUser = existingConfig['ftp_username'];
      final prevPass = existingConfig['ftp_password'];
      if (prevUser is String && prevUser.isNotEmpty) {
        mergedConfig['ftp_username'] = prevUser;
      }
      if (prevPass is String && prevPass.isNotEmpty) {
        mergedConfig['ftp_password'] = prevPass;
      }
    }

    final existingRecent = existingConfig['recent_directories'];
    if (existingRecent is List) {
      mergedConfig['recent_directories'] = existingRecent
          .map((e) => e.toString())
          .toList();
    }

    await AppSqliteService().replaceProfileConfigs(
      targetProfileId,
      mergedConfig,
    );

    if (LocalDbService().isInitialized &&
        LocalDbService().currentProfileId == targetProfileId) {
      await LocalDbService().reload();
    }

    final hasFtpHost = importedHost.isNotEmpty;
    final hasUsername =
        mergedConfig['ftp_username'] is String &&
        (mergedConfig['ftp_username'] as String).isNotEmpty;
    final hasPassword =
        mergedConfig['ftp_password'] is String &&
        (mergedConfig['ftp_password'] as String).isNotEmpty;
    final needsFtpCredentials = hasFtpHost && (!hasUsername || !hasPassword);

    final msg =
        'Imported ${parsed.configs.length} setting(s) into "${targetProfile.name}".'
        '${needsFtpCredentials ? ' Re-enter your FTP username and password in FTP Upload settings.' : ''}';

    return ProfileImportResult(
      profile: targetProfile,
      importedKeyCount: parsed.configs.length,
      modulesIncluded: parsed.modulesIncluded,
      needsFtpCredentials: needsFtpCredentials,
      message: msg,
    );
  }

  Future<ProfileImportResult> importBundleAsNewProfile(String jsonStr) async {
    final parsed = _parseBundle(jsonStr);
    await GlobalDbService().init();

    final uniqueName = GlobalDbService().makeUniqueProfileName(
      parsed.profileName,
      suffix: 'Imported',
      preferBareName: true,
    );
    final newProfile = await GlobalDbService().createProfile(
      uniqueName,
      parsed.profileDescription,
      isPinned: parsed.isPinned,
    );

    if (parsed.configs.isNotEmpty) {
      await AppSqliteService().replaceProfileConfigs(
        newProfile.id,
        parsed.configs,
      );
    }

    final importedHost = (parsed.configs['ftp_host'] as String? ?? '').trim();
    final needsFtpCredentials = importedHost.isNotEmpty;

    final msg =
        'Imported profile "${newProfile.name}" (${parsed.configs.length} setting(s)).'
        '${needsFtpCredentials ? ' Re-enter your FTP username and password in FTP Upload settings.' : ''}';

    return ProfileImportResult(
      profile: newProfile,
      importedKeyCount: parsed.configs.length,
      modulesIncluded: parsed.modulesIncluded,
      needsFtpCredentials: needsFtpCredentials,
      message: msg,
    );
  }

  static String buildSuggestedFileName(String profileName) {
    final sanitized = profileName
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*\s]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final base = sanitized.isEmpty ? 'profile' : sanitized;
    return '${base}_profile.json';
  }

  Future<String?> exportProfileToDisk(AppProfile profile) async {
    final location = await getSaveLocation(
      suggestedName: buildSuggestedFileName(profile.name),
      acceptedTypeGroups: const [
        XTypeGroup(label: 'JSON', extensions: ['json']),
      ],
    );
    if (location == null) return null;

    var outPath = location.path;
    if (!outPath.toLowerCase().endsWith('.json')) {
      outPath = '$outPath.json';
    }
    final content = await exportProfileJsonString(profile);
    await File(outPath).writeAsString(content);
    return 'Exported profile "${profile.name}" to ${p.basename(outPath)} (FTP username/password omitted).';
  }

  Future<ProfileImportResult?> importFromDiskIntoProfile(
    String targetProfileId,
  ) async {
    final picked = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'JSON', extensions: ['json']),
      ],
    );
    if (picked == null) return null;

    final content = await File(picked.path).readAsString();
    return importBundleIntoProfile(targetProfileId, content);
  }

  Future<ProfileImportResult?> importFromDiskAsNewProfile() async {
    final picked = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'JSON', extensions: ['json']),
      ],
    );
    if (picked == null) return null;

    final content = await File(picked.path).readAsString();
    return importBundleAsNewProfile(content);
  }
}

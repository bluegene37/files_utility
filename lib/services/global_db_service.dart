// Gene - Dec, 3, 2026: Add rename, pin, last-used tracking, duplicate, and change listeners to GlobalDbService
// import 'package:logging/logging.dart';
// import 'package:uuid/uuid.dart';
// import '../models/app_profile.dart';
// import 'app_sqlite_service.dart';
//
// class GlobalDbService {
//   static final GlobalDbService _instance = GlobalDbService._internal();
//   factory GlobalDbService() => _instance;
//   GlobalDbService._internal();
//
//   final Logger _log = Logger('GlobalDbService');
//   List<AppProfile> _profiles = [];
//   bool _isInitialized = false;
//
//   String? get appDirPath => AppSqliteService().appDirPath;
//
//   Future<void> init() async {
//     if (_isInitialized) return;
//     try {
//       _profiles = await AppSqliteService().getAllProfiles();
//
//       // Ensure at least one default profile exists
//       if (_profiles.isEmpty) {
//         final defaultProfile = AppProfile(
//           id: 'default',
//           name: 'Default Run',
//           description: 'Default configuration',
//         );
//         await AppSqliteService().saveProfile(defaultProfile);
//         _profiles = [defaultProfile];
//       }
//
//       _isInitialized = true;
//     } catch (e, stack) {
//       _log.severe('Failed to initialize GlobalDbService', e, stack);
//       _profiles = [
//         AppProfile(
//           id: 'default',
//           name: 'Default Run',
//           description: 'Fallback profile',
//         ),
//       ];
//       _isInitialized = true;
//     }
//   }
//
//   List<AppProfile> get profiles => _profiles;
//
//   Future<AppProfile> createProfile(String name, String description) async {
//     final newProfile = AppProfile(
//       id: const Uuid().v4(),
//       name: name,
//       description: description,
//     );
//     _profiles.add(newProfile);
//     await AppSqliteService().saveProfile(newProfile);
//     return newProfile;
//   }
//
//   Future<void> deleteProfile(String id) async {
//     if (_profiles.length <= 1) return; // Don't delete the last profile
//     _profiles.removeWhere((p) => p.id == id);
//     await AppSqliteService().deleteProfile(id);
//   }
// }

import 'dart:convert';

import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';

import '../models/app_profile.dart';
import '../models/ftp_upload_source.dart';
import 'app_sqlite_service.dart';
import 'credential_obfuscator.dart';

class GlobalDbService {
  static final GlobalDbService _instance = GlobalDbService._internal();
  factory GlobalDbService() => _instance;
  GlobalDbService._internal();

  static const String _lastProfileIdKey = 'last_profile_id';

  final Logger _log = Logger('GlobalDbService');
  final List<void Function()> _listeners = [];
  List<AppProfile> _profiles = [];
  bool _isInitialized = false;
  String? _loadedDirPath;

  String? get appDirPath => AppSqliteService().appDirPath;

  void addListener(void Function() listener) {
    if (!_listeners.contains(listener)) {
      _listeners.add(listener);
    }
  }

  void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }

  void _notifyListeners() {
    for (final listener in List<void Function()>.from(_listeners)) {
      try {
        listener();
      } catch (_) {}
    }
  }

  void resetForTesting() {
    _isInitialized = false;
    _loadedDirPath = null;
    _profiles = [];
    _notifyListeners();
  }

  Future<void> init() async {
    final currentDir = AppSqliteService().appDirPath;
    if (_isInitialized && _loadedDirPath == currentDir) return;
    await reload();
  }

  Future<void> reload() async {
    try {
      _profiles = await AppSqliteService().getAllProfiles();

      if (_profiles.isEmpty) {
        final now = DateTime.now().toUtc();
        final defaultProfile = AppProfile(
          id: 'default',
          name: 'Default Run',
          description: 'Default configuration',
          createdAt: now,
          updatedAt: now,
        );
        await AppSqliteService().saveProfile(defaultProfile);
        _profiles = [defaultProfile];
      }

      _sortProfiles();
      _loadedDirPath = AppSqliteService().appDirPath;
      _isInitialized = true;
    } catch (e, stack) {
      _log.severe('Failed to initialize GlobalDbService', e, stack);
      _profiles = [
        AppProfile(
          id: 'default',
          name: 'Default Run',
          description: 'Fallback profile',
        ),
      ];
      _isInitialized = true;
    }
    _notifyListeners();
  }

  List<AppProfile> get profiles => _profiles;

  void _sortProfiles() {
    _profiles.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      final aUsed = a.lastUsedAt;
      final bUsed = b.lastUsedAt;
      if (aUsed != null || bUsed != null) {
        if (aUsed == null) return 1;
        if (bUsed == null) return -1;
        final cmp = bUsed.compareTo(aUsed);
        if (cmp != 0) return cmp;
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  String makeUniqueProfileName(
    String baseName, {
    String suffix = 'Copy',
    bool preferBareName = false,
  }) {
    final trimmedBase = baseName.trim().isEmpty ? 'Profile' : baseName.trim();
    final existingLower = _profiles
        .map((p) => p.name.trim().toLowerCase())
        .toSet();

    if (preferBareName && !existingLower.contains(trimmedBase.toLowerCase())) {
      return trimmedBase;
    }

    final firstCandidate = '$trimmedBase ($suffix)';
    if (!existingLower.contains(firstCandidate.toLowerCase())) {
      return firstCandidate;
    }

    int counter = 2;
    while (true) {
      final candidate = '$trimmedBase ($suffix $counter)';
      if (!existingLower.contains(candidate.toLowerCase())) {
        return candidate;
      }
      counter++;
    }
  }

  Future<AppProfile> createProfile(
    String name,
    String description, {
    bool isPinned = false,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Profile name cannot be empty.');
    }
    final now = DateTime.now().toUtc();
    final newProfile = AppProfile(
      id: const Uuid().v4(),
      name: trimmedName,
      description: description.trim(),
      isPinned: isPinned,
      createdAt: now,
      updatedAt: now,
    );
    _profiles.add(newProfile);
    _sortProfiles();
    await AppSqliteService().saveProfile(newProfile);
    _notifyListeners();
    return newProfile;
  }

  Future<AppProfile> updateProfile(
    String id, {
    required String name,
    required String description,
    bool? isPinned,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Profile name cannot be empty.');
    }

    final index = _profiles.indexWhere((p) => p.id == id);
    if (index == -1) {
      throw StateError('Profile not found: $id');
    }

    final updated = _profiles[index].copyWith(
      name: trimmedName,
      description: description.trim(),
      isPinned: isPinned,
      updatedAt: DateTime.now().toUtc(),
    );
    _profiles[index] = updated;
    _sortProfiles();
    await AppSqliteService().updateProfile(updated);
    _notifyListeners();
    return updated;
  }

  Future<AppProfile> togglePin(String id) async {
    final index = _profiles.indexWhere((p) => p.id == id);
    if (index == -1) {
      throw StateError('Profile not found: $id');
    }
    final current = _profiles[index];
    return updateProfile(
      id,
      name: current.name,
      description: current.description,
      isPinned: !current.isPinned,
    );
  }

  Future<void> markProfileUsed(String id) async {
    final now = DateTime.now().toUtc();
    final index = _profiles.indexWhere((p) => p.id == id);
    if (index != -1) {
      _profiles[index] = _profiles[index].copyWith(
        lastUsedAt: now,
        updatedAt: now,
      );
      _sortProfiles();
    }
    await AppSqliteService().touchProfileLastUsed(id, now);
    await AppSqliteService().setGlobalSetting(_lastProfileIdKey, id);
    _notifyListeners();
  }

  Future<String?> getLastUsedProfileId() async {
    if (_profiles.isEmpty) return null;
    try {
      final savedId = await AppSqliteService().getGlobalSetting(
        _lastProfileIdKey,
      );
      if (savedId != null && _profiles.any((p) => p.id == savedId)) {
        return savedId;
      }
    } catch (_) {}
    return _profiles.first.id;
  }

  Future<AppProfile> duplicateProfile(
    String sourceId, {
    String? name,
    String? description,
  }) async {
    final source = _profiles.firstWhere(
      (p) => p.id == sourceId,
      orElse: () => throw StateError('Profile not found: $sourceId'),
    );

    final targetName = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : makeUniqueProfileName(source.name, suffix: 'Copy');
    final targetDescription = description?.trim() ?? source.description;

    final now = DateTime.now().toUtc();
    final newProfile = AppProfile(
      id: const Uuid().v4(),
      name: targetName,
      description: targetDescription,
      isPinned: false,
      createdAt: now,
      updatedAt: now,
    );

    final sourceConfigs = await AppSqliteService().loadProfileConfig(sourceId);
    final clonedConfigs = Map<String, dynamic>.from(sourceConfigs);

    final rawPassword = clonedConfigs['ftp_password'];
    if (rawPassword is String && rawPassword.isNotEmpty) {
      final decoded = CredentialObfuscator.decode(
        rawPassword,
        profileId: sourceId,
      );
      if (decoded.isNotEmpty) {
        clonedConfigs['ftp_password'] = CredentialObfuscator.encode(
          decoded,
          profileId: newProfile.id,
        );
      } else {
        clonedConfigs.remove('ftp_password');
      }
    }

    final rawSources = clonedConfigs['ftp_uploadSources'];
    if (rawSources is String && rawSources.isNotEmpty) {
      try {
        final decodedList = jsonDecode(rawSources) as List<dynamic>;
        final sanitized = decodedList
            .whereType<Map>()
            .map(
              (m) => FtpUploadSource.fromJson(
                Map<String, dynamic>.from(m),
              ).toJson(includeRuntimeState: false),
            )
            .toList();
        clonedConfigs['ftp_uploadSources'] = jsonEncode(sanitized);
      } catch (_) {}
    }

    await AppSqliteService().saveProfile(newProfile);
    if (clonedConfigs.isNotEmpty) {
      await AppSqliteService().replaceProfileConfigs(
        newProfile.id,
        clonedConfigs,
      );
    }

    _profiles.add(newProfile);
    _sortProfiles();
    _notifyListeners();
    return newProfile;
  }

  Future<void> deleteProfile(String id) async {
    if (_profiles.length <= 1) return; // Don't delete the last profile
    _profiles.removeWhere((p) => p.id == id);
    await AppSqliteService().deleteProfile(id);
    _notifyListeners();
  }
}

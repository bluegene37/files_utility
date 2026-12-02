// Gene - Dec, 3, 2026: Unit tests for profile-level export/import bundle isolation and zero-secrets sanitization.
import 'dart:convert';
import 'dart:io';

import 'package:files_utility/models/ftp_upload_source.dart';
import 'package:files_utility/providers/copy_files_provider.dart';
import 'package:files_utility/services/app_sqlite_service.dart';
import 'package:files_utility/services/credential_obfuscator.dart';
import 'package:files_utility/services/global_db_service.dart';
import 'package:files_utility/services/local_db_service.dart';
import 'package:files_utility/services/profile_bundle_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    await AppSqliteService().close();
    GlobalDbService().resetForTesting();
    tempDir = Directory.systemTemp.createTempSync('files_utility_bundle_test_');
    AppSqliteService().appDirPath = tempDir.path;
    await GlobalDbService().init();
  });

  tearDown(() async {
    await AppSqliteService().close();
    GlobalDbService().resetForTesting();
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } on FileSystemException catch (_) {}
  });

  test(
    'round-trips all 5 modules while stripping credentials, runtime state, and recent directories',
    () async {
      final sourceProfile = await GlobalDbService().createProfile(
        'Server Sync',
        'Full 5-module job',
        isPinned: true,
      );

      final seededConfigs = <String, dynamic>{
        // Transfer
        'sourcePath': '/tmp/tx_src',
        'destPath': '/tmp/tx_dst',
        'transfer_enableDateRange': true,
        'transfer_logInterval': 50,
        // Copy
        'copy_useMultiDirs': true,
        'copy_directoryPairs': jsonEncode([
          DirectoryPair(
            sourcePath: '/tmp/c_src1',
            destPath: '/tmp/c_dst1',
            runOrder: 2,
          ).toJson(),
        ]),
        // Delete
        'delete_targetPath': '/tmp/del_target',
        'delete_selectedYear': 2026,
        'delete_validMonths': ['Jan', 'Feb', 'Mar'],
        // Count
        'count_targetPath': '/tmp/count_target',
        'count_selectedCategories': ['images', 'documents'],
        // FTP
        'ftp_host': 'ftp.example.com',
        'ftp_port': 21,
        'ftp_username': 'example_user',
        'ftp_password': CredentialObfuscator.encode(
          'example-secret-123',
          profileId: sourceProfile.id,
        ),
        'ftp_uploadSources': jsonEncode([
          const FtpUploadSource(
            name: 'Photos',
            localPath: '/tmp/ftp_photos',
            ftpDest: '/uploads/photos',
            lastCompletedMonth: '2026-11',
            lastCompletedAt: '2026-11-29T12:00:00Z',
          ).toJson(),
        ]),
        // Local transient state
        'recent_directories': ['/tmp/recent_1'],
      };

      await AppSqliteService().replaceProfileConfigs(
        sourceProfile.id,
        seededConfigs,
      );

      final exportedJsonStr = await ProfileBundleService()
          .exportProfileJsonString(
            sourceProfile,
            now: DateTime.utc(2026, 12, 3, 6, 0),
          );

      // Zero-secrets & zero-runtime-state assertions
      expect(exportedJsonStr, isNot(contains('ftp_username')));
      expect(exportedJsonStr, isNot(contains('ftp_password')));
      expect(exportedJsonStr, isNot(contains('example_user')));
      expect(exportedJsonStr, isNot(contains('example-secret-123')));
      expect(exportedJsonStr, isNot(contains('recent_directories')));
      expect(exportedJsonStr, isNot(contains('lastCompletedMonth')));
      expect(exportedJsonStr, isNot(contains('lastCompletedAt')));

      final decoded = jsonDecode(exportedJsonStr) as Map<String, dynamic>;
      expect(decoded['type'], ProfileBundleService.bundleType);
      expect(decoded['schemaVersion'], 1);
      expect(decoded['profile']['name'], 'Server Sync');
      expect(decoded['profile']['isPinned'], true);

      final importRes = await ProfileBundleService().importBundleAsNewProfile(
        exportedJsonStr,
      );
      expect(importRes.profile.name, 'Server Sync (Imported)');
      expect(importRes.needsFtpCredentials, isTrue);
      expect(
        importRes.modulesIncluded,
        containsAll(['Transfer', 'Copy', 'Delete', 'Count', 'FTP']),
      );

      final importedCfg = await AppSqliteService().loadProfileConfig(
        importRes.profile.id,
      );
      expect(importedCfg['sourcePath'], '/tmp/tx_src');
      expect(importedCfg['copy_useMultiDirs'], true);
      expect(importedCfg['delete_validMonths'], ['Jan', 'Feb', 'Mar']);
      expect(importedCfg['count_selectedCategories'], ['images', 'documents']);
      expect(importedCfg['ftp_host'], 'ftp.example.com');
      expect(importedCfg.containsKey('ftp_username'), isFalse);
      expect(importedCfg.containsKey('ftp_password'), isFalse);
      expect(importedCfg.containsKey('recent_directories'), isFalse);

      final pairs =
          jsonDecode(importedCfg['copy_directoryPairs'] as String) as List;
      expect(pairs.single['source'], '/tmp/c_src1');
      expect(pairs.single['runOrder'], 2);

      final sources =
          jsonDecode(importedCfg['ftp_uploadSources'] as String) as List;
      expect(sources.single['name'], 'Photos');
      expect(sources.single.containsKey('lastCompletedMonth'), isFalse);
    },
  );

  test('ignores manually injected secret keys inside bundle JSON', () async {
    final target = await GlobalDbService().createProfile('Target', '');
    final maliciousBundle = jsonEncode({
      'app': 'Files Utility',
      'type': 'profile_bundle',
      'schemaVersion': 1,
      'profile': {'name': 'Malicious'},
      'settings': {
        'ftp': {
          'ftp_host': 'ftp.example.com',
          'ftp_username': 'injected_user',
          'ftp_password': 'injected_password',
          'ftp_api_token': 'injected_token',
        },
        'other': {'custom_secret': 'nope', 'safe_note': 'keep-me'},
      },
    });

    await ProfileBundleService().importBundleIntoProfile(
      target.id,
      maliciousBundle,
    );
    final cfg = await AppSqliteService().loadProfileConfig(target.id);
    expect(cfg['ftp_host'], 'ftp.example.com');
    expect(cfg['safe_note'], 'keep-me');
    expect(cfg.containsKey('ftp_username'), isFalse);
    expect(cfg.containsKey('ftp_password'), isFalse);
    expect(cfg.containsKey('ftp_api_token'), isFalse);
    expect(cfg.containsKey('custom_secret'), isFalse);
  });

  test(
    'importBundleIntoProfile replaces only target profile settings and leaves other profiles untouched',
    () async {
      final profileA = await GlobalDbService().createProfile(
        'Source A',
        'Export source',
      );
      final profileB = await GlobalDbService().createProfile(
        'Target B',
        'Original target desc',
        isPinned: true,
      );
      final profileC = await GlobalDbService().createProfile(
        'Bystander C',
        'Untouched profile',
      );

      await AppSqliteService().replaceProfileConfigs(profileA.id, {
        'sourcePath': '/tmp/a_tx_src',
        'ftp_host': 'ftp.example.com',
        'ftp_port': 2121,
      });

      final bPassword = CredentialObfuscator.encode(
        'b-pass',
        profileId: profileB.id,
      );
      await AppSqliteService().replaceProfileConfigs(profileB.id, {
        'delete_targetPath': '/tmp/b_stale_delete',
        'ftp_host': 'other.example.com',
        'ftp_username': 'example_b_user',
        'ftp_password': bPassword,
        'recent_directories': ['/tmp/b_recent'],
      });

      await AppSqliteService().replaceProfileConfigs(profileC.id, {
        'count_targetPath': '/tmp/c_untouched',
      });

      await LocalDbService().init(profileB.id);

      final bundleJson = await ProfileBundleService().exportProfileJsonString(
        profileA,
      );

      // 1. Different host clears old FTP credentials and keeps target identity + recent dirs
      final resDifferentHost = await ProfileBundleService()
          .importBundleIntoProfile(profileB.id, bundleJson);
      expect(resDifferentHost.needsFtpCredentials, isTrue);

      final updatedBProfile = GlobalDbService().profiles.firstWhere(
        (p) => p.id == profileB.id,
      );
      expect(updatedBProfile.name, 'Target B');
      expect(updatedBProfile.description, 'Original target desc');
      expect(updatedBProfile.isPinned, isTrue);

      final cfgBAfter = await AppSqliteService().loadProfileConfig(profileB.id);
      expect(cfgBAfter['sourcePath'], '/tmp/a_tx_src');
      expect(cfgBAfter['ftp_host'], 'ftp.example.com');
      expect(cfgBAfter['ftp_port'], 2121);
      expect(cfgBAfter.containsKey('delete_targetPath'), isFalse);
      expect(cfgBAfter.containsKey('ftp_username'), isFalse);
      expect(cfgBAfter.containsKey('ftp_password'), isFalse);
      expect(cfgBAfter['recent_directories'], ['/tmp/b_recent']);
      // Active LocalDbService reloaded automatically
      expect(LocalDbService().getString('sourcePath'), '/tmp/a_tx_src');

      // Bystander C is completely untouched
      final cfgC = await AppSqliteService().loadProfileConfig(profileC.id);
      expect(cfgC['count_targetPath'], '/tmp/c_untouched');

      // 2. Same host preserves existing local FTP credentials
      await AppSqliteService().setProfileConfigValue(
        profileB.id,
        'ftp_username',
        'example_b_same_host',
      );
      await AppSqliteService().setProfileConfigValue(
        profileB.id,
        'ftp_password',
        bPassword,
      );

      final resSameHost = await ProfileBundleService().importBundleIntoProfile(
        profileB.id,
        bundleJson,
      );
      expect(resSameHost.needsFtpCredentials, isFalse);
      final cfgBSame = await AppSqliteService().loadProfileConfig(profileB.id);
      expect(cfgBSame['ftp_username'], 'example_b_same_host');
      expect(cfgBSame['ftp_password'], bPassword);
    },
  );

  test(
    'rejects module-only exports and malformed JSON with FormatException',
    () async {
      final target = GlobalDbService().profiles.first;

      for (final badType in [
        'ftp_settings',
        'ftp_sources',
        'copy_settings',
        'copy_pairs',
        'unknown_type',
      ]) {
        final payload = jsonEncode({'type': badType, 'settings': {}});
        await expectLater(
          () => ProfileBundleService().importBundleIntoProfile(
            target.id,
            payload,
          ),
          throwsFormatException,
        );
      }

      await expectLater(
        () =>
            ProfileBundleService().importBundleAsNewProfile('{not valid json'),
        throwsFormatException,
      );
    },
  );
}

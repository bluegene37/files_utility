// Regression: ISSUE-003 — clearing a path field only cleared it in memory, so
// the previous path silently came back on profile switch or app restart.
// Found by /qa on 2026-08-30
// Report: .gstack/qa-reports/qa-report-files-utility-2026-08-30.md
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
// Gene - Dec, 3, 2026: Drop sqflite_common_ffi setup now that Drift + sqlite3 handles SQLite
// import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:files_utility/providers/copy_files_provider.dart';
import 'package:files_utility/providers/count_files_provider.dart';
import 'package:files_utility/providers/delete_files_provider.dart';
// Gene - Nov, 21, 2026: Verify cleared FTP paths and credentials do not reappear on reload
import 'package:files_utility/providers/ftp_files_provider.dart';
import 'package:files_utility/providers/transfer_files_provider.dart';
import 'package:files_utility/services/app_sqlite_service.dart';
import 'package:files_utility/services/local_db_service.dart';

/// Waits until the config keys actually hold [expected].
///
/// The providers' setters are `void` and start `_saveSettings()` without
/// awaiting it, and that method awaits one database write per key in order,
/// so a later key is still unwritten while an earlier one is already done.
/// A fixed sleep is therefore a race: it passed locally and failed on the
/// slower Linux CI runner, which had not reached the destination key yet.
Future<void> _settle(
  Map<String, String?> expected, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final db = LocalDbService();
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (expected.entries.every((e) => db.getString(e.key) == e.value)) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // sqfliteFfiInit();
    // databaseFactory = databaseFactoryFfi;
    AppSqliteService().appDirPath = Directory.systemTemp
        .createTempSync('files_utility_qa_paths_')
        .path;
    await LocalDbService().init('qa_default');
  });

  test('Delete target survives being cleared', () async {
    final provider = DeleteFilesProvider();
    provider.setTargetPath('/tmp/qa_delete_target');
    await _settle({'delete_targetPath': '/tmp/qa_delete_target'});
    expect(provider.targetPath, '/tmp/qa_delete_target');

    provider.setTargetPath('');
    await _settle({'delete_targetPath': null});
    expect(provider.targetPath, isNull);

    await provider.reloadSettings();
    expect(
      provider.targetPath,
      isNull,
      reason: 'cleared Delete target came back from the database',
    );
  });

  test('Count target stays cleared across a reload', () async {
    final provider = CountFilesProvider();
    provider.setTargetPath('/tmp/qa_count_target');
    await _settle({'count_targetPath': '/tmp/qa_count_target'});
    provider.setTargetPath('');
    await _settle({'count_targetPath': null});

    await provider.reloadSettings();
    expect(
      provider.targetPath,
      isNull,
      reason: 'cleared Count target came back from the database',
    );
  });

  test('Copy source and destination stay cleared across a reload', () async {
    final provider = CopyFilesProvider();
    provider.setSourcePath('/tmp/qa_copy_src');
    provider.setDestPath('/tmp/qa_copy_dst');
    await _settle({
      'copy_sourcePath': '/tmp/qa_copy_src',
      'copy_destPath': '/tmp/qa_copy_dst',
    });

    provider.setSourcePath('');
    provider.setDestPath('');
    await _settle({'copy_sourcePath': null, 'copy_destPath': null});

    await provider.reloadSettings();
    expect(
      provider.sourcePath,
      isNull,
      reason: 'cleared Copy source came back from the database',
    );
    expect(
      provider.destPath,
      isNull,
      reason: 'cleared Copy destination came back from the database',
    );
  });

  test(
    'Transfer source and destination stay cleared across a reload',
    () async {
      final provider = TransferFilesProvider();
      provider.setSourcePath('/tmp/qa_transfer_src');
      provider.setDestPath('/tmp/qa_transfer_dst');
      await _settle({
        'sourcePath': '/tmp/qa_transfer_src',
        'destPath': '/tmp/qa_transfer_dst',
      });

      provider.setSourcePath('');
      provider.setDestPath('');
      await _settle({'sourcePath': null, 'destPath': null});

      await provider.reloadSettings();
      expect(
        provider.sourcePath,
        isNull,
        reason: 'cleared Transfer source came back from the database',
      );
      expect(
        provider.destPath,
        isNull,
        reason: 'cleared Transfer destination came back from the database',
      );
    },
  );

  // Gene - Nov, 21, 2026: Regression check that cleared FTP fields stay cleared across reloadSettings()
  // Gene - Nov, 24, 2026: Dispose provider, use flushSavesForTest(), and allow 60s timeout for slow Windows CI runners.
  // test('FTP paths and credentials stay cleared across a reload', () async {
  //   final provider = FtpFilesProvider();
  //   provider
  //     ..setSourcePath('/tmp/qa_ftp_src')
  //     ..setHost('ftp.example.com')
  //     ..setUsername('test_user')
  //     ..setPassword('test_pass_123')
  //     ..setRemoteDirectory('Backups')
  //     ..setSubfolders('FolderA');
  //   await _settle({
  //     'ftp_sourcePath': '/tmp/qa_ftp_src',
  //     'ftp_host': 'ftp.example.com',
  //     'ftp_username': 'test_user',
  //     'ftp_remoteDirectory': 'Backups',
  //     'ftp_subfolders': 'FolderA',
  //   });
  //
  //   provider
  //     ..setSourcePath('')
  //     ..setHost('')
  //     ..setUsername('')
  //     ..setPassword('')
  //     ..setRemoteDirectory('')
  //     ..setSubfolders('');
  //   await _settle({
  //     'ftp_sourcePath': null,
  //     'ftp_host': null,
  //     'ftp_username': null,
  //     'ftp_password': null,
  //     'ftp_remoteDirectory': null,
  //     'ftp_subfolders': null,
  //   });
  test('FTP paths and credentials stay cleared across a reload', () async {
    final provider = FtpFilesProvider();
    addTearDown(provider.dispose);
    provider
      ..setSourcePath('/tmp/qa_ftp_src')
      ..setHost('ftp.example.com')
      ..setUsername('test_user')
      ..setPassword('test_pass_123')
      ..setRemoteDirectory('Backups')
      ..setSubfolders('FolderA');
    // Gene - Nov, 24, 2026: Wait for FtpFilesProvider serialized save queue instead of fixed-timeout _settle polling on slow Windows CI.
    // await _settle({
    //   'ftp_sourcePath': '/tmp/qa_ftp_src',
    //   'ftp_host': 'ftp.example.com',
    //   'ftp_username': 'test_user',
    //   'ftp_remoteDirectory': 'Backups',
    //   'ftp_subfolders': 'FolderA',
    // });
    await provider.flushSavesForTest();

    provider
      ..setSourcePath('')
      ..setHost('')
      ..setUsername('')
      ..setPassword('')
      ..setRemoteDirectory('')
      ..setSubfolders('');
    // Gene - Nov, 24, 2026: Wait for FtpFilesProvider serialized save queue instead of fixed-timeout _settle polling on slow Windows CI.
    // await _settle({
    //   'ftp_sourcePath': null,
    //   'ftp_host': null,
    //   'ftp_username': null,
    //   'ftp_password': null,
    //   'ftp_remoteDirectory': null,
    //   'ftp_subfolders': null,
    // });
    await provider.flushSavesForTest();

    await provider.reloadSettings();
    expect(provider.sourcePath, isNull);
    expect(provider.host, isEmpty);
    expect(provider.username, isEmpty);
    expect(provider.password, isEmpty);
    expect(provider.remoteDirectory, isEmpty);
    expect(provider.subfolders, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

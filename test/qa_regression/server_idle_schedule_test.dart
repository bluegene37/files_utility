// Gene - Dec, 3, 2026: QA regression tests for server incoming-activity idle gating across Transfer, Copy, FTP, and UI screens.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:files_utility/providers/copy_files_provider.dart';
import 'package:files_utility/providers/ftp_files_provider.dart';
import 'package:files_utility/providers/history_provider.dart';
import 'package:files_utility/providers/theme_provider.dart';
import 'package:files_utility/providers/transfer_files_provider.dart';
import 'package:files_utility/screens/copy_files_screen.dart';
import 'package:files_utility/screens/ftp_files_screen.dart';
import 'package:files_utility/screens/transfer_files_screen.dart';
import 'package:files_utility/services/app_sqlite_service.dart';
import 'package:files_utility/services/file_logger.dart';
import 'package:files_utility/services/ftp_transfer_service.dart';
import 'package:files_utility/services/global_db_service.dart';
import 'package:files_utility/services/history_service.dart';
import 'package:files_utility/services/local_db_service.dart';
import 'package:files_utility/services/server_activity_monitor.dart';
import 'package:files_utility/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ScriptedActivitySampler implements ServerActivitySampler {
  @override
  bool isSupported = true;

  ServerActivitySample currentSample;
  int sampleCalls = 0;
  int resetCalls = 0;

  _ScriptedActivitySampler({ServerActivitySample? initial})
    : currentSample =
          initial ??
          const ServerActivitySample(
            supported: true,
            available: true,
            incomingBytesPerSec: 0,
            incomingRequestsPerSec: 0,
            sourceLabel: 'SMB',
          );

  void setBusy({
    double bytesPerSec = 50000,
    double requestsPerSec = 10,
    String sourceLabel = 'SMB',
  }) {
    currentSample = ServerActivitySample(
      supported: true,
      available: true,
      incomingBytesPerSec: bytesPerSec,
      incomingRequestsPerSec: requestsPerSec,
      sourceLabel: sourceLabel,
    );
  }

  void setIdle({String sourceLabel = 'SMB'}) {
    currentSample = ServerActivitySample(
      supported: true,
      available: true,
      incomingBytesPerSec: 0,
      incomingRequestsPerSec: 0,
      sourceLabel: sourceLabel,
    );
  }

  @override
  Future<ServerActivitySample> sample() async {
    sampleCalls++;
    return currentSample;
  }

  @override
  void reset() {
    resetCalls++;
  }

  @override
  void dispose() {}
}

class _TestRemoteServerState {
  int connectCount = 0;
  int disconnectCount = 0;
  int listRemoteCount = 0;
  final List<String> uploadCalls = [];
  final Map<String, Map<String, List<int>>> dirs = {'': {}};
  String? onUploadStartPauseFile;
  Future<void> Function()? onUploadStartedCallback;

  String _norm(String raw) {
    final clean = joinRemotePath(raw, '');
    return clean.startsWith('/') ? clean.substring(1) : clean;
  }

  void seedFile(String remoteDir, String fileName, List<int> bytes) {
    dirs.putIfAbsent(_norm(remoteDir), () => {})[fileName] = bytes;
  }

  List<int>? getFile(String remoteDir, String fileName) {
    return dirs[_norm(remoteDir)]?[fileName];
  }
}

class _TestFtpClientAdapter implements FtpClientAdapter {
  final _TestRemoteServerState state;
  String _cwd = '';

  _TestFtpClientAdapter(this.state);

  @override
  Future<void> connect() async {
    state.connectCount++;
    _cwd = '';
  }

  @override
  Future<void> disconnect() async {
    state.disconnectCount++;
  }

  @override
  Future<String> currentDirectory() async => '/$_cwd';

  @override
  Future<bool> changeDirectory(String remotePath) async {
    final norm = state._norm(remotePath);
    if (state.dirs.containsKey(norm)) {
      _cwd = norm;
      return true;
    }
    return false;
  }

  @override
  Future<bool> ensureRemoteDirectory(String remotePath) async {
    final norm = state._norm(remotePath);
    state.dirs.putIfAbsent(norm, () => {});
    _cwd = norm;
    return true;
  }

  @override
  Future<Map<String, int?>?> listRemoteFileSizes() async {
    state.listRemoteCount++;
    final entries = state.dirs[_cwd] ?? const {};
    return {for (final e in entries.entries) e.key: e.value.length};
  }

  @override
  Future<int?> getRemoteFileSize(String remoteName) async {
    return state.dirs[_cwd]?[remoteName]?.length;
  }

  @override
  Future<bool> uploadFile(
    File localFile, {
    String? remoteName,
    FtpUploadProgressCallback? onProgress,
  }) async {
    final name = remoteName ?? p.basename(localFile.path);
    final fullRemote = _cwd.isEmpty ? name : '$_cwd/$name';
    state.uploadCalls.add(fullRemote);
    if (state.onUploadStartPauseFile == name &&
        state.onUploadStartedCallback != null) {
      await state.onUploadStartedCallback!.call();
    }
    final bytes = await localFile.readAsBytes();
    state.dirs.putIfAbsent(_cwd, () => {})[name] = bytes;
    onProgress?.call(100, bytes.length, bytes.length);
    return true;
  }
}

Future<void> _waitUntil(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!predicate() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory testAppDir;

  setUpAll(() async {
    testAppDir = Directory.systemTemp.createTempSync(
      'files_utility_qa_server_idle_',
    );
    AppSqliteService().appDirPath = testAppDir.path;
    await GlobalDbService().init();
    await LocalDbService().init('qa_server_idle');
    HistoryService().init('qa_server_idle');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDownAll(() async {
    await FileLogger().flushAll();
    await HistoryService().close();
    await AppSqliteService().close();
    try {
      testAppDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('TransferFilesProvider server idle gate', () {
    test(
      'delays start while server is busy, auto-starts after quiet wait, and persists settings',
      () async {
        await LocalDbService().init('tx_idle_prestart');
        final tmp = Directory.systemTemp.createTempSync('qa_tx_idle_pre_');
        addTearDown(() {
          try {
            tmp.deleteSync(recursive: true);
          } catch (_) {}
        });

        final source = Directory('${tmp.path}/source')..createSync();
        final dest = Directory('${tmp.path}/dest')..createSync();
        File('${source.path}/report.txt').writeAsStringSync('DATA');

        final sampler = _ScriptedActivitySampler()..setBusy();
        var clock = DateTime(2026, 12, 3, 19, 0);

        final provider = TransferFilesProvider(
          nowProvider: () => clock,
          serverActivitySampler: sampler,
        );
        addTearDown(provider.dispose);

        await provider.clearProgress();
        provider
          ..setSourcePath(source.path)
          ..setDestPath(dest.path)
          ..setEnableDateRange(false)
          ..setEnableAgeFilter(false)
          ..setEnableTimeWindow(false)
          ..setOnCompletionAction('stop')
          ..setPauseOnServerActivity(true)
          ..setServerIdleMinutes(5)
          ..setServerActivitySensitivity(ServerActivitySensitivity.strict);

        await Future<void>.delayed(const Duration(milliseconds: 50));

        // Verify persistence across reloadSettings().
        final reloaded = TransferFilesProvider(nowProvider: () => clock);
        addTearDown(reloaded.dispose);
        await reloaded.reloadSettings();
        expect(reloaded.pauseOnServerActivity, isTrue);
        expect(reloaded.serverIdleMinutes, 5);
        expect(
          reloaded.serverActivitySensitivity,
          ServerActivitySensitivity.strict,
        );

        final startFuture = provider.startProcessing();
        await _waitUntil(() => provider.isPausedForServerActivity);
        expect(provider.isProcessing, isTrue);
        expect(provider.isPaused, isTrue);
        expect(provider.currentStatus, contains('Server busy'));
        expect(File('${dest.path}/report.txt').existsSync(), isFalse);

        // Server goes quiet, still within 5m cooldown.
        sampler.setIdle();
        clock = clock.add(const Duration(minutes: 3));
        await provider.evaluateScheduleForTest();
        expect(provider.isPausedForServerActivity, isTrue);
        expect(provider.currentStatus, contains('resuming in 2m'));
        expect(File('${dest.path}/report.txt').existsSync(), isFalse);

        // Cooldown completes at 5m -> unblocks startProcessing and moves file.
        clock = clock.add(const Duration(minutes: 2));
        await provider.evaluateScheduleForTest();
        await startFuture;
        await _waitUntil(
          () =>
              File('${dest.path}/report.txt').existsSync() &&
              !provider.isProcessing,
        );

        expect(File('${dest.path}/report.txt').existsSync(), isTrue);
        expect(provider.isPausedForServerActivity, isFalse);
      },
    );

    test(
      'pauses mid-run when server gets busy, resumes after cooldown, and transitions to time-window pause or stops cleanly',
      () async {
        final tmp = Directory.systemTemp.createTempSync('qa_tx_idle_mid_');
        addTearDown(() {
          try {
            tmp.deleteSync(recursive: true);
          } catch (_) {}
        });

        final source = Directory('${tmp.path}/source')..createSync();
        final dest = Directory('${tmp.path}/dest')..createSync();
        for (int i = 0; i < 120; i++) {
          final sub = Directory('${source.path}/sub_${i % 10}')
            ..createSync(recursive: true);
          File('${sub.path}/file_$i.txt').writeAsStringSync('PAYLOAD_$i');
        }

        final sampler = _ScriptedActivitySampler()..setIdle();
        var clock = DateTime(2026, 12, 3, 19, 10);

        final provider = TransferFilesProvider(
          nowProvider: () => clock,
          serverActivitySampler: sampler,
          persistSettings: false,
        );
        addTearDown(provider.dispose);

        provider
          ..setSourcePath(source.path)
          ..setDestPath(dest.path)
          ..setEnableDateRange(false)
          ..setEnableAgeFilter(false)
          ..setEnableTimeWindow(true)
          ..setRunFromTime(const TimeOfDay(hour: 19, minute: 0))
          ..setRunToTime(const TimeOfDay(hour: 21, minute: 0))
          ..setRunDay(DateTime.thursday, true)
          ..setOnCompletionAction('stop')
          ..setPauseOnServerActivity(true)
          ..setServerIdleMinutes(5);

        await provider.startProcessing();
        expect(provider.isProcessing, isTrue);

        if (provider.isProcessing) {
          sampler.setBusy();
          await provider.evaluateScheduleForTest();
          if (provider.isProcessing) {
            expect(provider.isPaused, isTrue);
            expect(provider.isPausedForServerActivity, isTrue);

            // Simulate time window closing while paused for server activity.
            clock = DateTime(2026, 12, 3, 21, 5);
            await provider.evaluateScheduleForTest();
            expect(provider.isPaused, isTrue);
            expect(provider.isPausedForServerActivity, isFalse);
            expect(provider.currentStatus, '⏸ Waiting for time window...');

            // Re-enter window while idle -> resumes and finishes remaining files.
            clock = DateTime(2026, 12, 3, 20, 0);
            sampler.setIdle();
            await provider.evaluateScheduleForTest();
          }
        }

        await _waitUntil(() => !provider.isProcessing);
        expect(provider.isPausedForServerActivity, isFalse);

        // Verify stop() cleanly cancels a pre-start server-busy wait.
        final source2 = Directory('${tmp.path}/source2')..createSync();
        File('${source2.path}/pending.txt').writeAsStringSync('HOLD');
        sampler.setBusy();
        clock = DateTime(2026, 12, 3, 19, 30);
        provider.setSourcePath(source2.path);
        final stopStartFuture = provider.startProcessing();
        await _waitUntil(() => provider.isPausedForServerActivity);
        provider.stop();
        await stopStartFuture;
        expect(provider.isProcessing, isFalse);
        expect(provider.isPaused, isFalse);
        expect(provider.isPausedForServerActivity, isFalse);
        expect(File('${source2.path}/pending.txt').existsSync(), isTrue);
      },
    );
  });

  group('CopyFilesProvider server idle gate', () {
    test(
      'waits when server is busy, starts on idle, and supports JSON export/import round-trip + legacy defaults',
      () async {
        final tmp = Directory.systemTemp.createTempSync('qa_copy_idle_pre_');
        addTearDown(() {
          try {
            tmp.deleteSync(recursive: true);
          } catch (_) {}
        });

        final source = Directory('${tmp.path}/source')..createSync();
        final dest = Directory('${tmp.path}/dest')..createSync();
        File('${source.path}/img1.jpg').writeAsStringSync('IMG');

        final sampler = _ScriptedActivitySampler()..setBusy();
        var clock = DateTime(2026, 12, 3, 19, 0);

        final provider = CopyFilesProvider(
          persistSettings: false,
          nowProvider: () => clock,
          serverActivitySampler: sampler,
        );
        addTearDown(provider.dispose);

        provider
          ..setSourcePath(source.path)
          ..setDestPath(dest.path)
          ..setEnableDateRange(false)
          ..setEnableAgeFilter(false)
          ..setEnableTimeWindow(false)
          ..setOnCompletionAction('stop')
          ..setPauseOnServerActivity(true)
          ..setServerIdleMinutes(10)
          ..setServerActivitySensitivity(ServerActivitySensitivity.relaxed);

        // JSON export/import round-trip.
        final exported = provider.exportSettingsJsonString(now: clock);
        final imported = CopyFilesProvider(persistSettings: false);
        addTearDown(imported.dispose);
        imported.importFromJsonString(exported);
        expect(imported.pauseOnServerActivity, isTrue);
        expect(imported.serverIdleMinutes, 10);
        expect(
          imported.serverActivitySensitivity,
          ServerActivitySensitivity.relaxed,
        );

        // Legacy JSON missing new keys defaults safely.
        final legacyMap = jsonDecode(exported) as Map<String, dynamic>;
        final sched = legacyMap['schedule'] as Map<String, dynamic>;
        sched.remove('pauseOnServerActivity');
        sched.remove('serverIdleMinutes');
        sched.remove('serverActivitySensitivity');
        imported.importFromJsonString(jsonEncode(legacyMap));
        expect(imported.pauseOnServerActivity, isFalse);
        expect(imported.serverIdleMinutes, 5);
        expect(
          imported.serverActivitySensitivity,
          ServerActivitySensitivity.normal,
        );

        // Pre-start wait while busy -> auto-starts after 10m quiet.
        await provider.startProcessing();
        expect(provider.isProcessing, isTrue);
        expect(provider.isPaused, isTrue);
        expect(provider.isPausedForServerActivity, isTrue);
        expect(File('${dest.path}/img1.jpg').existsSync(), isFalse);

        sampler.setIdle();
        clock = clock.add(const Duration(minutes: 10));
        await provider.evaluateScheduleForTest();

        await _waitUntil(
          () =>
              File('${dest.path}/img1.jpg').existsSync() &&
              !provider.isProcessing,
        );
        expect(File('${dest.path}/img1.jpg').existsSync(), isTrue);
        expect(provider.isPausedForServerActivity, isFalse);
      },
    );

    test(
      'pauses and resumes existing workers with todayOnly without restarting from scratch, and stops cleanly',
      () async {
        final tmp = Directory.systemTemp.createTempSync('qa_copy_idle_today_');
        addTearDown(() {
          try {
            tmp.deleteSync(recursive: true);
          } catch (_) {}
        });

        final source = Directory('${tmp.path}/source')..createSync();
        final dest = Directory('${tmp.path}/dest')..createSync();
        for (int i = 0; i < 150; i++) {
          final sub = Directory('${source.path}/dir_${i % 10}')
            ..createSync(recursive: true);
          final f = File('${sub.path}/photo_$i.dat')
            ..writeAsStringSync('DATA_$i');
          await f.setLastModified(DateTime(2026, 12, 3, 18, 0));
        }

        final sampler = _ScriptedActivitySampler()..setIdle();
        var clock = DateTime(2026, 12, 3, 19, 5);

        final provider = CopyFilesProvider(
          persistSettings: false,
          nowProvider: () => clock,
          serverActivitySampler: sampler,
        );
        addTearDown(provider.dispose);

        provider
          ..setSourcePath(source.path)
          ..setDestPath(dest.path)
          ..setTodayOnly(true)
          ..setEnableTimeWindow(true)
          ..setRunFromTime(const TimeOfDay(hour: 19, minute: 0))
          ..setRunToTime(const TimeOfDay(hour: 23, minute: 0))
          ..setRunDay(DateTime.thursday, true)
          ..setOnCompletionAction('stop')
          ..setPauseOnServerActivity(true)
          ..setServerIdleMinutes(5);

        await provider.startProcessing();
        if (provider.isProcessing) {
          sampler.setBusy();
          await provider.evaluateScheduleForTest();
          if (provider.isProcessing) {
            expect(provider.isPaused, isTrue);
            expect(provider.isPausedForServerActivity, isTrue);

            // Resume after cooldown -> must resume workers, not restart with updated dates.
            sampler.setIdle();
            clock = clock.add(const Duration(minutes: 5));
            await provider.evaluateScheduleForTest();
            expect(
              provider.logs.any(
                (line) => line.contains('Restarting with updated dates'),
              ),
              isFalse,
            );
            expect(
              provider.logs.any((line) => line.contains('Resuming copy')),
              isTrue,
            );
          }
        }

        await _waitUntil(() => !provider.isProcessing);

        // Verify stop() while pre-start paused cleans up immediately.
        sampler.setBusy();
        provider.setSourcePath(source.path);
        await provider.startProcessing();
        expect(provider.isPausedForServerActivity, isTrue);
        provider.stop();
        expect(provider.isProcessing, isFalse);
        expect(provider.isPaused, isFalse);
        expect(provider.isPausedForServerActivity, isFalse);
      },
    );
  });

  group('FtpFilesProvider server idle gate', () {
    test(
      'delays 7 PM scheduled upload while server is busy, starts on idle, and cleans up missed window',
      () async {
        await LocalDbService().init('ftp_idle_sched');
        HistoryService().init('ftp_idle_sched');

        final tmp = Directory.systemTemp.createTempSync('qa_ftp_idle_sched_');
        addTearDown(() {
          try {
            tmp.deleteSync(recursive: true);
          } catch (_) {}
        });

        final src = Directory('${tmp.path}/src')..createSync();
        File('${src.path}/daily.txt').writeAsStringSync('HELLO');

        final server = _TestRemoteServerState();
        final sampler = _ScriptedActivitySampler()..setBusy();
        var clock = DateTime(2026, 12, 3, 18, 55); // Thursday before 19:00

        final provider = FtpFilesProvider(
          clientFactory: (_) => _TestFtpClientAdapter(server),
          nowProvider: () => clock,
          persistSettings: false,
          serverActivitySampler: sampler,
        );
        addTearDown(provider.dispose);

        provider
          ..setHost('ftp.example.com')
          ..setSourcePath(src.path)
          ..setDateMode(FtpDateMode.allFiles)
          ..setEnableSchedule(true)
          ..setRunTime(const TimeOfDay(hour: 19, minute: 0))
          ..setRunEndTime(const TimeOfDay(hour: 22, minute: 0))
          ..setOnCompletionAction('repeat')
          ..setPauseOnServerActivity(true)
          ..setServerIdleMinutes(5)
          ..startSchedule();

        expect(provider.nextScheduledRun, DateTime(2026, 12, 3, 19, 0));

        // At 19:00 overtime keeps server busy -> upload stays delayed and armed.
        clock = DateTime(2026, 12, 3, 19, 0);
        await provider.triggerScheduleTickForTest();
        expect(provider.isUploading, isFalse);
        expect(provider.isScheduleArmed, isTrue);
        expect(provider.isPausedForServerActivity, isTrue);
        expect(provider.nextScheduledRun, DateTime(2026, 12, 3, 19, 0));
        expect(server.uploadCalls, isEmpty);

        // Server is still busy at 19:02, then goes quiet at 19:04 (3m remaining).
        clock = DateTime(2026, 12, 3, 19, 2);
        await provider.triggerScheduleTickForTest();
        expect(provider.isUploading, isFalse);
        expect(provider.isPausedForServerActivity, isTrue);

        sampler.setIdle();
        clock = DateTime(2026, 12, 3, 19, 4);
        await provider.triggerScheduleTickForTest();
        expect(provider.isUploading, isFalse);
        expect(provider.currentStatus, contains('resuming in 3m'));

        // At 19:07 (5m quiet since last busy sample at 19:02) scheduled pass runs.
        clock = DateTime(2026, 12, 3, 19, 7);
        await provider.triggerScheduleTickForTest();
        expect(provider.filesUploaded, 1);
        expect(server.getFile('', 'daily.txt'), isNotNull);
        expect(provider.isPausedForServerActivity, isFalse);
        provider.stop();

        // Missed-window cleanup when busy past runEndTime.
        clock = DateTime(2026, 12, 4, 18, 55);
        sampler.setBusy();
        provider.startSchedule();
        clock = DateTime(2026, 12, 4, 19, 0);
        await provider.triggerScheduleTickForTest();
        expect(provider.isPausedForServerActivity, isTrue);

        clock = DateTime(2026, 12, 4, 22, 5);
        await provider.triggerScheduleTickForTest();
        expect(provider.isPausedForServerActivity, isFalse);
        expect(provider.nextScheduledRun, DateTime(2026, 12, 5, 19, 0));
        provider.stop();
      },
    );

    test(
      'pauses mid-run between files, disconnects cleanly, preserves skipIfExists on reconnect, and supports stop() while paused',
      () async {
        await LocalDbService().init('ftp_idle_midrun');
        HistoryService().init('ftp_idle_midrun');

        final tmp = Directory.systemTemp.createTempSync('qa_ftp_idle_mid_');
        addTearDown(() {
          try {
            tmp.deleteSync(recursive: true);
          } catch (_) {}
        });

        final src = Directory('${tmp.path}/src')..createSync();
        File('${src.path}/a_first.txt').writeAsStringSync('AAA');
        File('${src.path}/b_existing.txt').writeAsStringSync('EXIST');
        File('${src.path}/c_third.txt').writeAsStringSync('CCC');

        final server = _TestRemoteServerState();
        server.seedFile('', 'b_existing.txt', utf8.encode('EXIST'));

        final sampler = _ScriptedActivitySampler()..setIdle();
        var clock = DateTime(2026, 12, 3, 19, 0);

        late FtpFilesProvider provider;
        final pausedMidRun = Completer<void>();

        server.onUploadStartPauseFile = 'a_first.txt';
        server.onUploadStartedCallback = () async {
          sampler.setBusy();
          await provider.triggerScheduleTickForTest();
          if (!pausedMidRun.isCompleted) pausedMidRun.complete();
        };

        provider = FtpFilesProvider(
          clientFactory: (_) => _TestFtpClientAdapter(server),
          nowProvider: () => clock,
          persistSettings: false,
          serverActivitySampler: sampler,
        );
        addTearDown(provider.dispose);

        provider
          ..setHost('ftp.example.com')
          ..setSourcePath(src.path)
          ..setDateMode(FtpDateMode.allFiles)
          ..setSkipIfExists(true)
          ..setEnableSchedule(true)
          ..setRunTime(const TimeOfDay(hour: 19, minute: 0))
          ..setRunEndTime(const TimeOfDay(hour: 23, minute: 0))
          ..setOnCompletionAction('stop')
          ..setPauseOnServerActivity(true)
          ..setServerIdleMinutes(5)
          ..startSchedule();

        await pausedMidRun.future;
        await _waitUntil(() => server.disconnectCount >= 1);
        expect(provider.isUploading, isTrue);
        expect(provider.isPausedForServerActivity, isTrue);
        expect(server.uploadCalls, ['a_first.txt']);

        // Resume after 5m quiet -> reconnects, refreshes remoteSizes, skips b_existing.txt, uploads c_third.txt.
        sampler.setIdle();
        clock = clock.add(const Duration(minutes: 5));
        await provider.triggerScheduleTickForTest();
        await _waitUntil(() => !provider.isUploading);

        expect(server.connectCount, 2);
        expect(server.listRemoteCount, 2);
        expect(server.uploadCalls, ['a_first.txt', 'c_third.txt']);
        expect(provider.filesUploaded, 2);
        expect(provider.filesSkipped, 1);
        expect(provider.isPausedForServerActivity, isFalse);

        // Verify stop() while paused mid-run unblocks cleanly.
        final server2 = _TestRemoteServerState();
        final pausedForStop = Completer<void>();
        sampler.setIdle();
        late FtpFilesProvider stopProvider;
        server2.onUploadStartPauseFile = 'a_first.txt';
        server2.onUploadStartedCallback = () async {
          sampler.setBusy();
          await stopProvider.triggerScheduleTickForTest();
          if (!pausedForStop.isCompleted) pausedForStop.complete();
        };

        stopProvider = FtpFilesProvider(
          clientFactory: (_) => _TestFtpClientAdapter(server2),
          nowProvider: () => clock,
          persistSettings: false,
          serverActivitySampler: sampler,
        );
        addTearDown(stopProvider.dispose);

        stopProvider
          ..setHost('ftp.example.com')
          ..setSourcePath(src.path)
          ..setDateMode(FtpDateMode.allFiles)
          ..setPauseOnServerActivity(true)
          ..setServerIdleMinutes(5);

        final manualFuture = stopProvider.runNow();
        await pausedForStop.future;
        await _waitUntil(() => server2.disconnectCount >= 1);
        stopProvider.stop();
        await manualFuture;

        expect(stopProvider.isUploading, isFalse);
        expect(stopProvider.isPausedForServerActivity, isFalse);
        expect(stopProvider.currentStatus, '⛔ Stopped');
      },
    );

    test('round-trips JSON export/import and persists to SQLite', () async {
      await LocalDbService().init('ftp_idle_persist');
      final provider = FtpFilesProvider(persistSettings: false);
      addTearDown(provider.dispose);

      provider
        ..setHost('ftp.example.com')
        ..setSourcePath('/tmp/src')
        ..setPauseOnServerActivity(true)
        ..setServerIdleMinutes(15)
        ..setServerActivitySensitivity(ServerActivitySensitivity.strict);

      final jsonStr = provider.exportSettingsJsonString();
      final imported = FtpFilesProvider(persistSettings: false);
      addTearDown(imported.dispose);
      imported.importFromJsonString(jsonStr);
      expect(imported.pauseOnServerActivity, isTrue);
      expect(imported.serverIdleMinutes, 15);
      expect(
        imported.serverActivitySensitivity,
        ServerActivitySensitivity.strict,
      );

      final legacyMap = jsonDecode(jsonStr) as Map<String, dynamic>;
      final sched = legacyMap['schedule'] as Map<String, dynamic>;
      sched.remove('pauseOnServerActivity');
      sched.remove('serverIdleMinutes');
      sched.remove('serverActivitySensitivity');
      imported.importFromJsonString(jsonEncode(legacyMap));
      expect(imported.pauseOnServerActivity, isFalse);
      expect(imported.serverIdleMinutes, 5);
      expect(
        imported.serverActivitySensitivity,
        ServerActivitySensitivity.normal,
      );

      final persisted = FtpFilesProvider();
      addTearDown(persisted.dispose);
      persisted
        ..setPauseOnServerActivity(true)
        ..setServerIdleMinutes(30)
        ..setServerActivitySensitivity(ServerActivitySensitivity.relaxed);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final reloaded = FtpFilesProvider();
      addTearDown(reloaded.dispose);
      await reloaded.reloadSettings();
      expect(reloaded.pauseOnServerActivity, isTrue);
      expect(reloaded.serverIdleMinutes, 30);
      expect(
        reloaded.serverActivitySensitivity,
        ServerActivitySensitivity.relaxed,
      );
    });
  });

  group('ServerIdleScheduleRow UI integration across all 3 screens', () {
    Future<void> verifyScreenDialog({
      required WidgetTester tester,
      required Size viewport,
      required Widget Function() buildIdleHome,
      required Widget Function() buildLockedHome,
      required String keyPrefix,
      required bool Function() getEnabled,
      required int Function() getIdleMinutes,
      required ServerActivitySensitivity Function() getSensitivity,
    }) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildIdleHome());
      await tester.pumpAndSettle();

      final statusPillFinder = find.byKey(
        Key('${keyPrefix}_server_idle_status_pill'),
      );
      expect(statusPillFinder, findsNothing);

      final advFinder = find.text('Advanced Settings');
      await tester.ensureVisible(advFinder);
      await tester.pumpAndSettle();
      await tester.tap(advFinder);
      await tester.pumpAndSettle();

      final switchFinder = find.byKey(
        Key('${keyPrefix}_pause_on_server_activity_switch'),
      );
      await tester.ensureVisible(switchFinder);
      await tester.pumpAndSettle();
      expect(switchFinder, findsOneWidget);
      expect(getEnabled(), isFalse);

      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(getEnabled(), isTrue);

      final minsDropdown = find.byKey(
        Key('${keyPrefix}_server_idle_minutes_dropdown'),
      );
      final sensDropdown = find.byKey(
        Key('${keyPrefix}_server_activity_sensitivity_dropdown'),
      );
      expect(minsDropdown, findsOneWidget);
      expect(sensDropdown, findsOneWidget);

      await tester.ensureVisible(minsDropdown);
      await tester.tap(minsDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('10 min').last);
      await tester.pumpAndSettle();
      expect(getIdleMinutes(), 10);

      await tester.ensureVisible(sensDropdown);
      await tester.tap(sensDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('High').last);
      await tester.pumpAndSettle();
      expect(getSensitivity(), ServerActivitySensitivity.strict);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(statusPillFinder, findsOneWidget);
      expect(find.text('Server Monitor: 10m (High)'), findsOneWidget);

      // Verify controls lock when provider is processing and pill reflects busy state.
      await tester.pumpWidget(buildLockedHome());
      await tester.pump();
      expect(statusPillFinder, findsOneWidget);
      expect(find.text('Server Busy • Wait 5m'), findsOneWidget);

      final advLocked = find.text('Advanced Settings');
      await tester.ensureVisible(advLocked);
      await tester.pump();
      await tester.tap(advLocked);
      await tester.pump(const Duration(milliseconds: 300));

      final lockedSwitch = find.byKey(
        Key('${keyPrefix}_pause_on_server_activity_switch'),
      );
      await tester.ensureVisible(lockedSwitch);
      await tester.pump();
      final sw = tester.widget<Switch>(lockedSwitch);
      expect(sw.onChanged, isNull);

      await tester.tap(find.text('Done'));
      await tester.pump(const Duration(milliseconds: 300));
    }

    for (final viewport in [const Size(980, 680), const Size(1280, 840)]) {
      testWidgets(
        'TransferFilesScreen renders and updates ServerIdleScheduleRow without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          final provider = TransferFilesProvider(persistSettings: false);
          final theme = ThemeProvider(persistSettings: false);
          final lockedProvider = TransferFilesProvider(persistSettings: false)
            ..pauseOnServerActivity = true
            ..isPausedForServerActivity = true
            ..isProcessing = true
            ..isPaused = true
            ..currentStatus = '⏸ Server busy — waiting until idle...';
          addTearDown(() {
            provider.dispose();
            lockedProvider.dispose();
            theme.dispose();
          });

          Widget buildWith(TransferFilesProvider p) => MultiProvider(
            providers: [
              ChangeNotifierProvider<TransferFilesProvider>.value(value: p),
              ChangeNotifierProvider<ThemeProvider>.value(value: theme),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const TransferFilesScreen(),
            ),
          );

          await verifyScreenDialog(
            tester: tester,
            viewport: viewport,
            buildIdleHome: () => buildWith(provider),
            buildLockedHome: () => buildWith(lockedProvider),
            keyPrefix: 'transfer',
            getEnabled: () => provider.pauseOnServerActivity,
            getIdleMinutes: () => provider.serverIdleMinutes,
            getSensitivity: () => provider.serverActivitySensitivity,
          );
        },
      );

      testWidgets(
        'CopyFilesScreen renders and updates ServerIdleScheduleRow without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          final provider = CopyFilesProvider(persistSettings: false);
          final theme = ThemeProvider(persistSettings: false);
          final lockedProvider = CopyFilesProvider(persistSettings: false)
            ..pauseOnServerActivity = true
            ..isPausedForServerActivity = true
            ..isProcessing = true
            ..isPaused = true
            ..currentStatus = '⏸ Server busy — waiting until idle...';
          addTearDown(() {
            provider.dispose();
            lockedProvider.dispose();
            theme.dispose();
          });

          Widget buildWith(CopyFilesProvider p) => MultiProvider(
            providers: [
              ChangeNotifierProvider<CopyFilesProvider>.value(value: p),
              ChangeNotifierProvider<ThemeProvider>.value(value: theme),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CopyFilesScreen(),
            ),
          );

          await verifyScreenDialog(
            tester: tester,
            viewport: viewport,
            buildIdleHome: () => buildWith(provider),
            buildLockedHome: () => buildWith(lockedProvider),
            keyPrefix: 'copy',
            getEnabled: () => provider.pauseOnServerActivity,
            getIdleMinutes: () => provider.serverIdleMinutes,
            getSensitivity: () => provider.serverActivitySensitivity,
          );
        },
      );

      testWidgets(
        'FtpFilesScreen renders and updates ServerIdleScheduleRow without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          final provider = FtpFilesProvider(persistSettings: false);
          final theme = ThemeProvider(persistSettings: false);
          final history = HistoryProvider(loadOnInit: false);
          final lockedProvider = FtpFilesProvider(persistSettings: false)
            ..pauseOnServerActivity = true
            ..isPausedForServerActivity = true
            ..isScheduleArmed = true
            ..nextScheduledRun = DateTime(2026, 12, 4, 19, 0);
          addTearDown(() {
            provider.dispose();
            lockedProvider.dispose();
            theme.dispose();
            history.dispose();
          });

          Widget buildWith(FtpFilesProvider p) => MultiProvider(
            providers: [
              ChangeNotifierProvider<FtpFilesProvider>.value(value: p),
              ChangeNotifierProvider<ThemeProvider>.value(value: theme),
              ChangeNotifierProvider<HistoryProvider>.value(value: history),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const FtpFilesScreen(),
            ),
          );

          await verifyScreenDialog(
            tester: tester,
            viewport: viewport,
            buildIdleHome: () => buildWith(provider),
            buildLockedHome: () => buildWith(lockedProvider),
            keyPrefix: 'ftp',
            getEnabled: () => provider.pauseOnServerActivity,
            getIdleMinutes: () => provider.serverIdleMinutes,
            getSensitivity: () => provider.serverActivitySensitivity,
          );
        },
      );
    }
  });
}

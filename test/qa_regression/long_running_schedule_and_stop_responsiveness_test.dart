// Gene - Dec, 2, 2026: Regression tests for long-running scheduled re-runs,
// Today/Yesterday time-window restarts, and TransferFilesScreen PathRow locking while running.
import 'dart:io';

import 'package:files_utility/providers/copy_files_provider.dart';
import 'package:files_utility/providers/theme_provider.dart';
import 'package:files_utility/providers/transfer_files_provider.dart';
import 'package:files_utility/screens/transfer_files_screen.dart';
import 'package:files_utility/services/app_sqlite_service.dart';
import 'package:files_utility/services/file_logger.dart';
import 'package:files_utility/services/global_db_service.dart';
import 'package:files_utility/services/history_service.dart';
import 'package:files_utility/services/local_db_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

// Gene - Dec, 3, 2026: Drop sqflite_common_ffi setup now that Drift + sqlite3 handles SQLite
// import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _waitUntil(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!predicate() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory testAppDir;

  setUpAll(() async {
    // sqfliteFfiInit();
    // databaseFactory = databaseFactoryFfi;
    testAppDir = Directory.systemTemp.createTempSync(
      'files_utility_qa_long_run_',
    );
    AppSqliteService().appDirPath = testAppDir.path;
    await GlobalDbService().init();
    await LocalDbService().init('qa_long_run');
  });

  tearDownAll(() async {
    await HistoryService().close();
    await AppSqliteService().close();
    try {
      testAppDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test(
    'TransferFilesProvider scheduled next run restarts cleanly when onCompletionAction is pause',
    () async {
      final tmp = Directory.systemTemp.createTempSync('qa_tx_resched_');
      addTearDown(() {
        try {
          tmp.deleteSync(recursive: true);
        } catch (_) {}
      });

      final source = Directory('${tmp.path}/source')..createSync();
      final dest = Directory('${tmp.path}/dest')..createSync();
      File('${source.path}/day1.txt').writeAsStringSync('DAY1');

      // Clock starts 150ms before 01:00 so _scheduleNextRun() fires almost immediately.
      DateTime fakeNow = DateTime(2026, 12, 2, 0, 59, 59, 850);
      final provider = TransferFilesProvider(nowProvider: () => fakeNow);
      addTearDown(() => provider.dispose());

      await provider.clearProgress();
      provider.setSourcePath(source.path);
      provider.setDestPath(dest.path);
      provider.setEnableDateRange(false);
      provider.setEnableAgeFilter(false);
      // Gene - Dec, 20, 2026: Enable Run Time with same From/To (unrestricted daily run) so pause completion schedules next run.
      // provider.setEnableTimeWindow(false);
      provider.setEnableTimeWindow(true);
      provider.setRunFromTime(const TimeOfDay(hour: 1, minute: 0));
      provider.setRunToTime(const TimeOfDay(hour: 1, minute: 0));
      provider.setOnCompletionAction('pause');

      await Future<void>.delayed(const Duration(milliseconds: 100));
      await provider.startProcessing();

      // Wait for first run to complete and enter scheduled-pause state.
      await _waitUntil(
        () =>
            File('${dest.path}/day1.txt').existsSync() &&
            provider.isPaused &&
            provider.currentStatus.contains('Next run at'),
      );
      expect(provider.isProcessing, isTrue);

      // Advance clock past 01:00 so the 2nd run's completion schedules for tomorrow,
      // and drop a new file for the 2nd run to move.
      fakeNow = DateTime(2026, 12, 2, 1, 0, 5);
      File('${source.path}/day2.txt').writeAsStringSync('DAY2');

      // The 150ms reschedule timer should fire and move day2.txt (not abort on isProcessing).
      await _waitUntil(() => File('${dest.path}/day2.txt').existsSync());
      expect(File('${dest.path}/day2.txt').existsSync(), isTrue);

      // Stop cleanly from scheduled-pause state and verify controls unlock.
      await _waitUntil(() => provider.isPaused);
      provider.stop();
      expect(provider.isProcessing, isFalse);
      expect(provider.isPaused, isFalse);
    },
  );

  test(
    'CopyFilesProvider scheduled next run restarts cleanly when onCompletionAction is pause',
    () async {
      final tmp = Directory.systemTemp.createTempSync('qa_copy_resched_');
      addTearDown(() {
        try {
          tmp.deleteSync(recursive: true);
        } catch (_) {}
      });

      final source = Directory('${tmp.path}/source')..createSync();
      final dest = Directory('${tmp.path}/dest')..createSync();
      File('${source.path}/day1.txt').writeAsStringSync('DAY1');

      DateTime fakeNow = DateTime(2026, 12, 2, 0, 59, 59, 850);
      final provider = CopyFilesProvider(
        persistSettings: false,
        nowProvider: () => fakeNow,
      );
      addTearDown(() => provider.dispose());

      provider.setSourcePath(source.path);
      provider.setDestPath(dest.path);
      provider.setEnableDateRange(false);
      provider.setEnableAgeFilter(false);
      // Gene - Dec, 20, 2026: Enable Run Time with same From/To (unrestricted daily run) so pause completion schedules next run.
      // provider.setEnableTimeWindow(false);
      provider.setEnableTimeWindow(true);
      provider.setRunFromTime(const TimeOfDay(hour: 1, minute: 0));
      provider.setRunToTime(const TimeOfDay(hour: 1, minute: 0));
      provider.setOnCompletionAction('pause');

      await provider.startProcessing();

      await _waitUntil(
        () =>
            File('${dest.path}/day1.txt').existsSync() &&
            provider.isPaused &&
            provider.currentStatus.contains('Next run at'),
      );
      expect(provider.isProcessing, isTrue);

      fakeNow = DateTime(2026, 12, 2, 1, 0, 5);
      File('${source.path}/day2.txt').writeAsStringSync('DAY2');

      await _waitUntil(() => File('${dest.path}/day2.txt').existsSync());
      expect(File('${dest.path}/day2.txt').existsSync(), isTrue);

      await _waitUntil(() => provider.isPaused);
      provider.stop();
      expect(provider.isProcessing, isFalse);
      expect(provider.isPaused, isFalse);
    },
  );

  test(
    'CopyFilesProvider with todayOnly restarts with refreshed date when time window opens',
    () async {
      final tmp = Directory.systemTemp.createTempSync('qa_copy_today_win_');
      addTearDown(() {
        try {
          tmp.deleteSync(recursive: true);
        } catch (_) {}
      });

      final source = Directory('${tmp.path}/source')..createSync();
      final dest = Directory('${tmp.path}/dest')..createSync();

      // Start on Wednesday Dec 2 at 08:00, outside the 09:00-17:00 window.
      DateTime fakeNow = DateTime(2026, 12, 2, 8, 0);
      final provider = CopyFilesProvider(
        persistSettings: false,
        nowProvider: () => fakeNow,
      );
      addTearDown(() => provider.dispose());

      provider.setSourcePath(source.path);
      provider.setDestPath(dest.path);
      provider.setTodayOnly(true);
      provider.setEnableTimeWindow(true);
      provider.setRunFromTime(const TimeOfDay(hour: 9, minute: 0));
      provider.setRunToTime(const TimeOfDay(hour: 17, minute: 0));
      provider.setRunDay(DateTime.wednesday, true);
      provider.setRunDay(DateTime.thursday, true);
      provider.setOnCompletionAction('stop');

      await provider.startProcessing();
      expect(provider.isProcessing, isTrue);
      expect(provider.isPaused, isTrue);

      // Advance to Thursday Dec 3 at 09:30 (inside window) and add a Dec-3 file.
      fakeNow = DateTime(2026, 12, 3, 9, 30);
      final freshFile = File('${source.path}/thursday.txt')
        ..writeAsStringSync('FRESH');
      await freshFile.setLastModified(DateTime(2026, 12, 3, 9, 15));

      // Trigger schedule evaluation (same method _scheduleTimer invokes every 15s).
      provider.setEnableTimeWindow(true);

      await _waitUntil(() => !provider.isProcessing);
      expect(provider.fromDate, equals(DateTime(2026, 12, 3)));
      expect(provider.toDate, equals(DateTime(2026, 12, 3)));
      expect(File('${dest.path}/thursday.txt').existsSync(), isTrue);
    },
  );

  testWidgets(
    'TransferFilesScreen disables PathRow controls while running and keeps Stop clickable',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final transferProvider = TransferFilesProvider();
      final themeProvider = ThemeProvider();
      addTearDown(() {
        transferProvider.dispose();
        themeProvider.dispose();
      });

      // Put provider into an active processing state (outside time window pause-wait
      // so no filesystem work is needed inside FakeAsync).
      transferProvider.isProcessing = true;
      transferProvider.isPaused = true;
      transferProvider.currentStatus = '⏸ Waiting for time window...';

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TransferFilesProvider>.value(
              value: transferProvider,
            ),
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
          ],
          child: const MaterialApp(home: TransferFilesScreen()),
        ),
      );
      await tester.pump();

      // All PathRow TextFields, PopupMenuButtons, and Browse buttons are disabled while running.
      final textFields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      expect(textFields, hasLength(2));
      for (final tf in textFields) {
        expect(tf.enabled, isFalse);
      }

      final recentMenus = tester
          .widgetList<PopupMenuButton<String>>(
            find.byType(PopupMenuButton<String>),
          )
          .toList();
      expect(recentMenus, hasLength(2));
      for (final menu in recentMenus) {
        expect(menu.enabled, isFalse);
      }

      final browseButtons = tester
          .widgetList<ElevatedButton>(
            find.ancestor(
              of: find.text('Browse'),
              matching: find.byType(ElevatedButton),
            ),
          )
          .toList();
      expect(browseButtons, hasLength(2));
      for (final btn in browseButtons) {
        expect(btn.onPressed, isNull);
      }

      // Red Stop button remains clickable and cleanly exits processing state.
      final stopFinder = find.text('Stop');
      expect(stopFinder, findsOneWidget);
      await tester.tap(stopFinder);
      await tester.pumpAndSettle();

      expect(transferProvider.isProcessing, isFalse);
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await FileLogger().flushAll();
      });
      await tester.pump(const Duration(seconds: 11));
    },
  );

  // Gene - Dec, 20, 2026: Verify unscheduled runs stop cleanly even if onCompletionAction was set to pause,
  // Copy rejects identical source/dest, and saved progress scanning covers pair index >= 20.
  test(
    'TransferFilesProvider stops cleanly when enableTimeWindow is false even if onCompletionAction is pause',
    () async {
      final tmp = Directory.systemTemp.createTempSync('qa_tx_no_window_');
      addTearDown(() {
        try {
          tmp.deleteSync(recursive: true);
        } catch (_) {}
      });

      final source = Directory('${tmp.path}/source')..createSync();
      final dest = Directory('${tmp.path}/dest')..createSync();
      File('${source.path}/one.txt').writeAsStringSync('ONE');

      final provider = TransferFilesProvider();
      addTearDown(() => provider.dispose());

      await provider.clearProgress();
      provider.setSourcePath(source.path);
      provider.setDestPath(dest.path);
      provider.setEnableDateRange(false);
      provider.setEnableAgeFilter(false);
      provider.setEnableTimeWindow(false);
      provider.setOnCompletionAction('pause');

      await provider.startProcessing();
      await _waitUntil(
        () =>
            File('${dest.path}/one.txt').existsSync() && !provider.isProcessing,
      );
      expect(provider.isProcessing, isFalse);
      expect(provider.isPaused, isFalse);
      expect(provider.currentStatus, isNot(contains('Next run at')));
    },
  );

  test(
    'CopyFilesProvider stops cleanly when enableTimeWindow is false even if onCompletionAction is pause',
    () async {
      final tmp = Directory.systemTemp.createTempSync('qa_copy_no_window_');
      addTearDown(() {
        try {
          tmp.deleteSync(recursive: true);
        } catch (_) {}
      });

      final source = Directory('${tmp.path}/source')..createSync();
      final dest = Directory('${tmp.path}/dest')..createSync();
      File('${source.path}/one.txt').writeAsStringSync('ONE');

      final provider = CopyFilesProvider(persistSettings: false);
      addTearDown(() => provider.dispose());

      provider.setSourcePath(source.path);
      provider.setDestPath(dest.path);
      provider.setEnableDateRange(false);
      provider.setEnableAgeFilter(false);
      provider.setEnableTimeWindow(false);
      provider.setOnCompletionAction('pause');

      await provider.startProcessing();
      await _waitUntil(
        () =>
            File('${dest.path}/one.txt').existsSync() && !provider.isProcessing,
      );
      expect(provider.isProcessing, isFalse);
      expect(provider.isPaused, isFalse);
      expect(provider.currentStatus, isNot(contains('Next run at')));
    },
  );

  test('CopyFilesProvider rejects identical source and destination', () async {
    final tmp = Directory.systemTemp.createTempSync('qa_copy_same_dir_');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });

    final provider = CopyFilesProvider(persistSettings: false);
    addTearDown(() => provider.dispose());
    provider.setSourcePath(tmp.path);
    provider.setDestPath(tmp.path);
    provider.setEnableDateRange(false);
    provider.setEnableAgeFilter(false);

    await provider.startProcessing();
    expect(provider.isProcessing, isFalse);
    expect(provider.logs.any((l) => l.contains('same folder')), isTrue);
  });

  test(
    'CopyFilesProvider detects and clears saved progress for pair index >= 20',
    () async {
      final progressDir = Directory('${testAppDir.path}/progress')
        ..createSync(recursive: true);
      final profileId = LocalDbService().currentProfileId;
      final highPairFile = File(
        '${progressDir.path}/copy_progress_pair25_$profileId.json',
      )..writeAsStringSync('{}');

      final provider = CopyFilesProvider(persistSettings: false);
      addTearDown(() => provider.dispose());

      expect(provider.hasSavedProgress, isTrue);
      await provider.clearProgress();
      expect(highPairFile.existsSync(), isFalse);
      expect(provider.hasSavedProgress, isFalse);
    },
  );
}

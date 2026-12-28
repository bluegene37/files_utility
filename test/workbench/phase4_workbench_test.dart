// Gene - Dec, 28, 2026: Widget and integration tests for Phase 4 desktop workbench UX (Dashboard strip, Duplicate Finder, Pipelines, History Export, Command Palette, Sparkline, Log Console, Dry-Run, Global Activity Dock).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:files_utility/models/engine_options.dart';
import 'package:files_utility/models/pipeline_workflow.dart';
import 'package:files_utility/providers/duplicate_finder_provider.dart';
import 'package:files_utility/providers/history_provider.dart';
import 'package:files_utility/providers/pipeline_provider.dart';
import 'package:files_utility/providers/theme_provider.dart';
import 'package:files_utility/providers/update_provider.dart';
import 'package:files_utility/screens/duplicate_finder_screen.dart';
import 'package:files_utility/screens/history_screen.dart';
import 'package:files_utility/screens/main_screen.dart';
import 'package:files_utility/screens/pipeline_screen.dart';
import 'package:files_utility/services/app_sqlite_service.dart';
import 'package:files_utility/services/global_db_service.dart';
import 'package:files_utility/services/history_service.dart';
import 'package:files_utility/services/local_db_service.dart';
import 'package:files_utility/services/rust_v2_engine.dart';
import 'package:files_utility/services/update/update_info.dart';
import 'package:files_utility/services/update/update_service.dart';
import 'package:files_utility/theme/app_theme.dart';
import 'package:files_utility/widgets/command_palette_dialog.dart';
import 'package:files_utility/widgets/dry_run_preview_dialog.dart';
import 'package:files_utility/widgets/global_activity_dock.dart';
import 'package:files_utility/widgets/log_console_panel.dart';
import 'package:files_utility/widgets/throughput_sparkline.dart';

UpdateService _buildNoopUpdateService() => UpdateService(
  currentVersion: '1.2.8',
  platform: UpdatePlatform.macos,
  fetchRelease: (_) async => {
    'tag_name': 'v1.2.8',
    'html_url': 'https://example.com/releases/v1.2.8',
    'assets': <dynamic>[],
  },
);

Widget _wrapApp(Widget home, {ThemeMode themeMode = ThemeMode.light}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ChangeNotifierProvider(create: (_) => HistoryProvider(loadOnInit: false)),
      ChangeNotifierProvider(
        create: (_) =>
            PipelineProvider(loadOnInit: false, enableScheduleWatcher: false),
      ),
      ChangeNotifierProvider(
        create: (_) => DuplicateFinderProvider(recordHistory: false),
      ),
      ChangeNotifierProvider(
        create: (_) => UpdateProvider(service: _buildNoopUpdateService()),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory appRoot;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    appRoot = Directory.systemTemp.createTempSync('fu_phase4_ui_');
    AppSqliteService().appDirPath = appRoot.path;
    await GlobalDbService().init();
    await LocalDbService().init('default');
    HistoryService().init('default');
  });

  tearDownAll(() async {
    await HistoryService().close();
    await AppSqliteService().close();
    if (appRoot.existsSync()) {
      appRoot.deleteSync(recursive: true);
    }
  });

  testWidgets(
    'MainScreen renders v2 workbench strip without overflow at 980x680 and 1280x840',
    (tester) async {
      for (final size in const [Size(980, 680), Size(1280, 840)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(_wrapApp(const MainScreen()));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dashboard_pipelines_chip')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('dashboard_duplicates_chip')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('dashboard_quarantine_chip')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('dashboard_alerts_chip')), findsOneWidget);
        expect(find.byKey(const Key('dashboard_palette_chip')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'DuplicateFinderScreen scans and displays SHA-256 duplicates without overflow at 980x680',
    (tester) async {
      tester.view.physicalSize = const Size(980, 680);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final scanDir = Directory(p.join(appRoot.path, 'dup_ui_scan'));
      scanDir.createSync(recursive: true);
      File(
        p.join(scanDir.path, 'copy1.bin'),
      ).writeAsBytesSync(List.filled(4096, 9));
      File(
        p.join(scanDir.path, 'copy2.bin'),
      ).writeAsBytesSync(List.filled(4096, 9));

      final dupProvider = DuplicateFinderProvider(recordHistory: false)
        ..addRoot(scanDir.path);
      addTearDown(dupProvider.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(
              create: (_) => HistoryProvider(loadOnInit: false),
            ),
            ChangeNotifierProvider.value(value: dupProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const DuplicateFinderScreen(),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('dup_start_scan_button')));
      for (int i = 0; i < 40 && dupProvider.isScanning; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 90));
      }
      await tester.pumpAndSettle();

      expect(dupProvider.groups, hasLength(1));
      expect(find.textContaining('2 identical files'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('PipelineScreen renders without overflow at 980x680', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(980, 680);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final pipeProvider = PipelineProvider(
      loadOnInit: false,
      enableScheduleWatcher: false,
    );
    addTearDown(pipeProvider.dispose);
    await tester.runAsync(() async {
      await pipeProvider.savePipeline(
        const PipelineWorkflow(
          id: 'ui-pipe-1',
          profileId: 'default',
          name: 'Nightly Verify',
          steps: [
            PipelineStep(
              id: 's1',
              type: PipelineStepType.count,
              label: 'Audit count',
            ),
          ],
        ),
      );
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(
            create: (_) => HistoryProvider(loadOnInit: false),
          ),
          ChangeNotifierProvider.value(value: pipeProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const PipelineScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nightly Verify'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'HistoryScreen renders CSV/JSON export controls without overflow at 980x680',
    (tester) async {
      tester.view.physicalSize = const Size(980, 680);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final historyProvider = HistoryProvider(loadOnInit: false);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider<HistoryProvider>.value(
              value: historyProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const HistoryScreen(),
          ),
        ),
      );
      await tester.pump();
      for (int i = 0; i < 25 && historyProvider.isLoading; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(historyProvider.isLoading, isFalse);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const Key('history_export_csv_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('history_export_json_button')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('CommandPaletteDialog filters commands live', (tester) async {
    tester.view.physicalSize = const Size(1280, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(_wrapApp(const CommandPaletteDialog()));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('command_palette_input')),
      'duplicate',
    );
    await tester.pumpAndSettle();
    expect(find.text('Open Duplicate File Finder'), findsOneWidget);
    expect(find.text('Open Transfer Files'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ThroughputSparklineStrip, LogConsolePanel, and GlobalActivityDock filter logs and trigger retry',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      bool retried = false;
      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: Column(
              children: [
                ThroughputSparklineStrip(
                  speedSamplesBytesPerSec: const [1024, 4096, 8192, 6144],
                  currentBytesPerSec: 6144,
                  bytesProcessed: 1024 * 1024,
                  totalBytes: 4 * 1024 * 1024,
                  eta: const Duration(minutes: 2, seconds: 5),
                  accentColor: Colors.blue,
                  destinationPathForSpaceCheck: appRoot.path,
                ),
                Expanded(
                  child: LogConsolePanel(
                    logs: const [
                      '✓ Copied a.txt',
                      '⚠ Skipped b.txt',
                      '✗ Error on c.txt',
                    ],
                    failedCount: 1,
                    onRetryFailed: () => retried = true,
                  ),
                ),
                const GlobalActivityDock(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('6.0 KB/s'), findsOneWidget);
      expect(find.text('Retry Failed (1)'), findsOneWidget);
      await tester.tap(find.text('Errors'));
      await tester.pumpAndSettle();
      expect(find.text('✗ Error on c.txt'), findsOneWidget);
      expect(find.text('✓ Copied a.txt'), findsNothing);
      await tester.tap(find.text('Retry Failed (1)'));
      expect(retried, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DryRunPreviewDialog displays simulation metrics and preview rows',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const sampleSnap = RustV2Snapshot(
        phase: 4,
        dryRun: true,
        filesScanned: 3,
        dirsScanned: 1,
        filesProcessed: 2,
        filesSkipped: 1,
        filesAlreadyExist: 0,
        skippedByFilter: 1,
        conflictCount: 0,
        verifiedFiles: 0,
        errors: 0,
        bytesScanned: 3000,
        bytesProcessed: 2000,
        bytesPerSec: 0,
        currentDirName: '',
        latestFileName: '',
        isDone: true,
        criticalError: null,
        quarantineManifestPath: null,
        logs: [],
        errorLogs: [],
        previewItems: [
          DryRunPreviewItem(
            src: '/src/a.pdf',
            dest: '/dst/a.pdf',
            sizeBytes: 2000,
            action: 'copy',
          ),
        ],
        failedItems: [],
      );

      await tester.pumpWidget(
        _wrapApp(
          const DryRunPreviewDialog(
            operationLabel: 'Copy',
            snapshot: sampleSnap,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Copy Dry-Run Preview'), findsOneWidget);
      expect(find.text('/src/a.pdf'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

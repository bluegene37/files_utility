// Gene - Dec, 3, 2026: Widget tests for Option A ProfileSelectionScreen table, modals, and MainScreen Active Profile menu.
import 'dart:io';

import 'package:files_utility/models/app_profile.dart';
import 'package:files_utility/providers/history_provider.dart';
import 'package:files_utility/providers/theme_provider.dart';
import 'package:files_utility/providers/update_provider.dart';
import 'package:files_utility/screens/main_screen.dart';
import 'package:files_utility/screens/profile_selection_screen.dart';
import 'package:files_utility/services/app_sqlite_service.dart';
import 'package:files_utility/services/global_db_service.dart';
import 'package:files_utility/services/history_service.dart';
import 'package:files_utility/services/local_db_service.dart';
import 'package:files_utility/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await HistoryService().close();
    await AppSqliteService().close();
    GlobalDbService().resetForTesting();
    tempDir = Directory.systemTemp.createTempSync(
      'files_utility_profile_ui_test_',
    );
    AppSqliteService().appDirPath = tempDir.path;
    await GlobalDbService().init();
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

  Widget buildSelectionApp({Brightness brightness = Brightness.light}) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: const ProfileSelectionScreen(),
    );
  }

  for (final size in [const Size(980, 680), const Size(1280, 840)]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets(
        'renders 25+ profiles in scrollable table without overflow at ${size.width.toInt()}x${size.height.toInt()} (${brightness.name})',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.runAsync(() async {
            for (int i = 1; i <= 25; i++) {
              await GlobalDbService().createProfile(
                'Worker Profile ${i.toString().padLeft(2, '0')}',
                'Scheduled sync job number $i for storage pool',
                isPinned: i == 1,
              );
            }
          });

          await tester.pumpWidget(buildSelectionApp(brightness: brightness));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('profile_table_list')), findsOneWidget);
          expect(find.byKey(const Key('profile_continue_btn')), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.drag(
            find.byKey(const Key('profile_table_list')),
            const Offset(0, -400),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('supports search filtering, clear search, and sort changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(() async {
      await GlobalDbService().createProfile(
        'Nightly NAS',
        'Mirror photos to NAS',
      );
      await GlobalDbService().createProfile(
        'Alpha Server',
        'Upload nightly logs',
      );
    });

    await tester.pumpWidget(buildSelectionApp());
    await tester.pumpAndSettle();

    expect(find.text('Nightly NAS'), findsOneWidget);
    expect(find.text('Alpha Server'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('profile_search_field')),
      'Alpha',
    );
    await tester.pumpAndSettle();

    expect(find.text('Alpha Server'), findsOneWidget);
    expect(find.text('Nightly NAS'), findsNothing);

    await tester.tap(find.byKey(const Key('profile_search_clear_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Nightly NAS'), findsOneWidget);
    expect(find.text('Alpha Server'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile_sort_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name (Z-A)').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'creates, renames, pins, duplicates, and deletes profiles with last-profile guard',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildSelectionApp());
      await tester.pumpAndSettle();

      // 0. Guard: Delete Profile is disabled when only 1 profile exists
      await tester.tap(find.byKey(const Key('profile_more_default')));
      await tester.pumpAndSettle();
      final deleteItem = tester.widget<PopupMenuItem<String>>(
        find.ancestor(
          of: find.text('Delete Profile'),
          matching: find.byType(PopupMenuItem<String>),
        ),
      );
      expect(deleteItem.enabled, isFalse);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 1. Create a new profile via modal
      await tester.tap(find.byKey(const Key('profile_create_new_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('profile_dialog_name_field')),
        'Backup Job',
      );
      await tester.enterText(
        find.byKey(const Key('profile_dialog_desc_field')),
        'Initial backup description',
      );
      await tester.tap(find.byKey(const Key('profile_dialog_submit_btn')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Backup Job'), findsWidgets);
      final AppProfile created = GlobalDbService().profiles.firstWhere(
        (p) => p.name == 'Backup Job',
      );

      // 2. Edit / Rename profile
      await tester.tap(find.byKey(Key('profile_edit_${created.id}')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('profile_dialog_name_field')),
        'Backup Job Renamed',
      );
      await tester.tap(find.byKey(const Key('profile_dialog_submit_btn')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Backup Job Renamed'), findsWidgets);

      // 3. Pin profile
      await tester.tap(find.byKey(Key('profile_pin_${created.id}')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
      expect(
        GlobalDbService().profiles
            .firstWhere((p) => p.id == created.id)
            .isPinned,
        isTrue,
      );

      // 4. Duplicate via overflow menu
      await tester.tap(find.byKey(Key('profile_more_${created.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicate Profile').last);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Backup Job Renamed (Copy)'), findsWidgets);

      // 5. Delete duplicated profile
      final copy = GlobalDbService().profiles.firstWhere(
        (p) => p.name == 'Backup Job Renamed (Copy)',
      );
      await tester.tap(find.byKey(Key('profile_more_${copy.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Profile').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();

      expect(GlobalDbService().profiles.any((p) => p.id == copy.id), isFalse);
    },
  );

  testWidgets(
    'MainScreen Active Profile menu renames active profile and updates header badge',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.runAsync(() async {
        await LocalDbService().init('default');
        HistoryService().init('default');
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => ThemeProvider(persistSettings: false),
            ),
            ChangeNotifierProvider(
              create: (_) => HistoryProvider(loadOnInit: false),
            ),
            ChangeNotifierProvider(
              create: (_) => UpdateProvider(updatesDisabled: true),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: const MainScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Default Run'), findsOneWidget);

      await tester.tap(find.byKey(const Key('main_active_profile_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename / Edit Profile'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('profile_dialog_name_field')),
        'Production Server',
      );
      await tester.tap(find.byKey(const Key('profile_dialog_submit_btn')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Production Server'), findsOneWidget);
      expect(GlobalDbService().profiles.first.name, 'Production Server');
    },
  );
}

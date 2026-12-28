// Gene - Dec, 3, 2026: Drop sqflite FFI initialization now that Drift + sqlite3 handle desktop SQLite
// import 'dart:io';
// import 'package:flutter/foundation.dart';
import 'dart:io' show exit;
import 'dart:ui' show AppExitResponse;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
// import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'app_info.dart';
import 'services/headless_cli_runner.dart';
import 'screens/splash_screen.dart';
import 'screens/main_screen.dart';
import 'providers/transfer_files_provider.dart';
import 'providers/delete_files_provider.dart';
import 'providers/copy_files_provider.dart';
import 'providers/count_files_provider.dart';
// Gene - Nov, 21, 2026: Register FtpFilesProvider for the new FTP Upload module
import 'providers/ftp_files_provider.dart';
// Gene - Dec, 28, 2026: Register PipelineProvider and DuplicateFinderProvider for v2 workbench screens.
import 'providers/duplicate_finder_provider.dart';
import 'providers/pipeline_provider.dart';
import 'providers/history_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/update_provider.dart';
import 'services/app_sqlite_service.dart';
import 'services/file_logger.dart';
import 'services/global_db_service.dart';
import 'theme/app_theme.dart';
import 'services/window_service.dart';

// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await WindowService().init();
//   await GlobalDbService().init();
//   runApp(const MyApp());
// }
// Gene - Dec, 28, 2026: Support --headless CLI execution straight from the desktop binary alongside GUI launch.
void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (args.contains('--headless')) {
    final cliArgs = args.where((a) => a != '--headless').toList();
    final code = await HeadlessCliRunner.runAndPrint(cliArgs);
    await AppSqliteService().close();
    exit(code);
  }
  // Gene - Dec, 3, 2026: Drift + sqlite3 loads native SQLite automatically without sqfliteFfiInit
  // if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
  //   sqfliteFfiInit();
  //   databaseFactory = databaseFactoryFfi;
  // }
  await WindowService().init();
  await GlobalDbService().init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => HistoryProvider()),
        ChangeNotifierProvider(create: (_) => TransferFilesProvider()),
        ChangeNotifierProvider(create: (_) => DeleteFilesProvider()),
        ChangeNotifierProvider(create: (_) => CopyFilesProvider()),
        ChangeNotifierProvider(create: (_) => CountFilesProvider()),
        // Gene - Nov, 21, 2026: Provide FtpFilesProvider globally across dashboard and FTP screen
        ChangeNotifierProvider(create: (_) => FtpFilesProvider()),
        // Gene - Dec, 28, 2026: Provide PipelineProvider and DuplicateFinderProvider globally.
        ChangeNotifierProvider(create: (_) => PipelineProvider()),
        ChangeNotifierProvider(create: (_) => DuplicateFinderProvider()),
        ChangeNotifierProvider(create: (_) => UpdateProvider()),
      ],
      // Gene - Dec, 20, 2026: Stop active jobs, flush logs, and close SQLite on window exit.
      // child: Consumer<ThemeProvider>(
      //   builder: (context, themeProvider, child) {
      //     return MaterialApp(
      //       debugShowCheckedModeBanner: false,
      //       title: AppInfo.appName,
      //       theme: AppTheme.lightTheme,
      //       darkTheme: AppTheme.darkTheme,
      //       themeMode: themeProvider.themeMode,
      //       home: const SplashScreen(),
      //     );
      //   },
      // ),
      child: _AppLifecycleGuard(
        child: Consumer<ThemeProvider>(
          builder: (context, themeProvider, child) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: AppInfo.appName,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: themeProvider.themeMode,
              home: const SplashScreen(),
            );
          },
        ),
      ),
    );
  }
}

class _AppLifecycleGuard extends StatefulWidget {
  const _AppLifecycleGuard({required this.child});

  final Widget child;

  @override
  State<_AppLifecycleGuard> createState() => _AppLifecycleGuardState();
}

class _AppLifecycleGuardState extends State<_AppLifecycleGuard> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onExitRequested: _handleExitRequested);
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  Future<AppExitResponse> _handleExitRequested() async {
    if (mounted) {
      final transfer = context.read<TransferFilesProvider>();
      final copy = context.read<CopyFilesProvider>();
      final delete = context.read<DeleteFilesProvider>();
      final count = context.read<CountFilesProvider>();
      final ftp = context.read<FtpFilesProvider>();
      // Gene - Dec, 28, 2026: Stop active pipelines and duplicate scans on app exit.
      final pipeline = context.read<PipelineProvider>();
      final duplicates = context.read<DuplicateFinderProvider>();

      transfer.stop();
      copy.stop();
      delete.stop();
      count.stop();
      ftp.stop();
      pipeline.stop();
      duplicates.stop();

      try {
        await copy.flushStoppedJobs().timeout(
          const Duration(milliseconds: 1500),
        );
      } catch (_) {}
    }

    try {
      await FileLogger().flushAll();
    } catch (_) {}

    try {
      await AppSqliteService().close();
    } catch (_) {}

    return AppExitResponse.exit;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class MainAppWrapper extends StatelessWidget {
  const MainAppWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return const MainScreen();
  }
}

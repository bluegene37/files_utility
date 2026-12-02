// Gene - Dec, 3, 2026: Drop sqflite FFI initialization now that Drift + sqlite3 handle desktop SQLite
// import 'dart:io';
// import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
// import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'app_info.dart';
import 'screens/splash_screen.dart';
import 'screens/main_screen.dart';
import 'providers/transfer_files_provider.dart';
import 'providers/delete_files_provider.dart';
import 'providers/copy_files_provider.dart';
import 'providers/count_files_provider.dart';
// Gene - Nov, 21, 2026: Register FtpFilesProvider for the new FTP Upload module
import 'providers/ftp_files_provider.dart';
import 'providers/history_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/update_provider.dart';
import 'services/global_db_service.dart';
import 'theme/app_theme.dart';
import 'services/window_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
        ChangeNotifierProvider(create: (_) => UpdateProvider()),
      ],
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
    );
  }
}

class MainAppWrapper extends StatelessWidget {
  const MainAppWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return const MainScreen();
  }
}

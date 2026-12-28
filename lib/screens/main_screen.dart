import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../providers/history_provider.dart';
// Gene - Nov, 23, 2026: Import UpdateProvider to check updatesDisabled in Store builds
import '../providers/update_provider.dart';
import '../services/global_db_service.dart';
import '../services/local_db_service.dart';
import '../models/run_record.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/update_check_button.dart';
import '../widgets/update_gate.dart';
import '../widgets/help_shortcut_wrapper.dart';
import 'transfer_files_screen.dart';
import 'delete_files_screen.dart';
import 'copy_files_screen.dart';
import 'count_files_screen.dart';
// Gene - Nov, 21, 2026: Import FtpFilesScreen for the 5th dashboard card
import 'ftp_files_screen.dart';
// Gene - Dec, 28, 2026: Add Pipelines, Duplicate Finder, Quarantine, Alerts, Command Palette, and Global Activity Dock to dashboard.
import 'duplicate_finder_screen.dart';
import 'pipeline_screen.dart';
import 'history_screen.dart';
import '../providers/duplicate_finder_provider.dart';
import '../providers/pipeline_provider.dart';
import '../widgets/command_palette_dialog.dart';
import '../widgets/global_activity_dock.dart';
import '../widgets/notification_settings_dialog.dart';
import '../widgets/quarantine_manager_dialog.dart';
import '../services/window_service.dart';
// Gene - Dec, 3, 2026: Add imports for interactive Active Profile menu actions
import '../models/app_profile.dart';
import '../providers/copy_files_provider.dart';
import '../providers/count_files_provider.dart';
import '../providers/delete_files_provider.dart';
import '../providers/ftp_files_provider.dart';
import '../providers/transfer_files_provider.dart';
import '../services/profile_bundle_service.dart';
import '../widgets/profile_form_dialog.dart';
import 'profile_selection_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  // Gene - Dec, 3, 2026: Refresh dashboard badge and window title when active profile metadata changes
  @override
  void initState() {
    super.initState();
    GlobalDbService().addListener(_onProfilesChanged);
  }

  @override
  void dispose() {
    GlobalDbService().removeListener(_onProfilesChanged);
    super.dispose();
  }

  void _onProfilesChanged() {
    if (mounted) {
      setState(() {});
      WindowService().scheduleTitleUpdate('Main Dashboard');
    }
  }

  T? _tryRead<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  bool _hasActiveOperations(BuildContext context) {
    final transferBusy =
        _tryRead<TransferFilesProvider>(context)?.isProcessing ?? false;
    final copyBusy =
        _tryRead<CopyFilesProvider>(context)?.isProcessing ?? false;
    final deleteBusy =
        _tryRead<DeleteFilesProvider>(context)?.isProcessing ?? false;
    final countBusy =
        _tryRead<CountFilesProvider>(context)?.isCounting ?? false;
    final ftpBusy = _tryRead<FtpFilesProvider>(context)?.isProcessing ?? false;
    // Gene - Dec, 28, 2026: Include active pipeline runs and duplicate scans in active-operation checks.
    final pipelineBusy =
        _tryRead<PipelineProvider>(context)?.isRunning ?? false;
    final dupBusy = _tryRead<DuplicateFinderProvider>(context)?.isBusy ?? false;
    return transferBusy ||
        copyBusy ||
        deleteBusy ||
        countBusy ||
        ftpBusy ||
        pipelineBusy ||
        dupBusy;
  }

  void _showProfileSnackBar(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? context.errorColor : context.successColor,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _handleRenameActiveProfile(
    BuildContext context,
    AppProfile currentProfile,
  ) async {
    final result = await showProfileFormDialog(
      context,
      existing: currentProfile,
    );
    if (result == null || !mounted) return;

    try {
      final updated = await GlobalDbService().updateProfile(
        currentProfile.id,
        name: result.name,
        description: result.description,
        isPinned: result.isPinned,
      );
      if (!context.mounted) return;
      WindowService().scheduleTitleUpdate('Main Dashboard');
      _showProfileSnackBar(context, 'Updated profile "${updated.name}".');
    } catch (e) {
      if (!context.mounted) return;
      _showProfileSnackBar(
        context,
        'Failed to update profile: $e',
        isError: true,
      );
    }
  }

  Future<void> _handleExportActiveProfile(
    BuildContext context,
    AppProfile currentProfile,
  ) async {
    try {
      final message = await ProfileBundleService().exportProfileToDisk(
        currentProfile,
      );
      if (!context.mounted || message == null) return;
      _showProfileSnackBar(context, message);
    } catch (e) {
      if (!context.mounted) return;
      _showProfileSnackBar(
        context,
        'Failed to export profile: $e',
        isError: true,
      );
    }
  }

  Future<void> _handleImportIntoActiveProfile(
    BuildContext context,
    AppProfile currentProfile,
  ) async {
    if (_hasActiveOperations(context)) {
      _showProfileSnackBar(
        context,
        'Stop active operations before importing profile settings.',
        isError: true,
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Import Into "${currentProfile.name}"'),
        content: Text(
          'Import a profile bundle JSON into "${currentProfile.name}"?\n\n'
          'This replaces only "${currentProfile.name}" saved settings (Transfer, Copy, Delete, Count, and FTP). '
          'Other profiles are untouched, and FTP passwords are never overwritten from bundle files.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Choose File'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final result = await ProfileBundleService().importFromDiskIntoProfile(
        currentProfile.id,
      );
      if (!context.mounted || result == null) return;
      _showProfileSnackBar(context, result.message);
    } catch (e) {
      if (!context.mounted) return;
      _showProfileSnackBar(
        context,
        'Failed to import into "${currentProfile.name}": $e',
        isError: true,
      );
    }
  }

  void _handleSwitchProfile(BuildContext context) {
    if (_hasActiveOperations(context)) {
      _showProfileSnackBar(
        context,
        'Stop active operations before switching profiles.',
        isError: true,
      );
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const ProfileSelectionScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Gene - Dec, 2, 2026: Defer window title updates post-frame and skip unchanged titles during build().
    // WindowService().updateTitle('Main Dashboard');
    WindowService().scheduleTitleUpdate('Main Dashboard');
    final currentProfileId = LocalDbService().currentProfileId;
    final currentProfile = GlobalDbService().profiles.firstWhere(
      (p) => p.id == currentProfileId,
      orElse: () => GlobalDbService().profiles.first,
    );

    return HelpShortcutWrapper(
      topicId: 'getting_started',
      child: UpdateGate(
        child: Scaffold(
          body: Container(
            decoration: AppDecorations.gradientBackground(context),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header & Active Profile Row
                    _buildHeaderAndProfile(context, currentProfile),

                    const SizedBox(height: 16),

                    // // 4 Action Buttons in a Single Line
                    // Row(
                    //   children: [
                    //     Expanded(
                    //       child: _DashboardCard(
                    //         icon: Icons.move_to_inbox_rounded,
                    //         title: 'Transfer Files',
                    //         subtitle: 'Move files by date & filters',
                    //         accentColor: context.primaryAccent,
                    //         onTap: () => _navigateTo(
                    //           context,
                    //           const TransferFilesScreen(),
                    //         ),
                    //       ),
                    //     ),
                    //     const SizedBox(width: 12),
                    //     Expanded(
                    //       child: _DashboardCard(
                    //         icon: Icons.file_copy_rounded,
                    //         title: 'Copy Files',
                    //         subtitle: 'Mirror directories with date range',
                    //         accentColor: context.isDarkMode
                    //             ? const Color(0xFFE2A06E)
                    //             : const Color(0xFFA0582C),
                    //         onTap: () =>
                    //             _navigateTo(context, const CopyFilesScreen()),
                    //       ),
                    //     ),
                    //     const SizedBox(width: 12),
                    //     Expanded(
                    //       child: _DashboardCard(
                    //         icon: Icons.delete_forever_rounded,
                    //         title: 'Delete Files',
                    //         subtitle: 'Remove files matching criteria',
                    //         accentColor: AppColors.error,
                    //         onTap: () =>
                    //             _navigateTo(context, const DeleteFilesScreen()),
                    //       ),
                    //     ),
                    //     const SizedBox(width: 12),
                    //     Expanded(
                    //       child: _DashboardCard(
                    //         icon: Icons.analytics_rounded,
                    //         title: 'Count Files',
                    //         subtitle: 'Audit file & folder totals',
                    //         accentColor: AppColors.success,
                    //         onTap: () =>
                    //             _navigateTo(context, const CountFilesScreen()),
                    //       ),
                    //     ),
                    //   ],
                    // ),
                    //                     // Gene - Nov, 21, 2026: Expanded dashboard action row to 5 cards including FTP Upload
                    //                     Row(
                    //                       children: [
                    //                         Expanded(
                    //                           child: _DashboardCard(
                    //                             icon: Icons.move_to_inbox_rounded,
                    //                             title: 'Transfer Files',
                    //                             subtitle: 'Move files by date & filters',
                    //                             accentColor: context.primaryAccent,
                    //                             onTap: () => _navigateTo(
                    //                               context,
                    //                               const TransferFilesScreen(),
                    //                             ),
                    //                           ),
                    //                         ),
                    //                         const SizedBox(width: 10),
                    //                         Expanded(
                    //                           child: _DashboardCard(
                    //                             icon: Icons.file_copy_rounded,
                    //                             title: 'Copy Files',
                    //                             subtitle: 'Mirror directories with date range',
                    //                             accentColor: context.isDarkMode
                    //                                 ? const Color(0xFFE2A06E)
                    //                                 : const Color(0xFFA0582C),
                    //                             onTap: () =>
                    //                                 _navigateTo(context, const CopyFilesScreen()),
                    //                           ),
                    //                         ),
                    //                         const SizedBox(width: 10),
                    //                         Expanded(
                    //                           child: _DashboardCard(
                    //                             icon: Icons.delete_forever_rounded,
                    //                             title: 'Delete Files',
                    //                             subtitle: 'Remove files matching criteria',
                    //                             accentColor: AppColors.error,
                    //                             onTap: () =>
                    //                                 _navigateTo(context, const DeleteFilesScreen()),
                    //                           ),
                    //                         ),
                    //                         const SizedBox(width: 10),
                    //                         Expanded(
                    //                           child: _DashboardCard(
                    //                             icon: Icons.analytics_rounded,
                    //                             title: 'Count Files',
                    //                             subtitle: 'Audit file & folder totals',
                    //                             accentColor: AppColors.success,
                    //                             onTap: () =>
                    //                                 _navigateTo(context, const CountFilesScreen()),
                    //                           ),
                    //                         ),
                    //                         const SizedBox(width: 10),
                    //                         Expanded(
                    //                           child: _DashboardCard(
                    //                             icon: Icons.cloud_upload_rounded,
                    //                             title: 'FTP Upload',
                    //                             subtitle: 'Upload files to FTP / SFTP',
                    //                             accentColor: context.ftpAccent,
                    //                             onTap: () =>
                    //                                 _navigateTo(context, const FtpFilesScreen()),
                    //                           ),
                    //                         ),
                    //                       ],
                    //                     ),
                    // Gene - Nov, 22, 2026: Unified 5 dashboard card accent colors using theme-aware modern getters and Neumorphic spacing.
                    Row(
                      children: [
                        Expanded(
                          child: _DashboardCard(
                            icon: Icons.move_to_inbox_rounded,
                            title: 'Transfer Files',
                            subtitle: 'Move files by date & filters',
                            accentColor: context.primaryAccent,
                            onTap: () => _navigateTo(
                              context,
                              const TransferFilesScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DashboardCard(
                            icon: Icons.file_copy_rounded,
                            title: 'Copy Files',
                            subtitle: 'Mirror directories with date range',
                            accentColor: context.copyAccent,
                            onTap: () =>
                                _navigateTo(context, const CopyFilesScreen()),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DashboardCard(
                            icon: Icons.delete_forever_rounded,
                            title: 'Delete Files',
                            subtitle: 'Remove files matching criteria',
                            accentColor: context.errorColor,
                            onTap: () =>
                                _navigateTo(context, const DeleteFilesScreen()),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DashboardCard(
                            icon: Icons.analytics_rounded,
                            title: 'Count Files',
                            subtitle: 'Audit file & folder totals',
                            accentColor: context.successColor,
                            onTap: () =>
                                _navigateTo(context, const CountFilesScreen()),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DashboardCard(
                            icon: Icons.cloud_upload_rounded,
                            title: 'FTP Upload',
                            subtitle: 'Upload files to FTP / SFTP',
                            accentColor: context.ftpAccent,
                            onTap: () =>
                                _navigateTo(context, const FtpFilesScreen()),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Gene - Dec, 28, 2026: Compact v2 workbench strip for Pipelines, Duplicate Finder, Quarantine, Alerts, and Command Palette.
                    _buildWorkbenchToolsStrip(context),

                    const SizedBox(height: 12),

                    // Expanded History Dashboard at the Bottom
                    Expanded(child: _buildHistoryDashboard(context)),

                    // Gene - Dec, 28, 2026: Persistent bottom dock listing any live running jobs across screens.
                    GlobalActivityDock(
                      onNavigate: (targetId) =>
                          _navigateByTargetId(context, targetId),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  //   Widget _buildHeaderAndProfile(BuildContext context, dynamic currentProfile) {
  //     return Row(
  //       children: [
  //         Container(
  //           width: 40,
  //           height: 40,
  //           decoration: BoxDecoration(
  //             borderRadius: BorderRadius.circular(10),
  //             boxShadow: [
  //               BoxShadow(
  //                 color: context.primaryAccent.withValues(alpha: 0.3),
  //                 blurRadius: 14,
  //                 spreadRadius: 1,
  //               ),
  //             ],
  //           ),
  //           child: ClipRRect(
  //             borderRadius: BorderRadius.circular(10),
  //             child: Image.asset('assets/images/app_icon.png', fit: BoxFit.cover),
  //           ),
  //         ),
  //         const SizedBox(width: 12),
  //         Column(
  //           crossAxisAlignment: CrossAxisAlignment.start,
  //           children: [
  //             Text(
  //               'Files Utility',
  //               style: TextStyle(
  //                 fontSize: 20,
  //                 fontWeight: FontWeight.w700,
  //                 color: context.textPrimary,
  //                 letterSpacing: 0.5,
  //               ),
  //             ),
  //             Text(
  //               'Manage your files and transfers',
  //               style: TextStyle(fontSize: 12, color: context.textMuted),
  //             ),
  //           ],
  //         ),
  //         const Spacer(),
  //         // Active Profile Badge
  //         Container(
  //           padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
  //           decoration: BoxDecoration(
  //             color: context.cardBg,
  //             borderRadius: BorderRadius.circular(12),
  //             border: Border.all(color: context.border, width: 1),
  //           ),
  //           child: Row(
  //             mainAxisSize: MainAxisSize.min,
  //             children: [
  //               Icon(
  //                 Icons.account_circle,
  //                 color: context.primaryAccent,
  //                 size: 20,
  //               ),
  //               const SizedBox(width: 8),
  //               Column(
  //                 crossAxisAlignment: CrossAxisAlignment.start,
  //                 mainAxisSize: MainAxisSize.min,
  //                 children: [
  //                   Text(
  //                     'ACTIVE PROFILE',
  //                     style: TextStyle(
  //                       fontSize: 9,
  //                       fontWeight: FontWeight.bold,
  //                       color: context.textMuted,
  //                       letterSpacing: 0.8,
  //                     ),
  //                   ),
  //                   Text(
  //                     currentProfile.name,
  //                     style: TextStyle(
  //                       fontSize: 13,
  //                       fontWeight: FontWeight.bold,
  //                       color: context.textPrimary,
  //                     ),
  //                   ),
  //                 ],
  //               ),
  //             ],
  //           ),
  //         ),
  //         const SizedBox(width: 8),
  //         const HelpManualButton(topicId: 'getting_started'),
  //         const SizedBox(width: 4),
  //         const UpdateCheckButton(),
  //         // Theme Switcher Button on the FAR RIGHT side
  //         const ThemeToggleButton(),
  //       ],
  //     );
  //   }
  // Gene - Nov, 22, 2026: Upgraded MainScreen header app icon bezel, Active Profile pill, and button spacing with Neumorphic styling.
  // Gene - Dec, 3, 2026: Turn Active Profile pill into an interactive menu for renaming, importing/exporting, and switching profiles
  Widget _buildHeaderAndProfile(
    BuildContext context,
    AppProfile currentProfile,
  ) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: NeumorphicTheme.rimBorder(context),
            boxShadow: NeumorphicTheme.softShadows(
              context,
              distance: 2.5,
              blur: 5.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset('assets/images/app_icon.png', fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Files Utility',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
                letterSpacing: 0.4,
              ),
            ),
            Text(
              'Manage your files and transfers',
              style: TextStyle(fontSize: 12, color: context.textMuted),
            ),
          ],
        ),
        const Spacer(),
        //         // Active Profile Badge
        //         Container(
        //           padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        //           decoration: BoxDecoration(
        //             color: context.cardBg,
        //             borderRadius: BorderRadius.circular(12),
        //             border: NeumorphicTheme.rimBorder(context),
        //             boxShadow: NeumorphicTheme.softShadows(
        //               context,
        //               distance: 3.0,
        //               blur: 6.0,
        //             ),
        //           ),
        //           child: Row(
        //             mainAxisSize: MainAxisSize.min,
        //             children: [
        //               Icon(
        //                 Icons.account_circle,
        //                 color: context.primaryAccent,
        //                 size: 20,
        //               ),
        //               const SizedBox(width: 8),
        //               Column(
        //                 crossAxisAlignment: CrossAxisAlignment.start,
        //                 mainAxisSize: MainAxisSize.min,
        //                 children: [
        //                   Text(
        //                     'ACTIVE PROFILE',
        //                     style: TextStyle(
        //                       fontSize: 9,
        //                       fontWeight: FontWeight.bold,
        //                       color: context.textMuted,
        //                       letterSpacing: 0.8,
        //                     ),
        //                   ),
        //                   Text(
        //                     currentProfile.name,
        //                     style: TextStyle(
        //                       fontSize: 13,
        //                       fontWeight: FontWeight.bold,
        //                       color: context.textPrimary,
        //                     ),
        //                   ),
        //                 ],
        //               ),
        //             ],
        //           ),
        //         ),
        PopupMenuButton<String>(
          key: const Key('main_active_profile_menu'),
          tooltip: 'Manage or switch active profile',
          color: context.cardBg,
          constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
          offset: const Offset(0, 48),
          onSelected: (value) {
            if (value == 'rename') {
              _handleRenameActiveProfile(context, currentProfile);
            } else if (value == 'export') {
              _handleExportActiveProfile(context, currentProfile);
            } else if (value == 'import') {
              _handleImportIntoActiveProfile(context, currentProfile);
            } else if (value == 'switch') {
              _handleSwitchProfile(context);
            }
          },
          itemBuilder: (menuContext) => const [
            PopupMenuItem<String>(
              value: 'rename',
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 17),
                  SizedBox(width: 8),
                  Flexible(child: Text('Rename / Edit Profile')),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'export',
              child: Row(
                children: [
                  Icon(Icons.file_download_outlined, size: 17),
                  SizedBox(width: 8),
                  Flexible(child: Text('Export Profile (.json)')),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'import',
              child: Row(
                children: [
                  Icon(Icons.file_upload_outlined, size: 17),
                  SizedBox(width: 8),
                  Flexible(child: Text('Import Into This Profile (.json)')),
                ],
              ),
            ),
            PopupMenuDivider(),
            PopupMenuItem<String>(
              value: 'switch',
              child: Row(
                children: [
                  Icon(Icons.swap_horiz_rounded, size: 17),
                  SizedBox(width: 8),
                  Flexible(child: Text('Switch Profile...')),
                ],
              ),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(12),
              border: NeumorphicTheme.rimBorder(context),
              boxShadow: NeumorphicTheme.softShadows(
                context,
                distance: 3.0,
                blur: 6.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.account_circle,
                  color: context.primaryAccent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'ACTIVE PROFILE',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: context.textMuted,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        currentProfile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: context.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: context.textMuted,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        const HelpManualButton(topicId: 'getting_started'),
        const SizedBox(width: 8),
        // const UpdateCheckButton(),
        // const SizedBox(width: 8),
        // Gene - Nov, 23, 2026: Hide update button and its spacer in Microsoft Store builds
        if (!context.select<UpdateProvider, bool>(
          (p) => p.updatesDisabled,
        )) ...[
          const UpdateCheckButton(),
          const SizedBox(width: 8),
        ],
        // Theme Switcher Button on the FAR RIGHT side
        const ThemeToggleButton(),
      ],
    );
  }

  Widget _buildHistoryDashboard(BuildContext context) {
    return Consumer<HistoryProvider>(
      builder: (context, provider, child) {
        final records = provider.records;

        int transferFiles = records
            .where((r) => r.operation == 'Transfer')
            .fold(0, (sum, r) => sum + r.filesProcessed);
        int copyFiles = records
            .where((r) => r.operation == 'Copy')
            .fold(0, (sum, r) => sum + r.filesProcessed);
        int deleteFiles = records
            .where((r) => r.operation == 'Delete')
            .fold(0, (sum, r) => sum + r.filesProcessed);
        int countFiles = records
            .where((r) => r.operation == 'Count')
            .fold(0, (sum, r) => sum + r.filesProcessed);

        // int maxFiles = [
        //   transferFiles,
        //   copyFiles,
        //   deleteFiles,
        //   countFiles,
        // ].reduce((max, val) => val > max ? val : max);
        // Gene - Nov, 21, 2026: Include FTP uploads in dashboard comparative totals
        int ftpFiles = records
            .where((r) => r.operation == 'FTP')
            .fold(0, (sum, r) => sum + r.filesProcessed);

        int maxFiles = [
          transferFiles,
          copyFiles,
          deleteFiles,
          countFiles,
          ftpFiles,
        ].reduce((max, val) => val > max ? val : max);
        if (maxFiles == 0) maxFiles = 1;

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: AppDecorations.glassCard(context: context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Dashboard Header
              // Row(
              //   children: [
              //     Icon(
              //       Icons.analytics_outlined,
              //       color: context.primaryAccent,
              //       size: 22,
              //     ),
              //     const SizedBox(width: 8),
              //     Text(
              //       'History & Analytics Dashboard (All Profiles)',
              //       style: TextStyle(
              //         fontSize: 16,
              //         fontWeight: FontWeight.w600,
              //         color: context.textPrimary,
              //       ),
              //     ),
              //     const Spacer(),
              //     TextButton.icon(
              //       onPressed: () =>
              //           _navigateTo(context, const HistoryScreen()),
              //       icon: const Icon(Icons.bar_chart_rounded, size: 16),
              //       label: const Text('View Full Analytics'),
              //     ),
              //   ],
              // ),
              // Gene - Nov, 21, 2026: Wrap dashboard header title in Expanded to prevent horizontal overflow on narrow/scaled viewports
              Row(
                children: [
                  Icon(
                    Icons.analytics_outlined,
                    color: context.primaryAccent,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'History & Analytics Dashboard (All Profiles)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: context.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () =>
                        _navigateTo(context, const HistoryScreen()),
                    icon: const Icon(Icons.bar_chart_rounded, size: 16),
                    label: const Text('View Full Analytics'),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              //               // Comparative Operation Graphs
              //               Row(
              //                 children: [
              //                   Expanded(
              //                     child: _buildMiniGraphBar(
              //                       context,
              //                       'Transfer',
              //                       transferFiles,
              //                       transferFiles / maxFiles,
              //                       context.primaryAccent,
              //                     ),
              //                   ),
              //                   const SizedBox(width: 10),
              //                   Expanded(
              //                     child: _buildMiniGraphBar(
              //                       context,
              //                       'Copy',
              //                       copyFiles,
              //                       copyFiles / maxFiles,
              //                       context.isDarkMode
              //                           ? const Color(0xFFE2A06E)
              //                           : const Color(0xFFA0582C),
              //                     ),
              //                   ),
              //                   const SizedBox(width: 10),
              //                   Expanded(
              //                     child: _buildMiniGraphBar(
              //                       context,
              //                       'Delete',
              //                       deleteFiles,
              //                       deleteFiles / maxFiles,
              //                       AppColors.error,
              //                     ),
              //                   ),
              //                   const SizedBox(width: 10),
              //                   Expanded(
              //                     child: _buildMiniGraphBar(
              //                       context,
              //                       'Count',
              //                       countFiles,
              //                       countFiles / maxFiles,
              //                       AppColors.success,
              //                     ),
              //                   ),
              //                   // Gene - Nov, 21, 2026: Add FTP comparative bar to main dashboard
              //                   const SizedBox(width: 10),
              //                   Expanded(
              //                     child: _buildMiniGraphBar(
              //                       context,
              //                       'FTP',
              //                       ftpFiles,
              //                       ftpFiles / maxFiles,
              //                       context.ftpAccent,
              //                     ),
              //                   ),
              //                 ],
              //               ),
              // Gene - Nov, 22, 2026: Unified comparative graph colors with theme-aware semantic & operation getters.
              // Comparative Operation Graphs
              Row(
                children: [
                  Expanded(
                    child: _buildMiniGraphBar(
                      context,
                      'Transfer',
                      transferFiles,
                      transferFiles / maxFiles,
                      context.primaryAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMiniGraphBar(
                      context,
                      'Copy',
                      copyFiles,
                      copyFiles / maxFiles,
                      context.copyAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMiniGraphBar(
                      context,
                      'Delete',
                      deleteFiles,
                      deleteFiles / maxFiles,
                      context.errorColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMiniGraphBar(
                      context,
                      'Count',
                      countFiles,
                      countFiles / maxFiles,
                      context.successColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMiniGraphBar(
                      context,
                      'FTP',
                      ftpFiles,
                      ftpFiles / maxFiles,
                      context.ftpAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Text(
                'Recent Run Activity',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: context.textSecondary,
                ),
              ),
              const SizedBox(height: 8),

              // Recent Activity Table
              Expanded(
                child: records.isEmpty
                    ? Center(
                        child: Text(
                          'No history records available.',
                          style: TextStyle(
                            color: context.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      )
                    : _buildRecentActivityTable(
                        context,
                        records.take(10).toList(),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  //   Widget _buildMiniGraphBar(
  //     BuildContext context,
  //     String label,
  //     int filesCount,
  //     double ratio,
  //     Color color,
  //   ) {
  //     return Container(
  //       padding: const EdgeInsets.all(10),
  //       decoration: BoxDecoration(
  //         color: context.containerBg,
  //         borderRadius: BorderRadius.circular(8),
  //         border: Border.all(color: context.border),
  //       ),
  //       child: Column(
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           Row(
  //             children: [
  //               Text(
  //                 label,
  //                 style: TextStyle(
  //                   fontSize: 11,
  //                   fontWeight: FontWeight.bold,
  //                   color: color,
  //                 ),
  //               ),
  //               const Spacer(),
  //               Text(
  //                 NumberFormat('#,##0').format(filesCount),
  //                 style: TextStyle(
  //                   fontSize: 11,
  //                   fontWeight: FontWeight.bold,
  //                   color: context.textPrimary,
  //                 ),
  //               ),
  //             ],
  //           ),
  //           const SizedBox(height: 6),
  //           ClipRRect(
  //             borderRadius: BorderRadius.circular(3),
  //             child: LinearProgressIndicator(
  //               value: ratio.clamp(0.05, 1.0),
  //               minHeight: 4,
  //               backgroundColor: context.border,
  //               valueColor: AlwaysStoppedAnimation<Color>(color),
  //             ),
  //           ),
  //         ],
  //       ),
  //     );
  //   }
  //
  //   Widget _buildRecentActivityTable(
  //     BuildContext context,
  //     List<RunRecord> records,
  //   ) {
  //     final dateFormat = DateFormat('MMM dd, yyyy HH:mm:ss');
  //     final isDark = context.isDarkMode;
  //
  //     return LayoutBuilder(
  //       builder: (context, constraints) {
  //         return SingleChildScrollView(
  //           scrollDirection: Axis.vertical,
  //           child: SingleChildScrollView(
  //             scrollDirection: Axis.horizontal,
  //             child: ConstrainedBox(
  //               constraints: BoxConstraints(minWidth: constraints.maxWidth),
  //               child: DataTable(
  //                 headingRowColor: WidgetStateProperty.all(
  //                   isDark ? AppColors.bgDark2 : const Color(0xFFE2E8F0),
  //                 ),
  // Gene - Nov, 22, 2026: Upgraded mini graph tiles to soft Neumorphic cards with sunken progress grooves and wrapped recent activity table in a clean recessed frame.
  Widget _buildMiniGraphBar(
    BuildContext context,
    String label,
    int filesCount,
    double ratio,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: NeumorphicTheme.rimBorder(context),
        boxShadow: NeumorphicTheme.softShadows(
          context,
          distance: 2.5,
          blur: 5.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const Spacer(),
              Text(
                NumberFormat('#,##0').format(filesCount),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          NeumorphicTheme.progressTrack(
            context,
            value: ratio.clamp(0.05, 1.0),
            color: color,
            height: 7.0,
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivityTable(
    BuildContext context,
    List<RunRecord> records,
  ) {
    final dateFormat = DateFormat('MMM dd, yyyy HH:mm:ss');

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(
                      context.tableHeaderBg,
                    ),
                    dataRowMinHeight: 48,
                    dataRowMaxHeight: 56,
                    horizontalMargin: 12,
                    columnSpacing: 16,
                    columns: [
                      DataColumn(
                        label: Text(
                          'Operation',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Status',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Start Date/Time',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'End Date/Time',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Duration',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Source / Target Directory',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Destination Directory',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Files',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Folders',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Errors',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                    rows: records.map((record) {
                      final duration = record.duration;
                      final durationStr = duration.inHours > 0
                          ? '${duration.inHours}h ${duration.inMinutes.remainder(60)}m ${duration.inSeconds.remainder(60)}s'
                          : duration.inMinutes > 0
                          ? '${duration.inMinutes}m ${duration.inSeconds.remainder(60)}s'
                          : '${duration.inSeconds}s';

                      Color opColor;
                      IconData opIcon;
                      //                   switch (record.operation) {
                      //                     case 'Transfer':
                      //                       opColor = context.primaryAccent;
                      //                       opIcon = Icons.move_up;
                      //                       break;
                      //                     case 'Copy':
                      //                       opColor = isDark
                      //                           ? const Color(0xFFE2A06E)
                      //                           : const Color(0xFFA0582C);
                      //                       opIcon = Icons.file_copy;
                      //                       break;
                      //                     case 'Delete':
                      //                       opColor = AppColors.error;
                      //                       opIcon = Icons.delete_forever;
                      //                       break;
                      //                     case 'Count':
                      //                       opColor = AppColors.success;
                      //                       opIcon = Icons.analytics;
                      //                       break;
                      //                     // Gene - Nov, 21, 2026: Style FTP entries in main dashboard recent activity table
                      //                     case 'FTP':
                      //                       opColor = context.ftpAccent;
                      //                       opIcon = Icons.cloud_upload;
                      //                       break;
                      //                     default:
                      //                       opColor = context.textMuted;
                      //                       opIcon = Icons.help_outline;
                      //                   }
                      //
                      //                   Color statusColor = record.status == 'Completed'
                      //                       ? AppColors.success
                      //                       : record.status == 'Stopped'
                      //                       ? AppColors.warning
                      //                       : AppColors.error;
                      // Gene - Nov, 22, 2026: Unified recent activity operation and status colors using theme-aware getters.
                      switch (record.operation) {
                        case 'Transfer':
                          opColor = context.primaryAccent;
                          opIcon = Icons.move_up;
                          break;
                        case 'Copy':
                          opColor = context.copyAccent;
                          opIcon = Icons.file_copy;
                          break;
                        case 'Delete':
                          opColor = context.errorColor;
                          opIcon = Icons.delete_forever;
                          break;
                        case 'Count':
                          opColor = context.successColor;
                          opIcon = Icons.analytics;
                          break;
                        case 'FTP':
                          opColor = context.ftpAccent;
                          opIcon = Icons.cloud_upload;
                          break;
                        default:
                          opColor = context.textMuted;
                          opIcon = Icons.help_outline;
                      }

                      Color statusColor = record.status == 'Completed'
                          ? context.successColor
                          : record.status == 'Stopped'
                          ? context.warningColor
                          : context.errorColor;

                      return DataRow(
                        cells: [
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(opIcon, color: opColor, size: 14),
                                const SizedBox(width: 6),
                                Text(
                                  record.operation,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: opColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.1),
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.5),
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                record.status,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: statusColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              dateFormat.format(record.startTime),
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textPrimary,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              dateFormat.format(record.endTime),
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textPrimary,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              durationStr,
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textSecondary,
                              ),
                            ),
                          ),
                          DataCell(
                            SizedBox(
                              width: 200,
                              child: Text(
                                record.sourcePath ?? '-',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'Consolas',
                                  color: context.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          DataCell(
                            SizedBox(
                              width: 200,
                              child: Text(
                                record.destPath ?? '-',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'Consolas',
                                  color: context.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              NumberFormat(
                                '#,##0',
                              ).format(record.filesProcessed),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: context.textPrimary,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              NumberFormat(
                                '#,##0',
                              ).format(record.foldersProcessed),
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textSecondary,
                              ),
                            ),
                          ),
                          //                       DataCell(
                          //                         Text(
                          //                           NumberFormat('#,##0').format(record.errors),
                          //                           style: TextStyle(
                          //                             fontSize: 11,
                          //                             fontWeight: FontWeight.bold,
                          //                             color: record.errors > 0
                          //                                 ? AppColors.error
                          //                                 : context.textMuted,
                          //                           ),
                          //                         ),
                          //                       ),
                          //                     ],
                          //                   );
                          //                 }).toList(),
                          //               ),
                          //             ),
                          //           ),
                          //         );
                          //       },
                          //     );
                          //   }
                          // Gene - Nov, 22, 2026: Closed recessed table frame wrapper and used theme-aware errorColor in recent activity table.
                          DataCell(
                            Text(
                              NumberFormat('#,##0').format(record.errors),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: record.errors > 0
                                    ? context.errorColor
                                    : context.textMuted,
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // Gene - Dec, 28, 2026: Compact v2 workbench strip for Pipelines, Duplicate Finder, Quarantine, Alerts, and Cmd/Ctrl+K palette.
  Widget _buildWorkbenchToolsStrip(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _WorkbenchToolChip(
          key: const Key('dashboard_pipelines_chip'),
          icon: Icons.account_tree_rounded,
          label: 'Pipelines',
          accentColor: context.infoColor,
          onTap: () => _navigateTo(context, const PipelineScreen()),
        ),
        _WorkbenchToolChip(
          key: const Key('dashboard_duplicates_chip'),
          icon: Icons.content_copy_rounded,
          label: 'Duplicate Finder',
          accentColor: context.warningColor,
          onTap: () => _navigateTo(context, const DuplicateFinderScreen()),
        ),
        _WorkbenchToolChip(
          key: const Key('dashboard_quarantine_chip'),
          icon: Icons.restore_from_trash_rounded,
          label: 'Quarantine',
          accentColor: context.errorColor,
          onTap: () => QuarantineManagerDialog.show(context),
        ),
        _WorkbenchToolChip(
          key: const Key('dashboard_alerts_chip'),
          icon: Icons.notifications_active_rounded,
          label: 'Alerts & Webhooks',
          accentColor: context.successColor,
          onTap: () => NotificationSettingsDialog.show(context),
        ),
        _WorkbenchToolChip(
          key: const Key('dashboard_palette_chip'),
          icon: Icons.search_rounded,
          label: 'Command Palette (Ctrl/Cmd+K)',
          accentColor: context.primaryAccent,
          onTap: () => CommandPaletteDialog.show(context),
        ),
      ],
    );
  }

  void _navigateByTargetId(BuildContext context, String targetId) {
    switch (targetId) {
      case 'transfer':
        _navigateTo(context, const TransferFilesScreen());
      case 'copy':
        _navigateTo(context, const CopyFilesScreen());
      case 'delete':
        _navigateTo(context, const DeleteFilesScreen());
      case 'count':
        _navigateTo(context, const CountFilesScreen());
      case 'ftp':
        _navigateTo(context, const FtpFilesScreen());
      case 'pipelines':
        _navigateTo(context, const PipelineScreen());
      case 'duplicates':
        _navigateTo(context, const DuplicateFinderScreen());
    }
  }

  Future<void> _navigateTo(BuildContext context, Widget screen) async {
    await Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0.02, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeOut),
                  ),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
    if (context.mounted) {
      context.read<HistoryProvider>().refreshHistory();
    }
  }
}

class _WorkbenchToolChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;

  const _WorkbenchToolChip({
    super.key,
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(10),
            border: NeumorphicTheme.rimBorder(context),
            boxShadow: NeumorphicTheme.softShadows(
              context,
              distance: 2.0,
              blur: 4.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: accentColor),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final VoidCallback onTap;

  const _DashboardCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.onTap,
  });

  @override
  State<_DashboardCard> createState() => _DashboardCardState();
}

class _DashboardCardState extends State<_DashboardCard> {
  bool _isHovered = false;

  //   @override
  //   Widget build(BuildContext context) {
  //     final isDark = context.isDarkMode;
  //     final cardBgColor = _isHovered
  //         ? (isDark ? AppColors.surfaceLight : Colors.white)
  //         : context.cardBg;
  //
  //     return MouseRegion(
  //       onEnter: (_) => setState(() => _isHovered = true),
  //       onExit: (_) => setState(() => _isHovered = false),
  //       child: GestureDetector(
  //         onTap: widget.onTap,
  //         child: AnimatedContainer(
  //           duration: const Duration(milliseconds: 200),
  //           curve: Curves.easeOut,
  //           transform: _isHovered
  //               ? Matrix4.translationValues(0.0, -2.0, 0.0)
  //               : Matrix4.identity(),
  //           decoration: BoxDecoration(
  //             color: cardBgColor,
  //             borderRadius: BorderRadius.circular(14),
  //             border: Border.all(
  //               color: _isHovered
  //                   ? widget.accentColor.withValues(alpha: 0.5)
  //                   : context.border,
  //               width: 1,
  //             ),
  //             boxShadow: [
  //               BoxShadow(
  //                 color: _isHovered
  //                     ? widget.accentColor.withValues(alpha: 0.15)
  //                     : Colors.black.withValues(alpha: isDark ? 0.0 : 0.04),
  //                 blurRadius: _isHovered ? 16 : 8,
  //                 spreadRadius: 0,
  //               ),
  //             ],
  //           ),
  //           child: Padding(
  //             padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  //             child: Row(
  //               crossAxisAlignment: CrossAxisAlignment.center,
  //               children: [
  //                 Container(
  //                   width: 36,
  //                   height: 36,
  //                   decoration: BoxDecoration(
  //                     color: widget.accentColor.withValues(
  //                       alpha: isDark ? 0.15 : 0.1,
  //                     ),
  //                     borderRadius: BorderRadius.circular(10),
  //                     boxShadow: _isHovered
  //                         ? [
  //                             BoxShadow(
  //                               color: widget.accentColor.withValues(alpha: 0.2),
  //                               blurRadius: 12,
  //                               spreadRadius: 0,
  //                             ),
  //                           ]
  //                         : [],
  //                   ),
  //                   child: Icon(widget.icon, color: widget.accentColor, size: 20),
  //                 ),
  //                 const SizedBox(width: 12),
  //                 Expanded(
  //                   child: Column(
  //                     crossAxisAlignment: CrossAxisAlignment.start,
  //                     mainAxisAlignment: MainAxisAlignment.center,
  //                     children: [
  //                       Text(
  //                         widget.title,
  //                         style: TextStyle(
  //                           fontSize: 14,
  //                           fontWeight: FontWeight.w600,
  //                           color: _isHovered
  //                               ? widget.accentColor
  //                               : context.textPrimary,
  //                           letterSpacing: 0.2,
  //                         ),
  //                         maxLines: 1,
  //                         overflow: TextOverflow.ellipsis,
  //                       ),
  //                       const SizedBox(height: 2),
  //                       Text(
  //                         widget.subtitle,
  //                         style: TextStyle(
  //                           fontSize: 11,
  //                           color: context.textMuted,
  //                           height: 1.2,
  //                         ),
  //                         maxLines: 1,
  //                         overflow: TextOverflow.ellipsis,
  //                       ),
  //                     ],
  //                   ),
  //                 ),
  //               ],
  //             ),
  //           ),
  //         ),
  //       ),
  //     );
  //   }
  // Gene - Nov, 22, 2026: Upgraded _DashboardCard with authentic Neumorphic dual shadows and embossed icon tile matching Batterie.
  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final cardBgColor = _isHovered ? context.surfaceHover : context.cardBg;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          transform: _isHovered
              ? Matrix4.translationValues(0.0, -2.0, 0.0)
              : Matrix4.identity(),
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            border: _isHovered
                ? Border.all(
                    color: widget.accentColor.withValues(alpha: 0.5),
                    width: 1.2,
                  )
                : NeumorphicTheme.rimBorder(context),
            boxShadow: NeumorphicTheme.raisedShadows(
              context,
              distance: _isHovered ? 6.0 : 4.5,
              blur: _isHovered ? 12.0 : 9.0,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: widget.accentColor.withValues(
                        alpha: isDark ? 0.3 : 0.25,
                      ),
                      width: 1.0,
                    ),
                    boxShadow: NeumorphicTheme.softShadows(
                      context,
                      distance: 2.0,
                      blur: 4.0,
                    ),
                  ),
                  child: Icon(widget.icon, color: widget.accentColor, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _isHovered
                              ? widget.accentColor
                              : context.textPrimary,
                          letterSpacing: 0.15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.textMuted,
                          height: 1.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

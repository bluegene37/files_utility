import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/copy_files_provider.dart';
import '../theme/app_theme.dart';
import '../services/global_db_service.dart';
import '../services/local_db_service.dart';
import '../widgets/history_dialog.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/help_shortcut_wrapper.dart';
import '../services/window_service.dart';
// Gene - Dec, 3, 2026: Import reusable server idle schedule row widget.
import '../widgets/server_idle_schedule_row.dart';
// Gene - Dec, 28, 2026: Add v2 dry-run preview and destination disk-free badge to Copy screen.
import '../services/rust_v2_engine.dart';
import '../widgets/throughput_sparkline.dart';
import '../widgets/v2_dry_run_action.dart';

class CopyFilesScreen extends StatelessWidget {
  const CopyFilesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<CopyFilesProvider>(context);
    // Gene - Dec, 2, 2026: Defer window title updates post-frame and skip unchanged titles during build().
    // WindowService().updateTitle(
    //   'Copy Files',
    //   status: provider.isProcessing ? provider.currentStatus : null,
    // );
    WindowService().scheduleTitleUpdate('Copy Files');

    return HelpShortcutWrapper(
      topicId: 'copy_files',
      child: Scaffold(
        body: Container(
          decoration: AppDecorations.gradientBackground(context),
          child: Column(
            children: [
              // App Bar
              // _buildAppBar(context),
              // Gene - Nov, 23, 2026: Pass CopyFilesProvider into _buildAppBar for JSON Import/Export actions.
              _buildAppBar(context, provider),

              // Content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      // Config Section
                      Flexible(
                        flex: 0,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight:
                                MediaQuery.of(context).size.height * 0.45,
                          ),
                          child: SingleChildScrollView(
                            //                             child: Container(
                            //                               decoration: AppDecorations.glassCard(
                            //                                 context: context,
                            //                                 glowColor: AppColors.info,
                            //                               ),
                            // Gene - Nov, 22, 2026: Unified CopyFilesScreen card glow to theme-aware copyAccent.
                            child: Container(
                              decoration: AppDecorations.glassCard(
                                context: context,
                                glowColor: context.copyAccent,
                              ),
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Multiple Directories toggle
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: Checkbox(
                                          value:
                                              provider.useMultipleDirectories,
                                          onChanged: provider.isProcessing
                                              ? null
                                              : (val) => provider
                                                    .setUseMultipleDirectories(
                                                      val ?? false,
                                                    ),
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Multiple Directories',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: context.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (!provider.useMultipleDirectories) ...[
                                    PathRow(
                                      label: 'Source',
                                      path: provider.sourcePath,
                                      onPick: provider.isProcessing
                                          ? null
                                          : provider.pickSource,
                                      onChanged: provider.isProcessing
                                          ? null
                                          : provider.setSourcePath,
                                    ),
                                    const SizedBox(height: 8),
                                    PathRow(
                                      label: 'Destination',
                                      path: provider.destPath,
                                      onPick: provider.isProcessing
                                          ? null
                                          : provider.pickDest,
                                      onChanged: provider.isProcessing
                                          ? null
                                          : provider.setDestPath,
                                    ),
                                  ] else ...[
                                    // Multi-pair mode
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.folder_copy,
                                          size: 18,
                                          color: context.textMuted,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${provider.directoryPairs.length} pair${provider.directoryPairs.length == 1 ? '' : 's'} configured',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: context.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        ElevatedButton.icon(
                                          onPressed: provider.isProcessing
                                              ? null
                                              : () => _showDirectoryPairsDialog(
                                                  context,
                                                  provider,
                                                ),
                                          icon: const Icon(
                                            Icons.edit,
                                            size: 16,
                                          ),
                                          label: const Text(
                                            'Edit Pairs',
                                            style: TextStyle(fontSize: 13),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  // Advanced Settings & Log Interval on the same line
                                  Row(
                                    children: [
                                      //                                       OutlinedButton.icon(
                                      //                                         onPressed: () =>
                                      //                                             _showAdvancedSettingsDialog(
                                      //                                               context,
                                      //                                               provider,
                                      //                                             ),
                                      //                                         icon: const Icon(
                                      //                                           Icons.settings,
                                      //                                           size: 16,
                                      //                                           color: AppColors.accent,
                                      //                                         ),
                                      //                                         label: const Text(
                                      //                                           'Advanced Settings',
                                      //                                           style: TextStyle(
                                      //                                             color: AppColors.accent,
                                      //                                           ),
                                      //                                         ),
                                      //                                         style: OutlinedButton.styleFrom(
                                      //                                           side: const BorderSide(
                                      //                                             color: AppColors.cardBorder,
                                      //                                           ),
                                      //                                           padding: const EdgeInsets.symmetric(
                                      //                                             horizontal: 16,
                                      //                                             vertical: 8,
                                      //                                           ),
                                      //                                           visualDensity: VisualDensity.compact,
                                      //                                         ),
                                      //                                       ),
                                      // Gene - Nov, 22, 2026: Styled Advanced Settings button with theme-aware copyAccent.
                                      OutlinedButton.icon(
                                        onPressed: () =>
                                            _showAdvancedSettingsDialog(
                                              context,
                                              provider,
                                            ),
                                        icon: Icon(
                                          Icons.settings,
                                          size: 16,
                                          color: context.copyAccent,
                                        ),
                                        label: Text(
                                          'Advanced Settings',
                                          style: TextStyle(
                                            color: context.copyAccent,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: BorderSide(
                                            color: context.copyAccent
                                                .withValues(alpha: 0.45),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Text(
                                        'Log Every',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: context.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 80,
                                        child: DropdownButtonFormField<int>(
                                          isExpanded: true,
                                          initialValue: provider.logInterval,
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 8,
                                                ),
                                          ),
                                          dropdownColor: context.cardBg,
                                          items: [1, 5, 10, 25, 50, 100].map((
                                            int value,
                                          ) {
                                            return DropdownMenuItem<int>(
                                              value: value,
                                              child: Text(
                                                value.toString(),
                                                style: TextStyle(
                                                  color: context.textPrimary,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                          onChanged: provider.isProcessing
                                              ? null
                                              : (val) {
                                                  if (val != null) {
                                                    provider.setLogInterval(
                                                      val,
                                                    );
                                                  }
                                                },
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'files',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: context.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Icon(
                                        Icons.info_outline,
                                        size: 14,
                                        color: context.textMuted,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          'Controls how often progress is logged to the console',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.textMuted,
                                            fontStyle: FontStyle.italic,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      //                                       StatBadge(
                                      //                                         title: 'History',
                                      //                                         value: 'View',
                                      //                                         color: AppColors.accent,
                                      //                                         icon: Icons.history,
                                      //                                         onTap: () => showHistoryDialog(
                                      //                                           context,
                                      //                                           initialOperation: 'Copy',
                                      //                                         ),
                                      //                                       ),
                                      // Gene - Nov, 22, 2026: Use theme-aware copyAccent for Copy History StatBadge.
                                      StatBadge(
                                        title: 'History',
                                        value: 'View',
                                        color: context.copyAccent,
                                        icon: Icons.history,
                                        onTap: () => showHistoryDialog(
                                          context,
                                          initialOperation: 'Copy',
                                        ),
                                      ),
                                    ],
                                  ),
                                  // Gene - Dec, 3, 2026: Show ServerIdleStatusPill on Copy screen when enabled.
                                  if (provider.pauseOnServerActivity) ...[
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        ServerIdleStatusPill(
                                          keyPrefix: 'copy',
                                          idleMinutes:
                                              provider.serverIdleMinutes,
                                          sensitivity: provider
                                              .serverActivitySensitivity,
                                          isPausedForServerActivity: provider
                                              .isPausedForServerActivity,
                                          accentColor: context.copyAccent,
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Actions, Status, and Stats
                      //                       Row(
                      //                         children: [
                      //                           if (!provider.isProcessing) ...[
                      //                             ElevatedButton.icon(
                      //                               onPressed: provider.useMultipleDirectories
                      //                                   ? (provider.directoryPairs.any(
                      //                                           (p) =>
                      //                                               p.sourcePath != null &&
                      //                                               p.destPath != null,
                      //                                         )
                      //                                         ? provider.startProcessing
                      //                                         : null)
                      //                                   : (provider.sourcePath != null &&
                      //                                         provider.destPath != null)
                      //                                   ? provider.startProcessing
                      //                                   : null,
                      //                               icon: const Icon(Icons.copy),
                      //                               label: Text(
                      //                                 provider.hasSavedProgress
                      //                                     ? 'Resume Copying'
                      //                                     : 'Start Copying',
                      //                               ),
                      //                             ),
                      //                             const SizedBox(width: 8),
                      //                             OutlinedButton.icon(
                      //                               onPressed: () {
                      //                                 showDialog(
                      //                                   context: context,
                      //                                   builder: (ctx) => AlertDialog(
                      //                                     title: const Text('Clear Progress?'),
                      //                                     content: const Text(
                      //                                       'This will clear saved resume progress. The next run will scan all directories from scratch.',
                      //                                     ),
                      //                                     actions: [
                      //                                       TextButton(
                      //                                         onPressed: () => Navigator.pop(ctx),
                      //                                         child: const Text('Cancel'),
                      //                                       ),
                      //                                       TextButton(
                      //                                         onPressed: () {
                      //                                           provider.clearProgress();
                      //                                           Navigator.pop(ctx);
                      //                                         },
                      //                                         child: const Text('Clear'),
                      //                                       ),
                      //                                     ],
                      //                                   ),
                      //                                 );
                      //                               },
                      //                               icon: const Icon(Icons.refresh, size: 18),
                      //                               label: const Text('Clear Progress'),
                      //                             ),
                      //                           ] else
                      //                             ElevatedButton.icon(
                      //                               onPressed: provider.stop,
                      //                               icon: const Icon(Icons.stop),
                      //                               label: const Text('Stop'),
                      //                               style: ElevatedButton.styleFrom(
                      //                                 backgroundColor: AppColors.error,
                      //                                 foregroundColor: Colors.white,
                      //                               ),
                      //                             ),
                      //                           const SizedBox(width: 16),
                      //
                      //                           //                           // Progress indicator
                      //                           //                           if (provider.isProcessing && !provider.isPaused)
                      //                           //                             Container(
                      //                           //                               width: 14,
                      //                           //                               height: 14,
                      //                           //                               margin: const EdgeInsets.only(right: 8),
                      //                           //                               child: const CircularProgressIndicator(
                      //                           //                                 strokeWidth: 2,
                      //                           //                                 valueColor: AlwaysStoppedAnimation<Color>(
                      //                           //                                   AppColors.info,
                      //                           //                                 ),
                      //                           //                               ),
                      //                           //                             ),
                      //                           //
                      //                           //                           // Status
                      //                           //                           Expanded(
                      //                           //                             child: Text(
                      //                           //                               provider.currentStatus,
                      //                           //                               style: TextStyle(
                      //                           //                                 fontWeight: FontWeight.w600,
                      //                           //                                 color: context.textPrimary,
                      //                           //                                 fontSize: 13,
                      //                           //                               ),
                      //                           //                               maxLines: 1,
                      //                           //                               overflow: TextOverflow.ellipsis,
                      //                           //                             ),
                      //                           //                           ),
                      //                           //                           const SizedBox(width: 8),
                      //                           //
                      //                           //                           // Stats
                      //                           //                           StatBadge(
                      //                           //                             title: 'Copied',
                      //                           //                             value: provider.filesCopied.toString(),
                      //                           //                             color: AppColors.info,
                      //                           //                             icon: Icons.file_copy,
                      //                           //                           ),
                      //                           //                           const SizedBox(width: 6),
                      //                           //                           StatBadge(
                      //                           //                             title: 'Exist',
                      //                           //                             value: provider.filesAlreadyExist.toString(),
                      //                           //                             color: AppColors.accent,
                      //                           //                             icon: Icons.check_circle_outline,
                      //                           //                           ),
                      //                           //                           const SizedBox(width: 6),
                      //                           //                           StatBadge(
                      //                           //                             title: 'Skipped',
                      //                           //                             value: provider.filesSkipped.toString(),
                      //                           //                             color: AppColors.warning,
                      //                           //                             icon: Icons.skip_next,
                      //                           //                           ),
                      //                           //                           const SizedBox(width: 6),
                      //                           //                           StatBadge(
                      //                           //                             title: 'Errors',
                      //                           //                             value: provider.errors.toString(),
                      //                           //                             color: AppColors.error,
                      //                           //                             icon: Icons.error_outline,
                      //                           //                           ),
                      //                           // Gene - Nov, 22, 2026: Unified CopyFilesScreen spinner and stat badge colors using theme-aware getters.
                      //                           // Progress indicator
                      //                           if (provider.isProcessing && !provider.isPaused)
                      //                             Container(
                      //                               width: 14,
                      //                               height: 14,
                      //                               margin: const EdgeInsets.only(right: 8),
                      //                               child: CircularProgressIndicator(
                      //                                 strokeWidth: 2,
                      //                                 valueColor: AlwaysStoppedAnimation<Color>(
                      //                                   context.copyAccent,
                      //                                 ),
                      //                               ),
                      //                             ),
                      //
                      //                           // Status
                      //                           Expanded(
                      //                             child: Text(
                      //                               provider.currentStatus,
                      //                               style: TextStyle(
                      //                                 fontWeight: FontWeight.w600,
                      //                                 color: context.textPrimary,
                      //                                 fontSize: 13,
                      //                               ),
                      //                               maxLines: 1,
                      //                               overflow: TextOverflow.ellipsis,
                      //                             ),
                      //                           ),
                      //                           const SizedBox(width: 8),
                      //
                      //                           // Stats
                      //                           StatBadge(
                      //                             title: 'Copied',
                      //                             value: provider.filesCopied.toString(),
                      //                             color: context.copyAccent,
                      //                             icon: Icons.file_copy,
                      //                           ),
                      //                           const SizedBox(width: 6),
                      //                           StatBadge(
                      //                             title: 'Exist',
                      //                             value: provider.filesAlreadyExist.toString(),
                      //                             color: context.primaryAccent,
                      //                             icon: Icons.check_circle_outline,
                      //                           ),
                      //                           const SizedBox(width: 6),
                      //                           StatBadge(
                      //                             title: 'Skipped',
                      //                             value: provider.filesSkipped.toString(),
                      //                             color: context.warningColor,
                      //                             icon: Icons.skip_next,
                      //                           ),
                      //                           const SizedBox(width: 6),
                      //                           StatBadge(
                      //                             title: 'Errors',
                      //                             value: provider.errors.toString(),
                      //                             color: context.errorColor,
                      //                             icon: Icons.error_outline,
                      //                           ),
                      //                         ],
                      //                       ),
                      // Gene - Nov, 23, 2026: Use responsive Wrap for CopyFilesScreen actions, status, and stat badges to prevent overflow at 980x680.
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!provider.isProcessing) ...[
                                  ElevatedButton.icon(
                                    onPressed: provider.useMultipleDirectories
                                        ? (provider.directoryPairs.any(
                                                (p) =>
                                                    p.sourcePath != null &&
                                                    p.destPath != null,
                                              )
                                              ? provider.startProcessing
                                              : null)
                                        : (provider.sourcePath != null &&
                                              provider.destPath != null)
                                        ? provider.startProcessing
                                        : null,
                                    icon: const Icon(Icons.copy),
                                    label: Text(
                                      provider.hasSavedProgress
                                          ? 'Resume Copying'
                                          : 'Start Copying',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Clear Progress?'),
                                          content: const Text(
                                            'This will clear saved resume progress. The next run will scan all directories from scratch.',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx),
                                              child: const Text('Cancel'),
                                            ),
                                            TextButton(
                                              onPressed: () {
                                                provider.clearProgress();
                                                Navigator.pop(ctx);
                                              },
                                              child: const Text('Clear'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.refresh, size: 18),
                                    label: const Text('Clear Progress'),
                                  ),
                                ] else
                                  ElevatedButton.icon(
                                    onPressed: provider.stop,
                                    icon: const Icon(Icons.stop),
                                    label: const Text('Stop'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.error,
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                const SizedBox(width: 12),
                                if (provider.isProcessing && !provider.isPaused)
                                  Container(
                                    width: 14,
                                    height: 14,
                                    margin: const EdgeInsets.only(right: 8),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        context.copyAccent,
                                      ),
                                    ),
                                  ),
                                // Gene - Nov, 25, 2026: Widen status container and wrap in Tooltip so live scanning counter and folder name remain visible.
                                // ConstrainedBox(
                                //   constraints: const BoxConstraints(
                                //     maxWidth: 240,
                                //   ),
                                //   child: Text(
                                //     provider.currentStatus,
                                //     style: TextStyle(
                                //       fontWeight: FontWeight.w600,
                                //       color: context.textPrimary,
                                //       fontSize: 13,
                                //     ),
                                //     maxLines: 1,
                                //     overflow: TextOverflow.ellipsis,
                                //   ),
                                // ),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 360,
                                  ),
                                  child: Tooltip(
                                    message: provider.currentStatus,
                                    child: Text(
                                      provider.currentStatus,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: context.textPrimary,
                                        fontSize: 13,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                StatBadge(
                                  title: 'Copied',
                                  value: provider.filesCopied.toString(),
                                  color: context.copyAccent,
                                  icon: Icons.file_copy,
                                ),
                                StatBadge(
                                  title: 'Exist',
                                  value: provider.filesAlreadyExist.toString(),
                                  color: context.primaryAccent,
                                  icon: Icons.check_circle_outline,
                                ),
                                StatBadge(
                                  title: 'Skipped',
                                  value: provider.filesSkipped.toString(),
                                  color: context.warningColor,
                                  icon: Icons.skip_next,
                                ),
                                StatBadge(
                                  title: 'Errors',
                                  value: provider.errors.toString(),
                                  color: context.errorColor,
                                  icon: Icons.error_outline,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Logs
                      Expanded(child: LogConsole(logs: provider.logs)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  //   Widget _buildAppBar(BuildContext context) {
  //     final currentProfileId = LocalDbService().currentProfileId;
  //     final currentProfile = GlobalDbService().profiles.firstWhere(
  //       (p) => p.id == currentProfileId,
  //       orElse: () => GlobalDbService().profiles.first,
  //     );
  //
  //     return Container(
  //       padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
  //       child: Row(
  //         children: [
  //           IconButton(
  //             icon: Icon(Icons.arrow_back_rounded, color: context.primaryAccent),
  //             onPressed: () => Navigator.of(context).pop(),
  //           ),
  //           const SizedBox(width: 4),
  //           //           Icon(
  //           //             Icons.file_copy_rounded,
  //           //             color: context.isDarkMode
  //           //                 ? AppColors.info
  //           //                 : const Color(0xFF0284C7),
  //           //             size: 22,
  //           //           ),
  //           // Gene - Nov, 22, 2026: Use unified copyAccent for CopyFilesScreen app bar icon.
  //           Icon(Icons.file_copy_rounded, color: context.copyAccent, size: 22),
  //           const SizedBox(width: 10),
  //           Text(
  //             'Copy Files (${currentProfile.name})',
  //             style: TextStyle(
  //               fontSize: 20,
  //               fontWeight: FontWeight.w600,
  //               color: context.textPrimary,
  //             ),
  //           ),
  //           const Spacer(),
  //           const HelpManualButton(topicId: 'copy_files'),
  //           const SizedBox(width: 4),
  //           const ThemeToggleButton(),
  //         ],
  //       ),
  //     );
  //   }
  // Gene - Nov, 23, 2026: Add JSON Import/Export settings buttons to CopyFilesScreen app bar and SnackBar helper.
  void _showActionSnackBar(BuildContext context, String message) {
    final isError = message.startsWith('Failed') || message.startsWith('No ');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, CopyFilesProvider provider) {
    final currentProfileId = LocalDbService().currentProfileId;
    final currentProfile = GlobalDbService().profiles.firstWhere(
      (p) => p.id == currentProfileId,
      orElse: () => GlobalDbService().profiles.first,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: context.primaryAccent),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 4),
          Icon(Icons.file_copy_rounded, color: context.copyAccent, size: 22),
          const SizedBox(width: 10),
          Text(
            'Copy Files (${currentProfile.name})',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const Spacer(),
          // Gene - Dec, 28, 2026: Show destination free space badge and one-click Dry Run simulation in Copy app bar.
          DiskFreeSpaceBadge(
            path: provider.useMultipleDirectories
                ? (provider.directoryPairs.isNotEmpty
                      ? provider.directoryPairs.first.destPath
                      : null)
                : provider.destPath,
          ),
          const SizedBox(width: 8),
          V2DryRunActionButton(
            operationLabel: 'Copy',
            accentColor: context.copyAccent,
            enabled:
                !provider.isProcessing &&
                !provider.useMultipleDirectories &&
                (provider.sourcePath?.trim().isNotEmpty ?? false) &&
                (provider.destPath?.trim().isNotEmpty ?? false),
            startDryRunJob: () => RustV2Job.startCopy(
              sourcePath: provider.sourcePath!,
              destPath: provider.destPath!,
              enableAgeFilter: provider.enableAgeFilter,
              ageThresholdEpochMs: computeAgeThresholdEpochMs(
                provider.ageFilterValue,
                provider.ageFilterUnit,
              ),
              enableDateRange: provider.enableDateRange,
              fromInclusiveEpochMs: DateTime(
                provider.fromDate.year,
                provider.fromDate.month,
                provider.fromDate.day,
              ).millisecondsSinceEpoch,
              toExclusiveEpochMs: DateTime(
                provider.toDate.year,
                provider.toDate.month,
                provider.toDate.day + 1,
              ).millisecondsSinceEpoch,
              options: dryRunDefaultOptions(),
            ),
            onProceed: provider.startProcessing,
          ),
          const SizedBox(width: 6),
          IconButton(
            key: const Key('copy_import_settings_btn'),
            icon: Icon(
              Icons.file_upload_outlined,
              color: context.copyAccent,
              size: 20,
            ),
            tooltip: 'Import Copy Settings / Pairs (.json)',
            onPressed: provider.isProcessing
                ? null
                : () async {
                    final message = await provider.importSettingsFromDisk();
                    if (!context.mounted || message == null) return;
                    _showActionSnackBar(context, message);
                  },
          ),
          IconButton(
            key: const Key('copy_export_settings_btn'),
            icon: Icon(
              Icons.file_download_outlined,
              color: context.copyAccent,
              size: 20,
            ),
            tooltip: 'Export Copy Settings (.json)',
            onPressed: provider.isProcessing
                ? null
                : () async {
                    final message = await provider.exportSettingsToDisk();
                    if (!context.mounted || message == null) return;
                    _showActionSnackBar(context, message);
                  },
          ),
          const HelpManualButton(topicId: 'copy_files'),
          const SizedBox(width: 4),
          const ThemeToggleButton(),
        ],
      ),
    );
  }

  Widget _buildDatePicker(
    BuildContext context, {
    required String label,
    required DateTime date,
    required bool enabled,
    required ValueChanged<DateTime> onPicked,
  }) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    return InkWell(
      onTap: enabled
          ? () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2010),
                lastDate: DateTime(DateTime.now().year + 2),
              );
              if (picked != null) {
                onPicked(picked);
              }
            }
          : null,
      borderRadius: BorderRadius.circular(8),
      child: Opacity(
        opacity: enabled ? 1.0 : 0.4,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: Icon(
              Icons.calendar_today,
              size: 16,
              color: context.textMuted,
            ),
          ),
          child: Text(
            dateFormat.format(date),
            style: TextStyle(color: context.textPrimary, fontSize: 13),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: context.textMuted,
        letterSpacing: 0.5,
      ),
    );
  }

  void _showDirectoryPairsDialog(
    BuildContext context,
    CopyFilesProvider provider,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Row(
                //                 children: [
                //                   const Icon(
                //                     Icons.folder_copy,
                //                     size: 22,
                //                     color: AppColors.info,
                //                   ),
                //                   const SizedBox(width: 8),
                //                   const Text('Directory Pairs', style: TextStyle(fontSize: 18)),
                //                   const Spacer(),
                //                   TextButton.icon(
                //                     icon: const Icon(Icons.add, size: 18),
                //                     label: const Text(
                //                       'Add Pair',
                //                       style: TextStyle(fontSize: 13),
                //                     ),
                //                     onPressed: () {
                //                       provider.addDirectoryPair();
                //                       setDialogState(() {});
                //                     },
                //                   ),
                //                 ],
                //               ),
                //               contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                //               content: SizedBox(
                //                 width: MediaQuery.of(context).size.width * 0.7,
                //                 height: MediaQuery.of(context).size.height * 0.5,
                //                 child: ListView.separated(
                //                   itemCount: provider.directoryPairs.length,
                //                   separatorBuilder: (_, _) => Divider(
                //                     height: 16,
                //                     color: AppColors.cardBorder.withValues(alpha: 0.5),
                //                   ),
                // Gene - Nov, 22, 2026: Use theme-aware copyAccent and border in CopyFilesScreen Directory Pairs dialog.
                //                 children: [
                //                   Icon(Icons.folder_copy, size: 22, color: context.copyAccent),
                //                   const SizedBox(width: 8),
                //                   const Text('Directory Pairs', style: TextStyle(fontSize: 18)),
                //                   const Spacer(),
                //                   TextButton.icon(
                //                     icon: const Icon(Icons.add, size: 18),
                //                     label: const Text(
                //                       'Add Pair',
                //                       style: TextStyle(fontSize: 13),
                //                     ),
                //                     onPressed: () {
                //                       provider.addDirectoryPair();
                //                       setDialogState(() {});
                //                     },
                //                   ),
                //                 ],
                // Gene - Nov, 23, 2026: Add Import and Export Directory Pairs actions to Directory Pairs dialog.
                children: [
                  Icon(Icons.folder_copy, size: 22, color: context.copyAccent),
                  const SizedBox(width: 8),
                  const Text('Directory Pairs', style: TextStyle(fontSize: 18)),
                  const Spacer(),
                  TextButton.icon(
                    key: const Key('copy_pairs_import_btn'),
                    icon: const Icon(Icons.file_upload_outlined, size: 17),
                    label: const Text('Import', style: TextStyle(fontSize: 12)),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () async {
                      final message = await provider
                          .importDirectoryPairsFromDisk();
                      if (!context.mounted || message == null) return;
                      setDialogState(() {});
                      _showActionSnackBar(context, message);
                    },
                  ),
                  TextButton.icon(
                    key: const Key('copy_pairs_export_btn'),
                    icon: const Icon(Icons.file_download_outlined, size: 17),
                    label: const Text('Export', style: TextStyle(fontSize: 12)),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () async {
                      final message = await provider
                          .exportDirectoryPairsToDisk();
                      if (!context.mounted || message == null) return;
                      _showActionSnackBar(context, message);
                    },
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text(
                      'Add Pair',
                      style: TextStyle(fontSize: 13),
                    ),
                    onPressed: () {
                      provider.addDirectoryPair();
                      setDialogState(() {});
                    },
                  ),
                ],
              ),
              contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              content: SizedBox(
                width: MediaQuery.of(context).size.width * 0.7,
                height: MediaQuery.of(context).size.height * 0.5,
                child: ListView.separated(
                  itemCount: provider.directoryPairs.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 16,
                    color: context.border.withValues(alpha: 0.5),
                  ),
                  itemBuilder: (context, i) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Pair ${i + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: context.textMuted,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Run Order:',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            SizedBox(
                              width: 52,
                              height: 28,
                              child: DropdownButton<int>(
                                value: provider.directoryPairs[i].runOrder,
                                isDense: true,
                                dropdownColor: context.cardBg,
                                underline: Container(
                                  height: 1,
                                  color: context.border,
                                ),
                                items: List.generate(10, (n) => n + 1)
                                    .map(
                                      (v) => DropdownMenuItem(
                                        value: v,
                                        child: Text(
                                          '$v',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: context.textPrimary,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    provider.setPairRunOrder(i, val);
                                    setDialogState(() {});
                                  }
                                },
                              ),
                            ),
                            const Spacer(),
                            //                             if (provider.directoryPairs.length > 1)
                            //                               IconButton(
                            //                                 icon: const Icon(
                            //                                   Icons.delete_outline,
                            //                                   size: 18,
                            //                                   color: AppColors.error,
                            //                                 ),
                            // Gene - Nov, 22, 2026: Use theme-aware errorColor for remove pair icon.
                            if (provider.directoryPairs.length > 1)
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: context.errorColor,
                                ),
                                tooltip: 'Remove pair',
                                onPressed: () {
                                  provider.removeDirectoryPair(i);
                                  setDialogState(() {});
                                },
                              ),
                          ],
                        ),
                        PathRow(
                          label: 'Source',
                          path: provider.directoryPairs[i].sourcePath,
                          onPick: () async {
                            await provider.pickPairSource(i);
                            setDialogState(() {});
                          },
                          onChanged: (val) {
                            provider.setPairSource(i, val);
                            setDialogState(() {});
                          },
                        ),
                        const SizedBox(height: 4),
                        PathRow(
                          label: 'Dest',
                          path: provider.directoryPairs[i].destPath,
                          onPick: () async {
                            await provider.pickPairDest(i);
                            setDialogState(() {});
                          },
                          onChanged: (val) {
                            provider.setPairDest(i, val);
                            setDialogState(() {});
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAdvancedSettingsDialog(
    BuildContext context,
    CopyFilesProvider provider,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ChangeNotifierProvider<CopyFilesProvider>.value(
          value: provider,
          child: Consumer<CopyFilesProvider>(
            builder: (context, provider, child) {
              //               return AlertDialog(
              //                 title: Row(
              //                   children: [
              //                     Icon(Icons.settings, size: 22, color: AppColors.info),
              // Gene - Nov, 22, 2026: Use theme-aware copyAccent in CopyFilesScreen Advanced Settings dialog title.
              return AlertDialog(
                title: Row(
                  children: [
                    Icon(Icons.settings, size: 22, color: context.copyAccent),
                    const SizedBox(width: 8),
                    const Text(
                      'Advanced Settings',
                      style: TextStyle(fontSize: 18),
                    ),
                  ],
                ),
                contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                content: SizedBox(
                  width: MediaQuery.of(context).size.width * 0.7,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // ── File Date Filter ──
                        _sectionLabel(context, '📅 File Date Filter'),
                        const SizedBox(height: 8),
                        // Date range and Age filter
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Date Range Section
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: Checkbox(
                                        value: provider.enableDateRange,
                                        onChanged: provider.isProcessing
                                            ? null
                                            : (val) =>
                                                  provider.setEnableDateRange(
                                                    val ?? false,
                                                  ),
                                        visualDensity: VisualDensity.compact,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Date Range',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(
                                  width: 140,
                                  child: _buildDatePicker(
                                    context,
                                    label: 'From',
                                    date: provider.fromDate,
                                    enabled:
                                        !provider.isProcessing &&
                                        provider.enableDateRange,
                                    onPicked: provider.isProcessing
                                        ? (date) {}
                                        : (date) => provider.setFromDate(date),
                                  ),
                                ),
                                SizedBox(
                                  width: 140,
                                  child: _buildDatePicker(
                                    context,
                                    label: 'To',
                                    date: provider.toDate,
                                    enabled:
                                        !provider.isProcessing &&
                                        provider.enableDateRange,
                                    onPicked: provider.isProcessing
                                        ? (date) {}
                                        : (date) => provider.setToDate(date),
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: Checkbox(
                                        value: provider.todayOnly,
                                        onChanged: provider.isProcessing
                                            ? null
                                            : (val) => provider.setTodayOnly(
                                                val ?? false,
                                              ),
                                        visualDensity: VisualDensity.compact,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Today',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: Checkbox(
                                        value: provider.yesterdayOnly,
                                        onChanged: provider.isProcessing
                                            ? null
                                            : (val) =>
                                                  provider.setYesterdayOnly(
                                                    val ?? false,
                                                  ),
                                        visualDensity: VisualDensity.compact,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Yesterday',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Divider(color: context.border, thickness: 1),
                            const SizedBox(height: 8),
                            // Age filter section
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: Checkbox(
                                        value: provider.enableAgeFilter,
                                        onChanged: provider.isProcessing
                                            ? null
                                            : (val) =>
                                                  provider.setEnableAgeFilter(
                                                    val ?? false,
                                                  ),
                                        visualDensity: VisualDensity.compact,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Older than',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(
                                  width: 100,
                                  child: DropdownButtonFormField<int>(
                                    isExpanded: true,
                                    initialValue: provider.ageFilterValue,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 8,
                                      ),
                                    ),
                                    dropdownColor: context.cardBg,
                                    items:
                                        List.generate(
                                          31,
                                          (index) => index + 1,
                                        ).map((int value) {
                                          return DropdownMenuItem<int>(
                                            value: value,
                                            child: Text(
                                              value.toString(),
                                              style: TextStyle(
                                                color: context.textPrimary,
                                                fontSize: 13,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                    onChanged:
                                        (!provider.isProcessing &&
                                            provider.enableAgeFilter)
                                        ? (val) {
                                            if (val != null) {
                                              provider.setAgeFilterValue(val);
                                            }
                                          }
                                        : null,
                                  ),
                                ),
                                SizedBox(
                                  width: 130,
                                  child: DropdownButtonFormField<String>(
                                    isExpanded: true,
                                    initialValue: provider.ageFilterUnit,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 8,
                                      ),
                                    ),
                                    dropdownColor: context.cardBg,
                                    items: ['Days', 'Months', 'Years'].map((
                                      String value,
                                    ) {
                                      return DropdownMenuItem<String>(
                                        value: value,
                                        child: Text(
                                          value,
                                          style: TextStyle(
                                            color: context.textPrimary,
                                            fontSize: 13,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged:
                                        (!provider.isProcessing &&
                                            provider.enableAgeFilter)
                                        ? (val) {
                                            if (val != null) {
                                              provider.setAgeFilterUnit(val);
                                            }
                                          }
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Divider(color: context.border, thickness: 1),
                        const SizedBox(height: 8),
                        // ── Schedule ──
                        _sectionLabel(context, '⏰ Schedule'),
                        const SizedBox(height: 8),
                        // Run time
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: Checkbox(
                                  value: provider.enableTimeWindow,
                                  onChanged: provider.isProcessing
                                      ? null
                                      : (val) => provider.setEnableTimeWindow(
                                          val ?? false,
                                        ),
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Run Time',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: context.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 100,
                                child: StyledTimePicker(
                                  label: 'From',
                                  time: provider.runFromTime,
                                  enabled:
                                      !provider.isProcessing &&
                                      provider.enableTimeWindow,
                                  onPicked: provider.isProcessing
                                      ? (time) {}
                                      : (time) => provider.setRunFromTime(time),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 100,
                                child: StyledTimePicker(
                                  label: 'To',
                                  time: provider.runToTime,
                                  enabled:
                                      !provider.isProcessing &&
                                      provider.enableTimeWindow,
                                  onPicked: provider.isProcessing
                                      ? (time) {}
                                      : (time) => provider.setRunToTime(time),
                                ),
                              ),
                              if (provider.enableTimeWindow) ...[
                                const SizedBox(width: 16),
                                const VerticalDivider(width: 1, thickness: 1),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Wrap(
                                    spacing: 4,
                                    runSpacing: 2,
                                    children: [
                                      for (final entry in {
                                        1: 'Mon',
                                        2: 'Tue',
                                        3: 'Wed',
                                        4: 'Thu',
                                        5: 'Fri',
                                        6: 'Sat',
                                        7: 'Sun',
                                      }.entries)
                                        FilterChip(
                                          label: Text(
                                            entry.value,
                                            style: const TextStyle(
                                              fontSize: 11,
                                            ),
                                          ),
                                          selected:
                                              provider.runDays[entry.key] ??
                                              false,
                                          onSelected: provider.isProcessing
                                              ? null
                                              : (val) => provider.setRunDay(
                                                  entry.key,
                                                  val,
                                                ),
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        // Gene - Dec, 3, 2026: Show server idle gate controls inside Copy schedule settings.
                        const SizedBox(height: 10),
                        ServerIdleScheduleRow(
                          keyPrefix: 'copy',
                          enabled: provider.pauseOnServerActivity,
                          idleMinutes: provider.serverIdleMinutes,
                          sensitivity: provider.serverActivitySensitivity,
                          disabled: provider.isProcessing,
                          onEnabledChanged: provider.setPauseOnServerActivity,
                          onIdleMinutesChanged: provider.setServerIdleMinutes,
                          onSensitivityChanged:
                              provider.setServerActivitySensitivity,
                        ),
                        const SizedBox(height: 12),
                        Divider(color: context.border, thickness: 1),
                        const SizedBox(height: 8),
                        // ── Completion ──
                        _sectionLabel(context, '✅ Completion'),
                        const SizedBox(height: 8),
                        // Completion action
                        Row(
                          children: [
                            Text(
                              'When Complete',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: context.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Gene - Dec, 20, 2026: Disable completion mode when Run Time is off so it matches provider behavior.
                            // ToggleButtons(
                            //   isSelected: [
                            //     provider.onCompletionAction == 'pause',
                            //     provider.onCompletionAction == 'stop',
                            //   ],
                            //   onPressed: provider.isProcessing
                            //       ? null
                            //       : (index) {
                            //           provider.setOnCompletionAction(
                            //             index == 0 ? 'pause' : 'stop',
                            //           );
                            //         },
                            ToggleButtons(
                              isSelected: [
                                provider.enableTimeWindow &&
                                    provider.onCompletionAction == 'pause',
                                !provider.enableTimeWindow ||
                                    provider.onCompletionAction == 'stop',
                              ],
                              onPressed:
                                  (provider.isProcessing ||
                                      !provider.enableTimeWindow)
                                  ? null
                                  : (index) {
                                      provider.setOnCompletionAction(
                                        index == 0 ? 'pause' : 'stop',
                                      );
                                    },
                              borderRadius: BorderRadius.circular(8),
                              constraints: const BoxConstraints(
                                minHeight: 30,
                                minWidth: 80,
                              ),
                              children: const [
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.pause_circle_outline,
                                        size: 16,
                                      ),
                                      SizedBox(width: 4),
                                      Text('Pause'),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.stop_circle_outlined,
                                        size: 16,
                                      ),
                                      SizedBox(width: 4),
                                      Text('Stop'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                !provider.enableTimeWindow
                                    ? 'Stops automatically when Run Time is off'
                                    : provider.onCompletionAction == 'pause'
                                    ? 'Will re-run at the next start time'
                                    : 'Will stop after completion',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.textMuted,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Done'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

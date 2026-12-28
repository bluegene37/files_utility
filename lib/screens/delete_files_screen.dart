import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/delete_files_provider.dart';
import '../theme/app_theme.dart';
import '../services/global_db_service.dart';
import '../services/local_db_service.dart';
import '../widgets/history_dialog.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/help_shortcut_wrapper.dart';
import '../services/window_service.dart';
// Gene - Dec, 28, 2026: Add Dry Run simulation and Quarantine Manager actions to DeleteFilesScreen.
import '../services/quarantine_service.dart';
import '../services/rust_v2_engine.dart';
import '../widgets/quarantine_manager_dialog.dart';
import '../widgets/v2_dry_run_action.dart';

class DeleteFilesScreen extends StatelessWidget {
  const DeleteFilesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<DeleteFilesProvider>(context);
    // Gene - Dec, 2, 2026: Defer window title updates post-frame and skip unchanged titles during build().
    // WindowService().updateTitle(
    //   'Delete Files',
    //   status: provider.isProcessing ? provider.currentStatus : null,
    // );
    WindowService().scheduleTitleUpdate('Delete Files');

    return HelpShortcutWrapper(
      topicId: 'delete_files',
      child: Scaffold(
        body: Container(
          decoration: AppDecorations.gradientBackground(context),
          child: Column(
            children: [
              // App Bar
              _buildAppBar(context),

              // Content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      // Config Section
                      //                       Container(
                      //                         decoration: AppDecorations.glassCard(
                      //                           context: context,
                      //                           glowColor: AppColors.error,
                      //                         ),
                      // Gene - Nov, 22, 2026: Use theme-aware errorColor for DeleteFilesScreen card rim.
                      Container(
                        decoration: AppDecorations.glassCard(
                          context: context,
                          glowColor: context.errorColor,
                        ),
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Gene - Dec, 2, 2026: Disable Target Folder edits and picker while a delete run is active.
                            // PathRow(
                            //   label: 'Target Folder',
                            //   path: provider.targetPath,
                            //   onPick: provider.pickTarget,
                            //   onChanged: provider.setTargetPath,
                            // ),
                            PathRow(
                              label: 'Target Folder',
                              path: provider.targetPath,
                              onPick: provider.isProcessing
                                  ? null
                                  : provider.pickTarget,
                              onChanged: provider.isProcessing
                                  ? null
                                  : provider.setTargetPath,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                //                                 OutlinedButton.icon(
                                //                                   onPressed: () => _showAdvancedSettingsDialog(
                                //                                     context,
                                //                                     provider,
                                //                                   ),
                                //                                   icon: const Icon(
                                //                                     Icons.settings,
                                //                                     size: 16,
                                //                                     color: AppColors.accent,
                                //                                   ),
                                //                                   label: const Text(
                                //                                     'Advanced Settings',
                                //                                     style: TextStyle(color: AppColors.accent),
                                //                                   ),
                                //                                   style: OutlinedButton.styleFrom(
                                //                                     side: const BorderSide(
                                //                                       color: AppColors.cardBorder,
                                //                                     ),
                                //                                     padding: const EdgeInsets.symmetric(
                                //                                       horizontal: 16,
                                //                                       vertical: 8,
                                //                                     ),
                                //                                     visualDensity: VisualDensity.compact,
                                //                                   ),
                                //                                 ),
                                // Gene - Nov, 22, 2026: Styled Advanced Settings button with theme-aware errorColor in DeleteFilesScreen.
                                OutlinedButton.icon(
                                  onPressed: () => _showAdvancedSettingsDialog(
                                    context,
                                    provider,
                                  ),
                                  icon: Icon(
                                    Icons.settings,
                                    size: 16,
                                    color: context.errorColor,
                                  ),
                                  label: Text(
                                    'Advanced Settings',
                                    style: TextStyle(color: context.errorColor),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                      color: context.errorColor.withValues(
                                        alpha: 0.45,
                                      ),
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
                                      contentPadding: EdgeInsets.symmetric(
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
                                              provider.setLogInterval(val);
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
                                //                                 StatBadge(
                                //                                   title: 'History',
                                //                                   value: 'View',
                                //                                   color: AppColors.accent,
                                //                                   icon: Icons.history,
                                //                                   onTap: () => showHistoryDialog(
                                //                                     context,
                                //                                     initialOperation: 'Delete',
                                //                                   ),
                                //                                 ),
                                // Gene - Nov, 22, 2026: Use theme-aware errorColor for Delete History StatBadge.
                                StatBadge(
                                  title: 'History',
                                  value: 'View',
                                  color: context.errorColor,
                                  icon: Icons.history,
                                  onTap: () => showHistoryDialog(
                                    context,
                                    initialOperation: 'Delete',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Actions, Status, and Stats
                      Row(
                        children: [
                          if (!provider.isProcessing) ...[
                            ElevatedButton.icon(
                              onPressed: provider.targetPath != null
                                  ? () => _showDeleteConfirmation(
                                      context,
                                      provider,
                                    )
                                  : null,
                              icon: const Icon(Icons.delete_forever),
                              label: const Text('Delete All'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.error,
                                foregroundColor: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: provider.clearLogs,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Clear Logs'),
                            ),
                          ] else
                            //                             ElevatedButton.icon(
                            //                               onPressed: provider.stop,
                            //                               icon: const Icon(Icons.stop),
                            //                               label: const Text('Stop'),
                            //                               style: ElevatedButton.styleFrom(
                            //                                 backgroundColor: Colors.grey.shade700,
                            //                                 foregroundColor: Colors.white,
                            //                               ),
                            //                             ),
                            //                           const SizedBox(width: 16),
                            //
                            //                           // Progress indicator
                            //                           if (provider.isProcessing)
                            //                             Container(
                            //                               width: 14,
                            //                               height: 14,
                            //                               margin: const EdgeInsets.only(right: 8),
                            //                               child: CircularProgressIndicator(
                            //                                 strokeWidth: 2,
                            //                                 valueColor: AlwaysStoppedAnimation<Color>(
                            //                                   AppColors.error.withValues(alpha: 0.8),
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
                            //                             title: 'Deleted',
                            //                             value: provider.deletedCount.toString(),
                            //                             color: AppColors.error,
                            //                             icon: Icons.delete,
                            //                           ),
                            //                           const SizedBox(width: 8),
                            //                           StatBadge(
                            //                             title: 'Errors',
                            //                             value: provider.errorCount.toString(),
                            //                             color: AppColors.warning,
                            //                             icon: Icons.error_outline,
                            //                           ),
                            // Gene - Nov, 22, 2026: Updated DeleteFilesScreen Stop button to slate neutral and stat badges/spinner to theme-aware semantic colors.
                            ElevatedButton.icon(
                              onPressed: provider.stop,
                              icon: const Icon(Icons.stop),
                              label: const Text('Stop'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF475569),
                                foregroundColor: Colors.white,
                              ),
                            ),
                          const SizedBox(width: 16),

                          // Progress indicator
                          if (provider.isProcessing)
                            Container(
                              width: 14,
                              height: 14,
                              margin: const EdgeInsets.only(right: 8),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  context.errorColor.withValues(alpha: 0.85),
                                ),
                              ),
                            ),

                          // Status
                          // Gene - Nov, 25, 2026: Wrap Delete status text in Tooltip to show full live scanning counter and folder name.
                          // Expanded(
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
                          Expanded(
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
                          const SizedBox(width: 8),

                          // Stats
                          StatBadge(
                            title: 'Deleted',
                            value: provider.deletedCount.toString(),
                            color: context.errorColor,
                            icon: Icons.delete,
                          ),
                          const SizedBox(width: 8),
                          StatBadge(
                            title: 'Errors',
                            value: provider.errorCount.toString(),
                            color: context.warningColor,
                            icon: Icons.error_outline,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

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

  Widget _buildAppBar(BuildContext context) {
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
          //           const Icon(
          //             Icons.delete_forever_rounded,
          //             color: AppColors.error,
          //             size: 22,
          //           ),
          // Gene - Nov, 22, 2026: Use theme-aware errorColor for DeleteFilesScreen app bar icon.
          Icon(
            Icons.delete_forever_rounded,
            color: context.errorColor,
            size: 22,
          ),
          const SizedBox(width: 10),
          Text(
            'Delete Files (${currentProfile.name})',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const Spacer(),
          // Gene - Dec, 28, 2026: Add Dry Run preview and Quarantine Manager buttons to Delete app bar.
          Builder(
            builder: (ctx) {
              final p = Provider.of<DeleteFilesProvider>(ctx);
              final monthNums = p.validMonths
                  .map((m) => p.allMonths.indexOf(m) + 1)
                  .where((n) => n >= 1 && n <= 12)
                  .toList();
              final canDryRun =
                  !p.isProcessing &&
                  (p.targetPath?.trim().isNotEmpty ?? false) &&
                  monthNums.isNotEmpty;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    key: const Key('delete_quarantine_manager_btn'),
                    onPressed: () => QuarantineManagerDialog.show(
                      ctx,
                      extraRoots: (p.targetPath?.trim().isNotEmpty ?? false)
                          ? [
                              QuarantineService().defaultQuarantineRoot(
                                targetDir: p.targetPath,
                              ),
                            ]
                          : const [],
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: ctx.warningColor.withValues(alpha: 0.45),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: Icon(
                      Icons.restore_from_trash_rounded,
                      size: 15,
                      color: ctx.warningColor,
                    ),
                    label: Text(
                      'Quarantine',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ctx.warningColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  V2DryRunActionButton(
                    operationLabel: 'Delete',
                    accentColor: ctx.errorColor,
                    enabled: canDryRun,
                    startDryRunJob: () => RustV2Job.startDelete(
                      targetPath: p.targetPath!,
                      flatEpochRangesMs: buildDeleteEpochRanges([
                        p.selectedYear,
                      ], monthNums),
                      options: dryRunDefaultOptions(),
                    ),
                    onProceed: () => _showDeleteConfirmation(ctx, p),
                  ),
                ],
              );
            },
          ),
          const SizedBox(width: 8),
          const HelpManualButton(topicId: 'delete_files'),
          const SizedBox(width: 4),
          const ThemeToggleButton(),
        ],
      ),
    );
  }

  void _showDeleteConfirmation(
    BuildContext context,
    DeleteFilesProvider provider,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        //         title: Row(
        //           children: [
        //             Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 24),
        //             const SizedBox(width: 8),
        //             const Text('Confirm Deletion'),
        //           ],
        //         ),
        //         content: Column(
        //           mainAxisSize: MainAxisSize.min,
        //           crossAxisAlignment: CrossAxisAlignment.start,
        //           children: [
        //             Text(
        //               'Are you sure you want to delete EVERYTHING inside:',
        //               style: TextStyle(color: context.textSecondary),
        //             ),
        //             const SizedBox(height: 8),
        //             Container(
        //               padding: const EdgeInsets.all(10),
        //               decoration: BoxDecoration(
        //                 color: context.containerBg,
        //                 borderRadius: BorderRadius.circular(8),
        //                 border: Border.all(color: context.border),
        //               ),
        //               child: Text(
        //                 provider.targetPath ?? '',
        //                 style: TextStyle(
        //                   fontWeight: FontWeight.w600,
        //                   color: context.textPrimary,
        //                   fontFamily: 'Consolas',
        //                   fontSize: 13,
        //                 ),
        //               ),
        //             ),
        //             const SizedBox(height: 8),
        //             Text(
        //               'Filter: Files up to Year ${provider.selectedYear} matching months: ${provider.validMonths.join(', ')}',
        //               style: TextStyle(
        //                 fontStyle: FontStyle.italic,
        //                 color: context.textMuted,
        //                 fontSize: 13,
        //               ),
        //             ),
        //             const SizedBox(height: 12),
        //             Container(
        //               padding: const EdgeInsets.all(10),
        //               decoration: BoxDecoration(
        //                 color: AppColors.error.withValues(alpha: 0.1),
        //                 borderRadius: BorderRadius.circular(8),
        //                 border: Border.all(
        //                   color: AppColors.error.withValues(alpha: 0.3),
        //                 ),
        //               ),
        //               child: const Row(
        //                 children: [
        //                   Icon(Icons.warning, color: AppColors.error, size: 18),
        //                   SizedBox(width: 8),
        //                   Text(
        //                     'This action cannot be undone!',
        //                     style: TextStyle(
        //                       color: AppColors.error,
        //                       fontWeight: FontWeight.w600,
        //                       fontSize: 13,
        //                     ),
        //                   ),
        //                 ],
        //               ),
        //             ),
        // Gene - Nov, 22, 2026: Styled Delete confirmation target box as recessed Neumorphic well and used theme-aware errorColor.
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: context.errorColor,
              size: 24,
            ),
            const SizedBox(width: 8),
            const Text('Confirm Deletion'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to delete EVERYTHING inside:',
              style: TextStyle(color: context.textSecondary),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: NeumorphicTheme.recessedDecoration(
                context,
                radius: 10,
              ),
              child: Text(
                provider.targetPath ?? '',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                  fontFamily: 'Consolas',
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Filter: Files up to Year ${provider.selectedYear} matching months: ${provider.validMonths.join(', ')}',
              style: TextStyle(
                fontStyle: FontStyle.italic,
                color: context.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.errorColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: context.errorColor.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning, color: context.errorColor, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'This action cannot be undone!',
                    style: TextStyle(
                      color: context.errorColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              provider.deleteFiles();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );
  }

  void _showAdvancedSettingsDialog(
    BuildContext context,
    DeleteFilesProvider provider,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ChangeNotifierProvider<DeleteFilesProvider>.value(
          value: provider,
          child: Consumer<DeleteFilesProvider>(
            builder: (context, provider, child) {
              //               return AlertDialog(
              //                 title: Row(
              //                   children: [
              //                     Icon(Icons.settings, size: 22, color: AppColors.error),
              // Gene - Nov, 22, 2026: Use theme-aware errorColor in DeleteFilesScreen Advanced Settings dialog.
              return AlertDialog(
                title: Row(
                  children: [
                    Icon(Icons.settings, size: 22, color: context.errorColor),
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
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 100,
                              child: DropdownButtonFormField<int>(
                                initialValue: provider.selectedYear,
                                decoration: const InputDecoration(
                                  labelText: 'Year',
                                ),
                                dropdownColor: context.cardBg,
                                items: provider.availableYears.map((int value) {
                                  return DropdownMenuItem<int>(
                                    value: value,
                                    child: Text(
                                      value.toString(),
                                      style: TextStyle(
                                        color: context.textPrimary,
                                      ),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) provider.setYear(val);
                                },
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Months:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: context.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 6.0,
                                    runSpacing: 4.0,
                                    children: provider.allMonths.map((m) {
                                      final isSelected = provider.validMonths
                                          .contains(m);
                                      return FilterChip(
                                        label: Text(m),
                                        selected: isSelected,
                                        onSelected: (bool selected) {
                                          provider.toggleMonth(m);
                                        },
                                        visualDensity: VisualDensity.compact,
                                      );
                                    }).toList(),
                                  ),
                                ],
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

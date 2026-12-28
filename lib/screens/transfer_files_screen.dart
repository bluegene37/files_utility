import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/transfer_files_provider.dart';
import '../theme/app_theme.dart';
import '../services/global_db_service.dart';
import '../services/local_db_service.dart';
import '../widgets/history_dialog.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/help_shortcut_wrapper.dart';
import '../services/window_service.dart';
// Gene - Dec, 3, 2026: Import reusable server idle schedule row widget.
import '../widgets/server_idle_schedule_row.dart';
// Gene - Dec, 28, 2026: Add v2 dry-run preview and destination disk-free badge.
import '../services/rust_v2_engine.dart';
import '../widgets/throughput_sparkline.dart';
import '../widgets/v2_dry_run_action.dart';

class TransferFilesScreen extends StatelessWidget {
  const TransferFilesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<TransferFilesProvider>(context);
    // Gene - Dec, 2, 2026: Defer window title updates post-frame and skip unchanged titles during build().
    // WindowService().updateTitle(
    //   'Transfer Files',
    //   status: provider.isProcessing ? provider.currentStatus : null,
    // );
    WindowService().scheduleTitleUpdate('Transfer Files');

    return HelpShortcutWrapper(
      topicId: 'transfer_files',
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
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
                            //                                 glowColor: AppColors.accent,
                            //                               ),
                            // Gene - Nov, 22, 2026: Use theme-aware primaryAccent for TransferFilesScreen card rim.
                            child: Container(
                              decoration: AppDecorations.glassCard(
                                context: context,
                                glowColor: context.primaryAccent,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16.0,
                                vertical: 12.0,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Gene - Dec, 2, 2026: Disable Source/Destination path edits and folder pickers while a transfer run is active.
                                  // PathRow(
                                  //   label: 'Source',
                                  //   path: provider.sourcePath,
                                  //   onPick: provider.pickSource,
                                  //   onChanged: provider.setSourcePath,
                                  // ),
                                  // const SizedBox(height: 8),
                                  // PathRow(
                                  //   label: 'Destination',
                                  //   path: provider.destPath,
                                  //   onPick: provider.pickDest,
                                  //   onChanged: provider.setDestPath,
                                  // ),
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
                                      // Gene - Nov, 22, 2026: Replaced hardcoded AppColors.accent and AppColors.cardBorder on Advanced Settings button with theme-aware primaryAccent and border.
                                      OutlinedButton.icon(
                                        onPressed: () =>
                                            _showAdvancedSettingsDialog(
                                              context,
                                              provider,
                                            ),
                                        icon: Icon(
                                          Icons.settings,
                                          size: 16,
                                          color: context.primaryAccent,
                                        ),
                                        label: Text(
                                          'Advanced Settings',
                                          style: TextStyle(
                                            color: context.primaryAccent,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: BorderSide(
                                            color: context.primaryAccent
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
                                      //                                           initialOperation: 'Transfer',
                                      //                                         ),
                                      //                                       ),
                                      //                                     ],
                                      //                                   ),
                                      //                                   if (provider.enableDateRange ||
                                      //                                       provider.enableAgeFilter ||
                                      //                                       provider.excludeSubfolders) ...[
                                      //                                     const SizedBox(height: 8),
                                      //                                     Wrap(
                                      //                                       spacing: 8,
                                      //                                       runSpacing: 4,
                                      //                                       children: [
                                      //                                         if (provider.enableDateRange)
                                      //                                           Container(
                                      //                                             padding: const EdgeInsets.symmetric(
                                      //                                               horizontal: 8,
                                      //                                               vertical: 4,
                                      //                                             ),
                                      //                                             decoration: BoxDecoration(
                                      //                                               color: AppColors.accent
                                      //                                                   .withValues(alpha: 0.12),
                                      //                                               borderRadius:
                                      //                                                   BorderRadius.circular(6),
                                      //                                               border: Border.all(
                                      //                                                 color: AppColors.accent
                                      //                                                     .withValues(alpha: 0.3),
                                      //                                               ),
                                      //                                             ),
                                      //                                             child: Row(
                                      //                                               mainAxisSize: MainAxisSize.min,
                                      //                                               children: [
                                      //                                                 const Icon(
                                      //                                                   Icons.calendar_today,
                                      //                                                   size: 12,
                                      //                                                   color: AppColors.accent,
                                      //                                                 ),
                                      //                                                 const SizedBox(width: 4),
                                      //                                                 Text(
                                      //                                                   'Date: ${DateFormat('dd/MM/yyyy').format(provider.fromDate)} – ${DateFormat('dd/MM/yyyy').format(provider.toDate)}',
                                      //                                                   style: const TextStyle(
                                      //                                                     fontSize: 11,
                                      //                                                     fontWeight:
                                      //                                                         FontWeight.w500,
                                      //                                                     color: AppColors.accent,
                                      //                                                   ),
                                      //                                                 ),
                                      //                                               ],
                                      //                                             ),
                                      //                                           ),
                                      //                                         if (provider.enableAgeFilter)
                                      //                                           Container(
                                      //                                             padding: const EdgeInsets.symmetric(
                                      //                                               horizontal: 8,
                                      //                                               vertical: 4,
                                      //                                             ),
                                      //                                             decoration: BoxDecoration(
                                      //                                               color: AppColors.accent
                                      //                                                   .withValues(alpha: 0.12),
                                      //                                               borderRadius:
                                      //                                                   BorderRadius.circular(6),
                                      //                                               border: Border.all(
                                      //                                                 color: AppColors.accent
                                      //                                                     .withValues(alpha: 0.3),
                                      //                                               ),
                                      //                                             ),
                                      //                                             child: Row(
                                      //                                               mainAxisSize: MainAxisSize.min,
                                      //                                               children: [
                                      //                                                 const Icon(
                                      //                                                   Icons.schedule,
                                      //                                                   size: 12,
                                      //                                                   color: AppColors.accent,
                                      //                                                 ),
                                      //                                                 const SizedBox(width: 4),
                                      //                                                 Text(
                                      //                                                   'Age: > ${provider.ageFilterValue} ${provider.ageFilterUnit}',
                                      //                                                   style: const TextStyle(
                                      //                                                     fontSize: 11,
                                      //                                                     fontWeight:
                                      //                                                         FontWeight.w500,
                                      //                                                     color: AppColors.accent,
                                      //                                                   ),
                                      //                                                 ),
                                      //                                               ],
                                      //                                             ),
                                      //                                           ),
                                      //                                         if (provider.excludeSubfolders)
                                      //                                           Container(
                                      //                                             padding: const EdgeInsets.symmetric(
                                      //                                               horizontal: 8,
                                      //                                               vertical: 4,
                                      //                                             ),
                                      //                                             decoration: BoxDecoration(
                                      //                                               color: AppColors.cardBorder
                                      //                                                   .withValues(alpha: 0.3),
                                      //                                               borderRadius:
                                      //                                                   BorderRadius.circular(6),
                                      //                                             ),
                                      //                                             child: Row(
                                      //                                               mainAxisSize: MainAxisSize.min,
                                      //                                               children: [
                                      //                                                 Icon(
                                      //                                                   Icons.folder,
                                      //                                                   size: 12,
                                      //                                                   color: context.textMuted,
                                      //                                                 ),
                                      //                                                 const SizedBox(width: 4),
                                      //                                                 Text(
                                      //                                                   'Source folder only',
                                      //                                                   style: TextStyle(
                                      //                                                     fontSize: 11,
                                      //                                                     color: context.textMuted,
                                      //                                                   ),
                                      //                                                 ),
                                      //                                               ],
                                      //                                             ),
                                      //                                           ),
                                      //                                       ],
                                      //                                     ),
                                      //                                   ],
                                      // Gene - Nov, 22, 2026: Fixed post-merge filter summary chips to use theme-aware primaryAccent/border and soft Neumorphic pill styling.
                                      StatBadge(
                                        title: 'History',
                                        value: 'View',
                                        color: context.primaryAccent,
                                        icon: Icons.history,
                                        onTap: () => showHistoryDialog(
                                          context,
                                          initialOperation: 'Transfer',
                                        ),
                                      ),
                                    ],
                                  ),
                                  // Gene - Dec, 3, 2026: Show ServerIdleStatusPill in Transfer summary chips when monitoring is on.
                                  // if (provider.enableDateRange ||
                                  //     provider.enableAgeFilter ||
                                  //     provider.excludeSubfolders) ...[
                                  if (provider.enableDateRange ||
                                      provider.enableAgeFilter ||
                                      provider.excludeSubfolders ||
                                      provider.pauseOnServerActivity) ...[
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        if (provider.enableDateRange)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: context.cardBg,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: context.primaryAccent
                                                    .withValues(
                                                      alpha: context.isDarkMode
                                                          ? 0.4
                                                          : 0.35,
                                                    ),
                                              ),
                                              boxShadow:
                                                  NeumorphicTheme.softShadows(
                                                    context,
                                                    distance: 1.5,
                                                    blur: 3.0,
                                                  ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.calendar_today,
                                                  size: 12,
                                                  color: context.primaryAccent,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'Date: ${DateFormat('dd/MM/yyyy').format(provider.fromDate)} – ${DateFormat('dd/MM/yyyy').format(provider.toDate)}',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        context.primaryAccent,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        if (provider.enableAgeFilter)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: context.cardBg,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: context.primaryAccent
                                                    .withValues(
                                                      alpha: context.isDarkMode
                                                          ? 0.4
                                                          : 0.35,
                                                    ),
                                              ),
                                              boxShadow:
                                                  NeumorphicTheme.softShadows(
                                                    context,
                                                    distance: 1.5,
                                                    blur: 3.0,
                                                  ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.schedule,
                                                  size: 12,
                                                  color: context.primaryAccent,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'Age: > ${provider.ageFilterValue} ${provider.ageFilterUnit}',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        context.primaryAccent,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        if (provider.excludeSubfolders)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: context.cardBg,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: context.border,
                                              ),
                                              boxShadow:
                                                  NeumorphicTheme.softShadows(
                                                    context,
                                                    distance: 1.5,
                                                    blur: 3.0,
                                                  ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.folder,
                                                  size: 12,
                                                  color: context.textSecondary,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'Source folder only',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w500,
                                                    color:
                                                        context.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        // Gene - Dec, 3, 2026: Display server activity monitor pill when enabled.
                                        if (provider.pauseOnServerActivity)
                                          ServerIdleStatusPill(
                                            keyPrefix: 'transfer',
                                            idleMinutes:
                                                provider.serverIdleMinutes,
                                            sensitivity: provider
                                                .serverActivitySensitivity,
                                            isPausedForServerActivity: provider
                                                .isPausedForServerActivity,
                                            accentColor: context.primaryAccent,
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
                      const SizedBox(height: 8),

                      // Actions, Status, and Stats
                      Row(
                        children: [
                          if (!provider.isProcessing) ...[
                            ElevatedButton.icon(
                              onPressed:
                                  (provider.sourcePath != null &&
                                      provider.destPath != null)
                                  ? provider.startProcessing
                                  : null,
                              icon: const Icon(Icons.play_arrow, size: 18),
                              label: const Text('Start'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Clear Progress?'),
                                    content: const Text(
                                      'This will reset the resume checkpoint. Are you sure?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(ctx),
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
                              icon: const Icon(Icons.stop, size: 18),
                              label: const Text('Stop'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.error,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          const SizedBox(width: 16),
                          //                           // Status
                          //                           if (provider.isProcessing && !provider.isPaused)
                          //                             Container(
                          //                               width: 14,
                          //                               height: 14,
                          //                               margin: const EdgeInsets.only(right: 8),
                          //                               child: const CircularProgressIndicator(
                          //                                 strokeWidth: 2,
                          //                                 valueColor: AlwaysStoppedAnimation<Color>(
                          //                                   AppColors.accent,
                          //                                 ),
                          //                               ),
                          //                             ),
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
                          //                           StatBadge(
                          //                             title: 'Moved',
                          //                             value: provider.filesMoved.toString(),
                          //                             color: AppColors.success,
                          //                             icon: Icons.check_circle,
                          //                           ),
                          //                           const SizedBox(width: 8),
                          //                           StatBadge(
                          //                             title: 'Errors',
                          //                             value: provider.errors.toString(),
                          //                             color: AppColors.error,
                          //                             icon: Icons.error,
                          //                           ),
                          // Gene - Nov, 22, 2026: Replaced hardcoded spinner and stat badge colors with theme-aware getters.
                          // Status
                          if (provider.isProcessing && !provider.isPaused)
                            Container(
                              width: 14,
                              height: 14,
                              margin: const EdgeInsets.only(right: 8),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  context.primaryAccent,
                                ),
                              ),
                            ),
                          // Gene - Nov, 25, 2026: Wrap transfer status text in Tooltip so live scanning counter and folder name remain readable on hover.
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
                          StatBadge(
                            title: 'Moved',
                            value: provider.filesMoved.toString(),
                            color: context.successColor,
                            icon: Icons.check_circle,
                          ),
                          const SizedBox(width: 8),
                          StatBadge(
                            title: 'Errors',
                            value: provider.errors.toString(),
                            color: context.errorColor,
                            icon: Icons.error,
                          ),
                        ],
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
          Icon(
            Icons.move_to_inbox_rounded,
            color: context.primaryAccent,
            size: 22,
          ),
          const SizedBox(width: 10),
          Text(
            'Transfer Files (${currentProfile.name})',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const Spacer(),
          // Gene - Dec, 28, 2026: Show destination free space badge and one-click Dry Run simulation in Transfer app bar.
          Builder(
            builder: (ctx) {
              final p = Provider.of<TransferFilesProvider>(ctx);
              final canDryRun =
                  !p.isProcessing &&
                  (p.sourcePath?.trim().isNotEmpty ?? false) &&
                  (p.destPath?.trim().isNotEmpty ?? false);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DiskFreeSpaceBadge(path: p.destPath),
                  const SizedBox(width: 8),
                  V2DryRunActionButton(
                    operationLabel: 'Transfer',
                    accentColor: ctx.primaryAccent,
                    enabled: canDryRun,
                    startDryRunJob: () => RustV2Job.startTransfer(
                      sourcePath: p.sourcePath!,
                      destPath: p.destPath!,
                      enableAgeFilter: p.enableAgeFilter,
                      ageThresholdEpochMs: computeAgeThresholdEpochMs(
                        p.ageFilterValue,
                        p.ageFilterUnit,
                      ),
                      enableDateRange: p.enableDateRange,
                      fromInclusiveEpochMs: DateTime(
                        p.fromDate.year,
                        p.fromDate.month,
                        p.fromDate.day,
                      ).millisecondsSinceEpoch,
                      toExclusiveEpochMs: DateTime(
                        p.toDate.year,
                        p.toDate.month,
                        p.toDate.day + 1,
                      ).millisecondsSinceEpoch,
                      excludeSubfolders: p.excludeSubfolders,
                      options: dryRunDefaultOptions(),
                    ),
                    onProceed: p.startProcessing,
                  ),
                ],
              );
            },
          ),
          const SizedBox(width: 8),
          const HelpManualButton(topicId: 'transfer_files'),
          const SizedBox(width: 4),
          const ThemeToggleButton(),
        ],
      ),
    );
  }

  void _showAdvancedSettingsDialog(
    BuildContext context,
    TransferFilesProvider provider,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ChangeNotifierProvider<TransferFilesProvider>.value(
          value: provider,
          child: Consumer<TransferFilesProvider>(
            builder: (context, provider, child) {
              //               return AlertDialog(
              //                 title: Row(
              //                   children: [
              //                     Icon(Icons.settings, size: 22, color: AppColors.accent),
              // Gene - Nov, 22, 2026: Use theme-aware primaryAccent in TransferFilesScreen Advanced Settings dialog title.
              return AlertDialog(
                title: Row(
                  children: [
                    Icon(
                      Icons.settings,
                      size: 22,
                      color: context.primaryAccent,
                    ),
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
                        // ── Scan Options ──
                        _sectionLabel(context, '📁 Scan Options'),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Checkbox(
                                value: provider.excludeSubfolders,
                                onChanged: provider.isProcessing
                                    ? null
                                    : (val) => provider.setExcludeSubfolders(
                                        val ?? false,
                                      ),
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Source folder only',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: context.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                provider.excludeSubfolders
                                    ? 'Only files directly in the source folder will be scanned'
                                    : 'All files including subfolders will be scanned',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.textMuted,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Divider(color: context.border, thickness: 1),
                        const SizedBox(height: 8),
                        // ── File Date Filter ──
                        _sectionLabel(context, '📅 File Date Filter'),
                        const SizedBox(height: 8),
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
                                        : (val) => provider.setEnableDateRange(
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
                                        : (val) => provider.setYesterdayOnly(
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
                        // Age filter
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
                                        : (val) => provider.setEnableAgeFilter(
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
                                items: List.generate(31, (index) => index + 1)
                                    .map((int value) {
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
                                    })
                                    .toList(),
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
                        const SizedBox(height: 12),
                        Divider(color: context.border, thickness: 1),
                        const SizedBox(height: 8),
                        // ── Schedule ──
                        _sectionLabel(context, '⏰ Schedule'),
                        const SizedBox(height: 8),
                        // Run Time row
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
                                          style: const TextStyle(fontSize: 11),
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
                          ),
                        ),
                        // Gene - Dec, 3, 2026: Show server idle gate controls inside Transfer schedule settings.
                        const SizedBox(height: 10),
                        ServerIdleScheduleRow(
                          keyPrefix: 'transfer',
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
                        // When Complete row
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

// Gene - Dec, 28, 2026: Duplicate File Finder screen backed by the native 3-stage Rust SHA-256 scanner and safe quarantine cleanup.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/engine_options.dart';
import '../providers/duplicate_finder_provider.dart';
import '../services/window_service.dart';
import '../theme/app_theme.dart';
import '../widgets/global_activity_dock.dart';
import '../widgets/help_shortcut_wrapper.dart';
import '../widgets/quarantine_manager_dialog.dart';
import '../widgets/theme_toggle_button.dart';

class DuplicateFinderScreen extends StatelessWidget {
  const DuplicateFinderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    WindowService().scheduleTitleUpdate('Duplicate File Finder');
    final provider = context.watch<DuplicateFinderProvider>();
    final dateFmt = DateFormat('yyyy-MM-dd HH:mm');

    return HelpShortcutWrapper(
      topicId: 'count_files',
      child: Scaffold(
        body: Container(
          decoration: AppDecorations.gradientBackground(context),
          child: Column(
            children: [
              _buildAppBar(context, provider),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    children: [
                      _buildConfigCard(context, provider),
                      const SizedBox(height: 12),
                      _buildActionAndStatsBar(context, provider),
                      const SizedBox(height: 12),
                      Expanded(
                        child: _buildResultsPanel(context, provider, dateFmt),
                      ),
                      const GlobalActivityDock(),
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

  Widget _buildAppBar(BuildContext context, DuplicateFinderProvider provider) {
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
            Icons.content_copy_rounded,
            color: context.warningColor,
            size: 24,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Duplicate File Finder (SHA-256)',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => QuarantineManagerDialog.show(
              context,
              extraRoots: provider.roots
                  .map((r) => '$r/.files_utility_quarantine')
                  .toList(),
            ),
            icon: Icon(
              Icons.restore_from_trash_rounded,
              size: 16,
              color: context.warningColor,
            ),
            label: const Text('Quarantine'),
          ),
          const SizedBox(width: 8),
          const HelpManualButton(topicId: 'count_files'),
          const SizedBox(width: 6),
          const ThemeToggleButton(),
        ],
      ),
    );
  }

  Widget _buildConfigCard(
    BuildContext context,
    DuplicateFinderProvider provider,
  ) {
    return Container(
      decoration: AppDecorations.glassCard(
        context: context,
        glowColor: context.warningColor,
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Scan Folders (${provider.roots.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                key: const Key('dup_add_folder_button'),
                onPressed: provider.isBusy ? null : provider.pickAndAddRoot,
                icon: const Icon(Icons.create_new_folder_outlined, size: 16),
                label: const Text('Add Folder'),
              ),
              const Spacer(),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: provider.useQuarantineOnDelete,
                    onChanged: provider.isBusy
                        ? null
                        : provider.setUseQuarantineOnDelete,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Safe Quarantine',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (provider.roots.isEmpty)
            Text(
              'Add one or more folders to scan for byte-identical duplicate files.',
              style: TextStyle(fontSize: 12, color: context.textMuted),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: provider.roots.map((dir) {
                return InputChip(
                  label: Text(dir, style: const TextStyle(fontSize: 12)),
                  onDeleted: provider.isBusy
                      ? null
                      : () => provider.removeRoot(dir),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildActionAndStatsBar(
    BuildContext context,
    DuplicateFinderProvider provider,
  ) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ElevatedButton.icon(
          key: const Key('dup_start_scan_button'),
          onPressed: provider.isBusy || provider.roots.isEmpty
              ? null
              : provider.startScan,
          icon: const Icon(Icons.search_rounded, size: 18),
          label: Text(provider.isScanning ? 'Scanning...' : 'Scan Duplicates'),
        ),
        if (provider.isScanning)
          OutlinedButton.icon(
            onPressed: provider.stop,
            icon: Icon(Icons.stop_rounded, size: 18, color: context.errorColor),
            label: Text('Stop', style: TextStyle(color: context.errorColor)),
          ),
        if (provider.groups.isNotEmpty && !provider.isBusy) ...[
          PopupMenuButton<DuplicateKeepStrategy>(
            tooltip: 'Auto-select duplicates to remove',
            onSelected: provider.applyKeepStrategy,
            itemBuilder: (_) => DuplicateKeepStrategy.values
                .map((s) => PopupMenuItem(value: s, child: Text(s.label)))
                .toList(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(10),
                border: NeumorphicTheme.rimBorder(context),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_fix_high_rounded,
                    size: 16,
                    color: context.primaryAccent,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Auto-Select',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ElevatedButton.icon(
            key: const Key('dup_clean_selected_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.errorColor,
            ),
            onPressed: provider.selectedForRemoval.isEmpty
                ? null
                : provider.removeSelectedDuplicates,
            icon: Icon(
              provider.useQuarantineOnDelete
                  ? Icons.restore_from_trash_rounded
                  : Icons.delete_forever_rounded,
              size: 17,
            ),
            label: Text(
              '${provider.useQuarantineOnDelete ? 'Quarantine' : 'Delete'} '
              '${provider.selectedForRemoval.length} (${formatBytesHuman(provider.selectedBytes)})',
            ),
          ),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(10),
            border: NeumorphicTheme.rimBorder(context),
          ),
          child: Text(
            'Scanned: ${provider.filesScanned}  •  Groups: ${provider.groups.length}  •  Reclaimable: ${formatBytesHuman(provider.reclaimableBytes)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultsPanel(
    BuildContext context,
    DuplicateFinderProvider provider,
    DateFormat dateFmt,
  ) {
    return Container(
      decoration: NeumorphicTheme.recessedDecoration(context, radius: 12),
      padding: const EdgeInsets.all(12),
      child: provider.isScanning
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: context.warningColor),
                  const SizedBox(height: 12),
                  Text(
                    provider.statusText,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary,
                    ),
                  ),
                  if (provider.currentDirName.isNotEmpty)
                    Text(
                      provider.currentDirName,
                      style: TextStyle(fontSize: 12, color: context.textMuted),
                    ),
                ],
              ),
            )
          : provider.groups.isEmpty
          ? Center(
              child: Text(
                provider.lastCleanupMessage ??
                    provider.lastError ??
                    'No duplicate groups to display. Add folders and click Scan Duplicates.',
                style: TextStyle(color: context.textMuted),
              ),
            )
          : ListView.separated(
              itemCount: provider.groups.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final group = provider.groups[idx];
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: NeumorphicTheme.rimBorder(context),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.fingerprint_rounded,
                              size: 16,
                              color: context.warningColor,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${group.files.length} identical files  •  ${formatBytesHuman(group.sizeBytes)} each  •  Save ${formatBytesHuman(group.reclaimableBytes)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: context.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'SHA-256: ${group.sha256.substring(0, group.sha256.length.clamp(0, 12))}...',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: context.textMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (final file in group.files)
                          CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: provider.selectedForRemoval.contains(
                              file.path,
                            ),
                            onChanged: provider.isBusy
                                ? null
                                : (_) => provider.toggleSelection(file.path),
                            title: Text(
                              file.path,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              'Modified: ${dateFmt.format(file.modifiedAt)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

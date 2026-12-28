// Gene - Dec, 28, 2026: Global Cmd+K / Ctrl+K keyboard command palette for quick navigation and workbench actions.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/history_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/copy_files_screen.dart';
import '../screens/count_files_screen.dart';
import '../screens/delete_files_screen.dart';
import '../screens/duplicate_finder_screen.dart';
import '../screens/ftp_files_screen.dart';
import '../screens/history_screen.dart';
import '../screens/pipeline_screen.dart';
import '../screens/transfer_files_screen.dart';
import '../services/audit_export_service.dart';
import '../theme/app_theme.dart';
import '../views/dialogs/user_manual_dialog.dart';
import 'notification_settings_dialog.dart';
import 'quarantine_manager_dialog.dart';

class _CommandEntry {
  final String title;
  final String subtitle;
  final IconData icon;
  final String category;
  final Future<void> Function(BuildContext context) action;

  const _CommandEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.category,
    required this.action,
  });
}

class CommandPaletteDialog extends StatefulWidget {
  const CommandPaletteDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const CommandPaletteDialog(),
    );
  }

  @override
  State<CommandPaletteDialog> createState() => _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends State<CommandPaletteDialog> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  late final List<_CommandEntry> _entries = [
    _CommandEntry(
      title: 'Open Transfer Files',
      subtitle: 'Move files with filters, verification, and conflict rules',
      icon: Icons.move_to_inbox_rounded,
      category: 'Navigate',
      action: (ctx) async {
        await Navigator.of(
          ctx,
        ).push(MaterialPageRoute(builder: (_) => const TransferFilesScreen()));
      },
    ),
    _CommandEntry(
      title: 'Open Copy Files',
      subtitle: 'Mirror single or multiple directory pairs',
      icon: Icons.file_copy_rounded,
      category: 'Navigate',
      action: (ctx) async {
        await Navigator.of(
          ctx,
        ).push(MaterialPageRoute(builder: (_) => const CopyFilesScreen()));
      },
    ),
    _CommandEntry(
      title: 'Open Delete Files',
      subtitle: 'Clean up old files with optional safe quarantine',
      icon: Icons.delete_forever_rounded,
      category: 'Navigate',
      action: (ctx) async {
        await Navigator.of(
          ctx,
        ).push(MaterialPageRoute(builder: (_) => const DeleteFilesScreen()));
      },
    ),
    _CommandEntry(
      title: 'Open Count Files',
      subtitle: 'Audit file counts, storage footprint, and date bounds',
      icon: Icons.analytics_rounded,
      category: 'Navigate',
      action: (ctx) async {
        await Navigator.of(
          ctx,
        ).push(MaterialPageRoute(builder: (_) => const CountFilesScreen()));
      },
    ),
    _CommandEntry(
      title: 'Open FTP / SFTP Upload',
      subtitle: 'Upload files via FTP, FTPS, FTPES, or SFTP',
      icon: Icons.cloud_upload_rounded,
      category: 'Navigate',
      action: (ctx) async {
        await Navigator.of(
          ctx,
        ).push(MaterialPageRoute(builder: (_) => const FtpFilesScreen()));
      },
    ),
    _CommandEntry(
      title: 'Open Multi-Step Pipelines',
      subtitle: 'Build and run chained file automation workflows',
      icon: Icons.account_tree_rounded,
      category: 'Navigate',
      action: (ctx) async {
        await Navigator.of(
          ctx,
        ).push(MaterialPageRoute(builder: (_) => const PipelineScreen()));
      },
    ),
    _CommandEntry(
      title: 'Open Duplicate File Finder',
      subtitle: 'Find byte-identical SHA-256 duplicates and reclaim disk space',
      icon: Icons.content_copy_rounded,
      category: 'Navigate',
      action: (ctx) async {
        await Navigator.of(ctx).push(
          MaterialPageRoute(builder: (_) => const DuplicateFinderScreen()),
        );
      },
    ),
    _CommandEntry(
      title: 'Open History & Analytics',
      subtitle: 'Inspect run metrics and export CSV/JSON audit reports',
      icon: Icons.bar_chart_rounded,
      category: 'Navigate',
      action: (ctx) async {
        await Navigator.of(
          ctx,
        ).push(MaterialPageRoute(builder: (_) => const HistoryScreen()));
      },
    ),
    _CommandEntry(
      title: 'Open Quarantine Manager',
      subtitle: 'Restore or permanently purge quarantined files',
      icon: Icons.restore_from_trash_rounded,
      category: 'Tools',
      action: (ctx) => QuarantineManagerDialog.show(ctx),
    ),
    _CommandEntry(
      title: 'Configure Alerts & Webhooks',
      subtitle: 'Set up desktop alerts and Slack/Teams/Discord webhooks',
      icon: Icons.notifications_active_rounded,
      category: 'Tools',
      action: (ctx) => NotificationSettingsDialog.show(ctx),
    ),
    _CommandEntry(
      title: 'Export History to CSV',
      subtitle: 'Save run audit log as a CSV spreadsheet',
      icon: Icons.table_chart_rounded,
      category: 'Export',
      action: (ctx) async {
        final history = ctx.read<HistoryProvider>();
        await history.refreshHistory();
        await AuditExportService.exportToDisk(
          records: history.records,
          asCsv: true,
        );
      },
    ),
    _CommandEntry(
      title: 'Toggle Light / Dark Theme',
      subtitle: 'Switch between Soft Slate light and dark mode',
      icon: Icons.brightness_6_rounded,
      category: 'Preferences',
      action: (ctx) async {
        ctx.read<ThemeProvider>().toggleTheme();
      },
    ),
    _CommandEntry(
      title: 'Open User Manual (F1)',
      subtitle: 'Browse searchable documentation and shortcuts',
      icon: Icons.menu_book_rounded,
      category: 'Help',
      action: (ctx) => UserManualDialog.show(ctx),
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _entries
        : _entries
              .where(
                (e) =>
                    e.title.toLowerCase().contains(q) ||
                    e.subtitle.toLowerCase().contains(q) ||
                    e.category.toLowerCase().contains(q),
              )
              .toList();

    return Dialog(
      backgroundColor: context.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 560,
        height: 440,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                key: const Key('command_palette_input'),
                controller: _controller,
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (_) {
                  if (filtered.isNotEmpty) {
                    final navContext = Navigator.of(context).context;
                    Navigator.of(context).pop();
                    filtered.first.action(navContext);
                  }
                },
                decoration: InputDecoration(
                  hintText: 'Type a command or screen name...',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: context.primaryAccent,
                  ),
                  suffixText: 'ESC',
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No matching commands.',
                          style: TextStyle(color: context.textMuted),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          color: context.border.withValues(alpha: 0.3),
                        ),
                        itemBuilder: (context, idx) {
                          final item = filtered[idx];
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              item.icon,
                              color: context.primaryAccent,
                              size: 20,
                            ),
                            title: Text(
                              item.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: context.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              item.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: context.textMuted,
                              ),
                            ),
                            trailing: Text(
                              item.category,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: context.textSecondary,
                              ),
                            ),
                            onTap: () {
                              final parentCtx = Navigator.of(context).context;
                              Navigator.of(context).pop();
                              item.action(parentCtx);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

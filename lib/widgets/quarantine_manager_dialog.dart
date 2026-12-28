// Gene - Dec, 28, 2026: Quarantine Manager dialog to inspect, restore, or permanently purge staged Delete runs.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/engine_options.dart';
import '../services/quarantine_service.dart';
import '../theme/app_theme.dart';

class QuarantineManagerDialog extends StatefulWidget {
  final List<String> extraRoots;

  const QuarantineManagerDialog({super.key, this.extraRoots = const []});

  static Future<void> show(
    BuildContext context, {
    List<String> extraRoots = const [],
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => QuarantineManagerDialog(extraRoots: extraRoots),
    );
  }

  @override
  State<QuarantineManagerDialog> createState() =>
      _QuarantineManagerDialogState();
}

class _QuarantineManagerDialogState extends State<QuarantineManagerDialog> {
  List<QuarantineRunSummary> _runs = const [];
  bool _loading = true;
  bool _overwriteOnRestore = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final list = await QuarantineService().listRuns(
      extraRoots: widget.extraRoots,
    );
    if (!mounted) return;
    setState(() {
      _runs = list;
      _loading = false;
    });
  }

  Future<void> _restore(QuarantineRunSummary run) async {
    final res = QuarantineService().restoreRun(
      run.manifestPath,
      overwrite: _overwriteOnRestore,
    );
    if (!mounted) return;
    setState(() {
      _statusMessage =
          'Restored ${res.processed} files (${formatBytesHuman(res.bytesAffected)}), ${res.skipped} skipped, ${res.errors} errors.';
    });
    await _refresh();
  }

  Future<void> _purge(QuarantineRunSummary run) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Purge Quarantined Files?'),
        content: Text(
          'Permanently delete ${run.entryCount} files (${formatBytesHuman(run.totalBytes)}) from quarantine run ${run.runId}? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ctx.errorColor),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Purge Forever'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final res = QuarantineService().purgeRun(run.runDir);
    if (!mounted) return;
    setState(() {
      _statusMessage =
          'Purged ${res.processed} files (${formatBytesHuman(res.bytesAffected)} freed), ${res.errors} errors.';
    });
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('yyyy-MM-dd HH:mm');
    return Dialog(
      backgroundColor: context.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 720,
        height: 500,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.restore_from_trash_rounded,
                    color: context.warningColor,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quarantine Manager',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        Text(
                          'Restore or permanently purge files staged by Safe Delete & Duplicate Cleanup.',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Refresh',
                    onPressed: _refresh,
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Checkbox(
                    value: _overwriteOnRestore,
                    onChanged: (v) =>
                        setState(() => _overwriteOnRestore = v ?? false),
                  ),
                  Text(
                    'Overwrite existing files if original path already exists during restore',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
              if (_statusMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _statusMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.infoColor,
                    ),
                  ),
                ),
              Expanded(
                child: Container(
                  decoration: NeumorphicTheme.recessedDecoration(
                    context,
                    radius: 10,
                  ),
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _runs.isEmpty
                      ? Center(
                          child: Text(
                            'No quarantined runs found.',
                            style: TextStyle(color: context.textMuted),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(10),
                          itemCount: _runs.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: context.border.withValues(alpha: 0.4),
                          ),
                          itemBuilder: (context, idx) {
                            final run = _runs[idx];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${run.runId}  •  ${run.entryCount} files (${formatBytesHuman(run.totalBytes)})',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                            color: context.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${fmt.format(run.createdAt)}  •  ${run.targetRoot}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: context.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    onPressed: () => _restore(run),
                                    icon: Icon(
                                      Icons.restore_rounded,
                                      size: 16,
                                      color: context.successColor,
                                    ),
                                    label: Text(
                                      'Restore',
                                      style: TextStyle(
                                        color: context.successColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    onPressed: () => _purge(run),
                                    icon: Icon(
                                      Icons.delete_forever_rounded,
                                      size: 16,
                                      color: context.errorColor,
                                    ),
                                    label: Text(
                                      'Purge',
                                      style: TextStyle(
                                        color: context.errorColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

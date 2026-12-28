// Gene - Dec, 28, 2026: Modal preview dialog for Dry-Run simulation results before committing changes to disk.
import 'package:flutter/material.dart';

import '../models/engine_options.dart';
import '../services/rust_v2_engine.dart';
import '../theme/app_theme.dart';

class DryRunPreviewDialog extends StatelessWidget {
  final String operationLabel;
  final RustV2Snapshot snapshot;
  final VoidCallback? onProceed;

  const DryRunPreviewDialog({
    super.key,
    required this.operationLabel,
    required this.snapshot,
    this.onProceed,
  });

  static Future<bool?> show(
    BuildContext context, {
    required String operationLabel,
    required RustV2Snapshot snapshot,
    VoidCallback? onProceed,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (_) => DryRunPreviewDialog(
        operationLabel: operationLabel,
        snapshot: snapshot,
        onProceed: onProceed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: context.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 760,
        height: 540,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.preview_rounded,
                    color: context.primaryAccent,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$operationLabel Dry-Run Preview',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        Text(
                          'No files were modified on disk during this simulation.',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  _SummaryPill(
                    label: 'Matched',
                    value: '${snapshot.filesProcessed}',
                    color: context.primaryAccent,
                  ),
                  _SummaryPill(
                    label: 'Total Size',
                    value: formatBytesHuman(snapshot.bytesProcessed),
                    color: context.infoColor,
                  ),
                  _SummaryPill(
                    label: 'Filtered Out',
                    value: '${snapshot.skippedByFilter}',
                    color: context.textSecondary,
                  ),
                  _SummaryPill(
                    label: 'Conflicts',
                    value: '${snapshot.conflictCount}',
                    color: context.warningColor,
                  ),
                  _SummaryPill(
                    label: 'Errors',
                    value: '${snapshot.errors}',
                    color: snapshot.errors > 0
                        ? context.errorColor
                        : context.successColor,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: Container(
                  decoration: NeumorphicTheme.recessedDecoration(
                    context,
                    radius: 10,
                  ),
                  child: snapshot.previewItems.isEmpty
                      ? Center(
                          child: Text(
                            'No matching files found for the current filters.',
                            style: TextStyle(color: context.textMuted),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(10),
                          itemCount: snapshot.previewItems.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: context.border.withValues(alpha: 0.4),
                          ),
                          itemBuilder: (context, idx) {
                            final item = snapshot.previewItems[idx];
                            final isConflict = item.action.contains('conflict');
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          (isConflict
                                                  ? context.warningColor
                                                  : context.primaryAccent)
                                              .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      item.action.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: isConflict
                                            ? context.warningColor
                                            : context.primaryAccent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.src,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: context.textPrimary,
                                          ),
                                        ),
                                        if (item.dest.isNotEmpty)
                                          Text(
                                            '→ ${item.dest}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: context.textMuted,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatBytesHuman(item.sizeBytes),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Close'),
                  ),
                  if (onProceed != null && snapshot.filesProcessed > 0) ...[
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop(true);
                        onProceed!();
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text('Run $operationLabel Now'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: TextStyle(fontSize: 12, color: context.textSecondary),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

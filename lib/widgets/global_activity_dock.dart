// Gene - Dec, 28, 2026: Persistent bottom Global Activity Dock displaying all active operations with quick pause/stop and screen navigation.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/copy_files_provider.dart';
import '../providers/count_files_provider.dart';
import '../providers/delete_files_provider.dart';
import '../providers/duplicate_finder_provider.dart';
import '../providers/ftp_files_provider.dart';
import '../providers/pipeline_provider.dart';
import '../providers/transfer_files_provider.dart';
import '../theme/app_theme.dart';

class _ActiveJobChipData {
  final String label;
  final String detail;
  final Color color;
  final IconData icon;
  final VoidCallback onStop;
  final VoidCallback? onOpen;

  const _ActiveJobChipData({
    required this.label,
    required this.detail,
    required this.color,
    required this.icon,
    required this.onStop,
    this.onOpen,
  });
}

class GlobalActivityDock extends StatelessWidget {
  final void Function(String targetId)? onNavigate;

  const GlobalActivityDock({super.key, this.onNavigate});

  T? _watchOptional<T>(BuildContext context) {
    try {
      return Provider.of<T>(context);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final transfer = _watchOptional<TransferFilesProvider>(context);
    final copy = _watchOptional<CopyFilesProvider>(context);
    final delete = _watchOptional<DeleteFilesProvider>(context);
    final count = _watchOptional<CountFilesProvider>(context);
    final ftp = _watchOptional<FtpFilesProvider>(context);
    final pipeline = _watchOptional<PipelineProvider>(context);
    final dup = _watchOptional<DuplicateFinderProvider>(context);

    final jobs = <_ActiveJobChipData>[];

    if (transfer != null && transfer.isProcessing) {
      jobs.add(
        _ActiveJobChipData(
          label: 'Transfer',
          detail: '${transfer.filesMoved} moved',
          color: context.primaryAccent,
          icon: Icons.move_to_inbox_rounded,
          onStop: transfer.stop,
          onOpen: onNavigate != null ? () => onNavigate!('transfer') : null,
        ),
      );
    }
    if (copy != null && copy.isProcessing) {
      jobs.add(
        _ActiveJobChipData(
          label: 'Copy',
          detail: '${copy.filesCopied} copied',
          color: context.copyAccent,
          icon: Icons.file_copy_rounded,
          onStop: copy.stop,
          onOpen: onNavigate != null ? () => onNavigate!('copy') : null,
        ),
      );
    }
    if (delete != null && delete.isProcessing) {
      jobs.add(
        _ActiveJobChipData(
          label: 'Delete',
          detail: '${delete.deletedCount} removed',
          color: context.errorColor,
          icon: Icons.delete_forever_rounded,
          onStop: delete.stop,
          onOpen: onNavigate != null ? () => onNavigate!('delete') : null,
        ),
      );
    }
    if (count != null && count.isCounting) {
      jobs.add(
        _ActiveJobChipData(
          label: 'Count',
          detail: '${count.totalFiles} files',
          color: context.successColor,
          icon: Icons.analytics_rounded,
          onStop: count.stop,
          onOpen: onNavigate != null ? () => onNavigate!('count') : null,
        ),
      );
    }
    if (ftp != null && ftp.isProcessing) {
      jobs.add(
        _ActiveJobChipData(
          label: 'FTP',
          detail: '${ftp.filesUploaded} uploaded',
          color: context.ftpAccent,
          icon: Icons.cloud_upload_rounded,
          onStop: ftp.stop,
          onOpen: onNavigate != null ? () => onNavigate!('ftp') : null,
        ),
      );
    }
    if (pipeline != null && pipeline.isRunning) {
      jobs.add(
        _ActiveJobChipData(
          label: 'Pipeline',
          detail: pipeline.activePipelineName ?? 'Running',
          color: context.infoColor,
          icon: Icons.account_tree_rounded,
          onStop: pipeline.stop,
          onOpen: onNavigate != null ? () => onNavigate!('pipelines') : null,
        ),
      );
    }
    if (dup != null && dup.isBusy) {
      jobs.add(
        _ActiveJobChipData(
          label: 'Duplicates',
          detail: dup.statusText,
          color: context.warningColor,
          icon: Icons.content_copy_rounded,
          onStop: dup.stop,
          onOpen: onNavigate != null ? () => onNavigate!('duplicates') : null,
        ),
      );
    }

    if (jobs.isEmpty) return const SizedBox.shrink();

    return Semantics(
      label: '${jobs.length} active background jobs',
      child: Container(
        key: const Key('global_activity_dock'),
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: NeumorphicTheme.rimBorder(context),
          boxShadow: NeumorphicTheme.softShadows(
            context,
            distance: 2.5,
            blur: 6.0,
          ),
        ),
        child: Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.primaryAccent,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'ACTIVE JOBS (${jobs.length})',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: context.textMuted,
                  ),
                ),
              ],
            ),
            for (final job in jobs)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: job.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: job.color.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(job.icon, size: 14, color: job.color),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: job.onOpen,
                      child: Text(
                        '${job.label}: ${job.detail}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: job.onStop,
                      borderRadius: BorderRadius.circular(999),
                      child: Tooltip(
                        message: 'Stop ${job.label}',
                        child: Icon(
                          Icons.stop_circle_outlined,
                          size: 16,
                          color: context.errorColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

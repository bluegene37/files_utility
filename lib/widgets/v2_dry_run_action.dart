// Gene - Dec, 28, 2026: Reusable AppBar Dry-Run simulation button backed by native Rust engine_v2 and DryRunPreviewDialog.
import 'package:flutter/material.dart';

import '../models/engine_options.dart';
import '../services/rust_v2_engine.dart';
import '../theme/app_theme.dart';
import 'dry_run_preview_dialog.dart';

class V2DryRunActionButton extends StatefulWidget {
  final String operationLabel;
  final Color accentColor;
  final bool enabled;
  final RustV2Job Function() startDryRunJob;
  final VoidCallback? onProceed;

  const V2DryRunActionButton({
    super.key,
    required this.operationLabel,
    required this.accentColor,
    required this.enabled,
    required this.startDryRunJob,
    this.onProceed,
  });

  @override
  State<V2DryRunActionButton> createState() => _V2DryRunActionButtonState();
}

class _V2DryRunActionButtonState extends State<V2DryRunActionButton> {
  bool _running = false;

  Future<void> _executeDryRun() async {
    if (_running || !widget.enabled) return;
    setState(() => _running = true);

    RustV2Job? job;
    try {
      job = widget.startDryRunJob();
      late RustV2Snapshot finalSnap;
      while (true) {
        final snap = job.poll();
        if (snap.isDone) {
          finalSnap = snap;
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      if (!mounted) return;
      await DryRunPreviewDialog.show(
        context,
        operationLabel: widget.operationLabel,
        snapshot: finalSnap,
        onProceed: widget.onProceed,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dry-run failed: $e'),
          backgroundColor: context.errorColor,
        ),
      );
    } finally {
      job?.dispose();
      if (mounted) {
        setState(() => _running = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: Key('v2_dry_run_${widget.operationLabel.toLowerCase()}_btn'),
      onPressed: (!widget.enabled || _running) ? null : _executeDryRun,
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: widget.accentColor.withValues(alpha: 0.45)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        visualDensity: VisualDensity.compact,
      ),
      icon: _running
          ? SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: widget.accentColor,
              ),
            )
          : Icon(Icons.preview_rounded, size: 15, color: widget.accentColor),
      label: Text(
        _running ? 'Simulating...' : 'Dry Run',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: widget.accentColor,
        ),
      ),
    );
  }
}

List<int> buildDeleteEpochRanges(List<int> years, List<int> months) {
  final ranges = <int>[];
  for (final y in years) {
    for (final m in months) {
      final start = DateTime(y, m, 1).millisecondsSinceEpoch;
      final end = DateTime(y, m + 1, 1).millisecondsSinceEpoch;
      ranges.add(start);
      ranges.add(end);
    }
  }
  return ranges;
}

int computeAgeThresholdEpochMs(int ageValue, String ageUnit) {
  final now = DateTime.now();
  final unit = ageUnit.toLowerCase();
  final DateTime cutoff;
  if (unit.startsWith('year')) {
    cutoff = DateTime(now.year - ageValue, now.month, now.day);
  } else if (unit.startsWith('month')) {
    cutoff = DateTime(now.year, now.month - ageValue, now.day);
  } else {
    cutoff = now.subtract(Duration(days: ageValue));
  }
  return cutoff.millisecondsSinceEpoch;
}

EngineV2Options dryRunDefaultOptions({
  ConflictPolicy conflictPolicy = ConflictPolicy.skip,
  String? quarantineDir,
}) {
  return EngineV2Options(
    dryRun: true,
    conflictPolicy: conflictPolicy,
    quarantineDir: quarantineDir,
  );
}

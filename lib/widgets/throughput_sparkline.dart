// Gene - Dec, 28, 2026: Neumorphic live throughput sparkline chart, byte/ETA strip, and destination free-space badge.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/engine_options.dart';
import '../services/rust_v2_engine.dart';
import '../theme/app_theme.dart';

class ThroughputSparklineStrip extends StatelessWidget {
  final List<double> speedSamplesBytesPerSec;
  final int currentBytesPerSec;
  final int bytesProcessed;
  final int? totalBytes;
  final Duration? eta;
  final Color accentColor;
  final String? destinationPathForSpaceCheck;

  const ThroughputSparklineStrip({
    super.key,
    required this.speedSamplesBytesPerSec,
    required this.currentBytesPerSec,
    required this.bytesProcessed,
    this.totalBytes,
    this.eta,
    required this.accentColor,
    this.destinationPathForSpaceCheck,
  });

  String _formatEta(Duration d) {
    if (d.inHours > 0) {
      return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    }
    if (d.inMinutes > 0) {
      return '${d.inMinutes}m ${d.inSeconds.remainder(60)}s';
    }
    return '${d.inSeconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final freeBytes = destinationPathForSpaceCheck != null
        ? NativeDiskPreflight.getFreeBytes(destinationPathForSpaceCheck!)
        : null;

    return Semantics(
      label:
          'Live throughput ${formatSpeedHuman(currentBytesPerSec)}, processed ${formatBytesHuman(bytesProcessed)}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: NeumorphicTheme.rimBorder(context),
          boxShadow: NeumorphicTheme.softShadows(
            context,
            distance: 2.0,
            blur: 5.0,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 110,
              height: 30,
              child: CustomPaint(
                painter: _SparklinePainter(
                  samples: speedSamplesBytesPerSec,
                  accentColor: accentColor,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                spacing: 16,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _MetricItem(
                    label: 'SPEED',
                    value: formatSpeedHuman(currentBytesPerSec),
                    color: accentColor,
                  ),
                  _MetricItem(
                    label: 'TRANSFERRED',
                    value: totalBytes != null && totalBytes! > 0
                        ? '${formatBytesHuman(bytesProcessed)} / ${formatBytesHuman(totalBytes!)}'
                        : formatBytesHuman(bytesProcessed),
                    color: context.textPrimary,
                  ),
                  if (eta != null)
                    _MetricItem(
                      label: 'ETA',
                      value: _formatEta(eta!),
                      color: context.infoColor,
                    ),
                  if (freeBytes != null)
                    _MetricItem(
                      label: 'DEST FREE',
                      value: formatBytesHuman(freeBytes),
                      color: freeBytes < 1024 * 1024 * 1024
                          ? context.warningColor
                          : context.successColor,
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

class _MetricItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricItem({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: context.textMuted,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: color,
          ),
        ),
      ],
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> samples;
  final Color accentColor;

  _SparklinePainter({required this.samples, required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.length < 2) {
      final baseline = Paint()
        ..color = accentColor.withValues(alpha: 0.25)
        ..strokeWidth = 1.5;
      canvas.drawLine(
        Offset(0, size.height - 4),
        Offset(size.width, size.height - 4),
        baseline,
      );
      return;
    }

    final maxVal = math.max(1.0, samples.reduce(math.max));
    final stepX = size.width / (samples.length - 1);

    final linePath = Path();
    final fillPath = Path();

    for (int i = 0; i < samples.length; i++) {
      final x = i * stepX;
      final norm = (samples[i] / maxVal).clamp(0.0, 1.0);
      final y = size.height - 3 - norm * (size.height - 6);
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accentColor.withValues(alpha: 0.28),
          accentColor.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.samples != samples || oldDelegate.accentColor != accentColor;
}

class DiskFreeSpaceBadge extends StatelessWidget {
  final String? path;

  const DiskFreeSpaceBadge({super.key, required this.path});

  @override
  Widget build(BuildContext context) {
    final target = path?.trim();
    if (target == null || target.isEmpty) return const SizedBox.shrink();
    final free = NativeDiskPreflight.getFreeBytes(target);
    if (free == null) return const SizedBox.shrink();
    final low = free < 1024 * 1024 * 1024;
    final color = low ? context.warningColor : context.successColor;

    return Tooltip(
      message: 'Available free space on destination volume',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.storage_rounded, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              'Free: ${formatBytesHuman(free)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

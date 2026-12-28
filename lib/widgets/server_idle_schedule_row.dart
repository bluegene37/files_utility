// Gene - Dec, 3, 2026: Reusable schedule row for Windows Server incoming-traffic idle gating.
// Gene - Dec, 28, 2026: Remove unused dart:io import after delegating platform check to ServerActivitySampler.
// import 'dart:io';

import 'package:flutter/material.dart';

import '../services/server_activity_monitor.dart';
import '../theme/app_theme.dart';

class ServerIdleScheduleRow extends StatelessWidget {
  final bool enabled;
  final int idleMinutes;
  final ServerActivitySensitivity sensitivity;
  final bool disabled;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<int> onIdleMinutesChanged;
  final ValueChanged<ServerActivitySensitivity> onSensitivityChanged;
  final String keyPrefix;
  final bool? isPlatformSupported;

  static const List<int> presetMinutes = [1, 2, 5, 10, 15, 30];

  const ServerIdleScheduleRow({
    super.key,
    required this.enabled,
    required this.idleMinutes,
    required this.sensitivity,
    required this.disabled,
    required this.onEnabledChanged,
    required this.onIdleMinutesChanged,
    required this.onSensitivityChanged,
    this.keyPrefix = 'server_idle',
    this.isPlatformSupported,
  });

  @override
  Widget build(BuildContext context) {
    // Gene - Dec, 28, 2026: Enable server idle controls on macOS and Linux in addition to Windows.
    // final platformSupported = isPlatformSupported ?? Platform.isWindows;
    final platformSupported =
        isPlatformSupported ?? ServerActivitySampler.isCurrentPlatformSupported;
    final clampedMinutes = idleMinutes.clamp(1, 60);
    final minuteOptions = presetMinutes.contains(clampedMinutes)
        ? presetMinutes
        : ([...presetMinutes, clampedMinutes]..sort());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Gene - Dec, 3, 2026: Use a Switch toggle instead of Checkbox for server activity gating.
                // SizedBox(
                //   width: 24,
                //   height: 24,
                //   child: Checkbox(
                //     key: Key('${keyPrefix}_pause_on_server_activity_checkbox'),
                //     value: enabled,
                //     onChanged: disabled
                //         ? null
                //         : (val) => onEnabledChanged(val ?? false),
                //     visualDensity: VisualDensity.compact,
                //     materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                //   ),
                // ),
                Switch(
                  key: Key('${keyPrefix}_pause_on_server_activity_switch'),
                  value: enabled,
                  onChanged: disabled ? null : onEnabledChanged,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                const SizedBox(width: 8),
                Text(
                  'Pause when server is busy',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
            if (enabled) ...[
              SizedBox(
                key: Key('${keyPrefix}_server_idle_minutes_dropdown'),
                width: 135,
                child: DropdownButtonFormField<int>(
                  key: ValueKey<int>(clampedMinutes),
                  isExpanded: true,
                  initialValue: clampedMinutes,
                  decoration: const InputDecoration(
                    labelText: 'Quiet wait',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  dropdownColor: context.cardBg,
                  items: minuteOptions
                      .map(
                        (mins) => DropdownMenuItem<int>(
                          value: mins,
                          child: Text(
                            '$mins min',
                            style: TextStyle(
                              color: context.textPrimary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: disabled
                      ? null
                      : (val) {
                          if (val != null) onIdleMinutesChanged(val);
                        },
                ),
              ),
              SizedBox(
                key: Key('${keyPrefix}_server_activity_sensitivity_dropdown'),
                width: 135,
                child: DropdownButtonFormField<ServerActivitySensitivity>(
                  key: ValueKey<ServerActivitySensitivity>(sensitivity),
                  isExpanded: true,
                  initialValue: sensitivity,
                  decoration: const InputDecoration(
                    labelText: 'Sensitivity',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  dropdownColor: context.cardBg,
                  items: ServerActivitySensitivity.values
                      .map(
                        (preset) => DropdownMenuItem<ServerActivitySensitivity>(
                          value: preset,
                          child: Text(
                            preset.label,
                            style: TextStyle(
                              color: context.textPrimary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: disabled
                      ? null
                      : (val) {
                          if (val != null) onSensitivityChanged(val);
                        },
                ),
              ),
            ],
          ],
        ),
        if (enabled) ...[
          const SizedBox(height: 6),
          Text(
            platformSupported
                ? 'Waits before starting and pauses mid-run on incoming SMB/IIS traffic; resumes after $clampedMinutes min quiet.'
                : 'Checks Windows Server incoming SMB/IIS traffic (saved in profile; inactive on macOS/Linux).',
            style: TextStyle(
              fontSize: 11.5,
              color: context.textMuted,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ],
    );
  }
}

// Gene - Dec, 3, 2026: Compact main-screen status pill for active server monitoring and busy pauses.
class ServerIdleStatusPill extends StatelessWidget {
  final String keyPrefix;
  final int idleMinutes;
  final ServerActivitySensitivity sensitivity;
  final bool isPausedForServerActivity;
  final Color accentColor;

  const ServerIdleStatusPill({
    super.key,
    required this.keyPrefix,
    required this.idleMinutes,
    required this.sensitivity,
    required this.isPausedForServerActivity,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final clampedMinutes = idleMinutes.clamp(1, 60);
    final Color pillColor = isPausedForServerActivity
        ? context.warningColor
        : accentColor;
    final IconData icon = isPausedForServerActivity
        ? Icons.pause_circle_outline
        : Icons.monitor_heart_outlined;
    final String label = isPausedForServerActivity
        ? 'Server Busy • Wait ${clampedMinutes}m'
        : 'Server Monitor: ${clampedMinutes}m (${sensitivity.label})';

    return Container(
      key: Key('${keyPrefix}_server_idle_status_pill'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isPausedForServerActivity
            ? context.warningColor.withValues(
                alpha: context.isDarkMode ? 0.16 : 0.12,
              )
            : context.cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: pillColor.withValues(alpha: context.isDarkMode ? 0.45 : 0.4),
        ),
        boxShadow: NeumorphicTheme.softShadows(
          context,
          distance: 1.5,
          blur: 3.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: pillColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: pillColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

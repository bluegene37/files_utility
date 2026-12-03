// Gene - Dec, 3, 2026: Reusable schedule row for Windows Server incoming-traffic idle gating.
import 'dart:io';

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
    final platformSupported = isPlatformSupported ?? Platform.isWindows;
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
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    key: Key('${keyPrefix}_pause_on_server_activity_checkbox'),
                    value: enabled,
                    onChanged: disabled
                        ? null
                        : (val) => onEnabledChanged(val ?? false),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: 6),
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

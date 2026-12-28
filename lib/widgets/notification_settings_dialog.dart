// Gene - Dec, 28, 2026: Modal dialog to configure OS desktop notifications and Slack/Teams/Discord/generic HTTP webhooks.
import 'package:flutter/material.dart';

import '../services/global_db_service.dart';
import '../services/local_db_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';

class NotificationSettingsDialog extends StatefulWidget {
  const NotificationSettingsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const NotificationSettingsDialog(),
    );
  }

  @override
  State<NotificationSettingsDialog> createState() =>
      _NotificationSettingsDialogState();
}

class _NotificationSettingsDialogState
    extends State<NotificationSettingsDialog> {
  late bool _desktopEnabled;
  late bool _webhookEnabled;
  late bool _errorsOnly;
  late final TextEditingController _urlController;
  bool _testing = false;
  String? _testStatus;

  @override
  void initState() {
    super.initState();
    final cfg = NotificationService().loadFromLocalDb();
    _desktopEnabled = cfg.desktopEnabled;
    _webhookEnabled = cfg.webhookEnabled;
    _errorsOnly = cfg.notifyOnErrorsOnly;
    _urlController = TextEditingController(text: cfg.webhookUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  NotificationConfig _buildConfig() => NotificationConfig(
    desktopEnabled: _desktopEnabled,
    webhookEnabled: _webhookEnabled,
    notifyOnErrorsOnly: _errorsOnly,
    webhookUrl: _urlController.text.trim(),
  );

  Future<void> _save() async {
    await NotificationService().saveToLocalDb(_buildConfig());
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _sendTest() async {
    setState(() {
      _testing = true;
      _testStatus = null;
    });
    final profileId = LocalDbService().currentProfileId;
    final profile = GlobalDbService().profiles.firstWhere(
      (p) => p.id == profileId,
      orElse: () => GlobalDbService().profiles.first,
    );
    final res = await NotificationService().dispatch(
      JobAlertPayload(
        profileName: profile.name,
        operation: 'Test Alert',
        status: 'Completed',
        filesProcessed: 10,
        bytesProcessed: 1048576,
        errors: 0,
        duration: const Duration(seconds: 1),
        summary: 'Sample notification from Files Utility.',
      ),
      overrideConfig: _buildConfig().copyWith(notifyOnErrorsOnly: false),
    );
    if (!mounted) return;
    setState(() {
      _testing = false;
      final parts = <String>[];
      if (_desktopEnabled) {
        parts.add(res.desktopSent ? 'Desktop sent' : 'Desktop failed');
      }
      if (_webhookEnabled) {
        parts.add(
          res.webhookSent
              ? 'Webhook OK'
              : 'Webhook error: ${res.webhookError ?? 'unknown'}',
        );
      }
      _testStatus = parts.isEmpty
          ? 'Enable at least one alert channel first.'
          : parts.join(' • ');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: context.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 540,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.notifications_active_rounded,
                    color: context.primaryAccent,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Alerts & Webhooks',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('OS Desktop Notifications'),
                subtitle: const Text(
                  'Show native macOS / Windows / Linux banners when runs finish',
                ),
                value: _desktopEnabled,
                onChanged: (v) => setState(() => _desktopEnabled = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('HTTP Webhook Notifications'),
                subtitle: const Text(
                  'Auto-formats for Slack, Microsoft Teams, Discord, or generic JSON POST',
                ),
                value: _webhookEnabled,
                onChanged: (v) => setState(() => _webhookEnabled = v),
              ),
              if (_webhookEnabled) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _urlController,
                  decoration: const InputDecoration(
                    labelText:
                        'Webhook URL (stored encrypted locally, excluded from exports)',
                    hintText: 'https://hooks.slack.com/services/...',
                  ),
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notify on errors only'),
                subtitle: const Text(
                  'Suppress alerts for clean runs with zero errors',
                ),
                value: _errorsOnly,
                onChanged: (v) => setState(() => _errorsOnly = v),
              ),
              if (_testStatus != null) ...[
                const SizedBox(height: 8),
                Text(
                  _testStatus!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.infoColor,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _testing ? null : _sendTest,
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: Text(_testing ? 'Sending...' : 'Send Test Alert'),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _save,
                    child: const Text('Save Settings'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

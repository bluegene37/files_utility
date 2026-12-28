// Gene - Dec, 28, 2026: Native desktop notification and Slack/Teams/Discord/generic HTTP webhook dispatcher.
import 'dart:convert';
import 'dart:io';

import '../models/engine_options.dart';
import 'credential_obfuscator.dart';
import 'local_db_service.dart';

class NotificationConfig {
  final bool desktopEnabled;
  final bool webhookEnabled;
  final bool notifyOnErrorsOnly;
  final String webhookUrl;

  const NotificationConfig({
    this.desktopEnabled = false,
    this.webhookEnabled = false,
    this.notifyOnErrorsOnly = false,
    this.webhookUrl = '',
  });

  bool get hasAnyChannel =>
      desktopEnabled || (webhookEnabled && webhookUrl.trim().isNotEmpty);

  NotificationConfig copyWith({
    bool? desktopEnabled,
    bool? webhookEnabled,
    bool? notifyOnErrorsOnly,
    String? webhookUrl,
  }) {
    return NotificationConfig(
      desktopEnabled: desktopEnabled ?? this.desktopEnabled,
      webhookEnabled: webhookEnabled ?? this.webhookEnabled,
      notifyOnErrorsOnly: notifyOnErrorsOnly ?? this.notifyOnErrorsOnly,
      webhookUrl: webhookUrl ?? this.webhookUrl,
    );
  }
}

class JobAlertPayload {
  final String profileName;
  final String operation;
  final String status;
  final int filesProcessed;
  final int bytesProcessed;
  final int errors;
  final Duration duration;
  final String? summary;

  const JobAlertPayload({
    required this.profileName,
    required this.operation,
    required this.status,
    required this.filesProcessed,
    this.bytesProcessed = 0,
    required this.errors,
    required this.duration,
    this.summary,
  });

  bool get isFailure => errors > 0 || status.toLowerCase().contains('error');

  String get title => 'Files Utility [$profileName] $operation: $status';

  String get body {
    final parts = <String>[
      '$filesProcessed files',
      if (bytesProcessed > 0) formatBytesHuman(bytesProcessed),
      '$errors errors',
      '${duration.inSeconds}s',
    ];
    final extra = summary?.trim();
    if (extra != null && extra.isNotEmpty) {
      return '${parts.join(' • ')}\n$extra';
    }
    return parts.join(' • ');
  }
}

class NotificationDispatchResult {
  final bool desktopSent;
  final bool webhookSent;
  final String? webhookError;

  const NotificationDispatchResult({
    this.desktopSent = false,
    this.webhookSent = false,
    this.webhookError,
  });
}

typedef DesktopCommandRunner =
    Future<ProcessResult> Function(String executable, List<String> args);

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const String _kDesktopEnabled = 'notify_desktop_enabled';
  static const String _kWebhookEnabled = 'notify_webhook_enabled';
  static const String _kErrorsOnly = 'notify_errors_only';
  static const String _kWebhookUrlEnc = 'notify_webhook_url_enc';

  DesktopCommandRunner _commandRunner = (exe, args) => Process.run(exe, args);
  HttpClient Function() _httpClientFactory = () => HttpClient();

  void configureForTesting({
    DesktopCommandRunner? commandRunner,
    HttpClient Function()? httpClientFactory,
  }) {
    _commandRunner = commandRunner ?? (exe, args) => Process.run(exe, args);
    _httpClientFactory = httpClientFactory ?? () => HttpClient();
  }

  NotificationConfig loadFromLocalDb() {
    final db = LocalDbService();
    final rawEnc = db.getString(_kWebhookUrlEnc) ?? '';
    final url = rawEnc.isEmpty
        ? ''
        : CredentialObfuscator.decode(rawEnc, profileId: db.currentProfileId);
    return NotificationConfig(
      desktopEnabled: db.getBool(_kDesktopEnabled) ?? false,
      webhookEnabled: db.getBool(_kWebhookEnabled) ?? false,
      notifyOnErrorsOnly: db.getBool(_kErrorsOnly) ?? false,
      webhookUrl: url,
    );
  }

  Future<void> saveToLocalDb(NotificationConfig config) async {
    final db = LocalDbService();
    await db.setBool(_kDesktopEnabled, config.desktopEnabled);
    await db.setBool(_kWebhookEnabled, config.webhookEnabled);
    await db.setBool(_kErrorsOnly, config.notifyOnErrorsOnly);
    final trimmedUrl = config.webhookUrl.trim();
    if (trimmedUrl.isEmpty) {
      await db.remove(_kWebhookUrlEnc);
    } else {
      final encoded = CredentialObfuscator.encode(
        trimmedUrl,
        profileId: db.currentProfileId,
      );
      await db.setString(_kWebhookUrlEnc, encoded);
    }
  }

  /// Formats a JSON body tailored for Slack, Discord, Microsoft Teams, or generic JSON endpoints.
  static Map<String, dynamic> buildWebhookBody(
    String url,
    JobAlertPayload payload,
  ) {
    final lower = url.toLowerCase();
    final headline = payload.title;
    final details = payload.body;

    if (lower.contains('discord.com/api/webhooks') ||
        lower.contains('discordapp.com/api/webhooks')) {
      return {
        'username': 'Files Utility',
        'content': '**$headline**\n$details',
      };
    }

    if (lower.contains('hooks.slack.com')) {
      return {'text': '*$headline*\n$details'};
    }

    if (lower.contains('webhook.office.com') ||
        lower.contains('logic.azure.com')) {
      return {'title': headline, 'text': details.replaceAll('\n', '<br/>')};
    }

    return {
      'event': 'files_utility.run_finished',
      'title': headline,
      'message': details,
      'profile': payload.profileName,
      'operation': payload.operation,
      'status': payload.status,
      'filesProcessed': payload.filesProcessed,
      'bytesProcessed': payload.bytesProcessed,
      'errors': payload.errors,
      'durationSeconds': payload.duration.inSeconds,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Future<bool> sendDesktopNotification({
    required String title,
    required String body,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST') &&
        _commandRunner == _defaultNoopMarker) {
      return false;
    }
    try {
      if (Platform.isMacOS) {
        final safeTitle = title.replaceAll('\\', '\\\\').replaceAll('"', '\\"');
        final safeBody = body
            .replaceAll('\n', ' - ')
            .replaceAll('\\', '\\\\')
            .replaceAll('"', '\\"');
        final res = await _commandRunner('osascript', [
          '-e',
          'display notification "$safeBody" with title "$safeTitle"',
        ]);
        return res.exitCode == 0;
      }
      if (Platform.isLinux) {
        final res = await _commandRunner('notify-send', [title, body]);
        return res.exitCode == 0;
      }
      if (Platform.isWindows) {
        final safeTitle = title.replaceAll("'", "''");
        final safeBody = body.replaceAll('\n', ' ').replaceAll("'", "''");
        final script =
            "[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] > \$null;"
            "\$xml = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent([Windows.UI.Notifications.ToastTemplateType]::ToastText02);"
            "\$texts = \$xml.GetElementsByTagName('text');"
            "\$texts.Item(0).AppendChild(\$xml.CreateTextNode('$safeTitle')) > \$null;"
            "\$texts.Item(1).AppendChild(\$xml.CreateTextNode('$safeBody')) > \$null;"
            "\$toast = [Windows.UI.Notifications.ToastNotification]::new(\$xml);"
            "[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('Files Utility').Show(\$toast);";
        final res = await _commandRunner('powershell', [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          script,
        ]);
        return res.exitCode == 0;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  static Future<ProcessResult> _defaultNoopMarker(
    String exe,
    List<String> args,
  ) => Process.run(exe, args);

  Future<String?> sendWebhook(String url, JobAlertPayload payload) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return 'Webhook URL is empty';
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      return 'Invalid webhook URL (must start with http:// or https://)';
    }

    final client = _httpClientFactory()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client
          .postUrl(uri)
          .timeout(const Duration(seconds: 10));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(buildWebhookBody(trimmed, payload)));
      final resp = await req.close().timeout(const Duration(seconds: 10));
      await resp.drain<void>();
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return null;
      }
      return 'Webhook HTTP ${resp.statusCode}';
    } catch (e) {
      return CredentialObfuscator.redact(e.toString(), trimmed);
    } finally {
      client.close(force: true);
    }
  }

  Future<NotificationDispatchResult> dispatch(
    JobAlertPayload payload, {
    NotificationConfig? overrideConfig,
  }) async {
    final config = overrideConfig ?? loadFromLocalDb();
    if (!config.hasAnyChannel) {
      return const NotificationDispatchResult();
    }
    if (config.notifyOnErrorsOnly && !payload.isFailure) {
      return const NotificationDispatchResult();
    }

    bool desktopSent = false;
    bool webhookSent = false;
    String? webhookErr;

    if (config.desktopEnabled) {
      desktopSent = await sendDesktopNotification(
        title: payload.title,
        body: payload.body,
      );
    }

    if (config.webhookEnabled && config.webhookUrl.trim().isNotEmpty) {
      webhookErr = await sendWebhook(config.webhookUrl, payload);
      webhookSent = webhookErr == null;
    }

    return NotificationDispatchResult(
      desktopSent: desktopSent,
      webhookSent: webhookSent,
      webhookError: webhookErr,
    );
  }
}

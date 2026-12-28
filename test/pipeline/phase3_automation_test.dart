// Gene - Dec, 28, 2026: Unit and integration tests for Phase 3 pipelines, notifications/webhooks, CSV/JSON audit export, and headless CLI runner.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:files_utility/database/app_database.dart';
import 'package:files_utility/models/app_profile.dart';
import 'package:files_utility/models/pipeline_workflow.dart';
import 'package:files_utility/models/run_record.dart';
import 'package:files_utility/services/app_sqlite_service.dart';
import 'package:files_utility/services/audit_export_service.dart';
import 'package:files_utility/services/global_db_service.dart';
import 'package:files_utility/services/headless_cli_runner.dart';
import 'package:files_utility/services/history_service.dart';
import 'package:files_utility/services/notification_service.dart';
import 'package:files_utility/services/pipeline_runner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    await HistoryService().close();
    await AppSqliteService().close();
    GlobalDbService().resetForTesting();
    tempDir = await Directory.systemTemp.createTemp('fu_phase3_test_');
    AppSqliteService().appDirPath = tempDir.path;
  });

  tearDown(() async {
    NotificationService().configureForTesting();
    await HistoryService().close();
    await AppSqliteService().close();
    GlobalDbService().resetForTesting();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('NotificationService', () {
    test('formats Slack, Discord, Teams, and generic webhook payloads', () {
      const payload = JobAlertPayload(
        profileName: 'ServerA',
        operation: 'Copy',
        status: 'Completed',
        filesProcessed: 120,
        bytesProcessed: 1048576,
        errors: 0,
        duration: Duration(seconds: 14),
      );

      final slack = NotificationService.buildWebhookBody(
        'https://hooks.slack.com/services/T00/B00/XXX',
        payload,
      );
      expect(slack['text'], contains('ServerA'));

      final discord = NotificationService.buildWebhookBody(
        'https://discord.com/api/webhooks/123/abc',
        payload,
      );
      expect(discord['content'], contains('120 files'));

      final teams = NotificationService.buildWebhookBody(
        'https://tenant.webhook.office.com/webhookb2/xyz',
        payload,
      );
      expect(teams['title'], contains('Copy'));

      final generic = NotificationService.buildWebhookBody(
        'https://alerts.example.com/hook',
        payload,
      );
      expect(generic['event'], 'files_utility.run_finished');
      expect(generic['filesProcessed'], 120);
    });

    test(
      'delivers HTTP POST webhook and respects notifyOnErrorsOnly',
      () async {
        final previousOverrides = HttpOverrides.current;
        HttpOverrides.global = null;
        addTearDown(() => HttpOverrides.global = previousOverrides);

        final received = <Map<String, dynamic>>[];
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);
        server.listen((req) async {
          final body = await utf8.decoder.bind(req).join();
          received.add(jsonDecode(body) as Map<String, dynamic>);
          req.response.statusCode = 200;
          await req.response.close();
        });

        final url = 'http://127.0.0.1:${server.port}/webhook';
        final svc = NotificationService();
        svc.configureForTesting(
          commandRunner: (exe, args) async => ProcessResult(0, 0, '', ''),
        );

        // Should skip when notifyOnErrorsOnly is true and run succeeded.
        final skipped = await svc.dispatch(
          const JobAlertPayload(
            profileName: 'P1',
            operation: 'Transfer',
            status: 'Completed',
            filesProcessed: 5,
            errors: 0,
            duration: Duration(seconds: 1),
          ),
          overrideConfig: NotificationConfig(
            desktopEnabled: true,
            webhookEnabled: true,
            notifyOnErrorsOnly: true,
            webhookUrl: url,
          ),
        );
        expect(skipped.webhookSent, isFalse);
        expect(skipped.desktopSent, isFalse);
        expect(received, isEmpty);

        // Should send both desktop and webhook on error.
        final sent = await svc.dispatch(
          const JobAlertPayload(
            profileName: 'P1',
            operation: 'Transfer',
            status: 'Error',
            filesProcessed: 5,
            errors: 2,
            duration: Duration(seconds: 3),
          ),
          overrideConfig: NotificationConfig(
            desktopEnabled: true,
            webhookEnabled: true,
            notifyOnErrorsOnly: true,
            webhookUrl: url,
          ),
        );
        expect(sent.desktopSent, isTrue);
        expect(sent.webhookSent, isTrue);
        expect(sent.webhookError, isNull);
        expect(received, hasLength(1));
        expect(received.first['errors'], 2);
      },
    );
  });

  group('AuditExportService', () {
    test('builds RFC 4180 CSV and JSON summary report', () {
      final records = [
        RunRecord(
          id: 'R001',
          operation: 'Copy',
          startTime: DateTime.utc(2026, 12, 28, 2, 0),
          endTime: DateTime.utc(2026, 12, 28, 2, 1),
          filesProcessed: 15,
          foldersProcessed: 2,
          errors: 0,
          status: 'Completed',
          configSummary: 'Mirror "Daily", verified',
          sourcePath: '/src',
          destPath: '/dst',
          bytesProcessed: 4096,
          avgBytesPerSec: 1024,
        ),
      ];

      final csv = AuditExportService.buildCsv(records);
      expect(csv, contains('RunID,Operation,Status'));
      expect(csv, contains('"Mirror ""Daily"", verified"'));
      expect(csv, contains('4096'));

      final jsonStr = AuditExportService.buildJson(
        records,
        profileName: 'ServerA',
      );
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      expect(decoded['summary']['totalRuns'], 1);
      expect(decoded['summary']['totalBytesProcessed'], 4096);
    });
  });

  group('PipelineRunner', () {
    test(
      'executes real native Count -> Copy -> Duplicates chain and respects stopOnError',
      () async {
        final src = Directory(p.join(tempDir.path, 'src'));
        final dst = Directory(p.join(tempDir.path, 'dst'));
        await src.create(recursive: true);
        await File(p.join(src.path, 'file1.txt')).writeAsString('same-bytes');
        await File(p.join(src.path, 'file2.txt')).writeAsString('same-bytes');

        final wf = PipelineWorkflow(
          id: 'wf-1',
          profileId: 'default',
          name: 'Audit & Mirror',
          steps: [
            PipelineStep(
              id: 's1',
              type: PipelineStepType.count,
              label: 'Count source',
              overrides: {'targetPath': src.path},
            ),
            PipelineStep(
              id: 's2',
              type: PipelineStepType.copy,
              label: 'Copy to dest (SHA-256)',
              overrides: {
                'sourcePath': src.path,
                'destPath': dst.path,
                'verifyMode': 'sha256',
              },
            ),
            PipelineStep(
              id: 's3',
              type: PipelineStepType.duplicates,
              label: 'Scan duplicates in dest',
              overrides: {'targetPath': dst.path},
            ),
            const PipelineStep(
              id: 's4',
              type: PipelineStepType.delete,
              label: 'Disabled cleanup',
              enabled: false,
            ),
          ],
        );

        final summary = await PipelineRunner().run(
          workflow: wf,
          profileName: 'Default',
          profileConfig: const {},
          isCancelled: () => false,
          recordHistory: true,
          sendAlerts: false,
        );

        expect(summary.status, 'Completed');
        expect(summary.totalErrors, 0);
        expect(summary.stepResults, hasLength(4));
        expect(summary.stepResults[0].filesProcessed, 2);
        expect(summary.stepResults[1].filesProcessed, 2);
        expect(summary.stepResults[2].filesProcessed, 2);
        expect(summary.stepResults[3].status, PipelineStepStatus.skipped);
        expect(await File(p.join(dst.path, 'file1.txt')).exists(), isTrue);

        // Verify stopOnError halts remaining steps.
        final failingWf = PipelineWorkflow(
          id: 'wf-fail',
          profileId: 'default',
          name: 'Fail Fast',
          steps: const [
            PipelineStep(
              id: 'f1',
              type: PipelineStepType.copy,
              label: 'Missing paths',
              stopOnError: true,
            ),
            PipelineStep(
              id: 'f2',
              type: PipelineStepType.count,
              label: 'Should not run',
            ),
          ],
        );
        final failSummary = await PipelineRunner().run(
          workflow: failingWf,
          profileName: 'Default',
          profileConfig: const {},
          isCancelled: () => false,
          recordHistory: false,
          sendAlerts: false,
        );
        expect(failSummary.status, 'Error');
        expect(failSummary.stepResults, hasLength(1));
      },
    );
  });

  group('HeadlessCliRunner', () {
    test(
      'runs copy, dry-run, duplicates, saved pipeline, and handles usage errors',
      () async {
        final src = Directory(p.join(tempDir.path, 'cli_src'));
        final dst = Directory(p.join(tempDir.path, 'cli_dst'));
        await src.create(recursive: true);
        await File(p.join(src.path, 'a.txt')).writeAsString('hello-cli');
        await File(p.join(src.path, 'b.txt')).writeAsString('hello-cli');

        // Help / invalid op -> exit codes 0 and 2.
        final helpRes = await HeadlessCliRunner.execute(['--help']);
        expect(helpRes.exitCode, 0);
        final badOp = await HeadlessCliRunner.execute(['--op', 'bogus']);
        expect(badOp.exitCode, 2);

        // Dry-run copy -> does not create destination.
        final dryRes = await HeadlessCliRunner.execute([
          '--op',
          'copy',
          '--source',
          src.path,
          '--dest',
          dst.path,
          '--dry-run',
          '--json',
        ]);
        expect(dryRes.exitCode, 0);
        expect(dryRes.payload['dryRun'], isTrue);
        expect(dryRes.payload['filesProcessed'], 2);
        expect(await dst.exists(), isFalse);

        // Real verified copy -> copies and verifies SHA-256.
        final realRes = await HeadlessCliRunner.execute([
          '--op',
          'copy',
          '--source',
          src.path,
          '--dest',
          dst.path,
          '--verify',
          'sha256',
        ]);
        expect(realRes.exitCode, 0);
        expect(realRes.payload['verifiedFiles'], 2);

        // Duplicate scan via CLI.
        final dupRes = await HeadlessCliRunner.execute([
          '--op',
          'duplicates',
          '--source',
          dst.path,
        ]);
        expect(dupRes.exitCode, 0);
        expect(dupRes.payload['duplicateGroups'], 1);

        // Saved profile + pipeline execution via CLI.
        await AppSqliteService().saveProfile(
          AppProfile(id: 'ops', name: 'Ops Server'),
        );
        await AppSqliteService().savePipelineRow(
          PipelinesCompanion.insert(
            id: 'p-cli',
            profileId: 'ops',
            name: 'Quick Audit',
            description: const Value('Count dest'),
            stepsJson: jsonEncode([
              PipelineStep(
                id: 's1',
                type: PipelineStepType.count,
                label: 'Count dest',
                overrides: {'targetPath': dst.path},
              ).toJson(),
            ]),
          ),
        );
        final pipeRes = await HeadlessCliRunner.execute([
          '--app-dir',
          tempDir.path,
          '--profile',
          'Ops Server',
          '--op',
          'pipeline',
          '--pipeline',
          'Quick Audit',
        ]);
        expect(pipeRes.exitCode, 0);
        expect(pipeRes.payload['totalFiles'], 2);
      },
    );
  });
}

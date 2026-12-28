// Gene - Dec, 28, 2026: Unit tests for Phase 2 upgrades (macOS Keychain / Linux Secret Service, cross-platform server activity monitor, SSH host-key verification, and parallel FTP uploader).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:files_utility/services/credential_obfuscator.dart';
import 'package:files_utility/services/ftp_parallel_uploader.dart';
import 'package:files_utility/services/ftp_transfer_service.dart';
import 'package:files_utility/services/server_activity_monitor.dart';
import 'package:files_utility/services/ssh_host_key_verifier.dart';

class _FakeFtpAdapter implements FtpClientAdapter {
  final Map<String, Map<String, int>> remoteDirs;
  final Set<String> failOnceNames;
  final Set<String> alwaysFailNames;
  String _cwd = '/';
  int connectCalls = 0;

  _FakeFtpAdapter({
    required this.remoteDirs,
    this.failOnceNames = const {},
    this.alwaysFailNames = const {},
  });

  @override
  Future<void> connect() async {
    connectCalls++;
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<String> currentDirectory() async => _cwd;

  @override
  Future<bool> changeDirectory(String remotePath) async {
    _cwd = remotePath;
    return true;
  }

  @override
  Future<bool> ensureRemoteDirectory(String remotePath) async {
    _cwd = remotePath;
    remoteDirs.putIfAbsent(remotePath, () => <String, int>{});
    return true;
  }

  @override
  Future<Map<String, int?>?> listRemoteFileSizes() async {
    return Map<String, int?>.from(remoteDirs[_cwd] ?? const {});
  }

  @override
  Future<int?> getRemoteFileSize(String remoteName) async {
    return remoteDirs[_cwd]?[remoteName];
  }

  @override
  Future<bool> uploadFile(
    File localFile, {
    String? remoteName,
    FtpUploadProgressCallback? onProgress,
  }) async {
    final name = remoteName ?? p.basename(localFile.path);
    if (alwaysFailNames.contains(name)) {
      throw Exception('Simulated permanent error for $name');
    }
    if (failOnceNames.remove(name)) {
      throw Exception('Simulated transient drop for $name');
    }
    final size = await localFile.length();
    onProgress?.call(50.0, size ~/ 2, size);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    onProgress?.call(100.0, size, size);
    remoteDirs.putIfAbsent(_cwd, () => <String, int>{})[name] = size;
    return true;
  }
}

void main() {
  group('CredentialObfuscator cross-platform keyring backends', () {
    tearDown(() {
      CredentialObfuscator.setTestKeyringOverrides();
    });

    test(
      'macOS Keychain adapter round-trips Unicode and enforces profileId binding',
      () {
        final store = <String, String>{};
        CredentialObfuscator.setTestKeyringOverrides(
          platform: 'macos',
          runner: (exe, args, {stdinText}) {
            expect(exe, 'security');
            if (args.first == 'add-generic-password') {
              final acct = args[args.indexOf('-a') + 1];
              final hex = args[args.indexOf('-X') + 1];
              store[acct] = hex;
              return const KeyringCommandResult(exitCode: 0, stdout: '');
            }
            if (args.first == 'find-generic-password') {
              final acct = args[args.indexOf('-a') + 1];
              final val = store[acct];
              return val != null
                  ? KeyringCommandResult(exitCode: 0, stdout: '$val\n')
                  : const KeyringCommandResult(exitCode: 44, stdout: '');
            }
            return const KeyringCommandResult(exitCode: 1, stdout: '');
          },
        );

        final encoded = CredentialObfuscator.encode(
          'kaffee-crème-🔐',
          profileId: 'prof_mac',
        );
        expect(encoded, startsWith('keychain:v1:'));
        expect(
          CredentialObfuscator.decode(encoded, profileId: 'prof_mac'),
          'kaffee-crème-🔐',
        );
        expect(
          CredentialObfuscator.decode(encoded, profileId: 'other_profile'),
          '',
        );
      },
    );

    test(
      'Linux Secret Service adapter round-trips and falls back when keyring fails',
      () {
        final store = <String, String>{};
        CredentialObfuscator.setTestKeyringOverrides(
          platform: 'linux',
          runner: (exe, args, {stdinText}) {
            expect(exe, 'secret-tool');
            if (args.first == 'store') {
              final acct = args[args.indexOf('account') + 1];
              store[acct] = stdinText ?? '';
              return const KeyringCommandResult(exitCode: 0, stdout: '');
            }
            if (args.first == 'lookup') {
              final acct = args[args.indexOf('account') + 1];
              final val = store[acct];
              return val != null
                  ? KeyringCommandResult(exitCode: 0, stdout: '$val\n')
                  : const KeyringCommandResult(exitCode: 1, stdout: '');
            }
            return const KeyringCommandResult(exitCode: 1, stdout: '');
          },
        );

        final encoded = CredentialObfuscator.encode(
          'linux_secret_42!',
          profileId: 'prof_lin',
        );
        expect(encoded, startsWith('secretservice:v1:'));
        expect(
          CredentialObfuscator.decode(encoded, profileId: 'prof_lin'),
          'linux_secret_42!',
        );

        // Simulate missing keyring daemon -> graceful fallback to v1:.
        CredentialObfuscator.setTestKeyringOverrides(
          platform: 'linux',
          runner: (_, _, {stdinText}) =>
              const KeyringCommandResult(exitCode: 1, stdout: ''),
        );
        final fallback = CredentialObfuscator.encode(
          'fallback_secret',
          profileId: 'prof_lin',
        );
        expect(fallback, startsWith('v1:'));
        expect(
          CredentialObfuscator.decode(fallback, profileId: 'prof_lin'),
          'fallback_secret',
        );
      },
    );
  });

  group('Cross-platform ServerActivitySampler parsers and delta samplers', () {
    test('parseLinuxProcNetDev ignores loopback and sums real NICs', () {
      const sample = '''
Inter-|   Receive                                                |  Transmit
 face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
    lo: 9999999   50000    0    0    0     0          0         0  9999999   50000    0    0    0     0       0          0
  eth0: 1000000     500    0    0    0     0          0         0   200000     100    0    0    0     0       0          0
  eth1:  500000     250    0    0    0     0          0         0   100000      50    0    0    0     0       0          0
''';
      final parsed = parseLinuxProcNetDev(sample);
      expect(parsed, isNotNull);
      expect(parsed!.rxBytes, 1500000);
      expect(parsed.rxPackets, 750);
    });

    test(
      'parseMacOsNetstatIbn sums Link rows without double-counting IP aliases',
      () {
        const sample = '''
Name  Mtu   Network       Address            Ipkts Ierrs     Ibytes    Opkts Oerrs     Obytes  Coll
lo0   16384 <Link#1>                         90000     0   99999999    90000     0   99999999     0
en0   1500  <Link#6>      aa:bb:cc:dd:ee:ff   1200     0    2048000      900     0    1024000     0
en0   1500  192.168.1     192.168.1.10        1200     0    2048000      900     0    1024000     0
en1   1500  <Link#7>      11:22:33:44:55:66    300     0     512000      200     0     256000     0
''';
        final parsed = parseMacOsNetstatIbn(sample);
        expect(parsed, isNotNull);
        expect(parsed!.rxBytes, 2560000);
        expect(parsed.rxPackets, 1500);
      },
    );

    test(
      'LinuxServerActivitySampler computes incoming throughput delta accurately',
      () async {
        var readCount = 0;
        var clock = DateTime(2026, 12, 28, 10, 0, 0);
        final sampler = LinuxServerActivitySampler(
          forceSupported: true,
          warmupDelay: Duration.zero,
          nowProvider: () {
            final current = clock;
            clock = clock.add(const Duration(seconds: 2));
            return current;
          },
          readProcNetDev: () async {
            readCount++;
            if (readCount == 1) {
              return '  eth0: 100000 100 0 0 0 0 0 0 0 0\n';
            }
            return '  eth0: 200000 300 0 0 0 0 0 0 0 0\n';
          },
        );

        final result = await sampler.sample();
        expect(result.supported, isTrue);
        expect(result.available, isTrue);
        expect(result.sourceLabel, 'Linux Net');
        expect(result.incomingBytesPerSec, closeTo(50000.0, 1.0));
        expect(result.incomingRequestsPerSec, closeTo(5.0, 0.1));
      },
    );
  });

  group('SshHostKeyVerifier', () {
    test('formats SHA256 fingerprint and enforces pinned keys and TOFU', () {
      final hostKey = Uint8List.fromList(utf8.encode('abc'));
      // SHA-256("abc") base64 without trailing '='
      final fp = SshHostKeyVerifier.formatSha256Fingerprint(hostKey);
      expect(fp, 'SHA256:ungWv48Bz+pBQUDeXa4iI7ADYaOWF3qctBD/YfIAFa0');

      String? discovered;
      expect(
        SshHostKeyVerifier.verify(
          hostKeyBytes: hostKey,
          pinnedFingerprint: null,
          onPinDiscovered: (f) => discovered = f,
        ),
        isTrue,
      );
      expect(discovered, fp);

      // Exact pin succeeds; mismatching key is rejected.
      expect(
        SshHostKeyVerifier.verify(hostKeyBytes: hostKey, pinnedFingerprint: fp),
        isTrue,
      );
      expect(
        SshHostKeyVerifier.verify(
          hostKeyBytes: Uint8List.fromList(utf8.encode('tampered')),
          pinnedFingerprint: fp,
        ),
        isFalse,
      );
    });
  });

  group('FtpParallelUploader', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('fu_ftp_par_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'uploads concurrently, skips existing, retries transient drop, and records permanent failure',
      () async {
        final f1 = File(p.join(tempDir.path, 'a.txt'))
          ..writeAsStringSync('alpha');
        final f2 = File(p.join(tempDir.path, 'b.txt'))
          ..writeAsStringSync('bravo-data');
        final f3 = File(p.join(tempDir.path, 'c.txt'))
          ..writeAsStringSync('charlie');
        final f4 = File(p.join(tempDir.path, 'bad.txt'))
          ..writeAsStringSync('broken');

        final remoteDirs = <String, Map<String, int>>{
          '/upload': {'a.txt': await f1.length()},
        };
        final failOnce = {'b.txt'};
        final progressEvents = <FtpParallelProgress>[];

        final uploader = FtpParallelUploader(
          adapterFactory: () => _FakeFtpAdapter(
            remoteDirs: remoteDirs,
            failOnceNames: failOnce,
            alwaysFailNames: {'bad.txt'},
          ),
          concurrency: 3,
          skipIfExists: true,
          verifySizeAfterUpload: true,
          retryCount: 2,
          isCancelled: () => false,
          onProgress: progressEvents.add,
        );

        final result = await uploader.uploadAll([
          FtpUploadWorkItem(
            localFile: f1,
            remoteDir: '/upload',
            remoteName: 'a.txt',
            sizeBytes: await f1.length(),
          ),
          FtpUploadWorkItem(
            localFile: f2,
            remoteDir: '/upload',
            remoteName: 'b.txt',
            sizeBytes: await f2.length(),
          ),
          FtpUploadWorkItem(
            localFile: f3,
            remoteDir: '/upload',
            remoteName: 'c.txt',
            sizeBytes: await f3.length(),
          ),
          FtpUploadWorkItem(
            localFile: f4,
            remoteDir: '/upload',
            remoteName: 'bad.txt',
            sizeBytes: await f4.length(),
          ),
        ]);

        expect(result.skipped, 1);
        expect(result.uploaded, 2);
        expect(result.failed, 1);
        expect(result.failedItems.length, 1);
        expect(result.failedItems.first.src, f4.path);
        expect(result.failedItems.first.dest, '/upload/bad.txt');
        expect(progressEvents, isNotEmpty);
      },
    );
  });
}

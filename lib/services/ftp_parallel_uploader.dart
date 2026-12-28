// Gene - Dec, 28, 2026: Parallel multi-worker FTP/SFTP uploader with rolling throughput, ETA, throttling, and failed-file tracking.
import 'dart:async';
import 'dart:collection';
import 'dart:io';

import '../models/engine_options.dart';
import 'credential_obfuscator.dart';
import 'ftp_transfer_service.dart';

class FtpUploadWorkItem {
  final File localFile;
  final String remoteDir;
  final String remoteName;
  final int sizeBytes;

  const FtpUploadWorkItem({
    required this.localFile,
    required this.remoteDir,
    required this.remoteName,
    required this.sizeBytes,
  });
}

class FtpParallelProgress {
  final int uploaded;
  final int skipped;
  final int failed;
  final int totalFiles;
  final int bytesUploaded;
  final int totalBytes;
  final int bytesPerSec;
  final Duration? eta;
  final Map<int, String> activeWorkerFiles;

  const FtpParallelProgress({
    required this.uploaded,
    required this.skipped,
    required this.failed,
    required this.totalFiles,
    required this.bytesUploaded,
    required this.totalBytes,
    required this.bytesPerSec,
    required this.eta,
    required this.activeWorkerFiles,
  });
}

class FtpParallelUploadResult {
  final int uploaded;
  final int skipped;
  final int failed;
  final int bytesUploaded;
  final int avgBytesPerSec;
  final List<FailedFileItem> failedItems;

  const FtpParallelUploadResult({
    required this.uploaded,
    required this.skipped,
    required this.failed,
    required this.bytesUploaded,
    required this.avgBytesPerSec,
    required this.failedItems,
  });
}

typedef FtpAdapterFactory = FtpClientAdapter Function();

class FtpParallelUploader {
  final FtpAdapterFactory adapterFactory;
  final int concurrency;
  final bool skipIfExists;
  final bool verifySizeAfterUpload;
  final int retryCount;
  final int maxBytesPerSec;
  final String? secretToRedact;
  final bool Function() isCancelled;
  final Future<bool> Function()? waitIfPaused;
  final void Function(FtpParallelProgress progress)? onProgress;
  final void Function(String line)? onLog;

  FtpParallelUploader({
    required this.adapterFactory,
    this.concurrency = 2,
    this.skipIfExists = true,
    this.verifySizeAfterUpload = true,
    this.retryCount = 2,
    this.maxBytesPerSec = 0,
    this.secretToRedact,
    required this.isCancelled,
    this.waitIfPaused,
    this.onProgress,
    this.onLog,
  });

  Future<FtpParallelUploadResult> uploadAll(
    List<FtpUploadWorkItem> items,
  ) async {
    if (items.isEmpty) {
      return const FtpParallelUploadResult(
        uploaded: 0,
        skipped: 0,
        failed: 0,
        bytesUploaded: 0,
        avgBytesPerSec: 0,
        failedItems: [],
      );
    }

    final workerCount = concurrency.clamp(1, 8).clamp(1, items.length);
    final queue = Queue<FtpUploadWorkItem>.from(items);
    final totalFiles = items.length;
    final totalBytes = items.fold<int>(0, (sum, item) => sum + item.sizeBytes);
    final stopwatch = Stopwatch()..start();

    int uploaded = 0;
    int skipped = 0;
    int failed = 0;
    int completedBytes = 0;
    final inFlightWorkerBytes = <int, int>{};
    final activeWorkerFiles = <int, String>{};
    final failedItems = <FailedFileItem>[];
    final sharedRemoteDirCache = <String, Map<String, int?>>{};

    void emitProgress() {
      if (onProgress == null) return;
      final inFlight = inFlightWorkerBytes.values.fold<int>(0, (a, b) => a + b);
      final bytesSent = completedBytes + inFlight;
      final elapsedSec = stopwatch.elapsedMilliseconds / 1000.0;
      final speed = elapsedSec > 0.05 ? (bytesSent / elapsedSec).round() : 0;
      Duration? eta;
      if (speed > 0 && totalBytes > bytesSent) {
        eta = Duration(seconds: ((totalBytes - bytesSent) / speed).ceil());
      }
      onProgress!(
        FtpParallelProgress(
          uploaded: uploaded,
          skipped: skipped,
          failed: failed,
          totalFiles: totalFiles,
          bytesUploaded: bytesSent,
          totalBytes: totalBytes,
          bytesPerSec: speed,
          eta: eta,
          activeWorkerFiles: Map.unmodifiable(activeWorkerFiles),
        ),
      );
    }

    Future<void> runWorker(int workerId) async {
      FtpClientAdapter? client;
      String? currentRemoteDir;

      Future<void> ensureConnected() async {
        if (client != null) return;
        final c = adapterFactory();
        await c.connect();
        client = c;
        currentRemoteDir = null;
      }

      Future<void> disconnectQuietly() async {
        final c = client;
        client = null;
        currentRemoteDir = null;
        if (c != null) {
          try {
            await c.disconnect();
          } catch (_) {}
        }
      }

      try {
        while (queue.isNotEmpty) {
          if (isCancelled()) break;
          if (waitIfPaused != null) {
            final keepGoing = await waitIfPaused!();
            if (!keepGoing || isCancelled()) break;
          }
          if (queue.isEmpty) break;
          final item = queue.removeFirst();

          activeWorkerFiles[workerId] = item.remoteName;
          inFlightWorkerBytes[workerId] = 0;
          emitProgress();

          bool done = false;
          String lastError = 'Unknown upload error';
          final maxAttempts = retryCount.clamp(0, 5) + 1;

          for (int attempt = 1; attempt <= maxAttempts; attempt++) {
            if (isCancelled()) break;
            try {
              await ensureConnected();
              final activeClient = client!;

              if (currentRemoteDir != item.remoteDir) {
                final dirOk = await activeClient.ensureRemoteDirectory(
                  item.remoteDir,
                );
                if (!dirOk) {
                  throw Exception(
                    'Failed to enter/create remote dir: ${item.remoteDir}',
                  );
                }
                currentRemoteDir = item.remoteDir;
              }

              if (skipIfExists) {
                var listing = sharedRemoteDirCache[item.remoteDir];
                if (listing == null) {
                  listing = await activeClient.listRemoteFileSizes() ?? {};
                  sharedRemoteDirCache[item.remoteDir] = listing;
                }
                final remoteSize = listing[item.remoteName];
                if (remoteSize != null && remoteSize == item.sizeBytes) {
                  skipped++;
                  done = true;
                  onLog?.call(
                    '⏭ [W$workerId] Skipped existing ${item.remoteName}',
                  );
                  break;
                }
              }

              final uploadStart = DateTime.now();
              final ok = await activeClient.uploadFile(
                item.localFile,
                remoteName: item.remoteName,
                onProgress: (percent, sent, total) {
                  inFlightWorkerBytes[workerId] = sent;
                  emitProgress();
                },
              );
              if (!ok) {
                throw Exception('Server rejected upload of ${item.remoteName}');
              }

              if (verifySizeAfterUpload) {
                final remoteSize = await activeClient.getRemoteFileSize(
                  item.remoteName,
                );
                if (remoteSize != null && remoteSize != item.sizeBytes) {
                  throw Exception(
                    'Size mismatch after upload (local ${item.sizeBytes}, remote $remoteSize)',
                  );
                }
              }

              // Coarse inter-file pacing when a bandwidth cap is configured.
              if (maxBytesPerSec > 0 && item.sizeBytes > 0) {
                final perWorkerCap = (maxBytesPerSec / workerCount).clamp(
                  1024,
                  double.infinity,
                );
                final expectedMs = (item.sizeBytes / perWorkerCap * 1000)
                    .round();
                final actualMs = DateTime.now()
                    .difference(uploadStart)
                    .inMilliseconds;
                final sleepMs = expectedMs - actualMs;
                if (sleepMs > 10 && !isCancelled()) {
                  await Future<void>.delayed(Duration(milliseconds: sleepMs));
                }
              }

              sharedRemoteDirCache[item.remoteDir]?[item.remoteName] =
                  item.sizeBytes;
              completedBytes += item.sizeBytes;
              inFlightWorkerBytes[workerId] = 0;
              uploaded++;
              done = true;
              onLog?.call(
                '✓ [W$workerId] Uploaded ${item.remoteName} (${formatBytesHuman(item.sizeBytes)})',
              );
              break;
            } catch (e) {
              lastError = CredentialObfuscator.redact(
                e.toString(),
                secretToRedact,
              );
              inFlightWorkerBytes[workerId] = 0;
              await disconnectQuietly();
              if (attempt < maxAttempts && !isCancelled()) {
                await Future<void>.delayed(
                  Duration(milliseconds: 250 * attempt),
                );
              }
            }
          }

          activeWorkerFiles.remove(workerId);
          inFlightWorkerBytes.remove(workerId);

          if (!done && !isCancelled()) {
            failed++;
            failedItems.add(
              FailedFileItem(
                src: item.localFile.path,
                dest: joinRemotePath(item.remoteDir, item.remoteName),
                reason: lastError,
              ),
            );
            onLog?.call('✗ [W$workerId] Failed ${item.remoteName}: $lastError');
          }

          emitProgress();
        }
      } finally {
        activeWorkerFiles.remove(workerId);
        inFlightWorkerBytes.remove(workerId);
        await disconnectQuietly();
      }
    }

    await Future.wait(List.generate(workerCount, (idx) => runWorker(idx + 1)));

    stopwatch.stop();
    final elapsedSec = stopwatch.elapsedMilliseconds / 1000.0;
    final avgSpeed = elapsedSec > 0.05
        ? (completedBytes / elapsedSec).round()
        : 0;

    return FtpParallelUploadResult(
      uploaded: uploaded,
      skipped: skipped,
      failed: failed,
      bytesUploaded: completedBytes,
      avgBytesPerSec: avgSpeed,
      failedItems: failedItems,
    );
  }
}

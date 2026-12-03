// Gene - Dec, 3, 2026: Unit tests for ServerActivityMonitor, PDH struct layout, sensitivity presets, and ServerIdleGate state transitions.
import 'dart:ffi';

import 'package:files_utility/services/server_activity_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSampler implements ServerActivitySampler {
  @override
  bool isSupported;

  ServerActivitySample nextSample;
  int sampleCallCount = 0;
  int resetCallCount = 0;
  int disposeCallCount = 0;

  _FakeSampler({this.isSupported = true, ServerActivitySample? initialSample})
    : nextSample =
          initialSample ??
          const ServerActivitySample(
            supported: true,
            available: true,
            incomingBytesPerSec: 0,
            incomingRequestsPerSec: 0,
            sourceLabel: 'SMB',
          );

  @override
  Future<ServerActivitySample> sample() async {
    sampleCallCount++;
    return nextSample;
  }

  @override
  void reset() {
    resetCallCount++;
  }

  @override
  void dispose() {
    disposeCallCount++;
  }
}

void main() {
  group('ServerActivitySensitivity', () {
    test('parses stored names and falls back to normal', () {
      expect(
        ServerActivitySensitivity.fromStorage('strict'),
        ServerActivitySensitivity.strict,
      );
      expect(
        ServerActivitySensitivity.fromStorage('NORMAL'),
        ServerActivitySensitivity.normal,
      );
      expect(
        ServerActivitySensitivity.fromStorage('relaxed'),
        ServerActivitySensitivity.relaxed,
      );
      expect(
        ServerActivitySensitivity.fromStorage('unknown'),
        ServerActivitySensitivity.normal,
      );
      expect(
        ServerActivitySensitivity.fromStorage(null),
        ServerActivitySensitivity.normal,
      );
    });
  });

  group('PdhFmtCounterValueDouble FFI layout', () {
    test('matches Win32 64-bit PDH_FMT_COUNTERVALUE size (16 bytes)', () {
      expect(sizeOf<PdhFmtCounterValueDouble>(), 16);
    });
  });

  group('ServerIdleGate', () {
    test('passes through immediately when server is idle', () async {
      final sampler = _FakeSampler();
      final now = DateTime(2026, 12, 3, 19, 0);
      final gate = ServerIdleGate(sampler: sampler, nowProvider: () => now);
      addTearDown(gate.dispose);

      final eval = await gate.evaluate(
        idleMinutes: 5,
        sensitivity: ServerActivitySensitivity.normal,
      );

      expect(eval.shouldPause, isFalse);
      expect(eval.isActivelyBusy, isFalse);
      expect(eval.enteredBusy, isFalse);
      expect(eval.clearedToIdle, isFalse);
      expect(gate.isServerBusy, isFalse);
    });

    test(
      'enters busy on threshold breach, counts down quiet wait, resets on spike, and clears after full cooldown',
      () async {
        final sampler = _FakeSampler();
        var clock = DateTime(2026, 12, 3, 19, 0, 0);
        final gate = ServerIdleGate(sampler: sampler, nowProvider: () => clock);
        addTearDown(gate.dispose);

        // 1) Busy via incoming bytes >= normal threshold (16384 B/s).
        sampler.nextSample = const ServerActivitySample(
          supported: true,
          available: true,
          incomingBytesPerSec: 32768,
          incomingRequestsPerSec: 0.2,
          sourceLabel: 'SMB',
        );
        final busyEval = await gate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.normal,
        );
        expect(busyEval.shouldPause, isTrue);
        expect(busyEval.isActivelyBusy, isTrue);
        expect(busyEval.enteredBusy, isTrue);
        expect(gate.isServerBusy, isTrue);
        expect(
          ServerIdleGate.formatWaitingStatus(busyEval, idleMinutes: 5),
          contains('Server busy (32.0 KB/s, 0.2 req/s (SMB))'),
        );

        // 2) Quiet for 2 minutes -> still waiting on remaining 3m cooldown.
        clock = clock.add(const Duration(minutes: 2));
        sampler.nextSample = const ServerActivitySample(
          supported: true,
          available: true,
          incomingBytesPerSec: 128,
          incomingRequestsPerSec: 0.1,
          sourceLabel: 'SMB',
        );
        final coolingEval = await gate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.normal,
        );
        expect(coolingEval.shouldPause, isTrue);
        expect(coolingEval.isActivelyBusy, isFalse);
        expect(coolingEval.enteredBusy, isFalse);
        expect(coolingEval.remainingCooldown, const Duration(minutes: 3));
        expect(
          ServerIdleGate.formatWaitingStatus(coolingEval, idleMinutes: 5),
          '⏸ Server quiet — resuming in 3m...',
        );

        // 3) Brief request spike (requests/sec >= 2.0) resets the 5m cooldown.
        clock = clock.add(const Duration(minutes: 2));
        sampler.nextSample = const ServerActivitySample(
          supported: true,
          available: true,
          incomingBytesPerSec: 512,
          incomingRequestsPerSec: 3.5,
          sourceLabel: 'SMB + IIS',
        );
        final spikeEval = await gate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.normal,
        );
        expect(spikeEval.shouldPause, isTrue);
        expect(spikeEval.isActivelyBusy, isTrue);
        expect(spikeEval.enteredBusy, isFalse);
        expect(spikeEval.remainingCooldown, const Duration(minutes: 5));

        // 4) Quiet for 4m 30s -> still waiting (30s left).
        clock = clock.add(const Duration(minutes: 4, seconds: 30));
        sampler.nextSample = const ServerActivitySample(
          supported: true,
          available: true,
          incomingBytesPerSec: 0,
          incomingRequestsPerSec: 0,
          sourceLabel: 'SMB',
        );
        final almostEval = await gate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.normal,
        );
        expect(almostEval.shouldPause, isTrue);
        expect(almostEval.remainingCooldown, const Duration(seconds: 30));
        expect(
          ServerIdleGate.formatWaitingStatus(almostEval, idleMinutes: 5),
          '⏸ Server quiet — resuming in 30s...',
        );

        // 5) Reaches full 5m quiet -> clears to idle.
        clock = clock.add(const Duration(seconds: 30));
        final clearEval = await gate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.normal,
        );
        expect(clearEval.shouldPause, isFalse);
        expect(clearEval.clearedToIdle, isTrue);
        expect(gate.isServerBusy, isFalse);
      },
    );

    test(
      'applies strict, normal, and relaxed sensitivity thresholds',
      () async {
        final sampler = _FakeSampler(
          initialSample: const ServerActivitySample(
            supported: true,
            available: true,
            incomingBytesPerSec: 8192,
            incomingRequestsPerSec: 1.0,
            sourceLabel: 'SMB',
          ),
        );
        final now = DateTime(2026, 12, 3, 19, 0);

        final strictGate = ServerIdleGate(
          sampler: sampler,
          nowProvider: () => now,
        );
        expect(
          (await strictGate.evaluate(
            idleMinutes: 5,
            sensitivity: ServerActivitySensitivity.strict,
          )).shouldPause,
          isTrue,
        );

        final normalGate = ServerIdleGate(
          sampler: sampler,
          nowProvider: () => now,
        );
        expect(
          (await normalGate.evaluate(
            idleMinutes: 5,
            sensitivity: ServerActivitySensitivity.normal,
          )).shouldPause,
          isFalse,
        );

        sampler.nextSample = const ServerActivitySample(
          supported: true,
          available: true,
          incomingBytesPerSec: 65536,
          incomingRequestsPerSec: 5.0,
          sourceLabel: 'SMB',
        );
        final relaxedGate = ServerIdleGate(
          sampler: sampler,
          nowProvider: () => now,
        );
        expect(
          (await relaxedGate.evaluate(
            idleMinutes: 5,
            sensitivity: ServerActivitySensitivity.relaxed,
          )).shouldPause,
          isFalse,
        );
      },
    );

    test(
      'fails open on unsupported OS and warns once on unavailable counters',
      () async {
        final unsupportedSampler = _FakeSampler(
          isSupported: false,
          initialSample: const ServerActivitySample.unsupported(),
        );
        final unsupportedGate = ServerIdleGate(sampler: unsupportedSampler);
        final unsupportedEval = await unsupportedGate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.strict,
        );
        expect(unsupportedEval.shouldPause, isFalse);
        expect(unsupportedEval.warningMessage, isNull);

        final brokenSampler = _FakeSampler(
          initialSample: const ServerActivitySample.unavailable(
            'No counters registered',
          ),
        );
        final brokenGate = ServerIdleGate(sampler: brokenSampler);

        final firstErr = await brokenGate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.normal,
        );
        expect(firstErr.shouldPause, isFalse);
        expect(firstErr.warningMessage, contains('No counters registered'));

        final secondErr = await brokenGate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.normal,
        );
        expect(secondErr.shouldPause, isFalse);
        expect(secondErr.warningMessage, isNull);

        // Recovery resets the one-time warning guard for future outages.
        brokenSampler.nextSample = const ServerActivitySample(
          supported: true,
          available: true,
          incomingBytesPerSec: 0,
          incomingRequestsPerSec: 0,
          sourceLabel: 'SMB',
        );
        await brokenGate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.normal,
        );

        brokenSampler.nextSample = const ServerActivitySample.unavailable(
          'Counter handle closed',
        );
        final thirdErr = await brokenGate.evaluate(
          idleMinutes: 5,
          sensitivity: ServerActivitySensitivity.normal,
        );
        expect(thirdErr.warningMessage, contains('Counter handle closed'));

        brokenGate.reset();
        expect(brokenSampler.resetCallCount, 1);
        brokenGate.dispose();
        expect(brokenSampler.disposeCallCount, 1);
      },
    );

    test(
      'formatting helpers format B/s, KB/s, MB/s, and durations cleanly',
      () {
        expect(
          ServerIdleGate.formatActivity(
            const ServerActivitySample(
              supported: true,
              available: true,
              incomingBytesPerSec: 512,
              incomingRequestsPerSec: 0,
              sourceLabel: '',
            ),
          ),
          '512 B/s, 0.0 req/s',
        );
        expect(
          ServerIdleGate.formatActivity(
            const ServerActivitySample(
              supported: true,
              available: true,
              incomingBytesPerSec: 150 * 1024,
              incomingRequestsPerSec: 4.25,
              sourceLabel: 'IIS',
            ),
          ),
          '150 KB/s, 4.3 req/s (IIS)',
        );
        expect(
          ServerIdleGate.formatActivity(
            const ServerActivitySample(
              supported: true,
              available: true,
              incomingBytesPerSec: 2.5 * 1024 * 1024,
              incomingRequestsPerSec: 12,
              sourceLabel: 'SMB + IIS',
            ),
          ),
          '2.5 MB/s, 12.0 req/s (SMB + IIS)',
        );
        expect(ServerIdleGate.formatRemaining(Duration.zero), '0s');
        expect(
          ServerIdleGate.formatRemaining(
            const Duration(minutes: 4, seconds: 12),
          ),
          '4m 12s',
        );
        expect(
          ServerIdleGate.formatRemaining(const Duration(minutes: 5)),
          '5m',
        );
      },
    );
  });
}

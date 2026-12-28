// Gene - Dec, 3, 2026: Monitor Windows Server incoming SMB/IIS activity via PDH counters.
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

enum ServerActivitySensitivity {
  strict('High', bytesPerSecThreshold: 4096.0, requestsPerSecThreshold: 0.5),
  normal('Normal', bytesPerSecThreshold: 16384.0, requestsPerSecThreshold: 2.0),
  relaxed('Low', bytesPerSecThreshold: 131072.0, requestsPerSecThreshold: 10.0);

  final String label;
  final double bytesPerSecThreshold;
  final double requestsPerSecThreshold;

  const ServerActivitySensitivity(
    this.label, {
    required this.bytesPerSecThreshold,
    required this.requestsPerSecThreshold,
  });

  static ServerActivitySensitivity fromStorage(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return ServerActivitySensitivity.normal;
    }
    final normalized = raw.trim().toLowerCase();
    for (final value in ServerActivitySensitivity.values) {
      if (value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return ServerActivitySensitivity.normal;
  }
}

class ServerActivitySample {
  final bool supported;
  final bool available;
  final double incomingBytesPerSec;
  final double incomingRequestsPerSec;
  final String sourceLabel;
  final String? errorMessage;

  const ServerActivitySample({
    required this.supported,
    required this.available,
    required this.incomingBytesPerSec,
    required this.incomingRequestsPerSec,
    required this.sourceLabel,
    this.errorMessage,
  });

  const ServerActivitySample.unsupported()
    : supported = false,
      available = false,
      incomingBytesPerSec = 0,
      incomingRequestsPerSec = 0,
      sourceLabel = '',
      errorMessage = null;

  const ServerActivitySample.unavailable(String error)
    : supported = true,
      available = false,
      incomingBytesPerSec = 0,
      incomingRequestsPerSec = 0,
      sourceLabel = '',
      errorMessage = error;
}

abstract class ServerActivitySampler {
  bool get isSupported;
  Future<ServerActivitySample> sample();
  void reset();
  void dispose();

  // Gene - Dec, 28, 2026: Select native activity sampler across Windows, macOS, and Linux.
  static bool get isCurrentPlatformSupported =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  static ServerActivitySampler platformDefault() {
    if (Platform.isWindows) return WindowsPdhServerActivitySampler();
    if (Platform.isMacOS) return MacOsServerActivitySampler();
    if (Platform.isLinux) return LinuxServerActivitySampler();
    return WindowsPdhServerActivitySampler();
  }
}

// Gene - Dec, 28, 2026: Cross-platform network traffic delta counters for Linux (/proc/net/dev) and macOS (netstat -ibn).
class NetworkRxCounters {
  final int rxBytes;
  final int rxPackets;

  const NetworkRxCounters({required this.rxBytes, required this.rxPackets});
}

NetworkRxCounters? parseLinuxProcNetDev(String content) {
  int totalBytes = 0;
  int totalPackets = 0;
  bool foundAny = false;

  for (final rawLine in content.split('\n')) {
    final colonIdx = rawLine.indexOf(':');
    if (colonIdx <= 0) continue;
    final iface = rawLine.substring(0, colonIdx).trim();
    if (iface.isEmpty || iface == 'lo') continue;
    final fields = rawLine.substring(colonIdx + 1).trim().split(RegExp(r'\s+'));
    if (fields.length < 2) continue;
    final rxBytes = int.tryParse(fields[0]);
    final rxPackets = int.tryParse(fields[1]);
    if (rxBytes == null || rxPackets == null) continue;
    totalBytes += rxBytes;
    totalPackets += rxPackets;
    foundAny = true;
  }

  if (!foundAny) return null;
  return NetworkRxCounters(rxBytes: totalBytes, rxPackets: totalPackets);
}

NetworkRxCounters? parseMacOsNetstatIbn(String output) {
  int totalBytes = 0;
  int totalPackets = 0;
  final seenLinks = <String>{};
  int? ipktsCol;
  int? ibytesCol;

  for (final rawLine in output.split('\n')) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) continue;
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.first == 'Name') {
      ipktsCol = parts.indexOf('Ipkts');
      ibytesCol = parts.indexOf('Ibytes');
      continue;
    }
    if (parts.length < 7) continue;
    final iface = parts[0];
    if (iface.startsWith('lo')) continue;

    // Only count hardware Link rows (`<Link#N>`) once per interface to avoid double-counting IPv4/IPv6 aliases.
    final linkIdx = parts.indexWhere((t) => t.startsWith('<Link#'));
    if (linkIdx < 0) continue;
    final key = '$iface:${parts[linkIdx]}';
    if (!seenLinks.add(key)) continue;

    // Columns after `<Link#N>`: optional MAC address before Ipkts/Ierrs/Ibytes.
    // Standard macOS `netstat -ibn` columns: Name Mtu Network [Address] Ipkts Ierrs Ibytes Opkts Oerrs Obytes Coll
    // When Address is absent (e.g. utun/gif), shift left by 1 relative to header.
    final hasAddressCol =
        parts.length >= 10 &&
        int.tryParse(parts[linkIdx + 1]) == null &&
        parts[linkIdx + 1].contains(':');
    final int pktIndex;
    final int byteIndex;
    if (ipktsCol != null && ibytesCol != null && parts.length >= 10) {
      final shift = hasAddressCol ? 0 : -1;
      pktIndex = (ipktsCol + shift).clamp(0, parts.length - 1);
      byteIndex = (ibytesCol + shift).clamp(0, parts.length - 1);
    } else {
      pktIndex = hasAddressCol ? linkIdx + 2 : linkIdx + 1;
      byteIndex = pktIndex + 2;
    }

    if (byteIndex >= parts.length) continue;
    final pkts = int.tryParse(parts[pktIndex]);
    final bytes = int.tryParse(parts[byteIndex]);
    if (pkts == null || bytes == null) continue;
    totalPackets += pkts;
    totalBytes += bytes;
  }

  if (seenLinks.isEmpty) return null;
  return NetworkRxCounters(rxBytes: totalBytes, rxPackets: totalPackets);
}

class _DeltaNetworkSampler implements ServerActivitySampler {
  final String _sourceLabel;
  final bool Function() _platformCheck;
  final Future<NetworkRxCounters?> Function() _readCounters;
  final Duration _warmupDelay;
  final DateTime Function() _nowProvider;

  NetworkRxCounters? _prevCounters;
  DateTime? _prevTime;
  bool _disposed = false;
  int _generation = 0;

  _DeltaNetworkSampler({
    required String sourceLabel,
    required bool Function() platformCheck,
    required Future<NetworkRxCounters?> Function() readCounters,
    Duration warmupDelay = const Duration(milliseconds: 500),
    DateTime Function()? nowProvider,
  }) : _sourceLabel = sourceLabel,
       _platformCheck = platformCheck,
       _readCounters = readCounters,
       _warmupDelay = warmupDelay,
       _nowProvider = nowProvider ?? DateTime.now;

  @override
  bool get isSupported => _platformCheck();

  @override
  Future<ServerActivitySample> sample() async {
    if (!isSupported) return const ServerActivitySample.unsupported();
    if (_disposed) {
      return const ServerActivitySample.unavailable(
        'Activity monitor is disposed.',
      );
    }

    final gen = _generation;
    if (_prevCounters == null || _prevTime == null) {
      final first = await _readCounters();
      if (first == null) {
        return ServerActivitySample.unavailable(
          'Failed to read $_sourceLabel counters.',
        );
      }
      _prevCounters = first;
      _prevTime = _nowProvider();
      if (_warmupDelay > Duration.zero) {
        await Future<void>.delayed(_warmupDelay);
      }
      if (_disposed || _generation != gen) {
        return const ServerActivitySample.unavailable(
          'Activity sampler reset during warmup.',
        );
      }
    }

    final next = await _readCounters();
    final now = _nowProvider();
    if (next == null) {
      reset();
      return ServerActivitySample.unavailable(
        'Failed to read $_sourceLabel counters.',
      );
    }

    final prev = _prevCounters!;
    final elapsedSec = now.difference(_prevTime!).inMicroseconds / 1000000.0;
    _prevCounters = next;
    _prevTime = now;

    if (elapsedSec <= 0.001) {
      return ServerActivitySample(
        supported: true,
        available: true,
        incomingBytesPerSec: 0,
        incomingRequestsPerSec: 0,
        sourceLabel: _sourceLabel,
      );
    }

    final deltaBytes = (next.rxBytes - prev.rxBytes).clamp(0, 1 << 60);
    final deltaPackets = (next.rxPackets - prev.rxPackets).clamp(0, 1 << 60);
    // Approximate incoming request bursts from packet rate scaled conservatively.
    final bytesPerSec = deltaBytes / elapsedSec;
    final reqsPerSec = (deltaPackets / elapsedSec) / 20.0;

    return ServerActivitySample(
      supported: true,
      available: true,
      incomingBytesPerSec: bytesPerSec,
      incomingRequestsPerSec: reqsPerSec,
      sourceLabel: _sourceLabel,
    );
  }

  @override
  void reset() {
    _generation++;
    _prevCounters = null;
    _prevTime = null;
  }

  @override
  void dispose() {
    _disposed = true;
    reset();
  }
}

class LinuxServerActivitySampler extends _DeltaNetworkSampler {
  LinuxServerActivitySampler({
    Future<String?> Function()? readProcNetDev,
    super.warmupDelay,
    super.nowProvider,
    bool forceSupported = false,
  }) : super(
         sourceLabel: 'Linux Net',
         platformCheck: () => forceSupported || Platform.isLinux,
         readCounters: () async {
           try {
             final raw = readProcNetDev != null
                 ? await readProcNetDev()
                 : await File('/proc/net/dev').readAsString();
             if (raw == null) return null;
             return parseLinuxProcNetDev(raw);
           } catch (_) {
             return null;
           }
         },
       );
}

class MacOsServerActivitySampler extends _DeltaNetworkSampler {
  MacOsServerActivitySampler({
    Future<String?> Function()? runNetstat,
    super.warmupDelay,
    super.nowProvider,
    bool forceSupported = false,
  }) : super(
         sourceLabel: 'macOS Net',
         platformCheck: () => forceSupported || Platform.isMacOS,
         readCounters: () async {
           try {
             final raw = runNetstat != null
                 ? await runNetstat()
                 : (await Process.run('netstat', ['-ibn'])).stdout.toString();
             if (raw == null) return null;
             return parseMacOsNetstatIbn(raw);
           } catch (_) {
             return null;
           }
         },
       );
}

// Mirrors Win32 PDH_FMT_COUNTERVALUE with natural 8-byte alignment for the union.
final class PdhFmtCounterValueDouble extends Struct {
  @Uint32()
  external int cStatus;

  @Double()
  external double doubleValue;
}

typedef _PdhOpenQueryNative =
    Int32 Function(Pointer<Utf16>, IntPtr, Pointer<Pointer<Void>>);
typedef _PdhOpenQueryDart =
    int Function(Pointer<Utf16>, int, Pointer<Pointer<Void>>);

typedef _PdhAddEnglishCounterNative =
    Int32 Function(
      Pointer<Void>,
      Pointer<Utf16>,
      IntPtr,
      Pointer<Pointer<Void>>,
    );
typedef _PdhAddEnglishCounterDart =
    int Function(Pointer<Void>, Pointer<Utf16>, int, Pointer<Pointer<Void>>);

typedef _PdhCollectQueryDataNative = Int32 Function(Pointer<Void>);
typedef _PdhCollectQueryDataDart = int Function(Pointer<Void>);

typedef _PdhGetFormattedCounterValueNative =
    Int32 Function(
      Pointer<Void>,
      Uint32,
      Pointer<Uint32>,
      Pointer<PdhFmtCounterValueDouble>,
    );
typedef _PdhGetFormattedCounterValueDart =
    int Function(
      Pointer<Void>,
      int,
      Pointer<Uint32>,
      Pointer<PdhFmtCounterValueDouble>,
    );

typedef _PdhCloseQueryNative = Int32 Function(Pointer<Void>);
typedef _PdhCloseQueryDart = int Function(Pointer<Void>);

class _PdhBindings {
  final _PdhOpenQueryDart openQuery;
  final _PdhAddEnglishCounterDart addEnglishCounter;
  final _PdhCollectQueryDataDart collectQueryData;
  final _PdhGetFormattedCounterValueDart getFormattedCounterValue;
  final _PdhCloseQueryDart closeQuery;

  _PdhBindings(DynamicLibrary lib)
    : openQuery = lib.lookupFunction<_PdhOpenQueryNative, _PdhOpenQueryDart>(
        'PdhOpenQueryW',
      ),
      addEnglishCounter = lib
          .lookupFunction<
            _PdhAddEnglishCounterNative,
            _PdhAddEnglishCounterDart
          >('PdhAddEnglishCounterW'),
      collectQueryData = lib
          .lookupFunction<_PdhCollectQueryDataNative, _PdhCollectQueryDataDart>(
            'PdhCollectQueryData',
          ),
      getFormattedCounterValue = lib
          .lookupFunction<
            _PdhGetFormattedCounterValueNative,
            _PdhGetFormattedCounterValueDart
          >('PdhGetFormattedCounterValue'),
      closeQuery = lib.lookupFunction<_PdhCloseQueryNative, _PdhCloseQueryDart>(
        'PdhCloseQuery',
      );
}

class WindowsPdhServerActivitySampler implements ServerActivitySampler {
  static const int _pdhSuccess = 0;
  static const int _pdhFmtDouble = 0x00000200;
  static const int _pdhFmtNoCap100 = 0x00008000;
  static const int _pdhCstatusValidData = 0;
  static const int _pdhCstatusNewData = 1;

  static const List<List<String>> _smbByteCounterGroups = [
    [r'\SMB Server\Read Bytes/sec', r'\SMB Server\Write Bytes/sec'],
    [r'\SMB Server Shares(_Total)\Data Bytes/sec'],
    [r'\Server\Bytes Total/sec'],
  ];

  static const List<List<String>> _smbRequestCounterGroups = [
    [r'\SMB Server\Read Requests/sec', r'\SMB Server\Write Requests/sec'],
    [r'\SMB Server Shares(_Total)\Data Requests/sec'],
  ];

  static const String _iisBytesCounter =
      r'\Web Service(_Total)\Bytes Total/sec';
  static const String _iisRequestsCounter =
      r'\Web Service(_Total)\Total Method Requests/sec';

  final Duration _warmupDelay;
  _PdhBindings? _bindings;
  Pointer<Void>? _queryHandle;
  final List<Pointer<Void>> _bytesCounters = [];
  final List<Pointer<Void>> _requestsCounters = [];
  String _sourceLabel = '';
  bool _hasBaseline = false;
  bool _disposed = false;
  int _generation = 0;
  Future<ServerActivitySample>? _inFlightSample;

  WindowsPdhServerActivitySampler({
    Duration warmupDelay = const Duration(seconds: 1),
  }) : _warmupDelay = warmupDelay;

  @override
  bool get isSupported => Platform.isWindows;

  @override
  Future<ServerActivitySample> sample() {
    if (!isSupported) {
      return Future.value(const ServerActivitySample.unsupported());
    }
    if (_disposed) {
      return Future.value(
        const ServerActivitySample.unavailable('Activity monitor is disposed.'),
      );
    }
    return _inFlightSample ??= _sampleInternal().whenComplete(
      () => _inFlightSample = null,
    );
  }

  Future<ServerActivitySample> _sampleInternal() async {
    final gen = _generation;

    final ensureError = _ensureInitialized();
    if (ensureError != null) {
      return ServerActivitySample.unavailable(ensureError);
    }

    final bindings = _bindings!;
    final query = _queryHandle!;

    if (!_hasBaseline) {
      final firstStatus = bindings.collectQueryData(query);
      if (firstStatus != _pdhSuccess) {
        reset();
        return ServerActivitySample.unavailable(
          'PdhCollectQueryData baseline failed (0x${firstStatus.toRadixString(16)}).',
        );
      }

      if (_warmupDelay > Duration.zero) {
        await Future<void>.delayed(_warmupDelay);
      }
      // if (_disposed || _generation != gen || _queryHandle == null) {
      //   return const ServerActivitySample(
      //     supported: true,
      //     available: true,
      //     incomingBytesPerSec: 0,
      //     incomingRequestsPerSec: 0,
      //     sourceLabel: '',
      //   );
      // }
      // Gene - Dec, 20, 2026: Report unavailable if reset/disposed during warmup instead of a fake 0 B/s idle reading.
      if (_disposed || _generation != gen || _queryHandle == null) {
        return const ServerActivitySample.unavailable(
          'PDH sampler reset during warmup.',
        );
      }
      _hasBaseline = true;
    }

    final activeQuery = _queryHandle;
    if (activeQuery == null || activeQuery == nullptr) {
      return const ServerActivitySample.unavailable(
        'PDH query handle is not open.',
      );
    }

    final collectStatus = bindings.collectQueryData(activeQuery);
    if (collectStatus != _pdhSuccess) {
      reset();
      return ServerActivitySample.unavailable(
        'PdhCollectQueryData failed (0x${collectStatus.toRadixString(16)}).',
      );
    }

    final bytesPerSec = _readCounterSum(bindings, _bytesCounters);
    final requestsPerSec = _readCounterSum(bindings, _requestsCounters);

    return ServerActivitySample(
      supported: true,
      available: true,
      incomingBytesPerSec: bytesPerSec,
      incomingRequestsPerSec: requestsPerSec,
      sourceLabel: _sourceLabel,
    );
  }

  String? _ensureInitialized() {
    if (_queryHandle != null && _queryHandle != nullptr) {
      return null;
    }

    try {
      _bindings ??= _PdhBindings(DynamicLibrary.open('pdh.dll'));
    } catch (e) {
      return 'Failed to load pdh.dll: $e';
    }

    final bindings = _bindings!;
    final queryOut = calloc<Pointer<Void>>();
    try {
      final openStatus = bindings.openQuery(nullptr, 0, queryOut);
      if (openStatus != _pdhSuccess || queryOut.value == nullptr) {
        return 'PdhOpenQueryW failed (0x${openStatus.toRadixString(16)}).';
      }
      _queryHandle = queryOut.value;
    } finally {
      calloc.free(queryOut);
    }

    final query = _queryHandle!;
    bool hasSmb = false;
    bool hasIis = false;

    for (final group in _smbByteCounterGroups) {
      final registered = _registerCounterGroup(bindings, query, group);
      if (registered.isNotEmpty) {
        _bytesCounters.addAll(registered);
        hasSmb = true;
        break;
      }
    }

    for (final group in _smbRequestCounterGroups) {
      final registered = _registerCounterGroup(bindings, query, group);
      if (registered.isNotEmpty) {
        _requestsCounters.addAll(registered);
        hasSmb = true;
        break;
      }
    }

    final iisBytes = _tryAddCounter(bindings, query, _iisBytesCounter);
    if (iisBytes != null) {
      _bytesCounters.add(iisBytes);
      hasIis = true;
    }

    final iisReqs = _tryAddCounter(bindings, query, _iisRequestsCounter);
    if (iisReqs != null) {
      _requestsCounters.add(iisReqs);
      hasIis = true;
    }

    if (_bytesCounters.isEmpty && _requestsCounters.isEmpty) {
      reset();
      return 'No SMB Server or IIS performance counters are available.';
    }

    if (hasSmb && hasIis) {
      _sourceLabel = 'SMB + IIS';
    } else if (hasSmb) {
      _sourceLabel = 'SMB';
    } else if (hasIis) {
      _sourceLabel = 'IIS';
    } else {
      _sourceLabel = '';
    }
    _hasBaseline = false;
    return null;
  }

  List<Pointer<Void>> _registerCounterGroup(
    _PdhBindings bindings,
    Pointer<Void> query,
    List<String> paths,
  ) {
    final added = <Pointer<Void>>[];
    for (final path in paths) {
      final handle = _tryAddCounter(bindings, query, path);
      if (handle != null) {
        added.add(handle);
      }
    }
    return added;
  }

  Pointer<Void>? _tryAddCounter(
    _PdhBindings bindings,
    Pointer<Void> query,
    String counterPath,
  ) {
    final pathPtr = counterPath.toNativeUtf16();
    final counterOut = calloc<Pointer<Void>>();
    try {
      final status = bindings.addEnglishCounter(query, pathPtr, 0, counterOut);
      if (status == _pdhSuccess && counterOut.value != nullptr) {
        return counterOut.value;
      }
      return null;
    } finally {
      calloc.free(pathPtr);
      calloc.free(counterOut);
    }
  }

  double _readCounterSum(_PdhBindings bindings, List<Pointer<Void>> counters) {
    if (counters.isEmpty) return 0;

    final typeOut = calloc<Uint32>();
    final valueOut = calloc<PdhFmtCounterValueDouble>();
    double total = 0;

    try {
      for (final counter in counters) {
        final status = bindings.getFormattedCounterValue(
          counter,
          _pdhFmtDouble | _pdhFmtNoCap100,
          typeOut,
          valueOut,
        );
        if (status != _pdhSuccess) continue;

        final cStatus = valueOut.ref.cStatus;
        if (cStatus != _pdhCstatusValidData && cStatus != _pdhCstatusNewData) {
          continue;
        }

        final val = valueOut.ref.doubleValue;
        if (val.isFinite && val > 0) {
          total += val;
        }
      }
    } finally {
      calloc.free(typeOut);
      calloc.free(valueOut);
    }

    return total;
  }

  @override
  void reset() {
    _generation++;
    _hasBaseline = false;
    _sourceLabel = '';
    _bytesCounters.clear();
    _requestsCounters.clear();

    final query = _queryHandle;
    _queryHandle = null;
    if (query != null && query != nullptr && _bindings != null) {
      try {
        _bindings!.closeQuery(query);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;
    reset();
  }
}

class ServerIdleEvaluation {
  final bool shouldPause;
  final bool isActivelyBusy;
  final bool enteredBusy;
  final bool clearedToIdle;
  final Duration remainingCooldown;
  final ServerActivitySample sample;
  final String? warningMessage;

  const ServerIdleEvaluation({
    required this.shouldPause,
    required this.isActivelyBusy,
    required this.enteredBusy,
    required this.clearedToIdle,
    required this.remainingCooldown,
    required this.sample,
    this.warningMessage,
  });
}

class ServerIdleGate {
  final ServerActivitySampler _sampler;
  final DateTime Function() _nowProvider;

  bool isServerBusy = false;
  DateTime? _lastBusyAt;
  ServerActivitySample? lastSample;
  bool _warnedUnavailable = false;

  // ServerIdleGate({
  //   ServerActivitySampler? sampler,
  //   DateTime Function()? nowProvider,
  // }) : _sampler = sampler ?? WindowsPdhServerActivitySampler(),
  //      _nowProvider = nowProvider ?? DateTime.now;
  // Gene - Dec, 28, 2026: Use platformDefault sampler so Windows, macOS, and Linux all support idle gating.
  ServerIdleGate({
    ServerActivitySampler? sampler,
    DateTime Function()? nowProvider,
  }) : _sampler = sampler ?? ServerActivitySampler.platformDefault(),
       _nowProvider = nowProvider ?? DateTime.now;

  Future<ServerIdleEvaluation> evaluate({
    required int idleMinutes,
    required ServerActivitySensitivity sensitivity,
  }) async {
    final clampedMinutes = idleMinutes.clamp(1, 60);
    final requiredQuiet = Duration(minutes: clampedMinutes);
    final sample = await _sampler.sample();
    lastSample = sample;

    if (!sample.supported) {
      return ServerIdleEvaluation(
        shouldPause: false,
        isActivelyBusy: false,
        enteredBusy: false,
        clearedToIdle: false,
        remainingCooldown: Duration.zero,
        sample: sample,
      );
    }

    if (!sample.available) {
      String? warning;
      if (!_warnedUnavailable) {
        _warnedUnavailable = true;
        final reason = sample.errorMessage?.trim();
        warning = (reason != null && reason.isNotEmpty)
            ? '⚠️ Server activity check unavailable ($reason) — continuing without idle gate.'
            : '⚠️ Server activity check unavailable — continuing without idle gate.';
      }
      isServerBusy = false;
      _lastBusyAt = null;
      return ServerIdleEvaluation(
        shouldPause: false,
        isActivelyBusy: false,
        enteredBusy: false,
        clearedToIdle: false,
        remainingCooldown: Duration.zero,
        sample: sample,
        warningMessage: warning,
      );
    }

    _warnedUnavailable = false;
    final now = _nowProvider();
    final isActiveNow =
        sample.incomingBytesPerSec >= sensitivity.bytesPerSecThreshold ||
        sample.incomingRequestsPerSec >= sensitivity.requestsPerSecThreshold;

    if (isActiveNow) {
      final wasBusy = isServerBusy;
      isServerBusy = true;
      _lastBusyAt = now;
      return ServerIdleEvaluation(
        shouldPause: true,
        isActivelyBusy: true,
        enteredBusy: !wasBusy,
        clearedToIdle: false,
        remainingCooldown: requiredQuiet,
        sample: sample,
      );
    }

    if (isServerBusy) {
      final quietFor = now.difference(_lastBusyAt ?? now);
      if (quietFor >= requiredQuiet) {
        isServerBusy = false;
        _lastBusyAt = null;
        return ServerIdleEvaluation(
          shouldPause: false,
          isActivelyBusy: false,
          enteredBusy: false,
          clearedToIdle: true,
          remainingCooldown: Duration.zero,
          sample: sample,
        );
      }

      final remaining = requiredQuiet - quietFor;
      return ServerIdleEvaluation(
        shouldPause: true,
        isActivelyBusy: false,
        enteredBusy: false,
        clearedToIdle: false,
        remainingCooldown: remaining,
        sample: sample,
      );
    }

    return ServerIdleEvaluation(
      shouldPause: false,
      isActivelyBusy: false,
      enteredBusy: false,
      clearedToIdle: false,
      remainingCooldown: Duration.zero,
      sample: sample,
    );
  }

  static String formatActivity(ServerActivitySample sample) {
    final bytes = sample.incomingBytesPerSec;
    final String rateText;
    if (bytes >= 1024 * 1024) {
      rateText = '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB/s';
    } else if (bytes >= 1024) {
      final kb = bytes / 1024;
      rateText =
          '${kb >= 100 ? kb.toStringAsFixed(0) : kb.toStringAsFixed(1)} KB/s';
    } else {
      rateText = '${bytes.round()} B/s';
    }

    final reqText = '${sample.incomingRequestsPerSec.toStringAsFixed(1)} req/s';
    final sourceSuffix = sample.sourceLabel.isNotEmpty
        ? ' (${sample.sourceLabel})'
        : '';
    return '$rateText, $reqText$sourceSuffix';
  }

  static String formatRemaining(Duration d) {
    if (d <= Duration.zero) return '0s';
    final totalSec = d.inSeconds;
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    if (mins > 0 && secs > 0) {
      return '${mins}m ${secs}s';
    }
    if (mins > 0) {
      return '${mins}m';
    }
    return '${secs}s';
  }

  static String formatWaitingStatus(
    ServerIdleEvaluation eval, {
    required int idleMinutes,
  }) {
    if (eval.isActivelyBusy) {
      return '⏸ Server busy (${formatActivity(eval.sample)}) — waiting until idle...';
    }
    return '⏸ Server quiet — resuming in ${formatRemaining(eval.remainingCooldown)}...';
  }

  void reset() {
    isServerBusy = false;
    _lastBusyAt = null;
    lastSample = null;
    _warnedUnavailable = false;
    _sampler.reset();
  }

  void dispose() {
    isServerBusy = false;
    _lastBusyAt = null;
    lastSample = null;
    _sampler.dispose();
  }
}

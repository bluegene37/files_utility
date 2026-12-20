// Gene - Nov, 21, 2026: Pure-Dart salted credential obfuscation for per-profile SQLite persistence and log redaction.
// Gene - Dec, 20, 2026: Use Windows DPAPI (CryptProtectData/CryptUnprotectData) on Windows while keeping v1: decode compatibility.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';

import 'package:ffi/ffi.dart';

final class _DataBlob extends Struct {
  @Uint32()
  external int cbData;

  external Pointer<Uint8> pbData;
}

typedef _CryptProtectNative =
    Int32 Function(
      Pointer<_DataBlob> pDataIn,
      Pointer<Utf16> szDataDescr,
      Pointer<_DataBlob> pOptionalEntropy,
      Pointer<Void> pvReserved,
      Pointer<Void> pPromptStruct,
      Uint32 dwFlags,
      Pointer<_DataBlob> pDataOut,
    );
typedef _CryptProtectDart =
    int Function(
      Pointer<_DataBlob> pDataIn,
      Pointer<Utf16> szDataDescr,
      Pointer<_DataBlob> pOptionalEntropy,
      Pointer<Void> pvReserved,
      Pointer<Void> pPromptStruct,
      int dwFlags,
      Pointer<_DataBlob> pDataOut,
    );

typedef _CryptUnprotectNative =
    Int32 Function(
      Pointer<_DataBlob> pDataIn,
      Pointer<Pointer<Utf16>> ppszDataDescr,
      Pointer<_DataBlob> pOptionalEntropy,
      Pointer<Void> pvReserved,
      Pointer<Void> pPromptStruct,
      Uint32 dwFlags,
      Pointer<_DataBlob> pDataOut,
    );
typedef _CryptUnprotectDart =
    int Function(
      Pointer<_DataBlob> pDataIn,
      Pointer<Pointer<Utf16>> ppszDataDescr,
      Pointer<_DataBlob> pOptionalEntropy,
      Pointer<Void> pvReserved,
      Pointer<Void> pPromptStruct,
      int dwFlags,
      Pointer<_DataBlob> pDataOut,
    );

typedef _LocalFreeNative = Pointer<Void> Function(Pointer<Void> hMem);
typedef _LocalFreeDart = Pointer<Void> Function(Pointer<Void> hMem);

class CredentialObfuscator {
  CredentialObfuscator._();

  static const String _prefix = 'v1:';
  static const String _dpapiPrefix = 'dpapi:v1:';
  static const int _cryptProtectUiForbidden = 0x1;
  static const int _saltLength = 16;
  static const String _pepper = 'FilesUtility_LocalCredential_2026_v1';

  // static String encode(String plainText, {required String profileId}) {
  //   if (plainText.isEmpty) return '';
  //
  //   final rng = Random.secure();
  //   final salt = List<int>.generate(_saltLength, (_) => rng.nextInt(256));
  //   final plainBytes = utf8.encode(plainText);
  //   final stream = _deriveKeystream(salt, profileId, plainBytes.length);
  //
  //   final encrypted = List<int>.generate(
  //     plainBytes.length,
  //     (i) => plainBytes[i] ^ stream[i],
  //   );
  //   final combined = <int>[...salt, ...encrypted];
  //   return '$_prefix${base64Encode(combined)}';
  // }
  //
  // static String decode(String stored, {required String profileId}) {
  //   if (stored.isEmpty) return '';
  //   if (!stored.startsWith(_prefix)) return stored;
  //
  //   try {
  //     final raw = base64Decode(stored.substring(_prefix.length));
  //     if (raw.length < _saltLength) return '';
  //
  //     final salt = raw.sublist(0, _saltLength);
  //     final encrypted = raw.sublist(_saltLength);
  //     if (encrypted.isEmpty) return '';
  //
  //     final stream = _deriveKeystream(salt, profileId, encrypted.length);
  //     final plainBytes = List<int>.generate(
  //       encrypted.length,
  //       (i) => encrypted[i] ^ stream[i],
  //     );
  //     return utf8.decode(plainBytes);
  //   } catch (_) {
  //     return '';
  //   }
  // }
  static String encode(String plainText, {required String profileId}) {
    if (plainText.isEmpty) return '';

    if (Platform.isWindows) {
      final protected = _dpapiProtect(
        utf8.encode(plainText),
        utf8.encode('$_pepper\x1F$profileId'),
      );
      if (protected != null) {
        return '$_dpapiPrefix${base64Encode(protected)}';
      }
    }

    return _encodeXor(plainText, profileId: profileId);
  }

  static String decode(String stored, {required String profileId}) {
    if (stored.isEmpty) return '';

    if (stored.startsWith(_dpapiPrefix)) {
      if (!Platform.isWindows) return '';
      try {
        final raw = base64Decode(stored.substring(_dpapiPrefix.length));
        if (raw.isEmpty) return '';
        final unprotected = _dpapiUnprotect(
          raw,
          utf8.encode('$_pepper\x1F$profileId'),
        );
        if (unprotected == null) return '';
        return utf8.decode(unprotected);
      } catch (_) {
        return '';
      }
    }

    if (!stored.startsWith(_prefix)) return stored;

    try {
      final raw = base64Decode(stored.substring(_prefix.length));
      if (raw.length < _saltLength) return '';

      final salt = raw.sublist(0, _saltLength);
      final encrypted = raw.sublist(_saltLength);
      if (encrypted.isEmpty) return '';

      final stream = _deriveKeystream(salt, profileId, encrypted.length);
      final plainBytes = List<int>.generate(
        encrypted.length,
        (i) => encrypted[i] ^ stream[i],
      );
      return utf8.decode(plainBytes);
    } catch (_) {
      return '';
    }
  }

  static String _encodeXor(String plainText, {required String profileId}) {
    final rng = Random.secure();
    final salt = List<int>.generate(_saltLength, (_) => rng.nextInt(256));
    final plainBytes = utf8.encode(plainText);
    final stream = _deriveKeystream(salt, profileId, plainBytes.length);

    final encrypted = List<int>.generate(
      plainBytes.length,
      (i) => plainBytes[i] ^ stream[i],
    );
    final combined = <int>[...salt, ...encrypted];
    return '$_prefix${base64Encode(combined)}';
  }

  static List<int>? _dpapiProtect(List<int> input, List<int> entropy) {
    Pointer<Uint8>? inBuf;
    Pointer<Uint8>? entropyBuf;
    Pointer<_DataBlob>? inBlob;
    Pointer<_DataBlob>? entropyBlob;
    Pointer<_DataBlob>? outBlob;
    try {
      final crypt32 = DynamicLibrary.open('crypt32.dll');
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final protect = crypt32
          .lookupFunction<_CryptProtectNative, _CryptProtectDart>(
            'CryptProtectData',
          );
      final localFree = kernel32
          .lookupFunction<_LocalFreeNative, _LocalFreeDart>('LocalFree');

      inBuf = calloc<Uint8>(input.length);
      inBuf.asTypedList(input.length).setAll(0, input);
      inBlob = calloc<_DataBlob>();
      inBlob.ref.cbData = input.length;
      inBlob.ref.pbData = inBuf;

      entropyBuf = calloc<Uint8>(entropy.length);
      entropyBuf.asTypedList(entropy.length).setAll(0, entropy);
      entropyBlob = calloc<_DataBlob>();
      entropyBlob.ref.cbData = entropy.length;
      entropyBlob.ref.pbData = entropyBuf;

      outBlob = calloc<_DataBlob>();
      final ok = protect(
        inBlob,
        nullptr,
        entropyBlob,
        nullptr,
        nullptr,
        _cryptProtectUiForbidden,
        outBlob,
      );
      if (ok == 0 || outBlob.ref.pbData == nullptr) return null;

      try {
        return List<int>.from(
          outBlob.ref.pbData.asTypedList(outBlob.ref.cbData),
        );
      } finally {
        localFree(outBlob.ref.pbData.cast<Void>());
      }
    } catch (_) {
      return null;
    } finally {
      if (inBuf != null) {
        inBuf.asTypedList(input.length).fillRange(0, input.length, 0);
        calloc.free(inBuf);
      }
      if (entropyBuf != null) calloc.free(entropyBuf);
      if (inBlob != null) calloc.free(inBlob);
      if (entropyBlob != null) calloc.free(entropyBlob);
      if (outBlob != null) calloc.free(outBlob);
    }
  }

  static List<int>? _dpapiUnprotect(List<int> input, List<int> entropy) {
    Pointer<Uint8>? inBuf;
    Pointer<Uint8>? entropyBuf;
    Pointer<_DataBlob>? inBlob;
    Pointer<_DataBlob>? entropyBlob;
    Pointer<_DataBlob>? outBlob;
    try {
      final crypt32 = DynamicLibrary.open('crypt32.dll');
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final unprotect = crypt32
          .lookupFunction<_CryptUnprotectNative, _CryptUnprotectDart>(
            'CryptUnprotectData',
          );
      final localFree = kernel32
          .lookupFunction<_LocalFreeNative, _LocalFreeDart>('LocalFree');

      inBuf = calloc<Uint8>(input.length);
      inBuf.asTypedList(input.length).setAll(0, input);
      inBlob = calloc<_DataBlob>();
      inBlob.ref.cbData = input.length;
      inBlob.ref.pbData = inBuf;

      entropyBuf = calloc<Uint8>(entropy.length);
      entropyBuf.asTypedList(entropy.length).setAll(0, entropy);
      entropyBlob = calloc<_DataBlob>();
      entropyBlob.ref.cbData = entropy.length;
      entropyBlob.ref.pbData = entropyBuf;

      outBlob = calloc<_DataBlob>();
      final ok = unprotect(
        inBlob,
        nullptr,
        entropyBlob,
        nullptr,
        nullptr,
        _cryptProtectUiForbidden,
        outBlob,
      );
      if (ok == 0 || outBlob.ref.pbData == nullptr) return null;

      try {
        final view = outBlob.ref.pbData.asTypedList(outBlob.ref.cbData);
        final copy = List<int>.from(view);
        view.fillRange(0, outBlob.ref.cbData, 0);
        return copy;
      } finally {
        localFree(outBlob.ref.pbData.cast<Void>());
      }
    } catch (_) {
      return null;
    } finally {
      if (inBuf != null) calloc.free(inBuf);
      if (entropyBuf != null) calloc.free(entropyBuf);
      if (inBlob != null) calloc.free(inBlob);
      if (entropyBlob != null) calloc.free(entropyBlob);
      if (outBlob != null) calloc.free(outBlob);
    }
  }

  static String redact(String text, String? secret) {
    if (secret == null || secret.isEmpty) return text;
    return text.replaceAll(secret, '***');
  }

  static List<int> _deriveKeystream(
    List<int> salt,
    String profileId,
    int length,
  ) {
    final seedBytes = <int>[
      ...utf8.encode(_pepper),
      0x1F,
      ...utf8.encode(profileId),
      0x1E,
      ...salt,
    ];

    final state = List<int>.generate(32, (i) {
      final b = seedBytes[i % seedBytes.length];
      return (b + i * 31) & 0xFF;
    });

    // Warm up mixing state across full seed material.
    for (int round = 0; round < 3; round++) {
      for (int i = 0; i < seedBytes.length; i++) {
        final idx = i & 31;
        final prev = state[(idx - 1) & 31];
        final mixed = (state[idx] + seedBytes[i] + prev + round * 17) & 0xFF;
        state[idx] = ((mixed << 3) | (mixed >> 5)) & 0xFF;
      }
    }

    final output = List<int>.filled(length, 0);
    int acc = 0xA5;
    for (int i = 0; i < length; i++) {
      final idx = i & 31;
      final nextIdx = (i + 13) & 31;
      acc = (acc + state[idx] + (i & 0xFF) + 0x5A) & 0xFF;
      state[idx] = ((state[idx] ^ acc) + state[nextIdx]) & 0xFF;
      output[i] = (state[idx] ^ state[nextIdx] ^ acc) & 0xFF;
    }
    return output;
  }
}

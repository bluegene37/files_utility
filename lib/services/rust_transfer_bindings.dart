// Gene - Nov, 25, 2026: Raw dart:ffi @Native bindings for the native Rust transfer_engine library.
import 'dart:ffi';
import 'package:ffi/ffi.dart';

final class TransferConfigC extends Struct {
  external Pointer<Utf8> sourcePath;
  external Pointer<Utf8> destPath;
  external Pointer<Utf8> lastScannedDir;

  @Uint8()
  external int enableAgeFilter;

  @Int64()
  external int ageThresholdEpochMs;

  @Uint8()
  external int enableDateRange;

  @Int64()
  external int fromInclusiveEpochMs;

  @Int64()
  external int toExclusiveEpochMs;

  @Uint8()
  external int excludeSubfolders;

  @Uint64()
  external int initialFilesMoved;

  @Uint64()
  external int initialErrors;

  @Uint64()
  external int logInterval;
}

@Native<Pointer<Void> Function(Pointer<TransferConfigC>)>(
  symbol: 'transfer_engine_start',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> transferEngineStart(Pointer<TransferConfigC> cfg);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'transfer_engine_pause',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void transferEnginePause(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'transfer_engine_resume',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void transferEngineResume(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'transfer_engine_stop',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void transferEngineStop(Pointer<Void> job);

@Native<Pointer<Utf8> Function(Pointer<Void>)>(
  symbol: 'transfer_engine_poll',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> transferEnginePoll(Pointer<Void> job);

@Native<Void Function(Pointer<Utf8>)>(
  symbol: 'transfer_engine_free_string',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void transferEngineFreeString(Pointer<Utf8> ptr);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'transfer_engine_destroy',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void transferEngineDestroy(Pointer<Void> job);

// Gene - Nov, 25, 2026: C-ABI structs and @Native bindings for Copy, Count, Delete, and FTP scan Rust engines.
final class CopyConfigC extends Struct {
  external Pointer<Utf8> sourcePath;
  external Pointer<Utf8> destPath;
  external Pointer<Utf8> progressFilePath;
  external Pointer<Utf8> completedDirsSerialized;
  external Pointer<Utf8> lastProcessedSerialized;

  @Uint8()
  external int enableAgeFilter;

  @Int64()
  external int ageThresholdEpochMs;

  @Uint8()
  external int enableDateRange;

  @Int64()
  external int fromInclusiveEpochMs;

  @Int64()
  external int toExclusiveEpochMs;

  @Uint64()
  external int initialCopied;

  @Uint64()
  external int initialSkipped;

  @Uint64()
  external int initialAlreadyExist;

  @Uint64()
  external int initialErrors;

  @Uint64()
  external int initialInspected;

  @Uint64()
  external int logInterval;
}

@Native<Pointer<Void> Function(Pointer<CopyConfigC>)>(
  symbol: 'copy_engine_start',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> copyEngineStart(Pointer<CopyConfigC> cfg);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'copy_engine_pause',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void copyEnginePause(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'copy_engine_resume',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void copyEngineResume(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'copy_engine_stop',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void copyEngineStop(Pointer<Void> job);

@Native<Pointer<Utf8> Function(Pointer<Void>)>(
  symbol: 'copy_engine_poll',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> copyEnginePoll(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'copy_engine_destroy',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void copyEngineDestroy(Pointer<Void> job);

// final class CountConfigC extends Struct {
//   external Pointer<Utf8> targetPath;
//
//   @Uint64()
//   external int logInterval;
// }
// Gene - Nov, 26, 2026: Add includeMask bitmask field to CountConfigC for file-type category filtering.
// Gene - Nov, 26, 2026: Add sizeOnly flag to CountConfigC for fast folder-size-only scans.
// final class CountConfigC extends Struct {
//   external Pointer<Utf8> targetPath;
//
//   @Uint64()
//   external int logInterval;
//
//   @Uint32()
//   external int includeMask;
// }
final class CountConfigC extends Struct {
  external Pointer<Utf8> targetPath;

  @Uint64()
  external int logInterval;

  @Uint32()
  external int includeMask;

  @Uint8()
  external int sizeOnly;
}

@Native<Pointer<Void> Function(Pointer<CountConfigC>)>(
  symbol: 'count_engine_start',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> countEngineStart(Pointer<CountConfigC> cfg);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'count_engine_stop',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void countEngineStop(Pointer<Void> job);

@Native<Pointer<Utf8> Function(Pointer<Void>)>(
  symbol: 'count_engine_poll',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> countEnginePoll(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'count_engine_destroy',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void countEngineDestroy(Pointer<Void> job);

final class DeleteConfigC extends Struct {
  external Pointer<Utf8> targetPath;

  @Uint64()
  external int logInterval;

  external Pointer<Int64> rangesPtr;

  @Size()
  external int rangesLen;
}

@Native<Pointer<Void> Function(Pointer<DeleteConfigC>)>(
  symbol: 'delete_engine_start',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> deleteEngineStart(Pointer<DeleteConfigC> cfg);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'delete_engine_stop',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void deleteEngineStop(Pointer<Void> job);

@Native<Pointer<Utf8> Function(Pointer<Void>)>(
  symbol: 'delete_engine_poll',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> deleteEnginePoll(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'delete_engine_destroy',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void deleteEngineDestroy(Pointer<Void> job);

@Native<Pointer<Void> Function(Pointer<Utf8>, Pointer<Utf8>, Uint8)>(
  symbol: 'ftp_scan_start',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> ftpScanStart(
  Pointer<Utf8> dirPath,
  Pointer<Utf8> rootPath,
  int includeCreationTime,
);

@Native<Pointer<Utf8> Function(Pointer<Void>)>(
  symbol: 'ftp_scan_poll',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> ftpScanPoll(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'ftp_scan_destroy',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void ftpScanDestroy(Pointer<Void> job);

@Native<Int64 Function(Pointer<Utf8>)>(
  symbol: 'native_file_creation_ms',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external int nativeFileCreationMs(Pointer<Utf8> path);

// Gene - Dec, 28, 2026: Add v2 FFI bindings for disk preflight, file hashing, quarantine restore/purge, duplicate scanner, and unified engine_v2.
@Native<Int64 Function(Pointer<Utf8>)>(
  symbol: 'native_disk_free_bytes',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external int nativeDiskFreeBytes(Pointer<Utf8> path);

@Native<Pointer<Utf8> Function(Pointer<Utf8>, Uint8)>(
  symbol: 'native_hash_file',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> nativeHashFile(Pointer<Utf8> path, int mode);

@Native<Pointer<Utf8> Function(Pointer<Utf8>, Uint8)>(
  symbol: 'quarantine_restore_run',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> quarantineRestoreRun(
  Pointer<Utf8> manifestPath,
  int overwrite,
);

@Native<Pointer<Utf8> Function(Pointer<Utf8>)>(
  symbol: 'quarantine_purge_run',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> quarantinePurgeRun(Pointer<Utf8> runDir);

final class DuplicateConfigC extends Struct {
  external Pointer<Utf8> rootsSerialized;

  @Uint64()
  external int minSizeBytes;

  @Uint64()
  external int maxSizeBytes;

  external Pointer<Utf8> includePatterns;
  external Pointer<Utf8> excludePatterns;

  @Uint32()
  external int includeMask;

  @Uint8()
  external int includeEmptyFiles;

  @Uint32()
  external int workerCount;
}

@Native<Pointer<Void> Function(Pointer<DuplicateConfigC>)>(
  symbol: 'duplicate_engine_start',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> duplicateEngineStart(Pointer<DuplicateConfigC> cfg);

@Native<Pointer<Utf8> Function(Pointer<Void>)>(
  symbol: 'duplicate_engine_poll',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> duplicateEnginePoll(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'duplicate_engine_stop',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void duplicateEngineStop(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'duplicate_engine_destroy',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void duplicateEngineDestroy(Pointer<Void> job);

final class EngineOptionsV2C extends Struct {
  @Uint8()
  external int dryRun;

  @Uint8()
  external int conflictPolicy;

  @Uint8()
  external int verifyMode;

  @Uint64()
  external int maxBytesPerSec;

  @Uint64()
  external int minSizeBytes;

  @Uint64()
  external int maxSizeBytes;

  external Pointer<Utf8> includePatterns;
  external Pointer<Utf8> excludePatterns;

  @Uint32()
  external int categoryMask;

  @Uint32()
  external int workerCount;

  external Pointer<Utf8> quarantineDir;
  external Pointer<Utf8> runId;
}

@Native<
  Pointer<Void> Function(Pointer<TransferConfigC>, Pointer<EngineOptionsV2C>)
>(
  symbol: 'transfer_engine_start_v2',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> transferEngineStartV2(
  Pointer<TransferConfigC> cfg,
  Pointer<EngineOptionsV2C> opts,
);

@Native<
  Pointer<Void> Function(Pointer<CopyConfigC>, Pointer<EngineOptionsV2C>)
>(
  symbol: 'copy_engine_start_v2',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> copyEngineStartV2(
  Pointer<CopyConfigC> cfg,
  Pointer<EngineOptionsV2C> opts,
);

@Native<
  Pointer<Void> Function(Pointer<DeleteConfigC>, Pointer<EngineOptionsV2C>)
>(
  symbol: 'delete_engine_start_v2',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> deleteEngineStartV2(
  Pointer<DeleteConfigC> cfg,
  Pointer<EngineOptionsV2C> opts,
);

@Native<
  Pointer<Void> Function(Uint8, Pointer<Utf8>, Pointer<EngineOptionsV2C>)
>(
  symbol: 'engine_v2_start_retry_list',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Void> engineV2StartRetryList(
  int opCode,
  Pointer<Utf8> pairsSerialized,
  Pointer<EngineOptionsV2C> opts,
);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'engine_v2_pause',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void engineV2Pause(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'engine_v2_resume',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void engineV2Resume(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'engine_v2_stop',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void engineV2Stop(Pointer<Void> job);

@Native<Pointer<Utf8> Function(Pointer<Void>)>(
  symbol: 'engine_v2_poll',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external Pointer<Utf8> engineV2Poll(Pointer<Void> job);

@Native<Void Function(Pointer<Void>)>(
  symbol: 'engine_v2_destroy',
  assetId: 'package:files_utility/services/rust_transfer_bindings.dart',
)
external void engineV2Destroy(Pointer<Void> job);

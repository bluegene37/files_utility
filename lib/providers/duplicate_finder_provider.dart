// Gene - Dec, 28, 2026: ChangeNotifier provider for the native 3-stage Rust Duplicate File Finder and safe duplicate cleanup.
import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../models/engine_options.dart';
import '../models/run_record.dart';
import '../services/history_service.dart';
import '../services/quarantine_service.dart';
import '../services/rust_duplicate_engine.dart';
import '../services/rust_v2_engine.dart';

enum DuplicateKeepStrategy {
  keepOldest('Keep Oldest'),
  keepNewest('Keep Newest'),
  keepShortestPath('Keep Shortest Path');

  final String label;
  const DuplicateKeepStrategy(this.label);
}

class DuplicateFinderProvider extends ChangeNotifier {
  final List<String> _roots = [];
  int _minSizeBytes = 1;
  String _includePatterns = '';
  String _excludePatterns = '';
  bool _useQuarantineOnDelete = true;

  bool _isScanning = false;
  bool _isCleaning = false;
  String _statusText = 'Idle';
  int _phase = 0;
  int _filesScanned = 0;
  int _dirsScanned = 0;
  int _candidateFiles = 0;
  int _hashedFiles = 0;
  int _bytesScanned = 0;
  int _reclaimableBytes = 0;
  int _errors = 0;
  String _currentDirName = '';
  String? _lastError;
  String? _lastCleanupMessage;

  final List<DuplicateFileGroup> _groups = [];
  final Set<String> _selectedForRemoval = {};

  RustDuplicateJob? _activeJob;
  Timer? _pollTimer;
  DateTime? _scanStartedAt;
  final bool recordHistory;

  DuplicateFinderProvider({this.recordHistory = true});

  List<String> get roots => List.unmodifiable(_roots);
  int get minSizeBytes => _minSizeBytes;
  String get includePatterns => _includePatterns;
  String get excludePatterns => _excludePatterns;
  bool get useQuarantineOnDelete => _useQuarantineOnDelete;

  bool get isScanning => _isScanning;
  bool get isCleaning => _isCleaning;
  bool get isBusy => _isScanning || _isCleaning;
  String get statusText => _statusText;
  int get phase => _phase;
  int get filesScanned => _filesScanned;
  int get dirsScanned => _dirsScanned;
  int get candidateFiles => _candidateFiles;
  int get hashedFiles => _hashedFiles;
  int get bytesScanned => _bytesScanned;
  int get reclaimableBytes => _reclaimableBytes;
  int get errors => _errors;
  String get currentDirName => _currentDirName;
  String? get lastError => _lastError;
  String? get lastCleanupMessage => _lastCleanupMessage;
  List<DuplicateFileGroup> get groups => List.unmodifiable(_groups);
  Set<String> get selectedForRemoval => Set.unmodifiable(_selectedForRemoval);

  int get selectedBytes {
    int total = 0;
    for (final g in _groups) {
      for (final f in g.files) {
        if (_selectedForRemoval.contains(f.path)) {
          total += g.sizeBytes;
        }
      }
    }
    return total;
  }

  Future<void> pickAndAddRoot() async {
    final path = await getDirectoryPath(
      confirmButtonText: 'Add Folder to Duplicate Scan',
    );
    if (path != null && path.trim().isNotEmpty) {
      addRoot(path.trim());
    }
  }

  void addRoot(String path) {
    final clean = path.trim();
    if (clean.isEmpty || _roots.contains(clean)) return;
    _roots.add(clean);
    notifyListeners();
  }

  void removeRoot(String path) {
    if (_roots.remove(path)) {
      notifyListeners();
    }
  }

  void setMinSizeBytes(int bytes) {
    _minSizeBytes = bytes < 0 ? 0 : bytes;
    notifyListeners();
  }

  void setIncludePatterns(String value) {
    _includePatterns = value;
    notifyListeners();
  }

  void setExcludePatterns(String value) {
    _excludePatterns = value;
    notifyListeners();
  }

  void setUseQuarantineOnDelete(bool value) {
    _useQuarantineOnDelete = value;
    notifyListeners();
  }

  void toggleSelection(String filePath) {
    if (_selectedForRemoval.contains(filePath)) {
      _selectedForRemoval.remove(filePath);
    } else {
      _selectedForRemoval.add(filePath);
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedForRemoval.clear();
    notifyListeners();
  }

  void applyKeepStrategy(DuplicateKeepStrategy strategy) {
    _selectedForRemoval.clear();
    for (final group in _groups) {
      if (group.files.length < 2) continue;
      final sorted = List<DuplicateFileEntry>.from(group.files);
      switch (strategy) {
        case DuplicateKeepStrategy.keepOldest:
          sorted.sort((a, b) => a.modifiedMs.compareTo(b.modifiedMs));
        case DuplicateKeepStrategy.keepNewest:
          sorted.sort((a, b) => b.modifiedMs.compareTo(a.modifiedMs));
        case DuplicateKeepStrategy.keepShortestPath:
          sorted.sort((a, b) => a.path.length.compareTo(b.path.length));
      }
      for (int i = 1; i < sorted.length; i++) {
        _selectedForRemoval.add(sorted[i].path);
      }
    }
    notifyListeners();
  }

  void startScan() {
    if (_isScanning || _isCleaning || _roots.isEmpty) return;
    _isScanning = true;
    _lastError = null;
    _lastCleanupMessage = null;
    _groups.clear();
    _selectedForRemoval.clear();
    _filesScanned = 0;
    _dirsScanned = 0;
    _candidateFiles = 0;
    _hashedFiles = 0;
    _bytesScanned = 0;
    _reclaimableBytes = 0;
    _errors = 0;
    _phase = 1;
    _statusText = 'Scanning folders & sizes...';
    _scanStartedAt = DateTime.now();
    notifyListeners();

    try {
      _activeJob = RustDuplicateJob.start(
        roots: _roots,
        minSizeBytes: _minSizeBytes,
        includePatterns: _includePatterns,
        excludePatterns: _excludePatterns,
      );
      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(
        const Duration(milliseconds: 80),
        (_) => _pollScan(),
      );
    } catch (e) {
      _isScanning = false;
      _lastError = e.toString();
      _statusText = 'Scan failed to start';
      notifyListeners();
    }
  }

  void _pollScan() {
    final job = _activeJob;
    if (job == null || job.isDisposed) {
      _pollTimer?.cancel();
      return;
    }

    try {
      final snap = job.poll();
      _phase = snap.phase;
      _filesScanned = snap.filesScanned;
      _dirsScanned = snap.dirsScanned;
      _candidateFiles = snap.candidateFiles;
      _hashedFiles = snap.hashedFiles;
      _bytesScanned = snap.bytesScanned;
      _reclaimableBytes = snap.reclaimableBytes;
      _errors = snap.errors;
      _currentDirName = snap.currentDirName;
      _statusText = snap.phaseLabel;

      if (snap.isDone) {
        _pollTimer?.cancel();
        _pollTimer = null;
        job.dispose();
        _activeJob = null;
        _isScanning = false;
        if (snap.criticalError != null) {
          _lastError = snap.criticalError;
          _statusText = 'Error: ${snap.criticalError}';
        } else {
          _groups
            ..clear()
            ..addAll(snap.groups);
          _statusText =
              'Found ${_groups.length} duplicate groups (${formatBytesHuman(_reclaimableBytes)} reclaimable)';
          if (recordHistory) {
            _recordScanHistory();
          }
        }
      }
      notifyListeners();
    } catch (e) {
      _pollTimer?.cancel();
      _pollTimer = null;
      job.dispose();
      _activeJob = null;
      _isScanning = false;
      _lastError = e.toString();
      _statusText = 'Scan failed';
      notifyListeners();
    }
  }

  Future<void> _recordScanHistory() async {
    final start = _scanStartedAt ?? DateTime.now();
    await HistoryService().saveRecord(
      RunRecord(
        id: const Uuid().v4().substring(0, 8).toUpperCase(),
        operation: 'Duplicates',
        startTime: start,
        endTime: DateTime.now(),
        filesProcessed: _filesScanned,
        foldersProcessed: _dirsScanned,
        errors: _errors,
        status: _lastError != null ? 'Error' : 'Completed',
        configSummary:
            '${_groups.length} groups (${formatBytesHuman(_reclaimableBytes)} reclaimable)',
        sourcePath: _roots.join('; '),
        bytesProcessed: _bytesScanned,
      ),
    );
  }

  void stop() {
    _activeJob?.stop();
  }

  /// Removes all currently selected duplicate files (either via safe quarantine or permanent delete).
  Future<void> removeSelectedDuplicates() async {
    if (_isScanning || _isCleaning || _selectedForRemoval.isEmpty) return;

    // Never allow deleting every copy in a single group automatically; guard by keeping at least 1 if all checked.
    final pathsToRemove = <String>[];
    for (final group in _groups) {
      final selectedInGroup = group.files
          .where((f) => _selectedForRemoval.contains(f.path))
          .toList();
      if (selectedInGroup.length == group.files.length &&
          selectedInGroup.isNotEmpty) {
        // Keep the first copy safe automatically.
        for (int i = 1; i < selectedInGroup.length; i++) {
          pathsToRemove.add(selectedInGroup[i].path);
        }
      } else {
        for (final f in selectedInGroup) {
          pathsToRemove.add(f.path);
        }
      }
    }

    if (pathsToRemove.isEmpty) return;

    _isCleaning = true;
    _lastCleanupMessage = null;
    notifyListeners();

    try {
      final runId = 'dup_${const Uuid().v4().substring(0, 8)}';
      final quarDir = _useQuarantineOnDelete
          ? QuarantineService().defaultQuarantineRoot(
              targetDir: _roots.isNotEmpty ? _roots.first : null,
            )
          : null;

      final items = pathsToRemove
          .map((path) => FailedFileItem(src: path, reason: 'duplicate'))
          .toList();

      final job = RustV2Job.startRetryList(
        opCode: 2, // Delete
        items: items,
        options: EngineV2Options(quarantineDir: quarDir, runId: runId),
      );

      late RustV2Snapshot finalSnap;
      try {
        while (true) {
          final snap = job.poll();
          if (snap.isDone) {
            finalSnap = snap;
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      } finally {
        job.dispose();
      }

      // Prune removed files from in-memory groups.
      final removedSet = pathsToRemove
          .where((path) => !File(path).existsSync())
          .toSet();
      _selectedForRemoval.removeAll(removedSet);

      final updatedGroups = <DuplicateFileGroup>[];
      int newReclaimable = 0;
      for (final g in _groups) {
        final remaining = g.files
            .where((f) => !removedSet.contains(f.path))
            .toList();
        if (remaining.length >= 2) {
          final reclaim = g.sizeBytes * (remaining.length - 1);
          newReclaimable += reclaim;
          updatedGroups.add(
            DuplicateFileGroup(
              sha256: g.sha256,
              sizeBytes: g.sizeBytes,
              reclaimableBytes: reclaim,
              files: remaining,
            ),
          );
        }
      }
      _groups
        ..clear()
        ..addAll(updatedGroups);
      _reclaimableBytes = newReclaimable;

      final actionWord = _useQuarantineOnDelete ? 'Quarantined' : 'Deleted';
      _lastCleanupMessage =
          '$actionWord ${finalSnap.filesProcessed} duplicate files (${formatBytesHuman(finalSnap.bytesProcessed)} freed, ${finalSnap.errors} errors).';
      _statusText = _lastCleanupMessage!;
    } catch (e) {
      _lastError = e.toString();
      _lastCleanupMessage = 'Cleanup failed: $e';
    } finally {
      _isCleaning = false;
      notifyListeners();
    }
  }

  String shortDisplayName(String fullPath) => p.basename(fullPath);

  @override
  void dispose() {
    _pollTimer?.cancel();
    _activeJob?.dispose();
    super.dispose();
  }
}

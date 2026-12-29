import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/data_repository.dart';
import '../services/auto_backup_service.dart';
import '../services/folder_sync_service.dart';
import 'app_providers.dart';
import 'auto_backup_provider.dart';

class SyncState {
  final bool enabled;
  final String? folderUri;
  final String? folderLabel;
  final String? deviceId;
  final String? lastSyncAt;
  final String? lastSummary;
  final String? lastError;
  final bool isSyncing;

  const SyncState({
    this.enabled = false,
    this.folderUri,
    this.folderLabel,
    this.deviceId,
    this.lastSyncAt,
    this.lastSummary,
    this.lastError,
    this.isSyncing = false,
  });

  SyncState copyWith({
    bool? enabled,
    String? folderUri,
    String? folderLabel,
    String? deviceId,
    String? lastSyncAt,
    String? lastSummary,
    String? lastError,
    bool? isSyncing,
    bool clearFolder = false,
    bool clearError = false,
  }) =>
      SyncState(
        enabled: enabled ?? this.enabled,
        folderUri: clearFolder ? null : (folderUri ?? this.folderUri),
        folderLabel: clearFolder ? null : (folderLabel ?? this.folderLabel),
        deviceId: deviceId ?? this.deviceId,
        lastSyncAt: lastSyncAt ?? this.lastSyncAt,
        lastSummary: lastSummary ?? this.lastSummary,
        lastError: clearError ? null : (lastError ?? this.lastError),
        isSyncing: isSyncing ?? this.isSyncing,
      );
}

class SyncNotifier extends StateNotifier<SyncState> {
  SyncNotifier(this._repo, this._service, this._autoBackupService)
      : super(const SyncState()) {
    _ready = _load();
  }

  static const String _uriKey = 'sync_folder_uri_v1';
  static const String _labelKey = 'sync_folder_label_v1';
  static const String _enabledKey = 'sync_enabled_v1';

  final DataRepository _repo;
  final FolderSyncService _service;
  final AutoBackupService _autoBackupService;
  late final Future<void> _ready;
  DateTime? _lastAutoAttempt;

  Future<void> _load() async {
    final enabled = (await _repo.getSetting(_enabledKey)) == 'true';
    final uri = await _repo.getSetting(_uriKey);
    final label = await _repo.getSetting(_labelKey);
    final deviceId = await _service.getOrCreateDeviceId(_repo);
    final statusRaw = await _repo.getSetting(FolderSyncService.lastStatusKey);

    String? lastSyncAt;
    String? lastSummary;
    if (statusRaw != null && statusRaw.trim().isNotEmpty) {
      try {
        final j = jsonDecode(statusRaw) as Map<String, dynamic>;
        lastSyncAt = j['syncedAtIso'] as String?;
        lastSummary = j['summary'] as String?;
      } catch (_) {}
    }

    if (!mounted) return;
    state = SyncState(
      enabled: enabled,
      folderUri: (uri != null && uri.isNotEmpty) ? uri : null,
      folderLabel: (label != null && label.isNotEmpty) ? label : null,
      deviceId: deviceId,
      lastSyncAt: lastSyncAt,
      lastSummary: lastSummary,
    );
  }

  Future<void> pickSyncFolder() async {
    try {
      String? uri;
      String? label;
      if (Platform.isAndroid) {
        final picked = await _autoBackupService.pickFolder();
        uri = picked?.uri;
        label = picked?.label;
      } else {
        final dirPath = await FilePicker.platform.getDirectoryPath(
          dialogTitle: 'Choose Shared Sync Folder',
        );
        if (dirPath != null && dirPath.isNotEmpty) {
          uri = dirPath;
          label = dirPath.split(Platform.pathSeparator).where((s) => s.isNotEmpty).lastOrNull ?? dirPath;
        }
      }
      if (uri == null || uri.isEmpty) return;

      await _repo.setSetting(_uriKey, uri);
      await _repo.setSetting(_labelKey, label ?? uri);
      await _repo.setSetting(_enabledKey, 'true');
      state = state.copyWith(
        enabled: true,
        folderUri: uri,
        folderLabel: label ?? uri,
        clearError: true,
      );
      await syncNow();
    } catch (e) {
      if (mounted) {
        state = state.copyWith(lastError: e.toString(), isSyncing: false);
      }
    }
  }

  Future<void> setSyncEnabled(bool enabled) async {
    if (enabled && state.folderUri == null) {
      await pickSyncFolder();
      return;
    }
    state = state.copyWith(enabled: enabled);
    await _repo.setSetting(_enabledKey, enabled ? 'true' : 'false');
  }

  Future<void> clearSyncFolder() async {
    await _repo.setSetting(_uriKey, '');
    await _repo.setSetting(_labelKey, '');
    await _repo.setSetting(_enabledKey, 'false');
    state = state.copyWith(enabled: false, clearFolder: true, clearError: true);
  }

  Future<void> syncIfDue({Duration throttle = const Duration(seconds: 60)}) async {
    await _ready;
    if (!mounted || !state.enabled || state.folderUri == null || state.isSyncing) return;
    final now = DateTime.now();
    if (_lastAutoAttempt != null && now.difference(_lastAutoAttempt!) < throttle) {
      return;
    }
    _lastAutoAttempt = now;
    await syncNow();
  }

  Future<SyncRunReport?> syncNow() async {
    await _ready;
    if (!mounted) return null;
    final uri = state.folderUri;
    if (uri == null || uri.isEmpty || state.isSyncing) return null;

    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final report = await _service.syncNow(repo: _repo, folderUri: uri);
      if (mounted) {
        state = state.copyWith(
          deviceId: report.deviceId,
          lastSyncAt: report.syncedAtIso,
          lastSummary: report.summary,
          isSyncing: false,
          clearError: true,
        );
      }
      return report;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(lastError: e.toString(), isSyncing: false);
      }
      return null;
    }
  }

  Future<List<File>> listCheckpoints() => _service.listCheckpoints();

  Future<void> restoreCheckpoint(File file) async {
    await _service.restoreCheckpoint(file, _repo);
  }

  Future<bool> restoreLatestCheckpoint() async {
    final checkpoints = await _service.listCheckpoints();
    if (checkpoints.isEmpty) return false;
    await _service.restoreCheckpoint(checkpoints.first, _repo);
    return true;
  }
}

final folderSyncServiceProvider = Provider<FolderSyncService>((ref) {
  return FolderSyncService();
});

final syncProvider = StateNotifierProvider<SyncNotifier, SyncState>((ref) {
  return SyncNotifier(
    ref.watch(dataRepositoryProvider),
    ref.watch(folderSyncServiceProvider),
    ref.watch(autoBackupServiceProvider),
  );
});

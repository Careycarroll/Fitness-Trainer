import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/data_repository.dart';
import '../services/auto_backup_service.dart';
import 'app_providers.dart';

class AutoBackupState {
  final bool enabled;
  final String? folderUri;
  final String? folderLabel;
  final String? lastRunAt;
  final String? lastError;
  final int retentionCount;
  final bool isRunning;

  const AutoBackupState({
    this.enabled = false,
    this.folderUri,
    this.folderLabel,
    this.lastRunAt,
    this.lastError,
    this.retentionCount = 14,
    this.isRunning = false,
  });

  AutoBackupState copyWith({
    bool? enabled,
    String? folderUri,
    String? folderLabel,
    String? lastRunAt,
    String? lastError,
    int? retentionCount,
    bool? isRunning,
    bool clearError = false,
  }) =>
      AutoBackupState(
        enabled: enabled ?? this.enabled,
        folderUri: folderUri ?? this.folderUri,
        folderLabel: folderLabel ?? this.folderLabel,
        lastRunAt: lastRunAt ?? this.lastRunAt,
        lastError: clearError ? null : (lastError ?? this.lastError),
        retentionCount: retentionCount ?? this.retentionCount,
        isRunning: isRunning ?? this.isRunning,
      );
}

class AutoBackupNotifier extends StateNotifier<AutoBackupState> {
  AutoBackupNotifier(this._repo, this._service) : super(const AutoBackupState()) {
    _load();
  }

  final DataRepository _repo;
  final AutoBackupService _service;

  Future<void> _load() async {
    final enabled = (await _repo.getSetting('auto_backup_enabled')) == 'true';
    final uri = await _repo.getSetting('auto_backup_folder_uri');
    final label = await _repo.getSetting('auto_backup_folder_label');
    final lastRun = await _repo.getSetting('auto_backup_last_run_at');
    final lastErr = await _repo.getSetting('auto_backup_last_error');
    final retentionRaw = await _repo.getSetting('auto_backup_retention');
    final retention = int.tryParse(retentionRaw ?? '') ?? 14;
    if (!mounted) return;
    state = AutoBackupState(
      enabled: enabled,
      folderUri: (uri != null && uri.isNotEmpty) ? uri : null,
      folderLabel: (label != null && label.isNotEmpty) ? label : null,
      lastRunAt: (lastRun != null && lastRun.isNotEmpty) ? lastRun : null,
      lastError: (lastErr != null && lastErr.isNotEmpty) ? lastErr : null,
      retentionCount: retention,
    );
  }

  Future<void> pickFolder() async {
    try {
      final picked = await _service.pickFolder();
      if (picked == null) return;
      await _repo.setSetting('auto_backup_folder_uri', picked.uri);
      await _repo.setSetting('auto_backup_folder_label', picked.label);
      await _repo.setSetting('auto_backup_enabled', 'true');
      await _repo.setSetting('auto_backup_last_error', '');
      state = state.copyWith(
        enabled: true,
        folderUri: picked.uri,
        folderLabel: picked.label,
        clearError: true,
      );
      await runBackup(force: true);
    } catch (e) {
      await _recordError(e.toString());
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (enabled && state.folderUri == null) {
      await pickFolder();
      return;
    }
    state = state.copyWith(enabled: enabled);
    await _repo.setSetting('auto_backup_enabled', enabled ? 'true' : 'false');
  }

  Future<void> setRetentionCount(int count) async {
    state = state.copyWith(retentionCount: count);
    await _repo.setSetting('auto_backup_retention', count.toString());
  }

  Future<void> runBackup({bool force = false}) async {
    if (state.isRunning) return;
    final uri = state.folderUri;
    if (!force && (!state.enabled || uri == null)) return;
    if (uri == null) return;

    state = state.copyWith(isRunning: true, clearError: true);
    try {
      final payload = await _repo.exportSnapshot();
      await _service.writeDailyBackup(
        folderUri: uri,
        payload: payload,
        retentionCount: state.retentionCount,
      );
      final nowIso = DateTime.now().toUtc().toIso8601String();
      await _repo.setSetting('auto_backup_last_run_at', nowIso);
      await _repo.setSetting('auto_backup_last_error', '');
      if (mounted) {
        state = state.copyWith(
          lastRunAt: nowIso,
          isRunning: false,
          clearError: true,
        );
      }
    } catch (e) {
      await _recordError(e.toString());
    }
  }

  Future<void> _recordError(String message) async {
    await _repo.setSetting('auto_backup_last_error', message);
    if (mounted) {
      state = state.copyWith(lastError: message, isRunning: false);
    }
  }
}

final autoBackupServiceProvider = Provider<AutoBackupService>((ref) {
  return AutoBackupService();
});

final autoBackupProvider =
    StateNotifierProvider<AutoBackupNotifier, AutoBackupState>((ref) {
  return AutoBackupNotifier(
    ref.watch(dataRepositoryProvider),
    ref.watch(autoBackupServiceProvider),
  );
});

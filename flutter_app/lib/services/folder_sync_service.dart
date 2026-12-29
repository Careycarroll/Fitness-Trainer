import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../data/models/backup_payload.dart';
import '../data/repositories/data_repository.dart';
import '../engine/sync_merge_engine.dart';
import 'diagnostic_log_service.dart';

/// Abstraction over Android SAF folders and Desktop `dart:io` directories so
/// [FolderSyncService] stays identical across platforms and trivially testable.
abstract class SyncFolderTransport {
  Future<List<String>> listFiles({
    required String folderUri,
    required String prefix,
  });

  Future<String?> readFile({
    required String folderUri,
    required String fileName,
  });

  Future<void> writeFile({
    required String folderUri,
    required String fileName,
    required String content,
  });
}

class AndroidSafSyncTransport implements SyncFolderTransport {
  AndroidSafSyncTransport({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('com.careycarroll.fitness_trainer/auto_backup');

  final MethodChannel _channel;

  @override
  Future<List<String>> listFiles({
    required String folderUri,
    required String prefix,
  }) async {
    final res = await _channel.invokeListMethod<String>('listFolderFiles', {
      'treeUri': folderUri,
      'prefix': prefix,
    });
    return res ?? const [];
  }

  @override
  Future<String?> readFile({
    required String folderUri,
    required String fileName,
  }) {
    return _channel.invokeMethod<String>('readFolderFile', {
      'treeUri': folderUri,
      'fileName': fileName,
    });
  }

  @override
  Future<void> writeFile({
    required String folderUri,
    required String fileName,
    required String content,
  }) async {
    await _channel.invokeMethod<bool>('writeBackupFile', {
      'treeUri': folderUri,
      'fileName': fileName,
      'content': content,
    });
  }
}

class LocalDirectorySyncTransport implements SyncFolderTransport {
  const LocalDirectorySyncTransport();

  @override
  Future<List<String>> listFiles({
    required String folderUri,
    required String prefix,
  }) async {
    final dir = Directory(folderUri);
    if (!await dir.exists()) return const [];
    final names = <String>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.lastWhere(
        (s) => s.isNotEmpty,
        orElse: () => '',
      );
      if (name.startsWith(prefix) && name.endsWith('.json')) {
        names.add(name);
      }
    }
    names.sort();
    return names;
  }

  @override
  Future<String?> readFile({
    required String folderUri,
    required String fileName,
  }) async {
    final file = File('$folderUri/$fileName');
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> writeFile({
    required String folderUri,
    required String fileName,
    required String content,
  }) async {
    final dir = Directory(folderUri);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final tmp = File('$folderUri/$fileName.tmp');
    final target = File('$folderUri/$fileName');
    await tmp.writeAsString(content, flush: true);
    if (await target.exists()) {
      await target.delete();
    }
    await tmp.rename(target.path);
  }
}

class SyncRunReport {
  final String syncedAtIso;
  final String deviceId;
  final int peerCount;
  final int sessionsAdded;
  final int sessionsUpdated;
  final int sessionsDeleted;
  final int skippedCorruptPeers;
  final bool localChanged;
  final String? checkpointPath;

  const SyncRunReport({
    required this.syncedAtIso,
    required this.deviceId,
    required this.peerCount,
    required this.sessionsAdded,
    required this.sessionsUpdated,
    required this.sessionsDeleted,
    required this.skippedCorruptPeers,
    required this.localChanged,
    this.checkpointPath,
  });

  String get summary {
    final parts = <String>[];
    if (sessionsAdded > 0) parts.add('+$sessionsAdded workout${sessionsAdded == 1 ? '' : 's'}');
    if (sessionsUpdated > 0) parts.add('$sessionsUpdated updated');
    if (sessionsDeleted > 0) parts.add('$sessionsDeleted removed');
    if (parts.isEmpty) parts.add('Up to date');
    parts.add('$peerCount peer${peerCount == 1 ? '' : 's'}');
    if (skippedCorruptPeers > 0) parts.add('$skippedCorruptPeers skipped');
    return parts.join(' · ');
  }

  Map<String, dynamic> toJson() => {
        'syncedAtIso': syncedAtIso,
        'deviceId': deviceId,
        'peerCount': peerCount,
        'sessionsAdded': sessionsAdded,
        'sessionsUpdated': sessionsUpdated,
        'sessionsDeleted': sessionsDeleted,
        'skippedCorruptPeers': skippedCorruptPeers,
        'localChanged': localChanged,
        'checkpointPath': checkpointPath,
        'summary': summary,
      };
}

/// Safe folder-based cross-device sync service (`#245`).
///
/// Each device writes **only its own file** (`fitness_trainer_sync_<deviceId>.json`)
/// inside the shared folder, preventing cloud conflict copies, and saves a
/// local pre-merge checkpoint before mutating the local database.
class FolderSyncService {
  FolderSyncService({SyncFolderTransport? transport})
      : _transport = transport ??
            (Platform.isAndroid
                ? AndroidSafSyncTransport()
                : const LocalDirectorySyncTransport());

  static const String filePrefix = 'fitness_trainer_sync_';
  static const String deviceIdKey = 'sync_device_id_v1';
  static const String lastStatusKey = 'sync_last_status_v1';
  static const int maxCheckpoints = 5;
  static const _uuid = Uuid();

  final SyncFolderTransport _transport;

  Future<String> getOrCreateDeviceId(DataRepository repo) async {
    final existing = await repo.getSetting(deviceIdKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }
    final generated = '${Platform.operatingSystem}_${_uuid.v4().substring(0, 8)}';
    await repo.setSetting(deviceIdKey, generated);
    return generated;
  }

  Future<Directory> _checkpointsDir({Directory? overrideDir}) async {
    final base = overrideDir ?? await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/sync_checkpoints');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> createPreMergeCheckpoint(
    BackupPayload localSnapshot, {
    Directory? overrideDir,
  }) async {
    final dir = await _checkpointsDir(overrideDir: overrideDir);
    final stamp = DateFormat('yyyyMMdd_HHmmss_SSS').format(DateTime.now().toUtc());
    final file = File('${dir.path}/pre_sync_checkpoint_$stamp.json');
    await file.writeAsString(localSnapshot.toPrettyJson(), flush: true);

    final existing = await listCheckpoints(overrideDir: overrideDir);
    if (existing.length > maxCheckpoints) {
      for (final old in existing.sublist(maxCheckpoints)) {
        try {
          await old.delete();
        } catch (_) {}
      }
    }
    return file.path;
  }

  Future<List<File>> listCheckpoints({Directory? overrideDir}) async {
    final dir = await _checkpointsDir(overrideDir: overrideDir);
    final files = <File>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File && entity.path.endsWith('.json')) {
        files.add(entity);
      }
    }
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  Future<void> restoreCheckpoint(File file, DataRepository repo) async {
    final raw = await file.readAsString();
    final payload = BackupPayload.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    await repo.applyMergedPayload(payload);
  }

  Future<SyncRunReport> syncNow({
    required DataRepository repo,
    required String folderUri,
    Directory? checkpointOverrideDir,
  }) async {
    final deviceId = await getOrCreateDeviceId(repo);
    final ownFileName = '$filePrefix$deviceId.json';
    final rawLocal = await repo.exportSnapshot();
    final localPayload = rawLocal.copyWith(version: 3, deviceId: deviceId);

    final files = await _transport.listFiles(
      folderUri: folderUri,
      prefix: filePrefix,
    );
    final peerPayloads = <BackupPayload>[];
    var skippedCorrupt = 0;
    for (final name in files) {
      if (name == ownFileName) continue;
      try {
        final rawPeer = await _transport.readFile(
          folderUri: folderUri,
          fileName: name,
        );
        if (rawPeer == null || rawPeer.trim().isEmpty) continue;
        final decoded = jsonDecode(rawPeer) as Map<String, dynamic>;
        peerPayloads.add(BackupPayload.fromJson(decoded));
      } catch (e, st) {
        skippedCorrupt++;
        await DiagnosticLogService.instance.recordError(
          'FolderSync',
          'Skipped corrupt peer file $name: $e',
          st,
        );
      }
    }

    final result = SyncMergeEngine.merge(
      local: localPayload,
      remotes: peerPayloads,
    );

    String? checkpointPath;
    if (result.localChanged) {
      checkpointPath = await createPreMergeCheckpoint(
        localPayload,
        overrideDir: checkpointOverrideDir,
      );
      await repo.applyMergedPayload(result.merged);
    }

    final toWrite = result.merged.copyWith(
      version: 3,
      deviceId: deviceId,
      exportedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await _transport.writeFile(
      folderUri: folderUri,
      fileName: ownFileName,
      content: toWrite.toPrettyJson(),
    );

    final report = SyncRunReport(
      syncedAtIso: toWrite.exportedAt,
      deviceId: deviceId,
      peerCount: peerPayloads.length,
      sessionsAdded: result.sessionsAdded,
      sessionsUpdated: result.sessionsUpdated,
      sessionsDeleted: result.sessionsDeleted,
      skippedCorruptPeers: skippedCorrupt,
      localChanged: result.localChanged,
      checkpointPath: checkpointPath,
    );
    await repo.setSetting(lastStatusKey, jsonEncode(report.toJson()));
    return report;
  }
}

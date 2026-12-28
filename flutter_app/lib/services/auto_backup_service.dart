import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/models/backup_payload.dart';

class AutoBackupService {
  AutoBackupService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.careycarroll.fitness_trainer/auto_backup');

  static const String filePrefix = 'fitness_trainer_backup_';
  final MethodChannel _channel;

  Future<({String uri, String label})?> pickFolder() async {
    final res = await _channel.invokeMapMethod<String, dynamic>('pickBackupFolder');
    if (res == null) return null;
    final uri = res['uri'] as String?;
    final label = (res['label'] as String?) ?? 'Selected Folder';
    if (uri == null || uri.isEmpty) return null;
    return (uri: uri, label: label);
  }

  Future<String> writeDailyBackup({
    required String folderUri,
    required BackupPayload payload,
    int retentionCount = 14,
    DateTime? now,
  }) async {
    final dateStr = DateFormat('yyyy-MM-dd').format(now ?? DateTime.now());
    final fileName = '$filePrefix$dateStr.json';
    await _channel.invokeMethod<bool>('writeBackupFile', {
      'treeUri': folderUri,
      'fileName': fileName,
      'content': payload.toPrettyJson(),
    });
    if (retentionCount > 0) {
      try {
        await _channel.invokeMethod<int>('pruneOldBackups', {
          'treeUri': folderUri,
          'prefix': filePrefix,
          'keepCount': retentionCount,
        });
      } catch (_) {
        // Best-effort pruning; never fail the backup write itself.
      }
    }
    return fileName;
  }
}

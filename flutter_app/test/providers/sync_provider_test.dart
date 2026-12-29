import 'dart:io';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/providers/sync_provider.dart';
import 'package:fitness_trainer/services/auto_backup_service.dart';
import 'package:fitness_trainer/services/folder_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('syncIfDue waits for initial _load() on cold start instead of skipping', () async {
    final tempRoot = await Directory.systemTemp.createTemp('sync_provider_test_');
    final syncDir = await Directory('${tempRoot.path}/shared').create(recursive: true);
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftDataRepository(db);
    addTearDown(() async {
      await db.close();
      if (await tempRoot.exists()) await tempRoot.delete(recursive: true);
    });

    await repo.setSetting('sync_enabled_v1', 'true');
    await repo.setSetting('sync_folder_uri_v1', syncDir.path);
    await repo.setSetting('sync_folder_label_v1', 'shared');
    await repo.setSetting(FolderSyncService.deviceIdKey, 'dev_cold');

    final service = FolderSyncService(transport: const LocalDirectorySyncTransport());
    final notifier = SyncNotifier(repo, service, AutoBackupService());
    addTearDown(notifier.dispose);

    // Immediately call syncIfDue() before _load() has completed.
    expect(notifier.state.enabled, isFalse);
    expect(notifier.state.folderUri, isNull);

    await notifier.syncIfDue();

    expect(notifier.state.enabled, isTrue);
    expect(notifier.state.folderUri, syncDir.path);
    expect(notifier.state.lastSyncAt, isNotNull);
    expect(
      await File('${syncDir.path}/fitness_trainer_sync_dev_cold.json').exists(),
      isTrue,
    );
  });

  test('syncNow waits for initial _load() before checking folderUri', () async {
    final tempRoot = await Directory.systemTemp.createTemp('sync_provider_now_test_');
    final syncDir = await Directory('${tempRoot.path}/shared').create(recursive: true);
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftDataRepository(db);
    addTearDown(() async {
      await db.close();
      if (await tempRoot.exists()) await tempRoot.delete(recursive: true);
    });

    await repo.setSetting('sync_enabled_v1', 'true');
    await repo.setSetting('sync_folder_uri_v1', syncDir.path);
    await repo.setSetting(FolderSyncService.deviceIdKey, 'dev_now');

    final service = FolderSyncService(transport: const LocalDirectorySyncTransport());
    final notifier = SyncNotifier(repo, service, AutoBackupService());
    addTearDown(notifier.dispose);

    final report = await notifier.syncNow();

    expect(report, isNotNull);
    expect(report!.deviceId, 'dev_now');
    expect(notifier.state.lastSummary, isNotNull);
  });
}

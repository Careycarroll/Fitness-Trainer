import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/providers/auto_backup_provider.dart';
import 'package:fitness_trainer/services/auto_backup_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.careycarroll.fitness_trainer/auto_backup');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('writeDailyBackup writes dated JSON v2 file and prunes old backups', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'writeBackupFile') return true;
      if (call.method == 'pruneOldBackups') return 1;
      return null;
    });

    final service = AutoBackupService(channel: channel);
    final fileName = await service.writeDailyBackup(
      folderUri: 'content://test/tree',
      payload: const BackupPayload(version: 2, exportedAt: '2026-12-28T15:00:00Z'),
      retentionCount: 14,
      now: DateTime(2026, 12, 28),
    );

    expect(fileName, 'fitness_trainer_backup_2026-12-28.json');
    expect(calls.length, 2);
    expect(calls[0].method, 'writeBackupFile');
    expect(calls[0].arguments['fileName'], 'fitness_trainer_backup_2026-12-28.json');
    expect(calls[1].method, 'pruneOldBackups');
    expect(calls[1].arguments['keepCount'], 14);
  });

  test('AutoBackupNotifier is a no-op when disabled and records errors safely', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'ACCESS_DENIED', message: 'Permission expired');
    });

    final notifier = AutoBackupNotifier(repo, AutoBackupService(channel: channel));
    await notifier.runBackup();
    expect(notifier.state.lastError, isNull);

    await repo.setSetting('auto_backup_folder_uri', 'content://expired');
    await repo.setSetting('auto_backup_enabled', 'true');
    final notifier2 = AutoBackupNotifier(repo, AutoBackupService(channel: channel));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await notifier2.runBackup();
    expect(notifier2.state.lastError, contains('Permission expired'));
  });
}

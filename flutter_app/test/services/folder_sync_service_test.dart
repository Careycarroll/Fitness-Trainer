import 'dart:io';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/services/folder_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempRoot;
  late Directory syncDir;
  late Directory phoneCheckpoints;
  late Directory tabletCheckpoints;
  late AppDatabase phoneDb;
  late AppDatabase tabletDb;
  late DriftDataRepository phoneRepo;
  late DriftDataRepository tabletRepo;
  late FolderSyncService service;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('fitness_sync_test_');
    syncDir = await Directory('${tempRoot.path}/shared').create(recursive: true);
    phoneCheckpoints = await Directory('${tempRoot.path}/cp_phone').create(recursive: true);
    tabletCheckpoints = await Directory('${tempRoot.path}/cp_tablet').create(recursive: true);

    phoneDb = AppDatabase(NativeDatabase.memory());
    tabletDb = AppDatabase(NativeDatabase.memory());
    phoneRepo = DriftDataRepository(phoneDb);
    tabletRepo = DriftDataRepository(tabletDb);
    await phoneRepo.setSetting(FolderSyncService.deviceIdKey, 'phone_1');
    await tabletRepo.setSetting(FolderSyncService.deviceIdKey, 'tablet_1');

    service = FolderSyncService(transport: const LocalDirectorySyncTransport());
  });

  tearDown(() async {
    await phoneDb.close();
    await tabletDb.close();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('two devices sync bidirectionally via separate per-device files', () async {
    await phoneRepo.importSnapshot(
      const BackupPayload(
        exportedAt: '2026-12-29T10:00:00Z',
        settings: {'sync_device_id_v1': 'phone_1'},
        sessions: [
          BackupSession(
            id: 's_phone',
            date: '2026-12-29',
            title: 'Phone Push',
            status: 'completed',
            completedAt: '2026-12-29T09:45:00Z',
            updatedAt: '2026-12-29T10:00:00Z',
          ),
        ],
        blocks: [BackupBlock(id: 'b_phone', sessionId: 's_phone', orderIndex: 0)],
        sets: [
          BackupSet(
            id: 'st_phone',
            sessionId: 's_phone',
            blockId: 'b_phone',
            exerciseId: 'barbell-bench-press',
            orderIndex: 0,
            weightKg: 90,
            reps: 8,
            isComplete: 1,
          ),
        ],
      ),
    );

    await tabletRepo.importSnapshot(
      const BackupPayload(
        exportedAt: '2026-12-29T10:05:00Z',
        settings: {'sync_device_id_v1': 'tablet_1'},
        sessions: [
          BackupSession(
            id: 's_tablet',
            date: '2026-12-29',
            title: 'Tablet Pull',
            status: 'completed',
            completedAt: '2026-12-29T10:00:00Z',
            updatedAt: '2026-12-29T10:05:00Z',
          ),
        ],
        blocks: [BackupBlock(id: 'b_tablet', sessionId: 's_tablet', orderIndex: 0)],
        sets: [
          BackupSet(
            id: 'st_tablet',
            sessionId: 's_tablet',
            blockId: 'b_tablet',
            exerciseId: 'pull-up',
            orderIndex: 0,
            reps: 10,
            isComplete: 1,
          ),
        ],
      ),
    );

    // Phone writes phone_1 file first.
    final r1 = await service.syncNow(
      repo: phoneRepo,
      folderUri: syncDir.path,
      checkpointOverrideDir: phoneCheckpoints,
    );
    expect(r1.peerCount, 0);
    expect(r1.localChanged, isFalse);

    // Tablet reads phone_1, merges, creates checkpoint, writes tablet_1.
    final r2 = await service.syncNow(
      repo: tabletRepo,
      folderUri: syncDir.path,
      checkpointOverrideDir: tabletCheckpoints,
    );
    expect(r2.peerCount, 1);
    expect(r2.sessionsAdded, 1);
    expect(r2.localChanged, isTrue);
    expect(r2.checkpointPath, isNotNull);

    // Phone reads tablet_1, merges, creates checkpoint, updates phone_1.
    final r3 = await service.syncNow(
      repo: phoneRepo,
      folderUri: syncDir.path,
      checkpointOverrideDir: phoneCheckpoints,
    );
    expect(r3.peerCount, 1);
    expect(r3.sessionsAdded, 1);
    expect(r3.localChanged, isTrue);
    expect(r3.checkpointPath, isNotNull);

    // Both per-device files exist independently in shared folder.
    final fileNames = syncDir
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toList()
      ..sort();
    expect(fileNames, [
      'fitness_trainer_sync_phone_1.json',
      'fitness_trainer_sync_tablet_1.json',
    ]);

    // Both repos have both sessions and keep their own deviceId.
    final phoneSnap = await phoneRepo.exportSnapshot();
    final tabletSnap = await tabletRepo.exportSnapshot();
    expect(phoneSnap.sessions.map((s) => s.id).toList()..sort(), ['s_phone', 's_tablet']);
    expect(tabletSnap.sessions.map((s) => s.id).toList()..sort(), ['s_phone', 's_tablet']);
    expect(await phoneRepo.getSetting(FolderSyncService.deviceIdKey), 'phone_1');
    expect(await tabletRepo.getSetting(FolderSyncService.deviceIdKey), 'tablet_1');
  });

  test('pre-merge checkpoint is created before mutation and restores prior state cleanly', () async {
    await phoneRepo.importSnapshot(
      const BackupPayload(
        exportedAt: '2026-12-29T10:00:00Z',
        settings: {'sync_device_id_v1': 'phone_1'},
        sessions: [
          BackupSession(
            id: 's_initial',
            date: '2026-12-29',
            title: 'Original Local',
            status: 'completed',
            updatedAt: '2026-12-29T10:00:00Z',
          ),
        ],
      ),
    );

    await tabletRepo.importSnapshot(
      const BackupPayload(
        exportedAt: '2026-12-29T11:00:00Z',
        settings: {'sync_device_id_v1': 'tablet_1'},
        sessions: [
          BackupSession(
            id: 's_remote_extra',
            date: '2026-12-29',
            title: 'Added By Peer',
            status: 'completed',
            updatedAt: '2026-12-29T11:00:00Z',
          ),
        ],
      ),
    );
    await service.syncNow(
      repo: tabletRepo,
      folderUri: syncDir.path,
      checkpointOverrideDir: tabletCheckpoints,
    );

    final report = await service.syncNow(
      repo: phoneRepo,
      folderUri: syncDir.path,
      checkpointOverrideDir: phoneCheckpoints,
    );
    expect(report.checkpointPath, isNotNull);
    expect((await phoneRepo.exportSnapshot()).sessions.length, 2);

    final checkpoints = await service.listCheckpoints(overrideDir: phoneCheckpoints);
    expect(checkpoints.length, 1);

    await service.restoreCheckpoint(checkpoints.single, phoneRepo);
    final restored = await phoneRepo.exportSnapshot();
    expect(restored.sessions.map((s) => s.id), ['s_initial']);
  });

  test('malformed peer JSON file is skipped without crashing or corrupting local data', () async {
    await phoneRepo.importSnapshot(
      const BackupPayload(
        exportedAt: '2026-12-29T10:00:00Z',
        settings: {'sync_device_id_v1': 'phone_1'},
        sessions: [
          BackupSession(
            id: 's_safe',
            date: '2026-12-29',
            title: 'Safe Session',
            status: 'completed',
            updatedAt: '2026-12-29T10:00:00Z',
          ),
        ],
      ),
    );

    await File('${syncDir.path}/fitness_trainer_sync_broken_peer.json')
        .writeAsString('{ not valid json !!!');

    final report = await service.syncNow(
      repo: phoneRepo,
      folderUri: syncDir.path,
      checkpointOverrideDir: phoneCheckpoints,
    );

    expect(report.skippedCorruptPeers, 1);
    expect(report.peerCount, 0);
    expect(report.localChanged, isFalse);
    final snap = await phoneRepo.exportSnapshot();
    expect(snap.sessions.map((s) => s.id), ['s_safe']);
  });
}

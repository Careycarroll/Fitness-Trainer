import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftDataRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftDataRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedSessions() async {
    await repo.importSnapshot(
      const BackupPayload(
        exportedAt: '2026-12-29T12:00:00Z',
        sessions: [
          BackupSession(
            id: 's_completed',
            date: '2026-12-28',
            completedAt: '2026-12-28T10:30:00Z',
            title: 'Upper Strength',
            status: 'completed',
            updatedAt: '2026-12-28T10:30:00Z',
          ),
          BackupSession(
            id: 's_planned',
            date: '2026-12-30',
            title: 'Lower Hypertrophy',
            status: 'planned',
            updatedAt: '2026-12-28T09:00:00Z',
          ),
        ],
        blocks: [
          BackupBlock(
            id: 'b_comp',
            sessionId: 's_completed',
            orderIndex: 0,
            blockType: 'straight',
            title: 'Bench Press',
          ),
          BackupBlock(
            id: 'b_plan',
            sessionId: 's_planned',
            orderIndex: 0,
            blockType: 'straight',
            title: 'Squat',
          ),
        ],
        sets: [
          BackupSet(
            id: 'st_comp',
            sessionId: 's_completed',
            blockId: 'b_comp',
            exerciseId: 'barbell-bench-press',
            orderIndex: 0,
            weightKg: 100.0,
            reps: 5,
            isComplete: 1,
            updatedAt: '2026-12-28T10:25:00Z',
          ),
          BackupSet(
            id: 'st_plan',
            sessionId: 's_planned',
            blockId: 'b_plan',
            exerciseId: 'barbell-back-squat',
            orderIndex: 0,
            weightKg: 120.0,
            reps: 6,
            isComplete: 0,
            updatedAt: '2026-12-28T09:00:00Z',
          ),
        ],
      ),
    );
  }

  test('softDeleteSession hides session from active queries and exposes it in trash', () async {
    await seedSessions();

    await repo.softDeleteSession('s_completed');

    final inRange = await repo.watchSessionsInRange('2026-12-01', '2026-12-31').first;
    expect(inRange.map((s) => s.id), ['s_planned']);

    final recent = await repo.watchRecentSessions().first;
    expect(recent.map((s) => s.id), ['s_planned']);

    final completedSets = await repo.watchCompletedSetsWithDate().first;
    expect(completedSets, isEmpty);

    final byExercise = await repo.getCompletedSetsForExercises({'barbell-bench-press'});
    expect(byExercise, isEmpty);

    final deleted = await repo.watchDeletedSessions().first;
    expect(deleted.map((s) => s.id), ['s_completed']);
    expect(deleted.single.status, 'deleted');
  });

  test('restoreSession restores completed vs planned status and restores blocks/sets visibility', () async {
    await seedSessions();

    await repo.softDeleteSession('s_completed');
    await repo.softDeleteSession('s_planned');
    expect((await repo.watchDeletedSessions().first).length, 2);

    await repo.restoreSession('s_completed');
    await repo.restoreSession('s_planned');

    final deleted = await repo.watchDeletedSessions().first;
    expect(deleted, isEmpty);

    final restoredCompleted = await repo.getSessionById('s_completed');
    final restoredPlanned = await repo.getSessionById('s_planned');
    expect(restoredCompleted?.status, 'completed');
    expect(restoredPlanned?.status, 'planned');

    final completedSets = await repo.watchCompletedSetsWithDate().first;
    expect(completedSets.map((e) => e.set.id), ['st_comp']);

    final blocks = await repo.watchBlocks('s_completed').first;
    expect(blocks.map((b) => b.id), ['b_comp']);
  });

  test('permanentlyDeleteSession removes session, cascades blocks/sets, and records tombstone', () async {
    await seedSessions();

    await repo.permanentlyDeleteSession('s_completed');

    expect(await repo.getSessionById('s_completed'), isNull);
    expect(await repo.watchBlocks('s_completed').first, isEmpty);
    expect(await repo.watchSets('s_completed').first, isEmpty);

    final tombstones = await repo.getTombstones();
    expect(tombstones.containsKey('session:s_completed'), isTrue);
  });

  test('purgeExpiredTrash deletes sessions older than 30 days, preserves newer ones, and prunes 90-day tombstones', () async {
    final now = DateTime.utc(2026, 12, 29, 12, 0, 0);
    await repo.importSnapshot(
      const BackupPayload(
        exportedAt: '2026-12-29T12:00:00Z',
        tombstones: {
          'session:ancient_tomb': '2026-09-01T00:00:00Z',
          'session:recent_tomb': '2026-12-01T00:00:00Z',
        },
        sessions: [
          BackupSession(
            id: 's_expired',
            date: '2026-11-20',
            title: 'Old Deleted',
            status: 'deleted',
            updatedAt: '2026-11-20T12:00:00Z', // 39 days old
          ),
          BackupSession(
            id: 's_fresh_deleted',
            date: '2026-12-20',
            title: 'Recent Deleted',
            status: 'deleted',
            updatedAt: '2026-12-20T12:00:00Z', // 9 days old
          ),
          BackupSession(
            id: 's_active',
            date: '2026-12-28',
            title: 'Active Workout',
            status: 'completed',
            completedAt: '2026-12-28T10:00:00Z',
            updatedAt: '2026-12-28T10:00:00Z',
          ),
        ],
      ),
    );

    final purged = await repo.purgeExpiredTrash(
      retention: const Duration(days: 30),
      now: now,
    );

    expect(purged, 1);
    expect(await repo.getSessionById('s_expired'), isNull);
    expect((await repo.getSessionById('s_fresh_deleted'))?.status, 'deleted');
    expect((await repo.getSessionById('s_active'))?.status, 'completed');

    final tombstones = await repo.getTombstones();
    expect(tombstones.containsKey('session:s_expired'), isTrue);
    expect(tombstones.containsKey('session:recent_tomb'), isTrue);
    expect(tombstones.containsKey('session:ancient_tomb'), isFalse);
  });
}

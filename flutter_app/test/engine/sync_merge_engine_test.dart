import 'dart:convert';

import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:fitness_trainer/engine/sync_merge_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('newer remote session overwrites older local session with blocks and sets atomically', () {
    const local = BackupPayload(
      exportedAt: '2026-12-29T10:00:00Z',
      deviceId: 'phone_1',
      sessions: [
        BackupSession(
          id: 's1',
          date: '2026-12-29',
          title: 'Push A (Old)',
          status: 'in_progress',
          updatedAt: '2026-12-29T10:00:00Z',
          deviceId: 'phone_1',
        ),
      ],
      blocks: [
        BackupBlock(id: 'b_old', sessionId: 's1', orderIndex: 0, title: 'Old Block'),
      ],
      sets: [
        BackupSet(
          id: 'st_old',
          sessionId: 's1',
          blockId: 'b_old',
          exerciseId: 'barbell-bench-press',
          orderIndex: 0,
          weightKg: 80,
          reps: 8,
        ),
      ],
    );

    const remote = BackupPayload(
      exportedAt: '2026-12-29T11:00:00Z',
      deviceId: 'tablet_1',
      sessions: [
        BackupSession(
          id: 's1',
          date: '2026-12-29',
          title: 'Push A (Updated)',
          status: 'completed',
          completedAt: '2026-12-29T10:55:00Z',
          updatedAt: '2026-12-29T11:00:00Z',
          deviceId: 'tablet_1',
        ),
      ],
      blocks: [
        BackupBlock(id: 'b_new', sessionId: 's1', orderIndex: 0, title: 'New Block'),
      ],
      sets: [
        BackupSet(
          id: 'st_new_1',
          sessionId: 's1',
          blockId: 'b_new',
          exerciseId: 'barbell-bench-press',
          orderIndex: 0,
          weightKg: 85,
          reps: 6,
          isComplete: 1,
        ),
        BackupSet(
          id: 'st_new_2',
          sessionId: 's1',
          blockId: 'b_new',
          exerciseId: 'barbell-bench-press',
          orderIndex: 1,
          weightKg: 85,
          reps: 5,
          isComplete: 1,
        ),
      ],
    );

    final result = SyncMergeEngine.merge(local: local, remotes: const [remote]);

    expect(result.localChanged, isTrue);
    expect(result.sessionsUpdated, 1);
    expect(result.sessionsAdded, 0);
    expect(result.merged.sessions.single.title, 'Push A (Updated)');
    expect(result.merged.blocks.map((b) => b.id), ['b_new']);
    expect(result.merged.sets.map((s) => s.id), ['st_new_1', 'st_new_2']);
  });

  test('newer local edit beats older remote edit', () {
    const local = BackupPayload(
      exportedAt: '2026-12-29T12:00:00Z',
      deviceId: 'phone_1',
      sessions: [
        BackupSession(
          id: 's1',
          date: '2026-12-29',
          title: 'Local Newer',
          status: 'completed',
          updatedAt: '2026-12-29T12:00:00Z',
          deviceId: 'phone_1',
        ),
      ],
      blocks: [BackupBlock(id: 'b_local', sessionId: 's1', orderIndex: 0)],
    );

    const remote = BackupPayload(
      exportedAt: '2026-12-29T11:00:00Z',
      deviceId: 'tablet_1',
      sessions: [
        BackupSession(
          id: 's1',
          date: '2026-12-29',
          title: 'Remote Older',
          status: 'in_progress',
          updatedAt: '2026-12-29T11:00:00Z',
          deviceId: 'tablet_1',
        ),
      ],
      blocks: [BackupBlock(id: 'b_remote', sessionId: 's1', orderIndex: 0)],
    );

    final result = SyncMergeEngine.merge(local: local, remotes: const [remote]);

    expect(result.localChanged, isFalse);
    expect(result.merged.sessions.single.title, 'Local Newer');
    expect(result.merged.blocks.map((b) => b.id), ['b_local']);
  });

  test('soft-delete propagates when newer and later restore resurrects session', () {
    const activeLocal = BackupPayload(
      exportedAt: '2026-12-29T10:00:00Z',
      deviceId: 'phone_1',
      sessions: [
        BackupSession(
          id: 's1',
          date: '2026-12-29',
          title: 'Leg Day',
          status: 'completed',
          completedAt: '2026-12-29T09:50:00Z',
          updatedAt: '2026-12-29T10:00:00Z',
        ),
      ],
    );

    const deletedRemote = BackupPayload(
      exportedAt: '2026-12-29T11:00:00Z',
      deviceId: 'tablet_1',
      sessions: [
        BackupSession(
          id: 's1',
          date: '2026-12-29',
          title: 'Leg Day',
          status: 'deleted',
          completedAt: '2026-12-29T09:50:00Z',
          updatedAt: '2026-12-29T11:00:00Z',
        ),
      ],
    );

    final deleteMerge = SyncMergeEngine.merge(
      local: activeLocal,
      remotes: const [deletedRemote],
    );
    expect(deleteMerge.localChanged, isTrue);
    expect(deleteMerge.sessionsDeleted, 1);
    expect(deleteMerge.merged.sessions.single.status, 'deleted');

    const restoredRemote = BackupPayload(
      exportedAt: '2026-12-29T12:00:00Z',
      deviceId: 'phone_1',
      sessions: [
        BackupSession(
          id: 's1',
          date: '2026-12-29',
          title: 'Leg Day',
          status: 'completed',
          completedAt: '2026-12-29T09:50:00Z',
          updatedAt: '2026-12-29T12:00:00Z',
        ),
      ],
    );

    final restoreMerge = SyncMergeEngine.merge(
      local: deleteMerge.merged,
      remotes: const [restoredRemote],
    );
    expect(restoreMerge.localChanged, isTrue);
    expect(restoreMerge.sessionsUpdated, 1);
    expect(restoreMerge.merged.sessions.single.status, 'completed');
  });

  test('permanent tombstone blocks resurrection of older remote session', () {
    const localWithTombstone = BackupPayload(
      exportedAt: '2026-12-29T12:00:00Z',
      deviceId: 'phone_1',
      tombstones: {
        'session:s_purged': '2026-12-29T12:00:00Z',
      },
    );

    const staleRemote = BackupPayload(
      exportedAt: '2026-12-29T11:00:00Z',
      deviceId: 'tablet_1',
      sessions: [
        BackupSession(
          id: 's_purged',
          date: '2026-11-01',
          title: 'Ghost Session',
          status: 'completed',
          updatedAt: '2026-11-01T12:00:00Z',
        ),
      ],
      blocks: [BackupBlock(id: 'b_ghost', sessionId: 's_purged', orderIndex: 0)],
      sets: [
        BackupSet(
          id: 'st_ghost',
          sessionId: 's_purged',
          blockId: 'b_ghost',
          exerciseId: 'barbell-back-squat',
          orderIndex: 0,
        ),
      ],
    );

    final result = SyncMergeEngine.merge(
      local: localWithTombstone,
      remotes: const [staleRemote],
    );
    expect(result.merged.sessions, isEmpty);
    expect(result.merged.blocks, isEmpty);
    expect(result.merged.sets, isEmpty);
    expect(result.localChanged, isFalse);
  });

  test('device-local settings are never overwritten while shared settings merge', () {
    const local = BackupPayload(
      exportedAt: '2026-12-29T10:00:00Z',
      deviceId: 'phone_1',
      settings: {
        'sync_device_id_v1': 'phone_1',
        'sync_folder_uri_v1': 'content://phone-folder',
        'active_rest_timer_v1': '{"running":true}',
        'active_wod_timer_v1': '{"running":false}',
        'training_defaults': '{"weightUnit":"lb"}',
      },
    );

    const remote = BackupPayload(
      exportedAt: '2026-12-29T12:00:00Z',
      deviceId: 'tablet_1',
      settings: {
        'sync_device_id_v1': 'tablet_1',
        'sync_folder_uri_v1': 'content://tablet-folder',
        'active_rest_timer_v1': '{"running":false}',
        'active_wod_timer_v1': '{"running":true}',
        'training_defaults': '{"weightUnit":"kg"}',
      },
    );

    final result = SyncMergeEngine.merge(local: local, remotes: const [remote]);

    expect(result.localChanged, isTrue);
    expect(result.merged.settings['sync_device_id_v1'], 'phone_1');
    expect(result.merged.settings['sync_folder_uri_v1'], 'content://phone-folder');
    expect(result.merged.settings['active_rest_timer_v1'], '{"running":true}');
    expect(result.merged.settings['active_wod_timer_v1'], '{"running":false}');
    expect(result.merged.settings['training_defaults'], '{"weightUnit":"kg"}');
  });

  test('BackupPayload parses legacy v2 JSON without v3 sync fields', () {
    const rawV2 = '''
    {
      "version": 2,
      "exportedAt": "2026-10-01T00:00:00Z",
      "sessions": [
        { "id": "s_old", "date": "2026-10-01", "title": "Old Workout" }
      ],
      "sets": [
        { "id": "st_old", "sessionId": "s_old", "blockId": "b_old", "exerciseId": "pull-up", "orderIndex": 0 }
      ],
      "bodyMetrics": [
        { "id": "m_old", "date": "2026-10-01", "weightKg": 80.5 }
      ],
      "meals": [
        { "id": "ml_old", "date": "2026-10-01", "name": "Oats" }
      ]
    }
    ''';

    final parsed = BackupPayload.fromJson(jsonDecode(rawV2) as Map<String, dynamic>);

    expect(parsed.version, 2);
    expect(parsed.deviceId, isNull);
    expect(parsed.tombstones, isEmpty);
    expect(parsed.sessions.single.updatedAt, '');
    expect(parsed.sessions.single.deviceId, isNull);
    expect(parsed.sets.single.updatedAt, '');
    expect(parsed.bodyMetrics.single.updatedAt, '');
    expect(parsed.meals.single.updatedAt, '');
  });
}

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('backup v2 round-trips all 8 tables losslessly', () async {
    final db1 = AppDatabase(NativeDatabase.memory());
    final db2 = AppDatabase(NativeDatabase.memory());
    addTearDown(db1.close);
    addTearDown(db2.close);

    final repo1 = DriftDataRepository(db1);
    final repo2 = DriftDataRepository(db2);

    final seed = BackupPayload(
      version: 2,
      exportedAt: '2026-12-28T12:00:00Z',
      sessions: const [
        BackupSession(
          id: 's1',
          date: '2026-12-28',
          title: 'Upper A',
          status: 'completed',
        ),
      ],
      blocks: const [
        BackupBlock(
          id: 'b1',
          sessionId: 's1',
          orderIndex: 0,
          blockType: 'straight',
          title: 'Main Lift',
        ),
      ],
      sets: const [
        BackupSet(
          id: 'st1',
          sessionId: 's1',
          blockId: 'b1',
          exerciseId: 'barbell-bench-press',
          orderIndex: 0,
          weightKg: 100.0,
          reps: 5,
          isComplete: 1,
        ),
      ],
      profiles: const [
        BackupProfile(
          id: 'home',
          name: 'Home Gym',
          available: ['barbell', 'bench'],
          isCustom: true,
          isActive: true,
        ),
      ],
      settings: const {'app_preferences': '{"weightUnit":"kg"}'},
      templates: const [
        BackupTemplate(
          id: 't1',
          name: 'Push Day',
          summary: 'Bench + OHP',
          exerciseIds: ['barbell-bench-press'],
        ),
      ],
      bodyMetrics: const [
        BackupBodyMetric(id: 'm1', date: '2026-12-28', weightKg: 82.5),
      ],
      meals: const [
        BackupMeal(
          id: 'ml1',
          date: '2026-12-28',
          name: 'Chicken & Rice',
          calories: 650,
          proteinG: 55,
          carbsG: 70,
          fatG: 12,
        ),
      ],
    );

    await repo1.importSnapshot(seed);
    final exported = await repo1.exportSnapshot();
    final encoded = jsonEncode(exported.toJson());
    final decoded = BackupPayload.fromJson(jsonDecode(encoded) as Map<String, dynamic>);

    await repo2.importSnapshot(decoded);
    final roundTripped = await repo2.exportSnapshot();

    expect(roundTripped.version, 3);
    expect(roundTripped.sessions.length, 1);
    expect(roundTripped.sessions.first.title, 'Upper A');
    expect(roundTripped.blocks.length, 1);
    expect(roundTripped.sets.length, 1);
    expect(roundTripped.sets.first.weightKg, 100.0);
    expect(roundTripped.profiles.length, 1);
    expect(roundTripped.profiles.first.available, ['barbell', 'bench']);
    expect(roundTripped.settings['app_preferences'], '{"weightUnit":"kg"}');
    expect(roundTripped.templates.length, 1);
    expect(roundTripped.bodyMetrics.length, 1);
    expect(roundTripped.bodyMetrics.first.weightKg, 82.5);
    expect(roundTripped.meals.length, 1);
    expect(roundTripped.meals.first.calories, 650);
  });

  test('imports legacy Android v2 payload with nullable optional fields losslessly', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);

    const legacyJson = '''
    {
      "version": 2,
      "exportedAt": "2026-10-15T08:30:00Z",
      "sessions": [
        {
          "id": "leg_s1",
          "date": "2026-10-15",
          "startedAt": "2026-10-15T08:00:00Z",
          "completedAt": null,
          "title": "Legacy Push",
          "source": "planner",
          "status": "in_progress",
          "notes": null
        }
      ],
      "blocks": [
        {
          "id": "leg_b1",
          "sessionId": "leg_s1",
          "orderIndex": 0,
          "blockType": "straight",
          "title": "Bench Press",
          "notes": null
        }
      ],
      "sets": [
        {
          "id": "leg_st1",
          "sessionId": "leg_s1",
          "blockId": "leg_b1",
          "exerciseId": "barbell-bench-press",
          "orderIndex": 0,
          "setType": "working",
          "weightKg": 80.0,
          "reps": 8,
          "isComplete": 1,
          "isPr": 0,
          "notes": null
        }
      ],
      "profiles": [
        {
          "id": "commercial-gym",
          "name": "Commercial Gym",
          "available": ["barbell", "dumbbell", "cable"],
          "isCustom": false,
          "isActive": true,
          "updatedAt": "2026-10-01T00:00:00Z"
        }
      ],
      "settings": {
        "training_defaults": "{\\"avoidJoints\\":[\\"knee\\"],\\"known1RmKg\\":{\\"barbell-bench-press\\":105}}"
      },
      "templates": [
        {
          "id": "leg_t1",
          "name": "Classic Push",
          "summary": "Bench focus",
          "exerciseIds": ["barbell-bench-press"],
          "rawTemplateJson": null
        }
      ],
      "bodyMetrics": [
        { "id": "leg_m1", "date": "2026-10-15", "weightKg": 84.2 }
      ],
      "meals": [
        {
          "id": "leg_ml1",
          "date": "2026-10-15",
          "name": "Greek Yogurt",
          "mealSlot": "breakfast",
          "calories": 220,
          "proteinG": 24,
          "carbsG": 16,
          "fatG": 6
        }
      ]
    }
    ''';

    final payload = BackupPayload.fromJson(jsonDecode(legacyJson) as Map<String, dynamic>);
    await repo.importSnapshot(payload);
    final exported = await repo.exportSnapshot();

    expect(exported.sessions.single.id, 'leg_s1');
    expect(exported.sessions.single.completedAt, isNull);
    expect(exported.blocks.single.id, 'leg_b1');
    expect(exported.sets.single.weightKg, 80.0);
    expect(exported.profiles.single.id, 'commercial-gym');
    expect(exported.settings['training_defaults'], contains('avoidJoints'));
    expect(exported.templates.single.rawTemplateJson, isNull);
    expect(exported.bodyMetrics.single.weightKg, 84.2);
    expect(exported.meals.single.proteinG, 24);
  });
}

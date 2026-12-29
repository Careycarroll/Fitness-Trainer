import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:fitness_trainer/services/session_creation_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftDataRepository repo;
  late SessionCreationService service;

  const bench = ExerciseDef(
    id: 'barbell-bench-press',
    name: 'Barbell Bench Press',
    pattern: 'push_h',
    equipment: ['barbell', 'bench'],
    primaryMuscles: ['chest'],
    isCompound: true,
    repLow: 6,
    repHigh: 10,
    restSeconds: 150,
  );
  const catalog = {'barbell-bench-press': bench};
  const prefs = AppPreferencesState(defaultRestSec: 90, defaultRir: 2.0);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftDataRepository(db);
    service = SessionCreationService(repo);
  });

  tearDown(() => db.close());

  test('createEmptySession stores equipmentProfileId and in_progress status', () async {
    final id = await service.createEmptySession(
      isoDate: '2026-12-29',
      title: 'Upper Body',
      equipmentProfileId: 'home-garage',
    );
    final sess = await repo.getSessionById(id);
    expect(sess, isNotNull);
    expect(sess!.title, 'Upper Body');
    expect(sess.status, 'in_progress');
    expect(sess.equipmentProfileId, 'home-garage');
    expect(sess.startedAt, isNotNull);
  });

  test('createFromTemplate restores rawTemplateJson blocks and exact set specs', () async {
    final rawJson = jsonEncode({
      'blocks': [
        {
          'blockType': 'superset',
          'title': 'Push/Pull Pair',
          'exercises': [
            {
              'exerciseId': 'barbell-bench-press',
              'reps': 5,
              'durationSec': null,
              'restSec': 120,
            },
            {
              'exerciseId': 'barbell-bench-press',
              'reps': 8,
              'durationSec': null,
              'restSec': 90,
            },
          ],
        },
      ],
    });
    final tpl = WorkoutTemplate(
      id: 'tpl_1',
      name: 'Rich Template',
      summary: '1 exercise',
      exerciseIdsJson: '["barbell-bench-press"]',
      rawTemplateJson: rawJson,
    );
    final id = await service.createFromTemplate(
      tpl,
      isoDate: '2026-12-29',
      catalog: catalog,
      prefs: prefs,
      equipmentProfileId: 'commercial-gym',
    );
    final blocks = await repo.watchBlocks(id).first;
    final sets = await repo.watchSets(id).first;
    expect(blocks.length, 1);
    expect(blocks.first.blockType, 'superset');
    expect(blocks.first.title, 'Push/Pull Pair');
    expect(sets.length, 2);
    expect(sets[0].reps, 5);
    expect(sets[0].restSec, 120);
    expect(sets[1].reps, 8);
    expect(sets[1].restSec, 90);
  });

  test('createFromTemplate falls back to exerciseIdsJson with 3 working sets', () async {
    const tpl = WorkoutTemplate(
      id: 'tpl_2',
      name: 'Simple Template',
      summary: '1 exercise',
      exerciseIdsJson: '["barbell-bench-press"]',
    );
    final id = await service.createFromTemplate(
      tpl,
      isoDate: '2026-12-29',
      catalog: catalog,
      prefs: prefs,
    );
    final blocks = await repo.watchBlocks(id).first;
    final sets = await repo.watchSets(id).first;
    expect(blocks.length, 1);
    expect(blocks.first.blockType, 'straight');
    expect(sets.length, 3);
    expect(sets.every((s) => s.reps == 6 && s.restSec == 150 && s.rir == 2.0), isTrue);
  });

  test('createFromGeneratedSession interleaves superset rounds and duplicateSession resets flags', () async {
    const gen = GeneratedSession(
      dayLabel: 'Time Crunch Upper',
      blocks: [
        GeneratedBlock(
          blockType: 'superset',
          title: 'Superset A',
          items: [
            GeneratedSetSpec(
              exerciseId: 'barbell-bench-press',
              exerciseName: 'Barbell Bench Press',
              trackingType: 'weight_reps',
              setCount: 2,
              reps: 8,
              rir: 2,
              restSec: 60,
            ),
            GeneratedSetSpec(
              exerciseId: 'barbell-row',
              exerciseName: 'Barbell Row',
              trackingType: 'weight_reps',
              setCount: 2,
              reps: 10,
              rir: 2,
              restSec: 60,
            ),
          ],
        ),
      ],
    );
    final id = await service.createFromGeneratedSession(
      gen,
      isoDate: '2026-12-29',
      source: 'plan',
      status: 'completed',
      equipmentProfileId: 'home-garage',
    );
    final sets = await repo.watchSets(id).first;
    expect(sets.map((s) => s.exerciseId).toList(), [
      'barbell-bench-press',
      'barbell-row',
      'barbell-bench-press',
      'barbell-row',
    ]);

    // Mark complete + PR, then duplicate and verify reset.
    await repo.upsertSets([
      sets.first.toCompanion(false).copyWith(
            isComplete: const Value(1),
            isPr: const Value(1),
            completedAt: const Value('2026-12-29T12:00:00Z'),
          ),
    ]);
    final orig = (await repo.getSessionById(id))!;
    final dupId = await service.duplicateSession(
      orig,
      targetIsoDate: '2026-12-30',
      status: 'planned',
    );
    final dupSets = await repo.watchSets(dupId).first;
    expect(dupSets.length, 4);
    expect(dupSets.every((s) => s.isComplete == 0 && s.isPr == 0 && s.completedAt == null), isTrue);
    expect(dupSets.map((s) => s.exerciseId).toList(), [
      'barbell-bench-press',
      'barbell-row',
      'barbell-bench-press',
      'barbell-row',
    ]);
  });
}

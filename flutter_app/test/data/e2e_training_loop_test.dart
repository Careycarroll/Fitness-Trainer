import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/data_repository.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/engine/engine_defs.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/engine/planner_engine.dart';
import 'package:fitness_trainer/engine/progression_engine.dart';
import 'package:fitness_trainer/engine/session_export_engine.dart';
import 'package:fitness_trainer/engine/sync_merge_engine.dart';
import 'package:fitness_trainer/engine/trends_analytics.dart';
import 'package:fitness_trainer/engine/workout_replay.dart';
import 'package:fitness_trainer/providers/export_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

Directory _resolveDataDir() {
  final direct = Directory('assets/data');
  if (direct.existsSync()) return direct;
  final nested = Directory('flutter_app/assets/data');
  if (nested.existsSync()) return nested;
  throw StateError('Unable to locate assets/data');
}

void main() {
  late EngineDefs defs;

  setUpAll(() async {
    defs = await EngineDefs.loadFromDirectory(_resolveDataDir());
  });

  test('Loop 1: Plan -> Log -> Progression -> Replay -> Trends -> Export', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);
    final catalog = {for (final e in defs.exercises) e.id: e};

    final program = PlannerEngine.generate(
      const PlanRequest(
        styleId: 'hypertrophy',
        daysPerWeek: 4,
        blockWeeks: 4,
        seed: 42,
      ),
      defs,
    );
    final day1 = program.weeks.first.sessions.first;
    final firstItem = day1.blocks.first.items.first;

    const sessionId = 'e2e_s1';
    const sessionDate = '2026-12-29';
    await repo.upsertSession(
      WorkoutSessionsCompanion.insert(
        id: sessionId,
        date: sessionDate,
        startedAt: const Value('2026-12-29T10:00:00Z'),
        completedAt: const Value('2026-12-29T10:55:00Z'),
        title: day1.dayLabel,
        status: const Value('completed'),
        source: const Value('planner'),
        updatedAt: const Value('2026-12-29T10:55:00Z'),
      ),
    );

    final blocksToSave = <WorkoutBlocksCompanion>[];
    final setsToSave = <LoggedSetsCompanion>[];
    for (var bIdx = 0; bIdx < day1.blocks.length; bIdx++) {
      final blk = day1.blocks[bIdx];
      final bId = 'e2e_b$bIdx';
      blocksToSave.add(
        WorkoutBlocksCompanion.insert(
          id: bId,
          sessionId: sessionId,
          orderIndex: bIdx,
          blockType: Value(blk.blockType),
          title: Value(blk.title),
        ),
      );
      var sOrder = 0;
      for (final item in blk.items) {
        final reps = item.reps ?? 10;
        for (var i = 0; i < item.setCount; i++) {
          setsToSave.add(
            LoggedSetsCompanion.insert(
              id: 'e2e_st_${bIdx}_$sOrder',
              sessionId: sessionId,
              blockId: bId,
              exerciseId: item.exerciseId,
              orderIndex: sOrder,
              setType: const Value('working'),
              weightKg: const Value(80.0),
              reps: Value(reps),
              rir: const Value(2.0),
              isComplete: const Value(1),
              isPr: Value(bIdx == 0 && sOrder == 0 ? 1 : 0),
              updatedAt: const Value('2026-12-29T10:55:00Z'),
            ),
          );
          sOrder++;
        }
      }
    }
    await repo.upsertBlocks(blocksToSave);
    await repo.upsertSets(setsToSave);

    final session = await repo.getSessionById(sessionId);
    final savedBlocks = await repo.watchBlocks(sessionId).first;
    final savedSets = await repo.watchSets(sessionId).first;
    expect(session, isNotNull);
    expect(savedSets, isNotEmpty);

    // Progression recommends load bump after hitting top of rep range @ target RIR.
    final hitReps = firstItem.reps ?? 10;
    final rx = ProgressionEngine.prescribeNext(
      exercise: catalog[firstItem.exerciseId]!,
      history: [
        ExerciseSessionSnapshot(
          date: sessionDate,
          topWeightKg: 80.0,
          minReps: hitReps,
          avgReps: hitReps.toDouble(),
          avgRir: 2.0,
          bestE1rmKg: ProgressionEngine.estimateE1rmKg(80.0, hitReps, rir: 2.0),
        ),
      ],
      repMin: hitReps,
      repMax: hitReps,
      targetRir: 2.0,
      unit: 'lb',
    );
    expect(rx.action, ProgressionAction.increaseLoad);
    expect(rx.targetWeightKg, greaterThan(80.0));

    // Replay & Trends agree on session activity.
    final completedWithDate = savedSets
        .map(
          (st) => CompletedSetWithDate(
            set: st,
            sessionDate: sessionDate,
            sessionTitle: session!.title,
          ),
        )
        .toList();
    final replay = buildWorkoutReplay(
      session: session!,
      sessionSets: savedSets,
      allCompletedSetsWithDate: completedWithDate,
      allSessions: [session],
      exercises: catalog,
      landmarks: const {},
      unit: 'lb',
    );
    expect(replay.completedSets, savedSets.length);
    expect(replay.prs.length, 1);
    expect(replay.totalTonnageDisplay, greaterThan(0));

    final e1rmPts = TrendsAnalytics.computeExerciseSeries(
      completedWithDate,
      firstItem.exerciseId,
      'e1rm',
      'lb',
      catalog: catalog,
    );
    expect(e1rmPts, isNotEmpty);
    expect(e1rmPts.first.value, greaterThan(0));

    // Export CSV & Obsidian Markdown.
    final dto = buildExportableSession(
      session: session,
      blocks: savedBlocks,
      sets: savedSets,
      catalog: catalog,
    );
    final csv = SessionExportEngine.toCsv([dto]);
    final md = SessionExportEngine.toObsidianMarkdown(dto);
    expect(csv, contains(SessionExportEngine.csvHeader));
    expect(csv, contains(firstItem.exerciseId));
    expect(md, startsWith('---\n'));
    expect(md, contains('prs: 1'));
  });

  test('Loop 2: Two-device backup/sync/tombstone round-trip with FK integrity', () async {
    final dbA = AppDatabase(NativeDatabase.memory());
    final dbB = AppDatabase(NativeDatabase.memory());
    addTearDown(dbA.close);
    addTearDown(dbB.close);
    final repoA = DriftDataRepository(dbA);
    final repoB = DriftDataRepository(dbB);

    await repoA.upsertSession(
      WorkoutSessionsCompanion.insert(
        id: 'old_s',
        date: '2026-12-20',
        title: 'Old Session',
        status: const Value('completed'),
        updatedAt: const Value('2026-12-20T12:00:00Z'),
        deviceId: const Value('devA'),
      ),
    );
    await repoA.upsertMeal(
      MealLogsCompanion.insert(
        id: 'meal_1',
        date: '2026-12-20',
        name: 'Chicken Bowl',
        calories: const Value(650),
        proteinG: const Value(50),
        updatedAt: const Value('2026-12-20T13:00:00Z'),
        deviceId: const Value('devA'),
      ),
    );
    await repoA.upsertBodyMetric(
      BodyMetricsCompanion.insert(
        id: 'bm_1',
        date: '2026-12-20',
        weightKg: 82.0,
        updatedAt: const Value('2026-12-20T08:00:00Z'),
        deviceId: const Value('devA'),
      ),
    );
    await repoA.upsertCustomExercise(
      CustomExercisesCompanion.insert(
        id: 'custom_ex_1',
        name: 'Cable Viking Press',
        primaryMuscle: 'front_delts',
      ),
    );

    final exportA = await repoA.exportSnapshot();
    await repoB.importSnapshot(exportA);

    // Device B adds a new session and soft-deletes old_s (creating tombstone).
    await repoB.upsertSession(
      WorkoutSessionsCompanion.insert(
        id: 'new_s_b',
        date: '2026-12-29',
        title: 'Lower B',
        status: const Value('completed'),
        updatedAt: const Value('2026-12-29T12:00:00Z'),
        deviceId: const Value('devB'),
      ),
    );
    await repoB.softDeleteSession('old_s');

    final exportB = await repoB.exportSnapshot();
    final merged = SyncMergeEngine.merge(local: exportA, remotes: [exportB]);
    await repoA.applyMergedPayload(merged.merged);

    final sessionsA = await repoA.watchRecentSessions().first;
    final idsA = sessionsA.map((s) => s.id).toSet();
    expect(idsA, contains('new_s_b'));
    expect(idsA, isNot(contains('old_s')));

    final mealsA = await repoA.watchRecentMeals().first;
    expect(mealsA.map((m) => m.id), contains('meal_1'));

    final metricsA = await repoA.watchBodyMetrics().first;
    expect(metricsA.map((m) => m.id), contains('bm_1'));

    final fkViolations = await dbA.customSelect('PRAGMA foreign_key_check').get();
    expect(fkViolations, isEmpty);
  });
}

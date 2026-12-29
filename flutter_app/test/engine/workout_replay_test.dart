import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/data_repository.dart';
import 'package:fitness_trainer/engine/workout_replay.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutSession _session({
  required String id,
  required String title,
  required String date,
  String status = 'completed',
  String? startedAt,
  String? completedAt,
  String? location,
}) =>
    WorkoutSession(
      id: id,
      title: title,
      date: date,
      status: status,
      source: 'manual',
      startedAt: startedAt,
      completedAt: completedAt,
      location: location,
      updatedAt: '',
    );

LoggedSet _set({
  required String id,
  required String sessionId,
  required String exerciseId,
  required double weightKg,
  required int reps,
  int isComplete = 1,
  int isPr = 0,
  String setType = 'working',
  double rir = 2.0,
}) =>
    LoggedSet(
      id: id,
      sessionId: sessionId,
      blockId: 'blk_1',
      exerciseId: exerciseId,
      orderIndex: 0,
      setType: setType,
      weightKg: weightKg,
      reps: reps,
      rir: rir,
      isComplete: isComplete,
      isPr: isPr,
      updatedAt: '',
    );

void main() {
  const dbBench = ExerciseDef(
    id: 'db-bench',
    name: 'DB Bench Press',
    pattern: 'push',
    equipment: ['dumbbell'],
    primaryMuscles: ['chest'],
    secondaryMuscles: ['triceps'],
    loadType: 'dumbbell',
    isCompound: true,
  );
  const bbSquat = ExerciseDef(
    id: 'bb-squat',
    name: 'Barbell Squat',
    pattern: 'squat',
    equipment: ['barbell'],
    primaryMuscles: ['quads'],
    secondaryMuscles: ['glutes'],
    loadType: 'barbell',
    isCompound: true,
  );
  final catalog = {dbBench.id: dbBench, bbSquat.id: bbSquat};

  test('computes duration, tonnage with db x2, PRs, muscle deltas, and markdown', () {
    final s1 = _session(
      id: 's1',
      title: 'Upper A',
      date: '2026-12-28',
      startedAt: '2026-12-28T10:00:00Z',
      completedAt: '2026-12-28T10:54:00Z',
      location: 'Home Gym',
    );
    final sPrev = _session(
      id: 's_prev',
      title: 'Upper A',
      date: '2026-12-21',
    );
    final sessionSets = [
      _set(id: '1', sessionId: 's1', exerciseId: 'db-bench', weightKg: 20, reps: 10, isPr: 1),
      _set(id: '2', sessionId: 's1', exerciseId: 'db-bench', weightKg: 20, reps: 10),
    ];
    final priorSets = [
      CompletedSetWithDate(
        set: _set(id: 'p1', sessionId: 's_prev', exerciseId: 'db-bench', weightKg: 20, reps: 10),
        sessionDate: '2026-12-21',
        sessionTitle: 'Upper A',
      ),
    ];

    final replay = buildWorkoutReplay(
      session: s1,
      sessionSets: sessionSets,
      allCompletedSetsWithDate: [
        ...priorSets,
        for (final s in sessionSets)
          CompletedSetWithDate(set: s, sessionDate: s1.date, sessionTitle: s1.title),
      ],
      allSessions: [s1, sPrev],
      exercises: catalog,
      landmarks: const {'chest': MuscleLandmark(mv: 4, mev: 8, mav: 14, mrv: 20)},
      unit: 'kg',
    );

    expect(replay.durationMinutes, 54);
    expect(replay.completedSets, 2);
    expect(replay.effectiveSets, 2.0);
    // 2 sets * 20 kg * 10 reps * 2 (paired db) = 800 kg
    expect(replay.totalTonnageDisplay, closeTo(800.0, 0.1));
    expect(replay.previousSessionTonnageDisplay, closeTo(400.0, 0.1));
    expect(replay.tonnageDeltaPct, closeTo(100.0, 0.1));
    expect(replay.prs.length, 1);
    expect(replay.prs.first.headerLabel, 'kg per db');
    expect(replay.muscleDeltas.first.muscle, 'chest');
    expect(replay.muscleDeltas.first.addedEffectiveSets, 2.0);
    expect(replay.muscleDeltas.first.weeklyTotalBefore, 0.0);
    expect(replay.muscleDeltas.first.weeklyTotalAfter, 2.0);
    expect(replay.currentStreakWeeks, 2);

    final md = formatReplayMarkdown(replay);
    expect(md, contains('Upper A'));
    expect(md, contains('800 kg'));
    expect(md, contains('DB Bench Press'));
  });

  test('handles first-ever session with null tonnage delta and gap weeks', () {
    final s1 = _session(id: 's1', title: 'Leg Day', date: '2026-12-28');
    final sOld = _session(id: 's_old', title: 'Upper', date: '2026-12-01');
    final sets = [
      _set(id: '1', sessionId: 's1', exerciseId: 'bb-squat', weightKg: 100, reps: 5),
    ];

    final replay = buildWorkoutReplay(
      session: s1,
      sessionSets: sets,
      allCompletedSetsWithDate: [
        CompletedSetWithDate(set: sets.first, sessionDate: s1.date, sessionTitle: s1.title),
      ],
      allSessions: [s1, sOld],
      exercises: catalog,
      landmarks: const {},
      unit: 'kg',
    );

    expect(replay.previousSessionTonnageDisplay, isNull);
    expect(replay.tonnageDeltaPct, isNull);
    expect(replay.currentStreakWeeks, 1);
  });
}

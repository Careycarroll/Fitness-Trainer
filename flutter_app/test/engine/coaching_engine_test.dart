import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/data_repository.dart';
import 'package:fitness_trainer/engine/coaching_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorkoutSession makeSession(String id, String date, {String status = 'completed'}) =>
      WorkoutSession(
        id: id,
        date: date,
        title: 'Workout $id',
        source: 'custom',
        status: status,
        updatedAt: '',
      );

  test('computeWeeklyConsistency buckets Monday-Sunday and keeps streak mid-week', () {
    // Anchor on Wednesday 2026-12-30 (Monday = 2026-12-28)
    final now = DateTime(2026, 12, 30);
    final sessions = [
      // This week: 1/2 (not yet adherent, mid-week)
      makeSession('c1', '2026-12-28'),
      // Last week (2026-12-21..27): 2/2 (adherent)
      makeSession('w1_a', '2026-12-21'),
      makeSession('w1_b', '2026-12-26'),
      // Two weeks ago (2026-12-14..20): 2/2 (adherent)
      makeSession('w2_a', '2026-12-15'),
      makeSession('w2_b', '2026-12-18'),
      // Three weeks ago (2026-12-07..13): 1/2 (not adherent)
      makeSession('w3_a', '2026-12-08'),
      // Planned/deleted ignored
      makeSession('p1', '2026-12-29', status: 'planned'),
      makeSession('d1', '2026-12-29', status: 'deleted'),
    ];

    final summary = CoachingEngine.computeWeeklyConsistency(
      sessions,
      weeklyTarget: 2,
      now: now,
    );

    expect(summary.last8Weeks.length, 8);
    expect(summary.thisWeekCompleted, 1);
    expect(summary.weeklyTarget, 2);
    expect(summary.adherentWeekStreak, 2);
    expect(summary.totalAdherentWeeksLast8, 2);
    expect(summary.last8Weeks.first.weekStartIso, '2026-11-09');
    expect(summary.last8Weeks.last.weekStartIso, '2026-12-28');
  });

  test('detectDetrainingGap triggers at >=10 days and stays silent at <=9 days or empty', () {
    final now = DateTime(2026, 12, 29);

    expect(
      CoachingEngine.detectDetrainingGap(const [], now: now).shouldOfferRamp,
      isFalse,
    );
    expect(
      CoachingEngine.detectDetrainingGap(
        [makeSession('s1', '2026-12-20')],
        now: now,
      ).shouldOfferRamp,
      isFalse,
    );
    final gap = CoachingEngine.detectDetrainingGap(
      [makeSession('s1', '2026-12-19')],
      now: now,
    );
    expect(gap.daysSinceLastWorkout, 10);
    expect(gap.shouldOfferRamp, isTrue);
    expect(gap.loadMultiplier, 0.90);
    expect(gap.trimSetsPerExercise, 1);
  });

  test('buildMesocycleReport aggregates tonnage, PRs, adherence, and top lift e1RM deltas', () {
    const bench = ExerciseDef(
      id: 'bench',
      name: 'Bench Press',
      pattern: 'push_h',
      equipment: ['barbell'],
      primaryMuscles: ['chest'],
      isCompound: true,
    );
    const dbPress = ExerciseDef(
      id: 'db-press',
      name: 'Dumbbell Press',
      pattern: 'push_h',
      equipment: ['dumbbell'],
      primaryMuscles: ['chest'],
      loadType: 'dumbbell',
      isCompound: true,
    );

    final report = CoachingEngine.buildMesocycleReport(
      id: 'm1',
      title: 'Block 1',
      startDate: '2026-12-01',
      endDate: '2026-12-28',
      weeks: 4,
      weeklyTarget: 2,
      sessions: [
        makeSession('s1', '2026-12-02'),
        makeSession('s2', '2026-12-10'),
        makeSession('s3', '2026-12-18'),
        makeSession('s4', '2026-12-25'),
      ],
      completedSets: const [
        CompletedSetWithDate(
          sessionDate: '2026-12-02',
          sessionTitle: 'S1',
          set: LoggedSet(
            id: 'st1',
            sessionId: 's1',
            blockId: 'b1',
            exerciseId: 'bench',
            orderIndex: 0,
            setType: 'working',
            weightKg: 80,
            reps: 5,
            isComplete: 1,
            isPr: 0,
            updatedAt: '',
          ),
        ),
        CompletedSetWithDate(
          sessionDate: '2026-12-25',
          sessionTitle: 'S4',
          set: LoggedSet(
            id: 'st2',
            sessionId: 's4',
            blockId: 'b2',
            exerciseId: 'bench',
            orderIndex: 0,
            setType: 'working',
            weightKg: 90,
            reps: 5,
            isComplete: 1,
            isPr: 1,
            updatedAt: '',
          ),
        ),
        CompletedSetWithDate(
          sessionDate: '2026-12-18',
          sessionTitle: 'S3',
          set: LoggedSet(
            id: 'st3',
            sessionId: 's3',
            blockId: 'b3',
            exerciseId: 'db-press',
            orderIndex: 0,
            setType: 'working',
            weightKg: 25,
            reps: 10, // paired db x2 -> 500 kg
            isComplete: 1,
            isPr: 1,
            updatedAt: '',
          ),
        ),
      ],
      exercises: const {'bench': bench, 'db-press': dbPress},
    );

    expect(report.completedWorkouts, 4);
    expect(report.adherencePct, 50); // 4 / (4*2)
    expect(report.prsHit, 2);
    expect(report.totalTonnageKg, closeTo(400 + 450 + 500, 0.01));
    expect(report.topLiftDeltas.length, 1);
    expect(report.topLiftDeltas.first.exerciseName, 'Bench Press');
    expect(report.topLiftDeltas.first.deltaKg, greaterThan(10));
  });
}

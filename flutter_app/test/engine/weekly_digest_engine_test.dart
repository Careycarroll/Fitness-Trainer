import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/engine/weekly_digest_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = <String, ExerciseDef>{
    'squat': const ExerciseDef(
      id: 'squat',
      name: 'Back Squat',
      primaryMuscles: ['quads'],
      secondaryMuscles: ['glutes'],
    ),
    'bench': const ExerciseDef(
      id: 'bench',
      name: 'Barbell Bench Press',
      primaryMuscles: ['chest'],
      secondaryMuscles: ['triceps'],
    ),
  };

  test('computes sessions, tonnage delta, PRs, MRV alerts, readiness & nutrition', () {
    final digest = WeeklyDigestEngine.compute(
      weekStart: DateTime(2026, 12, 21), // Monday
      sessionsTarget: 3,
      sessions: const [
        DigestSessionInput(id: 's1', dateIso: '2026-12-21', title: 'Lower', status: 'completed'),
        DigestSessionInput(id: 's2', dateIso: '2026-12-23', title: 'Upper', status: 'completed'),
        DigestSessionInput(id: 's3', dateIso: '2026-12-26', title: 'Full', status: 'completed'),
      ],
      sets: [
        // Prior week (Dec 14–20): 1000 kg tonnage
        const DigestSetInput(
          sessionDateIso: '2026-12-15',
          exerciseId: 'squat',
          setType: 'working',
          weightKg: 100,
          reps: 10,
        ),
        // Current week: 18 quads sets -> >= 90% of MRV 20
        for (var i = 0; i < 18; i++)
          DigestSetInput(
            sessionDateIso: '2026-12-21',
            exerciseId: 'squat',
            setType: 'working',
            weightKg: 100,
            reps: 1,
            isPr: i == 0,
          ),
        // Warmup excluded
        const DigestSetInput(
          sessionDateIso: '2026-12-21',
          exerciseId: 'squat',
          setType: 'warmup',
          weightKg: 60,
          reps: 10,
        ),
      ],
      catalog: catalog,
      landmarks: const {
        'quads': DigestLandmarkInput(mev: 8, mrv: 20),
        'chest': DigestLandmarkInput(mev: 8, mrv: 18),
      },
      readinessBySessionId: const {'s1': 80, 's2': 70, 's3': 60},
      mealDays: const [
        DigestMealDayInput(dateIso: '2026-12-21', calories: 2400, proteinG: 180),
        DigestMealDayInput(dateIso: '2026-12-22', calories: 2200, proteinG: 160),
      ],
      targetProteinG: 170,
      adaptiveTdeeNote: 'Adaptive TDEE ~2650 kcal/day',
    );

    expect(digest.weekKey, '2026-W52');
    expect(digest.sessionsCompleted, 3);
    expect(digest.totalWorkingSets, 18);
    expect(digest.totalTonnageKg, 1800);
    expect(digest.priorWeekTonnageDeltaPct, closeTo(80.0, 0.01));
    expect(digest.prs, hasLength(1));
    expect(digest.prs.first.exerciseName, 'Back Squat');
    expect(digest.muscleAlerts.any((a) => a.muscle == 'quads' && a.isHigh), isTrue);
    expect(digest.avgReadinessScore, closeTo(70.0, 0.01));
    expect(digest.nutrition?.daysLogged, 2);
    expect(digest.nutrition?.avgCalories, 2300);
    expect(digest.nutrition?.avgProteinG, 170);
    expect(digest.nutrition?.proteinAdherencePct, 100);
    expect(digest.focusBullets, isNotEmpty);
  });

  test('handles empty week and zero prior tonnage safely', () {
    final digest = WeeklyDigestEngine.compute(
      weekStart: DateTime(2026, 12, 21),
      sessionsTarget: 4,
      sessions: const [],
      sets: const [],
      catalog: catalog,
    );
    expect(digest.sessionsCompleted, 0);
    expect(digest.totalTonnageKg, 0);
    expect(digest.priorWeekTonnageDeltaPct, isNull);
    expect(digest.avgReadinessScore, isNull);
    expect(digest.nutrition, isNull);
  });
}

import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/data_repository.dart';
import 'package:fitness_trainer/engine/fatigue_budget_engine.dart';
import 'package:fitness_trainer/engine/readiness_engine.dart';
import 'package:flutter_test/flutter_test.dart';

ExerciseDef _ex(
  String id, {
  String name = 'Exercise',
  int fatigueCost = 3,
  List<String> primary = const ['quads'],
  List<String> secondary = const [],
}) =>
    ExerciseDef(
      id: id,
      name: name,
      primaryMuscles: primary,
      secondaryMuscles: secondary,
      equipment: const ['barbell'],
      isCompound: true,
      loadType: 'barbell',
      fatigueCost: fatigueCost,
    );

LoggedSet _set({
  required String id,
  required String sessionId,
  required String exerciseId,
  String setType = 'working',
  double? rir = 2,
  int isComplete = 1,
  String? parentSetId,
}) =>
    LoggedSet(
      id: id,
      sessionId: sessionId,
      blockId: 'blk_1',
      exerciseId: exerciseId,
      orderIndex: 0,
      setType: setType,
      weightKg: 100,
      reps: 8,
      rir: rir,
      isComplete: isComplete,
      isPr: 0,
      parentSetId: parentSetId,
      updatedAt: '',
    );

void main() {
  group('FatigueBudgetEngine', () {
    final now = DateTime(2026, 12, 28);
    final squat = _ex(
      'squat',
      name: 'Back Squat',
      fatigueCost: 3,
      primary: const ['quads'],
      secondary: const ['glutes'],
    );
    final catalog = {'squat': squat};

    test('computes per-set fatigue using fatigueCost, setType, and RIR', () {
      final sets = [
        _set(id: 'w', sessionId: 's1', exerciseId: 'squat', setType: 'warmup', rir: 4),
        _set(id: 'd', sessionId: 's1', exerciseId: 'squat', setType: 'drop', rir: 2),
        _set(id: 'r0', sessionId: 's1', exerciseId: 'squat', rir: 0),
        _set(id: 'r2', sessionId: 's1', exerciseId: 'squat', rir: 2),
        _set(id: 'r4', sessionId: 's1', exerciseId: 'squat', rir: 4),
      ];

      final snap = FatigueBudgetEngine.evaluate(
        sessionId: 's1',
        sessionSets: sets,
        allCompletedSetsWithDate: const [],
        exercises: catalog,
        baseBudget: 18,
        now: now,
      );

      // warmup = 0, drop (no parent) = 1.0, r0 = 1.2, r2 = 1.0, r4 (0.5 eff * 0.85) = 0.425
      expect(snap.completedFatigue, closeTo(3.625, 0.001));
      expect(snap.projectedRemainingFatigue, 0.0);
    });

    test('applies readiness multipliers to budget and classifies zones', () {
      final sets = List.generate(
        10,
        (i) => _set(id: 's$i', sessionId: 's1', exerciseId: 'squat', rir: 2),
      );
      // completedFatigue = 10.0

      final peak = FatigueBudgetEngine.evaluate(
        sessionId: 's1',
        sessionSets: sets,
        allCompletedSetsWithDate: const [],
        exercises: catalog,
        baseBudget: 10,
        readinessTier: ReadinessTier.peak,
        now: now,
      );
      expect(peak.effectiveBudget, closeTo(11.0, 0.001));
      expect(peak.currentZone, FatigueZone.nearCap);

      final fatigued = FatigueBudgetEngine.evaluate(
        sessionId: 's1',
        sessionSets: sets,
        allCompletedSetsWithDate: const [],
        exercises: catalog,
        baseBudget: 10,
        readinessTier: ReadinessTier.fatigued,
        now: now,
      );
      expect(fatigued.effectiveBudget, closeTo(8.5, 0.001));
      expect(fatigued.currentZone, FatigueZone.overBudget);
      expect(fatigued.hasTrimRecommendation, isTrue);

      final recovery = FatigueBudgetEngine.evaluate(
        sessionId: 's1',
        sessionSets: sets,
        allCompletedSetsWithDate: const [],
        exercises: catalog,
        baseBudget: 10,
        readinessTier: ReadinessTier.recovery,
        now: now,
      );
      expect(recovery.effectiveBudget, closeTo(7.0, 0.001));
    });

    test('excludes current sessionId from prior 7-day sets to prevent double counting', () {
      final s1 = _set(id: 'cur_1', sessionId: 's_today', exerciseId: 'squat', isComplete: 1);
      final sPrior = _set(id: 'old_1', sessionId: 's_prior', exerciseId: 'squat', isComplete: 1);
      final sTooOld = _set(id: 'too_old', sessionId: 's_old', exerciseId: 'squat', isComplete: 1);

      final snap = FatigueBudgetEngine.evaluate(
        sessionId: 's_today',
        sessionSets: [s1],
        allCompletedSetsWithDate: [
          CompletedSetWithDate(set: s1, sessionDate: '2026-12-28', sessionTitle: 'Today'),
          CompletedSetWithDate(set: sPrior, sessionDate: '2026-12-25', sessionTitle: 'Prior'),
          CompletedSetWithDate(set: sTooOld, sessionDate: '2026-12-20', sessionTitle: 'Old'),
        ],
        exercises: catalog,
        now: now,
      );

      final quads = snap.muscles.firstWhere((m) => m.muscle == 'quads');
      expect(quads.prior7DaySets, closeTo(1.0, 0.001));
      expect(quads.sessionCompletedSets, closeTo(1.0, 0.001));
      expect(quads.currentTotal, closeTo(2.0, 0.001));

      final glutes = snap.muscles.firstWhere((m) => m.muscle == 'glutes');
      expect(glutes.prior7DaySets, closeTo(0.5, 0.001));
      expect(glutes.sessionCompletedSets, closeTo(0.5, 0.001));
      expect(glutes.currentTotal, closeTo(1.0, 0.001));
    });

    test('flags willExceedMrv when remaining sets push a muscle past MRV', () {
      final sDone = _set(id: 'done', sessionId: 's1', exerciseId: 'squat', isComplete: 1);
      final sRem = _set(id: 'rem', sessionId: 's1', exerciseId: 'squat', isComplete: 0);
      final priorSets = List.generate(
        18,
        (i) => CompletedSetWithDate(
          set: _set(id: 'p$i', sessionId: 's_prev', exerciseId: 'squat'),
          sessionDate: '2026-12-26',
          sessionTitle: 'Prev',
        ),
      );

      final snap = FatigueBudgetEngine.evaluate(
        sessionId: 's1',
        sessionSets: [sDone, sRem],
        allCompletedSetsWithDate: priorSets,
        exercises: catalog,
        userLandmarks: {
          'quads': (mv: 6, mev: 8, mav: 14, mrv: 19),
        },
        now: now,
      );

      final quads = snap.muscles.firstWhere((m) => m.muscle == 'quads');
      expect(quads.currentTotal, closeTo(19.0, 0.001));
      expect(quads.projectedTotal, closeTo(20.0, 0.001));
      expect(quads.willExceedMrv, isTrue);
      expect(snap.willExceedMrvCount, 1);
      expect(snap.hasTrimRecommendation, isTrue);
    });
  });
}

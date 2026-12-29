import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/engine/progression_engine.dart';
import 'package:fitness_trainer/engine/readiness_engine.dart';
import 'package:flutter_test/flutter_test.dart';

ExerciseDef _ex(
  String id, {
  String name = 'Bench Press',
  String loadType = 'barbell',
  List<String> equipment = const ['barbell'],
  bool isCompound = true,
}) =>
    ExerciseDef(
      id: id,
      name: name,
      primaryMuscles: const ['chest'],
      equipment: equipment,
      isCompound: isCompound,
      loadType: loadType,
    );

void main() {
  group('ProgressionEngine.prescribeNext', () {
    final bbBench = _ex('bb_bench');
    final dbCurl = _ex(
      'db_curl',
      name: 'Dumbbell Curl',
      loadType: 'dumbbell',
      equipment: const ['dumbbell'],
      isCompound: false,
    );

    test('bumps load by 1 step when all sets hit repMax at target RIR', () {
      final rx = ProgressionEngine.prescribeNext(
        exercise: bbBench,
        history: const [
          ExerciseSessionSnapshot(
            date: '2026-12-27',
            topWeightKg: 83.91458845, // ~185 lb
            minReps: 12,
            avgReps: 12.0,
            avgRir: 2.0,
            bestE1rmKg: 117.5,
          ),
        ],
        repMin: 8,
        repMax: 12,
        targetRir: 2.0,
        unit: 'lb',
        defaultPlateIncrement: 5.0,
      );

      expect(rx.action, ProgressionAction.increaseLoad);
      expect(rx.targetReps, 8);
      expect(rx.targetWeightKg! / 0.45359237, closeTo(190.0, 0.2));
    });

    test('bumps dumbbell load by 2.5 lb step', () {
      final rx = ProgressionEngine.prescribeNext(
        exercise: dbCurl,
        history: const [
          ExerciseSessionSnapshot(
            date: '2026-12-27',
            topWeightKg: 13.6077711, // 30 lb
            minReps: 12,
            avgReps: 12.0,
            avgRir: 2.0,
            bestE1rmKg: 19.0,
          ),
        ],
        repMin: 8,
        repMax: 12,
        targetRir: 2.0,
        unit: 'lb',
      );

      expect(rx.action, ProgressionAction.increaseLoad);
      expect(rx.targetWeightKg! / 0.45359237, closeTo(32.5, 0.2));
    });

    test('adds +1 rep when mid-range reps are hit on target', () {
      final rx = ProgressionEngine.prescribeNext(
        exercise: bbBench,
        history: const [
          ExerciseSessionSnapshot(
            date: '2026-12-27',
            topWeightKg: 83.91458845,
            minReps: 9,
            avgReps: 9.5,
            avgRir: 2.0,
            bestE1rmKg: 110.0,
          ),
        ],
        repMin: 8,
        repMax: 12,
        targetRir: 2.0,
      );

      expect(rx.action, ProgressionAction.increaseReps);
      expect(rx.targetReps, 10);
      expect(rx.targetWeightKg, closeTo(83.91458845, 0.01));
    });

    test('triggers micro-reset after 2 consecutive missed repMin sessions', () {
      final rx = ProgressionEngine.prescribeNext(
        exercise: bbBench,
        history: const [
          ExerciseSessionSnapshot(
            date: '2026-12-27',
            topWeightKg: 90.718474, // 200 lb
            minReps: 6,
            avgReps: 6.5,
            avgRir: 0.5,
            bestE1rmKg: 110.0,
          ),
          ExerciseSessionSnapshot(
            date: '2026-12-20',
            topWeightKg: 90.718474,
            minReps: 7,
            avgReps: 7.0,
            avgRir: 0.5,
            bestE1rmKg: 111.0,
          ),
        ],
        repMin: 8,
        repMax: 12,
        targetRir: 2.0,
        unit: 'lb',
        defaultPlateIncrement: 5.0,
      );

      expect(rx.action, ProgressionAction.deload);
      expect(rx.targetWeightKg! / 0.45359237, closeTo(190.0, 0.2));
    });

    test('seeds working weight from known1RmKg when no history exists', () {
      final rx = ProgressionEngine.prescribeNext(
        exercise: bbBench,
        history: const [],
        repMin: 8,
        repMax: 12,
        targetRir: 2.0,
        unit: 'lb',
        known1RmKg: 100.0,
      );

      expect(rx.action, ProgressionAction.seedFrom1Rm);
      expect(rx.targetWeightKg, isNotNull);
      expect(rx.targetWeightKg!, greaterThan(50.0));
    });
  });

  group('ProgressionEngine.assessReactiveDeload', () {
    final now = DateTime(2026, 12, 28);

    test('returns none when signals are healthy', () {
      final res = ProgressionEngine.assessReactiveDeload(
        historyByExercise: const {},
        readinessCheckIns: const [
          ReadinessCheckIn(
            sessionId: 's1',
            date: '2026-12-27',
            sleep: 5,
            soreness: 2,
            energy: 4,
            score: 83,
            tier: ReadinessTier.peak,
            recordedAt: '2026-12-27T10:00:00Z',
          ),
        ],
        weeklyMuscleSets: const {'quads': 12},
        landmarks: const {
          'quads': VolumeLandmarkDef(mv: 6, mev: 8, mav: 14, mrv: 20),
        },
        now: now,
      );

      expect(res.severity, DeloadSeverity.none);
      expect(res.shouldDeload, isFalse);
    });

    test('returns recommended when 2+ signals trigger', () {
      final res = ProgressionEngine.assessReactiveDeload(
        historyByExercise: const {},
        readinessCheckIns: const [
          ReadinessCheckIn(
            sessionId: 's1',
            date: '2026-12-27',
            sleep: 2,
            soreness: 5,
            energy: 2,
            score: 25,
            tier: ReadinessTier.recovery,
            recordedAt: '2026-12-27T10:00:00Z',
          ),
          ReadinessCheckIn(
            sessionId: 's2',
            date: '2026-12-25',
            sleep: 2,
            soreness: 4,
            energy: 3,
            score: 42,
            tier: ReadinessTier.fatigued,
            recordedAt: '2026-12-25T10:00:00Z',
          ),
        ],
        weeklyMuscleSets: const {'quads': 22, 'chest': 23},
        landmarks: const {
          'quads': VolumeLandmarkDef(mv: 6, mev: 8, mav: 14, mrv: 20),
          'chest': VolumeLandmarkDef(mv: 6, mev: 8, mav: 14, mrv: 20),
        },
        now: now,
      );

      expect(res.severity, DeloadSeverity.recommended);
      expect(res.shouldDeload, isTrue);
      expect(res.reasons.length, 2);
    });
  });
}

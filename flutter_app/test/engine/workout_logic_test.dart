import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/engine/progression_engine.dart';
import 'package:fitness_trainer/engine/workout_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Units & formatting', () {
    test('kg <-> lb round-trip and formatNum', () {
      expect(WorkoutLogic.kgToDisplay(100, 'kg'), 100.0);
      expect(WorkoutLogic.kgToDisplay(100, 'lb'), closeTo(220.5, 0.1));
      expect(WorkoutLogic.displayToKg(135, 'lb')!, closeTo(61.235, 0.01));
      expect(WorkoutLogic.formatNum(100.0), '100');
      expect(WorkoutLogic.formatNum(22.5), '22.5');
    });
  });

  group('estimate1RmKg', () {
    test('handles 1, 5, 10, 12, and caps 15 & 20 reps at 12-rep Epley', () {
      expect(WorkoutLogic.estimate1RmKg(0, 5), 0.0);
      expect(WorkoutLogic.estimate1RmKg(100, 0), 0.0);
      expect(WorkoutLogic.estimate1RmKg(100, 1), 100.0);
      expect(WorkoutLogic.estimate1RmKg(100, 5), closeTo(116.67, 0.01));
      expect(WorkoutLogic.estimate1RmKg(100, 10), closeTo(133.33, 0.01));
      final at12 = WorkoutLogic.estimate1RmKg(100, 12);
      expect(at12, closeTo(140.0, 0.01));
      expect(WorkoutLogic.estimate1RmKg(100, 15), at12);
      expect(WorkoutLogic.estimate1RmKg(100, 20), at12);
    });
  });

  group('Plate math', () {
    test('matches equipment bar weight and returns null for non-plate-loaded implements', () {
      expect(
        WorkoutLogic.formatInlinePlates(135, 'lb', equipment: ['barbell']),
        '45 per side on a 45 lb bar',
      );
      expect(
        WorkoutLogic.formatInlinePlates(135, 'lb', equipment: ['trap_bar']),
        '45 per side on a 45 lb bar',
      );
      expect(
        WorkoutLogic.formatInlinePlates(65, 'lb', equipment: ['ez_bar']),
        '10 + 10 per side on a 25 lb bar',
      );
      expect(
        WorkoutLogic.formatInlinePlates(180, 'lb', equipment: ['leg_press']),
        '45 + 45 per side',
      );
      expect(WorkoutLogic.formatInlinePlates(50, 'lb', equipment: ['dumbbell']), isNull);
      expect(WorkoutLogic.formatInlinePlates(50, 'lb', equipment: ['kettlebell']), isNull);
      expect(WorkoutLogic.formatInlinePlates(50, 'lb', equipment: ['cable']), isNull);
      expect(WorkoutLogic.formatInlinePlates(0, 'lb', equipment: ['bodyweight']), isNull);
    });
  });

  group('rankSubstitutes', () {
    test('ranks same family+pattern first and filters avoidJoints & equipment', () {
      const target = ExerciseDef(
        id: 'back-squat',
        name: 'Back Squat',
        pattern: 'squat',
        equipment: ['barbell'],
        primaryMuscles: ['quads'],
        exerciseFamily: 'squat_bilateral',
        jointLoad: ['knee'],
      );
      const sameFamily = ExerciseDef(
        id: 'front-squat',
        name: 'Front Squat',
        pattern: 'squat',
        equipment: ['barbell'],
        primaryMuscles: ['quads'],
        exerciseFamily: 'squat_bilateral',
        jointLoad: ['wrist'],
      );
      const samePattern = ExerciseDef(
        id: 'goblet-squat',
        name: 'Goblet Squat',
        pattern: 'squat',
        equipment: ['dumbbell'],
        primaryMuscles: ['quads'],
      );
      const avoided = ExerciseDef(
        id: 'split-squat',
        name: 'Split Squat',
        pattern: 'lunge',
        equipment: ['dumbbell'],
        primaryMuscles: ['quads'],
        jointLoad: ['knee'],
      );
      const muscleOnly = ExerciseDef(
        id: 'leg-ext',
        name: 'Leg Extension',
        pattern: 'isolation',
        equipment: ['machine'],
        primaryMuscles: ['quads'],
      );

      final ranked = WorkoutLogic.rankSubstitutes(
        target: target,
        catalog: const [target, muscleOnly, avoided, samePattern, sameFamily],
        availableEquipment: const {'barbell', 'dumbbell', 'machine'},
        avoidJoints: const {'knee'},
      );
      expect(ranked.map((e) => e.id).toList(), ['front-squat', 'goblet-squat', 'leg-ext']);
    });
  });

  group('Conditioning state', () {
    test('emom, amrap, tabata, circuit, for_time', () {
      final emom = WorkoutLogic.computeConditioningState(
        mode: 'emom',
        elapsedSec: 65,
        roundsTarget: 4,
        movements: const ['A', 'B'],
        roundLabels: const ['10 A', '15 B'],
      );
      expect(emom.currentRound, 2);
      expect(emom.displayClock, '00:55');
      expect(emom.currentMovement, '15 B');

      final amrap = WorkoutLogic.computeConditioningState(
        mode: 'amrap',
        elapsedSec: 120,
        timeCapSec: 600,
        movements: const ['Run', 'Burpees'],
        roundLabels: const [],
      );
      expect(amrap.displayClock, '08:00');
      expect(amrap.completed, isFalse);

      final tabata = WorkoutLogic.computeConditioningState(
        mode: 'tabata',
        elapsedSec: 22,
        roundsTarget: 8,
        movements: const ['Jump Squat'],
        roundLabels: const [],
      );
      expect(tabata.phase, 'rest');
      expect(tabata.displayClock, '00:08');

      final circuit = WorkoutLogic.computeConditioningState(
        mode: 'circuit',
        elapsedSec: 35,
        roundsTarget: 2,
        movements: const ['S1', 'S2'],
        roundLabels: const [],
        intervalWorkSec: 30,
        intervalRestSec: 15,
      );
      expect(circuit.phase, 'rest');
      expect(circuit.currentRound, 1);

      final forTime = WorkoutLogic.computeConditioningState(
        mode: 'for_time',
        elapsedSec: 90,
        timeCapSec: 300,
        movements: const ['Row'],
        roundLabels: const [],
      );
      expect(forTime.displayClock, '01:30');
      expect(forTime.completed, isFalse);
    });
  });

  group('Set badges & ADR-040 effective weight', () {
    test('setTypeBadge and effectiveSetWeight', () {
      expect(WorkoutLogic.setTypeBadge('warmup', null, 1), 'W');
      expect(WorkoutLogic.setTypeBadge('drop', 2, 1), 'D2');
      expect(WorkoutLogic.setTypeBadge('myorep', 1, 1), 'M1');
      expect(WorkoutLogic.setTypeBadge('rest_pause', 1, 1), 'RP1');
      expect(WorkoutLogic.setTypeBadge('cluster', 1, 1), 'C1');
      expect(WorkoutLogic.setTypeBadge('backoff', null, 1), 'B');
      expect(WorkoutLogic.setTypeBadge('failure', null, 1), 'F');
      expect(WorkoutLogic.setTypeBadge('amrap', null, 3), '3+');
      expect(WorkoutLogic.setTypeBadge('working', null, 2), 'S2');

      expect(WorkoutLogic.effectiveSetWeight('warmup', 2), 0.0);
      expect(WorkoutLogic.effectiveSetWeight('drop', 0, hasParent: true), 0.5);
      expect(WorkoutLogic.effectiveSetWeight('backoff', 2), 0.5);
      expect(WorkoutLogic.effectiveSetWeight('working', 4.5), 0.5);
      expect(WorkoutLogic.effectiveSetWeight('working', 2), 1.0);
    });
  });

  group('Per-dumbbell header, increment & tonnage multiplier (#208)', () {
    const dbBench = ExerciseDef(
      id: 'db-bench',
      name: 'DB Bench Press',
      pattern: 'push',
      equipment: ['dumbbell'],
      primaryMuscles: ['chest'],
      loadType: 'dumbbell',
      isCompound: true,
    );
    const gobletSquat = ExerciseDef(
      id: 'goblet-squat',
      name: 'Goblet Squat',
      pattern: 'squat',
      equipment: ['dumbbell'],
      primaryMuscles: ['quads'],
      loadType: 'dumbbell',
      isCompound: true,
    );
    const singleArmRow = ExerciseDef(
      id: 'one-arm-row',
      name: 'Single-Arm DB Row',
      pattern: 'pull',
      equipment: ['dumbbell'],
      primaryMuscles: ['lats'],
      loadType: 'dumbbell',
      isCompound: true,
      unilateral: true,
    );
    const kbSwing = ExerciseDef(
      id: 'kb-swing',
      name: 'Kettlebell Swing',
      pattern: 'hinge',
      equipment: ['kettlebell'],
      primaryMuscles: ['glutes'],
      loadType: 'kettlebell',
      isCompound: true,
    );
    const barbellSquat = ExerciseDef(
      id: 'bb-squat',
      name: 'Barbell Back Squat',
      pattern: 'squat',
      equipment: ['barbell'],
      primaryMuscles: ['quads'],
      loadType: 'barbell',
      isCompound: true,
    );
    const cableCurl = ExerciseDef(
      id: 'cable-curl',
      name: 'Cable Curl',
      pattern: 'isolation',
      equipment: ['cable'],
      primaryMuscles: ['biceps'],
      loadType: 'cable',
      isCompound: false,
    );

    test('weightHeaderLabel returns per db / per kb / plain unit', () {
      expect(WorkoutLogic.weightHeaderLabel(dbBench, 'lb'), 'lb per db');
      expect(WorkoutLogic.weightHeaderLabel(dbBench, 'kg'), 'kg per db');
      expect(WorkoutLogic.weightHeaderLabel(kbSwing, 'lb'), 'lb per kb');
      expect(WorkoutLogic.weightHeaderLabel(kbSwing, 'kg'), 'kg per kb');
      expect(WorkoutLogic.weightHeaderLabel(barbellSquat, 'lb'), 'lb');
      expect(WorkoutLogic.weightHeaderLabel(cableCurl, 'kg'), 'kg');
    });

    test('weightStepFor respects customStep, db/iso defaults, and plateIncrement', () {
      expect(
        WorkoutLogic.weightStepFor(dbBench, 'lb', customStep: 5.0),
        5.0,
      );
      expect(
        WorkoutLogic.weightStepFor(dbBench, 'lb'),
        2.5,
      );
      expect(
        WorkoutLogic.weightStepFor(dbBench, 'kg'),
        1.0,
      );
      expect(
        WorkoutLogic.weightStepFor(cableCurl, 'lb'),
        2.5,
      );
      expect(
        WorkoutLogic.weightStepFor(barbellSquat, 'lb', defaultPlateIncrement: 5.0),
        5.0,
      );
      expect(
        WorkoutLogic.weightStepFor(barbellSquat, 'lb', defaultPlateIncrement: 10.0),
        10.0,
      );
      expect(
        WorkoutLogic.weightStepFor(barbellSquat, 'kg', defaultPlateIncrement: 2.5),
        2.5,
      );
    });

    test('volumeLoadMultiplier defaults to 2.0 for pairs, 1.0 for single-implement, and respects override', () {
      expect(WorkoutLogic.volumeLoadMultiplier(dbBench), 2.0);
      expect(WorkoutLogic.volumeLoadMultiplier(dbBench, countBothOverride: false), 1.0);
      expect(WorkoutLogic.volumeLoadMultiplier(gobletSquat), 1.0);
      expect(WorkoutLogic.volumeLoadMultiplier(gobletSquat, countBothOverride: true), 2.0);
      expect(WorkoutLogic.volumeLoadMultiplier(singleArmRow), 1.0);
      expect(WorkoutLogic.volumeLoadMultiplier(barbellSquat), 1.0);
    });
  });

  group('RIR-aware e1RM (#231)', () {
    test('treats null RIR as 0, scales with RIR, caps effective reps at 12, and matches ProgressionEngine', () {
      expect(
        WorkoutLogic.estimate1RmKg(100, 5),
        closeTo(WorkoutLogic.estimate1RmKg(100, 5, rir: 0), 0.0001),
      );
      expect(
        WorkoutLogic.estimate1RmKg(100, 5),
        closeTo(100 * (1 + 5 / 30), 0.0001),
      );
      expect(
        WorkoutLogic.estimate1RmKg(100, 5, rir: 2),
        closeTo(100 * (1 + 7 / 30), 0.0001),
      );
      expect(
        WorkoutLogic.estimate1RmKg(100, 5, rir: 2),
        greaterThan(WorkoutLogic.estimate1RmKg(100, 5, rir: 0)),
      );
      expect(
        WorkoutLogic.estimate1RmKg(100, 10, rir: 4),
        closeTo(WorkoutLogic.estimate1RmKg(100, 12, rir: 0), 0.0001),
      );
      expect(
        ProgressionEngine.estimateE1rmKg(100, 6, rir: 2),
        equals(WorkoutLogic.estimate1RmKg(100, 6, rir: 2)),
      );
    });
  });

  group('adaptiveRestSeconds (#260)', () {
    test('returns 0 delta when disabled, warmup, or actualRir >= targetRir', () {
      expect(
        WorkoutLogic.adaptiveRestSeconds(
          baseRestSec: 120,
          actualRir: 0,
          targetRir: 2,
          isCompound: true,
          enabled: false,
        ),
        (restSec: 120, deltaSec: 0),
      );
      expect(
        WorkoutLogic.adaptiveRestSeconds(
          baseRestSec: 120,
          actualRir: 0,
          targetRir: 2,
          isCompound: true,
          enabled: true,
          setType: 'warmup',
        ),
        (restSec: 120, deltaSec: 0),
      );
      expect(
        WorkoutLogic.adaptiveRestSeconds(
          baseRestSec: 120,
          actualRir: 2,
          targetRir: 2,
          isCompound: true,
          enabled: true,
        ),
        (restSec: 120, deltaSec: 0),
      );
    });

    test('adds +30s/RIR on compounds, +15s/RIR on isolations, and caps at +90s / 600s', () {
      expect(
        WorkoutLogic.adaptiveRestSeconds(
          baseRestSec: 120,
          actualRir: 0,
          targetRir: 2,
          isCompound: true,
          enabled: true,
        ),
        (restSec: 180, deltaSec: 60),
      );
      expect(
        WorkoutLogic.adaptiveRestSeconds(
          baseRestSec: 60,
          actualRir: 0,
          targetRir: 2,
          isCompound: false,
          enabled: true,
        ),
        (restSec: 90, deltaSec: 30),
      );
      expect(
        WorkoutLogic.adaptiveRestSeconds(
          baseRestSec: 180,
          actualRir: 0,
          targetRir: 5,
          isCompound: true,
          enabled: true,
        ),
        (restSec: 270, deltaSec: 90),
      );
      expect(
        WorkoutLogic.adaptiveRestSeconds(
          baseRestSec: 570,
          actualRir: 0,
          targetRir: 4,
          isCompound: true,
          enabled: true,
        ),
        (restSec: 600, deltaSec: 30),
      );
    });
  });

  group('Conditioning completedWorkSteps & circuit queue rotation', () {
    test('tracks completedWorkSteps for circuit, tabata, emom, and leaves amrap at 0', () {
      // Circuit: 30s work / 30s rest, 2 stations x 2 rounds (4 total steps)
      final cWork0 = WorkoutLogic.computeConditioningState(
        mode: 'circuit',
        elapsedSec: 10,
        roundsTarget: 2,
        movements: const ['30s Goblet Squat', '30s Push-Up'],
        roundLabels: const [],
        intervalWorkSec: 30,
        intervalRestSec: 30,
      );
      expect(cWork0.completedWorkSteps, 0);

      final cRest0 = WorkoutLogic.computeConditioningState(
        mode: 'circuit',
        elapsedSec: 35,
        roundsTarget: 2,
        movements: const ['30s Goblet Squat', '30s Push-Up'],
        roundLabels: const [],
        intervalWorkSec: 30,
        intervalRestSec: 30,
      );
      expect(cRest0.phase, 'rest');
      expect(cRest0.completedWorkSteps, 1);

      final cDone = WorkoutLogic.computeConditioningState(
        mode: 'circuit',
        elapsedSec: 240,
        roundsTarget: 2,
        movements: const ['30s Goblet Squat', '30s Push-Up'],
        roundLabels: const [],
        intervalWorkSec: 30,
        intervalRestSec: 30,
      );
      expect(cDone.completed, isTrue);
      expect(cDone.completedWorkSteps, 4);

      // Tabata: 20s work / 10s rest
      final tRest = WorkoutLogic.computeConditioningState(
        mode: 'tabata',
        elapsedSec: 22,
        roundsTarget: 8,
        movements: const ['Jump Squat'],
        roundLabels: const [],
      );
      expect(tRest.completedWorkSteps, 1);

      // EMOM: increments on each minute rollover
      final eMin2 = WorkoutLogic.computeConditioningState(
        mode: 'emom',
        elapsedSec: 65,
        roundsTarget: 4,
        movements: const ['A', 'B'],
        roundLabels: const ['10 A', '15 B'],
      );
      expect(eMin2.completedWorkSteps, 1);

      // AMRAP stays 0 (manual)
      final amrap = WorkoutLogic.computeConditioningState(
        mode: 'amrap',
        elapsedSec: 180,
        timeCapSec: 600,
        movements: const ['Burpees'],
        roundLabels: const [],
      );
      expect(amrap.completedWorkSteps, 0);
    });

    test('orderBlockSetsForExecution rotates circuit sets round-by-round and keeps straight order', () {
      LoggedSet mkSet(String id, String blockId, String exId, int idx, {String type = 'working'}) =>
          LoggedSet(
            id: id,
            sessionId: 's1',
            blockId: blockId,
            exerciseId: exId,
            orderIndex: idx,
            setType: type,
            durationSec: 30,
            isComplete: 0,
            isPr: 0,
            updatedAt: '',
          );

      final circuitSets = [
        mkSet('a1', 'b1', 'goblet-squat', 0),
        mkSet('a2', 'b1', 'goblet-squat', 1),
        mkSet('b1', 'b1', 'push-up', 2),
        mkSet('b2', 'b1', 'push-up', 3),
        mkSet('c1', 'b1', 'rdl', 4),
        mkSet('c2', 'b1', 'rdl', 5),
      ];

      final rotated = WorkoutLogic.orderBlockSetsForExecution<LoggedSet>(
        blockType: 'circuit',
        blockSets: circuitSets,
        idOf: (s) => s.id,
        exerciseIdOf: (s) => s.exerciseId,
        setTypeOf: (s) => s.setType,
        parentSetIdOf: (s) => s.parentSetId,
      );
      expect(
        rotated.map((s) => s.id).toList(),
        ['a1', 'b1', 'c1', 'a2', 'b2', 'c2'],
      );

      final straight = WorkoutLogic.orderBlockSetsForExecution<LoggedSet>(
        blockType: 'straight',
        blockSets: circuitSets,
        idOf: (s) => s.id,
        exerciseIdOf: (s) => s.exerciseId,
        setTypeOf: (s) => s.setType,
        parentSetIdOf: (s) => s.parentSetId,
      );
      expect(
        straight.map((s) => s.id).toList(),
        ['a1', 'a2', 'b1', 'b2', 'c1', 'c2'],
      );
    });
  });
}

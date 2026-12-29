import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/engine/autoregulation_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const squat = ExerciseDef(
    id: 'back-squat',
    name: 'Back Squat',
    equipment: ['barbell'],
    loadType: 'barbell',
    isCompound: true,
  );

  test('bumps weight when RIR overshoots target by >= 2.0', () {
    final s = AutoregulationEngine.evaluateNextSet(
      blockId: 'b1',
      exercise: squat,
      setType: 'working',
      parentSetId: null,
      weightKg: 200 / 2.2046226218,
      actualRir: 4.0,
      targetRir: 2.0,
      remainingWorkingSetCount: 2,
      unit: 'lb',
      step: 5.0,
    );
    expect(s, isNotNull);
    expect(s!.direction, AutoregulationDirection.increase);
    expect(s.suggestedDisplay, 205.0);
    expect(s.affectedSetCount, 2);
  });

  test('drops weight when RIR undershoots target or hits failure', () {
    final s = AutoregulationEngine.evaluateNextSet(
      blockId: 'b1',
      exercise: squat,
      setType: 'working',
      parentSetId: null,
      weightKg: 200 / 2.2046226218,
      actualRir: 0.0,
      targetRir: 2.5,
      remainingWorkingSetCount: 3,
      unit: 'lb',
      step: 5.0,
    );
    expect(s, isNotNull);
    expect(s!.direction, AutoregulationDirection.decrease);
    expect(s.suggestedDisplay, 185.0);
  });

  test('returns null on target, warmup, child set, zero weight, or no remaining sets', () {
    // On target
    expect(
      AutoregulationEngine.evaluateNextSet(
        blockId: 'b1',
        exercise: squat,
        setType: 'working',
        parentSetId: null,
        weightKg: 90,
        actualRir: 2.0,
        targetRir: 2.0,
        remainingWorkingSetCount: 2,
      ),
      isNull,
    );
    // Warmup
    expect(
      AutoregulationEngine.evaluateNextSet(
        blockId: 'b1',
        exercise: squat,
        setType: 'warmup',
        parentSetId: null,
        weightKg: 60,
        actualRir: 5.0,
        targetRir: 2.0,
        remainingWorkingSetCount: 2,
      ),
      isNull,
    );
    // Drop-set child
    expect(
      AutoregulationEngine.evaluateNextSet(
        blockId: 'b1',
        exercise: squat,
        setType: 'working',
        parentSetId: 'p1',
        weightKg: 60,
        actualRir: 5.0,
        targetRir: 2.0,
        remainingWorkingSetCount: 2,
      ),
      isNull,
    );
    // No remaining sets
    expect(
      AutoregulationEngine.evaluateNextSet(
        blockId: 'b1',
        exercise: squat,
        setType: 'working',
        parentSetId: null,
        weightKg: 90,
        actualRir: 5.0,
        targetRir: 2.0,
        remainingWorkingSetCount: 0,
      ),
      isNull,
    );
  });
}

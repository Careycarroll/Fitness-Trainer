import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/engine/load_translation_engine.dart';
import 'package:fitness_trainer/engine/plate_inventory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const barbellBench = ExerciseDef(
    id: 'bench',
    name: 'Barbell Bench Press',
    equipment: ['barbell', 'bench'],
    loadType: 'barbell',
    primaryMuscles: ['chest'],
    isCompound: true,
  );
  const dbBench = ExerciseDef(
    id: 'db-bench',
    name: 'Dumbbell Bench Press',
    equipment: ['dumbbell', 'bench'],
    loadType: 'dumbbell',
    primaryMuscles: ['chest'],
    isCompound: true,
  );
  const barbellSquat = ExerciseDef(
    id: 'squat',
    name: 'Barbell Back Squat',
    equipment: ['barbell', 'rack'],
    loadType: 'barbell',
    primaryMuscles: ['quads'],
    isCompound: true,
  );
  const legPress = ExerciseDef(
    id: 'leg-press',
    name: 'Leg Press',
    equipment: ['leg_press'],
    loadType: 'machine',
    primaryMuscles: ['quads'],
    isCompound: true,
  );
  const bss = ExerciseDef(
    id: 'bss',
    name: 'Bulgarian Split Squat',
    equipment: ['dumbbell', 'bench'],
    loadType: 'dumbbell',
    primaryMuscles: ['quads'],
    unilateral: true,
  );
  const pushUp = ExerciseDef(
    id: 'push-up',
    name: 'Push-Up',
    equipment: ['bodyweight'],
    loadType: 'bodyweight',
    primaryMuscles: ['chest'],
  );

  test('prior history always wins over modality ratio', () {
    final res = LoadTranslationEngine.translate(
      fromExercise: barbellBench,
      toExercise: dbBench,
      currentWeightKg: 100,
      priorTargetWeightKg: 30,
      unit: 'lb',
    );
    expect(res.source, LoadTranslationSource.priorHistory);
    expect(res.badgeLabel, startsWith('Last:'));
    expect(res.weightKg, closeTo(30, 1.5));
  });

  test('translates barbell <-> dumbbell respecting countBoth per-hand scaling', () {
    // 225 lb barbell (~102.06 kg) -> 225 * 0.80 / 2 = 90 lb per DB
    final bbToDb = LoadTranslationEngine.translate(
      fromExercise: barbellBench,
      toExercise: dbBench,
      currentWeightKg: 225 / 2.2046226218,
      unit: 'lb',
      fromCountBoth: false,
      toCountBoth: true,
    );
    expect(bbToDb.source, LoadTranslationSource.modalityRatio);
    expect(bbToDb.weightKg! * 2.2046226218, closeTo(90.0, 2.5));
    expect(bbToDb.badgeLabel, contains('/hand'));

    // Reverse: 80 lb per DB (countBoth=true -> 160 total) * 1.18 = ~190 lb barbell
    final dbToBb = LoadTranslationEngine.translate(
      fromExercise: dbBench,
      toExercise: barbellBench,
      currentWeightKg: 80 / 2.2046226218,
      unit: 'lb',
      fromCountBoth: true,
      toCountBoth: false,
    );
    expect(dbToBb.weightKg! * 2.2046226218, closeTo(190.0, 5.0));
  });

  test('translates squat <-> leg press and bilateral <-> unilateral', () {
    final sqToLp = LoadTranslationEngine.translate(
      fromExercise: barbellSquat,
      toExercise: legPress,
      currentWeightKg: 100,
      unit: 'kg',
    );
    expect(sqToLp.weightKg!, closeTo(175, 2.5));

    final lpToSq = LoadTranslationEngine.translate(
      fromExercise: legPress,
      toExercise: barbellSquat,
      currentWeightKg: 200,
      unit: 'kg',
    );
    expect(lpToSq.weightKg!, closeTo(110, 2.5));

    final sqToBss = LoadTranslationEngine.translate(
      fromExercise: barbellSquat,
      toExercise: bss,
      currentWeightKg: 100,
      unit: 'kg',
      toCountBoth: true,
    );
    expect(sqToBss.weightKg!, closeTo(19.0, 1.5));
  });

  test('returns bodyweight null and snaps barbell to bounded plate inventory', () {
    final bw = LoadTranslationEngine.translate(
      fromExercise: barbellBench,
      toExercise: pushUp,
      currentWeightKg: 100,
      unit: 'lb',
    );
    expect(bw.source, LoadTranslationSource.none);
    expect(bw.weightKg, isNull);
    expect(bw.badgeLabel, 'Bodyweight');

    final smallGym = GymPlateInventory(
      isUnlimited: false,
      barWeightLb: 45,
      pairsLb: {45.0: 1, 10.0: 1},
    );
    final snapped = LoadTranslationEngine.translate(
      fromExercise: dbBench,
      toExercise: barbellBench,
      currentWeightKg: 80 / 2.2046226218,
      unit: 'lb',
      fromCountBoth: true,
      toCountBoth: false,
      plateInventory: smallGym,
    );
    expect(snapped.weightKg! * 2.2046226218, closeTo(155.0, 1.0));
  });
}

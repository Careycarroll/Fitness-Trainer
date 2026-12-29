import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/engine/workout_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const backSquat = ExerciseDef(
    id: 'back-squat',
    name: 'Back Squat',
    pattern: 'squat',
    exerciseFamily: 'squat',
    equipment: ['barbell', 'rack'],
    primaryMuscles: ['quads', 'glutes'],
    jointLoad: ['knee', 'lower_back'],
    skill: 3,
    fatigueCost: 5,
    isCompound: true,
  );
  const gobletSquat = ExerciseDef(
    id: 'goblet-squat',
    name: 'Goblet Squat',
    pattern: 'squat',
    exerciseFamily: 'squat',
    equipment: ['dumbbell'],
    primaryMuscles: ['quads', 'glutes'],
    jointLoad: ['knee'],
    skill: 1,
    fatigueCost: 2,
    isCompound: true,
  );
  const legPress = ExerciseDef(
    id: 'leg-press',
    name: 'Leg Press',
    pattern: 'squat',
    exerciseFamily: 'leg_press',
    equipment: ['leg_press'],
    primaryMuscles: ['quads'],
    jointLoad: ['knee'],
    skill: 1,
    fatigueCost: 3,
    isCompound: true,
  );
  const pistolSquat = ExerciseDef(
    id: 'pistol-squat',
    name: 'Pistol Squat',
    pattern: 'squat',
    exerciseFamily: 'squat',
    equipment: ['bodyweight'],
    primaryMuscles: ['quads', 'glutes'],
    jointLoad: ['knee'],
    skill: 4,
    fatigueCost: 4,
    unilateral: true,
    isCompound: true,
  );
  const pushUp = ExerciseDef(
    id: 'push-up',
    name: 'Push-Up',
    pattern: 'push_h',
    exerciseFamily: 'push_up',
    equipment: ['bodyweight'],
    primaryMuscles: ['chest'],
    jointLoad: ['shoulder', 'wrist'],
    skill: 1,
    fatigueCost: 2,
    isCompound: true,
  );
  const ringPushUp = ExerciseDef(
    id: 'ring-push-up',
    name: 'Ring Push-Up',
    pattern: 'push_h',
    exerciseFamily: 'push_up',
    equipment: ['rings'],
    primaryMuscles: ['chest'],
    jointLoad: ['shoulder', 'wrist'],
    skill: 3,
    fatigueCost: 3,
    isCompound: true,
  );
  const hipThrust = ExerciseDef(
    id: 'barbell-hip-thrust',
    name: 'Barbell Hip Thrust',
    pattern: 'hinge',
    exerciseFamily: 'hip_thrust',
    equipment: ['barbell', 'bench'],
    primaryMuscles: ['glutes'],
    jointLoad: ['hip'],
    skill: 2,
    fatigueCost: 3,
    isCompound: true,
  );

  final catalog = [
    backSquat,
    gobletSquat,
    legPress,
    pistolSquat,
    pushUp,
    ringPushUp,
    hipThrust,
  ];

  test('rankProgressionChain returns easier regressions and harder progressions', () {
    final easier = WorkoutLogic.rankProgressionChain(
      target: backSquat,
      catalog: catalog,
      direction: ProgressionDirection.easier,
    );
    expect(easier.map((e) => e.id), containsAll(['goblet-squat', 'leg-press']));
    expect(easier.first.id, 'goblet-squat'); // same family prioritized

    final harder = WorkoutLogic.rankProgressionChain(
      target: pushUp,
      catalog: catalog,
      direction: ProgressionDirection.harder,
    );
    expect(harder.map((e) => e.id), ['ring-push-up']);
  });

  test('rankProgressionChain respects avoidJoints and availableEquipment filters', () {
    final noKnee = WorkoutLogic.rankProgressionChain(
      target: backSquat,
      catalog: catalog,
      direction: ProgressionDirection.easier,
      avoidJoints: {'knee'},
    );
    // Only hip-thrust overlaps glutes without loading knee.
    expect(noKnee.map((e) => e.id), ['barbell-hip-thrust']);

    final dbOnly = WorkoutLogic.rankProgressionChain(
      target: backSquat,
      catalog: catalog,
      direction: ProgressionDirection.easier,
      availableEquipment: {'dumbbell'},
    );
    expect(dbOnly.map((e) => e.id), ['goblet-squat']);
  });
}

import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/engine/preset_expander.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const squat = ExerciseDef(
    id: 'back-squat',
    name: 'Back Squat',
    primaryMuscles: ['quads'],
    equipment: ['barbell', 'squat_rack'],
    isCompound: true,
    loadType: 'barbell',
  );

  group('PresetExpander', () {
    test('expands setRamps with rounded TM percentages and AMRAP flags', () {
      const spec = GeneratedSetSpec(
        exerciseId: 'back-squat',
        exerciseName: 'Back Squat',
        trackingType: 'weight_reps',
        setCount: 3,
        restSec: 180,
        setRamps: [
          SetPrescriptionDef(reps: 5, intensityPct: 65, isAmrap: false, rir: 2),
          SetPrescriptionDef(reps: 5, intensityPct: 75, isAmrap: false, rir: 2),
          SetPrescriptionDef(reps: 5, intensityPct: 85, isAmrap: true, rir: 0),
        ],
      );

      // 1RM = 300 lb, TM = 270 lb (90%) -> ~122.47 kg
      const tmKg = 270 * 0.45359237;
      final sets = PresetExpander.expandItem(
        spec,
        exercise: squat,
        trainingMaxKg: tmKg,
        unit: 'lb',
        defaultPlateIncrement: 5.0,
      );

      expect(sets.length, 3);
      expect(sets[0].setType, 'working');
      expect(sets[2].setType, 'amrap');
      expect(sets[0].weightKg! / 0.45359237, closeTo(175.0, 0.2));
      expect(sets[2].weightKg! / 0.45359237, closeTo(230.0, 0.2));
    });

    test('marks only final set as amrap for non-ramp isAmrap items', () {
      const spec = GeneratedSetSpec(
        exerciseId: 'back-squat',
        exerciseName: 'Back Squat',
        trackingType: 'weight_reps',
        setCount: 5,
        reps: 3,
        isAmrap: true,
      );

      final sets = PresetExpander.expandItem(spec);
      expect(sets.length, 5);
      expect(sets.take(4).every((s) => s.setType == 'working'), isTrue);
      expect(sets.last.setType, 'amrap');
      expect(sets.last.weightKg, isNull);
    });

    test('reports missing equipment accurately', () {
      const preset = StaticProgramDef(
        id: 'test',
        name: 'Test',
        weeks: [
          GeneratedWeek(
            week: 1,
            isDeload: false,
            sessions: [
              GeneratedSession(
                dayLabel: 'D1',
                blocks: [
                  GeneratedBlock(
                    items: [
                      GeneratedSetSpec(
                        exerciseId: 'back-squat',
                        exerciseName: 'Back Squat',
                        trackingType: 'weight_reps',
                        setCount: 5,
                        reps: 5,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      final missing = PresetExpander.missingEquipment(
        preset,
        {'back-squat': squat},
        {'dumbbell'},
      );
      expect(missing, containsAll(['barbell', 'squat_rack']));
    });
  });
}

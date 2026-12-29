import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/engine/engine_defs.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/engine/time_crunch_engine.dart';
import 'package:flutter_test/flutter_test.dart';

ExerciseDef _ex(
  String id,
  String name, {
  String pattern = 'push_h',
  List<String> primary = const ['chest'],
  List<String> equipment = const ['dumbbell'],
  int fatigueCost = 2,
}) =>
    ExerciseDef(
      id: id,
      name: name,
      pattern: pattern,
      primaryMuscles: primary,
      equipment: equipment,
      fatigueCost: fatigueCost,
      isCompound: fatigueCost >= 3,
      scoring: 'load',
    );

void main() {
  final bench = _ex('bench', 'DB Bench', pattern: 'push_h', primary: const ['chest'], fatigueCost: 3);
  final row = _ex('row', 'DB Row', pattern: 'pull_h', primary: const ['back'], fatigueCost: 2);
  final ohp = _ex('ohp', 'DB OHP', pattern: 'push_v', primary: const ['shoulders'], fatigueCost: 2);
  final pulldown = _ex('pulldown', 'Lat Pulldown', pattern: 'pull_v', primary: const ['lats'], equipment: const ['cable'], fatigueCost: 2);
  final fly = _ex('fly', 'DB Fly', pattern: 'isolation', primary: const ['chest'], fatigueCost: 1);
  final squat = _ex('squat', 'Back Squat', pattern: 'squat', primary: const ['quads'], equipment: const ['barbell', 'rack'], fatigueCost: 4);
  final deadlift = _ex('deadlift', 'Deadlift', pattern: 'hinge', primary: const ['hamstrings'], equipment: const ['barbell'], fatigueCost: 5);
  final core = _ex('core', 'Plank', pattern: 'core', primary: const ['abs'], equipment: const ['bodyweight'], fatigueCost: 1);

  final catalogList = [bench, row, ohp, pulldown, fly, squat, deadlift, core];
  final catalog = {for (final e in catalogList) e.id: e};

  group('TimeCrunchEngine.pairScore', () {
    test('prefers antagonist pairings', () {
      expect(TimeCrunchEngine.pairScore(bench, row), greaterThanOrEqualTo(100));
      expect(TimeCrunchEngine.pairScore(ohp, pulldown), greaterThanOrEqualTo(100));
    });

    test('forbids dual high-CNS compounds', () {
      expect(TimeCrunchEngine.pairScore(squat, deadlift), -1000);
    });

    test('forbids shared primary muscle', () {
      expect(TimeCrunchEngine.pairScore(bench, fly), -1000);
    });
  });

  group('TimeCrunchEngine.compressSession', () {
    test('compresses a long session into a 30m window with antagonist supersets', () {
      final session = GeneratedSession(
        dayLabel: 'Upper',
        blocks: [
          for (final ex in [bench, row, ohp, pulldown, fly, core])
            GeneratedBlock(
              blockType: 'straight',
              items: [
                GeneratedSetSpec(
                  exerciseId: ex.id,
                  exerciseName: ex.name,
                  trackingType: 'weight_reps',
                  setCount: 3,
                  reps: 10,
                  restSec: 120,
                ),
              ],
            ),
        ],
      );

      final res = TimeCrunchEngine.compressSession(
        session,
        catalog,
        targetMinutes: 30,
      );

      expect(res.supersetCount, greaterThanOrEqualTo(2));
      expect(res.estimatedMinutes, lessThanOrEqualTo(30));
      expect(res.estimatedMinutes, lessThan(res.originalMinutes));
    });
  });

  group('TimeCrunchEngine.generateStandalone', () {
    test('is deterministic for a given seed and respects equipment', () {
      final defs = EngineDefs(exercises: catalogList);
      final a = TimeCrunchEngine.generateStandalone(
        focus: 'upper',
        targetMinutes: 30,
        defs: defs,
        availableEquipment: const {'dumbbell'},
        seed: 42,
      );
      final b = TimeCrunchEngine.generateStandalone(
        focus: 'upper',
        targetMinutes: 30,
        defs: defs,
        availableEquipment: const {'dumbbell'},
        seed: 42,
      );

      expect(a.estimatedMinutes, b.estimatedMinutes);
      expect(a.session.blocks.length, b.session.blocks.length);
      for (final blk in a.session.blocks) {
        for (final it in blk.items) {
          final ex = catalog[it.exerciseId]!;
          expect(
            ex.equipment.every((e) => e == 'dumbbell' || e == 'bodyweight'),
            isTrue,
          );
        }
      }
    });
  });
}

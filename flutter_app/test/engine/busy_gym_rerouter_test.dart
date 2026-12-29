import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/engine/busy_gym_rerouter.dart';
import 'package:fitness_trainer/providers/busy_gym_provider.dart';
import 'package:flutter_test/flutter_test.dart';

ExerciseDef _ex(
  String id,
  String name, {
  String pattern = 'horizontal_push',
  List<String> primary = const ['chest'],
  List<String> equipment = const ['barbell'],
  String? family,
  List<String> jointLoad = const [],
}) =>
    ExerciseDef(
      id: id,
      name: name,
      pattern: pattern,
      primaryMuscles: primary,
      equipment: equipment,
      exerciseFamily: family,
      jointLoad: jointLoad,
      isCompound: true,
    );

WorkoutBlock _blk(String id, int idx) => WorkoutBlock(
      id: id,
      sessionId: 's1',
      orderIndex: idx,
      blockType: 'straight',
    );

LoggedSet _set(String id, String blkId, String exId, {int isComplete = 0}) =>
    LoggedSet(
      id: id,
      sessionId: 's1',
      blockId: blkId,
      exerciseId: exId,
      orderIndex: 0,
      setType: 'working',
      isComplete: isComplete,
      isPr: 0,
      updatedAt: '',
    );

void main() {
  final bbBench = _ex('bb_bench', 'Barbell Bench',
      equipment: const ['barbell', 'bench'], family: 'bench');
  final dbBench = _ex('db_bench', 'Dumbbell Bench',
      equipment: const ['dumbbell', 'bench'], family: 'bench');
  final pushUp = _ex('push_up', 'Push-Up',
      equipment: const ['bodyweight'], family: 'pushup');
  final cableFly = _ex('cable_fly', 'Cable Fly',
      equipment: const ['cable'], pattern: 'horizontal_push');
  final cablePress = _ex('cable_press', 'Cable Chest Press',
      equipment: const ['cable'], pattern: 'horizontal_push');
  final pecDeck = _ex('pec_deck', 'Pec Deck',
      equipment: const ['machine'], pattern: 'horizontal_push');

  final catalog = {
    for (final e in [bbBench, dbBench, pushUp, cableFly, cablePress, pecDeck])
      e.id: e,
  };

  group('BusyGymRerouter', () {
    test('hard-excludes locked equipment even on fallback', () {
      final plans = BusyGymRerouter.planReroute(
        blocks: [_blk('b1', 0)],
        sets: [_set('s1', 'b1', 'bb_bench')],
        catalog: catalog,
        availableEquipment: const {'barbell', 'bench', 'dumbbell'},
        lockedEquipment: const {'barbell', 'bench'},
      );

      expect(plans.length, 1);
      final ids = plans.first.candidates.map((c) => c.id).toSet();
      expect(ids.contains('bb_bench'), isFalse);
      expect(ids.contains('db_bench'), isFalse);
      expect(ids.contains('push_up'), isTrue);
    });

    test('ignores exercises whose sets are all completed', () {
      final plans = BusyGymRerouter.planReroute(
        blocks: [_blk('b1', 0)],
        sets: [_set('s1', 'b1', 'bb_bench', isComplete: 1)],
        catalog: catalog,
        availableEquipment: const {'barbell', 'bench', 'dumbbell'},
        lockedEquipment: const {'barbell'},
      );
      expect(plans, isEmpty);
    });

    test('de-duplicates chosen top substitutes across multiple impacted lifts', () {
      final plans = BusyGymRerouter.planReroute(
        blocks: [_blk('b1', 0), _blk('b2', 1)],
        sets: [
          _set('s1', 'b1', 'cable_fly'),
          _set('s2', 'b2', 'cable_press'),
        ],
        catalog: catalog,
        availableEquipment: const {'cable', 'dumbbell', 'bench', 'machine'},
        lockedEquipment: const {'cable'},
      );

      expect(plans.length, 2);
      expect(plans[0].candidates.first.id,
          isNot(equals(plans[1].candidates.first.id)));
    });

    test('defaults to defer when no safe substitute remains', () {
      final plans = BusyGymRerouter.planReroute(
        blocks: [_blk('b1', 0)],
        sets: [_set('s1', 'b1', 'bb_bench')],
        catalog: {'bb_bench': bbBench},
        availableEquipment: const {'barbell', 'bench'},
        lockedEquipment: const {'barbell'},
      );

      expect(plans.length, 1);
      expect(plans.first.candidates, isEmpty);
      expect(plans.first.defaultAction, RerouteActionType.defer);
    });

    test('BusyGymLockoutNotifier manages session-scoped state cleanly', () {
      final n = BusyGymLockoutNotifier();
      expect(n.state, isEmpty);
      n.toggle('rack');
      expect(n.state, {'rack'});
      n.lockAll(const {'cable', 'bench'});
      expect(n.state, {'rack', 'cable', 'bench'});
      n.clear();
      expect(n.state, isEmpty);
    });
  });
}

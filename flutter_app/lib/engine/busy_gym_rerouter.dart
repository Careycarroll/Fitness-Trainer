import '../data/assets/exercise_def.dart';
import '../data/db/app_database.dart';
import 'workout_logic.dart';

class GymStationPreset {
  final String id;
  final String label;
  final Set<String> equipmentIds;

  const GymStationPreset(this.id, this.label, this.equipmentIds);
}

const List<GymStationPreset> kBusyGymStations = [
  GymStationPreset('squat_rack', 'Squat / Power Rack', {'rack'}),
  GymStationPreset('barbell', 'Barbell', {'barbell'}),
  GymStationPreset('bench', 'Bench', {'bench'}),
  GymStationPreset('cable_stack', 'Cable Stack', {'cable', 'lat_pulldown', 'seated_row'}),
  GymStationPreset('dumbbells', 'Dumbbells', {'dumbbell'}),
  GymStationPreset('smith', 'Smith Machine', {'smith_machine'}),
  GymStationPreset('leg_press', 'Leg Press / Hack', {'leg_press', 'hack_squat', 'pendulum_squat'}),
  GymStationPreset('pullup_dip', 'Pull-Up / Dip Station', {'pullup_bar', 'dip_bar'}),
];

enum RerouteActionType { swap, defer }

class ImpactedExercisePlan {
  final String blockId;
  final String exerciseId;
  final ExerciseDef exercise;
  final int incompleteSetCount;
  final Set<String> conflictingEquipment;
  final List<ExerciseDef> candidates;
  final RerouteActionType defaultAction;

  const ImpactedExercisePlan({
    required this.blockId,
    required this.exerciseId,
    required this.exercise,
    required this.incompleteSetCount,
    required this.conflictingEquipment,
    required this.candidates,
    required this.defaultAction,
  });
}

class BusyGymRerouteAction {
  final String blockId;
  final String oldExerciseId;
  final RerouteActionType type;
  final ExerciseDef? replacement;

  const BusyGymRerouteAction({
    required this.blockId,
    required this.oldExerciseId,
    required this.type,
    this.replacement,
  });
}

class BusyGymRerouter {
  static List<String> sessionEquipmentInUse({
    required List<LoggedSet> sets,
    required Map<String, ExerciseDef> catalog,
  }) {
    final used = <String>{};
    for (final s in sets) {
      if (s.isComplete == 1) continue;
      final ex = catalog[s.exerciseId];
      if (ex == null) continue;
      for (final eq in ex.equipment) {
        if (eq != 'bodyweight' && eq.isNotEmpty) used.add(eq);
      }
    }
    final list = used.toList()..sort();
    return list;
  }

  static List<ImpactedExercisePlan> planReroute({
    required List<WorkoutBlock> blocks,
    required List<LoggedSet> sets,
    required Map<String, ExerciseDef> catalog,
    required Set<String> availableEquipment,
    required Set<String> lockedEquipment,
    Set<String> avoidJoints = const {},
  }) {
    if (lockedEquipment.isEmpty) return const [];

    final effectiveEquip = {...availableEquipment.difference(lockedEquipment), 'bodyweight'};
    final inSessionIds = <String>{};
    final incompleteCounts = <String, int>{};
    final groupOrder = <String>[];
    final groupMeta = <String, (String, String)>{};

    for (final blk in blocks) {
      final blkSets = sets.where((s) => s.blockId == blk.id);
      for (final s in blkSets) {
        inSessionIds.add(s.exerciseId);
        if (s.isComplete == 1) continue;
        final key = '${s.blockId}::${s.exerciseId}';
        if (!incompleteCounts.containsKey(key)) {
          groupOrder.add(key);
          groupMeta[key] = (s.blockId, s.exerciseId);
        }
        incompleteCounts[key] = (incompleteCounts[key] ?? 0) + 1;
      }
    }

    final discouraged = Set<String>.from(inSessionIds);
    final plans = <ImpactedExercisePlan>[];

    for (final key in groupOrder) {
      final (blockId, exId) = groupMeta[key]!;
      final ex = catalog[exId];
      if (ex == null) continue;
      final conflicts = ex.equipment.where(lockedEquipment.contains).toSet();
      if (conflicts.isEmpty) continue;

      final candidates = WorkoutLogic.rankSubstitutes(
        target: ex,
        catalog: catalog.values,
        availableEquipment: effectiveEquip,
        excludedEquipment: lockedEquipment,
        avoidJoints: avoidJoints,
        discourageExerciseIds: discouraged,
        limit: 4,
      );

      if (candidates.isNotEmpty) {
        discouraged.add(candidates.first.id);
      }

      plans.add(ImpactedExercisePlan(
        blockId: blockId,
        exerciseId: exId,
        exercise: ex,
        incompleteSetCount: incompleteCounts[key] ?? 0,
        conflictingEquipment: conflicts,
        candidates: candidates,
        defaultAction: candidates.isNotEmpty
            ? RerouteActionType.swap
            : RerouteActionType.defer,
      ));
    }

    return plans;
  }
}

import '../data/assets/exercise_def.dart';
import 'engine_models.dart';
import 'progression_engine.dart';
import 'workout_logic.dart';

class ExpandedPresetSet {
  final String exerciseId;
  final String setType; // 'working' or 'amrap'
  final double? weightKg;
  final int? reps;
  final int? durationSec;
  final int restSec;
  final double rir;
  final int? intensityPct;

  const ExpandedPresetSet({
    required this.exerciseId,
    required this.setType,
    this.weightKg,
    this.reps,
    this.durationSec,
    required this.restSec,
    required this.rir,
    this.intensityPct,
  });
}

class PresetExpander {
  static double? _resolvePctWeightKg({
    required int? intensityPct,
    required double? trainingMaxKg,
    required ExerciseDef? exercise,
    required String unit,
    required double? customStep,
    required double defaultPlateIncrement,
  }) {
    if (intensityPct == null || intensityPct <= 0) return null;
    if (trainingMaxKg == null || trainingMaxKg <= 0) return null;
    final step = WorkoutLogic.weightStepFor(
      exercise,
      unit,
      customStep: customStep,
      defaultPlateIncrement: defaultPlateIncrement,
    );
    final rawKg = trainingMaxKg * (intensityPct / 100.0);
    final disp = ProgressionEngine.roundToStep(
      WorkoutLogic.kgToDisplay(rawKg, unit),
      step,
    );
    return disp > 0 ? WorkoutLogic.displayToKg(disp, unit) : null;
  }

  static List<ExpandedPresetSet> expandItem(
    GeneratedSetSpec item, {
    ExerciseDef? exercise,
    double? trainingMaxKg,
    double? fallbackWeightKg,
    String unit = 'lb',
    double? customStep,
    double defaultPlateIncrement = 5.0,
  }) {
    if (item.setRamps.isNotEmpty) {
      return [
        for (final ramp in item.setRamps)
          ExpandedPresetSet(
            exerciseId: item.exerciseId,
            setType: ramp.isAmrap ? 'amrap' : 'working',
            weightKg: _resolvePctWeightKg(
                  intensityPct: ramp.intensityPct ?? item.intensityPct,
                  trainingMaxKg: trainingMaxKg,
                  exercise: exercise,
                  unit: unit,
                  customStep: customStep,
                  defaultPlateIncrement: defaultPlateIncrement,
                ) ??
                fallbackWeightKg,
            reps: ramp.reps ?? item.reps,
            durationSec: item.durationSec,
            restSec: item.restSec,
            rir: (ramp.rir ?? item.rir).toDouble(),
            intensityPct: ramp.intensityPct ?? item.intensityPct,
          ),
      ];
    }

    final resolvedWeightKg = _resolvePctWeightKg(
          intensityPct: item.intensityPct,
          trainingMaxKg: trainingMaxKg,
          exercise: exercise,
          unit: unit,
          customStep: customStep,
          defaultPlateIncrement: defaultPlateIncrement,
        ) ??
        fallbackWeightKg;

    final count = item.setCount < 1 ? 1 : item.setCount;
    return [
      for (var i = 0; i < count; i++)
        ExpandedPresetSet(
          exerciseId: item.exerciseId,
          setType: (item.isAmrap && i == count - 1) ? 'amrap' : 'working',
          weightKg: resolvedWeightKg,
          reps: item.reps,
          durationSec: item.durationSec,
          restSec: item.restSec,
          rir: item.rir.toDouble(),
          intensityPct: item.intensityPct,
        ),
    ];
  }

  static List<String> percentageLiftIds(StaticProgramDef preset) {
    final ids = <String>[];
    for (final w in preset.weeks) {
      for (final s in w.sessions) {
        for (final b in s.blocks) {
          for (final item in b.items) {
            final hasPct = item.intensityPct != null ||
                item.setRamps.any((r) => r.intensityPct != null);
            if (hasPct && !ids.contains(item.exerciseId)) {
              ids.add(item.exerciseId);
            }
          }
        }
      }
    }
    return ids;
  }

  static Set<String> missingEquipment(
    StaticProgramDef preset,
    Map<String, ExerciseDef> catalog,
    Set<String> availableEquipment,
  ) {
    final effective = {...availableEquipment, 'bodyweight'};
    final missing = <String>{};
    for (final w in preset.weeks) {
      for (final s in w.sessions) {
        for (final b in s.blocks) {
          for (final item in b.items) {
            final ex = catalog[item.exerciseId];
            if (ex == null) continue;
            for (final eq in ex.equipment) {
              if (!effective.contains(eq)) missing.add(eq);
            }
          }
        }
      }
    }
    return missing;
  }
}

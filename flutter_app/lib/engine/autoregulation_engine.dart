import 'dart:math' as math;

import '../data/assets/exercise_def.dart';
import 'workout_logic.dart';

enum AutoregulationDirection { increase, decrease }

class AutoregulationSuggestion {
  final String blockId;
  final String exerciseId;
  final String exerciseName;
  final AutoregulationDirection direction;
  final double currentWeightKg;
  final double suggestedWeightKg;
  final double suggestedDisplay;
  final double deltaDisplay;
  final String unit;
  final double actualRir;
  final double targetRir;
  final int affectedSetCount;
  final String reason;

  const AutoregulationSuggestion({
    required this.blockId,
    required this.exerciseId,
    required this.exerciseName,
    required this.direction,
    required this.currentWeightKg,
    required this.suggestedWeightKg,
    required this.suggestedDisplay,
    required this.deltaDisplay,
    required this.unit,
    required this.actualRir,
    required this.targetRir,
    required this.affectedSetCount,
    required this.reason,
  });
}

/// Pure-Dart intra-session set-to-set load autoregulation engine (`#285`).
abstract final class AutoregulationEngine {
  static double _roundToStep(double value, double step) {
    final safeStep = step > 0 ? step : 2.5;
    final rounded = (value / safeStep).round() * safeStep;
    return rounded < 0 ? 0.0 : rounded;
  }

  static String _fmt(double v) =>
      v % 1.0 == 0.0 ? v.toInt().toString() : v.toStringAsFixed(1);

  /// Evaluates a freshly completed working set against [targetRir].
  ///
  /// Returns `null` for warmups, child/drop sets, unlogged RIR, bodyweight/zero
  /// loads, when no remaining working sets exist, or when effort is on target.
  static AutoregulationSuggestion? evaluateNextSet({
    required String blockId,
    required ExerciseDef exercise,
    required String setType,
    required String? parentSetId,
    required double? weightKg,
    required double? actualRir,
    required double targetRir,
    required int remainingWorkingSetCount,
    String unit = 'lb',
    double? step,
  }) {
    if (setType != 'working') return null;
    if (parentSetId != null) return null;
    if (actualRir == null) return null;
    if (weightKg == null || weightKg <= 0) return null;
    if (remainingWorkingSetCount <= 0) return null;

    final resolvedStep = step ??
        WorkoutLogic.weightStepFor(
          exercise,
          unit,
          defaultPlateIncrement: unit == 'kg' ? 2.5 : 5.0,
        );
    final currentDisp = WorkoutLogic.kgToDisplay(weightKg, unit);
    final rirDelta = actualRir - targetRir;

    double? nextDisp;
    AutoregulationDirection? dir;
    String? reason;

    if (rirDelta >= 2.0) {
      final pct = rirDelta >= 3.0 ? 0.05 : 0.025;
      final raw = currentDisp * (1.0 + pct);
      nextDisp = math.max(
        _roundToStep(raw, resolvedStep),
        _roundToStep(currentDisp + resolvedStep, resolvedStep),
      );
      dir = AutoregulationDirection.increase;
      reason =
          'Set felt light (RIR ${_fmt(actualRir)} vs ${_fmt(targetRir)}) — bump next '
          '$remainingWorkingSetCount ${remainingWorkingSetCount == 1 ? 'set' : 'sets'} '
          'to ${_fmt(nextDisp)} $unit?';
    } else if (rirDelta <= -1.5 || (actualRir <= 0.5 && targetRir >= 2.0)) {
      final pct = (actualRir <= 0.0 && targetRir >= 2.5) ? 0.075 : 0.05;
      final raw = currentDisp * (1.0 - pct);
      nextDisp = math.min(
        _roundToStep(raw, resolvedStep),
        _roundToStep(math.max(0.0, currentDisp - resolvedStep), resolvedStep),
      );
      if (nextDisp < 0) nextDisp = 0.0;
      dir = AutoregulationDirection.decrease;
      reason =
          'Set ran hard (RIR ${_fmt(actualRir)} vs ${_fmt(targetRir)}) — drop next '
          '$remainingWorkingSetCount ${remainingWorkingSetCount == 1 ? 'set' : 'sets'} '
          'to ${_fmt(nextDisp)} $unit?';
    }

    if (nextDisp == null || dir == null || reason == null) return null;
    final deltaDisp = nextDisp - currentDisp;
    if (deltaDisp.abs() < 0.01) return null;
    final suggestedKg = WorkoutLogic.displayToKg(nextDisp, unit);
    if (suggestedKg == null) return null;

    return AutoregulationSuggestion(
      blockId: blockId,
      exerciseId: exercise.id,
      exerciseName: exercise.name,
      direction: dir,
      currentWeightKg: weightKg,
      suggestedWeightKg: suggestedKg,
      suggestedDisplay: nextDisp,
      deltaDisplay: deltaDisp,
      unit: unit,
      actualRir: actualRir,
      targetRir: targetRir,
      affectedSetCount: remainingWorkingSetCount,
      reason: reason,
    );
  }
}

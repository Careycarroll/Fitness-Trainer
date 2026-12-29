import 'dart:math' as math;

import '../data/assets/exercise_def.dart';
import 'engine_models.dart';
import 'readiness_engine.dart';
import 'workout_logic.dart';

enum ProgressionAction {
  increaseLoad,
  increaseReps,
  hold,
  deload,
  seedFrom1Rm,
  unseeded,
}

class ExerciseSessionSnapshot {
  final String date;
  final double topWeightKg;
  final int minReps;
  final double avgReps;
  final double avgRir;
  final double bestE1rmKg;

  const ExerciseSessionSnapshot({
    required this.date,
    required this.topWeightKg,
    required this.minReps,
    required this.avgReps,
    required this.avgRir,
    required this.bestE1rmKg,
  });
}

class ProgressionPrescription {
  final String exerciseId;
  final double? targetWeightKg;
  final int targetReps;
  final double targetRir;
  final ProgressionAction action;
  final String rationale;

  const ProgressionPrescription({
    required this.exerciseId,
    required this.targetWeightKg,
    required this.targetReps,
    required this.targetRir,
    required this.action,
    required this.rationale,
  });
}

enum DeloadSeverity { none, advisory, recommended }

class ReactiveDeloadAssessment {
  final DeloadSeverity severity;
  final List<String> reasons;
  final int lowReadinessStreak;
  final List<String> stalledExerciseIds;
  final List<String> overMrvMuscles;

  const ReactiveDeloadAssessment({
    required this.severity,
    this.reasons = const [],
    this.lowReadinessStreak = 0,
    this.stalledExerciseIds = const [],
    this.overMrvMuscles = const [],
  });

  bool get shouldDeload => severity != DeloadSeverity.none;
}

class ProgressionEngine {
  static double roundToStep(double value, double step) {
    final safeStep = step > 0 ? step : 2.5;
    final rounded = (value / safeStep).round() * safeStep;
    return rounded < 0 ? 0.0 : rounded;
  }

  static String _fmt(double v) =>
      v % 1.0 == 0.0 ? v.toInt().toString() : v.toStringAsFixed(1);

  static double _estimateEpley1Rm(double weightKg, int reps) {
    if (weightKg <= 0 || reps <= 0) return 0.0;
    if (reps == 1) return weightKg;
    return weightKg * (1.0 + reps / 30.0);
  }

  static ProgressionPrescription prescribeNext({
    required ExerciseDef exercise,
    required List<ExerciseSessionSnapshot> history,
    required int repMin,
    required int repMax,
    required double targetRir,
    String unit = 'lb',
    double? customStep,
    double defaultPlateIncrement = 5.0,
    double? known1RmKg,
    bool isDeload = false,
  }) {
    final step = WorkoutLogic.weightStepFor(
      exercise,
      unit,
      customStep: customStep,
      defaultPlateIncrement: defaultPlateIncrement,
    );
    final safeMin = math.max(1, repMin);
    final safeMax = math.max(safeMin, repMax);
    final sorted = List<ExerciseSessionSnapshot>.from(history)
      ..sort((a, b) => b.date.compareTo(a.date));

    if (sorted.isEmpty) {
      if (known1RmKg != null && known1RmKg > 0) {
        final effectiveReps = math.min(12.0, safeMin + targetRir);
        var rawKg = known1RmKg / (1.0 + effectiveReps / 30.0);
        if (isDeload) rawKg *= 0.85;
        final disp = roundToStep(WorkoutLogic.kgToDisplay(rawKg, unit), step);
        return ProgressionPrescription(
          exerciseId: exercise.id,
          targetWeightKg: WorkoutLogic.displayToKg(disp, unit),
          targetReps: safeMin,
          targetRir: isDeload ? math.min(4.0, targetRir + 2.0) : targetRir,
          action: isDeload
              ? ProgressionAction.deload
              : ProgressionAction.seedFrom1Rm,
          rationale: isDeload
              ? 'Deload −15% (seeded from 1RM)'
              : 'Seeded from e1RM (${_fmt(disp)} $unit)',
        );
      }
      return ProgressionPrescription(
        exerciseId: exercise.id,
        targetWeightKg: null,
        targetReps: safeMin,
        targetRir: isDeload ? math.min(4.0, targetRir + 2.0) : targetRir,
        action: ProgressionAction.unseeded,
        rationale: isDeload ? 'Deload week (light RPE)' : 'Establish baseline',
      );
    }

    final latest = sorted.first;
    final lastDisp = WorkoutLogic.kgToDisplay(latest.topWeightKg, unit);

    if (isDeload) {
      final deloadDisp = roundToStep(lastDisp * 0.85, step);
      return ProgressionPrescription(
        exerciseId: exercise.id,
        targetWeightKg: WorkoutLogic.displayToKg(deloadDisp, unit),
        targetReps: safeMin,
        targetRir: math.min(4.0, targetRir + 2.0),
        action: ProgressionAction.deload,
        rationale: 'Deload −15% (${_fmt(deloadDisp)} $unit)',
      );
    }

    // Stall / overreach guard across 2 consecutive exposures
    if (sorted.length >= 2) {
      final prev = sorted[1];
      final missedBoth = latest.minReps < safeMin && prev.minReps < safeMin;
      final overshotBoth = latest.avgRir <= targetRir - 1.5 &&
          prev.avgRir <= targetRir - 1.5;
      final e1rmDropped = prev.bestE1rmKg > 0 &&
          latest.bestE1rmKg <= prev.bestE1rmKg * 0.95;
      if (missedBoth || overshotBoth || e1rmDropped) {
        final rawReset = roundToStep(lastDisp * 0.95, step);
        final resetDisp =
            rawReset >= lastDisp ? math.max(0.0, lastDisp - step) : rawReset;
        return ProgressionPrescription(
          exerciseId: exercise.id,
          targetWeightKg: WorkoutLogic.displayToKg(resetDisp, unit),
          targetReps: safeMin,
          targetRir: targetRir,
          action: ProgressionAction.deload,
          rationale: missedBoth
              ? 'Micro-reset −5% (missed $safeMin reps ×2)'
              : (overshotBoth
                  ? 'Micro-reset −5% (high fatigue ×2)'
                  : 'Micro-reset −5% (e1RM drop)'),
        );
      }
    }

    // Double progression: hit top of rep range on all sets at on-target RIR
    if (latest.minReps >= safeMax && latest.avgRir >= targetRir - 0.5) {
      final nextDisp = roundToStep(lastDisp + step, step);
      return ProgressionPrescription(
        exerciseId: exercise.id,
        targetWeightKg: WorkoutLogic.displayToKg(nextDisp, unit),
        targetReps: safeMin,
        targetRir: targetRir,
        action: ProgressionAction.increaseLoad,
        rationale:
            '+${_fmt(step)} $unit (hit $safeMax reps @ RIR ${_fmt(latest.avgRir)})',
      );
    }

    // Double progression: add +1 rep
    if (latest.avgReps < safeMax &&
        latest.minReps >= safeMin &&
        latest.avgRir >= targetRir - 0.5) {
      final nextReps = math.min(safeMax, latest.avgReps.floor() + 1);
      return ProgressionPrescription(
        exerciseId: exercise.id,
        targetWeightKg: latest.topWeightKg > 0 ? latest.topWeightKg : null,
        targetReps: nextReps,
        targetRir: targetRir,
        action: ProgressionAction.increaseReps,
        rationale: '+1 rep (build to $safeMax @ ${_fmt(lastDisp)} $unit)',
      );
    }

    final holdReps = latest.avgReps.round().clamp(safeMin, safeMax);
    return ProgressionPrescription(
      exerciseId: exercise.id,
      targetWeightKg: latest.topWeightKg > 0 ? latest.topWeightKg : null,
      targetReps: holdReps,
      targetRir: targetRir,
      action: ProgressionAction.hold,
      rationale: 'Hold ${_fmt(lastDisp)} $unit × $holdReps',
    );
  }

  static ProgressionPrescription projectWeekSpec({
    required ExerciseDef exercise,
    required ProgressionPrescription baseSpec,
    required int weekIndex,
    required int repMin,
    required int repMax,
    required double baseRir,
    String unit = 'lb',
    double? customStep,
    double defaultPlateIncrement = 5.0,
    bool isDeload = false,
  }) {
    final step = WorkoutLogic.weightStepFor(
      exercise,
      unit,
      customStep: customStep,
      defaultPlateIncrement: defaultPlateIncrement,
    );
    final safeMin = math.max(1, repMin);
    final safeMax = math.max(safeMin, repMax);

    if (isDeload) {
      final baseDisp = baseSpec.targetWeightKg != null
          ? WorkoutLogic.kgToDisplay(baseSpec.targetWeightKg, unit)
          : 0.0;
      final deloadDisp = baseDisp > 0 ? roundToStep(baseDisp * 0.85, step) : 0.0;
      return ProgressionPrescription(
        exerciseId: exercise.id,
        targetWeightKg:
            deloadDisp > 0 ? WorkoutLogic.displayToKg(deloadDisp, unit) : null,
        targetReps: safeMin,
        targetRir: math.min(4.0, baseRir + 2.0),
        action: ProgressionAction.deload,
        rationale: deloadDisp > 0
            ? 'Deload −15% (${_fmt(deloadDisp)} $unit)'
            : 'Deload week (light RPE)',
      );
    }

    if (weekIndex <= 0) return baseSpec;

    var reps = baseSpec.targetReps;
    var weightKg = baseSpec.targetWeightKg;
    var disp = weightKg != null ? WorkoutLogic.kgToDisplay(weightKg, unit) : 0.0;
    final hasLoad = disp > 0;

    for (var w = 0; w < weekIndex; w++) {
      if (reps < safeMax) {
        reps += 1;
      } else {
        reps = safeMin;
        if (hasLoad) {
          disp = roundToStep(disp + step, step);
        }
      }
    }

    final nextRir = math.max(1.0, baseRir - (weekIndex * 0.5).clamp(0.0, 1.5));
    return ProgressionPrescription(
      exerciseId: exercise.id,
      targetWeightKg: hasLoad ? WorkoutLogic.displayToKg(disp, unit) : null,
      targetReps: reps,
      targetRir: nextRir,
      action: hasLoad && disp > (baseSpec.targetWeightKg != null ? WorkoutLogic.kgToDisplay(baseSpec.targetWeightKg, unit) : 0)
          ? ProgressionAction.increaseLoad
          : ProgressionAction.increaseReps,
      rationale: hasLoad
          ? 'W${weekIndex + 1} target: ${_fmt(disp)} $unit × $reps'
          : 'W${weekIndex + 1} target: $reps reps',
    );
  }

  static ReactiveDeloadAssessment assessReactiveDeload({
    required Map<String, List<ExerciseSessionSnapshot>> historyByExercise,
    required List<ReadinessCheckIn> readinessCheckIns,
    required Map<String, double> weeklyMuscleSets,
    required Map<String, VolumeLandmarkDef> landmarks,
    DateTime? now,
  }) {
    final refNow = now ?? DateTime.now();
    final today = DateTime(refNow.year, refNow.month, refNow.day);
    final reasons = <String>[];
    int signals = 0;

    // 1. Readiness trend (last 3 check-ins within 14 days)
    final cutoff14 = today.subtract(const Duration(days: 14));
    final recentCheckIns = readinessCheckIns.where((c) {
      final dt = DateTime.tryParse(c.date);
      if (dt == null) return false;
      return !DateTime(dt.year, dt.month, dt.day).isBefore(cutoff14);
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final last3 = recentCheckIns.take(3).toList();
    final lowCount = last3
        .where((c) =>
            c.tier == ReadinessTier.fatigued || c.tier == ReadinessTier.recovery)
        .length;
    final meanScore = last3.isEmpty
        ? 100.0
        : last3.fold<double>(0.0, (a, b) => a + b.score) / last3.length;

    if (last3.length >= 2 && (lowCount >= 2 || (last3.length >= 3 && meanScore < 45))) {
      signals++;
      reasons.add('Low readiness trend ($lowCount/${last3.length} fatigued/recovery)');
    }

    // 2. Performance regression (last 21 days)
    final cutoff21 = today.subtract(const Duration(days: 21));
    final stalledIds = <String>[];
    for (final entry in historyByExercise.entries) {
      final recent = entry.value.where((s) {
        final dt = DateTime.tryParse(s.date);
        if (dt == null) return false;
        return !DateTime(dt.year, dt.month, dt.day).isBefore(cutoff21);
      }).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      if (recent.length < 3) continue;
      final peak = recent.fold<double>(0.0, (m, s) => math.max(m, s.bestE1rmKg));
      if (peak <= 0) continue;
      if (recent[0].bestE1rmKg <= peak * 0.95 &&
          recent[1].bestE1rmKg <= peak * 0.95) {
        stalledIds.add(entry.key);
      }
    }
    if (stalledIds.length >= 2) {
      signals++;
      reasons.add('e1RM regression on ${stalledIds.length} lifts');
    }

    // 3. Rolling 7-day MRV overshoot
    final overMrv = <String>[];
    for (final entry in weeklyMuscleSets.entries) {
      final lm = landmarks[entry.key];
      if (lm != null && lm.mrv > 0 && entry.value > lm.mrv) {
        overMrv.add(entry.key);
      }
    }
    if (overMrv.length >= 2) {
      signals++;
      reasons.add('${overMrv.length} muscles over MRV');
    }

    final severity = signals >= 2
        ? DeloadSeverity.recommended
        : (signals == 1 ? DeloadSeverity.advisory : DeloadSeverity.none);

    return ReactiveDeloadAssessment(
      severity: severity,
      reasons: reasons,
      lowReadinessStreak: lowCount,
      stalledExerciseIds: stalledIds,
      overMrvMuscles: overMrv,
    );
  }

  static double estimateE1rmKg(double weightKg, int reps) =>
      _estimateEpley1Rm(weightKg, reps);
}

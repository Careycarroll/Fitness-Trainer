import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/assets/exercise_def.dart';
import '../data/repositories/data_repository.dart';
import '../engine/engine_models.dart';
import '../engine/progression_engine.dart';
import '../engine/workout_logic.dart';
import 'app_providers.dart';
import 'engine_providers.dart';
import 'feature_providers.dart';
import 'settings_provider.dart';

Map<String, List<ExerciseSessionSnapshot>> buildExerciseHistorySnapshots(
  List<CompletedSetWithDate> completed,
) {
  final byExDate = <String, Map<String, List<CompletedSetWithDate>>>{};
  for (final item in completed) {
    final s = item.set;
    if (s.setType == 'warmup' || s.parentSetId != null) continue;
    if ((s.reps ?? 0) <= 0) continue;
    byExDate
        .putIfAbsent(s.exerciseId, () => {})
        .putIfAbsent(item.sessionDate, () => [])
        .add(item);
  }

  final out = <String, List<ExerciseSessionSnapshot>>{};
  for (final exEntry in byExDate.entries) {
    final snaps = <ExerciseSessionSnapshot>[];
    for (final dateEntry in exEntry.value.entries) {
      final sets = dateEntry.value;
      double topWeight = 0.0;
      int minReps = 999;
      int sumReps = 0;
      double sumRir = 0.0;
      int rirCount = 0;
      double bestE1rm = 0.0;

      for (final item in sets) {
        final w = item.set.weightKg ?? 0.0;
        final r = item.set.reps ?? 0;
        topWeight = math.max(topWeight, w);
        minReps = math.min(minReps, r);
        sumReps += r;
        if (item.set.rir != null) {
          sumRir += item.set.rir!;
          rirCount++;
        }
        bestE1rm = math.max(
          bestE1rm,
          ProgressionEngine.estimateE1rmKg(w, r, rir: item.set.rir),
        );
      }

      snaps.add(ExerciseSessionSnapshot(
        date: dateEntry.key,
        topWeightKg: topWeight,
        minReps: minReps == 999 ? 0 : minReps,
        avgReps: sets.isEmpty ? 0.0 : sumReps / sets.length,
        avgRir: rirCount > 0 ? sumRir / rirCount : 2.0,
        bestE1rmKg: bestE1rm,
      ));
    }
    snaps.sort((a, b) => b.date.compareTo(a.date));
    out[exEntry.key] = snaps;
  }
  return out;
}

Map<String, double> computeRolling7DayMuscleSets(
  List<CompletedSetWithDate> completed,
  Map<String, ExerciseDef> exercises, {
  DateTime? now,
}) {
  final refNow = now ?? DateTime.now();
  final today = DateTime(refNow.year, refNow.month, refNow.day);
  final cutoff = today.subtract(const Duration(days: 6));
  final vol = <String, double>{};
  for (final item in completed) {
    final dt = DateTime.tryParse(item.sessionDate);
    if (dt == null || DateTime(dt.year, dt.month, dt.day).isBefore(cutoff)) {
      continue;
    }
    final ex = exercises[item.set.exerciseId];
    if (ex == null) continue;
    final eff = WorkoutLogic.effectiveSetWeight(
      item.set.setType,
      item.set.rir,
      hasParent: item.set.parentSetId != null,
    );
    if (eff <= 0) continue;
    for (final m in ex.primaryMuscles) {
      vol[m] = (vol[m] ?? 0.0) + eff;
    }
    for (final m in ex.secondaryMuscles) {
      vol[m] = (vol[m] ?? 0.0) + eff * 0.5;
    }
  }
  return vol;
}

final reactiveDeloadProvider = Provider<ReactiveDeloadAssessment>((ref) {
  final completed =
      ref.watch(completedSetsWithDateProvider).valueOrNull ?? const [];
  final exercises = ref.watch(mergedExerciseCatalogProvider);
  final userLandmarks = ref.watch(volumeLandmarksProvider);
  final engineDefs = ref.watch(engineDefsProvider).valueOrNull;
  final readinessMap = ref.watch(readinessProvider);

  final mergedLandmarks = <String, VolumeLandmarkDef>{
    ...?engineDefs?.landmarks,
    for (final e in userLandmarks.entries)
      e.key: VolumeLandmarkDef(
        mv: e.value.mv,
        mev: e.value.mev,
        mav: e.value.mav,
        mrv: e.value.mrv,
      ),
  };

  return ProgressionEngine.assessReactiveDeload(
    historyByExercise: buildExerciseHistorySnapshots(completed),
    readinessCheckIns: readinessMap.values.toList(),
    weeklyMuscleSets: computeRolling7DayMuscleSets(completed, exercises),
    landmarks: mergedLandmarks,
  );
});

/// Deterministic 1-line rationale pill for Focus & Wallboard exercise cards (`#270`).
final exerciseCoachNoteProvider =
    Provider.family<String?, ({String exerciseId, String unit})>((ref, args) {
  final completed =
      ref.watch(completedSetsInWindowProvider(60)).valueOrNull ?? const [];
  if (completed.isEmpty) return null;
  final catalog = ref.watch(mergedExerciseCatalogProvider);
  final ex = catalog[args.exerciseId];
  if (ex == null) return null;
  final history = buildExerciseHistorySnapshots(completed)[args.exerciseId];
  if (history == null || history.isEmpty) return null;

  final p = ref.watch(
    appPreferencesProvider.select(
      (s) => (
        defaultRir: s.defaultRir,
        plateIncrementKg: s.plateIncrementKg,
        plateIncrementLb: s.plateIncrementLb,
      ),
    ),
  );
  final exPref = ref.watch(exercisePrefsProvider)[args.exerciseId];
  final maxKg = ref.watch(knownMaxesProvider)[args.exerciseId];
  final rx = ProgressionEngine.prescribeNext(
    exercise: ex,
    history: history,
    repMin: ex.repLow ?? 6,
    repMax: ex.repHigh ?? 10,
    targetRir: p.defaultRir,
    unit: args.unit,
    customStep: exPref?.stepForUnit(args.unit),
    defaultPlateIncrement:
        args.unit == 'kg' ? p.plateIncrementKg : p.plateIncrementLb,
    known1RmKg: maxKg,
  );
  if (rx.rationale.trim().isEmpty) return null;
  return 'Coach: ${rx.rationale}';
});

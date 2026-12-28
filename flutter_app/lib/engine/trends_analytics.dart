import '../data/assets/exercise_def.dart';
import '../data/repositories/data_repository.dart';
import 'engine_models.dart';
import 'workout_logic.dart';

const List<String> kCoreMuscles = [
  'chest',
  'lats',
  'mid_back',
  'upper_back',
  'quads',
  'hamstrings',
  'glutes',
  'calves',
  'front_delts',
  'side_delts',
  'rear_delts',
  'biceps',
  'triceps',
  'abs',
  'traps',
];

enum MuscleVolumeStatus { belowMev, productive, aboveMav, overMrv }

class MuscleRingData {
  final String muscle;
  final double weeklySets;
  final int mev;
  final int mav;
  final int mrv;
  final MuscleVolumeStatus status;

  const MuscleRingData({
    required this.muscle,
    required this.weeklySets,
    required this.mev,
    required this.mav,
    required this.mrv,
    required this.status,
  });
}

class E1rmPoint {
  final String date;
  final double e1rmKg;
  final double weightKg;
  final int reps;

  const E1rmPoint({
    required this.date,
    required this.e1rmKg,
    required this.weightKg,
    required this.reps,
  });
}

class WeeklyPrEntry {
  final String exerciseId;
  final String date;
  final double weightKg;
  final int reps;
  final double e1rmKg;

  const WeeklyPrEntry({
    required this.exerciseId,
    required this.date,
    required this.weightKg,
    required this.reps,
    required this.e1rmKg,
  });
}

class TrendsAnalytics {
  static List<CompletedSetWithDate> filterByDays(
    List<CompletedSetWithDate> all, {
    int? days,
    DateTime? now,
  }) {
    if (days == null) return all;
    final refNow = now ?? DateTime.now();
    final cutoff = DateTime(refNow.year, refNow.month, refNow.day)
        .subtract(Duration(days: days - 1));
    return all.where((e) {
      final dt = DateTime.tryParse(e.sessionDate);
      return dt != null && !dt.isBefore(cutoff);
    }).toList();
  }

  static List<MuscleRingData> computeMuscleRings({
    required List<CompletedSetWithDate> sets,
    required Map<String, ExerciseDef> exercises,
    required Map<String, VolumeLandmarkDef> landmarks,
    required double weeks,
  }) {
    final safeWeeks = weeks <= 0 ? 1.0 : weeks;
    final rawTotals = <String, double>{for (final m in kCoreMuscles) m: 0.0};

    for (final entry in sets) {
      final ex = exercises[entry.set.exerciseId];
      if (ex == null) continue;
      final eff = WorkoutLogic.effectiveSetWeight(
        entry.set.setType,
        entry.set.rir,
        hasParent: entry.set.parentSetId != null,
      );
      if (eff <= 0) continue;
      for (final m in ex.primaryMuscles) {
        if (rawTotals.containsKey(m)) {
          rawTotals[m] = rawTotals[m]! + eff;
        }
      }
      for (final m in ex.secondaryMuscles) {
        if (rawTotals.containsKey(m)) {
          rawTotals[m] = rawTotals[m]! + eff * 0.5;
        }
      }
    }

    return kCoreMuscles.map((m) {
      final lm = landmarks[m] ?? const VolumeLandmarkDef(mv: 4, mev: 6, mav: 12, mrv: 18);
      final weekly = rawTotals[m]! / safeWeeks;
      final MuscleVolumeStatus status;
      if (weekly < lm.mev) {
        status = MuscleVolumeStatus.belowMev;
      } else if (weekly <= lm.mav) {
        status = MuscleVolumeStatus.productive;
      } else if (weekly <= lm.mrv) {
        status = MuscleVolumeStatus.aboveMav;
      } else {
        status = MuscleVolumeStatus.overMrv;
      }
      return MuscleRingData(
        muscle: m,
        weeklySets: weekly,
        mev: lm.mev,
        mav: lm.mav,
        mrv: lm.mrv,
        status: status,
      );
    }).toList();
  }

  static List<E1rmPoint> computeE1rmSeries({
    required List<CompletedSetWithDate> sets,
    required String exerciseId,
  }) {
    final bestByDate = <String, E1rmPoint>{};
    for (final entry in sets) {
      if (entry.set.exerciseId != exerciseId) continue;
      final wt = entry.set.weightKg ?? 0.0;
      final reps = entry.set.reps ?? 0;
      if (wt <= 0 || reps <= 0) continue;
      final e1rm = WorkoutLogic.estimate1RmKg(wt, reps);
      final prev = bestByDate[entry.sessionDate];
      if (prev == null || e1rm > prev.e1rmKg) {
        bestByDate[entry.sessionDate] = E1rmPoint(
          date: entry.sessionDate,
          e1rmKg: e1rm,
          weightKg: wt,
          reps: reps,
        );
      }
    }
    final list = bestByDate.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  static List<WeeklyPrEntry> computeWeeklyPrs(
    List<CompletedSetWithDate> sets,
  ) {
    final bestByEx = <String, WeeklyPrEntry>{};
    for (final entry in sets) {
      final wt = entry.set.weightKg ?? 0.0;
      final reps = entry.set.reps ?? 0;
      if (wt <= 0 || reps <= 0) continue;
      final e1rm = WorkoutLogic.estimate1RmKg(wt, reps);
      final prev = bestByEx[entry.set.exerciseId];
      if (prev == null || e1rm > prev.e1rmKg || entry.set.isPr == 1) {
        if (prev == null || e1rm >= prev.e1rmKg) {
          bestByEx[entry.set.exerciseId] = WeeklyPrEntry(
            exerciseId: entry.set.exerciseId,
            date: entry.sessionDate,
            weightKg: wt,
            reps: reps,
            e1rmKg: e1rm,
          );
        }
      }
    }
    final list = bestByEx.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  static List<bool> currentWeekActivity(
    List<CompletedSetWithDate> all, {
    DateTime? now,
  }) {
    final refNow = now ?? DateTime.now();
    final today = DateTime(refNow.year, refNow.month, refNow.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final activeDates = all.map((e) => e.sessionDate).toSet();
    return List.generate(7, (i) {
      final d = monday.add(Duration(days: i));
      final iso =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      return activeDates.contains(iso);
    });
  }
}

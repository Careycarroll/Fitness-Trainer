import 'dart:math' as math;

import '../data/assets/exercise_def.dart';
import '../data/repositories/data_repository.dart';
import 'adaptive_tdee_engine.dart';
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

class TrendPoint {
  final String label;
  final double value;
  const TrendPoint(this.label, this.value);
}

class BoxRangePoint {
  final String label;
  final double min;
  final double q1;
  final double median;
  final double q3;
  final double max;

  const BoxRangePoint({
    required this.label,
    required this.min,
    required this.q1,
    required this.median,
    required this.q3,
    required this.max,
  });
}

class BubblePoint {
  final String label;
  final double y;
  final double size;
  const BubblePoint(this.label, this.y, this.size);
}

class SparklineEntry {
  final String exerciseId;
  final String name;
  final List<double> values;
  final double delta;
  const SparklineEntry(this.exerciseId, this.name, this.values, this.delta);
}

class DumbbellSlopeEntry {
  final String exerciseId;
  final String name;
  final double startValue;
  final double endValue;
  const DumbbellSlopeEntry(this.exerciseId, this.name, this.startValue, this.endValue);
}

class StackedBucket {
  final String label;
  final List<double> segments;
  const StackedBucket(this.label, this.segments);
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
      final e1rm = WorkoutLogic.estimate1RmKg(wt, reps, rir: entry.set.rir);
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
      final e1rm = WorkoutLogic.estimate1RmKg(wt, reps, rir: entry.set.rir);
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

  static List<TrendPoint> computeExerciseSeries(
    List<CompletedSetWithDate> sets,
    String exerciseId,
    String metric,
    String unit, {
    Map<String, ExerciseDef> catalog = const {},
    Map<String, bool> countBothOverrides = const {},
  }) {
    final byDate = <String, List<CompletedSetWithDate>>{};
    for (final e in sets) {
      if (e.set.exerciseId != exerciseId) continue;
      byDate.putIfAbsent(e.sessionDate, () => []).add(e);
    }
    final dates = byDate.keys.toList()..sort();
    final ex = catalog[exerciseId];
    final mult = WorkoutLogic.volumeLoadMultiplier(
      ex,
      countBothOverride: countBothOverrides[exerciseId],
    );
    final out = <TrendPoint>[];
    for (final d in dates) {
      final list = byDate[d]!;
      double val = 0.0;
      switch (metric) {
        case 'best_weight':
          for (final s in list) {
            final w = WorkoutLogic.kgToDisplay(s.set.weightKg, unit);
            if (w > val) val = w;
          }
        case 'volume':
          for (final s in list) {
            val += WorkoutLogic.kgToDisplay(s.set.weightKg, unit) * (s.set.reps ?? 0) * mult;
          }
        case 'reps':
          for (final s in list) {
            val += (s.set.reps ?? 0).toDouble();
          }
        case 'rir':
          final rirs = list.map((s) => s.set.rir).whereType<double>().toList();
          if (rirs.isNotEmpty) {
            val = rirs.reduce((a, b) => a + b) / rirs.length;
          }
        default: // e1rm
          for (final s in list) {
            final wt = s.set.weightKg ?? 0.0;
            final reps = s.set.reps ?? 0;
            if (wt > 0 && reps > 0) {
              final e1rm = WorkoutLogic.kgToDisplay(
                WorkoutLogic.estimate1RmKg(wt, reps, rir: s.set.rir),
                unit,
              );
              if (e1rm > val) val = e1rm;
            }
          }
      }
      out.add(TrendPoint(d, val));
    }
    return out;
  }

  static List<TrendPoint> computeWeeklyWorkouts(List<CompletedSetWithDate> sets, {int weeksBack = 12}) {
    final byWeek = <String, Set<String>>{};
    for (final e in sets) {
      final dt = DateTime.tryParse(e.sessionDate);
      if (dt == null) continue;
      final mon = dt.subtract(Duration(days: dt.weekday - 1));
      final key = '${mon.month}/${mon.day}';
      byWeek.putIfAbsent(key, () => {}).add(e.sessionDate);
    }
    final keys = byWeek.keys.toList();
    final sliced = keys.length > weeksBack ? keys.sublist(keys.length - weeksBack) : keys;
    return [for (final k in sliced) TrendPoint(k, byWeek[k]!.length.toDouble())];
  }

  static List<TrendPoint> computeWeeklyTonnage(
    List<CompletedSetWithDate> sets,
    String unit, {
    int weeksBack = 12,
    Map<String, ExerciseDef> catalog = const {},
    Map<String, bool> countBothOverrides = const {},
  }) {
    final byWeek = <String, double>{};
    for (final e in sets) {
      final dt = DateTime.tryParse(e.sessionDate);
      if (dt == null) continue;
      final mon = dt.subtract(Duration(days: dt.weekday - 1));
      final key = '${mon.month}/${mon.day}';
      final ex = catalog[e.set.exerciseId];
      final mult = WorkoutLogic.volumeLoadMultiplier(
        ex,
        countBothOverride: countBothOverrides[e.set.exerciseId],
      );
      final vol = WorkoutLogic.kgToDisplay(e.set.weightKg, unit) * (e.set.reps ?? 0) * mult;
      byWeek[key] = (byWeek[key] ?? 0.0) + vol;
    }
    final keys = byWeek.keys.toList();
    final sliced = keys.length > weeksBack ? keys.sublist(keys.length - weeksBack) : keys;
    return [for (final k in sliced) TrendPoint(k, byWeek[k]!)];
  }

  static Map<String, double> computeRepRangeDistribution(List<CompletedSetWithDate> sets) {
    var str = 0.0, hyp = 0.0, end = 0.0;
    for (final e in sets) {
      final r = e.set.reps ?? 0;
      if (r <= 0) continue;
      if (r <= 5) {
        str += 1;
      } else if (r <= 12) {
        hyp += 1;
      } else {
        end += 1;
      }
    }
    return {'1-5 Str': str, '6-12 Hyp': hyp, '13+ End': end};
  }

  static Map<String, double> computeRirZoneDistribution(List<CompletedSetWithDate> sets) {
    var z01 = 0.0, z2 = 0.0, z3 = 0.0;
    for (final e in sets) {
      final rir = e.set.rir;
      if (rir == null) continue;
      if (rir <= 1.0) {
        z01 += 1;
      } else if (rir <= 2.0) {
        z2 += 1;
      } else {
        z3 += 1;
      }
    }
    return {'RIR 0-1': z01, 'RIR 2': z2, 'RIR 3+': z3};
  }

  static List<StackedBucket> computeWeeklyRirStacked(List<CompletedSetWithDate> sets) {
    final byWeek = <String, List<double>>{};
    for (final e in sets) {
      final dt = DateTime.tryParse(e.sessionDate);
      final rir = e.set.rir;
      if (dt == null || rir == null) continue;
      final mon = dt.subtract(Duration(days: dt.weekday - 1));
      final key = '${mon.month}/${mon.day}';
      final arr = byWeek.putIfAbsent(key, () => [0, 0, 0]);
      if (rir <= 1.0) {
        arr[0] += 1;
      } else if (rir <= 2.0) {
        arr[1] += 1;
      } else {
        arr[2] += 1;
      }
    }
    return byWeek.entries.map((e) => StackedBucket(e.key, e.value)).toList();
  }

  static Map<String, double> computeIntensityHistogram(
    List<CompletedSetWithDate> sets,
    Map<String, double> known1RmKg,
  ) {
    final buckets = <String, double>{
      '<65%': 0,
      '65-75%': 0,
      '75-85%': 0,
      '85-95%': 0,
      '95%+': 0,
    };
    for (final e in sets) {
      final wt = e.set.weightKg ?? 0.0;
      final maxKg = known1RmKg[e.set.exerciseId] ?? 0.0;
      if (wt <= 0 || maxKg <= 0) continue;
      final pct = (wt / maxKg) * 100.0;
      if (pct < 65) {
        buckets['<65%'] = buckets['<65%']! + 1;
      } else if (pct < 75) {
        buckets['65-75%'] = buckets['65-75%']! + 1;
      } else if (pct < 85) {
        buckets['75-85%'] = buckets['75-85%']! + 1;
      } else if (pct < 95) {
        buckets['85-95%'] = buckets['85-95%']! + 1;
      } else {
        buckets['95%+'] = buckets['95%+']! + 1;
      }
    }
    return buckets;
  }

  static List<BoxRangePoint> computeBoxRangeBySession(
    List<CompletedSetWithDate> sets,
    String exerciseId,
    String unit,
  ) {
    final byDate = <String, List<double>>{};
    for (final e in sets) {
      if (e.set.exerciseId != exerciseId) continue;
      final w = WorkoutLogic.kgToDisplay(e.set.weightKg, unit);
      if (w > 0) byDate.putIfAbsent(e.sessionDate, () => []).add(w);
    }
    final dates = byDate.keys.toList()..sort();
    return dates.map((d) {
      final vals = byDate[d]!..sort();
      double q(double p) => vals[((vals.length - 1) * p).round()];
      return BoxRangePoint(
        label: d.length >= 10 ? d.substring(5) : d,
        min: vals.first,
        q1: q(0.25),
        median: q(0.5),
        q3: q(0.75),
        max: vals.last,
      );
    }).toList();
  }

  static List<BubblePoint> computeBubblePoints(
    List<CompletedSetWithDate> sets,
    String exerciseId,
    String unit,
  ) {
    final byDate = <String, List<CompletedSetWithDate>>{};
    for (final e in sets) {
      if (e.set.exerciseId != exerciseId) continue;
      byDate.putIfAbsent(e.sessionDate, () => []).add(e);
    }
    final dates = byDate.keys.toList()..sort();
    return dates.map((d) {
      final list = byDate[d]!;
      var sumW = 0.0, cnt = 0, vol = 0.0;
      for (final s in list) {
        final w = WorkoutLogic.kgToDisplay(s.set.weightKg, unit);
        if (w > 0) {
          sumW += w;
          cnt++;
          vol += w * (s.set.reps ?? 0);
        }
      }
      return BubblePoint(d.length >= 10 ? d.substring(5) : d, cnt > 0 ? sumW / cnt : 0, vol);
    }).toList();
  }

  static List<List<double>> computeCorrelationMatrix(
    List<CompletedSetWithDate> sets,
    String exerciseId,
    String unit,
  ) {
    final rows = sets.where((e) => e.set.exerciseId == exerciseId).toList();
    if (rows.length < 2) {
      return List.generate(4, (i) => List.generate(4, (j) => i == j ? 1.0 : 0.0));
    }
    final w = rows.map((e) => WorkoutLogic.kgToDisplay(e.set.weightKg, unit)).toList();
    final r = rows.map((e) => (e.set.reps ?? 0).toDouble()).toList();
    final v = List.generate(rows.length, (i) => w[i] * r[i]);
    final rir = rows.map((e) => e.set.rir ?? 2.0).toList();
    final cols = [w, r, v, rir];

    double pearson(List<double> a, List<double> b) {
      final ma = a.reduce((x, y) => x + y) / a.length;
      final mb = b.reduce((x, y) => x + y) / b.length;
      double num = 0, da = 0, db = 0;
      for (var i = 0; i < a.length; i++) {
        final xa = a[i] - ma;
        final xb = b[i] - mb;
        num += xa * xb;
        da += xa * xa;
        db += xb * xb;
      }
      final denom = math.sqrt(da * db);
      return denom == 0 ? 0.0 : (num / denom).clamp(-1.0, 1.0);
    }

    return List.generate(4, (i) => List.generate(4, (j) => pearson(cols[i], cols[j])));
  }

  static List<SparklineEntry> computeTopLiftSparklines(
    List<CompletedSetWithDate> sets,
    Map<String, ExerciseDef> exercises,
    String unit, {
    int limit = 6,
  }) {
    final counts = <String, int>{};
    for (final e in sets) {
      if ((e.set.weightKg ?? 0) > 0 && (e.set.reps ?? 0) > 0) {
        counts[e.set.exerciseId] = (counts[e.set.exerciseId] ?? 0) + 1;
      }
    }
    final top = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return top.take(limit).map((id) {
      final pts = computeExerciseSeries(sets, id, 'e1rm', unit);
      final vals = pts.map((p) => p.value).toList();
      final delta = vals.length >= 2 ? vals.last - vals.first : 0.0;
      return SparklineEntry(id, exercises[id]?.name ?? id, vals, delta);
    }).toList();
  }

  static List<DumbbellSlopeEntry> computeDumbbellSlopes(
    List<CompletedSetWithDate> sets,
    Map<String, ExerciseDef> exercises,
    String unit, {
    int limit = 6,
  }) {
    final sp = computeTopLiftSparklines(sets, exercises, unit, limit: limit);
    return sp
        .where((e) => e.values.isNotEmpty)
        .map((e) => DumbbellSlopeEntry(e.exerciseId, e.name, e.values.first, e.values.last))
        .toList();
  }

  static Map<String, int> computeHeatmapCounts(List<CompletedSetWithDate> sets) {
    final byDate = <String, Set<String>>{};
    for (final e in sets) {
      byDate.putIfAbsent(e.sessionDate, () => {}).add(e.set.sessionId);
    }
    return byDate.map((k, v) => MapEntry(k, v.length));
  }

  /// Computes daily/rolling nutrition series for `TrendCardType.nutrition` (`#214`, `#288`).
  static List<TrendPoint> computeDailyNutritionSeries({
    required List<DailyNutritionEntry> days,
    required List<WeighInEntry> weighIns,
    required String metric,
    int targetCalories = 2400,
    int? cutoffDays,
  }) {
    final sorted = List<DailyNutritionEntry>.from(days)
      ..sort((a, b) => a.date.compareTo(b.date));
    final filtered = cutoffDays != null && sorted.isNotEmpty
        ? () {
            final last = DateTime.tryParse(sorted.last.date);
            if (last == null) return sorted;
            final cutoff = last.subtract(Duration(days: cutoffDays));
            final cutoffIso = '${cutoff.year.toString().padLeft(4, '0')}-'
                '${cutoff.month.toString().padLeft(2, '0')}-'
                '${cutoff.day.toString().padLeft(2, '0')}';
            return sorted.where((d) => d.date.compareTo(cutoffIso) >= 0).toList();
          }()
        : sorted;

    if (metric == 'protein') {
      return filtered.map((d) => TrendPoint(d.date, d.proteinG.toDouble())).toList();
    }
    if (metric == 'macro_adherence') {
      final safeTarget = targetCalories > 0 ? targetCalories : 2400;
      return filtered.map((d) {
        final pct = (1.0 - ((d.calories - safeTarget).abs() / safeTarget)) * 100.0;
        return TrendPoint(d.date, pct.clamp(0.0, 100.0));
      }).toList();
    }
    if (metric == 'adaptive_tdee') {
      final out = <TrendPoint>[];
      for (final d in filtered) {
        final dt = DateTime.tryParse(d.date);
        if (dt == null) continue;
        final report = AdaptiveTdeeEngine.estimate(
          nutritionDays: sorted.where((x) => x.date.compareTo(d.date) <= 0).toList(),
          weighIns: weighIns.where((w) => w.date.compareTo(d.date) <= 0).toList(),
          now: dt,
        );
        if (report.estimatedTdeeKcal != null) {
          out.add(TrendPoint(d.date, report.estimatedTdeeKcal!));
        }
      }
      return out;
    }
    return filtered.map((d) => TrendPoint(d.date, d.calories.toDouble())).toList();
  }
}

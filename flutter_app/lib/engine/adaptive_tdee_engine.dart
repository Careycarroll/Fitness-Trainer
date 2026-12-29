import 'dart:math' as math;

/// Pure-Dart 100% offline Adaptive TDEE & energy-balance estimator (`#288`).
enum NutritionGoalMode { cut, maintain, leanBulk }

enum EnergyBalanceState {
  steepDeficit,
  mildDeficit,
  maintenance,
  surplus,
  unknown,
}

enum TdeeConfidence { insufficient, low, medium, high }

class DailyNutritionEntry {
  final String date; // YYYY-MM-DD
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;

  const DailyNutritionEntry({
    required this.date,
    required this.calories,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatG = 0,
  });
}

class WeighInEntry {
  final String date; // YYYY-MM-DD
  final double weightKg;

  const WeighInEntry({required this.date, required this.weightKg});
}

class TrendWeightPoint {
  final String date;
  final double rawKg;
  final double trendKg;

  const TrendWeightPoint({
    required this.date,
    required this.rawKg,
    required this.trendKg,
  });
}

class AdaptiveTdeeReport {
  final double? estimatedTdeeKcal;
  final double? avgDailyIntakeKcal;
  final double? avgDailyProteinG;
  final double? trendWeightStartKg;
  final double? trendWeightEndKg;
  final double? weeklyWeightDeltaKg;
  final double? estimatedDailyBalanceKcal;
  final EnergyBalanceState balanceState;
  final TdeeConfidence confidence;
  final int loggedNutritionDays;
  final int weighInCount;
  final double fatigueBudgetMultiplier;
  final ({int trainingCal, int restCal, int proteinG})? suggestedTargets;
  final List<TrendWeightPoint> trendSeries;
  final String summaryNote;

  const AdaptiveTdeeReport({
    this.estimatedTdeeKcal,
    this.avgDailyIntakeKcal,
    this.avgDailyProteinG,
    this.trendWeightStartKg,
    this.trendWeightEndKg,
    this.weeklyWeightDeltaKg,
    this.estimatedDailyBalanceKcal,
    required this.balanceState,
    required this.confidence,
    required this.loggedNutritionDays,
    required this.weighInCount,
    required this.fatigueBudgetMultiplier,
    this.suggestedTargets,
    this.trendSeries = const [],
    required this.summaryNote,
  });
}

abstract final class AdaptiveTdeeEngine {
  static const double _kcalPerKg = 7700.0;
  static const double _emaAlpha = 0.25;

  /// Smooths raw bodyweight entries using a 7-day EMA (α = 0.25).
  static List<TrendWeightPoint> computeTrendWeightSeries(
    List<WeighInEntry> entries,
  ) {
    if (entries.isEmpty) return const [];
    final sorted = List<WeighInEntry>.from(entries)
      ..sort((a, b) => a.date.compareTo(b.date));
    final out = <TrendWeightPoint>[];
    double? ema;
    for (final e in sorted) {
      if (e.weightKg <= 0) continue;
      ema = ema == null ? e.weightKg : (_emaAlpha * e.weightKg + (1 - _emaAlpha) * ema);
      out.add(TrendWeightPoint(date: e.date, rawKg: e.weightKg, trendKg: ema));
    }
    return out;
  }

  static AdaptiveTdeeReport estimate({
    required List<DailyNutritionEntry> nutritionDays,
    required List<WeighInEntry> weighIns,
    NutritionGoalMode goal = NutritionGoalMode.maintain,
    int windowDays = 21,
    DateTime? now,
  }) {
    final safeWindow = windowDays.clamp(14, 28);
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final cutoff = today.subtract(Duration(days: safeWindow - 1));
    final cutoffIso = _isoDate(cutoff);
    final todayIso = _isoDate(today);

    // Filter to window & exclude half-logged days (< 500 kcal).
    final validNutrition = nutritionDays.where((d) {
      return d.calories >= 500 &&
          d.date.compareTo(cutoffIso) >= 0 &&
          d.date.compareTo(todayIso) <= 0;
    }).toList();

    final windowWeighIns = weighIns.where((w) {
      return w.weightKg > 0 &&
          w.date.compareTo(cutoffIso) >= 0 &&
          w.date.compareTo(todayIso) <= 0;
    }).toList();

    final trendSeries = computeTrendWeightSeries(windowWeighIns);
    final spanDays = trendSeries.length >= 2
        ? _daysBetween(trendSeries.first.date, trendSeries.last.date)
        : 0;

    final avgIntake = validNutrition.isEmpty
        ? null
        : validNutrition.fold<int>(0, (s, d) => s + d.calories) /
            validNutrition.length;
    final avgProtein = validNutrition.isEmpty
        ? null
        : validNutrition.fold<int>(0, (s, d) => s + d.proteinG) /
            validNutrition.length;

    if (validNutrition.length < 7 || trendSeries.length < 4 || spanDays < 10) {
      return AdaptiveTdeeReport(
        avgDailyIntakeKcal: avgIntake,
        avgDailyProteinG: avgProtein,
        trendWeightStartKg: trendSeries.isNotEmpty ? trendSeries.first.trendKg : null,
        trendWeightEndKg: trendSeries.isNotEmpty ? trendSeries.last.trendKg : null,
        balanceState: EnergyBalanceState.unknown,
        confidence: TdeeConfidence.insufficient,
        loggedNutritionDays: validNutrition.length,
        weighInCount: trendSeries.length,
        fatigueBudgetMultiplier: 1.0,
        trendSeries: trendSeries,
        summaryNote:
            'Log at least 7 full days of meals (500+ kcal) and 4 weigh-ins over 10+ days to unlock Adaptive TDEE '
            '(${validNutrition.length}/7 meals, ${trendSeries.length}/4 weigh-ins).',
      );
    }

    final startTrend = trendSeries.first.trendKg;
    final endTrend = trendSeries.last.trendKg;
    final deltaKg = endTrend - startTrend;
    final weeklyDeltaKg = (deltaKg / spanDays) * 7.0;

    final rawTdee = avgIntake! - (deltaKg * _kcalPerKg) / spanDays;
    final estimatedTdee = rawTdee.clamp(1200.0, 5500.0);
    final dailyBalance = avgIntake - estimatedTdee;

    final EnergyBalanceState balanceState;
    final double fatigueMult;
    final String balanceLabel;
    if (dailyBalance < -400.0) {
      balanceState = EnergyBalanceState.steepDeficit;
      fatigueMult = 0.88;
      balanceLabel = 'Steep deficit (−12% fatigue budget)';
    } else if (dailyBalance < -150.0) {
      balanceState = EnergyBalanceState.mildDeficit;
      fatigueMult = 0.95;
      balanceLabel = 'Mild deficit (−5% fatigue budget)';
    } else if (dailyBalance <= 150.0) {
      balanceState = EnergyBalanceState.maintenance;
      fatigueMult = 1.00;
      balanceLabel = 'Maintenance';
    } else {
      balanceState = EnergyBalanceState.surplus;
      final adequateProtein =
          avgProtein != null && endTrend > 0 && (avgProtein / endTrend) >= 1.6;
      fatigueMult = adequateProtein ? 1.05 : 1.00;
      balanceLabel = adequateProtein
          ? 'Surplus (+5% fatigue budget)'
          : 'Surplus (raise protein ≥1.6 g/kg for bonus)';
    }

    final confidence = (validNutrition.length >= 14 && trendSeries.length >= 10)
        ? TdeeConfidence.high
        : (validNutrition.length >= 10 && trendSeries.length >= 6
            ? TdeeConfidence.medium
            : TdeeConfidence.low);

    final baseGoalCal = switch (goal) {
      NutritionGoalMode.cut => estimatedTdee - 350.0,
      NutritionGoalMode.maintain => estimatedTdee,
      NutritionGoalMode.leanBulk => estimatedTdee + 250.0,
    };
    final trainingCal = math.max(1200, (baseGoalCal + 150.0).round());
    final restCal = math.max(1200, (baseGoalCal - 150.0).round());
    final proteinG = math.max(60, (endTrend * 2.0).round());

    return AdaptiveTdeeReport(
      estimatedTdeeKcal: estimatedTdee,
      avgDailyIntakeKcal: avgIntake,
      avgDailyProteinG: avgProtein,
      trendWeightStartKg: startTrend,
      trendWeightEndKg: endTrend,
      weeklyWeightDeltaKg: weeklyDeltaKg,
      estimatedDailyBalanceKcal: dailyBalance,
      balanceState: balanceState,
      confidence: confidence,
      loggedNutritionDays: validNutrition.length,
      weighInCount: trendSeries.length,
      fatigueBudgetMultiplier: fatigueMult,
      suggestedTargets: (
        trainingCal: trainingCal,
        restCal: restCal,
        proteinG: proteinG,
      ),
      trendSeries: trendSeries,
      summaryNote:
          'Est. TDEE ${estimatedTdee.round()} kcal · $balanceLabel (${confidence.name} confidence)',
    );
  }

  static int _daysBetween(String startIso, String endIso) {
    final s = DateTime.tryParse(startIso);
    final e = DateTime.tryParse(endIso);
    if (s == null || e == null) return 0;
    final d = e.difference(s).inDays;
    return d < 0 ? 0 : d;
  }

  static String _isoDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';
}

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../engine/adaptive_tdee_engine.dart';
import '../engine/food_staples_engine.dart';
import '../services/barcode_food_service.dart';
import 'feature_providers.dart';

final barcodeFoodServiceProvider = Provider<BarcodeFoodService>(
  (_) => BarcodeFoodService(),
);

final foodStaplesCatalogProvider =
    FutureProvider<List<FoodStapleItem>>((ref) async {
  try {
    final raw = await rootBundle.loadString('assets/data/food_staples.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return FoodStaplesEngine.parseCatalogJson(decoded);
  } catch (_) {
    return const <FoodStapleItem>[];
  }
});

final nutritionGoalModeProvider = StateProvider<NutritionGoalMode>(
  (_) => NutritionGoalMode.maintain,
);

/// Offline Adaptive TDEE estimate over the last 21 days (`#288`).
final adaptiveTdeeProvider = Provider<AdaptiveTdeeReport>((ref) {
  final meals =
      ref.watch(recentMealsProvider).valueOrNull ?? const <MealLog>[];
  final bodyMetrics =
      ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
  final goal = ref.watch(nutritionGoalModeProvider);

  final byDate = <String, ({int cal, int p, int c, int f})>{};
  for (final m in meals) {
    final prev = byDate[m.date] ?? (cal: 0, p: 0, c: 0, f: 0);
    byDate[m.date] = (
      cal: prev.cal + m.calories,
      p: prev.p + m.proteinG,
      c: prev.c + m.carbsG,
      f: prev.f + m.fatG,
    );
  }

  final nutritionDays = byDate.entries
      .map(
        (e) => DailyNutritionEntry(
          date: e.key,
          calories: e.value.cal,
          proteinG: e.value.p,
          carbsG: e.value.c,
          fatG: e.value.f,
        ),
      )
      .toList();

  final weighIns = bodyMetrics
      .map((b) => WeighInEntry(date: b.date, weightKg: b.weightKg))
      .toList();

  return AdaptiveTdeeEngine.estimate(
    nutritionDays: nutritionDays,
    weighIns: weighIns,
    goal: goal,
  );
});

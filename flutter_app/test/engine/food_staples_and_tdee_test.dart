import 'dart:convert';
import 'dart:io';

import 'package:fitness_trainer/engine/adaptive_tdee_engine.dart';
import 'package:fitness_trainer/engine/fatigue_budget_engine.dart';
import 'package:fitness_trainer/engine/food_staples_engine.dart';
import 'package:flutter_test/flutter_test.dart';

File _resolveStaplesFile() {
  final direct = File('assets/data/food_staples.json');
  if (direct.existsSync()) return direct;
  final nested = File('flutter_app/assets/data/food_staples.json');
  if (nested.existsSync()) return nested;
  throw StateError('Unable to locate food_staples.json');
}

void main() {
  test('food_staples.json contains >= 100 valid items and supports search, scaling & barcode lookup', () {
    final raw = _resolveStaplesFile().readAsStringSync();
    final catalog = FoodStaplesEngine.parseCatalogJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    expect(catalog.length, greaterThanOrEqualTo(100));

    final hits = FoodStaplesEngine.search(catalog, 'chicken breast');
    expect(hits, isNotEmpty);
    expect(hits.first.name.toLowerCase(), contains('chicken breast'));

    final doubled = hits.first.scale(2.0);
    expect(doubled.calories, hits.first.calories * 2);
    expect(doubled.proteinG, hits.first.proteinG * 2);

    final barcodeHit = FoodStaplesEngine.lookupBarcode(
      '0048000001016',
      catalog,
      const {},
    );
    expect(barcodeHit, isNotNull);
    expect(barcodeHit!.name.toLowerCase(), contains('tuna'));
  });

  test('AdaptiveTdeeEngine computes EMA trend weight, deficit/surplus & insufficient fallback', () {
    final now = DateTime(2026, 12, 29);

    // Insufficient data
    final insuff = AdaptiveTdeeEngine.estimate(
      nutritionDays: const [DailyNutritionEntry(date: '2026-12-28', calories: 2200)],
      weighIns: const [WeighInEntry(date: '2026-12-28', weightKg: 80.0)],
      now: now,
    );
    expect(insuff.confidence, TdeeConfidence.insufficient);
    expect(insuff.fatigueBudgetMultiplier, 1.0);

    // Steep deficit (2000 kcal intake while losing ~0.9 kg over 14 days -> TDEE ~2495 -> -495 bal)
    final meals = <DailyNutritionEntry>[];
    final weighIns = <WeighInEntry>[];
    for (var i = 14; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      final iso =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      meals.add(DailyNutritionEntry(date: iso, calories: 1900, proteinG: 170));
      weighIns.add(WeighInEntry(date: iso, weightKg: 80.0 - (14 - i) * 0.08));
    }
    final deficit = AdaptiveTdeeEngine.estimate(
      nutritionDays: meals,
      weighIns: weighIns,
      goal: NutritionGoalMode.cut,
      now: now,
    );
    expect(deficit.estimatedTdeeKcal, isNotNull);
    expect(deficit.balanceState, EnergyBalanceState.steepDeficit);
    expect(deficit.fatigueBudgetMultiplier, 0.88);
    expect(deficit.suggestedTargets, isNotNull);
  });

  test('FatigueBudgetEngine applies nutritionMultiplier cleanly', () {
    final snap = FatigueBudgetEngine.evaluate(
      sessionId: 's1',
      sessionSets: const [],
      allCompletedSetsWithDate: const [],
      exercises: const {},
      baseBudget: 20.0,
      nutritionMultiplier: 0.88,
      nutritionNote: 'Steep deficit (−12% fatigue budget)',
    );
    expect(snap.effectiveBudget, closeTo(17.6, 0.01));
    expect(snap.nutritionMultiplier, 0.88);
    expect(snap.nutritionNote, contains('Steep deficit'));
  });
}

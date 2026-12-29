import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine_models.dart';
import '../engine/fatigue_budget_engine.dart';
import 'app_providers.dart';
import 'engine_providers.dart';
import 'feature_providers.dart';
import 'nutrition_providers.dart';
import 'session_providers.dart';
import 'settings_provider.dart';

final liveFatigueBudgetProvider =
    Provider.family<LiveFatigueSnapshot, String>((ref, sessionId) {
  final sessionSets =
      ref.watch(sessionSetsProvider(sessionId)).valueOrNull ?? const [];
  final allCompleted =
      ref.watch(completedSetsInWindowProvider(30)).valueOrNull ?? const [];
  final exercises = ref.watch(mergedExerciseCatalogProvider);
  final userLandmarks = ref.watch(volumeLandmarksProvider);
  final engineDefs = ref.watch(engineDefsProvider).valueOrNull;
  final plannerDefaults = ref.watch(plannerDefaultsProvider);
  final checkIn = ref.watch(readinessProvider)[sessionId];
  final tdeeReport = ref.watch(adaptiveTdeeProvider);

  double baseBudget = 18.0;
  final styles = engineDefs?.styles ?? const <StyleDef>[];
  final activeStyle = styles
      .where((s) => s.id == plannerDefaults.styleId)
      .firstOrNull;
  if (activeStyle != null && activeStyle.fatigueBudget > 0) {
    baseBudget = activeStyle.fatigueBudget.toDouble();
  }

  final mappedUserLandmarks = userLandmarks.map(
    (k, v) => MapEntry(k, (mv: v.mv, mev: v.mev, mav: v.mav, mrv: v.mrv)),
  );

  final nutrMult = tdeeReport.fatigueBudgetMultiplier;
  final nutrNote = nutrMult != 1.0 ? tdeeReport.summaryNote : null;

  return FatigueBudgetEngine.evaluate(
    sessionId: sessionId,
    sessionSets: sessionSets,
    allCompletedSetsWithDate: allCompleted,
    exercises: exercises,
    userLandmarks: mappedUserLandmarks,
    defaultLandmarks: engineDefs?.landmarks ?? const {},
    baseBudget: baseBudget,
    readinessTier: checkIn?.tier,
    nutritionMultiplier: nutrMult,
    nutritionNote: nutrNote,
  );
});

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../engine/engine_models.dart';
import '../engine/home_widget_snapshot.dart';
import '../services/home_widget_service.dart';
import '../ui/theme/app_theme.dart';
import 'app_providers.dart';
import 'coaching_provider.dart';
import 'engine_providers.dart';
import 'feature_providers.dart';
import 'progression_provider.dart';
import 'session_providers.dart';
import 'settings_provider.dart';

String _colorToHex(Color c) {
  final argb = c.toARGB32();
  return '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';
}

HomeWidgetThemeColors resolveWidgetThemeColors(EffectiveThemeConfig eff) {
  final isDark = eff.themeMode != AppThemeMode.light;
  final themeData = isDark
      ? AppTheme.dark(palette: eff.darkPalette, accent: eff.accentColor)
      : AppTheme.light(accent: eff.accentColor, palette: eff.lightPalette);
  final scheme = themeData.colorScheme;
  return HomeWidgetThemeColors(
    bg: _colorToHex(themeData.scaffoldBackgroundColor),
    surface: _colorToHex(scheme.surface),
    surfaceVariant: _colorToHex(scheme.surfaceContainerHighest),
    outline: _colorToHex(scheme.outline),
    onSurface: _colorToHex(scheme.onSurface),
    onSurfaceVariant: _colorToHex(scheme.onSurfaceVariant),
    accent: _colorToHex(scheme.primary),
    onAccent: _colorToHex(scheme.onPrimary),
    isDark: isDark,
  );
}

/// Resolves ordered unique exercise names for today's primary session (and active
/// session) so wide Today's Workout widgets can display the actual exercises.
final todayWidgetExerciseNamesProvider =
    FutureProvider<Map<String, List<String>>>((ref) async {
  final repo = ref.watch(dataRepositoryProvider);
  final active = ref.watch(inProgressSessionProvider).valueOrNull;
  final sessions =
      ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
  final catalog = ref.watch(mergedExerciseCatalogProvider);
  final todayIso = formatIsoDate(DateTime.now());

  final targetIds = <String>{
    if (active != null) active.id,
    for (final s in sessions.where((s) => s.date == todayIso).take(2)) s.id,
  };
  final result = <String, List<String>>{};
  for (final sid in targetIds) {
    final sets = await repo.watchSets(sid).first;
    final seen = <String>{};
    final names = <String>[];
    for (final st in sets) {
      if (seen.add(st.exerciseId)) {
        final name = catalog[st.exerciseId]?.name ??
            HomeWidgetSnapshot.formatMuscleLabel(st.exerciseId);
        names.add(name);
      }
    }
    result[sid] = names;
  }
  return result;
});

/// Builds the latest pure-Dart [HomeWidgetSnapshot] from live Riverpod state.
final homeWidgetSnapshotProvider = Provider<HomeWidgetSnapshot>((ref) {
  final now = DateTime.now();
  final todayIso = formatIsoDate(now);
  final effTheme = ref.watch(effectiveThemeProvider);
  final prefs = ref.watch(appPreferencesProvider);
  final activeSession = ref.watch(inProgressSessionProvider).valueOrNull;
  final activeSets = activeSession != null
      ? (ref.watch(sessionSetsProvider(activeSession.id)).valueOrNull ??
          const <LoggedSet>[])
      : const <LoggedSet>[];
  final sessions =
      ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
  final consistency = ref.watch(weeklyConsistencyProvider);
  final todayMeals =
      ref.watch(mealsByDateProvider(todayIso)).valueOrNull ?? const <MealLog>[];
  final macroTargets = ref.watch(todayMacroTargetsProvider).valueOrNull ??
      (cal: 2400, p: 180, c: 250, f: 70);
  final recentSets = ref.watch(completedSetsInWindowProvider(14)).valueOrNull ??
      const <CompletedSetWithDate>[];
  final exercises = ref.watch(mergedExerciseCatalogProvider);
  final userLandmarks = ref.watch(volumeLandmarksProvider);
  final engineDefs = ref.watch(engineDefsProvider).valueOrNull;
  final deload = ref.watch(reactiveDeloadProvider);
  final bodyMetrics =
      ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
  final sessionExNames =
      ref.watch(todayWidgetExerciseNamesProvider).valueOrNull ??
          const <String, List<String>>{};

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

  final completedActiveSets =
      activeSets.where((s) => s.isComplete == 1).length;

  return HomeWidgetSnapshot.build(
    now: now,
    theme: resolveWidgetThemeColors(effTheme),
    sessions: sessions,
    consistency: consistency,
    todayMeals: todayMeals,
    macroTargets: macroTargets,
    recentCompletedSets: recentSets,
    exercises: exercises,
    landmarks: mergedLandmarks,
    deloadAssessment: deload,
    bodyMetrics: bodyMetrics,
    weightUnit: prefs.weightUnit,
    inProgressSession: activeSession,
    inProgressCompletedSets: completedActiveSets,
    inProgressTotalSets: activeSets.length,
    sessionExerciseNames: sessionExNames,
  );
});

/// Debounced coordinator that pushes changed [HomeWidgetSnapshot] payloads to
/// Android native SharedPreferences & `AppWidgetManager`.
class HomeWidgetSyncCoordinator {
  HomeWidgetSyncCoordinator(this._ref);

  final Ref _ref;
  Timer? _debounce;
  String? _lastSentJson;
  bool _demoPreviewActive = false;
  bool _disposed = false;

  bool get isDemoPreviewActive => _demoPreviewActive;

  void scheduleSync(HomeWidgetSnapshot snapshot) {
    if (_disposed || _demoPreviewActive) return;
    final service = _ref.read(homeWidgetServiceProvider);
    if (!service.isSupported) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _pushIfChanged(snapshot);
    });
  }

  Future<void> flushNow() async {
    if (_disposed || _demoPreviewActive) return;
    final service = _ref.read(homeWidgetServiceProvider);
    if (!service.isSupported) return;
    _debounce?.cancel();
    final snapshot = _ref.read(homeWidgetSnapshotProvider);
    await _pushIfChanged(snapshot);
  }

  /// Pushes realistic sample data to all Android widgets for layout testing
  /// without modifying the user's real SQLite database.
  Future<void> pushDemoPreview() async {
    if (_disposed) return;
    final service = _ref.read(homeWidgetServiceProvider);
    if (!service.isSupported) return;
    _debounce?.cancel();
    _demoPreviewActive = true;
    final effTheme = _ref.read(effectiveThemeProvider);
    final unit = _ref.read(appPreferencesProvider).weightUnit;
    final demo = HomeWidgetSnapshot.demoPreview(
      now: DateTime.now(),
      theme: resolveWidgetThemeColors(effTheme),
      weightUnit: unit,
    );
    final jsonStr = demo.toJsonString();
    _lastSentJson = jsonStr;
    await service.updateSnapshot(jsonStr);
  }

  /// Exits demo preview mode and immediately pushes real live DB state.
  Future<void> restoreLiveSnapshot() async {
    if (_disposed) return;
    _demoPreviewActive = false;
    _lastSentJson = null;
    await flushNow();
  }

  Future<void> _pushIfChanged(HomeWidgetSnapshot snapshot) async {
    if (_disposed || _demoPreviewActive) return;
    final jsonStr = snapshot.toJsonString();
    if (jsonStr == _lastSentJson) return;
    _lastSentJson = jsonStr;
    await _ref.read(homeWidgetServiceProvider).updateSnapshot(jsonStr);
  }

  void dispose() {
    _disposed = true;
    _debounce?.cancel();
  }
}

final homeWidgetSyncCoordinatorProvider =
    Provider<HomeWidgetSyncCoordinator>((ref) {
  final coord = HomeWidgetSyncCoordinator(ref);
  ref.listen<HomeWidgetSnapshot>(
    homeWidgetSnapshotProvider,
    (_, next) => coord.scheduleSync(next),
    fireImmediately: true,
  );
  ref.onDispose(coord.dispose);
  return coord;
});

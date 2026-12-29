import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../engine/weekly_digest_engine.dart';
import '../services/ai/ai_models.dart';
import '../services/audio_cue_service.dart';
import 'ai_providers.dart';
import 'app_providers.dart';
import 'coaching_provider.dart';
import 'feature_providers.dart';
import 'nutrition_providers.dart';
import 'session_providers.dart';
import 'settings_provider.dart';

/// Computes the target Monday for the latest completed week (or current week on Sunday >= 18:00).
DateTime resolveDigestWeekStart([DateTime? nowOverride]) {
  final now = nowOverride ?? DateTime.now();
  final thisMonday = WeeklyDigestEngine.mondayOf(now);
  if (now.weekday == DateTime.sunday && now.hour >= 18) {
    return thisMonday;
  }
  return thisMonday.subtract(const Duration(days: 7));
}

final dismissedDigestWeekProvider =
    StateNotifierProvider<_StringSettingNotifier, String?>((ref) {
  return _StringSettingNotifier(
    ref.watch(dataRepositoryProvider),
    'weekly_digest_dismissed_week',
  );
});

class _StringSettingNotifier extends StateNotifier<String?> {
  _StringSettingNotifier(this._repo, this._key) : super(null) {
    _load();
  }

  final DataRepository _repo;
  final String _key;

  Future<void> _load() async {
    final val = await _repo.getSetting(_key);
    if (mounted) state = (val != null && val.trim().isNotEmpty) ? val.trim() : null;
  }

  Future<void> set(String? value) async {
    state = value;
    await _repo.setSetting(_key, value ?? '');
  }
}

class WeeklyDigestAiCacheNotifier extends StateNotifier<Map<String, String>> {
  WeeklyDigestAiCacheNotifier(this._repo) : super(const {}) {
    _load();
  }

  static const String storageKey = 'weekly_digest_cache';
  final DataRepository _repo;

  Future<void> _load() async {
    final raw = await _repo.getSetting(storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        state = map.map((k, v) => MapEntry(k, v.toString()));
      }
    } catch (_) {}
  }

  Future<void> saveNarrative(String weekKey, String text) async {
    final next = Map<String, String>.from(state)..[weekKey] = text;
    // Retain last 4 weeks only.
    final sortedKeys = next.keys.toList()..sort();
    while (sortedKeys.length > 4) {
      next.remove(sortedKeys.removeAt(0));
    }
    state = next;
    await _repo.setSetting(storageKey, jsonEncode(next));
  }
}

final weeklyDigestAiNarrativeProvider =
    StateNotifierProvider<WeeklyDigestAiCacheNotifier, Map<String, String>>((ref) {
  return WeeklyDigestAiCacheNotifier(ref.watch(dataRepositoryProvider));
});

final latestCompletedWeekDigestProvider = Provider<WeeklyDigest>((ref) {
  final weekStart = resolveDigestWeekStart();
  final prefs = ref.watch(appPreferencesProvider);
  final sessions =
      ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
  final sets28d =
      ref.watch(completedSetsInWindowProvider(28)).valueOrNull ??
          const <CompletedSetWithDate>[];
  final catalog = ref.watch(mergedExerciseCatalogProvider);
  final landmarksRaw = ref.watch(volumeLandmarksProvider);
  final readinessMap = ref.watch(readinessProvider);
  final meals =
      ref.watch(recentMealsProvider).valueOrNull ?? const <MealLog>[];
  final macroTarget = ref.watch(todayMacroTargetsProvider).valueOrNull;
  final tdee = ref.watch(adaptiveTdeeProvider);
  final exPrefs = ref.watch(exercisePrefsProvider);
  final aiCache = ref.watch(weeklyDigestAiNarrativeProvider);

  final sessionInputs = sessions
      .map(
        (s) => DigestSessionInput(
          id: s.id,
          dateIso: s.date,
          title: s.title,
          status: s.status,
        ),
      )
      .toList();

  final setInputs = sets28d
      .map(
        (e) => DigestSetInput(
          sessionDateIso: e.sessionDate,
          exerciseId: e.set.exerciseId,
          setType: e.set.setType,
          weightKg: e.set.weightKg,
          reps: e.set.reps,
          rir: e.set.rir,
          isPr: e.set.isPr == 1,
        ),
      )
      .toList();

  final landmarkInputs = landmarksRaw.map(
    (k, v) => MapEntry(k, DigestLandmarkInput(mev: v.mev, mrv: v.mrv)),
  );
  final readinessScores = readinessMap.map((k, v) => MapEntry(k, v.score));

  final mealByDay = <String, ({int cal, int pro})>{};
  for (final m in meals) {
    final prev = mealByDay[m.date] ?? (cal: 0, pro: 0);
    mealByDay[m.date] = (cal: prev.cal + m.calories, pro: prev.pro + m.proteinG);
  }
  final mealInputs = mealByDay.entries
      .map(
        (e) => DigestMealDayInput(
          dateIso: e.key,
          calories: e.value.cal,
          proteinG: e.value.pro,
        ),
      )
      .toList();

  final countBothOverrides = <String, bool>{
    for (final e in exPrefs.entries)
      if (e.value.countBoth != null) e.key: e.value.countBoth!,
  };

  final base = WeeklyDigestEngine.compute(
    weekStart: weekStart,
    sessionsTarget: prefs.weeklyDaysTarget,
    sessions: sessionInputs,
    sets: setInputs,
    catalog: catalog,
    landmarks: landmarkInputs,
    readinessBySessionId: readinessScores,
    mealDays: mealInputs,
    targetProteinG: macroTarget?.p,
    adaptiveTdeeNote: tdee.estimatedTdeeKcal != null
        ? 'Adaptive TDEE ~${tdee.estimatedTdeeKcal!.round()} kcal/day'
        : null,
    countBothOverrides: countBothOverrides,
  );

  final cached = aiCache[base.weekKey];
  return cached != null && cached.isNotEmpty ? base.withAiNarrative(cached) : base;
});

Future<String?> generateWeeklyDigestAiSummary(
  WidgetRef ref,
  WeeklyDigest digest,
) async {
  final config = ref.read(byokAiConfigProvider);
  if (config.provider == AiProviderKind.none) return null;
  final prefs = ref.read(appPreferencesProvider);
  final client = ref.read(aiClientProvider);
  final prompt = '''
Write a concise 2-3 sentence coaching recap for week ${digest.weekKey} (${digest.startDateIso} to ${digest.endDateIso}).
Stats: ${digest.sessionsCompleted}/${digest.sessionsTarget} workouts, ${digest.totalWorkingSets} working sets, tonnage delta ${digest.priorWeekTonnageDeltaPct?.round() ?? 0}%, ${digest.prs.length} PRs, unit ${prefs.weightUnit}.
Focus notes: ${digest.focusBullets.join(' | ')}
Nutrition: ${digest.nutrition != null ? '${digest.nutrition!.daysLogged}d logged, avg ${digest.nutrition!.avgCalories} kcal / ${digest.nutrition!.avgProteinG}g P' : 'no meal logs'}.
''';
  final res = await client.complete(
    config: config,
    systemPrompt:
        'You are a concise, motivating strength coach. Plain text only, max 70 words.',
    messages: [
      AiChatMessage(
        role: 'user',
        content: prompt,
        timestamp: DateTime.now().toUtc(),
      ),
    ],
    timeout: const Duration(seconds: 25),
  );
  final text = res.text.trim();
  if (text.isNotEmpty) {
    await ref
        .read(weeklyDigestAiNarrativeProvider.notifier)
        .saveNarrative(digest.weekKey, text);
  }
  return text;
}

/// Fires a local rollover notification at most once per completed ISO week (`#282`).
abstract final class WeeklyDigestNotificationCoordinator {
  static const String lastNotifiedKey = 'weekly_digest_last_notified_week';

  static Future<bool> notifyIfDue({
    required DataRepository repo,
    required AudioCueService audioCues,
    required WeeklyDigest digest,
    required bool enabled,
  }) async {
    if (!enabled) return false;
    final hasEnoughData = digest.sessionsCompleted >= 1 ||
        (digest.nutrition != null && digest.nutrition!.daysLogged >= 3);
    if (!hasEnoughData) return false;

    final lastWeek = await repo.getSetting(lastNotifiedKey);
    if (lastWeek == digest.weekKey) return false;

    await audioCues.showAlertNotification(
      title: 'Weekly Training Digest Ready',
      body:
          '${digest.sessionsCompleted}/${digest.sessionsTarget} workouts · ${digest.prs.length} PR${digest.prs.length == 1 ? '' : 's'} · Tap to review',
    );
    await repo.setSetting(lastNotifiedKey, digest.weekKey);
    return true;
  }
}

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../engine/workout_logic.dart';
import '../services/ai/ai_client.dart';
import '../services/ai/ai_context_builder.dart';
import '../services/ai/ai_models.dart';
import '../services/ai/ai_quick_log_service.dart';
import 'app_providers.dart';
import 'coaching_provider.dart';
import 'feature_providers.dart';
import 'nutrition_providers.dart';
import 'security_providers.dart';
import 'session_providers.dart';
import 'settings_provider.dart';

class ByokAiConfigNotifier extends StateNotifier<ByokAiConfig> {
  ByokAiConfigNotifier(this._repo) : super(const ByokAiConfig()) {
    _ready = _load();
  }

  static const String storageKey = 'byok_ai_config';

  final DataRepository _repo;
  late final Future<void> _ready;

  Future<void> get ready => _ready;

  Future<void> _load() async {
    final raw = await _repo.getSetting(storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        state = ByokAiConfig.fromJson(decoded);
      }
    } catch (_) {}
  }

  Future<void> update(ByokAiConfig next) async {
    await _ready;
    state = next;
    await _repo.setSetting(storageKey, jsonEncode(next.toJson()));
  }

  Future<void> setProvider(AiProviderKind provider) async {
    await _ready;
    final nextModel =
        provider == state.provider ? state.model : provider.defaultModel;
    await update(state.copyWith(provider: provider, model: nextModel));
  }
}

final byokAiConfigProvider =
    StateNotifierProvider<ByokAiConfigNotifier, ByokAiConfig>((ref) {
  return ByokAiConfigNotifier(ref.watch(dataRepositoryProvider));
});

final aiClientProvider = Provider<AiClient>((ref) {
  return HttpByokAiClient(secretStore: ref.watch(secureSecretStoreProvider));
});

final aiQuickLogServiceProvider = Provider<AiQuickLogService>((ref) {
  return AiQuickLogService(client: ref.watch(aiClientProvider));
});

final byokKeyStatusProvider =
    FutureProvider<Map<AiProviderKind, bool>>((ref) async {
  final store = ref.watch(secureSecretStoreProvider);
  final out = <AiProviderKind, bool>{};
  for (final kind in AiProviderKind.values) {
    final key = kind.secretKey;
    if (key == null) {
      out[kind] = false;
      continue;
    }
    try {
      out[kind] = await store.containsKey(key);
    } catch (_) {
      out[kind] = false;
    }
  }
  return out;
});

String buildLiveAiSystemContext(Ref ref) {
  final config = ref.read(byokAiConfigProvider);
  final prefs = ref.read(appPreferencesProvider);
  final activeProfile = ref.read(activeProfileProvider);
  final equip = ref.read(activeEquipmentSetProvider).toList()..sort();
  final catalog = ref.read(mergedExerciseCatalogProvider);
  final sessions =
      ref.read(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
  final sets14d =
      ref.read(completedSetsInWindowProvider(14)).valueOrNull ??
          const <CompletedSetWithDate>[];
  final landmarks = ref.read(volumeLandmarksProvider);
  final meals =
      ref.read(recentMealsProvider).valueOrNull ?? const <MealLog>[];
  final macroTarget = ref.read(todayMacroTargetsProvider).valueOrNull;
  final tdee = ref.read(adaptiveTdeeProvider);

  final now = DateTime.now();
  final cutoff14 = formatIsoDate(now.subtract(const Duration(days: 14)));
  final cutoff7 = formatIsoDate(now.subtract(const Duration(days: 7)));

  final setsBySession = <String, List<CompletedSetWithDate>>{};
  final sets7dByMuscle = <String, double>{};
  for (final entry in sets14d) {
    if (entry.set.setType == 'warmup') continue;
    setsBySession.putIfAbsent(entry.set.sessionId, () => []).add(entry);
    if (entry.sessionDate.compareTo(cutoff7) >= 0) {
      final ex = catalog[entry.set.exerciseId];
      if (ex != null) {
        for (final m in ex.primaryMuscles) {
          sets7dByMuscle[m] = (sets7dByMuscle[m] ?? 0.0) + 1.0;
        }
        for (final m in ex.secondaryMuscles) {
          sets7dByMuscle[m] = (sets7dByMuscle[m] ?? 0.0) + 0.5;
        }
      }
    }
  }

  final sessionBriefs = sessions
      .where((s) => s.status == 'completed' && s.date.compareTo(cutoff14) >= 0)
      .take(8)
      .map((s) {
    final sSets = setsBySession[s.id] ?? const [];
    final top = sSets
        .where((e) => (e.set.weightKg ?? 0) > 0 && (e.set.reps ?? 0) > 0)
        .toList()
      ..sort((a, b) => WorkoutLogic.estimate1RmKg(
            b.set.weightKg ?? 0,
            b.set.reps ?? 0,
            rir: b.set.rir,
          ).compareTo(
            WorkoutLogic.estimate1RmKg(
              a.set.weightKg ?? 0,
              a.set.reps ?? 0,
              rir: a.set.rir,
            ),
          ));
    final topLabels = top.take(3).map((e) {
      final name = catalog[e.set.exerciseId]?.name ?? e.set.exerciseId;
      final w = WorkoutLogic.formatNum(
        WorkoutLogic.kgToDisplay(e.set.weightKg, prefs.weightUnit),
      );
      return '$name $w${prefs.weightUnit}×${e.set.reps}';
    }).toList();
    return AiSessionBrief(
      date: s.date,
      title: s.title,
      completedSets: sSets.length,
      topSets: topLabels,
    );
  }).toList();

  final muscleBriefs = sets7dByMuscle.entries
      .map(
        (e) => AiMuscleVolumeBrief(
          muscle: e.key,
          sets7d: e.value,
          mrv: landmarks[e.key]?.mrv ?? 20,
        ),
      )
      .toList();

  AiNutritionBrief? nutrition;
  final byDate = <String, ({int cal, int pro})>{};
  for (final m in meals) {
    if (m.date.compareTo(cutoff7) < 0) continue;
    final prev = byDate[m.date] ?? (cal: 0, pro: 0);
    byDate[m.date] = (cal: prev.cal + m.calories, pro: prev.pro + m.proteinG);
  }
  if (byDate.isNotEmpty) {
    final avgCal = (byDate.values.fold<int>(0, (s, v) => s + v.cal) /
            byDate.length)
        .round();
    final avgPro = (byDate.values.fold<int>(0, (s, v) => s + v.pro) /
            byDate.length)
        .round();
    nutrition = AiNutritionBrief(
      daysLogged: byDate.length,
      avgCalories: avgCal,
      avgProteinG: avgPro,
      targetCalories: macroTarget?.cal,
      targetProteinG: macroTarget?.p,
      estimatedTdeeKcal: tdee.estimatedTdeeKcal?.round(),
    );
  }

  return AiContextBuilder.buildSystemContext(
    config: config,
    weightUnit: prefs.weightUnit,
    activeGymName: activeProfile?.name,
    availableEquipment: equip,
    avoidJoints: prefs.effectiveAvoidJoints,
    recentSessions: sessionBriefs,
    muscleVolumes: muscleBriefs,
    nutrition: nutrition,
    weeklyDaysTarget: prefs.weeklyDaysTarget,
  );
}

class AiCoachChatState {
  final List<AiChatMessage> messages;
  final bool isLoading;
  final String? error;

  const AiCoachChatState({
    this.messages = const [],
    this.isLoading = false,
    this.error,
  });

  AiCoachChatState copyWith({
    List<AiChatMessage>? messages,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) =>
      AiCoachChatState(
        messages: messages ?? this.messages,
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : (error ?? this.error),
      );
}

class AiCoachChatNotifier extends StateNotifier<AiCoachChatState> {
  AiCoachChatNotifier(this._ref) : super(const AiCoachChatState());

  final Ref _ref;

  String previewContext() => buildLiveAiSystemContext(_ref);

  void clearChat() {
    state = const AiCoachChatState();
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.isLoading) return;
    final config = _ref.read(byokAiConfigProvider);
    final userMsg = AiChatMessage(
      role: 'user',
      content: text,
      timestamp: DateTime.now(),
    );
    final nextMessages = [...state.messages, userMsg];
    state = state.copyWith(
      messages: nextMessages,
      isLoading: true,
      clearError: true,
    );

    try {
      final client = _ref.read(aiClientProvider);
      final sysPrompt = buildLiveAiSystemContext(_ref);
      final result = await client.complete(
        config: config,
        systemPrompt: sysPrompt,
        messages: nextMessages,
      );
      if (!mounted) return;
      state = state.copyWith(
        messages: [
          ...nextMessages,
          AiChatMessage(
            role: 'assistant',
            content: result.text.trim(),
            timestamp: DateTime.now(),
          ),
        ],
        isLoading: false,
      );
    } on AiClientException catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }
}

final aiCoachChatProvider =
    StateNotifierProvider<AiCoachChatNotifier, AiCoachChatState>((ref) {
  return AiCoachChatNotifier(ref);
});

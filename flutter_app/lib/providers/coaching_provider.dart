import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../engine/coaching_engine.dart';
import '../engine/workout_logic.dart';
import 'app_providers.dart';
import 'feature_providers.dart';
import 'session_providers.dart';
import 'settings_provider.dart';

const _uuid = Uuid();

class TrainingGoal {
  final String id;
  final String title;
  final String type; // 'lift_e1rm' | 'weekly_workouts' | 'bodyweight' | 'custom'
  final String? exerciseId;
  final double targetValue;
  final double currentValue;
  final String unit;
  final String? deadlineIso;
  final String? achievedAtIso;
  final String createdAtIso;

  const TrainingGoal({
    required this.id,
    required this.title,
    required this.type,
    this.exerciseId,
    required this.targetValue,
    this.currentValue = 0.0,
    this.unit = '',
    this.deadlineIso,
    this.achievedAtIso,
    required this.createdAtIso,
  });

  bool get isAchieved => achievedAtIso != null && achievedAtIso!.isNotEmpty;

  double get progressRatio {
    if (isAchieved) return 1.0;
    if (targetValue <= 0) return 0.0;
    return (currentValue / targetValue).clamp(0.0, 1.0);
  }

  TrainingGoal copyWith({
    String? title,
    double? targetValue,
    double? currentValue,
    String? unit,
    String? deadlineIso,
    String? achievedAtIso,
    bool clearAchieved = false,
  }) =>
      TrainingGoal(
        id: id,
        title: title ?? this.title,
        type: type,
        exerciseId: exerciseId,
        targetValue: targetValue ?? this.targetValue,
        currentValue: currentValue ?? this.currentValue,
        unit: unit ?? this.unit,
        deadlineIso: deadlineIso ?? this.deadlineIso,
        achievedAtIso: clearAchieved ? null : (achievedAtIso ?? this.achievedAtIso),
        createdAtIso: createdAtIso,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'exerciseId': exerciseId,
        'targetValue': targetValue,
        'currentValue': currentValue,
        'unit': unit,
        'deadlineIso': deadlineIso,
        'achievedAtIso': achievedAtIso,
        'createdAtIso': createdAtIso,
      };

  factory TrainingGoal.fromJson(Map<String, dynamic> j) => TrainingGoal(
        id: (j['id'] as String?) ?? 'goal_${_uuid.v4().substring(0, 8)}',
        title: (j['title'] as String?) ?? 'Goal',
        type: (j['type'] as String?) ?? 'custom',
        exerciseId: j['exerciseId'] as String?,
        targetValue: (j['targetValue'] as num?)?.toDouble() ?? 1.0,
        currentValue: (j['currentValue'] as num?)?.toDouble() ?? 0.0,
        unit: (j['unit'] as String?) ?? '',
        deadlineIso: j['deadlineIso'] as String?,
        achievedAtIso: j['achievedAtIso'] as String?,
        createdAtIso: (j['createdAtIso'] as String?) ?? '',
      );
}

class TrainingGoalsNotifier extends StateNotifier<List<TrainingGoal>> {
  TrainingGoalsNotifier(this._repo, this._ref) : super(const []) {
    _ready = _load();
  }

  static const String storageKey = 'training_goals_v1';

  final DataRepository _repo;
  final Ref _ref;
  late final Future<void> _ready;

  Future<void> _load() async {
    final raw = await _repo.getSetting(storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      if (mounted) {
        state = list
            .map((e) => TrainingGoal.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
  }

  Future<void> _save() => _repo.setSetting(
        storageKey,
        jsonEncode(state.map((g) => g.toJson()).toList()),
      );

  Future<void> addGoal({
    required String title,
    required String type,
    String? exerciseId,
    required double targetValue,
    String unit = '',
    String? deadlineIso,
  }) async {
    await _ready;
    final goal = TrainingGoal(
      id: 'goal_${_uuid.v4().substring(0, 8)}',
      title: title.trim(),
      type: type,
      exerciseId: exerciseId,
      targetValue: targetValue,
      unit: unit,
      deadlineIso: deadlineIso,
      createdAtIso: DateTime.now().toUtc().toIso8601String(),
    );
    state = [goal, ...state];
    await _save();
  }

  Future<void> deleteGoal(String id) async {
    await _ready;
    state = state.where((g) => g.id != id).toList();
    await _save();
  }

  Future<void> toggleCustomAchieved(String id) async {
    await _ready;
    state = [
      for (final g in state)
        if (g.id == id)
          g.isAchieved
              ? g.copyWith(clearAchieved: true, currentValue: 0.0)
              : g.copyWith(
                  achievedAtIso: DateTime.now().toUtc().toIso8601String(),
                  currentValue: g.targetValue,
                )
        else
          g,
    ];
    await _save();
  }

  /// Evaluates active unachieved goals against live 1RMs, weekly consistency,
  /// and bodyweight metrics. Stamps `achievedAtIso` on crossed goals and
  /// returns only the **newly achieved** goals for celebration banners (`#275`).
  Future<List<TrainingGoal>> evaluateAndMarkAchievedGoals() async {
    await _ready;
    if (state.isEmpty) return const [];

    final knownMaxes = _ref.read(knownMaxesProvider);
    final consistency = _ref.read(weeklyConsistencyProvider);
    final metrics = _ref.read(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
    final latestBwKg = metrics.isNotEmpty ? metrics.last.weightKg : null;
    final nowIso = DateTime.now().toUtc().toIso8601String();

    final newlyAchieved = <TrainingGoal>[];
    final updated = <TrainingGoal>[];
    var changed = false;

    for (final g in state) {
      if (g.isAchieved) {
        updated.add(g);
        continue;
      }

      var cur = g.currentValue;
      var crossed = false;

      switch (g.type) {
        case 'lift_e1rm':
          if (g.exerciseId != null) {
            final kg = knownMaxes[g.exerciseId!] ?? 0.0;
            cur = WorkoutLogic.kgToDisplay(kg, g.unit == 'kg' ? 'kg' : 'lb');
            crossed = cur >= g.targetValue && g.targetValue > 0;
          }
        case 'weekly_workouts':
          cur = consistency.thisWeekCompleted.toDouble();
          crossed = cur >= g.targetValue && g.targetValue > 0;
        case 'bodyweight':
          if (latestBwKg != null) {
            cur = WorkoutLogic.kgToDisplay(latestBwKg, g.unit == 'kg' ? 'kg' : 'lb');
            crossed = (cur - g.targetValue).abs() <= 0.5;
          }
        default:
          break;
      }

      if (crossed) {
        final done = g.copyWith(currentValue: cur, achievedAtIso: nowIso);
        updated.add(done);
        newlyAchieved.add(done);
        changed = true;
      } else if ((cur - g.currentValue).abs() > 0.01) {
        updated.add(g.copyWith(currentValue: cur));
        changed = true;
      } else {
        updated.add(g);
      }
    }

    if (changed) {
      state = updated;
      await _save();
    }
    return newlyAchieved;
  }
}

final trainingGoalsProvider =
    StateNotifierProvider<TrainingGoalsNotifier, List<TrainingGoal>>((ref) {
  return TrainingGoalsNotifier(ref.watch(dataRepositoryProvider), ref);
});

class MesocycleReportsNotifier extends StateNotifier<List<MesocycleReportCard>> {
  MesocycleReportsNotifier(this._repo, this._ref) : super(const []) {
    _ready = _load();
  }

  static const String storageKey = 'mesocycle_reports_v1';

  final DataRepository _repo;
  final Ref _ref;
  late final Future<void> _ready;

  Future<void> _load() async {
    final raw = await _repo.getSetting(storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      if (mounted) {
        state = list
            .map((e) => MesocycleReportCard.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
  }

  Future<void> _save() => _repo.setSetting(
        storageKey,
        jsonEncode(state.map((r) => r.toJson()).toList()),
      );

  Future<MesocycleReportCard> archiveBlock({
    required String title,
    required int weeks,
    required String startDate,
    required String endDate,
  }) async {
    await _ready;
    final sessions =
        _ref.read(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
    final completedSets =
        _ref.read(completedSetsWithDateProvider).valueOrNull ??
            const <CompletedSetWithDate>[];
    final exercises = _ref.read(mergedExerciseCatalogProvider);
    final weeklyTarget = _ref.read(appPreferencesProvider).weeklyDaysTarget;

    final report = CoachingEngine.buildMesocycleReport(
      id: 'meso_${_uuid.v4().substring(0, 8)}',
      title: title.trim().isEmpty ? 'Training Block' : title.trim(),
      startDate: startDate,
      endDate: endDate,
      weeks: weeks,
      weeklyTarget: weeklyTarget,
      sessions: sessions,
      completedSets: completedSets,
      exercises: exercises,
    );
    state = [report, ...state];
    await _save();
    return report;
  }

  Future<void> deleteReport(String id) async {
    await _ready;
    state = state.where((r) => r.id != id).toList();
    await _save();
  }
}

final mesocycleReportsProvider =
    StateNotifierProvider<MesocycleReportsNotifier, List<MesocycleReportCard>>((ref) {
  return MesocycleReportsNotifier(ref.watch(dataRepositoryProvider), ref);
});

final weeklyConsistencyProvider = Provider<ConsistencySummary>((ref) {
  final sessions =
      ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
  final target = ref.watch(appPreferencesProvider.select((p) => p.weeklyDaysTarget));
  return CoachingEngine.computeWeeklyConsistency(sessions, weeklyTarget: target);
});

final detrainingStatusProvider = Provider<DetrainingStatus>((ref) {
  final sessions =
      ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
  return CoachingEngine.detectDetrainingGap(sessions);
});

/// Holds today's ISO date when the user dismisses the Welcome Back card.
final dismissedWelcomeBackDateProvider = StateProvider<String?>((ref) => null);

typedef MacroTargetsRecord = ({int cal, int p, int c, int f});

final todayMacroTargetsProvider = FutureProvider<MacroTargetsRecord>((ref) async {
  final raw = await ref.watch(dataRepositoryProvider).getSetting('meal_targets');
  if (raw == null || raw.trim().isEmpty) {
    return (cal: 2400, p: 180, c: 250, f: 70);
  }
  try {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final todayIso = formatIsoDate(DateTime.now());
    final hasWorkoutToday = ref
            .watch(monthSessionsProvider)
            .valueOrNull
            ?.any((s) => s.date == todayIso && s.status != 'deleted') ??
        false;
    final bucket = (hasWorkoutToday ? map['training'] : map['rest']) ??
        map['training'] ??
        map['rest'];
    if (bucket is Map<String, dynamic>) {
      return (
        cal: (bucket['cal'] as num?)?.toInt() ?? 2400,
        p: (bucket['p'] as num?)?.toInt() ?? 180,
        c: (bucket['c'] as num?)?.toInt() ?? 250,
        f: (bucket['f'] as num?)?.toInt() ?? 70,
      );
    }
  } catch (_) {}
  return (cal: 2400, p: 180, c: 250, f: 70);
});

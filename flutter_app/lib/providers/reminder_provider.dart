import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../engine/reminder_schedule.dart';
import '../services/reminder_service.dart';
import 'coaching_provider.dart';
import 'feature_providers.dart';
import 'home_widget_provider.dart';
import 'session_providers.dart';
import 'settings_provider.dart';

/// Computes the next 7-day reminder payload from live Riverpod state.
final reminderSchedulePayloadProvider = Provider<String>((ref) {
  final now = DateTime.now();
  final todayIso = formatIsoDate(now);
  final prefs = ref.watch(appPreferencesProvider).reminderPrefs;
  final sessions =
      ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
  final consistency = ref.watch(weeklyConsistencyProvider);
  final todayMeals =
      ref.watch(mealsByDateProvider(todayIso)).valueOrNull ?? const <MealLog>[];
  final bodyMetrics =
      ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
  final sessionExNames =
      ref.watch(todayWidgetExerciseNamesProvider).valueOrNull ??
          const <String, List<String>>{};

  final loggedSlots = {
    for (final m in todayMeals) m.mealSlot.toLowerCase(),
  };

  String? latestBwDate;
  for (final b in bodyMetrics) {
    if (b.weightKg <= 0) continue;
    if (latestBwDate == null || b.date.compareTo(latestBwDate) > 0) {
      latestBwDate = b.date;
    }
  }

  final exCounts = {
    for (final e in sessionExNames.entries) e.key: e.value.length,
  };

  final reminders = ReminderSchedulePlanner.buildNext7Days(
    now: now,
    prefs: prefs,
    sessions: sessions,
    consistency: consistency,
    todayLoggedMealSlots: loggedSlots,
    latestBodyweightDateIso: latestBwDate,
    sessionExerciseCounts: exCounts,
  );

  return ReminderSchedulePlanner.encodePayload(
    now: now,
    prefs: prefs,
    reminders: reminders,
  );
});

/// Debounced coordinator that syncs scheduled reminders to Android AlarmManager.
class ReminderSyncCoordinator {
  ReminderSyncCoordinator(this._ref);

  final Ref _ref;
  Timer? _debounce;
  String? _lastSentPayload;
  bool _disposed = false;

  void scheduleSync(String payload) {
    if (_disposed) return;
    final svc = _ref.read(reminderServiceProvider);
    if (!svc.isSupported) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _pushIfChanged(payload);
    });
  }

  Future<void> flushNow() async {
    if (_disposed) return;
    final svc = _ref.read(reminderServiceProvider);
    if (!svc.isSupported) return;
    _debounce?.cancel();
    final payload = _ref.read(reminderSchedulePayloadProvider);
    await _pushIfChanged(payload);
  }

  Future<void> _pushIfChanged(String payload) async {
    if (_disposed) return;
    if (payload == _lastSentPayload) return;
    _lastSentPayload = payload;
    final anyEnabled = _ref.read(appPreferencesProvider).reminderPrefs.anyEnabled;
    final svc = _ref.read(reminderServiceProvider);
    if (!anyEnabled) {
      await svc.cancelAll();
    } else {
      await svc.scheduleReminders(payload);
    }
  }

  void dispose() {
    _disposed = true;
    _debounce?.cancel();
  }
}

final reminderSyncCoordinatorProvider =
    Provider<ReminderSyncCoordinator>((ref) {
  final coord = ReminderSyncCoordinator(ref);
  ref.listen<String>(
    reminderSchedulePayloadProvider,
    (_, next) => coord.scheduleSync(next),
    fireImmediately: true,
  );
  ref.onDispose(coord.dispose);
  return coord;
});

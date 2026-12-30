import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../engine/workout_logic.dart';
import '../services/audio_cue_service.dart';
import '../ui/widgets/a11y/timer_edge_pulse_overlay.dart';
import 'app_providers.dart';
import 'settings_provider.dart';
import 'wod_timer_provider.dart' show nextCueTriggerSec, sanitizeForSpeech;

String formatIsoDate(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

final selectedDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

final displayedMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, 1);
});

final monthSessionsProvider = StreamProvider<List<WorkoutSession>>((ref) {
  final month = ref.watch(displayedMonthProvider);
  final start = DateTime(month.year, month.month, 1);
  final end = DateTime(month.year, month.month + 1, 0);
  return ref
      .watch(dataRepositoryProvider)
      .watchSessionsInRange(formatIsoDate(start), formatIsoDate(end));
});

final inProgressSessionProvider = StreamProvider<WorkoutSession?>((ref) {
  return ref.watch(dataRepositoryProvider).watchInProgressSession();
});

final sessionBlocksProvider =
    StreamProvider.family<List<WorkoutBlock>, String>((ref, sessionId) {
  return ref.watch(dataRepositoryProvider).watchBlocks(sessionId);
});

final sessionSetsProvider =
    StreamProvider.family<List<LoggedSet>, String>((ref, sessionId) {
  return ref.watch(dataRepositoryProvider).watchSets(sessionId);
});

final recentSessionsProvider = StreamProvider<List<WorkoutSession>>((ref) {
  return ref.watch(dataRepositoryProvider).watchRecentSessions(limit: 200);
});

final sessionByIdProvider = Provider.family<WorkoutSession?, String>((ref, sessionId) {
  return ref.watch(
    recentSessionsProvider.select(
      (async) => async.valueOrNull?.where((s) => s.id == sessionId).firstOrNull,
    ),
  );
});

final activeEquipmentProfileProvider =
    Provider<({EquipmentProfile? profile, Set<String> equipment})>((ref) {
  final profiles =
      ref.watch(equipmentProfilesProvider).valueOrNull ?? const <EquipmentProfile>[];
  if (profiles.isEmpty) {
    return (profile: null, equipment: const <String>{});
  }
  final active = profiles.firstWhere((p) => p.isActive, orElse: () => profiles.first);
  Set<String> equip;
  try {
    equip = (jsonDecode(active.availableJson) as List<dynamic>)
        .map((e) => e.toString())
        .toSet();
  } catch (_) {
    equip = const <String>{};
  }
  return (profile: active, equipment: equip);
});

class RestTimerState {
  final int remainingSec;
  final int totalSec;
  final bool isRunning;
  final bool isExpanded;
  final String? nextLabel;
  final int adaptiveDeltaSec;
  final String? sessionId;
  final bool isWorkTimer;
  final String? workSetId;
  final String? lastCompletedWorkSetId;
  final int workCompletionSeq;

  const RestTimerState({
    this.remainingSec = 0,
    this.totalSec = 0,
    this.isRunning = false,
    this.isExpanded = false,
    this.nextLabel,
    this.adaptiveDeltaSec = 0,
    this.sessionId,
    this.isWorkTimer = false,
    this.workSetId,
    this.lastCompletedWorkSetId,
    this.workCompletionSeq = 0,
  });

  bool get isVisible => remainingSec > 0;
  double get progress => totalSec > 0 ? remainingSec / totalSec : 0.0;

  RestTimerState copyWith({
    int? remainingSec,
    int? totalSec,
    bool? isRunning,
    bool? isExpanded,
    String? nextLabel,
    int? adaptiveDeltaSec,
    String? sessionId,
    bool? isWorkTimer,
    String? workSetId,
    bool clearWorkSetId = false,
    String? lastCompletedWorkSetId,
    bool clearLastCompletedWorkSetId = false,
    int? workCompletionSeq,
  }) =>
      RestTimerState(
        remainingSec: remainingSec ?? this.remainingSec,
        totalSec: totalSec ?? this.totalSec,
        isRunning: isRunning ?? this.isRunning,
        isExpanded: isExpanded ?? this.isExpanded,
        nextLabel: nextLabel ?? this.nextLabel,
        adaptiveDeltaSec: adaptiveDeltaSec ?? this.adaptiveDeltaSec,
        sessionId: sessionId ?? this.sessionId,
        isWorkTimer: isWorkTimer ?? this.isWorkTimer,
        workSetId: clearWorkSetId ? null : (workSetId ?? this.workSetId),
        lastCompletedWorkSetId: clearLastCompletedWorkSetId
            ? null
            : (lastCompletedWorkSetId ?? this.lastCompletedWorkSetId),
        workCompletionSeq: workCompletionSeq ?? this.workCompletionSeq,
      );
}

class RestTimerNotifier extends StateNotifier<RestTimerState> {
  RestTimerNotifier(
    this._audio,
    this._readPrefs, [
    this._repo,
    this._onRestComplete,
  ]) : super(const RestTimerState());

  static const String storageKey = 'active_rest_timer_v1';
  static const int _staleMaxMs = 2 * 3600 * 1000; // 2 hours
  static const int _expiredGraceMs = 10 * 60 * 1000; // 10 minutes
  static const int _audioLeadMs = 180;

  final AudioCueService _audio;
  final AppPreferencesState Function() _readPrefs;
  final DataRepository? _repo;
  final VoidCallback? _onRestComplete;

  Timer? _timer;
  DateTime? _endsAt;
  int _lastSpokenSec = -1;
  bool _requestedNotifPerm = false;

  void _persist() {
    final repo = _repo;
    if (repo == null) return;
    if (!state.isVisible) {
      unawaited(repo.setSetting(storageKey, ''));
      return;
    }
    final payload = <String, dynamic>{
      'endsAtEpochMs': _endsAt?.millisecondsSinceEpoch,
      'pausedRemainingSec': state.remainingSec,
      'totalSec': state.totalSec,
      'isRunning': state.isRunning,
      'nextLabel': state.nextLabel,
      'adaptiveDeltaSec': state.adaptiveDeltaSec,
      'sessionId': state.sessionId,
      'savedAtEpochMs': DateTime.now().millisecondsSinceEpoch,
    };
    unawaited(repo.setSetting(storageKey, jsonEncode(payload)));
  }

  Future<void> hydrate() async {
    final repo = _repo;
    if (repo == null) return;
    final raw = await repo.getSetting(storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final savedAt = (j['savedAtEpochMs'] as num?)?.toInt() ?? 0;
      if (savedAt <= 0 || nowMs - savedAt > _staleMaxMs) {
        await repo.setSetting(storageKey, '');
        return;
      }
      final totalSec = (j['totalSec'] as num?)?.toInt() ?? 0;
      final isRunning = (j['isRunning'] as bool?) ?? false;
      final nextLabel = j['nextLabel'] as String?;
      final adaptiveDeltaSec = (j['adaptiveDeltaSec'] as num?)?.toInt() ?? 0;
      final sessionId = j['sessionId'] as String?;

      if (isRunning) {
        final endsAtMs = (j['endsAtEpochMs'] as num?)?.toInt();
        if (endsAtMs == null) {
          await repo.setSetting(storageKey, '');
          return;
        }
        final remMs = endsAtMs - nowMs;
        if (remMs <= 0) {
          if (remMs > -_expiredGraceMs) {
            state = RestTimerState(
              remainingSec: 1,
              totalSec: totalSec > 0 ? totalSec : 1,
              isRunning: true,
              nextLabel: nextLabel,
              adaptiveDeltaSec: adaptiveDeltaSec,
              sessionId: sessionId,
            );
            _finishRest();
          } else {
            await repo.setSetting(storageKey, '');
          }
          return;
        }
        final visualRem = (remMs / 1000.0).ceil();
        _endsAt = DateTime.fromMillisecondsSinceEpoch(endsAtMs);
        _lastSpokenSec = -1;
        state = RestTimerState(
          remainingSec: visualRem,
          totalSec: totalSec >= visualRem ? totalSec : visualRem,
          isRunning: true,
          nextLabel: nextLabel,
          adaptiveDeltaSec: adaptiveDeltaSec,
          sessionId: sessionId,
        );
        _postOngoing(visualRem, nextLabel, true);
        _startTicker();
      } else {
        final pausedRem = (j['pausedRemainingSec'] as num?)?.toInt() ?? 0;
        if (pausedRem <= 0) {
          await repo.setSetting(storageKey, '');
          return;
        }
        _timer?.cancel();
        _endsAt = null;
        _lastSpokenSec = -1;
        state = RestTimerState(
          remainingSec: pausedRem,
          totalSec: totalSec >= pausedRem ? totalSec : pausedRem,
          isRunning: false,
          nextLabel: nextLabel,
          adaptiveDeltaSec: adaptiveDeltaSec,
          sessionId: sessionId,
        );
        _postOngoing(pausedRem, nextLabel, false);
      }
    } catch (_) {
      await repo.setSetting(storageKey, '');
    }
  }

  void syncFromWallClock() => _pollWallClock();

  void start(
    int seconds, {
    String? nextLabel,
    int adaptiveDeltaSec = 0,
    String? sessionId,
    bool isWorkTimer = false,
    String? workSetId,
  }) {
    final safe = seconds.clamp(1, 3600);
    _timer?.cancel();
    _endsAt = DateTime.now().add(Duration(seconds: safe));
    _lastSpokenSec = -1;
    final prefs = _readPrefs();
    if (prefs.timerNotificationsEnabled && !_requestedNotifPerm) {
      _requestedNotifPerm = true;
      unawaited(_audio.requestNotificationPermission());
    }
    state = RestTimerState(
      remainingSec: safe,
      totalSec: safe,
      isRunning: true,
      isExpanded: state.isExpanded,
      nextLabel: nextLabel,
      adaptiveDeltaSec: adaptiveDeltaSec,
      sessionId: sessionId,
      isWorkTimer: isWorkTimer,
      workSetId: isWorkTimer ? workSetId : null,
      workCompletionSeq: state.workCompletionSeq,
    );
    _postOngoing(safe, nextLabel, true, isWorkTimer: isWorkTimer);
    _persist();
    _startTicker();
  }

  void _emitSpeech(String text, {bool flush = false, bool buzz = false}) {
    final prefs = _readPrefs();
    final spoken = prefs.timerVoiceEnabled ? sanitizeForSpeech(text) : '';
    final doBuzz = prefs.timerBuzzerEnabled && buzz;
    if (spoken.isEmpty && !doBuzz) return;
    unawaited(_audio.speak(spoken, flush: flush, buzz: doBuzz));
  }

  void _postOngoing(int remainingSec, String? label, bool running, {bool? isWorkTimer}) {
    final prefs = _readPrefs();
    if (!prefs.timerNotificationsEnabled) return;
    final isWork = isWorkTimer ?? state.isWorkTimer;
    unawaited(
      _audio.showOngoingTimerNotification(
        title: '${isWork ? 'Work' : 'Rest'} · ${WorkoutLogic.formatClock(remainingSec)}',
        body: isWork
            ? (label != null && label.isNotEmpty ? label : 'Active timed set')
            : (label != null && label.isNotEmpty ? 'Next: $label' : 'Next set'),
        remainingSec: remainingSec,
        isRunning: running,
      ),
    );
  }

  void _emitCueForRemaining(int remSec) {
    if (remSec <= 0 || remSec == _lastSpokenSec) return;
    _lastSpokenSec = remSec;
    final label = state.nextLabel;
    if (!state.isWorkTimer && label != null && label.isNotEmpty) {
      final nextPhrase = 'Next: $label';
      final triggerSec = nextCueTriggerSec(
        nextPhrase,
        phaseDurationSec: state.totalSec,
      );
      if (triggerSec > 0 && remSec == triggerSec) {
        _emitSpeech(nextPhrase, flush: true, buzz: false);
        return;
      }
    }
    if (remSec >= 1 && remSec <= 5) {
      _emitSpeech('$remSec', flush: true, buzz: true);
    }
  }

  void _finishRest() {
    final label = state.nextLabel;
    final wasWork = state.isWorkTimer;
    final completedWorkSetId = wasWork ? state.workSetId : null;
    final nextSeq = wasWork ? state.workCompletionSeq + 1 : state.workCompletionSeq;
    _timer?.cancel();
    _endsAt = null;
    _lastSpokenSec = -1;
    state = RestTimerState(
      lastCompletedWorkSetId: completedWorkSetId,
      workCompletionSeq: nextSeq,
    );
    _persist();
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
    _onRestComplete?.call();
    _emitSpeech(wasWork ? 'Time' : 'Go', flush: true, buzz: true);
    final prefs = _readPrefs();
    if (prefs.timerNotificationsEnabled) {
      unawaited(
        _audio.showAlertNotification(
          title: wasWork ? 'Set Complete' : 'Rest Complete',
          body: wasWork
              ? (label != null && label.isNotEmpty ? '$label finished' : 'Timed set finished')
              : (label != null && label.isNotEmpty ? 'Up next: $label' : 'Time for your next set'),
        ),
      );
      unawaited(_audio.clearTimerNotification());
    }
  }

  void _pollWallClock() {
    if (!mounted || !state.isRunning || _endsAt == null) return;
    final remMs = _endsAt!.difference(DateTime.now()).inMilliseconds;
    final visualRem = remMs <= 0 ? 0 : (remMs / 1000.0).ceil();
    final audioRem =
        remMs <= _audioLeadMs ? 0 : ((remMs - _audioLeadMs) / 1000.0).ceil();

    if (audioRem > 0 && audioRem != _lastSpokenSec) {
      _emitCueForRemaining(audioRem);
    }

    if (visualRem <= 0) {
      _finishRest();
      return;
    }

    if (visualRem != state.remainingSec) {
      state = state.copyWith(remainingSec: visualRem);
      _postOngoing(visualRem, state.nextLabel, true);
    }
  }

  @visibleForTesting
  void tickOnceForTest() {
    if (!mounted || !state.isRunning) return;
    final next = state.remainingSec - 1;
    if (next <= 0) {
      _finishRest();
      return;
    }
    state = state.copyWith(remainingSec: next);
    _postOngoing(next, state.nextLabel, true);
    _emitCueForRemaining(next);
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _pollWallClock());
  }

  void adjust(int deltaSec) {
    if (state.remainingSec <= 0) return;
    final nextRem = (state.remainingSec + deltaSec).clamp(0, 3600);
    if (nextRem == 0) {
      skip();
      return;
    }
    final nextTotal = nextRem > state.totalSec ? nextRem : state.totalSec;
    _lastSpokenSec = -1;
    if (state.isRunning) {
      _endsAt = DateTime.now().add(Duration(seconds: nextRem));
    }
    state = state.copyWith(remainingSec: nextRem, totalSec: nextTotal);
    _postOngoing(nextRem, state.nextLabel, state.isRunning);
    _persist();
  }

  void togglePause() {
    if (state.remainingSec <= 0) return;
    final nextRunning = !state.isRunning;
    state = state.copyWith(isRunning: nextRunning);
    if (nextRunning) {
      _endsAt = DateTime.now().add(Duration(seconds: state.remainingSec));
      _postOngoing(state.remainingSec, state.nextLabel, true);
      _startTicker();
    } else {
      _timer?.cancel();
      _endsAt = null;
      _postOngoing(state.remainingSec, state.nextLabel, false);
    }
    _persist();
  }

  void skip() {
    _timer?.cancel();
    _endsAt = null;
    _lastSpokenSec = -1;
    unawaited(_audio.stopSpeech());
    unawaited(_audio.clearTimerNotification());
    state = RestTimerState(workCompletionSeq: state.workCompletionSeq);
    _persist();
  }

  void toggleExpanded() {
    state = state.copyWith(isExpanded: !state.isExpanded);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _endsAt = null;
    // Do NOT clear persisted storage or ongoing notification on dispose so
    // timers survive Activity/ProviderScope teardown (#254, #255).
    super.dispose();
  }
}

final restTimerProvider =
    StateNotifierProvider<RestTimerNotifier, RestTimerState>((ref) {
  return RestTimerNotifier(
    ref.watch(audioCueServiceProvider),
    () => ref.read(appPreferencesProvider),
    ref.watch(dataRepositoryProvider),
    () => triggerTimerPulse(ref, TimerPulseKind.restComplete),
  );
});

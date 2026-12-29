import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/db/app_database.dart';
import '../engine/workout_logic.dart';
import '../services/audio_cue_service.dart';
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

class RestTimerState {
  final int remainingSec;
  final int totalSec;
  final bool isRunning;
  final bool isExpanded;
  final String? nextLabel;
  final int adaptiveDeltaSec;

  const RestTimerState({
    this.remainingSec = 0,
    this.totalSec = 0,
    this.isRunning = false,
    this.isExpanded = false,
    this.nextLabel,
    this.adaptiveDeltaSec = 0,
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
  }) =>
      RestTimerState(
        remainingSec: remainingSec ?? this.remainingSec,
        totalSec: totalSec ?? this.totalSec,
        isRunning: isRunning ?? this.isRunning,
        isExpanded: isExpanded ?? this.isExpanded,
        nextLabel: nextLabel ?? this.nextLabel,
        adaptiveDeltaSec: adaptiveDeltaSec ?? this.adaptiveDeltaSec,
      );
}

class RestTimerNotifier extends StateNotifier<RestTimerState> {
  RestTimerNotifier(this._audio, this._readPrefs) : super(const RestTimerState());

  final AudioCueService _audio;
  final AppPreferencesState Function() _readPrefs;

  static const int _audioLeadMs = 180;

  Timer? _timer;
  DateTime? _endsAt;
  int _lastSpokenSec = -1;
  bool _requestedNotifPerm = false;

  void start(int seconds, {String? nextLabel, int adaptiveDeltaSec = 0}) {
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
    );
    _postOngoing(safe, nextLabel, true);
    _startTicker();
  }

  void _emitSpeech(String text, {bool flush = false, bool buzz = false}) {
    final prefs = _readPrefs();
    final spoken = prefs.timerVoiceEnabled ? sanitizeForSpeech(text) : '';
    final doBuzz = prefs.timerBuzzerEnabled && buzz;
    if (spoken.isEmpty && !doBuzz) return;
    unawaited(_audio.speak(spoken, flush: flush, buzz: doBuzz));
  }

  void _postOngoing(int remainingSec, String? label, bool running) {
    final prefs = _readPrefs();
    if (!prefs.timerNotificationsEnabled) return;
    unawaited(
      _audio.showOngoingTimerNotification(
        title: 'Rest · ${WorkoutLogic.formatClock(remainingSec)}',
        body: label != null && label.isNotEmpty ? 'Next: $label' : 'Next set',
        remainingSec: remainingSec,
        isRunning: running,
      ),
    );
  }

  void _emitCueForRemaining(int remSec) {
    if (remSec <= 0 || remSec == _lastSpokenSec) return;
    _lastSpokenSec = remSec;
    final label = state.nextLabel;
    if (label != null && label.isNotEmpty) {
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
    _timer?.cancel();
    _endsAt = null;
    _lastSpokenSec = -1;
    state = const RestTimerState();
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
    _emitSpeech('Go', flush: true, buzz: true);
    final prefs = _readPrefs();
    if (prefs.timerNotificationsEnabled) {
      unawaited(
        _audio.showAlertNotification(
          title: 'Rest Complete',
          body: label != null && label.isNotEmpty ? 'Up next: $label' : 'Time for your next set',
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
  }

  void skip() {
    _timer?.cancel();
    _endsAt = null;
    _lastSpokenSec = -1;
    unawaited(_audio.stopSpeech());
    unawaited(_audio.clearTimerNotification());
    state = const RestTimerState();
  }

  void toggleExpanded() {
    state = state.copyWith(isExpanded: !state.isExpanded);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _endsAt = null;
    unawaited(_audio.clearTimerNotification());
    super.dispose();
  }
}

final restTimerProvider =
    StateNotifierProvider<RestTimerNotifier, RestTimerState>((ref) {
  return RestTimerNotifier(
    ref.watch(audioCueServiceProvider),
    () => ref.read(appPreferencesProvider),
  );
});

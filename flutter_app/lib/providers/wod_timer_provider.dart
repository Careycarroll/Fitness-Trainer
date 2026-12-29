import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/data_repository.dart';
import '../engine/workout_logic.dart';
import '../services/audio_cue_service.dart';
import '../ui/widgets/a11y/timer_edge_pulse_overlay.dart';
import 'app_providers.dart';
import 'settings_provider.dart';

/// Converts compact UI labels like "30s Mountain Climbers" or "Rest (10s) → Squats"
/// into natural spoken phrases for TTS ("30 seconds Mountain Climbers", "Rest, 10 seconds, Squats").
String sanitizeForSpeech(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return s;
  // "1s" -> "1 second", "30s" -> "30 seconds"
  s = s.replaceAllMapped(
    RegExp(r'\b(\d+)s\b', caseSensitive: false),
    (m) {
      final n = m.group(1)!;
      return n == '1' ? '1 second' : '$n seconds';
    },
  );
  // Replace UI separators with natural pauses
  s = s.replaceAll('→', ', ').replaceAll('·', ', ');
  // Clean up parentheses around durations e.g. "Rest (10 seconds)" -> "Rest, 10 seconds"
  s = s.replaceAll('(', ', ').replaceAll(')', '');
  // Collapse repeated whitespace / commas
  s = s.replaceAll(RegExp(r'\s*,\s*,\s*'), ', ');
  s = s.replaceAll(RegExp(r'\s+,'), ',');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

/// Conservatively estimates how many seconds TTS needs to finish speaking [raw],
/// including engine startup/audio-focus latency and a ~0.5–1.0s buffer so the
/// phrase completes cleanly before the 5-4-3-2-1 countdown begins.
int estimateSpeechSec(String raw, {double rate = 1.05}) {
  final text = sanitizeForSpeech(raw);
  if (text.isEmpty) return 0;
  final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  final pauses = RegExp(r'[,.]').allMatches(text).length;
  final byWords = words / (2.3 * rate);
  final byChars = text.length / (13.0 * rate);
  final estSec = (byWords > byChars ? byWords : byChars) + (pauses * 0.25) + 0.75;
  return estSec.ceil();
}

/// Computes the remaining-seconds mark at which to announce a "Next: ..." cue
/// so it finishes ~0.5–1.0s before the 5-4-3-2-1 countdown starts.
/// Returns -1 when the phase is too short for a separate warning cue.
int nextCueTriggerSec(
  String spokenCue, {
  int? phaseDurationSec,
  bool skipIfPhaseJustAnnounced = false,
  double rate = 1.05,
}) {
  if (skipIfPhaseJustAnnounced && phaseDurationSec != null && phaseDurationSec <= 12) {
    return -1;
  }
  final desired = (5 + estimateSpeechSec(spokenCue, rate: rate)).clamp(7, 15);
  if (phaseDurationSec != null && phaseDurationSec > 0) {
    final maxAllowed = phaseDurationSec - 2;
    if (maxAllowed < 6) return -1;
    return desired > maxAllowed ? maxAllowed : desired;
  }
  return desired;
}

class WodCueContext {
  final String blockTitle;
  final String blockType;
  final int? roundsTarget;
  final int? timeCapSec;
  final List<String> movements;
  final List<String> roundLabels;
  final int? intervalWorkSec;
  final int intervalRestSec;

  const WodCueContext({
    required this.blockTitle,
    required this.blockType,
    this.roundsTarget,
    this.timeCapSec,
    this.movements = const [],
    this.roundLabels = const [],
    this.intervalWorkSec,
    this.intervalRestSec = 0,
  });

  String get firstMovement {
    if (roundLabels.isNotEmpty) return roundLabels.first;
    if (movements.isNotEmpty) return movements.first;
    return 'Get ready';
  }

  Map<String, dynamic> toJson() => {
        'blockTitle': blockTitle,
        'blockType': blockType,
        'roundsTarget': roundsTarget,
        'timeCapSec': timeCapSec,
        'movements': movements,
        'roundLabels': roundLabels,
        'intervalWorkSec': intervalWorkSec,
        'intervalRestSec': intervalRestSec,
      };

  factory WodCueContext.fromJson(Map<String, dynamic> j) => WodCueContext(
        blockTitle: (j['blockTitle'] as String?) ?? 'Conditioning',
        blockType: (j['blockType'] as String?) ?? 'amrap',
        roundsTarget: (j['roundsTarget'] as num?)?.toInt(),
        timeCapSec: (j['timeCapSec'] as num?)?.toInt(),
        movements: (j['movements'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        roundLabels: (j['roundLabels'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        intervalWorkSec: (j['intervalWorkSec'] as num?)?.toInt(),
        intervalRestSec: (j['intervalRestSec'] as num?)?.toInt() ?? 0,
      );
}

class WodTimerState {
  final String? activeBlockId;
  final String? sessionId;
  final String? blockTitle;
  final bool running;
  final int accumulatedSec;
  final DateTime? startedAt;
  final int prepRemainingSec;
  final int amrapRounds;
  final int extraReps;
  final List<int> emomWorkSplitsSec;

  const WodTimerState({
    this.activeBlockId,
    this.sessionId,
    this.blockTitle,
    this.running = false,
    this.accumulatedSec = 0,
    this.startedAt,
    this.prepRemainingSec = 0,
    this.amrapRounds = 0,
    this.extraReps = 0,
    this.emomWorkSplitsSec = const [],
  });

  int get elapsedSec {
    if (!running || startedAt == null || prepRemainingSec > 0) return accumulatedSec;
    final delta = DateTime.now().difference(startedAt!).inSeconds;
    return accumulatedSec + (delta > 0 ? delta : 0);
  }

  WodTimerState copyWith({
    String? activeBlockId,
    String? sessionId,
    String? blockTitle,
    bool? running,
    int? accumulatedSec,
    DateTime? startedAt,
    bool clearStartedAt = false,
    int? prepRemainingSec,
    int? amrapRounds,
    int? extraReps,
    List<int>? emomWorkSplitsSec,
  }) =>
      WodTimerState(
        activeBlockId: activeBlockId ?? this.activeBlockId,
        sessionId: sessionId ?? this.sessionId,
        blockTitle: blockTitle ?? this.blockTitle,
        running: running ?? this.running,
        accumulatedSec: accumulatedSec ?? this.accumulatedSec,
        startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
        prepRemainingSec: prepRemainingSec ?? this.prepRemainingSec,
        amrapRounds: amrapRounds ?? this.amrapRounds,
        extraReps: extraReps ?? this.extraReps,
        emomWorkSplitsSec: emomWorkSplitsSec ?? this.emomWorkSplitsSec,
      );
}

class WodTimerNotifier extends StateNotifier<WodTimerState> {
  WodTimerNotifier(
    this._audio,
    this._readPrefs, [
    this._repo,
    this._onComplete,
    this._onPhaseChange,
  ]) : super(const WodTimerState());

  static const String storageKey = 'active_wod_timer_v1';
  static const int _staleMaxMs = 4 * 3600 * 1000; // 4 hours
  static const int _audioLeadMs = 180;

  final AudioCueService _audio;
  final AppPreferencesState Function() _readPrefs;
  final DataRepository? _repo;
  final VoidCallback? _onComplete;
  final VoidCallback? _onPhaseChange;

  Timer? _ticker;
  Timer? _introTimer;
  DateTime? _prepEndsAt;
  int _lastWorkTickElapsed = -1;
  int _lastAudioElapsed = -1;
  WodCueContext? _cueContext;
  bool _requestedNotifPerm = false;

  // Deduplication trackers
  String? _lastBlockId;
  String? _lastPhase;
  int? _lastRound;
  String? _lastMovement;
  bool _lastCompleted = false;
  int _lastCueSecond = -1;
  int _lastPrepSpoken = -1;
  bool _hadPrep = false;

  void _resetCueTrackers() {
    _lastBlockId = null;
    _lastPhase = null;
    _lastRound = null;
    _lastMovement = null;
    _lastCompleted = false;
    _lastCueSecond = -1;
    _lastPrepSpoken = -1;
    _lastWorkTickElapsed = -1;
    _lastAudioElapsed = -1;
    _prepEndsAt = null;
    _hadPrep = false;
  }

  void _cancelTimers() {
    _introTimer?.cancel();
    _introTimer = null;
    _ticker?.cancel();
    _ticker = null;
  }

  void _persist() {
    final repo = _repo;
    if (repo == null) return;
    final blockId = state.activeBlockId;
    if (blockId == null ||
        (!state.running &&
            state.accumulatedSec == 0 &&
            state.prepRemainingSec == 0 &&
            state.amrapRounds == 0 &&
            state.extraReps == 0)) {
      unawaited(repo.setSetting(storageKey, ''));
      return;
    }
    final payload = <String, dynamic>{
      'activeBlockId': blockId,
      'sessionId': state.sessionId,
      'blockTitle': state.blockTitle,
      'running': state.running,
      'accumulatedSec': state.accumulatedSec,
      'startedAtEpochMs': state.startedAt?.millisecondsSinceEpoch,
      'amrapRounds': state.amrapRounds,
      'extraReps': state.extraReps,
      'emomWorkSplitsSec': state.emomWorkSplitsSec,
      'cueContext': _cueContext?.toJson(),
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
      final blockId = j['activeBlockId'] as String?;
      if (blockId == null || blockId.isEmpty) {
        await repo.setSetting(storageKey, '');
        return;
      }
      final ctxRaw = j['cueContext'];
      if (ctxRaw is Map<String, dynamic>) {
        _cueContext = WodCueContext.fromJson(ctxRaw);
      }
      final sessionId = j['sessionId'] as String?;
      final blockTitle = (j['blockTitle'] as String?) ?? _cueContext?.blockTitle;
      final running = (j['running'] as bool?) ?? false;
      final accumulatedSec = (j['accumulatedSec'] as num?)?.toInt() ?? 0;
      final startedAtMs = (j['startedAtEpochMs'] as num?)?.toInt();
      final amrapRounds = (j['amrapRounds'] as num?)?.toInt() ?? 0;
      final extraReps = (j['extraReps'] as num?)?.toInt() ?? 0;
      final emomSplits = (j['emomWorkSplitsSec'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .where((v) => v > 0)
          .toList();

      if (running && startedAtMs != null) {
        final deltaSec = ((nowMs - startedAtMs) ~/ 1000).clamp(0, 86400);
        final elapsed = accumulatedSec + deltaSec;
        final cap = _cueContext?.timeCapSec;
        if (cap != null && cap > 0 && elapsed >= cap) {
          _cancelTimers();
          _resetCueTrackers();
          state = WodTimerState(
            activeBlockId: blockId,
            sessionId: sessionId,
            blockTitle: blockTitle,
            running: false,
            accumulatedSec: cap,
            amrapRounds: amrapRounds,
            extraReps: extraReps,
            emomWorkSplitsSec: emomSplits,
          );
          await repo.setSetting(storageKey, '');
          return;
        }
        state = WodTimerState(
          activeBlockId: blockId,
          sessionId: sessionId,
          blockTitle: blockTitle,
          running: true,
          accumulatedSec: accumulatedSec,
          startedAt: DateTime.fromMillisecondsSinceEpoch(startedAtMs),
          prepRemainingSec: 0,
          amrapRounds: amrapRounds,
          extraReps: extraReps,
          emomWorkSplitsSec: emomSplits,
        );
        _lastWorkTickElapsed = elapsed;
        _lastAudioElapsed = elapsed;
        _startTicker(blockId);
      } else if (accumulatedSec > 0 || amrapRounds > 0 || extraReps > 0) {
        state = WodTimerState(
          activeBlockId: blockId,
          sessionId: sessionId,
          blockTitle: blockTitle,
          running: false,
          accumulatedSec: accumulatedSec,
          amrapRounds: amrapRounds,
          extraReps: extraReps,
          emomWorkSplitsSec: emomSplits,
        );
      } else {
        await repo.setSetting(storageKey, '');
      }
    } catch (_) {
      await repo.setSetting(storageKey, '');
    }
  }

  void openBlock(String blockId, {String? sessionId, WodCueContext? cueContext}) {
    if (cueContext != null) _cueContext = cueContext;
    if (state.activeBlockId == blockId) {
      if (sessionId != null || cueContext != null) {
        state = state.copyWith(
          sessionId: sessionId ?? state.sessionId,
          blockTitle: cueContext?.blockTitle ?? state.blockTitle,
        );
      }
      return;
    }
    _cancelTimers();
    _resetCueTrackers();
    unawaited(_audio.clearTimerNotification());
    state = WodTimerState(
      activeBlockId: blockId,
      sessionId: sessionId,
      blockTitle: cueContext?.blockTitle,
    );
  }

  void _startTicker(String blockId, {int? prepSec}) {
    _ticker?.cancel();
    if (prepSec != null && prepSec > 0) {
      _prepEndsAt = DateTime.now().add(Duration(seconds: prepSec));
    } else {
      _prepEndsAt = null;
    }
    // Poll at 100ms against system wall-clock timestamps with a 180ms audio pre-lead
    // so TTS startup latency lands each spoken digit right on the visual beat.
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || !state.running) return;
      if (_prepEndsAt != null) {
        final remMs = _prepEndsAt!.difference(DateTime.now()).inMilliseconds;
        final visualNext = remMs <= 0 ? 0 : (remMs / 1000.0).ceil();
        final audioNext =
            remMs <= _audioLeadMs ? 0 : ((remMs - _audioLeadMs) / 1000.0).ceil();

        if (audioNext >= 1 && audioNext <= 5 && audioNext != _lastPrepSpoken) {
          _handlePrepCue(audioNext);
        }

        if (visualNext <= 0) {
          _prepEndsAt = null;
          _lastWorkTickElapsed = state.accumulatedSec;
          _lastAudioElapsed = state.accumulatedSec;
          try {
            HapticFeedback.heavyImpact();
          } catch (_) {}
          state = state.copyWith(
            prepRemainingSec: 0,
            startedAt: DateTime.now(),
          );
          _persist();
          _handleWorkCue(blockId, state.accumulatedSec);
        } else if (visualNext != state.prepRemainingSec) {
          state = state.copyWith(prepRemainingSec: visualNext);
        }
      } else {
        final started = state.startedAt;
        final deltaMs = started != null
            ? DateTime.now().difference(started).inMilliseconds
            : 0;
        final totalMs =
            state.accumulatedSec * 1000 + (deltaMs > 0 ? deltaMs : 0);
        final visualElapsed = totalMs ~/ 1000;
        final audioElapsed = (totalMs + _audioLeadMs) ~/ 1000;

        if (audioElapsed != _lastAudioElapsed) {
          _lastAudioElapsed = audioElapsed;
          _handleWorkCue(blockId, audioElapsed);
        }
        if (visualElapsed != _lastWorkTickElapsed) {
          _lastWorkTickElapsed = visualElapsed;
          state = state.copyWith();
        }
      }
    });
  }

  void toggleStartPause(
    String blockId, {
    String? sessionId,
    int? prepSec,
    WodCueContext? cueContext,
  }) {
    if (cueContext != null) _cueContext = cueContext;
    if (state.activeBlockId != blockId) {
      openBlock(blockId, sessionId: sessionId, cueContext: cueContext);
    }

    if (state.running) {
      _cancelTimers();
      _prepEndsAt = null;
      unawaited(_audio.stopSpeech());
      unawaited(_audio.clearTimerNotification());
      state = state.copyWith(
        running: false,
        accumulatedSec: state.elapsedSec,
        clearStartedAt: true,
        prepRemainingSec: 0,
      );
      _persist();
      return;
    }

    final prefs = _readPrefs();
    if (prefs.timerNotificationsEnabled && !_requestedNotifPerm) {
      _requestedNotifPerm = true;
      unawaited(_audio.requestNotificationPermission());
    }

    final effectivePrep = (prepSec ?? prefs.wodPrepSec).clamp(0, 30);
    final startPrep = state.accumulatedSec == 0 ? effectivePrep : 0;
    if (state.accumulatedSec == 0) {
      _resetCueTrackers();
    }

    state = state.copyWith(
      activeBlockId: blockId,
      sessionId: sessionId ?? state.sessionId,
      blockTitle: cueContext?.blockTitle ?? state.blockTitle,
      running: true,
      prepRemainingSec: startPrep,
      startedAt: startPrep == 0 ? DateTime.now() : null,
      clearStartedAt: startPrep > 0,
    );
    _persist();

    _cancelTimers();
    if (startPrep > 0) {
      if (prefs.timerVoiceEnabled) {
        // Speak the first exercise name first, wait for it to finish, then
        // start the full 5-4-3-2-1 prep countdown cleanly on the beat.
        final delaySec = _handlePrepIntro(startPrep);
        _introTimer = Timer(Duration(seconds: delaySec), () {
          if (!mounted || !state.running || state.activeBlockId != blockId) return;
          _handlePrepCue(startPrep);
          _startTicker(blockId, prepSec: startPrep);
        });
      } else {
        _handlePrepCue(startPrep);
        _startTicker(blockId, prepSec: startPrep);
      }
    } else {
      _lastWorkTickElapsed = state.accumulatedSec;
      _lastAudioElapsed = state.accumulatedSec;
      _handleWorkCue(blockId, state.accumulatedSec);
      _startTicker(blockId);
    }
  }

  void _emitSpeech(String text, {bool flush = false, bool buzz = false}) {
    final prefs = _readPrefs();
    final spoken = prefs.timerVoiceEnabled ? sanitizeForSpeech(text) : '';
    final doBuzz = prefs.timerBuzzerEnabled && buzz;
    if (spoken.isEmpty && !doBuzz) return;
    unawaited(_audio.speak(spoken, flush: flush, buzz: doBuzz));
  }

  /// Speaks the first exercise name before the prep countdown begins and returns
  /// the conservative delay (in seconds) to wait before starting 5-4-3-2-1.
  int _handlePrepIntro(int prepRem) {
    _hadPrep = true;
    final ctx = _cueContext;
    final firstMove = ctx?.firstMovement ?? 'Get ready';
    final prefs = _readPrefs();
    _emitSpeech(firstMove, flush: true, buzz: true);
    if (prefs.timerNotificationsEnabled) {
      unawaited(
        _audio.showOngoingTimerNotification(
          title: 'GET READY · ${prepRem}s',
          body: 'Starting: $firstMove',
          remainingSec: prepRem,
          isRunning: true,
        ),
      );
    }
    return estimateSpeechSec(firstMove).clamp(1, 8);
  }

  void _handlePrepCue(int prepRem) {
    if (prepRem <= 0 || prepRem == _lastPrepSpoken) return;
    _lastPrepSpoken = prepRem;
    _hadPrep = true;

    final ctx = _cueContext;
    final firstMove = ctx?.firstMovement ?? 'Get ready';
    final prefs = _readPrefs();

    if (prepRem >= 1 && prepRem <= 5) {
      try {
        HapticFeedback.selectionClick();
      } catch (_) {}
      _emitSpeech('$prepRem', flush: true, buzz: true);
    }

    if (prefs.timerNotificationsEnabled) {
      unawaited(
        _audio.showOngoingTimerNotification(
          title: 'GET READY · ${prepRem}s',
          body: 'Starting: $firstMove',
          remainingSec: prepRem,
          isRunning: true,
        ),
      );
    }
  }

  void _handleWorkCue(String blockId, int elapsed) {
    final ctx = _cueContext;
    if (ctx == null) return;

    final st = WorkoutLogic.computeConditioningState(
      mode: ctx.blockType,
      elapsedSec: elapsed,
      roundsTarget: ctx.roundsTarget,
      timeCapSec: ctx.timeCapSec,
      movements: ctx.movements,
      roundLabels: ctx.roundLabels,
      intervalWorkSec: ctx.intervalWorkSec,
      intervalRestSec: ctx.intervalRestSec,
    );

    final prefs = _readPrefs();

    if (blockId != _lastBlockId) {
      _lastBlockId = blockId;
      _lastPhase = st.phase;
      _lastRound = st.currentRound;
      _lastMovement = st.currentMovement;
      _lastCompleted = st.completed;
      _lastCueSecond = elapsed;
      final startCue = _hadPrep ? 'Begin' : 'Begin. ${st.currentMovement}';
      _hadPrep = false;
      _emitSpeech(startCue, flush: true, buzz: true);
    } else {
      if (st.completed && !_lastCompleted) {
        _lastCompleted = true;
        _onComplete?.call();
        _emitSpeech('Workout complete', flush: true, buzz: true);
        if (prefs.timerNotificationsEnabled) {
          unawaited(
            _audio.showAlertNotification(
              title: 'WOD Complete',
              body: '${ctx.blockTitle} finished (${st.totalClock})',
            ),
          );
          unawaited(_audio.clearTimerNotification());
        }
        return;
      }

      if (!st.completed && st.phase != _lastPhase) {
        _lastPhase = st.phase;
        _lastRound = st.currentRound;
        _lastMovement = st.currentMovement;
        _onPhaseChange?.call();
        final cue = st.phase == 'rest'
            ? (st.nextMovement == 'Finished' ? 'Rest' : 'Rest. Next: ${st.nextMovement}')
            : st.currentMovement;
        _emitSpeech(cue, flush: true, buzz: true);
      } else if (!st.completed &&
          st.currentRound != null &&
          st.currentRound != _lastRound &&
          st.phase == 'work') {
        _lastRound = st.currentRound;
        _lastMovement = st.currentMovement;
        _emitSpeech('Round ${st.currentRound}. ${st.currentMovement}', flush: true, buzz: true);
      } else if (!st.completed && st.currentMovement != _lastMovement) {
        _lastMovement = st.currentMovement;
        _emitSpeech(st.currentMovement, flush: true, buzz: true);
      }

      final pRem = st.phaseRemaining;
      if (!st.completed && pRem != null && elapsed != _lastCueSecond) {
        _lastCueSecond = elapsed;
        final next = st.nextMovement;
        final hasSpecificNext = next.isNotEmpty &&
            next != 'Finished' &&
            next != 'Final Round' &&
            next != 'Final Station' &&
            next != 'Repeat until cap' &&
            next != 'Log time when done';

        final phaseDur = switch (ctx.blockType) {
          'emom' => 60,
          'tabata' => st.phase == 'rest' ? 10 : 20,
          'circuit' => st.phase == 'rest' ? ctx.intervalRestSec : ctx.intervalWorkSec,
          _ => ctx.timeCapSec,
        };

        // For "Rest (30s) → 30s Burpees", only announce "Next: Rest (30s)" here so
        // TTS doesn't repeat "30 seconds, 30 seconds"; the next exercise is announced
        // when Rest begins and again before Rest ends.
        final spokenNext = next.startsWith('Rest') && next.contains('→')
            ? next.split('→').first.trim()
            : next;
        final nextPhrase = 'Next: $spokenNext';
        final triggerSec = hasSpecificNext
            ? nextCueTriggerSec(
                nextPhrase,
                phaseDurationSec: phaseDur,
                skipIfPhaseJustAnnounced: st.phase == 'rest',
              )
            : -1;

        // Announce the upcoming exercise early enough (based on estimated spoken length)
        // so TTS finishes ~0.5–1.0s before the 5-4-3-2-1 countdown starts.
        if (triggerSec > 0 && pRem == triggerSec) {
          _emitSpeech(nextPhrase, flush: true, buzz: false);
        } else if (pRem >= 1 && pRem <= 5) {
          // Use flush: true on single-digit ticks so each number lands on its exact second
          // and never queues up or speeds up to catch up.
          _emitSpeech('$pRem', flush: true, buzz: true);
        }
      }
    }

    if (prefs.timerNotificationsEnabled && !st.completed) {
      final modeLabel = WorkoutLogic.blockLabel(ctx.blockType).toUpperCase();
      final roundTxt =
          st.totalRounds != null ? ' · R${st.currentRound}/${st.totalRounds}' : '';
      unawaited(
        _audio.showOngoingTimerNotification(
          title: '$modeLabel$roundTxt · ${st.displayClock}',
          body: 'NOW: ${st.currentMovement} · NEXT: ${st.nextMovement}',
          remainingSec: st.phaseRemaining ?? 0,
          isRunning: true,
        ),
      );
    }
  }

  /// Test helper to drive prep and elapsed ticks deterministically without real wall-clock delays.
  @visibleForTesting
  int triggerPrepIntroForTest({
    required WodCueContext cueContext,
    int prepRemaining = 5,
  }) {
    _cueContext = cueContext;
    return _handlePrepIntro(prepRemaining);
  }

  @visibleForTesting
  void processCueTickForTest({
    required String blockId,
    required WodCueContext cueContext,
    int prepRemaining = 0,
    int elapsedSec = 0,
  }) {
    _cueContext = cueContext;
    if (prepRemaining > 0) {
      _handlePrepCue(prepRemaining);
    } else {
      _handleWorkCue(blockId, elapsedSec);
    }
  }

  void reset() {
    _cancelTimers();
    _resetCueTrackers();
    unawaited(_audio.stopSpeech());
    unawaited(_audio.clearTimerNotification());
    state = WodTimerState(
      activeBlockId: state.activeBlockId,
      sessionId: state.sessionId,
      blockTitle: state.blockTitle,
    );
    _persist();
  }

  void addAmrapRound() {
    state = state.copyWith(amrapRounds: state.amrapRounds + 1);
    _persist();
  }

  /// Records the active EMOM minute's work duration (deduplicated per minute).
  void recordEmomMinuteDone({int intervalSec = 60}) {
    final safeInterval = intervalSec > 0 ? intervalSec : 60;
    final elapsed = state.elapsedSec;
    if (elapsed <= 0) return;
    final minuteIdx = elapsed ~/ safeInterval;
    final modSec = elapsed % safeInterval;
    final workSec = modSec == 0 ? safeInterval : modSec;
    final next = List<int>.from(state.emomWorkSplitsSec);
    if (minuteIdx < next.length) {
      next[minuteIdx] = workSec;
    } else {
      while (next.length < minuteIdx) {
        next.add(safeInterval);
      }
      next.add(workSec);
    }
    state = state.copyWith(emomWorkSplitsSec: next);
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
    _persist();
  }

  void stepExtraReps(int delta) {
    final next = (state.extraReps + delta).clamp(0, 999);
    state = state.copyWith(extraReps: next);
    _persist();
  }

  @override
  void dispose() {
    _cancelTimers();
    // Do NOT clear persisted storage or ongoing notification on dispose so
    // timers survive Activity/ProviderScope teardown (#254, #255).
    super.dispose();
  }
}

final wodTimerProvider =
    StateNotifierProvider<WodTimerNotifier, WodTimerState>((ref) {
  return WodTimerNotifier(
    ref.watch(audioCueServiceProvider),
    () => ref.read(appPreferencesProvider),
    ref.watch(dataRepositoryProvider),
    () => triggerTimerPulse(ref, TimerPulseKind.wodComplete),
    () => triggerTimerPulse(ref, TimerPulseKind.wodPhaseChange),
  );
});

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WodTimerState {
  final String? activeBlockId;
  final bool running;
  final int accumulatedSec;
  final DateTime? startedAt;
  final int prepRemainingSec;
  final int amrapRounds;
  final int extraReps;

  const WodTimerState({
    this.activeBlockId,
    this.running = false,
    this.accumulatedSec = 0,
    this.startedAt,
    this.prepRemainingSec = 0,
    this.amrapRounds = 0,
    this.extraReps = 0,
  });

  int get elapsedSec {
    if (!running || startedAt == null || prepRemainingSec > 0) return accumulatedSec;
    final delta = DateTime.now().difference(startedAt!).inSeconds;
    return accumulatedSec + (delta > 0 ? delta : 0);
  }

  WodTimerState copyWith({
    String? activeBlockId,
    bool? running,
    int? accumulatedSec,
    DateTime? startedAt,
    bool clearStartedAt = false,
    int? prepRemainingSec,
    int? amrapRounds,
    int? extraReps,
  }) =>
      WodTimerState(
        activeBlockId: activeBlockId ?? this.activeBlockId,
        running: running ?? this.running,
        accumulatedSec: accumulatedSec ?? this.accumulatedSec,
        startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
        prepRemainingSec: prepRemainingSec ?? this.prepRemainingSec,
        amrapRounds: amrapRounds ?? this.amrapRounds,
        extraReps: extraReps ?? this.extraReps,
      );
}

class WodTimerNotifier extends StateNotifier<WodTimerState> {
  WodTimerNotifier() : super(const WodTimerState());

  Timer? _ticker;

  void openBlock(String blockId) {
    if (state.activeBlockId == blockId) return;
    _ticker?.cancel();
    state = WodTimerState(activeBlockId: blockId);
  }

  void toggleStartPause(String blockId, {int prepSec = 5}) {
    if (state.activeBlockId != blockId) {
      openBlock(blockId);
    }
    if (state.running) {
      _ticker?.cancel();
      state = state.copyWith(
        running: false,
        accumulatedSec: state.elapsedSec,
        clearStartedAt: true,
        prepRemainingSec: 0,
      );
      return;
    }

    final startPrep = state.accumulatedSec == 0 ? prepSec.clamp(0, 30) : 0;
    state = state.copyWith(
      activeBlockId: blockId,
      running: true,
      prepRemainingSec: startPrep,
      startedAt: startPrep == 0 ? DateTime.now() : null,
      clearStartedAt: startPrep > 0,
    );
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !state.running) return;
      if (state.prepRemainingSec > 0) {
        final next = state.prepRemainingSec - 1;
        if (next <= 3 && next > 0) {
          try {
            HapticFeedback.selectionClick();
          } catch (_) {}
        }
        if (next == 0) {
          try {
            HapticFeedback.heavyImpact();
          } catch (_) {}
          state = state.copyWith(
            prepRemainingSec: 0,
            startedAt: DateTime.now(),
          );
        } else {
          state = state.copyWith(prepRemainingSec: next);
        }
      } else {
        // Trigger UI rebuild for elapsed clock
        state = state.copyWith();
      }
    });
  }

  void reset() {
    _ticker?.cancel();
    state = WodTimerState(activeBlockId: state.activeBlockId);
  }

  void addAmrapRound() => state = state.copyWith(amrapRounds: state.amrapRounds + 1);
  void stepExtraReps(int delta) {
    final next = (state.extraReps + delta).clamp(0, 999);
    state = state.copyWith(extraReps: next);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

final wodTimerProvider =
    StateNotifierProvider<WodTimerNotifier, WodTimerState>((ref) {
  return WodTimerNotifier();
});

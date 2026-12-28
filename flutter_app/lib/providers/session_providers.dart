import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/db/app_database.dart';
import 'app_providers.dart';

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
  return ref.watch(dataRepositoryProvider).watchRecentSessions();
});

class RestTimerState {
  final int remainingSec;
  final int totalSec;
  final bool isRunning;
  final bool isExpanded;

  const RestTimerState({
    this.remainingSec = 0,
    this.totalSec = 0,
    this.isRunning = false,
    this.isExpanded = false,
  });

  bool get isVisible => remainingSec > 0;
  double get progress => totalSec > 0 ? remainingSec / totalSec : 0.0;

  RestTimerState copyWith({
    int? remainingSec,
    int? totalSec,
    bool? isRunning,
    bool? isExpanded,
  }) =>
      RestTimerState(
        remainingSec: remainingSec ?? this.remainingSec,
        totalSec: totalSec ?? this.totalSec,
        isRunning: isRunning ?? this.isRunning,
        isExpanded: isExpanded ?? this.isExpanded,
      );
}

class RestTimerNotifier extends StateNotifier<RestTimerState> {
  RestTimerNotifier() : super(const RestTimerState());

  Timer? _timer;

  void start(int seconds) {
    final safe = seconds.clamp(1, 3600);
    _timer?.cancel();
    state = RestTimerState(
      remainingSec: safe,
      totalSec: safe,
      isRunning: true,
      isExpanded: state.isExpanded,
    );
    _startTicker();
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !state.isRunning) return;
      final next = state.remainingSec - 1;
      if (next <= 0) {
        _timer?.cancel();
        state = const RestTimerState();
        try {
          HapticFeedback.heavyImpact();
        } catch (_) {}
      } else {
        state = state.copyWith(remainingSec: next);
      }
    });
  }

  void adjust(int deltaSec) {
    if (state.remainingSec <= 0) return;
    final nextRem = (state.remainingSec + deltaSec).clamp(0, 3600);
    if (nextRem == 0) {
      skip();
      return;
    }
    final nextTotal = nextRem > state.totalSec ? nextRem : state.totalSec;
    state = state.copyWith(remainingSec: nextRem, totalSec: nextTotal);
  }

  void togglePause() {
    if (state.remainingSec <= 0) return;
    final nextRunning = !state.isRunning;
    state = state.copyWith(isRunning: nextRunning);
    if (nextRunning) {
      _startTicker();
    } else {
      _timer?.cancel();
    }
  }

  void skip() {
    _timer?.cancel();
    state = const RestTimerState();
  }

  void toggleExpanded() {
    state = state.copyWith(isExpanded: !state.isExpanded);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final restTimerProvider =
    StateNotifierProvider<RestTimerNotifier, RestTimerState>((ref) {
  return RestTimerNotifier();
});

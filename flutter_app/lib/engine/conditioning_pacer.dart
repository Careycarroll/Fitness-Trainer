import 'dart:convert';
import 'dart:math' as math;

/// Pure-Dart conditioning Ghost Pacer & EMOM split helpers (`#284`).
class PriorBenchmarkScore {
  final String sessionDate;
  final int? durationSec;
  final int? roundsCompleted;
  final int? extraReps;

  const PriorBenchmarkScore({
    required this.sessionDate,
    this.durationSec,
    this.roundsCompleted,
    this.extraReps,
  });

  String formatScore(String blockType) {
    final t = blockType.toLowerCase();
    if (t == 'amrap') {
      final r = roundsCompleted ?? 0;
      final er = extraReps ?? 0;
      return er > 0 ? '$r rds + $er reps' : '$r rds';
    }
    if (durationSec != null && durationSec! > 0) {
      return _formatClock(durationSec!);
    }
    if (roundsCompleted != null && roundsCompleted! > 0) {
      return '$roundsCompleted rds';
    }
    return '—';
  }
}

class GhostPacerStatus {
  /// Negative = ahead of ghost (faster time / better pace), positive = behind.
  final int? deltaSec;
  final int? projectedFinishSec;

  /// Positive = ahead of ghost rounds, negative = behind.
  final double? deltaRounds;
  final bool isAhead;
  final String label;

  const GhostPacerStatus({
    this.deltaSec,
    this.projectedFinishSec,
    this.deltaRounds,
    required this.isAhead,
    required this.label,
  });
}

abstract final class GhostPacerEngine {
  static GhostPacerStatus? evaluate({
    required String blockType,
    required int elapsedSec,
    int? timeCapSec,
    int? roundsTarget,
    int currentRounds = 0,
    int currentExtraReps = 0,
    required PriorBenchmarkScore? prior,
  }) {
    if (prior == null) return null;
    final type = blockType.toLowerCase();

    if (type == 'for_time' || type == 'rft') {
      final priorSec = prior.durationSec;
      if (priorSec == null || priorSec <= 0) return null;

      if (roundsTarget != null && roundsTarget > 0 && currentRounds > 0) {
        final progress = (currentRounds / roundsTarget).clamp(0.05, 1.0);
        final expectedSec = (priorSec * progress).round();
        final deltaSec = elapsedSec - expectedSec;
        final projectedFinish = (elapsedSec / progress).round();
        final absStr = '${deltaSec.abs()}s';
        return GhostPacerStatus(
          deltaSec: deltaSec,
          projectedFinishSec: projectedFinish,
          isAhead: deltaSec <= 0,
          label: deltaSec <= 0
              ? '−$absStr ahead of PR'
              : '+$absStr behind PR',
        );
      }

      final deltaSec = elapsedSec - priorSec;
      return GhostPacerStatus(
        deltaSec: deltaSec,
        projectedFinishSec: priorSec,
        isAhead: deltaSec <= 0,
        label: 'Ghost PR: ${_formatClock(priorSec)}',
      );
    }

    if (type == 'amrap') {
      final priorRds = prior.roundsCompleted;
      final cap = timeCapSec;
      if (priorRds == null || priorRds <= 0 || cap == null || cap <= 0) {
        return null;
      }
      final priorTotal = priorRds + ((prior.extraReps ?? 0) * 0.05);
      final currentTotal = currentRounds + (currentExtraReps * 0.05);
      final expectedAtElapsed = (elapsedSec / cap).clamp(0.0, 1.0) * priorTotal;
      final delta = currentTotal - expectedAtElapsed;
      final sign = delta >= 0 ? '+' : '−';
      return GhostPacerStatus(
        deltaRounds: delta,
        isAhead: delta >= 0,
        label:
            '$sign${delta.abs().toStringAsFixed(1)} rds ${delta >= 0 ? 'ahead' : 'behind'}',
      );
    }

    return null;
  }
}

class EmomSplitSummary {
  final int completedMinutes;
  final int intervalSec;
  final double avgWorkSec;
  final double avgRestSec;
  final int fastestWorkSec;
  final int slowestWorkSec;
  final List<int> splitsSec;

  const EmomSplitSummary({
    required this.completedMinutes,
    required this.intervalSec,
    required this.avgWorkSec,
    required this.avgRestSec,
    required this.fastestWorkSec,
    required this.slowestWorkSec,
    required this.splitsSec,
  });

  String get formattedSummary =>
      'Avg ${avgWorkSec.round()}s work / ${avgRestSec.round()}s rest';

  String get formattedReplayScore =>
      '$completedMinutes min · avg ${avgWorkSec.round()}s work / ${avgRestSec.round()}s rest';

  static EmomSplitSummary? fromSplits(
    List<int> workSecPerMinute, {
    int intervalSec = 60,
  }) {
    if (workSecPerMinute.isEmpty) return null;
    final safeInterval = math.max(1, intervalSec);
    final clamped =
        workSecPerMinute.map((s) => s.clamp(1, safeInterval)).toList();
    final sum = clamped.fold<int>(0, (a, b) => a + b);
    final avgWork = sum / clamped.length;
    final avgRest = math.max(0.0, safeInterval - avgWork);
    final fastest = clamped.reduce(math.min);
    final slowest = clamped.reduce(math.max);
    return EmomSplitSummary(
      completedMinutes: clamped.length,
      intervalSec: safeInterval,
      avgWorkSec: avgWork,
      avgRestSec: avgRest,
      fastestWorkSec: fastest,
      slowestWorkSec: slowest,
      splitsSec: clamped,
    );
  }

  /// Encodes EMOM splits cleanly inside `WorkoutBlock.notes` (no DB migration).
  static const String _tagPrefix = '[emom_splits:';

  static String appendToNotes(String? existingNotes, List<int> splitsSec) {
    final cleaned = stripFromNotes(existingNotes);
    if (splitsSec.isEmpty) return cleaned;
    final tag = '$_tagPrefix${jsonEncode(splitsSec)}]';
    return cleaned.isEmpty ? tag : '$cleaned\n$tag';
  }

  static List<int> parseFromNotes(String? notes) {
    if (notes == null || notes.isEmpty) return const [];
    final start = notes.indexOf(_tagPrefix);
    if (start < 0) return const [];
    final end = notes.indexOf(']]', start);
    if (end < 0) return const [];
    final jsonStr = notes.substring(start + _tagPrefix.length, end + 1);
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        return decoded
            .map((e) => (e as num).toInt())
            .where((v) => v > 0)
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  static String stripFromNotes(String? notes) {
    if (notes == null || notes.isEmpty) return '';
    return notes
        .replaceAll(RegExp(r'\[emom_splits:\[[^\]]*\]\]'), '')
        .trim();
  }
}

String _formatClock(int totalSec) {
  final safe = totalSec < 0 ? 0 : totalSec;
  final m = safe ~/ 60;
  final s = safe % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

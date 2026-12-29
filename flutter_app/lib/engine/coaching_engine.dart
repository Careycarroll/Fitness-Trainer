import 'dart:math' as math;

import '../data/assets/exercise_def.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import 'workout_logic.dart';

class WeekConsistencyBucket {
  final String weekStartIso;
  final int completedCount;
  final int targetCount;
  final bool isAdherent;

  const WeekConsistencyBucket({
    required this.weekStartIso,
    required this.completedCount,
    required this.targetCount,
    required this.isAdherent,
  });
}

class ConsistencySummary {
  final int thisWeekCompleted;
  final int weeklyTarget;
  final int adherentWeekStreak;
  final int totalAdherentWeeksLast8;
  final List<WeekConsistencyBucket> last8Weeks;

  const ConsistencySummary({
    required this.thisWeekCompleted,
    required this.weeklyTarget,
    required this.adherentWeekStreak,
    required this.totalAdherentWeeksLast8,
    required this.last8Weeks,
  });

  double get thisWeekProgress =>
      weeklyTarget > 0 ? (thisWeekCompleted / weeklyTarget).clamp(0.0, 1.0) : 0.0;
}

class DetrainingStatus {
  final int? daysSinceLastWorkout;
  final bool shouldOfferRamp;
  final double loadMultiplier;
  final int trimSetsPerExercise;

  const DetrainingStatus({
    required this.daysSinceLastWorkout,
    required this.shouldOfferRamp,
    this.loadMultiplier = 0.90,
    this.trimSetsPerExercise = 1,
  });
}

class LiftDelta {
  final String exerciseName;
  final double startE1rmKg;
  final double endE1rmKg;

  const LiftDelta({
    required this.exerciseName,
    required this.startE1rmKg,
    required this.endE1rmKg,
  });

  double get deltaKg => endE1rmKg - startE1rmKg;

  Map<String, dynamic> toJson() => {
        'exerciseName': exerciseName,
        'startE1rmKg': startE1rmKg,
        'endE1rmKg': endE1rmKg,
      };

  factory LiftDelta.fromJson(Map<String, dynamic> j) => LiftDelta(
        exerciseName: (j['exerciseName'] as String?) ?? '',
        startE1rmKg: (j['startE1rmKg'] as num?)?.toDouble() ?? 0.0,
        endE1rmKg: (j['endE1rmKg'] as num?)?.toDouble() ?? 0.0,
      );
}

class MesocycleReportCard {
  final String id;
  final String title;
  final String startDate;
  final String endDate;
  final int weeks;
  final int completedWorkouts;
  final int adherencePct;
  final double totalTonnageKg;
  final int prsHit;
  final List<LiftDelta> topLiftDeltas;
  final String archivedAtIso;

  const MesocycleReportCard({
    required this.id,
    required this.title,
    required this.startDate,
    required this.endDate,
    required this.weeks,
    required this.completedWorkouts,
    required this.adherencePct,
    required this.totalTonnageKg,
    required this.prsHit,
    required this.topLiftDeltas,
    required this.archivedAtIso,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'startDate': startDate,
        'endDate': endDate,
        'weeks': weeks,
        'completedWorkouts': completedWorkouts,
        'adherencePct': adherencePct,
        'totalTonnageKg': totalTonnageKg,
        'prsHit': prsHit,
        'topLiftDeltas': topLiftDeltas.map((d) => d.toJson()).toList(),
        'archivedAtIso': archivedAtIso,
      };

  factory MesocycleReportCard.fromJson(Map<String, dynamic> j) => MesocycleReportCard(
        id: (j['id'] as String?) ?? '',
        title: (j['title'] as String?) ?? 'Mesocycle',
        startDate: (j['startDate'] as String?) ?? '',
        endDate: (j['endDate'] as String?) ?? '',
        weeks: (j['weeks'] as num?)?.toInt() ?? 4,
        completedWorkouts: (j['completedWorkouts'] as num?)?.toInt() ?? 0,
        adherencePct: (j['adherencePct'] as num?)?.toInt() ?? 0,
        totalTonnageKg: (j['totalTonnageKg'] as num?)?.toDouble() ?? 0.0,
        prsHit: (j['prsHit'] as num?)?.toInt() ?? 0,
        topLiftDeltas: (j['topLiftDeltas'] as List<dynamic>? ?? const [])
            .map((e) => LiftDelta.fromJson(e as Map<String, dynamic>))
            .toList(),
        archivedAtIso: (j['archivedAtIso'] as String?) ?? '',
      );
}

/// Pure-Dart coaching analytics engine (`#268`, `#269`, `#271`).
class CoachingEngine {
  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime _mondayOf(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  /// Buckets completed sessions across the last 8 ISO Monday-start weeks and
  /// computes the adherent-week streak without breaking mid-week.
  static ConsistencySummary computeWeeklyConsistency(
    List<WorkoutSession> sessions, {
    required int weeklyTarget,
    DateTime? now,
  }) {
    final target = weeklyTarget.clamp(1, 7);
    final currentMonday = _mondayOf(now ?? DateTime.now());
    final counts = <String, int>{};

    for (final s in sessions) {
      if (s.status != 'completed') continue;
      final dt = DateTime.tryParse(s.date);
      if (dt == null) continue;
      final wkKey = _isoDate(_mondayOf(dt));
      counts[wkKey] = (counts[wkKey] ?? 0) + 1;
    }

    final buckets = <WeekConsistencyBucket>[];
    for (var i = 7; i >= 0; i--) {
      final monday = currentMonday.subtract(Duration(days: 7 * i));
      final key = _isoDate(monday);
      final count = counts[key] ?? 0;
      buckets.add(
        WeekConsistencyBucket(
          weekStartIso: key,
          completedCount: count,
          targetCount: target,
          isAdherent: count >= target,
        ),
      );
    }

    final thisWeek = buckets.last;
    var streak = 0;
    final startIdx = thisWeek.isAdherent ? buckets.length - 1 : buckets.length - 2;
    for (var i = startIdx; i >= 0; i--) {
      if (buckets[i].isAdherent) {
        streak++;
      } else {
        break;
      }
    }

    final totalLast8 = buckets.where((b) => b.isAdherent).length;
    return ConsistencySummary(
      thisWeekCompleted: thisWeek.completedCount,
      weeklyTarget: target,
      adherentWeekStreak: streak,
      totalAdherentWeeksLast8: totalLast8,
      last8Weeks: buckets,
    );
  }

  /// Detects a detraining gap of `>= thresholdDays` since the most recent
  /// completed workout (`#269`).
  static DetrainingStatus detectDetrainingGap(
    List<WorkoutSession> sessions, {
    DateTime? now,
    int thresholdDays = 10,
  }) {
    final refNow = now ?? DateTime.now();
    final today = DateTime(refNow.year, refNow.month, refNow.day);
    DateTime? latest;

    for (final s in sessions) {
      if (s.status != 'completed') continue;
      final parsed = DateTime.tryParse(s.date);
      if (parsed == null) continue;
      final day = DateTime(parsed.year, parsed.month, parsed.day);
      if (day.isAfter(today)) continue;
      if (latest == null || day.isAfter(latest)) {
        latest = day;
      }
    }

    if (latest == null) {
      return const DetrainingStatus(
        daysSinceLastWorkout: null,
        shouldOfferRamp: false,
      );
    }

    final gap = today.difference(latest).inDays;
    return DetrainingStatus(
      daysSinceLastWorkout: gap,
      shouldOfferRamp: gap >= thresholdDays,
      loadMultiplier: 0.90,
      trimSetsPerExercise: 1,
    );
  }

  /// Builds an archived end-of-mesocycle report card from completed sessions
  /// and sets within `[startDate, endDate]`.
  static MesocycleReportCard buildMesocycleReport({
    required String id,
    required String title,
    required String startDate,
    required String endDate,
    required int weeks,
    required int weeklyTarget,
    required List<WorkoutSession> sessions,
    required List<CompletedSetWithDate> completedSets,
    required Map<String, ExerciseDef> exercises,
    DateTime? archivedAt,
  }) {
    final safeWeeks = math.max(1, weeks);
    final safeTarget = weeklyTarget.clamp(1, 7);
    final windowSessions = sessions
        .where(
          (s) =>
              s.status == 'completed' &&
              s.date.compareTo(startDate) >= 0 &&
              s.date.compareTo(endDate) <= 0,
        )
        .toList();

    final completedCount = windowSessions.length;
    final expected = safeWeeks * safeTarget;
    final adherencePct = expected > 0
        ? ((completedCount / expected) * 100.0).round().clamp(0, 100)
        : 0;

    final windowSets = completedSets
        .where(
          (e) =>
              e.sessionDate.compareTo(startDate) >= 0 &&
              e.sessionDate.compareTo(endDate) <= 0,
        )
        .toList();

    var totalTonnageKg = 0.0;
    var prsHit = 0;
    final bestByExDate = <String, Map<String, double>>{};

    for (final entry in windowSets) {
      final st = entry.set;
      if (st.isPr == 1) prsHit++;
      if (st.setType == 'warmup') continue;
      final wt = st.weightKg ?? 0.0;
      final reps = st.reps ?? 0;
      if (wt <= 0 || reps <= 0) continue;
      final ex = exercises[st.exerciseId];
      final mult = WorkoutLogic.volumeLoadMultiplier(ex);
      totalTonnageKg += wt * reps * mult;

      final e1rm = WorkoutLogic.estimate1RmKg(wt, reps, rir: st.rir);
      final byDate = bestByExDate.putIfAbsent(st.exerciseId, () => {});
      final prev = byDate[entry.sessionDate] ?? 0.0;
      if (e1rm > prev) byDate[entry.sessionDate] = e1rm;
    }

    final deltas = <LiftDelta>[];
    for (final exEntry in bestByExDate.entries) {
      if (exEntry.value.length < 2) continue;
      final dates = exEntry.value.keys.toList()..sort();
      final startVal = exEntry.value[dates.first]!;
      final endVal = exEntry.value[dates.last]!;
      if (endVal > startVal) {
        final name = exercises[exEntry.key]?.name ?? exEntry.key.replaceAll('-', ' ');
        deltas.add(
          LiftDelta(
            exerciseName: name,
            startE1rmKg: startVal,
            endE1rmKg: endVal,
          ),
        );
      }
    }
    deltas.sort((a, b) => b.deltaKg.compareTo(a.deltaKg));

    return MesocycleReportCard(
      id: id,
      title: title,
      startDate: startDate,
      endDate: endDate,
      weeks: safeWeeks,
      completedWorkouts: completedCount,
      adherencePct: adherencePct,
      totalTonnageKg: totalTonnageKg,
      prsHit: prsHit,
      topLiftDeltas: deltas.take(3).toList(),
      archivedAtIso: (archivedAt ?? DateTime.now().toUtc()).toIso8601String(),
    );
  }
}

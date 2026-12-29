import 'dart:math' as math;

import '../data/assets/exercise_def.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../providers/settings_provider.dart';
import 'conditioning_pacer.dart';
import 'workout_logic.dart';

class ReplayPrItem {
  final String exerciseName;
  final double weightDisplay;
  final int reps;
  final double estimated1RmDisplay;
  final String unit;
  final String headerLabel;

  const ReplayPrItem({
    required this.exerciseName,
    required this.weightDisplay,
    required this.reps,
    required this.estimated1RmDisplay,
    required this.unit,
    required this.headerLabel,
  });
}

class ReplayMuscleDelta {
  final String muscle;
  final double addedEffectiveSets;
  final double weeklyTotalBefore;
  final double weeklyTotalAfter;
  final int mev;
  final int mav;
  final int mrv;

  const ReplayMuscleDelta({
    required this.muscle,
    required this.addedEffectiveSets,
    required this.weeklyTotalBefore,
    required this.weeklyTotalAfter,
    required this.mev,
    required this.mav,
    required this.mrv,
  });
}

class ReplayTopExercise {
  final String exerciseName;
  final int completedSets;
  final String bestSetSummary;
  final double tonnageDisplay;

  const ReplayTopExercise({
    required this.exerciseName,
    required this.completedSets,
    required this.bestSetSummary,
    required this.tonnageDisplay,
  });
}

class ConditioningBlockReplay {
  final String blockTitle;
  final String blockType;
  final String scoreDisplay;
  final String? priorBestDisplay;
  final String? deltaLabel;
  final bool isBenchmarkPr;

  const ConditioningBlockReplay({
    required this.blockTitle,
    required this.blockType,
    required this.scoreDisplay,
    this.priorBestDisplay,
    this.deltaLabel,
    this.isBenchmarkPr = false,
  });
}

class WorkoutReplayData {
  final String sessionId;
  final String title;
  final String date;
  final String? location;
  final int? durationMinutes;
  final int completedSets;
  final double effectiveSets;
  final int totalReps;
  final double totalTonnageDisplay;
  final double? previousSessionTonnageDisplay;
  final double? tonnageDeltaPct;
  final String unit;
  final List<ReplayPrItem> prs;
  final List<ReplayTopExercise> topExercises;
  final List<ReplayMuscleDelta> muscleDeltas;
  final List<ConditioningBlockReplay> conditioningBlocks;
  final int weeklyCompletedCount;
  final int currentStreakWeeks;

  const WorkoutReplayData({
    required this.sessionId,
    required this.title,
    required this.date,
    this.location,
    this.durationMinutes,
    required this.completedSets,
    required this.effectiveSets,
    required this.totalReps,
    required this.totalTonnageDisplay,
    this.previousSessionTonnageDisplay,
    this.tonnageDeltaPct,
    required this.unit,
    required this.prs,
    required this.topExercises,
    required this.muscleDeltas,
    this.conditioningBlocks = const [],
    required this.weeklyCompletedCount,
    required this.currentStreakWeeks,
  });
}

DateTime? _parseIsoDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  return DateTime.tryParse(raw.trim());
}

String _isoWeekKey(DateTime dt) {
  final d = DateTime.utc(dt.year, dt.month, dt.day);
  final thursday = d.add(Duration(days: 4 - d.weekday));
  final jan1 = DateTime.utc(thursday.year, 1, 1);
  final week = ((thursday.difference(jan1).inDays) ~/ 7) + 1;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}

WorkoutReplayData buildWorkoutReplay({
  required WorkoutSession session,
  required List<LoggedSet> sessionSets,
  required List<CompletedSetWithDate> allCompletedSetsWithDate,
  required List<WorkoutSession> allSessions,
  required Map<String, ExerciseDef> exercises,
  required Map<String, MuscleLandmark> landmarks,
  required String unit,
  Map<String, ExercisePref> exercisePrefs = const {},
  List<WorkoutBlock> sessionBlocks = const [],
  List<WorkoutBlock> priorBlocks = const [],
}) {
  final completed = sessionSets.where((s) => s.isComplete == 1).toList();
  final sessionDate = _parseIsoDate(session.date) ?? DateTime.now();

  // Duration (clamped to 1..360 min)
  int? durationMinutes;
  final started = _parseIsoDate(session.startedAt);
  final ended = _parseIsoDate(session.completedAt);
  if (started != null && ended != null) {
    final mins = ended.difference(started).inMinutes;
    if (mins >= 0) {
      durationMinutes = mins.clamp(1, 360);
    }
  }

  // Completed sets, effective sets, reps, tonnage, and per-exercise accumulators
  var totalReps = 0;
  var effectiveSets = 0.0;
  var totalTonnageDisplay = 0.0;
  final prItems = <ReplayPrItem>[];
  final byEx = <String, List<LoggedSet>>{};
  final sessionPrimaryMuscles = <String>{};

  for (final s in completed) {
    final ex = exercises[s.exerciseId];
    final pref = exercisePrefs[s.exerciseId];
    final mult = WorkoutLogic.volumeLoadMultiplier(
      ex,
      countBothOverride: pref?.countBoth,
    );
    final header = WorkoutLogic.weightHeaderLabel(
      ex,
      unit,
      countBothOverride: pref?.countBoth,
    );
    final wtDisp = WorkoutLogic.kgToDisplay(s.weightKg, unit);
    final reps = s.reps ?? 0;

    totalReps += reps;
    totalTonnageDisplay += wtDisp * reps * mult;
    effectiveSets += WorkoutLogic.effectiveSetWeight(
      s.setType,
      s.rir,
      hasParent: s.parentSetId != null,
    );

    byEx.putIfAbsent(s.exerciseId, () => []).add(s);
    if (ex != null) {
      sessionPrimaryMuscles.addAll(ex.primaryMuscles);
    }

    if (s.isPr == 1) {
      final est1RmKg = WorkoutLogic.estimate1RmKg(s.weightKg ?? 0.0, reps, rir: s.rir);
      prItems.add(
        ReplayPrItem(
          exerciseName: ex?.name ?? s.exerciseId,
          weightDisplay: wtDisp,
          reps: reps,
          estimated1RmDisplay: WorkoutLogic.kgToDisplay(est1RmKg, unit),
          unit: unit,
          headerLabel: header,
        ),
      );
    }
  }

  // Top 4 exercises by tonnage (tie-break by completed sets)
  final topExercises = <ReplayTopExercise>[];
  for (final entry in byEx.entries) {
    final ex = exercises[entry.key];
    final pref = exercisePrefs[entry.key];
    final mult = WorkoutLogic.volumeLoadMultiplier(
      ex,
      countBothOverride: pref?.countBoth,
    );
    final header = WorkoutLogic.weightHeaderLabel(
      ex,
      unit,
      countBothOverride: pref?.countBoth,
    );
    var exTonnage = 0.0;
    LoggedSet? best;
    var bestScore = -1.0;
    for (final s in entry.value) {
      final wtDisp = WorkoutLogic.kgToDisplay(s.weightKg, unit);
      final reps = s.reps ?? 0;
      exTonnage += wtDisp * reps * mult;
      final score = (s.weightKg ?? 0.0) * math.max(1, reps);
      if (score > bestScore) {
        bestScore = score;
        best = s;
      }
    }
    final bestWt = best != null ? WorkoutLogic.kgToDisplay(best.weightKg, unit) : 0.0;
    final bestReps = best?.reps ?? 0;
    final bestSummary = best != null
        ? (bestWt > 0
            ? '${WorkoutLogic.formatNum(bestWt)} $header × $bestReps'
            : '$bestReps reps')
        : '—';
    topExercises.add(
      ReplayTopExercise(
        exerciseName: ex?.name ?? entry.key,
        completedSets: entry.value.length,
        bestSetSummary: bestSummary,
        tonnageDisplay: exTonnage,
      ),
    );
  }
  topExercises.sort((a, b) {
    final tCmp = b.tonnageDisplay.compareTo(a.tonnageDisplay);
    if (tCmp != 0) return tCmp;
    return b.completedSets.compareTo(a.completedSets);
  });

  // Previous comparable session tonnage (matching title or overlapping primary muscles)
  double? previousSessionTonnageDisplay;
  double? tonnageDeltaPct;
  final priorSetsBySession = <String, List<CompletedSetWithDate>>{};
  for (final e in allCompletedSetsWithDate) {
    if (e.set.sessionId == session.id) continue;
    priorSetsBySession.putIfAbsent(e.set.sessionId, () => []).add(e);
  }
  final priorCompletedSessions = allSessions
      .where((s) => s.id != session.id && s.status == 'completed')
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));

  for (final prev in priorCompletedSessions) {
    final prevSets = priorSetsBySession[prev.id];
    if (prevSets == null || prevSets.isEmpty) continue;
    final sameTitle = prev.title.trim().toLowerCase() == session.title.trim().toLowerCase();
    var sharesMuscle = false;
    if (!sameTitle && sessionPrimaryMuscles.isNotEmpty) {
      for (final ps in prevSets) {
        final pex = exercises[ps.set.exerciseId];
        if (pex != null && pex.primaryMuscles.any(sessionPrimaryMuscles.contains)) {
          sharesMuscle = true;
          break;
        }
      }
    }
    if (sameTitle || sharesMuscle) {
      var prevTon = 0.0;
      for (final ps in prevSets) {
        final pex = exercises[ps.set.exerciseId];
        final pref = exercisePrefs[ps.set.exerciseId];
        final mult = WorkoutLogic.volumeLoadMultiplier(
          pex,
          countBothOverride: pref?.countBoth,
        );
        prevTon += WorkoutLogic.kgToDisplay(ps.set.weightKg, unit) * (ps.set.reps ?? 0) * mult;
      }
      if (prevTon > 0) {
        previousSessionTonnageDisplay = prevTon;
        tonnageDeltaPct = ((totalTonnageDisplay - prevTon) / prevTon) * 100.0;
        break;
      }
    }
  }

  // 7-day rolling muscle volume deltas (primary 1.0x, secondary 0.5x)
  final windowStart = DateTime(sessionDate.year, sessionDate.month, sessionDate.day)
      .subtract(const Duration(days: 6));
  final windowEnd = DateTime(sessionDate.year, sessionDate.month, sessionDate.day);
  final addedByMuscle = <String, double>{};
  final beforeByMuscle = <String, double>{};

  void addSetContribution(LoggedSet s, Map<String, double> target) {
    final ex = exercises[s.exerciseId];
    if (ex == null) return;
    final eff = WorkoutLogic.effectiveSetWeight(
      s.setType,
      s.rir,
      hasParent: s.parentSetId != null,
    );
    if (eff <= 0) return;
    for (final m in ex.primaryMuscles) {
      target[m] = (target[m] ?? 0.0) + eff;
    }
    for (final m in ex.secondaryMuscles) {
      target[m] = (target[m] ?? 0.0) + eff * 0.5;
    }
  }

  for (final s in completed) {
    addSetContribution(s, addedByMuscle);
  }
  for (final e in allCompletedSetsWithDate) {
    if (e.set.sessionId == session.id) continue;
    final dt = _parseIsoDate(e.sessionDate);
    if (dt == null) continue;
    final day = DateTime(dt.year, dt.month, dt.day);
    if (!day.isBefore(windowStart) && !day.isAfter(windowEnd)) {
      addSetContribution(e.set, beforeByMuscle);
    }
  }

  final muscleDeltas = <ReplayMuscleDelta>[];
  for (final entry in addedByMuscle.entries) {
    if (entry.value <= 0) continue;
    final lm = landmarks[entry.key] ?? const MuscleLandmark();
    final before = beforeByMuscle[entry.key] ?? 0.0;
    muscleDeltas.add(
      ReplayMuscleDelta(
        muscle: entry.key,
        addedEffectiveSets: entry.value,
        weeklyTotalBefore: before,
        weeklyTotalAfter: before + entry.value,
        mev: lm.mev,
        mav: lm.mav,
        mrv: lm.mrv,
      ),
    );
  }
  muscleDeltas.sort((a, b) => b.addedEffectiveSets.compareTo(a.addedEffectiveSets));

  // Weekly completed count (last 7 days including this session)
  final completedDates = <String>{session.date};
  var weeklyCompletedCount = 1;
  final completedWeeks = <String>{_isoWeekKey(sessionDate)};
  for (final s in allSessions) {
    if (s.id == session.id || s.status != 'completed') continue;
    final dt = _parseIsoDate(s.date);
    if (dt == null) continue;
    completedDates.add(s.date);
    completedWeeks.add(_isoWeekKey(dt));
    final day = DateTime(dt.year, dt.month, dt.day);
    if (!day.isBefore(windowStart) && !day.isAfter(windowEnd)) {
      weeklyCompletedCount++;
    }
  }

  // Consecutive ISO weeks with >= 1 completed workout ending at sessionDate's week
  var streak = 0;
  var cursor = DateTime(sessionDate.year, sessionDate.month, sessionDate.day);
  while (completedWeeks.contains(_isoWeekKey(cursor))) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 7));
  }

  // Conditioning / Benchmark block replays (#284)
  final conditioningBlocks = <ConditioningBlockReplay>[];
  const condTypes = {'amrap', 'emom', 'for_time', 'rft', 'tabata'};
  for (final blk in sessionBlocks) {
    final type = blk.blockType.toLowerCase();
    if (!condTypes.contains(type)) continue;
    final title = blk.title?.trim().isNotEmpty == true
        ? blk.title!.trim()
        : type.toUpperCase().replaceAll('_', ' ');
    final key = '$type::${title.toLowerCase()}';

    String scoreDisplay;
    if (type == 'emom') {
      final splits = EmomSplitSummary.parseFromNotes(blk.notes);
      final emomSummary = EmomSplitSummary.fromSplits(splits);
      scoreDisplay = emomSummary?.formattedReplayScore ??
          (blk.durationSec != null && blk.durationSec! > 0
              ? WorkoutLogic.formatClock(blk.durationSec!)
              : 'Completed');
    } else if (type == 'amrap') {
      final r = blk.roundsCompleted ?? 0;
      final er = blk.extraReps ?? 0;
      scoreDisplay = er > 0 ? '$r rds + $er reps' : '$r rds';
    } else if (blk.durationSec != null && blk.durationSec! > 0) {
      scoreDisplay = WorkoutLogic.formatClock(blk.durationSec!);
    } else if (blk.roundsCompleted != null && blk.roundsCompleted! > 0) {
      scoreDisplay = '${blk.roundsCompleted} rds';
    } else {
      scoreDisplay = 'Completed';
    }

    // Match prior best with same type & title.
    WorkoutBlock? bestPrior;
    for (final p in priorBlocks) {
      if (p.id == blk.id || p.sessionId == session.id) continue;
      final pType = p.blockType.toLowerCase();
      final pTitle = (p.title?.trim().isNotEmpty == true
              ? p.title!.trim()
              : pType.toUpperCase().replaceAll('_', ' '))
          .toLowerCase();
      if ('$pType::$pTitle' != key) continue;
      if (type == 'amrap') {
        final pScore = (p.roundsCompleted ?? 0) * 1000 + (p.extraReps ?? 0);
        final bestScore = bestPrior == null
            ? -1
            : (bestPrior.roundsCompleted ?? 0) * 1000 + (bestPrior.extraReps ?? 0);
        if (pScore > bestScore && pScore > 0) bestPrior = p;
      } else if (type == 'for_time' || type == 'rft') {
        final pDur = p.durationSec ?? 0;
        if (pDur > 0 &&
            (bestPrior == null || pDur < (bestPrior.durationSec ?? 999999))) {
          bestPrior = p;
        }
      }
    }

    String? priorBestDisplay;
    String? deltaLabel;
    bool isBenchmarkPr = false;
    if (bestPrior != null) {
      if (type == 'amrap') {
        final br = bestPrior.roundsCompleted ?? 0;
        final ber = bestPrior.extraReps ?? 0;
        priorBestDisplay = ber > 0 ? '$br rds + $ber reps' : '$br rds';
        final curScore = (blk.roundsCompleted ?? 0) * 1000 + (blk.extraReps ?? 0);
        final prevScore = br * 1000 + ber;
        if (curScore > prevScore) {
          isBenchmarkPr = true;
          final rDiff = (blk.roundsCompleted ?? 0) - br;
          final repDiff = (blk.extraReps ?? 0) - ber;
          deltaLabel = rDiff > 0 ? '+$rDiff rd PR!' : '+$repDiff reps PR!';
        }
      } else if ((type == 'for_time' || type == 'rft') &&
          blk.durationSec != null &&
          blk.durationSec! > 0 &&
          bestPrior.durationSec != null &&
          bestPrior.durationSec! > 0) {
        priorBestDisplay = WorkoutLogic.formatClock(bestPrior.durationSec!);
        final diff = blk.durationSec! - bestPrior.durationSec!;
        if (diff < 0) {
          isBenchmarkPr = true;
          deltaLabel = '−${diff.abs()}s PR!';
        } else if (diff > 0) {
          deltaLabel = '+${diff}s vs PR';
        }
      }
    }

    conditioningBlocks.add(
      ConditioningBlockReplay(
        blockTitle: title,
        blockType: type,
        scoreDisplay: scoreDisplay,
        priorBestDisplay: priorBestDisplay,
        deltaLabel: deltaLabel,
        isBenchmarkPr: isBenchmarkPr,
      ),
    );
  }

  return WorkoutReplayData(
    sessionId: session.id,
    title: session.title,
    date: session.date,
    location: session.location,
    durationMinutes: durationMinutes,
    completedSets: completed.length,
    effectiveSets: effectiveSets,
    totalReps: totalReps,
    totalTonnageDisplay: totalTonnageDisplay,
    previousSessionTonnageDisplay: previousSessionTonnageDisplay,
    tonnageDeltaPct: tonnageDeltaPct,
    unit: unit,
    prs: prItems,
    topExercises: topExercises.take(4).toList(),
    muscleDeltas: muscleDeltas.take(6).toList(),
    conditioningBlocks: conditioningBlocks,
    weeklyCompletedCount: weeklyCompletedCount,
    currentStreakWeeks: streak,
  );
}

String formatReplayMarkdown(WorkoutReplayData data) {
  final buf = StringBuffer();
  buf.writeln('**${data.title}** — ${data.date}');
  if (data.location != null && data.location!.trim().isNotEmpty) {
    buf.writeln('Location: ${data.location!.trim()}');
  }
  buf.writeln();
  final durStr = data.durationMinutes != null ? '${data.durationMinutes} min' : '—';
  final tonStr = '${data.totalTonnageDisplay.round()} ${data.unit}';
  final deltaStr = data.tonnageDeltaPct != null
      ? ' (${data.tonnageDeltaPct! >= 0 ? '+' : ''}${data.tonnageDeltaPct!.round()}% vs last)'
      : '';
  buf.writeln('- Duration: $durStr');
  buf.writeln('- Tonnage: $tonStr$deltaStr');
  buf.writeln('- Effective Sets: ${data.effectiveSets.toStringAsFixed(1)} (${data.completedSets} total, ${data.totalReps} reps)');
  buf.writeln('- PRs Hit: ${data.prs.length}');
  buf.writeln('- Streak: ${data.currentStreakWeeks} wk (${data.weeklyCompletedCount} this week)');

  if (data.prs.isNotEmpty) {
    buf.writeln();
    buf.writeln('**Personal Records**');
    for (final pr in data.prs) {
      buf.writeln(
        '- ${pr.exerciseName}: ${WorkoutLogic.formatNum(pr.weightDisplay)} ${pr.headerLabel} × ${pr.reps}'
        ' (est. 1RM ${WorkoutLogic.formatNum(pr.estimated1RmDisplay)} ${pr.unit})',
      );
    }
  }

  if (data.conditioningBlocks.isNotEmpty) {
    buf.writeln();
    buf.writeln('**Conditioning & Benchmarks**');
    for (final cb in data.conditioningBlocks) {
      final delta = cb.deltaLabel != null ? ' (${cb.deltaLabel})' : '';
      buf.writeln('- ${cb.blockTitle} (${cb.blockType.toUpperCase()}): ${cb.scoreDisplay}$delta');
    }
  }

  if (data.topExercises.isNotEmpty) {
    buf.writeln();
    buf.writeln('**Top Exercises**');
    for (final ex in data.topExercises) {
      buf.writeln('- ${ex.exerciseName}: ${ex.completedSets} sets · best ${ex.bestSetSummary}');
    }
  }

  if (data.muscleDeltas.isNotEmpty) {
    buf.writeln();
    buf.writeln('**Muscles Hit (7-day effective sets)**');
    for (final m in data.muscleDeltas) {
      final label = m.muscle.replaceAll('_', ' ');
      buf.writeln(
        '- $label: +${m.addedEffectiveSets.toStringAsFixed(1)} '
        '(${m.weeklyTotalBefore.toStringAsFixed(1)} → ${m.weeklyTotalAfter.toStringAsFixed(1)})',
      );
    }
  }

  return buf.toString().trimRight();
}

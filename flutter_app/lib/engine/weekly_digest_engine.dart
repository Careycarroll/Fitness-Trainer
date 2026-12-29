import '../data/assets/exercise_def.dart';
import 'workout_logic.dart';

class DigestSessionInput {
  final String id;
  final String dateIso;
  final String title;
  final String status;

  const DigestSessionInput({
    required this.id,
    required this.dateIso,
    required this.title,
    required this.status,
  });
}

class DigestSetInput {
  final String sessionDateIso;
  final String exerciseId;
  final String setType;
  final double? weightKg;
  final int? reps;
  final double? rir;
  final bool isPr;

  const DigestSetInput({
    required this.sessionDateIso,
    required this.exerciseId,
    required this.setType,
    this.weightKg,
    this.reps,
    this.rir,
    this.isPr = false,
  });
}

class DigestMealDayInput {
  final String dateIso;
  final int calories;
  final int proteinG;

  const DigestMealDayInput({
    required this.dateIso,
    required this.calories,
    required this.proteinG,
  });
}

class DigestLandmarkInput {
  final int mev;
  final int mrv;

  const DigestLandmarkInput({required this.mev, required this.mrv});
}

class DigestPrHighlight {
  final String exerciseName;
  final double weightKg;
  final int reps;
  final double estimated1RmKg;

  const DigestPrHighlight({
    required this.exerciseName,
    required this.weightKg,
    required this.reps,
    required this.estimated1RmKg,
  });
}

class DigestMuscleAlert {
  final String muscle;
  final double sets;
  final int mev;
  final int mrv;
  final bool isHigh; // true = >= 90% MRV, false = < MEV

  const DigestMuscleAlert({
    required this.muscle,
    required this.sets,
    required this.mev,
    required this.mrv,
    required this.isHigh,
  });
}

class DigestNutritionSummary {
  final int daysLogged;
  final int avgCalories;
  final int avgProteinG;
  final int? proteinAdherencePct;
  final String? adaptiveTdeeNote;

  const DigestNutritionSummary({
    required this.daysLogged,
    required this.avgCalories,
    required this.avgProteinG,
    this.proteinAdherencePct,
    this.adaptiveTdeeNote,
  });
}

class WeeklyDigest {
  final String weekKey;
  final String startDateIso;
  final String endDateIso;
  final int sessionsCompleted;
  final int sessionsTarget;
  final double totalTonnageKg;
  final double? priorWeekTonnageDeltaPct;
  final int totalWorkingSets;
  final List<DigestPrHighlight> prs;
  final List<DigestMuscleAlert> muscleAlerts;
  final double? avgReadinessScore;
  final DigestNutritionSummary? nutrition;
  final List<String> focusBullets;
  final String? aiNarrative;

  const WeeklyDigest({
    required this.weekKey,
    required this.startDateIso,
    required this.endDateIso,
    required this.sessionsCompleted,
    required this.sessionsTarget,
    required this.totalTonnageKg,
    this.priorWeekTonnageDeltaPct,
    required this.totalWorkingSets,
    this.prs = const [],
    this.muscleAlerts = const [],
    this.avgReadinessScore,
    this.nutrition,
    this.focusBullets = const [],
    this.aiNarrative,
  });

  WeeklyDigest withAiNarrative(String? narrative) => WeeklyDigest(
        weekKey: weekKey,
        startDateIso: startDateIso,
        endDateIso: endDateIso,
        sessionsCompleted: sessionsCompleted,
        sessionsTarget: sessionsTarget,
        totalTonnageKg: totalTonnageKg,
        priorWeekTonnageDeltaPct: priorWeekTonnageDeltaPct,
        totalWorkingSets: totalWorkingSets,
        prs: prs,
        muscleAlerts: muscleAlerts,
        avgReadinessScore: avgReadinessScore,
        nutrition: nutrition,
        focusBullets: focusBullets,
        aiNarrative: narrative,
      );
}

/// 100% deterministic, zero-Flutter Weekly Training & Health Digest engine (`#282`).
abstract final class WeeklyDigestEngine {
  static DateTime mondayOf(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.subtract(Duration(days: normalized.weekday - DateTime.monday));
  }

  static String isoWeekKey(DateTime monday) {
    final thursday = monday.add(const Duration(days: 3));
    final jan4 = DateTime(thursday.year, 1, 4);
    final week1Monday = mondayOf(jan4);
    final weekNum = ((thursday.difference(week1Monday).inDays) ~/ 7) + 1;
    return '${thursday.year}-W${weekNum.toString().padLeft(2, '0')}';
  }

  static String formatIso(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  static WeeklyDigest compute({
    required DateTime weekStart,
    required int sessionsTarget,
    required List<DigestSessionInput> sessions,
    required List<DigestSetInput> sets,
    required Map<String, ExerciseDef> catalog,
    Map<String, DigestLandmarkInput> landmarks = const {},
    Map<String, int> readinessBySessionId = const {},
    List<DigestMealDayInput> mealDays = const [],
    int? targetProteinG,
    String? adaptiveTdeeNote,
    Map<String, bool> countBothOverrides = const {},
  }) {
    final monday = mondayOf(weekStart);
    final sunday = monday.add(const Duration(days: 6));
    final priorMonday = monday.subtract(const Duration(days: 7));
    final priorSunday = monday.subtract(const Duration(days: 1));

    final startIso = formatIso(monday);
    final endIso = formatIso(sunday);
    final priorStartIso = formatIso(priorMonday);
    final priorEndIso = formatIso(priorSunday);

    final weekCompletedSessions = sessions
        .where(
          (s) =>
              s.status == 'completed' &&
              s.dateIso.compareTo(startIso) >= 0 &&
              s.dateIso.compareTo(endIso) <= 0,
        )
        .toList();

    double weekTonnage = 0.0;
    double priorTonnage = 0.0;
    int workingSets = 0;
    final prs = <DigestPrHighlight>[];
    final muscleSets = <String, double>{};

    for (final s in sets) {
      if (s.setType == 'warmup') continue;
      final inWeek = s.sessionDateIso.compareTo(startIso) >= 0 &&
          s.sessionDateIso.compareTo(endIso) <= 0;
      final inPrior = s.sessionDateIso.compareTo(priorStartIso) >= 0 &&
          s.sessionDateIso.compareTo(priorEndIso) <= 0;
      if (!inWeek && !inPrior) continue;

      final ex = catalog[s.exerciseId];
      final mult = WorkoutLogic.volumeLoadMultiplier(
        ex,
        countBothOverride: countBothOverrides[s.exerciseId],
      );
      final w = s.weightKg ?? 0.0;
      final r = s.reps ?? 0;
      final setTonnage = (w > 0 && r > 0) ? w * r * mult : 0.0;

      if (inPrior) {
        priorTonnage += setTonnage;
        continue;
      }

      workingSets++;
      weekTonnage += setTonnage;

      if (s.isPr && w > 0 && r > 0) {
        prs.add(
          DigestPrHighlight(
            exerciseName: ex?.name ?? s.exerciseId,
            weightKg: w,
            reps: r,
            estimated1RmKg: WorkoutLogic.estimate1RmKg(w, r, rir: s.rir),
          ),
        );
      }

      if (ex != null) {
        for (final m in ex.primaryMuscles) {
          muscleSets[m] = (muscleSets[m] ?? 0.0) + 1.0;
        }
        for (final m in ex.secondaryMuscles) {
          muscleSets[m] = (muscleSets[m] ?? 0.0) + 0.5;
        }
      }
    }

    prs.sort((a, b) => b.estimated1RmKg.compareTo(a.estimated1RmKg));

    final double? deltaPct = priorTonnage > 0
        ? ((weekTonnage - priorTonnage) / priorTonnage) * 100.0
        : null;

    // Muscle volume alerts
    final alerts = <DigestMuscleAlert>[];
    final musclesToCheck = <String>{...muscleSets.keys, ...landmarks.keys};
    for (final m in musclesToCheck) {
      final lm = landmarks[m] ?? const DigestLandmarkInput(mev: 8, mrv: 20);
      final vol = muscleSets[m] ?? 0.0;
      if (lm.mrv > 0 && vol >= lm.mrv * 0.9) {
        alerts.add(
          DigestMuscleAlert(
            muscle: m,
            sets: vol,
            mev: lm.mev,
            mrv: lm.mrv,
            isHigh: true,
          ),
        );
      } else if (weekCompletedSessions.length >= sessionsTarget &&
          sessionsTarget > 0 &&
          vol > 0 &&
          vol < lm.mev) {
        alerts.add(
          DigestMuscleAlert(
            muscle: m,
            sets: vol,
            mev: lm.mev,
            mrv: lm.mrv,
            isHigh: false,
          ),
        );
      }
    }
    alerts.sort((a, b) {
      if (a.isHigh != b.isHigh) return a.isHigh ? -1 : 1;
      return b.sets.compareTo(a.sets);
    });

    // Readiness average
    final readinessScores = <int>[];
    for (final sess in weekCompletedSessions) {
      final sc = readinessBySessionId[sess.id];
      if (sc != null) readinessScores.add(sc);
    }
    final double? avgReadiness = readinessScores.isEmpty
        ? null
        : readinessScores.reduce((a, b) => a + b) / readinessScores.length;

    // Nutrition summary
    final weekMeals = mealDays
        .where(
          (m) =>
              m.dateIso.compareTo(startIso) >= 0 &&
              m.dateIso.compareTo(endIso) <= 0 &&
              m.calories > 0,
        )
        .toList();
    DigestNutritionSummary? nutrition;
    if (weekMeals.isNotEmpty) {
      final avgCal = (weekMeals.fold<int>(0, (s, m) => s + m.calories) /
              weekMeals.length)
          .round();
      final avgPro = (weekMeals.fold<int>(0, (s, m) => s + m.proteinG) /
              weekMeals.length)
          .round();
      final adh = (targetProteinG != null && targetProteinG > 0)
          ? ((avgPro / targetProteinG) * 100.0).round().clamp(0, 150)
          : null;
      nutrition = DigestNutritionSummary(
        daysLogged: weekMeals.length,
        avgCalories: avgCal,
        avgProteinG: avgPro,
        proteinAdherencePct: adh,
        adaptiveTdeeNote: adaptiveTdeeNote,
      );
    }

    // Deterministic focus bullets (1–3 actionable takeaways)
    final bullets = <String>[];
    if (deltaPct != null) {
      final sign = deltaPct >= 0 ? '+' : '';
      if (deltaPct >= 15) {
        bullets.add(
          'Tonnage jumped $sign${deltaPct.round()}% vs last week — monitor recovery and hold RIR 1–2 early next week.',
        );
      } else if (deltaPct <= -20) {
        bullets.add(
          'Volume dropped ${deltaPct.round()}% vs last week — great time to push consistent sessions back toward $sessionsTarget/wk.',
        );
      } else {
        bullets.add(
          'Steady volume ($sign${deltaPct.round()}% vs last week) across ${weekCompletedSessions.length}/$sessionsTarget workouts.',
        );
      }
    } else if (weekCompletedSessions.isNotEmpty) {
      bullets.add(
        'Logged ${weekCompletedSessions.length}/$sessionsTarget target sessions and $workingSets working sets.',
      );
    }

    final highAlert = alerts.where((a) => a.isHigh).firstOrNull;
    if (highAlert != null) {
      bullets.add(
        '${_titleCase(highAlert.muscle)} hit ${highAlert.sets.toStringAsFixed(1)}/${highAlert.mrv} MRV sets — consider slightly lower volume next week.',
      );
    } else if (prs.isNotEmpty) {
      bullets.add(
        'Hit ${prs.length} PR${prs.length == 1 ? '' : 's'}, led by ${prs.first.exerciseName}.',
      );
    }

    if (nutrition != null && targetProteinG != null && targetProteinG > 0) {
      bullets.add(
        'Protein averaged ${nutrition.avgProteinG}g/${targetProteinG}g across ${nutrition.daysLogged} logged day${nutrition.daysLogged == 1 ? '' : 's'}.',
      );
    } else if (avgReadiness != null && avgReadiness < 50) {
      bullets.add(
        'Average readiness dipped to ${avgReadiness.round()}/100 — prioritize sleep and lighter accessories.',
      );
    }

    return WeeklyDigest(
      weekKey: isoWeekKey(monday),
      startDateIso: startIso,
      endDateIso: endIso,
      sessionsCompleted: weekCompletedSessions.length,
      sessionsTarget: sessionsTarget,
      totalTonnageKg: weekTonnage,
      priorWeekTonnageDeltaPct: deltaPct,
      totalWorkingSets: workingSets,
      prs: prs.take(6).toList(),
      muscleAlerts: alerts.take(6).toList(),
      avgReadinessScore: avgReadiness,
      nutrition: nutrition,
      focusBullets: bullets.take(3).toList(),
    );
  }

  static String _titleCase(String s) => s
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

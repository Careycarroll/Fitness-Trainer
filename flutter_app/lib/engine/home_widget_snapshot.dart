import 'dart:convert';
import 'dart:math' as math;

import '../data/assets/exercise_def.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import 'coaching_engine.dart';
import 'engine_models.dart';
import 'progression_engine.dart';
import 'workout_logic.dart';

/// Resolved palette hex colors (`#AARRGGBB`) pushed to native Android widgets
/// so they mirror the active Fitness Trainer theme.
class HomeWidgetThemeColors {
  final String bg;
  final String surface;
  final String surfaceVariant;
  final String outline;
  final String onSurface;
  final String onSurfaceVariant;
  final String accent;
  final String onAccent;
  final bool isDark;

  const HomeWidgetThemeColors({
    required this.bg,
    required this.surface,
    required this.surfaceVariant,
    required this.outline,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.accent,
    required this.onAccent,
    required this.isDark,
  });

  Map<String, dynamic> toJson() => {
        'bg': bg,
        'surface': surface,
        'surfaceVariant': surfaceVariant,
        'outline': outline,
        'onSurface': onSurface,
        'onSurfaceVariant': onSurfaceVariant,
        'accent': accent,
        'onAccent': onAccent,
        'isDark': isDark,
      };
}

class WidgetWorkoutEntry {
  final String id;
  final String isoDate;
  final String title;
  final String status; // 'in_progress' | 'planned' | 'completed'
  final int completedSets;
  final int totalSets;
  final int exerciseCount;
  final int estMinutes;
  final List<String> exerciseNames;

  const WidgetWorkoutEntry({
    required this.id,
    required this.isoDate,
    required this.title,
    required this.status,
    this.completedSets = 0,
    this.totalSets = 0,
    this.exerciseCount = 0,
    this.estMinutes = 0,
    this.exerciseNames = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'isoDate': isoDate,
        'title': title,
        'status': status,
        'completedSets': completedSets,
        'totalSets': totalSets,
        'exerciseCount': exerciseCount,
        'estMinutes': estMinutes,
        'exerciseNames': exerciseNames,
      };
}

class WidgetWeeklyProgress {
  final String weekStartIso;
  final int completed;
  final int target;
  final int streak;
  final int adherentLast8;

  /// 7 entries (Mon..Sun): 0 = empty/rest, 1 = planned, 2 = completed.
  final List<int> dayStates;

  /// 8 entries oldest..newest indicating adherent weeks.
  final List<bool> last8Weeks;

  const WidgetWeeklyProgress({
    required this.weekStartIso,
    required this.completed,
    required this.target,
    required this.streak,
    required this.adherentLast8,
    required this.dayStates,
    required this.last8Weeks,
  });

  Map<String, dynamic> toJson() => {
        'weekStartIso': weekStartIso,
        'completed': completed,
        'target': target,
        'streak': streak,
        'adherentLast8': adherentLast8,
        'dayStates': dayStates,
        'last8Weeks': last8Weeks,
      };
}

class WidgetMacrosSummary {
  final String isoDate;
  final int calories;
  final int targetCalories;
  final int proteinG;
  final int targetProteinG;
  final int carbsG;
  final int targetCarbsG;
  final int fatG;
  final int targetFatG;
  final bool isTrainingDay;

  const WidgetMacrosSummary({
    required this.isoDate,
    required this.calories,
    required this.targetCalories,
    required this.proteinG,
    required this.targetProteinG,
    required this.carbsG,
    required this.targetCarbsG,
    required this.fatG,
    required this.targetFatG,
    required this.isTrainingDay,
  });

  Map<String, dynamic> toJson() => {
        'isoDate': isoDate,
        'calories': calories,
        'targetCalories': targetCalories,
        'proteinG': proteinG,
        'targetProteinG': targetProteinG,
        'carbsG': carbsG,
        'targetCarbsG': targetCarbsG,
        'fatG': fatG,
        'targetFatG': targetFatG,
        'isTrainingDay': isTrainingDay,
      };
}

class WidgetMuscleLandmark {
  final String muscle;
  final String label;
  final double sets;
  final int mev;
  final int mav;
  final int mrv;

  const WidgetMuscleLandmark({
    required this.muscle,
    required this.label,
    required this.sets,
    required this.mev,
    required this.mav,
    required this.mrv,
  });

  double get mrvRatio => mrv > 0 ? sets / mrv : 0.0;

  Map<String, dynamic> toJson() => {
        'muscle': muscle,
        'label': label,
        'sets': double.parse(sets.toStringAsFixed(1)),
        'mev': mev,
        'mav': mav,
        'mrv': mrv,
      };
}

class WidgetVolumeSummary {
  /// 'none' | 'advisory' | 'recommended'
  final String deloadSeverity;
  final String? deloadReason;
  final List<WidgetMuscleLandmark> muscles;

  /// Rolling 7-day per-day muscle set buckets so Android can drop aged-out
  /// days natively at midnight without waking Flutter.
  final Map<String, Map<String, double>> dailyMuscleSets;

  /// Landmark definitions keyed by muscle id for native midnight recomputation.
  final Map<String, Map<String, dynamic>> landmarks;

  const WidgetVolumeSummary({
    required this.deloadSeverity,
    this.deloadReason,
    required this.muscles,
    required this.dailyMuscleSets,
    required this.landmarks,
  });

  Map<String, dynamic> toJson() => {
        'deloadSeverity': deloadSeverity,
        'deloadReason': deloadReason,
        'muscles': muscles.map((m) => m.toJson()).toList(),
        'dailyMuscleSets': dailyMuscleSets.map(
          (date, mMap) => MapEntry(
            date,
            mMap.map(
              (k, v) => MapEntry(k, double.parse(v.toStringAsFixed(1))),
            ),
          ),
        ),
        'landmarks': landmarks,
      };
}

class WidgetBodyweightSummary {
  final String unit;
  final double? latestWeight;
  final String? latestDateIso;
  final double? sevenDayAvg;
  final double? sevenDayDelta;

  /// Up to 14 chronological weight points (oldest -> newest) in display unit.
  final List<double> recentPoints;

  const WidgetBodyweightSummary({
    required this.unit,
    this.latestWeight,
    this.latestDateIso,
    this.sevenDayAvg,
    this.sevenDayDelta,
    required this.recentPoints,
  });

  Map<String, dynamic> toJson() => {
        'unit': unit,
        'latestWeight': latestWeight != null
            ? double.parse(latestWeight!.toStringAsFixed(1))
            : null,
        'latestDateIso': latestDateIso,
        'sevenDayAvg': sevenDayAvg != null
            ? double.parse(sevenDayAvg!.toStringAsFixed(1))
            : null,
        'sevenDayDelta': sevenDayDelta != null
            ? double.parse(sevenDayDelta!.toStringAsFixed(1))
            : null,
        'recentPoints': recentPoints
            .map((v) => double.parse(v.toStringAsFixed(1)))
            .toList(),
      };
}

/// Complete, self-contained snapshot serialized to Android SharedPreferences
/// (`ft_home_widget_v1`) to drive all 5 home-screen widgets offline.
class HomeWidgetSnapshot {
  static const int schemaVersion = 1;

  final String generatedForIsoDate;
  final int generatedAtEpochMs;
  final bool redactSensitive;
  final HomeWidgetThemeColors theme;
  final WidgetWorkoutEntry? inProgressSession;

  /// Next 7 days of sessions (`today`..`today + 6`) for native midnight rollover.
  final List<WidgetWorkoutEntry> weekSessions;
  final WidgetWeeklyProgress weeklyProgress;
  final WidgetMacrosSummary todayMacros;
  final WidgetVolumeSummary volumeSummary;
  final WidgetBodyweightSummary bodyweight;

  const HomeWidgetSnapshot({
    required this.generatedForIsoDate,
    required this.generatedAtEpochMs,
    this.redactSensitive = false,
    required this.theme,
    this.inProgressSession,
    required this.weekSessions,
    required this.weeklyProgress,
    required this.todayMacros,
    required this.volumeSummary,
    required this.bodyweight,
  });

  Map<String, dynamic> toJson() => {
        'version': schemaVersion,
        'generatedForIsoDate': generatedForIsoDate,
        'generatedAtEpochMs': generatedAtEpochMs,
        'redactSensitive': redactSensitive,
        'theme': theme.toJson(),
        'inProgressSession': inProgressSession?.toJson(),
        'weekSessions': weekSessions.map((s) => s.toJson()).toList(),
        'weeklyProgress': weeklyProgress.toJson(),
        'todayMacros': todayMacros.toJson(),
        'volumeSummary': volumeSummary.toJson(),
        'bodyweight': bodyweight.toJson(),
      };

  String toJsonString() => jsonEncode(toJson());

  static String isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime mondayOf(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  static String formatMuscleLabel(String raw) {
    if (raw.isEmpty) return raw;
    return raw
        .split(RegExp(r'[_-]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => '${p[0].toUpperCase()}${p.substring(1)}')
        .join(' ');
  }

  /// Pure-Dart deterministic builder from live app data.
  static HomeWidgetSnapshot build({
    required DateTime now,
    required HomeWidgetThemeColors theme,
    required List<WorkoutSession> sessions,
    required ConsistencySummary consistency,
    required List<MealLog> todayMeals,
    required ({int cal, int p, int c, int f}) macroTargets,
    required List<CompletedSetWithDate> recentCompletedSets,
    required Map<String, ExerciseDef> exercises,
    required Map<String, VolumeLandmarkDef> landmarks,
    required ReactiveDeloadAssessment deloadAssessment,
    required List<BodyMetric> bodyMetrics,
    required String weightUnit,
    WorkoutSession? inProgressSession,
    int inProgressCompletedSets = 0,
    int inProgressTotalSets = 0,
    Map<String, List<String>> sessionExerciseNames = const {},
    bool redactSensitive = false,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final todayIso = isoDate(today);
    final endWindowIso = isoDate(today.add(const Duration(days: 6)));
    final monday = mondayOf(today);
    final weekStartIso = isoDate(monday);

    // 1. In-progress session
    final activeNames = inProgressSession != null
        ? (sessionExerciseNames[inProgressSession.id] ?? const <String>[])
        : const <String>[];
    final activeEntry = inProgressSession != null
        ? WidgetWorkoutEntry(
            id: inProgressSession.id,
            isoDate: inProgressSession.date,
            title: inProgressSession.title,
            status: 'in_progress',
            completedSets: inProgressCompletedSets,
            totalSets: inProgressTotalSets,
            exerciseCount: activeNames.length,
            exerciseNames: activeNames,
          )
        : null;

    // 2. Upcoming 7-day sessions (today..today+6)
    final upcoming = sessions
        .where(
          (s) =>
              s.date.compareTo(todayIso) >= 0 &&
              s.date.compareTo(endWindowIso) <= 0,
        )
        .toList()
      ..sort((a, b) {
        final cmp = a.date.compareTo(b.date);
        if (cmp != 0) return cmp;
        return _statusRank(a.status).compareTo(_statusRank(b.status));
      });

    final weekEntries = upcoming.map((s) {
      final names = sessionExerciseNames[s.id] ?? const <String>[];
      return WidgetWorkoutEntry(
        id: s.id,
        isoDate: s.date,
        title: s.title,
        status: s.status,
        exerciseCount: names.length,
        exerciseNames: names,
      );
    }).toList();

    // 3. Mon..Sun current-week day states (0=empty, 1=planned, 2=completed)
    final dayStates = List<int>.filled(7, 0);
    for (var i = 0; i < 7; i++) {
      final dIso = isoDate(monday.add(Duration(days: i)));
      final onDay = sessions.where((s) => s.date == dIso);
      if (onDay.any((s) => s.status == 'completed')) {
        dayStates[i] = 2;
      } else if (onDay.any(
        (s) => s.status == 'planned' || s.status == 'in_progress',
      )) {
        dayStates[i] = 1;
      }
    }

    final weeklyProgress = WidgetWeeklyProgress(
      weekStartIso: weekStartIso,
      completed: consistency.thisWeekCompleted,
      target: consistency.weeklyTarget,
      streak: consistency.adherentWeekStreak,
      adherentLast8: consistency.totalAdherentWeeksLast8,
      dayStates: dayStates,
      last8Weeks: consistency.last8Weeks.map((b) => b.isAdherent).toList(),
    );

    // 4. Today's macros
    var cal = 0;
    var p = 0;
    var c = 0;
    var f = 0;
    for (final m in todayMeals) {
      cal += m.calories;
      p += m.proteinG;
      c += m.carbsG;
      f += m.fatG;
    }
    final isTrainingDay = sessions.any((s) => s.date == todayIso);
    final todayMacros = WidgetMacrosSummary(
      isoDate: todayIso,
      calories: cal,
      targetCalories: macroTargets.cal,
      proteinG: p,
      targetProteinG: macroTargets.p,
      carbsG: c,
      targetCarbsG: macroTargets.c,
      fatG: f,
      targetFatG: macroTargets.f,
      isTrainingDay: isTrainingDay,
    );

    // 5. Rolling 7-day muscle volume & MEV-MRV landmarks
    final cutoff = today.subtract(const Duration(days: 6));
    final dailyMuscleSets = <String, Map<String, double>>{};
    final totalMuscleSets = <String, double>{};

    for (final item in recentCompletedSets) {
      final dt = DateTime.tryParse(item.sessionDate);
      if (dt == null) continue;
      final day = DateTime(dt.year, dt.month, dt.day);
      if (day.isBefore(cutoff) || day.isAfter(today)) continue;
      final ex = exercises[item.set.exerciseId];
      if (ex == null) continue;
      final eff = WorkoutLogic.effectiveSetWeight(
        item.set.setType,
        item.set.rir,
        hasParent: item.set.parentSetId != null,
      );
      if (eff <= 0) continue;
      final dayBucket = dailyMuscleSets.putIfAbsent(item.sessionDate, () => {});
      for (final m in ex.primaryMuscles) {
        dayBucket[m] = (dayBucket[m] ?? 0.0) + eff;
        totalMuscleSets[m] = (totalMuscleSets[m] ?? 0.0) + eff;
      }
      for (final m in ex.secondaryMuscles) {
        dayBucket[m] = (dayBucket[m] ?? 0.0) + eff * 0.5;
        totalMuscleSets[m] = (totalMuscleSets[m] ?? 0.0) + eff * 0.5;
      }
    }

    final muscleList = <WidgetMuscleLandmark>[];
    final landmarkJson = <String, Map<String, dynamic>>{};
    final allMuscleKeys = <String>{...totalMuscleSets.keys, ...landmarks.keys};
    for (final m in allMuscleKeys) {
      final lm = landmarks[m];
      final mev = lm?.mev ?? 6;
      final mav = lm?.mav ?? 12;
      final mrv = lm?.mrv ?? 20;
      final sets = totalMuscleSets[m] ?? 0.0;
      final label = formatMuscleLabel(m);
      if (sets > 0 || lm != null) {
        landmarkJson[m] = {
          'label': label,
          'mev': mev,
          'mav': mav,
          'mrv': mrv,
        };
      }
      if (sets > 0) {
        muscleList.add(
          WidgetMuscleLandmark(
            muscle: m,
            label: label,
            sets: sets,
            mev: mev,
            mav: mav,
            mrv: mrv,
          ),
        );
      }
    }

    muscleList.sort((a, b) {
      final rCmp = b.mrvRatio.compareTo(a.mrvRatio);
      if (rCmp != 0) return rCmp;
      return b.sets.compareTo(a.sets);
    });

    final severityStr = switch (deloadAssessment.severity) {
      DeloadSeverity.recommended => 'recommended',
      DeloadSeverity.advisory => 'advisory',
      DeloadSeverity.none => 'none',
    };

    final volumeSummary = WidgetVolumeSummary(
      deloadSeverity: severityStr,
      deloadReason: deloadAssessment.reasons.isNotEmpty
          ? deloadAssessment.reasons.first
          : null,
      muscles: muscleList.take(8).toList(),
      dailyMuscleSets: dailyMuscleSets,
      landmarks: landmarkJson,
    );

    // 6. Bodyweight weigh-in summary
    final sortedWeights = bodyMetrics
        .where((b) => b.weightKg > 0)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    double? latestDisp;
    String? latestDateIso;
    double? sevenDayAvg;
    double? sevenDayDelta;
    final recentPoints = <double>[];

    if (sortedWeights.isNotEmpty) {
      final latest = sortedWeights.last;
      latestDisp = WorkoutLogic.kgToDisplay(latest.weightKg, weightUnit);
      latestDateIso = latest.date;

      final last14 = sortedWeights.length > 14
          ? sortedWeights.sublist(sortedWeights.length - 14)
          : sortedWeights;
      for (final b in last14) {
        recentPoints.add(WorkoutLogic.kgToDisplay(b.weightKg, weightUnit));
      }

      final cutoff7 = today.subtract(const Duration(days: 6));
      final prevCutoff14 = today.subtract(const Duration(days: 13));
      final cur7 = <double>[];
      final prev7 = <double>[];
      for (final b in sortedWeights) {
        final dt = DateTime.tryParse(b.date);
        if (dt == null) continue;
        final d = DateTime(dt.year, dt.month, dt.day);
        final disp = WorkoutLogic.kgToDisplay(b.weightKg, weightUnit);
        if (!d.isBefore(cutoff7) && !d.isAfter(today)) {
          cur7.add(disp);
        } else if (!d.isBefore(prevCutoff14) && d.isBefore(cutoff7)) {
          prev7.add(disp);
        }
      }
      if (cur7.isNotEmpty) {
        sevenDayAvg = cur7.reduce((a, b) => a + b) / cur7.length;
        if (prev7.isNotEmpty) {
          final prevAvg = prev7.reduce((a, b) => a + b) / prev7.length;
          sevenDayDelta = sevenDayAvg - prevAvg;
        } else if (cur7.length >= 2) {
          sevenDayDelta = cur7.last - cur7.first;
        }
      } else {
        // Fallback: average of last up to 7 entries
        final tail = sortedWeights.sublist(math.max(0, sortedWeights.length - 7));
        final vals = tail
            .map((b) => WorkoutLogic.kgToDisplay(b.weightKg, weightUnit))
            .toList();
        sevenDayAvg = vals.reduce((a, b) => a + b) / vals.length;
        if (vals.length >= 2) {
          sevenDayDelta = vals.last - vals.first;
        }
      }
    }

    final bodyweight = WidgetBodyweightSummary(
      unit: weightUnit,
      latestWeight: latestDisp,
      latestDateIso: latestDateIso,
      sevenDayAvg: sevenDayAvg,
      sevenDayDelta: sevenDayDelta,
      recentPoints: recentPoints,
    );

    return HomeWidgetSnapshot(
      generatedForIsoDate: todayIso,
      generatedAtEpochMs: now.millisecondsSinceEpoch,
      redactSensitive: redactSensitive,
      theme: theme,
      inProgressSession: activeEntry,
      weekSessions: weekEntries,
      weeklyProgress: weeklyProgress,
      todayMacros: todayMacros,
      volumeSummary: volumeSummary,
      bodyweight: bodyweight,
    );
  }

  /// Realistic demo snapshot for testing widget layouts on devices with
  /// sparse local data. Does not touch the SQLite database.
  static HomeWidgetSnapshot demoPreview({
    required DateTime now,
    required HomeWidgetThemeColors theme,
    required String weightUnit,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final todayIso = isoDate(today);
    final tomorrowIso = isoDate(today.add(const Duration(days: 1)));
    final plus2Iso = isoDate(today.add(const Duration(days: 2)));
    final weekStartIso = isoDate(mondayOf(today));

    final isKg = weightUnit == 'kg';
    final latestWeight = isKg ? 82.7 : 182.4;
    final avg7 = isKg ? 83.0 : 183.1;
    final delta7 = isKg ? -0.3 : -0.6;
    final points = isKg
        ? const [84.1, 83.9, 83.6, 83.7, 83.4, 83.2, 83.3, 83.0, 82.9, 82.7]
        : const [185.4, 185.0, 184.3, 184.5, 183.9, 183.4, 183.6, 183.0, 182.8, 182.4];

    const demoMuscles = [
      WidgetMuscleLandmark(muscle: 'quads', label: 'Quads', sets: 17, mev: 8, mav: 14, mrv: 16),
      WidgetMuscleLandmark(muscle: 'chest', label: 'Chest', sets: 14, mev: 8, mav: 14, mrv: 20),
      WidgetMuscleLandmark(muscle: 'back', label: 'Back', sets: 12, mev: 10, mav: 16, mrv: 22),
      WidgetMuscleLandmark(muscle: 'side_delts', label: 'Side Delts', sets: 10, mev: 8, mav: 14, mrv: 20),
      WidgetMuscleLandmark(muscle: 'hamstrings', label: 'Hamstrings', sets: 6, mev: 6, mav: 12, mrv: 16),
      WidgetMuscleLandmark(muscle: 'biceps', label: 'Biceps', sets: 4, mev: 6, mav: 12, mrv: 18),
    ];

    return HomeWidgetSnapshot(
      generatedForIsoDate: todayIso,
      generatedAtEpochMs: now.millisecondsSinceEpoch,
      theme: theme,
      weekSessions: [
        WidgetWorkoutEntry(
          id: 'demo_today',
          isoDate: todayIso,
          title: 'Upper Strength A',
          status: 'planned',
          exerciseCount: 5,
          estMinutes: 55,
          exerciseNames: const [
            'Barbell Bench Press',
            'Weighted Pull-Up',
            'Incline Dumbbell Press',
            'Seated Cable Row',
            'Lateral Raise',
          ],
        ),
        WidgetWorkoutEntry(
          id: 'demo_tomorrow',
          isoDate: tomorrowIso,
          title: 'Lower Hypertrophy',
          status: 'planned',
          exerciseCount: 5,
          estMinutes: 60,
          exerciseNames: const [
            'Back Squat',
            'Romanian Deadlift',
            'Bulgarian Split Squat',
            'Seated Leg Curl',
            'Standing Calf Raise',
          ],
        ),
        WidgetWorkoutEntry(
          id: 'demo_plus2',
          isoDate: plus2Iso,
          title: 'Upper Volume B',
          status: 'planned',
          exerciseCount: 5,
          estMinutes: 50,
        ),
      ],
      weeklyProgress: WidgetWeeklyProgress(
        weekStartIso: weekStartIso,
        completed: 3,
        target: 4,
        streak: 5,
        adherentLast8: 7,
        dayStates: const [2, 0, 2, 2, 0, 1, 0],
        last8Weeks: const [true, true, false, true, true, true, true, true],
      ),
      todayMacros: WidgetMacrosSummary(
        isoDate: todayIso,
        calories: 1840,
        targetCalories: 2400,
        proteinG: 148,
        targetProteinG: 180,
        carbsG: 192,
        targetCarbsG: 250,
        fatG: 52,
        targetFatG: 70,
        isTrainingDay: true,
      ),
      volumeSummary: WidgetVolumeSummary(
        deloadSeverity: 'advisory',
        deloadReason: 'Quads at MRV',
        muscles: demoMuscles,
        dailyMuscleSets: {
          todayIso: {
            for (final m in demoMuscles) m.muscle: m.sets,
          },
        },
        landmarks: {
          for (final m in demoMuscles)
            m.muscle: {
              'label': m.label,
              'mev': m.mev,
              'mav': m.mav,
              'mrv': m.mrv,
            },
        },
      ),
      bodyweight: WidgetBodyweightSummary(
        unit: weightUnit,
        latestWeight: latestWeight,
        latestDateIso: todayIso,
        sevenDayAvg: avg7,
        sevenDayDelta: delta7,
        recentPoints: points,
      ),
    );
  }

  static int _statusRank(String status) => switch (status) {
        'in_progress' => 0,
        'planned' => 1,
        'completed' => 2,
        _ => 3,
      };
}

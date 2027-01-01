import 'dart:convert';

import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/data_repository.dart';
import 'package:fitness_trainer/engine/coaching_engine.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/engine/home_widget_snapshot.dart';
import 'package:fitness_trainer/engine/progression_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const _defaultTheme = HomeWidgetThemeColors(
  bg: '#FF12161C',
  surface: '#FF1E2632',
  surfaceVariant: '#FF273140',
  outline: '#FF364354',
  onSurface: '#FFE6EDF3',
  onSurfaceVariant: '#FF9AA7B4',
  accent: '#FF4C9AFF',
  onAccent: '#FF12161C',
  isDark: true,
);

WorkoutSession _sess(String id, String date, String title, String status) =>
    WorkoutSession(
      id: id,
      date: date,
      title: title,
      source: 'plan',
      status: status,
      notes: '',
      updatedAt: '',
    );

ExerciseDef _ex(
  String id,
  List<String> primary, {
  List<String> secondary = const [],
}) =>
    ExerciseDef(
      id: id,
      name: id,
      primaryMuscles: primary,
      secondaryMuscles: secondary,
      equipment: const ['barbell'],
      pattern: 'push',
    );

LoggedSet _set(String id, String sessionId, String exId) => LoggedSet(
      id: id,
      sessionId: sessionId,
      blockId: 'blk_1',
      exerciseId: exId,
      orderIndex: 0,
      setType: 'working',
      weightKg: 80.0,
      reps: 8,
      rir: 2.0,
      isComplete: 1,
      isPr: 0,
      updatedAt: '',
    );

void main() {
  group('HomeWidgetSnapshot.build', () {
    test('builds full JSON snapshot across all 5 widgets', () {
      final now = DateTime(2026, 12, 31, 9, 30); // Thursday
      final sessions = [
        _sess('s_mon', '2026-12-28', 'Upper A', 'completed'),
        _sess('s_wed', '2026-12-30', 'Lower A', 'completed'),
        _sess('s_thu_done', '2026-12-31', 'Morning Mobility', 'completed'),
        _sess('s_thu_plan', '2026-12-31', 'Upper B', 'planned'),
        _sess('s_fri', '2027-01-01', 'Lower B', 'planned'),
      ];
      final consistency = CoachingEngine.computeWeeklyConsistency(
        sessions,
        weeklyTarget: 4,
        now: now,
      );
      final meals = [
        const MealLog(
          id: 'm1',
          date: '2026-12-31',
          name: 'Eggs & Oats',
          mealSlot: 'breakfast',
          calories: 650,
          proteinG: 45,
          carbsG: 65,
          fatG: 20,
          updatedAt: '',
        ),
        const MealLog(
          id: 'm2',
          date: '2026-12-31',
          name: 'Chicken Bowl',
          mealSlot: 'lunch',
          calories: 820,
          proteinG: 72,
          carbsG: 80,
          fatG: 18,
          updatedAt: '',
        ),
      ];
      final catalog = {
        'bench': _ex('bench', const ['chest'], secondary: const ['triceps']),
        'squat': _ex('squat', const ['quads']),
      };
      final completedSets = [
        for (var i = 0; i < 12; i++)
          CompletedSetWithDate(
            set: _set('st_c_$i', 's_mon', 'bench'),
            sessionDate: '2026-12-28',
            sessionTitle: 'Upper A',
          ),
        for (var i = 0; i < 18; i++)
          CompletedSetWithDate(
            set: _set('st_q_$i', 's_wed', 'squat'),
            sessionDate: '2026-12-30',
            sessionTitle: 'Lower A',
          ),
      ];
      final landmarks = {
        'chest': const VolumeLandmarkDef(mv: 4, mev: 8, mav: 14, mrv: 20),
        'quads': const VolumeLandmarkDef(mv: 6, mev: 8, mav: 14, mrv: 16),
        'triceps': const VolumeLandmarkDef(mv: 2, mev: 6, mav: 12, mrv: 18),
      };
      final bodyMetrics = [
        const BodyMetric(id: 'bw1', date: '2026-12-20', weightKg: 84.0, updatedAt: ''),
        const BodyMetric(id: 'bw2', date: '2026-12-26', weightKg: 83.5, updatedAt: ''),
        const BodyMetric(id: 'bw3', date: '2026-12-31', weightKg: 83.0, updatedAt: ''),
      ];

      final snap = HomeWidgetSnapshot.build(
        now: now,
        theme: _defaultTheme,
        sessions: sessions,
        consistency: consistency,
        todayMeals: meals,
        macroTargets: (cal: 2400, p: 180, c: 250, f: 70),
        recentCompletedSets: completedSets,
        exercises: catalog,
        landmarks: landmarks,
        deloadAssessment: const ReactiveDeloadAssessment(
          severity: DeloadSeverity.advisory,
          reasons: ['1 muscle over MRV'],
          overMrvMuscles: ['quads'],
        ),
        bodyMetrics: bodyMetrics,
        weightUnit: 'lb',
        inProgressSession: sessions[3],
        inProgressCompletedSets: 5,
        inProgressTotalSets: 16,
        sessionExerciseNames: const {
          's_thu_plan': ['Bench Press', 'Barbell Row', 'Overhead Press'],
        },
      );

      final decoded = jsonDecode(snap.toJsonString()) as Map<String, dynamic>;
      expect(decoded['version'], 1);
      expect(decoded['generatedForIsoDate'], '2026-12-31');

      // In progress session
      final active = decoded['inProgressSession'] as Map<String, dynamic>;
      expect(active['title'], 'Upper B');
      expect(active['completedSets'], 5);
      expect(active['totalSets'], 16);
      expect(active['exerciseNames'], ['Bench Press', 'Barbell Row', 'Overhead Press']);

      // Same-day session priority: planned ranks before completed
      final weekSessions = decoded['weekSessions'] as List<dynamic>;
      expect(weekSessions.length, 3);
      expect((weekSessions.first as Map)['id'], 's_thu_plan');

      // Mon..Sun day states: Mon=2, Tue=0, Wed=2, Thu=2, Fri=1, Sat=0, Sun=0
      final weekly = decoded['weeklyProgress'] as Map<String, dynamic>;
      expect(weekly['weekStartIso'], '2026-12-28');
      expect(weekly['dayStates'], [2, 0, 2, 2, 1, 0, 0]);

      // Macros summed
      final macros = decoded['todayMacros'] as Map<String, dynamic>;
      expect(macros['calories'], 1470);
      expect(macros['proteinG'], 117);
      expect(macros['isTrainingDay'], isTrue);

      // Volume sorted by % of MRV: quads (18/16 = 1.125) > chest (12/20 = 0.6) > triceps (6/18 = 0.33)
      final volume = decoded['volumeSummary'] as Map<String, dynamic>;
      expect(volume['deloadSeverity'], 'advisory');
      final muscles = volume['muscles'] as List<dynamic>;
      expect((muscles.first as Map)['muscle'], 'quads');
      expect((muscles.first as Map)['sets'], 18.0);
      expect((muscles[1] as Map)['muscle'], 'chest');
      expect((muscles[2] as Map)['muscle'], 'triceps');
      expect((muscles[2] as Map)['sets'], 6.0);

      // Bodyweight in lb
      final bw = decoded['bodyweight'] as Map<String, dynamic>;
      expect(bw['unit'], 'lb');
      expect(bw['latestDateIso'], '2026-12-31');
      expect((bw['latestWeight'] as num).toDouble(), closeTo(183.0, 0.2));
      expect((bw['recentPoints'] as List).length, 3);
      expect((bw['sevenDayDelta'] as num).toDouble(), lessThan(0));
    });

    test('handles empty state cleanly without crashing', () {
      final now = DateTime(2026, 12, 31, 8, 0);
      final snap = HomeWidgetSnapshot.build(
        now: now,
        theme: _defaultTheme,
        sessions: const [],
        consistency: CoachingEngine.computeWeeklyConsistency(
          const [],
          weeklyTarget: 4,
          now: now,
        ),
        todayMeals: const [],
        macroTargets: (cal: 2200, p: 160, c: 220, f: 65),
        recentCompletedSets: const [],
        exercises: const {},
        landmarks: const {},
        deloadAssessment:
            const ReactiveDeloadAssessment(severity: DeloadSeverity.none),
        bodyMetrics: const [],
        weightUnit: 'kg',
      );

      final decoded = jsonDecode(snap.toJsonString()) as Map<String, dynamic>;
      expect(decoded['inProgressSession'], isNull);
      expect(decoded['weekSessions'], isEmpty);
      expect((decoded['todayMacros'] as Map)['calories'], 0);
      expect((decoded['volumeSummary'] as Map)['muscles'], isEmpty);
      expect((decoded['bodyweight'] as Map)['latestWeight'], isNull);
    });

    test('demoPreview populates all 5 widgets in both lb and kg', () {
      final now = DateTime(2026, 12, 31, 10, 0);
      final lbSnap = HomeWidgetSnapshot.demoPreview(
        now: now,
        theme: _defaultTheme,
        weightUnit: 'lb',
      );
      final lbJson = jsonDecode(lbSnap.toJsonString()) as Map<String, dynamic>;
      final todaySession = (lbJson['weekSessions'] as List).first as Map;
      expect((todaySession['exerciseNames'] as List).length, 5);
      expect((lbJson['todayMacros'] as Map)['calories'], 1840);
      expect(((lbJson['volumeSummary'] as Map)['muscles'] as List).length, 6);
      expect((lbJson['bodyweight'] as Map)['unit'], 'lb');
      expect(((lbJson['bodyweight'] as Map)['recentPoints'] as List).length, 10);

      final kgSnap = HomeWidgetSnapshot.demoPreview(
        now: now,
        theme: _defaultTheme,
        weightUnit: 'kg',
      );
      final kgJson = jsonDecode(kgSnap.toJsonString()) as Map<String, dynamic>;
      expect((kgJson['bodyweight'] as Map)['unit'], 'kg');
      expect(((kgJson['bodyweight'] as Map)['latestWeight'] as num).toDouble(), lessThan(100));
    });
  });
}

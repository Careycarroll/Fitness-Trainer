import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/data_repository.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/engine/trend_models.dart';
import 'package:fitness_trainer/engine/trends_analytics.dart';
import 'package:flutter_test/flutter_test.dart';

CompletedSetWithDate _mkSet({
  required String id,
  required String date,
  required String exId,
  double weightKg = 100,
  int reps = 5,
  String setType = 'working',
  double rir = 2,
  int isPr = 0,
}) {
  return CompletedSetWithDate(
    sessionDate: date,
    sessionTitle: 'Session',
    set: LoggedSet(
      id: id,
      sessionId: 's1',
      blockId: 'b1',
      exerciseId: exId,
      orderIndex: 0,
      setType: setType,
      weightKg: weightKg,
      reps: reps,
      rir: rir,
      isComplete: 1,
      isPr: isPr,
      updatedAt: '',
    ),
  );
}

void main() {
  test('computeMuscleRings counts primary 1.0x, secondary 0.5x, and classifies MEV/MRV', () {
    final exercises = {
      'bench': const ExerciseDef(
        id: 'bench',
        name: 'Bench',
        primaryMuscles: ['chest'],
        secondaryMuscles: ['triceps'],
      ),
    };
    final landmarks = {
      'chest': const VolumeLandmarkDef(mv: 4, mev: 8, mav: 14, mrv: 18),
      'triceps': const VolumeLandmarkDef(mv: 4, mev: 6, mav: 12, mrv: 16),
    };
    final sets = List.generate(
      10,
      (i) => _mkSet(id: 's$i', date: '2026-12-28', exId: 'bench'),
    );

    final rings = TrendsAnalytics.computeMuscleRings(
      sets: sets,
      exercises: exercises,
      landmarks: landmarks,
      weeks: 1.0,
    );
    final chest = rings.firstWhere((r) => r.muscle == 'chest');
    final triceps = rings.firstWhere((r) => r.muscle == 'triceps');

    expect(chest.weeklySets, 10.0);
    expect(chest.status, MuscleVolumeStatus.productive);
    expect(triceps.weeklySets, 5.0);
    expect(triceps.status, MuscleVolumeStatus.belowMev);
  });

  test('computeE1rmSeries caps high reps at 12 and picks best per date', () {
    final sets = [
      _mkSet(id: 's1', date: '2026-12-20', exId: 'squat', weightKg: 100, reps: 15),
      _mkSet(id: 's2', date: '2026-12-20', exId: 'squat', weightKg: 100, reps: 12),
      _mkSet(id: 's3', date: '2026-12-27', exId: 'squat', weightKg: 110, reps: 5),
    ];

    final series = TrendsAnalytics.computeE1rmSeries(sets: sets, exerciseId: 'squat');
    expect(series.length, 2);
    expect(series[0].e1rmKg, closeTo(140.0, 0.01));
    // _mkSet defaults rir = 2.0 -> 110 * (1 + (5 + 2) / 30) = 135.67
    expect(series[1].e1rmKg, closeTo(135.67, 0.01));
  });

  test('computeWeeklyPrs returns best set per exercise', () {
    final sets = [
      _mkSet(id: 's1', date: '2026-12-25', exId: 'bench', weightKg: 90, reps: 5),
      _mkSet(id: 's2', date: '2026-12-28', exId: 'bench', weightKg: 100, reps: 5, isPr: 1),
    ];
    final prs = TrendsAnalytics.computeWeeklyPrs(sets);
    expect(prs.length, 1);
    expect(prs.first.weightKg, 100);
  });

  test('TrendCardConfig and CustomTrendPreset JSON round-trip', () {
    const preset = CustomTrendPreset(
      id: 'p1',
      name: 'My Dash',
      cards: [
        TrendCardConfig(
          id: 'c1',
          type: TrendCardType.exercise,
          exerciseId: 'bench',
          metric: 'e1rm',
          chartStyle: 'combo',
          overlayMetric: 'volume',
        ),
      ],
    );
    final decoded = CustomTrendPreset.fromJson(preset.toJson());
    expect(decoded.name, 'My Dash');
    expect(decoded.cards.single.chartStyle, 'combo');
    expect(decoded.cards.single.overlayMetric, 'volume');
  });

  test('computeCorrelationMatrix and computeIntensityHistogram produce valid outputs', () {
    final sets = [
      _mkSet(id: 's1', date: '2026-12-20', exId: 'bench', weightKg: 80, reps: 8, rir: 2),
      _mkSet(id: 's2', date: '2026-12-27', exId: 'bench', weightKg: 90, reps: 5, rir: 1),
    ];
    final matrix = TrendsAnalytics.computeCorrelationMatrix(sets, 'bench', 'kg');
    expect(matrix.length, 4);
    expect(matrix[0][0], closeTo(1.0, 0.001));

    final hist = TrendsAnalytics.computeIntensityHistogram(sets, {'bench': 100.0});
    expect(hist['75-85%'], 1);
    expect(hist['85-95%'], 1);
  });

  test('kBuiltInTrendPresets has no duplicate (type, metric, style) cards or bodyweight bar chart (#298)', () {
    for (final preset in kBuiltInTrendPresets) {
      final seen = <(TrendCardType, String, String)>{};
      for (final card in preset.cards) {
        final key = (card.type, card.metric, card.resolvedStyle);
        expect(
          seen.add(key),
          isTrue,
          reason: 'Duplicate $key in preset "${preset.id}"',
        );
        if (card.type == TrendCardType.measurement && card.metric == 'weight') {
          expect(
            card.resolvedStyle,
            isNot('bar'),
            reason: 'Bodyweight in preset "${preset.id}" must not use bar chart',
          );
        }
      }
    }
  });

  test('TrendCardConfig round-trips showLabels null/true/false (#298)', () {
    for (final val in const [null, true, false]) {
      final card = TrendCardConfig(
        id: 'lbl_$val',
        type: TrendCardType.exercise,
        metric: 'e1rm',
        showLabels: val,
      );
      final decoded = TrendCardConfig.fromJson(card.toJson());
      expect(decoded.showLabels, val);
    }
  });
}

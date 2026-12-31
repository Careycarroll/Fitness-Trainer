enum TrendTimeframe {
  m1('1M', 30),
  m3('3M', 90),
  m6('6M', 180),
  y1('1Y', 365),
  all('All', null);

  const TrendTimeframe(this.label, this.days);
  final String label;
  final int? days;

  static TrendTimeframe fromName(String? raw) =>
      values.firstWhere((e) => e.name == raw, orElse: () => TrendTimeframe.m3);
}

enum TrendCardType {
  training,
  muscle,
  measurement,
  nutrition,
  exercise;

  String get label => switch (this) {
        TrendCardType.training => 'Training',
        TrendCardType.muscle => 'Muscle',
        TrendCardType.measurement => 'Measurement',
        TrendCardType.nutrition => 'Nutrition',
        TrendCardType.exercise => 'Exercise',
      };

  static TrendCardType fromName(String? raw) =>
      values.firstWhere((e) => e.name == raw, orElse: () => TrendCardType.exercise);
}

const Map<TrendCardType, List<String>> kAllowedChartStyles = {
  TrendCardType.exercise: [
    'auto',
    'line',
    'area',
    'bar',
    'lollipop',
    'waterfall',
    'combo',
    'scatter',
    'box',
    'bubble',
    'corr_matrix',
    'sparklines',
    'dumbbell',
  ],
  TrendCardType.muscle: [
    'auto',
    'rings',
    'bars',
    'radar',
    'bullet',
    'rose',
    'pareto',
    'donut',
  ],
  TrendCardType.training: [
    'auto',
    'bar',
    'line',
    'area',
    'lollipop',
    'heatmap',
    'donut',
    'waffle',
    'stacked',
    'histogram',
  ],
  TrendCardType.measurement: [
    'auto',
    'line',
    'area',
    'bar',
  ],
  TrendCardType.nutrition: [
    'auto',
    'line',
    'area',
    'bar',
  ],
};

class TrendCardConfig {
  final String id;
  final TrendCardType type;
  final String exerciseId;
  final String muscle;
  final String metric;
  final String chartStyle;
  final String? overlayMetric;
  final bool? showLabels;

  const TrendCardConfig({
    required this.id,
    required this.type,
    this.exerciseId = 'back-squat',
    this.muscle = 'all',
    this.metric = 'e1rm',
    this.chartStyle = 'auto',
    this.overlayMetric,
    this.showLabels,
  });

  String get resolvedStyle {
    if (chartStyle != 'auto') return chartStyle;
    return switch (type) {
      TrendCardType.muscle => 'rings',
      TrendCardType.training => switch (metric) {
          'rep_ranges' || 'rir_zones' => 'donut',
          'intensity_hist' => 'histogram',
          'heatmap' => 'heatmap',
          _ => 'bar',
        },
      TrendCardType.measurement => 'line',
      TrendCardType.nutrition => 'line',
      TrendCardType.exercise => 'line',
    };
  }

  TrendCardConfig copyWith({
    String? id,
    TrendCardType? type,
    String? exerciseId,
    String? muscle,
    String? metric,
    String? chartStyle,
    String? overlayMetric,
    bool? showLabels,
    bool clearShowLabels = false,
  }) =>
      TrendCardConfig(
        id: id ?? this.id,
        type: type ?? this.type,
        exerciseId: exerciseId ?? this.exerciseId,
        muscle: muscle ?? this.muscle,
        metric: metric ?? this.metric,
        chartStyle: chartStyle ?? this.chartStyle,
        overlayMetric: overlayMetric ?? this.overlayMetric,
        showLabels: clearShowLabels ? null : (showLabels ?? this.showLabels),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'exerciseId': exerciseId,
        'muscle': muscle,
        'metric': metric,
        'chartStyle': chartStyle,
        'overlayMetric': overlayMetric,
        if (showLabels != null) 'showLabels': showLabels,
      };

  factory TrendCardConfig.fromJson(Map<String, dynamic> j) => TrendCardConfig(
        id: (j['id'] as String?) ?? 'card_${DateTime.now().microsecondsSinceEpoch}',
        type: TrendCardType.fromName(j['type'] as String?),
        exerciseId: (j['exerciseId'] as String?) ?? 'back-squat',
        muscle: (j['muscle'] as String?) ?? 'all',
        metric: (j['metric'] as String?) ?? 'e1rm',
        chartStyle: (j['chartStyle'] as String?) ?? 'auto',
        overlayMetric: j['overlayMetric'] as String?,
        showLabels: j['showLabels'] as bool?,
      );
}

class CustomTrendPreset {
  final String id;
  final String name;
  final List<TrendCardConfig> cards;

  const CustomTrendPreset({
    required this.id,
    required this.name,
    required this.cards,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'cards': cards.map((c) => c.toJson()).toList(),
      };

  factory CustomTrendPreset.fromJson(Map<String, dynamic> j) => CustomTrendPreset(
        id: (j['id'] as String?) ?? '',
        name: (j['name'] as String?) ?? 'Preset',
        cards: (j['cards'] as List<dynamic>? ?? const [])
            .map((e) => TrendCardConfig.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

const List<CustomTrendPreset> kBuiltInTrendPresets = [
  CustomTrendPreset(
    id: 'balanced',
    name: 'Balanced Overview',
    cards: [
      TrendCardConfig(id: 'bal_1', type: TrendCardType.training, metric: 'workouts', chartStyle: 'heatmap'),
      TrendCardConfig(id: 'bal_2', type: TrendCardType.muscle, metric: 'sets', chartStyle: 'rings'),
      TrendCardConfig(id: 'bal_3', type: TrendCardType.measurement, metric: 'weight', chartStyle: 'line'),
      TrendCardConfig(id: 'bal_4', type: TrendCardType.exercise, metric: 'e1rm', chartStyle: 'line'),
    ],
  ),
  CustomTrendPreset(
    id: 'strength',
    name: 'Strength & Powerlifting',
    cards: [
      TrendCardConfig(id: 'str_1', type: TrendCardType.exercise, metric: 'e1rm', chartStyle: 'combo', overlayMetric: 'volume'),
      TrendCardConfig(id: 'str_2', type: TrendCardType.training, metric: 'intensity_hist', chartStyle: 'histogram'),
      TrendCardConfig(id: 'str_3', type: TrendCardType.training, metric: 'rep_ranges', chartStyle: 'donut'),
      TrendCardConfig(id: 'str_4', type: TrendCardType.exercise, metric: 'e1rm', chartStyle: 'dumbbell'),
    ],
  ),
  CustomTrendPreset(
    id: 'hypertrophy',
    name: 'Hypertrophy & Volume',
    cards: [
      TrendCardConfig(id: 'hyp_1', type: TrendCardType.muscle, metric: 'sets', chartStyle: 'bullet'),
      TrendCardConfig(id: 'hyp_2', type: TrendCardType.training, metric: 'tonnage', chartStyle: 'area'),
      TrendCardConfig(id: 'hyp_3', type: TrendCardType.training, metric: 'rep_ranges', chartStyle: 'waffle'),
      TrendCardConfig(id: 'hyp_4', type: TrendCardType.training, metric: 'rir_zones', chartStyle: 'stacked'),
    ],
  ),
  CustomTrendPreset(
    id: 'consistency',
    name: 'Consistency & Conditioning',
    cards: [
      TrendCardConfig(id: 'con_1', type: TrendCardType.training, metric: 'workouts', chartStyle: 'heatmap'),
      TrendCardConfig(id: 'con_2', type: TrendCardType.training, metric: 'tonnage', chartStyle: 'area'),
      TrendCardConfig(id: 'con_3', type: TrendCardType.training, metric: 'rir_zones', chartStyle: 'donut'),
      TrendCardConfig(id: 'con_4', type: TrendCardType.measurement, metric: 'weight', chartStyle: 'line'),
    ],
  ),
];

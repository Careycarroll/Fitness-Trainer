enum ReadinessTier { peak, normal, fatigued, recovery }

class ReadinessCheckIn {
  final String sessionId;
  final String date;
  final int sleep;
  final int soreness;
  final int energy;
  final int score;
  final ReadinessTier tier;
  final bool scalingApplied;
  final String recordedAt;

  const ReadinessCheckIn({
    required this.sessionId,
    required this.date,
    required this.sleep,
    required this.soreness,
    required this.energy,
    required this.score,
    required this.tier,
    this.scalingApplied = false,
    required this.recordedAt,
  });

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'date': date,
        'sleep': sleep,
        'soreness': soreness,
        'energy': energy,
        'score': score,
        'tier': tier.name,
        'scalingApplied': scalingApplied,
        'recordedAt': recordedAt,
      };

  factory ReadinessCheckIn.fromJson(Map<String, dynamic> j) => ReadinessCheckIn(
        sessionId: j['sessionId'] as String? ?? '',
        date: j['date'] as String? ?? '',
        sleep: (j['sleep'] as num?)?.toInt() ?? 3,
        soreness: (j['soreness'] as num?)?.toInt() ?? 3,
        energy: (j['energy'] as num?)?.toInt() ?? 3,
        score: (j['score'] as num?)?.toInt() ?? 50,
        tier: ReadinessTier.values.firstWhere(
          (t) => t.name == (j['tier'] as String?),
          orElse: () => ReadinessTier.normal,
        ),
        scalingApplied: j['scalingApplied'] as bool? ?? false,
        recordedAt: j['recordedAt'] as String? ?? '',
      );
}

class ReadinessScalingPlan {
  final int score;
  final ReadinessTier tier;
  final String label;
  final double loadMultiplier;
  final double rirDelta;
  final int setTrimPerExercise;
  final String summary;

  const ReadinessScalingPlan({
    required this.score,
    required this.tier,
    required this.label,
    required this.loadMultiplier,
    required this.rirDelta,
    required this.setTrimPerExercise,
    required this.summary,
  });

  bool get hasAdjustment =>
      loadMultiplier != 1.0 || rirDelta != 0.0 || setTrimPerExercise > 0;
}

class ReadinessEngine {
  static ReadinessScalingPlan evaluate({
    required int sleep,
    required int soreness,
    required int energy,
  }) {
    final s = sleep.clamp(1, 5);
    final freshness = 6 - soreness.clamp(1, 5);
    final e = energy.clamp(1, 5);
    final rawSum = s + freshness + e; // 3..15
    final score = (((rawSum - 3) / 12.0) * 100.0).round().clamp(0, 100);

    if (score >= 80) {
      return ReadinessScalingPlan(
        score: score,
        tier: ReadinessTier.peak,
        label: 'Peak',
        loadMultiplier: 1.025,
        rirDelta: -0.5,
        setTrimPerExercise: 0,
        summary: 'Load +2.5% · RIR −0.5',
      );
    }
    if (score >= 55) {
      return ReadinessScalingPlan(
        score: score,
        tier: ReadinessTier.normal,
        label: 'Normal',
        loadMultiplier: 1.0,
        rirDelta: 0.0,
        setTrimPerExercise: 0,
        summary: 'Train as prescribed',
      );
    }
    if (score >= 35) {
      return ReadinessScalingPlan(
        score: score,
        tier: ReadinessTier.fatigued,
        label: 'Fatigued',
        loadMultiplier: 0.925,
        rirDelta: 1.0,
        setTrimPerExercise: 0,
        summary: 'Load −7.5% · RIR +1.0',
      );
    }
    return ReadinessScalingPlan(
      score: score,
      tier: ReadinessTier.recovery,
      label: 'Recovery',
      loadMultiplier: 0.85,
      rirDelta: 1.5,
      setTrimPerExercise: 1,
      summary: 'Load −15% · RIR +1.5 · Trim 1 set/exercise',
    );
  }

  static double scaleDisplayWeight({
    required double displayWeight,
    required double loadMultiplier,
    required double step,
  }) {
    if (displayWeight <= 0) return 0.0;
    final safeStep = step > 0 ? step : 2.5;
    final scaled = ((displayWeight * loadMultiplier) / safeStep).round() * safeStep;
    return scaled < 0 ? 0.0 : scaled;
  }
}

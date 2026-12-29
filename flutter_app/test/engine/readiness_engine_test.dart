import 'package:fitness_trainer/engine/readiness_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReadinessEngine.evaluate', () {
    test('maps boundary inputs to exact scores and tiers', () {
      final recovery = ReadinessEngine.evaluate(sleep: 1, soreness: 5, energy: 1);
      expect(recovery.score, 0);
      expect(recovery.tier, ReadinessTier.recovery);
      expect(recovery.loadMultiplier, 0.85);
      expect(recovery.rirDelta, 1.5);
      expect(recovery.setTrimPerExercise, 1);
      expect(recovery.hasAdjustment, isTrue);

      final fatigued = ReadinessEngine.evaluate(sleep: 3, soreness: 3, energy: 3);
      expect(fatigued.score, 50);
      expect(fatigued.tier, ReadinessTier.fatigued);
      expect(fatigued.loadMultiplier, 0.925);
      expect(fatigued.rirDelta, 1.0);
      expect(fatigued.setTrimPerExercise, 0);

      final normal = ReadinessEngine.evaluate(sleep: 4, soreness: 2, energy: 4);
      expect(normal.score, 75);
      expect(normal.tier, ReadinessTier.normal);
      expect(normal.loadMultiplier, 1.0);
      expect(normal.rirDelta, 0.0);
      expect(normal.hasAdjustment, isFalse);

      final peak = ReadinessEngine.evaluate(sleep: 5, soreness: 1, energy: 5);
      expect(peak.score, 100);
      expect(peak.tier, ReadinessTier.peak);
      expect(peak.loadMultiplier, 1.025);
      expect(peak.rirDelta, -0.5);
      expect(peak.hasAdjustment, isTrue);
    });
  });

  group('ReadinessEngine.scaleDisplayWeight', () {
    test('rounds to step and returns 0.0 for bodyweight/zero loads', () {
      expect(
        ReadinessEngine.scaleDisplayWeight(
          displayWeight: 200,
          loadMultiplier: 0.925,
          step: 5.0,
        ),
        185.0,
      );
      expect(
        ReadinessEngine.scaleDisplayWeight(
          displayWeight: 50,
          loadMultiplier: 0.925,
          step: 2.5,
        ),
        47.5,
      );
      expect(
        ReadinessEngine.scaleDisplayWeight(
          displayWeight: 80,
          loadMultiplier: 1.025,
          step: 2.5,
        ),
        82.5,
      );
      expect(
        ReadinessEngine.scaleDisplayWeight(
          displayWeight: 42,
          loadMultiplier: 0.85,
          step: 1.0,
        ),
        36.0,
      );
      expect(
        ReadinessEngine.scaleDisplayWeight(
          displayWeight: 0,
          loadMultiplier: 0.85,
          step: 5.0,
        ),
        0.0,
      );
    });
  });

  test('ReadinessCheckIn JSON round-trip', () {
    const original = ReadinessCheckIn(
      sessionId: 'sess_1',
      date: '2026-12-28',
      sleep: 4,
      soreness: 2,
      energy: 4,
      score: 75,
      tier: ReadinessTier.normal,
      scalingApplied: false,
      recordedAt: '2026-12-28T10:00:00Z',
    );
    final decoded = ReadinessCheckIn.fromJson(original.toJson());
    expect(decoded.sessionId, original.sessionId);
    expect(decoded.date, original.date);
    expect(decoded.sleep, original.sleep);
    expect(decoded.soreness, original.soreness);
    expect(decoded.energy, original.energy);
    expect(decoded.score, original.score);
    expect(decoded.tier, original.tier);
    expect(decoded.scalingApplied, original.scalingApplied);
    expect(decoded.recordedAt, original.recordedAt);
  });
}

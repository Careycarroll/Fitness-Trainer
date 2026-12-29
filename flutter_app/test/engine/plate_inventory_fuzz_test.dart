import 'package:fitness_trainer/engine/plate_inventory.dart';
import 'package:fitness_trainer/engine/seeded_rng.dart';
import 'package:flutter_test/flutter_test.dart';

int _randInt(SeededRng rng, int min, int maxInclusive) {
  final span = maxInclusive - min + 1;
  return min + (rng.next() * span).floor().clamp(0, span - 1);
}

void main() {
  test('520 seeded PlateInventoryEngine runs preserve conservation, bounds, monotonicity & determinism', () {
    final rng = SeededRng(42424242);

    final inventories = <GymPlateInventory>[
      GymPlateInventory(isUnlimited: true),
      GymPlateInventory(
        isUnlimited: false,
        barWeightLb: 45,
        barWeightKg: 20,
        pairsLb: {55.0: 2, 45.0: 3, 25.0: 2, 15.0: 1, 10.0: 2, 5.0: 2, 2.5: 1, 1.25: 1},
        pairsKg: {25.0: 2, 20.0: 2, 15.0: 1, 10.0: 2, 5.0: 2, 2.5: 2, 1.25: 1, 0.5: 1},
      ),
      GymPlateInventory(
        isUnlimited: false,
        barWeightLb: 45,
        barWeightKg: 20,
        pairsLb: {45.0: 1, 10.0: 1},
        pairsKg: {20.0: 1, 5.0: 1},
      ),
      GymPlateInventory(
        isUnlimited: false,
        barWeightLb: 45,
        barWeightKg: 20,
        pairsLb: {45.0: 0, 25.0: 0},
        pairsKg: {20.0: 0, 10.0: 0},
      ),
    ];

    for (var i = 0; i < 520; i++) {
      final unit = rng.next() < 0.5 ? 'lb' : 'kg';
      final inv = rng.pick(inventories)!;
      final bar = unit == 'kg' ? inv.barWeightKg : inv.barWeightLb;
      final maxPossible = inv.isUnlimited ? (unit == 'kg' ? 320.0 : 700.0) : inv.maxBarbellLoad(unit) + 60.0;
      final rawTarget = rng.next() < 0.1
          ? bar - _randInt(rng, 1, 20)
          : bar + (rng.next() * (maxPossible - bar));
      final target = ((rawTarget * 2).round()) / 2.0;

      final ctx = 'iter=$i unit=$unit unlimited=${inv.isUnlimited} bar=$bar target=$target';
      final res = PlateInventoryEngine.solveLoad(
        targetWeight: target,
        barWeight: bar,
        inventory: inv,
        unit: unit,
      );
      final res2 = PlateInventoryEngine.solveLoad(
        targetWeight: target,
        barWeight: bar,
        inventory: inv,
        unit: unit,
      );

      // 1. Determinism.
      expect(res.resolvedWeight, res2.resolvedWeight, reason: 'determinism weight: $ctx');
      expect(res.perSide.length, res2.perSide.length, reason: 'determinism stack len: $ctx');
      for (var p = 0; p < res.perSide.length; p++) {
        expect(res.perSide[p].plate, res2.perSide[p].plate, reason: ctx);
        expect(res.perSide[p].count, res2.perSide[p].count, reason: ctx);
      }

      // 2. Exact conservation of weight.
      final sideSum = res.perSide.fold<double>(0.0, (s, p) => s + p.plate * p.count);
      final computedTotal = bar + 2.0 * sideSum;
      expect(
        (res.resolvedWeight - computedTotal).abs(),
        lessThanOrEqualTo(1e-6),
        reason: 'conservation mismatch: $ctx',
      );

      // 3. Inventory bounds.
      if (!inv.isUnlimited) {
        final owned = inv.pairsForUnit(unit);
        for (final p in res.perSide) {
          expect(
            p.count,
            lessThanOrEqualTo(owned[p.plate] ?? 0),
            reason: 'exceeded owned ${p.plate}: $ctx',
          );
        }
        expect(
          res.resolvedWeight,
          lessThanOrEqualTo(inv.maxBarbellLoad(unit) + 1e-6),
          reason: 'exceeded maxBarbellLoad: $ctx',
        );
      }

      // 4. Achievability consistency.
      if (target < bar) {
        expect(res.achievable, isFalse, reason: 'below bar should be unachievable: $ctx');
        expect(res.resolvedWeight, bar, reason: 'below bar should resolve to bar: $ctx');
      } else if (res.achievable) {
        expect(
          (res.resolvedWeight - target).abs(),
          lessThanOrEqualTo(0.01),
          reason: 'achievable mismatch: $ctx',
        );
      }

      // 5. Warmup ramp monotonicity.
      if (target >= bar) {
        final ramp = PlateInventoryEngine.buildMinimalWarmupRamp(
          workingWeight: target,
          barWeight: bar,
          inventory: inv,
          unit: unit,
        );
        expect(ramp, isNotEmpty, reason: 'empty ramp: $ctx');
        expect(ramp.first.weight, bar, reason: 'ramp must start with bar: $ctx');
        final effTarget = res.resolvedWeight;
        for (var r = 0; r < ramp.length; r++) {
          final step = ramp[r];
          expect(step.weight, lessThanOrEqualTo(effTarget + 1e-6), reason: 'ramp > target: $ctx');
          expect(step.platesRemoved, greaterThanOrEqualTo(0), reason: ctx);
          expect(step.platesAdded, greaterThanOrEqualTo(0), reason: ctx);
          if (r > 0) {
            expect(
              step.weight,
              greaterThan(ramp[r - 1].weight),
              reason: 'ramp not strictly increasing: $ctx',
            );
          }
        }
      }
    }
  });
}

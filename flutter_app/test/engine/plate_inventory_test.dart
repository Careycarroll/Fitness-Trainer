import 'package:fitness_trainer/engine/plate_inventory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlateInventoryEngine.solveLoad', () {
    test('substitutes smaller plates when 45s are limited', () {
      final inv = GymPlateInventory(
        isUnlimited: false,
        barWeightLb: 45.0,
        pairsLb: {45.0: 1, 25.0: 1, 10.0: 2, 5.0: 1, 2.5: 1},
      );

      final res = PlateInventoryEngine.solveLoad(
        targetWeight: 225.0,
        barWeight: 45.0,
        inventory: inv,
        unit: 'lb',
      );

      expect(res.achievable, isTrue);
      expect(res.resolvedWeight, closeTo(225.0, 0.01));
      final map = {for (final p in res.perSide) p.plate: p.count};
      expect(map[45.0], 1);
      expect(map[25.0], 1);
      expect(map[10.0], 2);
    });

    test('supports fractional 1.25 lb micro-plates', () {
      final withMicro = GymPlateInventory(
        isUnlimited: false,
        barWeightLb: 45.0,
        pairsLb: {45.0: 2, 1.25: 1},
      );
      final withoutMicro = GymPlateInventory(
        isUnlimited: false,
        barWeightLb: 45.0,
        pairsLb: {45.0: 2},
      );

      final ok = PlateInventoryEngine.solveLoad(
        targetWeight: 137.5,
        barWeight: 45.0,
        inventory: withMicro,
        unit: 'lb',
      );
      expect(ok.achievable, isTrue);
      expect(ok.resolvedWeight, closeTo(137.5, 0.01));

      final miss = PlateInventoryEngine.solveLoad(
        targetWeight: 137.5,
        barWeight: 45.0,
        inventory: withoutMicro,
        unit: 'lb',
      );
      expect(miss.achievable, isFalse);
      expect(miss.resolvedWeight == 135.0 || miss.resolvedWeight == 140.0, isTrue);
    });

    test('caps at max barbell load when target exceeds owned stock', () {
      final set300 = GymPlateInventory(
        isUnlimited: false,
        barWeightLb: 45.0,
        pairsLb: {45.0: 2, 35.0: 1, 25.0: 1, 10.0: 2, 5.0: 2, 2.5: 1},
      );
      // Max = 45 + 2*(90+35+25+20+10+2.5) = 410 lb, test with smaller set:
      final smallSet = GymPlateInventory(
        isUnlimited: false,
        barWeightLb: 45.0,
        pairsLb: {45.0: 2, 25.0: 1, 10.0: 1, 2.5: 1},
      );
      final maxLoad = smallSet.maxBarbellLoad('lb'); // 45 + 2*(90+25+10+2.5) = 300
      expect(maxLoad, closeTo(300.0, 0.01));
      expect(set300.maxBarbellLoad('lb'), greaterThan(300.0));

      final res = PlateInventoryEngine.solveLoad(
        targetWeight: 405.0,
        barWeight: 45.0,
        inventory: smallSet,
        unit: 'lb',
      );
      expect(res.achievable, isFalse);
      expect(res.resolvedWeight, closeTo(300.0, 0.01));
    });
  });

  group('PlateInventoryEngine.buildMinimalWarmupRamp', () {
    test('produces strictly increasing achievable warm-up steps for 225 lb', () {
      final inv = GymPlateInventory(
        isUnlimited: false,
        barWeightLb: 45.0,
        pairsLb: {45.0: 2, 25.0: 1, 10.0: 2, 5.0: 1, 2.5: 1},
      );
      final steps = PlateInventoryEngine.buildMinimalWarmupRamp(
        workingWeight: 225.0,
        barWeight: 45.0,
        inventory: inv,
        unit: 'lb',
      );

      expect(steps.length, greaterThanOrEqualTo(3));
      expect(steps.first.weight, 45.0);
      for (var i = 1; i < steps.length; i++) {
        expect(steps[i].weight, greaterThan(steps[i - 1].weight));
        expect(steps[i].weight, lessThan(225.0));
        final check = PlateInventoryEngine.solveLoad(
          targetWeight: steps[i].weight,
          barWeight: 45.0,
          inventory: inv,
          unit: 'lb',
        );
        expect(check.achievable, isTrue);
      }
    });
  });
}

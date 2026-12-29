import 'dart:math' as math;

import 'workout_logic.dart';

final Map<double, int> kDefaultPairsLb = {
  55.0: 0,
  45.0: 4,
  35.0: 1,
  25.0: 2,
  15.0: 0,
  10.0: 2,
  5.0: 2,
  2.5: 1,
  1.25: 0,
};

final Map<double, int> kDefaultPairsKg = {
  25.0: 4,
  20.0: 2,
  15.0: 1,
  10.0: 2,
  5.0: 2,
  2.5: 2,
  1.25: 1,
  0.5: 0,
};

class GymPlateInventory {
  final bool isUnlimited;
  final double barWeightLb;
  final double barWeightKg;
  final double ezBarWeightLb;
  final double ezBarWeightKg;
  final Map<double, int> pairsLb;
  final Map<double, int> pairsKg;

  GymPlateInventory({
    this.isUnlimited = true,
    this.barWeightLb = 45.0,
    this.barWeightKg = 20.0,
    this.ezBarWeightLb = 25.0,
    this.ezBarWeightKg = 10.0,
    Map<double, int>? pairsLb,
    Map<double, int>? pairsKg,
  })  : pairsLb = pairsLb ?? kDefaultPairsLb,
        pairsKg = pairsKg ?? kDefaultPairsKg;

  Map<double, int> pairsForUnit(String unit) =>
      unit == 'kg' ? pairsKg : pairsLb;

  double barWeightFor(List<String> equipment, String unit) {
    if (equipment.contains('ez_bar')) {
      return unit == 'kg' ? ezBarWeightKg : ezBarWeightLb;
    }
    if (equipment.contains('leg_press') || equipment.contains('hack_squat')) {
      return 0.0;
    }
    return unit == 'kg' ? barWeightKg : barWeightLb;
  }

  double maxBarbellLoad(String unit) {
    final bar = unit == 'kg' ? barWeightKg : barWeightLb;
    if (isUnlimited) return double.infinity;
    final pairs = pairsForUnit(unit);
    var side = 0.0;
    for (final e in pairs.entries) {
      side += e.key * e.value;
    }
    return bar + side * 2.0;
  }

  GymPlateInventory copyWith({
    bool? isUnlimited,
    double? barWeightLb,
    double? barWeightKg,
    double? ezBarWeightLb,
    double? ezBarWeightKg,
    Map<double, int>? pairsLb,
    Map<double, int>? pairsKg,
  }) =>
      GymPlateInventory(
        isUnlimited: isUnlimited ?? this.isUnlimited,
        barWeightLb: barWeightLb ?? this.barWeightLb,
        barWeightKg: barWeightKg ?? this.barWeightKg,
        ezBarWeightLb: ezBarWeightLb ?? this.ezBarWeightLb,
        ezBarWeightKg: ezBarWeightKg ?? this.ezBarWeightKg,
        pairsLb: pairsLb ?? this.pairsLb,
        pairsKg: pairsKg ?? this.pairsKg,
      );

  Map<String, dynamic> toJson() => {
        'isUnlimited': isUnlimited,
        'barWeightLb': barWeightLb,
        'barWeightKg': barWeightKg,
        'ezBarWeightLb': ezBarWeightLb,
        'ezBarWeightKg': ezBarWeightKg,
        'pairsLb': pairsLb.map((k, v) => MapEntry(k.toString(), v)),
        'pairsKg': pairsKg.map((k, v) => MapEntry(k.toString(), v)),
      };

  factory GymPlateInventory.fromJson(Map<String, dynamic> j) {
    Map<double, int> parsePairs(dynamic raw, Map<double, int> fallback) {
      if (raw is! Map) return fallback;
      final out = <double, int>{};
      for (final e in raw.entries) {
        final k = double.tryParse(e.key.toString());
        final v = (e.value as num?)?.toInt();
        if (k != null && v != null && v >= 0) out[k] = v;
      }
      if (out.isEmpty) return fallback;
      for (final k in fallback.keys) {
        out.putIfAbsent(k, () => 0);
      }
      return out;
    }

    return GymPlateInventory(
      isUnlimited: j['isUnlimited'] as bool? ?? true,
      barWeightLb: (j['barWeightLb'] as num?)?.toDouble() ?? 45.0,
      barWeightKg: (j['barWeightKg'] as num?)?.toDouble() ?? 20.0,
      ezBarWeightLb: (j['ezBarWeightLb'] as num?)?.toDouble() ?? 25.0,
      ezBarWeightKg: (j['ezBarWeightKg'] as num?)?.toDouble() ?? 10.0,
      pairsLb: parsePairs(j['pairsLb'], kDefaultPairsLb),
      pairsKg: parsePairs(j['pairsKg'], kDefaultPairsKg),
    );
  }
}

class BoundedPlateResult {
  final bool achievable;
  final double targetWeight;
  final double resolvedWeight;
  final List<PlateCount> perSide;
  final String formatted;
  final String? note;

  const BoundedPlateResult({
    required this.achievable,
    required this.targetWeight,
    required this.resolvedWeight,
    required this.perSide,
    required this.formatted,
    this.note,
  });
}

class WarmupStep {
  final double weight;
  final int reps;
  final int restSec;
  final List<PlateCount> perSide;
  final String deltaLabel;
  final int platesRemoved;
  final int platesAdded;

  const WarmupStep({
    required this.weight,
    required this.reps,
    required this.restSec,
    required this.perSide,
    required this.deltaLabel,
    required this.platesRemoved,
    required this.platesAdded,
  });
}

class PlateInventoryEngine {
  static String _formatSide(List<PlateCount> perSide) {
    if (perSide.isEmpty) return '';
    return perSide
        .map((p) => p.count == 1
            ? WorkoutLogic.formatNum(p.plate)
            : List.filled(p.count, WorkoutLogic.formatNum(p.plate)).join(' + '))
        .join(' + ');
  }

  static int _totalPlates(List<PlateCount> perSide) =>
      perSide.fold<int>(0, (sum, p) => sum + p.count);

  static Map<double, int> _toCountMap(List<PlateCount> list) => {
        for (final p in list) p.plate: p.count,
      };

  static (int removed, int added, String label) _diffStacks(
    List<PlateCount> from,
    List<PlateCount> to,
  ) {
    if (to.isEmpty) return (_totalPlates(from), 0, 'Bar');
    final a = _toCountMap(from);
    final b = _toCountMap(to);
    final keys = {...a.keys, ...b.keys}.toList()..sort((x, y) => y.compareTo(x));
    var removed = 0;
    var added = 0;
    final parts = <String>[];
    for (final k in keys) {
      final d = (b[k] ?? 0) - (a[k] ?? 0);
      if (d < 0) {
        removed += -d;
        parts.add('−${-d > 1 ? '${-d}×' : ''}${WorkoutLogic.formatNum(k)}');
      } else if (d > 0) {
        added += d;
        parts.add('+${d > 1 ? '$d×' : ''}${WorkoutLogic.formatNum(k)}');
      }
    }
    return (removed, added, parts.isEmpty ? 'Same' : parts.join(', '));
  }

  static BoundedPlateResult solveLoad({
    required double targetWeight,
    required double barWeight,
    required GymPlateInventory inventory,
    required String unit,
  }) {
    if (targetWeight < barWeight) {
      return BoundedPlateResult(
        achievable: false,
        targetWeight: targetWeight,
        resolvedWeight: barWeight,
        perSide: const [],
        formatted: 'Bar only (${WorkoutLogic.formatNum(barWeight)} $unit)',
        note: 'Target is below bar weight',
      );
    }

    if ((targetWeight - barWeight).abs() < 0.01) {
      return BoundedPlateResult(
        achievable: true,
        targetWeight: targetWeight,
        resolvedWeight: barWeight,
        perSide: const [],
        formatted: 'Bar only (${WorkoutLogic.formatNum(barWeight)} $unit)',
      );
    }

    if (inventory.isUnlimited) {
      final plates = unit == 'kg'
          ? const [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25]
          : const [45.0, 35.0, 25.0, 10.0, 5.0, 2.5];
      final res = WorkoutLogic.computePlateLoad(targetWeight, barWeight, plates);
      final sideSum = res.perSide.fold<double>(0.0, (s, p) => s + p.plate * p.count);
      final resolved = barWeight + sideSum * 2.0;
      final achievable = res.achievable && (resolved - targetWeight).abs() <= 0.01;
      final sideText = _formatSide(res.perSide);
      return BoundedPlateResult(
        achievable: achievable,
        targetWeight: targetWeight,
        resolvedWeight: resolved,
        perSide: res.perSide,
        formatted: achievable
            ? (barWeight == 0.0
                ? '$sideText per side'
                : '$sideText per side on a ${WorkoutLogic.formatNum(barWeight)} $unit bar')
            : 'Nearest: ${WorkoutLogic.formatNum(resolved)} $unit ($sideText/side)',
        note: achievable
            ? null
            : 'Exact load unavailable — nearest: ${WorkoutLogic.formatNum(resolved)} $unit',
      );
    }

    final perSideTarget = (targetWeight - barWeight) / 2.0;
    final denoms = inventory
        .pairsForUnit(unit)
        .entries
        .where((e) => e.value > 0 && e.key > 0)
        .toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    // Bounded backtracking minimizing |diff| first, then total plates
    var bestSide = -1.0;
    var bestDiff = double.infinity;
    var bestCount = 999999;
    List<PlateCount> bestStack = const [];
    final current = <PlateCount>[];

    void dfs(int idx, double sum, int plateCount) {
      final diff = (perSideTarget - sum).abs();
      if (diff < bestDiff - 1e-6 ||
          ((diff - bestDiff).abs() <= 1e-6 && plateCount < bestCount)) {
        bestDiff = diff;
        bestSide = sum;
        bestCount = plateCount;
        bestStack = List<PlateCount>.from(current);
      }
      if (bestDiff <= 1e-6 && plateCount >= bestCount) return;
      if (idx >= denoms.length) return;
      if (sum > perSideTarget + 1e-6) return;

      final p = denoms[idx].key;
      final maxOwned = denoms[idx].value;
      final maxUseful = ((perSideTarget - sum) / p).ceil().clamp(0, maxOwned);
      for (var c = maxUseful; c >= 0; c--) {
        if (c > 0) current.add(PlateCount(p, c));
        dfs(idx + 1, sum + p * c, plateCount + c);
        if (c > 0) current.removeLast();
      }
    }

    dfs(0, 0.0, 0);

    final resolved = bestSide >= 0 ? barWeight + bestSide * 2.0 : barWeight;
    final achievable = bestDiff <= 0.01;
    final sideText = _formatSide(bestStack);
    return BoundedPlateResult(
      achievable: achievable,
      targetWeight: targetWeight,
      resolvedWeight: resolved,
      perSide: bestStack,
      formatted: achievable
          ? (barWeight == 0.0
              ? '$sideText per side'
              : '$sideText per side on a ${WorkoutLogic.formatNum(barWeight)} $unit bar')
          : 'Nearest: ${WorkoutLogic.formatNum(resolved)} $unit ($sideText/side)',
      note: achievable
          ? null
          : 'Exact load unavailable — nearest: ${WorkoutLogic.formatNum(resolved)} $unit',
    );
  }

  static List<WarmupStep> buildMinimalWarmupRamp({
    required double workingWeight,
    required double barWeight,
    required GymPlateInventory inventory,
    required String unit,
  }) {
    final lightThreshold = unit == 'kg' ? barWeight + 10.0 : barWeight + 20.0;
    final heavyThreshold = unit == 'kg' ? 100.0 : 225.0;

    final steps = <WarmupStep>[
      WarmupStep(
        weight: barWeight,
        reps: 10,
        restSec: 45,
        perSide: const [],
        deltaLabel: 'Bar',
        platesRemoved: 0,
        platesAdded: 0,
      ),
    ];

    if (workingWeight <= lightThreshold) {
      return steps;
    }

    final targetRes = solveLoad(
      targetWeight: workingWeight,
      barWeight: barWeight,
      inventory: inventory,
      unit: unit,
    );
    final effectiveTarget = targetRes.resolvedWeight;
    final targetStack = targetRes.perSide;

    final specs = workingWeight >= heavyThreshold
        ? const [(0.50, 5, 60), (0.72, 3, 60), (0.88, 1, 90)]
        : const [(0.55, 5, 60), (0.80, 3, 75)];

    // Monotonic prefix subsets of targetStack
    final prefixes = <BoundedPlateResult>[];
    final prefixAccum = <PlateCount>[];
    var prefixSide = 0.0;
    for (final p in targetStack) {
      for (var c = 1; c <= p.count; c++) {
        prefixSide += p.plate;
        final copy = List<PlateCount>.from(prefixAccum);
        copy.add(PlateCount(p.plate, c));
        final w = barWeight + prefixSide * 2.0;
        if (w < effectiveTarget - 0.1) {
          prefixes.add(BoundedPlateResult(
            achievable: true,
            targetWeight: w,
            resolvedWeight: w,
            perSide: copy,
            formatted: _formatSide(copy),
          ));
        }
      }
      prefixAccum.add(p);
    }

    var prevWeight = barWeight;
    var prevStack = const <PlateCount>[];

    for (final (pct, reps, restSec) in specs) {
      final goalWeight = effectiveTarget * pct;
      final candidates = <BoundedPlateResult>[
        ...prefixes,
        solveLoad(
          targetWeight: goalWeight,
          barWeight: barWeight,
          inventory: inventory,
          unit: unit,
        ),
      ].where((c) => c.resolvedWeight > prevWeight + 0.1 && c.resolvedWeight < effectiveTarget - 0.1).toList();

      if (candidates.isEmpty) continue;

      BoundedPlateResult? best;
      var bestCost = double.infinity;
      for (final cand in candidates) {
        final (remPrev, addPrev, _) = _diffStacks(prevStack, cand.perSide);
        final (remTarget, _, _) = _diffStacks(cand.perSide, targetStack);
        final pctDev = (cand.resolvedWeight - goalWeight).abs() / math.max(1.0, effectiveTarget);
        final cost = remPrev * 4.0 + addPrev + remTarget * 3.0 + pctDev * 20.0;
        if (cost < bestCost) {
          bestCost = cost;
          best = cand;
        }
      }

      if (best != null) {
        final (rem, add, label) = _diffStacks(prevStack, best.perSide);
        steps.add(WarmupStep(
          weight: best.resolvedWeight,
          reps: reps,
          restSec: restSec,
          perSide: best.perSide,
          deltaLabel: label,
          platesRemoved: rem,
          platesAdded: add,
        ));
        prevWeight = best.resolvedWeight;
        prevStack = best.perSide;
      }
    }

    return steps;
  }
}

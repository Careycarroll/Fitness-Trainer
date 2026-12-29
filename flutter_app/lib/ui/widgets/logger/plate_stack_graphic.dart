import 'package:flutter/material.dart';

import '../../../engine/plate_inventory.dart';
import '../../../engine/workout_logic.dart';

/// Returns the IWF (kg) or standard bumper (lb) color for a single plate.
Color plateColorFor(double weight, String unit) {
  if (unit == 'kg') {
    if ((weight - 25.0).abs() < 0.01) return const Color(0xFFD9383A); // Red
    if ((weight - 20.0).abs() < 0.01) return const Color(0xFF2563EB); // Blue
    if ((weight - 15.0).abs() < 0.01) return const Color(0xFFEAB308); // Yellow
    if ((weight - 10.0).abs() < 0.01) return const Color(0xFF16A34A); // Green
    if ((weight - 5.0).abs() < 0.01) return const Color(0xFFE5E7EB); // White/Silver
    if ((weight - 2.5).abs() < 0.01) return const Color(0xFF374151); // Charcoal
    return const Color(0xFF9CA3AF); // Chrome / fractional
  }
  if ((weight - 55.0).abs() < 0.01) return const Color(0xFFD9383A); // Red
  if ((weight - 45.0).abs() < 0.01) return const Color(0xFF2563EB); // Blue
  if ((weight - 35.0).abs() < 0.01) return const Color(0xFFEAB308); // Yellow
  if ((weight - 25.0).abs() < 0.01) return const Color(0xFF16A34A); // Green
  if ((weight - 15.0).abs() < 0.01) return const Color(0xFF0EA5E9); // Sky Blue
  if ((weight - 10.0).abs() < 0.01) return const Color(0xFFE5E7EB); // White/Silver
  if ((weight - 5.0).abs() < 0.01) return const Color(0xFFD9383A); // Red change plate
  return const Color(0xFF4B5563); // Charcoal / fractional
}

/// Returns the proportional bumper height factor (`0.40..1.0`).
double plateHeightFactor(double weight, String unit) {
  if (unit == 'kg') {
    if ((weight - 25.0).abs() < 0.01) return 1.0;
    if ((weight - 20.0).abs() < 0.01) return 0.96;
    if ((weight - 15.0).abs() < 0.01) return 0.86;
    if ((weight - 10.0).abs() < 0.01) return 0.76;
    if ((weight - 5.0).abs() < 0.01) return 0.62;
    if ((weight - 2.5).abs() < 0.01) return 0.50;
    return 0.42;
  }
  if ((weight - 55.0).abs() < 0.01) return 1.0;
  if ((weight - 45.0).abs() < 0.01) return 0.96;
  if ((weight - 35.0).abs() < 0.01) return 0.86;
  if ((weight - 25.0).abs() < 0.01) return 0.76;
  if ((weight - 15.0).abs() < 0.01) return 0.68;
  if ((weight - 10.0).abs() < 0.01) return 0.60;
  if ((weight - 5.0).abs() < 0.01) return 0.48;
  return 0.40;
}

bool _isLightPlate(Color c) => c.computeLuminance() > 0.55;

/// Proportional color-coded barbell plate-stack graphic (`#228`).
class PlateStackGraphic extends StatelessWidget {
  const PlateStackGraphic({
    super.key,
    required this.perSidePlates,
    required this.unit,
    this.maxHeight = 44,
    this.showLabels = true,
    this.mirrored = false,
  });

  final List<double> perSidePlates;
  final String unit;
  final double maxHeight;
  final bool showLabels;
  final bool mirrored;

  /// Convenience builder that resolves plates for a barbell/plate-loaded lift
  /// via [PlateInventoryEngine.solveLoad] and hides itself for non-barbell or
  /// empty-bar loads.
  static Widget fromLoad({
    Key? key,
    required double totalWeightDisplay,
    required String unit,
    required List<String> equipment,
    GymPlateInventory? inventory,
    double maxHeight = 44,
    bool showLabels = true,
    bool mirrored = false,
  }) {
    final matchedBar = WorkoutLogic.barWeightForEquipment(equipment, unit);
    if (matchedBar == null || totalWeightDisplay <= 0) {
      return const SizedBox.shrink();
    }
    final inv = inventory ?? GymPlateInventory(isUnlimited: true);
    final bar = inv.barWeightFor(equipment, unit);
    final solved = PlateInventoryEngine.solveLoad(
      targetWeight: totalWeightDisplay,
      barWeight: bar,
      inventory: inv,
      unit: unit,
    );
    final expanded = <double>[
      for (final p in solved.perSide)
        for (var i = 0; i < p.count; i++) p.plate,
    ];
    if (expanded.isEmpty) return const SizedBox.shrink();
    return PlateStackGraphic(
      key: key,
      perSidePlates: expanded,
      unit: unit,
      maxHeight: maxHeight,
      showLabels: showLabels,
      mirrored: mirrored,
    );
  }

  Widget _buildPlate(double plate, int idx) {
    final color = plateColorFor(plate, unit);
    final height = (maxHeight * plateHeightFactor(plate, unit)).clamp(10.0, maxHeight);
    final showText = showLabels && maxHeight >= 34;
    final width = showText
        ? (maxHeight * 0.42).clamp(18.0, 28.0)
        : (maxHeight * 0.24).clamp(6.0, 14.0);
    final label = WorkoutLogic.formatNum(plate);

    return Container(
      key: ValueKey('plate_${unit}_${label}_$idx'),
      width: width,
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular((width * 0.22).clamp(2.0, 5.0)),
        border: Border.all(color: Colors.black26, width: 0.8),
      ),
      alignment: Alignment.center,
      child: showText
          ? FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: _isLightPlate(color) ? Colors.black87 : Colors.white,
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildCollar() => Container(
        width: (maxHeight * 0.14).clamp(4.0, 8.0),
        height: (maxHeight * 0.34).clamp(8.0, 18.0),
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          color: const Color(0xFF6B7280),
          borderRadius: BorderRadius.circular(2),
          border: Border.all(color: Colors.black26, width: 0.6),
        ),
      );

  Widget _buildShaft(double width) => Container(
        width: width,
        height: (maxHeight * 0.16).clamp(3.0, 8.0),
        decoration: BoxDecoration(
          color: const Color(0xFF9CA3AF),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.black12, width: 0.6),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (perSidePlates.isEmpty) return const SizedBox.shrink();
    final sorted = List<double>.from(perSidePlates)..sort((a, b) => b.compareTo(a));
    final rightSide = [
      for (var i = 0; i < sorted.length; i++) _buildPlate(sorted[i], i),
    ];
    final leftSide = mirrored
        ? [
            for (var i = sorted.length - 1; i >= 0; i--)
              _buildPlate(sorted[i], i + sorted.length),
          ]
        : const <Widget>[];

    final sleeveEndWidth = (maxHeight * 0.24).clamp(6.0, 14.0);
    final shaftWidth = mirrored
        ? (maxHeight * 0.72).clamp(24.0, 48.0)
        : (maxHeight * 0.22).clamp(6.0, 12.0);

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: mirrored ? Alignment.center : Alignment.centerLeft,
      child: SizedBox(
        height: maxHeight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (mirrored) ...[
              _buildShaft(sleeveEndWidth),
              ...leftSide,
              _buildCollar(),
              _buildShaft(shaftWidth),
              _buildCollar(),
              ...rightSide,
              _buildShaft(sleeveEndWidth),
            ] else ...[
              _buildShaft(shaftWidth),
              _buildCollar(),
              ...rightSide,
              _buildShaft(sleeveEndWidth),
            ],
          ],
        ),
      ),
    );
  }
}

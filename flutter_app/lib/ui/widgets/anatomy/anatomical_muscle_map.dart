import 'package:flutter/material.dart';

/// All 22 canonical muscle tokens used across the 557-exercise catalog (`#227`).
const List<String> kCanonicalMuscleTokens = [
  'abductors',
  'abs',
  'adductors',
  'biceps',
  'calves',
  'chest',
  'erectors',
  'forearms',
  'front_delts',
  'glutes',
  'hamstrings',
  'hip_flexors',
  'lats',
  'mid_back',
  'neck',
  'obliques',
  'quads',
  'rear_delts',
  'side_delts',
  'traps',
  'triceps',
  'upper_back',
];

Path _rrect(double x, double y, double w, double h, [double r = 4]) =>
    Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)));

Path _mirror(Path left, Path right) => Path()
  ..addPath(left, Offset.zero)
  ..addPath(right, Offset.zero);

/// Normalized `100 × 220` anterior (front) muscle region paths.
Map<String, Path> buildAnteriorMusclePaths() => {
      'neck': _rrect(44, 30, 12, 10, 3),
      'traps': _mirror(_rrect(32, 36, 13, 8, 3), _rrect(55, 36, 13, 8, 3)),
      'front_delts': _mirror(_rrect(24, 44, 11, 13, 5), _rrect(65, 44, 11, 13, 5)),
      'side_delts': _mirror(_rrect(17, 45, 7, 14, 4), _rrect(76, 45, 7, 14, 4)),
      'chest': _mirror(_rrect(34, 45, 15, 18, 5), _rrect(51, 45, 15, 18, 5)),
      'biceps': _mirror(_rrect(17, 61, 10, 22, 5), _rrect(73, 61, 10, 22, 5)),
      'forearms': _mirror(_rrect(14, 85, 9, 24, 4), _rrect(77, 85, 9, 24, 4)),
      'abs': _rrect(40, 65, 20, 34, 4),
      'obliques': _mirror(_rrect(31, 66, 8, 31, 4), _rrect(61, 66, 8, 31, 4)),
      'hip_flexors': _mirror(_rrect(35, 101, 13, 10, 4), _rrect(52, 101, 13, 10, 4)),
      'adductors': _mirror(_rrect(42, 114, 7, 36, 3), _rrect(51, 114, 7, 36, 3)),
      'abductors': _mirror(_rrect(26, 106, 8, 22, 4), _rrect(66, 106, 8, 22, 4)),
      'quads': _mirror(_rrect(30, 113, 12, 42, 5), _rrect(58, 113, 12, 42, 5)),
      'calves': _mirror(_rrect(31, 162, 11, 38, 5), _rrect(58, 162, 11, 38, 5)),
    };

/// Normalized `100 × 220` posterior (back) muscle region paths.
Map<String, Path> buildPosteriorMusclePaths() => {
      'neck': _rrect(44, 30, 12, 10, 3),
      'traps': _rrect(35, 36, 30, 14, 5),
      'rear_delts': _mirror(_rrect(21, 44, 12, 13, 5), _rrect(67, 44, 12, 13, 5)),
      'upper_back': _rrect(35, 51, 30, 13, 4),
      'mid_back': _rrect(39, 65, 22, 16, 4),
      'lats': _mirror(_rrect(29, 55, 10, 31, 4), _rrect(61, 55, 10, 31, 4)),
      'triceps': _mirror(_rrect(17, 59, 10, 24, 5), _rrect(73, 59, 10, 24, 5)),
      'forearms': _mirror(_rrect(14, 85, 9, 24, 4), _rrect(77, 85, 9, 24, 4)),
      'erectors': _rrect(41, 82, 18, 18, 4),
      'glutes': _mirror(_rrect(30, 101, 19, 18, 7), _rrect(51, 101, 19, 18, 7)),
      'hamstrings': _mirror(_rrect(31, 121, 15, 34, 5), _rrect(54, 121, 15, 34, 5)),
      'calves': _mirror(_rrect(31, 162, 11, 38, 5), _rrect(58, 162, 11, 38, 5)),
    };

/// Returns the normalized muscle key at `(nx, ny)` in `0..100 × 0..220` space.
String? hitTestMuscleRegion(
  Offset normalizedPt,
  Map<String, Path> paths,
) {
  for (final entry in paths.entries) {
    if (entry.value.contains(normalizedPt)) return entry.key;
  }
  return null;
}

/// Zero-dependency interactive anterior + posterior vector muscle map (`#227`).
///
/// Supports two modes:
/// 1. **Target Mode** (Exercise Detail): highlights `primaryMuscles` and
///    `secondaryMuscles`.
/// 2. **Heatmap Mode** (Trends): paints each muscle from `muscleColors` and
///    fires `onSelectMuscle` on tap.
class AnatomicalMuscleMap extends StatelessWidget {
  const AnatomicalMuscleMap({
    super.key,
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
    this.muscleColors = const {},
    this.selectedMuscle,
    this.onSelectMuscle,
    this.height = 240,
    this.showLegend = true,
  });

  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
  final Map<String, Color> muscleColors;
  final String? selectedMuscle;
  final ValueChanged<String>? onSelectMuscle;
  final double height;
  final bool showLegend;

  bool get _isHeatmapMode => muscleColors.isNotEmpty || onSelectMuscle != null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final anterior = buildAnteriorMusclePaths();
    final posterior = buildPosteriorMusclePaths();

    final primarySet = primaryMuscles.toSet();
    final secondarySet = secondaryMuscles.toSet();

    Color colorFor(String muscle) {
      if (muscleColors.containsKey(muscle)) return muscleColors[muscle]!;
      if (primarySet.contains(muscle)) return scheme.primary;
      if (secondarySet.contains(muscle)) {
        return scheme.primary.withValues(alpha: 0.38);
      }
      return scheme.surfaceContainerHighest;
    }

    Widget buildFigure({
      required String label,
      required Map<String, Path> paths,
      required Key key,
    }) {
      return Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 100 / 220,
                child: LayoutBuilder(
                  builder: (ctx, constraints) {
                    final scaleX = constraints.maxWidth / 100.0;
                    final scaleY = constraints.maxHeight / 220.0;
                    return GestureDetector(
                      key: key,
                      behavior: HitTestBehavior.opaque,
                      onTapUp: onSelectMuscle == null
                          ? null
                          : (details) {
                              final local = details.localPosition;
                              final norm = Offset(local.dx / scaleX, local.dy / scaleY);
                              final hit = hitTestMuscleRegion(norm, paths);
                              if (hit != null) onSelectMuscle!(hit);
                            },
                      child: CustomPaint(
                        painter: _MuscleFigurePainter(
                          paths: paths,
                          colorFor: colorFor,
                          paintSignature:
                              '${primaryMuscles.join(",")}|${secondaryMuscles.join(",")}|${muscleColors.entries.map((e) => "${e.key}:${e.value.toARGB32()}").join(",")}',
                          selectedMuscle: selectedMuscle,
                          outlineColor: scheme.outlineVariant,
                          headColor: scheme.surfaceContainerHighest,
                          highlightBorder: scheme.onSurface,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height, maxWidth: 320),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              buildFigure(
                label: 'FRONT',
                paths: anterior,
                key: const ValueKey('muscle_map_front'),
              ),
              const SizedBox(width: 12),
              buildFigure(
                label: 'BACK',
                paths: posterior,
                key: const ValueKey('muscle_map_back'),
              ),
            ],
          ),
        ),
        if (showLegend) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: _isHeatmapMode
                ? const [
                    _LegendDot(color: Color(0xFF58A6FF), label: '< MEV'),
                    _LegendDot(color: Color(0xFF3FB950), label: 'MEV–MAV'),
                    _LegendDot(color: Color(0xFFF4A261), label: 'MAV–MRV'),
                    _LegendDot(color: Color(0xFFF85149), label: '> MRV'),
                  ]
                : [
                    _LegendDot(color: scheme.primary, label: 'Primary'),
                    _LegendDot(
                      color: scheme.primary.withValues(alpha: 0.38),
                      label: 'Secondary',
                    ),
                  ],
          ),
        ],
      ],
    );
  }
}

class _MuscleFigurePainter extends CustomPainter {
  _MuscleFigurePainter({
    required this.paths,
    required this.colorFor,
    required this.paintSignature,
    required this.selectedMuscle,
    required this.outlineColor,
    required this.headColor,
    required this.highlightBorder,
  });

  final Map<String, Path> paths;
  final Color Function(String muscle) colorFor;
  final String paintSignature;
  final String? selectedMuscle;
  final Color outlineColor;
  final Color headColor;
  final Color highlightBorder;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100.0, size.height / 220.0);

    // Subtle head silhouette
    final headPaint = Paint()..color = headColor;
    final headBorder = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawOval(const Rect.fromLTWH(40, 6, 20, 23), headPaint);
    canvas.drawOval(const Rect.fromLTWH(40, 6, 20, 23), headBorder);

    // Draw feet hints
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(30, 202, 13, 8), const Radius.circular(3)),
      headPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(57, 202, 13, 8), const Radius.circular(3)),
      headPaint,
    );

    for (final entry in paths.entries) {
      final isSelected = entry.key == selectedMuscle;
      final fill = Paint()..color = colorFor(entry.key);
      final stroke = Paint()
        ..color = isSelected ? highlightBorder : outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.0 : 0.9;
      canvas.drawPath(entry.value, fill);
      canvas.drawPath(entry.value, stroke);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MuscleFigurePainter oldDelegate) =>
      oldDelegate.paintSignature != paintSignature ||
      oldDelegate.selectedMuscle != selectedMuscle ||
      oldDelegate.outlineColor != outlineColor;
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }
}

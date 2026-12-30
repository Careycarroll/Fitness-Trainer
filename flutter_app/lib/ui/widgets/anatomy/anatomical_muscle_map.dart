import 'package:flutter/material.dart';

/// All 22 canonical muscle tokens used across the 561-exercise catalog (`#227`).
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

/// Mirrors a single left-side closed path horizontally across `x = 50.0`
/// and combines both halves into one `Path`.
Path _symPair(void Function(Path p, double Function(double x) mx) drawHalf) {
  final path = Path();
  drawHalf(path, (x) => x);
  drawHalf(path, (x) => 100.0 - x);
  return path;
}

/// Full athletic human body silhouette in `100 × 220` normalized space.
Path _buildBodySilhouettePath() {
  final p = Path()
    ..moveTo(50, 5)
    // Left half: head -> neck -> shoulder -> arm -> hand -> torso -> leg -> foot -> inner thigh
    ..cubicTo(43, 5, 39.5, 10, 39.5, 16.5)
    ..cubicTo(39.5, 22.5, 42.5, 27.5, 45, 29.2)
    ..lineTo(44.5, 33.5)
    ..cubicTo(40, 36, 33, 38.5, 27, 40.5)
    ..cubicTo(21.5, 42.5, 18, 46.5, 17, 52.5)
    ..cubicTo(16, 58, 15, 66, 14, 74)
    ..cubicTo(13.5, 78, 12.5, 81, 11.5, 85)
    ..cubicTo(10, 91, 9, 99, 8.5, 106)
    ..cubicTo(7, 109, 6.2, 114, 7.5, 118.5)
    ..cubicTo(8.5, 121.5, 11.5, 121.5, 13, 118)
    ..cubicTo(14.5, 114.5, 14.5, 110, 14.5, 107)
    ..cubicTo(16.5, 100, 19, 91, 20.5, 83)
    ..cubicTo(22.5, 75, 24.5, 66, 26.5, 59)
    ..cubicTo(27.5, 65, 29.5, 75, 32, 85)
    ..cubicTo(33, 90, 32.5, 95, 30.5, 100)
    ..cubicTo(27.5, 107, 26.5, 116, 27.5, 127)
    ..cubicTo(28.5, 137, 30.5, 147, 31.8, 154)
    ..cubicTo(32.2, 158, 31.5, 161, 30.8, 165)
    ..cubicTo(29.5, 171, 29.5, 178, 31.2, 186)
    ..cubicTo(32.5, 192, 33.8, 198, 34, 203)
    ..cubicTo(32, 206, 29.5, 210, 30.5, 213)
    ..cubicTo(31.8, 215.5, 38.5, 215.5, 40.5, 213)
    ..cubicTo(42, 211, 41.5, 206, 41, 203)
    ..cubicTo(41.5, 196, 43.2, 188, 44.2, 179)
    ..cubicTo(44.8, 172, 44.2, 165, 43.2, 158)
    ..cubicTo(43, 153, 44.5, 145, 46, 135)
    ..cubicTo(47.5, 125, 48.5, 116, 49.2, 109)
    ..quadraticBezierTo(49.6, 107.5, 50, 107.5)
    // Right half (exact mirror in reverse)
    ..quadraticBezierTo(50.4, 107.5, 50.8, 109)
    ..cubicTo(51.5, 116, 52.5, 125, 54, 135)
    ..cubicTo(55.5, 145, 57, 153, 56.8, 158)
    ..cubicTo(55.8, 165, 55.2, 172, 55.8, 179)
    ..cubicTo(56.8, 188, 58.5, 196, 59, 203)
    ..cubicTo(58.5, 206, 58, 211, 59.5, 213)
    ..cubicTo(61.5, 215.5, 68.2, 215.5, 69.5, 213)
    ..cubicTo(70.5, 210, 68, 206, 66, 203)
    ..cubicTo(66.2, 198, 67.5, 192, 68.8, 186)
    ..cubicTo(70.5, 178, 70.5, 171, 69.2, 165)
    ..cubicTo(68.5, 161, 67.8, 158, 68.2, 154)
    ..cubicTo(69.5, 147, 71.5, 137, 72.5, 127)
    ..cubicTo(73.5, 116, 72.5, 107, 69.5, 100)
    ..cubicTo(67.5, 95, 67, 90, 68, 85)
    ..cubicTo(70.5, 75, 72.5, 65, 73.5, 59)
    ..cubicTo(75.5, 66, 77.5, 75, 79.5, 83)
    ..cubicTo(81, 91, 83.5, 100, 85.5, 107)
    ..cubicTo(85.5, 110, 85.5, 114.5, 87, 118)
    ..cubicTo(88.5, 121.5, 91.5, 121.5, 92.5, 118.5)
    ..cubicTo(93.8, 114, 93, 109, 91.5, 106)
    ..cubicTo(91, 99, 90, 91, 88.5, 85)
    ..cubicTo(87.5, 81, 86.5, 78, 86, 74)
    ..cubicTo(85, 66, 84, 58, 83, 52.5)
    ..cubicTo(82, 46.5, 78.5, 42.5, 73, 40.5)
    ..cubicTo(67, 38.5, 60, 36, 55.5, 33.5)
    ..lineTo(55, 29.2)
    ..cubicTo(57.5, 27.5, 60.5, 22.5, 60.5, 16.5)
    ..cubicTo(60.5, 10, 57, 5, 50, 5)
    ..close();
  return p;
}

/// Normalized `100 × 220` sculpted anterior (front) muscle region paths.
Map<String, Path> buildAnteriorMusclePaths() => {
      'neck': Path()
        ..moveTo(45.2, 29.5)
        ..lineTo(54.8, 29.5)
        ..lineTo(55.8, 36.5)
        ..quadraticBezierTo(50, 39, 44.2, 36.5)
        ..close(),
      'traps': _symPair((p, mx) {
        p
          ..moveTo(mx(44.2), 33.5)
          ..cubicTo(mx(41), 36.2, mx(35), 38.8, mx(29.5), 40.5)
          ..cubicTo(mx(33), 42.2, mx(39), 42.5, mx(44.5), 39.5)
          ..close();
      }),
      'side_delts': _symPair((p, mx) {
        p
          ..moveTo(mx(26.5), 41.2)
          ..cubicTo(mx(21.5), 43, mx(18.2), 47, mx(17.5), 53.5)
          ..cubicTo(mx(17.2), 57, mx(18.5), 59, mx(20.5), 58)
          ..cubicTo(mx(21.5), 53, mx(23), 47, mx(26.5), 41.2)
          ..close();
      }),
      'front_delts': _symPair((p, mx) {
        p
          ..moveTo(mx(27.5), 41.2)
          ..cubicTo(mx(24), 46.5, mx(22), 52.5, mx(21.5), 57.5)
          ..cubicTo(mx(24.5), 58.2, mx(28), 56.5, mx(30.2), 51.5)
          ..cubicTo(mx(31.5), 47.5, mx(31.2), 43.2, mx(27.5), 41.2)
          ..close();
      }),
      'chest': _symPair((p, mx) {
        p
          ..moveTo(mx(49.2), 44.2)
          ..cubicTo(mx(43.5), 42.2, mx(35.5), 42.2, mx(31.5), 44.6)
          ..cubicTo(mx(30.4), 48.5, mx(29.6), 54.5, mx(31.5), 58.8)
          ..cubicTo(mx(35), 61.8, mx(43.5), 62.2, mx(49.2), 58.8)
          ..close();
      }),
      'biceps': _symPair((p, mx) {
        p
          ..moveTo(mx(20.8), 59.5)
          ..cubicTo(mx(18.2), 63, mx(16.5), 70, mx(16.2), 77.5)
          ..cubicTo(mx(17.8), 80.5, mx(20.5), 80.2, mx(22.5), 76.5)
          ..cubicTo(mx(24.5), 71, mx(25.5), 64.5, mx(25.5), 60)
          ..quadraticBezierTo(mx(23), 58.5, mx(20.8), 59.5)
          ..close();
      }),
      'forearms': _symPair((p, mx) {
        p
          ..moveTo(mx(14.8), 81.5)
          ..cubicTo(mx(12.2), 86, mx(10.5), 95, mx(9.6), 104.5)
          ..cubicTo(mx(10.8), 106.5, mx(13.2), 106.2, mx(14.2), 104)
          ..cubicTo(mx(16.2), 96.5, mx(18.5), 89, mx(19.6), 82.5)
          ..quadraticBezierTo(mx(17.2), 80, mx(14.8), 81.5)
          ..close();
      }),
      'abs': Path()
        ..moveTo(42.5, 62.5)
        ..quadraticBezierTo(50, 61.2, 57.5, 62.5)
        ..cubicTo(58.2, 72, 57.5, 84, 55.2, 96.5)
        ..quadraticBezierTo(50, 100.5, 44.8, 96.5)
        ..cubicTo(42.5, 84, 41.8, 72, 42.5, 62.5)
        ..close(),
      'obliques': _symPair((p, mx) {
        p
          ..moveTo(mx(30.8), 62.5)
          ..cubicTo(mx(34.5), 61.8, mx(38.5), 62.2, mx(40.8), 63.5)
          ..cubicTo(mx(40.5), 73, mx(41.2), 84, mx(43.2), 95.5)
          ..cubicTo(mx(39), 95, mx(34.8), 92.8, mx(32.5), 88)
          ..cubicTo(mx(30.8), 80, mx(29.8), 70, mx(30.8), 62.5)
          ..close();
      }),
      'hip_flexors': _symPair((p, mx) {
        p
          ..moveTo(mx(33.5), 94.5)
          ..cubicTo(mx(37.5), 96.5, mx(42), 98.5, mx(46.5), 102.5)
          ..cubicTo(mx(45.5), 106.5, mx(42), 108.5, mx(37.5), 107.2)
          ..cubicTo(mx(34.5), 104.5, mx(33), 99.5, mx(33.5), 94.5)
          ..close();
      }),
      'abductors': _symPair((p, mx) {
        p
          ..moveTo(mx(30.5), 100.5)
          ..cubicTo(mx(28.2), 106, mx(27.6), 114, mx(28.5), 122.5)
          ..cubicTo(mx(30.8), 122.5, mx(32.5), 118, mx(33.2), 111.5)
          ..cubicTo(mx(33.5), 106.5, mx(32.5), 102.5, mx(30.5), 100.5)
          ..close();
      }),
      'quads': _symPair((p, mx) {
        p
          ..moveTo(mx(34.5), 109)
          ..cubicTo(mx(31.2), 115, mx(29.2), 126, mx(30.5), 139.5)
          ..cubicTo(mx(31.5), 148, mx(34.2), 154, mx(38.2), 154.5)
          ..cubicTo(mx(41.8), 154.2, mx(43.2), 147, mx(43.2), 138)
          ..cubicTo(mx(43.2), 126, mx(42.2), 115, mx(40.5), 109.5)
          ..quadraticBezierTo(mx(37.5), 107.8, mx(34.5), 109)
          ..close();
      }),
      'adductors': _symPair((p, mx) {
        p
          ..moveTo(mx(42.2), 109.5)
          ..cubicTo(mx(44.8), 109.2, mx(47.2), 110, mx(48.2), 112.5)
          ..cubicTo(mx(47.2), 122, mx(45.8), 133, mx(43.8), 143.5)
          ..cubicTo(mx(43.2), 135, mx(43.5), 121, mx(42.2), 109.5)
          ..close();
      }),
      'calves': _symPair((p, mx) {
        p
          ..moveTo(mx(32.5), 163)
          ..cubicTo(mx(30.2), 170, mx(30.5), 179, mx(32.8), 189)
          ..cubicTo(mx(34.2), 194.5, mx(35.8), 198, mx(37.8), 198)
          ..cubicTo(mx(39.8), 198, mx(41.2), 193, mx(42.4), 186)
          ..cubicTo(mx(43.8), 177, mx(43.6), 169, mx(41.8), 163)
          ..quadraticBezierTo(mx(37.2), 160.5, mx(32.5), 163)
          ..close();
      }),
    };

/// Normalized `100 × 220` sculpted posterior (back) muscle region paths.
Map<String, Path> buildPosteriorMusclePaths() => {
      'neck': Path()
        ..moveTo(45.2, 28.5)
        ..lineTo(54.8, 28.5)
        ..lineTo(55.5, 34.5)
        ..quadraticBezierTo(50, 36, 44.5, 34.5)
        ..close(),
      'traps': Path()
        ..moveTo(45, 34.5)
        ..quadraticBezierTo(50, 33.5, 55, 34.5)
        ..cubicTo(60, 37.5, 66, 39.6, 69.5, 41.5)
        ..cubicTo(65, 46, 58, 52, 54, 60.5)
        ..quadraticBezierTo(50, 62.5, 46, 60.5)
        ..cubicTo(42, 52, 35, 46, 30.5, 41.5)
        ..cubicTo(34, 39.6, 40, 37.5, 45, 34.5)
        ..close(),
      'rear_delts': _symPair((p, mx) {
        p
          ..moveTo(mx(26.5), 41.5)
          ..cubicTo(mx(21), 43.5, mx(18), 48, mx(17.8), 54.5)
          ..cubicTo(mx(21.5), 56.5, mx(26.5), 55, mx(29.8), 50.5)
          ..cubicTo(mx(31.2), 46.8, mx(30.2), 43, mx(26.5), 41.5)
          ..close();
      }),
      'upper_back': _symPair((p, mx) {
        p
          ..moveTo(mx(31.5), 46.5)
          ..cubicTo(mx(35), 48, mx(39.5), 51, mx(43.5), 56.5)
          ..cubicTo(mx(41.5), 61, mx(36.5), 62.2, mx(32), 59.5)
          ..cubicTo(mx(29.5), 56, mx(29.5), 50.5, mx(31.5), 46.5)
          ..close();
      }),
      'mid_back': Path()
        ..moveTo(43.5, 61.5)
        ..quadraticBezierTo(50, 64, 56.5, 61.5)
        ..cubicTo(58.5, 66.5, 58, 72.5, 55.5, 76.5)
        ..quadraticBezierTo(50, 78, 44.5, 76.5)
        ..cubicTo(42, 72.5, 41.5, 66.5, 43.5, 61.5)
        ..close(),
      'lats': _symPair((p, mx) {
        p
          ..moveTo(mx(27.8), 56.5)
          ..cubicTo(mx(32), 60.5, mx(37.5), 63, mx(41.2), 65.5)
          ..cubicTo(mx(40.5), 74, mx(41.5), 81.5, mx(43.2), 86.5)
          ..cubicTo(mx(38.5), 86.5, mx(34), 83.5, mx(31.8), 77.5)
          ..cubicTo(mx(29.2), 70.5, mx(27.5), 62.5, mx(27.8), 56.5)
          ..close();
      }),
      'triceps': _symPair((p, mx) {
        p
          ..moveTo(mx(19.5), 57.5)
          ..cubicTo(mx(17.2), 62.5, mx(16), 70, mx(15.8), 78)
          ..cubicTo(mx(17.8), 80.5, mx(20.8), 79.8, mx(22.8), 75.5)
          ..cubicTo(mx(24.8), 70, mx(25.8), 63.5, mx(25.2), 58.5)
          ..quadraticBezierTo(mx(22.2), 56.5, mx(19.5), 57.5)
          ..close();
      }),
      'forearms': _symPair((p, mx) {
        p
          ..moveTo(mx(14.8), 81.5)
          ..cubicTo(mx(12.2), 86, mx(10.5), 95, mx(9.6), 104.5)
          ..cubicTo(mx(10.8), 106.5, mx(13.2), 106.2, mx(14.2), 104)
          ..cubicTo(mx(16.2), 96.5, mx(18.5), 89, mx(19.6), 82.5)
          ..quadraticBezierTo(mx(17.2), 80, mx(14.8), 81.5)
          ..close();
      }),
      'erectors': Path()
        ..moveTo(44, 78.5)
        ..quadraticBezierTo(50, 79.5, 56, 78.5)
        ..cubicTo(57.2, 84.5, 57.5, 91.5, 55.5, 96.5)
        ..quadraticBezierTo(50, 98.5, 44.5, 96.5)
        ..cubicTo(42.5, 91.5, 42.8, 84.5, 44, 78.5)
        ..close(),
      'glutes': _symPair((p, mx) {
        p
          ..moveTo(mx(49.2), 99.5)
          ..cubicTo(mx(44.5), 97.5, mx(36.5), 97.5, mx(31.8), 100.8)
          ..cubicTo(mx(28.5), 105, mx(28), 112.5, mx(30.8), 117.5)
          ..cubicTo(mx(35.5), 121.2, mx(44.5), 120.5, mx(49.2), 115.5)
          ..close();
      }),
      'hamstrings': _symPair((p, mx) {
        p
          ..moveTo(mx(31.5), 120.5)
          ..cubicTo(mx(29.8), 129, mx(30.8), 141, mx(33.5), 152.5)
          ..cubicTo(mx(36.5), 155, mx(40.5), 154.5, mx(42.8), 151)
          ..cubicTo(mx(45.2), 141, mx(46.8), 129.5, mx(47.2), 120.5)
          ..quadraticBezierTo(mx(39.2), 122.5, mx(31.5), 120.5)
          ..close();
      }),
      'calves': _symPair((p, mx) {
        p
          ..moveTo(mx(32.2), 162.5)
          ..cubicTo(mx(29.8), 169.5, mx(30.5), 178.5, mx(33.2), 188.5)
          ..cubicTo(mx(34.8), 194, mx(36.2), 198, mx(37.8), 198)
          ..cubicTo(mx(39.4), 198, mx(40.8), 193.5, mx(42.2), 187)
          ..cubicTo(mx(44.2), 178, mx(44.2), 169, mx(42.2), 162.5)
          ..cubicTo(mx(39.5), 160, mx(35), 160, mx(32.2), 162.5)
          ..close();
      }),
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
      required bool isAnterior,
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
                          isAnterior: isAnterior,
                          colorFor: colorFor,
                          paintSignature:
                              '${primaryMuscles.join(",")}|${secondaryMuscles.join(",")}|${muscleColors.entries.map((e) => "${e.key}:${e.value.toARGB32()}").join(",")}',
                          selectedMuscle: selectedMuscle,
                          outlineColor: scheme.outlineVariant,
                          silhouetteFill: scheme.surfaceContainerHigh,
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
                isAnterior: true,
                key: const ValueKey('muscle_map_front'),
              ),
              const SizedBox(width: 12),
              buildFigure(
                label: 'BACK',
                paths: posterior,
                isAnterior: false,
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
    required this.isAnterior,
    required this.colorFor,
    required this.paintSignature,
    required this.selectedMuscle,
    required this.outlineColor,
    required this.silhouetteFill,
    required this.highlightBorder,
  });

  static final Path _silhouette = _buildBodySilhouettePath();

  final Map<String, Path> paths;
  final bool isAnterior;
  final Color Function(String muscle) colorFor;
  final String paintSignature;
  final String? selectedMuscle;
  final Color outlineColor;
  final Color silhouetteFill;
  final Color highlightBorder;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100.0, size.height / 220.0);

    // Unified athletic body silhouette underlay
    final bodyFill = Paint()..color = silhouetteFill;
    final bodyOutline = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(_silhouette, bodyFill);
    canvas.drawPath(_silhouette, bodyOutline);

    // Sculpted muscle region overlays
    for (final entry in paths.entries) {
      final isSelected = entry.key == selectedMuscle;
      final fill = Paint()..color = colorFor(entry.key);
      final stroke = Paint()
        ..color = isSelected
            ? highlightBorder
            : outlineColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 1.9 : 0.75
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(entry.value, fill);
      canvas.drawPath(entry.value, stroke);
    }

    // Subtle anatomical accent lines (linea alba / ab packs on front, spine + calf split on back)
    final detailStroke = Paint()
      ..color = outlineColor.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..strokeCap = StrokeCap.round;

    if (isAnterior) {
      // Linea alba & tendinous intersections across abs
      canvas.drawLine(const Offset(50, 63.5), const Offset(50, 96.5), detailStroke);
      canvas.drawLine(const Offset(43.8, 70.5), const Offset(56.2, 70.5), detailStroke);
      canvas.drawLine(const Offset(44.2, 78.5), const Offset(55.8, 78.5), detailStroke);
      canvas.drawLine(const Offset(45.0, 86.5), const Offset(55.0, 86.5), detailStroke);
    } else {
      // Subtle vertebral spine centerline
      canvas.drawLine(const Offset(50, 36.5), const Offset(50, 96.5), detailStroke);
      // Twin-headed gastrocnemius split hint on posterior calves
      canvas.drawLine(const Offset(37.5, 165), const Offset(37.5, 178), detailStroke);
      canvas.drawLine(const Offset(62.5, 165), const Offset(62.5, 178), detailStroke);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MuscleFigurePainter oldDelegate) =>
      oldDelegate.isAnterior != isAnterior ||
      oldDelegate.paintSignature != paintSignature ||
      oldDelegate.selectedMuscle != selectedMuscle ||
      oldDelegate.outlineColor != outlineColor ||
      oldDelegate.silhouetteFill != silhouetteFill;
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

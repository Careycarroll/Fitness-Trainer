import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../engine/trends_analytics.dart';

Widget _emptyState(String msg) => SizedBox(
      height: 140,
      child: Center(child: Text(msg, textAlign: TextAlign.center)),
    );

class TrendLineChart extends StatelessWidget {
  const TrendLineChart({
    super.key,
    required this.points,
    this.fillArea = false,
    this.height = 170,
    this.color,
  });

  final List<TrendPoint> points;
  final bool fillArea;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return _emptyState('Log at least 2 sessions for a chart.');
    final c = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          gridData: const FlGridData(show: true),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              isCurved: true,
              color: c,
              barWidth: 3,
              belowBarData: BarAreaData(
                show: fillArea,
                color: c.withValues(alpha: 0.2),
              ),
              spots: [
                for (var i = 0; i < points.length; i++)
                  FlSpot(i.toDouble(), points[i].value),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class TrendBarChart extends StatelessWidget {
  const TrendBarChart({super.key, required this.points, this.height = 170, this.color});
  final List<TrendPoint> points;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No data for this period.');
    final c = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          gridData: const FlGridData(show: true),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          barGroups: [
            for (var i = 0; i < points.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: points[i].value,
                    color: c,
                    width: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class TrendLollipopChart extends StatelessWidget {
  const TrendLollipopChart({super.key, required this.points, this.height = 170});
  final List<TrendPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No data for this period.');
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _LollipopPainter(points, color)),
    );
  }
}

class _LollipopPainter extends CustomPainter {
  _LollipopPainter(this.points, this.color);
  final List<TrendPoint> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final maxV = points.map((e) => e.value).reduce(math.max).clamp(1.0, double.infinity);
    final step = size.width / (points.length + 1);
    final stemPaint = Paint()..color = color.withValues(alpha: 0.6)..strokeWidth = 3;
    final dotPaint = Paint()..color = color;
    for (var i = 0; i < points.length; i++) {
      final x = step * (i + 1);
      final y = size.height - 12 - (points[i].value / maxV) * (size.height - 28);
      canvas.drawLine(Offset(x, size.height - 12), Offset(x, y), stemPaint);
      canvas.drawCircle(Offset(x, y), 5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LollipopPainter old) => old.points != points || old.color != color;
}

class TrendWaterfallChart extends StatelessWidget {
  const TrendWaterfallChart({super.key, required this.points, this.height = 170});
  final List<TrendPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return _emptyState('Need at least 2 sessions for deltas.');
    final deltas = [
      for (var i = 1; i < points.length; i++) points[i].value - points[i - 1].value,
    ];
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _WaterfallPainter(deltas)),
    );
  }
}

class _WaterfallPainter extends CustomPainter {
  _WaterfallPainter(this.deltas);
  final List<double> deltas;

  @override
  void paint(Canvas canvas, Size size) {
    final maxAbs = deltas.map((d) => d.abs()).reduce(math.max).clamp(1.0, double.infinity);
    final midY = size.height / 2;
    final step = size.width / (deltas.length + 1);
    final zeroPaint = Paint()..color = Colors.grey.withValues(alpha: 0.4)..strokeWidth = 1;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), zeroPaint);
    for (var i = 0; i < deltas.length; i++) {
      final d = deltas[i];
      final h = (d / maxAbs) * (size.height * 0.42);
      final x = step * (i + 1);
      final paint = Paint()..color = d >= 0 ? const Color(0xFF3FB950) : const Color(0xFFEF4444);
      final rect = Rect.fromLTRB(x - 8, d >= 0 ? midY - h : midY, x + 8, d >= 0 ? midY : midY - h);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaterfallPainter old) => old.deltas != deltas;
}

class TrendComboChart extends StatelessWidget {
  const TrendComboChart({
    super.key,
    required this.primary,
    required this.overlay,
    this.height = 170,
  });

  final List<TrendPoint> primary;
  final List<TrendPoint> overlay;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (primary.length < 2) return _emptyState('Need at least 2 sessions for combo chart.');
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          if (overlay.isNotEmpty)
            BarChart(
              BarChartData(
                gridData: const FlGridData(show: false),
                titlesData: const FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: [
                  for (var i = 0; i < overlay.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: overlay[i].value,
                          color: scheme.primary.withValues(alpha: 0.25),
                          width: 12,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          TrendLineChart(points: primary, height: height, color: scheme.primary),
        ],
      ),
    );
  }
}

class TrendScatterChart extends StatelessWidget {
  const TrendScatterChart({super.key, required this.points, this.height = 170});
  final List<TrendPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No data points yet.');
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      child: ScatterChart(
        ScatterChartData(
          gridData: const FlGridData(show: true),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          scatterSpots: [
            for (var i = 0; i < points.length; i++)
              ScatterSpot(
                i.toDouble(),
                points[i].value,
                dotPainter: FlDotCirclePainter(radius: 6, color: color),
              ),
          ],
        ),
      ),
    );
  }
}

class TrendBoxRangeChart extends StatelessWidget {
  const TrendBoxRangeChart({super.key, required this.points, this.height = 170});
  final List<BoxRangePoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No sets recorded for this exercise.');
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _BoxPainter(points, color)),
    );
  }
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.points, this.color);
  final List<BoxRangePoint> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final minV = points.map((p) => p.min).reduce(math.min);
    final maxV = points.map((p) => p.max).reduce(math.max);
    final range = (maxV - minV).clamp(1.0, double.infinity);
    double yFor(double v) => size.height - 16 - ((v - minV) / range) * (size.height - 32);
    final step = size.width / (points.length + 1);
    final lineP = Paint()..color = color..strokeWidth = 2;
    final boxP = Paint()..color = color.withValues(alpha: 0.35);
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final x = step * (i + 1);
      canvas.drawLine(Offset(x, yFor(p.min)), Offset(x, yFor(p.max)), lineP);
      final rect = Rect.fromLTRB(x - 10, yFor(p.q3), x + 10, yFor(p.q1));
      canvas.drawRect(rect, boxP);
      canvas.drawRect(rect, lineP..style = PaintingStyle.stroke);
      lineP.style = PaintingStyle.fill;
      canvas.drawLine(Offset(x - 10, yFor(p.median)), Offset(x + 10, yFor(p.median)), lineP);
    }
  }

  @override
  bool shouldRepaint(covariant _BoxPainter old) => old.points != points || old.color != color;
}

class TrendBubbleChart extends StatelessWidget {
  const TrendBubbleChart({super.key, required this.points, this.height = 170});
  final List<BubblePoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No bubble data yet.');
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _BubblePainter(points, color)),
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.points, this.color);
  final List<BubblePoint> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final maxY = points.map((p) => p.y).reduce(math.max).clamp(1.0, double.infinity);
    final maxS = points.map((p) => p.size).reduce(math.max).clamp(1.0, double.infinity);
    final step = size.width / (points.length + 1);
    final fill = Paint()..color = color.withValues(alpha: 0.45);
    final stroke = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 1.5;
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final x = step * (i + 1);
      final y = size.height - 20 - (p.y / maxY) * (size.height - 40);
      final r = 6 + (p.size / maxS) * 14;
      canvas.drawCircle(Offset(x, y), r, fill);
      canvas.drawCircle(Offset(x, y), r, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _BubblePainter old) => old.points != points || old.color != color;
}

class TrendStackedBarChart extends StatelessWidget {
  const TrendStackedBarChart({super.key, required this.buckets, this.height = 170});
  final List<StackedBucket> buckets;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (buckets.isEmpty) return _emptyState('Log sets with RIR to see zones.');
    const colors = [Color(0xFFEF4444), Color(0xFFF0B429), Color(0xFF3FB950)];
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          gridData: const FlGridData(show: true),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          barGroups: [
            for (var i = 0; i < buckets.length; i++)
              () {
                var from = 0.0;
                final items = <BarChartRodStackItem>[];
                for (var s = 0; s < buckets[i].segments.length; s++) {
                  final val = buckets[i].segments[s];
                  items.add(BarChartRodStackItem(from, from + val, colors[s % colors.length]));
                  from += val;
                }
                return BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(toY: from, width: 16, rodStackItems: items),
                  ],
                );
              }(),
          ],
        ),
      ),
    );
  }
}

class TrendIntensityHistogram extends StatelessWidget {
  const TrendIntensityHistogram({super.key, required this.buckets, this.height = 170});
  final Map<String, double> buckets;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pts = buckets.entries.map((e) => TrendPoint(e.key, e.value)).toList();
    if (pts.every((p) => p.value == 0)) {
      return _emptyState('Log weighted sets to populate %1RM histogram.');
    }
    return TrendBarChart(points: pts, height: height);
  }
}

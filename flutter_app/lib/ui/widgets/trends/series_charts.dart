import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../engine/trends_analytics.dart';
import 'chart_chrome.dart';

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
    this.unit = '',
    this.showLabels = false,
  });

  final List<TrendPoint> points;
  final bool fillArea;
  final double height;
  final Color? color;
  final String unit;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return _emptyState('Log at least 2 sessions for a chart.');
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    final labels = [for (final p in points) shortChartDateLabel(p.label)];
    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          gridData: const FlGridData(show: true),
          titlesData: buildAxisTitles(
            context: context,
            showLabels: showLabels,
            bottomLabels: labels,
            unit: unit,
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => scheme.inverseSurface,
              getTooltipItems: (spots) => [
                for (final spot in spots)
                  () {
                    final idx = spot.x.round().clamp(0, points.length - 1);
                    final p = points[idx];
                    final txt =
                        '${shortChartDateLabel(p.label)} · ${formatCompactMetricValue(p.value, unit: unit)}';
                    return LineTooltipItem(
                      txt,
                      TextStyle(
                        color: scheme.onInverseSurface,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    );
                  }(),
              ],
            ),
          ),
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
  const TrendBarChart({
    super.key,
    required this.points,
    this.height = 170,
    this.color,
    this.unit = '',
    this.showLabels = false,
    this.alwaysShowBottomLabels = false,
  });

  final List<TrendPoint> points;
  final double height;
  final Color? color;
  final String unit;
  final bool showLabels;
  final bool alwaysShowBottomLabels;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No data for this period.');
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    final labels = [
      for (final p in points)
        alwaysShowBottomLabels ? p.label : shortChartDateLabel(p.label),
    ];
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          gridData: const FlGridData(show: true),
          titlesData: buildAxisTitles(
            context: context,
            showLabels: showLabels,
            bottomLabels: labels,
            unit: unit,
            alwaysShowBottom: alwaysShowBottomLabels,
          ),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => scheme.inverseSurface,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final idx = group.x.clamp(0, points.length - 1);
                final p = points[idx];
                return BarTooltipItem(
                  '${alwaysShowBottomLabels ? p.label : shortChartDateLabel(p.label)} · ${formatCompactMetricValue(p.value, unit: unit)}',
                  TextStyle(
                    color: scheme.onInverseSurface,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                );
              },
            ),
          ),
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
  const TrendLollipopChart({
    super.key,
    required this.points,
    this.height = 170,
    this.unit = '',
    this.showLabels = false,
  });

  final List<TrendPoint> points;
  final double height;
  final String unit;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No data for this period.');
    final color = Theme.of(context).colorScheme.primary;
    return HoverChartHost(
      height: height,
      resolveTooltip: (pos, size) {
        final step = size.width / (points.length + 1);
        final idx = ((pos.dx / step).round() - 1).clamp(0, points.length - 1);
        final p = points[idx];
        return '${shortChartDateLabel(p.label)} · ${formatCompactMetricValue(p.value, unit: unit)}';
      },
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
  const TrendWaterfallChart({
    super.key,
    required this.points,
    this.height = 170,
    this.unit = '',
    this.showLabels = false,
  });

  final List<TrendPoint> points;
  final double height;
  final String unit;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return _emptyState('Need at least 2 sessions for deltas.');
    final deltas = [
      for (var i = 1; i < points.length; i++) points[i].value - points[i - 1].value,
    ];
    return HoverChartHost(
      height: height,
      resolveTooltip: (pos, size) {
        final step = size.width / (deltas.length + 1);
        final idx = ((pos.dx / step).round() - 1).clamp(0, deltas.length - 1);
        final d = deltas[idx];
        final p = points[idx + 1];
        final sign = d >= 0 ? '+' : '';
        return '${shortChartDateLabel(p.label)} · $sign${formatCompactMetricValue(d, unit: unit)}';
      },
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
    this.primaryLabel = 'e1RM',
    this.overlayLabel = 'Volume',
    this.unit = '',
    this.showLabels = false,
  });

  final List<TrendPoint> primary;
  final List<TrendPoint> overlay;
  final double height;
  final String primaryLabel;
  final String overlayLabel;
  final String unit;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    if (primary.length < 2) return _emptyState('Need at least 2 sessions for combo chart.');
    final scheme = Theme.of(context).colorScheme;
    final labels = [for (final p in primary) shortChartDateLabel(p.label)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ChartLegend(
          items: [
            ChartLegendItem(color: scheme.primary, label: primaryLabel),
            ChartLegendItem(
              color: scheme.primary.withValues(alpha: 0.35),
              label: overlayLabel,
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: height,
          child: Stack(
            children: [
              if (overlay.isNotEmpty)
                BarChart(
                  BarChartData(
                    gridData: const FlGridData(show: false),
                    titlesData: const FlTitlesData(show: false),
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(enabled: false),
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
              LineChart(
                LineChartData(
                  gridData: const FlGridData(show: true),
                  titlesData: buildAxisTitles(
                    context: context,
                    showLabels: showLabels,
                    bottomLabels: labels,
                    unit: unit,
                  ),
                  borderData: FlBorderData(show: false),
                  lineTouchData: LineTouchData(
                    handleBuiltInTouches: true,
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => scheme.inverseSurface,
                      getTooltipItems: (spots) => [
                        for (final spot in spots)
                          () {
                            final idx = spot.x.round().clamp(0, primary.length - 1);
                            final p = primary[idx];
                            final ov = idx < overlay.length ? overlay[idx].value : null;
                            final line1 =
                                '${shortChartDateLabel(p.label)}\n$primaryLabel: ${formatCompactMetricValue(p.value, unit: unit)}';
                            final text = ov != null
                                ? '$line1\n$overlayLabel: ${formatCompactMetricValue(ov, unit: unit)}'
                                : line1;
                            return LineTooltipItem(
                              text,
                              TextStyle(
                                color: scheme.onInverseSurface,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            );
                          }(),
                      ],
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      color: scheme.primary,
                      barWidth: 3,
                      spots: [
                        for (var i = 0; i < primary.length; i++)
                          FlSpot(i.toDouble(), primary[i].value),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class TrendScatterChart extends StatelessWidget {
  const TrendScatterChart({
    super.key,
    required this.points,
    this.height = 170,
    this.unit = '',
    this.showLabels = false,
  });

  final List<TrendPoint> points;
  final double height;
  final String unit;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No data points yet.');
    final scheme = Theme.of(context).colorScheme;
    final color = scheme.primary;
    final labels = [for (final p in points) shortChartDateLabel(p.label)];
    return SizedBox(
      height: height,
      child: ScatterChart(
        ScatterChartData(
          gridData: const FlGridData(show: true),
          titlesData: buildAxisTitles(
            context: context,
            showLabels: showLabels,
            bottomLabels: labels,
            unit: unit,
          ),
          borderData: FlBorderData(show: false),
          scatterTouchData: ScatterTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: ScatterTouchTooltipData(
              getTooltipColor: (_) => scheme.inverseSurface,
              getTooltipItems: (spot) {
                final idx = spot.x.round().clamp(0, points.length - 1);
                final p = points[idx];
                return ScatterTooltipItem(
                  '${shortChartDateLabel(p.label)} · ${formatCompactMetricValue(p.value, unit: unit)}',
                  textStyle: TextStyle(
                    color: scheme.onInverseSurface,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                );
              },
            ),
          ),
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
  const TrendBoxRangeChart({
    super.key,
    required this.points,
    this.height = 170,
    this.unit = '',
    this.showLabels = false,
  });

  final List<BoxRangePoint> points;
  final double height;
  final String unit;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No sets recorded for this exercise.');
    final color = Theme.of(context).colorScheme.primary;
    return HoverChartHost(
      height: height,
      resolveTooltip: (pos, size) {
        final step = size.width / (points.length + 1);
        final idx = ((pos.dx / step).round() - 1).clamp(0, points.length - 1);
        final p = points[idx];
        return '${shortChartDateLabel(p.label)} · ${formatCompactMetricValue(p.min)} / ${formatCompactMetricValue(p.median)} / ${formatCompactMetricValue(p.max, unit: unit)}';
      },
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
  const TrendBubbleChart({
    super.key,
    required this.points,
    this.height = 170,
    this.unit = '',
    this.showLabels = false,
  });

  final List<BubblePoint> points;
  final double height;
  final String unit;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return _emptyState('No bubble data yet.');
    final color = Theme.of(context).colorScheme.primary;
    return HoverChartHost(
      height: height,
      resolveTooltip: (pos, size) {
        final step = size.width / (points.length + 1);
        final idx = ((pos.dx / step).round() - 1).clamp(0, points.length - 1);
        final p = points[idx];
        return '${shortChartDateLabel(p.label)} · avg ${formatCompactMetricValue(p.y, unit: unit)} · vol ${formatCompactMetricValue(p.size)}';
      },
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
  const TrendStackedBarChart({
    super.key,
    required this.buckets,
    this.height = 170,
    this.showLabels = false,
  });

  final List<StackedBucket> buckets;
  final double height;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    if (buckets.isEmpty) return _emptyState('Log sets with RIR to see zones.');
    final scheme = Theme.of(context).colorScheme;
    const colors = [Color(0xFFEF4444), Color(0xFFF0B429), Color(0xFF3FB950)];
    const zoneLabels = ['RIR 0-1', 'RIR 2', 'RIR 3+'];
    final labels = [for (final b in buckets) shortChartDateLabel(b.label)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const ChartLegend(
          items: [
            ChartLegendItem(color: Color(0xFFEF4444), label: 'RIR 0-1'),
            ChartLegendItem(color: Color(0xFFF0B429), label: 'RIR 2'),
            ChartLegendItem(color: Color(0xFF3FB950), label: 'RIR 3+'),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: height,
          child: BarChart(
            BarChartData(
              gridData: const FlGridData(show: true),
              titlesData: buildAxisTitles(
                context: context,
                showLabels: showLabels,
                bottomLabels: labels,
                unit: 'sets',
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                handleBuiltInTouches: true,
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => scheme.inverseSurface,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final idx = group.x.clamp(0, buckets.length - 1);
                    final b = buckets[idx];
                    final parts = [
                      for (var s = 0; s < b.segments.length; s++)
                        '${zoneLabels[s % zoneLabels.length]}: ${b.segments[s].round()}',
                    ].join('\n');
                    return BarTooltipItem(
                      '${shortChartDateLabel(b.label)}\n$parts',
                      TextStyle(
                        color: scheme.onInverseSurface,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    );
                  },
                ),
              ),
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
        ),
      ],
    );
  }
}

class TrendIntensityHistogram extends StatelessWidget {
  const TrendIntensityHistogram({
    super.key,
    required this.buckets,
    this.height = 170,
    this.showLabels = false,
  });

  final Map<String, double> buckets;
  final double height;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final pts = buckets.entries.map((e) => TrendPoint(e.key, e.value)).toList();
    if (pts.every((p) => p.value == 0)) {
      return _emptyState('Log weighted sets to populate %1RM histogram.');
    }
    return TrendBarChart(
      points: pts,
      height: height,
      unit: 'sets',
      showLabels: showLabels,
      alwaysShowBottomLabels: true,
    );
  }
}

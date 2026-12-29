import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../engine/fatigue_budget_engine.dart';
import '../../../engine/trends_analytics.dart';
import '../a11y/status_glyphs.dart';

class MuscleRingsGridChart extends StatelessWidget {
  const MuscleRingsGridChart({
    super.key,
    required this.rings,
    this.showStatusIcons = false,
  });
  final List<MuscleRingData> rings;
  final bool showStatusIcons;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (_, constraints) {
        final cols = constraints.maxWidth > 600 ? 5 : 3;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: rings.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            childAspectRatio: 1.0,
          ),
          itemBuilder: (_, i) {
            final r = rings[i];
            final (color, zone) = switch (r.status) {
              MuscleVolumeStatus.belowMev => (
                  scheme.onSurfaceVariant,
                  LiveMrvZone.belowMev,
                ),
              MuscleVolumeStatus.productive => (
                  const Color(0xFF3FB950),
                  LiveMrvZone.productive,
                ),
              MuscleVolumeStatus.aboveMav => (
                  const Color(0xFFF0B429),
                  LiveMrvZone.nearMrv,
                ),
              MuscleVolumeStatus.overMrv => (
                  const Color(0xFFEF4444),
                  LiveMrvZone.overMrv,
                ),
            };
            final pct = r.mrv > 0 ? (r.weeklySets / r.mrv).clamp(0.0, 1.0) : 0.0;
            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(r.muscle.replaceAll('_', ' ')),
                  content: Text(
                    'Avg: ${r.weeklySets.toStringAsFixed(1)} sets/wk\n'
                    'MEV: ${r.mev} · MAV: ${r.mav} · MRV: ${r.mrv}',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('OK'),
                    ),
                  ],
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: pct,
                          strokeWidth: 5,
                          backgroundColor: scheme.surfaceContainerHighest,
                          color: color,
                        ),
                        Text(
                          r.weeklySets.toStringAsFixed(0),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (showStatusIcons) ...[
                        Icon(mrvZoneIcon(zone), size: 12, color: color),
                        const SizedBox(width: 2),
                      ],
                      Flexible(
                        child: Text(
                          r.muscle.replaceAll('_', ' '),
                          style: Theme.of(context).textTheme.labelSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class MuscleHorizontalBarsChart extends StatelessWidget {
  const MuscleHorizontalBarsChart({super.key, required this.rings});
  final List<MuscleRingData> rings;

  @override
  Widget build(BuildContext context) {
    final sorted = List<MuscleRingData>.from(rings)
      ..sort((a, b) => b.weeklySets.compareTo(a.weeklySets));
    final maxV = sorted.isNotEmpty ? sorted.first.weeklySets.clamp(1.0, double.infinity) : 1.0;
    final color = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        for (final r in sorted.take(10))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 90,
                  child: Text(
                    r.muscle.replaceAll('_', ' '),
                    style: Theme.of(context).textTheme.labelSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: LinearProgressIndicator(
                    value: (r.weeklySets / maxV).clamp(0.0, 1.0),
                    minHeight: 8,
                    color: color,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 30,
                  child: Text(
                    r.weeklySets.toStringAsFixed(1),
                    style: Theme.of(context).textTheme.labelSmall,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class MuscleRadarChart extends StatelessWidget {
  const MuscleRadarChart({super.key, required this.rings, this.height = 190});
  final List<MuscleRingData> rings;
  final double height;

  @override
  Widget build(BuildContext context) {
    final top = (List<MuscleRingData>.from(rings)
          ..sort((a, b) => b.weeklySets.compareTo(a.weeklySets)))
        .take(6)
        .toList();
    if (top.length < 3) return const SizedBox(height: 120, child: Center(child: Text('Not enough data.')));
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      child: RadarChart(
        RadarChartData(
          dataSets: [
            RadarDataSet(
              fillColor: color.withValues(alpha: 0.25),
              borderColor: color,
              dataEntries: top.map((r) => RadarEntry(value: r.weeklySets)).toList(),
            ),
          ],
          getTitle: (idx, _) => RadarChartTitle(text: top[idx].muscle.replaceAll('_', ' ')),
          radarBorderData: BorderSide(color: Colors.grey.withValues(alpha: 0.3)),
          gridBorderData: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
          tickBorderData: BorderSide.none,
          ticksTextStyle: const TextStyle(color: Colors.transparent, fontSize: 0),
        ),
      ),
    );
  }
}

class MuscleBulletChart extends StatelessWidget {
  const MuscleBulletChart({super.key, required this.rings});
  final List<MuscleRingData> rings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final r in rings.take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r.muscle.replaceAll('_', ' ')} (${r.weeklySets.toStringAsFixed(1)} / ${r.mrv})',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 3),
                SizedBox(
                  height: 10,
                  child: Stack(
                    children: [
                      Container(color: scheme.surfaceContainerHighest),
                      FractionallySizedBox(
                        widthFactor: (r.mrv > 0 ? r.mav / r.mrv : 0.7).clamp(0.0, 1.0),
                        child: Container(color: const Color(0xFF3FB950).withValues(alpha: 0.3)),
                      ),
                      FractionallySizedBox(
                        widthFactor: (r.mrv > 0 ? r.weeklySets / r.mrv : 0.0).clamp(0.0, 1.0),
                        child: Container(color: scheme.primary),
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

class NightingaleRoseChart extends StatelessWidget {
  const NightingaleRoseChart({super.key, required this.rings, this.height = 190});
  final List<MuscleRingData> rings;
  final double height;

  @override
  Widget build(BuildContext context) {
    final top = (List<MuscleRingData>.from(rings)
          ..sort((a, b) => b.weeklySets.compareTo(a.weeklySets)))
        .take(8)
        .toList();
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _RosePainter(top, Theme.of(context).colorScheme.primary)),
    );
  }
}

class _RosePainter extends CustomPainter {
  _RosePainter(this.rings, this.color);
  final List<MuscleRingData> rings;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (rings.isEmpty) return;
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * 0.44;
    final maxV = rings.map((r) => r.weeklySets).reduce(math.max).clamp(1.0, double.infinity);
    final sweep = (2 * math.pi) / rings.length;
    for (var i = 0; i < rings.length; i++) {
      final r = (rings[i].weeklySets / maxV) * maxR;
      final p = Paint()..color = color.withValues(alpha: 0.3 + (i / rings.length) * 0.6);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: math.max(8, r)),
        i * sweep - math.pi / 2,
        sweep - 0.04,
        true,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RosePainter old) => old.rings != rings;
}

class ParetoChart extends StatelessWidget {
  const ParetoChart({super.key, required this.rings, this.height = 170});
  final List<MuscleRingData> rings;
  final double height;

  @override
  Widget build(BuildContext context) {
    final sorted = (List<MuscleRingData>.from(rings)
          ..sort((a, b) => b.weeklySets.compareTo(a.weeklySets)))
        .take(8)
        .toList();
    final total = sorted.fold<double>(0, (s, r) => s + r.weeklySets).clamp(1.0, double.infinity);
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          gridData: const FlGridData(show: true),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          barGroups: [
            for (var i = 0; i < sorted.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: (sorted[i].weeklySets / total) * 100.0,
                    color: color,
                    width: 16,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class TrendDonutChart extends StatelessWidget {
  const TrendDonutChart({super.key, required this.data, this.height = 170});
  final Map<String, double> data;
  final double height;

  @override
  Widget build(BuildContext context) {
    final entries = data.entries.where((e) => e.value > 0).toList();
    if (entries.isEmpty) return const SizedBox(height: 120, child: Center(child: Text('No distribution data.')));
    const colors = [Color(0xFF4C9AFF), Color(0xFF3FB950), Color(0xFFF0B429), Color(0xFFFF8C42), Color(0xFFB388FF)];
    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 34,
                sections: [
                  for (var i = 0; i < entries.length; i++)
                    PieChartSectionData(
                      value: entries[i].value,
                      color: colors[i % colors.length],
                      title: '',
                      radius: 26,
                    ),
                ],
              ),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < entries.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Container(width: 10, height: 10, color: colors[i % colors.length]),
                      const SizedBox(width: 6),
                      Text('${entries[i].key}: ${entries[i].value.round()}',
                          style: Theme.of(context).textTheme.labelSmall),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class TrendWaffleChart extends StatelessWidget {
  const TrendWaffleChart({super.key, required this.data, this.height = 140});
  final Map<String, double> data;
  final double height;

  @override
  Widget build(BuildContext context) {
    final total = data.values.fold<double>(0, (s, v) => s + v);
    if (total <= 0) return const SizedBox(height: 100, child: Center(child: Text('No data.')));
    const colors = [Color(0xFF4C9AFF), Color(0xFF3FB950), Color(0xFFF0B429)];
    final cells = <Color>[];
    var idx = 0;
    for (final v in data.values) {
      final count = ((v / total) * 100).round();
      for (var c = 0; c < count && cells.length < 100; c++) {
        cells.add(colors[idx % colors.length]);
      }
      idx++;
    }
    while (cells.length < 100) {
      cells.add(Theme.of(context).colorScheme.surfaceContainerHighest);
    }
    return SizedBox(
      height: height,
      child: Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 100,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 10,
              crossAxisSpacing: 2,
              mainAxisSpacing: 2,
            ),
            itemBuilder: (_, i) => Container(color: cells[i]),
          ),
        ),
      ),
    );
  }
}

class ConsistencyHeatmapChart extends StatelessWidget {
  const ConsistencyHeatmapChart({super.key, required this.counts});
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 3,
      runSpacing: 3,
      children: List.generate(84, (i) {
        final d = today.subtract(Duration(days: 83 - i));
        final iso =
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        final c = counts[iso] ?? 0;
        final color = c == 0
            ? scheme.surfaceContainerHighest
            : const Color(0xFF3FB950).withValues(alpha: (0.4 + c * 0.3).clamp(0.4, 1.0));
        return Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        );
      }),
    );
  }
}

class CorrelationMatrixChart extends StatelessWidget {
  const CorrelationMatrixChart({super.key, required this.matrix});
  final List<List<double>> matrix;

  @override
  Widget build(BuildContext context) {
    const labels = ['Wt', 'Reps', 'Vol', 'RIR'];
    return Column(
      children: [
        for (var i = 0; i < 4; i++)
          Row(
            children: [
              SizedBox(width: 38, child: Text(labels[i], style: Theme.of(context).textTheme.labelSmall)),
              for (var j = 0; j < 4; j++)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    color: matrix[i][j] >= 0
                        ? const Color(0xFF3FB950).withValues(alpha: matrix[i][j].abs().clamp(0.1, 0.9))
                        : const Color(0xFFEF4444).withValues(alpha: matrix[i][j].abs().clamp(0.1, 0.9)),
                    child: Center(
                      child: Text(
                        matrix[i][j].toStringAsFixed(2),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class SparklineTableChart extends StatelessWidget {
  const SparklineTableChart({super.key, required this.entries});
  final List<SparklineEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox(height: 100, child: Center(child: Text('No lifts logged yet.')));
    return Column(
      children: [
        for (final e in entries)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(e.name, overflow: TextOverflow.ellipsis),
            trailing: Text(
              '${e.delta >= 0 ? '+' : ''}${e.delta.toStringAsFixed(1)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: e.delta >= 0 ? const Color(0xFF3FB950) : const Color(0xFFEF4444),
              ),
            ),
          ),
      ],
    );
  }
}

class DumbbellSlopeChart extends StatelessWidget {
  const DumbbellSlopeChart({super.key, required this.entries});
  final List<DumbbellSlopeEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox(height: 100, child: Center(child: Text('No slope data yet.')));
    final maxV = entries.expand((e) => [e.startValue, e.endValue]).reduce(math.max).clamp(1.0, double.infinity);
    return Column(
      children: [
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(e.name, style: Theme.of(context).textTheme.labelSmall, overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, c) {
                      final x1 = (e.startValue / maxV) * c.maxWidth;
                      final x2 = (e.endValue / maxV) * c.maxWidth;
                      return SizedBox(
                        height: 16,
                        child: CustomPaint(
                          painter: _DumbbellPainter(x1, x2, e.endValue >= e.startValue),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DumbbellPainter extends CustomPainter {
  _DumbbellPainter(this.x1, this.x2, this.up);
  final double x1;
  final double x2;
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final c = up ? const Color(0xFF3FB950) : const Color(0xFFEF4444);
    canvas.drawLine(Offset(x1, y), Offset(x2, y), Paint()..color = c..strokeWidth = 3);
    canvas.drawCircle(Offset(x1, y), 4, Paint()..color = Colors.grey);
    canvas.drawCircle(Offset(x2, y), 5, Paint()..color = c);
  }

  @override
  bool shouldRepaint(covariant _DumbbellPainter old) => old.x1 != x1 || old.x2 != x2;
}

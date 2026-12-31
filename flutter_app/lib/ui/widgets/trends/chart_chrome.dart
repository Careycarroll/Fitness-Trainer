import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class ChartLegendItem {
  const ChartLegendItem({
    required this.color,
    required this.label,
    this.value,
  });

  final Color color;
  final String label;
  final String? value;
}

class ChartLegend extends StatelessWidget {
  const ChartLegend({
    super.key,
    required this.items,
    this.spacing = 10,
    this.runSpacing = 4,
  });

  final List<ChartLegendItem> items;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.labelSmall;
    return Wrap(
      spacing: spacing,
      runSpacing: runSpacing,
      children: [
        for (final item in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: item.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                item.value != null ? '${item.label} ${item.value}' : item.label,
                style: textStyle,
              ),
            ],
          ),
      ],
    );
  }
}

String formatCompactMetricValue(double value, {String unit = ''}) {
  final abs = value.abs();
  final formatted = abs >= 1000
      ? '${(value / 1000).toStringAsFixed(abs >= 10000 ? 0 : 1)}k'
      : (value == value.roundToDouble()
          ? value.toStringAsFixed(0)
          : value.toStringAsFixed(1));
  return unit.isEmpty ? formatted : '$formatted $unit';
}

String shortChartDateLabel(String raw) {
  final s = raw.trim();
  if (s.length >= 10 && s[4] == '-' && s[7] == '-') {
    final month = int.tryParse(s.substring(5, 7));
    final day = int.tryParse(s.substring(8, 10));
    if (month != null && day != null) return '$month/$day';
  }
  return s.length > 8 ? s.substring(0, 8) : s;
}

FlTitlesData buildAxisTitles({
  required BuildContext context,
  required bool showLabels,
  List<String> bottomLabels = const [],
  String unit = '',
  int maxBottomTicks = 5,
  bool alwaysShowBottom = false,
  bool showLeft = true,
}) {
  final labelColor = Theme.of(context).colorScheme.onSurfaceVariant;
  final textStyle = TextStyle(fontSize: 10, color: labelColor);
  final effectiveBottom = showLabels || alwaysShowBottom;
  final effectiveLeft = showLabels && showLeft;

  if (!effectiveBottom && !effectiveLeft) {
    return const FlTitlesData(show: false);
  }

  final stride = bottomLabels.isEmpty
      ? 1
      : math.max(1, (bottomLabels.length / math.max(1, maxBottomTicks)).ceil());

  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: effectiveLeft,
        reservedSize: unit.isNotEmpty ? 44 : 36,
        getTitlesWidget: (value, meta) {
          if (value == meta.max || value == meta.min) {
            return const SizedBox.shrink();
          }
          return SideTitleWidget(
            meta: meta,
            child: Text(
              formatCompactMetricValue(value),
              style: textStyle,
              maxLines: 1,
            ),
          );
        },
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: effectiveBottom && bottomLabels.isNotEmpty,
        reservedSize: 22,
        interval: 1,
        getTitlesWidget: (value, meta) {
          final idx = value.round();
          if (idx < 0 || idx >= bottomLabels.length) {
            return const SizedBox.shrink();
          }
          if (!alwaysShowBottom &&
              idx != 0 &&
              idx != bottomLabels.length - 1 &&
              idx % stride != 0) {
            return const SizedBox.shrink();
          }
          return SideTitleWidget(
            meta: meta,
            space: 4,
            child: Text(
              bottomLabels[idx],
              style: textStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        },
      ),
    ),
  );
}

class HoverChartHost extends StatefulWidget {
  const HoverChartHost({
    super.key,
    required this.height,
    required this.child,
    required this.resolveTooltip,
  });

  final double height;
  final Widget child;
  final String? Function(Offset localPos, Size size) resolveTooltip;

  @override
  State<HoverChartHost> createState() => _HoverChartHostState();
}

class _HoverChartHostState extends State<HoverChartHost> {
  Offset? _pos;
  String? _tooltip;

  void _update(Offset localPos, Size size) {
    final text = widget.resolveTooltip(localPos, size);
    if (text != _tooltip || _pos != localPos) {
      setState(() {
        _pos = localPos;
        _tooltip = text;
      });
    }
  }

  void _clear() {
    if (_tooltip != null || _pos != null) {
      setState(() {
        _pos = null;
        _tooltip = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 240.0;
        final size = Size(width, widget.height);
        return SizedBox(
          height: widget.height,
          width: double.infinity,
          child: MouseRegion(
            onHover: (e) => _update(e.localPosition, size),
            onExit: (_) => _clear(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _update(d.localPosition, size),
              onHorizontalDragUpdate: (d) => _update(d.localPosition, size),
              onTapUp: (_) => Future<void>.delayed(
                const Duration(milliseconds: 1400),
                () {
                  if (mounted) _clear();
                },
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: widget.child),
                  if (_tooltip != null && _pos != null)
                    Positioned(
                      left: (_pos!.dx - 70).clamp(4.0, math.max(4.0, width - 156.0)),
                      top: (_pos!.dy - 36).clamp(4.0, math.max(4.0, widget.height - 32.0)),
                      child: IgnorePointer(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: scheme.inverseSurface,
                            borderRadius: BorderRadius.circular(6),
                            boxShadow: const [
                              BoxShadow(
                                blurRadius: 6,
                                color: Colors.black26,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            _tooltip!,
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onInverseSurface,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

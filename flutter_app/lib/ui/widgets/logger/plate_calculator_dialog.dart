import 'package:flutter/material.dart';

import '../../../engine/plate_inventory.dart';
import '../../../engine/workout_logic.dart';
import 'plate_stack_graphic.dart';

Future<double?> showPlateCalculatorDialog(
  BuildContext context, {
  required String unit,
  double initialBarWeight = 45.0,
  GymPlateInventory? inventory,
  double? initialTargetWeight,
}) {
  return showDialog<double>(
    context: context,
    builder: (ctx) => _PlateCalculatorDialog(
      unit: unit,
      initialBarWeight: initialBarWeight,
      inventory: inventory,
      initialTargetWeight: initialTargetWeight,
    ),
  );
}

class _PlateCalculatorDialog extends StatefulWidget {
  const _PlateCalculatorDialog({
    required this.unit,
    required this.initialBarWeight,
    this.inventory,
    this.initialTargetWeight,
  });

  final String unit;
  final double initialBarWeight;
  final GymPlateInventory? inventory;
  final double? initialTargetWeight;

  @override
  State<_PlateCalculatorDialog> createState() => _PlateCalculatorDialogState();
}

class _PlateCalculatorDialogState extends State<_PlateCalculatorDialog> {
  late double _barWeight;
  final List<double> _perSide = [];
  String? _roundedNote;

  @override
  void initState() {
    super.initState();
    _barWeight = widget.initialBarWeight;
    final target = widget.initialTargetWeight;
    if (target != null && target > _barWeight && widget.inventory != null) {
      final solved = PlateInventoryEngine.solveLoad(
        targetWeight: target,
        barWeight: _barWeight,
        inventory: widget.inventory!,
        unit: widget.unit,
      );
      for (final p in solved.perSide) {
        for (var i = 0; i < p.count; i++) {
          _perSide.add(p.plate);
        }
      }
      _roundedNote = solved.note;
    }
  }

  List<double> get _availablePlates {
    final inv = widget.inventory;
    if (inv != null && !inv.isUnlimited) {
      return inv
          .pairsForUnit(widget.unit)
          .entries
          .where((e) => e.value > 0)
          .map((e) => e.key)
          .toList()
        ..sort((a, b) => b.compareTo(a));
    }
    return widget.unit == 'kg'
        ? const [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25]
        : const [55.0, 45.0, 35.0, 25.0, 15.0, 10.0, 5.0, 2.5];
  }

  int? _remainingPairs(double plate) {
    final inv = widget.inventory;
    if (inv == null || inv.isUnlimited) return null;
    final owned = inv.pairsForUnit(widget.unit)[plate] ?? 0;
    final used = _perSide.where((x) => x == plate).length;
    return owned - used;
  }

  double get _total => _barWeight + _perSide.fold<double>(0.0, (s, p) => s + p * 2);

  String _formatPlate(double p) => p % 1 == 0 ? '${p.toInt()}' : '$p';

  List<({double plate, int count})> get _groupedPerSide {
    final counts = <double, int>{};
    for (final p in _perSide) {
      counts[p] = (counts[p] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final k in keys) (plate: k, count: counts[k]!)];
  }

  /// Combines `_perSide` down to the fewest plates for the current total,
  /// respecting bounded gym inventories when configured and preferring classic
  /// 45 lb stacks on ties in unlimited lb mode unless a 55 lb plate is used.
  void _combineDown({bool prefer55 = false}) {
    if (_perSide.isEmpty) return;
    final target = _total;
    final inv = widget.inventory;
    if (inv != null && !inv.isUnlimited) {
      final solved = PlateInventoryEngine.solveLoad(
        targetWeight: target,
        barWeight: _barWeight,
        inventory: inv,
        unit: widget.unit,
      );
      if (solved.achievable) {
        _perSide
          ..clear()
          ..addAll([
            for (final p in solved.perSide)
              for (var i = 0; i < p.count; i++) p.plate,
          ]);
      }
      return;
    }

    if (widget.unit == 'kg') {
      final res = WorkoutLogic.computePlateLoad(target, _barWeight, _availablePlates);
      if (res.achievable) {
        _perSide
          ..clear()
          ..addAll([
            for (final p in res.perSide)
              for (var i = 0; i < p.count; i++) p.plate,
          ]);
      }
      return;
    }

    final with55 = WorkoutLogic.computePlateLoad(
      target,
      _barWeight,
      const [55.0, 45.0, 35.0, 25.0, 15.0, 10.0, 5.0, 2.5],
    );
    final without55 = WorkoutLogic.computePlateLoad(
      target,
      _barWeight,
      const [45.0, 35.0, 25.0, 15.0, 10.0, 5.0, 2.5],
    );
    final countWith55 = with55.perSide.fold<int>(0, (s, p) => s + p.count);
    final countWithout55 = without55.perSide.fold<int>(0, (s, p) => s + p.count);
    final use55 = with55.achievable &&
        (!without55.achievable ||
            (prefer55 && countWith55 <= countWithout55) ||
            countWith55 < countWithout55);
    final chosen = use55 ? with55 : without55;
    if (chosen.achievable) {
      _perSide
        ..clear()
        ..addAll([
          for (final p in chosen.perSide)
            for (var i = 0; i < p.count; i++) p.plate,
        ]);
    }
  }

  void _addPlate(double plate) {
    final had55 = _perSide.contains(55.0) || plate == 55.0;
    setState(() {
      _roundedNote = null;
      _perSide.add(plate);
      _combineDown(prefer55: had55);
    });
  }

  void _removeOneOf(double plate) {
    final idx = _perSide.lastIndexOf(plate);
    if (idx < 0) return;
    setState(() {
      _roundedNote = null;
      _perSide.removeAt(idx);
    });
  }

  @override
  Widget build(BuildContext context) {
    final grouped = _groupedPerSide;
    final perSideSummary = grouped.isEmpty
        ? 'Empty'
        : grouped
            .map((g) => g.count > 1 ? '${g.count}×${_formatPlate(g.plate)}' : _formatPlate(g.plate))
            .join(' + ');

    return AlertDialog(
      title: Text('Plate Calculator (${widget.unit})'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${_total.toStringAsFixed(_total % 1 == 0 ? 0 : 1)} ${widget.unit}',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (_perSide.isNotEmpty) ...[
              const SizedBox(height: 10),
              PlateStackGraphic(
                perSidePlates: _perSide,
                unit: widget.unit,
                maxHeight: 54,
                mirrored: true,
              ),
            ],
            if (_roundedNote != null) ...[
              const SizedBox(height: 4),
              Text(
                _roundedNote!,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: const Color(0xFFD29922)),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Bar: ${_barWeight.toStringAsFixed(0)} ${widget.unit} · Per side: $perSideSummary',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (final p in _availablePlates)
                  () {
                    final rem = _remainingPairs(p);
                    final label = rem != null
                        ? '+${_formatPlate(p)} ($rem)'
                        : '+${_formatPlate(p)}';
                    return ActionChip(
                      label: Text(label),
                      onPressed: (rem == null || rem > 0) ? () => _addPlate(p) : null,
                    );
                  }(),
              ],
            ),
            if (grouped.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Tap a loaded plate to remove',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final g in grouped)
                    InputChip(
                      avatar: CircleAvatar(
                        radius: 6,
                        backgroundColor: plateColorFor(g.plate, widget.unit),
                      ),
                      label: Text(
                        g.count > 1
                            ? '−${_formatPlate(g.plate)} (×${g.count})'
                            : '−${_formatPlate(g.plate)}',
                      ),
                      deleteIcon: const Icon(Icons.close, size: 15),
                      onPressed: () => _removeOneOf(g.plate),
                      onDeleted: () => _removeOneOf(g.plate),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.backspace_outlined, size: 16),
                    label: const Text('Remove Last'),
                    onPressed: () => setState(() {
                      _roundedNote = null;
                      _perSide.removeLast();
                    }),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.clear_all, size: 16),
                    label: const Text('Clear'),
                    onPressed: () => setState(() {
                      _roundedNote = null;
                      _perSide.clear();
                    }),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_total),
          child: const Text('Apply to Set'),
        ),
      ],
    );
  }
}

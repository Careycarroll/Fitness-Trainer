import 'package:flutter/material.dart';

import '../../../engine/plate_inventory.dart';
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
        : const [45.0, 35.0, 25.0, 10.0, 5.0, 2.5];
  }

  int? _remainingPairs(double plate) {
    final inv = widget.inventory;
    if (inv == null || inv.isUnlimited) return null;
    final owned = inv.pairsForUnit(widget.unit)[plate] ?? 0;
    final used = _perSide.where((x) => x == plate).length;
    return owned - used;
  }

  double get _total => _barWeight + _perSide.fold<double>(0.0, (s, p) => s + p * 2);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Plate Calculator (${widget.unit})'),
      content: Column(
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
          Text('Bar: ${_barWeight.toStringAsFixed(0)} ${widget.unit} · Per side: ${_perSide.isEmpty ? "Empty" : _perSide.map((p) => p % 1 == 0 ? p.toInt() : p).join(" + ")}'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in _availablePlates)
                () {
                  final rem = _remainingPairs(p);
                  final label = rem != null
                      ? '+${p % 1 == 0 ? p.toInt() : p} ($rem)'
                      : '+${p % 1 == 0 ? p.toInt() : p}';
                  return ActionChip(
                    label: Text(label),
                    onPressed: (rem == null || rem > 0)
                        ? () => setState(() {
                              _roundedNote = null;
                              _perSide.add(p);
                            })
                        : null,
                  );
                }(),
            ],
          ),
          const SizedBox(height: 8),
          if (_perSide.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.backspace_outlined, size: 16),
              label: const Text('Remove Last'),
              onPressed: () => setState(() => _perSide.removeLast()),
            ),
        ],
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

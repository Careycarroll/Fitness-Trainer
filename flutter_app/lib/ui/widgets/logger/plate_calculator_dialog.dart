import 'package:flutter/material.dart';

Future<double?> showPlateCalculatorDialog(
  BuildContext context, {
  required String unit,
  double initialBarWeight = 45.0,
}) {
  return showDialog<double>(
    context: context,
    builder: (ctx) => _PlateCalculatorDialog(unit: unit, initialBarWeight: initialBarWeight),
  );
}

class _PlateCalculatorDialog extends StatefulWidget {
  const _PlateCalculatorDialog({required this.unit, required this.initialBarWeight});
  final String unit;
  final double initialBarWeight;

  @override
  State<_PlateCalculatorDialog> createState() => _PlateCalculatorDialogState();
}

class _PlateCalculatorDialogState extends State<_PlateCalculatorDialog> {
  late double _barWeight;
  final List<double> _perSide = [];

  @override
  void initState() {
    super.initState();
    _barWeight = widget.initialBarWeight;
  }

  List<double> get _availablePlates => widget.unit == 'kg'
      ? const [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25]
      : const [45.0, 35.0, 25.0, 10.0, 5.0, 2.5];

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
          const SizedBox(height: 6),
          Text('Bar: ${_barWeight.toStringAsFixed(0)} ${widget.unit} · Per side: ${_perSide.isEmpty ? "Empty" : _perSide.map((p) => p % 1 == 0 ? p.toInt() : p).join(" + ")}'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in _availablePlates)
                ActionChip(
                  label: Text('+${p % 1 == 0 ? p.toInt() : p}'),
                  onPressed: () => setState(() => _perSide.add(p)),
                ),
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

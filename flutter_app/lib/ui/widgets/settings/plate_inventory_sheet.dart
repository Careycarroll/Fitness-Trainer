import 'package:flutter/material.dart';

import '../../../engine/plate_inventory.dart';
import '../../../engine/workout_logic.dart';

Future<GymPlateInventory?> showPlateInventorySheet(
  BuildContext context, {
  required String profileName,
  required GymPlateInventory initial,
  required String unit,
}) {
  return showModalBottomSheet<GymPlateInventory>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.88,
        ),
        child: _PlateInventorySheetBody(
          profileName: profileName,
          initial: initial,
          unit: unit,
        ),
      ),
    ),
  );
}

class _PlateInventorySheetBody extends StatefulWidget {
  const _PlateInventorySheetBody({
    required this.profileName,
    required this.initial,
    required this.unit,
  });

  final String profileName;
  final GymPlateInventory initial;
  final String unit;

  @override
  State<_PlateInventorySheetBody> createState() =>
      _PlateInventorySheetBodyState();
}

class _PlateInventorySheetBodyState extends State<_PlateInventorySheetBody> {
  late bool _isUnlimited;
  late double _barLb;
  late double _barKg;
  late double _ezLb;
  late double _ezKg;
  late Map<double, int> _pairsLb;
  late Map<double, int> _pairsKg;

  @override
  void initState() {
    super.initState();
    _isUnlimited = widget.initial.isUnlimited;
    _barLb = widget.initial.barWeightLb;
    _barKg = widget.initial.barWeightKg;
    _ezLb = widget.initial.ezBarWeightLb;
    _ezKg = widget.initial.ezBarWeightKg;
    _pairsLb = Map<double, int>.from(widget.initial.pairsLb);
    _pairsKg = Map<double, int>.from(widget.initial.pairsKg);
  }

  GymPlateInventory _build() => GymPlateInventory(
        isUnlimited: _isUnlimited,
        barWeightLb: _barLb,
        barWeightKg: _barKg,
        ezBarWeightLb: _ezLb,
        ezBarWeightKg: _ezKg,
        pairsLb: _pairsLb,
        pairsKg: _pairsKg,
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unit = widget.unit;
    final isKg = unit == 'kg';
    final pairs = isKg ? _pairsKg : _pairsLb;
    final denoms = pairs.keys.toList()..sort((a, b) => b.compareTo(a));
    final cur = _build();
    final maxLoad = cur.maxBarbellLoad(unit);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
          child: Row(
            children: [
              const Icon(Icons.fitness_center, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Plates · ${widget.profileName}',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Unlimited (Commercial Gym)'),
                  subtitle: const Text('Turn off to set exact owned plate pairs'),
                  value: _isUnlimited,
                  onChanged: (v) => setState(() => _isUnlimited = v),
                ),
                if (!_isUnlimited) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('300 lb Standard'),
                        onPressed: () => setState(() {
                          _barLb = 45.0;
                          _pairsLb = {
                            55.0: 0,
                            45.0: 2,
                            35.0: 0,
                            25.0: 1,
                            15.0: 0,
                            10.0: 1,
                            5.0: 0,
                            2.5: 1,
                            1.25: 0,
                          };
                        }),
                      ),
                      ActionChip(
                        label: const Text('455 lb Power Set'),
                        onPressed: () => setState(() {
                          _barLb = 45.0;
                          _pairsLb = {
                            55.0: 0,
                            45.0: 4,
                            35.0: 0,
                            25.0: 1,
                            15.0: 0,
                            10.0: 2,
                            5.0: 1,
                            2.5: 1,
                            1.25: 1,
                          };
                        }),
                      ),
                      ActionChip(
                        label: const Text('160 kg Metric'),
                        onPressed: () => setState(() {
                          _barKg = 20.0;
                          _pairsKg = {
                            25.0: 0,
                            20.0: 2,
                            15.0: 1,
                            10.0: 1,
                            5.0: 1,
                            2.5: 1,
                            1.25: 1,
                            0.5: 1,
                          };
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'PAIRS OWNED (1 PAIR = 1 PLATE PER SIDE)',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 0.7,
                          fontWeight: FontWeight.bold,
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 8),
                  for (final p in denoms)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 72,
                            child: Text(
                              '${WorkoutLogic.formatNum(p)} $unit',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: (pairs[p] ?? 0) > 0
                                ? () => setState(
                                    () => pairs[p] = (pairs[p] ?? 0) - 1)
                                : null,
                          ),
                          SizedBox(
                            width: 32,
                            child: Text(
                              '${pairs[p] ?? 0}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () => setState(
                                () => pairs[p] = (pairs[p] ?? 0) + 1),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Text(
                _isUnlimited
                    ? 'Unlimited plates'
                    : 'Max Barbell Load: ${WorkoutLogic.formatNum(maxLoad)} $unit',
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(_build()),
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

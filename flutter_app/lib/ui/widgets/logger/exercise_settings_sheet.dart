import 'package:flutter/material.dart';

import '../../../engine/workout_logic.dart';

const List<String> kSetTypes = [
  'working',
  'warmup',
  'drop',
  'myorep',
  'rest_pause',
  'cluster',
  'backoff',
  'failure',
  'amrap',
];

Future<void> showExerciseSettingsSheet(
  BuildContext context, {
  required String exerciseName,
  required String currentSetType,
  required int currentRestSec,
  required ValueChanged<String> onSetTypeChanged,
  required ValueChanged<int> onRestChanged,
  ValueChanged<String>? onAddChildSet,
  VoidCallback? onCopyLastSession,
  VoidCallback? onAddWarmupSets,
  VoidCallback? onEditSetNote,
  VoidCallback? onEditGymSetup,
  VoidCallback? onOpenPlateCalculator,
  VoidCallback? onSwap,
  VoidCallback? onFlagJointTwinge,
  VoidCallback? onDeleteSet,
  String unit = 'lb',
  double? currentWeightStep,
  double resolvedAutoStep = 5.0,
  ValueChanged<double?>? onWeightStepChanged,
  bool showCountBothToggle = false,
  bool currentCountBoth = false,
  ValueChanged<bool>? onCountBothChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _ExerciseSettingsContent(
      exerciseName: exerciseName,
      currentSetType: currentSetType,
      currentRestSec: currentRestSec,
      onSetTypeChanged: onSetTypeChanged,
      onRestChanged: onRestChanged,
      onAddChildSet: onAddChildSet,
      onCopyLastSession: onCopyLastSession,
      onAddWarmupSets: onAddWarmupSets,
      onEditSetNote: onEditSetNote,
      onEditGymSetup: onEditGymSetup,
      onOpenPlateCalculator: onOpenPlateCalculator,
      onSwap: onSwap,
      onFlagJointTwinge: onFlagJointTwinge,
      onDeleteSet: onDeleteSet,
      unit: unit,
      currentWeightStep: currentWeightStep,
      resolvedAutoStep: resolvedAutoStep,
      onWeightStepChanged: onWeightStepChanged,
      showCountBothToggle: showCountBothToggle,
      currentCountBoth: currentCountBoth,
      onCountBothChanged: onCountBothChanged,
    ),
  );
}

class _ExerciseSettingsContent extends StatefulWidget {
  const _ExerciseSettingsContent({
    required this.exerciseName,
    required this.currentSetType,
    required this.currentRestSec,
    required this.onSetTypeChanged,
    required this.onRestChanged,
    this.onAddChildSet,
    this.onCopyLastSession,
    this.onAddWarmupSets,
    this.onEditSetNote,
    this.onEditGymSetup,
    this.onOpenPlateCalculator,
    this.onSwap,
    this.onFlagJointTwinge,
    this.onDeleteSet,
    this.unit = 'lb',
    this.currentWeightStep,
    this.resolvedAutoStep = 5.0,
    this.onWeightStepChanged,
    this.showCountBothToggle = false,
    this.currentCountBoth = false,
    this.onCountBothChanged,
  });

  final String exerciseName;
  final String currentSetType;
  final int currentRestSec;
  final ValueChanged<String> onSetTypeChanged;
  final ValueChanged<int> onRestChanged;
  final ValueChanged<String>? onAddChildSet;
  final VoidCallback? onCopyLastSession;
  final VoidCallback? onAddWarmupSets;
  final VoidCallback? onEditSetNote;
  final VoidCallback? onEditGymSetup;
  final VoidCallback? onOpenPlateCalculator;
  final VoidCallback? onSwap;
  final VoidCallback? onFlagJointTwinge;
  final VoidCallback? onDeleteSet;
  final String unit;
  final double? currentWeightStep;
  final double resolvedAutoStep;
  final ValueChanged<double?>? onWeightStepChanged;
  final bool showCountBothToggle;
  final bool currentCountBoth;
  final ValueChanged<bool>? onCountBothChanged;

  @override
  State<_ExerciseSettingsContent> createState() => _ExerciseSettingsContentState();
}

class _ExerciseSettingsContentState extends State<_ExerciseSettingsContent> {
  late String _setType;
  late int _restSec;
  late double? _weightStep;
  late bool _countBoth;

  @override
  void initState() {
    super.initState();
    _setType = widget.currentSetType;
    _restSec = widget.currentRestSec;
    _weightStep = widget.currentWeightStep;
    _countBoth = widget.currentCountBoth;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.exerciseName,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (widget.onSwap != null ||
                widget.onFlagJointTwinge != null ||
                widget.onDeleteSet != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (widget.onSwap != null)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.swap_horiz, size: 18),
                      label: const Text('Swap Exercise'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onSwap!();
                      },
                    ),
                  if (widget.onFlagJointTwinge != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFD29922),
                        side: BorderSide(
                          color: const Color(0xFFD29922).withValues(alpha: 0.6),
                        ),
                      ),
                      icon: const Icon(Icons.healing_outlined, size: 18),
                      label: const Text('Flag Joint Twinge'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onFlagJointTwinge!();
                      },
                    ),
                  if (widget.onDeleteSet != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5),
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Delete Set'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onDeleteSet!();
                      },
                    ),
                ],
              ),
            ],
            if (widget.onAddChildSet != null) ...[
              const SizedBox(height: 12),
              Text('Add Child Modifier Set', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final mod in const [
                    ('drop', '+ Drop Set'),
                    ('rest_pause', '+ Rest-Pause'),
                    ('cluster', '+ Cluster'),
                    ('myorep', '+ Burst / Myorep'),
                  ])
                    ActionChip(
                      label: Text(mod.$2),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onAddChildSet!(mod.$1);
                      },
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Text('Set Type', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in kSetTypes)
                  ChoiceChip(
                    label: Text(t.replaceAll('_', ' ')),
                    selected: _setType == t,
                    onSelected: (_) {
                      setState(() => _setType = t);
                      widget.onSetTypeChanged(t);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Rest Timer: ${_restSec}s', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      final next = (_restSec - 15).clamp(0, 600);
                      setState(() => _restSec = next);
                      widget.onRestChanged(next);
                    },
                    child: const Text('−15s'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      final next = (_restSec + 15).clamp(0, 600);
                      setState(() => _restSec = next);
                      widget.onRestChanged(next);
                    },
                    child: const Text('+15s'),
                  ),
                ),
              ],
            ),
            if (widget.onWeightStepChanged != null) ...[
              const SizedBox(height: 14),
              Text(
                'Weight Increment (${widget.unit})',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: Text('Auto (${WorkoutLogic.formatNum(widget.resolvedAutoStep)})'),
                    selected: _weightStep == null,
                    onSelected: (_) {
                      setState(() => _weightStep = null);
                      widget.onWeightStepChanged!(null);
                    },
                  ),
                  for (final inc in widget.unit == 'kg'
                      ? const [0.5, 1.0, 1.25, 2.0, 2.5, 5.0]
                      : const [1.0, 2.5, 5.0, 10.0])
                    ChoiceChip(
                      label: Text(WorkoutLogic.formatNum(inc)),
                      selected: _weightStep == inc,
                      onSelected: (_) {
                        setState(() => _weightStep = inc);
                        widget.onWeightStepChanged!(inc);
                      },
                    ),
                ],
              ),
            ],
            if (widget.showCountBothToggle && widget.onCountBothChanged != null) ...[
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Two weights (count both)'),
                subtitle: const Text('Doubles logged weight in tonnage & volume totals'),
                value: _countBoth,
                onChanged: (v) {
                  setState(() => _countBoth = v);
                  widget.onCountBothChanged!(v);
                },
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.onCopyLastSession != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy Last Session'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onCopyLastSession!();
                    },
                  ),
                if (widget.onAddWarmupSets != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.whatshot_outlined, size: 18),
                    label: const Text('+ Warm-up Sets'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onAddWarmupSets!();
                    },
                  ),
                if (widget.onEditSetNote != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_note, size: 18),
                    label: const Text('Set Note'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onEditSetNote!();
                    },
                  ),
                if (widget.onEditGymSetup != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.tune, size: 18),
                    label: const Text('Gym Setup'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onEditGymSetup!();
                    },
                  ),
                if (widget.onOpenPlateCalculator != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calculate_outlined, size: 18),
                    label: const Text('Plate Calc'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onOpenPlateCalculator!();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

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
  VoidCallback? onOpenPlateCalculator,
  VoidCallback? onSwap,
  VoidCallback? onDeleteSet,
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
      onOpenPlateCalculator: onOpenPlateCalculator,
      onSwap: onSwap,
      onDeleteSet: onDeleteSet,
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
    this.onOpenPlateCalculator,
    this.onSwap,
    this.onDeleteSet,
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
  final VoidCallback? onOpenPlateCalculator;
  final VoidCallback? onSwap;
  final VoidCallback? onDeleteSet;

  @override
  State<_ExerciseSettingsContent> createState() => _ExerciseSettingsContentState();
}

class _ExerciseSettingsContentState extends State<_ExerciseSettingsContent> {
  late String _setType;
  late int _restSec;

  @override
  void initState() {
    super.initState();
    _setType = widget.currentSetType;
    _restSec = widget.currentRestSec;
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
                if (widget.onOpenPlateCalculator != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calculate_outlined, size: 18),
                    label: const Text('Plate Calc'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onOpenPlateCalculator!();
                    },
                  ),
                if (widget.onSwap != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: const Text('Swap Exercise'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onSwap!();
                    },
                  ),
              ],
            ),
            if (widget.onDeleteSet != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                label: Text(
                  'Delete Set',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onDeleteSet!();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

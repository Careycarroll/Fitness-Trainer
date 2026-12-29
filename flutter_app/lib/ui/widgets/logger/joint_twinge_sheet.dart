import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/settings_provider.dart';

class JointTwingeResult {
  final Set<String> joints;
  final int? days;
  final ExerciseDef? swapTo;

  const JointTwingeResult({
    required this.joints,
    required this.days,
    this.swapTo,
  });
}

Future<JointTwingeResult?> showJointTwingeSheet(
  BuildContext context, {
  ExerciseDef? focusedExercise,
  required Iterable<ExerciseDef> catalog,
  required Set<String> availableEquipment,
  required Set<String> existingAvoidJoints,
}) {
  return showModalBottomSheet<JointTwingeResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => JointTwingeSheet(
      focusedExercise: focusedExercise,
      catalog: catalog,
      availableEquipment: availableEquipment,
      existingAvoidJoints: existingAvoidJoints,
    ),
  );
}

class JointTwingeSheet extends StatefulWidget {
  const JointTwingeSheet({
    super.key,
    this.focusedExercise,
    required this.catalog,
    required this.availableEquipment,
    required this.existingAvoidJoints,
  });

  final ExerciseDef? focusedExercise;
  final Iterable<ExerciseDef> catalog;
  final Set<String> availableEquipment;
  final Set<String> existingAvoidJoints;

  @override
  State<JointTwingeSheet> createState() => _JointTwingeSheetState();
}

class _JointTwingeSheetState extends State<JointTwingeSheet> {
  static const _durations = <(String, int?)>[
    ('Today (1d)', 1),
    ('3 days', 3),
    ('7 days', 7),
    ('14 days', 14),
    ('Until cleared', null),
  ];

  late final Set<String> _selectedJoints;
  int? _days = 7;
  ExerciseDef? _selectedSwap;

  @override
  void initState() {
    super.initState();
    final loaded = widget.focusedExercise?.jointLoad
            .where((j) => kCanonicalJoints.contains(j))
            .toSet() ??
        <String>{};
    _selectedJoints = Set<String>.from(loaded);
  }

  String _formatJoint(String token) => token
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final focused = widget.focusedExercise;
    final loadedByFocused = focused?.jointLoad.toSet() ?? const <String>{};
    final combinedAvoid = <String>{
      ...widget.existingAvoidJoints,
      ..._selectedJoints,
    };
    final subs = focused == null || _selectedJoints.isEmpty
        ? const <ExerciseDef>[]
        : WorkoutLogic.rankSubstitutes(
            target: focused,
            catalog: widget.catalog,
            availableEquipment: widget.availableEquipment,
            avoidJoints: combinedAvoid,
            limit: 3,
          );
    final activeSwap = _selectedSwap != null && subs.any((s) => s.id == _selectedSwap!.id)
        ? _selectedSwap
        : (subs.isNotEmpty ? subs.first : null);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.healing_outlined, color: Color(0xFFD29922)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Flag Joint Twinge',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            if (focused != null && loadedByFocused.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Loaded by ${focused.name}: ${loadedByFocused.map(_formatJoint).join(', ')}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFFD29922),
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Which joint feels irritated?',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final joint in kCanonicalJoints)
                  FilterChip(
                    avatar: loadedByFocused.contains(joint)
                        ? const Icon(Icons.warning_amber_rounded, size: 16)
                        : null,
                    label: Text(_formatJoint(joint)),
                    selected: _selectedJoints.contains(joint),
                    onSelected: (sel) {
                      setState(() {
                        if (sel) {
                          _selectedJoints.add(joint);
                        } else {
                          _selectedJoints.remove(joint);
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Protect joint for:',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final (label, days) in _durations)
                  ChoiceChip(
                    label: Text(label),
                    selected: _days == days,
                    onSelected: (_) => setState(() => _days = days),
                  ),
              ],
            ),
            if (focused != null && _selectedJoints.isNotEmpty) ...[
              const SizedBox(height: 16),
              Material(
                color: scheme.surfaceContainerHighest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: scheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Joint-Safe Alternatives',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 6),
                      if (subs.isEmpty)
                        Text(
                          'No matching joint-safe substitute found for your current gym.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        )
                      else
                        for (final sub in subs)
                          RadioListTile<String>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: sub.id,
                            groupValue: activeSwap?.id,
                            title: Text(sub.name),
                            subtitle: Text(
                              '${sub.equipment.join(', ')} · ${sub.pattern.replaceAll('_', ' ')}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            onChanged: (_) => setState(() => _selectedSwap = sub),
                          ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (activeSwap != null) ...[
              FilledButton.icon(
                icon: const Icon(Icons.swap_horiz),
                label: Text(
                  'Flag & Swap to ${activeSwap.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: _selectedJoints.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(
                          JointTwingeResult(
                            joints: Set<String>.from(_selectedJoints),
                            days: _days,
                            swapTo: activeSwap,
                          ),
                        ),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton.icon(
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Flag Joint Only'),
              onPressed: _selectedJoints.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(
                        JointTwingeResult(
                          joints: Set<String>.from(_selectedJoints),
                          days: _days,
                        ),
                      ),
            ),
          ],
        ),
      ),
    );
  }
}

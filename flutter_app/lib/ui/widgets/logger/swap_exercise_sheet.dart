import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../engine/load_translation_engine.dart';
import '../../../engine/workout_logic.dart';

Future<ExerciseDef?> showSwapExerciseSheet(
  BuildContext context, {
  required ExerciseDef target,
  required Iterable<ExerciseDef> catalog,
  Set<String> availableEquipment = const {},
  Set<String> excludedEquipment = const {},
  Set<String> avoidJoints = const {},
  double? currentWeightKg,
  String unit = 'lb',
  Map<String, double> priorWeightsByExercise = const {},
}) {
  return showModalBottomSheet<ExerciseDef>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _SwapExerciseContent(
      target: target,
      catalog: catalog,
      availableEquipment: availableEquipment,
      excludedEquipment: excludedEquipment,
      avoidJoints: avoidJoints,
      currentWeightKg: currentWeightKg,
      unit: unit,
      priorWeightsByExercise: priorWeightsByExercise,
    ),
  );
}

class _SwapExerciseContent extends StatefulWidget {
  const _SwapExerciseContent({
    required this.target,
    required this.catalog,
    required this.availableEquipment,
    required this.excludedEquipment,
    required this.avoidJoints,
    this.currentWeightKg,
    this.unit = 'lb',
    this.priorWeightsByExercise = const {},
  });

  final ExerciseDef target;
  final Iterable<ExerciseDef> catalog;
  final Set<String> availableEquipment;
  final Set<String> excludedEquipment;
  final Set<String> avoidJoints;
  final double? currentWeightKg;
  final String unit;
  final Map<String, double> priorWeightsByExercise;

  @override
  State<_SwapExerciseContent> createState() => _SwapExerciseContentState();
}

class _SwapExerciseContentState extends State<_SwapExerciseContent> {
  String _query = '';
  ProgressionDirection _direction = ProgressionDirection.similar;

  String get _directionLabel => switch (_direction) {
        ProgressionDirection.similar => 'Similar',
        ProgressionDirection.easier => 'Easier',
        ProgressionDirection.harder => 'Harder',
      };

  @override
  Widget build(BuildContext context) {
    final recommended = WorkoutLogic.rankProgressionChain(
      target: widget.target,
      catalog: widget.catalog,
      direction: _direction,
      availableEquipment: widget.availableEquipment,
      excludedEquipment: widget.excludedEquipment,
      avoidJoints: widget.avoidJoints,
      limit: 8,
    );
    final q = _query.trim().toLowerCase();
    final filtered = widget.catalog
        .where((e) =>
            e.id != widget.target.id &&
            (q.isEmpty || e.name.toLowerCase().contains(q)))
        .take(40)
        .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Swap ${widget.target.name}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 10),
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search replacement…',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            if (q.isEmpty) ...[
              const SizedBox(height: 10),
              SegmentedButton<ProgressionDirection>(
                segments: const [
                  ButtonSegment(
                    value: ProgressionDirection.similar,
                    label: Text('Similar'),
                  ),
                  ButtonSegment(
                    value: ProgressionDirection.easier,
                    label: Text('Easier'),
                  ),
                  ButtonSegment(
                    value: ProgressionDirection.harder,
                    label: Text('Harder'),
                  ),
                ],
                selected: {_direction},
                onSelectionChanged: (s) => setState(() => _direction = s.first),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                children: [
                  if (q.isEmpty && recommended.isNotEmpty) ...[
                    Text(
                      '$_directionLabel Options',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 6),
                    for (final ex in recommended)
                      () {
                        final translated = LoadTranslationEngine.translate(
                          fromExercise: widget.target,
                          toExercise: ex,
                          currentWeightKg: widget.currentWeightKg,
                          priorTargetWeightKg: widget.priorWeightsByExercise[ex.id],
                          unit: widget.unit,
                        );
                        final showBadge = translated.source != LoadTranslationSource.none ||
                            translated.badgeLabel == 'Bodyweight';
                        return ListTile(
                          dense: true,
                          title: Text(ex.name),
                          subtitle: Text(
                            '$_directionLabel · ${ex.equipment.join(", ")}${ex.unilateral ? " · Unilateral" : ""}',
                          ),
                          trailing: showBadge
                              ? Chip(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  label: Text(
                                    translated.badgeLabel,
                                    style: Theme.of(context).textTheme.labelSmall,
                                  ),
                                )
                              : null,
                          onTap: () => Navigator.of(context).pop(ex),
                        );
                      }(),
                    const Divider(),
                    Text(
                      'All Exercises',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                  for (final ex in filtered)
                    ListTile(
                      dense: true,
                      title: Text(ex.name),
                      subtitle: Text(ex.pattern),
                      onTap: () => Navigator.of(context).pop(ex),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../engine/workout_logic.dart';

Future<ExerciseDef?> showSwapExerciseSheet(
  BuildContext context, {
  required ExerciseDef target,
  required Iterable<ExerciseDef> catalog,
  Set<String> availableEquipment = const {},
  Set<String> excludedEquipment = const {},
  Set<String> avoidJoints = const {},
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
  });

  final ExerciseDef target;
  final Iterable<ExerciseDef> catalog;
  final Set<String> availableEquipment;
  final Set<String> excludedEquipment;
  final Set<String> avoidJoints;

  @override
  State<_SwapExerciseContent> createState() => _SwapExerciseContentState();
}

class _SwapExerciseContentState extends State<_SwapExerciseContent> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final recommended = WorkoutLogic.rankSubstitutes(
      target: widget.target,
      catalog: widget.catalog,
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
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                children: [
                  if (q.isEmpty && recommended.isNotEmpty) ...[
                    Text(
                      'Recommended Substitutes',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 6),
                    for (final ex in recommended)
                      ListTile(
                        dense: true,
                        title: Text(ex.name),
                        subtitle: Text(
                          '${ex.pattern} · ${ex.primaryMuscles.join(", ")}',
                        ),
                        onTap: () => Navigator.of(context).pop(ex),
                      ),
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

import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import '../catalog/custom_exercise_sheet.dart';

class AddExerciseSelection {
  final ExerciseDef exercise;
  final String? targetBlockId;

  const AddExerciseSelection({
    required this.exercise,
    this.targetBlockId,
  });
}

class TargetBlockOption {
  final String? blockId;
  final String label;

  const TargetBlockOption({this.blockId, required this.label});
}

Future<AddExerciseSelection?> showAddExerciseSheet(
  BuildContext context, {
  required Iterable<ExerciseDef> catalog,
  List<TargetBlockOption> targetOptions = const [],
}) {
  return showModalBottomSheet<AddExerciseSelection>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _AddExerciseContent(
      catalog: catalog,
      targetOptions: targetOptions,
    ),
  );
}

class _AddExerciseContent extends StatefulWidget {
  const _AddExerciseContent({
    required this.catalog,
    required this.targetOptions,
  });
  final Iterable<ExerciseDef> catalog;
  final List<TargetBlockOption> targetOptions;

  @override
  State<_AddExerciseContent> createState() => _AddExerciseContentState();
}

class _AddExerciseContentState extends State<_AddExerciseContent> {
  String _query = '';
  String? _selectedBlockId;

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final items = widget.catalog
        .where((e) =>
            q.isEmpty ||
            e.name.toLowerCase().contains(q) ||
            e.primaryMuscles.any((m) => m.toLowerCase().contains(q)))
        .take(60)
        .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.92,
      minChildSize: 0.45,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Add Exercise',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: const Text('New Custom'),
                  onPressed: () => showCustomExerciseSheet(context),
                ),
              ],
            ),
            if (widget.targetOptions.length > 1) ...[
              const SizedBox(height: 6),
              DropdownButtonFormField<String?>(
                value: _selectedBlockId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Target Block',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  for (final opt in widget.targetOptions)
                    DropdownMenuItem<String?>(
                      value: opt.blockId,
                      child: Text(opt.label, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _selectedBlockId = v),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search exercises or muscles…',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final ex = items[i];
                  return ListTile(
                    dense: true,
                    title: Text(ex.name),
                    subtitle: Text(
                      '${ex.pattern} · ${ex.primaryMuscles.join(", ")}',
                    ),
                    onTap: () => Navigator.of(context).pop(
                      AddExerciseSelection(
                        exercise: ex,
                        targetBlockId: _selectedBlockId,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

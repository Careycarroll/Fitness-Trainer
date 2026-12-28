import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';

Future<ExerciseDef?> showAddExerciseSheet(
  BuildContext context, {
  required Iterable<ExerciseDef> catalog,
}) {
  return showModalBottomSheet<ExerciseDef>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _AddExerciseContent(catalog: catalog),
  );
}

class _AddExerciseContent extends StatefulWidget {
  const _AddExerciseContent({required this.catalog});
  final Iterable<ExerciseDef> catalog;

  @override
  State<_AddExerciseContent> createState() => _AddExerciseContentState();
}

class _AddExerciseContentState extends State<_AddExerciseContent> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final items = widget.catalog
        .where((e) => q.isEmpty || e.name.toLowerCase().contains(q))
        .take(50)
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
              'Add Exercise',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 10),
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search exercises…',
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
                    onTap: () => Navigator.of(context).pop(ex),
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

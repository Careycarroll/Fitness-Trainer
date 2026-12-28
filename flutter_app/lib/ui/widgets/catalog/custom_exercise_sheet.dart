import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/db/app_database.dart';
import '../../../providers/app_providers.dart';

const _uuid = Uuid();

Future<void> showCustomExerciseSheet(
  BuildContext context, {
  CustomExercise? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _CustomExerciseContent(existing: existing),
  );
}

class _CustomExerciseContent extends ConsumerStatefulWidget {
  const _CustomExerciseContent({this.existing});
  final CustomExercise? existing;

  @override
  ConsumerState<_CustomExerciseContent> createState() => _CustomExerciseContentState();
}

class _CustomExerciseContentState extends ConsumerState<_CustomExerciseContent> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _instCtrl;
  late String _primaryMuscle;
  late String _pattern;
  late String _trackingType;
  late Set<String> _equipment;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _nameCtrl = TextEditingController(text: ex?.name ?? '');
    _instCtrl = TextEditingController(text: ex?.instructions ?? '');
    _primaryMuscle = ex?.primaryMuscle ?? 'chest';
    _pattern = ex?.pattern ?? 'push_h';
    _trackingType = ex?.trackingType ?? 'weight_reps';
    _equipment = ex == null
        ? {'dumbbell'}
        : (jsonDecode(ex.equipmentJson) as List<dynamic>).map((e) => e.toString()).toSet();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _instCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'New Custom Exercise' : 'Edit Custom Exercise',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Exercise Name',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _primaryMuscle,
              decoration: const InputDecoration(labelText: 'Primary Muscle', border: OutlineInputBorder(), isDense: true),
              items: const ['chest', 'lats', 'upper_back', 'quads', 'hamstrings', 'glutes', 'front_delts', 'side_delts', 'rear_delts', 'biceps', 'triceps', 'calves', 'abs']
                  .map((m) => DropdownMenuItem(value: m, child: Text(m.replaceAll('_', ' '))))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _primaryMuscle = v);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _pattern,
              decoration: const InputDecoration(labelText: 'Pattern', border: OutlineInputBorder(), isDense: true),
              items: const ['push_h', 'push_v', 'pull_h', 'pull_v', 'squat', 'hinge', 'lunge', 'core', 'isolation']
                  .map((p) => DropdownMenuItem(value: p, child: Text(p.replaceAll('_', ' '))))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _pattern = v);
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final eq in const ['barbell', 'dumbbell', 'cable', 'machine', 'bodyweight', 'kettlebell', 'bands'])
                  FilterChip(
                    label: Text(eq),
                    selected: _equipment.contains(eq),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _equipment.add(eq);
                      } else if (_equipment.length > 1) {
                        _equipment.remove(eq);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _instCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Instructions / Cues (optional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                final name = _nameCtrl.text.trim();
                if (name.isEmpty) return;
                final id = widget.existing?.id ?? 'custom_${_uuid.v4().substring(0, 8)}';
                await ref.read(dataRepositoryProvider).upsertCustomExercise(
                      CustomExercisesCompanion.insert(
                        id: id,
                        name: name,
                        primaryMuscle: _primaryMuscle,
                        pattern: Value(_pattern),
                        equipmentJson: Value(jsonEncode(_equipment.toList()..sort())),
                        trackingType: Value(_trackingType),
                        instructions: Value(_instCtrl.text.trim().isEmpty ? null : _instCtrl.text.trim()),
                        createdAt: Value(widget.existing?.createdAt ?? DateTime.now().toUtc().toIso8601String()),
                      ),
                    );
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('Save Exercise'),
            ),
          ],
        ),
      ),
    );
  }
}

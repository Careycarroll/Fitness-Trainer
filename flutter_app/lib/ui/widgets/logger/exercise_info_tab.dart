import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/engine_providers.dart';
import '../anatomy/exercise_3d_preview.dart';

class ExerciseInfoTab extends ConsumerWidget {
  const ExerciseInfoTab({super.key, required this.exercise});
  final ExerciseDef exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final instructions = ref.watch(instructionsProvider).valueOrNull ?? const {};
    final inst = instructions[exercise.id];
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          exercise.name,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Chip(label: Text(exercise.pattern.replaceAll('_', ' '))),
            for (final eq in exercise.equipment)
              Chip(label: Text(eq.replaceAll('_', ' '))),
          ],
        ),
        const SizedBox(height: 12),
        Exercise3dPreview(exercise: exercise, height: 210),
        const SizedBox(height: 12),
        Text('Target Muscles', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final m in exercise.primaryMuscles)
              Chip(
                backgroundColor: scheme.primary.withValues(alpha: 0.2),
                label: Text(m.replaceAll('_', ' ')),
              ),
            for (final m in exercise.secondaryMuscles)
              Chip(label: Text(m.replaceAll('_', ' '))),
          ],
        ),
        const SizedBox(height: 12),
        Text('Form Instructions', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        if (inst == null || inst.steps.isEmpty)
          const Text('No step-by-step instructions available.')
        else
          for (var i = 0; i < inst.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('${i + 1}. ${inst.steps[i]}'),
            ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Copy YouTube Form Search URL'),
          onPressed: () {
            Clipboard.setData(
              ClipboardData(text: WorkoutLogic.youtubeFormSearchUrl(exercise.name)),
            );
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Copied YouTube form search URL')),
            );
          },
        ),
      ],
    );
  }
}

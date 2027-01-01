import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/engine_providers.dart';
import '../../../providers/feature_providers.dart';
import '../../../providers/settings_provider.dart';
import '../anatomy/anatomical_muscle_map.dart';
import '../anatomy/exercise_3d_preview.dart';
import '../anatomy/gpu_mannequin_viewer.dart';

Future<void> showExerciseDetailSheet(
  BuildContext context,
  ExerciseDef exercise,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetCtx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (_, scrollCtrl) => ExerciseDetailBody(
        exercise: exercise,
        scrollController: scrollCtrl,
        onSelectSubstitute: (sub) {
          Navigator.of(sheetCtx).pop();
          showExerciseDetailSheet(context, sub);
        },
      ),
    ),
  );
}

class ExerciseDetailBody extends ConsumerStatefulWidget {
  const ExerciseDetailBody({
    super.key,
    required this.exercise,
    this.scrollController,
    this.onSelectSubstitute,
  });

  final ExerciseDef exercise;
  final ScrollController? scrollController;
  final ValueChanged<ExerciseDef>? onSelectSubstitute;

  @override
  ConsumerState<ExerciseDetailBody> createState() => _ExerciseDetailBodyState();
}

enum _DetailVisualMode { form3d, hdGpu, muscleMap }

class _ExerciseDetailBodyState extends ConsumerState<ExerciseDetailBody> {
  ProgressionDirection _direction = ProgressionDirection.similar;
  _DetailVisualMode _visualMode = _DetailVisualMode.form3d;

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    final instructions = ref.watch(instructionsProvider).valueOrNull ?? const {};
    final exercises = ref.watch(exercisesProvider).valueOrNull ?? const {};
    final activeEquip = ref.watch(activeEquipmentSetProvider);
    final avoidPrefs = ref.watch(
      appPreferencesProvider.select(
        (p) => (avoidJoints: p.avoidJoints, timedAvoidJoints: p.timedAvoidJoints),
      ),
    );
    final avoidJoints = computeEffectiveAvoidJoints(
      avoidPrefs.avoidJoints,
      avoidPrefs.timedAvoidJoints,
    );
    final inst = instructions[exercise.id];
    final chain = WorkoutLogic.rankProgressionChain(
      target: exercise,
      catalog: exercises.values,
      direction: _direction,
      availableEquipment: activeEquip,
      avoidJoints: avoidJoints,
      limit: 5,
    );
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(16),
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
            Chip(label: Text(exercise.trackingType.replaceAll('_', ' '))),
            for (final eq in exercise.equipment)
              Chip(label: Text(eq.replaceAll('_', ' '))),
            for (final j in exercise.jointLoad)
              Chip(label: Text('Joint: ${j.replaceAll('_', ' ')}')),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text(
              switch (_visualMode) {
                _DetailVisualMode.form3d => '3D Form Preview',
                _DetailVisualMode.hdGpu => 'HD 3D Mannequin',
                _DetailVisualMode.muscleMap => 'Target Muscles',
              },
              style: Theme.of(context).textTheme.titleSmall,
            ),
            SegmentedButton<_DetailVisualMode>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              segments: const [
                ButtonSegment(
                  value: _DetailVisualMode.form3d,
                  icon: Icon(Icons.view_in_ar_outlined, size: 16),
                  label: Text('3D Form'),
                ),
                ButtonSegment(
                  value: _DetailVisualMode.hdGpu,
                  icon: Icon(Icons.auto_awesome, size: 16),
                  label: Text('HD 3D'),
                ),
                ButtonSegment(
                  value: _DetailVisualMode.muscleMap,
                  icon: Icon(Icons.accessibility_new, size: 16),
                  label: Text('Muscle Map'),
                ),
              ],
              selected: {_visualMode},
              onSelectionChanged: (s) =>
                  setState(() => _visualMode = s.first),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_visualMode == _DetailVisualMode.form3d)
          Exercise3dPreview(
            exercise: exercise,
            height: 230,
          )
        else if (_visualMode == _DetailVisualMode.hdGpu)
          GpuMannequinViewer(
            primaryMuscles: exercise.primaryMuscles,
            secondaryMuscles: exercise.secondaryMuscles,
            exerciseName: exercise.name,
            pattern: exercise.pattern,
            height: 300,
          )
        else
          Center(
            child: AnatomicalMuscleMap(
              primaryMuscles: exercise.primaryMuscles,
              secondaryMuscles: exercise.secondaryMuscles,
              height: 220,
            ),
          ),
        const SizedBox(height: 8),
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
        const SizedBox(height: 14),
        Text('Form Instructions', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        if (inst == null || inst.steps.isEmpty)
          const Text('No step-by-step instructions available for this exercise.')
        else
          for (var i = 0; i < inst.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('${i + 1}. ${inst.steps[i]}'),
            ),
        const SizedBox(height: 14),
        Text('Progression & Variations', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<ProgressionDirection>(
          segments: const [
            ButtonSegment(value: ProgressionDirection.similar, label: Text('Similar')),
            ButtonSegment(value: ProgressionDirection.easier, label: Text('Easier')),
            ButtonSegment(value: ProgressionDirection.harder, label: Text('Harder')),
          ],
          selected: {_direction},
          onSelectionChanged: (s) => setState(() => _direction = s.first),
        ),
        const SizedBox(height: 6),
        if (chain.isEmpty)
          Text(
            'No matching variations found for your current gym and joint filters.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          )
        else
          for (final sub in chain)
            ListTile(
              dense: true,
              title: Text(sub.name),
              subtitle: Text(
                '${sub.equipment.join(", ")}${sub.unilateral ? " · Unilateral" : ""}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => widget.onSelectSubstitute?.call(sub),
            ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Copy YouTube Form Search URL'),
          onPressed: () {
            final url = WorkoutLogic.youtubeFormSearchUrl(exercise.name);
            Clipboard.setData(ClipboardData(text: url));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Copied YouTube search URL')),
            );
          },
        ),
      ],
    );
  }
}

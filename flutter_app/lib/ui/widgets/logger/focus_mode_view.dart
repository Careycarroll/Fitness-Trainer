import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../engine/plate_inventory.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/progression_provider.dart';
import '../../../providers/settings_provider.dart';
import 'animated_complete_button.dart';
import 'gym_setup_pill.dart';
import 'numeric_entry_sheet.dart';
import 'plate_stack_graphic.dart';

class FocusModeView extends ConsumerWidget {
  const FocusModeView({
    super.key,
    required this.blocks,
    required this.sets,
    required this.exercises,
    required this.focusedIndex,
    required this.unit,
    this.exercisePrefs = const {},
    this.plateInventory,
    this.defaultPlateIncrement,
    required this.onChangeFocus,
    required this.onStepWeight,
    required this.onSetWeight,
    required this.onStepReps,
    required this.onSetReps,
    required this.onSetDuration,
    required this.onToggleComplete,
    required this.onOpenSetSettings,
    required this.onOpenPlateCalculator,
    this.onDeleteSet,
    this.onAddExercise,
  });

  final List<WorkoutBlock> blocks;
  final List<LoggedSet> sets;
  final Map<String, ExerciseDef> exercises;
  final int focusedIndex;
  final String unit;
  final Map<String, ExercisePref> exercisePrefs;
  final GymPlateInventory? plateInventory;
  final double? defaultPlateIncrement;
  final ValueChanged<int> onChangeFocus;
  final void Function(LoggedSet set, double delta) onStepWeight;
  final void Function(LoggedSet set, double value) onSetWeight;
  final void Function(LoggedSet set, int delta) onStepReps;
  final void Function(LoggedSet set, int value) onSetReps;
  final void Function(LoggedSet set, int value) onSetDuration;
  final ValueChanged<LoggedSet> onToggleComplete;
  final void Function(LoggedSet set, ExerciseDef? ex) onOpenSetSettings;
  final ValueChanged<LoggedSet> onOpenPlateCalculator;
  final ValueChanged<LoggedSet>? onDeleteSet;
  final VoidCallback? onAddExercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (sets.isEmpty) {
      return Center(
        child: FilledButton.icon(
          onPressed: onAddExercise,
          icon: const Icon(Icons.add),
          label: const Text('Add Exercise'),
        ),
      );
    }

    final gesturePrefs = ref.watch(
      appPreferencesProvider.select(
        (p) => (
          gestureShortcutsEnabled: p.gestureShortcutsEnabled,
          hapticsEnabled: p.hapticsEnabled,
          showCoachNotes: p.showCoachNotes,
        ),
      ),
    );

    final idx = focusedIndex.clamp(0, sets.length - 1);
    final activeSet = sets[idx];
    final blk = blocks.where((b) => b.id == activeSet.blockId).firstOrNull;
    final ex = resolveExerciseDisplay(activeSet.exerciseId, exercises);
    final isTime = ex.trackingType == 'time' ||
        (activeSet.durationSec != null && activeSet.reps == null);
    final wtDisp = WorkoutLogic.kgToDisplay(activeSet.weightKg, unit);
    final wtStr = WorkoutLogic.formatNum(wtDisp).isEmpty ? '0' : WorkoutLogic.formatNum(wtDisp);
    final pref = exercisePrefs[ex.id];
    final step = WorkoutLogic.weightStepFor(
      ex,
      unit,
      customStep: pref?.stepForUnit(unit),
      defaultPlateIncrement: defaultPlateIncrement,
    );
    final header = WorkoutLogic.weightHeaderLabel(
      ex,
      unit,
      countBothOverride: pref?.countBoth,
    );
    final mult = WorkoutLogic.volumeLoadMultiplier(
      ex,
      countBothOverride: pref?.countBoth,
    );
    final loadLabel = mult == 2.0 ? 'Load ($header) · ×2 vol' : 'Load ($header)';
    final plates = !isTime
        ? WorkoutLogic.formatInlinePlates(
            wtDisp,
            unit,
            equipment: ex.equipment,
            inventory: plateInventory,
          )
        : null;
    final badge = WorkoutLogic.setTypeBadge(activeSet.setType, activeSet.dropIndex, idx + 1);
    final scheme = Theme.of(context).colorScheme;
    final groupLabel = blk != null && blk.blockType != 'straight'
        ? (blk.title?.trim().isNotEmpty == true
            ? blk.title!
            : WorkoutLogic.blockLabel(blk.blockType))
        : null;

    final card = Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: scheme.primary.withValues(alpha: 0.5), width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (groupLabel != null) ...[
                  Text(
                    groupLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 4),
                ],
                Row(
                  children: [
                    ActionChip(
                      label: Text(
                        activeSet.parentSetId != null ? '↳ $badge' : badge,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () => onOpenSetSettings(activeSet, ex),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ex.name,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          Text(
                            'Set ${idx + 1} / ${sets.length}${activeSet.isPr == 1 ? ' · PR!' : ''}',
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: scheme.primary,
                                ),
                          ),
                          GymSetupNotePill(
                            exerciseId: ex.id,
                            exerciseName: ex.name,
                            padding: const EdgeInsets.only(top: 4),
                          ),
                          if (gesturePrefs.showCoachNotes)
                            Builder(
                              builder: (ctx) {
                                final note = ref.watch(
                                  exerciseCoachNoteProvider(
                                    (exerciseId: ex.id, unit: unit),
                                  ),
                                );
                                if (note == null) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(6),
                                    onTap: () => onOpenSetSettings(activeSet, ex),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: scheme.primary.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.auto_awesome_outlined,
                                            size: 13,
                                            color: scheme.primary,
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              note,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                                                    color: scheme.primary,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                    if (activeSet.isComplete == 0 && onDeleteSet != null)
                      IconButton(
                        tooltip: 'Remove set',
                        icon: Icon(Icons.delete_outline, color: scheme.error),
                        onPressed: () => onDeleteSet!(activeSet),
                      ),
                    IconButton(
                      tooltip: 'Set Options',
                      icon: const Icon(Icons.more_vert),
                      onPressed: () => onOpenSetSettings(activeSet, ex),
                    ),
                  ],
                ),
                if (plates != null) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => onOpenPlateCalculator(activeSet),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          PlateStackGraphic.fromLoad(
                            totalWeightDisplay: wtDisp,
                            unit: unit,
                            equipment: ex.equipment,
                            inventory: plateInventory,
                            maxHeight: 26,
                            showLabels: false,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '◎ $plates',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (activeSet.notes != null && activeSet.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    '📝 ${activeSet.notes!.trim()}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.primary,
                        ),
                  ),
                ],
                const SizedBox(height: 16),
                if (!isTime) ...[
                  _BigSplitStepper(
                    label: loadLabel,
                    value: wtStr,
                    onDec: () => onStepWeight(activeSet, -step),
                    onInc: () => onStepWeight(activeSet, step),
                    onTapValue: () async {
                      final entered = await showNumericEntrySheet(
                        context,
                        title: 'Enter Load ($header)',
                        initialValue: wtStr,
                        allowDecimal: true,
                        suffix: header,
                      );
                      if (entered != null) onSetWeight(activeSet, entered);
                    },
                  ),
                  const SizedBox(height: 12),
                  _BigSplitStepper(
                    label: 'Reps',
                    value: '${activeSet.reps ?? 0}',
                    onDec: () => onStepReps(activeSet, -1),
                    onInc: () => onStepReps(activeSet, 1),
                    onTapValue: () async {
                      final entered = await showNumericEntrySheet(
                        context,
                        title: 'Enter Reps',
                        initialValue: '${activeSet.reps ?? 0}',
                        allowDecimal: false,
                      );
                      if (entered != null) onSetReps(activeSet, entered.round());
                    },
                  ),
                ] else ...[
                  _BigSplitStepper(
                    label: 'Duration (sec)',
                    value: '${activeSet.durationSec ?? 45}s',
                    onDec: () => onSetDuration(
                        activeSet, ((activeSet.durationSec ?? 45) - 5).clamp(0, 7200)),
                    onInc: () => onSetDuration(
                        activeSet, ((activeSet.durationSec ?? 45) + 5).clamp(0, 7200)),
                    onTapValue: () async {
                      final entered = await showNumericEntrySheet(
                        context,
                        title: 'Enter Duration (sec)',
                        initialValue: '${activeSet.durationSec ?? 45}',
                        allowDecimal: false,
                        suffix: 's',
                      );
                      if (entered != null) onSetDuration(activeSet, entered.round());
                    },
                  ),
                ],
                const SizedBox(height: 18),
                AnimatedCompleteButton(
                  isComplete: activeSet.isComplete == 1,
                  isPr: activeSet.isPr == 1,
                  minHeight: 48,
                  onPressed: () => onToggleComplete(activeSet),
                ),
                if (gesturePrefs.gestureShortcutsEnabled) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Swipe ◀▶ sets · Double-tap card to complete',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
        );

    final activeCard = gesturePrefs.gestureShortcutsEnabled
        ? GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (details) {
              final vel = details.primaryVelocity;
              if (vel == null || vel.abs() < 350.0) return;
              if (vel < -350.0 && idx < sets.length - 1) {
                if (gesturePrefs.hapticsEnabled) {
                  try {
                    HapticFeedback.lightImpact();
                  } catch (_) {}
                }
                onChangeFocus(idx + 1);
              } else if (vel > 350.0 && idx > 0) {
                if (gesturePrefs.hapticsEnabled) {
                  try {
                    HapticFeedback.lightImpact();
                  } catch (_) {}
                }
                onChangeFocus(idx - 1);
              }
            },
            onDoubleTap: () {
              if (gesturePrefs.hapticsEnabled) {
                try {
                  HapticFeedback.mediumImpact();
                } catch (_) {}
              }
              onToggleComplete(activeSet);
            },
            child: card,
          )
        : card;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        activeCard,
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: idx > 0 ? () => onChangeFocus(idx - 1) : null,
                child: const Text('< Prev'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: idx < sets.length - 1 ? () => onChangeFocus(idx + 1) : null,
                child: const Text('Next >'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BigSplitStepper extends StatelessWidget {
  const _BigSplitStepper({
    required this.label,
    required this.value,
    required this.onDec,
    required this.onInc,
    required this.onTapValue,
  });

  final String label;
  final String value;
  final VoidCallback onDec;
  final VoidCallback onInc;
  final VoidCallback onTapValue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 4),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Decrease $label',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.remove),
                onPressed: onDec,
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onTapValue,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Center(
                      child: Text(
                        value,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Increase $label',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.add),
                onPressed: onInc,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

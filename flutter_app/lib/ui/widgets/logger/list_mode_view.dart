import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../engine/plate_inventory.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/settings_provider.dart';
import 'animated_complete_button.dart';
import 'gym_setup_pill.dart';
import 'numeric_entry_sheet.dart';
import 'wod_group_panel.dart';

const _groupPalette = <Color>[
  Color(0xFF58A6FF),
  Color(0xFFD2A8FF),
  Color(0xFF3FB950),
  Color(0xFFF0883E),
  Color(0xFFF778BA),
];

/// List view matching Kotlin's ListTrackView + ExerciseSetCard:
/// - Outer bordered grouping box delimiter for grouped/conditioning blocks
/// - Inner exercise card delimiter
/// - Individually bordered set boxes inside each exercise card
class ListModeView extends StatelessWidget {
  const ListModeView({
    super.key,
    required this.blocks,
    required this.sets,
    required this.exercises,
    required this.unit,
    this.exercisePrefs = const {},
    this.plateInventory,
    this.defaultPlateIncrement,
    this.focusedSetId,
    required this.onSelectSet,
    required this.onStepWeight,
    required this.onSetWeight,
    required this.onStepReps,
    required this.onSetReps,
    required this.onSetDuration,
    required this.onToggleComplete,
    required this.onAddSet,
    required this.onOpenSetSettings,
    required this.onOpenPlateCalculator,
    required this.onSaveWodScore,
    this.onDeleteSet,
    this.onAddExercise,
  });

  final List<WorkoutBlock> blocks;
  final List<LoggedSet> sets;
  final Map<String, ExerciseDef> exercises;
  final String unit;
  final Map<String, ExercisePref> exercisePrefs;
  final GymPlateInventory? plateInventory;
  final double? defaultPlateIncrement;
  final String? focusedSetId;
  final ValueChanged<LoggedSet> onSelectSet;
  final void Function(LoggedSet set, double delta) onStepWeight;
  final void Function(LoggedSet set, double value) onSetWeight;
  final void Function(LoggedSet set, int delta) onStepReps;
  final void Function(LoggedSet set, int value) onSetReps;
  final void Function(LoggedSet set, int value) onSetDuration;
  final ValueChanged<LoggedSet> onToggleComplete;
  final void Function(String blockId, String exerciseId) onAddSet;
  final void Function(LoggedSet set, ExerciseDef? ex) onOpenSetSettings;
  final ValueChanged<LoggedSet> onOpenPlateCalculator;
  final Future<void> Function(String blockId, int durationSec, int? rounds, int? extraReps) onSaveWodScore;
  final ValueChanged<LoggedSet>? onDeleteSet;
  final VoidCallback? onAddExercise;

  @override
  Widget build(BuildContext context) {
    if (blocks.isEmpty || sets.isEmpty) {
      return Center(
        child: FilledButton.icon(
          onPressed: onAddExercise,
          icon: const Icon(Icons.add),
          label: const Text('Add Exercise'),
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    var colorIdx = 0;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
      itemCount: blocks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, bIdx) {
        final blk = blocks[bIdx];
        final blkSets = sets.where((s) => s.blockId == blk.id).toList();
        final exIds = <String>[];
        for (final s in blkSets) {
          if (!exIds.contains(s.exerciseId)) exIds.add(s.exerciseId);
        }
        if (exIds.isEmpty) return const SizedBox.shrink();

        final isCond = WorkoutLogic.condBlockTypes.contains(blk.blockType);
        final isGrouped =
            (WorkoutLogic.isGroupedBlockType(blk.blockType) && exIds.length > 1) || isCond;
        final groupColor = isGrouped
            ? _groupPalette[colorIdx++ % _groupPalette.length]
            : scheme.primary;

        if (isGrouped) {
          final grpTitle = blk.title?.trim().isNotEmpty == true
              ? blk.title!
              : (blk.blockType == 'superset'
                  ? '${exIds.length >= 3 ? 'Giant Set' : 'Superset'} (${exIds.length})'
                  : '${WorkoutLogic.blockLabel(blk.blockType)} (${exIds.length})');

          return Card(
            margin: EdgeInsets.zero,
            color: groupColor.withValues(alpha: 0.06),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: groupColor.withValues(alpha: 0.55), width: 1.25),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.link, size: 16, color: groupColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          grpTitle,
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: groupColor,
                              ),
                        ),
                      ),
                    ],
                  ),
                  if (isCond) ...[
                    const SizedBox(height: 8),
                    WodGroupPanel(
                      block: blk,
                      blockSets: blkSets,
                      exerciseNames: {
                        for (final e in exercises.entries) e.key: e.value.name,
                      },
                      onSaveScore: (dur, rounds, extra) =>
                          onSaveWodScore(blk.id, dur, rounds, extra),
                    ),
                  ],
                  const SizedBox(height: 8),
                  for (var i = 0; i < exIds.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _buildExerciseBox(
                      context,
                      blk: blk,
                      exId: exIds[i],
                      exSets: blkSets.where((s) => s.exerciseId == exIds[i]).toList(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        final exId = exIds.first;
        return _buildExerciseBox(
          context,
          blk: blk,
          exId: exId,
          exSets: blkSets.where((s) => s.exerciseId == exId).toList(),
        );
      },
    );
  }

  Widget _buildExerciseBox(
    BuildContext context, {
    required WorkoutBlock blk,
    required String exId,
    required List<LoggedSet> exSets,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final ex = resolveExerciseDisplay(exId, exercises);
    final pref = exercisePrefs[ex.id];
    final header = WorkoutLogic.weightHeaderLabel(
      ex,
      unit,
      countBothOverride: pref?.countBoth,
    );
    final mult = WorkoutLogic.volumeLoadMultiplier(
      ex,
      countBothOverride: pref?.countBoth,
    );
    final isCurrentExercise = exSets.any((s) => s.id == focusedSetId);
    final isTime = ex.trackingType == 'time' ||
        (exSets.isNotEmpty && exSets.first.durationSec != null && exSets.first.reps == null);
    final step = WorkoutLogic.weightStepFor(
      ex,
      unit,
      customStep: pref?.stepForUnit(unit),
      defaultPlateIncrement: defaultPlateIncrement,
    );

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isCurrentExercise
              ? scheme.primary.withValues(alpha: 0.75)
              : scheme.outlineVariant,
          width: isCurrentExercise ? 1.5 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: exSets.isNotEmpty ? () => onSelectSet(exSets.first) : null,
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${ex.name} ($header)',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (mult == 2.0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '×2',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Set'),
                  onPressed: () => onAddSet(blk.id, exId),
                ),
              ],
            ),
            GymSetupNotePill(
              exerciseId: ex.id,
              exerciseName: ex.name,
              padding: const EdgeInsets.only(top: 2, bottom: 2),
            ),
            if (!isTime) ...[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 38,
                      child: Text(
                        'Set',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                    Expanded(
                      flex: 5,
                      child: Center(
                        child: Text(
                          'Weight ($header)',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 4,
                      child: Center(
                        child: Text(
                          'Reps',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
            for (var i = 0; i < exSets.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _buildSetBox(
                context,
                st: exSets[i],
                ex: ex,
                indexInExercise: i,
                isTime: isTime,
                step: step,
                header: header,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSetBox(
    BuildContext context, {
    required LoggedSet st,
    required ExerciseDef ex,
    required int indexInExercise,
    required bool isTime,
    required double step,
    required String header,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final wtDisp = WorkoutLogic.kgToDisplay(st.weightKg, unit);
    final wtStr = WorkoutLogic.formatNum(wtDisp).isEmpty ? '0' : WorkoutLogic.formatNum(wtDisp);
    final isChild = st.parentSetId != null;
    final setNum = indexInExercise + 1;
    final badge = WorkoutLogic.setTypeBadge(st.setType, st.dropIndex, setNum);
    final plates = !isTime
        ? WorkoutLogic.formatInlinePlates(
            wtDisp,
            unit,
            equipment: ex.equipment,
            inventory: plateInventory,
          )
        : null;
    final isDone = st.isComplete == 1;
    final isFocused = focusedSetId == st.id;

    final boxBg = isDone
        ? const Color(0xFF3FB950).withValues(alpha: 0.08)
        : (isFocused
            ? scheme.primary.withValues(alpha: 0.08)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.45));
    final boxBorder = isFocused
        ? scheme.primary
        : (isDone ? const Color(0xFF3FB950).withValues(alpha: 0.5) : scheme.outlineVariant);

    final rowContent = Padding(
      padding: EdgeInsets.only(left: isChild ? 16 : 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onSelectSet(st),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: boxBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: boxBorder, width: isFocused ? 1.4 : 1.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => onOpenSetSettings(st, ex),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Text(
                        isChild ? '↳ $badge' : badge,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isChild ? scheme.primary : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  if (!isTime) ...[
                    Expanded(
                      flex: 5,
                      child: _CompactSplitStepper(
                        value: wtStr,
                        onDec: () => onStepWeight(st, -step),
                        onInc: () => onStepWeight(st, step),
                        onTapValue: () async {
                          final entered = await showNumericEntrySheet(
                            context,
                            title: 'Enter Load ($header)',
                            initialValue: wtStr,
                            allowDecimal: true,
                            suffix: header,
                          );
                          if (entered != null) onSetWeight(st, entered);
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 4,
                      child: _CompactSplitStepper(
                        value: '${st.reps ?? 0}',
                        onDec: () => onStepReps(st, -1),
                        onInc: () => onStepReps(st, 1),
                        onTapValue: () async {
                          final entered = await showNumericEntrySheet(
                            context,
                            title: 'Enter Reps',
                            initialValue: '${st.reps ?? 0}',
                            allowDecimal: false,
                          );
                          if (entered != null) onSetReps(st, entered.round());
                        },
                      ),
                    ),
                  ] else ...[
                    Expanded(
                      flex: 9,
                      child: _CompactSplitStepper(
                        value: '${st.durationSec ?? 45}s',
                        onDec: () =>
                            onSetDuration(st, ((st.durationSec ?? 45) - 5).clamp(0, 7200)),
                        onInc: () =>
                            onSetDuration(st, ((st.durationSec ?? 45) + 5).clamp(0, 7200)),
                        onTapValue: () async {
                          final entered = await showNumericEntrySheet(
                            context,
                            title: 'Enter Duration (sec)',
                            initialValue: '${st.durationSec ?? 45}',
                            allowDecimal: false,
                            suffix: 's',
                          );
                          if (entered != null) onSetDuration(st, entered.round());
                        },
                      ),
                    ),
                  ],
                  if (!isDone && onDeleteSet != null)
                    IconButton(
                      tooltip: 'Remove set',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.remove_circle_outline,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onPressed: () => onDeleteSet!(st),
                    ),
                  IconButton(
                    tooltip: isDone
                        ? 'Mark set $setNum incomplete'
                        : 'Mark set $setNum complete',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: AnimatedCompleteIcon(isComplete: isDone),
                    onPressed: () => onToggleComplete(st),
                  ),
                ],
              ),
              if (plates != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6, top: 2),
                  child: InkWell(
                    onTap: () => onOpenPlateCalculator(st),
                    child: Text(
                      '◎ $plates',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ),
              if (st.notes != null && st.notes!.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 6, top: 2),
                  child: Text(
                    '📝 ${st.notes!.trim()}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                        ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!isDone && onDeleteSet != null) {
      return Dismissible(
        key: ValueKey('list_del_${st.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
        ),
        onDismissed: (_) => onDeleteSet!(st),
        child: rowContent,
      );
    }
    return rowContent;
  }
}

class _CompactSplitStepper extends StatelessWidget {
  const _CompactSplitStepper({
    required this.value,
    required this.onDec,
    required this.onInc,
    required this.onTapValue,
  });

  final String value;
  final VoidCallback onDec;
  final VoidCallback onInc;
  final VoidCallback onTapValue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onDec,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text('−', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onTapValue,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Center(
                  child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ),
          InkWell(
            onTap: onInc,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text('+', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }
}

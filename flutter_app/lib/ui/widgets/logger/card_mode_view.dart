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

const List<Color> _kGroupPalette = [
  Color(0xFF4EA8DE),
  Color(0xFF52B788),
  Color(0xFFF4A261),
  Color(0xFFB5838D),
  Color(0xFF9B5DE5),
];

class CardModeView extends StatelessWidget {
  const CardModeView({
    super.key,
    required this.blocks,
    required this.sets,
    required this.exercises,
    required this.unit,
    this.exercisePrefs = const {},
    this.plateInventory,
    this.defaultPlateIncrement,
    this.editOrder = false,
    this.selectedBlockIds = const {},
    required this.onToggleBlockSelection,
    required this.onMoveBlock,
    required this.onMoveExerciseInBlock,
    required this.onUnlinkExercise,
    required this.onEditGroupSettings,
    required this.onSaveWodScore,
    required this.onStepWeight,
    required this.onSetWeight,
    required this.onStepReps,
    required this.onSetReps,
    required this.onToggleComplete,
    required this.onAddSet,
    required this.onOpenSetSettings,
    required this.onOpenPlateCalculator,
    required this.onOpenExerciseHistoryInfo,
    required this.onSwapExercise,
    required this.onDeleteBlock,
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
  final bool editOrder;
  final Set<String> selectedBlockIds;
  final ValueChanged<String> onToggleBlockSelection;
  final void Function(String blockId, int delta) onMoveBlock;
  final void Function(String blockId, String exerciseId, int delta) onMoveExerciseInBlock;
  final void Function(String blockId, String exerciseId) onUnlinkExercise;
  final ValueChanged<WorkoutBlock> onEditGroupSettings;
  final Future<void> Function(String blockId, int durationSec, int? roundsCompleted, int? extraReps) onSaveWodScore;
  final void Function(LoggedSet set, double delta) onStepWeight;
  final void Function(LoggedSet set, double value) onSetWeight;
  final void Function(LoggedSet set, int delta) onStepReps;
  final void Function(LoggedSet set, int value) onSetReps;
  final ValueChanged<LoggedSet> onToggleComplete;
  final void Function(String blockId, String exerciseId) onAddSet;
  final void Function(LoggedSet set, ExerciseDef? ex) onOpenSetSettings;
  final ValueChanged<LoggedSet> onOpenPlateCalculator;
  final void Function(String blockId, ExerciseDef ex) onOpenExerciseHistoryInfo;
  final void Function(String blockId, ExerciseDef target) onSwapExercise;
  final void Function(WorkoutBlock block, List<LoggedSet> blockSets) onDeleteBlock;
  final ValueChanged<LoggedSet>? onDeleteSet;
  final VoidCallback? onAddExercise;

  @override
  Widget build(BuildContext context) {
    if (blocks.isEmpty) {
      return Center(
        child: FilledButton.icon(
          onPressed: onAddExercise,
          icon: const Icon(Icons.add),
          label: const Text('Add Exercise'),
        ),
      );
    }

    final groupColorByBlockId = <String, Color>{};
    var colorIdx = 0;
    for (final b in blocks) {
      final exCount = sets.where((s) => s.blockId == b.id).map((s) => s.exerciseId).toSet().length;
      if (WorkoutLogic.isGroupedBlockType(b.blockType) && exCount > 1) {
        groupColorByBlockId[b.id] = _kGroupPalette[colorIdx++ % _kGroupPalette.length];
      }
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: blocks.length,
      separatorBuilder: (_, idx) {
        final prevIsCond = WorkoutLogic.condBlockTypes.contains(blocks[idx].blockType);
        final nextIsCond = idx + 1 < blocks.length &&
            WorkoutLogic.condBlockTypes.contains(blocks[idx + 1].blockType);
        if (prevIsCond && nextIsCond) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Break · Rest 2–3 min before next block',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
          );
        }
        return const SizedBox(height: 10);
      },
      itemBuilder: (_, bIdx) {
        final blk = blocks[bIdx];
        final blkSets = sets.where((s) => s.blockId == blk.id).toList();
        final isCond = WorkoutLogic.condBlockTypes.contains(blk.blockType);
        final distinctExIds = <String>[];
        for (final s in blkSets) {
          if (!distinctExIds.contains(s.exerciseId)) {
            distinctExIds.add(s.exerciseId);
          }
        }
        final firstExId = distinctExIds.isNotEmpty ? distinctExIds.first : null;
        final firstEx = firstExId != null ? resolveExerciseDisplay(firstExId, exercises) : null;
        final firstPref = firstEx != null ? exercisePrefs[firstEx.id] : null;
        final firstHeader = WorkoutLogic.weightHeaderLabel(
          firstEx,
          unit,
          countBothOverride: firstPref?.countBoth,
        );
        final isMultiExerciseBlock = distinctExIds.length > 1;
        final groupColor = groupColorByBlockId[blk.id];
        final isSelected = selectedBlockIds.contains(blk.id);
        final scheme = Theme.of(context).colorScheme;

        final groupTitle = blk.title != null && blk.title!.trim().isNotEmpty
            ? blk.title!
            : (isMultiExerciseBlock
                ? (blk.blockType == 'superset'
                    ? '${distinctExIds.length >= 3 ? "Giant Set" : "Superset"} (${distinctExIds.length})'
                    : '${WorkoutLogic.blockLabel(blk.blockType)} (${distinctExIds.length})')
                : '${firstEx?.name ?? "Block ${bIdx + 1}"} ($firstHeader)');

        return Card(
          margin: EdgeInsets.zero,
          color: isSelected
              ? scheme.primary.withValues(alpha: 0.12)
              : groupColor?.withValues(alpha: 0.08),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: isSelected
                  ? scheme.primary
                  : (groupColor?.withValues(alpha: 0.55) ?? scheme.outlineVariant),
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (editOrder)
                      Checkbox(
                        visualDensity: VisualDensity.compact,
                        value: isSelected,
                        onChanged: (_) => onToggleBlockSelection(blk.id),
                      ),
                    if (groupColor != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: groupColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          groupTitle,
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: groupColor,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      )
                    else
                      Expanded(
                        child: InkWell(
                          onTap: firstEx != null && !editOrder
                              ? () => onOpenExerciseHistoryInfo(blk.id, firstEx)
                              : (editOrder ? () => onToggleBlockSelection(blk.id) : null),
                          child: Text(
                            groupTitle,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                      ),
                    if (groupColor != null) const Spacer(),
                    if (editOrder) ...[
                      IconButton(
                        tooltip: 'Move Block Up',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.arrow_upward, size: 18),
                        onPressed: bIdx > 0 ? () => onMoveBlock(blk.id, -1) : null,
                      ),
                      IconButton(
                        tooltip: 'Move Block Down',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.arrow_downward, size: 18),
                        onPressed: bIdx < blocks.length - 1 ? () => onMoveBlock(blk.id, 1) : null,
                      ),
                    ] else ...[
                      IconButton(
                        tooltip: 'Block / Group Settings',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.tune,
                          size: 18,
                          color: groupColor ?? scheme.onSurfaceVariant,
                        ),
                        onPressed: () => onEditGroupSettings(blk),
                      ),
                      if (!isMultiExerciseBlock && firstEx != null) ...[
                        IconButton(
                          tooltip: 'History & Form Info',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.info_outline, size: 18),
                          onPressed: () => onOpenExerciseHistoryInfo(blk.id, firstEx),
                        ),
                        IconButton(
                          tooltip: 'Swap',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.swap_horiz, size: 18),
                          onPressed: () => onSwapExercise(blk.id, firstEx),
                        ),
                      ],
                      IconButton(
                        tooltip: 'Delete Block',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () => onDeleteBlock(blk, blkSets),
                      ),
                    ],
                  ],
                ),
                if (!isMultiExerciseBlock && firstEx != null)
                  GymSetupNotePill(
                    exerciseId: firstEx.id,
                    exerciseName: firstEx.name,
                    padding: const EdgeInsets.only(top: 4),
                  ),
                if (isCond) ...[
                  const SizedBox(height: 6),
                  WodGroupPanel(
                    block: blk,
                    blockSets: blkSets,
                    exerciseNames: {
                      for (final id in distinctExIds)
                        id: resolveExerciseDisplay(id, exercises).name,
                    },
                    onSaveScore: (dur, rounds, extra) =>
                        onSaveWodScore(blk.id, dur, rounds, extra),
                  ),
                ],
                const SizedBox(height: 8),
                if (!isMultiExerciseBlock)
                  for (var i = 0; i < blkSets.length; i++)
                    _buildSetRow(context, blkSets[i], i)
                else
                  for (var exIdx = 0; exIdx < distinctExIds.length; exIdx++)
                    _buildGroupedExerciseCard(
                      context,
                      blk: blk,
                      exIdx: exIdx,
                      totalEx: distinctExIds.length,
                      exId: distinctExIds[exIdx],
                      exSets: blkSets
                          .where((s) => s.exerciseId == distinctExIds[exIdx])
                          .toList(),
                    ),
                if (firstExId != null && !isMultiExerciseBlock && !editOrder)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Add Set'),
                      onPressed: () => onAddSet(blk.id, firstExId),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGroupedExerciseCard(
    BuildContext context, {
    required WorkoutBlock blk,
    required int exIdx,
    required int totalEx,
    required String exId,
    required List<LoggedSet> exSets,
  }) {
    final ex = resolveExerciseDisplay(exId, exercises);
    final pref = exercisePrefs[ex.id];
    final header = WorkoutLogic.weightHeaderLabel(
      ex,
      unit,
      countBothOverride: pref?.countBoth,
    );
    final isTimeOnly = exSets.isNotEmpty &&
        exSets.every((s) => (s.durationSec ?? 0) > 0 && s.reps == null);
    final doneCount = exSets.where((s) => s.isComplete == 1).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 11,
                backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                child: Text(
                  '${exIdx + 1}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: () => onOpenExerciseHistoryInfo(blk.id, ex),
                  child: Text(
                    '${ex.name} ($header)',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ),
              if (editOrder) ...[
                IconButton(
                  tooltip: 'Move Up',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_upward, size: 16),
                  onPressed: exIdx > 0 ? () => onMoveExerciseInBlock(blk.id, exId, -1) : null,
                ),
                IconButton(
                  tooltip: 'Move Down',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_downward, size: 16),
                  onPressed: exIdx < totalEx - 1 ? () => onMoveExerciseInBlock(blk.id, exId, 1) : null,
                ),
                TextButton(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: () => onUnlinkExercise(blk.id, exId),
                  child: const Text('Unlink'),
                ),
              ] else ...[
                Text(
                  '$doneCount/${exSets.length}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                IconButton(
                  tooltip: 'Add Set',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.add, size: 16),
                  onPressed: () => onAddSet(blk.id, exId),
                ),
              ],
            ],
          ),
          GymSetupNotePill(
            exerciseId: ex.id,
            exerciseName: ex.name,
            padding: const EdgeInsets.only(top: 4),
          ),
          if (!editOrder) ...[
            const SizedBox(height: 6),
            if (isTimeOnly)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var rIdx = 0; rIdx < exSets.length; rIdx++)
                    FilterChip(
                      label: Text('R${rIdx + 1} · ${exSets[rIdx].durationSec}s'),
                      selected: exSets[rIdx].isComplete == 1,
                      onSelected: (_) => onToggleComplete(exSets[rIdx]),
                    ),
                ],
              )
            else
              for (var rIdx = 0; rIdx < exSets.length; rIdx++)
                _buildSetRow(context, exSets[rIdx], rIdx),
          ],
        ],
      ),
    );
  }

  Widget _buildSetRow(
    BuildContext context,
    LoggedSet st,
    int index,
  ) {
    final ex = resolveExerciseDisplay(st.exerciseId, exercises);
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
    final wtDisp = WorkoutLogic.kgToDisplay(st.weightKg, unit);
    final wtStr = WorkoutLogic.formatNum(wtDisp).isEmpty ? '0' : WorkoutLogic.formatNum(wtDisp);
    final isChild = st.parentSetId != null;
    final badge = WorkoutLogic.setTypeBadge(st.setType, st.dropIndex, index + 1);
    final plates = WorkoutLogic.formatInlinePlates(
      wtDisp,
      unit,
      equipment: ex.equipment,
      inventory: plateInventory,
    );

    final scheme = Theme.of(context).colorScheme;
    final isDone = st.isComplete == 1;
    final rowContent = Padding(
      padding: EdgeInsets.only(left: isChild ? 18 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                onTap: () => onOpenSetSettings(st, ex),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    isChild ? '↳ $badge' : badge,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isChild ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Decrease weight',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove, size: 18),
                onPressed: () => onStepWeight(st, -step),
              ),
              InkWell(
                onTap: () async {
                  final entered = await showNumericEntrySheet(
                    context,
                    title: 'Enter Load ($header)',
                    initialValue: wtStr,
                    allowDecimal: true,
                    suffix: header,
                  );
                  if (entered != null) onSetWeight(st, entered);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text('$wtStr $unit', style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
              IconButton(
                tooltip: 'Increase weight',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => onStepWeight(st, step),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Decrease reps',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove, size: 18),
                onPressed: () => onStepReps(st, -1),
              ),
              InkWell(
                onTap: () async {
                  final entered = await showNumericEntrySheet(
                    context,
                    title: 'Enter Reps',
                    initialValue: '${st.reps ?? 0}',
                    allowDecimal: false,
                  );
                  if (entered != null) onSetReps(st, entered.round());
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Text('${st.reps ?? 0}r', style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
              IconButton(
                tooltip: 'Increase reps',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => onStepReps(st, 1),
              ),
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
                tooltip: isDone ? 'Mark set incomplete' : 'Mark set complete',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: AnimatedCompleteIcon(isComplete: isDone),
                onPressed: () => onToggleComplete(st),
              ),
            ],
          ),
          if (plates != null)
            InkWell(
              onTap: () => onOpenPlateCalculator(st),
              child: Padding(
                padding: const EdgeInsets.only(left: 12, bottom: 4),
                child: Text(
                  '◎ $plates (tap for calc)',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            ),
          if (st.notes != null && st.notes!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 4),
              child: Text(
                '📝 ${st.notes!.trim()}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
            ),
        ],
      ),
    );
    if (!isDone && onDeleteSet != null) {
      return Dismissible(
        key: ValueKey('card_del_${st.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(8),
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

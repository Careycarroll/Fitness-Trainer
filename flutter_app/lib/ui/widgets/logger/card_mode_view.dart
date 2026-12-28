import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../engine/workout_logic.dart';
import 'conditioning_clock_card.dart';
import 'numeric_entry_sheet.dart';

class CardModeView extends StatelessWidget {
  const CardModeView({
    super.key,
    required this.blocks,
    required this.sets,
    required this.exercises,
    required this.unit,
    required this.onStepWeight,
    required this.onSetWeight,
    required this.onStepReps,
    required this.onSetReps,
    required this.onToggleComplete,
    required this.onAddSet,
    required this.onOpenSetSettings,
    required this.onSwapExercise,
    required this.onDeleteBlock,
  });

  final List<WorkoutBlock> blocks;
  final List<LoggedSet> sets;
  final Map<String, ExerciseDef> exercises;
  final String unit;
  final void Function(LoggedSet set, double delta) onStepWeight;
  final void Function(LoggedSet set, double value) onSetWeight;
  final void Function(LoggedSet set, int delta) onStepReps;
  final void Function(LoggedSet set, int value) onSetReps;
  final ValueChanged<LoggedSet> onToggleComplete;
  final void Function(String blockId, String exerciseId) onAddSet;
  final void Function(LoggedSet set, ExerciseDef? ex) onOpenSetSettings;
  final void Function(String blockId, ExerciseDef target) onSwapExercise;
  final void Function(WorkoutBlock block, List<LoggedSet> blockSets) onDeleteBlock;

  @override
  Widget build(BuildContext context) {
    if (blocks.isEmpty) {
      return const Center(child: Text('Tap "+ Exercise" to start logging.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: blocks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, bIdx) {
        final blk = blocks[bIdx];
        final blkSets = sets.where((s) => s.blockId == blk.id).toList();
        final isCond = WorkoutLogic.condBlockTypes.contains(blk.blockType);
        final firstExId = blkSets.isNotEmpty ? blkSets.first.exerciseId : null;
        final firstEx = firstExId != null ? exercises[firstExId] : null;
        final isDb = firstEx != null &&
            (firstEx.loadType == 'dumbbell' || firstEx.equipment.contains('dumbbell'));
        final step = (firstEx != null && (isDb || !firstEx.isCompound))
            ? (unit == 'kg' ? 1.0 : 2.5)
            : (unit == 'kg' ? 2.5 : 5.0);

        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${blk.title ?? firstEx?.name ?? 'Block ${bIdx + 1}'}${isDb ? ' ($unit/db)' : ''}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                    if (firstEx != null)
                      IconButton(
                        tooltip: 'Swap',
                        icon: const Icon(Icons.swap_horiz),
                        onPressed: () => onSwapExercise(blk.id, firstEx),
                      ),
                    IconButton(
                      tooltip: 'Delete Block',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => onDeleteBlock(blk, blkSets),
                    ),
                  ],
                ),
                if (isCond) ...[
                  const SizedBox(height: 6),
                  ConditioningClockCard(
                    mode: blk.blockType,
                    roundsTarget: blk.roundsTarget,
                    timeCapSec: blk.timeCapSec,
                    movements: blkSets
                        .map((s) => exercises[s.exerciseId]?.name ?? s.exerciseId)
                        .toSet()
                        .toList(),
                  ),
                ],
                const SizedBox(height: 6),
                for (var i = 0; i < blkSets.length; i++) ...[
                  Builder(builder: (_) {
                    final st = blkSets[i];
                    final ex = exercises[st.exerciseId];
                    final wtDisp = WorkoutLogic.kgToDisplay(st.weightKg, unit);
                    final wtStr = WorkoutLogic.formatNum(wtDisp).isEmpty ? '0' : WorkoutLogic.formatNum(wtDisp);
                    final badge = WorkoutLogic.setTypeBadge(st.setType, st.dropIndex, i + 1);
                    final plates = WorkoutLogic.formatInlinePlates(wtDisp, unit, equipment: ex?.equipment);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            InkWell(
                              onTap: () => onOpenSetSettings(st, ex),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                child: Text(badge, style: const TextStyle(fontWeight: FontWeight.bold)),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.remove, size: 18),
                              onPressed: () => onStepWeight(st, -step),
                            ),
                            InkWell(
                              onTap: () async {
                                final entered = await showNumericEntrySheet(
                                  context,
                                  title: 'Enter Load ($unit)',
                                  initialValue: wtStr,
                                  allowDecimal: true,
                                  suffix: unit,
                                );
                                if (entered != null) onSetWeight(st, entered);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                child: Text('$wtStr $unit', style: const TextStyle(fontWeight: FontWeight.w600)),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.add, size: 18),
                              onPressed: () => onStepWeight(st, step),
                            ),
                            const Spacer(),
                            IconButton(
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
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.add, size: 18),
                              onPressed: () => onStepReps(st, 1),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                st.isComplete == 1 ? Icons.check_circle : Icons.check_circle_outline,
                                color: st.isComplete == 1 ? const Color(0xFF3FB950) : null,
                              ),
                              onPressed: () => onToggleComplete(st),
                            ),
                          ],
                        ),
                        if (plates != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 12, bottom: 4),
                            child: Text(
                              '◎ $plates',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                      ],
                    );
                  }),
                ],
                if (firstExId != null)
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
}

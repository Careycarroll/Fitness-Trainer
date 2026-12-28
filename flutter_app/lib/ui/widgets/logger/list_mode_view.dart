import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import 'numeric_entry_sheet.dart';

double _stepFor(ExerciseDef? ex, String unit) {
  final isDbOrIso = ex != null &&
      (ex.loadType == 'dumbbell' ||
          ex.equipment.contains('dumbbell') ||
          !ex.isCompound);
  if (unit == 'kg') return isDbOrIso ? 1.0 : 2.5;
  return isDbOrIso ? 2.5 : 5.0;
}

class ListModeView extends StatelessWidget {
  const ListModeView({
    super.key,
    required this.sets,
    required this.exercises,
    required this.unit,
    required this.onStepWeight,
    required this.onSetWeight,
    required this.onStepReps,
    required this.onSetReps,
    required this.onToggleComplete,
    required this.onOpenSetSettings,
  });

  final List<LoggedSet> sets;
  final Map<String, ExerciseDef> exercises;
  final String unit;
  final void Function(LoggedSet set, double delta) onStepWeight;
  final void Function(LoggedSet set, double value) onSetWeight;
  final void Function(LoggedSet set, int delta) onStepReps;
  final void Function(LoggedSet set, int value) onSetReps;
  final ValueChanged<LoggedSet> onToggleComplete;
  final void Function(LoggedSet set, ExerciseDef? ex) onOpenSetSettings;

  @override
  Widget build(BuildContext context) {
    if (sets.isEmpty) {
      return const Center(child: Text('Tap "+ Exercise" to start logging.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: sets.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (_, idx) {
        final st = sets[idx];
        final ex = resolveExerciseDisplay(st.exerciseId, exercises);
        final wtDisp = WorkoutLogic.kgToDisplay(st.weightKg, unit);
        final wtStr = WorkoutLogic.formatNum(wtDisp).isEmpty ? '0' : WorkoutLogic.formatNum(wtDisp);
        final step = _stepFor(ex, unit);
        final isChild = st.parentSetId != null;
        final badge = WorkoutLogic.setTypeBadge(st.setType, st.dropIndex, idx + 1);
        final plates = WorkoutLogic.formatInlinePlates(wtDisp, unit, equipment: ex.equipment);
        final isDb = ex.loadType == 'dumbbell' || ex.equipment.contains('dumbbell');

        return Padding(
          padding: EdgeInsets.only(left: isChild ? 18 : 0),
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${ex.name}${isDb ? ' ($unit/db)' : ''}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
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
                    Expanded(
                      flex: 5,
                      child: _CompactSplitStepper(
                        value: wtStr,
                        onDec: () => onStepWeight(st, -step),
                        onInc: () => onStepWeight(st, step),
                        onTapValue: () async {
                          final entered = await showNumericEntrySheet(
                            context,
                            title: 'Enter Load ($unit)',
                            initialValue: wtStr,
                            allowDecimal: true,
                            suffix: unit,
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
                      padding: const EdgeInsets.only(left: 6, top: 2),
                      child: Text(
                        '◎ $plates',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                  if (st.notes != null && st.notes!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 6, top: 2),
                      child: Text(
                        '📝 ${st.notes!.trim()}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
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
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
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

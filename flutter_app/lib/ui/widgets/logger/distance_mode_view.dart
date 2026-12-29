import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../engine/plate_inventory.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/session_providers.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wod_timer_provider.dart';
import '../../theme/layout_breakpoints.dart';
import 'animated_complete_button.dart';
import 'gym_setup_pill.dart';
import 'plate_stack_graphic.dart';

/// 10-foot ambient gym display (`#229`):
/// - Giant tabular-figure WOD clock, Rest countdown, or Load × Reps readout
/// - Large mirrored bumper `PlateStackGraphic` for barbell/plate-loaded lifts
/// - Oversized `72dp+` Prev / Complete / Next or +15s / Skip Rest dock
class DistanceModeView extends ConsumerWidget {
  const DistanceModeView({
    super.key,
    required this.sessionId,
    required this.blocks,
    required this.sets,
    required this.exercises,
    required this.focusedIndex,
    required this.unit,
    this.exercisePrefs = const {},
    this.plateInventory,
    required this.defaultRestSec,
    required this.prepSec,
    required this.onChangeFocus,
    required this.onToggleComplete,
    required this.onExit,
    this.onAddExercise,
  });

  final String sessionId;
  final List<WorkoutBlock> blocks;
  final List<LoggedSet> sets;
  final Map<String, ExerciseDef> exercises;
  final int focusedIndex;
  final String unit;
  final Map<String, ExercisePref> exercisePrefs;
  final GymPlateInventory? plateInventory;
  final int defaultRestSec;
  final int prepSec;
  final ValueChanged<int> onChangeFocus;
  final ValueChanged<LoggedSet> onToggleComplete;
  final VoidCallback onExit;
  final VoidCallback? onAddExercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    if (sets.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton.icon(
              onPressed: onAddExercise,
              icon: const Icon(Icons.add),
              label: const Text('Add Exercise'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onExit,
              icon: const Icon(Icons.fullscreen_exit),
              label: const Text('Exit Distance'),
            ),
          ],
        ),
      );
    }

    final idx = focusedIndex.clamp(0, sets.length - 1);
    final activeSet = sets[idx];
    final blk = blocks.where((b) => b.id == activeSet.blockId).firstOrNull;
    final ex = resolveExerciseDisplay(activeSet.exerciseId, exercises);
    final pref = exercisePrefs[ex.id];
    final header = WorkoutLogic.weightHeaderLabel(
      ex,
      unit,
      countBothOverride: pref?.countBoth,
    );
    final isTime = ex.trackingType == 'time' ||
        (activeSet.durationSec != null && activeSet.reps == null);
    final wtDisp = WorkoutLogic.kgToDisplay(activeSet.weightKg, unit);
    final wtStr = WorkoutLogic.formatNum(wtDisp).isEmpty ? '0' : WorkoutLogic.formatNum(wtDisp);

    final restState = ref.watch(restTimerProvider);
    final restNotifier = ref.read(restTimerProvider.notifier);
    final wodState = ref.watch(wodTimerProvider);
    final isCond = blk != null && WorkoutLogic.condBlockTypes.contains(blk.blockType);
    final isWodActive = isCond && wodState.activeBlockId == blk.id;
    final heroWidget = isWodActive
        ? _buildWodHero(context, blk, wodState)
        : (restState.isVisible
            ? _buildRestHero(context, restState)
            : _buildLoadHero(
                context,
                ex: ex,
                activeSet: activeSet,
                isTime: isTime,
                wtDisp: wtDisp,
                wtStr: wtStr,
                header: header,
              ));

    if (LayoutBreakpoints.isShortLandscape(context)) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ex.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'SET ${idx + 1}/${sets.length}',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: heroWidget,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 8,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                          minimumSize: const Size(0, 40),
                        ),
                        onPressed: onExit,
                        icon: const Icon(Icons.fullscreen_exit, size: 18),
                        label: const Text('Exit'),
                      ),
                    ),
                    if (restState.isVisible && !isWodActive)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: () => restNotifier.adjust(15),
                            child: const Text(
                              '+15s',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(54),
                            ),
                            onPressed: restNotifier.skip,
                            child: const Text(
                              'SKIP REST',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      )
                    else
                      AnimatedCompleteButton(
                        isComplete: activeSet.isComplete == 1,
                        isPr: activeSet.isPr == 1,
                        minHeight: 68,
                        completeLabel: 'COMPLETED',
                        incompleteLabel: 'COMPLETE',
                        fontSize: 18,
                        onPressed: () => onToggleComplete(activeSet),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: idx > 0 ? () => onChangeFocus(idx - 1) : null,
                            child: const Text('< Prev'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed:
                                idx < sets.length - 1 ? () => onChangeFocus(idx + 1) : null,
                            child: const Text('Next >'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top compact header bar
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ex.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'SET ${idx + 1} OF ${sets.length}',
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.9,
                                ),
                          ),
                        ),
                        GymSetupNotePill(
                          exerciseId: ex.id,
                          exerciseName: ex.name,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  minimumSize: const Size(0, 44),
                ),
                onPressed: onExit,
                icon: const Icon(Icons.fullscreen_exit, size: 18),
                label: const Text('Exit Distance'),
              ),
            ],
          ),

          // Center Hero Zone
          Expanded(
            child: Center(
              child: isWodActive
                  ? _buildWodHero(context, blk, wodState)
                  : (restState.isVisible
                      ? _buildRestHero(context, restState)
                      : _buildLoadHero(
                          context,
                          ex: ex,
                          activeSet: activeSet,
                          isTime: isTime,
                          wtDisp: wtDisp,
                          wtStr: wtStr,
                          header: header,
                        )),
            ),
          ),

          // Bottom Action Dock (72dp+ targets)
          SizedBox(
            height: 76,
            child: Row(
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(96, 72),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: idx > 0 ? () => onChangeFocus(idx - 1) : null,
                  icon: const Icon(Icons.chevron_left, size: 28),
                  label: const Text('Prev', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: restState.isVisible && !isWodActive
                      ? Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(72),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: () => restNotifier.adjust(15),
                                child: const Text(
                                  '+15s',
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(72),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: restNotifier.skip,
                                child: const Text(
                                  'SKIP REST',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        )
                      : AnimatedCompleteButton(
                          isComplete: activeSet.isComplete == 1,
                          isPr: activeSet.isPr == 1,
                          minHeight: 72,
                          completeLabel: 'COMPLETED',
                          incompleteLabel: 'COMPLETE SET',
                          fontSize: 20,
                          onPressed: () => onToggleComplete(activeSet),
                        ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(96, 72),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: idx < sets.length - 1 ? () => onChangeFocus(idx + 1) : null,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right, size: 28),
                  label: const Text('Next', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWodHero(BuildContext context, WorkoutBlock blk, WodTimerState wodState) {
    final scheme = Theme.of(context).colorScheme;
    final blkSets = sets.where((s) => s.blockId == blk.id).toList();
    final primarySets =
        blkSets.where((s) => s.setType != 'warmup' && s.parentSetId == null).toList();
    final byExMap = <String, List<LoggedSet>>{};
    for (final s in primarySets) {
      byExMap.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    final byEx = byExMap.values.toList();
    final maxLen = byEx.fold<int>(0, (acc, l) => l.length > acc ? l.length : acc);
    final roundLabels = <String>[];
    for (var r = 0; r < maxLen; r++) {
      for (final list in byEx) {
        if (r >= list.length) continue;
        final st = list[r];
        final name = resolveExerciseDisplay(st.exerciseId, exercises).name;
        final repTxt = st.reps != null
            ? '${st.reps} '
            : (st.durationSec != null ? '${st.durationSec}s ' : '');
        roundLabels.add('$repTxt$name');
      }
    }
    final movements = byEx.map((list) {
      final st = list.first;
      final name = resolveExerciseDisplay(st.exerciseId, exercises).name;
      final repTxt = st.reps != null
          ? '${st.reps} '
          : (st.durationSec != null ? '${st.durationSec}s ' : '');
      return '$repTxt$name';
    }).toList();
    final firstTimed = blkSets
        .where((s) => s.setType != 'warmup' && s.durationSec != null && s.durationSec! > 0)
        .firstOrNull;
    final isPrep = wodState.prepRemainingSec > 0;
    final wst = WorkoutLogic.computeConditioningState(
      mode: blk.blockType,
      elapsedSec: wodState.elapsedSec,
      roundsTarget: blk.roundsTarget,
      timeCapSec: blk.timeCapSec,
      movements: movements,
      roundLabels: roundLabels,
      intervalWorkSec: firstTimed?.durationSec,
      intervalRestSec: firstTimed?.restSec ?? blk.restBetweenRoundsSec ?? 0,
    );
    final clockColor = isPrep
        ? const Color(0xFFD29922)
        : (wst.completed ? const Color(0xFF3FB950) : scheme.primary);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isPrep ? 'GET READY' : WorkoutLogic.blockLabel(blk.blockType).toUpperCase(),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: clockColor,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
              ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            isPrep ? '${wodState.prepRemainingSec}' : wst.displayClock,
            style: TextStyle(
              fontSize: 124,
              fontWeight: FontWeight.w900,
              height: 1.0,
              color: clockColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'NOW: ${wst.currentMovement}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'NEXT: ${wst.nextMovement}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }

  Widget _buildRestHero(BuildContext context, RestTimerState restState) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              restState.isRunning ? 'REST' : 'REST PAUSED',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
            ),
            if (restState.adaptiveDeltaSec > 0) ...[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '+${restState.adaptiveDeltaSec}s RIR',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onTertiaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            WorkoutLogic.formatClock(restState.remainingSec),
            style: TextStyle(
              fontSize: 128,
              fontWeight: FontWeight.w900,
              height: 1.0,
              color: scheme.primary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: restState.progress.clamp(0.0, 1.0),
              minHeight: 8,
            ),
          ),
        ),
        if (restState.nextLabel != null && restState.nextLabel!.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'NEXT: ${restState.nextLabel}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ],
    );
  }

  Widget _buildLoadHero(
    BuildContext context, {
    required ExerciseDef ex,
    required LoggedSet activeSet,
    required bool isTime,
    required double wtDisp,
    required String wtStr,
    required String header,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final heroText = isTime
        ? '${activeSet.durationSec ?? 45}s'
        : '$wtStr $unit × ${activeSet.reps ?? 0}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isTime)
          Text(
            header.toUpperCase(),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
          ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            heroText,
            style: const TextStyle(
              fontSize: 108,
              fontWeight: FontWeight.w900,
              height: 1.02,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (activeSet.rir != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: scheme.secondaryContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'RIR ${activeSet.rir! >= 4.0 ? '4+' : WorkoutLogic.formatNum(activeSet.rir!)}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
        ],
        if (!isTime) ...[
          const SizedBox(height: 18),
          PlateStackGraphic.fromLoad(
            totalWeightDisplay: wtDisp,
            unit: unit,
            equipment: ex.equipment,
            inventory: plateInventory,
            maxHeight: 52,
            mirrored: true,
          ),
        ],
      ],
    );
  }
}

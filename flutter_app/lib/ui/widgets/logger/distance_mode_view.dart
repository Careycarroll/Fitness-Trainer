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

class _WodDisplayData {
  const _WodDisplayData({
    required this.cueContext,
    required this.state,
    required this.isActive,
    required this.isPrep,
    required this.running,
    required this.elapsed,
  });

  final WodCueContext cueContext;
  final ConditioningState state;
  final bool isActive;
  final bool isPrep;
  final bool running;
  final int elapsed;
}

/// 10-foot ambient gym display (`#229`):
/// - Large, room-readable working exercise title + giant tabular-figure WOD clock,
///   Rest countdown, or Load × Reps readout
/// - Large mirrored bumper `PlateStackGraphic` for barbell/plate-loaded lifts
/// - Oversized `72dp+` Start/Pause/Reset, Complete, or +15s/Pause/Skip Rest dock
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

  _WodDisplayData _computeWodData(WorkoutBlock blk, WodTimerState wodState) {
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
    final workSec = firstTimed?.durationSec;
    final restSec = firstTimed?.restSec ?? blk.restBetweenRoundsSec ?? 0;

    final isActive = wodState.activeBlockId == blk.id;
    final isPrep = isActive && wodState.prepRemainingSec > 0;
    final elapsed = isActive ? wodState.elapsedSec : (blk.durationSec ?? 0);
    final running = isActive && wodState.running;

    final cueContext = WodCueContext(
      blockTitle: blk.title?.trim().isNotEmpty == true
          ? blk.title!
          : WorkoutLogic.blockLabel(blk.blockType),
      blockType: blk.blockType,
      roundsTarget: blk.roundsTarget,
      timeCapSec: blk.timeCapSec,
      movements: movements,
      roundLabels: roundLabels,
      intervalWorkSec: workSec,
      intervalRestSec: restSec,
    );

    final wst = WorkoutLogic.computeConditioningState(
      mode: blk.blockType,
      elapsedSec: elapsed,
      roundsTarget: blk.roundsTarget,
      timeCapSec: blk.timeCapSec,
      movements: movements,
      roundLabels: roundLabels,
      intervalWorkSec: workSec,
      intervalRestSec: restSec,
    );

    return _WodDisplayData(
      cueContext: cueContext,
      state: wst,
      isActive: isActive,
      isPrep: isPrep,
      running: running,
      elapsed: elapsed,
    );
  }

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
    final wodNotifier = ref.read(wodTimerProvider.notifier);
    final isCond = blk != null && WorkoutLogic.condBlockTypes.contains(blk.blockType);
    final wodData = isCond ? _computeWodData(blk, wodState) : null;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompactWidth = screenWidth < 600;
    final heroTitleFontSize = isCompactWidth ? 32.0 : 48.0;

    final heroWidget = wodData != null
        ? _buildWodHero(
            context,
            blk!,
            wodState,
            wodData,
            titleFontSize: heroTitleFontSize,
          )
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
      final topTitle = wodData != null
          ? (wodData.state.totalRounds != null
              ? '${WorkoutLogic.blockLabel(blk!.blockType).toUpperCase()} · R${wodData.state.currentRound}/${wodData.state.totalRounds}'
              : WorkoutLogic.blockLabel(blk!.blockType).toUpperCase())
          : ex.name;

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
                            topTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: wodData != null
                                ? Theme.of(context).textTheme.titleMedium?.copyWith(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                    )
                                : Theme.of(context).textTheme.headlineMedium?.copyWith(
                                      fontWeight: FontWeight.w900,
                                      height: 1.08,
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
                    if (wodData != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(62),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () => wodNotifier.toggleStartPause(
                              blk!.id,
                              sessionId: blk.sessionId,
                              prepSec: prepSec,
                              cueContext: wodData.cueContext,
                            ),
                            icon: Icon(
                              wodData.running ? Icons.pause : Icons.play_arrow,
                              size: 26,
                            ),
                            label: Text(
                              wodData.running
                                  ? 'PAUSE'
                                  : (wodData.elapsed > 0 ? 'RESUME' : 'START'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (wodData.elapsed > 0 || wodData.isPrep) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(44),
                              ),
                              onPressed: wodNotifier.reset,
                              icon: const Icon(Icons.replay, size: 18),
                              label: const Text(
                                'RESET',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ],
                      )
                    else if (restState.isVisible)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size.fromHeight(50),
                                  ),
                                  onPressed: restNotifier.togglePause,
                                  icon: Icon(
                                    restState.isRunning ? Icons.pause : Icons.play_arrow,
                                    size: 20,
                                  ),
                                  label: Text(
                                    restState.isRunning ? 'PAUSE' : 'RESUME',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(68, 50),
                                ),
                                onPressed: () => restNotifier.adjust(15),
                                child: const Text(
                                  '+15s',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                            ),
                            onPressed: restNotifier.skip,
                            child: Text(
                              restState.isWorkTimer ? 'SKIP' : 'SKIP REST',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      )
                    else if (isTime)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: () => restNotifier.start(
                              activeSet.durationSec ?? 45,
                              nextLabel: ex.name,
                              sessionId: sessionId,
                              isWorkTimer: true,
                              workSetId: activeSet.id,
                            ),
                            icon: const Icon(Icons.play_arrow, size: 22),
                            label: const Text(
                              'START TIMER',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(height: 8),
                          AnimatedCompleteButton(
                            isComplete: activeSet.isComplete == 1,
                            isPr: activeSet.isPr == 1,
                            minHeight: 54,
                            completeLabel: 'COMPLETED',
                            incompleteLabel: 'COMPLETE',
                            fontSize: 17,
                            onPressed: () => onToggleComplete(activeSet),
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

    final standardHeaderTitleSize = isCompactWidth ? 32.0 : 44.0;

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
                    if (wodData == null) ...[
                      Text(
                        ex.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: standardHeaderTitleSize,
                          fontWeight: FontWeight.w900,
                          height: 1.08,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (wodData != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              wodData.state.totalRounds != null
                                  ? '${WorkoutLogic.blockLabel(blk!.blockType).toUpperCase()} · ROUND ${wodData.state.currentRound} OF ${wodData.state.totalRounds}'
                                  : WorkoutLogic.blockLabel(blk!.blockType).toUpperCase(),
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.9,
                                  ),
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                        if (wodData == null)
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
              child: heroWidget,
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
                  label: const Text(
                    'Prev',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: wodData != null
                      ? Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(72),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: () => wodNotifier.toggleStartPause(
                                  blk!.id,
                                  sessionId: blk.sessionId,
                                  prepSec: prepSec,
                                  cueContext: wodData.cueContext,
                                ),
                                icon: Icon(
                                  wodData.running ? Icons.pause : Icons.play_arrow,
                                  size: 30,
                                ),
                                label: Text(
                                  wodData.running
                                      ? 'PAUSE'
                                      : (wodData.elapsed > 0 ? 'RESUME' : 'START'),
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ),
                            if (wodData.elapsed > 0 || wodData.isPrep) ...[
                              const SizedBox(width: 10),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(116, 72),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: wodNotifier.reset,
                                icon: const Icon(Icons.replay, size: 24),
                                label: const Text(
                                  'Reset',
                                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ],
                        )
                      : (restState.isVisible
                          ? Row(
                              children: [
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size.fromHeight(72),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: restNotifier.togglePause,
                                    icon: Icon(
                                      restState.isRunning ? Icons.pause : Icons.play_arrow,
                                      size: 26,
                                    ),
                                    label: Text(
                                      restState.isRunning ? 'PAUSE' : 'RESUME',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(92, 72),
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
                                    child: Text(
                                      restState.isWorkTimer ? 'SKIP' : 'SKIP REST',
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : (isTime
                              ? Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.tonalIcon(
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size.fromHeight(72),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                        ),
                                        onPressed: () => restNotifier.start(
                                          activeSet.durationSec ?? 45,
                                          nextLabel: ex.name,
                                          sessionId: sessionId,
                                          isWorkTimer: true,
                                          workSetId: activeSet.id,
                                        ),
                                        icon: const Icon(Icons.play_arrow, size: 28),
                                        label: const Text(
                                          'START',
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      flex: 2,
                                      child: AnimatedCompleteButton(
                                        isComplete: activeSet.isComplete == 1,
                                        isPr: activeSet.isPr == 1,
                                        minHeight: 72,
                                        completeLabel: 'COMPLETED',
                                        incompleteLabel: 'COMPLETE SET',
                                        fontSize: 20,
                                        onPressed: () => onToggleComplete(activeSet),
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
                                ))),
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
                  label: const Text(
                    'Next',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWodHero(
    BuildContext context,
    WorkoutBlock blk,
    WodTimerState wodState,
    _WodDisplayData data, {
    required double titleFontSize,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final wst = data.state;
    final isPrep = data.isPrep;
    final isRestPhase = !isPrep && wst.phase == 'rest';
    final clockColor = isPrep
        ? const Color(0xFFD29922)
        : (wst.completed
            ? const Color(0xFF3FB950)
            : (isRestPhase ? const Color(0xFFF0B429) : scheme.primary));

    final statusLabel = isPrep
        ? 'GET READY'
        : (wst.completed
            ? 'COMPLETE'
            : (!data.running && data.elapsed > 0
                ? 'PAUSED'
                : (isRestPhase
                    ? 'REST'
                    : (data.running ? 'WORK' : 'READY'))));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: clockColor.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: clockColor.withValues(alpha: 0.45)),
          ),
          child: Text(
            statusLabel,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: clockColor,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            wst.currentMovement,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: titleFontSize,
              fontWeight: FontWeight.w900,
              height: 1.08,
              letterSpacing: -0.6,
            ),
          ),
        ),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            isPrep ? '${wodState.prepRemainingSec}' : wst.displayClock,
            style: TextStyle(
              fontSize: 128,
              fontWeight: FontWeight.w900,
              height: 1.0,
              color: clockColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'NEXT: ${wst.nextMovement}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }

  Widget _buildRestHero(BuildContext context, RestTimerState restState) {
    final scheme = Theme.of(context).colorScheme;
    final isWork = restState.isWorkTimer;
    final heroLabel = isWork
        ? (restState.isRunning ? 'WORK' : 'WORK PAUSED')
        : (restState.isRunning ? 'REST' : 'REST PAUSED');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              heroLabel,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
            ),
            if (!isWork && restState.adaptiveDeltaSec > 0) ...[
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
        if (!isWork && restState.nextLabel != null && restState.nextLabel!.isNotEmpty) ...[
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

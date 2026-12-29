import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../engine/conditioning_pacer.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/conditioning_providers.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/session_providers.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wod_timer_provider.dart';
import '../../theme/layout_breakpoints.dart';

/// Full-screen Timer view replicating Kotlin's TimerTrackView:
/// - Conditioning blocks (EMOM, AMRAP, For Time, Tabata, RFT, Intervals):
///   shows large WOD clock, GET READY prep countdown, NOW/NEXT movements,
///   AMRAP round counter, Start/Pause/Reset, voiceover mute toggle, and Save Score.
/// - Strength / Straight / Superset blocks:
///   shows large Rest / Set clock, NOW set summary, NEXT exercise preview,
///   Complete Set, voiceover mute toggle, and Start/Adjust/Skip Rest controls.
class TimerModeView extends ConsumerWidget {
  const TimerModeView({
    super.key,
    required this.blocks,
    required this.sets,
    required this.exercises,
    required this.focusedIndex,
    required this.unit,
    required this.defaultRestSec,
    required this.prepSec,
    required this.onChangeFocus,
    required this.onToggleComplete,
    required this.onSaveWodScore,
    this.onAddExercise,
  });

  final List<WorkoutBlock> blocks;
  final List<LoggedSet> sets;
  final Map<String, ExerciseDef> exercises;
  final int focusedIndex;
  final String unit;
  final int defaultRestSec;
  final int prepSec;
  final ValueChanged<int> onChangeFocus;
  final ValueChanged<LoggedSet> onToggleComplete;
  final void Function(String blockId, int durationSec, int? rounds, int? extraReps) onSaveWodScore;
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

    final idx = focusedIndex.clamp(0, sets.length - 1);
    final activeSet = sets[idx];
    final blk = blocks.where((b) => b.id == activeSet.blockId).firstOrNull;
    final isCond = blk != null && WorkoutLogic.condBlockTypes.contains(blk.blockType);

    if (isCond) {
      return _buildConditioningTimer(context, ref, blk, idx);
    }
    return _buildStrengthTimer(context, ref, blk, activeSet, idx);
  }

  Widget _buildConditioningTimer(
    BuildContext context,
    WidgetRef ref,
    WorkoutBlock blk,
    int idx,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final wodState = ref.watch(wodTimerProvider);
    final wodNotifier = ref.read(wodTimerProvider.notifier);
    final voiceEnabled = ref.watch(appPreferencesProvider).timerVoiceEnabled;
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);

    final blkSets = sets.where((s) => s.blockId == blk.id).toList();
    final primarySets = blkSets
        .where((s) => s.setType != 'warmup' && s.parentSetId == null)
        .toList();

    final byExMap = <String, List<LoggedSet>>{};
    for (final s in primarySets) {
      byExMap.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    final byEx = byExMap.values.toList();
    final maxLen = byEx.fold<int>(0, (acc, list) => list.length > acc ? list.length : acc);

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

    final cycleText = workSec != null
        ? 'Work ${workSec}s · Rest ${restSec}s'
        : 'Rest ${blkSets.firstOrNull?.restSec ?? defaultRestSec}s';

    final clockColor = isPrep
        ? const Color(0xFFD29922)
        : (wst.completed ? const Color(0xFF3FB950) : scheme.primary);

    if (LayoutBreakpoints.isShortLandscape(context)) {
      final isAmrap = blk.blockType == 'amrap';
      final isEmom = blk.blockType.toLowerCase() == 'emom';
      final emomSplits = isEmom
          ? (isActive
              ? wodState.emomWorkSplitsSec
              : EmomSplitSummary.parseFromNotes(blk.notes))
          : const <int>[];
      final emomSummary = isEmom ? EmomSplitSummary.fromSplits(emomSplits) : null;

      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 11,
                child: Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: scheme.primary.withValues(alpha: 0.65), width: 1.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isPrep
                                    ? 'GET READY'
                                    : (wst.totalRounds != null
                                        ? '${WorkoutLogic.blockLabel(blk.blockType).toUpperCase()} · R${wst.currentRound}/${wst.totalRounds}'
                                        : WorkoutLogic.blockLabel(blk.blockType).toUpperCase()),
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: clockColor,
                                    ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              cycleText,
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                        Expanded(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                isPrep ? '${wodState.prepRemainingSec}' : wst.displayClock,
                                style: TextStyle(
                                  fontSize: 96,
                                  fontWeight: FontWeight.w900,
                                  height: 1.0,
                                  color: clockColor,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Total ${wst.totalClock}',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                            Consumer(
                              builder: (context, ref, _) {
                                final title = blk.title?.trim() ?? '';
                                if (title.isEmpty) return const SizedBox.shrink();
                                final prior = ref
                                    .watch(
                                      priorBenchmarkProvider((
                                        sessionId: blk.sessionId,
                                        blockId: blk.id,
                                        blockType: blk.blockType,
                                        title: title,
                                      )),
                                    )
                                    .valueOrNull;
                                final ghost = GhostPacerEngine.evaluate(
                                  blockType: blk.blockType,
                                  elapsedSec: elapsed,
                                  timeCapSec: blk.timeCapSec,
                                  roundsTarget: blk.roundsTarget,
                                  currentRounds: isActive
                                      ? wodState.amrapRounds
                                      : (blk.roundsCompleted ?? 0),
                                  currentExtraReps: isActive
                                      ? wodState.extraReps
                                      : (blk.extraReps ?? 0),
                                  prior: prior,
                                );
                                if (ghost == null) return const SizedBox.shrink();
                                final ghostColor = ghost.isAhead
                                    ? const Color(0xFF3FB950)
                                    : const Color(0xFFD29922);
                                return Flexible(
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ghostColor.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: ghostColor.withValues(alpha: 0.5),
                                        ),
                                      ),
                                      child: Text(
                                        ghost.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: ghostColor,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 9,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'NOW',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    letterSpacing: 1.0,
                                  ),
                            ),
                            Text(
                              wst.currentMovement,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'NEXT: ${wst.nextMovement}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isAmrap)
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                minimumSize: const Size(0, 40),
                              ),
                              onPressed: () {
                                if (!isActive) {
                                  wodNotifier.openBlock(
                                    blk.id,
                                    sessionId: blk.sessionId,
                                    cueContext: cueContext,
                                  );
                                }
                                wodNotifier.addAmrapRound();
                              },
                              icon: const Icon(Icons.add, size: 16),
                              label: Text(
                                'Round (${isActive ? wodState.amrapRounds : (blk.roundsCompleted ?? 0)})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          if (elapsed > 0) ...[
                            const SizedBox(width: 6),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                minimumSize: const Size(0, 40),
                              ),
                              onPressed: () => onSaveWodScore(
                                blk.id,
                                elapsed,
                                isActive ? wodState.amrapRounds : blk.roundsCompleted,
                                isActive ? wodState.extraReps : blk.extraReps,
                              ),
                              child: const Text('Save'),
                            ),
                          ],
                        ],
                      )
                    else if (isEmom && (running || emomSummary != null || elapsed > 0))
                      Row(
                        children: [
                          if (running)
                            Expanded(
                              child: FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  minimumSize: const Size(0, 40),
                                ),
                                icon: const Icon(Icons.flag_outlined, size: 16),
                                label: Text(
                                  'Min Done (${elapsed % 60}s)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onPressed: () => wodNotifier.recordEmomMinuteDone(),
                              ),
                            )
                          else if (emomSummary != null)
                            Expanded(
                              child: Text(
                                '${emomSummary.formattedSummary} · last ${emomSplits.last}s',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                          if (elapsed > 0 && !running) ...[
                            if (emomSummary != null) const SizedBox(width: 6),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                minimumSize: const Size(0, 40),
                              ),
                              onPressed: () => onSaveWodScore(
                                blk.id,
                                elapsed,
                                wst.currentRound,
                                null,
                              ),
                              icon: const Icon(Icons.save_outlined, size: 15),
                              label: const Text('Save Score'),
                            ),
                          ],
                        ],
                      )
                    else if (elapsed > 0 && !running)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          minimumSize: const Size.fromHeight(40),
                        ),
                        onPressed: () => onSaveWodScore(
                          blk.id,
                          elapsed,
                          wst.currentRound,
                          null,
                        ),
                        icon: const Icon(Icons.save_outlined, size: 16),
                        label: const Text('Save Score'),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                            ),
                            onPressed: () => wodNotifier.toggleStartPause(
                              blk.id,
                              sessionId: blk.sessionId,
                              prepSec: prepSec,
                              cueContext: cueContext,
                            ),
                            child: Text(
                              running ? '⏸ Pause' : (elapsed > 0 ? '▶ Resume' : '▶ Start'),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                          onPressed: wodNotifier.reset,
                          child: const Text('Reset'),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: voiceEnabled ? 'Mute Voiceover' : 'Unmute Voiceover',
                          icon: Icon(
                            voiceEnabled
                                ? Icons.volume_up_outlined
                                : Icons.volume_off_outlined,
                            color: voiceEnabled ? scheme.primary : scheme.onSurfaceVariant,
                          ),
                          onPressed: () => prefsNotifier.setTimerVoiceEnabled(!voiceEnabled),
                        ),
                      ],
                    ),
                    _buildNavRow(idx),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        children: [
          Expanded(
            child: Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: scheme.primary.withValues(alpha: 0.65), width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isPrep
                                ? 'GET READY'
                                : (wst.totalRounds != null
                                    ? '${WorkoutLogic.blockLabel(blk.blockType).toUpperCase()} · Round ${wst.currentRound} / ${wst.totalRounds}'
                                    : WorkoutLogic.blockLabel(blk.blockType).toUpperCase()),
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: scheme.primary,
                                ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Total ${wst.totalClock}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: voiceEnabled ? 'Mute Voiceover' : 'Unmute Voiceover',
                              icon: Icon(
                                voiceEnabled
                                    ? Icons.volume_up_outlined
                                    : Icons.volume_off_outlined,
                                size: 20,
                                color: voiceEnabled ? scheme.primary : scheme.onSurfaceVariant,
                              ),
                              onPressed: () => prefsNotifier.setTimerVoiceEnabled(!voiceEnabled),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        Text(
                          isPrep ? '${wodState.prepRemainingSec}' : wst.displayClock,
                          style: TextStyle(
                            fontSize: 68,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                            color: clockColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Consumer(
                          builder: (context, ref, _) {
                            final title = blk.title?.trim() ?? '';
                            if (title.isEmpty) return const SizedBox.shrink();
                            final prior = ref
                                .watch(
                                  priorBenchmarkProvider((
                                    sessionId: blk.sessionId,
                                    blockId: blk.id,
                                    blockType: blk.blockType,
                                    title: title,
                                  )),
                                )
                                .valueOrNull;
                            final ghost = GhostPacerEngine.evaluate(
                              blockType: blk.blockType,
                              elapsedSec: elapsed,
                              timeCapSec: blk.timeCapSec,
                              roundsTarget: blk.roundsTarget,
                              currentRounds: isActive
                                  ? wodState.amrapRounds
                                  : (blk.roundsCompleted ?? 0),
                              currentExtraReps: isActive
                                  ? wodState.extraReps
                                  : (blk.extraReps ?? 0),
                              prior: prior,
                            );
                            if (ghost == null) return const SizedBox.shrink();
                            final ghostColor = ghost.isAhead
                                ? const Color(0xFF3FB950)
                                : const Color(0xFFD29922);
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: ghostColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: ghostColor.withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Text(
                                  ghost.label,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: ghostColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            cycleText,
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        if (blk.blockType == 'amrap') ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () {
                                  if (!isActive) {
                                    wodNotifier.openBlock(
                                      blk.id,
                                      sessionId: blk.sessionId,
                                      cueContext: cueContext,
                                    );
                                  }
                                  wodNotifier.addAmrapRound();
                                },
                                icon: const Icon(Icons.add, size: 18),
                                label: Text(
                                    'Round (${isActive ? wodState.amrapRounds : (blk.roundsCompleted ?? 0)})'),
                              ),
                              if (elapsed > 0) ...[
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () => onSaveWodScore(
                                    blk.id,
                                    elapsed,
                                    isActive ? wodState.amrapRounds : blk.roundsCompleted,
                                    isActive ? wodState.extraReps : blk.extraReps,
                                  ),
                                  child: const Text('Save Score'),
                                ),
                              ],
                            ],
                          ),
                        ] else if (blk.blockType.toLowerCase() == 'emom') ...[
                          const SizedBox(height: 10),
                          () {
                            final splits = isActive
                                ? wodState.emomWorkSplitsSec
                                : EmomSplitSummary.parseFromNotes(blk.notes);
                            final summary = EmomSplitSummary.fromSplits(splits);
                            final curWorkSec = elapsed % 60;
                            return Column(
                              children: [
                                if (summary != null)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Text(
                                      '${summary.formattedSummary} · last ${splits.last}s',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(color: scheme.onSurfaceVariant),
                                    ),
                                  ),
                                Wrap(
                                  spacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    if (running)
                                      FilledButton.tonalIcon(
                                        icon: const Icon(Icons.flag_outlined, size: 18),
                                        label: Text('Minute Done (${curWorkSec}s)'),
                                        onPressed: () =>
                                            wodNotifier.recordEmomMinuteDone(),
                                      ),
                                    if (elapsed > 0 && !running)
                                      TextButton.icon(
                                        onPressed: () => onSaveWodScore(
                                          blk.id,
                                          elapsed,
                                          wst.currentRound,
                                          null,
                                        ),
                                        icon: const Icon(Icons.save_outlined, size: 16),
                                        label: const Text('Save Score'),
                                      ),
                                  ],
                                ),
                              ],
                            );
                          }(),
                        ] else if (elapsed > 0 && !running) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: () => onSaveWodScore(blk.id, elapsed, wst.currentRound, null),
                            icon: const Icon(Icons.save_outlined, size: 16),
                            label: const Text('Save Score'),
                          ),
                        ],
                      ],
                    ),
                    Column(
                      children: [
                        Text(
                          'NOW',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                letterSpacing: 1.2,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          wst.currentMovement,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Text(
                                'NEXT',
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  wst.nextMovement,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          flex: 14,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: () => wodNotifier.toggleStartPause(
                              blk.id,
                              sessionId: blk.sessionId,
                              prepSec: prepSec,
                              cueContext: cueContext,
                            ),
                            child: Text(
                              running ? '⏸ Pause' : (elapsed > 0 ? '▶ Resume' : '▶ Start'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 10,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: wodNotifier.reset,
                            child: const Text('Reset'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _buildNavRow(idx),
        ],
      ),
    );
  }

  Widget _buildStrengthTimer(
    BuildContext context,
    WidgetRef ref,
    WorkoutBlock? blk,
    LoggedSet activeSet,
    int idx,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final restState = ref.watch(restTimerProvider);
    final restNotifier = ref.read(restTimerProvider.notifier);
    final voiceEnabled = ref.watch(appPreferencesProvider).timerVoiceEnabled;
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);

    final ex = resolveExerciseDisplay(activeSet.exerciseId, exercises);
    final restSec = activeSet.restSec ?? defaultRestSec;
    final workSec = activeSet.durationSec;

    final wtDisp = WorkoutLogic.kgToDisplay(activeSet.weightKg, unit);
    final wtStr = WorkoutLogic.formatNum(wtDisp).isEmpty ? '0' : WorkoutLogic.formatNum(wtDisp);
    final setSummary = workSec != null
        ? '${workSec}s'
        : '$wtStr $unit × ${activeSet.reps ?? 0} reps';

    // Find next exercise/set preview
    final nextSet = idx + 1 < sets.length ? sets[idx + 1] : null;
    final nextLabel = nextSet != null
        ? resolveExerciseDisplay(nextSet.exerciseId, exercises).name
        : 'Workout Complete';

    final clockText = restState.isVisible
        ? WorkoutLogic.formatClock(restState.remainingSec)
        : WorkoutLogic.formatClock(workSec ?? restSec);

    if (LayoutBreakpoints.isShortLandscape(context)) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 11,
                child: Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: scheme.primary.withValues(alpha: 0.65), width: 1.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'REST TIMER · Set ${idx + 1}/${sets.length}',
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: scheme.primary,
                                    ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              restState.isVisible
                                  ? (restState.isRunning ? 'Resting' : 'Paused')
                                  : 'Ready',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                        Expanded(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                clockText,
                                style: TextStyle(
                                  fontSize: 96,
                                  fontWeight: FontWeight.w900,
                                  height: 1.0,
                                  color: restState.isVisible ? scheme.primary : scheme.onSurface,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (restState.isVisible)
                          Wrap(
                            spacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              OutlinedButton(
                                onPressed: () => restNotifier.adjust(-15),
                                child: const Text('-15s'),
                              ),
                              FilledButton.tonal(
                                onPressed: restNotifier.togglePause,
                                child: Text(restState.isRunning ? 'Pause' : 'Resume'),
                              ),
                              OutlinedButton(
                                onPressed: () => restNotifier.adjust(15),
                                child: const Text('+15s'),
                              ),
                            ],
                          )
                        else
                          Text(
                            'Rest ${restSec}s',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 9,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ex.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            Text(
                              '$setSummary · Next: $nextLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: () => onToggleComplete(activeSet),
                            child: Text(
                              activeSet.isComplete == 1 ? '✓ Done' : '✓ Complete',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: () {
                            if (restState.isVisible) {
                              restNotifier.skip();
                            } else {
                              restNotifier.start(
                                restSec,
                                nextLabel: nextLabel != 'Workout Complete' ? nextLabel : ex.name,
                                sessionId: activeSet.sessionId,
                              );
                            }
                          },
                          child: Text(restState.isVisible ? 'Skip' : '▶ Rest'),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: voiceEnabled ? 'Mute Voiceover' : 'Unmute Voiceover',
                          icon: Icon(
                            voiceEnabled
                                ? Icons.volume_up_outlined
                                : Icons.volume_off_outlined,
                            color: voiceEnabled ? scheme.primary : scheme.onSurfaceVariant,
                          ),
                          onPressed: () => prefsNotifier.setTimerVoiceEnabled(!voiceEnabled),
                        ),
                      ],
                    ),
                    _buildNavRow(idx),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        children: [
          Expanded(
            child: Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: scheme.primary.withValues(alpha: 0.65), width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            blk != null && blk.blockType != 'straight'
                                ? '${WorkoutLogic.blockLabel(blk.blockType).toUpperCase()} · Set ${idx + 1} / ${sets.length}'
                                : 'REST TIMER · Set ${idx + 1} / ${sets.length}',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: scheme.primary,
                                ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              restState.isVisible
                                  ? (restState.isRunning ? 'Resting' : 'Paused')
                                  : 'Ready',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: voiceEnabled ? 'Mute Voiceover' : 'Unmute Voiceover',
                              icon: Icon(
                                voiceEnabled
                                    ? Icons.volume_up_outlined
                                    : Icons.volume_off_outlined,
                                size: 20,
                                color: voiceEnabled ? scheme.primary : scheme.onSurfaceVariant,
                              ),
                              onPressed: () => prefsNotifier.setTimerVoiceEnabled(!voiceEnabled),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        Text(
                          clockText,
                          style: TextStyle(
                            fontSize: 68,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                            color: restState.isVisible ? scheme.primary : scheme.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (restState.isVisible)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              OutlinedButton(
                                onPressed: () => restNotifier.adjust(-15),
                                child: const Text('-15s'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.tonal(
                                onPressed: restNotifier.togglePause,
                                child: Text(restState.isRunning ? 'Pause' : 'Resume'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => restNotifier.adjust(15),
                                child: const Text('+15s'),
                              ),
                            ],
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Rest ${restSec}s',
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                      ],
                    ),
                    Column(
                      children: [
                        Text(
                          'NOW',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                letterSpacing: 1.2,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ex.name,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          setSummary,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Text(
                                'NEXT',
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  nextLabel,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          flex: 14,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: () => onToggleComplete(activeSet),
                            child: Text(
                              activeSet.isComplete == 1 ? '✓ Completed' : '✓ Complete Set',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 10,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                            ),
                            onPressed: () {
                              if (restState.isVisible) {
                                restNotifier.skip();
                              } else {
                                restNotifier.start(
                                  restSec,
                                  nextLabel: nextLabel != 'Workout Complete' ? nextLabel : ex.name,
                                  sessionId: activeSet.sessionId,
                                );
                              }
                            },
                            child: Text(restState.isVisible ? 'Skip Rest' : '▶ Rest'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _buildNavRow(idx),
        ],
      ),
    );
  }

  Widget _buildNavRow(int idx) {
    return Row(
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
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wod_timer_provider.dart';

class WodGroupPanel extends ConsumerWidget {
  const WodGroupPanel({
    super.key,
    required this.block,
    required this.blockSets,
    required this.exerciseNames,
    this.prepSec = 5,
    required this.onSaveScore,
  });

  final WorkoutBlock block;
  final List<LoggedSet> blockSets;
  final Map<String, String> exerciseNames;
  final int prepSec;
  final Future<void> Function(int durationSec, int? roundsCompleted, int? extraReps) onSaveScore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wt = ref.watch(wodTimerProvider);
    final notifier = ref.read(wodTimerProvider.notifier);
    final prefs = ref.watch(appPreferencesProvider);
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);
    final isActive = wt.activeBlockId == block.id;
    final scheme = Theme.of(context).colorScheme;

    final workSets = blockSets
        .where((s) => s.setType != 'warmup' && s.parentSetId == null)
        .toList();
    final byEx = <String, List<LoggedSet>>{};
    for (final s in workSets) {
      byEx.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    final exLists = byEx.values.toList();
    final maxLen = exLists.fold<int>(0, (m, l) => l.length > m ? l.length : m);

    final roundLabels = <String>[];
    for (var r = 0; r < maxLen; r++) {
      for (final list in exLists) {
        if (r >= list.length) continue;
        final st = list[r];
        final repTxt = st.reps != null
            ? '${st.reps} '
            : st.durationSec != null
                ? '${st.durationSec}s '
                : '';
        roundLabels.add('$repTxt${exerciseNames[st.exerciseId] ?? st.exerciseId}');
      }
    }

    final movements = <String>[];
    for (final list in exLists) {
      if (list.isEmpty) continue;
      final st = list.first;
      final repTxt = st.reps != null
          ? '${st.reps} '
          : st.durationSec != null
              ? '${st.durationSec}s '
              : '';
      movements.add('$repTxt${exerciseNames[st.exerciseId] ?? st.exerciseId}');
    }

    final firstTimed = workSets
        .where((s) => (s.durationSec ?? 0) > 0)
        .firstOrNull;

    final cueContext = WodCueContext(
      blockTitle: block.title?.trim().isNotEmpty == true
          ? block.title!
          : WorkoutLogic.blockLabel(block.blockType),
      blockType: block.blockType,
      roundsTarget: block.roundsTarget,
      timeCapSec: block.timeCapSec,
      movements: movements,
      roundLabels: roundLabels,
      intervalWorkSec: firstTimed?.durationSec,
      intervalRestSec: firstTimed?.restSec ?? 0,
    );

    if (!isActive) {
      final savedInfo = block.durationSec != null && block.durationSec! > 0
          ? ' · Saved ${WorkoutLogic.formatClock(block.durationSec!)}'
          : '';
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.timer_outlined, size: 18),
          label: Text('Open ${WorkoutLogic.blockLabel(block.blockType)} Timer$savedInfo'),
          onPressed: () => notifier.openBlock(
            block.id,
            sessionId: block.sessionId,
            cueContext: cueContext,
          ),
        ),
      );
    }

    final isPrep = wt.running && wt.prepRemainingSec > 0;
    final st = WorkoutLogic.computeConditioningState(
      mode: block.blockType,
      elapsedSec: wt.elapsedSec,
      roundsTarget: block.roundsTarget,
      timeCapSec: block.timeCapSec,
      movements: movements,
      roundLabels: roundLabels,
      intervalWorkSec: firstTimed?.durationSec,
      intervalRestSec: firstTimed?.restSec ?? 0,
    );

    final phaseLabel = isPrep ? 'PREP' : st.phase.toUpperCase();
    final roundHeader = st.totalRounds != null
        ? '${WorkoutLogic.blockLabel(block.blockType)} · Round ${st.currentRound}/${st.totalRounds}'
        : WorkoutLogic.blockLabel(block.blockType);

    return Card(
      color: scheme.primary.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        roundHeader,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: scheme.primary,
                            ),
                      ),
                      Text(
                        'Total ${st.totalClock}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: prefs.timerVoiceEnabled ? 'Mute Voiceover' : 'Unmute Voiceover',
                      icon: Icon(
                        prefs.timerVoiceEnabled
                            ? Icons.volume_up_outlined
                            : Icons.volume_off_outlined,
                        size: 20,
                        color: prefs.timerVoiceEnabled ? scheme.primary : scheme.onSurfaceVariant,
                      ),
                      onPressed: () =>
                          prefsNotifier.setTimerVoiceEnabled(!prefs.timerVoiceEnabled),
                    ),
                    Chip(label: Text(phaseLabel), visualDensity: VisualDensity.compact),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              isPrep ? '${wt.prepRemainingSec}' : st.displayClock,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              isPrep ? 'Get ready…' : 'NOW: ${st.currentMovement}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (!isPrep)
              Text(
                'NEXT: ${st.nextMovement}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            if (block.blockType == 'amrap') ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton.tonal(
                    onPressed: notifier.addAmrapRound,
                    child: Text('+1 Round (${wt.amrapRounds})'),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.remove, size: 16),
                    onPressed: () => notifier.stepExtraReps(-1),
                  ),
                  Text(' ${wt.extraReps} reps '),
                  IconButton.outlined(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.add, size: 16),
                    onPressed: () => notifier.stepExtraReps(1),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  icon: Icon(wt.running ? Icons.pause : Icons.play_arrow),
                  label: Text(wt.running ? 'Pause' : 'Start'),
                  onPressed: () => notifier.toggleStartPause(
                    block.id,
                    sessionId: block.sessionId,
                    prepSec: prefs.wodPrepSec,
                    cueContext: cueContext,
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.replay),
                  label: const Text('Reset'),
                  onPressed: notifier.reset,
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save Score'),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await onSaveScore(
                      wt.elapsedSec,
                      block.blockType == 'amrap' ? wt.amrapRounds : null,
                      block.blockType == 'amrap' ? wt.extraReps : null,
                    );
                    messenger.showSnackBar(
                      const SnackBar(content: Text('WOD score saved.')),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../engine/workout_logic.dart';
import '../../providers/session_providers.dart';
import '../../providers/wod_timer_provider.dart';
import '../theme/layout_breakpoints.dart';

/// Persistent in-app mini-timer bar shown in [AppShell] whenever a Rest or WOD
/// timer is active while the user browses non-logger screens (#262).
class ActiveTimerMiniBar extends ConsumerWidget {
  const ActiveTimerMiniBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rest = ref.watch(restTimerProvider);
    final wod = ref.watch(wodTimerProvider);
    final inProgress = ref.watch(inProgressSessionProvider).valueOrNull;

    final activeRest = rest.isVisible;
    final activeWod = !activeRest &&
        wod.activeBlockId != null &&
        (wod.running || wod.accumulatedSec > 0 || wod.prepRemainingSec > 0);

    if (!activeRest && !activeWod) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final isShort = LayoutBreakpoints.isShortLandscape(context);
    final barMinHeight = isShort ? 40.0 : 48.0;
    final btnMinSize = isShort ? 40.0 : 48.0;
    final targetSessionId = activeRest
        ? (rest.sessionId ?? inProgress?.id)
        : (wod.sessionId ?? inProgress?.id);

    void navigateToSession() {
      if (targetSessionId != null && targetSessionId.isNotEmpty) {
        context.go('/session/$targetSessionId');
      }
    }

    if (activeRest) {
      final restNotifier = ref.read(restTimerProvider.notifier);
      final next = rest.nextLabel?.trim();
      return Semantics(
        label: 'Active workout timer',
        child: AnimatedSize(
          duration: const Duration(milliseconds: 180),
          child: Material(
            color: scheme.surfaceContainerHighest,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(
                    value: rest.progress.clamp(0.0, 1.0),
                    minHeight: 3,
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: barMinHeight),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: isShort ? 0 : 4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: targetSessionId != null ? navigateToSession : null,
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: isShort ? 2 : 6,
                                  horizontal: 4,
                                ),
                                child: Row(
                                  children: [
                                    Semantics(
                                      liveRegion: true,
                                      label:
                                          'Rest timer ${WorkoutLogic.formatClock(rest.remainingSec)} remaining',
                                      excludeSemantics: true,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: scheme.primaryContainer,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'REST ${WorkoutLogic.formatClock(rest.remainingSec)}',
                                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                                color: scheme.onPrimaryContainer,
                                                fontWeight: FontWeight.w800,
                                                fontFeatures: const [FontFeature.tabularFigures()],
                                              ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        next != null && next.isNotEmpty
                                            ? 'Next: $next'
                                            : 'Return to workout',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Semantics(
                            button: true,
                            label: 'Add 15 seconds',
                            excludeSemantics: true,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: Size(btnMinSize, btnMinSize),
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                tapTargetSize: isShort
                                    ? MaterialTapTargetSize.shrinkWrap
                                    : MaterialTapTargetSize.padded,
                              ),
                              onPressed: () => restNotifier.adjust(15),
                              child: const Text('+15s'),
                            ),
                          ),
                          IconButton(
                            tooltip: rest.isRunning ? 'Pause Rest' : 'Resume Rest',
                            constraints: BoxConstraints(
                              minWidth: btnMinSize,
                              minHeight: btnMinSize,
                            ),
                            visualDensity: isShort ? VisualDensity.compact : null,
                            icon: Icon(
                              rest.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            ),
                            onPressed: restNotifier.togglePause,
                          ),
                          IconButton(
                            tooltip: 'Skip Rest',
                            constraints: BoxConstraints(
                              minWidth: btnMinSize,
                              minHeight: btnMinSize,
                            ),
                            visualDensity: isShort ? VisualDensity.compact : null,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: restNotifier.skip,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // WOD mode
    final wodNotifier = ref.read(wodTimerProvider.notifier);
    final clockLabel = wod.prepRemainingSec > 0
        ? 'PREP ${wod.prepRemainingSec}s'
        : WorkoutLogic.formatClock(wod.elapsedSec);
    return Semantics(
      label: 'Active workout timer',
      child: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        child: Material(
          color: scheme.surfaceContainerHighest,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: scheme.outlineVariant)),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: barMinHeight),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: isShort ? 0 : 4,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: targetSessionId != null ? navigateToSession : null,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: isShort ? 2 : 6,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              Semantics(
                                label: 'Conditioning timer $clockLabel',
                                excludeSemantics: true,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'WOD $clockLabel',
                                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                          color: scheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  wod.blockTitle ?? 'Conditioning',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: wod.running ? 'Pause WOD' : 'Resume WOD',
                      constraints: BoxConstraints(
                        minWidth: btnMinSize,
                        minHeight: btnMinSize,
                      ),
                      visualDensity: isShort ? VisualDensity.compact : null,
                      icon: Icon(
                        wod.running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      ),
                      onPressed: () => wodNotifier.toggleStartPause(wod.activeBlockId!),
                    ),
                    IconButton(
                      tooltip: 'Reset WOD',
                      constraints: BoxConstraints(
                        minWidth: btnMinSize,
                        minHeight: btnMinSize,
                      ),
                      visualDensity: isShort ? VisualDensity.compact : null,
                      icon: const Icon(Icons.stop_rounded),
                      onPressed: wodNotifier.reset,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

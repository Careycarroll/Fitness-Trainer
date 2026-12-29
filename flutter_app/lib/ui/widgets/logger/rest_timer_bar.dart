import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../engine/workout_logic.dart';
import '../../../providers/session_providers.dart';

class RestTimerBar extends ConsumerWidget {
  const RestTimerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(restTimerProvider);
    if (!timer.isVisible) return const SizedBox.shrink();

    final notifier = ref.read(restTimerProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return Material(
      elevation: 8,
      color: scheme.surfaceContainerHighest,
      child: SafeArea(
        top: false,
        child: InkWell(
          onTap: notifier.toggleExpanded,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: timer.progress.clamp(0.0, 1.0),
                minHeight: 3,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      timer.isRunning ? Icons.timer : Icons.pause_circle_outline,
                      color: scheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Rest ${WorkoutLogic.formatClock(timer.remainingSec)}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    if (timer.adaptiveDeltaSec > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: scheme.tertiaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '+${timer.adaptiveDeltaSec}s RIR',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onTertiaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (!timer.isExpanded) ...[
                      TextButton(
                        onPressed: () => notifier.adjust(-15),
                        child: const Text('-15s'),
                      ),
                      TextButton(
                        onPressed: () => notifier.adjust(15),
                        child: const Text('+15s'),
                      ),
                    ],
                    TextButton(
                      onPressed: notifier.skip,
                      child: const Text('Skip'),
                    ),
                  ],
                ),
              ),
              if (timer.isExpanded)
                Padding(
                  padding: const EdgeInsets.only(left: 14, right: 14, bottom: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      OutlinedButton(
                        onPressed: () => notifier.adjust(-15),
                        child: const Text('-15s'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: notifier.togglePause,
                        icon: Icon(timer.isRunning ? Icons.pause : Icons.play_arrow),
                        label: Text(timer.isRunning ? 'Pause' : 'Resume'),
                      ),
                      OutlinedButton(
                        onPressed: () => notifier.adjust(15),
                        child: const Text('+15s'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

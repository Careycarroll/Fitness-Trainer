import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/settings_provider.dart';

enum TimerPulseKind { restComplete, wodPhaseChange, wodComplete }

class TimerPulseEvent {
  final int seq;
  final TimerPulseKind kind;

  const TimerPulseEvent({required this.seq, required this.kind});
}

final timerPulseEventProvider = StateProvider<TimerPulseEvent?>((ref) => null);

void triggerTimerPulse(Ref ref, TimerPulseKind kind) {
  final prev = ref.read(timerPulseEventProvider);
  ref.read(timerPulseEventProvider.notifier).state = TimerPulseEvent(
    seq: (prev?.seq ?? 0) + 1,
    kind: kind,
  );
}

/// Non-blocking visual screen-edge pulse overlay triggered by rest and WOD
/// timer completions/transitions (`#274`).
///
/// Uses a steady 600ms high-contrast border flash when reduced motion is active
/// (`MediaQuery.disableAnimationsOf(context)`).
class TimerEdgePulseOverlay extends ConsumerStatefulWidget {
  const TimerEdgePulseOverlay({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<TimerEdgePulseOverlay> createState() =>
      _TimerEdgePulseOverlayState();
}

class _TimerEdgePulseOverlayState extends ConsumerState<TimerEdgePulseOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  );
  TimerPulseKind? _activeKind;
  Timer? _reducedTimer;
  bool _reducedVisible = false;

  @override
  void dispose() {
    _reducedTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _play(TimerPulseKind kind) {
    final enabled = ref.read(appPreferencesProvider).timerVisualPulseEnabled;
    if (!enabled) return;
    _reducedTimer?.cancel();
    setState(() => _activeKind = kind);

    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _reducedVisible = true);
      _reducedTimer = Timer(const Duration(milliseconds: 600), () {
        if (mounted) {
          setState(() {
            _reducedVisible = false;
            _activeKind = null;
          });
        }
      });
      return;
    }

    _controller.forward(from: 0.0).whenComplete(() {
      if (mounted) setState(() => _activeKind = null);
    });
  }

  Color _colorFor(TimerPulseKind kind, ColorScheme scheme) => switch (kind) {
        TimerPulseKind.restComplete => scheme.primary,
        TimerPulseKind.wodComplete => const Color(0xFF3FB950),
        TimerPulseKind.wodPhaseChange => const Color(0xFFD29922),
      };

  @override
  Widget build(BuildContext context) {
    ref.listen<TimerPulseEvent?>(timerPulseEventProvider, (prev, next) {
      if (next != null && next.seq != prev?.seq) {
        _play(next.kind);
      }
    });

    final kind = _activeKind;
    final scheme = Theme.of(context).colorScheme;
    final pulseColor = kind != null ? _colorFor(kind, scheme) : Colors.transparent;

    return Stack(
      children: [
        widget.child,
        if (kind != null)
          Positioned.fill(
            child: IgnorePointer(
              child: _reducedVisible
                  ? DecoratedBox(
                      key: const ValueKey('timer_edge_pulse_border'),
                      decoration: BoxDecoration(
                        border: Border.all(color: pulseColor, width: 8),
                      ),
                    )
                  : AnimatedBuilder(
                      animation: _controller,
                      builder: (_, __) {
                        // 3 smooth alpha pulses over 1.35s
                        final t = _controller.value;
                        final wave = (1.0 - (t * 3.0 % 1.0 - 0.5).abs() * 2.0)
                            .clamp(0.0, 1.0);
                        final alpha = (wave * (1.0 - t * 0.25) * 0.9).clamp(0.0, 0.9);
                        if (alpha <= 0.01) return const SizedBox.shrink();
                        return DecoratedBox(
                          key: const ValueKey('timer_edge_pulse_border'),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: pulseColor.withValues(alpha: alpha),
                              width: 8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: pulseColor.withValues(alpha: alpha * 0.45),
                                blurRadius: 24,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
      ],
    );
  }
}

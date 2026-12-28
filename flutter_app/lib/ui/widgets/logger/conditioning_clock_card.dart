import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../engine/workout_logic.dart';

class ConditioningClockCard extends StatefulWidget {
  const ConditioningClockCard({
    super.key,
    required this.mode,
    required this.movements,
    this.roundsTarget,
    this.timeCapSec,
    this.intervalWorkSec,
    this.intervalRestSec = 0,
  });

  final String mode;
  final List<String> movements;
  final int? roundsTarget;
  final int? timeCapSec;
  final int? intervalWorkSec;
  final int intervalRestSec;

  @override
  State<ConditioningClockCard> createState() => _ConditioningClockCardState();
}

class _ConditioningClockCardState extends State<ConditioningClockCard> {
  Timer? _timer;
  int _elapsedSec = 0;
  bool _running = false;
  String _lastPhase = 'work';

  ConditioningState _stateFor(int elapsed) => WorkoutLogic.computeConditioningState(
        mode: widget.mode,
        elapsedSec: elapsed,
        roundsTarget: widget.roundsTarget,
        timeCapSec: widget.timeCapSec,
        movements: widget.movements,
        roundLabels: widget.movements,
        intervalWorkSec: widget.intervalWorkSec,
        intervalRestSec: widget.intervalRestSec,
      );

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
    } else {
      final cur = _stateFor(_elapsedSec);
      if (cur.completed) {
        _elapsedSec = 0;
      }
      _lastPhase = _stateFor(_elapsedSec).phase;
      setState(() => _running = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final nextElapsed = _elapsedSec + 1;
        final nextState = _stateFor(nextElapsed);

        if (nextState.phase != _lastPhase) {
          _lastPhase = nextState.phase;
          try {
            HapticFeedback.heavyImpact();
          } catch (_) {}
        } else if ((nextState.phaseRemaining ?? 0) <= 3 &&
            (nextState.phaseRemaining ?? 0) > 0) {
          try {
            HapticFeedback.lightImpact();
          } catch (_) {}
        }

        if (nextState.completed) {
          _timer?.cancel();
          setState(() {
            _elapsedSec = nextElapsed;
            _running = false;
          });
        } else {
          setState(() => _elapsedSec = nextElapsed);
        }
      });
    }
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _elapsedSec = 0;
      _lastPhase = 'work';
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = _stateFor(_elapsedSec);
    final scheme = Theme.of(context).colorScheme;
    final (phaseColor, phaseBg) = switch (st.phase) {
      'rest' => (const Color(0xFFF0B429), const Color(0xFFF0B429).withValues(alpha: 0.16)),
      'done' => (const Color(0xFF3FB950), const Color(0xFF3FB950).withValues(alpha: 0.16)),
      _ => (scheme.primary, scheme.primary.withValues(alpha: 0.16)),
    };

    return Card(
      color: phaseBg,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  WorkoutLogic.blockLabel(widget.mode),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: phaseColor,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                if (st.currentRound != null && st.totalRounds != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    'Round ${st.currentRound} / ${st.totalRounds}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: phaseColor.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    st.phase.toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: phaseColor,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              st.displayClock,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: phaseColor,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              st.currentMovement,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              'Next: ${st.nextMovement} · Total ${st.totalClock}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _toggle,
                  icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                  label: Text(_running ? 'Pause' : (st.completed ? 'Restart' : 'Start')),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: _reset,
                  icon: const Icon(Icons.replay),
                  label: const Text('Reset'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

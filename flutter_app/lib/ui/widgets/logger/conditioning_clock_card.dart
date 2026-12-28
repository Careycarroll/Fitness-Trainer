import 'dart:async';

import 'package:flutter/material.dart';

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

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
    } else {
      setState(() => _running = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsedSec++);
      });
    }
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _elapsedSec = 0;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = WorkoutLogic.computeConditioningState(
      mode: widget.mode,
      elapsedSec: _elapsedSec,
      roundsTarget: widget.roundsTarget,
      timeCapSec: widget.timeCapSec,
      movements: widget.movements,
      roundLabels: widget.movements,
      intervalWorkSec: widget.intervalWorkSec,
      intervalRestSec: widget.intervalRestSec,
    );
    final scheme = Theme.of(context).colorScheme;

    return Card(
      color: scheme.primary.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  WorkoutLogic.blockLabel(widget.mode),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Text(
                  st.phase.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              st.displayClock,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              st.currentMovement,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _toggle,
                  icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                  label: Text(_running ? 'Pause' : 'Start'),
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

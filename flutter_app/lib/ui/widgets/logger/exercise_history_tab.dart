import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/data_repository.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';

class ExerciseHistoryTab extends ConsumerWidget {
  const ExerciseHistoryTab({
    super.key,
    required this.exerciseId,
    required this.excludeSessionId,
    required this.unit,
    required this.onCopyLastSession,
  });

  final String exerciseId;
  final String excludeSessionId;
  final String unit;
  final VoidCallback onCopyLastSession;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<CompletedSetWithDate>>(
      future: ref.read(dataRepositoryProvider).getPriorSetsForExercise(
            exerciseId,
            excludeSessionId: excludeSessionId,
          ),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snap.data ?? const [];
        if (rows.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No completed history for this exercise yet.'),
            ),
          );
        }

        final byDate = <String, List<CompletedSetWithDate>>{};
        for (final r in rows) {
          byDate.putIfAbsent(r.sessionDate, () => []).add(r);
        }

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            FilledButton.tonalIcon(
              icon: const Icon(Icons.copy),
              label: const Text('Copy Last Session'),
              onPressed: onCopyLastSession,
            ),
            const SizedBox(height: 10),
            for (final entry in byDate.entries)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${entry.key} · ${entry.value.first.sessionTitle}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      for (final s in entry.value)
                        Text(
                          '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(s.set.weightKg, unit))} $unit × ${s.set.reps ?? 0}'
                          '${s.set.rir != null ? ' @ RIR ${s.set.rir}' : ''}'
                          '${s.set.isPr == 1 ? ' ★ PR' : ''}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

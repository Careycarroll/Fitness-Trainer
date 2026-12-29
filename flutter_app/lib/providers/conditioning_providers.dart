import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../engine/conditioning_pacer.dart';
import 'app_providers.dart';
import 'session_providers.dart';

/// Looks up the best prior completed benchmark score matching [block] by type + title (`#284`).
final priorBenchmarkProvider = FutureProvider.family<
    PriorBenchmarkScore?,
    ({String sessionId, String blockId, String blockType, String title})>(
  (ref, args) async {
    final type = args.blockType.toLowerCase();
    const condTypes = {'amrap', 'for_time', 'rft'};
    if (!condTypes.contains(type)) return null;
    final targetTitle = args.title.trim().toLowerCase();
    if (targetTitle.isEmpty) return null;

    final repo = ref.watch(dataRepositoryProvider);
    final recent = await ref.watch(recentSessionsProvider.future);
    final completed = recent
        .where((s) => s.status == 'completed' && s.id != args.sessionId)
        .toList();

    WorkoutBlock? bestBlock;
    String bestDate = '';

    for (final s in completed) {
      final blocks = await repo.watchBlocks(s.id).first;
      for (final b in blocks) {
        if (b.id == args.blockId) continue;
        if (b.blockType.toLowerCase() != type) continue;
        final bTitle = (b.title ?? '').trim().toLowerCase();
        if (bTitle != targetTitle) continue;

        if (type == 'amrap') {
          final score = (b.roundsCompleted ?? 0) * 1000 + (b.extraReps ?? 0);
          final bestScore = bestBlock == null
              ? -1
              : (bestBlock.roundsCompleted ?? 0) * 1000 +
                  (bestBlock.extraReps ?? 0);
          if (score > 0 && score > bestScore) {
            bestBlock = b;
            bestDate = s.date;
          }
        } else {
          final dur = b.durationSec ?? 0;
          if (dur > 0 &&
              (bestBlock == null || dur < (bestBlock.durationSec ?? 999999))) {
            bestBlock = b;
            bestDate = s.date;
          }
        }
      }
    }

    if (bestBlock == null) return null;
    return PriorBenchmarkScore(
      sessionDate: bestDate,
      durationSec: bestBlock.durationSec,
      roundsCompleted: bestBlock.roundsCompleted,
      extraReps: bestBlock.extraReps,
    );
  },
);

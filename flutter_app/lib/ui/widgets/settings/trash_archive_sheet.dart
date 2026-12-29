import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../providers/app_providers.dart';

final deletedSessionsProvider = StreamProvider<List<WorkoutSession>>((ref) {
  return ref.watch(dataRepositoryProvider).watchDeletedSessions();
});

/// Opens the 30-day Recently Deleted Workouts archive sheet (`#247`).
Future<void> showTrashArchiveSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const TrashArchiveSheet(),
  );
}

class TrashArchiveSheet extends ConsumerWidget {
  const TrashArchiveSheet({super.key});

  int _daysRemaining(String updatedAt) {
    final deletedAt = DateTime.tryParse(updatedAt)?.toUtc();
    if (deletedAt == null) return 30;
    final elapsed = DateTime.now().toUtc().difference(deletedAt).inDays;
    return (30 - elapsed).clamp(0, 30);
  }

  Future<void> _confirmPermanentDelete(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession s,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Forever?'),
        content: Text(
          'Permanently delete "${s.title}" (${s.date})? This cannot be undone and removes it across synced devices.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(dataRepositoryProvider).permanentlyDeleteSession(s.id);
  }

  Future<void> _confirmEmptyTrash(
    BuildContext context,
    WidgetRef ref,
    List<WorkoutSession> items,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Empty Trash?'),
        content: Text(
          'Permanently delete all ${items.length} recently deleted workout${items.length == 1 ? '' : 's'}? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Empty Trash'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final repo = ref.read(dataRepositoryProvider);
    for (final s in items) {
      await repo.permanentlyDeleteSession(s.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deletedAsync = ref.watch(deletedSessionsProvider);
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: deletedAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading trash: $e')),
            data: (items) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Recently Deleted (${items.length})',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (items.isNotEmpty)
                        TextButton.icon(
                          icon: Icon(Icons.delete_forever, size: 18, color: scheme.error),
                          label: Text(
                            'Empty Trash',
                            style: TextStyle(color: scheme.error),
                          ),
                          onPressed: () => _confirmEmptyTrash(context, ref, items),
                        ),
                    ],
                  ),
                  Text(
                    'Deleted workouts are kept for 30 days before permanent purge.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'Trash is empty.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final s = items[i];
                          final daysLeft = _daysRemaining(s.updatedAt);
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              s.title,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text('${s.date} · $daysLeft day${daysLeft == 1 ? '' : 's'} left'),
                            trailing: Wrap(
                              spacing: 4,
                              children: [
                                TextButton(
                                  onPressed: () => ref
                                      .read(dataRepositoryProvider)
                                      .restoreSession(s.id),
                                  child: const Text('Restore'),
                                ),
                                IconButton(
                                  tooltip: 'Delete Forever',
                                  icon: Icon(Icons.delete_forever, color: scheme.error),
                                  onPressed: () => _confirmPermanentDelete(ctx, ref, s),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

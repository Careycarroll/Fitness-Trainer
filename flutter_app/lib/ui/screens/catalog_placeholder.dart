import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';

class CatalogPlaceholder extends ConsumerWidget {
  const CatalogPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercisesAsync = ref.watch(exercisesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Exercise Catalog')),
      body: exercisesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load catalog: $e')),
        data: (map) {
          final items = map.values.toList()..sort((a, b) => a.name.compareTo(b.name));
          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) {
              final ex = items[i];
              return ListTile(
                title: Text(ex.name),
                subtitle: Text('${ex.pattern} · ${ex.primaryMuscles.join(", ")}'),
              );
            },
          );
        },
      ),
    );
  }
}

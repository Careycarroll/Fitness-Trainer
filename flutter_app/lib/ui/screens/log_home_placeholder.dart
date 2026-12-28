import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../providers/settings_provider.dart';

class LogHomePlaceholder extends ConsumerWidget {
  const LogHomePlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercisesAsync = ref.watch(exercisesProvider);
    final profilesAsync = ref.watch(equipmentProfilesProvider);
    final prefs = ref.watch(appPreferencesProvider);

    final activeProfileName = profilesAsync.maybeWhen(
      data: (list) {
        if (list.isEmpty) return 'None';
        return list.firstWhere((p) => p.isActive, orElse: () => list.first).name;
      },
      orElse: () => 'Loading...',
    );

    final exerciseCountText = exercisesAsync.maybeWhen(
      data: (map) => '${map.length}',
      loading: () => '...',
      error: (e, _) => 'Error',
      orElse: () => '...',
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Workout Log')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Phase 1 Foundation Ready',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text('Seeded exercises: $exerciseCountText'),
                  Text('Active gym profile: $activeProfileName'),
                  Text('Units: ${prefs.weightUnit} / ${prefs.distanceUnit}'),
                  Text('Theme: ${prefs.themeMode.label} (${prefs.colorTheme.label})'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.fitness_center),
              title: const Text('Calendar Logger'),
              subtitle: const Text('Full workout logging UI arrives in Phase 2.'),
            ),
          ),
        ],
      ),
    );
  }
}

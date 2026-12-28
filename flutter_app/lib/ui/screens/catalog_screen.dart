import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../providers/feature_providers.dart';
import '../widgets/catalog/exercise_detail_sheet.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  String _query = '';
  bool _myGymOnly = false;
  String? _selectedMuscle;
  String? _selectedPattern;

  @override
  Widget build(BuildContext context) {
    final exercisesAsync = ref.watch(exercisesProvider);
    final activeEquip = ref.watch(activeEquipmentSetProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Exercise Catalog')),
      body: exercisesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load catalog: $e')),
        data: (map) {
          final all = map.values.toList()..sort((a, b) => a.name.compareTo(b.name));
          final q = _query.trim().toLowerCase();
          final filtered = all.where((ex) {
            if (_myGymOnly && activeEquip.isNotEmpty) {
              if (!ex.equipment.every((e) => e == 'bodyweight' || activeEquip.contains(e))) {
                return false;
              }
            }
            if (_selectedMuscle != null &&
                !ex.primaryMuscles.contains(_selectedMuscle) &&
                !ex.secondaryMuscles.contains(_selectedMuscle)) {
              return false;
            }
            if (_selectedPattern != null && ex.pattern != _selectedPattern) {
              return false;
            }
            if (q.isEmpty) return true;
            return ex.name.toLowerCase().contains(q) ||
                ex.id.toLowerCase().contains(q) ||
                ex.primaryMuscles.any((m) => m.toLowerCase().contains(q)) ||
                ex.equipment.any((e) => e.toLowerCase().contains(q));
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search exercises, muscles, equipment…',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (_query.isNotEmpty || _myGymOnly || _selectedMuscle != null || _selectedPattern != null)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ActionChip(
                                avatar: const Icon(Icons.clear, size: 16),
                                label: const Text('Reset'),
                                onPressed: () => setState(() {
                                  _query = '';
                                  _myGymOnly = false;
                                  _selectedMuscle = null;
                                  _selectedPattern = null;
                                }),
                              ),
                            ),
                          FilterChip(
                            label: const Text('My Gym Only'),
                            selected: _myGymOnly,
                            onSelected: (v) => setState(() => _myGymOnly = v),
                          ),
                          const SizedBox(width: 6),
                          for (final m in const ['chest', 'lats', 'quads', 'hamstrings', 'glutes', 'biceps', 'triceps'])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(m),
                                selected: _selectedMuscle == m,
                                onSelected: (sel) =>
                                    setState(() => _selectedMuscle = sel ? m : null),
                              ),
                            ),
                          for (final p in const ['squat', 'hinge', 'push_h', 'pull_h'])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(p.replaceAll('_', ' ')),
                                selected: _selectedPattern == p,
                                onSelected: (sel) =>
                                    setState(() => _selectedPattern = sel ? p : null),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final ex = filtered[i];
                    final inGym = activeEquip.isEmpty ||
                        ex.equipment.every((e) => e == 'bodyweight' || activeEquip.contains(e));
                    return ListTile(
                      title: Text(ex.name),
                      subtitle: Text(
                        '${ex.primaryMuscles.join(", ")} · ${ex.equipment.join(", ")}',
                      ),
                      trailing: Text(
                        inGym ? 'In Gym' : 'Missing',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: inGym
                                  ? const Color(0xFF3FB950)
                                  : Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                      onTap: () => showExerciseDetailSheet(context, ex),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

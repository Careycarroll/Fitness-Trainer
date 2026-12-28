import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../providers/feature_providers.dart';
import '../widgets/catalog/custom_exercise_sheet.dart';
import '../widgets/catalog/exercise_detail_sheet.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  String _query = '';
  bool _myGymOnly = false;
  bool _customOnly = false;
  String? _selectedMuscle;
  String? _selectedPattern;

  @override
  Widget build(BuildContext context) {
    final map = ref.watch(mergedExerciseCatalogProvider);
    final customIds = (ref.watch(customExercisesProvider).valueOrNull ?? const [])
        .map((c) => c.id)
        .toSet();
    final activeEquip = ref.watch(activeEquipmentSetProvider);

    final all = map.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    final allMuscles = <String>{
      for (final ex in all) ...ex.primaryMuscles,
    }.toList()
      ..sort();
    final allPatterns = <String>{for (final ex in all) ex.pattern}.toList()..sort();

    final q = _query.trim().toLowerCase();
    final filtered = all.where((ex) {
      if (_customOnly && !customIds.contains(ex.id) && !ex.id.startsWith('custom:')) {
        return false;
      }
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

    final hasFilters = _query.isNotEmpty ||
        _myGymOnly ||
        _customOnly ||
        _selectedMuscle != null ||
        _selectedPattern != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Exercise Catalog')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Custom'),
        onPressed: () => showCustomExerciseSheet(context),
      ),
      body: Column(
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
                      if (hasFilters)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            avatar: const Icon(Icons.clear, size: 16),
                            label: const Text('Reset'),
                            onPressed: () => setState(() {
                              _query = '';
                              _myGymOnly = false;
                              _customOnly = false;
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
                      FilterChip(
                        label: const Text('Custom Only'),
                        selected: _customOnly,
                        onSelected: (v) => setState(() => _customOnly = v),
                      ),
                      const SizedBox(width: 6),
                      for (final m in allMuscles)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(m.replaceAll('_', ' ')),
                            selected: _selectedMuscle == m,
                            onSelected: (sel) =>
                                setState(() => _selectedMuscle = sel ? m : null),
                          ),
                        ),
                      for (final p in allPatterns)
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
      ),
    );
  }
}

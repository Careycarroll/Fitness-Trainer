import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/assets/exercise_def.dart';
import '../../providers/app_providers.dart';
import '../../providers/feature_providers.dart';
import '../theme/layout_breakpoints.dart';
import '../widgets/catalog/custom_exercise_sheet.dart';
import '../widgets/catalog/exercise_detail_sheet.dart';
import '../widgets/guide/guide_glossary_sheet.dart';

const Map<String, String> _kSearchAliases = {
  'rdl': 'romanian deadlift',
  'ohp': 'overhead press',
  'db': 'dumbbell',
  'bb': 'barbell',
  'kb': 'kettlebell',
  'bss': 'bulgarian split squat',
  'cgbp': 'close-grip bench press',
};

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  String _query = '';
  bool _myGymOnly = false;
  bool _customOnly = false;
  bool _groupByFamily = false;
  String? _selectedMuscle;
  String? _selectedPattern;
  String? _selectedExerciseId;

  bool _matchesQuery(ExerciseDef ex, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    final expanded = _kSearchAliases[q] ?? q;
    final tokens = q.split(RegExp(r'\s+')).map((t) => _kSearchAliases[t] ?? t);
    final hay = [
      ex.name.toLowerCase(),
      ex.id.toLowerCase(),
      if (ex.exerciseFamily != null) ex.exerciseFamily!.toLowerCase(),
      ex.pattern.toLowerCase(),
      ...ex.primaryMuscles.map((m) => m.toLowerCase()),
      ...ex.equipment.map((e) => e.toLowerCase()),
    ].join(' ');
    return hay.contains(q) || hay.contains(expanded) || tokens.every(hay.contains);
  }

  @override
  Widget build(BuildContext context) {
    final map = ref.watch(mergedExerciseCatalogProvider);
    final customIds = (ref.watch(customExercisesProvider).valueOrNull ?? const [])
        .map((c) => c.id)
        .toSet();
    final activeEquip = ref.watch(activeEquipmentSetProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 840;
    final scheme = Theme.of(context).colorScheme;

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
      return _matchesQuery(ex, q);
    }).toList();

    final hasFilters = _query.isNotEmpty ||
        _myGymOnly ||
        _customOnly ||
        _selectedMuscle != null ||
        _selectedPattern != null;

    final selectedEx = _selectedExerciseId != null && map.containsKey(_selectedExerciseId)
        ? map[_selectedExerciseId]
        : (filtered.isNotEmpty ? filtered.first : null);

    Widget buildListColumn({required bool masterDetail}) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Search exercises, muscles, equipment…',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixText: '${filtered.length}',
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
                      FilterChip(
                        label: const Text('Group by Family'),
                        selected: _groupByFamily,
                        onSelected: (v) => setState(() => _groupByFamily = v),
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
            child: _groupByFamily && q.isEmpty
                ? () {
                    final grouped = <String, List<ExerciseDef>>{};
                    for (final ex in filtered) {
                      final key = (ex.exerciseFamily?.trim().isNotEmpty == true)
                          ? ex.exerciseFamily!
                          : ex.pattern;
                      grouped.putIfAbsent(key, () => []).add(ex);
                    }
                    final keys = grouped.keys.toList()..sort();
                    return ListView.builder(
                      padding: const EdgeInsets.only(bottom: 84),
                      itemCount: keys.length,
                      itemBuilder: (_, idx) {
                        final fam = keys[idx];
                        final members = grouped[fam]!;
                        return ExpansionTile(
                          title: Text(
                            fam.replaceAll('_', ' '),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          trailing: Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('${members.length}'),
                          ),
                          children: [
                            for (final ex in members)
                              ListTile(
                                dense: true,
                                selected: masterDetail && selectedEx?.id == ex.id,
                                selectedTileColor:
                                    scheme.primaryContainer.withValues(alpha: 0.35),
                                title: Text(ex.name),
                                subtitle: Text(
                                  '${ex.primaryMuscles.join(", ")} · ${ex.equipment.join(", ")}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () {
                                  if (masterDetail) {
                                    setState(() => _selectedExerciseId = ex.id);
                                  } else {
                                    showExerciseDetailSheet(context, ex);
                                  }
                                },
                              ),
                          ],
                        );
                      },
                    );
                  }()
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 84),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final ex = filtered[i];
                      final inGym = activeEquip.isEmpty ||
                          ex.equipment.every(
                              (e) => e == 'bodyweight' || activeEquip.contains(e));
                      final isSelected = masterDetail && selectedEx?.id == ex.id;
                      return ListTile(
                        selected: isSelected,
                        selectedTileColor:
                            scheme.primaryContainer.withValues(alpha: 0.35),
                        title: Text(ex.name),
                        subtitle: Text(
                          '${ex.primaryMuscles.join(", ")} · ${ex.equipment.join(", ")}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text(
                          inGym ? 'In Gym' : 'Missing',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: inGym
                                    ? const Color(0xFF3FB950)
                                    : scheme.onSurfaceVariant,
                              ),
                        ),
                        onTap: () {
                          if (masterDetail) {
                            setState(() => _selectedExerciseId = ex.id);
                          } else {
                            showExerciseDetailSheet(context, ex);
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: LayoutBreakpoints.appBarHeight(context),
        title: const Text('Exercise Catalog'),
        actions: [
          IconButton(
            tooltip: 'Training Guide & Glossary',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => showGuideGlossarySheet(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Custom'),
        onPressed: () => showCustomExerciseSheet(context),
      ),
      body: isWide
          ? Row(
              children: [
                SizedBox(
                  width: 400,
                  child: buildListColumn(masterDetail: true),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: selectedEx == null
                      ? const Center(child: Text('Select an exercise to view details.'))
                      : ExerciseDetailBody(
                          key: ValueKey(selectedEx.id),
                          exercise: selectedEx,
                          onSelectSubstitute: (sub) =>
                              setState(() => _selectedExerciseId = sub.id),
                        ),
                ),
              ],
            )
          : buildListColumn(masterDetail: false),
    );
  }
}

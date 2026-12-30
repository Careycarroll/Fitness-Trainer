import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/db/app_database.dart';
import '../../../engine/plate_inventory.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/settings_provider.dart';
import '../../theme/app_theme.dart';
import 'plate_inventory_sheet.dart';
import 'settings_category.dart';

class _EquipmentCategory {
  final String title;
  final IconData icon;
  final List<String> items;

  const _EquipmentCategory(this.title, this.icon, this.items);
}

class _NewProfileResult {
  final String name;
  final List<String> equipment;

  const _NewProfileResult(this.name, this.equipment);
}

class SettingsProfilesTab extends ConsumerStatefulWidget {
  const SettingsProfilesTab({
    super.key,
    this.highlightedSectionId,
    this.sectionKeys,
  });

  final String? highlightedSectionId;
  final Map<String, GlobalKey>? sectionKeys;

  @override
  ConsumerState<SettingsProfilesTab> createState() => _SettingsProfilesTabState();
}

class _SettingsProfilesTabState extends ConsumerState<SettingsProfilesTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _selectedOnly = false;

  static const _categories = <_EquipmentCategory>[
    _EquipmentCategory(
      'Free Weights & Bars',
      Icons.fitness_center,
      [
        'barbell',
        'dumbbell',
        'kettlebell',
        'ez_bar',
        'trap_bar',
        'safety_bar',
        'swiss_bar',
        'plate',
        'landmine',
        'sandbag',
        'med_ball',
        'weight_vest',
      ],
    ),
    _EquipmentCategory(
      'Benches & Racks',
      Icons.view_agenda_outlined,
      [
        'bench',
        'rack',
        'platform',
        'pullup_bar',
        'dip_bar',
        'back_extension_bench',
        'ghd',
        'reverse_hyper',
        'nordic_bench',
        'captains_chair',
        'parallettes',
        'box',
        'slant_board',
      ],
    ),
    _EquipmentCategory(
      'Machines & Cables',
      Icons.precision_manufacturing_outlined,
      [
        'cable',
        'smith_machine',
        'lat_pulldown',
        'seated_row',
        'chest_supported_row',
        't_bar_row',
        'chest_press_machine',
        'incline_press_machine',
        'shoulder_press_machine',
        'pec_deck',
        'lateral_raise_machine',
        'preacher_curl_machine',
        'triceps_extension_machine',
        'leg_press',
        'hack_squat',
        'pendulum_squat',
        'belt_squat',
        'leg_extension_machine',
        'leg_curl_machine',
        'hip_thrust_machine',
        'hip_abductor_machine',
        'calf_machine',
        'ab_crunch_machine',
      ],
    ),
    _EquipmentCategory(
      'Cardio & Conditioning',
      Icons.directions_run,
      [
        'treadmill',
        'stationary_bike',
        'air_bike',
        'elliptical',
        'stair_climber',
        'rower',
        'ski_erg',
        'sled',
        'battle_ropes',
        'jump_rope',
        'heavy_bag',
      ],
    ),
    _EquipmentCategory(
      'Bodyweight & Accessories',
      Icons.accessibility_new,
      [
        'bodyweight',
        'bands',
        'suspension_trainer',
        'rings',
        'ab_wheel',
        'stability_ball',
        'dip_belt',
        'ankle_straps',
        'wrist_roller',
        'foam_roller',
      ],
    ),
  ];

  static const _labelOverrides = <String, String>{
    'ez_bar': 'EZ-Bar',
    'ghd': 'GHD',
    't_bar_row': 'T-Bar Row',
    'ski_erg': 'SkiErg',
    'pullup_bar': 'Pull-Up Bar',
    'med_ball': 'Medicine Ball',
    'captains_chair': "Captain's Chair",
    'plate': 'Weight Plates',
    'rack': 'Power Rack / Squat Rack',
    'platform': 'Lifting Platform',
    'box': 'Plyo Box',
    'bands': 'Resistance Bands',
    'suspension_trainer': 'Suspension Trainer (TRX)',
  };

  static const _hotelGymPreset = <String>[
    'bodyweight',
    'dumbbell',
    'bench',
    'cable',
    'pullup_bar',
    'treadmill',
    'stationary_bike',
    'elliptical',
    'stability_ball',
    'bands',
  ];

  static const _dumbbellOnlyPreset = <String>[
    'bodyweight',
    'dumbbell',
    'bench',
  ];

  static const _bodyweightOnlyPreset = <String>[
    'bodyweight',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatLabel(String token) {
    final override = _labelOverrides[token];
    if (override != null) return override;
    return token
        .split('_')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  Set<String> _decodeEquip(String jsonStr) {
    try {
      return (jsonDecode(jsonStr) as List<dynamic>).map((e) => e.toString()).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> _saveProfileEquip(EquipmentProfile profile, Set<String> updated) {
    final repo = ref.read(dataRepositoryProvider);
    final sorted = updated.toList()..sort();
    return repo.upsertProfile(
      EquipmentProfilesCompanion(
        id: Value(profile.id),
        name: Value(profile.name),
        availableJson: Value(jsonEncode(sorted)),
        isCustom: Value(profile.isCustom),
        isActive: Value(profile.isActive),
        updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profilesAsync = ref.watch(equipmentProfilesProvider);
    final exercisesAsync = ref.watch(exercisesProvider);
    final plateInventories = ref.watch(plateInventoriesProvider);
    final themeOverrides = ref.watch(gymThemeOverridesProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final unit = prefs.weightUnit;
    final repo = ref.read(dataRepositoryProvider);

    return profilesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading profiles: $e')),
      data: (profiles) {
        final active = profiles.isEmpty
            ? null
            : profiles.firstWhere((p) => p.isActive, orElse: () => profiles.first);
        final activeEquip = active == null ? <String>{} : _decodeEquip(active.availableJson);

        final knownTokens = <String>{
          for (final cat in _categories) ...cat.items,
        };
        final extraTokens = <String>{};
        final exercisesMap = exercisesAsync.valueOrNull;
        if (exercisesMap != null) {
          for (final ex in exercisesMap.values) {
            for (final eq in ex.equipment) {
              if (eq.isNotEmpty && !knownTokens.contains(eq)) {
                extraTokens.add(eq);
              }
            }
          }
        }
        for (final p in profiles) {
          for (final eq in _decodeEquip(p.availableJson)) {
            if (eq.isNotEmpty && !knownTokens.contains(eq)) {
              extraTokens.add(eq);
            }
          }
        }

        final allCategories = <_EquipmentCategory>[
          ..._categories,
          if (extraTokens.isNotEmpty)
            _EquipmentCategory(
              'Other Equipment',
              Icons.category_outlined,
              extraTokens.toList()..sort(),
            ),
        ];

        final totalCount = allCategories.fold<int>(0, (sum, c) => sum + c.items.length);

        int? matchingExerciseCount;
        if (exercisesMap != null) {
          matchingExerciseCount = exercisesMap.values.where((ex) {
            if (!ex.selectable) return false;
            if (ex.equipment.isEmpty) return true;
            return ex.equipment.every(
              (eq) => eq == 'bodyweight' || activeEquip.contains(eq),
            );
          }).length;
        }

        final q = _query.trim().toLowerCase();

        final profilePaneWidgets = <Widget>[
          SettingsHighlightWrapper(
            sectionId: 'gym_profiles',
            highlightedSectionId: widget.highlightedSectionId,
            sectionKeys: widget.sectionKeys,
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Gym Profiles',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('New Gym'),
                          onPressed: () async {
                            final result = await _promptNewProfile(context, profiles, active);
                            if (result == null || result.name.trim().isEmpty) return;
                            final id = 'custom-${const Uuid().v4().substring(0, 8)}';
                            final sorted = result.equipment.toSet().toList()..sort();
                            await repo.upsertProfile(
                              EquipmentProfilesCompanion.insert(
                                id: id,
                                name: result.name.trim(),
                                availableJson: Value(jsonEncode(sorted)),
                                isCustom: const Value(true),
                                isActive: const Value(false),
                                updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
                              ),
                            );
                            await repo.setActiveProfile(id);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in profiles)
                          ChoiceChip(
                            label: Text('${p.name} (${_decodeEquip(p.availableJson).length})'),
                            selected: p.isActive,
                            onSelected: (_) => repo.setActiveProfile(p.id),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (active != null) ...[
            const SizedBox(height: 14),
            () {
              final activeInv = plateInventories[active.id] ??
                  GymPlateInventory(
                    isUnlimited: true,
                    barWeightLb: prefs.barWeightLb,
                    barWeightKg: prefs.barWeightKg,
                  );
              final plateSummary = activeInv.isUnlimited
                  ? 'Plates: Unlimited'
                  : 'Plates: Home Stock · max ${WorkoutLogic.formatNum(activeInv.maxBarbellLoad(unit))} $unit';
              final activeThemePreset =
                  themeOverrides[active.id] ?? GymThemePreset.inherit;
              return SettingsHighlightWrapper(
                sectionId: 'active_gym',
                highlightedSectionId: widget.highlightedSectionId,
                sectionKeys: widget.sectionKeys,
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    active.name,
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    matchingExerciseCount != null
                                        ? '${activeEquip.length} / $totalCount items · $matchingExerciseCount exercises available'
                                        : '${activeEquip.length} / $totalCount items selected',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    plateSummary,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: activeInv.isUnlimited
                                              ? Theme.of(context).colorScheme.onSurfaceVariant
                                              : Theme.of(context).colorScheme.primary,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Plate inventory',
                              icon: const Icon(Icons.donut_large_outlined, size: 20),
                              onPressed: () async {
                                final updated = await showPlateInventorySheet(
                                  context,
                                  profileName: active.name,
                                  initial: activeInv,
                                  unit: unit,
                                );
                                if (updated != null) {
                                  await ref
                                      .read(plateInventoriesProvider.notifier)
                                      .saveInventory(active.id, updated);
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Rename gym profile',
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () async {
                                final renamed = await _promptRenameProfile(context, active.name);
                                if (renamed == null || renamed.trim().isEmpty) return;
                                await repo.upsertProfile(
                                  EquipmentProfilesCompanion(
                                    id: Value(active.id),
                                    name: Value(renamed.trim()),
                                    availableJson: Value(active.availableJson),
                                    isCustom: Value(active.isCustom),
                                    isActive: Value(active.isActive),
                                    updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
                                  ),
                                );
                              },
                            ),
                            if (profiles.length > 1)
                              IconButton(
                                tooltip: 'Delete gym profile',
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: const Text('Delete Gym Profile?'),
                                      content: Text('Remove "${active.name}"? This cannot be undone.'),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.of(ctx).pop(false),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          onPressed: () => Navigator.of(ctx).pop(true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed == true) {
                                    await repo.deleteProfile(active.id);
                                    await ref
                                        .read(plateInventoriesProvider.notifier)
                                        .resetInventory(active.id);
                                    await ref
                                        .read(gymThemeOverridesProvider.notifier)
                                        .setPreset(active.id, GymThemePreset.inherit);
                                  }
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: DropdownButtonFormField<GymThemePreset>(
                            key: ValueKey('gym_theme_${active.id}_${activeThemePreset.id}'),
                            initialValue: activeThemePreset,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Per-Gym Theme Preset',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              for (final preset in GymThemePreset.values)
                                DropdownMenuItem(
                                  value: preset,
                                  child: Text(preset.label),
                                ),
                            ],
                            onChanged: (next) {
                              if (next == null) return;
                              ref
                                  .read(gymThemeOverridesProvider.notifier)
                                  .setPreset(active.id, next);
                            },
                          ),
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: const Text('Auto-Switch Theme by Gym'),
                            subtitle: const Text(
                              'Apply this gym’s preset automatically when active',
                            ),
                            value: prefs.autoSwitchThemeByGym,
                            onChanged: ref
                                .read(appPreferencesProvider.notifier)
                                .setAutoSwitchThemeByGym,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }(),
          ],
        ];

        final equipmentPaneWidgets = <Widget>[
          if (active != null) ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search equipment (e.g. smith, rower, cable)…',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: const OutlineInputBorder(),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Selected'),
                  selected: _selectedOnly,
                  onSelected: (v) => setState(() => _selectedOnly = v),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final cat in allCategories) ...[
              () {
                final filtered = cat.items.where((eq) {
                  if (_selectedOnly && !activeEquip.contains(eq)) return false;
                  if (q.isEmpty) return true;
                  final label = _formatLabel(eq).toLowerCase();
                  return label.contains(q) || eq.toLowerCase().contains(q);
                }).toList();

                if (filtered.isEmpty) return const SizedBox.shrink();

                final selectedInCat = cat.items.where(activeEquip.contains).length;
                final allSelectedInCat = selectedInCat == cat.items.length;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  clipBehavior: Clip.antiAlias,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final showTrailingAction = constraints.maxWidth >= 220;
                      return ExpansionTile(
                        key: PageStorageKey('equip_cat_${cat.title}_${q.isNotEmpty || _selectedOnly}'),
                        initiallyExpanded:
                            q.isNotEmpty || _selectedOnly || cat.title == 'Free Weights & Bars',
                        leading: Icon(cat.icon, size: 20),
                        title: Text(
                          cat.title,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('$selectedInCat / ${cat.items.length} selected'),
                        trailing: showTrailingAction
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    ),
                                    onPressed: () {
                                      final updated = Set<String>.from(activeEquip);
                                      if (allSelectedInCat) {
                                        updated.removeAll(cat.items);
                                      } else {
                                        updated.addAll(cat.items);
                                      }
                                      _saveProfileEquip(active, updated);
                                    },
                                    child: Text(allSelectedInCat ? 'Clear' : 'All'),
                                  ),
                                  const Icon(Icons.expand_more),
                                ],
                              )
                            : const Icon(Icons.expand_more),
                        children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final eq in filtered)
                                FilterChip(
                                  label: Text(_formatLabel(eq)),
                                  selected: activeEquip.contains(eq),
                                  onSelected: (selected) {
                                    final updated = Set<String>.from(activeEquip);
                                    if (selected) {
                                      updated.add(eq);
                                    } else {
                                      updated.remove(eq);
                                    }
                                    _saveProfileEquip(active, updated);
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                      );
                    },
                  ),
                );
              }(),
            ],
          ],
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...profilePaneWidgets,
            if (equipmentPaneWidgets.isNotEmpty) ...[
              const SizedBox(height: 16),
              SettingsHighlightWrapper(
                sectionId: 'equipment_inventory',
                highlightedSectionId: widget.highlightedSectionId,
                sectionKeys: widget.sectionKeys,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Equipment Inventory ($totalCount items)',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    ...equipmentPaneWidgets,
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<_NewProfileResult?> _promptNewProfile(
    BuildContext context,
    List<EquipmentProfile> existingProfiles,
    EquipmentProfile? active,
  ) async {
    final ctrl = TextEditingController();
    String selectedTemplate = 'hotel';

    final commercial = existingProfiles.where((p) => p.id == 'commercial-gym').firstOrNull;
    final home = existingProfiles.where((p) => p.id == 'home-garage').firstOrNull;

    final templates = <String, ({String label, List<String> equip})>{
      'hotel': (label: 'Hotel Gym (10 items)', equip: _hotelGymPreset),
      'dumbbell': (label: 'Dumbbells & Bench Only (3 items)', equip: _dumbbellOnlyPreset),
      'bodyweight': (label: 'Bodyweight Only (1 item)', equip: _bodyweightOnlyPreset),
      if (home != null)
        'home': (
          label: 'Clone ${home.name} (${_decodeEquip(home.availableJson).length} items)',
          equip: _decodeEquip(home.availableJson).toList(),
        ),
      if (commercial != null)
        'commercial': (
          label: 'Clone ${commercial.name} (${_decodeEquip(commercial.availableJson).length} items)',
          equip: _decodeEquip(commercial.availableJson).toList(),
        ),
      if (active != null && active.id != 'commercial-gym' && active.id != 'home-garage')
        'active': (
          label: 'Clone ${active.name} (${_decodeEquip(active.availableJson).length} items)',
          equip: _decodeEquip(active.availableJson).toList(),
        ),
    };

    return showDialog<_NewProfileResult>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('New Gym Profile'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Gym Name',
                  hintText: 'e.g. Marriott Hotel Gym, Garage Gym',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedTemplate,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Start From Preset',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final entry in templates.entries)
                    DropdownMenuItem(value: entry.key, child: Text(entry.value.label)),
                ],
                onChanged: (v) {
                  if (v != null) setDialogState(() => selectedTemplate = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final equip = templates[selectedTemplate]?.equip ?? _hotelGymPreset;
                Navigator.of(ctx).pop(_NewProfileResult(ctrl.text, equip));
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _promptRenameProfile(BuildContext context, String currentName) async {
    final ctrl = TextEditingController(text: currentName);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Gym Profile'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Gym Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/app_database.dart';
import '../../data/models/backup_payload.dart';
import '../../engine/plate_inventory.dart';
import '../../engine/workout_logic.dart';
import '../../providers/app_providers.dart';
import '../../providers/auto_backup_provider.dart';
import '../../providers/engine_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/sync_provider.dart';
import '../../services/audio_cue_service.dart';
import '../../services/diagnostic_log_service.dart';
import '../theme/app_theme.dart';
import '../widgets/settings/plate_inventory_sheet.dart';
import '../widgets/settings/trash_archive_sheet.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Settings'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Gym & Equip'),
              Tab(text: 'Defaults & 1RM'),
              Tab(text: 'Preferences'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _GymEquipmentTab(),
            _DefaultsTab(),
            _PreferencesTab(),
          ],
        ),
      ),
    );
  }
}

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

class _GymEquipmentTab extends ConsumerStatefulWidget {
  const _GymEquipmentTab();

  @override
  ConsumerState<_GymEquipmentTab> createState() => _GymEquipmentTabState();
}

class _GymEquipmentTabState extends ConsumerState<_GymEquipmentTab> {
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

        // Union known categorized tokens with any extra tokens from exercises or saved profiles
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
        final isWide = MediaQuery.sizeOf(context).width >= 840;

        final profilePaneWidgets = <Widget>[
          const _MyProfileCard(),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text('Gym Profiles', style: Theme.of(context).textTheme.titleMedium),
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
          const SizedBox(height: 8),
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
          if (active != null) ...[
            const SizedBox(height: 16),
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
              return Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              active.name,
                              style: Theme.of(context).textTheme.titleMedium,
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
                            }
                          },
                        ),
                    ],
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
                  child: ExpansionTile(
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
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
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
                    ),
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
                  ),
                );
              }(),
            ],
          ],
        ];

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 390,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: profilePaneWidgets,
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: equipmentPaneWidgets,
                ),
              ),
            ],
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...profilePaneWidgets,
            if (equipmentPaneWidgets.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...equipmentPaneWidgets,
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

class _MyProfileCard extends ConsumerWidget {
  const _MyProfileCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(profileSummaryProvider);
    final unit = ref.watch(appPreferencesProvider).weightUnit;
    final bwText = summary.latestBodyweightKg != null
        ? '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(summary.latestBodyweightKg, unit))} $unit'
        : '—';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'My Profile',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.monitor_weight_outlined, size: 18),
                  label: const Text('Log Weight'),
                  onPressed: () => _logWeight(context, ref, unit),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _ProfileStat('Workouts', '${summary.completedWorkoutsCount}'),
                _ProfileStat('Bodyweight', bwText),
                _ProfileStat('1RMs', '${summary.known1RmCount}'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Active Gym: ${summary.activeGymName} (${summary.activeEquipmentCount} items)',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logWeight(BuildContext context, WidgetRef ref, String unit) async {
    final tc = TextEditingController();
    final val = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Log Bodyweight ($unit)'),
        content: TextField(
          controller: tc,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: unit),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(double.tryParse(tc.text.trim())),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (val == null || val <= 0) return;
    final kg = WorkoutLogic.displayToKg(val, unit);
    if (kg == null) return;
    await ref.read(dataRepositoryProvider).upsertBodyMetric(
          BodyMetricsCompanion.insert(
            id: 'bw_${const Uuid().v4().substring(0, 8)}',
            date: formatIsoDate(DateTime.now()),
            weightKg: kg,
          ),
        );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

class _DefaultsTab extends ConsumerStatefulWidget {
  const _DefaultsTab();

  @override
  ConsumerState<_DefaultsTab> createState() => _DefaultsTabState();
}

class _DefaultsTabState extends ConsumerState<_DefaultsTab> {
  static const _joints = ['shoulder', 'knee', 'lower_back', 'elbow', 'wrist', 'hip'];
  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  String _selectedMuscle = 'chest';
  final _mvCtrl = TextEditingController(text: '4');
  final _mevCtrl = TextEditingController(text: '8');
  final _mavCtrl = TextEditingController(text: '14');
  final _mrvCtrl = TextEditingController(text: '20');

  @override
  void dispose() {
    _mvCtrl.dispose();
    _mevCtrl.dispose();
    _mavCtrl.dispose();
    _mrvCtrl.dispose();
    super.dispose();
  }

  void _syncLandmarkFields(Map<String, MuscleLandmark> map, String muscle) {
    final lm = map[muscle] ?? const MuscleLandmark();
    _mvCtrl.text = lm.mv.toString();
    _mevCtrl.text = lm.mev.toString();
    _mavCtrl.text = lm.mav.toString();
    _mrvCtrl.text = lm.mrv.toString();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);
    final pd = ref.watch(plannerDefaultsProvider);
    final pdNotifier = ref.read(plannerDefaultsProvider.notifier);
    final defs = ref.watch(engineDefsProvider).valueOrNull;
    final exercises = ref.watch(exercisesProvider).valueOrNull ?? const {};
    final maxes = ref.watch(knownMaxesProvider);
    final maxesNotifier = ref.read(knownMaxesProvider.notifier);
    final landmarks = ref.watch(volumeLandmarksProvider);
    final lmNotifier = ref.read(volumeLandmarksProvider.notifier);
    final unit = prefs.weightUnit;

    final isWide = MediaQuery.sizeOf(context).width >= 840;

    final trainingDefaultsCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Training & Bar Defaults', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('Rest Timer:'),
                const Spacer(),
                IconButton.outlined(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => notifier.setDefaultRestSec(prefs.defaultRestSec - 15),
                  icon: const Icon(Icons.remove, size: 18),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('${prefs.defaultRestSec}s', style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                IconButton.outlined(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => notifier.setDefaultRestSec(prefs.defaultRestSec + 15),
                  icon: const Icon(Icons.add, size: 18),
                ),
              ],
            ),
            Row(
              children: [
                const Text('Target RIR:'),
                const Spacer(),
                IconButton.outlined(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => notifier.setDefaultRir(prefs.defaultRir - 0.5),
                  icon: const Icon(Icons.remove, size: 18),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(prefs.defaultRir.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                IconButton.outlined(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => notifier.setDefaultRir(prefs.defaultRir + 0.5),
                  icon: const Icon(Icons.add, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('Plate Increment', style: Theme.of(context).textTheme.labelMedium),
            Wrap(
              spacing: 6,
              children: unit == 'kg'
                  ? [
                      for (final v in const [1.25, 2.5, 5.0])
                        ChoiceChip(
                          label: Text('$v kg'),
                          selected: prefs.plateIncrementKg == v,
                          onSelected: (_) => notifier.setPlateIncrementKg(v),
                        ),
                    ]
                  : [
                      for (final v in const [2.5, 5.0, 10.0])
                        ChoiceChip(
                          label: Text('$v lb'),
                          selected: prefs.plateIncrementLb == v,
                          onSelected: (_) => notifier.setPlateIncrementLb(v),
                        ),
                    ],
            ),
            const SizedBox(height: 6),
            Text('Barbell Weight', style: Theme.of(context).textTheme.labelMedium),
            Wrap(
              spacing: 6,
              children: unit == 'kg'
                  ? [
                      for (final v in const [20.0, 15.0])
                        ChoiceChip(
                          label: Text('${v.round()} kg'),
                          selected: prefs.barWeightKg == v,
                          onSelected: (_) => notifier.setBarWeightKg(v),
                        ),
                    ]
                  : [
                      for (final v in const [45.0, 35.0])
                        ChoiceChip(
                          label: Text('${v.round()} lb'),
                          selected: prefs.barWeightLb == v,
                          onSelected: (_) => notifier.setBarWeightLb(v),
                        ),
                    ],
            ),
            const SizedBox(height: 6),
            Text('Drop-Set Reduction', style: Theme.of(context).textTheme.labelMedium),
            Wrap(
              spacing: 6,
              children: [
                for (final pct in const [15, 20, 25])
                  ChoiceChip(
                    label: Text('$pct%'),
                    selected: prefs.dropSetPct == pct,
                    onSelected: (_) => notifier.setDropSetPct(pct),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Timer Voiceover (TTS)'),
              subtitle: const Text('Announces exercises & 5-second countdowns'),
              value: prefs.timerVoiceEnabled,
              onChanged: notifier.setTimerVoiceEnabled,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Timer Buzzer / Haptic Alert'),
              value: prefs.timerBuzzerEnabled,
              onChanged: notifier.setTimerBuzzerEnabled,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Timer Notifications'),
              subtitle: const Text('Lock-screen countdown & completion alerts'),
              value: prefs.timerNotificationsEnabled,
              onChanged: (enabled) async {
                await notifier.setTimerNotificationsEnabled(enabled);
                if (enabled) {
                  await ref.read(audioCueServiceProvider).requestNotificationPermission();
                }
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Keep Screen Awake (Workouts)'),
              subtitle: const Text('Prevents display sleep while logging sets'),
              value: prefs.keepScreenOn,
              onChanged: notifier.setKeepScreenOn,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Haptic Feedback'),
              subtitle: const Text('Tactile taps on steppers, set completions & PRs'),
              value: prefs.hapticsEnabled,
              onChanged: notifier.setHapticsEnabled,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Volume-Down Completes Set (Android)'),
              subtitle: const Text('Press hardware Volume Down to check off focused set'),
              value: prefs.volumeKeyCompleteEnabled,
              onChanged: notifier.setVolumeKeyCompleteEnabled,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pre-Workout Readiness Check-In'),
              subtitle: const Text('Prompt for Sleep, Soreness & Energy before planned workouts'),
              value: prefs.promptReadinessOnStart,
              onChanged: notifier.setPromptReadinessOnStart,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Wallboard 1-Tap RIR Strip'),
              subtitle: const Text('Show quick 0–4+ RIR pills on Wallboard view'),
              value: prefs.showWallboardRirStrip,
              onChanged: notifier.setShowWallboardRirStrip,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('RIR-Adaptive Rest Timer'),
              subtitle: const Text('Extends rest when a working set is logged harder than target RIR'),
              value: prefs.rirAdaptiveRestEnabled,
              onChanged: notifier.setRirAdaptiveRestEnabled,
            ),
            const SizedBox(height: 6),
            Text('WOD Prep Countdown', style: Theme.of(context).textTheme.labelMedium),
            Wrap(
              spacing: 6,
              children: [
                for (final sec in const [0, 3, 5, 10])
                  ChoiceChip(
                    label: Text(sec == 0 ? 'Off' : '${sec}s'),
                    selected: prefs.wodPrepSec == sec,
                    onSelected: (_) => notifier.setWodPrepSec(sec),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Avoid Joints', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final joint in _joints)
                  FilterChip(
                    label: Text(joint.replaceAll('_', ' ')),
                    selected: prefs.avoidJoints.contains(joint),
                    onSelected: (_) => notifier.toggleAvoidJoint(joint),
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    final plannerDefaultsCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Planner Defaults', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            if (defs != null && defs.styles.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                value: defs.styles.any((s) => s.id == pd.styleId)
                    ? pd.styleId
                    : defs.styles.first.id,
                decoration: const InputDecoration(
                  labelText: 'Default Training Style',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: defs.styles
                    .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) pdNotifier.update(pd.copyWith(styleId: v));
                },
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                value: pd.splitId,
                decoration: const InputDecoration(
                  labelText: 'Default Split',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Auto')),
                  ...defs.splits.map(
                    (s) => DropdownMenuItem<String?>(value: s.id, child: Text(s.name)),
                  ),
                ],
                onChanged: (v) => pdNotifier.update(
                  v == null ? pd.copyWith(clearSplit: true) : pd.copyWith(splitId: v),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text('Days / Week: ${pd.daysPerWeek}', style: Theme.of(context).textTheme.labelMedium),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 2, label: Text('2')),
                ButtonSegment(value: 3, label: Text('3')),
                ButtonSegment(value: 4, label: Text('4')),
                ButtonSegment(value: 5, label: Text('5')),
                ButtonSegment(value: 6, label: Text('6')),
              ],
              selected: {pd.daysPerWeek.clamp(2, 6)},
              onSelectionChanged: (s) => pdNotifier.update(pd.copyWith(daysPerWeek: s.first)),
            ),
            const SizedBox(height: 8),
            Text('Preferred Days', style: Theme.of(context).textTheme.labelMedium),
            Wrap(
              spacing: 4,
              children: [
                for (var i = 1; i <= 7; i++)
                  FilterChip(
                    label: Text(_dayLabels[i - 1]),
                    selected: pd.availableDays.contains(i),
                    onSelected: (sel) {
                      final next = List<int>.from(pd.availableDays);
                      if (sel && !next.contains(i)) {
                        next.add(i);
                        next.sort();
                      } else if (!sel && next.length > 1) {
                        next.remove(i);
                      }
                      pdNotifier.update(pd.copyWith(availableDays: next));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 4, label: Text('4 wk')),
                ButtonSegment(value: 6, label: Text('6 wk')),
                ButtonSegment(value: 8, label: Text('8 wk')),
              ],
              selected: {const [4, 6, 8].contains(pd.blockWeeks) ? pd.blockWeeks : 4},
              onSelectionChanged: (s) => pdNotifier.update(pd.copyWith(blockWeeks: s.first)),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Beginner'),
                  selected: pd.skillLevel == 1,
                  onSelected: (_) => pdNotifier.update(pd.copyWith(skillLevel: 1)),
                ),
                ChoiceChip(
                  label: const Text('Intermediate'),
                  selected: pd.skillLevel == 2,
                  onSelected: (_) => pdNotifier.update(pd.copyWith(skillLevel: 2)),
                ),
                ChoiceChip(
                  label: const Text('Advanced'),
                  selected: pd.skillLevel == 3,
                  onSelected: (_) => pdNotifier.update(pd.copyWith(skillLevel: 3)),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    final knownMaxesCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Known 1RM Maxes',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final sets = ref.read(completedSetsWithDateProvider).valueOrNull ?? const [];
                    final count = await maxesNotifier.syncFromHistory(sets);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Synced $count 1RM(s) from history.')),
                      );
                    }
                  },
                  child: const Text('Sync'),
                ),
                FilledButton.tonal(
                  onPressed: () => _add1RmDialog(context, ref, exercises, unit),
                  child: const Text('+ Add'),
                ),
              ],
            ),
            if (maxes.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('No 1RM maxes saved yet. Tap + Add or Sync.'),
              )
            else
              for (final entry in maxes.entries)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(exercises[entry.key]?.name ?? entry.key.replaceAll('-', ' ')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(entry.value, unit))} $unit',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => maxesNotifier.deleteKnownMax(entry.key),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );

    final volumeLandmarksCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Volume Landmarks (Weekly Sets)',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedMuscle,
              decoration: const InputDecoration(
                labelText: 'Muscle',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: kLandmarkMuscles
                  .map((m) => DropdownMenuItem(value: m, child: Text(m.replaceAll('_', ' '))))
                  .toList(),
              onChanged: (m) {
                if (m == null) return;
                setState(() {
                  _selectedMuscle = m;
                  _syncLandmarkFields(landmarks, m);
                });
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _mvCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'MV', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _mevCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'MEV', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _mavCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'MAV', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _mrvCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'MRV', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () async {
                      final lm = MuscleLandmark(
                        mv: int.tryParse(_mvCtrl.text) ?? 4,
                        mev: int.tryParse(_mevCtrl.text) ?? 8,
                        mav: int.tryParse(_mavCtrl.text) ?? 14,
                        mrv: int.tryParse(_mrvCtrl.text) ?? 20,
                      );
                      await lmNotifier.saveLandmark(_selectedMuscle, lm);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Saved landmarks for $_selectedMuscle')),
                        );
                      }
                    },
                    child: const Text('Save'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      await lmNotifier.resetLandmark(_selectedMuscle);
                      _syncLandmarkFields(const {}, _selectedMuscle);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Reset $_selectedMuscle landmarks')),
                        );
                      }
                    },
                    child: const Text('Reset'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (isWide) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        trainingDefaultsCard,
                        const SizedBox(height: 12),
                        knownMaxesCard,
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      children: [
                        plannerDefaultsCard,
                        const SizedBox(height: 12),
                        volumeLandmarksCard,
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        trainingDefaultsCard,
        const SizedBox(height: 12),
        plannerDefaultsCard,
        const SizedBox(height: 12),
        knownMaxesCard,
        const SizedBox(height: 12),
        volumeLandmarksCard,
      ],
    );
  }

  Future<void> _add1RmDialog(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> exercises,
    String unit,
  ) async {
    final exList = exercises.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    var selectedId = exList.isNotEmpty ? exList.first.id : 'back-squat';
    final wtCtrl = TextEditingController();
    final repsCtrl = TextEditingController(text: '1');

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final w = double.tryParse(wtCtrl.text) ?? 0;
          final r = int.tryParse(repsCtrl.text) ?? 1;
          final est = (w > 0 && r > 0) ? WorkoutLogic.estimate1RmKg(w, r) : 0;
          return AlertDialog(
            title: const Text('Add / Edit 1RM'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (exList.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: selectedId,
                    decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                    items: exList
                        .take(50)
                        .map((e) => DropdownMenuItem<String>(value: e.id as String, child: Text(e.name as String)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => selectedId = v);
                    },
                  ),
                const SizedBox(height: 8),
                TextField(
                  controller: wtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Weight ($unit)', border: const OutlineInputBorder(), isDense: true),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: repsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Reps (1 = direct 1RM)', border: OutlineInputBorder(), isDense: true),
                  onChanged: (_) => setState(() {}),
                ),
                if (est > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Est. 1RM: ${est.toStringAsFixed(1)} $unit'),
                  ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
              FilledButton(
                onPressed: () async {
                  final disp = (double.tryParse(wtCtrl.text) ?? 0);
                  final reps = int.tryParse(repsCtrl.text) ?? 1;
                  final estDisp = WorkoutLogic.estimate1RmKg(disp, reps);
                  final kg = WorkoutLogic.displayToKg(estDisp, unit);
                  if (kg != null && kg > 0) {
                    await ref.read(knownMaxesProvider.notifier).setKnownMax(selectedId, kg);
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PreferencesTab extends ConsumerWidget {
  const _PreferencesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    final appearanceColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Units'),
        Row(
          children: [
            Expanded(
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'lb', label: Text('lb')),
                  ButtonSegment(value: 'kg', label: Text('kg')),
                ],
                selected: {prefs.weightUnit},
                onSelectionChanged: (s) => notifier.setWeightUnit(s.first),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'mi', label: Text('mi')),
                  ButtonSegment(value: 'km', label: Text('km')),
                ],
                selected: {prefs.distanceUnit},
                onSelectionChanged: (s) => notifier.setDistanceUnit(s.first),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Theme Mode'),
        SegmentedButton<AppThemeMode>(
          segments: [
            for (final mode in AppThemeMode.values)
              ButtonSegment(value: mode, label: Text(mode.label)),
          ],
          selected: {prefs.themeMode},
          onSelectionChanged: (s) => notifier.setThemeMode(s.first),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Background Palette'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final theme in AppColorTheme.values)
              ChoiceChip(
                label: Text(theme.label),
                selected: prefs.colorTheme == theme,
                onSelected: (_) => notifier.setColorTheme(theme),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Accent Color'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final accent in AppAccentColor.values)
              ChoiceChip(
                avatar: CircleAvatar(backgroundColor: accent.color, radius: 8),
                label: Text(accent.label),
                selected: prefs.accentColor == accent,
                onSelected: (_) => notifier.setAccentColor(accent),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const _SectionTitle('UI & Font Scale'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final scale in AppTheme.uiScaleOptions)
              ChoiceChip(
                label: Text('${(scale * 100).round()}%'),
                selected: (prefs.uiScale - scale).abs() < 0.01,
                onSelected: (_) => notifier.setUiScale(scale),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Sample: 3 × 8 @ 225 ${prefs.weightUnit}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      ],
    );

    final backupColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Backup & Auto-Backup'),
        Consumer(
          builder: (context, ref, _) {
            final ab = ref.watch(autoBackupProvider);
            final abNotifier = ref.read(autoBackupProvider.notifier);
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Auto-Backup after Workouts'),
                      subtitle: Text(
                        ab.folderLabel ?? 'Choose a folder to enable',
                      ),
                      value: ab.enabled,
                      onChanged: abNotifier.setEnabled,
                    ),
                    Row(
                      children: [
                        const Icon(Icons.folder_outlined, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ab.folderLabel ?? 'No folder selected',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          onPressed: abNotifier.pickFolder,
                          child: Text(ab.folderUri == null ? 'Choose' : 'Change'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final opt in const [(7, '7d'), (14, '14d'), (30, '30d'), (0, 'All')])
                          ChoiceChip(
                            label: Text(opt.$2),
                            selected: ab.retentionCount == opt.$1,
                            onSelected: (_) => abNotifier.setRetentionCount(opt.$1),
                          ),
                      ],
                    ),
                    if (ab.lastRunAt != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Last auto-backup: ${ab.lastRunAt}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (ab.lastError != null && ab.lastError!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Error: ${ab.lastError}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.error,
                            ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      icon: ab.isRunning
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.backup_outlined),
                      label: const Text('Back Up Now'),
                      onPressed: ab.folderUri == null || ab.isRunning
                          ? null
                          : () => abNotifier.runBackup(force: true),
                    ),
                    const Divider(height: 20),
                    FilledButton.icon(
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Export JSON Backup'),
                      onPressed: () => _exportBackup(context, ref),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.download),
                      label: const Text('Import JSON Backup'),
                      onPressed: () => _importBackup(context, ref),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        const _SectionTitle('Cross-Device Folder Sync'),
        const _FolderSyncCard(),
        const SizedBox(height: 16),
        const _SectionTitle('Recently Deleted Workouts'),
        Consumer(
          builder: (context, ref, _) {
            final count =
                ref.watch(deletedSessionsProvider).valueOrNull?.length ?? 0;
            return Card(
              child: ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Recently Deleted (30-Day Trash)'),
                subtitle: Text(
                  count == 0
                      ? 'No deleted workouts'
                      : '$count workout${count == 1 ? '' : 's'} · tap to restore or purge',
                ),
                trailing: count > 0
                    ? Badge(
                        label: Text('$count'),
                        child: const Icon(Icons.chevron_right),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: () => showTrashArchiveSheet(context),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        const _SectionTitle('Diagnostics & Crash Log'),
        const _DiagnosticsLogCard(),
      ],
    );

    if (isWide) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: appearanceColumn),
                  const SizedBox(width: 20),
                  Expanded(child: backupColumn),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        appearanceColumn,
        const SizedBox(height: 24),
        backupColumn,
      ],
    );
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repo = ref.read(dataRepositoryProvider);
      final payload = await repo.exportSnapshot();
      final jsonStr = payload.toPrettyJson();
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Fitness Trainer Backup',
        fileName: 'fitness_trainer_backup_v2.json',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (path == null) return;
      await File(path).writeAsString(jsonStr);
      messenger.showSnackBar(
        SnackBar(content: Text('Backup exported (${payload.sessions.length} sessions).')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Future<void> _importBackup(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      final path = result?.files.single.path;
      if (path == null) return;
      final raw = await File(path).readAsString();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final payload = BackupPayload.fromJson(decoded);
      if (!context.mounted) return;
      final mode = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore Backup'),
          content: Text(
            'Found ${payload.sessions.length} sessions, '
            '${payload.sets.length} sets, '
            '${payload.templates.length} templates, '
            '${payload.customExercises.length} custom exercises, '
            '${payload.meals.length} meals.\n\n'
            'Choose how to restore:',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error,
              ),
              onPressed: () => Navigator.of(ctx).pop('replace'),
              child: const Text('Replace All Data'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('merge'),
              child: const Text('Merge'),
            ),
          ],
        ),
      );
      if (mode == null) return;
      final repo = ref.read(dataRepositoryProvider);
      if (mode == 'merge') {
        await repo.mergeSnapshot(payload);
      } else {
        await repo.importSnapshot(payload);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${mode == 'merge' ? 'Merged' : 'Restored'} ${payload.sessions.length} sessions, '
            '${payload.templates.length} templates, '
            '${payload.meals.length} meals, '
            '${payload.bodyMetrics.length} weights.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Import failed: $e')));
    }
  }
}

class _FolderSyncCard extends ConsumerWidget {
  const _FolderSyncCard();

  Future<void> _pickAndRestoreCheckpoint(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(syncProvider.notifier);
    final checkpoints = await notifier.listCheckpoints();
    if (!context.mounted) return;
    if (checkpoints.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pre-sync checkpoints available yet.')),
      );
      return;
    }

    final selected = await showDialog<File>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Pre-Sync Checkpoint'),
        content: SizedBox(
          width: 420,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: checkpoints.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final f = checkpoints[i];
              final name = f.uri.pathSegments.last;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.history),
                title: Text(name, style: const TextStyle(fontSize: 13)),
                onTap: () => Navigator.of(ctx).pop(f),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (selected == null) return;
    await notifier.restoreCheckpoint(selected);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Restored local database from checkpoint.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncProvider);
    final notifier = ref.read(syncProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Auto-Sync Shared Folder'),
              subtitle: Text(
                sync.folderLabel ?? 'Choose a shared folder (Syncthing, Drive, iCloud, OneDrive)',
              ),
              value: sync.enabled,
              onChanged: notifier.setSyncEnabled,
            ),
            if (sync.lastSummary != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${sync.lastSummary}${sync.lastSyncAt != null ? ' · ${sync.lastSyncAt!.substring(0, 16).replaceFirst('T', ' ')}' : ''}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
            if (sync.lastError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Error: ${sync.lastError}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                      ),
                ),
              ),
            Text(
              'Zero-conflict per-device file sync${sync.deviceId != null ? ' (${sync.deviceId})' : ''}. Saves a local safety checkpoint before every merge.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.folder_open, size: 18),
                  label: Text(sync.folderUri == null ? 'Choose Folder' : 'Change Folder'),
                  onPressed: sync.isSyncing ? null : notifier.pickSyncFolder,
                ),
                FilledButton.tonalIcon(
                  icon: sync.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync, size: 18),
                  label: const Text('Sync Now'),
                  onPressed: sync.folderUri == null || sync.isSyncing
                      ? null
                      : notifier.syncNow,
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.history, size: 18),
                  label: const Text('Checkpoints'),
                  onPressed: () => _pickAndRestoreCheckpoint(context, ref),
                ),
                if (sync.folderUri != null)
                  TextButton(
                    onPressed: sync.isSyncing ? null : notifier.clearSyncFolder,
                    child: const Text('Disconnect'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DiagnosticsLogCard extends StatefulWidget {
  const _DiagnosticsLogCard();

  @override
  State<_DiagnosticsLogCard> createState() => _DiagnosticsLogCardState();
}

class _DiagnosticsLogCardState extends State<_DiagnosticsLogCard> {
  List<String> _entries = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final entries = await DiagnosticLogService.instance.readEntries();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  String _subtitle() {
    if (_loading) return 'Loading diagnostic log...';
    if (_entries.isEmpty) return '0 entries recorded';
    final last = _entries.last;
    final closeBracket = last.indexOf(']');
    final lastTs = closeBracket > 1 ? last.substring(1, closeBracket) : '';
    return lastTs.isNotEmpty
        ? '${_entries.length} entries · last $lastTs'
        : '${_entries.length} entries recorded';
  }

  Future<void> _viewLog(BuildContext context) async {
    final text = await DiagnosticLogService.instance.exportText();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Diagnostic Log'),
        content: SizedBox(
          width: 640,
          height: 360,
          child: SingleChildScrollView(
            child: SelectableText(
              text,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _copyLog(BuildContext context) async {
    final text = await DiagnosticLogService.instance.exportText();
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Diagnostic log copied to clipboard.')),
    );
  }

  Future<void> _exportLog(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final text = await DiagnosticLogService.instance.exportText();
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Diagnostic Log',
        fileName: 'fitness_trainer_diagnostics.txt',
        type: FileType.custom,
        allowedExtensions: ['txt'],
      );
      if (path == null) return;
      await File(path).writeAsString(text);
      messenger.showSnackBar(
        const SnackBar(content: Text('Diagnostic log exported.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Future<void> _clearLog(BuildContext context) async {
    await DiagnosticLogService.instance.clear();
    await _refresh();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Diagnostic log cleared.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _subtitle(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.article_outlined, size: 18),
                  label: const Text('View Log'),
                  onPressed: () => _viewLog(context),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copy'),
                  onPressed: () => _copyLog(context),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Export .txt'),
                  onPressed: () => _exportLog(context),
                ),
                TextButton.icon(
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  label: Text(
                    'Clear',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  onPressed: _entries.isEmpty ? null : () => _clearLog(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/app_database.dart';
import '../../data/models/backup_payload.dart';
import '../../providers/app_providers.dart';
import '../../providers/settings_provider.dart';
import '../theme/app_theme.dart';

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

class _GymEquipmentTab extends ConsumerWidget {
  const _GymEquipmentTab();

  static const _commonEquipment = [
    'barbell',
    'dumbbell',
    'kettlebell',
    'cable',
    'pullup_bar',
    'bench',
    'rack',
    'leg_press',
    'ez_bar',
    'bands',
    'bodyweight',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profilesAsync = ref.watch(equipmentProfilesProvider);
    final repo = ref.read(dataRepositoryProvider);

    return profilesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading profiles: $e')),
      data: (profiles) {
        final active = profiles.isEmpty
            ? null
            : profiles.firstWhere((p) => p.isActive, orElse: () => profiles.first);
        final activeEquip = active == null
            ? <String>{}
            : (jsonDecode(active.availableJson) as List<dynamic>)
                .map((e) => e.toString())
                .toSet();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Equipment Profiles', style: Theme.of(context).textTheme.titleMedium),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('New Profile'),
                  onPressed: () async {
                    final name = await _promptProfileName(context);
                    if (name == null || name.trim().isEmpty) return;
                    final id = 'custom-${const Uuid().v4().substring(0, 8)}';
                    await repo.upsertProfile(
                      EquipmentProfilesCompanion.insert(
                        id: id,
                        name: name.trim(),
                        availableJson: Value(jsonEncode(['bodyweight', 'dumbbell'])),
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
                    label: Text(p.name),
                    selected: p.isActive,
                    onSelected: (_) => repo.setActiveProfile(p.id),
                  ),
              ],
            ),
            if (active != null) ...[
              const SizedBox(height: 24),
              Text(
                'Equipment in ${active.name}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final eq in _commonEquipment)
                    FilterChip(
                      label: Text(eq.replaceAll('_', ' ')),
                      selected: activeEquip.contains(eq),
                      onSelected: (selected) {
                        final updated = Set<String>.from(activeEquip);
                        if (selected) {
                          updated.add(eq);
                        } else {
                          updated.remove(eq);
                        }
                        repo.upsertProfile(
                          EquipmentProfilesCompanion(
                            id: Value(active.id),
                            name: Value(active.name),
                            availableJson: Value(jsonEncode(updated.toList()..sort())),
                            isCustom: Value(active.isCustom),
                            isActive: Value(active.isActive),
                            updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Future<String?> _promptProfileName(BuildContext context) async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Equipment Profile'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Garage Gym'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}

class _DefaultsTab extends ConsumerWidget {
  const _DefaultsTab();

  static const _joints = [
    'shoulder',
    'knee',
    'lower_back',
    'elbow',
    'wrist',
    'hip',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Default Rest Timer', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton.outlined(
                      onPressed: () => notifier.setDefaultRestSec(prefs.defaultRestSec - 15),
                      icon: const Icon(Icons.remove),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          '${prefs.defaultRestSec} sec',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ),
                    IconButton.outlined(
                      onPressed: () => notifier.setDefaultRestSec(prefs.defaultRestSec + 15),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Default Target RIR', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton.outlined(
                      onPressed: () => notifier.setDefaultRir(prefs.defaultRir - 0.5),
                      icon: const Icon(Icons.remove),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          '${prefs.defaultRir.toStringAsFixed(1)} RIR',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ),
                    IconButton.outlined(
                      onPressed: () => notifier.setDefaultRir(prefs.defaultRir + 0.5),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Avoid Joints', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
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
        ),
      ],
    );
  }
}

class _PreferencesTab extends ConsumerWidget {
  const _PreferencesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionTitle('Units'),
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
        _SectionTitle('Theme Mode'),
        SegmentedButton<AppThemeMode>(
          segments: [
            for (final mode in AppThemeMode.values)
              ButtonSegment(value: mode, label: Text(mode.label)),
          ],
          selected: {prefs.themeMode},
          onSelectionChanged: (s) => notifier.setThemeMode(s.first),
        ),
        const SizedBox(height: 20),
        _SectionTitle('Background Palette'),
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
        _SectionTitle('Accent Color'),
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
        _SectionTitle('UI & Font Scale'),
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
        const SizedBox(height: 24),
        _SectionTitle('JSON Backup'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
        ),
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
      final repo = ref.read(dataRepositoryProvider);
      await repo.importSnapshot(payload);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Imported ${payload.sessions.length} sessions, '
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/feature_providers.dart';
import '../../../providers/settings_provider.dart';
import 'settings_category.dart';

/// Category 3: Coaching, 1RMs & Landmarks — 3 focused sub-cards with searchable 1RM picker.
class SettingsCoachingSection extends ConsumerStatefulWidget {
  const SettingsCoachingSection({
    super.key,
    this.highlightedSectionId,
    this.sectionKeys,
  });

  final String? highlightedSectionId;
  final Map<String, GlobalKey>? sectionKeys;

  @override
  ConsumerState<SettingsCoachingSection> createState() =>
      _SettingsCoachingSectionState();
}

class _SettingsCoachingSectionState extends ConsumerState<SettingsCoachingSection> {
  String _selectedMuscle = 'chest';
  String? _lastSyncedMuscle;
  String? _lastSyncedSnapshot;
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
    _lastSyncedMuscle = muscle;
    _lastSyncedSnapshot = '${lm.mv}|${lm.mev}|${lm.mav}|${lm.mrv}';
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);
    final exercises = ref.watch(mergedExerciseCatalogProvider);
    final maxes = ref.watch(knownMaxesProvider);
    final maxesNotifier = ref.read(knownMaxesProvider.notifier);
    final landmarks = ref.watch(volumeLandmarksProvider);
    final lmNotifier = ref.read(volumeLandmarksProvider.notifier);
    final unit = prefs.weightUnit;

    final currentLm = landmarks[_selectedMuscle] ?? const MuscleLandmark();
    final snap = '${currentLm.mv}|${currentLm.mev}|${currentLm.mav}|${currentLm.mrv}';
    if (_lastSyncedMuscle != _selectedMuscle || _lastSyncedSnapshot != snap) {
      _syncLandmarkFields(landmarks, _selectedMuscle);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Smart Coaching & Alerts
        SettingsHighlightWrapper(
          sectionId: 'smart_coaching',
          highlightedSectionId: widget.highlightedSectionId,
          sectionKeys: widget.sectionKeys,
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Smart Coaching & Alerts',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Pre-Workout Readiness Check-In'),
                    subtitle: const Text(
                      'Prompt for Sleep, Soreness & Energy before planned workouts',
                    ),
                    value: prefs.promptReadinessOnStart,
                    onChanged: notifier.setPromptReadinessOnStart,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('RIR-Adaptive Rest Timer'),
                    subtitle: const Text(
                      'Extends rest when a working set is logged harder than target RIR',
                    ),
                    value: prefs.rirAdaptiveRestEnabled,
                    onChanged: notifier.setRirAdaptiveRestEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Intra-Session Autoregulation'),
                    subtitle: const Text(
                      'Suggest load adjustments for remaining sets when logged RIR deviates from target',
                    ),
                    value: prefs.intraSessionAutoregulationEnabled,
                    onChanged: notifier.setIntraSessionAutoregulationEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Coach Notes on Exercise Cards'),
                    subtitle: const Text(
                      'Show 1-line progression rationale in Focus & Wallboard modes',
                    ),
                    value: prefs.showCoachNotes,
                    onChanged: notifier.setShowCoachNotes,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Weekly Digest Notification'),
                    subtitle: const Text(
                      'Show a local summary alert when a new training week wraps up',
                    ),
                    value: prefs.weeklyDigestNotificationsEnabled,
                    onChanged: notifier.setWeeklyDigestNotificationsEnabled,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. Known 1RM Maxes
        SettingsHighlightWrapper(
          sectionId: 'known_maxes',
          highlightedSectionId: widget.highlightedSectionId,
          sectionKeys: widget.sectionKeys,
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Known 1RM Maxes',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final sets =
                              ref.read(completedSetsWithDateProvider).valueOrNull ?? const [];
                          final count = await maxesNotifier.syncFromHistory(sets);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Synced $count 1RM(s) from history.')),
                            );
                          }
                        },
                        child: const Text('Sync'),
                      ),
                      const SizedBox(width: 4),
                      FilledButton.tonal(
                        onPressed: () => _add1RmDialog(context, ref, exercises, unit),
                        child: const Text('+ Add'),
                      ),
                    ],
                  ),
                  if (maxes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'No 1RM maxes saved yet. Tap + Add or Sync.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    )
                  else
                    for (final entry in maxes.entries)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          exercises[entry.key]?.name ?? entry.key.replaceAll('-', ' '),
                        ),
                        onTap: () => _add1RmDialog(
                          context,
                          ref,
                          exercises,
                          unit,
                          initialExerciseId: entry.key,
                          initialWeightKg: entry.value,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(entry.value, unit))} $unit',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            IconButton(
                              tooltip: 'Delete 1RM',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => maxesNotifier.deleteKnownMax(entry.key),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3. Volume Landmarks (Weekly Sets)
        SettingsHighlightWrapper(
          sectionId: 'volume_landmarks',
          highlightedSectionId: widget.highlightedSectionId,
          sectionKeys: widget.sectionKeys,
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Volume Landmarks (Weekly Sets)',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey('landmark_muscle_$_selectedMuscle'),
                    initialValue: _selectedMuscle,
                    decoration: const InputDecoration(
                      labelText: 'Muscle',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: kLandmarkMuscles
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(m.replaceAll('_', ' ')),
                          ),
                        )
                        .toList(),
                    onChanged: (m) {
                      if (m == null) return;
                      setState(() {
                        _selectedMuscle = m;
                        _syncLandmarkFields(landmarks, m);
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _mvCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'MV',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _mevCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'MEV',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _mavCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'MAV',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _mrvCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'MRV',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
          ),
        ),
      ],
    );
  }

  Future<void> _add1RmDialog(
    BuildContext context,
    WidgetRef ref,
    Map<String, ExerciseDef> exercises,
    String unit, {
    String? initialExerciseId,
    double? initialWeightKg,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _Add1RmDialog(
        exercises: exercises,
        unit: unit,
        initialExerciseId: initialExerciseId,
        initialWeightKg: initialWeightKg,
      ),
    );
  }
}

class _Add1RmDialog extends ConsumerStatefulWidget {
  const _Add1RmDialog({
    required this.exercises,
    required this.unit,
    this.initialExerciseId,
    this.initialWeightKg,
  });

  final Map<String, ExerciseDef> exercises;
  final String unit;
  final String? initialExerciseId;
  final double? initialWeightKg;

  @override
  ConsumerState<_Add1RmDialog> createState() => _Add1RmDialogState();
}

class _Add1RmDialogState extends ConsumerState<_Add1RmDialog> {
  late final List<ExerciseDef> _exList;
  late String _selectedId;
  late final TextEditingController _searchCtrl;
  late final TextEditingController _wtCtrl;
  late final TextEditingController _repsCtrl;

  @override
  void initState() {
    super.initState();
    _exList = widget.exercises.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _selectedId = widget.initialExerciseId ??
        (_exList.isNotEmpty ? _exList.first.id : 'back-squat');
    _searchCtrl = TextEditingController();
    _wtCtrl = TextEditingController(
      text: widget.initialWeightKg != null
          ? WorkoutLogic.formatNum(
              WorkoutLogic.kgToDisplay(widget.initialWeightKg, widget.unit),
            )
          : '',
    );
    _repsCtrl = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _wtCtrl.dispose();
    _repsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.unit;
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _exList
        : _exList.where((e) {
            return e.name.toLowerCase().contains(q) ||
                e.id.toLowerCase().contains(q) ||
                e.pattern.toLowerCase().contains(q) ||
                e.primaryMuscles.any((m) => m.toLowerCase().contains(q));
          }).toList();
    final selectedEx = widget.exercises[_selectedId];
    final w = double.tryParse(_wtCtrl.text) ?? 0;
    final r = int.tryParse(_repsCtrl.text) ?? 1;
    final est = (w > 0 && r > 0) ? WorkoutLogic.estimate1RmKg(w, r) : 0;

    return AlertDialog(
      title: const Text('Add / Edit 1RM'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  labelText: 'Search Exercise (${_exList.length} total)',
                  hintText: 'e.g. Romanian Deadlift, Bench, Squat…',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              if (_exList.isNotEmpty) ...[
                Container(
                  height: 180,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: filtered.isEmpty
                      ? const Center(child: Text('No matching exercises'))
                      : ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final ex = filtered[i];
                            final isSelected = ex.id == _selectedId;
                            return ListTile(
                              dense: true,
                              selected: isSelected,
                              selectedTileColor: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer
                                  .withValues(alpha: 0.45),
                              title: Text(
                                ex.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: ex.primaryMuscles.isEmpty
                                  ? null
                                  : Text(
                                      ex.primaryMuscles
                                          .map((m) => m.replaceAll('_', ' '))
                                          .join(', '),
                                      style: Theme.of(context).textTheme.labelSmall,
                                    ),
                              trailing: isSelected
                                  ? Icon(
                                      Icons.check,
                                      size: 18,
                                      color: Theme.of(context).colorScheme.primary,
                                    )
                                  : null,
                              onTap: () => setState(() => _selectedId = ex.id),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Selected: ${selectedEx?.name ?? _selectedId}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _wtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Weight ($unit)',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _repsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Reps (1 = direct 1RM)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (est > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Est. 1RM: ${est.toStringAsFixed(1)} $unit',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final disp = double.tryParse(_wtCtrl.text) ?? 0;
            final reps = int.tryParse(_repsCtrl.text) ?? 1;
            final estDisp = WorkoutLogic.estimate1RmKg(disp, reps);
            final kg = WorkoutLogic.displayToKg(estDisp, unit);
            if (kg != null && kg > 0) {
              await ref
                  .read(knownMaxesProvider.notifier)
                  .setKnownMax(_selectedId, kg);
            }
            if (mounted) Navigator.of(this.context).pop();
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

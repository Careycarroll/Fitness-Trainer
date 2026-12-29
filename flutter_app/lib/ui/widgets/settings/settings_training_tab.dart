import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/engine_providers.dart';
import '../../../providers/feature_providers.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/audio_cue_service.dart';

class SettingsTrainingTab extends ConsumerStatefulWidget {
  const SettingsTrainingTab({super.key});

  @override
  ConsumerState<SettingsTrainingTab> createState() => _SettingsTrainingTabState();
}

class _SettingsTrainingTabState extends ConsumerState<SettingsTrainingTab> {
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

  int _daysRemaining(String isoExpiry) {
    final exp = DateTime.tryParse(isoExpiry);
    if (exp == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = exp.difference(today).inDays;
    return diff < 0 ? 0 : diff;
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
            Text(
              'Training & Bar Defaults',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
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
              title: const Text('Visual Screen-Edge Pulse'),
              subtitle: const Text('Flash screen edges when rest or WOD timers finish'),
              value: prefs.timerVisualPulseEnabled,
              onChanged: notifier.setTimerVisualPulseEnabled,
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
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Intra-Session Autoregulation'),
              subtitle: const Text(
                'Suggest load adjustments for remaining sets when logged RIR deviates from target',
              ),
              value: prefs.intraSessionAutoregulationEnabled,
              onChanged: notifier.setIntraSessionAutoregulationEnabled,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Coach Notes on Exercise Cards'),
              subtitle: const Text('Show 1-line progression rationale in Focus & Wallboard modes'),
              value: prefs.showCoachNotes,
              onChanged: notifier.setShowCoachNotes,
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
                for (final joint in kCanonicalJoints)
                  FilterChip(
                    label: Text(joint.replaceAll('_', ' ')),
                    selected: prefs.avoidJoints.contains(joint),
                    onSelected: (_) => notifier.toggleAvoidJoint(joint),
                  ),
              ],
            ),
            if (prefs.timedAvoidJoints.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Active Timed Twinge Flags',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: const Color(0xFFD29922),
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final entry in prefs.timedAvoidJoints.entries)
                    InputChip(
                      avatar: const Icon(Icons.healing_outlined, size: 16, color: Color(0xFFD29922)),
                      label: Text(
                        '${entry.key.replaceAll('_', ' ')} (${_daysRemaining(entry.value)}d left)',
                      ),
                      onDeleted: () => notifier.clearJointTwinge(entry.key),
                    ),
                ],
              ),
            ],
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
            Text(
              'Planner Defaults',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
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
                  final disp = double.tryParse(wtCtrl.text) ?? 0;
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

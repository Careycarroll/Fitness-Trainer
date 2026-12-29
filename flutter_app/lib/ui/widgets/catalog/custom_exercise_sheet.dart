import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/db/app_database.dart';
import '../../../providers/app_providers.dart';

const _uuid = Uuid();

const _compoundPatterns = <String>{
  'push_h',
  'push_v',
  'pull_h',
  'pull_v',
  'squat',
  'hinge',
  'lunge',
};

const _loadTypes = <String>[
  'barbell',
  'dumbbell',
  'kettlebell',
  'cable',
  'machine',
  'band',
  'implement',
  'bodyweight',
  'none',
];

const _jointTokens = <String>[
  'shoulder',
  'knee',
  'lower_back',
  'elbow',
  'wrist',
  'hip',
  'neck',
];

// Precedence mirrors LOAD_TYPE_PRECEDENCE in tools/build_seed.py.
const _loadTypePrecedence = <(String, Set<String>)>[
  ('barbell', {'barbell', 'trap_bar', 'safety_bar', 'ez_bar', 'swiss_bar', 'smith_machine'}),
  ('dumbbell', {'dumbbell'}),
  ('kettlebell', {'kettlebell'}),
  ('cable', {'cable'}),
  (
    'machine',
    {
      'machine',
      'leg_press',
      'hack_squat',
      'belt_squat',
      'leg_extension_machine',
      'leg_curl_machine',
      'pec_deck',
      'back_extension_bench',
      'calf_machine',
      'hip_abductor_machine',
      'captains_chair',
      'lat_pulldown',
      'seated_row',
      'chest_supported_row',
      'chest_press_machine',
      'incline_press_machine',
      'shoulder_press_machine',
      'lateral_raise_machine',
      'preacher_curl_machine',
      'triceps_extension_machine',
      'ab_crunch_machine',
      'hip_thrust_machine',
      'ghd',
      'reverse_hyper',
      'pendulum_squat',
      't_bar_row',
      'nordic_bench',
    },
  ),
  ('band', {'bands', 'band'}),
  (
    'implement',
    {
      'sled',
      'med_ball',
      'plate',
      'ab_wheel',
      'suspension_trainer',
      'stability_ball',
      'slant_board',
      'landmine',
      'platform',
      'dip_belt',
      'parallettes',
      'rings',
      'sandbag',
      'weight_vest',
      'ankle_straps',
      'wrist_roller',
      'foam_roller',
    },
  ),
  ('bodyweight', {'bodyweight', 'pullup_bar', 'dip_bar', 'box', 'bench', 'rack'}),
];

String _deriveLoadType(Set<String> equipment) {
  for (final (token, members) in _loadTypePrecedence) {
    if (equipment.any(members.contains)) return token;
  }
  return 'none';
}

Set<String> _decodeStringSet(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List<dynamic>) {
      return decoded.map((e) => e.toString()).toSet();
    }
  } catch (_) {}
  return <String>{};
}

String _formatTokenLabel(String token) {
  final words = token.split('_').where((w) => w.isNotEmpty);
  return words.map((w) => '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
}

Future<void> showCustomExerciseSheet(
  BuildContext context, {
  CustomExercise? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _CustomExerciseContent(existing: existing),
  );
}

class _CustomExerciseContent extends ConsumerStatefulWidget {
  const _CustomExerciseContent({this.existing});
  final CustomExercise? existing;

  @override
  ConsumerState<_CustomExerciseContent> createState() => _CustomExerciseContentState();
}

class _CustomExerciseContentState extends ConsumerState<_CustomExerciseContent> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _instCtrl;
  late String _primaryMuscle;
  late String _pattern;
  late String _trackingType;
  late Set<String> _equipment;
  late bool _isCompound;
  late int _fatigueCost;
  late String _loadType;
  late Set<String> _jointLoad;
  bool _loadTypeTouched = false;
  bool _compoundTouched = false;
  bool _fatigueTouched = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _nameCtrl = TextEditingController(text: ex?.name ?? '');
    _instCtrl = TextEditingController(text: ex?.instructions ?? '');
    _primaryMuscle = ex?.primaryMuscle ?? 'chest';
    _pattern = ex?.pattern ?? 'push_h';
    _trackingType = ex?.trackingType ?? 'weight_reps';
    _equipment = ex == null
        ? {'dumbbell'}
        : _decodeStringSet(ex.equipmentJson);
    if (_equipment.isEmpty) _equipment = {'bodyweight'};

    if (ex == null) {
      _isCompound = _compoundPatterns.contains(_pattern);
      _fatigueCost = _isCompound ? 3 : 2;
      _loadType = _deriveLoadType(_equipment);
      _jointLoad = <String>{};
    } else {
      _isCompound = ex.isCompound;
      _fatigueCost = ex.fatigueCost.clamp(1, 5);
      _compoundTouched = true;
      _fatigueTouched = true;
      if (_loadTypes.contains(ex.loadType)) {
        _loadType = ex.loadType;
        _loadTypeTouched = true;
      } else {
        // Legacy pre-Wave-A1 default ('external') maps back to catalog tokens.
        _loadType = _deriveLoadType(_equipment);
        _loadTypeTouched = false;
      }
      _jointLoad = _decodeStringSet(ex.jointLoadJson)
          .where(_jointTokens.contains)
          .toSet();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _instCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'New Custom Exercise' : 'Edit Custom Exercise',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Exercise Name',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _primaryMuscle,
              decoration: const InputDecoration(labelText: 'Primary Muscle', border: OutlineInputBorder(), isDense: true),
              items: const ['chest', 'lats', 'upper_back', 'quads', 'hamstrings', 'glutes', 'front_delts', 'side_delts', 'rear_delts', 'biceps', 'triceps', 'calves', 'abs']
                  .map((m) => DropdownMenuItem(value: m, child: Text(m.replaceAll('_', ' '))))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _primaryMuscle = v);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _pattern,
              decoration: const InputDecoration(labelText: 'Pattern', border: OutlineInputBorder(), isDense: true),
              items: const ['push_h', 'push_v', 'pull_h', 'pull_v', 'squat', 'hinge', 'lunge', 'core', 'isolation']
                  .map((p) => DropdownMenuItem(value: p, child: Text(p.replaceAll('_', ' '))))
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() {
                    _pattern = v;
                    if (!_compoundTouched) {
                      _isCompound = _compoundPatterns.contains(v);
                    }
                    if (!_fatigueTouched) {
                      _fatigueCost = _isCompound ? 3 : 2;
                    }
                  });
                }
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final eq in const ['barbell', 'dumbbell', 'cable', 'machine', 'bodyweight', 'kettlebell', 'bands'])
                  FilterChip(
                    label: Text(eq),
                    selected: _equipment.contains(eq),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _equipment.add(eq);
                      } else if (_equipment.length > 1) {
                        _equipment.remove(eq);
                      }
                      if (!_loadTypeTouched) {
                        _loadType = _deriveLoadType(_equipment);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Engine & Safety Metadata',
              style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(value: true, label: Text('Compound')),
                ButtonSegment<bool>(value: false, label: Text('Isolation')),
              ],
              selected: {_isCompound},
              onSelectionChanged: (sel) => setState(() {
                _isCompound = sel.first;
                _compoundTouched = true;
                if (!_fatigueTouched) {
                  _fatigueCost = _isCompound ? 3 : 2;
                }
              }),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _loadType,
              decoration: const InputDecoration(
                labelText: 'Load Type',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: _loadTypes
                  .map((t) => DropdownMenuItem(value: t, child: Text(_formatTokenLabel(t))))
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() {
                    _loadType = v;
                    _loadTypeTouched = true;
                  });
                }
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text('Fatigue Cost', style: theme.textTheme.labelMedium),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    children: [
                      for (var cost = 1; cost <= 5; cost++)
                        ChoiceChip(
                          label: Text('$cost'),
                          visualDensity: VisualDensity.compact,
                          selected: _fatigueCost == cost,
                          onSelected: (_) => setState(() {
                            _fatigueCost = cost;
                            _fatigueTouched = true;
                          }),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Joint Load (for Avoid-Joints filter)',
              style: theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final joint in _jointTokens)
                  FilterChip(
                    label: Text(_formatTokenLabel(joint)),
                    visualDensity: VisualDensity.compact,
                    selected: _jointLoad.contains(joint),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _jointLoad.add(joint);
                      } else {
                        _jointLoad.remove(joint);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _instCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Instructions / Cues (optional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                final name = _nameCtrl.text.trim();
                if (name.isEmpty) return;
                final id = widget.existing?.id ?? 'custom_${_uuid.v4().substring(0, 8)}';
                await ref.read(dataRepositoryProvider).upsertCustomExercise(
                      CustomExercisesCompanion.insert(
                        id: id,
                        name: name,
                        primaryMuscle: _primaryMuscle,
                        pattern: Value(_pattern),
                        equipmentJson: Value(jsonEncode(_equipment.toList()..sort())),
                        trackingType: Value(_trackingType),
                        instructions: Value(_instCtrl.text.trim().isEmpty ? null : _instCtrl.text.trim()),
                        createdAt: Value(widget.existing?.createdAt ?? DateTime.now().toUtc().toIso8601String()),
                        fatigueCost: Value(_fatigueCost),
                        loadType: Value(_loadType),
                        isCompound: Value(_isCompound),
                        jointLoadJson: Value(jsonEncode(_jointLoad.toList()..sort())),
                      ),
                    );
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('Save Exercise'),
            ),
          ],
        ),
      ),
    );
  }
}

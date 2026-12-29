import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../engine/busy_gym_rerouter.dart';
import '../../../engine/load_translation_engine.dart';

String _equipLabel(String id) => id
    .split('_')
    .map((p) => p.isEmpty ? p : '${p[0].toUpperCase()}${p.substring(1)}')
    .join(' ');

Future<void> showBusyGymSheet(
  BuildContext context, {
  required List<WorkoutBlock> blocks,
  required List<LoggedSet> sets,
  required Map<String, ExerciseDef> catalog,
  required Set<String> availableEquipment,
  required Set<String> initialLocked,
  Set<String> avoidJoints = const {},
  String unit = 'lb',
  Map<String, double> priorWeightsByExercise = const {},
  required ValueChanged<Set<String>> onLockedChanged,
  required ValueChanged<List<BusyGymRerouteAction>> onApply,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= 840;
  if (isWide) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 740),
          child: BusyGymSheetContent(
            blocks: blocks,
            sets: sets,
            catalog: catalog,
            availableEquipment: availableEquipment,
            initialLocked: initialLocked,
            avoidJoints: avoidJoints,
            unit: unit,
            priorWeightsByExercise: priorWeightsByExercise,
            onLockedChanged: onLockedChanged,
            onClose: () => Navigator.of(ctx).pop(),
            onApply: (actions) {
              Navigator.of(ctx).pop();
              onApply(actions);
            },
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.88,
        ),
        child: BusyGymSheetContent(
          blocks: blocks,
          sets: sets,
          catalog: catalog,
          availableEquipment: availableEquipment,
          initialLocked: initialLocked,
          avoidJoints: avoidJoints,
          unit: unit,
          priorWeightsByExercise: priorWeightsByExercise,
          onLockedChanged: onLockedChanged,
          onClose: () => Navigator.of(ctx).pop(),
          onApply: (actions) {
            Navigator.of(ctx).pop();
            onApply(actions);
          },
        ),
      ),
    ),
  );
}

class BusyGymSheetContent extends StatefulWidget {
  const BusyGymSheetContent({
    super.key,
    required this.blocks,
    required this.sets,
    required this.catalog,
    required this.availableEquipment,
    required this.initialLocked,
    this.avoidJoints = const {},
    this.unit = 'lb',
    this.priorWeightsByExercise = const {},
    required this.onLockedChanged,
    required this.onClose,
    required this.onApply,
  });

  final List<WorkoutBlock> blocks;
  final List<LoggedSet> sets;
  final Map<String, ExerciseDef> catalog;
  final Set<String> availableEquipment;
  final Set<String> initialLocked;
  final Set<String> avoidJoints;
  final String unit;
  final Map<String, double> priorWeightsByExercise;
  final ValueChanged<Set<String>> onLockedChanged;
  final VoidCallback onClose;
  final ValueChanged<List<BusyGymRerouteAction>> onApply;

  @override
  State<BusyGymSheetContent> createState() => _BusyGymSheetContentState();
}

class _BusyGymSheetContentState extends State<BusyGymSheetContent> {
  late Set<String> _locked;
  final Map<String, RerouteActionType> _actionOverrides = {};
  final Map<String, ExerciseDef> _replacementOverrides = {};

  @override
  void initState() {
    super.initState();
    _locked = Set<String>.from(widget.initialLocked);
  }

  void _toggleEquip(String id) {
    setState(() {
      if (!_locked.remove(id)) _locked.add(id);
    });
    widget.onLockedChanged(Set<String>.from(_locked));
  }

  void _toggleStation(GymStationPreset station) {
    setState(() {
      final allLocked = station.equipmentIds.every(_locked.contains);
      if (allLocked) {
        _locked.removeAll(station.equipmentIds);
      } else {
        _locked.addAll(station.equipmentIds);
      }
    });
    widget.onLockedChanged(Set<String>.from(_locked));
  }

  void _clearAll() {
    setState(() {
      _locked = {};
      _actionOverrides.clear();
      _replacementOverrides.clear();
    });
    widget.onLockedChanged(const {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inUse = BusyGymRerouter.sessionEquipmentInUse(
      sets: widget.sets,
      catalog: widget.catalog,
    );
    final impacted = BusyGymRerouter.planReroute(
      blocks: widget.blocks,
      sets: widget.sets,
      catalog: widget.catalog,
      availableEquipment: widget.availableEquipment,
      lockedEquipment: _locked,
      avoidJoints: widget.avoidJoints,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
          child: Row(
            children: [
              Icon(Icons.alt_route, color: scheme.primary, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Busy Gym Re-Router',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Temporary for this workout — your gym profile stays unchanged.',
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: widget.onClose,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (inUse.isNotEmpty) ...[
                  Text(
                    'IN TODAY\'S WORKOUT',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.bold,
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final eq in inUse)
                        FilterChip(
                          label: Text(_equipLabel(eq)),
                          selected: _locked.contains(eq),
                          onSelected: (_) => _toggleEquip(eq),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                Text(
                  'COMMON STATIONS',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurfaceVariant,
                      ),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final st in kBusyGymStations)
                      FilterChip(
                        label: Text(st.label),
                        selected: st.equipmentIds.every(_locked.contains),
                        onSelected: (_) => _toggleStation(st),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'IMPACTED REMAINING EXERCISES (${impacted.length})',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 8),
                if (impacted.isEmpty)
                  Text(
                    _locked.isEmpty
                        ? 'Tap any occupied station above to preview swaps or deferrals.'
                        : 'No remaining exercises use locked equipment.',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  )
                else
                  for (final plan in impacted) _buildImpactCard(context, plan),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              if (_locked.isNotEmpty)
                TextButton(
                  onPressed: _clearAll,
                  child: const Text('Clear Lockouts'),
                ),
              const Spacer(),
              FilledButton.icon(
                icon: const Icon(Icons.alt_route, size: 18),
                label: Text('Apply Re-Route (${impacted.length})'),
                onPressed: impacted.isEmpty
                    ? null
                    : () {
                        final actions = impacted.map((plan) {
                          final key = '${plan.blockId}::${plan.exerciseId}';
                          final type = _actionOverrides[key] ?? plan.defaultAction;
                          final rep = type == RerouteActionType.swap
                              ? (_replacementOverrides[key] ??
                                  (plan.candidates.isNotEmpty
                                      ? plan.candidates.first
                                      : null))
                              : null;
                          return BusyGymRerouteAction(
                            blockId: plan.blockId,
                            oldExerciseId: plan.exerciseId,
                            type: rep == null && type == RerouteActionType.swap
                                ? RerouteActionType.defer
                                : type,
                            replacement: rep,
                          );
                        }).toList();
                        widget.onApply(actions);
                      },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildImpactCard(BuildContext context, ImpactedExercisePlan plan) {
    final scheme = Theme.of(context).colorScheme;
    final key = '${plan.blockId}::${plan.exerciseId}';
    final action = _actionOverrides[key] ?? plan.defaultAction;
    final selectedRep = _replacementOverrides[key] ??
        (plan.candidates.isNotEmpty ? plan.candidates.first : null);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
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
                        '${plan.exercise.name} (${plan.incompleteSetCount} left)',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        'Blocked: ${plan.conflictingEquipment.map(_equipLabel).join(', ')}',
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: scheme.error),
                      ),
                    ],
                  ),
                ),
                SegmentedButton<RerouteActionType>(
                  segments: [
                    ButtonSegment(
                      value: RerouteActionType.swap,
                      label: const Text('Swap'),
                      enabled: plan.candidates.isNotEmpty,
                    ),
                    const ButtonSegment(
                      value: RerouteActionType.defer,
                      label: Text('Defer'),
                    ),
                  ],
                  selected: {action},
                  onSelectionChanged: (sel) {
                    if (sel.isEmpty) return;
                    setState(() => _actionOverrides[key] = sel.first);
                  },
                ),
              ],
            ),
            if (action == RerouteActionType.swap && plan.candidates.isNotEmpty) ...[
              const SizedBox(height: 8),
              () {
                final srcWeight = widget.sets
                    .where((s) =>
                        s.blockId == plan.blockId &&
                        s.exerciseId == plan.exerciseId &&
                        s.isComplete == 0 &&
                        s.setType != 'warmup' &&
                        (s.weightKg ?? 0) > 0)
                    .map((s) => s.weightKg)
                    .firstOrNull;
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final cand in plan.candidates)
                      () {
                        final translated = LoadTranslationEngine.translate(
                          fromExercise: plan.exercise,
                          toExercise: cand,
                          currentWeightKg: srcWeight,
                          priorTargetWeightKg:
                              widget.priorWeightsByExercise[cand.id],
                          unit: widget.unit,
                        );
                        final showPreview =
                            translated.source != LoadTranslationSource.none ||
                                translated.badgeLabel == 'Bodyweight';
                        return ChoiceChip(
                          label: Text(
                            showPreview
                                ? '${cand.name} · ${translated.badgeLabel}'
                                : cand.name,
                          ),
                          selected: selectedRep?.id == cand.id,
                          onSelected: (_) =>
                              setState(() => _replacementOverrides[key] = cand),
                        );
                      }(),
                  ],
                );
              }(),
            ],
          ],
        ),
      ),
    );
  }
}

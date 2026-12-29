import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/db/app_database.dart';
import '../../../engine/food_staples_engine.dart';
import '../../../engine/quick_log_parser.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/ai_providers.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/nutrition_providers.dart';
import '../../../providers/saved_foods_provider.dart';
import '../../../providers/session_providers.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/ai/ai_models.dart';

enum QuickLogMode { workout, meal }

const _uuid = Uuid();
const List<String> _mealSlots = ['breakfast', 'lunch', 'dinner', 'snack'];

Future<void> showQuickLogSheet(
  BuildContext context, {
  QuickLogMode initialMode = QuickLogMode.workout,
  String? targetDateIso,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: _QuickLogSheet(
        initialMode: initialMode,
        targetDateIso: targetDateIso ?? formatIsoDate(DateTime.now()),
      ),
    ),
  );
}

class _QuickLogSheet extends ConsumerStatefulWidget {
  const _QuickLogSheet({
    required this.initialMode,
    required this.targetDateIso,
  });

  final QuickLogMode initialMode;
  final String targetDateIso;

  @override
  ConsumerState<_QuickLogSheet> createState() => _QuickLogSheetState();
}

class _QuickLogSheetState extends ConsumerState<_QuickLogSheet> {
  late QuickLogMode _mode;
  final _textCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  bool _parsing = false;
  bool _saving = false;
  QuickLogWorkoutDraft? _workoutDraft;
  QuickLogMealDraft? _mealDraft;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _parse({bool forceAi = false}) async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _parsing = true;
      _statusMessage = null;
    });

    final config = ref.read(byokAiConfigProvider);
    final service = ref.read(aiQuickLogServiceProvider);

    try {
      if (_mode == QuickLogMode.workout) {
        final catalog = ref.read(mergedExerciseCatalogProvider);
        final unit = ref.read(appPreferencesProvider).weightUnit;
        final draft = await service.parseWorkout(
          input: text,
          catalog: catalog,
          config: config,
          defaultUnit: unit,
          forceAi: forceAi,
        );
        if (!mounted) return;
        setState(() {
          _workoutDraft = draft;
          _mealDraft = null;
          _titleCtrl.text = draft.suggestedTitle;
          _statusMessage = draft.blocks.isEmpty
              ? 'No matching exercises found. Try "bench 3x8 @ 185lb".'
              : null;
        });
      } else {
        final savedFoods = ref.read(savedFoodsProvider);
        final staples =
            ref.read(foodStaplesCatalogProvider).valueOrNull ??
                const <FoodStapleItem>[];
        final draft = await service.parseMeal(
          input: text,
          savedFoods: savedFoods,
          staples: staples,
          config: config,
          forceAi: forceAi,
        );
        if (!mounted) return;
        setState(() {
          _mealDraft = draft;
          _workoutDraft = null;
          _statusMessage = draft.items.isEmpty
              ? 'No food matches found. Add a Saved Food or try "2 eggs + 200g chicken".'
              : null;
        });
      }
    } finally {
      if (mounted) setState(() => _parsing = false);
    }
  }

  Future<void> _saveWorkout() async {
    final draft = _workoutDraft;
    if (draft == null || draft.blocks.isEmpty || _saving) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repo = ref.read(dataRepositoryProvider);
      final prefs = ref.read(appPreferencesProvider);
      final activeProfileId = ref.read(activeEquipmentProfileIdProvider);
      final sessId = 'sess_${_uuid.v4().substring(0, 8)}';
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final title = _titleCtrl.text.trim().isNotEmpty
          ? _titleCtrl.text.trim()
          : draft.suggestedTitle;

      await repo.upsertSession(
        WorkoutSessionsCompanion.insert(
          id: sessId,
          date: widget.targetDateIso,
          startedAt: Value(nowIso),
          completedAt: Value(nowIso),
          title: title,
          source: const Value('quick_log'),
          status: const Value('completed'),
          equipmentProfileId: Value(activeProfileId),
        ),
      );

      final blockRows = <WorkoutBlocksCompanion>[];
      final setRows = <LoggedSetsCompanion>[];
      var setOrd = 0;
      for (var bIdx = 0; bIdx < draft.blocks.length; bIdx++) {
        final blk = draft.blocks[bIdx];
        final blkId = 'blk_${_uuid.v4().substring(0, 8)}';
        blockRows.add(
          WorkoutBlocksCompanion.insert(
            id: blkId,
            sessionId: sessId,
            orderIndex: bIdx,
            blockType: const Value('straight'),
            title: Value(blk.exerciseName),
          ),
        );
        for (final s in blk.sets) {
          setRows.add(
            LoggedSetsCompanion.insert(
              id: 'set_${_uuid.v4().substring(0, 8)}',
              sessionId: sessId,
              blockId: blkId,
              exerciseId: blk.exerciseId,
              orderIndex: setOrd++,
              weightKg: Value(s.weightKg),
              reps: Value(s.reps),
              durationSec: Value(s.durationSec),
              rir: Value(s.rir ?? prefs.defaultRir),
              restSec: Value(prefs.defaultRestSec),
              isComplete: const Value(1),
              completedAt: Value(nowIso),
            ),
          );
        }
      }
      if (blockRows.isNotEmpty) await repo.upsertBlocks(blockRows);
      if (setRows.isNotEmpty) await repo.upsertSets(setRows);

      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Quick-logged "$title" (${setRows.length} set${setRows.length == 1 ? '' : 's'}).',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveMeals() async {
    final draft = _mealDraft;
    if (draft == null || draft.items.isEmpty || _saving) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repo = ref.read(dataRepositoryProvider);
      final savedNotifier = ref.read(savedFoodsProvider.notifier);

      for (final item in draft.items) {
        await repo.upsertMeal(
          MealLogsCompanion.insert(
            id: 'meal_${_uuid.v4().substring(0, 8)}',
            date: widget.targetDateIso,
            name: item.name,
            mealSlot: Value(draft.mealSlot),
            calories: Value(item.calories),
            proteinG: Value(item.proteinG),
            carbsG: Value(item.carbsG),
            fatG: Value(item.fatG),
          ),
        );
        if (item.saveAsCustomFood) {
          await savedNotifier.addFood(
            name: item.name,
            servingLabel: item.servingLabel,
            calories: item.calories,
            proteinG: item.proteinG,
            carbsG: item.carbsG,
            fatG: item.fatG,
            defaultSlot: draft.mealSlot,
          );
        }
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Logged ${draft.items.length} item${draft.items.length == 1 ? '' : 's'} to ${draft.mealSlot}.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(byokAiConfigProvider);
    final unit = ref.watch(appPreferencesProvider.select((p) => p.weightUnit));
    final hasAi = config.provider != AiProviderKind.none;
    final scheme = Theme.of(context).colorScheme;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt_outlined, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Quick Log (${widget.targetDateIso})',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (_workoutDraft != null || _mealDraft != null)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        ((_workoutDraft?.aiAssisted ?? false) ||
                                (_mealDraft?.aiAssisted ?? false))
                            ? 'AI-Assisted'
                            : 'Offline',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              SegmentedButton<QuickLogMode>(
                segments: const [
                  ButtonSegment(
                    value: QuickLogMode.workout,
                    icon: Icon(Icons.fitness_center, size: 16),
                    label: Text('Workout'),
                  ),
                  ButtonSegment(
                    value: QuickLogMode.meal,
                    icon: Icon(Icons.restaurant, size: 16),
                    label: Text('Meal'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() {
                  _mode = s.first;
                  _workoutDraft = null;
                  _mealDraft = null;
                  _statusMessage = null;
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _textCtrl,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: _mode == QuickLogMode.workout
                      ? 'e.g. bench press 3x8 @ 185lb rir 2\nrdl 135x10, 155x8'
                      : 'e.g. breakfast: 2 eggs + 1.5 scoops my whey + 100g oats',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    icon: _parsing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_fix_high, size: 18),
                    label: const Text('Parse'),
                    onPressed: _parsing ? null : () => _parse(),
                  ),
                  if (hasAi)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                      label: const Text('Parse with AI'),
                      onPressed: _parsing ? null : () => _parse(forceAi: true),
                    ),
                ],
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusMessage!,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
              if (_workoutDraft != null && _workoutDraft!.blocks.isNotEmpty) ...[
                const Divider(height: 24),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Session Title',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                for (var bIdx = 0; bIdx < _workoutDraft!.blocks.length; bIdx++)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _workoutDraft!.blocks[bIdx].exerciseName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove exercise',
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => setState(() {
                                  final next = List<ParsedExerciseBlock>.from(
                                    _workoutDraft!.blocks,
                                  )..removeAt(bIdx);
                                  _workoutDraft = QuickLogWorkoutDraft(
                                    suggestedTitle: _workoutDraft!.suggestedTitle,
                                    blocks: next,
                                    confidence: _workoutDraft!.confidence,
                                    unmatchedClauses:
                                        _workoutDraft!.unmatchedClauses,
                                    aiAssisted: _workoutDraft!.aiAssisted,
                                  );
                                }),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final s in _workoutDraft!.blocks[bIdx].sets)
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    s.durationSec != null
                                        ? '${s.durationSec}s'
                                        : '${s.weightKg != null ? '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(s.weightKg, unit))} $unit × ' : ''}${s.reps ?? 0} reps${s.rir != null ? ' @ RIR ${WorkoutLogic.formatNum(s.rir)}' : ''}',
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_workoutDraft!.unmatchedClauses.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Unmatched: ${_workoutDraft!.unmatchedClauses.join(', ')}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: scheme.error),
                    ),
                  ),
                FilledButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('Save to Log'),
                  onPressed: _saving ? null : _saveWorkout,
                ),
              ],
              if (_mealDraft != null && _mealDraft!.items.isNotEmpty) ...[
                const Divider(height: 24),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final slot in _mealSlots)
                      ChoiceChip(
                        label: Text('${slot[0].toUpperCase()}${slot.substring(1)}'),
                        selected: _mealDraft!.mealSlot == slot,
                        onSelected: (_) => setState(() {
                          _mealDraft = QuickLogMealDraft(
                            mealSlot: slot,
                            items: _mealDraft!.items,
                            confidence: _mealDraft!.confidence,
                            unmatchedClauses: _mealDraft!.unmatchedClauses,
                            aiAssisted: _mealDraft!.aiAssisted,
                          );
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _mealDraft!.items.length; i++)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_mealDraft!.items[i].name} (${_mealDraft!.items[i].servingLabel})',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                              _SourceBadge(source: _mealDraft!.items[i].source),
                              IconButton(
                                tooltip: 'Remove item',
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => setState(() {
                                  final next = List<ParsedMealItem>.from(
                                    _mealDraft!.items,
                                  )..removeAt(i);
                                  _mealDraft = QuickLogMealDraft(
                                    mealSlot: _mealDraft!.mealSlot,
                                    items: next,
                                    confidence: _mealDraft!.confidence,
                                    unmatchedClauses:
                                        _mealDraft!.unmatchedClauses,
                                    aiAssisted: _mealDraft!.aiAssisted,
                                  );
                                }),
                              ),
                            ],
                          ),
                          Text(
                            '${_mealDraft!.items[i].calories} kcal · ${_mealDraft!.items[i].proteinG}g P / ${_mealDraft!.items[i].carbsG}g C / ${_mealDraft!.items[i].fatG}g F',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (_mealDraft!.items[i].source ==
                              ParsedMealSource.aiEstimate)
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Also save to Custom Foods'),
                              value: _mealDraft!.items[i].saveAsCustomFood,
                              onChanged: (v) => setState(() {
                                final next = List<ParsedMealItem>.from(
                                  _mealDraft!.items,
                                );
                                next[i] = next[i]
                                    .copyWith(saveAsCustomFood: v ?? false);
                                _mealDraft = QuickLogMealDraft(
                                  mealSlot: _mealDraft!.mealSlot,
                                  items: next,
                                  confidence: _mealDraft!.confidence,
                                  unmatchedClauses:
                                      _mealDraft!.unmatchedClauses,
                                  aiAssisted: _mealDraft!.aiAssisted,
                                );
                              }),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (_mealDraft!.unmatchedClauses.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Unmatched: ${_mealDraft!.unmatchedClauses.join(', ')}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: scheme.error),
                    ),
                  ),
                FilledButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('Log Meal(s)'),
                  onPressed: _saving ? null : _saveMeals,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source});
  final ParsedMealSource source;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (source) {
      ParsedMealSource.savedFood => ('Saved Food', const Color(0xFF3FB950)),
      ParsedMealSource.staple => ('Staple', const Color(0xFF58A6FF)),
      ParsedMealSource.aiEstimate => ('AI est.', const Color(0xFFF0B429)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../data/assets/exercise_def.dart';
import '../../data/db/app_database.dart';
import '../../providers/app_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../widgets/logger/add_exercise_sheet.dart';

const _uuid = Uuid();

class TemplatesScreen extends ConsumerWidget {
  const TemplatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templatesAsync = ref.watch(templatesProvider);
    final exercises = ref.watch(exercisesProvider).valueOrNull ?? const <String, ExerciseDef>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Saved Templates')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New Template'),
        onPressed: () => _openTemplateEditorSheet(context, ref, exercises),
      ),
      body: templatesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (templates) {
          if (templates.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No saved templates yet. Tap "+ New Template" or save one from any logged workout.'),
              ),
            );
          }
          final isWide = MediaQuery.sizeOf(context).width >= 840;

          Widget buildTemplateCard(WorkoutTemplate t) {
            final exIds = (jsonDecode(t.exerciseIdsJson) as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .toList();
            return Card(
              child: ListTile(
                onTap: () => _openTemplateEditorSheet(
                  context,
                  ref,
                  exercises,
                  existing: t,
                  initialExerciseIds: exIds,
                ),
                title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  t.summary.isNotEmpty ? t.summary : '${exIds.length} exercises',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.tonal(
                      onPressed: () => _startFromTemplate(context, ref, t, exIds, exercises),
                      child: const Text('Start'),
                    ),
                    IconButton(
                      tooltip: 'Edit Template',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _openTemplateEditorSheet(
                        context,
                        ref,
                        exercises,
                        existing: t,
                        initialExerciseIds: exIds,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete Template',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final repo = ref.read(dataRepositoryProvider);
                        final messenger = ScaffoldMessenger.of(context);
                        await repo.deleteTemplate(t.id);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Deleted "${t.name}"'),
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: () => repo.upsertTemplate(t.toCompanion(false)),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          }

          if (!isWide) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 84),
              itemCount: templates.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => buildTemplateCard(templates[i]),
            );
          }

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1160),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
                children: [
                  for (var i = 0; i < templates.length; i += 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: buildTemplateCard(templates[i])),
                          const SizedBox(width: 12),
                          Expanded(
                            child: i + 1 < templates.length
                                ? buildTemplateCard(templates[i + 1])
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _startFromTemplate(
    BuildContext context,
    WidgetRef ref,
    WorkoutTemplate t,
    List<String> exIds,
    Map<String, ExerciseDef> exercises,
  ) async {
    final repo = ref.read(dataRepositoryProvider);
    final prefs = ref.read(appPreferencesProvider);
    final sessId = 'sess_${_uuid.v4().substring(0, 8)}';
    await repo.upsertSession(
      WorkoutSessionsCompanion.insert(
        id: sessId,
        date: formatIsoDate(DateTime.now()),
        startedAt: Value(DateTime.now().toUtc().toIso8601String()),
        title: t.name,
        source: const Value('template'),
        status: const Value('in_progress'),
        templateId: Value(t.id),
      ),
    );
    final blocks = <WorkoutBlocksCompanion>[];
    final sets = <LoggedSetsCompanion>[];
    var setOrd = 0;
    for (var i = 0; i < exIds.length; i++) {
      final exId = exIds[i];
      final ex = exercises[exId];
      final blkId = 'blk_${_uuid.v4().substring(0, 8)}';
      blocks.add(
        WorkoutBlocksCompanion.insert(
          id: blkId,
          sessionId: sessId,
          orderIndex: i,
          blockType: const Value('straight'),
          title: Value(ex?.name ?? exId),
        ),
      );
      for (var r = 0; r < 3; r++) {
        sets.add(
          LoggedSetsCompanion.insert(
            id: 'set_${_uuid.v4().substring(0, 8)}',
            sessionId: sessId,
            blockId: blkId,
            exerciseId: exId,
            orderIndex: setOrd++,
            reps: Value(ex?.repLow ?? 10),
            rir: Value(prefs.defaultRir),
            restSec: Value(ex?.restSeconds ?? prefs.defaultRestSec),
          ),
        );
      }
    }
    if (blocks.isNotEmpty) await repo.upsertBlocks(blocks);
    if (sets.isNotEmpty) await repo.upsertSets(sets);
    if (context.mounted) context.push('/session/$sessId');
  }

  Future<void> _openTemplateEditorSheet(
    BuildContext context,
    WidgetRef ref,
    Map<String, ExerciseDef> exercises, {
    WorkoutTemplate? existing,
    List<String> initialExerciseIds = const [],
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final pickedIds = List<String>.from(initialExerciseIds);
    final isEdit = existing != null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.82,
          ),
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 8,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isEdit ? 'Edit Template' : 'New Template',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Template Name',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                if (pickedIds.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No exercises yet. Tap "+ Add Exercise" below.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: pickedIds.length,
                      itemBuilder: (_, idx) {
                        final id = pickedIds[idx];
                        final label = exercises[id]?.name ?? id;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Text('${idx + 1}.'),
                          title: Text(label),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.arrow_upward, size: 18),
                                onPressed: idx == 0
                                    ? null
                                    : () => setState(() {
                                          final item = pickedIds.removeAt(idx);
                                          pickedIds.insert(idx - 1, item);
                                        }),
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_downward, size: 18),
                                onPressed: idx == pickedIds.length - 1
                                    ? null
                                    : () => setState(() {
                                          final item = pickedIds.removeAt(idx);
                                          pickedIds.insert(idx + 1, item);
                                        }),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => setState(() => pickedIds.removeAt(idx)),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Add Exercise'),
                  onPressed: () async {
                    final ex = await showAddExerciseSheet(ctx, catalog: exercises.values);
                    if (ex != null) setState(() => pickedIds.add(ex.exercise.id));
                  },
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    await ref.read(dataRepositoryProvider).upsertTemplate(
                          WorkoutTemplatesCompanion(
                            id: Value(existing?.id ?? 'tpl_${_uuid.v4().substring(0, 8)}'),
                            name: Value(name),
                            summary: Value('${pickedIds.length} exercises'),
                            exerciseIdsJson: Value(jsonEncode(pickedIds)),
                            rawTemplateJson: Value(existing?.rawTemplateJson),
                          ),
                        );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: Text(isEdit ? 'Save Changes' : 'Save Template'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

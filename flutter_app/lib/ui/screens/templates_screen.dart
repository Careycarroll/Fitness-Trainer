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
        onPressed: () => _createTemplateSheet(context, ref, exercises),
      ),
      body: templatesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (templates) {
          if (templates.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No saved templates yet. Tap "+ New Template" to create one.'),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: templates.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final t = templates[i];
              final exIds = (jsonDecode(t.exerciseIdsJson) as List<dynamic>? ?? const [])
                  .map((e) => e.toString())
                  .toList();
              return Card(
                child: ListTile(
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
            },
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

  Future<void> _createTemplateSheet(
    BuildContext context,
    WidgetRef ref,
    Map<String, ExerciseDef> exercises,
  ) async {
    final nameCtrl = TextEditingController();
    final picked = <ExerciseDef>[];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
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
                'New Template',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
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
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final ex in picked)
                    InputChip(
                      label: Text(ex.name),
                      onDeleted: () => setState(() => picked.remove(ex)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add Exercise'),
                onPressed: () async {
                  final ex = await showAddExerciseSheet(ctx, catalog: exercises.values);
                  if (ex != null) setState(() => picked.add(ex));
                },
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) return;
                  await ref.read(dataRepositoryProvider).upsertTemplate(
                        WorkoutTemplatesCompanion.insert(
                          id: 'tpl_${_uuid.v4().substring(0, 8)}',
                          name: name,
                          summary: Value('${picked.length} exercises'),
                          exerciseIdsJson: Value(
                            jsonEncode(picked.map((e) => e.id).toList()),
                          ),
                        ),
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('Save Template'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

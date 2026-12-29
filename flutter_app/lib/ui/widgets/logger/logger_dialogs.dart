import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/logger_controller.dart';
import 'exercise_history_tab.dart';
import 'exercise_info_tab.dart';

Future<void> showSaveAsTemplateDialog(
  BuildContext context,
  WidgetRef ref,
  WorkoutSession? session,
  List<LoggedSet> sets,
) async {
  final exIds = <String>[];
  for (final s in sets) {
    if (!exIds.contains(s.exerciseId)) exIds.add(s.exerciseId);
  }
  final tc = TextEditingController(text: session?.title ?? 'My Template');
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Save as Template'),
      content: TextField(
        controller: tc,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Template Name',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(tc.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (name == null || name.isEmpty) return;
  await ref.read(dataRepositoryProvider).upsertTemplate(
        WorkoutTemplatesCompanion(
          id: Value('tpl_${DateTime.now().millisecondsSinceEpoch}'),
          name: Value(name),
          summary: Value('${exIds.length} exercises'),
          exerciseIdsJson: Value(jsonEncode(exIds)),
        ),
      );
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved template "$name"')),
    );
  }
}

Future<void> showExerciseHistoryInfoSheet(
  BuildContext context, {
  required LoggerController ctrl,
  required String sessionId,
  required String blockId,
  required ExerciseDef ex,
  required String unit,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.72,
      child: DefaultTabController(
        length: 2,
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'History'),
                Tab(text: 'Info & Form'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  ExerciseHistoryTab(
                    exerciseId: ex.id,
                    excludeSessionId: sessionId,
                    unit: unit,
                    onCopyLastSession: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final copied = await ctrl.copyLastSession(blockId, ex.id);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            copied > 0
                                ? 'Copied $copied set(s) from last session.'
                                : 'No prior session found.',
                          ),
                        ),
                      );
                    },
                  ),
                  ExerciseInfoTab(exercise: ex),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showSetNoteDialog(
  BuildContext context,
  LoggerController ctrl,
  LoggedSet set,
) async {
  final tc = TextEditingController(text: set.notes ?? '');
  final next = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Set Note'),
      content: TextField(
        controller: tc,
        autofocus: true,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Tempo, cues, pain, grip…',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(tc.text), child: const Text('Save')),
      ],
    ),
  );
  if (next != null) {
    await ctrl.updateSetNotes(set, next.trim().isEmpty ? null : next.trim());
  }
}

Future<void> showSessionMetaDialog(
  BuildContext context,
  LoggerController ctrl,
  WorkoutSession? session,
  String? activeGymName,
) async {
  final locCtrl = TextEditingController(text: session?.location ?? activeGymName ?? '');
  final notesCtrl = TextEditingController(text: session?.notes ?? '');
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Workout Details'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: locCtrl,
            decoration: const InputDecoration(
              labelText: 'Location / Gym',
              prefixIcon: Icon(Icons.location_on_outlined),
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: notesCtrl,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Workout Notes',
              hintText: 'Energy, sleep, tweaks, PRs…',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save')),
      ],
    ),
  );
  if (saved == true) {
    await ctrl.updateSessionMeta(
      location: locCtrl.text.trim(),
      notes: notesCtrl.text.trim(),
    );
  }
}

Future<void> showRenameWorkoutDialog(
  BuildContext context,
  LoggerController ctrl,
  String current,
) async {
  final tc = TextEditingController(text: current);
  final next = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Rename Workout'),
      content: TextField(controller: tc, autofocus: true),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(tc.text), child: const Text('Save')),
      ],
    ),
  );
  if (next != null) await ctrl.renameSession(next);
}

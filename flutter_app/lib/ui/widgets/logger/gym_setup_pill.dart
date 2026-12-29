import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../providers/app_providers.dart';

/// Opens a compact dialog to add, edit, or clear the per-gym machine pin/seat
/// setup note for [exerciseId] under the currently active [EquipmentProfile].
Future<void> showGymSetupNoteDialog(
  BuildContext context,
  WidgetRef ref, {
  required String exerciseId,
  required String exerciseName,
}) async {
  final profileId = ref.read(activeEquipmentProfileIdProvider);
  if (profileId == null) return;

  final profiles = ref.read(equipmentProfilesProvider).valueOrNull ?? const [];
  final activeGymName = profiles
          .where((p) => p.id == profileId)
          .firstOrNull
          ?.name ??
      'Active Gym';
  final currentNote =
      ref.read(activeGymSetupNotesProvider).valueOrNull?[exerciseId] ?? '';

  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => _GymSetupNoteDialog(
      exerciseName: exerciseName,
      activeGymName: activeGymName,
      initialNote: currentNote,
    ),
  );
  if (result == null) return;

  final repo = ref.read(dataRepositoryProvider);
  final trimmed = result.trim();
  if (trimmed.isEmpty) {
    await repo.deleteExerciseGymSetup(exerciseId, profileId);
  } else {
    await repo.upsertExerciseGymSetup(
      ExerciseGymSetupsCompanion.insert(
        exerciseId: exerciseId,
        equipmentProfileId: profileId,
        setupNote: trimmed,
      ),
    );
  }
}

class _GymSetupNoteDialog extends StatefulWidget {
  const _GymSetupNoteDialog({
    required this.exerciseName,
    required this.activeGymName,
    required this.initialNote,
  });

  final String exerciseName;
  final String activeGymName;
  final String initialNote;

  @override
  State<_GymSetupNoteDialog> createState() => _GymSetupNoteDialogState();
}

class _GymSetupNoteDialogState extends State<_GymSetupNoteDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasExisting = widget.initialNote.trim().isNotEmpty;

    return AlertDialog(
      title: const Text('Gym Setup Note'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.exerciseName} · ${widget.activeGymName}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              hintText: 'e.g. Seat 4 · Pin 3 · Handle mid',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onSubmitted: (val) => Navigator.of(context).pop(val),
          ),
        ],
      ),
      actions: [
        if (hasExisting)
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: Text(
              'Clear',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// Subtle 1-line tappable setup note pill for the active gym profile.
/// Collapses to [SizedBox.shrink] when no note is saved for [exerciseId].
class GymSetupNotePill extends ConsumerWidget {
  const GymSetupNotePill({
    super.key,
    required this.exerciseId,
    required this.exerciseName,
    this.padding = EdgeInsets.zero,
  });

  final String exerciseId;
  final String exerciseName;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(activeGymSetupNotesProvider).valueOrNull;
    final note = notes?[exerciseId]?.trim();
    if (note == null || note.isEmpty) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: padding,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Material(
          color: scheme.secondaryContainer.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => showGymSetupNoteDialog(
              context,
              ref,
              exerciseId: exerciseId,
              exerciseName: exerciseName,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.tune,
                    size: 14,
                    color: scheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

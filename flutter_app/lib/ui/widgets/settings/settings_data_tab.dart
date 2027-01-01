import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/backup_payload.dart';
import '../../../engine/session_export_engine.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/auto_backup_provider.dart';
import '../../../providers/export_helpers.dart';
import '../../../providers/security_providers.dart';
import '../../../providers/session_providers.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/sync_provider.dart';
import '../../../services/diagnostic_log_service.dart';
import 'package:go_router/go_router.dart';

import '../guide/guide_glossary_sheet.dart';
import 'settings_category.dart';
import 'setup_checklist_card.dart';
import 'trash_archive_sheet.dart';

class SettingsDataSection extends ConsumerWidget {
  const SettingsDataSection({
    super.key,
    this.highlightedSectionId,
    this.sectionKeys,
    this.onNavigateToSection,
  });

  final String? highlightedSectionId;
  final Map<String, GlobalKey>? sectionKeys;
  final SetupNavigateCallback? onNavigateToSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Privacy & Security'),
        SettingsHighlightWrapper(
          sectionId: 'security_lock',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: const _SecurityLockCard(),
        ),
        const SizedBox(height: 16),
        const _SectionTitle('Cross-Device Folder Sync'),
        SettingsHighlightWrapper(
          sectionId: 'folder_sync',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: const _FolderSyncCard(),
        ),
        const SizedBox(height: 16),
        const _SectionTitle('Backup & Auto-Backup'),
        SettingsHighlightWrapper(
          sectionId: 'backup_auto',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: Consumer(
            builder: (context, ref, _) {
              final ab = ref.watch(autoBackupProvider);
              final abNotifier = ref.read(autoBackupProvider.notifier);
              return Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Auto-Backup after Workouts'),
                        subtitle: Text(
                          ab.folderUri == null
                              ? 'Choose a folder to enable'
                              : (ab.folderLabel ?? 'Selected folder'),
                        ),
                        value: ab.enabled && ab.folderUri != null,
                        onChanged: abNotifier.setEnabled,
                      ),
                      Row(
                        children: [
                          const Icon(Icons.folder_outlined, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ab.folderUri == null
                                  ? 'No folder selected'
                                  : (ab.folderLabel ?? 'Selected folder'),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: abNotifier.pickFolder,
                            child: Text(ab.folderUri == null ? 'Choose' : 'Change'),
                          ),
                          if (ab.folderUri != null)
                            TextButton(
                              onPressed: ab.isRunning ? null : abNotifier.clearFolder,
                              child: const Text('Disconnect'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final opt in const [(7, '7d'), (14, '14d'), (30, '30d'), (0, 'All')])
                            ChoiceChip(
                              label: Text(opt.$2),
                              selected: ab.retentionCount == opt.$1,
                              onSelected: (_) => abNotifier.setRetentionCount(opt.$1),
                            ),
                        ],
                      ),
                      if (ab.lastRunAt != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Last auto-backup: ${ab.lastRunAt}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (ab.lastError != null && ab.lastError!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Error: ${ab.lastError}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.error,
                              ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      FilledButton.tonalIcon(
                        icon: ab.isRunning
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.backup_outlined),
                        label: const Text('Back Up Now'),
                        onPressed: ab.folderUri == null || ab.isRunning
                            ? null
                            : () => abNotifier.runBackup(force: true),
                      ),
                      const Divider(height: 20),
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
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        const _SectionTitle('Export Training Data'),
        SettingsHighlightWrapper(
          sectionId: 'export_data',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: const _ExportDataCard(),
        ),
        const SizedBox(height: 16),
        const _SectionTitle('Recovery & Reference'),
        SettingsHighlightWrapper(
          sectionId: 'recovery_trash',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: Consumer(
            builder: (context, ref, _) {
              final count =
                  ref.watch(deletedSessionsProvider).valueOrNull?.length ?? 0;
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Recently Deleted (30-Day Trash)'),
                  subtitle: Text(
                    count == 0
                        ? 'No deleted workouts'
                        : '$count workout${count == 1 ? '' : 's'} · tap to restore or purge',
                  ),
                  trailing: count > 0
                      ? Badge(
                          label: Text('$count'),
                          child: const Icon(Icons.chevron_right),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: () => showTrashArchiveSheet(context),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        SettingsHighlightWrapper(
          sectionId: 'setup_checklist',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.checklist_rtl),
              title: const Text('Setup Guide & Checklist'),
              subtitle: const Text(
                'Step-by-step guide to configure gyms, reminders, 1RMs & backups',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showSetupChecklistSheet(
                context,
                onNavigateToSection: (category, sectionId) {
                  if (onNavigateToSection != null) {
                    onNavigateToSection!(category, sectionId);
                    return;
                  }
                  final base = category.isProfileCategory ? '/profile' : '/settings';
                  GoRouter.maybeOf(context)?.go(
                    '$base?section=${category.queryValue}&highlight=$sectionId',
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SettingsHighlightWrapper(
          sectionId: 'guide_reference',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Training Guide & Glossary'),
              subtitle: const Text('RIR, e1RM, MV/MEV/MAV/MRV, patterns, WODs & sync'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showGuideGlossarySheet(context),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SettingsHighlightWrapper(
          sectionId: 'diagnostics_log',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: const _DiagnosticsLogCard(),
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
        fileName: 'fitness_trainer_backup_v3.json',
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
      if (!context.mounted) return;
      final mode = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore Backup'),
          content: Text(
            'Found ${payload.sessions.length} sessions, '
            '${payload.sets.length} sets, '
            '${payload.templates.length} templates, '
            '${payload.customExercises.length} custom exercises, '
            '${payload.meals.length} meals.\n\n'
            'Choose how to restore:',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error,
              ),
              onPressed: () => Navigator.of(ctx).pop('replace'),
              child: const Text('Replace All Data'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('merge'),
              child: const Text('Merge'),
            ),
          ],
        ),
      );
      if (mode == null) return;
      final repo = ref.read(dataRepositoryProvider);
      if (mode == 'merge') {
        await repo.mergeSnapshot(payload);
      } else {
        await repo.importSnapshot(payload);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${mode == 'merge' ? 'Merged' : 'Restored'} ${payload.sessions.length} sessions, '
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

class _FolderSyncCard extends ConsumerWidget {
  const _FolderSyncCard();

  Future<void> _pickAndRestoreCheckpoint(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(syncProvider.notifier);
    final checkpoints = await notifier.listCheckpoints();
    if (!context.mounted) return;
    if (checkpoints.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pre-sync checkpoints available yet.')),
      );
      return;
    }

    final selected = await showDialog<File>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Pre-Sync Checkpoint'),
        content: SizedBox(
          width: 420,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: checkpoints.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final f = checkpoints[i];
              final name = f.uri.pathSegments.last;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.history),
                title: Text(name, style: const TextStyle(fontSize: 13)),
                onTap: () => Navigator.of(ctx).pop(f),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (selected == null) return;
    await notifier.restoreCheckpoint(selected);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Restored local database from checkpoint.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncProvider);
    final notifier = ref.read(syncProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Auto-Sync Shared Folder'),
              subtitle: Text(
                sync.folderLabel ?? 'Choose a shared folder (Syncthing, Drive, iCloud, OneDrive)',
              ),
              value: sync.enabled,
              onChanged: notifier.setSyncEnabled,
            ),
            if (sync.lastSummary != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${sync.lastSummary}${sync.lastSyncAt != null ? ' · ${sync.lastSyncAt!.substring(0, 16).replaceFirst('T', ' ')}' : ''}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
            if (sync.lastError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Error: ${sync.lastError}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                      ),
                ),
              ),
            Text(
              'Zero-conflict per-device file sync${sync.deviceId != null ? ' (${sync.deviceId})' : ''}. Saves a local safety checkpoint before every merge.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.folder_open, size: 18),
                  label: Text(sync.folderUri == null ? 'Choose Folder' : 'Change Folder'),
                  onPressed: sync.isSyncing ? null : notifier.pickSyncFolder,
                ),
                FilledButton.tonalIcon(
                  icon: sync.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync, size: 18),
                  label: const Text('Sync Now'),
                  onPressed: sync.folderUri == null || sync.isSyncing
                      ? null
                      : notifier.syncNow,
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.history, size: 18),
                  label: const Text('Checkpoints'),
                  onPressed: () => _pickAndRestoreCheckpoint(context, ref),
                ),
                if (sync.folderUri != null)
                  TextButton(
                    onPressed: sync.isSyncing ? null : notifier.clearSyncFolder,
                    child: const Text('Disconnect'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DiagnosticsLogCard extends StatefulWidget {
  const _DiagnosticsLogCard();

  @override
  State<_DiagnosticsLogCard> createState() => _DiagnosticsLogCardState();
}

class _DiagnosticsLogCardState extends State<_DiagnosticsLogCard> {
  List<String> _entries = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final entries = await DiagnosticLogService.instance.readEntries();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  String _subtitle() {
    if (_loading) return 'Loading diagnostic log...';
    if (_entries.isEmpty) return '0 entries recorded';
    final last = _entries.last;
    final closeBracket = last.indexOf(']');
    final lastTs = closeBracket > 1 ? last.substring(1, closeBracket) : '';
    return lastTs.isNotEmpty
        ? '${_entries.length} entries · last $lastTs'
        : '${_entries.length} entries recorded';
  }

  Future<void> _viewLog(BuildContext context) async {
    final text = await DiagnosticLogService.instance.exportText();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Diagnostic Log'),
        content: SizedBox(
          width: 640,
          height: 360,
          child: SingleChildScrollView(
            child: SelectableText(
              text,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _copyLog(BuildContext context) async {
    final text = await DiagnosticLogService.instance.exportText();
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Diagnostic log copied to clipboard.')),
    );
  }

  Future<void> _exportLog(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final text = await DiagnosticLogService.instance.exportText();
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Diagnostic Log',
        fileName: 'fitness_trainer_diagnostics.txt',
        type: FileType.custom,
        allowedExtensions: ['txt'],
      );
      if (path == null) return;
      await File(path).writeAsString(text);
      messenger.showSnackBar(
        const SnackBar(content: Text('Diagnostic log exported.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Future<void> _clearLog(BuildContext context) async {
    await DiagnosticLogService.instance.clear();
    await _refresh();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Diagnostic log cleared.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _subtitle(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.article_outlined, size: 18),
                  label: const Text('View Log'),
                  onPressed: () => _viewLog(context),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copy'),
                  onPressed: () => _copyLog(context),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Export .txt'),
                  onPressed: () => _exportLog(context),
                ),
                TextButton.icon(
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  label: Text(
                    'Clear',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  onPressed: _entries.isEmpty ? null : () => _clearLog(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SecurityLockCard extends ConsumerWidget {
  const _SecurityLockCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supportedAsync = ref.watch(deviceSupportsLockProvider);
    final isSupported = supportedAsync.valueOrNull ?? false;
    final prefs = ref.watch(appPreferencesProvider);
    final lockState = ref.watch(appLockControllerProvider);
    final lockCtrl = ref.read(appLockControllerProvider.notifier);
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('App Lock (Biometrics / Passcode)'),
              subtitle: Text(
                supportedAsync.isLoading
                    ? 'Checking device lock screen…'
                    : isSupported
                        ? 'Require biometrics or device passcode when opening the app'
                        : 'No device lock screen configured',
              ),
              value: prefs.appLockEnabled,
              onChanged: (!isSupported && !prefs.appLockEnabled)
                  ? null
                  : (enable) async {
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = enable
                          ? await lockCtrl.enableLock()
                          : await lockCtrl.disableLock();
                      if (!ok && context.mounted) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              enable
                                  ? 'Could not enable App Lock. Verification required.'
                                  : 'Could not disable App Lock. Verification required.',
                            ),
                          ),
                        );
                      }
                    },
            ),
            if (prefs.appLockEnabled) ...[
              const SizedBox(height: 8),
              Text(
                'Re-lock after backgrounding',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Now')),
                  ButtonSegment(value: 60, label: Text('1 min')),
                  ButtonSegment(value: 300, label: Text('5 min')),
                  ButtonSegment(value: 900, label: Text('15 min')),
                ],
                selected: {
                  const [0, 60, 300, 900].contains(prefs.appLockGraceSec)
                      ? prefs.appLockGraceSec
                      : 60,
                },
                onSelectionChanged: (s) =>
                    prefsNotifier.setAppLockGraceSec(s.first),
              ),
            ],
            if (lockState.lastError != null && !lockState.isLocked) ...[
              const SizedBox(height: 8),
              Text(
                lockState.lastError!,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExportDataCard extends ConsumerStatefulWidget {
  const _ExportDataCard();

  @override
  ConsumerState<_ExportDataCard> createState() => _ExportDataCardState();
}

class _ExportDataCardState extends ConsumerState<_ExportDataCard> {
  bool _last30DaysOnly = false;
  bool _busy = false;

  ExportOptions _options() {
    final prefs = ref.read(appPreferencesProvider);
    return ExportOptions(
      weightUnit: prefs.weightUnit,
      distanceUnit: prefs.distanceUnit,
    );
  }

  String? _sinceDateIso() {
    if (!_last30DaysOnly) return null;
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    return formatIsoDate(cutoff);
  }

  Future<void> _exportCsv() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final repo = ref.read(dataRepositoryProvider);
      final catalog = ref.read(exercisesProvider).valueOrNull ?? const {};
      final sessions = await loadCompletedExportableSessions(
        repo: repo,
        catalog: catalog,
        sinceDate: _sinceDateIso(),
      );
      final csv = SessionExportEngine.toCsv(sessions, options: _options());
      final today = formatIsoDate(DateTime.now());
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Training History (CSV)',
        fileName: 'fitness-trainer-history-$today.csv',
        type: FileType.custom,
        allowedExtensions: ['csv'],
        bytes: Uint8List.fromList(utf8.encode(csv)),
      );
      if (path != null && !path.startsWith('content://')) {
        await File(path).writeAsString(csv);
      }
      if (path != null) {
        messenger.showSnackBar(
          SnackBar(content: Text('Exported ${sessions.length} completed workout(s) to CSV.')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('CSV export failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportObsidian() async {
    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export Obsidian Markdown'),
        content: const Text(
          'Export a single combined .md file or write individual dated notes into your Obsidian vault folder.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop('folder'),
            child: const Text('Vault Folder'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('single'),
            child: const Text('Single .md File'),
          ),
        ],
      ),
    );
    if (mode == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final repo = ref.read(dataRepositoryProvider);
      final catalog = ref.read(exercisesProvider).valueOrNull ?? const {};
      final sessions = await loadCompletedExportableSessions(
        repo: repo,
        catalog: catalog,
        sinceDate: _sinceDateIso(),
      );
      final opts = _options();
      final today = formatIsoDate(DateTime.now());

      if (mode == 'single') {
        final md = SessionExportEngine.toCombinedObsidianMarkdown(
          sessions,
          options: opts,
        );
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Export Obsidian Markdown',
          fileName: 'fitness-trainer-workouts-$today.md',
          type: FileType.custom,
          allowedExtensions: ['md'],
          bytes: Uint8List.fromList(utf8.encode(md)),
        );
        if (path != null && !path.startsWith('content://')) {
          await File(path).writeAsString(md);
        }
        if (path != null) {
          messenger.showSnackBar(
            SnackBar(content: Text('Exported ${sessions.length} workout(s) to Markdown.')),
          );
        }
      } else {
        final dirPath = await FilePicker.platform.getDirectoryPath(
          dialogTitle: 'Choose Obsidian Vault Folder',
        );
        if (dirPath == null) return;
        final bundle = SessionExportEngine.toObsidianBundle(
          sessions,
          options: opts,
        );
        for (final entry in bundle.entries) {
          await File('$dirPath/${entry.key}').writeAsString(entry.value);
        }
        messenger.showSnackBar(
          SnackBar(content: Text('Wrote ${bundle.length} Obsidian note(s) to folder.')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Markdown export failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All time'),
                  selected: !_last30DaysOnly,
                  onSelected: _busy ? null : (_) => setState(() => _last30DaysOnly = false),
                ),
                ChoiceChip(
                  label: const Text('Last 30 days'),
                  selected: _last30DaysOnly,
                  onSelected: _busy ? null : (_) => setState(() => _last30DaysOnly = true),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.table_chart_outlined, size: 18),
                  label: const Text('Export History (CSV)'),
                  onPressed: _busy ? null : _exportCsv,
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('Export Obsidian Markdown'),
                  onPressed: _busy ? null : _exportObsidian,
                ),
              ],
            ),
          ],
        ),
      ),
    );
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

# M21 Wave A — 30-Day Soft-Delete Archive & Safe Folder-Based Cross-Device Sync

**Milestone:** `M21`  
**Issues Covered:** `#247`, `#245`  
**Target Platform Focus:** Android (phone ↔ tablet via SAF folder) + macOS/Desktop (local folder via `dart:io`)  
**Prerequisite:** M20 Schema v3 (`updatedAt`, `deviceId`, `ON DELETE CASCADE`) complete.

---

## Goal

Give Carey safe, automatic, zero-cloud-vendor workout data protection and Phone ↔ Tablet ↔ macOS sync:

1. **`#247` — 30-Day Soft-Delete Archive (Trash Bin) for Workout Sessions:**
   - Deleting a workout session marks `status = 'deleted'` with `updatedAt = nowUtcIso` instead of immediately wiping blocks & sets.
   - All active queries exclude `status == 'deleted'` sessions.
   - Settings → Data & Backup gains a **Recently Deleted (30-Day Trash)** screen/sheet with 1-tap **Restore**, **Delete Forever**, and automatic 30-day purge on startup (recording permanent tombstones in `sync_tombstones_v1` so cross-device sync never resurrects purged workouts).
2. **`#245` — Safe Folder-Based Cross-Device Sync (Phone ↔ Tablet ↔ Desktop):**
   - Each device has a persistent `deviceId` (`sync_device_id_v1`) and writes **only its own file** (`fitness_trainer_sync_<deviceId>.json`) inside a user-selected shared folder (e.g., Syncthing, Google Drive Desktop, OneDrive, iCloud, or local folder)—eliminating cloud conflict copies.
   - Before every merge, automatically saves a local pre-merge safety checkpoint (`pre_sync_checkpoint_<ts>.json` in app support storage, keeping the last 5) with 1-tap rollback in Settings.
   - Pure-Dart `SyncMergeEngine` merges all peer device files deterministically using `updatedAt` (Last-Write-Wins, deterministic `deviceId` tiebreak) + `status == 'deleted'` / `tombstones` precedence, excluding device-local settings keys.
   - Runs automatically on app launch / resume (throttled) and after workout completion, plus manual **Sync Now** button + status summary in Settings → Data & Backup.

---

## Files to Create & Modify

### New Files
- `flutter_app/lib/engine/sync_merge_engine.dart` (pure-Dart LWW + tombstone merge engine)
- `flutter_app/lib/services/folder_sync_service.dart` (Android SAF + Desktop `dart:io` folder I/O, pre-merge local checkpointing, deviceId management)
- `flutter_app/lib/providers/sync_provider.dart` (Riverpod state for sync folder config, last sync status, `syncNow()`, checkpoint restore)
- `flutter_app/lib/ui/widgets/settings/trash_archive_sheet.dart` (30-day Recently Deleted workouts UI)
- `flutter_app/test/data/soft_delete_archive_test.dart`
- `flutter_app/test/engine/sync_merge_engine_test.dart`
- `flutter_app/test/services/folder_sync_service_test.dart`

### Modified Files
- `flutter_app/lib/data/models/backup_payload.dart` (add optional `updatedAt`, `deviceId` on session/set/metric/meal; `deviceId` & `tombstones` on `BackupPayload`; `version: 3` with backward-compatible `v2` parsing)
- `flutter_app/lib/data/repositories/data_repository.dart`
- `flutter_app/lib/data/repositories/drift_data_repository.dart`
- `flutter_app/lib/ui/screens/log_home_screen.dart` (use `softDeleteSession` + undo snackbar)
- `flutter_app/lib/ui/screens/settings_screen.dart` (add **Recently Deleted** card & **Cross-Device Folder Sync** card under Data & Backup)
- `flutter_app/lib/app.dart` (run `purgeExpiredTrash()` on startup + throttled auto-sync on startup/resume)
- `flutter_app/android/app/src/main/kotlin/com/careycarroll/fitness_trainer/MainActivity.kt` (add `listFolderFiles` and `readFolderFile` to `auto_backup` SAF MethodChannel)

---

## Step-by-Step Implementation Plan

### Step 1 — 30-Day Soft-Delete Archive (`#247`)

No Drift schema migration is required—`WorkoutSessions` already has `status` and `updatedAt` (Schema v3).

#### 1A. Repository API (`data_repository.dart` & `drift_data_repository.dart`)
1. Add to `DataRepository` & implement in `DriftDataRepository`:
   - `Stream<List<WorkoutSession>> watchDeletedSessions()` — selects `status == 'deleted'`, ordered by `updatedAt DESC`.
   - `Future<void> softDeleteSession(String sessionId)` — sets `status = 'deleted'`, `updatedAt = _nowIso()`.
   - `Future<void> restoreSession(String sessionId)` — looks up the session; restores `status = (s.completedAt != null && s.completedAt!.isNotEmpty) ? 'completed' : 'planned'` and stamps `updatedAt = _nowIso()`.
   - `Future<void> permanentlyDeleteSession(String sessionId)` — hard-deletes the session (blocks & sets cascade via FK) and records `tombstones['session:$sessionId'] = _nowIso()` in `user_settings` key `sync_tombstones_v1`.
   - `Future<int> purgeExpiredTrash({Duration retention = const Duration(days: 30), DateTime? now})` — finds all `status == 'deleted'` sessions where `updatedAt` is older than `(now ?? DateTime.now().toUtc()).subtract(retention)`, permanently deletes each (recording tombstones), and prunes tombstones older than **90 days** from `sync_tombstones_v1`. Returns count purged.
   - Keep `deleteSession(String sessionId)` as an alias to `softDeleteSession(sessionId)` (or update `log_home_screen.dart` to call `softDeleteSession` directly) so accidental hard-deletes cannot happen from UI.
   - Keep `deletePlannedSessionsFrom`, `deletePlannedSessionsByPlan`, `deleteAllPlannedSessions` recording tombstones for each removed planned session so sync propagates plan resets cleanly.
2. **Exclude `status == 'deleted'` from all active queries in `DriftDataRepository`:**
   - `watchSessionsInRange`: add `& t.status.equals('deleted').not()`
   - `watchRecentSessions`: add `query.where((t) => t.status.equals('deleted').not())` (combined with `sinceDate` when present)
   - `watchCompletedSetsWithDate`: add `& db.workoutSessions.status.equals('deleted').not()`
   - `getCompletedSetsForExercises`: add `& db.workoutSessions.status.equals('deleted').not()`
   - (`watchCompletedSessionCount`, `watchInProgressSession`, and `getPriorSetsForExercise` already filter `status == 'completed'` / `'in_progress'`, so they automatically exclude `'deleted'`.)
3. **Tombstone helper on `DriftDataRepository`:**
   - `Future<Map<String, String>> getTombstones()` / `Future<void> saveTombstones(Map<String, String> tombstones)` backed by `user_settings` key `sync_tombstones_v1` (JSON object `{"session:sess_123": "2026-12-29T18:00:00Z", ...}`).
   - Also record tombstones on `deleteMeal(id)` (`'meal:$id'`), `deleteBodyMetric(id)` (`'metric:$id'`), `deleteTemplate(id)` (`'template:$id'`), `deleteCustomExercise(id)` (`'custom_ex:$id'`), and `deleteProfile(id)` (`'profile:$id'`) so deletes across all entities sync cleanly!

#### 1B. UI Integration (`log_home_screen.dart` & `trash_archive_sheet.dart`)
1. In `log_home_screen.dart` (`_confirmDeleteSession`):
   - Update dialog copy to explain: *"Move to Recently Deleted? You can restore this workout for 30 days in Settings → Data & Backup."*
   - Call `repo.softDeleteSession(session.id)`.
   - Show a `SnackBar` with a 1-tap **Undo** action calling `repo.restoreSession(session.id)`.
2. Create `flutter_app/lib/ui/widgets/settings/trash_archive_sheet.dart`:
   - Shows all `watchDeletedSessions()` with workout title, original date, days remaining before permanent deletion (`30 - daysSinceDeleted`), **Restore** button, and **Delete Forever** (with confirmation) button, plus an **Empty Trash** action when non-empty.
3. Wire a **Recently Deleted Workouts** tile in `settings_screen.dart` (under Data & Backup) showing the live deleted count badge and opening `TrashArchiveSheet`.

---

### Step 2 — Sync Metadata in `BackupPayload` (`#245`)

In `flutter_app/lib/data/models/backup_payload.dart` & `drift_data_repository.dart`:
1. Add optional `String updatedAt = ''` and `String? deviceId` to:
   - `BackupSession`
   - `BackupSet`
   - `BackupBodyMetric`
   - `BackupMeal`
2. Add optional `String? deviceId` and `Map<String, String> tombstones = const {}` to `BackupPayload`.
3. Bump default `version` to `3` while keeping `fromJson` 100% backward-compatible with `version: 2` backups (defaulting missing `updatedAt` to `''`, `deviceId` to `null`, `tombstones` to `const {}`).
4. Update `DriftDataRepository.exportSnapshot()` to include `updatedAt`, `deviceId`, and `tombstones` (from `getTombstones()`), and update `importSnapshot()` to restore `updatedAt`, `deviceId`, and `tombstones` cleanly.
5. Add `DriftDataRepository.applyMergedPayload(BackupPayload merged)` which writes the merged snapshot in a single atomic transaction while preserving device-local settings keys (below).

---

### Step 3 — Deterministic Pure-Dart Merge Engine (`#245`)

Create `flutter_app/lib/engine/sync_merge_engine.dart`:

1. **Device-local settings exclusion list (`deviceLocalSettingKeys`):**
   Never overwrite these keys from a remote device:
   - `sync_device_id_v1`
   - `sync_folder_uri_v1`
   - `sync_folder_label_v1`
   - `sync_enabled_v1`
   - `sync_last_status_v1`
   - `auto_backup_folder_uri`
   - `auto_backup_folder_label`
   - `auto_backup_last_date`
   - `active_rest_timer_v1`
   - `active_wod_timer_v1`
   - `sync_tombstones_v1` (merged separately as union with max timestamp per key)
2. **Result model (`SyncMergeResult`):**
   - `BackupPayload merged`
   - `int sessionsAdded`, `int sessionsUpdated`, `int sessionsDeleted`
   - `int mealsMerged`, `int metricsMerged`, `int profilesMerged`, `int templatesMerged`
   - `bool localChanged` (true if local DB needs to be updated)
3. **Merge Rules (`SyncMergeEngine.merge({required BackupPayload local, required List<BackupPayload> remotes})`):**
   - **Tombstones:** Union all tombstone maps across `local` + `remotes`, keeping the latest ISO timestamp per key (`'session:<id>'`, `'meal:<id>'`, etc.).
   - **Timestamp comparison helper `_isNewer(String candidateTs, String? candidateDev, String currentTs, String? currentDev)`:**
     - Lexicographical UTC ISO-8601 comparison (`candidateTs.compareTo(currentTs)`).
     - If timestamps are equal and both non-empty, tiebreak deterministically on `(candidateDev ?? '').compareTo(currentDev ?? '') > 0`.
   - **Sessions (+ atomic blocks & sets):**
     - Index all sessions by `id` across `local` and `remotes`.
     - If `tombstones['session:$id']` exists and `tombstoneTs >= winningSession.updatedAt`, drop the session (and its blocks/sets) from `merged`.
     - Otherwise keep the winning `BackupSession` (including `status == 'deleted'` if that's the newest state!) and take **all `BackupBlock` and `BackupSet` rows belonging to that `sessionId` from the winning payload** (prevents orphaned blocks or half-merged sets across devices).
   - **Meals (`BackupMeal`), BodyMetrics (`BackupBodyMetric`), Profiles (`BackupProfile`), ExerciseGymSetups (`exerciseId::equipmentProfileId`):**
     - Merge per-ID using `updatedAt` LWW, respecting tombstones (`'meal:$id'`, `'metric:$id'`, `'profile:$id'`).
     - Ensure exactly one `EquipmentProfile` remains `isActive == true` (preferring local's active profile when present).
   - **Templates (`BackupTemplate`) & CustomExercises (`BackupCustomExercise`):**
     - Merge per-ID (preferring non-empty `rawTemplateJson` / newer `createdAt`), respecting tombstones.
   - **UserSettings:**
     - Keep all `local` device-local keys untouched.
     - For shared keys (e.g., `training_defaults`, `known_maxes`, `volume_landmarks`, `plate_inventory`), take the payload with the newest `exportedAt` when the key differs (only if remote `exportedAt > local.exportedAt`).

---

### Step 4 — Android SAF Read/List & `FolderSyncService` (`#245`)

#### 4A. Android SAF Extensions (`MainActivity.kt`)
On the existing `com.careycarroll.fitness_trainer/auto_backup` `MethodChannel`, add two methods running on `ioExecutor`:
- `"listFolderFiles"` (`treeUri: String`, `prefix: String`): queries `DocumentsContract.buildChildDocumentsUriUsingTree`, returns `List<String>` of matching `.json` display names starting with `prefix`.
- `"readFolderFile"` (`treeUri: String`, `fileName: String`): locates the child document via existing `findChildDocument(...)`, reads UTF-8 string via `contentResolver.openInputStream(docUri)`, returns `String?`.

#### 4B. `FolderSyncService` (`flutter_app/lib/services/folder_sync_service.dart`)
Supports an abstract `SyncFolderTransport` with two implementations:
- **`AndroidSafSyncTransport`**: calls `listFolderFiles`, `readFolderFile`, and `writeBackupFile` on `com.careycarroll.fitness_trainer/auto_backup`.
- **`LocalDirectorySyncTransport`** (macOS / Linux / Windows / unit tests): uses `dart:io` `Directory(path)` with atomic temp-file + rename writes (`*.tmp` → `fitness_trainer_sync_<deviceId>.json`).

Key methods on `FolderSyncService`:
- `static const String filePrefix = 'fitness_trainer_sync_';`
- `Future<String> getOrCreateDeviceId(DataRepository repo)`: reads `sync_device_id_v1` or generates `${Platform.operatingSystem}_${uuid8}` and persists it.
- `Future<String> createPreMergeCheckpoint(BackupPayload localSnapshot, {Directory? overrideDir})`: writes `pre_sync_checkpoint_<yyyyMMdd_HHmmss>.json` into `<appSupportDir>/sync_checkpoints/` and prunes to keep the 5 most recent checkpoints.
- `Future<List<File>> listCheckpoints({Directory? overrideDir})` & `Future<void> restoreCheckpoint(File file, DataRepository repo)`.
- `Future<SyncRunReport> syncNow({required DataRepository repo, required String folderUri})`:
  1. Ensure `deviceId`.
  2. Export `localPayload` via `repo.exportSnapshot()` (stamped with `deviceId`).
  3. List all `fitness_trainer_sync_*.json` files in `folderUri`; skip own file `fitness_trainer_sync_$deviceId.json`.
  4. Parse each peer file (skipping corrupt/half-written JSON safely and logging via `DiagnosticLogService.instance.recordError`).
  5. Run `SyncMergeEngine.merge(local: localPayload, remotes: peerPayloads)`.
  6. If `result.localChanged`:
     - First call `createPreMergeCheckpoint(localPayload)`!
     - Then apply `repo.applyMergedPayload(result.merged)`.
  7. Write own updated snapshot (`fitness_trainer_sync_$deviceId.json`) to `folderUri`.
  8. Save `sync_last_status_v1` JSON (`lastSyncAt`, `summary`, `peerCount`, `checkpointPath`).

#### 4C. Settings UI & Auto-Sync Hooks (`sync_provider.dart`, `settings_screen.dart`, `app.dart`)
- Create `syncProvider` (`StateNotifierProvider<SyncNotifier, SyncState>`) exposing `pickSyncFolder()`, `setSyncEnabled(bool)`, `syncNow()`, `clearSyncFolder()`, and `restoreLatestCheckpoint()`.
- On Android, `pickSyncFolder()` uses `AutoBackupService.pickFolder()` (SAF); on macOS/Desktop, uses `FilePicker.platform.getDirectoryPath()`.
- Add a **Cross-Device Folder Sync** card in `settings_screen.dart` (Data & Backup tab):
  - Folder path/label + **Choose Folder** button
  - **Auto-Sync** toggle (runs on startup/resume throttled to 60s, and after completing a workout)
  - **Sync Now** button with progress indicator + last sync timestamp & summary (`e.g., Synced 2m ago · +1 workout, 1 peer`)
  - **Restore Pre-Sync Checkpoint** button (lists the last 5 local safety checkpoints)
  - Short helper note explaining the zero-conflict per-device file model (works with Syncthing, Google Drive, OneDrive, iCloud Drive).
- In `app.dart`:
  - On `initState`: call `repo.purgeExpiredTrash()` and (if sync enabled) trigger throttled `syncProvider.notifier.syncIfDue()`.
  - On `AppLifecycleState.resumed`: trigger throttled `syncProvider.notifier.syncIfDue()`.

---

## Automated Tests

1. **`flutter_app/test/data/soft_delete_archive_test.dart`:**
   - `softDeleteSession` hides session from `watchSessionsInRange`, `watchRecentSessions`, `watchCompletedSetsWithDate`, and `getCompletedSetsForExercises`, while exposing it in `watchDeletedSessions`.
   - `restoreSession` restores `completed` vs `planned` status accurately and makes blocks/sets visible again.
   - `purgeExpiredTrash` permanently deletes sessions >30 days old, leaves sessions <30 days old untouched, and writes permanent tombstones to `sync_tombstones_v1`.
2. **`flutter_app/test/engine/sync_merge_engine_test.dart`:**
   - Newer remote session overwrites older local session (including replacing blocks & sets cleanly).
   - Newer local edit beats older remote edit.
   - Soft-deleted session (`status == 'deleted'`) with newer `updatedAt` propagates deletion to peer; later restore (`updatedAt` newer) resurrects it.
   - Permanent tombstone blocks resurrection of older remote session.
   - Device-local settings (`sync_device_id_v1`, `sync_folder_uri_v1`, `active_rest_timer_v1`) are never overwritten by remote payloads.
   - `BackupPayload` v2 → v3 backward compatibility parsing test.
3. **`flutter_app/test/services/folder_sync_service_test.dart`:**
   - Two simulated devices (`phone_1`, `tablet_1`) sharing a temp directory sync bidirectionally without overwriting each other's files.
   - Pre-merge checkpoint is created before local DB mutation and restores prior state cleanly.
   - Malformed peer JSON file is skipped without crashing or corrupting local data.

---

## Verification & Ship Checklist

1. **Static analysis & test suite:**
   ```bash
   cd flutter_app && flutter analyze && flutter test
   ```
2. **Android Gradle compile check:**
   ```bash
   cd flutter_app/android && ./gradlew :app:compileDebugKotlin
   ```
3. **Commit & push directly to `main`:**
   ```bash
   cd "/Users/careycarroll/Github Projects/Fitness-Trainer" && \
   git add flutter_app/android/app/src/main/kotlin/com/careycarroll/fitness_trainer/MainActivity.kt \
           flutter_app/lib/app.dart \
           flutter_app/lib/data/models/backup_payload.dart \
           flutter_app/lib/data/repositories/data_repository.dart \
           flutter_app/lib/data/repositories/drift_data_repository.dart \
           flutter_app/lib/engine/sync_merge_engine.dart \
           flutter_app/lib/providers/sync_provider.dart \
           flutter_app/lib/services/folder_sync_service.dart \
           flutter_app/lib/ui/screens/log_home_screen.dart \
           flutter_app/lib/ui/screens/settings_screen.dart \
           flutter_app/lib/ui/widgets/settings/trash_archive_sheet.dart \
           flutter_app/test/data/soft_delete_archive_test.dart \
           flutter_app/test/engine/sync_merge_engine_test.dart \
           flutter_app/test/services/folder_sync_service_test.dart \
           docs/plans/M21-WAVE-A-SOFT-DELETE-AND-SYNC.md && \
   git commit -m "feat(data,sync): 30-day soft-delete archive & safe folder-based cross-device sync

- Add 30-day soft-delete archive (status=deleted, Undo snackbar, Settings Trash Bin, auto-purge & tombstones) (#247)
- Add BackupPayload v3 sync metadata (updatedAt, deviceId, tombstones) with v2 compatibility
- Add pure-Dart SyncMergeEngine (LWW + tombstones, device-local key isolation) (#245)
- Add FolderSyncService (Android SAF + Desktop dart:io, per-device files, pre-merge safety checkpoints & Settings UI) (#245)

Closes #247
Closes #245" && \
   git push origin main
   ```

# M21 Wave B — Logger Decomposition, `.select()` Perf, Set Removal & Joint Twinge Flag

**Milestone:** `M21`  
**Issues Covered:** `#225`, `#252`, `#261`, `#222`  
**Prerequisite:** M20 Wave B (`jointLoad` catalog backfill) + M21 Wave A complete.

---

## Goal

Turn the workout logger from a monolithic 1,577-line screen with a 500-line flat options dialog into a fast, cleanly decomposed, gym-ergonomic workflow:

1. **`#225` — Redesign Logger Options Sheet & Decompose Mega-Screens:**
   - Replace the flat ~500-line `_openLoggerMoreModal` dialog in `workout_logger_screen.dart` with a crisp, 3-tab bottom sheet (`View & HUD`, `Exercise`, `Workout`).
   - Extract logger dialogs into `logger_dialogs.dart` and split `settings_screen.dart` (2,044 lines) into 4 tab files under `ui/widgets/settings/`.
2. **`#252` — Scope Riverpod Watches with `.select()` in `WorkoutLoggerScreen` & `WallboardModeView`:**
   - Eliminate full-screen rebuilds on unrelated preference, session-list, or equipment-profile changes by introducing `sessionByIdProvider`, memoized `activeEquipmentProfileProvider`, and record `.select(...)` selectors.
3. **`#261` — Intuitive Set Removal Across All Logger Views:**
   - Make removing uncompleted sets a 1-tap (or swipe-to-dismiss with 5-second Undo) action across `ListModeView`, `CardModeView`, `FocusModeView`, and `WallboardModeView`, instead of burying delete at the bottom of `ExerciseSettingsSheet`.
4. **`#222` — 1-Tap Joint/Pain Twinge Flag → Timed `avoidJoints`:**
   - Let lifters flag a sore joint mid-workout (pre-populated from the active exercise's `jointLoad`) for `1d / 3d / 7d / 14d / Until cleared`, immediately offering a 1-tap **Flag & Swap Now** joint-safe alternative and automatically feeding `PlannerEngine`, `BusyGymRerouter`, and `SwapExerciseSheet` until expiry.

---

## Files to Create & Modify

### New Files
- `flutter_app/lib/ui/widgets/logger/logger_options_sheet.dart` (redesigned 3-tab Logger Options bottom sheet)
- `flutter_app/lib/ui/widgets/logger/logger_dialogs.dart` (extracted rename, session meta, set note, save template, history/info sheet helpers)
- `flutter_app/lib/ui/widgets/logger/joint_twinge_sheet.dart` (1-tap joint/pain twinge flag + immediate joint-safe swap picker)
- `flutter_app/lib/ui/widgets/settings/settings_training_tab.dart`
- `flutter_app/lib/ui/widgets/settings/settings_profiles_tab.dart`
- `flutter_app/lib/ui/widgets/settings/settings_data_tab.dart`
- `flutter_app/lib/ui/widgets/settings/settings_preferences_tab.dart`
- `flutter_app/test/providers/timed_avoid_joints_test.dart`
- `flutter_app/test/ui/logger_options_and_set_removal_test.dart`

### Modified Files
- `flutter_app/lib/providers/settings_provider.dart` (`timedAvoidJoints`, `effectiveAvoidJoints`, `flagJointTwinge`, `clearJointTwinge`)
- `flutter_app/lib/providers/session_providers.dart` (`sessionByIdProvider`, memoized `activeEquipmentProfileProvider`)
- `flutter_app/lib/ui/screens/workout_logger_screen.dart` (use extracted sheet/dialogs, `.select()` scoping, `onDeleteSet` wiring, active joint-twinge banner)
- `flutter_app/lib/ui/screens/settings_screen.dart` (thin tab shell delegating to the 4 extracted tab files; display timed joint flags alongside permanent `avoidJoints`)
- `flutter_app/lib/ui/widgets/logger/wallboard_mode_view.dart` (`.select()` scoping + intuitive set removal button)
- `flutter_app/lib/ui/widgets/logger/focus_mode_view.dart` (intuitive set removal button)
- `flutter_app/lib/ui/widgets/logger/list_mode_view.dart` (inline remove / swipe-to-dismiss on uncompleted sets)
- `flutter_app/lib/ui/widgets/logger/card_mode_view.dart` (inline remove / swipe-to-dismiss on uncompleted sets)
- `flutter_app/lib/ui/widgets/logger/exercise_settings_sheet.dart` (surface **Flag Joint Twinge** + elevate **Delete Set** action)
- `flutter_app/lib/ui/screens/planner_screen.dart` & `log_home_screen.dart` (pass `prefs.effectiveAvoidJoints` instead of `prefs.avoidJoints.toSet()`)

---

## Step-by-Step Implementation Plan

### Step 1 — Timed Joint/Pain Twinge State (`#222`)

In `flutter_app/lib/providers/settings_provider.dart`:
1. Add `final Map<String, String> timedAvoidJoints;` (default `const {}`) to `AppPreferencesState`, mapping joint token (`shoulder`, `elbow`, `wrist`, `lower_back`, `hip`, `knee`, `ankle`) → UTC ISO date string `'yyyy-MM-dd'` when protection expires (inclusive).
2. Add computed getter on `AppPreferencesState`:
   ```dart
   Set<String> effectiveAvoidJointsAt([DateTime? now]) {
     final today = formatIsoDate(now ?? DateTime.now());
     final active = <String>{...avoidJoints};
     for (final entry in timedAvoidJoints.entries) {
       if (entry.value.compareTo(today) >= 0) {
         active.add(entry.key);
       }
     }
     return active;
   }

   Set<String> get effectiveAvoidJoints => effectiveAvoidJointsAt();
   ```
3. Serialize `timedAvoidJoints` inside `toPrefsJson()` and parse it in `_load()`, automatically dropping expired entries (`expiresDate < today`) on load.
4. Add notifier methods on `AppPreferencesNotifier`:
   - `Future<void> flagJointTwinge(String joint, {int? days})` — if `days == null` ("Until cleared"), adds `joint` to permanent `avoidJoints`; otherwise sets `timedAvoidJoints[joint] = formatIsoDate(DateTime.now().add(Duration(days: days)))`.
   - `Future<void> clearJointTwinge(String joint)` — removes `joint` from `timedAvoidJoints` (and optionally from `avoidJoints` if requested).
5. Update all `avoidJoints` consumers (`workout_logger_screen.dart`, `planner_screen.dart`, `log_home_screen.dart`, `exercise_detail_sheet.dart`) to read `prefs.effectiveAvoidJoints`.

---

### Step 2 — Scoped Riverpod Providers & `.select()` Refactor (`#252`)

#### 2A. Derived Providers (`flutter_app/lib/providers/session_providers.dart`)
1. Add `sessionByIdProvider`:
   ```dart
   final sessionByIdProvider = Provider.family<WorkoutSession?, String>((ref, sessionId) {
     return ref.watch(
       recentSessionsProvider.select(
         (async) => async.valueOrNull?.where((s) => s.id == sessionId).firstOrNull,
       ),
     );
   });
   ```
2. Add memoized `activeEquipmentProfileProvider` (avoids re-running `jsonDecode(activeProfile.availableJson)` on every `WorkoutLoggerScreen.build`):
   ```dart
   final activeEquipmentProfileProvider =
       Provider<({EquipmentProfile? profile, Set<String> equipment})>((ref) {
     final profiles =
         ref.watch(equipmentProfilesProvider).valueOrNull ?? const <EquipmentProfile>[];
     if (profiles.isEmpty) return (profile: null, equipment: const <String>{});
     final active = profiles.firstWhere((p) => p.isActive, orElse: () => profiles.first);
     final equip = (jsonDecode(active.availableJson) as List<dynamic>)
         .map((e) => e.toString())
         .toSet();
     return (profile: active, equipment: equip);
   });
   ```

#### 2B. `.select()` Scoping in `WorkoutLoggerScreen` & `WallboardModeView`
- In `workout_logger_screen.dart`:
  - Replace `ref.watch(recentSessionsProvider)` with `ref.watch(sessionByIdProvider(widget.sessionId))`.
  - Replace `ref.watch(equipmentProfilesProvider)` + inline `jsonDecode` with `ref.watch(activeEquipmentProfileProvider)`.
  - Replace broad `ref.watch(appPreferencesProvider)` with a record selector watching only logger-rendered fields:
    ```dart
    final loggerPrefs = ref.watch(
      appPreferencesProvider.select((p) => (
        weightUnit: p.weightUnit,
        plateIncrementKg: p.plateIncrementKg,
        plateIncrementLb: p.plateIncrementLb,
        defaultRestSec: p.defaultRestSec,
        wodPrepSec: p.wodPrepSec,
        effectiveAvoidJoints: p.effectiveAvoidJoints,
        timedAvoidJoints: p.timedAvoidJoints,
      )),
    );
    ```
    (Read full `ref.read(appPreferencesProvider)` inside button callbacks/modals on demand.)
- In `wallboard_mode_view.dart`:
  - Replace `ref.watch(appPreferencesProvider)` in `_buildRirPillStrip` and `build` with `.select((p) => (showWallboardRirStrip: p.showWallboardRirStrip, hapticsEnabled: p.hapticsEnabled, defaultRir: p.defaultRir))`.

---

### Step 3 — Redesign Logger Options Sheet & Decompose Mega-Screens (`#225` + `#222` UI)

#### 3A. Create `JointTwingeSheet` (`flutter_app/lib/ui/widgets/logger/joint_twinge_sheet.dart`)
- Opens as a `showModalBottomSheet` (`showDragHandle: true`, `isScrollControlled: true`).
- **Joint selector:** Chips for all 7 canonical joints (`shoulder`, `elbow`, `wrist`, `lower_back`, `hip`, `knee`, `ankle`), with the focused exercise's `jointLoad` joints pre-selected and highlighted (`"Loaded by ${focusedEx.name}"`).
- **Duration chips:** `Today (1d)`, `3 days`, `7 days` (default), `14 days`, `Until cleared`.
- **Live Joint-Safe Swap Preview:** Immediately filters `catalog` for top 3 lateral replacements matching `focusedEx.primaryMuscle` / `pattern` that fit `availableEquipment` and exclude all selected + existing `effectiveAvoidJoints`.
- **Actions:**
  - **Flag Joint Only** (saves timed flag, closes sheet)
  - **Flag & Swap to [Exercise]** (saves timed flag + calls `ctrl.swapExercise(focusedSet.blockId, focusedEx.id, replacement)` in one tap, with Undo snackbar)

#### 3B. Create `LoggerOptionsSheet` (`flutter_app/lib/ui/widgets/logger/logger_options_sheet.dart`)
Replace the ~500-line `_openLoggerMoreModal` `Dialog` with a clean `DefaultTabController(length: 3)` modal bottom sheet (`height: 0.72 * screenHeight`):
- **Tab 1 — View & HUD:**
  - Layout selector (`Wallboard` on wide, `Focus`, `List`, `Card`, `Timer`) as large tappable tiles/chips.
  - Gym HUD toggles (`Keep Awake`, `OLED Black`, `Haptics`, `Vol-Down Complete` on Android, `Show RIR Strip` on Wallboard).
- **Tab 2 — Exercise** (shown when `focusedSet != null`):
  - **Quick 1RM % Strip** (`65%–90%`) if `best1RmKg > 0`.
  - 2-column action grid: `Plate Calculator`, `History & Info`, `Swap Exercise`, **`Flag Joint Twinge`** (highlighted amber/warning icon), `Copy Last Session`, `+ Warm-up Sets`, `Remove Current Set` (`#261`).
- **Tab 3 — Workout:**
  - `Add Exercise`, `Edit / Group Blocks`, `Rename Workout`, `Location & Notes`, `Readiness Check-In` (with current score pill), `Fatigue Budget` (with live used/budget summary), `Save as Template`, and `View Replay` / `Reopen Workout` when completed.

#### 3C. Extract `logger_dialogs.dart` & Split `settings_screen.dart`
- Move `_renameDialog`, `_editSessionMetaDialog`, `_editSetNoteDialog`, `_saveAsTemplateDialog`, and `_openExerciseHistoryInfoSheet` out of `workout_logger_screen.dart` into `flutter_app/lib/ui/widgets/logger/logger_dialogs.dart`.
- Move `_TrainingTab`, `_ProfilesTab`, `_DataTab`, and `_PreferencesTab` (and their private helper cards) out of `settings_screen.dart` (2,044 lines) into:
  - `flutter_app/lib/ui/widgets/settings/settings_training_tab.dart`
  - `flutter_app/lib/ui/widgets/settings/settings_profiles_tab.dart`
  - `flutter_app/lib/ui/widgets/settings/settings_data_tab.dart`
  - `flutter_app/lib/ui/widgets/settings/settings_preferences_tab.dart`
- Keep `settings_screen.dart` as a clean ~120-line tab shell. No behavior regressions—pure structural split plus displaying active timed joint flags (with remaining days & 1-tap clear) in `settings_training_tab.dart`.

---

### Step 4 — Intuitive Set Removal Across All Logger Views (`#261`)

1. Add `required ValueChanged<LoggedSet> onDeleteSet` (or optional `ValueChanged<LoggedSet>? onDeleteSet`) to:
   - `ListModeView`
   - `CardModeView`
   - `FocusModeView`
   - `WallboardModeView`
2. Wire a single helper `_deleteSetWithUndo(BuildContext context, LoggerController ctrl, LoggedSet set)` in `workout_logger_screen.dart`:
   - Calls `ctrl.deleteSetWithUndo(set)`.
   - Safely clamps `_focusedIndex` if the deleted set was at or before `_focusedIndex`.
   - Shows a 5-second `SnackBar('Set removed')` with **Undo** action.
3. **Per-view ergonomics:**
   - **`ListModeView` & `CardModeView`:**
     - Wrap each uncompleted set row in a `Dismissible(direction: DismissDirection.endToStart)` with a red trash background, **AND** show a compact trailing remove icon button (`Icons.remove_circle_outline`, tooltip `'Remove set'`) on uncompleted sets when there are `>= 1` sets in the exercise (so desktop/tablet users don't have to guess swipe gestures).
   - **`FocusModeView` & `WallboardModeView`:**
     - Add a subtle `IconButton(Icons.delete_outline, tooltip: 'Remove set')` in the active-set header row next to the set settings (`tune`) icon whenever the active set is uncompleted (completed sets remain protected behind `ExerciseSettingsSheet` to prevent accidental data loss).
   - **`ExerciseSettingsSheet`:**
     - Keep **Delete Set** clearly styled with `error` foreground near the top quick-actions section alongside **Flag Joint Twinge** and **Swap Exercise**.

---

## Automated Tests

1. **`flutter_app/test/providers/timed_avoid_joints_test.dart`:**
   - `flagJointTwinge('shoulder', days: 7)` adds `'shoulder'` to `effectiveAvoidJoints` today and on day 7, and automatically excludes it on day 8.
   - `flagJointTwinge('knee', days: null)` persists `'knee'` in permanent `avoidJoints`.
   - `clearJointTwinge('shoulder')` immediately removes it from `effectiveAvoidJoints`.
   - Round-trip `toPrefsJson()` → load preserves non-expired timed flags and prunes expired ones.
2. **`flutter_app/test/ui/logger_options_and_set_removal_test.dart`:**
   - `LoggerOptionsSheet` renders all 3 tabs (`View & HUD`, `Exercise`, `Workout`) and exposes `Flag Joint Twinge` and `Remove Current Set`.
   - `ListModeView` / `FocusModeView` / `WallboardModeView` render the inline remove-set button for uncompleted sets, hide it on completed sets, and invoke `onDeleteSet` on tap.

---

## Verification & Ship Checklist

1. **Static analysis & test suite:**
   ```bash
   cd flutter_app && flutter analyze && flutter test
   ```
2. **Line-count sanity check:**
   ```bash
   wc -l flutter_app/lib/ui/screens/workout_logger_screen.dart flutter_app/lib/ui/screens/settings_screen.dart
   ```
   *(Target: `workout_logger_screen.dart` < 800 lines, `settings_screen.dart` < 200 lines.)*
3. **Commit & push directly to `main`:**
   ```bash
   cd "/Users/careycarroll/Github Projects/Fitness-Trainer" && \
   git add flutter_app/lib/providers/session_providers.dart \
           flutter_app/lib/providers/settings_provider.dart \
           flutter_app/lib/ui/screens/log_home_screen.dart \
           flutter_app/lib/ui/screens/planner_screen.dart \
           flutter_app/lib/ui/screens/settings_screen.dart \
           flutter_app/lib/ui/screens/workout_logger_screen.dart \
           flutter_app/lib/ui/widgets/logger/ \
           flutter_app/lib/ui/widgets/settings/ \
           flutter_app/test/providers/timed_avoid_joints_test.dart \
           flutter_app/test/ui/logger_options_and_set_removal_test.dart \
           docs/plans/M21-WAVE-B-LOGGER-DECOMPOSITION-AND-UX.md && \
   git commit -m "feat(logger,ux): 3-tab options sheet, mega-screen split, .select() perf, set removal & joint twinge flag

- Redesign Logger Options into a 3-tab bottom sheet and decompose workout_logger_screen & settings_screen (#225)
- Scope Riverpod watches with .select(), sessionByIdProvider & memoized activeEquipmentProfileProvider (#252)
- Add 1-tap & swipe-to-remove on uncompleted sets across List, Card, Focus & Wallboard views with Undo (#261)
- Add 1-tap Joint/Pain Twinge sheet with timed avoidJoints expiry and Flag & Swap Now flow (#222)

Closes #222
Closes #225
Closes #252
Closes #261" && \
   git push origin main
   ```

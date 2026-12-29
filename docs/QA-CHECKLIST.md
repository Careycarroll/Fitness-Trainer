# Unified QA Checklist (macOS & Android)

## Log Home (`/`)
- [ ] Month calendar displays planned (muted), in-progress (accent), and completed (green) dots.
- [ ] In-progress banner resumes an active workout directly.
- [ ] "+ Start Empty Workout" and "Quick Daily WOD" both create an `in_progress` session and open the logger.
- [ ] Rename Workout, Reopen Workout (on completed sessions), Reschedule, Duplicate to Today, and Save as Template work reliably.
- [ ] Delete Workout opens a centered confirmation dialog (`Cancel` / red `Delete`) with no lingering Undo banner.
- [ ] Schedule options (`⋮` menu): Clear Upcoming Planned and Clear All Planned remove only planned sessions and preserve completed/in-progress workouts.

## Active Logger (`/session/:id`)
- [ ] **Focus Mode** is distraction-free: shows only the active set card, `< Prev` / `Next >`, and a single set-level `⋮`.
- [ ] **Tablet / Desktop Gym Wallboard (#216):** on screens `>= 840dp`, renders the 2-pane layout (clock + giant active-set steppers + form cues on left; workout queue + live 7-day muscle volume/fatigue card on right) and toggles cleanly via the AppBar wallboard icon.
- [ ] **Gym HUD Ergonomics (#211):** `⋮` modal toggles **Keep Awake**, **OLED Black**, **Haptics**, and (Android) **Vol-Down Complete** live and persists them to Settings → Defaults.
- [ ] **Global `⋮` modal** switches between `Wallboard` (wide), `Focus`, `List`, `Card`, and `Timer` views, and exposes Est. 1RM % quick-fill chips (`65%–90%`), Plate Calculator, History & Info, Copy Last Session, + Warm-up Sets, Swap Exercise, + Add Exercise, Edit / Group Blocks, Rename Workout, Location & Workout Notes, Readiness Check-In, Fatigue Budget, Reopen Workout, and Save as Template.
- [ ] Tapping the AppBar workout title (with edit icon) renames the workout inline and persists immediately.
- [ ] Completed workouts show **Reopen** in the AppBar and `⋮` modal to unmark and return to `in_progress`.
- [ ] **List Mode** renders outer color-bordered group boxes (with `WodGroupPanel` for conditioning blocks), inner exercise cards, and individually bordered set rows.
- [ ] **Card Mode** supports block reordering, multi-select grouping (Superset, Circuit, EMOM, AMRAP, For Time, Tabata), unlinking exercises, and group settings editing.
- [ ] Numeric entry sheets persist exact weight/reps/duration values; inline plate math renders only for barbell/trap-bar/EZ-bar/plate-loaded lifts.
- [ ] Swap Exercise sheet lists Recommended Substitutes first and falls back to full catalog search.
- [ ] **Per-Dumbbell / Per-Kettlebell Headers & `×2` Volume Badge (#208):**
  - Open a workout containing a paired dumbbell lift (e.g., `DB Bench Press`), a single-implement lift (e.g., `Goblet Squat` or `Single-Arm DB Row`), a kettlebell lift, and a barbell lift.
  - **Focus Mode:** dumbbell stepper reads `Load (lb per db) · ×2 vol` (or `kg per db`); kettlebell reads `lb per kb`; barbell reads `lb`. Tapping the value opens `Enter Load (lb per db)`.
  - **Wallboard Mode (wide window):** giant stepper reads `LOAD (LB PER DB) · ×2` for paired dumbbells.
  - **List Mode:** exercise header shows `(lb per db)` + `×2` pill chip for paired dumbbells, and a compact `Set | Weight (lb per db) | Reps` column header row appears above the set boxes.
  - **Card Mode (including supersets):** each exercise card and superset sub-card displays its own `($header)` and uses its own increment (e.g., DB curls step by `2.5 lb` while barbell squats in the same superset step by `5 lb`).
  - **Exercise Settings (`⋮` on a set):** selecting a custom **Weight Increment** (`Auto`, `1`, `2.5`, `5`, `10` lb / `0.5`–`5` kg) immediately updates stepper `−`/`+` delta and persists across restarts.
  - **Two weights (count both) toggle:** visible only for dumbbell/kettlebell exercises; defaults ON for paired lifts and OFF for `Goblet` / `Single-Arm` / `One-Arm` / `Suitcase`. Toggling it updates the `×2` badge live without affecting 1RM/PR numbers.
- [ ] **Post-Workout Replay Recap Card (#213):**
  - Finishing a workout opens the 1-screen **Post-Workout Replay** modal (centered `Dialog` on wide screens `>= 700dp`, bottom sheet on compact phones) instead of the bare 3-line dialog.
  - Hero header shows trophy/check icon, workout title, date/location, and weekly streak pill (`🔥 X this wk · Yw`).
  - 4-tile KPI strip displays **Duration**, **Tonnage** (with `% vs last` delta badge when a prior comparable session exists), **Effective Sets**, and **PRs** (highlighted in gold when `> 0`).
  - Body displays **Personal Records Hit** (hidden if 0 PRs), **Top Exercises** (top 4), and **7-Day Muscle Volume Impact** stacked bars against MEV/MAV/MRV landmarks.
  - **Copy Summary** copies clean Markdown to the clipboard with a snackbar confirmation; **Save Template** opens template save; **Done** closes and returns to Log Home.
  - Completed sessions can reopen the recap via **View Workout Replay** in the logger `⋮` modal or **View Replay** on the Log Home session card menu.
- [ ] **Pre-Workout Readiness Check-In (#202):**
  - Starting a **planned** workout from Log Home opens **Pre-Workout Readiness** (when the toggle in Settings → Defaults is ON and no check-in exists yet for that session).
  - Adjusting **Sleep**, **Soreness**, and **Energy** (1–5) live-updates the color-coded score pill (`Peak` blue, `Normal` green, `Fatigued` amber, `Recovery` red) and **Recommended Scaling** preview card.
  - **Skip** starts as-is without saving; **Log Only** saves the check-in without modifying sets; **Apply & Start** saves and scales only incomplete non-warmup working sets (never trimming below 2 working sets per exercise).
  - Inside the logger `⋮` modal, **Readiness Check-In** shows the logged score/tier, lets you re-run and apply scaling, and shows a 5-second **Undo** snackbar that restores original sets.
  - Settings → Defaults toggle (**Pre-Workout Readiness Check-In**) disables/enables the auto-prompt cleanly.

## Hands-Free Timer, Voiceover & Notifications
- [ ] **Timer Mode** renders full-screen WOD clocks (EMOM, AMRAP, For Time, Tabata, Circuit) and Strength Rest Timers, with a 1-tap voiceover mute/unmute icon.
- [ ] **WOD Prep:** speaks the first exercise name first, waits for it to finish, then counts full `5, 4, 3, 2, 1, Begin` on the beat.
- [ ] **Pronunciation (`sanitizeForSpeech`):** speaks `"30 seconds"` / `"1 second"` (never `"30s"`), and Circuit work-to-rest cues say `"Next: Rest, 30 seconds"` without repeating the duration twice.
- [ ] **Timing & System-Clock Sync:** both `WodTimerNotifier` and `RestTimerNotifier` stay synced to wall clock (surviving background/lock screen), never skip digits, and fire TTS ~180ms ahead so speech aligns with visual flips.
- [ ] **Dynamic Lead Time:** `"Next: <Exercise>"` fires earlier for longer exercise names so it finishes ~0.5–1.0s before `5, 4, 3, 2, 1`.
- [ ] **Rest Display:** Circuit and Tabata rest intervals show clean `Rest` under **NOW** and the upcoming exercise under **NEXT**.
- [ ] **Notifications & Ducking:** Android posts ongoing silent timer notification + completion alert and ducks background music; macOS fires completion alerts without beep/speech collisions.
- [ ] Settings toggles (`Timer Voiceover`, `Timer Buzzer`, `Timer Notifications`, `WOD Prep Countdown`) apply live.

## Planner (`/plan`)
- [ ] Builder generates deterministic previews across styles, splits, days/week, and block lengths, and schedules to Calendar cleanly.
- [ ] Daily WOD supports 15m/20m/30m/45m/60m durations, respects `avoidJoints` and active gym equipment, and offers Start Now and Schedule.
- [ ] Classic Presets filter by category and schedule cleanly.

## Trends (`/trends`), Catalog (`/catalog`), Templates (`/templates`), Meals (`/meals`)
- [ ] **Composable Trends (#212):** timeframe chips (`4w`, `8w`, `12w`, `All`) update the 15-muscle MEV/MRV rings, e1RM chart, saved presets, and 20-chart Trends gallery.
- [ ] Trends Editor adds/edits/deletes bodyweight and body measurements cleanly.
- [ ] Catalog search, My Gym filter, Reset chip, Custom Exercise creation/editing, and detail sheet instructions/substitutes work.
- [ ] Templates create, edit, start as `in_progress`, and delete cleanly.
- [ ] Meals group by slot, support daily macro targets & quick presets, update macro bars, and delete cleanly.

## Settings, Profile & Backup (`/settings`)
- [ ] My Profile, Defaults & 1RM overrides, and 69-item Equipment Editor (create/activate/edit per-gym profiles) persist properly.
- [ ] Theme mode, background palette, accent color, units (`lb`/`kg`), and UI scale apply live.
- [ ] Export JSON Backup writes valid v2 JSON; Import JSON Backup supports **Merge vs Replace** restore with summary counts and handles invalid JSON gracefully.
- [ ] Cross-platform Auto-Backup (Android SAF / macOS security-scoped bookmark) writes and prunes backups to the chosen folder.

## Live Session Fatigue Budget & MRV Gauge (#209)
- [ ] In phone/desktop logger modes (`Focus`, `List`, `Card`), confirm the compact `Fatigue X / Y` strip renders at the top with a dual-layer progress bar and MRV status chip (`MRV OK`, `near MRV`, `→ MRV`, or `over MRV`).
- [ ] Tap the strip to open `Live Fatigue & MRV Budget` sheet/dialog and verify session fatigue breakdown, Readiness adjustment note (when logged), and 7-day rolling muscle MRV bars with `+X rem` projected sets.
- [ ] When over budget or over MRV, tap **Trim 1 Set from Over-Limit Lifts**, verify 1 trailing incomplete working set is trimmed per qualifying lift, and tap **Undo** to restore.
- [ ] In Tablet Wallboard mode (`>= 840dp`), confirm the right-pane 7-day muscle volume card shows the tappable `FATIGUE X / Y` header and remaining-set indicators.

## Closed-Loop Progression & Mesocycle Volume Ramp (#198)
- [ ] Generate a 4-week block in **Planner** and verify week selector chips show phase labels (`W1 · MEV Base`, `W2 · Build (MAV)`, `W3 · Peak (Near MRV)`, `W4 · Deload`).
- [ ] Verify weekly volume alert chips highlight in red for `over-mrv` and amber for `above-mav` / `under-mv`.
- [ ] Schedule a block and confirm scheduled workouts persist prescribed `weightKg` values on sets.
- [ ] Complete a workout and confirm `FinishSummary` propagates next-session load/rep targets to the next upcoming `planned` session containing matching exercises.

## Top 12 Classic Strength & Hypertrophy Presets (#215)
- [ ] Confirm **Planner → Presets** shows all 12 curated Classic programs first (`GZCLP`, `PHUL`, `PHAT`, `Arnold Split`, `Bodyweight RR`, `Wendler 5/3/1 BBB`, `StrongLifts 5×5`, `Starting Strength`, `nSuns 5/3/1 LP`, `Metallicadpa 6-Day PPL`, `Lyle McDonald GBR`, `The Texas Method`) alongside existing Classic & 13 Jim Stoppani programs (26 total).
- [ ] Schedule `Wendler 5/3/1 Boring But Big` or `nSuns 5/3/1 LP` and confirm `setRamps` expand into per-set working/AMRAP rows (`setType = 'amrap'` on top sets).
- [ ] Schedule `GZCLP` and confirm T1/T3 final sets show the AMRAP badge (`+`).

## Busy Gym One-Tap Equipment-Lockout Re-Router (#210)
- [ ] In the workout logger AppBar, tap the `Icons.alt_route` button to open **Busy Gym Re-Router** and confirm the subtitle states the saved gym profile stays unchanged.
- [ ] Tap an in-workout gear chip or station shortcut (e.g. `Squat / Power Rack`) and confirm only exercises with remaining incomplete sets using that gear are listed as impacted.
- [ ] Verify the active amber strip (`Busy Gym: ... locked`) appears at the top of the logger body with `Edit` and `Clear`, and the AppBar icon displays the lockout count badge.
- [ ] Apply a **Swap** and confirm replacement weights seed from prior history (or clear to empty) rather than carrying over the old exercise's barbell load; tap **Undo** on the 5-second snackbar to restore both blocks and sets.
- [ ] Toggle an impacted lift to **Defer**, apply, and confirm its block moves to the end of the session order.

## Time Crunch Antagonist Superset Generator (#203)
- [ ] Verify `PlannerEngine.generate` with `targetSessionMinutes: 30` compresses sessions using antagonist supersets and stays within the time cap.
- [ ] Verify dual high-CNS compounds (`fatigueCost >= 4`) and exercises sharing primary muscles are never paired together.
- [ ] Confirm scheduled superset blocks interleave sets round-by-round (`A1, B1, A2, B2, ...`) in the logger.

## Home-Gym Plate Inventory & Warm-Up Minimization (#204)
- [ ] In **Settings → Gym & Equip**, tap the **Plate inventory** icon (`Icons.donut_large_outlined`) on the active gym card, toggle off **Unlimited (Commercial Gym)**, pick a preset (e.g., `300 lb Standard` or `455 lb Power Set`) or adjust pair counts, verify **Max Barbell Load** updates live, and save.
- [ ] Confirm the active gym card displays `Plates: Home Stock · max <X> lb` (and resets cleanly when switching profiles or deleting a profile).
- [ ] In the workout logger (`Focus`, `List`, `Card`, and `Wallboard`), confirm inline plate math reflects the active profile's bounded inventory (e.g., substituting `25 + 10 + 10` when only 1 pair of `45s` is owned, or showing `Nearest:` when above owned stock).
- [ ] Open **Plate Calculator** from a barbell set and confirm it auto-loads the set's target load using the active inventory, displays remaining pair counts (`+45 (1)`) on chips, disables chips at `0` remaining, and shows a nearest-load note when rounding.
- [ ] Tap **+ Warm-up Sets** on a barbell lift (e.g., `225 lb`) and confirm inserted warm-up sets follow `buildMinimalWarmupRamp` (strictly increasing, inventory-achievable, minimal plate stripping).
- [ ] Verify `PlateInventoryEngine.solveLoad` unit tests cover bounded stock, fractional `1.25 lb` micro-plates, and `maxBarbellLoad` capping.
- [ ] Open the Plate Inventory Sheet (`showPlateInventorySheet`), toggle presets, adjust pair counts, and confirm changes persist under `user_settings` (`plate_inventories`).
- [ ] Open the Plate Calculator Dialog for a barbell lift, verify remaining pair counts render cleanly, and confirm a target requiring rounding displays the rounded-target banner.
- [ ] Trigger **+ Warm-up Sets** in the logger and confirm generated warm-ups use `PlateInventoryEngine.buildMinimalWarmupRamp`.

## Schema v3, Custom Exercise Parity & Per-Gym Setup Notes (M20 Wave A / A.1: #233, #239, #244, #249, #264)
- [ ] **Custom Exercise Parity (`#233`):**
  - Open **Catalog → + Custom Exercise** and verify **Engine & Safety Metadata** appears above Instructions (`Compound` / `Isolation` segmented button, `Load Type` dropdown, `Fatigue Cost` 1–5 chips, `Joint Load` filter chips).
  - Verify switching **Pattern** between `push_h` and `isolation` auto-updates Compound/Isolation and default Fatigue Cost (`3` vs `2`) until manually overridden.
  - Verify toggling equipment chips (e.g., `barbell`, `dumbbell`, `kettlebell`, `cable`, `machine`, `bands`, `bodyweight`) auto-derives the matching catalog `Load Type` token until manually overridden.
  - Save a custom exercise with a `Joint Load` chip (e.g., `shoulder`), reopen it to confirm all 4 fields persist across restarts, and confirm it is filtered out when `shoulder` is selected in `avoidJoints`.
- [ ] **Per-Gym Machine Pin & Seat Setup Pill (`#239`):**
  - Open an exercise's `⋮` **Exercise Settings** sheet and tap **Gym Setup**.
  - Enter a note (e.g., `Seat 4 · Pin 3`) and tap **Save**; verify the compact tappable setup pill renders cleanly in **Focus**, **Wallboard**, **List**, and **Card** (both standalone and grouped superset sub-cards).
  - Switch the active gym profile in **Settings → Gym & Equip**, return to the workout, and confirm the note is hidden (zero empty spacing) when that profile has no note saved; switch back and confirm the note reappears.
  - Tap the setup pill, tap **Clear**, and confirm the pill collapses cleanly.
  - Delete a custom gym profile that has setup notes and verify associated `ExerciseGymSetups` rows cascade-delete cleanly.
- [ ] **Foreign-Key Cascades, WAL Mode, Orphan-Safe Backup Import & Indexes (`#244`, `#249`, `#264`):**
  - Verify deleting a `WorkoutSession` cascades to its `WorkoutBlocks` and `LoggedSets`.
  - Verify restoring a backup JSON with an intentional orphan block, orphan set, or orphan gym setup succeeds without FK error `787` and inserts only valid rows.
  - Verify upgrading a legacy `v2` backup JSON missing `fatigueCost`/`loadType`/`isCompound`/`jointLoad`/`exerciseGymSetups` parses and imports cleanly.
  - Run `flutter test test/data/schema_migration_test.dart` and verify `v1 → v3` upgrade, `v2 → v3` `custom_exercises` upgrade, `PRAGMA foreign_key_check`, `EXPLAIN QUERY PLAN` composite index usage, profile cascade delete, and orphan-import filtering all pass.

## Catalog Backfill & Validator Gates (M20 Wave B: #232, #236)
- [ ] **Instruction Coverage (`#236`):**
  - Open **Catalog** and inspect several previously blank entries across categories—Olympic/squat (`Overhead Squat`, `Zercher Squat`, `Snatch Balance`, `Band Box Squat`), glute (`Barbell Glute Bridge`, `Deficit Deadlift`, `Machine Glute Kickback`), core (`Side Jackknife`), and mobility (`Downward Facing Dog`, `Pigeon Pose`, `Pilates Hundred`, `Side-Lying Thoracic Open Book`)—and confirm every detail sheet displays clear, multi-step instructions.
- [ ] **`avoidJoints` & `secondaryMuscles` Backfill (`#232`):**
  - In **Settings → Defaults**, select `knee` under **Avoid Joints**, generate a 2-week plan in **Planner**, and confirm previously untagged knee-loaded lifts (`Leg Press`, `Goblet Squat`, `Bulgarian Split Squat`, `Safety Bar Squat`) never appear.
  - Check `Safety Bar Squat`, `Kettlebell Swing`, `Cable Pull-Through`, `Single-Leg Romanian Deadlift`, and `B-Stance Romanian Deadlift` in **Catalog** / weekly volume calculations to confirm secondary synergist muscles contribute indirect volume without duplicating `primaryMuscles` or `stabilises`.
- [ ] **Build Pipeline & Automated Gates:**
  - From repo root, verify `python3 tools/build_seed.py --check`, `python3 tools/build_instructions.py --check`, and `python3 tools/validate_exercise_seed.py` all exit `0` against `flutter_app/assets/data/` (`557` exercises, `2578` steps, `PASS`).
  - Run `cd flutter_app && flutter test test/data/catalog_integrity_test.dart` and confirm all 3 catalog integrity tests pass.

## Hardening, Performance, Session Creation & Diagnostics (M20 Wave C: #220, #226, #240, #250, #251, #266)
- [ ] **Android Manifest (`#226`, `#240`):**
  - Install/run on Android emulator or device and confirm the app launcher label reads **Fitness Trainer** (not `fitness_trainer`).
  - Confirm `AndroidManifest.xml` has `android:allowBackup="false"` and `android:fullBackupContent="false"`.
- [ ] **Isolate JSON Decode (`#251`):**
  - Launch cold and navigate to **Catalog** and **Planner → Presets**; confirm exercises (`557`), instructions (`557`), and classic presets load smoothly with no UI jank.
  - Run `flutter test test/data/static_data_loader_test.dart`.
- [ ] **Windowed Queries & Targeted Lookups (`#250`):**
  - Open **Settings → Profile** and verify **Completed Workouts** reflects the exact total SQL count even with > 200 sessions.
  - Complete a workout and confirm **Post-Workout Replay** still calculates 7-day rolling muscle-volume deltas and prior comparable session tonnage accurately, and propagates progression targets to the next upcoming planned session.
  - Run `flutter test test/data/repository_window_test.dart`.
- [ ] **Unified Session Creation (`#220`):**
  - Save a workout containing a **Superset** or custom rest/rep values as a template, start it from **Templates** and from the **Command Palette (`⌘K`)**, and confirm block types, titles, reps, durations, and rest seconds restore faithfully (and `equipmentProfileId` is recorded on the new session).
  - Test **+ Start Empty Workout**, **Quick Daily WOD**, **Planner → Schedule**, and **Duplicate to Today**; confirm duplicate resets `isComplete`, `completedAt`, and `isPr`.
  - Run `flutter test test/services/session_creation_service_test.dart`.
- [ ] **Local Crash & Diagnostic Log (`#266`):**
  - Open **Settings → Preferences** and confirm **Diagnostics & Crash Log** renders below **Backup & Auto-Backup**.
  - Tap **View Log** (scrollable monospace dialog), **Copy** (clipboard + snackbar), **Export `.txt`**, and **Clear**.
  - Run `flutter test test/services/diagnostic_log_service_test.dart`.

## Unified RIR-e1RM, Wallboard RIR Strip & Adaptive Rest (M20 Wave D: #231, #260, #283)
- [ ] **Unified RIR-Aware e1RM (`#231`):**
  - Log two sets with the same weight and reps (e.g., `100 kg × 5`), one at `RIR 2` and one at `RIR 0`; confirm the `RIR 2` set yields a higher e1RM in **Trends**, **Post-Workout Replay**, and **1RM Sync** while matching `ProgressionEngine.estimateE1rmKg` and capping effective reps (`reps + rir`) at `12`.
  - Confirm manual 1RM entry in **Settings → Defaults** still treats entered all-out rep-maxes as `RIR 0`.
- [ ] **Hideable Wallboard 1-Tap RIR Pill Strip (`#283`):**
  - Open a strength workout in wide **Wallboard Mode** (`>= 840dp`) and verify the `RIR (REPS IN RESERVE)` strip renders `0`, `1`, `2`, `3`, `4+` pill buttons (`>= 48dp` tall) below the Load/Reps steppers.
  - Tap `0` and confirm failure/warning styling; tap `2` and confirm selection moves; tap `2` again and confirm RIR clears back to `Target <defaultRir>`.
  - Open **Settings → Defaults**, toggle **Wallboard 1-Tap RIR Strip** OFF, return to Wallboard, and verify the strip is hidden (persisting across restarts).
- [ ] **RIR-Adaptive Rest Timer (`#260`):**
  - With **RIR-Adaptive Rest Timer** ON (`defaultRir = 2`), log a compound working set at `RIR 0` (e.g., `120s` base rest) and complete it; verify the rest timer starts at `180s` and shows the `+60s RIR` pill in both **RestTimerBar** and Wallboard's **REST TIMER** banner.
  - Log an isolation working set at `RIR 0` (`60s` base rest) and confirm it starts at `90s` with `+30s RIR`.
  - Confirm `warmup` sets, sets logged at `actualRir >= targetRir`, and disabled toggle all start at base rest with no `+Xs RIR` badge.
  - Run `flutter test test/engine/workout_logic_test.dart test/data/settings_defaults_test.dart test/ui/wallboard_rir_strip_test.dart`.

## Bulletproof Timers — Persistence, Foreground Service, Ducking & Mini-Bar (M20 Wave E: #254, #255, #256, #262)
- [ ] **Persistent Timers Across Restarts (`#254`):**
  - Start a 60s rest timer (or an AMRAP WOD timer with rounds/extra reps), force-close / swipe away the app, relaunch, and confirm the timer resumes at the exact wall-clock remaining/elapsed seconds.
  - Pause a rest timer, relaunch the app, and confirm it restores paused without auto-starting.
  - Verify stale snapshots (>2h rest / >4h WOD) clear silently, and rest timers expired <10m ago trigger the completion alert on launch.
- [ ] **Android Foreground Service & Lock Screen (`#255`):**
  - Start a 60s rest timer on Android and background the app or lock the screen for 20s; confirm the `specialUse` foreground notification displays a live native countdown chronometer and remains alive across `MainActivity` destruction/rotation.
  - Tap **Pause** / **Resume** and **Skip** directly from the notification shade and confirm the in-app timer responds immediately.
- [ ] **Bulletproof Audio Ducking (`#256`):**
  - Play Spotify/podcast audio on Android and start a 15s rest timer; confirm background media **ducks** (does not pause) during both `5-4-3-2-1` TTS cues and beep tones, and returns smoothly to full volume after `"Go"`.
- [ ] **Persistent In-App Mini-Timer Bar (`#262`):**
  - Start a rest or WOD timer, navigate to **Log**, **Plan**, **Trends**, **Catalog**, **Templates**, **Meals**, or **Settings** (both wide rail and compact bottom nav layouts), and confirm `ActiveTimerMiniBar` stays pinned at the bottom with `44dp+` controls (`+15s`, `Pause`/`Resume`, `Skip`/`Reset`).
  - Tap the mini-timer bar's label area and confirm it jumps straight back to `/session/:id`.
  - Run `flutter test test/providers/timer_persistence_test.dart test/ui/active_timer_mini_bar_test.dart`.

## 30-Day Soft-Delete Archive & Cross-Device Folder Sync (M21 Wave A: #247, #245)
- [ ] **30-Day Soft-Delete Archive (`#247`):**
  - Delete a workout from **Log Home** and confirm the dialog says *"Move to Recently Deleted? You can restore this workout for 30 days in Settings → Data & Backup."*
  - Confirm a 5-second **Undo** snackbar appears and tapping **Undo** restores the workout immediately.
  - Delete a completed workout without tapping Undo; confirm it disappears from **Log Home**, calendar dots, and **Trends** volume/e1RM totals.
  - Open **Settings → Preferences → Recently Deleted Workouts** (verify the live count badge), confirm the workout shows days remaining (`30d left`), tap **Restore**, and verify its original `completed`/`planned` status, blocks, and sets return intact.
  - Use **Delete Forever** (with confirmation) or **Empty Trash** and confirm the workout is permanently removed and a tombstone is recorded under `sync_tombstones_v1`.
  - Run `flutter test test/data/soft_delete_archive_test.dart`.
- [ ] **Safe Folder-Based Cross-Device Sync (`#245`):**
  - Open **Settings → Preferences → Cross-Device Folder Sync**, choose a shared folder (SAF on Android / local directory on macOS), and toggle **Auto-Sync** ON.
  - Tap **Sync Now** and confirm it writes **only** `fitness_trainer_sync_<deviceId>.json` in the chosen folder (zero conflict copies) and displays the summary (`Up to date · 0 peers` or `+X workouts · Y peers`).
  - Place a second device's sync file in the same folder and tap **Sync Now**; confirm workouts merge via LWW without overwriting device-local settings (`sync_device_id_v1`, `sync_folder_uri_v1`, active timers), soft-deletes/restores propagate, and permanent tombstones block resurrection.
  - Open **Checkpoints** in the Sync card, verify a pre-merge safety checkpoint was recorded (up to 5 retained), and confirm restoring a checkpoint rolls local state back cleanly.
  - Place a malformed `.json` file named `fitness_trainer_sync_broken.json` in the folder and tap **Sync Now**; confirm it skips cleanly (`1 skipped`) and logs to **Diagnostics & Crash Log** without corrupting local data.
  - Run `flutter test test/engine/sync_merge_engine_test.dart test/services/folder_sync_service_test.dart`.

## Logger Decomposition, `.select()` Perf, Set Removal & Joint Twinge Flag (M21 Wave B: #225, #252, #261, #222)
- [ ] **3-Tab Logger Options Sheet & Mega-Screen Split (`#225`):**
  - Open the logger `⋮` button and verify the modal bottom sheet displays 3 tabs: **View & HUD**, **Exercise**, and **Workout**.
  - On **View & HUD**, switch between `Wallboard` (wide), `Focus`, `List`, `Card`, and `Timer` and toggle **Keep Awake**, **OLED Black**, **Haptics**, **Vol-Down Complete** (Android), and **Show RIR Strip (Wallboard)**.
  - On **Exercise**, verify the Est. 1RM % strip and 2-column tool grid (`Plate Calculator`, `History & Info`, `Swap Exercise`, `Flag Joint Twinge`, `Copy Last Session`, `+ Warm-up Sets`) plus **Remove Current Set**.
  - On **Workout**, verify `Add Exercise`, `Edit / Group Blocks`, `Rename Workout`, `Location & Workout Notes`, `Readiness Check-In`, `Fatigue`, `Save as Template`, and completed-only `View Workout Replay` / `Reopen Workout`.
  - Verify **Settings** preserves all 3 tabs (`Gym & Equip`, `Defaults & 1RM`, `Preferences`) cleanly after decomposition.
- [ ] **Scoped Riverpod Watches (`.select()`) (`#252`):**
  - Toggle unrelated settings (e.g., distance unit or theme) and verify logger state, focused set, and active equipment profile stay smooth with no regressions.
- [ ] **Intuitive Set Removal Across All 4 Views (`#261`):**
  - Verify uncompleted sets show an inline remove-set icon button in **Focus**, **Wallboard**, **List**, and **Card** modes (plus swipe-left-to-dismiss in **List** and **Card**), while completed sets hide the inline delete icon.
  - Tap remove (or swipe), verify the **Set removed** 5-second snackbar appears, and tap **Undo** to restore the set cleanly.
  - Open **Exercise Settings** and verify **Swap Exercise**, **Flag Joint Twinge**, and **Delete Set** appear at the top.
- [ ] **1-Tap Joint/Pain Twinge Flag (`#222`):**
  - On an exercise with `jointLoad` (e.g., `Barbell Bench Press`), tap **Flag Joint Twinge** from the `⋮` Exercise tab or Exercise Settings.
  - Confirm loaded joints are pre-selected with a warning badge, select duration (`1d` / `3d` / `7d` / `14d` / `Until cleared`), and verify **Joint-Safe Alternatives** filters out all selected + existing avoided joints.
  - Tap **Flag & Swap to ...**, verify the amber `Protecting: ...` banner appears at the top of the logger, confirm **Planner** and **Swap** respect the flag, and tap **Undo Swap** on the snackbar to verify swap rollback.
  - Open **Settings → Defaults & 1RM**, verify active timed flags show remaining days (`Xd left`) with a 1-tap clear chip (`×`), and verify expired entries auto-prune on reload.
  - Run `flutter test test/providers/timed_avoid_joints_test.dart test/ui/logger_options_and_set_removal_test.dart`.

## Visual Craft, Distance Mode & Opt-In Gym Gestures (M21 Wave C: #228, #229, #257)
- [ ] **Color-Coded Plate-Stack Graphics & Completion Pulse (`#228`):**
  - Open **Plate Calculator** on a barbell lift (e.g., `225 lb` or `100 kg`) and verify proportional color-coded bumper plates render mirrored on both sides of the bar (blue `45 lb`, red `25 kg`, yellow `15 kg`, green `10 kg`, etc.).
  - Confirm compact single-sleeve plate graphics appear inline in **Focus** and **Wallboard** plate pills, and hide cleanly for empty bar / dumbbell / bodyweight lifts.
  - Complete a set in **Focus**, **Wallboard**, **List**, and **Card** and verify the snappy check pulse / `★ PR` badge pop; verify enabling OS **Reduce Motion** (`disableAnimations: true`) snaps instantaneously with zero animation.
- [ ] **10-Foot Ambient Distance Mode (`#229`):**
  - Tap the fullscreen icon (`Icons.fullscreen`) in the logger AppBar or Wallboard header, or pick **Distance (10ft)** in the `⋮` **View & HUD** tab.
  - Confirm giant tabular-figure **Load × Reps** (with mirrored plate graphic) renders when idle, switches to giant **Rest countdown** (`+15s` / `SKIP REST`) during rest, and renders the giant **WOD clock** during active conditioning blocks.
  - Verify oversized `72dp+` Prev / Complete / Next buttons, auto keep-screen-on while active, and clean return to Wallboard (wide) or Focus (phone) via **Exit Distance**.
- [ ] **Opt-In Gym Gesture Shortcuts (`#257`):**
  - Verify **Gym Gesture Shortcuts (Focus & Wallboard)** defaults **OFF** in **Settings → Preferences** and `⋮` **View & HUD**; confirm swiping/double-tapping the active card does nothing while off.
  - Toggle **Gesture Shortcuts** ON and confirm fast horizontal swipes advance/rewind sets, double-tapping the card completes the set, and the 1-line hint caption appears inside the card.
  - Run `flutter test test/ui/plate_stack_and_distance_mode_test.dart test/ui/gesture_shortcuts_test.dart`.

## Unified "Today" Dashboard & Coaching Loop (M21 Wave D: #219, #268, #269, #270, #271, #275)
- [ ] **Weekly Consistency Rings & Adherent Weeks (`#268`):**
  - Confirm **Log Home** displays the weekly consistency ring (`X/Y`), adherent-week streak label (does not break mid-week), and 8 mini week-status circles.
  - Tap the `X/wk` target chip, change `weeklyDaysTarget` (1–7), and verify the ring ratio updates and persists across restarts.
- [ ] **Auto 'Welcome Back' Re-Entry Ramp (`#269`):**
  - When the most recent completed workout is `>= 10` days ago, verify the amber **Welcome Back** card appears on **Log Home** with **Apply −10% / −1 Set Ramp** and **Dismiss**.
  - Starting a **planned** workout also offers the ramp dialog; applying scales uncompleted working sets down by 10% (rounded to `2.5 lb` / `1.25 kg`), trims 1 trailing working set on lifts with `>= 3` sets, and supports **Undo**.
- [ ] **1-Line 'Coach Note' Rationale (`#270`):**
  - On an exercise with prior history, verify the 1-line tinted `Coach: ...` pill renders below `GymSetupNotePill` in **Focus** and **Wallboard** modes.
  - Toggle **Coach Notes on Exercise Cards** OFF in **Settings → Defaults & 1RM** and confirm the pill hides immediately.
- [ ] **Goals Tracker & Archived Mesocycle Report Cards (`#271`):**
  - Open **Goals & Mesocycle Reports** from **Log Home** or **Trends**.
  - Add `lift_e1rm`, `weekly_workouts`, `bodyweight`, and `custom` goals; confirm live progress bars update and `custom` goals toggle achieved via checkbox.
  - Switch to **Mesocycle Reports**, tap **Archive Current Block**, and verify workouts, adherence %, tonnage, PRs, and top lift e1RM deltas persist under `mesocycle_reports_v1`; verify **Next Block** navigates to `/plan`.
- [ ] **PR & Goal Milestone Celebration Card (`#275`):**
  - Complete a workout that hits a PR or crosses an active goal and confirm **New Milestone Unlocked!** renders inside **Post-Workout Replay** (respecting Reduce Motion). Confirm it hides cleanly when 0 PRs and 0 goals are hit.
- [ ] **Unified Tablet-First 'Today' Dashboard (`#219`):**
  - On wide screens (`>= 840dp`), confirm the 2-column layout (Resume → Weekly Consistency → Calendar → collapsible Today's Macros on left; Welcome Back → Goals strip → Selected-day workouts on right) and compact stacked order on phones.
  - Tap **Today's Macros** header to collapse/expand and verify state persists; tap **Log Meal** to jump to `/meals`.
  - Run `flutter test test/engine/coaching_engine_test.dart test/providers/coaching_provider_test.dart test/ui/dashboard_and_celebration_test.dart`.

## Catalog Depth, Progression Chains, Glossary & Anatomical Muscle Map (M21 Wave E: #238, #237, #139, #227)
- [ ] **Unselectable Audit, Family Grouping & Acronym Search (`#238`):**
  - Confirm `python3 tools/validate_exercise_seed.py` passes (`557` exercises; `113` promoted to `selectable=TRUE`, `113` Olympic/skill/rehab/niche kept `FALSE`).
  - In **Catalog**, toggle **Group by Family** ON (with empty search) and confirm collapsible `ExpansionTile` groups render with member counts; search acronyms (`rdl`, `ohp`, `db`, `bb`, `kb`, `bss`, `cgbp`) and confirm matching lifts appear.
- [ ] **Progression & Regression Chains (`#237`):**
  - Open **Swap Exercise** in the logger and **Catalog → Exercise Detail**; toggle `Similar | Easier | Harder` segmented tabs and verify equipment/joint filters apply across all 3 directions.
- [ ] **Offline Training Guide & Glossary (`#139`):**
  - Open **Training Guide & Glossary** from the **Catalog** AppBar (`Icons.menu_book_outlined`) or **Settings → Preferences**; verify search (e.g., `MRV`, `RIR`) and category filter chips (`Effort & Progression`, `Volume Landmarks`, `Movement Patterns`, `Conditioning Formats`, `Data & Sync`).
- [ ] **Interactive Vector Anatomical Muscle Map (`#227`):**
  - Open **Catalog → Exercise Detail** and confirm anterior + posterior vector map highlights primary vs secondary muscles with legend.
  - Open **Trends**, verify the **7-Day Muscle Volume Map** renders color-coded vs `MV/MEV/MAV/MRV`, tap any muscle region (front or back), and confirm exact effective sets, landmarks, and recent exercises appear below.
  - Confirm the anatomical muscle map is **not** mounted inside live workout logger cards (`Focus`, `Wallboard`, `Distance`).
  - Run `flutter test test/engine/progression_chain_test.dart test/ui/anatomical_muscle_map_and_glossary_test.dart`.

## Accessibility, Gym Daylight Theme, Per-Gym Auto-Theme & Native Polish (M21 Wave F: #273, #277, #272, #274, #276, #230)
- [ ] **High-Contrast 'Gym Daylight' Light Theme (`#273`):**
  - Open **Settings → Preferences**, set **Theme Mode** to **Light**, and switch **Light Palette** to **Gym Daylight**.
  - Verify crisp `#FFFFFF` cards, `#0B0F14` primary ink, `1.5px` card borders, and darkened high-contrast accent colors across every accent chip (`blue`, `red`, `yellow`, `green`, `orange`, `purple`, `white`).
- [ ] **Opt-In Per-Gym Auto-Theme Switcher (`#277`):**
  - Leave **Auto-Switch Theme by Gym** **OFF** in **Settings → Preferences** with **Theme Mode** on **System Default**, assign a theme preset to a gym profile in **Settings → Equipment Profiles**, and verify the app theme does **not** change unexpectedly.
  - Enable **Auto-Switch Theme by Gym**, switch between two gym profiles with different presets (e.g., `Light · Gym Daylight` vs `Dark · OLED Black`), and confirm the app theme updates immediately.
  - Delete a custom gym profile with a preset assigned and confirm its override is cleared cleanly.
- [ ] **Opt-In Status Icons / Colorblind Aid (`#272`):**
  - Verify **Status Icons (Colorblind Aid)** defaults **OFF** in **Settings → Preferences**.
  - Toggle it **ON** and verify shape icons appear alongside color cues in `FatigueBudgetStrip`, `FatigueBudgetSheetContent` (session zone badge + muscle rows), `ReadinessCheckInDialog` score pill, and **Trends** (`_WeeklyMuscleMapCard` selected-muscle banner and `MuscleRingsGridChart`).
- [ ] **Visual Screen-Edge Pulse on Timer Completion (`#274`):**
  - Start a short rest timer and let it finish; verify a non-blocking colored border pulse flashes around the screen edges (`primary` for rest complete, green for WOD complete, amber for WOD phase change) without blocking taps.
  - Enable OS **Reduce Motion** and verify it falls back to a steady 600ms high-contrast border flash instead of pulsing.
  - Toggle **Visual Screen-Edge Pulse** **OFF** in **Settings → Defaults & 1RM** and verify no border flash triggers.
- [ ] **Semantics Annotations & `48×48dp` Touch-Target Audit (`#276`):**
  - Inspect `RestTimerBar`, `ActiveTimerMiniBar`, `FatigueBudgetStrip`, `MonthCalendarCard`, and logger row controls with TalkBack/VoiceOver and confirm clear labels, live-region announcements on rest countdowns, month navigation tooltips (`Previous month` / `Next month`), and comfortable `>= 48×48dp` hit targets.
- [ ] **Calendar Drag-Drop Rescheduling & macOS `PlatformMenuBar` (`#230`):**
  - On **Log Home**, long-press (250ms) a `SessionSummaryCard` and drag it onto a different day cell in `MonthCalendarCard`; verify hover highlight (`primaryContainer` + `2px` border), session move, selected date update, and 5-second **Undo** `SnackBar`.
  - Confirm dropping onto the session's current date is rejected.
  - On macOS desktop, verify the native menu bar displays **Fitness Trainer** (About, Preferences `⌘,`, Quit), **Navigate** (`⌘1`–`⌘7`, Command Palette `⌘K`), and **View** (Toggle Command Palette `⌘K`).
  - Run `flutter test test/ui/theme_and_gym_auto_switch_test.dart test/ui/a11y_semantics_and_targets_test.dart test/ui/calendar_drag_drop_test.dart`.

## OS Keychain Boundary, Biometric App Lock & Session Exporters (M22 Wave A: #242, #243, #246)
- [ ] **OS Keychain Secret Boundary & Redaction (`#242`):**
  - Confirm secrets flow strictly through `SecureSecretStore` / `KeychainSecretStore` (Android Keystore with `encryptedSharedPreferences: true`; macOS Keychain with `keychain-access-groups` entitlement).
  - Verify `DiagnosticLogService` masks `AIza...`, `sk-...`, `sk-ant-...`, `Bearer ...`, and `x-api-key` / `authorization` tokens with `[REDACTED]`.
  - Confirm `DriftDataRepository.exportSnapshot()` strips any rogue `user_settings` keys containing `secret`, `api_key`, `apikey`, `token`, or `password`.
- [ ] **Optional Biometric / Device-Passcode App Lock (`#243`):**
  - Verify **Settings → Data & Backup → Privacy & Security → App Lock (Biometrics / Passcode)** defaults **OFF** and stays disabled with `"No device lock screen configured"` on unsupported devices.
  - On a device with biometrics/PIN/passcode, enable App Lock (requires live verification), pick a grace period (`Now` / `1 min` / `5 min` / `15 min`), background the app shorter than grace (stays unlocked), then longer than grace (locks with opaque `AppLockOverlay` and prompts OS auth on resume).
  - Confirm cold launch while enabled starts locked and obscures workout/bodyweight/meal data underneath.
- [ ] **CSV & Obsidian Markdown Session Exporters (`#246`):**
  - In **Settings → Data & Backup → Export Training Data**, toggle `All time` / `Last 30 days`, export **CSV**, and verify RFC-4180 escaping (commas, quotes, newlines), unit conversion (`lb`/`kg`, `mi`/`km`), and chronological ordering.
  - Export **Obsidian Markdown** as both a **Single .md File** and a **Vault Folder** (`YYYY-MM-DD-<slug>.md`, collision-disambiguated), verifying YAML frontmatter, sanitized `[[wikilinks]]`, summary callout, conditioning metadata, and `★ PR` flags.
  - Open a completed session's `⋮` menu on **Log Home** and test **Export as Markdown (.md)** (including clipboard fallback) and **Export as CSV (.csv)**.
  - Run `flutter test test/services/secure_secret_store_test.dart test/services/app_lock_controller_test.dart test/engine/session_export_engine_test.dart`.

## Fuzz Suites, Headless Engine Harness & Standalone CLI (M22 Wave B: #267, #265, #279)
- [ ] **Decoupled `EngineDefs` & Seeded Fuzz Suites (`#267`):**
  - Confirm `StaticDataLoader.loadEngineDefs()` and `EngineDefs.loadFromDirectory(...)` produce identical deterministic outputs without pulling Flutter UI imports into pure-Dart runners.
  - Run `flutter test test/engine/planner_fuzz_test.dart test/engine/plate_inventory_fuzz_test.dart` and verify all seeded planner (`160+60`) and plate-inventory (`520`) runs pass invariants (including bounded stock, unachievable loads, and `resolvedWeight` matching summed plates).
- [ ] **Headless Engine Harness & Full E2E Loops (`#265`):**
  - Run `flutter test test/e2e/e2e_training_loop_test.dart` and verify the full end-to-end training loop (`plan → schedule → log → PR/e1RM → progression → replay`) and 2-device sync/tombstone round-trip pass cleanly.
- [ ] **Standalone Pure-Dart `ft-cli` (`#279`):**
  - From `flutter_app/`, verify `dart run bin/ft_cli.dart --help` runs standalone with zero Flutter imports.
  - Test `dart run bin/ft_cli.dart` commands against repository assets/sample backup JSON and run `flutter test test/cli/ft_cli_runner_test.dart`.

## Adaptive Engine, Conditioning Pacer & Offline Nutrition (M22 Wave C: #290, #285, #284, #214, #288)
- [ ] **Swap & Busy-Gym Load Translation (`#290`):**
  - Open **Swap Exercise** or **Busy Gym Re-Router** on a strength exercise with a logged weight (e.g., `Barbell Bench Press` at `185 lb`).
  - Confirm candidate chips show translated load previews (preferring prior history first, otherwise converting barbell ↔ dumbbell/Smith/cable/unilateral while respecting `countBoth`, snapping cleanly to the active plate inventory).
  - Apply the swap and confirm the replacement working sets adopt the translated load (or clear cleanly for bodyweight lifts).
- [ ] **Intra-Session Autoregulation (`#285`):**
  - Enable **Intra-Session Autoregulation** in **Settings → Defaults & 1RM** (defaults **OFF**).
  - Complete a working set with `RIR >= target + 2` (or `<= target - 1.5` / failure) and confirm the dismissible Autoregulation banner offers a weight bump or drop for remaining incomplete working sets with **Apply** / **Dismiss** and **Undo**.
  - Verify warm-up sets, drop-set children, sets missing RIR, and zero-load sets never trigger suggestions.
- [ ] **Conditioning Ghost Pacer & EMOM Work/Rest Splits (`#284`):**
  - Run a previously completed `For Time`, `RFT`, or `AMRAP` benchmark in **Timer Mode** and verify the **Ghost Pacer** pill compares live pace/rounds against the prior benchmark.
  - Run an **EMOM** block, tap **Minute Done (Xs)** during each interval, confirm avg work/rest split metrics update live and persist on the block notes (`[emom_splits:[...]]`), and verify **Post-Workout Replay** renders the **Conditioning & Benchmarks** section with PR badges.
- [ ] **Offline Food Staples Catalog & Barcode Cache (`#214`):**
  - Open **Meals → Add Meal**, search offline staples across categories (`protein`, `dairy`, `carbs`, `fats`, `fruit_veg`, `supplements`, `prepared`), adjust serving chips (`0.5×`, `1×`, `1.5×`, `2×`), and confirm macros scale accurately offline.
  - Test barcode lookup dialog against a cached/offline staple code and verify custom lookups cache locally under `custom_food_barcodes`.
- [ ] **Adaptive TDEE & Fatigue-Budget Coupling (`#288`):**
  - Open **Meals** and verify the **Adaptive TDEE** card renders `Cut` / `Maintain` / `Lean Bulk` mode selection, reports data readiness (requires `>= 7` logged days ≥500 kcal & `>= 4` weigh-ins over `>= 10` days), and exposes 1-tap **Apply Suggested** once ready.
  - Confirm **Trends** supports the new **Nutrition** card metrics (`calories`, `protein`, `macro_adherence`, `adaptive_tdee`), and verify **Live Fatigue & MRV Budget** shows a nutrition recovery-budget badge when the TDEE multiplier differs from `1.0`.
  - Run `flutter test test/engine/load_translation_engine_test.dart test/engine/autoregulation_engine_test.dart test/engine/conditioning_pacer_test.dart test/engine/food_staples_and_tdee_test.dart test/ui/wave_c_widgets_test.dart`.

## BYOK AI Coach, Quick-Logger & Weekly Digest (M22 Wave D: #278, #281, #282)
- [ ] **Optional In-App BYOK AI Coach Drawer (`#278`):**
  - Open **AI Coach** from the wide `NavigationRail` bottom sparkle button, compact **More** sheet, or Command Palette (`⌘K` → `Open AI Coach`); verify the unconfigured privacy empty state renders when provider is `Off` and routes cleanly to **Settings**.
  - In **Settings → Preferences → AI Coach (Optional BYOK)**, select `Gemini`, `OpenAI`, `Anthropic`, or `Local Ollama`, paste a key/token, tap **Save to Keychain**, confirm the green `Stored in OS Keychain` badge appears, and verify **Test Connection** succeeds (or displays a `SecretRedactor`-scrubbed error with no leaked keys).
  - Verify `ByokUrlValidator` rejects plain HTTP for cloud providers and public hosts while permitting HTTP Ollama on `localhost`, `127.0.0.1`, `10.0.2.2`, `.local`, and RFC-1918 LAN IPs.
  - Toggle privacy switches (`Workouts & PRs`, `Nutrition & Macros`, `Joint Avoids & Equipment`) and click **Inspect Context** in the drawer header to confirm disabled sections are omitted.
  - Send a quick prompt or custom chat turn (and verify `Cmd+Enter` / `Ctrl+Enter` submits on desktop, copy reply works, and **Clear Chat** resets history).
  - Confirm outbound requests succeed on a fresh macOS build (`com.apple.security.network.client`) and Android build (`INTERNET` permission + `network_security_config.xml`).
- [ ] **Natural-Language Quick-Logger & Custom Saved Foods (`#281`):**
  - In **Meals → Saved Foods**, tap **Save Food** to add a custom item with aliases (e.g., `"Optimum Nutrition Whey"`, aliases `"my whey, protein shake"`, `30g`), tap its chip to log with `0.5×` / `1×` / `1.5×` / `2×` multipliers, and confirm it persists under `user_settings['saved_foods']`.
  - Tap **Quick Log** (`Icons.bolt_outlined`) from **Log Home**, **Meals**, or Command Palette (`⌘K`).
  - **Workout mode:** enter `"bench press 3x8 @ 185lb rir 2\nrdl 135x10, 155x8\nplank 3x60s"`, tap **Parse**, confirm the `Offline` chip appears with matched exercises/sets, verify nothing writes to the DB until **Save to Log** is tapped, and confirm the saved session appears with the active gym profile.
  - **Meal mode:** enter `"breakfast: 2 scoops my whey + 2 eggs + 200g chicken breast"`, tap **Parse**, verify `Saved Food` and `Staple` badges match (including plural `"eggs"` → `"egg"`), adjust meal slot if desired, and tap **Log Meal(s)**.
  - With BYOK configured, enter an unmatched phrase (or tap **Parse with AI**) and confirm `AI est.` items show **Also save to Custom Foods** checkbox with clamped macro ranges.
- [ ] **Weekly Training & Health Digest (`#282`):**
  - Confirm **Weekly Digest** appears on **Log Home** when the most recent completed week has `>= 1` completed workout or logged meals, displaying Sessions, Tonnage delta, PRs, and Protein/Readiness pills plus top focus bullets.
  - Tap the card to open the detail sheet and inspect full **Key Takeaways**, **Personal Records**, **Volume Alerts** (`MRV`/`MEV`), and **Nutrition Summary**; when BYOK is enabled, confirm **Generate AI Coach Summary** is strictly opt-in and caches per `weekKey` (retaining last 4 weeks).
  - Tap **Dismiss (`×`)** on the card and verify it stays hidden for that `weekKey` across restarts.
  - Verify **Weekly Digest Notification** toggle in **Settings → Coaching, 1RMs & Landmarks** defaults **ON** and triggers at most one alert notification per completed ISO week.
  - Run `flutter test test/services/byok_ai_client_test.dart test/engine/quick_log_parser_test.dart test/engine/weekly_digest_engine_test.dart test/ui/wave_d_widgets_test.dart`.

## Settings UX Redesign (6-Category Master-Detail & Instant Search)
- [ ] **Wide Master-Detail (`>= 840dp` — Tablet & macOS):**
  - Open **Settings** and confirm the left sidebar (`280dp`) shows the **Search Settings** box, compact **My Profile** card (`Log Wt` + Workouts/BW/1RMs), and all 6 categories (`Gyms & Equipment`, `Training & Logger`, `Coaching, 1RMs & Landmarks`, `AI Coach (BYOK)`, `Appearance & Accessibility`, `Data, Sync & Security`) with live subtitles.
  - Click each category and confirm the right detail pane (`maxWidth: 820dp`) updates cleanly with category header icon/description and zero overflow.
- [ ] **Compact Phone Hub (`< 840dp`):**
  - On a phone screen (`390×844` or narrower), confirm **Settings** renders as a hub list with Search, **My Profile**, and 6 category rows with chevrons.
  - Tap **Training & Logger** and confirm it pushes a dedicated sub-page with back navigation and all 4 focused cards (`Units & Bar Math`, `Timers & Audio Cues`, `Logger HUD & Ergonomics`, `Joint Safety & Planner Defaults`) without horizontal overflow.
- [ ] **Instant Settings Search & Highlight:**
  - Type `"ollama"`, `"twinge"`, `"trash"`, `"plates"`, or `"rir"` in Search Settings; confirm matching entries show `Category · Subtitle`.
  - Tap a result and verify it clears the search box, switches/pushes into the matching category, scrolls the target card into view, and briefly highlights its border/tint.
- [ ] **Per-Gym Auto-Switch Sync & Searchable 1RM Picker:**
  - In **Gyms & Equipment**, confirm **Auto-Switch Theme by Gym** appears right beside **Per-Gym Theme Preset** and stays synchronized with **Appearance & Accessibility**.
  - In **Coaching, 1RMs & Landmarks → Known 1RM Maxes → + Add**, search for an exercise past the first 50 alphabetically (e.g., `"Romanian Deadlift"`), confirm it filters across the full catalog (including custom exercises), enter a weight, save, and verify it persists after restart.
- [ ] **Deep-Link from AI Coach Drawer:**
  - With AI Coach set to `Off`, open the **AI Coach** drawer and tap **Configure in Settings**; confirm it opens **Settings** directly on **AI Coach (BYOK)** (`/settings?section=aiCoach`).
  - Run `flutter test test/ui/settings_redesign_test.dart test/ui/app_shell_test.dart`.

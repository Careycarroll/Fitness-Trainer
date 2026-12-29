# Fitness-Trainer — 12-Domain Deep Audit & Unconstrained Improvement Blueprint

- **Date:** 2026-12-28
- **Codebase Snapshot:** `flutter_app/` — 76 non-generated Dart files, **26,495 LOC**, 23 test files (~73 test cases), Drift SQLite `schemaVersion = 2`, Flutter SDK `^3.7.0`, Android Tablet + macOS Desktop.
- **Purpose:** Comprehensive, evidence-grounded product, engineering, and strategic audit designed to be fed directly into **multiple specialized AI agents** for deeper critique, RFC generation, and sprint planning. No idea is off the table.

---

## Executive Scorecard (12 Domains)

| # | Domain | Current Score | Status | Top Bottleneck / Opportunity |
| :-: | :--- | :-: | :--- | :--- |
| 1 | **UX & Whole-Health Flow** | 7.5 / 10 | Strong core, siloed health | Workouts, meals, body metrics, and readiness aren't linked into a unified daily health loop |
| 2 | **UI & Visual Craft** | 7.5 / 10 | Tablet-first win | Monolithic screens (`1,100–1,800 LOC`) & dense modals; needs visual hierarchy + micro-feedback |
| 3 | **Engine & Plan Accuracy** | 8.5 / 10 | Best-in-class foundation | `274/557` exercises lack `jointLoad`; custom exercises lack `fatigueCost`/`loadType`; preset `setRamps` expansion |
| 4 | **Functional Catalog** | 6.5 / 10 | Rich but uneven | `226/557` unselectable, `72` missing instructions, `274` missing `jointLoad`, `animations.json` unlinked (`#186`) |
| 5 | **Security & Privacy** | 7.0 / 10 | Offline-by-construction | Android `allowBackup` defaults `true` (plaintext cloud leak); plaintext SAF backups; BYOK key isolation needed |
| 6 | **Data Durability, Sync & Portability** | 6.5 / 10 | Safe local, manual sync | Zero SQLite foreign-key cascades; no conflict-free Android Tablet ↔ macOS sync; manual JSON merge only |
| 7 | **App Speed & Optimization** | 6.0 / 10 | Fast now, scaling risk | **Zero secondary SQLite indexes** (`@TableIndex`); broad Riverpod watches inside 1,500-LOC screens |
| 8 | **Cross-Device & Gym Hardware Ergonomics** | 8.0 / 10 | Strong Android/macOS split | Timers live in RAM only (lost on OS kill); no BLE HR strap or Android foreground service for Doze survival |
| 9 | **Reliability, Testing & Observability** | 6.5 / 10 | Good engine tests, thin UI | 73 tests total; zero Drift migration tests (`v1→v2`); no mid-session crash recovery tests |
| 10 | **Coaching Loop & Adherence Psychology** | 7.0 / 10 | Emerging (`#202`/`#209`/`#198`) | Needs plain-English "why" explanations, travel/illness return ramps, and guilt-free streak resilience |
| 11 | **Accessibility & Environmental Adaptability** | 6.0 / 10 | OLED + scale exist | Red/amber/green MRV & Readiness lack shape/icon redundancy; no high-contrast outdoor/bright-gym mode |
| 12 | **AI Integration, BYOK & CLI Ecosystem** | 3.0 / 10 | Greenfield opportunity | Huge unlock: local Dart `ft-cli`, MCP server, LAN Ollama / BYOK coach, Obsidian vault pipeline (`#217`) |

---

## Domain 1: User Experience & Whole-Health Flow

### What's Working
- Fast workout launch (`LogHomeScreen`, Quick WOD, `⌘K` command palette), 5 logger layouts (`Wallboard`, `Focus`, `List`, `Card`, `Timer`), and new closed-loop pieces (`ReadinessCheckIn`, `FatigueBudgetStrip`, `BusyGymSheet`, `PostWorkoutReplayDialog`).

### Verified Gaps
1. **Whole-health silos:** `MealLogs` (`meals_screen.dart`), `BodyMetrics`, `ReadinessCheckIn`, and `WorkoutSessions` live in separate tabs with no cross-linking (`#214` is still open). You cannot see *today's protein/calorie target* shift on a heavy leg day vs. a rest/deload day.
2. **Pre-workout → In-workout → Post-workout seams:** Starting a session from Calendar vs. Daily WOD vs. Presets uses slightly different creation paths (`_persistGeneratedSessions` vs. `_startNow` in `planner_screen.dart`).
3. **Recovery & wellness blind spots:** Sleep/soreness/energy are manual 1–5 sliders only; no hydration, steps, resting HR, HRV, injury/pain log per joint, or soreness-by-muscle heatmap.
4. **Travel mode is fragmented:** Equipment profiles, Busy Gym lockouts (`#210`), and Time Crunch (`#203`) are separate flows rather than a single **"Travel Mode"** (dates + hotel gym + 30m cap + auto-resume home mesocycle on return).

### High-Impact Improvements
- **Unified "Today" Dashboard (`LogHomeScreen`):** Single morning glance showing Today's Scheduled Workout, Readiness Score, Training-Day vs. Rest-Day Macro Target, 7-Day MRV Traffic Light, and 1-tap `Start Session`.
- **Whole-Health Timeline in Trends:** Overlay Bodyweight + Calorie/Protein Intake + Rolling Tonnage + Readiness Score on one shared time axis so you can see *why* strength stalled (e.g., 10-day calorie deficit + sleep drop).
- **Per-Session Joint/Pain Check:** Optional 1-tap joint flag on a set (`"Left shoulder twinge"`) that automatically prompts to add `shoulder` to `avoidJoints` for the next 7–14 days.

### Moonshot Ideas
- **Travel & Life-Event Auto-Scheduler:** Enter *"Business trip Jan 12–16, hotel dumbbells only, 30 min/day"* → app automatically converts those calendar days into Time Crunch hotel sessions, pauses your main barbell mesocycle, and resumes Week N cleanly when you're home without losing progression state.
- **Morning 15-Second Bio-Brief:** Combine Health Connect sleep/HRV/RHR + yesterday's MRV + today's planned session into one automatic morning readiness recommendation before you even touch a slider.

---

## Domain 2: UI & Visual Craft

### What's Working
- Clean Material 3 dark/OLED blackout themes (`app_theme.dart`), responsive `>= 840dp` tablet Wallboard two-pane layout (`wallboard_mode_view.dart`), tabular numerals (`FontFeature.tabularFigures()`), and giant steppers.

### Verified Gaps
1. **God-widgets hurting maintainability & polish:**
   - `lib/ui/screens/settings_screen.dart` (**1,823 LOC**)
   - `lib/ui/screens/workout_logger_screen.dart` (**1,556 LOC**)
   - `lib/ui/widgets/logger/wallboard_mode_view.dart` (**1,142 LOC**)
   - `lib/ui/screens/planner_screen.dart` (**1,124 LOC**)
2. **Overloaded `⋮` More Modal:** `_openLoggerMoreModal` in `workout_logger_screen.dart` packs View Layout, Gym HUD toggles, 1RM % calculator, 5 Exercise Tools, and 8 Workout actions into one long scrollable dialog.
3. **App launcher polish:** `AndroidManifest.xml` still sets `android:label="fitness_trainer"` (snake_case).
4. **Visual hierarchy on charts & muscle maps:** `TrendsScreen` relies on bar/line charts (`fl_chart`), without an anatomical front/back muscle heatmap showing 7-day MEV/MAV/MRV load at a glance.

### High-Impact Improvements
- **Decompose mega-screens:** Split `settings_screen.dart` into modular section widgets (`gym_profiles_section.dart`, `training_defaults_section.dart`, `backup_section.dart`, `landmarks_section.dart`) and extract `_openLoggerMoreModal` into a dedicated `logger_options_sheet.dart`.
- **Interactive SVG Anatomical Muscle Map:** Tap any muscle (chest, lats, quads, hamstrings) in Trends or Wallboard to see its 7-day effective sets, MRV fill color, and the exact exercises contributing to it.
- **Tactile Set-Completion Micro-Animations:** Subtle pulse/shimmer on PR sets, smooth check-off transitions, and clean visual plate-stack graphics (color-coded bumper plates: red 25kg/45lb, blue 20kg/35lb, yellow 15kg/25lb, green 10kg) in `PlateCalculatorDialog` and Wallboard.

### Moonshot Ideas
- **Ambient Wallboard "Distance Mode":** A toggleable full-screen gym display with 120pt clock, current exercise + color-coded visual barbell plate graphic, and zero chrome—designed to be read from 10 feet away on a tablet stand.
- **macOS Native Polish:** Native macOS menu bar commands (`⌘N` New Workout, `⌘E` Export, `⌘,` Settings), split-view master/detail navigation, and drag-and-drop workout rescheduling directly on the month calendar.

---

## Domain 3: Engine & Plan Accuracy

### What's Working
- Deterministic seeded generation (`SeededRng`, ADR-002), `PlannerEngine`, `ProgressionEngine` (double progression + reactive deloads), `FatigueBudgetEngine`, `ReadinessEngine`, `BusyGymRerouter`, `PresetExpander`, and `WorkoutLogic` (capped Epley 1RM, per-DB `×2` tonnage, `effectiveSetWeight`).

### Verified Gaps
1. **Half the catalog lacks `jointLoad` (`274 / 557` exercises = 49.2%):** `avoidJoints` filtering silently passes exercises with `jointLoad: []` even when they heavily load knees, lower back, or shoulders!
2. **`CustomExercise` metadata blind spot (`tables.dart`):** Custom exercises have **no `fatigueCost`, `jointLoad`, `isCompound`, or `loadType` columns**—they silently default to `fatigueCost = 2`, `isCompound = false`, `jointLoad = []`, breaking inline plate math, fatigue budgets, and joint safety for custom lifts.
3. **Secondary muscle accuracy (`#200`):** `87 / 557` exercises have empty `secondaryMuscles`, and `0.5×` indirect weighting is uniform across all secondary muscles regardless of compound vs. isolation role.
4. **1RM model simplicity:** `WorkoutLogic.estimate1RmKg` uses Epley only (capped at 12 reps) without incorporating logged **RIR** (`effectiveReps = reps + rir`), which systematically underestimates 1RM on submaximal RIR 2–3 sets!
5. **No periodization variety beyond linear MEV→MRV:** Advanced lifters benefit from Daily Undulating Periodization (DUP), Heavy/Light/Medium (HLM), and wave loading.

### High-Impact Improvements
- **RIR-Adjusted e1RM (Brzycki/Epley + RIR):** Compute `e1RM` using `reps + (rir ?? 0)` (capped at 12 total effective reps) so a `225 × 5 @ RIR 3` accurately tracks true strength alongside `225 × 8 @ RIR 0`.
- **Audit & backfill `jointLoad` + `secondaryMuscles`:** Run a deterministic Python validation rule in `tools/validate_exercise_seed.py` flagging any compound exercise with empty `jointLoad` or `secondaryMuscles`.
- **Upgrade `CustomExercise` schema (v3 migration):** Add `fatigueCost`, `loadType`, `isCompound`, and `jointLoadJson` so custom exercises are first-class citizens in every engine.
- **Close `#204` (Home-gym plate inventory & minimal-change warm-ups)** and **`#203` (Time Crunch supersets)** to complete the in-gym math suite.

### Moonshot Ideas
- **Personalized MRV Calibration Engine:** Instead of static MEV/MAV/MRV tables, learn *your* personal recoverable volume per muscle over 3+ mesocycles by correlating weekly sets per muscle against subsequent e1RM progression and readiness/soreness scores.
- **Mesocycle Counterfactual Replay (`#206`):** Offline simulation sandbox where you can test *"What if I ran 5 days Upper/Lower/PPL instead of 4 days, or swapped barbell squats for hack squats?"* and inspect projected weekly MRV, fatigue curves, and session duration before committing.

---

## Domain 4: Functional Catalog

### What's Working
- 557 exercises across 14 movement patterns, 100% `exerciseFamily` coverage (`0` missing), 26 static programs (Top 12 Classic + 13 Jim Stoppani + Complex), CrossFit benchmarks, and mobility flows.

### Verified Gaps
1. **40.6% of exercises are `unselectable` (`226 / 557`):** Users browsing the catalog or searching for swaps/custom templates may wonder why movements are hidden or missing.
2. **`72 / 557` exercises lack instructions** in `assets/data/instructions.json`.
3. **`animations.json` (`61 KB`) is not wired to the catalog (`#186`):** Key mismatch or unported UI renderer means zero exercise animations render in Flutter today.
4. **Missing specialized packs:** Calisthenics skill/leverage ladders (`#205`), kettlebell complexes, cable/machine unilateral variations, and hotel-gym/resistance-band-only progressions.
5. **No in-app Glossary / Guide (`#139`):** Power features like `MEV / MAV / MRV`, `RIR`, `e1RM`, `Myo-reps`, `Cluster sets`, and `Fatigue Budget` have no tap-to-learn inline explainer.

### High-Impact Improvements
- **Complete `instructions.json` to 100% coverage** (fill all 72 gaps with concise 3-step form cues + breathing/tempo cues).
- **Port Exercise Animations (`#186`):** Wire `animations.json` into `ExerciseInfoTab` and `WallboardModeView` (as a lightweight, offline-only vector/SVG or keyframe loop).
- **Exercise Progression & Regression Chains:** Link exercises in a directed graph (e.g., `Incline Push-Up → Push-Up → Ring Push-Up → Weighted Dip`) so `Swap Exercise` can offer **"Make Easier"** and **"Make Harder"** right alongside lateral substitutes.
- **Catalog Curation Audit:** Review the 226 `unselectable` exercises—promote legitimate selectable movements and keep only true internal/composite entries hidden.

### Moonshot Ideas
- **User Media Attachments (100% Local):** Let users attach a short local form-check photo/video clip or personal cue note to any exercise (stored in local app storage, excluded from lightweight JSON backups unless toggled) so you remember your exact cable height, pin setting, or seat notch at your gym!
- **Per-Gym Machine Pin/Seat Memory:** Store `"Seat 4, Pin 3"` per `(exerciseId, equipmentProfileId)` right on the logger card.

---

## Domain 5: Security & Privacy

### What's Working
- **Zero network permissions** in `AndroidManifest.xml` (no `INTERNET` permission) and **App Sandbox enabled with zero network entitlements** in `macos/Runner/Release.entitlements`. Data exfiltration is impossible at the OS sandbox level right now.
- Zero third-party analytics, ads, crash-reporting SDKs, or cloud accounts.

### Verified Gaps
1. **Android Auto Backup Exposure (`AndroidManifest.xml`):** `android:allowBackup` is omitted (defaults to `true` on Android), meaning Android can silently back up your unencrypted `fitness_trainer.sqlite` health database to Google Drive!
2. **Plaintext Auto-Backups (`auto_backup_service.dart`):** Daily JSON backups (`fitness_trainer_backup_YYYY-MM-DD.json`) are written in plaintext to a user-chosen SAF folder (often synced to cloud storage or shared folders).
3. **No App-Level Privacy Lock:** On a shared household tablet, anyone opening the app can read body weight, notes, meal logs, and health metrics.
4. **Future BYOK / AI Key Risk:** Once BYOK or Health Connect (`#217`) is added, introducing `INTERNET` permission changes the threat model—API keys MUST never enter `UserSettings` SQLite or `BackupPayload` JSON.

### High-Impact Improvements
- **Harden `AndroidManifest.xml`:** Explicitly set `android:allowBackup="false"` and configure `android:dataExtractionRules` to exclude `fitness_trainer.sqlite` from cloud/device-transfer auto-backups.
- **Optional Encrypted Backups (`.ftbackup.enc`):** Offer AES-256-GCM + PBKDF2/Argon2 passphrase encryption for `AutoBackupService` and manual exports, keeping plaintext JSON as an explicit opt-in for CLI/Obsidian pipelines.
- **Secure Keychain Boundary (Pre-req for BYOK):** Use `flutter_secure_storage` (Android Keystore / macOS Keychain) for any future API tokens, and add a unit test asserting `BackupPayload.toJson()` never serializes secrets.
- **Optional Biometric / PIN Lock:** Quick FaceID / TouchID / Android BiometricPrompt gate (with a "Keep Unlocked During Active Workout" setting so it never interrupts mid-set).

### Moonshot Ideas
- **Permission-Isolated Companion Architecture:** Keep the core Flutter gym app **strictly offline (zero `INTERNET` permission forever)** and put all network-touching AI/BYOK/cloud-sync features inside an optional companion **local CLI (`ft-cli`) / MCP server** on macOS (or LAN-only Ollama endpoint). That preserves provable zero-telemetry offline security on your mobile/tablet device!

---

## Domain 6: Data Durability, Sync & Portability

### What's Working
- Non-destructive `mergeSnapshot` backup/restore in `DataRepository`, daily auto-backup with 14-day retention (`AutoBackupService`), and explicit Drift `onUpgrade` migration strategy (no destructive `recreateAll`).

### Verified Gaps
1. **Zero Foreign Key Constraints in `tables.dart`:** `AppDatabase.beforeOpen` runs `PRAGMA foreign_keys = ON`, yet `WorkoutBlocks.sessionId` and `LoggedSets.sessionId`/`blockId` do **not** declare `.references(WorkoutSessions, #id, onDelete: KeyAction.cascade)`. Orphan blocks/sets can survive partial deletes or crashes.
2. **No Seamless Tablet ↔ macOS Sync:** Today, moving data between your Android tablet and macOS desktop requires manually exporting/importing JSON backups.
3. **Limited Export Formats:** Only proprietary Backup JSON v2 exists; no CSV dump (for pandas/Excel), no Obsidian Markdown daily/session notes (`#217`), and no FitNotes export (only import mapping exists).
4. **No Soft-Delete / Trash Bin for Sessions:** Deleting a workout is permanent once confirmed.

### High-Impact Improvements
- **Schema v3 Referential Integrity:** Add proper foreign keys with `ON DELETE CASCADE` (or an integrity-check repair utility on startup) plus `updatedAt` timestamps on `WorkoutSessions`, `LoggedSets`, `BodyMetrics`, and `MealLogs` to enable deterministic last-write-wins merging.
- **Folder-Based Sync (Syncthing / iCloud / Nextcloud Friendly):** Write an append-only or per-session JSON delta file (or deterministic timestamped merge file) into the user's chosen sync folder so Android Tablet + macOS automatically stay in sync via Syncthing/Drive **with zero custom cloud server**.
- **Obsidian Markdown Exporter (`#217` Phase 1):** Export completed workouts as clean YAML-frontmatter Markdown notes (`date`, `title`, `tonnage`, `effective_sets`, `readiness`, `prs`, full set tables) directly into your Obsidian vault folder.
- **30-Day Soft-Delete Archive:** Move deleted sessions to `status = 'archived'` before hard purge.

### Moonshot Ideas
- **Local-First CRDT / Event-Log Sync:** Store a compact change-log (`sync_events` table) that syncs cleanly over LAN (mDNS direct tablet ↔ Mac transfer) or Syncthing folder with zero merge conflicts even if you edit a plan on macOS while finishing a workout on Android.

---

## Domain 7: App Speed & Optimization

### What's Working
- Lightweight dependency footprint (`pubspec.yaml` has only 11 runtime packages—no heavy bloat), cached `StaticDataLoader` JSON assets, and wall-clock-anchored rest/WOD timers.

### Verified Gaps
1. **ZERO Secondary SQLite Indexes (`tables.dart`):** Every query on `LoggedSets(sessionId)`, `LoggedSets(exerciseId)`, `WorkoutBlocks(sessionId)`, `WorkoutSessions(date, status)`, `BodyMetrics(date)`, and `MealLogs(date)` performs a **full table scan**. At 3–5 years of data (~50,000+ logged sets), `watchCompletedSetsWithDate()` and `getPriorSetsForExercise()` will noticeably lag!
2. **Unbounded `watchCompletedSetsWithDate()` Stream:** Watched live inside `WallboardModeView`, `liveFatigueBudgetProvider`, and `TrendsScreen`. Every single time you tap `+5 lb` or check off a set, the entire historical completed-sets table re-streams and re-aggregates in Dart on the UI thread!
3. **Broad Rebuilds in 1,500-LOC Screens:** `WorkoutLoggerScreen.build` watches `sessionSetsProvider`, `sessionBlocksProvider`, `recentSessionsProvider`, `appPreferencesProvider`, `exercisePrefsProvider`, and `equipmentProfilesProvider` at the top level, rebuilding the entire scaffold tree on every micro-interaction.
4. **Cold-Start JSON Parsing on Main Isolate:** `exercises.seed.json` (`636 KB`), `instructions.json` (`403 KB`), and `static_programs.json` (`852 KB`) total **~1.9 MB of JSON** decoded synchronously via `jsonDecode` on the main isolate.
5. **SQLite WAL Mode Not Configured:** `AppDatabase.beforeOpen` only sets `PRAGMA foreign_keys = ON`; enabling `PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL;` dramatically reduces write latency on Android flash storage.

### High-Impact Improvements
- **Add Composite SQLite Indexes (Schema v3):**
  - `LoggedSets`: `(sessionId, orderIndex)`, `(exerciseId, isComplete)`, `(blockId)`
  - `WorkoutBlocks`: `(sessionId, orderIndex)`
  - `WorkoutSessions`: `(date, status)`, `(planId, status)`
  - `MealLogs`: `(date)`, `BodyMetrics`: `(date)`
- **Date-Windowed SQL Queries:** Add `watchCompletedSetsSince(String isoDate)` (e.g., 7-day / 21-day window) so `liveFatigueBudgetProvider` and `WallboardModeView` only scan the last 7 days instead of all-time history!
- **Background Isolate JSON Decoding:** Parse `exercises.seed.json`, `instructions.json`, and `static_programs.json` via `Isolate.run(...)` (lazy-loading `static_programs.json` only when the Planner tab opens).
- **Surgical Riverpod `.select(...)`:** Scope watches in `WorkoutLoggerScreen` and `WallboardModeView` so rest-timer ticks and stepper taps only rebuild the active stepper/clock leaf widget, not the entire queue or volume panel.

### Moonshot Ideas
- **Pre-Aggregated SQLite Materialized Summary Views / Triggers:** Maintain a lightweight `weekly_muscle_summary` cache or indexed SQLite view so Trends 1-year charts and 7-day MRV gauges render in `< 2ms` regardless of multi-year history depth.

---

## Domain 8: Cross-Device & Gym-Floor Hardware Ergonomics

### What's Working
- Dedicated Android Tablet Wallboard (`>= 840dp`), Keep Screen On, Volume-Down Set Complete, Haptics, OLED Blackout, system-clock-aligned TTS voiceover, and macOS `⌘K` Command Palette + `⌘1`–`⌘7` shortcuts.

### Verified Gaps
1. **In-RAM Timers Lost on OS Kill (`session_providers.dart` & `wod_timer_provider.dart`):** `RestTimerNotifier._endsAt` and `WodTimerNotifier` state exist only in memory. If Android kills the backgrounded app during a 3-minute rest, the timer vanishes.
2. **Android Doze / Background Audio Reliability:** `AndroidManifest.xml` declares `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_SPECIAL_USE`, yet no foreground service is actively bound during live WOD/rest timers—Android can throttle Dart `Timer.periodic` when the screen locks or you switch to Spotify.
3. **No Bluetooth Heart-Rate Strap Integration (`#217` Phase 2):** Heart-rate-gated rest (e.g., *"Rest until HR drops below 120 bpm"*) is a huge real-world gym upgrade for conditioning and heavy compounds.
4. **No Quick Input for Sweaty/Chalky Hands on Phone/Tablet:** Adjusting RIR or set notes still requires small taps or opening a keyboard.

### High-Impact Improvements
- **Persist Active Timer State in `UserSettings`:** Save `active_rest_timer` (`endsAtEpochMs`, `totalSec`, `nextLabel`) and `active_wod_timer` so timers survive app restarts/kills seamlessly.
- **True Android Foreground Service for Active Workouts:** Keep a persistent lock-screen notification with `+15s / Skip / Complete Set` notification action buttons so you can control rest without unlocking the device.
- **Audio Ducking & Media Coexistence:** Ensure TTS cues cleanly request transient audio focus (`AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`) so Spotify/podcasts duck briefly during `"Next: Back Squat... 3, 2, 1, Go"` and resume automatically.
- **Gesture Shortcuts in Focus/Wallboard Mode:** Swipe right on the active card to complete set, swipe left/right on load to step ±1 increment, long-press Complete to open a radial 1-tap RIR picker (`0, 1, 2, 3, 4`).

### Moonshot Ideas
- **BLE Heart-Rate Strap Auto-Rest & Zone HUD:** Connect directly to any standard Bluetooth GATT Heart Rate monitor (Polar H10, Garmin HRM-Pro, Wahoo TICKR) with zero cloud account—display live BPM + HR Zone on the Wallboard and optionally trigger `"Go"` when HR recovers below your target threshold.
- **Wear OS / Pebble / Bluetooth Clicker Remote:** Use a cheap $10 Bluetooth media shutter button clipped to your belt (or a Wear OS companion tile) to complete sets and advance WOD rounds hands-free while the tablet sits across the gym.

---

## Domain 9: Reliability, Testing & Observability

### What's Working
- 23 test files (~73 test cases), strong pure-engine unit test suite (`planner_engine`, `progression_engine`, `fatigue_budget_engine`, `busy_gym_rerouter`, `workout_logic`, `readiness_engine`), and clean separation of pure `lib/engine/` from UI.

### Verified Gaps
1. **Zero Drift Schema Migration Tests:** No automated test verifies upgrading a real `schemaVersion = 1` SQLite file to `v2` (and future `v3`) without data loss.
2. **Thin UI & End-to-End Flow Tests:** Most screen tests (`workout_logger_test.dart`, `planner_screen_test.dart`, `log_home_test.dart`, `trends_screen_test.dart`) contain only `1` smoke test each.
3. **No Local Crash / Diagnostic Log:** When a user hits an unexpected edge case in the gym, there's no local ring-buffer error log (`Export Diagnostic Log`) to inspect what failed.
4. **Flutter 3.47+ `package:material_ui` Readiness (`#218`):** Tracked as low-priority chore, good to keep on the horizon.

### High-Impact Improvements
- **Golden Drift Migration Test Suite:** Commit a small fixture `v1` SQLite DB and assert `v1 → v2 → v3` upgrades preserve 100% of sessions, sets, settings, and custom exercises.
- **End-to-End Integration Test (`flutter_test`):** Simulate a full real-world loop: *Generate 4-week mesocycle → Schedule → Open Day 1 → Readiness Check-In → Busy Gym Lockout → Log sets → Finish Session → Verify Day 5 planned weights auto-progressed*.
- **Local Ring-Buffer Error Logger:** Capture uncaught Flutter/Zone errors to a capped local file (`last 200 entries`, scrubbed of personal notes/metrics) with a `"Copy Error Log"` button in Settings.
- **CI Workflow (`GitHub Actions`):** Run `flutter analyze && flutter test` + `python3 tools/validate_exercise_seed.py` automatically on every push to `main`.

### Moonshot Ideas
- **Property-Based / Fuzz Testing for `PlannerEngine` & `PlateInventoryEngine`:** Generate 1,000 random combinations of `(style, split, equipmentProfile, avoidJoints, seed, plateInventory)` in CI and assert zero crashes, zero MRV violations, zero avoided-joint leaks, and 100% determinism.

---

## Domain 10: Coaching Loop & Adherence Psychology

### What's Working
- Pre-workout Readiness scaling (`#202`), live Fatigue/MRV guardrails (`#209`), post-workout Replay (`#213`), and closed-loop double progression + reactive deload detection (`#198`).

### Verified Gaps
1. **Opaque "Why" Behind Decisions:** When the engine bumps a weight, trims a set, or recommends a deload, the explanation is currently a short label—lifters stick to plans far better when they see the concise coaching rationale (*"You hit 12/12/12 @ RIR 2 last Tuesday—moving up +5 lb and resetting to 8 reps"*).
2. **No "Return from Break / Illness" Ramp:** Missing 10+ days currently leaves stale planned workouts on the calendar or expects full pre-break weights on Day 1 back.
3. **All-or-Nothing Streak Fragility:** Standard workout streaks break on travel/rest weeks, which demotivates consistency.

### High-Impact Improvements
- **Weekly Consistency Rings (Target Days/Week, Not Daily Streaks):** Measure *"4 of 4 planned sessions hit this week"* and track consecutive **adherent weeks** (with automatic grace for scheduled deloads/travel).
- **Auto "Welcome Back" Detraining Ramp:** If `daysSinceLastCompletedSession >= 10`, offer a 1-tap **"Re-Entry Session (−10% load, −1 set/exercise)"** to avoid brutal DOMS on return.
- **Transparent Coaching Cards:** Surface a 1-line `"Coach Note"` on each exercise in Focus/Wallboard mode explaining today's target (`"Target +1 rep vs. Dec 21"` or `"Deload: keep RIR 4, crisp bar speed"`).

### Moonshot Ideas
- **End-of-Mesocycle Executive Review:** When Week 4/6/8 wraps, auto-generate a 1-page **Mesocycle Report Card** (strength gained per lift, average weekly volume vs. MRV, adherence %, readiness trend, top PRs, and a 1-tap **"Generate Next Mesocycle"** button pre-tuned to your weak/lagging muscle groups!).

---

## Domain 11: Accessibility & Environmental Adaptability

### What's Working
- Adjustable `uiScale`, dark/light/OLED Blackout themes, accent color picker, haptics toggle, and voice/buzzer timer cues.

### Verified Gaps
1. **Color-Only Status Encoding:** MRV bars (`#209`), Readiness tiers (`#202`), and Volume Concerns (`planner_screen.dart`) rely heavily on green/amber/red color coding without distinct icons or pattern markers for colorblind users.
2. **No High-Contrast Bright-Light Theme:** OLED Blackout is awesome for dim garages, but outdoor or brightly lit commercial gyms need a **High-Contrast Daylight** theme with bold borders and dark-on-light typography.
3. **Semantic Labels & Screen-Reader Polish:** Custom steppers (`_GiantWallboardStepper`, `_BigSplitStepper`) and interactive chips lack explicit `Semantics(label: ..., value: ..., hint: ...)` annotations.
4. **Silent-Gym Visual Flash:** When training without earbuds (`timerVoiceEnabled = false`, `timerBuzzerEnabled = false`), the rest timer completion has no prominent screen-edge pulse/flash visible from across the room.

### High-Impact Improvements
- **Redundant Status Encoding:** Pair every MRV/Readiness color with a distinct icon/glyph (`↑ Peak`, `● Normal`, `⚠ Near MRV`, `✕ Over MRV`).
- **High-Contrast Daylight Theme:** Add a dedicated `"Gym Daylight"` theme preset to `AppColorTheme`.
- **Visual Edge-Flash on Timer Completion:** Brief, non-jarring primary-color border pulse on `WallboardModeView` / `TimerModeView` when a rest or WOD interval hits `00:00`.
- **Accessibility Semantics Pass:** Add `Semantics` labels to steppers, set-type badges, and completion buttons, and verify `48×48dp` minimum touch targets everywhere.

### Moonshot Ideas
- **Auto-Brightness / Ambient Theme Switcher:** Tie theme presets to `EquipmentProfile` (e.g., *Home Garage* auto-switches to **OLED Blackout**; *Commercial Gym* auto-switches to **Slate Blue** or **Daylight High-Contrast**).

---

## Domain 12: AI Integration, BYOK & CLI Ecosystem

### What's Working
- Clean, open Drift SQLite database (`fitness_trainer.sqlite`) + well-structured JSON backup schema (`BackupPayload` v2) + deterministic pure-Dart engines.

### Verified Gaps
- Zero external automation, CLI query tooling, MCP server, or optional BYOK AI analysis layer yet.

### High-Impact Improvements (Layered Without Bloating the Gym App)
1. **Standalone Dart CLI (`tools/ft_cli/` or `packages/ft_cli/`):**
   - Reads `fitness_trainer.sqlite` (or a JSON backup) directly on macOS with zero UI overhead:
     - `ft status` — active mesocycle, 7-day MRV table, readiness trend, upcoming session.
     - `ft export obsidian --vault <path>` — batch-export completed sessions to Obsidian Markdown with YAML frontmatter (`#217` Phase 1).
     - `ft export csv --out <dir>` — export sets, tonnage, e1RM, meals, and body metrics for pandas/Excel/BI analysis.
     - `ft plan --style hypertrophy --days 4 --weeks 4 --json` — invoke the exact same pure-Dart `PlannerEngine` from the command line!
     - `ft audit-mrv` / `ft check-deload` — run `FatigueBudgetEngine` and `ProgressionEngine.assessReactiveDeload` headlessly.
2. **Local MCP Server (`ft-mcp`) for AI Agents:**
   - Expose read-only tools (`get_recent_workouts`, `get_muscle_volume_7d`, `get_exercise_history`, `get_readiness_trend`, `simulate_mesocycle`) over MCP so **Gemini, Claude, Antigravity, or your LAN Ollama host (RTX 4070)** can query your real training log directly and answer questions like *"Why did my bench stall in December?"* or *"Draft a 6-week specialization block for lats and rear delts based on my last 90 days."*
3. **Optional BYOK Coach Drawer (Desktop / Post-Workout Only — Never in the Gym HUD):**
   - Point to **local LAN Ollama** (e.g., `http://<lan-host>:11434`, 100% private, zero cloud cost!) or **BYOK Gemini / OpenAI / Anthropic** (keys stored strictly in OS Keychain).
   - Strict read-only context injection: sends a compact, structured JSON summary (last 14 days sets, e1RM deltas, MRV status, readiness, meal macros) and returns structured coaching takeaways or a proposed `PlanRequest` JSON you can preview and approve.

### Moonshot Ideas
- **Natural-Language Workout & Meal Quick-Logger (BYOK / Local Ollama):** Type or dictate *"Bench 185x8, 195x6, 205x5 RIR 1; chicken breast 8oz and 2 cups rice"* → local LLM parses into validated `LoggedSets` / `MealLogs` preview cards with 1-tap Confirm (still 100% offline-capable when pointing at your LAN RTX 4070 Ollama box!).
- **Automated Weekly Obsidian Coaching Digest:** A scheduled macOS script (`ft digest --week`) runs Sunday night, queries `fitness_trainer.sqlite`, sends the compact summary to local Ollama/Gemini, and writes a crisp `Weekly Training & Health Review.md` note directly into your Obsidian vault.
- **Exercise Video Form Critique Pipeline (External / Opt-In):** Drop a lift clip into a watched folder on macOS → external script analyzes bar path / tempo / depth via vision model and attaches a timestamped cue summary back into the session's `notes` field via `ft-cli`.

---

## Addendum: Codebase Blind Spots, 100x Upgrades & Next-Tier Moonshots (2026-12-28 Review)

### 4 Verified Codebase & Audit Blind Spots
1. **Wallboard Mode starves RIR engines (`wallboard_mode_view.dart`):** Both `ProgressionEngine.prescribeNext` and `FatigueBudgetEngine.rirMultiplier` rely on `LoggedSet.rir`, yet `WallboardModeView` only exposes Load/Reps steppers (burying RIR in `onOpenSetSettings`). Add a 1-tap `RIR 0 | 1 | 2 | 3 | 4+` pill strip directly on the Wallboard card.
2. **Divergent 1RM math (`progression_engine.dart` vs. `workout_logic.dart`):** `WorkoutLogic.estimate1RmKg` caps Epley at 12 reps while `ProgressionEngine._estimateEpley1Rm` is uncapped. Unify both onto a single RIR-adjusted e1RM formula (`effectiveReps = min(12, reps + rir)`).
3. **CrossFit / Conditioning missing from Progression & Replay:** `WorkoutBlocks` stores `roundsCompleted`, `extraReps`, `timeCapSec`, and `durationSec`, yet `buildWorkoutReplay`, `ProgressionEngine`, and `Trends` omit conditioning benchmarks, round splits, and work-capacity density.
4. **Domain 5 vs. Domain 12 offline boundary:** Keep the Flutter app strictly offline (zero `INTERNET` permission forever) and isolate all LAN Ollama / BYOK / MCP / Obsidian pipelines inside the macOS `ft-cli` companion layer.

### 100x Feature Upgrades (Beyond Initial 12-Domain Plan)
1. **Live Intra-Session Set-to-Set Autoregulation:** Immediately recalculate remaining sets in the current workout when Set 1 deviates from target RIR (1-tap **Hold load / adjust reps**, **Drop load to hold RIR**, or **Top-set bump**), plus optional rep-drop stop rules.
2. **Conditioning Ghost Pacer & EMOM Work-to-Rest Analytics:** Live PR split comparison with TTS pace callouts on benchmark WODs (Fran, Cindy, Murph, saved AMRAP/For Time templates), 1-tap EMOM **"Done Round"** work-vs-rest tracking, and work-capacity density trends.
3. **3-Axis Fatigue (Local Muscle / Axial-Spinal / CNS) + Exponential Recovery Decay + Personal SFR Leaderboard:** Replace the flat 7-day cliff (`today - 6 days`) with tissue-specific half-life decay curves and rank each exercise's personal Stimulus-to-Fatigue Ratio (e1RM gain per effective set vs. readiness/joint cost) to feed `PlannerEngine` and `BusyGymRerouter`.
4. **Gym-Floor Zero-Friction Physics:**
   - **Live Bar-State Plate-Diff Loader:** Track plates currently loaded on the bar from the prior set and show only the delta (`"+10/side · keep 45 + 25"` or `"Swap 25 → 45"`) directly on the Wallboard.
   - **Station-Aware Supersets (`TimeCrunchEngine`):** Add equipment-station affinity (`same_barbell`, `same_bench_dumbbells`, `same_rack`, `same_cable_stack`) so supersets never require holding two distant stations in a busy gym.
5. **Strength Balance Radar & Actual Rep-Range Strength Profile:** Compute lift-balance ratios (`OHP:Bench`, `Row:Bench`, `Front:Back Squat`, `RDL:Squat`, unilateral L/R) with next-mesocycle prescriptions, and plot real best loads across `1/3/5/8/12RM` vs. the theoretical curve.
6. **Local Adaptive TDEE ↔ Fatigue Coupling (MacroFactor-Style, 100% Offline):** Compute exponential-smoothed expenditure from `BodyMetrics` + `MealLogs`; automatically tighten `FatigueBudgetEngine` (`-10%`) and shift toward load retention during sustained deficits, while dynamically shifting daily carb/calorie targets by today's scheduled session `fatigueCost`.
7. **Zero-Cloud LAN mDNS "Beam & Sync" + Declarative Coach Rules:** Sub-second Tablet ↔ macOS SQLite delta sync over home Wi-Fi (zero internet/cloud) with a macOS **"Beam to Tablet"** action, plus user-editable local if-then coaching rules (`rules.yaml` / UI).

### Next-Tier Moonshot Concepts (Long-Horizon)
- **Auto-Load Translation on Exercise Swaps:** When `BusyGymRerouter` swaps e.g. Barbell Bench → DB Bench, auto-populate starting load using personal cross-lift ratios (or biomechanical priors) so Set 1 is never a guess.
- **Event / Meet Backwards Taper Planner:** Pick a target date (Murph, 1RM Test Day, 5K/Hyrox) and auto-generate an accumulation → intensification → 10-day taper schedule working backwards.
- **Injury Prehab & Return-to-Load State Machine:** Structured 3-phase tissue protocol (Isometric → Slow-Tempo Eccentric → Graduated 70%/85%/100% Re-Entry) triggered by joint twinge flags instead of binary avoidance.
- **Monte Carlo "Training Twin" Simulator:** 1,000-run offline simulation using your real adherence, travel frequency, and progression variance to project milestone dates (e.g., 315 lb squat) across competing splits.
- **Garage Gym Partner Mode (Split-Screen Wallboard):** Two-lifter shared tablet view with interleaved rest timers and automatic bar-plate diffs between Lifter A and Lifter B.
- **Zero-GPS Gym Auto-Context:** Auto-switch `EquipmentProfile`, plate inventory, and OLED/Daylight theme by Wi-Fi SSID (zero GPS/location permission).
- **Acoustic Cadence & Rep Counter (On-Device Audio, Zero Camera):** Optional mic-based rhythm detection for rower/double-unders/barbell tempo without camera/pose tracking.
- **Offline Mesocycle Executive Posters (SVG/PNG):** Auto-render clean annual/mesocycle visual summaries for your Obsidian vault.

### 100x Prioritization Matrix

| Upgrade | Impact | Effort | Target Wave |
| :--- | :--- | :--- | :--- |
| **Wallboard 1-Tap RIR + Unified RIR-e1RM** | Activates existing progression & fatigue engines | Small (0.5d) | Wave 1 |
| **Live Bar-State Plate-Diff Loader** | Eliminates bar-loading math between sets | Small (1d) | Wave 1–2 (`#204`) |
| **Station-Aware Supersets** | Makes Time Crunch practical in real gyms | Small (1d) | Wave 1–2 (`#203`) |
| **Auto-Load Translation on Swaps** | Zero-guesswork Busy Gym rerouting | Small (1d) | Wave 2 |
| **Intra-Session Set-to-Set Autoregulation** | Real-time load/rep steering mid-workout | Medium (2–3d) | Wave 2 |
| **Conditioning Ghost Pacer + EMOM Splits** | Parity for CrossFit/WOD analytics | Medium (2–3d) | Wave 2 |
| **3-Axis Fatigue + Decay Curves + SFR** | True physiological recovery & exercise ROI | Medium (3d) | Wave 2–3 |
| **Local Adaptive TDEE ↔ Fatigue Coupling** | Closed-loop nutrition ↔ training volume | Medium (3d) | Wave 2 (`#214`) |
| **Strength Balance Radar + Rep-Range Curve** | Automated weakness diagnostics | Medium (2d) | Wave 3 |
| **LAN mDNS "Beam & Sync" + Coach Rules** | Frictionless Tablet ↔ Mac offline ecosystem | Large (4–5d) | Wave 3 |

---

## Multi-Agent Execution Blueprint (How to Feed This Audit to Parallel Agents)

If you feed this document to multiple specialized agents, split the work along **non-overlapping file boundaries** so agents can critique, design RFCs, and produce PRs in parallel without merge conflicts:

| Agent Role | Assigned Domains | Owned Paths / Scope | Primary Deliverables |
| :--- | :--- | :--- | :--- |
| **Agent A — Performance, DB & Security** | Domains 5, 6, 7, 9 | `lib/data/db/`, `lib/data/repositories/`, `lib/services/auto_backup_service.dart`, `android/.../AndroidManifest.xml`, `test/data/` | Schema v3 migration (indexes + FK cascades + `CustomExercise` fields), WAL mode, `allowBackup="false"`, encrypted backup option, date-windowed SQL queries, migration tests |
| **Agent B — Engine & Catalog Accuracy** | Domains 3, 4 | `lib/engine/`, `tools/validate_exercise_seed.py`, `assets/data/exercises.seed.json`, `assets/data/instructions.json`, `test/engine/` | Unified RIR-e1RM, station-aware supersets (`TimeCrunchEngine`), plate-diff math (`#204`), swap auto-load translation, intra-session autoregulator, 3-axis decay fatigue & SFR, strength balance radar, backfill `jointLoad` & instructions, `#186` animations, property/fuzz tests |
| **Agent C — UX, UI, Ergonomics & Accessibility** | Domains 1, 2, 8, 10, 11 | `lib/ui/`, `lib/providers/session_providers.dart`, `lib/providers/wod_timer_provider.dart`, `test/ui/` | Wallboard 1-tap RIR strip & live plate-diff UI, conditioning Ghost Pacer & EMOM splits, decompose mega-screens (`settings_screen`, `workout_logger_screen`), unified Today/Whole-Health + Adaptive TDEE (`#214`), persistent timers + Android foreground service, SVG muscle map, colorblind icons & Daylight theme |
| **Agent D — AI, CLI & Ecosystem** | Domain 12 (+ `#217`) | `tools/ft_cli/`, `packages/ft_mcp/`, Obsidian exporter, LAN mDNS sync, Health Connect / BLE HR prototype | `ft-cli` (`status`, `export obsidian`, `export csv`, `plan`, declarative coach rules), local MCP server for Gemini/Claude/Ollama, optional LAN Ollama / BYOK weekly digest pipeline (strictly outside the offline Flutter app) |

### Recommended Phasing (Highest ROI First)
1. **Wave 1 — Hardening & Quick-Win Unlocks (1–2 days):** Wallboard 1-tap RIR + unified RIR-adjusted e1RM, live bar-state plate-diff loader, station-aware `TimeCrunchEngine` supersets, SQLite indexes + WAL + FK cascades (v3), date-windowed 7-day queries, `AndroidManifest.xml` `allowBackup="false"` + app label fix, backfill `jointLoad` on compound exercises, persist active timers across restarts.
2. **Wave 2 — Autoregulation, Conditioning & Whole Health:** Intra-session set-to-set autoregulator, swap auto-load translation, Conditioning Ghost Pacer + EMOM work/rest splits, `#203`/`#204` UI polish, `#214` Meal Tracker + local Adaptive TDEE ↔ Fatigue coupling, and `#217` Phase 1 (Obsidian Markdown export).
3. **Wave 3 — Physiology Lab, Ecosystem & Polish:** 3-axis decay fatigue + personal SFR leaderboard, Strength Balance Radar + Rep-Range curves, Event Taper Planner, `ft-cli` + local MCP server (LAN Ollama / BYOK), LAN mDNS "Beam & Sync" + declarative coach rules, decompose 1,500-LOC screens, port `#186` animations, and SVG anatomical muscle map.

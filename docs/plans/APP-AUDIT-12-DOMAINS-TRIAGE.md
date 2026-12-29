# Fitness-Trainer — 12-Domain Audit Triage Summary

- **Date:** 2026-12-29
- **Source Audit:** `docs/plans/APP-AUDIT-12-DOMAINS.md`
- **Key Architectural Decisions:**
  - **Standalone Multi-User Friendly:** Do **not** force network traffic through macOS. Optional in-app BYOK AI (Gemini / OpenAI / Anthropic / local LAN Ollama) runs directly on Android and macOS, strictly opt-in, with keys isolated in OS Keychain (`flutter_secure_storage`).
  - **Schema v3 Bundle:** Consolidate `CustomExercises` catalog parity columns, SQLite `ON DELETE CASCADE` foreign keys, `updatedAt`/`deviceId` sync timestamps, per-gym pin/seat setup memory, and composite SQLite indexes + WAL mode into one clean Drift `v2 → v3` migration backed by golden migration tests.
  - **Already Completed Outside Audit:** `#203` (Time Crunch Supersets) and `#204` (Plate Inventory & Warm-Ups) wrapped up.

---

## Master Triage Table

| Domain | Feature / Idea | Verdict | Notes / Conditions |
| :--- | :--- | :--- | :--- |
| **1. UX & Whole-Health** | Unified "Today" Dashboard (`LogHomeScreen`) | **Implement** | Tablet/widescreen 2-column first; collapsible macro card |
| **1. UX & Whole-Health** | Unify Pre-Workout Session Creation Paths | **Implement** | Consolidate `_persistGeneratedSessions` & `_startNow` |
| **1. UX & Whole-Health** | Whole-Health Timeline in Trends | **Nice to Have** | Progressive disclosure (2 series default + opt-in toggles) |
| **1. UX & Whole-Health** | 1-Tap Joint/Pain Twinge Flag → Timed `avoidJoints` | **Implement** | Pair with logger sub-menu redesign + `jointLoad` backfill |
| **1. UX & Whole-Health** | Travel & Life-Event Auto-Scheduler | **Nice to Have** | Manual reschedule/edit works for now |
| **1. UX & Whole-Health** | Morning Bio-Brief (Garmin Sleep/HRV/Body Battery) | **Nice to Have** | Use official Garmin Connect Personal API (not Health Connect) |
| **2. UI & Visual Craft** | Redesign `⋮` Logger Options Sheet & Decompose Mega-Screens | **Implement** | High priority; do UX design pass first |
| **2. UI & Visual Craft** | Fix Android App Launcher Label (`Fitness Trainer`) | **Implement** | Quick win in `AndroidManifest.xml` |
| **2. UI & Visual Craft** | Interactive SVG Anatomical Muscle Map | **Implement** | Trends & Exercise Detail only (keep out of live workout card) |
| **2. UI & Visual Craft** | Set-Completion Micro-Animations & Color-Coded Bumper Plates | **Implement** | Snappy (~150–250ms), respects reduced motion |
| **2. UI & Visual Craft** | Ambient Wallboard "Distance Mode" (10-ft Gym Display) | **Implement** | Add alongside existing logger card/view types |
| **2. UI & Visual Craft** | macOS & Android Tablet Native Polish | **Implement** | Calendar drag-drop (mouse + touch), macOS menu bar, Android large-screen polish |
| **2/8. Added in Triage** | Intuitive Set Removal Across Logger Views | **Implement** | Clear action in redesigned menu + inline remove on uncompleted sets |
| **3. Engine & Accuracy** | Unified RIR-Adjusted e1RM (`WorkoutLogic` + `ProgressionEngine`) | **Implement** | `effectiveReps = min(12, reps + (rir ?? 0))` |
| **3. Engine & Accuracy** | Backfill `jointLoad` (274) & `secondaryMuscles` (87) + Validator | **Implement** | Unblocks Domain 1 Joint/Pain Check |
| **3. Engine & Accuracy** | Align `CustomExercises` SQLite Schema (v3) | **Implement** | Add `fatigueCost`, `loadType`, `isCompound`, `jointLoadJson` |
| **3. Engine & Accuracy** | `#203` & `#204` | **Done** | Already wrapped up |
| **3. Engine & Accuracy** | Periodization Variety (DUP, HLM, Wave Loading) | **Nice to Have** | Deterministic models in `PlannerEngine` |
| **3. Engine & Accuracy** | Personalized MRV Calibration Engine | **Nice to Have** | Must be opt-in toggle and explicitly labeled *Estimated* |
| **3. Engine & Accuracy** | Mesocycle Counterfactual Replay (`#206`) | **Nice to Have** | Existing issue `#206` |
| **4. Functional Catalog** | Fill Remaining 72 Missing Instructions | **Implement** | Flexible step count—fit each movement naturally |
| **4. Functional Catalog** | Exercise Animations (`#186`) | **Nice to Have** | **Redesign from scratch**—do not port generic `animations.json` |
| **4. Functional Catalog** | Progression & Regression Chains (`Similar` \| `Easier` \| `Harder`) | **Implement** | Separate tabs/pills so it doesn't compete with lateral swaps |
| **4. Functional Catalog** | Audit 226 `unselectable` Exercises + Movement-Family Grouping | **Implement** | Keep instant name/acronym search primary |
| **4. Functional Catalog** | Specialized Exercise Packs (`#205`, etc.) | **Toss** | Equipment profiles + daily planner already cover location needs |
| **4. Functional Catalog** | In-App Glossary / Guide (`#139`) | **Implement** | Existing issue `#139` |
| **4. Functional Catalog** | User Media Attachments (Local Form Clips/Photos) | **Toss** | Not needed |
| **4. Functional Catalog** | Per-Gym Machine Pin / Seat Memory | **Implement** | Keyed by `(exerciseId, equipmentProfileId)` |
| **5. Security & Privacy** | Harden `AndroidManifest.xml` (`allowBackup="false"`) | **Implement** | Does not block explicit `AutoBackupService` or sync |
| **5. Security & Privacy** | Optional Encrypted Backups (`.ftbackup.enc`) | **Nice to Have** | Use native OS crypto (`javax.crypto`/`CryptoKit`) to avoid Dart package bloat |
| **5. Security & Privacy** | OS Keychain Secret Storage (`flutter_secure_storage`) | **Implement** | Prerequisite for in-app BYOK; unit-test backup redaction |
| **5. Security & Privacy** | Optional Biometric / Device-PIN App Lock | **Implement** | Opt-in under Security; OS passcode fallback handles recovery |
| **5. Security & Privacy** | Mac-Only Network Companion Architecture | **Toss** | App must work standalone without routing traffic through macOS |
| **6. Data & Sync** | Schema v3 Referential Integrity (FK Cascades + `updatedAt`) | **Implement** | Foundation for multi-device sync |
| **6. Data & Sync** | Safe Folder-Based Automatic Cross-Device Sync | **Implement** | Per-device files + pre-merge local checkpoint + `updatedAt`/tombstone merge |
| **6. Data & Sync** | Multi-Format Exports (CSV + Obsidian Markdown `#217`) | **Implement** | Universal data portability |
| **6. Data & Sync** | 30-Day Soft-Delete Archive (Trash Bin & Sync Tombstones) | **Implement** | Safe recovery without lingering undo banners |
| **6. Data & Sync** | Event-Log/CRDT & Direct P2P Sync (LAN / Nearby / NFC Tap) | **Nice to Have** | Explore after Folder Sync is battle-tested |
| **7. Speed & Perf** | Composite SQLite Indexes + WAL Mode (Schema v3) | **Implement** | Bundle into Schema v3 migration |
| **7. Speed & Perf** | Date-Windowed SQL Queries (`watchCompletedSetsSince`) | **Implement** | Eliminates all-time set stream on live logger taps |
| **7. Speed & Perf** | Background Isolate JSON Decoding + Lazy-Load Programs | **Implement** | `Isolate.run(...)` on cold start |
| **7. Speed & Perf** | Surgical Riverpod `.select(...)` Scoping | **Implement** | Pair with Domain 2 mega-screen split |
| **7. Speed & Perf** | Materialized Weekly Muscle Summary Cache | **Nice to Have** | Only if indexed queries ever measure slow |
| **8. Hardware Ergonomics** | Persist Active Rest & WOD Timers Across OS Kills | **Implement** | Save anchor timestamps in `UserSettings` |
| **8. Hardware Ergonomics** | True Android Foreground Service & Lock-Screen Controls | **Implement** | Prevents Doze throttling; `+15s / Skip / Complete` notification |
| **8. Hardware Ergonomics** | Audio Ducking (`AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`) | **Implement** | Clean music/podcast coexistence |
| **8. Hardware Ergonomics** | Opt-In Gesture Shortcuts (Focus/Wallboard) | **Implement** | Off by default; toggle in Accessibility Settings |
| **8. Hardware Ergonomics** | BLE Heart-Rate Broadcast Auto-Rest & Zone HUD | **Nice to Have** | Standard GATT `0x180D` (Garmin/WHOOP/straps; Apple Watch needs iOS) |
| **8. Hardware Ergonomics** | Bluetooth Clicker & Wearable Remote Controls | **Nice to Have** | Media-key clickers first; watch companion later |
| **8. Added in Triage** | **RIR-Adaptive Rest Timer Auto-Adjustment** | **Implement** | Auto-extend rest when logged RIR < target RIR (pure Dart) |
| **8. Added in Triage** | **Persistent In-App Mini-Timer Bar Across All Views** | **Implement** | Docked bar in root `GoRouter` shell during active timers |
| **8. Added in Triage** | **Android Home-Screen Widgets** | **Nice to Have** | Today's Workout 1-tap launch & weekly glance |
| **9. Reliability & Tests** | Golden Drift Schema Migration Tests (`v1 → v2 → v3`) | **Implement** | Mandatory before Schema v3 ships |
| **9. Reliability & Tests** | Robust E2E Tests + Headless JSON-In/JSON-Out Engine Harness | **Implement** | Mirrors deterministic CLI testing pattern |
| **9. Reliability & Tests** | Local Ring-Buffer Crash & Diagnostic Logger | **Implement** | Scrubbed local log + copy/export in Settings |
| **9. Reliability & Tests** | GitHub Actions CI Workflow | **Toss** | Local `flutter analyze && flutter test` gate before commit suffices |
| **9. Reliability & Tests** | Seeded Property-Based / Fuzz Engine Tests | **Implement** | Restores legacy Kotlin seeded fuzz verification in Dart |
| **10. Coaching Loop** | Weekly Consistency Rings & Adherent Weeks | **Implement** | Replaces fragile daily streaks |
| **10. Coaching Loop** | Auto "Welcome Back" Detraining Ramp (10+ Days Off) | **Implement** | Optional 1-tap `−10% load, −1 set` re-entry prompt |
| **10. Coaching Loop** | Transparent 1-Line "Coach Note" Rationale | **Implement** | Deterministic `ProgressionEngine` rationale on Focus/Wallboard |
| **10. Coaching Loop** | Goals Tracker & Archived Mesocycle Report Cards | **Implement** | Historical archive for trends + 1-tap next mesocycle |
| **10/11. Added in Triage** | Workout Completion & PR / Goal Milestone Celebration Card | **Implement** | Highlighted card inside `PostWorkoutReplayDialog` |
| **11. Accessibility** | Opt-In Colorblind-Safe Status Icons/Glyphs | **Implement** | Toggleable in Accessibility Settings |
| **11. Accessibility** | High-Contrast "Gym Daylight" Light Theme | **Implement** | For bright commercial gyms / outdoor WODs |
| **11. Accessibility** | Visual Screen-Edge Pulse on Timer Completion | **Implement** | Silent-gym cue; toggleable, respects reduced motion |
| **11. Accessibility** | Semantics Annotations & `48×48dp` Touch-Target Pass | **Implement** | TalkBack/VoiceOver + sweaty-hand ergonomics |
| **11. Accessibility** | Opt-In Per-Gym Auto-Theme Switcher | **Implement** | Dedicated toggle in Theme settings, separate from System Default |
| **12. AI, BYOK & CLI** | Optional In-App BYOK AI Coach Drawer | **Implement** | Gemini/OpenAI/Anthropic/LAN Ollama; OS Keychain; outside gym HUD |
| **12. AI, BYOK & CLI** | Standalone Pure-Dart CLI (`ft-cli`) | **Implement** | Extends Domain 9 JSON harness for testing, exports, AI |
| **12. AI, BYOK & CLI** | Local Read-Only MCP Server (`ft-mcp`) | **Nice to Have** | Likely unnecessary once `ft-cli` exists |
| **12. AI, BYOK & CLI** | Natural-Language Workout & Meal Quick-Logger (BYOK) | **Implement** | Editable preview cards + local Saved Foods dictionary |
| **12. AI, BYOK & CLI** | Automated Weekly Training & Health Digest | **Implement** | In-app Home/Dashboard card + optional notification (not Obsidian-bound) |
| **12. AI, BYOK & CLI** | Exercise Video Form Critique Pipeline | **Toss** | Form critique belongs with professionals, not vision AI |
| **Addendum** | Wallboard 1-Tap `RIR 0\|1\|2\|3\|4+` Pill Strip | **Implement** | Toggleable to hide in UI if not wanted |
| **Addendum** | Conditioning / CrossFit Parity (Ghost Pacer, EMOM Splits, Replay) | **Implement** | Full analytics parity for AMRAP / EMOM / For Time |
| **Addendum** | Live Intra-Session Set-to-Set Autoregulation | **Implement** | Opt-in subtle pill when Set 1 deviates from target RIR |
| **Addendum** | 3-Axis Fatigue + Exponential Decay + SFR Leaderboard | **Nice to Have** | Advanced physiology upgrade |
| **Addendum** | Strength Balance Radar & Rep-Range Strength Profile | **Nice to Have** | Trends enhancement |
| **Addendum** | Local Adaptive TDEE ↔ Fatigue Coupling (100% Offline) | **Implement** | MacroFactor-style smoothed TDEE from `BodyMetrics` + `MealLogs` |
| **Addendum** | Declarative Local Coach Rules (`rules.yaml` / UI) | **Nice to Have** | Complements active user features |
| **Addendum (8a)** | Auto-Load Translation on Exercise Swaps | **Implement** | Cross-lift ratios so Set 1 after a swap isn't a guess |
| **Addendum (8b)** | Event / Meet Backwards Taper Planner | **Nice to Have** | Similar to Garmin race taper |
| **Addendum (8c)** | Injury Prehab & Return-to-Load 3-Phase State Machine | **Nice to Have** | Niche recovery flow |
| **Addendum (8d)** | Monte Carlo "Training Twin" Simulator | **Toss** | Over-engineered |
| **Addendum (8e)** | Garage Gym Partner Mode (Split-Screen Wallboard) | **Toss** | Single-user data model |
| **Addendum (8f)** | Zero-GPS Gym Auto-Context (Wi-Fi SSID) | **Toss** | Gyms often lack Wi-Fi; requires GPS |
| **Addendum (8g)** | Acoustic Cadence & Rep Counter (Mic-Only) | **Toss** | Too noisy in real gyms |

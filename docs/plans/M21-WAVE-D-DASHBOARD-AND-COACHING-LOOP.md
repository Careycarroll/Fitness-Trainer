# M21 Wave D — Unified "Today" Dashboard & Coaching Loop

**Milestone:** `M21`  
**Issues Covered:** `#219`, `#268`, `#269`, `#270`, `#271`, `#275`  
**Prerequisite:** M21 Waves A–C complete.

---

## Goal

Transform `LogHomeScreen` into a cohesive, tablet-first **Today** hub backed by deterministic offline coaching feedback—replacing fragile streaks with adherent weeks, explaining every prescription in 1 line, welcoming lifters back smoothly after time off, tracking goals & mesocycle archives, and celebrating PR/goal milestones:

1. **`#268` — Weekly Consistency Rings & Adherent-Week Tracking:** Track weekly workouts against a configurable target (`weeklyDaysTarget`, default `4`) plus an 8-week adherent-week ring trail.
2. **`#269` — Auto 'Welcome Back' Re-Entry Ramp (10+ Days Off):** Detect gaps `>= 10` days since the last completed workout and offer a 1-tap `−10% load, −1 set` re-entry ramp (with Undo).
3. **`#270` — Transparent 1-Line 'Coach Note' Rationale on Exercise Cards:** Surface a deterministic 1-line `ProgressionEngine` rationale right on `FocusModeView` and `WallboardModeView` exercise cards (toggleable in Settings).
4. **`#271` — Goals Tracker & Archived End-of-Mesocycle Report Cards:** Track lift e1RM, weekly workout, bodyweight, or custom goals with live progress, plus archive end-of-mesocycle report cards with a 1-tap **Start Next Mesocycle** button.
5. **`#275` — Workout Completion & PR / Goal Milestone Celebration Card:** Highlight newly hit PRs and crossed goals in a dedicated celebration banner inside `PostWorkoutReplayDialog`.
6. **`#219` — Unified 'Today' Dashboard on `LogHomeScreen` (Tablet-First):** 2-column tablet layout combining Today's workout, Weekly Consistency Rings, Welcome Back prompt, Active Goals strip, and a collapsible Today's Macros card.

---

## Files to Create & Modify

### New Files
- `flutter_app/lib/engine/coaching_engine.dart` (pure-Dart weekly consistency rings, adherent-week streak, 10+ day detraining gap detector, mesocycle report builder)
- `flutter_app/lib/providers/coaching_provider.dart` (Riverpod providers for consistency summary, detraining status, goals CRUD + auto-achievement check, archived mesocycle report cards)
- `flutter_app/lib/ui/widgets/dashboard/weekly_consistency_card.dart` (ring + 8-week adherent trail)
- `flutter_app/lib/ui/widgets/dashboard/today_macros_card.dart` (collapsible Today's Macros summary card)
- `flutter_app/lib/ui/widgets/dashboard/goals_and_reports_sheet.dart` (Goals Tracker + Archived Mesocycle Report Cards UI)
- `flutter_app/test/engine/coaching_engine_test.dart`
- `flutter_app/test/providers/coaching_provider_test.dart`
- `flutter_app/test/ui/dashboard_and_celebration_test.dart`

### Modified Files
- `flutter_app/lib/providers/progression_provider.dart` (add `exerciseCoachNoteProvider` for 1-line rationale)
- `flutter_app/lib/providers/logger_controller.dart` (add `applyReEntryRamp({double loadFactor = 0.90, int trimSets = 1})` with undo)
- `flutter_app/lib/providers/settings_provider.dart` (`weeklyDaysTarget`, `showCoachNotes`, `macrosCardCollapsed`)
- `flutter_app/lib/ui/screens/log_home_screen.dart` (Unified Tablet-First Today Dashboard + Welcome Back ramp prompt)
- `flutter_app/lib/ui/screens/trends_screen.dart` (add Goals & Mesocycle Reports entry card/section)
- `flutter_app/lib/ui/widgets/logger/focus_mode_view.dart` & `wallboard_mode_view.dart` (1-line Coach Note pill)
- `flutter_app/lib/ui/widgets/logger/post_workout_replay_dialog.dart` (PR & Goal Milestone Celebration Card)
- `flutter_app/lib/ui/screens/workout_logger_screen.dart` (pass newly achieved goals into `showPostWorkoutReplay`)

---

## Step-by-Step Implementation Plan

### Step 1 — Pure-Dart `CoachingEngine` (`#268`, `#269`, `#271`)

Create `flutter_app/lib/engine/coaching_engine.dart`:

1. **Weekly Consistency & Adherent Weeks (`#268`):**
   - `WeekConsistencyBucket({required String weekStartIso, required int completedCount, required int targetCount, required bool isAdherent})`
   - `ConsistencySummary({required int thisWeekCompleted, required int weeklyTarget, required int adherentWeekStreak, required int totalAdherentWeeksLast8, required List<WeekConsistencyBucket> last8Weeks})`
   - `CoachingEngine.computeWeeklyConsistency(List<WorkoutSession> sessions, {required int weeklyTarget, DateTime? now})`:
     - Buckets `status == 'completed'` sessions by ISO Monday-start week (`weekday - 1`).
     - Computes `adherentWeekStreak`: counts consecutive adherent weeks walking backward from the current week (if current week is already `>= target`) or from last week (so mid-week never shows `0` while you're still on track!).
2. **Detraining / Welcome Back Detector (`#269`):**
   - `DetrainingStatus({required int? daysSinceLastWorkout, required bool shouldOfferRamp, required double loadMultiplier, required int trimSetsPerExercise})`
   - `CoachingEngine.detectDetrainingGap(List<WorkoutSession> sessions, {DateTime? now, int thresholdDays = 10})`:
     - Finds the most recent `status == 'completed'` session date.
     - If `days >= thresholdDays`, returns `shouldOfferRamp: true`, `loadMultiplier: 0.90`, `trimSetsPerExercise: 1`.
3. **Mesocycle Report Card Builder (`#271`):**
   - `MesocycleReportCard` (JSON-serializable): `id`, `title`, `startDate`, `endDate`, `weeks`, `completedWorkouts`, `adherencePct`, `totalTonnageKg`, `prsHit`, `topLiftDeltas` (`List<({String exerciseName, double startE1rmKg, double endE1rmKg})>`), `archivedAtIso`.
   - `CoachingEngine.buildMesocycleReport(...)`: aggregates completed sessions & sets in `[startDate, endDate]`, computing total tonnage, PR count, adherence %, and top 3 exercise e1RM improvements.

---

### Step 2 — `CoachingProvider`, Goals Tracker & Re-Entry Ramp (`#268`, `#269`, `#271`)

1. **Settings Additions (`flutter_app/lib/providers/settings_provider.dart`):**
   - `int weeklyDaysTarget = 4` (clamped `1..7`)
   - `bool showCoachNotes = true`
   - `bool macrosCardCollapsed = false`
2. **Goals & Report Cards Provider (`flutter_app/lib/providers/coaching_provider.dart`):**
   - Persist in `user_settings` (sync-friendly via Wave A!):
     - `training_goals_v1` → `List<TrainingGoal>` (`id`, `title`, `type`: `'lift_e1rm' | 'weekly_workouts' | 'bodyweight' | 'custom'`, `exerciseId?`, `targetValue`, `currentValue`, `unit`, `deadlineIso?`, `achievedAtIso?`, `createdAtIso`).
     - `mesocycle_reports_v1` → `List<MesocycleReportCard>`.
   - `evaluateAndMarkAchievedGoals()`: checks active unachieved goals against `knownMaxesProvider`, `consistencySummaryProvider`, and `bodyMetricsProvider`; stamps `achievedAtIso` on any newly crossed goals and returns `List<TrainingGoal>` newly achieved so `WorkoutLoggerScreen._finish()` can pass them straight into `showPostWorkoutReplay` (`#275`)!
   - `weeklyConsistencyProvider`: watches `recentSessionsProvider` + `weeklyDaysTarget`.
   - `detrainingStatusProvider`: watches `recentSessionsProvider`.
3. **Re-Entry Ramp Controller (`flutter_app/lib/providers/logger_controller.dart`):**
   - `Future<({int updatedSets, int trimmedSets, Future<void> Function() undo})> applyReEntryRamp({double loadFactor = 0.90, int trimSets = 1})`:
     - Rounds each uncompleted working set's `weightKg` down by `10%` to the nearest `2.5 lb` / `1.25 kg` increment.
     - Trims the last uncompleted working set from exercises with `>= 3` working sets.
     - Returns an exact `undo` closure restoring all original weights and deleted sets.

---

### Step 3 — Transparent 1-Line 'Coach Note' Rationale (`#270`)

1. In `flutter_app/lib/providers/progression_provider.dart`:
   - Add `exerciseCoachNoteProvider = Provider.family<String?, ({String exerciseId, String unit})>((ref, args) { ... })`:
     - Uses `completedSetsInWindowProvider(60)` + `buildExerciseHistorySnapshots` + `mergedExerciseCatalogProvider` + `ProgressionEngine.prescribeNext(...)`.
     - Returns a concise 1-line deterministic note (e.g., `"Coach: +5 lb — hit top reps at RIR 2 last session"` or `"Coach: Hold 185 lb — push from 6 → 8 reps"`), or `null` if no prior history exists.
2. In `FocusModeView` and `WallboardModeView`:
   - Watch `appPreferencesProvider.select((p) => p.showCoachNotes)`.
   - When enabled and `coachNote != null`, render a sleek 1-line tinted pill (`Icons.auto_awesome_outlined` or `Icons.insights_outlined`, max 1 line with ellipsis, tap to open History & Info) right below `GymSetupNotePill`.

---

### Step 4 — PR & Goal Milestone Celebration Card (`#275`)

In `flutter_app/lib/ui/widgets/logger/post_workout_replay_dialog.dart`:
1. Add optional `List<TrainingGoal> achievedGoals = const []` parameter to `showPostWorkoutReplay(...)`.
2. When `data.prs.isNotEmpty || achievedGoals.isNotEmpty`, render a highlighted **Milestone Celebration Card** directly below the hero header:
   - Subtle gold/primary tinted container with crisp border + `Icons.emoji_events` badge.
   - Headline: e.g., `"New Milestone Unlocked!"` / `"${data.prs.length} PR${data.prs.length == 1 ? '' : 's'} & ${achievedGoals.length} Goal${achievedGoals.length == 1 ? '' : 's'} Hit"`.
   - Lists newly achieved `TrainingGoal` titles with checkmark chips + top PR highlights.
   - Uses a subtle 240ms fade+scale entrance animation that skips immediately when `MediaQuery.disableAnimationsOf(context)` is true.
3. In `WorkoutLoggerScreen._finish()`: call `ref.read(trainingGoalsProvider.notifier).evaluateAndMarkAchievedGoals()` right after `ctrl.finishSession()` and pass `achievedGoals` into `showPostWorkoutReplay(...)`.

---

### Step 5 — Unified Tablet-First 'Today' Dashboard (`#219`)

#### 5A. Dashboard Cards
- **`WeeklyConsistencyCard`** (`flutter_app/lib/ui/widgets/dashboard/weekly_consistency_card.dart`):
  - Circular progress ring (`thisWeekCompleted / weeklyTarget`), adherent-week streak label (`"4 adherent weeks"`), and 8 mini week-status circles (filled = adherent, ring = in progress, muted = missed).
  - Tapping the target chip lets the user adjust `weeklyDaysTarget` (1–7 days) right inline.
- **`TodayMacrosCard`** (`flutter_app/lib/ui/widgets/dashboard/today_macros_card.dart`):
  - Watches `mealsByDateProvider(todayIso)` + `appPreferencesProvider` macro targets (`calories`, `proteinG`, `carbsG`, `fatG`).
  - Header shows compact summary even when collapsed (`"Today's Macros · 1,450 / 2,400 kcal · 132g P"`) + expand/collapse chevron persisted via `setMacrosCardCollapsed`.
  - Expanded view shows sleek progress bars for Calories / Protein / Carbs / Fat + 1-tap **Log Meal** (`context.go('/meals')`).
- **`GoalsAndReportsSheet`** (`flutter_app/lib/ui/widgets/dashboard/goals_and_reports_sheet.dart`):
  - Two tabs: **Goals** (add/edit/delete goals, live progress bars, achieved badge) and **Mesocycle Reports** (archived report cards + **Archive Current Block** button + 1-tap **Start Next Mesocycle** → `context.go('/plan')`).

#### 5B. `LogHomeScreen` Layout (`flutter_app/lib/ui/screens/log_home_screen.dart`)
- **Wide / Tablet (`constraints.maxWidth >= 840`):**
  - **Left column (`400dp`):** Resume active workout banner (if any) → `WeeklyConsistencyCard` → `MonthCalendarCard` → `TodayMacrosCard`.
  - **Right column (`Expanded`):**
    - Conditional **Welcome Back** card (only when `detraining.shouldOfferRamp` and not dismissed today): explains the gap (`"${detraining.daysSinceLastWorkout} days since last workout"`) with 1-tap **Apply −10% / −1 Set Ramp** (applies when opening today's planned workout) or **Dismiss**.
    - Compact **Goals & Reports** quick-strip showing active goal count / nearest goal progress + button opening `GoalsAndReportsSheet`.
    - Selected-date header + `SessionSummaryCard` list (or empty-day quick launch).
- **Compact Phone (`< 840dp`):**
  - Resume banner → Welcome Back card (if due) → Selected-day workouts → `WeeklyConsistencyCard` → `TodayMacrosCard` → Goals quick-strip → `MonthCalendarCard`.
- In `LogHomeScreen._openSession()`: if `session.status == 'planned'` and `detraining.shouldOfferRamp` (and not dismissed), offer the **Welcome Back Ramp** dialog right before entering `/session/${session.id}` so it works whether you launch from Today or the Calendar.

---

## Automated Tests

1. **`flutter_app/test/engine/coaching_engine_test.dart`:**
   - Weekly consistency buckets Monday–Sunday accurately, counts adherent-week streaks without breaking mid-week, and returns 8 ordered week buckets.
   - Detraining detector triggers at `>= 10` days and stays silent at `<= 9` days or with zero history.
   - `buildMesocycleReport` calculates tonnage, PR count, adherence %, and top lift e1RM deltas accurately.
2. **`flutter_app/test/providers/coaching_provider_test.dart`:**
   - Adding a `lift_e1rm` goal auto-marks `achievedAtIso` once e1RM crosses target and returns it from `evaluateAndMarkAchievedGoals()`.
   - Archiving a mesocycle report persists cleanly in `mesocycle_reports_v1`.
3. **`flutter_app/test/ui/dashboard_and_celebration_test.dart`:**
   - `WeeklyConsistencyCard` renders ring ratio and adherent-week streak.
   - `TodayMacrosCard` toggles collapsed/expanded state cleanly.
   - `PostWorkoutReplayDialog` renders the Milestone Celebration Card when PRs or `achievedGoals` are non-empty, and omits it when both are empty.

---

## Verification & Ship Checklist

1. **Static analysis & test suite:**
   ```bash
   cd flutter_app && flutter analyze && flutter test
   ```
2. **Commit & push directly to `main`:**
   ```bash
   cd "/Users/careycarroll/Github Projects/Fitness-Trainer" && \
   git add flutter_app/lib/engine/coaching_engine.dart \
           flutter_app/lib/providers/coaching_provider.dart \
           flutter_app/lib/providers/logger_controller.dart \
           flutter_app/lib/providers/progression_provider.dart \
           flutter_app/lib/providers/settings_provider.dart \
           flutter_app/lib/ui/screens/log_home_screen.dart \
           flutter_app/lib/ui/screens/trends_screen.dart \
           flutter_app/lib/ui/screens/workout_logger_screen.dart \
           flutter_app/lib/ui/widgets/dashboard/ \
           flutter_app/lib/ui/widgets/logger/focus_mode_view.dart \
           flutter_app/lib/ui/widgets/logger/post_workout_replay_dialog.dart \
           flutter_app/lib/ui/widgets/logger/wallboard_mode_view.dart \
           flutter_app/test/engine/coaching_engine_test.dart \
           flutter_app/test/providers/coaching_provider_test.dart \
           flutter_app/test/ui/dashboard_and_celebration_test.dart \
           docs/plans/M21-WAVE-D-DASHBOARD-AND-COACHING-LOOP.md && \
   git commit -m "feat(dashboard,coaching): Today dashboard, consistency rings, Welcome Back ramp, Coach Notes, goals & celebrations

- Upgrade LogHomeScreen to a tablet-first 2-column Today Dashboard with collapsible Today's Macros card (#219)
- Add Weekly Consistency Rings & 8-week adherent-week tracking (#268)
- Add 10+ day detraining detection and 1-tap Welcome Back (-10% load, -1 set) re-entry ramp with Undo (#269)
- Surface deterministic 1-line Coach Note rationale on Focus and Wallboard exercise cards (#270)
- Add Goals Tracker & archived End-of-Mesocycle Report Cards (#271)
- Add PR & Goal Milestone Celebration Card inside PostWorkoutReplayDialog (#275)

Closes #219
Closes #268
Closes #269
Closes #270
Closes #271
Closes #275" && \
   git push origin main
   ```

# M21 Wave C — Visual Craft, Distance Mode & Opt-In Gym Gestures

**Milestone:** `M21`  
**Issues Covered:** `#228`, `#229`, `#257`  
**Prerequisite:** M21 Wave B (logger decomposition & `.select()` scoping) complete.

---

## Goal

Elevate in-gym readability and tactile feedback across phone and tablet without adding visual clutter:

1. **`#228` — Set-Completion Micro-Animations & Color-Coded Plate-Stack Graphics:**
   - Render a proportional, IWF/bumper color-coded barbell `PlateStackGraphic` inside `PlateCalculatorDialog` and as a compact visual strip in `FocusModeView` and `WallboardModeView`.
   - Add a snappy (180–220ms) set-completion check pulse & PR badge pop that strictly respects `MediaQuery.disableAnimationsOf(context)`.
2. **`#229` — Ambient Wallboard 'Distance Mode' (10-Foot Gym Display):**
   - Add a dedicated ultra-high-legibility 10-foot display view (`DistanceModeView`) with giant tabular-figure clocks/load readouts (96–132sp), large plate graphic, and oversized `72dp+` tap targets—available alongside Wallboard/Focus/List/Card/Timer and auto-keeping the screen awake while active.
3. **`#257` — Opt-In Gesture Shortcuts in Focus & Wallboard Modes:**
   - Add an **off-by-default** `gestureShortcutsEnabled` preference enabling velocity-gated horizontal swipe (`Prev`/`Next` set) and double-tap (`Complete Set`) on the active card in `FocusModeView` and `WallboardModeView`.

---

## Files to Create & Modify

### New Files
- `flutter_app/lib/ui/widgets/logger/plate_stack_graphic.dart` (color-coded bumper plate-stack widget + plate color helper)
- `flutter_app/lib/ui/widgets/logger/animated_complete_button.dart` (reduced-motion-aware set completion pulse widget)
- `flutter_app/lib/ui/widgets/logger/distance_mode_view.dart` (10-foot ambient gym display)
- `flutter_app/test/ui/plate_stack_and_distance_mode_test.dart`
- `flutter_app/test/ui/gesture_shortcuts_test.dart`

### Modified Files
- `flutter_app/lib/providers/settings_provider.dart` (`gestureShortcutsEnabled`, default `false`)
- `flutter_app/lib/ui/widgets/settings/settings_preferences_tab.dart` (or `settings_screen.dart` — add Gesture Shortcuts toggle under Gym Ergonomics / Accessibility)
- `flutter_app/lib/ui/widgets/logger/plate_calculator_dialog.dart` (embed live `PlateStackGraphic`)
- `flutter_app/lib/ui/widgets/logger/focus_mode_view.dart` (compact `PlateStackGraphic`, `AnimatedCompleteButton`, opt-in swipe/double-tap gestures)
- `flutter_app/lib/ui/widgets/logger/wallboard_mode_view.dart` (compact `PlateStackGraphic`, `AnimatedCompleteButton`, opt-in swipe/double-tap gestures, quick Distance Mode launch button)
- `flutter_app/lib/ui/widgets/logger/list_mode_view.dart` & `card_mode_view.dart` (snappy completion icon pulse respecting reduced motion)
- `flutter_app/lib/ui/widgets/logger/logger_options_sheet.dart` (add `Distance` layout chip + `Gesture Shortcuts` HUD toggle)
- `flutter_app/lib/ui/screens/workout_logger_screen.dart` (add `LoggerViewMode.distance` routing + auto keep-screen-on while in Distance Mode)

---

## Step-by-Step Implementation Plan

### Step 1 — Color-Coded Plate-Stack Graphic & Micro-Animations (`#228`)

#### 1A. `PlateStackGraphic` (`flutter_app/lib/ui/widgets/logger/plate_stack_graphic.dart`)
1. Pure helper `Color plateColorFor(double weight, String unit)` + `double plateHeightFactor(double weight, String unit)`:
   - **kg (IWF standard):**
     - `25.0` → `#D9383A` (Red), height `1.0`
     - `20.0` → `#2563EB` (Blue), height `0.96`
     - `15.0` → `#EAB308` (Yellow), height `0.86`
     - `10.0` → `#16A34A` (Green), height `0.76`
     - `5.0` → `#E5E7EB` (White/Silver, dark text), height `0.62`
     - `2.5` → `#374151` (Charcoal), height `0.50`
     - `1.25` / fractional → `#9CA3AF` (Chrome), height `0.42`
   - **lb (Gym bumper standard):**
     - `55.0` → `#D9383A` (Red), height `1.0`
     - `45.0` → `#2563EB` (Blue), height `0.96`
     - `35.0` → `#EAB308` (Yellow), height `0.86`
     - `25.0` → `#16A34A` (Green), height `0.76`
     - `10.0` → `#E5E7EB` (White/Silver), height `0.60`
     - `5.0` → `#D9383A` (Red change plate), height `0.48`
     - `2.5` / fractional → `#4B5563` (Charcoal), height `0.40`
2. Widget `PlateStackGraphic`:
   - Props: `List<double> perSidePlates`, `String unit`, `double maxHeight = 44`, `bool showLabels = true`, `bool mirrored = false` (mirrored draws both sides of the bar for `PlateCalculatorDialog` & `DistanceModeView`; single-sleeve draws collar + right side for compact inline strips).
   - Renders a metallic horizontal bar shaft (`height: maxHeight * 0.16`, `borderRadius: 4`), collar block, and rounded plate rectangles sorted heaviest-to-lightest outward with crisp border contrast (`Colors.black26`) and readable plate numbers when `showLabels && maxHeight >= 34`.
   - Include a convenience factory `PlateStackGraphic.fromLoad({required double totalWeightDisplay, required String unit, required List<String> equipment, GymPlateInventory? inventory, ...})` using `PlateInventoryEngine.solveLoad(...)` (returning `SizedBox.shrink()` if empty or non-barbell).
3. Embed `PlateStackGraphic`:
   - **`PlateCalculatorDialog`:** Show `PlateStackGraphic(perSidePlates: _perSide, unit: widget.unit, maxHeight: 54, mirrored: true)` directly below the total weight display.
   - **`FocusModeView` & `WallboardModeView`:** Render a compact single-sleeve `PlateStackGraphic` (`maxHeight: 26, showLabels: false`) inline next to the existing `plates` text inside the tappable plate-loader pill.

#### 1B. `AnimatedCompleteButton` (`flutter_app/lib/ui/widgets/logger/animated_complete_button.dart`)
- Props: `bool isComplete`, `bool isPr`, `VoidCallback onPressed`, `double minHeight = 48`, `String? completeLabel`, `String? incompleteLabel`.
- Checks `final reduceMotion = MediaQuery.disableAnimationsOf(context);`.
- When `isComplete` flips `false → true` and `!reduceMotion`:
  - Plays a crisp `190ms` scale bounce (`1.0 → 1.04 → 1.0`, `Curves.easeOutBack`) and color fill transition to `#2EA043` / `scheme.primary`, plus an optional gold `★ PR` badge pop if `isPr == true`.
- When `reduceMotion == true`: uses `Duration.zero` (instant state update, zero motion).
- Also export a compact `AnimatedCompleteIcon` (`200ms` scale pulse on `Icons.check_circle` vs `Icons.radio_button_unchecked`, zero-duration under reduced motion) for `ListModeView`, `CardModeView`, and `WallboardModeView`'s right-pane queue rows.

---

### Step 2 — Ambient Wallboard 'Distance Mode' (10-Foot Gym Display) (`#229`)

#### 2A. Create `DistanceModeView` (`flutter_app/lib/ui/widgets/logger/distance_mode_view.dart`)
A `ConsumerWidget` watching `restTimerProvider` and `wodTimerProvider`:
- **Top Bar (compact):**
  - Left: Exercise name (`headlineMedium`/`displaySmall`, bold, max 2 lines) + `SET X OF Y` pill + active `GymSetupNotePill` if set.
  - Right: `Exit Distance` outlined pill button (returns to Wallboard on wide screens or Focus on compact screens).
- **Center Hero Zone (`Expanded` + `FittedBox(fit: BoxFit.scaleDown)` so it scales cleanly from phones to 12-inch tablets without overflow):**
  - **When WOD timer is active** (for conditioning blocks):
    - Giant `120sp` tabular-figure WOD clock (`wst.displayClock` or `GET READY X`) + `NOW: <movement>` (`titleLarge`) + `NEXT: <movement>`.
  - **When Rest timer is visible (`rest.isVisible`):**
    - Giant `120sp` tabular-figure countdown (`WorkoutLogic.formatClock(rest.remainingSec)`) + `+Xs RIR` badge if `rest.adaptiveDeltaSec > 0` + `LinearProgressIndicator(minHeight: 8)` + `NEXT: ${rest.nextLabel}`.
  - **When Lifting (idle rest timer):**
    - Giant `88–112sp` tabular-figure load × reps (`225 lb × 8` or `45s`) + optional `RIR 2` badge.
    - Directly underneath: large `PlateStackGraphic.fromLoad(..., maxHeight: 52, mirrored: true)` when barbell/plate-loaded so you can read the exact plates from 10 feet away!
- **Bottom Action Dock (`height: 76–84dp`):**
  - Left: `< Prev` (`minSize: Size(96, 72)`)
  - Center (`Expanded`):
    - If `rest.isVisible`: two split buttons — `+15s` and `SKIP REST` (`minHeight: 72`)
    - Else: `AnimatedCompleteButton(minHeight: 72)` (`COMPLETE SET` / `COMPLETED`)
  - Right: `Next >` (`minSize: Size(96, 72)`)

#### 2B. Routing & Auto Keep-Awake (`workout_logger_screen.dart` & `logger_options_sheet.dart`)
- Add `distance` to `enum LoggerViewMode { focus, list, card, timer, distance }`.
- In `LoggerOptionsSheet` → **View & HUD** tab: add a `Distance (10ft)` `ChoiceChip` (`Icons.tv_outlined`).
- In `WorkoutLoggerScreen`:
  - Add a quick `Distance Mode` icon button (`Icons.fullscreen`) in the AppBar (when wide or wallboard) to enter/exit Distance Mode in 1 tap.
  - When entering `LoggerViewMode.distance`, call `_gymHud.setKeepScreenOn(true)`; when leaving Distance Mode, restore `_gymHud.setKeepScreenOn(ref.read(appPreferencesProvider).keepScreenOn)`.
  - Hide `FatigueBudgetStrip` and `RestTimerBar` while in Distance Mode (since Distance Mode renders its own full-bleed clock).

---

### Step 3 — Opt-In Gesture Shortcuts in Focus & Wallboard Modes (`#257`)

1. **Settings State (`flutter_app/lib/providers/settings_provider.dart`):**
   - Add `final bool gestureShortcutsEnabled;` (default **`false`**) to `AppPreferencesState`, serialize in `toPrefsJson()` / `_load()`, and add `setGestureShortcutsEnabled(bool enabled)`.
   - Expose toggle in Settings (`settings_preferences_tab.dart`) labeled **"Gym Gesture Shortcuts (Focus & Wallboard)"** with subtitle *"Swipe left/right to switch sets, double-tap card to complete set"* and in `LoggerOptionsSheet` → **View & HUD** tab.
2. **Gesture Wrapper (`flutter_app/lib/ui/widgets/logger/focus_mode_view.dart` & `wallboard_mode_view.dart`):**
   - Read `gestureShortcutsEnabled` (via `.select((p) => p.gestureShortcutsEnabled)`).
   - When `gestureShortcutsEnabled == true`, wrap the active exercise `Card` in a `GestureDetector`:
     - `behavior: HitTestBehavior.translucent`
     - `onHorizontalDragEnd: (details)`:
       - Require `primaryVelocity != null && primaryVelocity!.abs() >= 350.0` so accidental slow drags never fire.
       - Swipe left (`primaryVelocity! < -350.0`) & `idx < sets.length - 1` → `onChangeFocus(idx + 1)` + light haptic.
       - Swipe right (`primaryVelocity! > 350.0`) & `idx > 0` → `onChangeFocus(idx - 1)` + light haptic.
     - `onDoubleTap`:
       - Calls `onToggleComplete(activeSet)` + medium haptic (when `hapticsEnabled`).
   - When `gestureShortcutsEnabled == false`, do **not** attach `onHorizontalDragEnd` or `onDoubleTap` at all (zero accidental triggers).
   - Display a subtle 1-line footer caption inside the card when enabled: `Swipe ◀▶ sets · Double-tap card to complete`.

---

## Automated Tests

1. **`flutter_app/test/ui/plate_stack_and_distance_mode_test.dart`:**
   - `PlateStackGraphic` renders the expected color-coded plates for `225 lb` (`45 + 45` blue plates) and `100 kg` (`25` red + `15` yellow) and renders nothing for empty bar / bodyweight.
   - `AnimatedCompleteButton` respects `MediaQueryData(disableAnimations: true)` without throwing and reflects completed/PR states.
   - `DistanceModeView` renders hero load × reps when rest timer is idle, switches to giant countdown when `restTimerProvider` is active, and triggers `onToggleComplete` / `onChangeFocus` on button tap.
2. **`flutter_app/test/ui/gesture_shortcuts_test.dart`:**
   - With `gestureShortcutsEnabled == false` (default), swiping or double-tapping `FocusModeView` / `WallboardModeView` card does **not** trigger `onChangeFocus` or `onToggleComplete`.
   - With `gestureShortcutsEnabled == true`, fast left/right fling advances/rewinds focus index and double-tap invokes `onToggleComplete`.

---

## Verification & Ship Checklist

1. **Static analysis & test suite:**
   ```bash
   cd flutter_app && flutter analyze && flutter test
   ```
2. **Commit & push directly to `main`:**
   ```bash
   cd "/Users/careycarroll/Github Projects/Fitness-Trainer" && \
   git add flutter_app/lib/providers/settings_provider.dart \
           flutter_app/lib/ui/screens/workout_logger_screen.dart \
           flutter_app/lib/ui/widgets/logger/ \
           flutter_app/lib/ui/widgets/settings/ \
           flutter_app/test/ui/plate_stack_and_distance_mode_test.dart \
           flutter_app/test/ui/gesture_shortcuts_test.dart \
           docs/plans/M21-WAVE-C-VISUAL-CRAFT-DISTANCE-GESTURES.md && \
   git commit -m "feat(logger,ui): color-coded plate stacks, completion micro-animations, 10ft Distance Mode & opt-in gestures

- Add IWF/bumper color-coded PlateStackGraphic in PlateCalculator, Focus & Wallboard plus reduced-motion completion pulse (#228)
- Add 10-foot ambient DistanceModeView with giant tabular clocks/load readouts and auto keep-awake (#229)
- Add opt-in (off by default) swipe & double-tap gesture shortcuts in Focus and Wallboard modes (#257)

Closes #228
Closes #229
Closes #257" && \
   git push origin main
   ```

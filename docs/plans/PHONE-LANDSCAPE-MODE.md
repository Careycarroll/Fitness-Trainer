# Phone Landscape Mode Plan — Height- & Ratio-Aware Responsive Layouts

**Target Stack:** Local-first Flutter / Dart (`flutter_app/`), Android phones (e.g., Galaxy S25 Ultra `832 × 384 dp` in landscape), Android tablets, and macOS desktop.  
**Goal:** Turn phone landscape (and short split-screen / short desktop windows) from a squished portrait fallback into a genuinely ergonomic, zero-overflow horizontal gym mode—without regressing portrait phone, tablet Wallboard, or macOS desktop layouts.

---

## 1. Root Cause & Window Size Class Strategy

On a modern phone rotated to landscape (e.g., `2340 × 1080` at `2.8125` density = `832 × 384 dp`, ratio `2.17:1`, with a left camera cutout), two things break today:
1. Width (`832 dp`) falls just short of the `>= 840 dp` wide breakpoint, so `AppShell` keeps the ~80 dp bottom `NavigationBar` + 56 dp `AppBar`, leaving only ~248 dp of vertical space.
2. Screens assume tall portrait height (`700–900 dp`) and stack headers, cards, steppers, and controls vertically, causing cramped scrolling or overflow.

### Shared Responsive Helper (`flutter_app/lib/ui/theme/layout_breakpoints.dart`)
Create a single source of truth combining **orientation/aspect ratio + available vertical height (`dp`)** (matching Material 3 Window Size Classes):

```dart
import 'package:flutter/widgets.dart';

enum AppLayoutClass {
  /// Standard phone portrait (or narrow tall window).
  portrait,

  /// Phone in landscape, horizontal tablet split-screen, or short wide window.
  /// Plenty of horizontal width, constrained vertical height (< 500 dp).
  shortLandscape,

  /// Full tablet (portrait/landscape >= 840 wide) or macOS desktop (>= 500 tall).
  wideTabletOrDesktop,
}

abstract final class LayoutBreakpoints {
  static const double wideWidth = 840;
  static const double shortHeight = 500;

  static AppLayoutClass of(BuildContext context) => fromSize(MediaQuery.sizeOf(context));

  static AppLayoutClass fromSize(Size size) {
    final isLandscape = size.width > size.height;
    final ratio = size.height > 0 ? size.width / size.height : 1.0;

    if (isLandscape && (size.height < shortHeight || (ratio >= 1.8 && size.height < 540))) {
      return AppLayoutClass.shortLandscape;
    }
    if (size.width >= wideWidth && size.height >= shortHeight) {
      return AppLayoutClass.wideTabletOrDesktop;
    }
    return AppLayoutClass.portrait;
  }

  static bool isShortLandscape(BuildContext context) =>
      of(context) == AppLayoutClass.shortLandscape;

  static bool isWide(BuildContext context) =>
      of(context) == AppLayoutClass.wideTabletOrDesktop;

  /// Recommended compact AppBar height in short landscape (reclaims ~12dp).
  static double? appBarHeight(BuildContext context) =>
      isShortLandscape(context) ? 44.0 : null;
}
```

**Why this works cleanly everywhere:**
- Never guesses "phone vs. tablet" from raw pixels alone.
- `16:9` phone landscape (`640 × 360 dp`) and `21.7:9` phone landscape (`832 × 384 dp`) both resolve to `shortLandscape`.
- `16:9` tablet (`1280 × 720 dp`) and macOS desktop (`1440 × 900 dp`) resolve to `wideTabletOrDesktop` (Wallboard + full rail preserved).
- Even if a phone in landscape exceeds `840 dp` wide (e.g., `915 × 412 dp`), `height < 500` keeps it in `shortLandscape` so it never accidentally triggers full tablet Wallboard mode!

---

## 2. Shell & Global Chrome (`AppShell`)

### `flutter_app/lib/ui/shell/app_shell.dart`
- Replace `final isWide = MediaQuery.sizeOf(context).width >= 840;` with `final layout = LayoutBreakpoints.of(context);`.
- **`AppLayoutClass.shortLandscape`:**
  - **Eliminate the bottom `NavigationBar`** (immediately reclaims ~80 dp of vertical height!).
  - Render a **compact left `NavigationRail`** wrapped in `SafeArea(right: false, top: false, bottom: false)` so it clears the display camera cutout cleanly:
    - `minWidth: 56`
    - `labelType: NavigationRailLabelType.none` (icons + tooltips only; fits all 7 destinations or the 4 primary destinations + More/AI Coach inside a scrollable `SingleChildScrollView` + `ConstrainedBox` so it never overflows vertically at `360–384 dp` height!).
    - Compact `ActiveTimerMiniBar` pinned at the bottom of the right content column (slim `40 dp` height when in `shortLandscape`).
- **`AppLayoutClass.wideTabletOrDesktop`:** Unchanged full labeled `NavigationRail`.
- **`AppLayoutClass.portrait`:** Unchanged bottom `NavigationBar`.

---

## 3. Workout Logger — First-Class Horizontal Gym Views

The logger (`flutter_app/lib/ui/screens/workout_logger_screen.dart` + views) is where phone landscape shines when propped on a bench, rack, or water bottle.

### 3.1 `WorkoutLoggerScreen` (`workout_logger_screen.dart`)
- Use `toolbarHeight: LayoutBreakpoints.appBarHeight(context)` (`44 dp` in `shortLandscape`).
- Guard Wallboard auto-selection: only auto-enter Wallboard on `AppLayoutClass.wideTabletOrDesktop` (never `shortLandscape`).
- In `shortLandscape`, collapse non-essential top strips (`FatigueBudgetStrip` renders as a compact 1-line `28 dp` bar or inline pill) so the active set view gets maximum height.

### 3.2 `FocusModeView` (`flutter_app/lib/ui/widgets/logger/focus_mode_view.dart`)
- When `LayoutBreakpoints.isShortLandscape(context)` is true, render a **2-column horizontal gym card** inside `SafeArea(top: false)`:
  - **Left Column (~55% width, scrollable if needed):**
    - Exercise title + set progress pill (`Set 2 / 4`) + `⋮` set menu button.
    - Compact `GymSetupNotePill` / `Coach Note` (1 line each, truncated cleanly).
    - Inline Load & Reps steppers side-by-side (`Row` of compact Load stepper + Reps stepper, keeping `>= 44 dp` tap targets) + compact inline plate pill below.
  - **Right Column (~45% width):**
    - Giant primary **`Complete Set`** button (`AnimatedCompleteButton`, `>= 56 dp` tall) + optional compact RIR quick-chip row (`0`, `1`, `2`, `3`, `4+`).
    - Compact `< Prev` / `Next >` row pinned cleanly below.
    - Active `RestTimerBar` (when resting) rendered cleanly inside the right column without pushing the steppers off-screen.

### 3.3 `TimerModeView` (`flutter_app/lib/ui/widgets/logger/timer_mode_view.dart`)
- In `shortLandscape`, switch from vertical stack to a **2-column WOD scoreboard**:
  - **Left Column (~55% width):** Giant tabular-figure countdown/elapsed clock (`FittedBox`) + phase badge (`WORK` / `REST` / `PREP`) + round counter / Ghost Pacer delta pill.
  - **Right Column (~45% width):** **NOW** / **NEXT** exercise cue card + oversized Play/Pause, Reset, `+15s`, and TTS Mute buttons.

### 3.4 `DistanceModeView` (`flutter_app/lib/ui/widgets/logger/distance_mode_view.dart`)
- Already designed for horizontal viewing—add explicit `shortLandscape` tuning:
  - **Left (~60%):** Giant `Load × Reps` (or giant Rest/WOD clock when active) + mirrored `PlateStackGraphic` scaled via `FittedBox` so it never clips vertically at `360–384 dp`.
  - **Right (~40%):** Oversized `Prev` / `Complete` / `Next` (or `+15s` / `Skip Rest`) buttons stacked cleanly with `Exit` in the top corner.

### 3.5 `ListModeView` & `CardModeView`
- Keep scrollable list/card content wrapped in `SafeArea(top: false)` (clears camera cutout on left/right) and use a compact 2-column grid for `CardModeView` in `shortLandscape` when `constraints.maxWidth >= 600`.

---

## 4. Browse & Planning Screens in `shortLandscape`

All non-logger screens adopt `toolbarHeight: LayoutBreakpoints.appBarHeight(context)` and `SafeArea(top: false)` for cutout clearance, plus clean 2-column splits so short height never feels cramped:

1. **`LogHomeScreen` (`log_home_screen.dart`):**
   - In `shortLandscape`, use the 2-column split (with a narrower left pane `width: constraints.maxWidth * 0.44` instead of hardcoded `400`): Left = `MonthCalendarCard` + `WeeklyConsistencyCard` + `TodayMacrosCard`; Right = `Resume Banner` + `WeeklyDigestCard` + `Goals` + `Day Workouts`.
2. **`MealsScreen` (`meals_screen.dart`):**
   - In `shortLandscape`, use the 2-column split (`width: constraints.maxWidth * 0.44` left for date/macros/presets/saved foods; right for meal slots) instead of requiring `>= 840`.
3. **`SettingsScreen` (`settings_screen.dart`):**
   - In `shortLandscape`, activate the compact **Master-Detail sidebar** (`width: 220`) + right detail pane from the Settings UX redesign so Settings works seamlessly in phone landscape too!
4. **`PlannerScreen` / `TrendsScreen` / `CatalogScreen` / `TemplatesScreen`:**
   - Ensure `AppBar` uses `LayoutBreakpoints.appBarHeight(context)` and horizontal padding respects `SafeArea(top: false)`; ensure any bottom sheets (`showModalBottomSheet`) use `isScrollControlled: true` + `SingleChildScrollView` so keyboard + `384 dp` height never triggers RenderFlex overflow.

---

## 5. File-by-File Implementation Map

### New Files
- `flutter_app/lib/ui/theme/layout_breakpoints.dart`
- `flutter_app/test/ui/phone_landscape_layout_test.dart`

### Modified Files
- `flutter_app/lib/ui/shell/app_shell.dart` (slim scrollable icon-only `NavigationRail` + `SafeArea` in `shortLandscape`)
- `flutter_app/lib/ui/widgets/active_timer_mini_bar.dart` (compact height in `shortLandscape`)
- `flutter_app/lib/ui/screens/workout_logger_screen.dart` (compact AppBar, Wallboard guard, slim fatigue strip)
- `flutter_app/lib/ui/widgets/logger/focus_mode_view.dart` (side-by-side 2-column landscape layout)
- `flutter_app/lib/ui/widgets/logger/timer_mode_view.dart` (side-by-side 2-column WOD scoreboard)
- `flutter_app/lib/ui/widgets/logger/distance_mode_view.dart` (side-by-side 10ft landscape layout with `FittedBox` scaling)
- `flutter_app/lib/ui/screens/log_home_screen.dart` (proportional 2-column split in `shortLandscape`)
- `flutter_app/lib/ui/screens/meals_screen.dart` (proportional 2-column split in `shortLandscape`)
- `flutter_app/lib/ui/screens/settings_screen.dart` (compact `220 dp` Master-Detail sidebar in `shortLandscape`)

---

## 6. Automated Test Plan (`flutter_app/test/ui/phone_landscape_layout_test.dart`)

Test across three representative viewports with **zero `RenderFlex` overflow errors**:
1. **S25 Ultra Phone Landscape (`832 × 384`, with left `MediaQueryData.padding.left = 30` camera cutout):**
   - `LayoutBreakpoints.fromSize(Size(832, 384)) == AppLayoutClass.shortLandscape`.
   - `LayoutBreakpoints.fromSize(Size(915, 412)) == AppLayoutClass.shortLandscape` (verifies tall-ratio phones `> 840` wide do NOT falsely trigger `wideTabletOrDesktop`).
   - `AppShell` renders `NavigationRail` (no `NavigationBar`) cleanly without overflow.
   - `FocusModeView`, `TimerModeView`, and `DistanceModeView` render side-by-side with zero overflow and interactive Complete/Prev/Next buttons.
   - `LogHomeScreen`, `MealsScreen`, and `SettingsScreen` render 2-column layouts with zero overflow.
2. **Compact Phone Landscape (`640 × 360`, `16:9` small phone):**
   - `AppShell` + `FocusModeView` + `TimerModeView` render with zero overflow.
3. **Tablet Landscape (`1280 × 800`) & Phone Portrait (`390 × 844`):**
   - `LayoutBreakpoints.fromSize` resolves `wideTabletOrDesktop` and `portrait` respectively; existing Wallboard and bottom-nav behaviors remain unchanged.

---

## 7. Verification & Commit Workflow

```zsh
cd "/Users/careycarroll/Github Projects/Fitness-Trainer/flutter_app" && \
flutter analyze && \
flutter test && \
cd "/Users/careycarroll/Github Projects/Fitness-Trainer" && \
git status && \
git add -A && \
git commit -m "feat(ui): add height- and ratio-aware phone landscape mode across shell, logger, and core screens" && \
git push origin main
```

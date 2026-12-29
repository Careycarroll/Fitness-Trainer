# M21 Wave F — Accessibility, Gym Daylight Theme, Per-Gym Auto-Theme & Native Polish

**Milestone:** `M21` (Final Wave)  
**Issues Covered:** `#273`, `#277`, `#272`, `#274`, `#276`, `#230`  
**Prerequisite:** M21 Waves A–E complete.

---

## Goal

Close out Milestone 21 with accessibility hardening, gym-environment theming, visual timer feedback, and macOS/tablet native polish—all with **zero Drift schema migrations** (using `user_settings` JSON keys):

1. **`#273` — High-Contrast 'Gym Daylight' Light Theme:**
   - Add an `AppLightTheme` (`Standard` | `Gym Daylight`) palette engineered for bright/outdoor/overhead-glare gyms with crisp `#FFFFFF` cards, `#0B0F14` primary ink (`>= 16:1`), `1.5px` high-contrast borders, and darkened WCAG AAA-safe accent colors.
2. **`#277` — Opt-In Per-Gym Auto-Theme Switcher (Separate from System Default):**
   - Strictly opt-in (`autoSwitchThemeByGym`, default `false`) so `AppThemeMode.system` and manual theme choices are never silently overridden.
   - Store per-`EquipmentProfile` theme presets in `user_settings` (`'gym_theme_overrides'`) and resolve the active theme via `effectiveThemeProvider`.
3. **`#272` — Opt-In Icon/Glyph Redundancy for MRV, Readiness & Volume Status:**
   - Opt-in (`colorblindStatusIconsEnabled`, default `false`) toggle in Settings → Preferences that adds shape/icon cues alongside color across `FatigueBudgetStrip`, `FatigueBudgetSheetContent`, `ReadinessCheckInDialog`, and `TrendsScreen` volume bars.
4. **`#274` — Visual Screen-Edge Pulse on Rest & WOD Timer Completion:**
   - Non-blocking `IgnorePointer` screen-edge pulse overlay mounted in `app.dart`, triggered by `RestTimerNotifier._finishRest()` and `WodTimerNotifier` completion/interval transitions, with a Settings toggle (`timerVisualPulseEnabled`, default `true`) and automatic reduced-motion fallback via `MediaQuery.disableAnimationsOf(context)`.
5. **`#276` — Semantics Annotations & 48×48dp Minimum Touch-Target Audit:**
   - Audit and enforce `>= 48×48dp` hit targets and descriptive `Semantics` labels/live regions across `RestTimerBar`, `ActiveTimerMiniBar`, `FatigueBudgetStrip`, `MonthCalendarCard`, and workout logger controls, verified by Flutter's `androidTapTargetGuideline` and `labeledTapTargetGuideline` tests.
6. **`#230` — macOS & Android Tablet Native Polish (Calendar Drag-Drop & Platform Menus):**
   - Drag-and-drop workout rescheduling from `SessionSummaryCard` onto `MonthCalendarCard` day cells (with visual drop-target highlight + undoable SnackBar) and a native macOS `PlatformMenuBar` in `app.dart`.

---

## Files to Create & Modify

### New Files
- `flutter_app/lib/ui/widgets/a11y/status_glyphs.dart` (icon/glyph & semantic label helpers for `FatigueZone`, `LiveMrvZone`, `ReadinessTier`)
- `flutter_app/lib/ui/widgets/a11y/timer_edge_pulse_overlay.dart` (`TimerPulseEvent`, `timerPulseEventProvider`, and animated `TimerEdgePulseOverlay`)
- `flutter_app/test/ui/theme_and_gym_auto_switch_test.dart`
- `flutter_app/test/ui/a11y_semantics_and_targets_test.dart`
- `flutter_app/test/ui/calendar_drag_drop_test.dart`

### Modified Files
- `flutter_app/lib/ui/theme/app_theme.dart` (add `AppLightTheme`, high-contrast `AppTheme.light(...)` Gym Daylight palette, and `GymThemePreset`)
- `flutter_app/lib/providers/settings_provider.dart` (add `lightTheme`, `autoSwitchThemeByGym`, `colorblindStatusIconsEnabled`, `timerVisualPulseEnabled`; add `GymThemeOverridesNotifier`, `gymThemeOverridesProvider`, and `effectiveThemeProvider`)
- `flutter_app/lib/app.dart` (consume `effectiveThemeProvider`, mount `TimerEdgePulseOverlay`, and wrap with macOS `PlatformMenuBar`)
- `flutter_app/lib/ui/widgets/settings/settings_preferences_tab.dart` (add Light Palette selector, Accessibility section with Per-Gym Auto-Theme & Status Icons toggles)
- `flutter_app/lib/ui/widgets/settings/settings_profiles_tab.dart` (add optional Theme Preset selector per `EquipmentProfile` card/editor)
- `flutter_app/lib/ui/widgets/settings/settings_training_tab.dart` (add **Visual Screen-Edge Pulse** toggle under Timer & Audio)
- `flutter_app/lib/providers/session_providers.dart` (emit `TimerPulseKind.restComplete` from `RestTimerNotifier._finishRest()`)
- `flutter_app/lib/providers/wod_timer_provider.dart` (emit `TimerPulseKind.wodComplete` / `wodPhaseChange` on WOD completion/interval end)
- `flutter_app/lib/ui/widgets/logger/fatigue_budget_strip.dart` (opt-in status glyphs, `48dp` minimum height, `Semantics` wrapper)
- `flutter_app/lib/ui/widgets/logger/readiness_checkin_dialog.dart` (opt-in readiness tier icon in score badge)
- `flutter_app/lib/ui/screens/trends_screen.dart` (opt-in volume/MRV status icons)
- `flutter_app/lib/ui/widgets/logger/rest_timer_bar.dart` (`Semantics(liveRegion: true)` + `48×48dp` button targets)
- `flutter_app/lib/ui/widgets/active_timer_mini_bar.dart` (`Semantics` + `48×48dp` button targets)
- `flutter_app/lib/ui/widgets/calendar/month_calendar_card.dart` (`48dp` cell extent, `Semantics`, and `DragTarget<WorkoutSession>` drop handling)
- `flutter_app/lib/ui/screens/log_home_screen.dart` (`LongPressDraggable<WorkoutSession>` wrapper on `SessionSummaryCard` + undoable reschedule handler)

---

## Step-by-Step Implementation Plan

### Step 1 — High-Contrast 'Gym Daylight' Light Theme (`#273`)

1. In `flutter_app/lib/ui/theme/app_theme.dart`:
   - Add `enum AppLightTheme`:
     ```dart
     enum AppLightTheme {
       standard('standard', 'Standard'),
       gymDaylight('gym_daylight', 'Gym Daylight');

       const AppLightTheme(this.id, this.label);
       final String id;
       final String label;

       static AppLightTheme fromId(String? id) =>
           values.firstWhere((e) => e.id == id, orElse: () => AppLightTheme.standard);
     }
     ```
   - Update `AppTheme.light({required AppAccentColor accent, AppLightTheme palette = AppLightTheme.standard})`:
     - When `palette == AppLightTheme.gymDaylight`:
       - `bg = Color(0xFFF2F4F7)`, `surface = Color(0xFFFFFFFF)`, `surfaceVariant = Color(0xFFE6EBF1)`
       - `outline = Color(0xFF6E7781)` (high-visibility crisp borders), `onSurface = Color(0xFF0B0F14)`, `onSurfaceVariant = Color(0xFF24292F)`
       - High-contrast darkened accent map so every accent clears WCAG AAA on white (`blue: #0969DA`, `red: #CF222E`, `yellow: #9A6700`, `green: #1A7F37`, `orange: #BC4C00`, `purple: #8250DF`, `white: #0B0F14`).
       - Card border width bumped to `1.5` in `_buildTheme` when `highContrast: true` so cards separate cleanly under overhead gym lights or outdoor sun.
2. In `flutter_app/lib/providers/settings_provider.dart`:
   - Add `AppLightTheme lightTheme` (default `AppLightTheme.standard`) to `AppPreferencesState`, serialize in `toPrefsJson()` / `_load()`, and add `setLightTheme(AppLightTheme)`.
3. In `flutter_app/lib/ui/widgets/settings/settings_preferences_tab.dart`:
   - Add a **Light Palette** `ChoiceChip` row (`Standard` | `Gym Daylight`) right beneath `Background Palette` (which can be labeled `Dark Background Palette` for clarity).

---

### Step 2 — Opt-In Per-Gym Auto-Theme Switcher (`#277`)

1. In `flutter_app/lib/ui/theme/app_theme.dart`:
   - Add `enum GymThemePreset`:
     - `inherit('inherit', 'App Default')`
     - `darkSlate('dark_slate', 'Dark · Slate')`
     - `darkOled('dark_oled', 'Dark · OLED Black')`
     - `darkGrey('dark_grey', 'Dark · Dark Grey')`
     - `lightStandard('light_standard', 'Light · Standard')`
     - `lightGymDaylight('light_gym_daylight', 'Light · Gym Daylight')`
   - Helper method resolving a preset to `({AppThemeMode mode, AppColorTheme darkPalette, AppLightTheme lightPalette})`.
2. In `flutter_app/lib/providers/settings_provider.dart`:
   - Add `bool autoSwitchThemeByGym` (default `false`) to `AppPreferencesState` (`app_preferences` JSON) + `setAutoSwitchThemeByGym(bool)`.
   - Add `GymThemeOverridesNotifier` (`Map<String, GymThemePreset>`, persisted in `user_settings` key `'gym_theme_overrides'`, mirroring `PlateInventoriesNotifier` — zero schema migration) and `gymThemeOverridesProvider`.
   - Add `effectiveThemeProvider`:
     ```dart
     typedef EffectiveThemeConfig = ({
       AppThemeMode themeMode,
       AppColorTheme darkPalette,
       AppLightTheme lightPalette,
       AppAccentColor accentColor,
     });

     final effectiveThemeProvider = Provider<EffectiveThemeConfig>((ref) {
       final prefs = ref.watch(appPreferencesProvider);
       final activeProfile = ref.watch(activeProfileProvider);
       final overrides = ref.watch(gymThemeOverridesProvider);
       if (prefs.autoSwitchThemeByGym && activeProfile != null) {
         final preset = overrides[activeProfile.id];
         if (preset != null && preset != GymThemePreset.inherit) {
           final resolved = preset.resolve(
             fallbackDark: prefs.colorTheme,
             fallbackLight: prefs.lightTheme,
           );
           return (
             themeMode: resolved.mode,
             darkPalette: resolved.darkPalette,
             lightPalette: resolved.lightPalette,
             accentColor: prefs.accentColor,
           );
         }
       }
       return (
         themeMode: prefs.themeMode,
         darkPalette: prefs.colorTheme,
         lightPalette: prefs.lightTheme,
         accentColor: prefs.accentColor,
       );
     });
     ```
3. In `flutter_app/lib/app.dart`:
   - Watch `effectiveThemeProvider` and pass `themeMode`, `theme: AppTheme.light(accent: eff.accentColor, palette: eff.lightPalette)`, and `darkTheme: AppTheme.dark(palette: eff.darkPalette, accent: eff.accentColor)`.
4. Wire UI:
   - `SettingsPreferencesTab`: add `SwitchListTile` **"Auto-Switch Theme by Gym"** (subtitle: *"Opt-in: override app theme when switching equipment profiles. Separate from System Default."*).
   - `SettingsProfilesTab`: add a compact `DropdownButtonFormField<GymThemePreset>` (or trailing chip picker) per `EquipmentProfile` so users can assign e.g. *Outdoor / Garage Gym → Light · Gym Daylight* and *Home Basement → Dark · OLED Black*.

---

### Step 3 — Opt-In Icon/Glyph Redundancy for Status Indicators (`#272`)

1. Add `bool colorblindStatusIconsEnabled` (default `false`) to `AppPreferencesState` (`app_preferences` JSON) + `setColorblindStatusIconsEnabled(bool)` + `SwitchListTile` in `SettingsPreferencesTab` under **Accessibility**.
2. Create `flutter_app/lib/ui/widgets/a11y/status_glyphs.dart`:
   - `IconData fatigueZoneIcon(FatigueZone zone)` (`fresh` → `check_circle_outline`, `productive` → `trending_up`, `nearCap` → `warning_amber_rounded`, `overBudget` → `error_outline`).
   - `IconData mrvZoneIcon(LiveMrvZone zone, {bool willExceed = false})` (`belowMev` → `arrow_downward_rounded`, `productive` → `check_circle_outline`, `nearMrv` / `willExceed` → `warning_amber_rounded`, `overMrv` → `dangerous_outlined`).
   - `IconData readinessTierIcon(ReadinessTier tier)` (`peak` → `bolt`, `normal` → `check_circle_outline`, `fatigued` → `trending_down`, `recovery` → `bedtime_outlined`).
3. Wire into:
   - `FatigueBudgetStrip` & `FatigueBudgetSheetContent` (`fatigue_budget_strip.dart`): accept `bool showStatusIcons = false` (passed from `appPreferencesProvider.select((p) => p.colorblindStatusIconsEnabled)`). When `true`, prepend a 13–14px glyph inside the MRV status pill, session fatigue zone badge, and each `_MuscleMrvRow` status badge.
   - `ReadinessCheckInDialog` (`readiness_checkin_dialog.dart`): read `colorblindStatusIconsEnabled` (or pass `bool showStatusIcons`) and prepend `readinessTierIcon(plan.tier)` inside the score pill.
   - `TrendsScreen`: show `mrvZoneIcon(...)` next to weekly muscle volume landmark chips/badges when enabled.

---

### Step 4 — Visual Screen-Edge Pulse on Timer Completion (`#274`)

1. Add `bool timerVisualPulseEnabled` (default `true`) to `AppPreferencesState` (`training_defaults` JSON) + `setTimerVisualPulseEnabled(bool)` + `SwitchListTile` in `SettingsTrainingTab`.
2. Create `flutter_app/lib/ui/widgets/a11y/timer_edge_pulse_overlay.dart`:
   - Define `enum TimerPulseKind { restComplete, wodPhaseChange, wodComplete }` and `class TimerPulseEvent { final int seq; final TimerPulseKind kind; }`.
   - Define `final timerPulseEventProvider = StateProvider<TimerPulseEvent?>((ref) => null);` plus helper `void triggerTimerPulse(Ref ref, TimerPulseKind kind)` (increments `seq` so consecutive completions always re-trigger).
   - Build `TimerEdgePulseOverlay({required Widget child})`:
     - Uses `ref.listen<TimerPulseEvent?>(timerPulseEventProvider, ...)` — checks `appPreferencesProvider.timerVisualPulseEnabled` before animating.
     - Renders `Stack(children: [widget.child, Positioned.fill(child: IgnorePointer(child: ...))])`.
     - Color by kind: `restComplete` → `scheme.primary`, `wodComplete` → `Color(0xFF3FB950)`, `wodPhaseChange` → `Color(0xFFD29922)`.
     - If `MediaQuery.disableAnimationsOf(context)` is `true`, renders a steady 600ms high-contrast 8dp border flash instead of pulsing; otherwise animates 3 smooth alpha pulses over 1.35s with a subtle inner edge glow (`BoxShadow`).
3. Wire triggers:
   - Pass a `VoidCallback? onRestComplete` (or `Ref`) into `RestTimerNotifier` in `session_providers.dart` and fire `TimerPulseKind.restComplete` inside `_finishRest()`.
   - In `wod_timer_provider.dart`, fire `TimerPulseKind.wodComplete` when a WOD finishes (right beside `showAlertNotification` at line ~583) and `TimerPulseKind.wodPhaseChange` on work/rest interval transitions.
4. Mount `TimerEdgePulseOverlay` inside `app.dart`'s `MaterialApp.router(builder: ...)`.

---

### Step 5 — Semantics Annotations & 48×48dp Minimum Touch-Target Audit (`#276`)

Apply targeted accessibility fixes across core interactive surfaces:
1. **`RestTimerBar` (`rest_timer_bar.dart`):**
   - Wrap the countdown text in `Semantics(liveRegion: true, label: 'Rest timer ${WorkoutLogic.formatClock(timer.remainingSec)} remaining')`.
   - Give `-15s`, `+15s`, and `Skip` buttons `minimumSize: const Size(48, 48)` (or `tapTargetSize: MaterialTapTargetSize.padded`) and explicit `Semantics` labels (`'Subtract 15 seconds'`, `'Add 15 seconds'`, `'Skip rest timer'`).
2. **`ActiveTimerMiniBar` (`active_timer_mini_bar.dart`):**
   - Ensure the bar height is `>= 48dp`, wrap timer readout with `Semantics`, and ensure pause/resume/skip icon buttons have `constraints: const BoxConstraints(minWidth: 48, minHeight: 48)` and tooltips.
3. **`FatigueBudgetStrip` (`fatigue_budget_strip.dart`):**
   - Increase container height from `42` → `48` (`minHeight: 48`).
   - Wrap the strip in `Semantics(button: true, label: 'Fatigue budget $usedStr of $budgetStr, $mrvChipText. Open fatigue breakdown.')`.
4. **`MonthCalendarCard` (`month_calendar_card.dart`):**
   - Increase `SliverGridDelegateWithFixedCrossAxisCount.mainAxisExtent` from `46` → `48`.
   - Wrap each valid day cell in `Semantics(button: true, selected: isSelected, label: '${DateFormat.yMMMMEEEEd().format(date)}, ${daySessions.length} ${daySessions.length == 1 ? 'workout' : 'workouts'}')`.
   - Add `tooltip: 'Previous month'` and `tooltip: 'Next month'` on the chevron `IconButton`s.
5. **Logger Set Rows & Exercise Card Controls:**
   - Ensure set-completion checkboxes, weight/rep quick-step buttons, and exercise header action buttons (`Swap`, `Twinge`, `Add/Remove Set`) have `>= 48×48dp` hit targets and descriptive `Semantics` labels (`'Mark set $n complete'`, `'Flag joint twinge for ${exercise.name}'`, etc.).

---

### Step 6 — macOS & Android Tablet Native Polish (`#230`)

#### 6A. Calendar Drag-and-Drop Workout Rescheduling (`month_calendar_card.dart` & `log_home_screen.dart`)
1. In `MonthCalendarCard`:
   - Add optional callback:
     ```dart
     final void Function(WorkoutSession session, DateTime targetDate)? onDropSession;
     ```
   - Wrap each day cell in `DragTarget<WorkoutSession>`:
     - `onWillAcceptWithDetails: (d) => onDropSession != null && d.data.date != iso`
     - `onAcceptWithDetails: (d) => onDropSession?.call(d.data, date)`
     - When `candidateData.isNotEmpty`, highlight the cell with `scheme.primaryContainer` background and a `2px` `scheme.primary` border.
2. In `LogHomeScreen`:
   - Pass `onDropSession: (session, targetDate) => _handleDropReschedule(context, ref, session, targetDate)` to `MonthCalendarCard`.
   - Wrap each `SessionSummaryCard` in `LongPressDraggable<WorkoutSession>` (delay `250ms` so normal vertical scrolling is unaffected; on wide screens `>= 840dp`, also keep dragging effortless from the right-hand day pane onto the left-hand calendar):
     - `feedback`: compact elevated `Material` pill (`Icons.drag_indicator` + `session.title`, `maxWidth: 240`).
     - `childWhenDragging`: `Opacity(opacity: 0.4, child: card)`.
   - `_handleDropReschedule(...)`:
     - Stores `previousDate = session.date`, calls `await repo.rescheduleSession(session.id, targetIso)`, updates `selectedDateProvider` to `targetDate`, and shows a 5-second `SnackBar` (`Moved "${session.title}" to ${DateFormat('EEE, MMM d').format(targetDate)}`) with an **Undo** action restoring `previousDate`.

#### 6B. macOS Native `PlatformMenuBar` (`flutter_app/lib/app.dart`)
- Only when `!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS`, wrap the root child inside `PlatformMenuBar(menus: [...])`:
  - **Fitness Trainer** (`PlatformMenuItemGroup` with `PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.about)`, Preferences `⌘,` → `router.go('/settings')`, `PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.quit)`).
  - **Navigate** (`Log ⌘1`, `Plan ⌘2`, `Trends ⌘3`, `Catalog ⌘4`, `Templates ⌘5`, `Meals ⌘6`, `Settings ⌘7`, `Command Palette ⌘K`).
  - **View** (`Toggle Command Palette ⌘K`).
- Keep existing `CallbackShortcuts` active for all platforms so keyboard shortcuts work identically on macOS, Linux, Windows, and Android tablets with hardware keyboards.

---

## Automated Tests

1. **`flutter_app/test/ui/theme_and_gym_auto_switch_test.dart`:**
   - `AppTheme.light(accent: AppAccentColor.blue, palette: AppLightTheme.gymDaylight)` produces pure `#FFFFFF` surface, `#0B0F14` `onSurface`, and WCAG AAA contrast (`>= 7.0`) between primary accent and surface.
   - `effectiveThemeProvider` stays on global `AppThemeMode.system` when `autoSwitchThemeByGym == false` even if a gym override exists; switches immediately when `autoSwitchThemeByGym == true` and active `EquipmentProfile` changes.
2. **`flutter_app/test/ui/a11y_semantics_and_targets_test.dart`:**
   - Verifies `androidTapTargetGuideline` and `labeledTapTargetGuideline` on `MonthCalendarCard`, `RestTimerBar`, and `FatigueBudgetStrip`.
   - Verifies `FatigueBudgetStrip` renders status glyph icons only when `showStatusIcons: true`.
   - Verifies `TimerEdgePulseOverlay` triggers when `timerPulseEventProvider` emits an event and respects `timerVisualPulseEnabled == false`.
3. **`flutter_app/test/ui/calendar_drag_drop_test.dart`:**
   - Verifies `MonthCalendarCard` `DragTarget<WorkoutSession>` rejects drops onto the same date and invokes `onDropSession` with the target `DateTime` when dropped onto a different date.

---

## Verification & Ship Checklist

1. **Static analysis & full test suite:**
   ```bash
   cd "/Users/careycarroll/Github Projects/Fitness-Trainer/flutter_app" && flutter analyze && flutter test
   ```
2. **Commit & push directly to `main`:**
   ```bash
   cd "/Users/careycarroll/Github Projects/Fitness-Trainer" && \
   git add flutter_app/lib/app.dart \
           flutter_app/lib/providers/session_providers.dart \
           flutter_app/lib/providers/settings_provider.dart \
           flutter_app/lib/providers/wod_timer_provider.dart \
           flutter_app/lib/ui/screens/log_home_screen.dart \
           flutter_app/lib/ui/screens/trends_screen.dart \
           flutter_app/lib/ui/theme/app_theme.dart \
           flutter_app/lib/ui/widgets/a11y/ \
           flutter_app/lib/ui/widgets/active_timer_mini_bar.dart \
           flutter_app/lib/ui/widgets/calendar/month_calendar_card.dart \
           flutter_app/lib/ui/widgets/logger/fatigue_budget_strip.dart \
           flutter_app/lib/ui/widgets/logger/readiness_checkin_dialog.dart \
           flutter_app/lib/ui/widgets/logger/rest_timer_bar.dart \
           flutter_app/lib/ui/widgets/settings/ \
           flutter_app/test/ui/theme_and_gym_auto_switch_test.dart \
           flutter_app/test/ui/a11y_semantics_and_targets_test.dart \
           flutter_app/test/ui/calendar_drag_drop_test.dart \
           docs/plans/M21-WAVE-F-A11Y-THEMES-AND-NATIVE-POLISH.md && \
   git commit -m "feat(a11y,ui): Gym Daylight theme, per-gym auto-theme, status glyphs, timer pulse, Semantics audit & native polish

- Add high-contrast 'Gym Daylight' light theme palette (#273)
- Add opt-in per-gym auto-theme switcher separate from System Default (#277)
- Add opt-in icon/glyph redundancy for MRV, fatigue, readiness & volume status (#272)
- Add non-blocking visual screen-edge pulse overlay on rest & WOD timer completion (#274)
- Audit Semantics labels and 48x48dp minimum touch targets with guideline tests (#276)
- Add calendar drag-and-drop workout rescheduling (with Undo) and macOS PlatformMenuBar (#230)

Closes #230
Closes #272
Closes #273
Closes #274
Closes #276
Closes #277" && \
   git push origin main
   ```

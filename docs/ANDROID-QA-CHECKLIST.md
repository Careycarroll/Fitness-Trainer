# Native Android App QA Checklist

Menu-by-menu inputs and expected outputs for manual verification of `native-android/`.

## 1. Workout Log (`LOG_HOME`) & Active Workout

| Status | Test | Input / Action | Expected Output |
| :--- | :--- | :--- | :--- |
| [ ] | Calendar vs List toggle | Tap `Calendar`, then `List` | Calendar shows month grid with session dots; List shows chronological session cards |
| [ ] | Quick Freestyle Workout | Pick a date and tap `⚡ Quick Freestyle Workout` | Opens a new session in `WorkoutOverviewScreen` for that date |
| [ ] | From Saved Template | Tap `📋 From Saved Template` and pick a template | Creates a new session pre-populated with that template's blocks and exercises |
| [ ] | Log & complete sets | Open an exercise, enter weight/reps (or time), mark set complete | Rest timer/status updates; set persists after navigating back and reopening |
| [ ] | Exercise sub-tabs | Switch between `TRACK`, `HISTORY`, and `INFO` | `HISTORY` shows past logged sets for that exercise; `INFO` shows muscles and instructions |

## 2. Program Builder (`PLANNER`)

| Status | Test | Input / Action | Expected Output |
| :--- | :--- | :--- | :--- |
| [ ] | Auto split per style | Keep Split on `Auto`; switch Style between `Powerlifting`, `HIIT`, and `Yoga` (3–4 days/wk) | Split auto-updates to style-appropriate split (`Powerlifting x4`, `Conditioning x3`, `Mobility x3`), not stuck on `Upper / Lower` |
| [ ] | Style switch resets Split | Pick a manual Split (e.g. `Upper / Lower`), then switch Style to `Yoga` | Split resets to `Auto` and generates a `Mobility` flow program |
| [ ] | Equipment filtering | Switch Equipment from `Commercial Gym` to `Dumbbell Only` or `Bodyweight Only` | No barbell- or machine-only exercises appear in any week |
| [ ] | Joint avoidance | Add `knee` or `lower_back` to `Avoid Joints` in Settings, then reopen Program Builder | Exercises with that `jointLoad` (e.g. Back Squat for `lower_back`) are excluded |
| [ ] | Weekly Muscle Volume | Generate a `Hypertrophy` or `Bodybuilding` 4-day block | **Weekly Muscle Volume** card appears above sessions with `muscle: sets/MRV` pills; accessories cap/skip before exceeding MRV |
| [ ] | Mobility flows | Select `Yoga` or `Flexibility` | Session title includes flow name (e.g. `Sun Salutation A`) with timed `holdSeconds` poses |
| [ ] | Deload week | Set `Block length` to `4` weeks and tap `Week 4 (Deload)` | Working sets drop (~65%) and RIR increases |
| [ ] | 1RM prescription on Start | Save a Known 1RM for Back Squat in Settings, then tap `▶ Start` on a session with `% 1RM` | Launched sets pre-fill `weightKg` rounded to your `Plate Increment` |
| [ ] | Determinism | Note Week 1 exercises, switch Style, then switch back with the same Seed | Identical exercises, sets, and reps regenerate |

## 3. Daily HIIT & WODs (`WOD`)

| Status | Test | Input / Action | Expected Output |
| :--- | :--- | :--- | :--- |
| [ ] | HIIT duration scaling | Set track to `HIIT` and change duration `15m` → `30m` → `45m` | Rounds and time cap scale (`3` → `5` → `6` rounds; `40s work / 20s rest`) |
| [ ] | Equipment respect | Switch Equipment to `Bodyweight Only` in WOD | Only bodyweight/conditioning-compatible movements are selected |
| [ ] | Regenerate WOD | Tap regenerate / change seed | Produces a different valid circuit for the same duration and equipment |
| [ ] | CrossFit benchmarks | Switch track to `CrossFit` and select a benchmark (e.g. `Angie`, `Fran`) | Expands exact benchmark movements, reps/workSeconds, and time cap |
| [ ] | Launch WOD | Tap `▶ Start` on generated WOD or Benchmark | Opens active Workout Logger with `circuit` block and pre-filled rounds/targets |

## 4. Trends & Analytics (`TRENDS`)

| Status | Test | Input / Action | Expected Output |
| :--- | :--- | :--- | :--- |
| [ ] | Workout analytics | Log completed sets with weight & reps, then open `Trends & Analytics` | Shows updated volume, e1RM, and best weight trends for logged exercises |
| [ ] | Body metrics entry | Add a bodyweight or body fat % entry | Appears in body metrics history and updates the trend view |

## 5. Meal Tracker (`MEALS`)

| Status | Test | Input / Action | Expected Output |
| :--- | :--- | :--- | :--- |
| [ ] | Log a meal | Enter meal name, calories, and macros, then save | Adds to today's log and updates daily calorie/macro totals |
| [ ] | Meal presets | Save a meal as a preset, then tap it on another day | Logs the saved macro/calorie values without re-typing |

## 6. Exercise Catalog (`CATALOG`)

| Status | Test | Input / Action | Expected Output |
| :--- | :--- | :--- | :--- |
| [ ] | Text search | Type `"squat"` or `"kettlebell"` in search bar | Filters list live by name, muscle, or equipment |
| [ ] | Facet dropdowns | Filter by `Muscle`, `Pattern`, `Equipment`, and `Type` | Each chip narrows the list; combining multiple filters intersects them |
| [ ] | Compound / extra chips | Toggle `Compound` or additional filter chips | Further restricts matching exercises |
| [ ] | Reset Filters | Tap `Reset Filters` | Clears search text and all active facet chips, restoring full catalog |
| [ ] | Exercise Detail modal | Tap any exercise row, then tap `✕` | Shows primary/secondary muscles, equipment, and instructions; closes cleanly |

## 7. Settings (`SETTINGS`)

| Status | Section | Input / Action | Expected Output |
| :--- | :--- | :--- | :--- |
| [ ] | `🏋️ Gym, Equipment, & Defaults` | Update `Plate Increment`, `Avoid Joints`, `Known 1RM Maxes`, and `Planner Defaults`, then restart app | Saved defaults persist across restarts and pre-populate `Program Builder` & `WOD` |
| [ ] | `🎨 Appearance & UI` | Switch Weight Unit (`lb` / `kg`) or UI options | Weight inputs and displayed loads convert cleanly across Logger & Trends |
| [ ] | `💾 App Data & Backup` | Export backup JSON and inspect/restore | Produces valid JSON containing templates, body metrics, meal logs, and meal presets |

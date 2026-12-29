# M21 Wave E — Catalog Depth, Progression Chains, Glossary & Anatomical Muscle Map

**Milestone:** `M21`  
**Issues Covered:** `#238`, `#237`, `#139`, `#227`  
**Prerequisite:** M21 Waves A–D complete.

---

## Goal

Deepen the 557-exercise catalog and visual anatomy experience across Catalog, Swap, and Trends without adding heavy third-party packages:

1. **`#238` — Audit 226 Unselectable Exercises & Movement-Family Grouping:**
   - Audit all 226 `selectable=false` rows in `data/exercises/*.csv`, promoting standard gym/home variations to `selectable=true` while keeping genuinely niche/specialist/olympic/flow-only movements `selectable=false`, rebuild `exercises.seed.json`, and add an optional **Group by Family** view toggle in `CatalogScreen` (keeping instant search primary).
2. **`#237` — Progression & Regression Chains (`Similar | Easier | Harder`):**
   - Add deterministic `WorkoutLogic.rankProgressionChain(...)` scoring same-family / same-pattern exercises by `skill`, `fatigueCost`, `loadType`, `unilateral`, and equipment stability, and surface **`Similar` | `Easier` | `Harder`** segmented tabs in both `SwapExerciseSheet` and `ExerciseDetailBody`.
3. **`#139` — In-App Guide & Glossary:**
   - Add a searchable, offline **Training Guide & Glossary** covering Movement Patterns, RIR/RPE & RIR-e1RM, Volume Landmarks (`MV`/`MEV`/`MAV`/`MRV`), Conditioning Formats, and Backups/Cross-Device Sync—accessible from `CatalogScreen`, `SettingsScreen`, and contextual `?` info buttons.
4. **`#227` — Interactive Vector Anatomical Muscle Map (Trends & Exercise Detail):**
   - Build a zero-dependency interactive anterior + posterior vector `AnatomicalMuscleMap` (`CustomPainter` + `Path.contains` hit-testing covering all 22 canonical muscle tokens) rendered in **Trends** (weekly MRV heatmap + tap-to-filter muscle breakdown) and **Exercise Detail** (primary vs secondary muscle highlight)—explicitly kept out of the live workout logger HUD.

---

## Files to Create & Modify

### New Files
- `flutter_app/lib/ui/widgets/anatomy/anatomical_muscle_map.dart` (anterior + posterior vector `CustomPainter` with hit-testing for all 22 canonical muscles)
- `flutter_app/lib/data/glossary_data.dart` (structured offline glossary entries & categories)
- `flutter_app/lib/ui/widgets/guide/guide_glossary_sheet.dart` (searchable in-app Guide & Glossary sheet/screen)
- `flutter_app/test/engine/progression_chain_test.dart`
- `flutter_app/test/ui/anatomical_muscle_map_and_glossary_test.dart`

### Modified Files
- `data/exercises/*.csv` (audit & promote qualifying `selectable=false` rows)
- `flutter_app/assets/data/exercises.seed.json` (rebuilt via `python3 tools/build_seed.py`)
- `flutter_app/lib/engine/workout_logic.dart` (add `ProgressionDirection` + `rankProgressionChain`)
- `flutter_app/lib/ui/screens/catalog_screen.dart` (add `Group by Family` toggle, acronym/alias search support, and `?` Guide button in AppBar)
- `flutter_app/lib/ui/widgets/logger/swap_exercise_sheet.dart` (add `Similar | Easier | Harder` segmented control)
- `flutter_app/lib/ui/widgets/catalog/exercise_detail_sheet.dart` (embed `AnatomicalMuscleMap` + `Similar | Easier | Harder` progression strip)
- `flutter_app/lib/ui/screens/trends_screen.dart` (embed interactive `AnatomicalMuscleMap` weekly volume heatmap with tap-to-inspect muscle)
- `flutter_app/lib/ui/widgets/settings/settings_preferences_tab.dart` (or `settings_screen.dart` — add **Training Guide & Glossary** tile)

---

## Step-by-Step Implementation Plan

### Step 1 — Audit 226 Unselectable Exercises & Movement-Family Grouping (`#238`)

#### 1A. CSV Audit (`data/exercises/*.csv`)
1. Run a quick audit script to list all 226 `selectable=false` rows grouped by `sourceFile` and `pattern`.
2. Apply clear, deterministic promotion rules:
   - **Promote to `selectable=true`:** Standard, safe strength/hypertrophy/core/carry exercises that belong in auto-generated plans when matching equipment is available (e.g., standard dumbbell/cable/machine/barbell variations accidentally marked `false`).
   - **Keep `selectable=false`:** High-skill Olympic lifting complexes (`snatch_*`, `clean_*`, `jerk_*` with `skill >= 3`), specialized rehab/stretch/yoga poses (`14_mobility.csv`), and hyper-niche circus/specialist variations that should remain manually pickable in Catalog/Logger without surprising users in auto-generated plans.
3. Rebuild and validate seed assets:
   ```bash
   python3 tools/build_seed.py && python3 tools/validate_exercise_seed.py
   ```

#### 1B. Movement-Family Grouping & Acronym Search (`flutter_app/lib/ui/screens/catalog_screen.dart`)
1. Add a compact `Group by Family` toggle chip (default `false` so flat instant search stays primary; when toggled on and search query is empty, renders collapsible `ExpansionTile` groups by `exerciseFamily ?? pattern` with exercise count badges).
2. Enhance search matching to support common gym acronyms (`rdl` → Romanian Deadlift, `ohp` → Overhead Press, `db` → Dumbbell, `bb` → Barbell, `kb` → Kettlebell, `bss` → Bulgarian Split Squat, `cgbp` → Close-Grip Bench Press) alongside name, ID, muscle, family, and equipment.
3. Add a `?` **Guide** `IconButton` in `CatalogScreen`'s `AppBar` opening `showGuideGlossarySheet(context)`.

---

### Step 2 — Progression & Regression Chains (`#237`)

#### 2A. Pure-Dart `rankProgressionChain` (`flutter_app/lib/engine/workout_logic.dart`)
Add `enum ProgressionDirection { similar, easier, harder }` and:
```dart
static List<ExerciseDef> rankProgressionChain({
  required ExerciseDef target,
  required Iterable<ExerciseDef> catalog,
  required ProgressionDirection direction,
  Set<String> availableEquipment = const {},
  Set<String> avoidJoints = const {},
  int limit = 6,
})
```
Scoring logic:
- **Hard filters:** Exclude `target.id`, require `primaryMuscles` overlap (`>= 1` shared primary muscle), exclude exercises loading `avoidJoints`, and prefer exercises matching `availableEquipment`.
- **Difficulty score helper `_difficultyScore(ExerciseDef ex)`:**
  - Base: `ex.skill * 2.0 + ex.fatigueCost * 0.8`
  - Adjustments:
    - `unilateral == true` → `+1.0` (stability demand)
    - Machine / cable / assisted / band / incline / kneeling → `-1.2`
    - Barbell / rings / weighted / deficit / pistol / dragon / explosive → `+1.2`
- **Direction filtering:**
  - `similar`: delegates to existing `rankSubstitutes(...)`.
  - `easier`: requires `_difficultyScore(candidate) < _difficultyScore(target) - 0.3` (preferring same `exerciseFamily`, then same `pattern`, closest step down so it's a realistic regression rather than jumping from Back Squat to Leg Extension).
  - `harder`: requires `_difficultyScore(candidate) > _difficultyScore(target) + 0.3` (preferring same `exerciseFamily`, then same `pattern`, closest step up).

#### 2B. UI Integration (`swap_exercise_sheet.dart` & `exercise_detail_sheet.dart`)
- **`SwapExerciseSheet`:** Add a `SegmentedButton<ProgressionDirection>` (`Similar | Easier | Harder`) right under the search bar (when query is empty). Each tile shows a concise difficulty/equipment tag (e.g., `Easier · Machine`, `Harder · Barbell · Unilateral`).
- **`ExerciseDetailBody`:** Replace the flat "Smart Substitutes" list with the same `Similar | Easier | Harder` segmented strip so browsing the catalog reveals natural progression ladders in 1 tap.

---

### Step 3 — In-App Guide & Glossary (`#139`)

1. Create `flutter_app/lib/data/glossary_data.dart`:
   - Structured `GlossaryEntry({required String id, required String term, required String category, required String summary, String? example})` across 5 categories:
     - **Effort & Progression:** RIR (0–4+), RPE, e1RM (RIR-adjusted Epley), Double Progression, RIR-Adaptive Rest, Welcome Back Ramp.
     - **Volume Landmarks:** MV, MEV, MAV, MRV, Effective Sets (`×0.5` secondary muscles, RIR weighting), Fatigue Budget.
     - **Movement Patterns:** Squat, Hinge, Horizontal/Vertical Push & Pull, Lunge, Carry, Core, Isolation, Explosive.
     - **Conditioning Formats:** AMRAP, EMOM, For Time, Tabata, Circuit, Superset.
     - **Data & Sync:** Local-First SQLite, 30-Day Recently Deleted Trash, Safe Folder-Based Cross-Device Sync, Pre-Merge Safety Checkpoints.
2. Create `flutter_app/lib/ui/widgets/guide/guide_glossary_sheet.dart`:
   - `showGuideGlossarySheet(BuildContext context, {String? initialCategory, String? initialQuery})`
   - Search bar + category filter chips + clean expandable cards with bold term, concise explanation, and concrete gym example.
3. Wire entry points:
   - `CatalogScreen` AppBar (`Icons.menu_book_outlined`, tooltip `'Training Guide & Glossary'`).
   - `Settings` Preferences tab (`Training Guide & Glossary` tile).

---

### Step 4 — Interactive Vector Anatomical Muscle Map (`#227`)

Create `flutter_app/lib/ui/widgets/anatomy/anatomical_muscle_map.dart`:
- **Zero external dependencies:** Uses normalized `0..100` × `0..220` vector `Path` regions scaled cleanly to any container size inside a `CustomPainter`, with both **Front (Anterior)** and **Back (Posterior)** silhouettes side-by-side (or toggleable on narrow widths).
- **Complete 22-muscle canonical mapping:**
  - **Front:** `neck`, `traps` (upper), `front_delts`, `side_delts`, `chest`, `biceps`, `forearms`, `abs`, `obliques`, `hip_flexors`, `adductors`, `abductors`, `quads`, `calves` (front/shin).
  - **Back:** `neck`, `traps`, `rear_delts`, `upper_back`, `mid_back`, `lats`, `triceps`, `forearms`, `erectors`, `glutes`, `hamstrings`, `calves`.
- **Two display modes:**
  1. **Exercise Target Mode** (in `ExerciseDetailBody`):
     - `primaryMuscles` filled with `scheme.primary` (high opacity), `secondaryMuscles` filled with `scheme.tertiary` / `scheme.primary.withValues(alpha: 0.35)`, non-targeted muscles muted outline (`surfaceContainerHighest`).
     - Compact legend (`Primary` / `Secondary`).
  2. **Weekly Volume Heatmap Mode** (in `TrendsScreen`):
     - Accepts `Map<String, Color> muscleColors` (mapped from 7-day rolling sets vs `MV/MEV/MAV/MRV`: blue `< MEV`, green `MEV–MAV`, amber `MAV–MRV`, red `> MRV`) and `String? selectedMuscle` + `ValueChanged<String>? onSelectMuscle`.
     - `GestureDetector` maps local tap coordinates into normalized anterior/posterior space and hit-tests `Path.contains(pt)` to select a muscle and show its exact 7-day effective sets, `MEV / MAV / MRV` landmarks, and recent exercises right below the map!
- **Explicit constraint respected:** Do **not** mount `AnatomicalMuscleMap` inside live workout logger cards (`FocusModeView` / `WallboardModeView` / `DistanceModeView`).

---

## Automated Tests

1. **`flutter_app/test/engine/progression_chain_test.dart`:**
   - `rankProgressionChain` returns lower-difficulty exercises for `easier` (e.g., Barbell Back Squat → Goblet Squat / Leg Press) and higher-difficulty exercises for `harder` (e.g., Push-Up → Weighted Dip / Ring Push-Up).
   - Respects `avoidJoints` and `availableEquipment` filters across all 3 directions.
2. **`flutter_app/test/ui/anatomical_muscle_map_and_glossary_test.dart`:**
   - `AnatomicalMuscleMap` renders cleanly in both Exercise Target mode and Weekly Heatmap mode, covers all 22 canonical muscle tokens in its region map, and fires `onSelectMuscle` on tap.
   - `GuideGlossarySheet` filters entries by search query (e.g., `"MRV"`, `"RIR"`) and category chip.

---

## Verification & Ship Checklist

1. **Catalog rebuild & validator:**
   ```bash
   python3 tools/build_seed.py && python3 tools/validate_exercise_seed.py
   ```
2. **Static analysis & test suite:**
   ```bash
   cd flutter_app && flutter analyze && flutter test
   ```
3. **Commit & push directly to `main`:**
   ```bash
   cd "/Users/careycarroll/Github Projects/Fitness-Trainer" && \
   git add data/exercises/ \
           flutter_app/assets/data/exercises.seed.json \
           flutter_app/lib/data/glossary_data.dart \
           flutter_app/lib/engine/workout_logic.dart \
           flutter_app/lib/ui/screens/catalog_screen.dart \
           flutter_app/lib/ui/screens/trends_screen.dart \
           flutter_app/lib/ui/widgets/anatomy/ \
           flutter_app/lib/ui/widgets/catalog/exercise_detail_sheet.dart \
           flutter_app/lib/ui/widgets/guide/ \
           flutter_app/lib/ui/widgets/logger/swap_exercise_sheet.dart \
           flutter_app/lib/ui/widgets/settings/ \
           flutter_app/test/engine/progression_chain_test.dart \
           flutter_app/test/ui/anatomical_muscle_map_and_glossary_test.dart \
           docs/plans/M21-WAVE-E-CATALOG-GLOSSARY-MUSCLE-MAP.md && \
   git commit -m "feat(catalog,ui): unselectable audit, family grouping, progression chains, glossary & anatomical muscle map

- Audit 226 unselectable exercises, rebuild seed, and add movement-family grouping & acronym search in Catalog (#238)
- Add deterministic Similar / Easier / Harder progression chains in SwapExerciseSheet & ExerciseDetailBody (#237)
- Add searchable offline Training Guide & Glossary (#139)
- Add zero-dependency interactive anterior/posterior AnatomicalMuscleMap in Trends & Exercise Detail (#227)

Closes #139
Closes #227
Closes #237
Closes #238" && \
   git push origin main
   ```

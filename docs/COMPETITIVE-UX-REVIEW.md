# Competitive App UX Review & Gap Analysis

Running notes comparing evaluated Android gym apps against **Fitness-Trainer** (`native-android` + Web PWA).

Core product principle: **100% local-only, zero account/login wall, zero paywalls, calendar-first launch.**

---

## 1. Gym Workout (Google Play)

- **Account / Paywall:** Local usable for basics; muscle-map training frequency and several workouts/features gated behind `Go Premium`.

### Pros (Worth Borrowing)

- **Structured Exercise Detail layout:** Clean hierarchy — Focus Area & Equipment summary, inline **Add note**, and separated **Preparation / Execution / Key Tips**.
- **Catalog browsing & filtering:** A–Z section headers, live matching count (`510 Exercises`), and visual **Focus Area** / **Equipment** filter pills.
- **Grouped Equipment Inventory:** Equipment split into logical categories (`Small weights`, `Bars & plates`, `Benches & racks`, `Cable machines`, `Resistance bands`, `Exercise balls & more`, `Plated machines`, `Weight machines`, `Rope & suspension`) with inline editable weights/bands.
- **Trends dashboard layout:** Top KPI strip (`Workouts | Time | Volume`), `This Week` (`M–S` active day circles + weekly average), front/back **Muscle Map**, and `My Weight` 30-day trend chart with quick `LOG` button.
- **Quick preset workout cards:** One-tap split/muscle cards (`Full Body`, `Chest`, `StrongLifts 5×5 A/B`, etc.) with thumbnail + `View all`.

### Cons (Avoid)

- Gates muscle-map analytics and several routines behind `Go Premium` upsells.
- Generic 3×3 / flat prescriptions without periodization, RIR, or MRV volume guardrails.

### Gaps vs. Fitness-Trainer

- **Where Fitness-Trainer is already ahead:** Periodized multi-week engine, RIR/1RM% prescription, joint-load filtering, and MV/MEV/MAV/MRV muscle-volume accounting.
- **Where Fitness-Trainer can improve:**
  - Add **cascading filter pills**, A–Z headers, and live match count to `CatalogScreen`.
  - Structure `CatalogScreen` / Logger `INFO` details into **Focus Area / Equipment / Note / Preparation / Execution / Tips**.
  - Group Settings → Equipment into collapsible categories.
  - Add top KPI strip, weekly `M–S` strip, bodyweight trend chart, and unlocked **Muscle Map** (shaded by logged sets vs. MEV/MRV) to `TrendsScreen`.

---

## 2. Alpha Progression

- **Account / Paywall:** Very close in philosophy to Fitness-Trainer, but locks **all** charts (`Unlock charts now!`) and exercise evaluations behind a paid subscription.

### Pros (Worth Borrowing)

- **Composable Trends & Analytics dashboard:**
  - Pin/configure chart cards across 4 types: **Exercise** (`1RM` / `10RM` / `Best set` / `Volume`), **Muscle** (`Sets` per week), **Training** (`Workouts` / `Time` / `Volume`), and **Measurement** (`Bodyweight` + trendline).
  - Global timeframe selector (`1 week`, `1 month`, `3 months`, `6 months`, `1 year`, `All`) + per-card `Chart options` sheet.
- **3-Tab Exercise Detail (`Info` | `Instructions` | `History`):**
  - `Info`: Equipment, highlighted target muscle graphic, exercise type (`Main` / `Small`), metrics, and **`Similar (N)`** alternatives.
  - `Instructions`: `Setup` and `Execution` sections.
  - `History`: `Workouts` · `Best Weight` · `Best 10RM/1RM` summary strip + trend chart.
- **Catalog header & filter sheet:** Live count (`795 exercises`), sort (`Most used` / `A–Z`), **`Create`** custom exercise button in header, and **`Custom only`** + **`My gym`** toggles inside Filters.
- **In-workout exercise overflow (`⋮`):** Clean action sheet for `Dropsets` / `Supersets`, `Add note`, `Replace` (swap), and `Remove`.
- **Configurable Training Defaults:**
  - **Warm-up sets:** Scaled by exercise size (`Large` / `Medium` / `Small`) and rep range (`1–5 reps: +1 set`) with %1RM ladder.
  - **Rest timer presets:** `Alarm`, `Continue past zero`, `Between exercises`, and size-based presets (`3:00` / `2:00` / `1:30` / `1:00`).
  - **Dropsets & Deloads:** Configurable drop-set weight drop `%` (not hardcoded) and deload `% of normal sets` / `% reps` / target `RIR`.

### Cons (Avoid)

- Locks every single chart and evaluation behind `Unlock charts now!` paywalls.
- Heavy marketing/upsell banners inside Exercise `Info` and `History` tabs.

### Gaps vs. Fitness-Trainer

- **Where Fitness-Trainer is already ahead:** Zero paywalls, calendar-first landing (no promo hero card), deeper muscle-volume math (`direct + 0.5× indirect` vs. `landmarks.json` MV/MEV/MAV/MRV), WOD/CrossFit/Mobility domains, and local SQLite/JSON backup.
- **Where Fitness-Trainer can improve:**
  - Build a composable **Trends & Analytics** dashboard (Exercise, Muscle, Training, Measurement cards + timeframe picker) with all charts unlocked.
  - Add **`Similar (N)`** exercise alternatives (leveraging existing `exerciseFamily` / substitution logic) and **inline exercise notes** to Catalog / Logger `INFO`.
  - Add **`Create` custom exercise**, **`Custom only`** filter, and **Sort (`Most used` / `A–Z`)** to `CatalogScreen`.
  - Make **drop-set weight drop %**, **deload set/RIR rules**, and **size-based rest/warm-up presets** configurable in Settings.

---

## 3. Dropped Apps (Account Required)

| App | Reason Dropped | Notes |
| :--- | :--- | :--- |
| **Hevy** | Required online account | Skipped; UI concepts (plate math, previous-set inline comparison) already covered or planned locally. |
| **Lyfta** | Required online account | Uninstalled at account wall. |
| **2 unnamed Play Store apps** | Required profile setup + online account | Uninstalled before reaching main workout flow. |

---

## 4. Liftosaur

- **Account / Paywall:** Local-usable for logging and scripting; **Graphs / Charts** are paywalled.

### Pros (Worth Borrowing)

- **In-Workout Exercise Strip (`1/2`, `0/4`):** Horizontal quick-switcher at the top of the active workout showing set completion progress per exercise without backing out.
- **Inline Plate Loader & Expandable Rest Timer:** `"See plates for each side"` link directly under the focused set, plus a compact floating rest timer (`00:10 / 03:00`) that expands with `-15s` / `+15s` / skip controls.
- **Per-Exercise Settings (`Exercise Stats`):** `Default Rounding`, `Is Unilateral`, **`Two weights (count both)`** (clear dumbbell weight convention), `1 Rep Max` + calculator, and inline exercise notes.
- **Multi-Week Side-by-Side Comparison (`Edit` grid):** `Week 1 | Week 2 | Week 3` columns make weekly `%` / weight progression easy to scan at a glance.
- **Curated Preset Library (`programs/builtin`):** Proven community templates (`P-Zero Full Body`, `GZCLP`, `5/3/1 BBB`, `nSuns`, `PHUL`, etc.) driven by compact ramped-set + AMRAP specs.

### Cons (Avoid)

- **Too technical for everyday lifters:** Exposes raw script/template syntax (`me_upper tmpl`, `dp(5lb, 12, 20)`, `Playground`), and assumes the user already has a scripted program rather than generating one.
- **Paywalls charts** (`Graphs` tab).

### Gaps vs. Fitness-Trainer

- **Where Fitness-Trainer is already ahead:** Procedural multi-week generator (`Program Builder` + `Daily HIIT & WODs`), joint-load safety gates, MV/MEV/MAV/MRV volume landmarks, and zero chart paywalls.
- **Where Fitness-Trainer can improve:**
  - Add a **horizontal exercise quick-switcher** (`1/3`, `0/4`) inside `ExerciseTrackScreen` and an inline **plate-loader** link under the active set.
  - Add a **`Two weights (count both)`** / per-exercise rounding & 1RM editor on the Exercise Detail / Info sheet.
  - Port a curated Top ~12 industry-standard presets (`M7.6` / `#79`) without exposing raw scripting syntax.

---

## 5. Upcoming Reviews

- [ ] **Fitnotes** (Drive folder ready)
- [ ] **Gravl (AI)** (Drive folder ready)
- [ ] **Jim Stoppani** (Drive folder ready)
- [ ] **Lift Off** (Drive folder ready)

---

## 6. Candidate Upgrade Backlog (For Final Review)

- [ ] **Catalog UX:** Cascading filter pills (`Muscle` → `Pattern` → `Equipment` → `Type`), live match count, A–Z headers, `Most used` sort, `Create` custom exercise, and `Custom only` toggle.
- [ ] **Exercise Detail UX:** `Info` / `Instructions` (`Preparation`, `Execution`, `Key Tips`) / `History` tabs, inline `Add note`, `Similar (N)` swap suggestions, and per-exercise `Unilateral` / `Two weights` / `1RM` settings.
- [ ] **Workout Logger UX:** Horizontal exercise progress strip (`1/3`, `0/4`), inline `See plates for each side` link under focused set, and expandable floating rest timer (`-15s` / `+15s`).
- [ ] **Trends & Analytics:** Composable chart cards (`Exercise`, `Muscle`, `Training`, `Measurement`), timeframe selector (`1w`–`All`), weekly `M–S` activity strip, bodyweight chart, and unlocked logged-volume **Muscle Map** against `landmarks.json`.
- [ ] **Settings & Defaults:** Units (`lbs` vs `kg`, `mi` vs `km`), grouped equipment checklist, configurable drop-set `%`, deload `%` / `RIR`, and warm-up / rest-timer presets by exercise size.
- [ ] **Program Presets (`#79` / `M7.6`):** Curated Top 12 industry-standard presets (`5/3/1`, `GZCLP`, `P-Zero Full Body`, `StrongLifts 5×5`, `Reddit PPL`, `PHUL`, etc.) with per-set `%` ramps and `AMRAP (+)` flags.

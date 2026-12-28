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

## 5. Jim Stoppani (JS App)

- **Account / Paywall:** Paid subscription ecosystem centered around Jim Stoppani's authored programs and articles.

### Pros (Worth Borrowing)

- **Category Grid (`Categories` vs `View All`, Image 2):** Clean 4-column visual grid (`Chest`, `Back`, `Legs`, `Shoulders`, `Biceps`, `Triceps`, `Abs`, `Cardio`, `Olympic Lifts`, `Plyometrics`, etc.) as a fast mobile entry point before drilling into exercises.
- **Mixed-Modality Workout Overview (Image 1):** Cleanly mixes straight sets (`3 × 9–10`), supersets (`Superset with >`), and timed Tabata finishers (`8 × 20 sec.`) in a single day's list.

### Cons (Avoid)

- **Cluttered `View All` Catalog (Image 3):** Mixes whole timed workouts (`10-Minute HIIT Workout`, `10-Minute Walk`) into the individual exercise list — keeping WODs/HIIT in a dedicated `Daily HIIT & WODs` view (as Fitness-Trainer does) is much cleaner.
- Dated light-mode UI and locked behind a paid subscription.

### Gaps vs. Fitness-Trainer

- **Where Fitness-Trainer is already ahead:** Clean separation of `Exercise Catalog` vs `Daily HIIT & WODs`, local-first with zero subscription, and structured volume/RIR tracking.
- **Where Fitness-Trainer can improve:**
  - Consider an optional **Categories** grid view at the top of `CatalogScreen` (tapping `Chest`, `Back`, `Legs`, etc. filters straight into that muscle/category).

---

## 6. Gravl (AI)

- **Account / Paywall:** Paid AI workout generator (`Trial: 3/3` limit on free tier) with a social `Feed` tab.

### Pros (Worth Borrowing)

- **Progress Dashboard (`Sets per muscle` Ring Grid, Image 4):**
  - **Top summary pills:** `Workouts 0/4` + `Streak` (`0 WEEKS`, `N more workouts to start a streak` with 7 progress circles).
  - **15-muscle circular progress ring grid:** Shows weekly sets per muscle (`Chest`, `Back`, `Front/Side/Rear Delts`, `Biceps`, `Triceps`, `Quads`, `Hamstrings`, `Glutes`, `Calves`, `Abs`, etc.) at a glance — pairs naturally with Fitness-Trainer's `landmarks.json` `MEV / MAV / MRV` targets.
  - **`Personal Records` weekly highlight card:** Surfaces exercises that beat their best this week.
- **Exercise Tracking & Preview (`01.png`):**
  - Explicit **`lb per db`** / **`kg per db`** column header on dumbbell exercises (eliminating per-hand vs total-weight ambiguity).
  - Clean separation of collapsible **`Warmup sets`** (`Hide` toggle) vs **`Effective sets`**, plus quick action pills (`Rest`, `Analytics`, `Notes`).
- **Exercise Info Bottom Sheet (`02.png`):**
  - Numbered `Instructions` → `Target Muscles` (`Primary` / `Secondary`) → `Equipment` in one clean scrollable sheet.

### Cons (Avoid)

- `Trial: 3/3` paywall counter, social `Feed` clutter, and `GET STARTED CHALLENGE` promo cards on the home screen.
- Mixing `Splits` and `Exercises` together in the `Recents` list (`Library` tab).

### Gaps vs. Fitness-Trainer

- **Where Fitness-Trainer is already ahead:** 100% local & free (no trial limits), calendar-first landing, joint-load safety gates, and MRV burnout caps.
- **Where Fitness-Trainer can improve:**
  - Add a **`Sets per muscle` progress-ring grid** (colored by `MV / MEV / MAV / MRV`) and a **Weekly PRs** card to `TrendsScreen`.
  - Label dumbbell sets explicitly as **`lb per db`** / **`kg per db`** in `ExerciseTrackScreen`.

---

## 7. Upcoming / Deferred Reviews

- [ ] **Fitnotes** (Drive folder ready)
- *(Deferred)* **Lift Off** — Ignored for now.

---

## 8. Candidate Upgrade Backlog (For Final Review)

- [ ] **Catalog UX:** Optional **Category Grid** (`Chest`, `Back`, `Legs`, etc.) + cascading filter pills (`Muscle` → `Pattern` → `Equipment` → `Type`), live match count, A–Z headers, `Most used` sort, `Create` custom exercise, and `Custom only` toggle.
- [ ] **Exercise Detail UX:** `Info` / `Instructions` (`Preparation`, `Execution`, `Key Tips`) / `History` tabs, inline `Add note`, `Similar (N)` swap suggestions, and per-exercise `Unilateral` / `Two weights` / `1RM` settings.
- [ ] **Workout Logger UX:** Horizontal exercise progress strip (`1/3`, `0/4`), explicit **`lb per db` / `kg per db`** header on dumbbell lifts, collapsible `Warmup sets`, inline `See plates for each side` link under focused set, and expandable floating rest timer (`-15s` / `+15s`).
- [ ] **Trends & Analytics:** Composable chart cards (`Exercise`, `Muscle`, `Training`, `Measurement`), timeframe selector (`1w`–`All`), weekly `M–S` streak/activity strip, **`Sets per muscle` progress-ring grid** (vs `landmarks.json` MEV/MRV), weekly **Personal Records** card, bodyweight chart, and unlocked **Muscle Map**.
- [ ] **Settings & Defaults:** Units (`lbs` vs `kg`, `mi` vs `km`), grouped equipment checklist, configurable drop-set `%`, deload `%` / `RIR`, and warm-up / rest-timer presets by exercise size.
- [ ] **Program Presets (`#79` / `M7.6`):** Curated Top 12 industry-standard presets (`5/3/1`, `GZCLP`, `P-Zero Full Body`, `StrongLifts 5×5`, `Reddit PPL`, `PHUL`, etc.) with per-set `%` ramps and `AMRAP (+)` flags.

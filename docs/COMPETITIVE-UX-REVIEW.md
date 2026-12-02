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

## 4. Upcoming Reviews

- [ ] **Liftosaur** — Evaluate programmable progression rules, minimal dark logger UX, and built-in program/template authoring.

---

## 5. Candidate Upgrade Backlog (For Final Review)

- [ ] **Catalog UX:** Cascading filter pills (`Muscle` → `Pattern` → `Equipment` → `Type`), live match count, A–Z headers, `Most used` sort, `Create` custom exercise, and `Custom only` toggle.
- [ ] **Exercise Detail UX:** `Info` / `Instructions` (`Preparation`, `Execution`, `Key Tips`) / `History` tabs, inline `Add note`, and `Similar (N)` swap suggestions.
- [ ] **Trends & Analytics:** Composable chart cards (`Exercise`, `Muscle`, `Training`, `Measurement`), timeframe selector (`1w`–`All`), weekly `M–S` activity strip, bodyweight chart, and unlocked logged-volume **Muscle Map** against `landmarks.json`.
- [ ] **Settings & Defaults:** Grouped equipment checklist, configurable drop-set `%`, deload `%` / `RIR`, and warm-up / rest-timer presets by exercise size.

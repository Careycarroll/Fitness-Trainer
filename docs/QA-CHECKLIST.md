# Unified QA Checklist (macOS & Android)

## Log Home (`/`)
- [ ] Month calendar displays planned (muted), in-progress (accent), and completed (green) dots.
- [ ] In-progress banner resumes an active workout directly.
- [ ] "+ Start Empty Workout" and "Quick Daily WOD" both create an `in_progress` session and open the logger.
- [ ] Rename Workout, Reopen Workout (on completed sessions), Reschedule, Duplicate to Today, and Save as Template work reliably.
- [ ] Delete Workout opens a centered confirmation dialog (`Cancel` / red `Delete`) with no lingering Undo banner.
- [ ] Schedule options (`⋮` menu): Clear Upcoming Planned and Clear All Planned remove only planned sessions and preserve completed/in-progress workouts.

## Active Logger (`/session/:id`)
- [ ] **Focus Mode** is distraction-free: shows only the active set card, `< Prev` / `Next >`, and a single set-level `⋮`.
- [ ] **Tablet / Desktop Gym Wallboard (#216):** on screens `>= 840dp`, renders the 2-pane layout (clock + giant active-set steppers + form cues on left; workout queue + live 7-day muscle volume/fatigue card on right) and toggles cleanly via the AppBar wallboard icon.
- [ ] **Gym HUD Ergonomics (#211):** `⋮` modal toggles **Keep Awake**, **OLED Black**, **Haptics**, and (Android) **Vol-Down Complete** live and persists them to Settings → Defaults.
- [ ] **Global `⋮` modal** switches between `Wallboard` (wide), `Focus`, `List`, `Card`, and `Timer` views, and exposes Est. 1RM % quick-fill chips (`65%–90%`), Plate Calculator, History & Info, Copy Last Session, + Warm-up Sets, Swap Exercise, + Add Exercise, Edit / Group Blocks, Rename Workout, Location & Workout Notes, Readiness Check-In, Fatigue Budget, Reopen Workout, and Save as Template.
- [ ] Tapping the AppBar workout title (with edit icon) renames the workout inline and persists immediately.
- [ ] Completed workouts show **Reopen** in the AppBar and `⋮` modal to unmark and return to `in_progress`.
- [ ] **List Mode** renders outer color-bordered group boxes (with `WodGroupPanel` for conditioning blocks), inner exercise cards, and individually bordered set rows.
- [ ] **Card Mode** supports block reordering, multi-select grouping (Superset, Circuit, EMOM, AMRAP, For Time, Tabata), unlinking exercises, and group settings editing.
- [ ] Numeric entry sheets persist exact weight/reps/duration values; inline plate math renders only for barbell/trap-bar/EZ-bar/plate-loaded lifts.
- [ ] Swap Exercise sheet lists Recommended Substitutes first and falls back to full catalog search.
- [ ] **Per-Dumbbell / Per-Kettlebell Headers & `×2` Volume Badge (#208):**
  - Open a workout containing a paired dumbbell lift (e.g., `DB Bench Press`), a single-implement lift (e.g., `Goblet Squat` or `Single-Arm DB Row`), a kettlebell lift, and a barbell lift.
  - **Focus Mode:** dumbbell stepper reads `Load (lb per db) · ×2 vol` (or `kg per db`); kettlebell reads `lb per kb`; barbell reads `lb`. Tapping the value opens `Enter Load (lb per db)`.
  - **Wallboard Mode (wide window):** giant stepper reads `LOAD (LB PER DB) · ×2` for paired dumbbells.
  - **List Mode:** exercise header shows `(lb per db)` + `×2` pill chip for paired dumbbells, and a compact `Set | Weight (lb per db) | Reps` column header row appears above the set boxes.
  - **Card Mode (including supersets):** each exercise card and superset sub-card displays its own `($header)` and uses its own increment (e.g., DB curls step by `2.5 lb` while barbell squats in the same superset step by `5 lb`).
  - **Exercise Settings (`⋮` on a set):** selecting a custom **Weight Increment** (`Auto`, `1`, `2.5`, `5`, `10` lb / `0.5`–`5` kg) immediately updates stepper `−`/`+` delta and persists across restarts.
  - **Two weights (count both) toggle:** visible only for dumbbell/kettlebell exercises; defaults ON for paired lifts and OFF for `Goblet` / `Single-Arm` / `One-Arm` / `Suitcase`. Toggling it updates the `×2` badge live without affecting 1RM/PR numbers.
- [ ] **Post-Workout Replay Recap Card (#213):**
  - Finishing a workout opens the 1-screen **Post-Workout Replay** modal (centered `Dialog` on wide screens `>= 700dp`, bottom sheet on compact phones) instead of the bare 3-line dialog.
  - Hero header shows trophy/check icon, workout title, date/location, and weekly streak pill (`🔥 X this wk · Yw`).
  - 4-tile KPI strip displays **Duration**, **Tonnage** (with `% vs last` delta badge when a prior comparable session exists), **Effective Sets**, and **PRs** (highlighted in gold when `> 0`).
  - Body displays **Personal Records Hit** (hidden if 0 PRs), **Top Exercises** (top 4), and **7-Day Muscle Volume Impact** stacked bars against MEV/MAV/MRV landmarks.
  - **Copy Summary** copies clean Markdown to the clipboard with a snackbar confirmation; **Save Template** opens template save; **Done** closes and returns to Log Home.
  - Completed sessions can reopen the recap via **View Workout Replay** in the logger `⋮` modal or **View Replay** on the Log Home session card menu.
- [ ] **Pre-Workout Readiness Check-In (#202):**
  - Starting a **planned** workout from Log Home opens **Pre-Workout Readiness** (when the toggle in Settings → Defaults is ON and no check-in exists yet for that session).
  - Adjusting **Sleep**, **Soreness**, and **Energy** (1–5) live-updates the color-coded score pill (`Peak` blue, `Normal` green, `Fatigued` amber, `Recovery` red) and **Recommended Scaling** preview card.
  - **Skip** starts as-is without saving; **Log Only** saves the check-in without modifying sets; **Apply & Start** saves and scales only incomplete non-warmup working sets (never trimming below 2 working sets per exercise).
  - Inside the logger `⋮` modal, **Readiness Check-In** shows the logged score/tier, lets you re-run and apply scaling, and shows a 5-second **Undo** snackbar that restores original sets.
  - Settings → Defaults toggle (**Pre-Workout Readiness Check-In**) disables/enables the auto-prompt cleanly.

## Hands-Free Timer, Voiceover & Notifications
- [ ] **Timer Mode** renders full-screen WOD clocks (EMOM, AMRAP, For Time, Tabata, Circuit) and Strength Rest Timers, with a 1-tap voiceover mute/unmute icon.
- [ ] **WOD Prep:** speaks the first exercise name first, waits for it to finish, then counts full `5, 4, 3, 2, 1, Begin` on the beat.
- [ ] **Pronunciation (`sanitizeForSpeech`):** speaks `"30 seconds"` / `"1 second"` (never `"30s"`), and Circuit work-to-rest cues say `"Next: Rest, 30 seconds"` without repeating the duration twice.
- [ ] **Timing & System-Clock Sync:** both `WodTimerNotifier` and `RestTimerNotifier` stay synced to wall clock (surviving background/lock screen), never skip digits, and fire TTS ~180ms ahead so speech aligns with visual flips.
- [ ] **Dynamic Lead Time:** `"Next: <Exercise>"` fires earlier for longer exercise names so it finishes ~0.5–1.0s before `5, 4, 3, 2, 1`.
- [ ] **Rest Display:** Circuit and Tabata rest intervals show clean `Rest` under **NOW** and the upcoming exercise under **NEXT**.
- [ ] **Notifications & Ducking:** Android posts ongoing silent timer notification + completion alert and ducks background music; macOS fires completion alerts without beep/speech collisions.
- [ ] Settings toggles (`Timer Voiceover`, `Timer Buzzer`, `Timer Notifications`, `WOD Prep Countdown`) apply live.

## Planner (`/plan`)
- [ ] Builder generates deterministic previews across styles, splits, days/week, and block lengths, and schedules to Calendar cleanly.
- [ ] Daily WOD supports 15m/20m/30m/45m/60m durations, respects `avoidJoints` and active gym equipment, and offers Start Now and Schedule.
- [ ] Classic Presets filter by category and schedule cleanly.

## Trends (`/trends`), Catalog (`/catalog`), Templates (`/templates`), Meals (`/meals`)
- [ ] **Composable Trends (#212):** timeframe chips (`4w`, `8w`, `12w`, `All`) update the 15-muscle MEV/MRV rings, e1RM chart, saved presets, and 20-chart Trends gallery.
- [ ] Trends Editor adds/edits/deletes bodyweight and body measurements cleanly.
- [ ] Catalog search, My Gym filter, Reset chip, Custom Exercise creation/editing, and detail sheet instructions/substitutes work.
- [ ] Templates create, edit, start as `in_progress`, and delete cleanly.
- [ ] Meals group by slot, support daily macro targets & quick presets, update macro bars, and delete cleanly.

## Settings, Profile & Backup (`/settings`)
- [ ] My Profile, Defaults & 1RM overrides, and 69-item Equipment Editor (create/activate/edit per-gym profiles) persist properly.
- [ ] Theme mode, background palette, accent color, units (`lb`/`kg`), and UI scale apply live.
- [ ] Export JSON Backup writes valid v2 JSON; Import JSON Backup supports **Merge vs Replace** restore with summary counts and handles invalid JSON gracefully.
- [ ] Cross-platform Auto-Backup (Android SAF / macOS security-scoped bookmark) writes and prunes backups to the chosen folder.

## Live Session Fatigue Budget & MRV Gauge (#209)
- [ ] In phone/desktop logger modes (`Focus`, `List`, `Card`), confirm the compact `Fatigue X / Y` strip renders at the top with a dual-layer progress bar and MRV status chip (`MRV OK`, `near MRV`, `→ MRV`, or `over MRV`).
- [ ] Tap the strip to open `Live Fatigue & MRV Budget` sheet/dialog and verify session fatigue breakdown, Readiness adjustment note (when logged), and 7-day rolling muscle MRV bars with `+X rem` projected sets.
- [ ] When over budget or over MRV, tap **Trim 1 Set from Over-Limit Lifts**, verify 1 trailing incomplete working set is trimmed per qualifying lift, and tap **Undo** to restore.
- [ ] In Tablet Wallboard mode (`>= 840dp`), confirm the right-pane 7-day muscle volume card shows the tappable `FATIGUE X / Y` header and remaining-set indicators.

## Closed-Loop Progression & Mesocycle Volume Ramp (#198)
- [ ] Generate a 4-week block in **Planner** and verify week selector chips show phase labels (`W1 · MEV Base`, `W2 · Build (MAV)`, `W3 · Peak (Near MRV)`, `W4 · Deload`).
- [ ] Verify weekly volume alert chips highlight in red for `over-mrv` and amber for `above-mav` / `under-mv`.
- [ ] Schedule a block and confirm scheduled workouts persist prescribed `weightKg` values on sets.
- [ ] Complete a workout and confirm `FinishSummary` propagates next-session load/rep targets to the next upcoming `planned` session containing matching exercises.

## Top 12 Classic Strength & Hypertrophy Presets (#215)
- [ ] Confirm **Planner → Presets** shows all 12 curated Classic programs first (`GZCLP`, `PHUL`, `PHAT`, `Arnold Split`, `Bodyweight RR`, `Wendler 5/3/1 BBB`, `StrongLifts 5×5`, `Starting Strength`, `nSuns 5/3/1 LP`, `Metallicadpa 6-Day PPL`, `Lyle McDonald GBR`, `The Texas Method`) alongside existing Classic & 13 Jim Stoppani programs (26 total).
- [ ] Schedule `Wendler 5/3/1 Boring But Big` or `nSuns 5/3/1 LP` and confirm `setRamps` expand into per-set working/AMRAP rows (`setType = 'amrap'` on top sets).
- [ ] Schedule `GZCLP` and confirm T1/T3 final sets show the AMRAP badge (`+`).

## Busy Gym One-Tap Equipment-Lockout Re-Router (#210)
- [ ] In the workout logger AppBar, tap the `Icons.alt_route` button to open **Busy Gym Re-Router** and confirm the subtitle states the saved gym profile stays unchanged.
- [ ] Tap an in-workout gear chip or station shortcut (e.g. `Squat / Power Rack`) and confirm only exercises with remaining incomplete sets using that gear are listed as impacted.
- [ ] Verify the active amber strip (`Busy Gym: ... locked`) appears at the top of the logger body with `Edit` and `Clear`, and the AppBar icon displays the lockout count badge.
- [ ] Apply a **Swap** and confirm replacement weights seed from prior history (or clear to empty) rather than carrying over the old exercise's barbell load; tap **Undo** on the 5-second snackbar to restore both blocks and sets.
- [ ] Toggle an impacted lift to **Defer**, apply, and confirm its block moves to the end of the session order.

## Time Crunch Antagonist Superset Generator (#203)
- [ ] Verify `PlannerEngine.generate` with `targetSessionMinutes: 30` compresses sessions using antagonist supersets and stays within the time cap.
- [ ] Verify dual high-CNS compounds (`fatigueCost >= 4`) and exercises sharing primary muscles are never paired together.
- [ ] Confirm scheduled superset blocks interleave sets round-by-round (`A1, B1, A2, B2, ...`) in the logger.

## Home-Gym Plate Inventory & Warm-Up Minimization (#204)
- [ ] In **Settings → Gym & Equip**, tap the **Plate inventory** icon (`Icons.donut_large_outlined`) on the active gym card, toggle off **Unlimited (Commercial Gym)**, pick a preset (e.g., `300 lb Standard` or `455 lb Power Set`) or adjust pair counts, verify **Max Barbell Load** updates live, and save.
- [ ] Confirm the active gym card displays `Plates: Home Stock · max <X> lb` (and resets cleanly when switching profiles or deleting a profile).
- [ ] In the workout logger (`Focus`, `List`, `Card`, and `Wallboard`), confirm inline plate math reflects the active profile's bounded inventory (e.g., substituting `25 + 10 + 10` when only 1 pair of `45s` is owned, or showing `Nearest:` when above owned stock).
- [ ] Open **Plate Calculator** from a barbell set and confirm it auto-loads the set's target load using the active inventory, displays remaining pair counts (`+45 (1)`) on chips, disables chips at `0` remaining, and shows a nearest-load note when rounding.
- [ ] Tap **+ Warm-up Sets** on a barbell lift (e.g., `225 lb`) and confirm inserted warm-up sets follow `buildMinimalWarmupRamp` (strictly increasing, inventory-achievable, minimal plate stripping).
- [ ] Verify `PlateInventoryEngine.solveLoad` unit tests cover bounded stock, fractional `1.25 lb` micro-plates, and `maxBarbellLoad` capping.
- [ ] Open the Plate Inventory Sheet (`showPlateInventorySheet`), toggle presets, adjust pair counts, and confirm changes persist under `user_settings` (`plate_inventories`).
- [ ] Open the Plate Calculator Dialog for a barbell lift, verify remaining pair counts render cleanly, and confirm a target requiring rounding displays the rounded-target banner.
- [ ] Trigger **+ Warm-up Sets** in the logger and confirm generated warm-ups use `PlateInventoryEngine.buildMinimalWarmupRamp`.

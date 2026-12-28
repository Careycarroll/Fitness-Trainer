# Unified QA Checklist (macOS & Android)

## Log Home (`/`)
- [ ] Month calendar displays planned (muted), in-progress (accent), and completed (green) dots.
- [ ] In-progress banner resumes an active workout directly.
- [ ] "+ Start Empty Workout" and "Quick Daily WOD" both create an `in_progress` session and open the logger.
- [ ] Reschedule, Duplicate to Today, and Delete (+ Undo snackbar) work reliably.

## Active Logger (`/session/:id`)
- [ ] Focus, List, and Card modes all show separate `−` and `+` buttons for weight and reps.
- [ ] Tapping a numeric value opens the numeric entry sheet and persists the exact value.
- [ ] Inline plate math renders for barbell/trap-bar/EZ-bar/plate-loaded lifts and is hidden on dumbbells/cables/bodyweight.
- [ ] Completing a set starts the floating rest timer (`-15s`, `+15s`, `Pause/Resume`, `Skip`).
- [ ] Swap Exercise sheet lists ADR-037 Recommended Substitutes first and falls back to full catalog search.
- [ ] Deleting a set or block shows an Undo snackbar that restores the deleted rows.

## Planner (`/plan`)
- [ ] Builder generates deterministic previews across styles, splits, days/week, and block lengths.
- [ ] "Schedule to Calendar" persists planned sessions/blocks/sets to Drift.
- [ ] Daily WOD respects `avoidJoints` and offers Start Now and Schedule.
- [ ] Classic Presets filter by category and schedule cleanly.

## Trends (`/trends`), Catalog (`/catalog`), Templates (`/templates`), Meals (`/meals`)
- [ ] Timeframe chips (`4w`, `8w`, `12w`, `All`) update the 15-muscle MEV/MRV rings and e1RM chart.
- [ ] Bodyweight quick-log persists and plots on the chart.
- [ ] Catalog search, My Gym filter, Reset chip, and detail sheet instructions/substitutes work.
- [ ] Templates create, start as `in_progress`, and delete with Undo.
- [ ] Meals group by slot, update macro bars, and delete with Undo.

## Settings & Backup (`/settings`)
- [ ] Equipment profiles can be created, activated, and edited.
- [ ] Theme mode, background palette, accent color, units (`lb`/`kg`), and UI scale apply live.
- [ ] Export JSON Backup writes valid v2 JSON; Import JSON Backup displays counts and handles invalid JSON gracefully.

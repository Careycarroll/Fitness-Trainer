#!/usr/bin/env python3
"""
Idempotent GitHub issue creator for the Fitness-Trainer roadmap.

Usage:
  python3 scripts/create_roadmap_issues.py --dry-run
  python3 scripts/create_roadmap_issues.py
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys

REPO = "Careycarroll/Fitness-Trainer"

LABELS: list[tuple[str, str, str]] = [
    ("bug", "d73a4a", "Something isn't working"),
    ("enhancement", "a2eeef", "New feature or request"),
    ("refactor", "7057ff", "Code cleanup or architectural consolidation"),
    ("docs", "0075ca", "Documentation or ADR maintenance"),
    ("area:logger", "fbca04", "Workout logger UI and in-gym ergonomics"),
    ("area:engine", "008672", "Deterministic planner engine and workout math"),
    ("area:persistence", "5319e7", "Room DB, local storage, backup, and sync"),
    ("area:analytics", "0e8a16", "Trends, volume tracking, and workout recaps"),
    ("area:nutrition", "c2e0c6", "Meal tracker and macro planning"),
    ("area:presets", "d93f0b", "Curated classic training program presets"),
    ("area:kmp", "1d76db", "Kotlin & Compose Multiplatform consolidation"),
    ("area:ecosystem", "bfdadc", "Health Connect, HR sensors, and external exports"),
    ("priority:high", "b60205", "High-impact bug fix or core capability"),
    ("priority:medium", "fbca04", "Valuable medium-term improvement"),
    ("priority:low", "c5def5", "Nice-to-have or exploratory enhancement"),
]

ISSUES: list[dict[str, object]] = [
    {
        "title": "fix(logger): fix List/Card weight and rep steppers and add tap-to-type numeric entry",
        "labels": ["bug", "area:logger", "priority:high"],
        "body": """## Problem
In `SharedWorkoutLoggerContent.kt` (`LIST` and `CARD` modes):
- The weight button renders `− <weight> +` but its `onClick` handler only calls `controller.stepSet(st.id, "weightKg", -step)` (decrement-only).
- The reps button only increments (`+1.0`) with no decrement.
- Neither Focus nor List/Card mode supports direct numeric entry (jumping 180 lb requires 36 taps).

## Acceptance Criteria
- Split decrement and increment targets cleanly in List and Card modes.
- Tapping the weight or rep value opens an inline/modal numeric keypad for direct entry.
- Verify unit conversion (`lb` ↔ `kg`) and rounding stay exact.
""",
    },
    {
        "title": "fix(logger): remove duplicated progressionBanner in Exercise Settings and History sheets",
        "labels": ["bug", "area:logger", "priority:medium"],
        "body": """## Problem
In `SharedWorkoutLoggerContent.kt`, `progressionBanner?.let { ... }` is rendered three times: at the top of the logger screen, inside the `exerciseSettingsKey` bottom sheet, and inside the `historyExerciseId` bottom sheet (likely from a patch anchored on `HorizontalDivider()`).

## Acceptance Criteria
- Keep `progressionBanner` only at the top of the workout logger screen.
- Remove the duplicate blocks inside the Exercise Settings and Exercise History bottom sheets.
""",
    },
    {
        "title": "fix(engine): enforce avoidJoints contraindications in generateDailyWod",
        "labels": ["bug", "area:engine", "priority:high"],
        "body": """## Problem
`PlannerEngine.generateDailyWod()` does not accept or filter `avoidJoints`, so joint contraindications configured in Settings are silently bypassed when generating Daily HIIT / WOD sessions.

## Acceptance Criteria
- Pass `avoidJoints: Set<String>` into `generateDailyWod()` (and fail closed on unknown tokens per ADR-034).
- Filter both HIIT station pools and CrossFit benchmark eligibility/warnings against `avoidJoints`.
- Add unit tests confirming restricted joints are excluded from generated WODs.
""",
    },
    {
        "title": "fix(logger): restrict inline plate-loader calculation to barbell and plate-loaded exercises",
        "labels": ["bug", "area:logger", "priority:high"],
        "body": """## Problem
`WorkoutLogic.formatInlinePlates()` hardcodes a `45 lb` / `20 kg` barbell and is currently displayed for every non-time exercise in `SharedWorkoutLoggerContent.kt`—including dumbbells, kettlebells, cable stacks, machines, and EZ-bars.

## Acceptance Criteria
- Only compute/show barbell plate math when the exercise uses a barbell or plate-loaded implement.
- Support configurable bar weight (e.g., 45 lb standard, 35 lb women's/technique, 25 lb EZ-bar, 0 lb plate-loaded sled).
- Add unit tests covering barbell vs. dumbbell/cable exercises.
""",
    },
    {
        "title": "fix(logger): rank Swap Exercise suggestions using ADR-037 equivalence classes and constraints",
        "labels": ["bug", "area:logger", "area:engine", "priority:high"],
        "body": """## Problem
In `SharedWorkoutLoggerContent.kt`, the `swapTargetKey` bottom sheet performs a plain substring search across all `exercises.values` instead of surfacing ranked substitutes.

## Acceptance Criteria
- Show a top "Recommended Substitutes" section ranked by `(exerciseFamily, pattern)` (ADR-037), filtered by active equipment profile and `avoidJoints`.
- Keep full catalog search below as a fallback.
""",
    },
    {
        "title": "refactor(kmp): freeze legacy js/ PWA and Capacitor shell and finish Compose Multiplatform migration",
        "labels": ["refactor", "area:kmp", "priority:high"],
        "body": """## Problem
Maintaining three overlapping UI stacks (`js/`, `android/` Capacitor, and `native-android/` + `:shared` KMP/CMP) causes feature drift and doubles engineering overhead.

## Acceptance Criteria
- Audit remaining Android-only screens in `native-android/app/ui/` and move them into `:shared/commonMain`.
- Document `js/` and Capacitor as frozen/deprecated per ADR-039 once `wasmJs` parity is verified.
- Remove duplicate feature porting across JS and Kotlin.
""",
    },
    {
        "title": "refactor(ui): split oversized KMP screen files into focused feature modules",
        "labels": ["refactor", "area:kmp", "priority:medium"],
        "body": """## Problem
Core Compose files have grown past 1,000 lines (`SharedMoreScreens.kt` ~1,215, `PlannerContent.kt` ~1,207, `SharedWorkoutLoggerContent.kt` ~1,142, `SharedTrendCharts.kt` ~1,047), making edits and diffs harder to review.

## Acceptance Criteria
- Split `SharedMoreScreens.kt` into dedicated `MealsContent.kt`, `SettingsContent.kt`, and `TemplatesContent.kt`.
- Extract bottom sheets and modal dialogs from `SharedWorkoutLoggerContent.kt` into cohesive sub-files.
- No functional regressions; keep KMP unit and build checks green.
""",
    },
    {
        "title": "docs(repo): reconcile README, PROPOSED ADRs (025-032), and remove stale .bak and 0-byte files",
        "labels": ["docs", "priority:medium"],
        "body": """## Problem
- `README.md` still describes M7 as in progress and states there is "no in-app set logger" despite ADR-033 through ADR-040 shipping.
- Six ADRs (`025`, `028`, `029`, `030`, `031`, `032`) remain `PROPOSED`, and `ADR-031` directly contradicts the shipped in-app logger.
- `data/fitnotes/README.md` contains a known stale merge-safety claim (`ez-bar-skullcrusher`).
- Stale files remain in the tree: `js/ui/*.bak`, root 0-byte files `A` and `Task`, and outdated `audit.txt`.

## Acceptance Criteria
- Update `README.md` to reflect the current KMP/CMP architecture and shipped features.
- Formally supersede/withdraw `ADR-031` and promote or resolve `ADR-025`, `028`, `029`, `030`, `032`.
- Remove `.bak` and 0-byte stray files and fix or retire `data/fitnotes/README.md` and `audit.txt`.
""",
    },
    {
        "title": "feat(persistence): enable Room exportSchema and add automated migration tests",
        "labels": ["enhancement", "area:persistence", "priority:high"],
        "body": """## Problem
`AppDatabase` is currently `version = 1` with `exportSchema = false` and no migration tests. Any future schema addition risks crashing existing installs or silently wiping logged workouts.

## Acceptance Criteria
- Enable `exportSchema = true` and commit the version 1 schema JSON.
- Add Room `MigrationTestHelper` coverage for future schema upgrades.
- Document the Room migration checklist alongside `docs/MIGRATIONS.md`.
""",
    },
    {
        "title": "feat(persistence): replace destructive full-replace importSnapshot with timestamped record merge",
        "labels": ["enhancement", "area:persistence", "priority:high"],
        "body": """## Problem
`DataRepository.importSnapshot()` replaces local state in full, making multi-device offline workflows (Phone ↔ Tablet ↔ Desktop via Syncthing, OneDrive, or LAN QR handoff) risky.

## Acceptance Criteria
- Add `updatedAt` and `deletedAt` tombstone fields to core synced entities.
- Implement deterministic, idempotent per-record merge on import (last-write-wins per entity ID, preserving non-conflicting sessions logged on different devices).
- Support optional folder-watch auto-sync and local-LAN QR diff handoff without any cloud server or account.
""",
    },
    {
        "title": "feat(persistence): migrate wasmJs web storage from localStorage to IndexedDB/OPFS",
        "labels": ["enhancement", "area:persistence", "area:kmp", "priority:medium"],
        "body": """## Problem
`WebLocalStorageRepository` relies on `localStorage`, which has a ~5-10 MB quota and synchronous serialization overhead as workout logs, meals, and custom exercises grow.

## Acceptance Criteria
- Back `wasmJs` persistence with IndexedDB (or OPFS) behind `DataRepository`.
- Provide automatic one-time migration from existing `localStorage` data.
- Verify offline round-trip persistence per ADR-001 and ADR-011.
""",
    },
    {
        "title": "feat(engine): add closed-loop progression and mesocycle volume ramp (MEV to MAV/MRV)",
        "labels": ["enhancement", "area:engine", "priority:high"],
        "body": """## Problem
`PlannerEngine.generate()` is currently open-loop: `PlanRequest` takes no logged history or e1RMs, working sets/reps/intensity stay flat across Weeks 1-3 (only `rir` steps down), and deloads are hardcoded to the final week when `blockWeeks >= 4`.

## Acceptance Criteria
- Feed logged history / working maxes into block generation to drive progressive overload (linear, double progression, or wave loading per style).
- Ramp weekly set volume across accumulation weeks from `MEV` toward `MAV`/`MRV` before a configurable deload week.
- Support reactive deload triggers when e1RM stalls/drops or average RIR drifts upward.
""",
    },
    {
        "title": "feat(engine): port ADR-022 equipment substitution map to Kotlin PlannerEngine",
        "labels": ["enhancement", "area:engine", "area:kmp", "priority:high"],
        "body": """## Problem
`PlannerEngine.kt` currently enforces strict `ex.equipment.all { it in availableEquip }` without the ADR-022 equipment substitution map, causing kettlebell-only and home-gym profiles to lose dozens of valid exercises.

## Acceptance Criteria
- Load and apply the ADR-022 equipment substitution map inside `PlannerEngine.kt`.
- Surface substituted implement labels clearly in generated sessions.
- Add parity unit tests comparing JS and Kotlin candidate pools for Kettlebell-Only and Dumbbell-Only profiles.
""",
    },
    {
        "title": "feat(engine): account for secondaryMuscles in weekly MRV selection headroom",
        "labels": ["enhancement", "area:engine", "priority:medium"],
        "body": """## Problem
`PlannerEngine.buildLoadSession()` checks `mrvPenalty` and `minHeadroom` only on `chosen.primaryMuscles`, ignoring `secondaryMuscles` (at 0.5x weight). Heavy pressing/pulling plus isolations can push triceps, biceps, or anterior delts over MRV.

## Acceptance Criteria
- Include `secondaryMuscles` (0.5x set weight) in MRV headroom checks and scoring penalties during accessory selection.
- Add unit tests confirming secondary-heavy muscles stay within MRV bounds.
""",
    },
    {
        "title": "feat(engine): bracket e1RM estimation above 12 reps to prevent phantom PRs",
        "labels": ["enhancement", "area:engine", "priority:medium"],
        "body": """## Problem
`WorkoutLogic.estimate1RmKg()` uses unconstrained Epley (`weight * (1 + reps / 30)`), which significantly overestimates 1RM on high-rep sets (15-20+ reps) and triggers false PR badges.

## Acceptance Criteria
- Cap or bracket e1RM estimation above 12 reps (or apply ADR-023 confidence tiers / Brzycki-Epley blend).
- Preserve rep-anchored maxes (`atReps`, ADR-040) for high-rep PR tracking without distorting 1RM charts.
- Add unit tests across 1, 5, 10, 15, and 20 rep ranges.
""",
    },
    {
        "title": "feat(engine): add pre-workout Readiness check-in (Sleep, Soreness, Energy) with deterministic scaling",
        "labels": ["enhancement", "area:engine", "area:logger", "priority:high"],
        "body": """## Proposal
Before starting a session, offer an optional 5-second 3-slider check-in (**Sleep / Joint Soreness / Energy**). Feed the score into deterministic engine rules (ADR-002) to scale today's working sets, adjust target RIR/intensity, or swap high-axial-load lifts for joint-friendly equivalence variants.

## Acceptance Criteria
- Optional pre-start readiness prompt (skippable with one tap).
- Pure, deterministic scaling rules with a concise explanation of any adjustments made.
- Store readiness scores on `WorkoutSessionEntity` for Trends correlation.
""",
    },
    {
        "title": "feat(engine): add fatigue-aware Time Crunch (30m) antagonist superset generator",
        "labels": ["enhancement", "area:engine", "priority:medium"],
        "body": """## Proposal
Add a "Time Crunch (30m)" toggle in Program Builder / Session launch that pairs non-competing movement patterns (`push_h` + `pull_h`, `quad` + `hamstring`) into supersets with staggered rest timers while flagging shared grip or axial-load conflicts.

## Acceptance Criteria
- Deterministic pairing rules that respect fatigue budget and avoid pairing two grip- or spinal-loading-heavy lifts.
- Emit native `superset` blocks with estimated session duration.
""",
    },
    {
        "title": "feat(engine): support custom home-gym plate inventory and warm-up plate-change minimization",
        "labels": ["enhancement", "area:engine", "area:logger", "priority:medium"],
        "body": """## Proposal
Extend plate math beyond an infinite commercial-gym plate rack to support exact home-gym plate inventories (e.g., 1 pair of 45s, 2 pairs of 25s, micro-plates) and optimize warm-up load ladders to minimize stripping and reloading plates between sets.

## Acceptance Criteria
- Configurable plate inventory (denomination + pair count) per equipment profile.
- `computePlateLoad()` respects finite plate counts and snaps to nearest achievable load when exact load is unavailable.
- Warm-up generator prefers plate-additive steps where possible.
""",
    },
    {
        "title": "feat(engine): add calisthenics/skill leverage progression ladders and modular catalog packs",
        "labels": ["enhancement", "area:engine", "priority:medium"],
        "body": """## Proposal
1. Support leverage/skill progression ladders for bodyweight movements (e.g., Band Pull-Up → Strict → Weighted; Tuck → Advanced Tuck) where linear weight loading doesn't apply.
2. Allow drop-in local JSON/CSV catalog packs (Kettlebell Sport, Calisthenics Skills, Rehab/PT, Travel Hotel Gym) validated against the core schema.

## Acceptance Criteria
- Schema extension for optional `progressionParentId` / `progressionNextId` on exercises.
- Local pack importer that runs the same schema/safety validation rules as the core catalog.
""",
    },
    {
        "title": "feat(engine): add Mesocycle Replay and counterfactual progression simulator",
        "labels": ["enhancement", "area:engine", "area:analytics", "priority:low"],
        "body": """## Proposal
Add an offline simulation view that replays the last 8-12 weeks of logged sets against candidate progression models (Linear vs. Double Progression vs. RIR-driven auto-deload) to show where MRV or deload thresholds would have triggered.

## Acceptance Criteria
- Pure Kotlin simulation over local completed-set history (no side effects on stored data).
- Side-by-side summary of projected volume, MRV crossings, and deload timing.
""",
    },
    {
        "title": "feat(logger): add floating expandable rest timer (-15s/+15s/skip) and Undo snackbar for deletions",
        "labels": ["enhancement", "area:logger", "priority:high"],
        "body": """## Proposal
1. Add a persistent, compact floating rest timer bar inside `SharedWorkoutLoggerContent` that auto-starts on set completion and expands with `-15s`, `+15s`, and `Skip` controls (synced with `RestTimerService` on Android).
2. Add an `Undo` snackbar whenever a set or exercise is deleted so accidental gym-floor taps are recoverable.

## Acceptance Criteria
- Floating rest timer visible across Focus, List, and Card modes.
- Deleting a set or exercise shows a 5-second Undo snackbar that restores the exact records.
""",
    },
    {
        "title": "feat(logger): add explicit per-dumbbell weight header (lb/kg per db) and per-exercise increments",
        "labels": ["enhancement", "area:logger", "priority:high"],
        "body": """## Proposal
Eliminate weight-logging ambiguity on unilateral/dumbbell exercises and allow fine-grained stepping per lift.

## Acceptance Criteria
- Display explicit `lb per db` / `kg per db` column/stepper labels on dumbbell exercises, with a per-exercise `Two weights (count both)` toggle for volume math.
- Allow per-exercise default weight increment (e.g., 2.5 lb for OHP/curls, 5-10 lb for deadlifts/squats).
""",
    },
    {
        "title": "feat(logger): add live session Fatigue Budget and MRV gauge while editing workouts",
        "labels": ["enhancement", "area:logger", "area:engine", "priority:high"],
        "body": """## Proposal
Bring weekly muscle volume and MRV accounting directly into the Workout Overview and Logger as a live fuel gauge. Swapping an exercise or adding drop/working sets recalculates effective weekly sets (ADR-040) against `MV/MEV/MAV/MRV` in real time.

## Acceptance Criteria
- Live pill/bar indicator showing impacted muscles' weekly sets vs. `MEV`/`MRV` as exercises or sets are edited.
- Visual warning when an edit pushes a muscle above `MRV`.
""",
    },
    {
        "title": "feat(logger): add Busy Gym one-tap equipment-lockout session re-router",
        "labels": ["enhancement", "area:logger", "area:engine", "priority:medium"],
        "body": """## Proposal
When a rack, cable stack, or machine is occupied during a live workout, allow one-tap temporary lockout of that implement to re-route remaining uncompleted exercises while preserving target muscle volume and fatigue balance.

## Acceptance Criteria
- Temporary per-session equipment exclusion toggle without mutating the saved gym profile.
- Deterministic replacement of remaining uncompleted exercises using available implements and ADR-037 equivalence classes.
""",
    },
    {
        "title": "feat(logger): add Gym HUD ergonomics (screen-awake, OLED true-black, haptics, volume-key complete)",
        "labels": ["enhancement", "area:logger", "priority:high"],
        "body": """## Proposal
Optimize the active workout logger for sweaty/chalky hands and 60-90 minute gym sessions.

## Acceptance Criteria
- Optional `Keep Screen On` toggle during active workouts.
- True-black OLED theme (`#000000`) option in Appearance settings.
- Haptic feedback on set completion and rest-timer expiry.
- Optional Android hardware volume-button shortcut to complete the focused set without touching the screen.
""",
    },
    {
        "title": "feat(analytics): add composable Trends cards, 15-muscle MEV/MRV ring grid, and Weekly PRs card",
        "labels": ["enhancement", "area:analytics", "priority:high"],
        "body": """## Proposal
Close the remaining analytics UX gaps from `docs/COMPETITIVE-UX-REVIEW.md` using existing `landmarks.json` and completed-set data—100% unlocked and local.

## Acceptance Criteria
- 15-muscle circular progress-ring grid shaded by `MV / MEV / MAV / MRV` status.
- Weekly `M–S` streak/activity strip and Weekly Personal Records highlight card.
- Pin/reorder composable chart cards across Exercise, Muscle, Training, and Measurement categories with global timeframe selector (`1w`–`All`).
""",
    },
    {
        "title": "feat(analytics): add 1-screen Post-Workout Replay recap card",
        "labels": ["enhancement", "area:analytics", "area:logger", "priority:medium"],
        "body": """## Proposal
When tapping `Finish` on a workout, present a concise 1-screen recap summarizing the session's real training impact.

## Acceptance Criteria
- Show total ADR-040 effective sets, PRs achieved, muscles moved from `<MEV` into `MAV`, and any muscle pushed over `MRV`.
- Include one deterministic next-session recommendation (e.g., weight bump or volume trim).
""",
    },
    {
        "title": "feat(nutrition): link Meal Tracker to training calendar and Trends plus offline food staples/barcode lookup",
        "labels": ["enhancement", "area:nutrition", "area:analytics", "priority:medium"],
        "body": """## Proposal
Connect the existing Meal Tracker with the workout schedule and Trends charts so training and nutrition work as one system.

## Acceptance Criteria
- Support separate training-day vs. rest-day calorie/carb macro targets automatically driven by the calendar.
- Overlay daily protein/calorie adherence against bodyweight and e1RM trends in `Trends`.
- Add a fast offline common-foods library (and optional cached barcode lookup) for quicker logging.
""",
    },
    {
        "title": "feat(presets): add curated Top 12 classic strength and hypertrophy program presets",
        "labels": ["enhancement", "area:presets", "area:engine", "priority:high"],
        "body": """## Proposal
Ship a curated library of ~12 proven community training programs (`5/3/1`, `GZCLP`, `StrongLifts 5x5`, `PHUL`, `Reddit PPL`, `nSuns`, etc.) built on the existing `% 1RM` ramps and `AMRAP (+)` schema without exposing raw scripting syntax.

## Acceptance Criteria
- Author presets as validated data in `StaticProgramsFile` (ADR-012 compliant).
- Support previewing multi-week progressions side-by-side before scheduling onto the calendar.
""",
    },
    {
        "title": "feat(ui): add Tablet Gym Wallboard two-pane layout for large screens",
        "labels": ["enhancement", "area:kmp", "area:logger", "priority:medium"],
        "body": """## Proposal
On large screens (Android tablets, Desktop/Web wide viewports), render an adaptive two-pane **Gym Wallboard** layout during active workouts.

## Acceptance Criteria
- Left pane: focused active exercise, giant steppers/plate loader, form cues, and high-visibility rest/interval clock readable from across the room.
- Right pane: full workout exercise queue and live weekly muscle-volume summary.
- Automatically activates above compact tablet width breakpoints (`>= 840dp`).
""",
    },
    {
        "title": "feat(ecosystem): add Android Health Connect sync, HR-gated rest timer, and Obsidian Markdown export",
        "labels": ["enhancement", "area:ecosystem", "priority:medium"],
        "body": """## Proposal
Add local-first integrations that connect Fitness-Trainer to the rest of the user's device and personal knowledge workflow without requiring cloud accounts.

## Acceptance Criteria
- **Android Health Connect:** Opt-in write of completed workout sessions and read of heart rate / bodyweight.
- **HR-gated rest timer:** Optional mode that alerts when live HR drops below a user-configured recovery threshold (e.g., 120 BPM) instead of a fixed countdown.
- **Obsidian Markdown export:** One-tap export of a completed workout (or weekly summary) as clean frontmatter + Markdown table for local note vaults.
""",
    },
]


def run_gh(args: list[str], capture: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["gh", *args],
        text=True,
        capture_output=capture,
        check=False,
    )


def ensure_labels(dry_run: bool) -> None:
    for name, color, desc in LABELS:
        if dry_run:
            print(f"[dry-run] label: {name} (#{color}) - {desc}")
            continue
        res = run_gh(["label", "create", name, "--repo", REPO, "--color", color, "--description", desc, "--force"])
        if res.returncode != 0:
            print(f"WARN: failed to ensure label {name}: {res.stderr.strip()}", file=sys.stderr)


def fetch_existing_titles() -> set[str]:
    res = run_gh(["api", "--paginate", f"repos/{REPO}/issues?state=all&per_page=100"])
    if res.returncode != 0:
        print(f"ERROR: gh api failed (is `gh` authenticated?):\n{res.stderr.strip()}", file=sys.stderr)
        sys.exit(1)
    # --paginate can concatenate JSON arrays; parse each array safely
    decoder = json.JSONDecoder()
    raw = res.stdout.strip()
    idx = 0
    titles: set[str] = set()
    while idx < len(raw):
        obj, end = decoder.raw_decode(raw, idx)
        if isinstance(obj, list):
            for item in obj:
                if isinstance(item, dict) and "pull_request" not in item and "title" in item:
                    titles.add(str(item["title"]).strip())
        idx = end
        while idx < len(raw) and raw[idx].isspace():
            idx += 1
    return titles


def main() -> None:
    parser = argparse.ArgumentParser(description="Idempotently create Fitness-Trainer roadmap issues.")
    parser.add_argument("--dry-run", action="store_true", help="Preview labels and issues without creating them.")
    args = parser.parse_args()

    print(f"Repository: {REPO}")
    print(f"Planned issues: {len(ISSUES)}")

    ensure_labels(args.dry_run)

    existing_titles = set() if args.dry_run else fetch_existing_titles()
    created = 0
    skipped = 0

    for issue in ISSUES:
        title = str(issue["title"]).strip()
        labels = [str(l) for l in issue["labels"]]  # type: ignore[index]
        body = str(issue["body"]).strip()

        if title in existing_titles:
            print(f"SKIP (exists): {title}")
            skipped += 1
            continue

        if args.dry_run:
            print(f"[dry-run] CREATE: {title} | labels={labels}")
            created += 1
            continue

        cmd = ["issue", "create", "--repo", REPO, "--title", title, "--body", body]
        for lbl in labels:
            cmd.extend(["--label", lbl])
        res = run_gh(cmd)
        if res.returncode != 0:
            print(f"ERROR creating '{title}': {res.stderr.strip()}", file=sys.stderr)
            sys.exit(1)
        url = res.stdout.strip()
        print(f"CREATED: {url} — {title}")
        created += 1

    print(f"\nDone. Created: {created}, Skipped: {skipped}, Total: {len(ISSUES)}")


if __name__ == "__main__":
    main()

# Fitness Trainer

Local-first workout planner, logger, and analytics app built with **Flutter/Dart** (`flutter_app/`) targeting **Android** (tablet-first Gym Wallboard + phone) and **macOS desktop** from a single codebase (see [`ADR-041`](docs/adr/ADR-041-unified-flutter-dart-app.md)).

## Architecture

- **UI & Navigation:** Flutter Material 3, `flutter_riverpod`, `go_router`
- **Persistence:** Local-only **Drift (SQLite)** (`fitness_trainer.sqlite`, `schemaVersion = 2`) with lossless JSON v2 backup/merge export and SAF daily auto-backup
- **Engine (`flutter_app/lib/engine/`):** Deterministic pure-Dart `WorkoutLogic`, `PlannerEngine`, `ProgressionEngine`, `FatigueBudgetEngine`, `ReadinessEngine`, `BusyGymRerouter`, `PresetExpander`, `TrendsAnalytics`, and `WorkoutReplay`
- **Data (`flutter_app/assets/data/`):** Bundled offline JSON datasets sourced from `data/` and `tools/`
- **Privacy:** Zero accounts, zero cloud sync, zero telemetry, zero `INTERNET` permission

## Quick Start

```bash
cd flutter_app
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test

# Launch on macOS (press 'r' for hot reload, 'R' for hot restart)
flutter run -d macos

# Launch on Android emulator / USB device
flutter run -d android
```

## Key Features

- **Calendar Home & Gym Logger (`/`, `/session/:id`):** Month calendar with status dots, responsive **Tablet Gym Wallboard** (`>= 840dp`) plus Focus/List/Card/Timer modes, Pre-Workout Readiness Check-In, Live Fatigue Budget & 7-Day MRV gauge, Busy Gym one-tap equipment-lockout re-router, Gym HUD ergonomics (Keep Awake, OLED Blackout, Volume-Down set completion, voiceover timers), and Post-Workout Replay.
- **Planner (`/plan`):** Closed-loop Program Builder (MEV → MAV/MRV mesocycle volume ramp, double progression, reactive deload detection), Daily WOD (HIIT & CrossFit benchmarks respecting `avoidJoints`), and Top 12 Classic Strength & Hypertrophy Presets with Training Max percentage ramps and AMRAP sets.
- **Trends (`/trends`):** Composable analytics dashboard with weekly activity strip, 15-muscle MEV/MRV ring grid, weekly PRs, `fl_chart` e1RM progression (12-rep capped Epley), and bodyweight tracker.
- **Catalog, Templates & Meals (`/catalog`, `/templates`, `/meals`):** 557-exercise catalog with custom exercises, reusable workout templates, and slot-grouped macro tracker.
- **Settings (`/settings`):** Gym equipment profiles, training defaults (`avoidJoints`, RIR, rest timer, per-exercise increments), themes/accents/UI scaling, and JSON v2 backup export/import.

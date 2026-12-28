# Fitness Trainer

Local-first workout planner, logger, and analytics app built with **Flutter/Dart** (`flutter_app/`) targeting **macOS** and **Android** from a single codebase.

## Architecture

- **UI & Navigation:** Flutter Material 3, `flutter_riverpod`, `go_router`
- **Persistence:** Local-only **Drift (SQLite)** with lossless v2 JSON backup export/import (`SharedBackupPayload` compatible)
- **Engine (`lib/engine/`):** Deterministic pure-Dart `WorkoutLogic`, `PlannerEngine`, and `TrendsAnalytics`
- **Data (`flutter_app/assets/data/`):** Bundled offline JSON datasets sourced from `data/` and `tools/`
- **Privacy:** Zero accounts, zero cloud sync, zero telemetry, zero AI bloat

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

- **Calendar Home & Logger (`/`, `/session/:id`):** Month calendar with status dots, Focus/List/Card modes, split `−`/`+` steppers + tap-to-type numeric entry, barbell-only inline plate math, floating rest timer, ADR-037 swap ranking, and Undo snackbars.
- **Planner (`/plan`):** Program Builder (with deloads & secondary-muscle MRV guard), Daily WOD (HIIT & CrossFit benchmarks respecting `avoidJoints`), and Classic Presets.
- **Trends (`/trends`):** Weekly activity strip, 15-muscle MEV/MRV ring grid, weekly PRs, `fl_chart` e1RM progression (12-rep capped Epley), and bodyweight tracker.
- **Catalog, Templates & Meals (`/catalog`, `/templates`, `/meals`):** Filterable exercise catalog with instructions & smart substitutes, reusable workout templates, and slot-grouped macro tracker.
- **Settings (`/settings`):** Gym equipment profiles, training defaults (`avoidJoints`, RIR, rest timer), themes/accents/UI scaling, and JSON v2 backup export/import.

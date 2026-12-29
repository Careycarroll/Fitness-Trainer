# ADR-041 — Unify Android Tablet and macOS Desktop under Flutter/Dart

**Status:** ACCEPTED
**Date:** 2026-12-28
**Supersedes:** ADR-001, ADR-033, ADR-039
**Refines:** ADR-004, ADR-011
**Related:** ADR-002, ADR-012, ADR-040

---

## Decision

We will maintain a single unified **Flutter/Dart** application in `flutter_app/` targeting **Android** (tablet-first Gym Wallboard + phone) and **macOS desktop** (`⌘K` command palette, `⌘1`–`⌘7` navigation shortcuts, wide split-pane layouts) from one codebase.

- **UI & State:** Flutter Material 3, `flutter_riverpod`, and `go_router`.
- **Persistence:** Local-only **Drift (SQLite)** (`fitness_trainer.sqlite`) with non-destructive versioned migrations (`MigrationStrategy`) and lossless JSON v2 backup/merge export (`AutoBackupService` + manual export/import).
- **Rules & Analytics Engine (`flutter_app/lib/engine/`):** Deterministic pure-Dart modules (`PlannerEngine`, `ProgressionEngine`, `FatigueBudgetEngine`, `ReadinessEngine`, `BusyGymRerouter`, `PresetExpander`, `WorkoutLogic`, `TrendsAnalytics`, `WorkoutReplay`) completely decoupled from UI and storage.
- **Offline & Privacy Invariant:** Zero accounts, zero paywalls, zero telemetry, and zero `INTERNET` permission in the core gym application. Legacy `js/` PWA, Capacitor, and Kotlin/Compose Multiplatform (`native-android/`, `:shared`) codebases are retired.

---

## Context

The project evolved through three earlier platform architectures:
1. **ADR-001 (Vite + vanilla JS PWA):** Proved the deterministic rules engine and offline-first model, but browser audio, background timers, and gym-floor ergonomics hit platform limits.
2. **ADR-033 (Capacitor Android + native Kotlin):** Improved Android logging ergonomics, but split maintenance across Web and native codebases.
3. **ADR-039 (Kotlin & Compose Multiplatform):** Unified Kotlin code, but `wasmJs` bundle complexity and Apple desktop tooling friction slowed iteration compared to Flutter's mature Android + macOS desktop support and sub-second hot reload.

Consolidating onto Flutter/Dart with Drift SQLite delivers native performance on both Android tablets (primary workout device) and macOS desktop (planning and analytics) with a single pure-Dart engine and 100% local-first privacy.

---

## Consequences

**Positive**

- Single codebase and single test suite (`flutter analyze && flutter test`) covering Android tablet, Android phone, and macOS desktop.
- Fast iteration with hot reload, responsive `>= 840dp` Gym Wallboard layouts, and zero web/native feature drift.
- Strong local persistence via Drift SQLite with explicit `onUpgrade` migrations and lossless JSON v2 backups.

**Negative / accepted**

- Platform-specific hardware hooks (Android TTS/audio cues, Keep Awake, Volume-Down set completion, SAF auto-backup) sit behind lightweight `MethodChannel` services (`AudioCueService`, `GymHudService`, `AutoBackupService`).
- Historical Web PWA and KMP/Room references in earlier ADRs remain immutable for historical traceability and are formally superseded by this record.

**Review condition**

Revisit only if Flutter drops first-class support for Android or macOS desktop targets or if Drift/SQLite ceases to meet local-first reliability requirements.

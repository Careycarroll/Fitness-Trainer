# AGENTS.md — Working with Fitness-Trainer

Rules and architecture invariants for any AI agent (Antigravity, Claude, Gemini, etc.) working on this repository.

## 1. Repository Architecture (`ADR-041`)

- **Unified App (`flutter_app/`):** Single **Flutter/Dart** codebase targeting **Android** (tablet-first Gym Wallboard + phone) and **macOS desktop** (`⌘K` command palette, `⌘1`–`⌘7` shortcuts).
- **State & Navigation:** `flutter_riverpod` + `go_router` + Material 3.
- **Local Persistence:** **Drift (SQLite)** (`flutter_app/lib/data/db/app_database.dart`, `tables.dart`). Zero accounts, zero telemetry, zero `INTERNET` permission in the core gym app.
- **Pure Engine (`flutter_app/lib/engine/`):** Deterministic pure-Dart rules, progression, fatigue, readiness, plate math, and analytics modules—no Flutter/UI imports inside `lib/engine/`.
- **Data Pipeline (`data/` + `tools/` → `flutter_app/assets/data/`):**
  - Exercise catalog CSVs live in `data/exercises/*.csv`; `flutter_app/assets/data/exercises.seed.json` is generated via `python3 tools/build_seed.py` and validated via `python3 tools/validate_exercise_seed.py`.
  - Classic presets in `flutter_app/assets/data/static_programs.json` are maintained via `python3 tools/build_classic_presets.py` (fail-closed validation against `exercises.seed.json`).

> Legacy `js/` PWA, Vite, Capacitor, and Kotlin/Compose Multiplatform (`native-android/`, `:shared`) stacks are retired. Never emit `npm run check`, `vite preview`, `cap:sync`, or `./gradlew` commands unless specifically editing Android native platform channels under `flutter_app/android/`.

---

## 2. Core Engineering Rules

### Read the real shape before writing code
Never infer a field name, Drift column, JSON key, provider name, or file path from memory or another project. Inspect the target file first (`lib/data/db/tables.dart`, `lib/engine/engine_models.dart`, `lib/providers/*.dart`).

### Project-specific invariants
- **Data holds values, code holds shapes (`ADR-012`):** Never put control flow, gates, or validators into JSON.
- **Determinism (`ADR-002`):** The same `PlanRequest` and `seed` must produce byte-identical output.
- **Fail closed:** Unknown safety gates (`avoidJoints`), missing equipment tokens, or broken `exerciseId`s must fail validation—never silently permit.
- **Non-destructive Drift migrations:** Always increment `schemaVersion` and write explicit `onUpgrade` steps in `AppDatabase.migration`; never recreate/wipe user tables.
- **ADRs are immutable once `ACCEPTED`:** Never edit an accepted ADR to change a decision. Write a new sequential ADR (`docs/adr/ADR-XXX-...md`) that supersedes or refines it, and update **both** tables in `docs/adr/README.md`.
- **Markdown hygiene:** `markdownlint` is active; keep heading hierarchy consistent and fence code blocks with explicit language tags (`dart`, `bash`, `json`).

---

## 3. Verification, Git & GitHub Workflow

- **Environment:** macOS, `zsh`, `gh` CLI already authenticated (never emit `gh auth login`), `flutter` and `python3` installed locally. Android Emulator AVD: `Pixel7_API35`.
- **One chained `&&` gate before committing:** Never run `git commit` or `gh issue close` on a separate line after a check—chain with `&&` so failures stop execution.
- **Standard Flutter verification & push block:**

```bash
cd "/Users/careycarroll/Github Projects/Fitness-Trainer/flutter_app" && \
  flutter analyze && \
  flutter test && \
  cd "/Users/careycarroll/Github Projects/Fitness-Trainer" && \
  git add <changed-files> && \
  git commit -m "type(scope): concise summary

Explain why the change was made and any key tradeoffs.

Closes #<issue-number>" && \
  git push origin main
```

- **Drift codegen** (only when `tables.dart` or `app_database.dart` changes):

```bash
cd "/Users/careycarroll/Github Projects/Fitness-Trainer/flutter_app" && \
  dart run build_runner build --delete-conflicting-outputs
```

- **Catalog validation** (only when `data/exercises/*.csv` or `assets/data/*.json` changes):

```bash
cd "/Users/careycarroll/Github Projects/Fitness-Trainer" && \
  python3 tools/validate_exercise_seed.py
```

### Issue & Commit Governance
- Every non-trivial feature, refactor, or bug fix should reference its GitHub issue (`Closes #<N>`) so landing on `main` closes it automatically.
- Commit messages should explain **why** (decisions, root causes, and limitations), not just list touched filenames.
- Prefer surgical edits over full-file rewrites to keep diffs reviewable.

---

## 4. Versioning & Release Control

- **Semantic Versioning (`flutter_app/pubspec.yaml`):** Use `MAJOR.MINOR.PATCH+BUILD` starting at `1.0.0+1`:
  - **Patch (`1.0.x`)**: bug fixes, UI/layout fixes, and exercise catalog additions.
  - **Minor (`1.x.0`)**: new user-facing features (e.g., live barcode scanning, Garmin bio-brief).
  - **Major (`x.0.0`)**: breaking sync/schema format changes or major architectural overhauls.
  - **`+BUILD`**: always increment monotonically (`+1`, `+2`, `+3`, …) so Android allows clean in-place APK upgrades.
- **Branching Policy:**
  - Keep `main` always green (`flutter analyze && flutter test`) and releasable.
  - Small fixes and catalog updates may land directly on `main`.
  - Multi-day features should use a short-lived branch (`feat/<slug>`), merge to `main` once verified, and close their GitHub issue.
- **Local Release Publishing (No GitHub Actions CI):**
  - Never commit `.apk`, `.zip`, `.dmg`, or keystore files into git history; publish binaries exclusively via **GitHub Releases**.
  - Cut releases locally with `./tools/release.sh` (use `./tools/release.sh --dry-run` to build and inspect artifacts without tagging/publishing).
- **Android Release Signing:**
  - `flutter_app/android/app/build.gradle.kts` reads signing credentials from `flutter_app/android/key.properties` when present and falls back to `debug` signing otherwise.
  - `key.properties` and `*.jks`/`*.keystore` files are gitignored and must stay local outside the repository.

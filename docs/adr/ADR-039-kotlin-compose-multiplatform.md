# ADR-039 — Unify Android, Web, iOS, and macOS under Kotlin & Compose Multiplatform

**Status:** SUPERSEDED (migrated to unified Flutter/Dart in flutter_app/)
**Date:** 2026-12-07
**Supersedes:** nothing
**Refines:** ADR-001, ADR-033
**Related:** ADR-002, ADR-012

---

## Decision

We will converge the Fitness-Trainer application onto a shared **Kotlin Multiplatform (KMP)** and **Compose Multiplatform (CMP)** codebase anchored in a `:shared` module (`commonMain`), targeting **Android**, **Web (`wasmJs`)**, and future **iOS** and **macOS** builds from a single UI and rules engine. Platform-specific capabilities (local persistence, workout audio/TTS, file backup, and offline Service Worker caching) sit behind `expect`/`actual` or interface boundaries.

The migration proceeds incrementally: first extracting pure-Kotlin `WorkoutLogic` and `PlannerEngine` into `:shared/commonMain` while keeping `native-android/` and the `js/` PWA green; then abstracting storage/audio; and finally moving the Compose UI to `commonMain` and enabling `wasmJs` and Apple targets.

---

## Context

Maintaining two independent UIs and engines—a Vite + vanilla JS PWA (`js/`) and a native Kotlin + Jetpack Compose Android app (`native-android/`)—creates feature drift and doubles every UX change (logger layouts, scheduling, WOD editing, voice-over cues). Because `native-android/` is already authored in Kotlin `2.1.20` and Jetpack Compose, migrating to KMP/CMP lets us reuse the existing Compose UI and engine across Android, Web, iOS, and macOS.

Rejected alternatives:
1. **Continue dual-codebase maintenance (`js/` + `native-android/`):** Guarantees ongoing drift and duplicated effort across every new feature and future Apple targets.
2. **Return to a Capacitor-only WebView wrapper:** Loses native Compose responsiveness, foreground `RestTimerService` reliability, and native macOS/iOS ergonomics.

---

## Consequences

**Positive**

- Single source of truth for `PlannerEngine`, `WorkoutLogic`, and Compose UI across Android, Web, iOS, and macOS.
- Eliminates feature parity bugs between Web and native clients.

**Negative / accepted**

- Compose for Web (`wasmJs`) produces a larger initial bundle than vanilla JS and requires a Service Worker wrapper to preserve ADR-001 offline behavior.
- OS-specific integrations (`RestTimerService` + DND alarm audio on Android, `speechSynthesis` on Web, `AVSpeechSynthesizer` on Apple) remain platform-specific behind thin abstractions.

**Review condition**

Revisit if Compose Multiplatform Web (`wasmJs`) bundle size or Safari compatibility prevents reliable offline gym usage per ADR-001.

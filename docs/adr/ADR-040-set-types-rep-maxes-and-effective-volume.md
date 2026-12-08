# ADR-040 — Set types, rep-anchored maxes, and effective-set volume

**Status:** ACCEPTED
**Date:** 2026-12-08
**Supersedes:** nothing
**Refines:** ADR-023 (working maxes), ADR-035 (periodization)
**Related:** #80, #169, #173

---

## Decision

### 1. Expanded set types across all platforms

`SharedSet.setType` and `LoggedSetEntity.setType` support:

- `working` — standard working set (`S#`, counts `1.0` toward volume)
- `warmup` — warm-up set (`W`, excluded from working volume and e1RM)
- `amrap` — as many reps as possible (`+`, counts `1.0` toward volume)
- `failure` — set explicitly taken to concentric failure (`F`, `rir = 0.0`, counts `1.0`)
- `backoff` — lighter volume/technique set after a heavy top set (`B`, weighted by RIR/intensity)
- `drop` — drop-set child linked via `parentSetId` (`D#`, `restSec` typically `0–15s`)
- `myorep` — myo-rep burst child linked via `parentSetId` (`M#`, short `15s` rest)
- `rest_pause` — heavy rest-pause child linked via `parentSetId` (`RP#`, `15–20s` rest at working weight)
- `cluster` — intra-set cluster mini-set linked via `parentSetId` (`C#`, `15–20s` rest at heavy load)

### 2. Rep-anchored maxes (`atReps`)

`KnownMaxEntry` / `SharedKnownMaxEntry` carries `atReps: Int = 1`:

- `atReps = 1` represents a 1RM (preserving full backward compatibility with ADR-023).
- `atReps > 1` (e.g. `atReps = 10` for a tested 10RM) records a rep-anchored working max directly without stacking an Epley estimate on top of a high-rep test.

### 3. Effective-set weekly volume weighting

Weekly muscle volume (`WorkoutLogic.effectiveSetWeight(setType, rir, intensityPct)`) weights sets by proximity to failure rather than counting every non-warmup row identically:

- `warmup` → `0.0`
- Child intensification sets (`drop`, `myorep`, `rest_pause`, `cluster` with `parentSetId != null`) → `0.5` (one intensification extension adds half a stimulus set rather than doubling set count)
- `backoff` or low-effort sets (`rir >= 4.0`, or `intensityPct < 55`) → `0.5`
- All other working sets (`working`, `amrap`, `failure`, `rir < 4.0`) → `1.0`

---

## Context

ADR-023 left only `e1rm` (1RM) and did not address drop sets, rest-pause, cluster sets, back-off sets, or tested rep-maxes (such as 10RM programs). Counting half-load 10×10 back-off sets or child drop bursts at `1.0` each inflated weekly set counts far above MRV. Weighting by `setType` and `rir` keeps RP volume landmarks meaningful across hypertrophy, strength, and intensification styles.

#!/usr/bin/env python3
"""Build/merge the curated Top 12 Classic Strength & Hypertrophy presets.

Idempotent: preserves all existing Classic and Jim Stoppani programs while
adding the 7 missing iconic programs and upgrading GZCLP with AMRAP flags.
Validates every exerciseId against flutter_app/assets/data/exercises.seed.json
and fails closed on any unknown ID or invalid prescription.
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SEED_PATH = ROOT / "flutter_app" / "assets" / "data" / "exercises.seed.json"
PROGRAMS_PATH = ROOT / "flutter_app" / "assets" / "data" / "static_programs.json"


def load_exercise_map() -> dict[str, dict]:
    raw = json.loads(SEED_PATH.read_text(encoding="utf-8"))
    items = raw["exercises"] if isinstance(raw, dict) and "exercises" in raw else raw
    return {ex["id"]: ex for ex in items}


def ex_item(
    by_id: dict[str, dict],
    ex_id: str,
    set_count: int,
    reps: int | None = None,
    *,
    rest_sec: int = 120,
    rir: int = 2,
    intensity_pct: int | None = None,
    is_amrap: bool = False,
    set_ramps: list[dict] | None = None,
) -> dict:
    if ex_id not in by_id:
        raise ValueError(f"Unknown exerciseId: {ex_id}")
    ex = by_id[ex_id]
    obj: dict = {
        "exerciseId": ex_id,
        "exerciseName": ex["name"],
        "trackingType": ex.get("trackingType", "weight_reps"),
        "setCount": set_count,
        "restSec": rest_sec,
        "rir": rir,
        "isAmrap": is_amrap,
    }
    if reps is not None:
        obj["reps"] = reps
    if intensity_pct is not None:
        obj["intensityPct"] = intensity_pct
    if set_ramps is not None:
        obj["setRamps"] = set_ramps
        obj["setCount"] = len(set_ramps)
    return obj


def straight_block(item: dict) -> dict:
    return {"blockType": "straight", "items": [item]}


def pick_existing(by_id: dict[str, dict], *candidates: str) -> str:
    for c in candidates:
        if c in by_id:
            return c
    raise ValueError(f"None of candidate exercise IDs found: {candidates}")


def build_531_bbb(by_id: dict[str, dict]) -> dict:
    ohp = pick_existing(by_id, "overhead-press", "barbell-overhead-press", "military-press")
    dl = pick_existing(by_id, "conventional-deadlift", "deadlift")
    bp = pick_existing(by_id, "barbell-bench-press", "bench-press")
    sq = pick_existing(by_id, "back-squat", "barbell-back-squat")
    pull = pick_existing(by_id, "pull-up", "lat-pulldown")
    row = pick_existing(by_id, "barbell-row", "bent-over-row")
    core = pick_existing(by_id, "hanging-leg-raise", "plank", "ab-wheel-rollout")

    week_schemes = [
        (1, False, [(65, 5, False), (75, 5, False), (85, 5, True)]),
        (2, False, [(70, 3, False), (80, 3, False), (90, 3, True)]),
        (3, False, [(75, 5, False), (85, 3, False), (95, 1, True)]),
        (4, True, [(40, 5, False), (50, 5, False), (60, 5, False)]),
    ]
    lifts = [
        ("Day 1 · OHP 5/3/1 + BBB", ohp, pull),
        ("Day 2 · Deadlift 5/3/1 + BBB", dl, core),
        ("Day 3 · Bench 5/3/1 + BBB", bp, row),
        ("Day 4 · Squat 5/3/1 + BBB", sq, core),
    ]

    weeks = []
    for w_num, is_deload, scheme in week_schemes:
        ramps = [
            {"reps": r, "intensityPct": p, "isAmrap": am, "rir": 0 if am else (4 if is_deload else 2)}
            for p, r, am in scheme
        ]
        sessions = []
        for label, main_id, acc_id in lifts:
            sessions.append({
                "dayLabel": label,
                "blocks": [
                    straight_block(ex_item(by_id, main_id, len(ramps), rest_sec=180, rir=4 if is_deload else 1, set_ramps=ramps)),
                    straight_block(ex_item(by_id, main_id, 3 if is_deload else 5, 10, rest_sec=90, rir=3 if is_deload else 2, intensity_pct=50)),
                    straight_block(ex_item(by_id, acc_id, 3 if is_deload else 5, 10, rest_sec=90, rir=2)),
                ],
            })
        weeks.append({"week": w_num, "isDeload": is_deload, "sessions": sessions})

    return {
        "id": "classic_531_bbb",
        "name": "Wendler 5/3/1 Boring But Big",
        "category": "Classic",
        "summary": "4-day percentage-based strength block with 5/3/1 AMRAP top sets, 5×10 BBB volume, and Week 4 deload.",
        "trainingMaxFactor": 0.9,
        "difficulty": "Intermediate",
        "goal": "Strength & Hypertrophy",
        "weeks": weeks,
    }


def build_stronglifts_5x5(by_id: dict[str, dict]) -> dict:
    sq = pick_existing(by_id, "back-squat", "barbell-back-squat")
    bp = pick_existing(by_id, "barbell-bench-press", "bench-press")
    row = pick_existing(by_id, "barbell-row", "bent-over-row")
    ohp = pick_existing(by_id, "overhead-press", "barbell-overhead-press", "military-press")
    dl = pick_existing(by_id, "conventional-deadlift", "deadlift")

    day_a = {
        "dayLabel": "Workout A · Squat / Bench / Row",
        "blocks": [
            straight_block(ex_item(by_id, sq, 5, 5, rest_sec=180, rir=2)),
            straight_block(ex_item(by_id, bp, 5, 5, rest_sec=180, rir=2)),
            straight_block(ex_item(by_id, row, 5, 5, rest_sec=150, rir=2)),
        ],
    }
    day_b = {
        "dayLabel": "Workout B · Squat / OHP / Deadlift",
        "blocks": [
            straight_block(ex_item(by_id, sq, 5, 5, rest_sec=180, rir=2)),
            straight_block(ex_item(by_id, ohp, 5, 5, rest_sec=180, rir=2)),
            straight_block(ex_item(by_id, dl, 1, 5, rest_sec=240, rir=1)),
        ],
    }

    weeks = []
    for w in range(1, 5):
        sessions = [day_a, day_b, day_a] if w % 2 == 1 else [day_b, day_a, day_b]
        weeks.append({"week": w, "isDeload": False, "sessions": sessions})

    return {
        "id": "classic_sl_5x5",
        "name": "StrongLifts 5×5",
        "category": "Classic",
        "summary": "Classic 3-day A/B linear progression built around 5×5 barbell compounds and 1×5 deadlifts.",
        "trainingMaxFactor": 1.0,
        "difficulty": "Beginner",
        "goal": "Strength",
        "weeks": weeks,
    }


def build_starting_strength(by_id: dict[str, dict]) -> dict:
    sq = pick_existing(by_id, "back-squat", "barbell-back-squat")
    bp = pick_existing(by_id, "barbell-bench-press", "bench-press")
    dl = pick_existing(by_id, "conventional-deadlift", "deadlift")
    ohp = pick_existing(by_id, "overhead-press", "barbell-overhead-press", "military-press")
    pc = pick_existing(by_id, "power-clean", "barbell-row")

    day_a = {
        "dayLabel": "Workout A · Squat / Bench / Deadlift",
        "blocks": [
            straight_block(ex_item(by_id, sq, 3, 5, rest_sec=180, rir=1)),
            straight_block(ex_item(by_id, bp, 3, 5, rest_sec=180, rir=1)),
            straight_block(ex_item(by_id, dl, 1, 5, rest_sec=240, rir=1)),
        ],
    }
    day_b = {
        "dayLabel": "Workout B · Squat / OHP / Power Clean",
        "blocks": [
            straight_block(ex_item(by_id, sq, 3, 5, rest_sec=180, rir=1)),
            straight_block(ex_item(by_id, ohp, 3, 5, rest_sec=180, rir=1)),
            straight_block(ex_item(by_id, pc, 5, 3, rest_sec=150, rir=2)),
        ],
    }

    weeks = []
    for w in range(1, 5):
        sessions = [day_a, day_b, day_a] if w % 2 == 1 else [day_b, day_a, day_b]
        weeks.append({"week": w, "isDeload": False, "sessions": sessions})

    return {
        "id": "classic_starting_strength",
        "name": "Starting Strength",
        "category": "Classic",
        "summary": "Iconic 3-day novice barbell program using 3×5 linear progression on the core compound lifts.",
        "trainingMaxFactor": 1.0,
        "difficulty": "Beginner",
        "goal": "Strength",
        "weeks": weeks,
    }


def build_nsuns_4day(by_id: dict[str, dict]) -> dict:
    bp = pick_existing(by_id, "barbell-bench-press", "bench-press")
    ohp = pick_existing(by_id, "overhead-press", "barbell-overhead-press", "military-press")
    sq = pick_existing(by_id, "back-squat", "barbell-back-squat")
    dl = pick_existing(by_id, "conventional-deadlift", "deadlift")
    cgbp = pick_existing(by_id, "close-grip-bench-press", bp)
    rdl = pick_existing(by_id, "romanian-deadlift", dl)
    fsq = pick_existing(by_id, "front-squat", sq)
    row = pick_existing(by_id, "barbell-row", "lat-pulldown")
    curl = pick_existing(by_id, "barbell-curl", "dumbbell-curl")

    t1_ramp = [
        {"reps": 5, "intensityPct": 75, "isAmrap": False, "rir": 3},
        {"reps": 3, "intensityPct": 85, "isAmrap": False, "rir": 2},
        {"reps": 1, "intensityPct": 95, "isAmrap": True, "rir": 0},
        {"reps": 3, "intensityPct": 90, "isAmrap": False, "rir": 1},
        {"reps": 3, "intensityPct": 85, "isAmrap": False, "rir": 2},
        {"reps": 3, "intensityPct": 80, "isAmrap": False, "rir": 2},
        {"reps": 5, "intensityPct": 75, "isAmrap": False, "rir": 2},
        {"reps": 5, "intensityPct": 70, "isAmrap": False, "rir": 2},
        {"reps": 5, "intensityPct": 65, "isAmrap": True, "rir": 0},
    ]
    t2_ramp = [
        {"reps": 6, "intensityPct": 50, "isAmrap": False, "rir": 3},
        {"reps": 5, "intensityPct": 60, "isAmrap": False, "rir": 2},
        {"reps": 3, "intensityPct": 70, "isAmrap": False, "rir": 2},
        {"reps": 5, "intensityPct": 70, "isAmrap": False, "rir": 2},
        {"reps": 7, "intensityPct": 70, "isAmrap": False, "rir": 2},
        {"reps": 4, "intensityPct": 70, "isAmrap": False, "rir": 2},
        {"reps": 6, "intensityPct": 70, "isAmrap": False, "rir": 2},
        {"reps": 8, "intensityPct": 70, "isAmrap": False, "rir": 1},
    ]

    days = [
        ("Day 1 · Bench Volume / OHP", bp, ohp, row),
        ("Day 2 · Squat / RDL", sq, rdl, curl),
        ("Day 3 · Bench 1+ / Close-Grip", bp, cgbp, row),
        ("Day 4 · Deadlift 1+ / Front Squat", dl, fsq, curl),
    ]

    weeks = []
    for w in range(1, 5):
        sessions = [
            {
                "dayLabel": label,
                "blocks": [
                    straight_block(ex_item(by_id, t1, len(t1_ramp), rest_sec=150, rir=1, set_ramps=t1_ramp)),
                    straight_block(ex_item(by_id, t2, len(t2_ramp), rest_sec=120, rir=2, set_ramps=t2_ramp)),
                    straight_block(ex_item(by_id, acc, 3, 12, rest_sec=90, rir=2)),
                ],
            }
            for label, t1, t2, acc in days
        ]
        weeks.append({"week": w, "isDeload": False, "sessions": sessions})

    return {
        "id": "classic_nsuns_531_lp",
        "name": "nSuns 5/3/1 LP (4-Day)",
        "category": "Classic",
        "summary": "High-volume 4-day linear progression with 9-set T1 ramps, 1+ & final AMRAP sets, and 8-set T2 compounds.",
        "trainingMaxFactor": 0.9,
        "difficulty": "Intermediate",
        "goal": "Strength",
        "weeks": weeks,
    }


def build_reddit_ppl(by_id: dict[str, dict]) -> dict:
    bp = pick_existing(by_id, "barbell-bench-press", "bench-press")
    ohp = pick_existing(by_id, "overhead-press", "barbell-overhead-press", "military-press")
    lat = pick_existing(by_id, "dumbbell-lateral-raise", "lateral-raise")
    dl = pick_existing(by_id, "conventional-deadlift", "deadlift")
    row = pick_existing(by_id, "barbell-row", "bent-over-row")
    pulldown = pick_existing(by_id, "lat-pulldown", "pull-up")
    fp = pick_existing(by_id, "face-pull", lat)
    curl = pick_existing(by_id, "barbell-curl", "dumbbell-curl")
    sq = pick_existing(by_id, "back-squat", "barbell-back-squat")
    rdl = pick_existing(by_id, "romanian-deadlift", dl)
    lp = pick_existing(by_id, "leg-press", sq)

    sessions = [
        {"dayLabel": "Push 1 · Bench Focus", "blocks": [
            straight_block(ex_item(by_id, bp, 5, 5, rest_sec=180, rir=1, is_amrap=True)),
            straight_block(ex_item(by_id, ohp, 3, 10, rest_sec=120, rir=2)),
            straight_block(ex_item(by_id, lat, 3, 15, rest_sec=60, rir=1)),
        ]},
        {"dayLabel": "Pull 1 · Deadlift Focus", "blocks": [
            straight_block(ex_item(by_id, dl, 1, 5, rest_sec=240, rir=1, is_amrap=True)),
            straight_block(ex_item(by_id, pulldown, 3, 10, rest_sec=90, rir=2)),
            straight_block(ex_item(by_id, fp, 4, 15, rest_sec=60, rir=2)),
            straight_block(ex_item(by_id, curl, 4, 10, rest_sec=60, rir=1)),
        ]},
        {"dayLabel": "Legs 1 · Squat Focus", "blocks": [
            straight_block(ex_item(by_id, sq, 3, 5, rest_sec=180, rir=1, is_amrap=True)),
            straight_block(ex_item(by_id, rdl, 3, 10, rest_sec=120, rir=2)),
            straight_block(ex_item(by_id, lp, 3, 12, rest_sec=90, rir=2)),
        ]},
        {"dayLabel": "Push 2 · OHP Focus", "blocks": [
            straight_block(ex_item(by_id, ohp, 5, 5, rest_sec=180, rir=1, is_amrap=True)),
            straight_block(ex_item(by_id, bp, 3, 10, rest_sec=120, rir=2)),
            straight_block(ex_item(by_id, lat, 3, 15, rest_sec=60, rir=1)),
        ]},
        {"dayLabel": "Pull 2 · Row Focus", "blocks": [
            straight_block(ex_item(by_id, row, 5, 5, rest_sec=180, rir=1, is_amrap=True)),
            straight_block(ex_item(by_id, pulldown, 3, 10, rest_sec=90, rir=2)),
            straight_block(ex_item(by_id, fp, 4, 15, rest_sec=60, rir=2)),
            straight_block(ex_item(by_id, curl, 4, 10, rest_sec=60, rir=1)),
        ]},
        {"dayLabel": "Legs 2 · Squat Volume", "blocks": [
            straight_block(ex_item(by_id, sq, 3, 5, rest_sec=180, rir=1, is_amrap=True)),
            straight_block(ex_item(by_id, rdl, 3, 10, rest_sec=120, rir=2)),
            straight_block(ex_item(by_id, lp, 3, 12, rest_sec=90, rir=2)),
        ]},
    ]

    return {
        "id": "classic_reddit_ppl",
        "name": "Metallicadpa 6-Day PPL",
        "category": "Classic",
        "summary": "6-day Push/Pull/Legs split pairing 5×5+ strength main lifts with high-frequency hypertrophy accessories.",
        "trainingMaxFactor": 1.0,
        "difficulty": "Intermediate",
        "goal": "Strength & Hypertrophy",
        "weeks": [{"week": w, "isDeload": False, "sessions": sessions} for w in range(1, 5)],
    }


def build_lyle_gbr(by_id: dict[str, dict]) -> dict:
    bp = pick_existing(by_id, "barbell-bench-press", "bench-press")
    row = pick_existing(by_id, "barbell-row", "bent-over-row")
    ohp = pick_existing(by_id, "overhead-press", "barbell-overhead-press", "military-press")
    pulldown = pick_existing(by_id, "lat-pulldown", "pull-up")
    curl = pick_existing(by_id, "barbell-curl", "dumbbell-curl")
    sq = pick_existing(by_id, "back-squat", "barbell-back-squat")
    rdl = pick_existing(by_id, "romanian-deadlift", "conventional-deadlift")
    lp = pick_existing(by_id, "leg-press", sq)

    upper = {
        "dayLabel": "Upper · Compound + Isolation",
        "blocks": [
            straight_block(ex_item(by_id, bp, 4, 8, rest_sec=150, rir=2)),
            straight_block(ex_item(by_id, row, 4, 8, rest_sec=150, rir=2)),
            straight_block(ex_item(by_id, ohp, 3, 10, rest_sec=90, rir=2)),
            straight_block(ex_item(by_id, pulldown, 3, 12, rest_sec=90, rir=2)),
            straight_block(ex_item(by_id, curl, 2, 12, rest_sec=60, rir=1)),
        ],
    }
    lower = {
        "dayLabel": "Lower · Squat + Hinge",
        "blocks": [
            straight_block(ex_item(by_id, sq, 4, 8, rest_sec=180, rir=2)),
            straight_block(ex_item(by_id, rdl, 4, 8, rest_sec=150, rir=2)),
            straight_block(ex_item(by_id, lp, 3, 12, rest_sec=90, rir=2)),
        ],
    }

    weeks = [
        {"week": w, "isDeload": False, "sessions": [upper, lower, upper, lower]}
        for w in range(1, 5)
    ]

    return {
        "id": "classic_lyle_gbr",
        "name": "Lyle McDonald Generic Bulking Routine",
        "category": "Classic",
        "summary": "Evidence-based 4-day Upper/Lower hypertrophy template with 6–8 rep compounds and 10–12 rep accessories.",
        "trainingMaxFactor": 1.0,
        "difficulty": "Intermediate",
        "goal": "Hypertrophy",
        "weeks": weeks,
    }


def build_texas_method(by_id: dict[str, dict]) -> dict:
    sq = pick_existing(by_id, "back-squat", "barbell-back-squat")
    bp = pick_existing(by_id, "barbell-bench-press", "bench-press")
    dl = pick_existing(by_id, "conventional-deadlift", "deadlift")
    ohp = pick_existing(by_id, "overhead-press", "barbell-overhead-press", "military-press")
    pull = pick_existing(by_id, "pull-up", "lat-pulldown")

    weeks = []
    for w in range(1, 5):
        pr_pct = 86 + w * 2  # 88, 90, 92, 94
        weeks.append({
            "week": w,
            "isDeload": False,
            "sessions": [
                {"dayLabel": "Monday · Volume Day", "blocks": [
                    straight_block(ex_item(by_id, sq, 5, 5, rest_sec=180, rir=2, intensity_pct=80)),
                    straight_block(ex_item(by_id, bp, 5, 5, rest_sec=180, rir=2, intensity_pct=80)),
                    straight_block(ex_item(by_id, dl, 1, 5, rest_sec=240, rir=2, intensity_pct=80)),
                ]},
                {"dayLabel": "Wednesday · Recovery Day", "blocks": [
                    straight_block(ex_item(by_id, sq, 2, 5, rest_sec=120, rir=3, intensity_pct=65)),
                    straight_block(ex_item(by_id, ohp, 3, 5, rest_sec=120, rir=3, intensity_pct=65)),
                    straight_block(ex_item(by_id, pull, 3, 8, rest_sec=90, rir=2)),
                ]},
                {"dayLabel": "Friday · Intensity PR Day", "blocks": [
                    straight_block(ex_item(by_id, sq, 1, 5, rest_sec=240, rir=0, intensity_pct=pr_pct, is_amrap=True)),
                    straight_block(ex_item(by_id, bp, 1, 5, rest_sec=240, rir=0, intensity_pct=pr_pct, is_amrap=True)),
                    straight_block(ex_item(by_id, dl, 1, 5, rest_sec=240, rir=0, intensity_pct=pr_pct, is_amrap=True)),
                ]},
            ],
        })

    return {
        "id": "classic_texas_method",
        "name": "The Texas Method",
        "category": "Classic",
        "summary": "3-day intermediate weekly undulation: Monday Volume (5×5 @ 80%), Wednesday Recovery (65%), Friday PR Day (5+).",
        "trainingMaxFactor": 1.0,
        "difficulty": "Intermediate",
        "goal": "Strength",
        "weeks": weeks,
    }


def upgrade_gzclp(program: dict) -> dict:
    for w in program.get("weeks", []):
        for s in w.get("sessions", []):
            for b in s.get("blocks", []):
                for item in b.get("items", []):
                    sc = item.get("setCount", 0)
                    reps = item.get("reps", 0)
                    if (sc == 5 and reps == 3) or (sc == 3 and reps == 15):
                        item["isAmrap"] = True
    return program


def validate(programs: list[dict], by_id: dict[str, dict]) -> None:
    seen: set[str] = set()
    for p in programs:
        pid = p["id"]
        if pid in seen:
            raise ValueError(f"Duplicate program id: {pid}")
        seen.add(pid)
        for w in p.get("weeks", []):
            for s in w.get("sessions", []):
                for b in s.get("blocks", []):
                    for item in b.get("items", []):
                        ex_id = item["exerciseId"]
                        if ex_id not in by_id:
                            raise ValueError(f"Program {pid} references unknown exerciseId: {ex_id}")
                        pct = item.get("intensityPct")
                        if pct is not None and not (30 <= pct <= 100):
                            raise ValueError(f"Program {pid} invalid intensityPct: {pct}")
                        for r in item.get("setRamps", []):
                            if (r.get("reps") or 0) <= 0:
                                raise ValueError(f"Program {pid} ramp missing positive reps")
                            rp = r.get("intensityPct")
                            if rp is not None and not (30 <= rp <= 100):
                                raise ValueError(f"Program {pid} invalid ramp intensityPct: {rp}")


def main() -> None:
    by_id = load_exercise_map()
    data = json.loads(PROGRAMS_PATH.read_text(encoding="utf-8"))
    existing = data.get("programs", [])
    by_pid = {p["id"]: p for p in existing}

    if "classic_gzclp" in by_pid:
        by_pid["classic_gzclp"] = upgrade_gzclp(by_pid["classic_gzclp"])

    new_presets = [
        build_531_bbb(by_id),
        build_stronglifts_5x5(by_id),
        build_starting_strength(by_id),
        build_nsuns_4day(by_id),
        build_reddit_ppl(by_id),
        build_lyle_gbr(by_id),
        build_texas_method(by_id),
    ]
    for p in new_presets:
        by_pid[p["id"]] = p

    top12_order = [
        "classic_gzclp",
        "classic_phul",
        "classic_phat",
        "classic_arnold",
        "classic_bw_rr",
        "classic_531_bbb",
        "classic_sl_5x5",
        "classic_starting_strength",
        "classic_nsuns_531_lp",
        "classic_reddit_ppl",
        "classic_lyle_gbr",
        "classic_texas_method",
    ]
    ordered = [by_pid[pid] for pid in top12_order if pid in by_pid]
    ordered_ids = {p["id"] for p in ordered}
    for p in existing:
        if p["id"] not in ordered_ids:
            ordered.append(by_pid[p["id"]])

    validate(ordered, by_id)
    data["programs"] = ordered
    PROGRAMS_PATH.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print(f"OK: wrote {len(ordered)} programs ({len(top12_order)} curated Classic + rest), 0 errors.")


if __name__ == "__main__":
    main()

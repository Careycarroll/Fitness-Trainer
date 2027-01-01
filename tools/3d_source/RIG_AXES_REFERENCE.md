# Mannequin Rig — Bone Axes & Rotation Reference

Verified directly from `flutter_app/assets/models/mannequin.glb` (23-bone armature built by `tools/3d_source/prep_zanatomy.py`).

## 1. World Coordinate Systems

| Axis | Blender (`prep_zanatomy.py` / `exercise_pose_lib.py`) | glTF / Filament (`gpu_mannequin_viewer.dart`) |
| :--- | :--- | :--- |
| **+X / -X** | `+X` = Anatomical **Left** (viewer's right) / `-X` = **Right** | `+X` = Anatomical **Left** / `-X` = **Right** |
| **+Y / -Y** | `-Y` = **Front** (anterior) / `+Y` = **Back** (posterior) | `+Y` = **Up** / `-Y` = **Down** |
| **+Z / -Z** | `+Z` = **Up** (feet at `0`, crown at `1.78m`) / `-Z` = **Down** | `+Z` = **Front** / `-Z` = **Back** |

---

## 2. Right-Hand Rule in Every Bone's Local Space

In Blender, every bone's local **`+Y`** points along the bone from **head → tail**.
- **X Rotation:** `+X` rotates `+Y → +Z` | `-X` rotates `+Y → -Z`
- **Y Rotation (axial twist):** `+Y` rotates `+Z → +X` | `-Y` rotates `+Z → -X`
- **Z Rotation:** `+Z` rotates `+Y → -X` | `-Z` rotates `+Y → +X`

---

## 3. Complete 23-Bone Axis & Movement Table (Blender Rest Pose)

### Spine & Head (`+X = Left`, `+Y = Up`, `+Z = Front`)

| Bone | Parent | `+X` / `-X` Rotation | `+Y` / `-Y` Rotation (Twist) | `+Z` / `-Z` Rotation |
| :--- | :--- | :--- | :--- | :--- |
| `hips` | *(root)* | `+` Pitch pelvis forward / `-` Tilt back | `+` Turn left / `-` Turn right | `+` Tilt right / `-` Tilt left |
| `spine` | `hips` | `+` Lean torso forward / `-` Arch back | `+` Twist left / `-` Twist right | `+` Side-bend right / `-` Side-bend left |
| `chest` | `spine` | `+` Flex upper back forward / `-` Extend chest | `+` Twist left / `-` Twist right | `+` Side-bend right / `-` Side-bend left |
| `neck` | `chest` | `+` Chin down / `-` Look up | `+` Turn head left / `-` Turn right | `+` Ear to right shoulder / `-` Left |
| `head` | `neck` | `+` Nod down / `-` Tilt up | `+` Look left / `-` Look right | `+` Tilt right / `-` Tilt left |

### Shoulders / Clavicles (`+Z = Back`)

| Bone | Parent | Local `+Y` (Bone) | `+X` / `-X` Rotation | `+Y` / `-Y` Rotation | `+Z` / `-Z` Rotation |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `shoulder.L` | `chest` | Left & Up | `+` Retract (pull back) / `-` Protract (forward) | Axial roll | `+` Shrug up / `-` Depress down |
| `shoulder.R` | `chest` | Right & Up | `+` Retract (pull back) / `-` Protract (forward) | Axial roll | `+` Depress down / `-` Shrug up |

### Arms & Hands (`+X = Left`, `+Y = Down`, `+Z = Back`, Palm = `-Z`)

| Bone | Parent | `+X` / `-X` Rotation | `+Y` / `-Y` Rotation (Twist) | `+Z` / `-Z` Rotation |
| :--- | :--- | :--- | :--- | :--- |
| `upper_arm.L` | `shoulder.L` | `+` Swing arm **back** / `-` Raise arm **forward** | `+` Internal rot / `-` External rot | `+` Adduct **inward** / `-` Abduct **outward** |
| `upper_arm.R` | `shoulder.R` | `+` Swing arm **back** / `-` Raise arm **forward** | `+` External rot / `-` Internal rot | `+` Abduct **outward** / `-` Adduct **inward** |
| `forearm.L` | `upper_arm.L` | `+` Hyperextend / `-` **Bend elbow (curl)** | `+` **Pronate** (palm inward) / `-` Supinate | `+` Bend inward / `-` Bend outward |
| `forearm.R` | `upper_arm.R` | `+` Hyperextend / `-` **Bend elbow (curl)** | `+` Supinate / `-` **Pronate** (palm inward) | `+` Bend outward / `-` Bend inward |
| `hand.L` | `forearm.L` | `+` Wrist extension / `-` Wrist flexion | Axial twist | `+` Radial dev / `-` Ulnar dev |
| `hand.R` | `forearm.R` | `+` Wrist extension / `-` Wrist flexion | Axial twist | `+` Ulnar dev / `-` Radial dev |
| `fingers.L` / `fingers.R` | `hand.L/R` | `+` Extend **back** / `-` **Curl into palm (fist)** | — | — |
| `fingers_tip.L` / `fingers_tip.R` | `fingers.L/R` | `+` Extend **back** / `-` **Curl into palm (fist)** | — | — |

### Legs & Feet

| Bone | Parent | Local Axes (`+X`, `+Y`, `+Z`) | `+X` / `-X` Rotation | `+Y` / `-Y` Rotation | `+Z` / `-Z` Rotation |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `thigh.L` | `hips` | Left, Down, Back | `+` Hip extension (back) / `-` **Hip flexion (knee up)** | `+` Internal rot / `-` **External rot** | `+` Adduct **inward** / `-` **Abduct outward** |
| `thigh.R` | `hips` | Left, Down, Back | `+` Hip extension (back) / `-` **Hip flexion (knee up)** | `+` **External rot** / `-` Internal rot | `+` **Abduct outward** / `-` Adduct **inward** |
| `shin.L` | `thigh.L` | Left, Down, Back | `+` **Bend knee** / `-` Hyperextend | Tibial twist | `+` Swing ankle **inward** / `-` Outward |
| `shin.R` | `thigh.R` | Left, Down, Back | `+` **Bend knee** / `-` Hyperextend | Tibial twist | `+` Swing ankle outward / `-` **Inward** |
| `foot.L` | `shin.L` | Left, Front, Down | `+` Plantarflex (point toes) / `-` **Dorsiflex (toes up)** | `+` Invert / `-` Evert | `+` Toe **inward** / `-` **Toe outward** |
| `foot.R` | `shin.R` | Left, Front, Down | `+` Plantarflex (point toes) / `-` **Dorsiflex (toes up)** | `+` Evert / `-` Invert | `+` **Toe outward** / `-` Toe **inward** |

---

## 4. World-Space IK `PoseSpec` Reference (`exercise_pose_lib.py`)

When authoring poses in `exercise_pose_lib.py`, prefer world-space targets over raw Euler angles:
- `pelvis_offset = (dx, dy_back, dz_up)` — `+dy` shifts hips backward (hinge/squat), `-dz` lowers hips.
- `torso_lean_deg` — `+` leans torso forward toward `-Y`.
- `stance_half_x` — half-distance between left/right ankles (`0.20m` = `0.40m` shoulder-width stance).
- `knee_pole_x`, `knee_pole_y` — world target knees track toward (`knee_pole_x > stance_half_x` keeps knees tracking outward over toes).
- `hand_target_sym = (x_abs, y_ant_post, z_height)` — symmetric **wrist** target in meters (`-y` = in front of body, `+z` = height above floor).
- `elbow_pole_sym = (x_abs, y_ant_post, z_height)` — world direction elbows point toward.
- `forearm_roll_deg` — `+` pronates both palms inward (`0` = supinated curl, `70–90` = neutral hammer, `150` = overhand).
- `fist_curl` — `0.0` = open hand, `0.2` = relaxed natural curve, `1.0` = closed athletic fist.

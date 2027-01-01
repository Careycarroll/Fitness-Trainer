"""
Reusable World-Space 2-Bone IK Solver & Pattern-Grouped Exercise Library (Issue #296).

Eliminates Euler-angle gimbal lock, knee valgus, and foot sliding by defining
reusable anatomical start/finish poses in world-space coordinates (planted
ankles, knee/elbow pole targets, pelvis height/shift, 360-degree singularity-free
torso orientation, and wrist/barbell targets) and solving exact bone quaternions
per sampled frame.

Coordinate convention (Blender world space for normalized Z-Anatomy mannequin):
  +X = anatomical LEFT (viewer's right when looking at the front)
  -X = anatomical RIGHT (viewer's left when looking at the front)
  -Y = ANTERIOR (front of body; glTF +Z after export)
  +Y = POSTERIOR (back of body; glTF -Z after export)
  +Z = UP (feet at z=0, head crown at z=1.78m, rest hips at z=0.8346m)
"""

import math
from dataclasses import dataclass
from typing import Dict, List, Optional, Tuple

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _lerp_opt_vec3(
    a: Optional[Tuple[float, float, float]],
    b: Optional[Tuple[float, float, float]],
    t: float,
) -> Optional[Tuple[float, float, float]]:
    if a is not None and b is not None:
        return (
            _lerp(a[0], b[0], t),
            _lerp(a[1], b[1], t),
            _lerp(a[2], b[2], t),
        )
    return b if t >= 0.5 else a


def _solve_two_bone_ik(
    root: Vector,
    target: Vector,
    l1: float,
    l2: float,
    pole_hint: Vector,
) -> Tuple[Vector, Vector]:
    """
    Analytical 2-bone IK in world space.
    Returns (mid_joint_world, end_joint_world) where |mid - root| = l1 and
    |end - mid| = l2, with the bend plane aligned toward `pole_hint`.
    """
    to_target = target - root
    dist = to_target.length
    min_d = abs(l1 - l2) + 1e-4
    max_d = (l1 + l2) - 1e-4

    if dist < 1e-6:
        dir_rt = Vector((0.0, 0.0, -1.0))
        clamped_d = min_d
    else:
        dir_rt = to_target / dist
        clamped_d = max(min_d, min(max_d, dist))

    cos_a = (l1 * l1 + clamped_d * clamped_d - l2 * l2) / (2.0 * l1 * clamped_d)
    cos_a = max(-1.0, min(1.0, cos_a))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))

    pole_vec = pole_hint - root
    bend_dir = pole_vec - dir_rt * pole_vec.dot(dir_rt)
    if bend_dir.length < 1e-6:
        ref = Vector((0.0, -1.0, 0.0)) if abs(dir_rt.y) < 0.9 else Vector((1.0, 0.0, 0.0))
        bend_dir = (ref - dir_rt * ref.dot(dir_rt)).normalized()
    else:
        bend_dir.normalize()

    mid = root + dir_rt * (l1 * cos_a) + bend_dir * (l1 * sin_a)
    end = root + dir_rt * clamped_d
    return mid, end


def _align_bone_world(
    arm_obj: bpy.types.Object,
    bname: str,
    desired_dir: Vector,
    desired_ref_axis: Optional[Vector] = None,
    ref_local_axis: str = "Z",
) -> None:
    """
    Rotate pose bone `bname` so its local +Y axis points along `desired_dir`
    (world space), optionally aligning its local `ref_local_axis` ('X' or 'Z')
    toward `desired_ref_axis` with zero Euler gimbal artifacts.
    """
    pb = arm_obj.pose.bones.get(bname)
    if pb is None:
        return

    bpy.context.view_layer.update()
    m_cur = arm_obj.matrix_world @ pb.matrix
    cur_y = m_cur.to_3x3().col[1].normalized()
    tgt_y = desired_dir.normalized()

    q_swing = cur_y.rotation_difference(tgt_y)
    r_new = q_swing.to_matrix() @ m_cur.to_3x3()

    if desired_ref_axis is not None and desired_ref_axis.length > 1e-6:
        ref_proj = desired_ref_axis - tgt_y * desired_ref_axis.dot(tgt_y)
        if ref_proj.length > 1e-5:
            ref_proj.normalize()
            col_idx = 0 if ref_local_axis == "X" else 2
            cur_ref = r_new.col[col_idx].normalized()
            cur_ref = cur_ref - tgt_y * cur_ref.dot(tgt_y)
            if cur_ref.length > 1e-5:
                cur_ref.normalize()
                cos_t = max(-1.0, min(1.0, cur_ref.dot(ref_proj)))
                sin_t = cur_ref.cross(ref_proj).dot(tgt_y)
                twist = math.atan2(sin_t, cos_t)
                r_new = Quaternion(tgt_y, twist).to_matrix() @ r_new

    m_target = r_new.to_4x4()
    m_target.translation = m_cur.translation
    pb.matrix = arm_obj.matrix_world.inverted() @ m_target
    bpy.context.view_layer.update()


@dataclass
class BarbellAnchor:
    """
    Prop-first grip anchor for any two-handed rigid bar (barbell, EZ bar, lat bar, med ball).
    Drives `prop_bar` directly and locks `hand.L` / `hand.R` palm creases onto
    exact ±`grip_half_x` knurling points with zero lateral hand sliding or wrist tilt.
    """
    bar_pos: Tuple[float, float, float]
    grip_half_x: float = 0.27
    palm_dir: Tuple[float, float, float] = (0.0, -0.95, 0.30)
    knuckle_dir: Tuple[float, float, float] = (0.0, 0.30, 0.95)
    bar_rot_deg: Tuple[float, float, float] = (0.0, 0.0, 0.0)
    bar_arc_y: float = 0.0
    bar_arc_z: float = 0.0
    grip_pronate_deg: float = 0.0
    palm_len_frac: float = 0.96
    palm_depth_m: float = 0.024


def _slerp_dir(
    a: Tuple[float, float, float],
    b: Tuple[float, float, float],
    t: float,
) -> Tuple[float, float, float]:
    va = Vector(a).normalized()
    vb = Vector(b).normalized()
    dot = max(-1.0, min(1.0, va.dot(vb)))
    if dot > 0.9995:
        v = va.lerp(vb, t).normalized()
    else:
        omega = math.acos(dot)
        sin_o = math.sin(omega)
        if abs(sin_o) < 1e-5:
            v = va.lerp(vb, t).normalized()
        else:
            v = (
                va * (math.sin((1.0 - t) * omega) / sin_o)
                + vb * (math.sin(t * omega) / sin_o)
            ).normalized()
    return (v.x, v.y, v.z)


def _lerp_barbell_anchor(a: BarbellAnchor, b: BarbellAnchor, t: float) -> BarbellAnchor:
    arc_sin = math.sin(math.pi * t)
    arc_y = _lerp(a.bar_arc_y, b.bar_arc_y, t) * arc_sin
    arc_z = _lerp(a.bar_arc_z, b.bar_arc_z, t) * arc_sin
    return BarbellAnchor(
        bar_pos=(
            _lerp(a.bar_pos[0], b.bar_pos[0], t),
            _lerp(a.bar_pos[1], b.bar_pos[1], t) + arc_y,
            _lerp(a.bar_pos[2], b.bar_pos[2], t) + arc_z,
        ),
        grip_half_x=_lerp(a.grip_half_x, b.grip_half_x, t),
        palm_dir=_slerp_dir(a.palm_dir, b.palm_dir, t),
        knuckle_dir=_slerp_dir(a.knuckle_dir, b.knuckle_dir, t),
        bar_rot_deg=(
            _lerp(a.bar_rot_deg[0], b.bar_rot_deg[0], t),
            _lerp(a.bar_rot_deg[1], b.bar_rot_deg[1], t),
            _lerp(a.bar_rot_deg[2], b.bar_rot_deg[2], t),
        ),
        bar_arc_y=_lerp(a.bar_arc_y, b.bar_arc_y, t),
        bar_arc_z=_lerp(a.bar_arc_z, b.bar_arc_z, t),
        grip_pronate_deg=_lerp(a.grip_pronate_deg, b.grip_pronate_deg, t),
        palm_len_frac=_lerp(a.palm_len_frac, b.palm_len_frac, t),
        palm_depth_m=_lerp(a.palm_depth_m, b.palm_depth_m, t),
    )


@dataclass
class PoseSpec:
    """
    World-space anatomical pose specification (feet at z=0, front at -Y).
    All lengths in meters, angles in degrees.
    """
    # Pelvis offset from rest hips position (0.0, 0.018, 0.8346)
    pelvis_offset: Tuple[float, float, float] = (0.0, 0.0, 0.0)
    # Torso pitch forward (+90 = prone face down, -90 = supine face up)
    torso_lean_deg: float = 0.0
    # Optional upper-back extension (negative = chest proud / arched slightly)
    chest_ext_deg: float = 0.0
    # Optional axial torso twist (Z deg) and lateral side-bend (Y deg)
    torso_yaw_deg: float = 0.0
    torso_roll_deg: float = 0.0
    # Foot stance (used when ankle_l / ankle_r are None)
    stance_half_x: float = 0.14
    foot_y_l: float = 0.0
    foot_y_r: float = 0.0
    toe_out_deg: float = 10.0
    knee_pole_x: float = 0.20
    knee_pole_y: float = -0.55
    # Optional explicit 3D ankle & knee-pole targets for elevated/asymmetric/supine/prone legs
    ankle_l: Optional[Tuple[float, float, float]] = None
    ankle_r: Optional[Tuple[float, float, float]] = None
    knee_pole_l: Optional[Tuple[float, float, float]] = None
    knee_pole_r: Optional[Tuple[float, float, float]] = None
    # Optional prop-first grip anchor (barbell, EZ bar, lat bar, med ball)
    barbell_anchor: Optional[BarbellAnchor] = None
    # Symmetric hand targets (x_abs, y, z) or None for relaxed/hinged arms
    hand_target_sym: Optional[Tuple[float, float, float]] = None
    elbow_pole_sym: Tuple[float, float, float] = (0.35, 0.25, 1.05)
    # Optional explicit asymmetric hand & elbow-pole targets (x, y, z)
    hand_l: Optional[Tuple[float, float, float]] = None
    hand_r: Optional[Tuple[float, float, float]] = None
    elbow_pole_l: Optional[Tuple[float, float, float]] = None
    elbow_pole_r: Optional[Tuple[float, float, float]] = None
    relaxed_arm_out_deg: float = 4.0
    elbow_flex_deg: Optional[float] = None
    forearm_roll_deg: float = 0.0
    fist_curl: float = 0.0
    prop_clearance_m: float = 0.0
    hand_level_yaw_deg: Optional[float] = None
    # Skip torso/thigh hand-collision push when hands intentionally touch floor/hips/rails
    skip_hand_collision: bool = False
    # Keep an elevated foot planted flat/horizontal (e.g. on a plyo box)
    foot_flat_l: bool = False
    foot_flat_r: bool = False
    # Plant palms flat on the floor with extended wrists (pushups, bear crawl, cobra/downdog)
    hand_flat_floor: bool = False
    # Lock upper_arm & forearm to a singularity-free neutral-grip sagittal sweep (e.g. DB pullover)
    neutral_sagittal_grip: bool = False
    # Mid-rep circular arc offset (dx, dy, dz) * sin(pi * t) for straight-arm fly/raise/pullover arcs
    hand_arc_sym: Tuple[float, float, float] = (0.0, 0.0, 0.0)
    # Mid-rep circular arc offset (dx, dy, dz) * sin(pi * t) for hinged ankle arcs (e.g. leg curl)
    ankle_arc_sym: Tuple[float, float, float] = (0.0, 0.0, 0.0)


def lerp_pose(a: PoseSpec, b: PoseSpec, t: float) -> PoseSpec:
    """Smoothly interpolate two world-space PoseSpecs."""
    if a.barbell_anchor is not None and b.barbell_anchor is not None:
        ba = _lerp_barbell_anchor(a.barbell_anchor, b.barbell_anchor, t)
    else:
        ba = b.barbell_anchor if t >= 0.5 else a.barbell_anchor

    return PoseSpec(
        pelvis_offset=(
            _lerp(a.pelvis_offset[0], b.pelvis_offset[0], t),
            _lerp(a.pelvis_offset[1], b.pelvis_offset[1], t),
            _lerp(a.pelvis_offset[2], b.pelvis_offset[2], t),
        ),
        torso_lean_deg=_lerp(a.torso_lean_deg, b.torso_lean_deg, t),
        chest_ext_deg=_lerp(a.chest_ext_deg, b.chest_ext_deg, t),
        torso_yaw_deg=_lerp(a.torso_yaw_deg, b.torso_yaw_deg, t),
        torso_roll_deg=_lerp(a.torso_roll_deg, b.torso_roll_deg, t),
        stance_half_x=_lerp(a.stance_half_x, b.stance_half_x, t),
        foot_y_l=_lerp(a.foot_y_l, b.foot_y_l, t),
        foot_y_r=_lerp(a.foot_y_r, b.foot_y_r, t),
        toe_out_deg=_lerp(a.toe_out_deg, b.toe_out_deg, t),
        knee_pole_x=_lerp(a.knee_pole_x, b.knee_pole_x, t),
        knee_pole_y=_lerp(a.knee_pole_y, b.knee_pole_y, t),
        ankle_l=(
            (
                _lerp(a.ankle_l[0], b.ankle_l[0], t) + _lerp(a.ankle_arc_sym[0], b.ankle_arc_sym[0], t) * math.sin(math.pi * t),
                _lerp(a.ankle_l[1], b.ankle_l[1], t) + _lerp(a.ankle_arc_sym[1], b.ankle_arc_sym[1], t) * math.sin(math.pi * t),
                _lerp(a.ankle_l[2], b.ankle_l[2], t) + _lerp(a.ankle_arc_sym[2], b.ankle_arc_sym[2], t) * math.sin(math.pi * t),
            )
            if (a.ankle_l is not None and b.ankle_l is not None)
            else _lerp_opt_vec3(a.ankle_l, b.ankle_l, t)
        ),
        ankle_r=(
            (
                _lerp(a.ankle_r[0], b.ankle_r[0], t) - _lerp(a.ankle_arc_sym[0], b.ankle_arc_sym[0], t) * math.sin(math.pi * t),
                _lerp(a.ankle_r[1], b.ankle_r[1], t) + _lerp(a.ankle_arc_sym[1], b.ankle_arc_sym[1], t) * math.sin(math.pi * t),
                _lerp(a.ankle_r[2], b.ankle_r[2], t) + _lerp(a.ankle_arc_sym[2], b.ankle_arc_sym[2], t) * math.sin(math.pi * t),
            )
            if (a.ankle_r is not None and b.ankle_r is not None)
            else _lerp_opt_vec3(a.ankle_r, b.ankle_r, t)
        ),
        knee_pole_l=_lerp_opt_vec3(a.knee_pole_l, b.knee_pole_l, t),
        knee_pole_r=_lerp_opt_vec3(a.knee_pole_r, b.knee_pole_r, t),
        barbell_anchor=ba,
        hand_target_sym=(
            (
                _lerp(a.hand_target_sym[0], b.hand_target_sym[0], t) + _lerp(a.hand_arc_sym[0], b.hand_arc_sym[0], t) * math.sin(math.pi * t),
                _lerp(a.hand_target_sym[1], b.hand_target_sym[1], t) + _lerp(a.hand_arc_sym[1], b.hand_arc_sym[1], t) * math.sin(math.pi * t),
                _lerp(a.hand_target_sym[2], b.hand_target_sym[2], t) + _lerp(a.hand_arc_sym[2], b.hand_arc_sym[2], t) * math.sin(math.pi * t),
            )
            if (a.hand_target_sym is not None and b.hand_target_sym is not None)
            else _lerp_opt_vec3(a.hand_target_sym, b.hand_target_sym, t)
        ),
        elbow_pole_sym=(
            _lerp(a.elbow_pole_sym[0], b.elbow_pole_sym[0], t),
            _lerp(a.elbow_pole_sym[1], b.elbow_pole_sym[1], t),
            _lerp(a.elbow_pole_sym[2], b.elbow_pole_sym[2], t),
        ),
        hand_l=_lerp_opt_vec3(a.hand_l, b.hand_l, t),
        hand_r=_lerp_opt_vec3(a.hand_r, b.hand_r, t),
        elbow_pole_l=_lerp_opt_vec3(a.elbow_pole_l, b.elbow_pole_l, t),
        elbow_pole_r=_lerp_opt_vec3(a.elbow_pole_r, b.elbow_pole_r, t),
        relaxed_arm_out_deg=_lerp(a.relaxed_arm_out_deg, b.relaxed_arm_out_deg, t),
        elbow_flex_deg=(
            _lerp(a.elbow_flex_deg, b.elbow_flex_deg, t)
            if (a.elbow_flex_deg is not None and b.elbow_flex_deg is not None)
            else (b.elbow_flex_deg if t >= 0.5 else a.elbow_flex_deg)
        ),
        forearm_roll_deg=_lerp(a.forearm_roll_deg, b.forearm_roll_deg, t),
        fist_curl=_lerp(a.fist_curl, b.fist_curl, t),
        prop_clearance_m=_lerp(a.prop_clearance_m, b.prop_clearance_m, t),
        hand_level_yaw_deg=(
            _lerp(a.hand_level_yaw_deg, b.hand_level_yaw_deg, t)
            if (a.hand_level_yaw_deg is not None and b.hand_level_yaw_deg is not None)
            else (b.hand_level_yaw_deg if t >= 0.5 else a.hand_level_yaw_deg)
        ),
        skip_hand_collision=b.skip_hand_collision if t >= 0.5 else a.skip_hand_collision,
        foot_flat_l=b.foot_flat_l if t >= 0.5 else a.foot_flat_l,
        foot_flat_r=b.foot_flat_r if t >= 0.5 else a.foot_flat_r,
        hand_flat_floor=b.hand_flat_floor if t >= 0.5 else a.hand_flat_floor,
        neutral_sagittal_grip=b.neutral_sagittal_grip if t >= 0.5 else a.neutral_sagittal_grip,
    )


# ---------------------------------------------------------------------------
# Reusable Named Pose Library (Grouped by Movement Pattern)
# ---------------------------------------------------------------------------
POSES: Dict[str, PoseSpec] = {
    # === NEUTRAL ===
    "stand_neutral": PoseSpec(
        pelvis_offset=(0.0, 0.0, 0.0),
        stance_half_x=0.13,
        toe_out_deg=8.0,
        knee_pole_x=0.16,
        hand_target_sym=None,
        fist_curl=0.20,
    ),
    "stand_breathe": PoseSpec(
        pelvis_offset=(0.0, 0.0, 0.005),
        chest_ext_deg=-2.5,
        stance_half_x=0.13,
        toe_out_deg=8.0,
        knee_pole_x=0.16,
        hand_target_sym=None,
        fist_curl=0.20,
    ),

    # === SQUAT ===
    "squat_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.015),
        torso_lean_deg=4.0,
        stance_half_x=0.20,
        toe_out_deg=15.0,
        knee_pole_x=0.24,
        knee_pole_y=-0.60,
        hand_target_sym=(0.09, -0.25, 1.18),
        elbow_pole_sym=(0.24, -0.10, 0.96),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "squat_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.22, -0.46),
        torso_lean_deg=26.0,
        chest_ext_deg=-4.0,
        stance_half_x=0.20,
        toe_out_deg=15.0,
        knee_pole_x=0.30,
        knee_pole_y=-0.65,
        hand_target_sym=(0.09, -0.30, 0.76),
        elbow_pole_sym=(0.25, -0.14, 0.56),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "bb_squat_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.015),
        torso_lean_deg=6.0,
        stance_half_x=0.21,
        toe_out_deg=16.0,
        knee_pole_x=0.25,
        knee_pole_y=-0.60,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.08, 1.41),
            grip_half_x=0.34,
            palm_dir=(0.0, -0.96, 0.28),
            knuckle_dir=(0.0, 0.28, 0.96),
        ),
        elbow_pole_sym=(0.38, 0.22, 1.06),
        fist_curl=1.0,
    ),
    "bb_squat_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.23, -0.46),
        torso_lean_deg=30.0,
        chest_ext_deg=-5.0,
        stance_half_x=0.21,
        toe_out_deg=16.0,
        knee_pole_x=0.31,
        knee_pole_y=-0.65,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.01, 0.90),
            grip_half_x=0.34,
            palm_dir=(0.0, -0.88, 0.48),
            knuckle_dir=(0.0, 0.48, 0.88),
        ),
        elbow_pole_sym=(0.38, 0.28, 0.62),
        fist_curl=1.0,
    ),
    "front_squat_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.015),
        torso_lean_deg=3.0,
        stance_half_x=0.20,
        toe_out_deg=18.0,
        knee_pole_x=0.28,
        knee_pole_y=-0.65,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.06, 1.44),
            grip_half_x=0.23,
            palm_dir=(0.0, -0.10, 0.995),
            knuckle_dir=(0.0, 0.995, 0.10),
            palm_len_frac=0.42,
        ),
        elbow_pole_sym=(0.24, -0.85, 1.65),
        fist_curl=0.72,
    ),
    "front_squat_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.10, -0.61),
        torso_lean_deg=8.0,
        chest_ext_deg=-4.0,
        stance_half_x=0.20,
        toe_out_deg=18.0,
        knee_pole_x=0.32,
        knee_pole_y=-0.68,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.04, 0.81),
            grip_half_x=0.23,
            palm_dir=(0.0, -0.10, 0.995),
            knuckle_dir=(0.0, 0.995, 0.10),
            palm_len_frac=0.42,
        ),
        elbow_pole_sym=(0.24, -0.85, 1.05),
        fist_curl=0.72,
    ),
    "leg_press_start": PoseSpec(
        pelvis_offset=(0.0, -0.12, -0.27),
        torso_lean_deg=-55.0,
        ankle_l=(0.17, -0.82, 0.84),
        ankle_r=(-0.17, -0.82, 0.84),
        knee_pole_l=(0.22, -0.60, 0.96),
        knee_pole_r=(-0.22, -0.60, 0.96),
        hand_target_sym=(0.24, -0.22, 0.48),
        elbow_pole_sym=(0.30, 0.04, 0.60),
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "leg_press_bottom": PoseSpec(
        pelvis_offset=(0.0, -0.12, -0.27),
        torso_lean_deg=-55.0,
        ankle_l=(0.18, -0.30, 0.76),
        ankle_r=(-0.18, -0.30, 0.76),
        knee_pole_l=(0.24, 0.12, 1.06),
        knee_pole_r=(-0.24, 0.12, 1.06),
        hand_target_sym=(0.24, -0.22, 0.48),
        elbow_pole_sym=(0.30, 0.04, 0.60),
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "pistol_start": PoseSpec(
        pelvis_offset=(0.04, 0.0, -0.02),
        torso_lean_deg=6.0,
        ankle_l=(0.10, 0.0, 0.08),
        ankle_r=(-0.12, -0.42, 0.26),
        knee_pole_l=(0.12, -0.45, 0.50),
        knee_pole_r=(-0.12, -0.30, 0.52),
        hand_target_sym=(0.16, -0.42, 1.24),
        elbow_pole_sym=(0.24, -0.18, 1.12),
        fist_curl=0.5,
    ),
    "pistol_bottom": PoseSpec(
        pelvis_offset=(0.04, 0.18, -0.48),
        torso_lean_deg=32.0,
        ankle_l=(0.10, 0.0, 0.08),
        ankle_r=(-0.12, -0.56, 0.24),
        knee_pole_l=(0.14, -0.50, 0.44),
        knee_pole_r=(-0.12, -0.30, 0.36),
        hand_target_sym=(0.16, -0.50, 0.78),
        elbow_pole_sym=(0.24, -0.22, 0.68),
        fist_curl=0.5,
    ),
    "lateral_squat_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.05),
        torso_lean_deg=8.0,
        ankle_l=(0.44, 0.0, 0.08),
        ankle_r=(-0.44, 0.0, 0.08),
        knee_pole_l=(0.46, -0.50, 0.48),
        knee_pole_r=(-0.46, -0.50, 0.48),
        hand_target_sym=(0.10, -0.26, 1.16),
        elbow_pole_sym=(0.24, -0.10, 0.94),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "lateral_squat_bottom": PoseSpec(
        pelvis_offset=(0.24, 0.20, -0.40),
        torso_lean_deg=26.0,
        ankle_l=(0.44, 0.0, 0.08),
        ankle_r=(-0.44, 0.0, 0.08),
        knee_pole_l=(0.50, -0.55, 0.44),
        knee_pole_r=(-0.38, -0.25, 0.32),
        hand_target_sym=(0.12, -0.34, 0.84),
        elbow_pole_sym=(0.26, -0.14, 0.66),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),

    # === HINGE ===
    "hinge_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        torso_lean_deg=2.0,
        stance_half_x=0.15,
        toe_out_deg=8.0,
        knee_pole_x=0.18,
        hand_target_sym=(0.18, -0.14, 0.79),
        elbow_pole_sym=(0.24, 0.12, 1.08),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
    ),
    "hinge_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.24, -0.07),
        torso_lean_deg=70.0,
        chest_ext_deg=-4.0,
        stance_half_x=0.15,
        toe_out_deg=8.0,
        knee_pole_x=0.19,
        knee_pole_y=-0.50,
        hand_target_sym=(0.18, -0.22, 0.47),
        elbow_pole_sym=(0.24, -0.10, 0.71),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
    ),
    "deadlift_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.28, -0.24),
        torso_lean_deg=56.0,
        chest_ext_deg=-5.0,
        stance_half_x=0.15,
        toe_out_deg=10.0,
        knee_pole_x=0.20,
        knee_pole_y=-0.55,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.14, 0.24),
            grip_half_x=0.27,
            palm_dir=(0.0, 0.96, 0.28),
            knuckle_dir=(0.0, -0.28, -0.96),
        ),
        elbow_pole_sym=(0.28, 0.05, 0.56),
        fist_curl=1.0,
    ),
    "deadlift_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        torso_lean_deg=0.0,
        chest_ext_deg=-3.0,
        stance_half_x=0.15,
        toe_out_deg=10.0,
        knee_pole_x=0.18,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.14, 0.73),
            grip_half_x=0.27,
            palm_dir=(0.0, 0.96, 0.28),
            knuckle_dir=(0.0, -0.28, -0.96),
        ),
        elbow_pole_sym=(0.28, 0.14, 1.06),
        fist_curl=1.0,
    ),
    "sumo_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.24, -0.32),
        torso_lean_deg=38.0,
        chest_ext_deg=-4.0,
        stance_half_x=0.38,
        toe_out_deg=34.0,
        knee_pole_x=0.46,
        knee_pole_y=-0.52,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.14, 0.24),
            grip_half_x=0.19,
            palm_dir=(0.0, 0.96, 0.28),
            knuckle_dir=(0.0, -0.28, -0.96),
        ),
        elbow_pole_sym=(0.22, 0.05, 0.56),
        fist_curl=1.0,
    ),
    "sumo_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.025),
        torso_lean_deg=0.0,
        chest_ext_deg=-3.0,
        stance_half_x=0.38,
        toe_out_deg=34.0,
        knee_pole_x=0.42,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.14, 0.69),
            grip_half_x=0.19,
            palm_dir=(0.0, 0.96, 0.28),
            knuckle_dir=(0.0, -0.28, -0.96),
        ),
        elbow_pole_sym=(0.24, 0.14, 1.04),
        fist_curl=1.0,
    ),
    "sl_rdl_top": PoseSpec(
        pelvis_offset=(0.02, 0.0, -0.008),
        torso_lean_deg=3.0,
        ankle_l=(0.10, 0.0, 0.08),
        ankle_r=(-0.12, 0.14, 0.12),
        knee_pole_l=(0.11, -0.45, 0.48),
        knee_pole_r=(-0.12, -0.30, 0.46),
        hand_target_sym=(0.18, -0.14, 0.79),
        elbow_pole_sym=(0.24, 0.12, 1.08),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
    ),
    "sl_rdl_bottom": PoseSpec(
        pelvis_offset=(0.02, 0.16, -0.05),
        torso_lean_deg=72.0,
        chest_ext_deg=-4.0,
        ankle_l=(0.10, 0.0, 0.08),
        ankle_r=(-0.12, 0.78, 0.74),
        knee_pole_l=(0.11, -0.48, 0.46),
        knee_pole_r=(-0.12, 0.48, 0.68),
        hand_target_sym=(0.18, -0.28, 0.42),
        elbow_pole_sym=(0.24, -0.14, 0.68),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
    ),
    "good_morning_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_lean_deg=4.0,
        stance_half_x=0.18,
        toe_out_deg=10.0,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.08, 1.42),
            grip_half_x=0.34,
            palm_dir=(0.0, -0.96, 0.28),
            knuckle_dir=(0.0, 0.28, 0.96),
        ),
        elbow_pole_sym=(0.38, 0.22, 1.08),
        fist_curl=1.0,
    ),
    "good_morning_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.26, -0.08),
        torso_lean_deg=70.0,
        chest_ext_deg=-5.0,
        stance_half_x=0.18,
        toe_out_deg=10.0,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.24, 1.04),
            grip_half_x=0.34,
            palm_dir=(0.0, -0.42, 0.90),
            knuckle_dir=(0.0, 0.90, 0.42),
        ),
        elbow_pole_sym=(0.38, 0.05, 0.88),
        fist_curl=1.0,
    ),
    "hip_thrust_bottom": PoseSpec(
        pelvis_offset=(0.0, -0.88, -0.57),
        torso_lean_deg=-48.0,
        ankle_l=(0.18, -1.36, 0.08),
        ankle_r=(-0.18, -1.36, 0.08),
        knee_pole_l=(0.21, -1.26, 0.48),
        knee_pole_r=(-0.21, -1.26, 0.48),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.92, 0.36),
            grip_half_x=0.28,
            palm_dir=(0.0, 0.30, -0.95),
            knuckle_dir=(0.0, -0.95, -0.30),
        ),
        elbow_pole_sym=(0.34, -0.68, 0.46),
        fist_curl=1.0,
    ),
    "hip_thrust_top": PoseSpec(
        pelvis_offset=(0.0, -0.96, -0.305),
        torso_lean_deg=-90.0,
        ankle_l=(0.18, -1.36, 0.08),
        ankle_r=(-0.18, -1.36, 0.08),
        knee_pole_l=(0.21, -1.34, 0.54),
        knee_pole_r=(-0.21, -1.34, 0.54),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.98, 0.63),
            grip_half_x=0.28,
            palm_dir=(0.0, 0.0, -1.0),
            knuckle_dir=(0.0, -1.0, 0.0),
        ),
        elbow_pole_sym=(0.34, -0.66, 0.50),
        fist_curl=1.0,
    ),
    "kb_swing_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.28, -0.18),
        torso_lean_deg=66.0,
        chest_ext_deg=-4.0,
        stance_half_x=0.28,
        toe_out_deg=16.0,
        knee_pole_x=0.33,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.20, 0.46),
            grip_half_x=0.045,
            palm_dir=(0.0, 0.70, 0.71),
            knuckle_dir=(0.0, 0.71, -0.70),
            bar_rot_deg=(45.0, 0.0, 0.0),
            bar_arc_y=-0.20,
            bar_arc_z=-0.34,
        ),
        elbow_pole_sym=(0.28, 0.06, 0.72),
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "kb_swing_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_lean_deg=-2.0,
        chest_ext_deg=-3.0,
        stance_half_x=0.28,
        toe_out_deg=16.0,
        knee_pole_x=0.31,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.60, 1.26),
            grip_half_x=0.045,
            palm_dir=(0.0, 0.18, -0.98),
            knuckle_dir=(0.0, -0.98, -0.18),
            bar_rot_deg=(-82.0, 0.0, 0.0),
            bar_arc_y=-0.20,
            bar_arc_z=-0.34,
        ),
        elbow_pole_sym=(0.28, -0.24, 1.24),
        fist_curl=1.0,
    ),
    "back_ext_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.06),
        torso_lean_deg=115.0,
        stance_half_x=0.14,
        ankle_l=(0.14, 0.46, 0.20),
        ankle_r=(-0.14, 0.46, 0.20),
        knee_pole_l=(0.15, 0.20, 0.52),
        knee_pole_r=(-0.15, 0.20, 0.52),
        hand_target_sym=(0.14, -0.52, 0.42),
        elbow_pole_sym=(0.34, -0.42, 0.56),
        fist_curl=0.8,
    ),
    "back_ext_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.06),
        torso_lean_deg=42.0,
        chest_ext_deg=-8.0,
        ankle_l=(0.14, 0.46, 0.20),
        ankle_r=(-0.14, 0.46, 0.20),
        knee_pole_l=(0.15, 0.20, 0.52),
        knee_pole_r=(-0.15, 0.20, 0.52),
        hand_target_sym=(0.14, -0.44, 1.04),
        elbow_pole_sym=(0.34, -0.22, 1.06),
        fist_curl=0.8,
    ),

    # === LUNGE ===
    "lunge_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.03),
        torso_lean_deg=5.0,
        stance_half_x=0.15,
        foot_y_l=-0.34,
        foot_y_r=0.38,
        toe_out_deg=4.0,
        knee_pole_l=(0.16, -0.58, 0.46),
        knee_pole_r=(-0.16, -0.08, 0.44),
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "lunge_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.02, -0.34),
        torso_lean_deg=10.0,
        stance_half_x=0.15,
        foot_y_l=-0.34,
        foot_y_r=0.38,
        toe_out_deg=4.0,
        knee_pole_l=(0.16, -0.62, 0.46),
        knee_pole_r=(-0.16, 0.06, 0.14),
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "step_up_start": PoseSpec(
        pelvis_offset=(0.0, 0.10, -0.04),
        torso_lean_deg=12.0,
        ankle_l=(0.14, -0.22, 0.58),
        ankle_r=(-0.14, 0.18, 0.08),
        knee_pole_l=(0.16, -0.46, 0.86),
        knee_pole_r=(-0.14, -0.20, 0.46),
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        foot_flat_l=True,
    ),
    "step_up_top": PoseSpec(
        pelvis_offset=(0.0, -0.24, 0.50),
        torso_lean_deg=2.0,
        ankle_l=(0.14, -0.22, 0.58),
        ankle_r=(-0.14, -0.02, 0.66),
        knee_pole_l=(0.16, -0.58, 0.96),
        knee_pole_r=(-0.14, -0.48, 1.02),
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        foot_flat_l=True,
    ),

    # === PUSH HORIZONTAL ===
    "bench_press_top": PoseSpec(
        pelvis_offset=(0.0, -0.28, -0.30),
        torso_lean_deg=-90.0,
        ankle_l=(0.26, -0.66, 0.08),
        ankle_r=(-0.26, -0.66, 0.08),
        knee_pole_l=(0.28, -0.68, 0.54),
        knee_pole_r=(-0.28, -0.68, 0.54),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.12, 1.06),
            grip_half_x=0.35,
            palm_dir=(0.0, -0.988, 0.15),
            knuckle_dir=(0.0, 0.15, 0.988),
        ),
        elbow_pole_sym=(0.42, 0.06, 0.78),
        fist_curl=1.0,
    ),
    "bench_press_bottom": PoseSpec(
        pelvis_offset=(0.0, -0.28, -0.30),
        torso_lean_deg=-90.0,
        ankle_l=(0.26, -0.66, 0.08),
        ankle_r=(-0.26, -0.66, 0.08),
        knee_pole_l=(0.28, -0.68, 0.54),
        knee_pole_r=(-0.28, -0.68, 0.54),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.06, 0.68),
            grip_half_x=0.35,
            palm_dir=(0.0, -0.988, 0.15),
            knuckle_dir=(0.0, 0.15, 0.988),
        ),
        elbow_pole_sym=(0.44, -0.02, 0.38),
        fist_curl=1.0,
    ),
    "incline_press_top": PoseSpec(
        pelvis_offset=(0.0, -0.13, -0.26),
        torso_lean_deg=-55.0,
        ankle_l=(0.28, -0.48, 0.08),
        ankle_r=(-0.28, -0.48, 0.08),
        knee_pole_l=(0.31, -0.46, 0.56),
        knee_pole_r=(-0.31, -0.46, 0.56),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.09, 1.35),
            grip_half_x=0.34,
            palm_dir=(0.0, -0.988, 0.15),
            knuckle_dir=(0.0, 0.15, 0.988),
        ),
        elbow_pole_sym=(0.40, 0.14, 1.05),
        fist_curl=1.0,
    ),
    "incline_press_bottom": PoseSpec(
        pelvis_offset=(0.0, -0.13, -0.26),
        torso_lean_deg=-55.0,
        ankle_l=(0.28, -0.48, 0.08),
        ankle_r=(-0.28, -0.48, 0.08),
        knee_pole_l=(0.31, -0.46, 0.56),
        knee_pole_r=(-0.31, -0.46, 0.56),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.15, 0.96),
            grip_half_x=0.34,
            palm_dir=(0.0, -0.988, 0.15),
            knuckle_dir=(0.0, 0.15, 0.988),
        ),
        elbow_pole_sym=(0.42, 0.12, 0.69),
        fist_curl=1.0,
    ),
    "decline_press_top": PoseSpec(
        pelvis_offset=(0.0, -0.18, -0.21),
        torso_lean_deg=-106.0,
        ankle_l=(0.15, -0.46, 0.34),
        ankle_r=(-0.15, -0.46, 0.34),
        knee_pole_l=(0.16, -0.68, 0.88),
        knee_pole_r=(-0.16, -0.68, 0.88),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.26, 1.05),
            grip_half_x=0.34,
            palm_dir=(0.0, -0.988, 0.15),
            knuckle_dir=(0.0, 0.15, 0.988),
        ),
        elbow_pole_sym=(0.40, 0.22, 0.75),
        fist_curl=1.0,
    ),
    "decline_press_bottom": PoseSpec(
        pelvis_offset=(0.0, -0.18, -0.21),
        torso_lean_deg=-106.0,
        ankle_l=(0.15, -0.46, 0.34),
        ankle_r=(-0.15, -0.46, 0.34),
        knee_pole_l=(0.16, -0.68, 0.88),
        knee_pole_r=(-0.16, -0.68, 0.88),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.22, 0.69),
            grip_half_x=0.34,
            palm_dir=(0.0, -0.988, 0.15),
            knuckle_dir=(0.0, 0.15, 0.988),
        ),
        elbow_pole_sym=(0.42, 0.16, 0.40),
        fist_curl=1.0,
    ),
    "pushup_top": PoseSpec(
        pelvis_offset=(0.0, 0.08, -0.44),
        torso_lean_deg=72.0,
        ankle_l=(0.12, 0.80, 0.08),
        ankle_r=(-0.12, 0.80, 0.08),
        knee_pole_l=(0.12, 0.44, 0.22),
        knee_pole_r=(-0.12, 0.44, 0.22),
        hand_target_sym=(0.28, -0.42, 0.035),
        elbow_pole_sym=(0.36, -0.18, 0.32),
        fist_curl=0.0,
        skip_hand_collision=True,
        hand_flat_floor=True,
    ),
    "pushup_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.08, -0.62),
        torso_lean_deg=86.0,
        ankle_l=(0.12, 0.80, 0.08),
        ankle_r=(-0.12, 0.80, 0.08),
        knee_pole_l=(0.12, 0.44, 0.14),
        knee_pole_r=(-0.12, 0.44, 0.14),
        hand_target_sym=(0.28, -0.42, 0.035),
        elbow_pole_sym=(0.44, -0.16, 0.36),
        fist_curl=0.0,
        skip_hand_collision=True,
        hand_flat_floor=True,
    ),
    "dip_top": PoseSpec(
        pelvis_offset=(0.0, 0.02, 0.36),
        torso_lean_deg=10.0,
        ankle_l=(0.10, 0.24, 0.52),
        ankle_r=(-0.10, 0.24, 0.52),
        knee_pole_l=(0.12, -0.18, 0.80),
        knee_pole_r=(-0.12, -0.18, 0.80),
        hand_target_sym=(0.335, -0.04, 1.19),
        elbow_pole_sym=(0.36, 0.22, 1.46),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "dip_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.04, 0.12),
        torso_lean_deg=22.0,
        ankle_l=(0.10, 0.30, 0.32),
        ankle_r=(-0.10, 0.30, 0.32),
        knee_pole_l=(0.12, -0.16, 0.58),
        knee_pole_r=(-0.12, -0.16, 0.58),
        hand_target_sym=(0.335, -0.04, 1.19),
        elbow_pole_sym=(0.37, 0.32, 1.40),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "chest_fly_open": PoseSpec(
        pelvis_offset=(0.0, -0.28, -0.30),
        torso_lean_deg=-90.0,
        ankle_l=(0.26, -0.66, 0.08),
        ankle_r=(-0.26, -0.66, 0.08),
        knee_pole_l=(0.28, -0.68, 0.54),
        knee_pole_r=(-0.28, -0.68, 0.54),
        hand_target_sym=(0.64, 0.10, 0.62),
        elbow_pole_sym=(0.52, 0.10, 0.44),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_arc_sym=(0.14, 0.0, 0.08),
    ),
    "chest_fly_close": PoseSpec(
        pelvis_offset=(0.0, -0.28, -0.30),
        torso_lean_deg=-90.0,
        ankle_l=(0.26, -0.66, 0.08),
        ankle_r=(-0.26, -0.66, 0.08),
        knee_pole_l=(0.28, -0.68, 0.54),
        knee_pole_r=(-0.28, -0.68, 0.54),
        hand_target_sym=(0.12, 0.10, 1.04),
        elbow_pole_sym=(0.36, 0.10, 0.82),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_arc_sym=(0.14, 0.0, 0.08),
    ),
    "standing_press_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.02),
        torso_lean_deg=12.0,
        stance_half_x=0.16,
        foot_y_l=-0.20,
        foot_y_r=0.22,
        hand_target_sym=(0.36, -0.14, 1.24),
        elbow_pole_sym=(0.44, 0.16, 1.16),
        forearm_roll_deg=130.0,
        fist_curl=1.0,
    ),
    "standing_press_end": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.02),
        torso_lean_deg=14.0,
        stance_half_x=0.16,
        foot_y_l=-0.20,
        foot_y_r=0.22,
        hand_target_sym=(0.16, -0.52, 1.24),
        elbow_pole_sym=(0.34, -0.18, 1.16),
        forearm_roll_deg=130.0,
        fist_curl=1.0,
    ),

    # === PUSH VERTICAL ===
    "press_db_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_lean_deg=0.0,
        stance_half_x=0.17,
        toe_out_deg=10.0,
        knee_pole_x=0.20,
        hand_target_sym=(0.34, -0.06, 1.38),
        elbow_pole_sym=(0.38, -0.06, 1.05),
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_level_yaw_deg=12.0,
    ),
    "press_bb_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_lean_deg=0.0,
        stance_half_x=0.17,
        toe_out_deg=10.0,
        knee_pole_x=0.20,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.15, 1.43),
            grip_half_x=0.27,
            palm_dir=(0.0, -0.95, 0.30),
            knuckle_dir=(0.0, 0.30, 0.95),
        ),
        elbow_pole_sym=(0.29, -0.24, 1.05),
        fist_curl=1.0,
    ),
    "press_bb_overhead": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_lean_deg=-2.0,
        chest_ext_deg=-3.0,
        stance_half_x=0.17,
        toe_out_deg=10.0,
        knee_pole_x=0.20,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.02, 1.88),
            grip_half_x=0.27,
            palm_dir=(0.0, -0.98, 0.18),
            knuckle_dir=(0.0, 0.18, 0.98),
        ),
        elbow_pole_sym=(0.33, -0.08, 1.58),
        fist_curl=1.0,
    ),
    "press_arnold_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_lean_deg=0.0,
        stance_half_x=0.17,
        toe_out_deg=10.0,
        knee_pole_x=0.20,
        hand_target_sym=(0.17, -0.22, 1.34),
        elbow_pole_sym=(0.24, -0.24, 1.06),
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_level_yaw_deg=165.0,
    ),
    "press_overhead": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_lean_deg=-2.0,
        chest_ext_deg=-3.0,
        stance_half_x=0.17,
        toe_out_deg=10.0,
        knee_pole_x=0.20,
        hand_target_sym=(0.23, -0.02, 1.80),
        elbow_pole_sym=(0.34, -0.06, 1.56),
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_level_yaw_deg=0.0,
    ),
    "seated_press_start": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.32),
        torso_lean_deg=-5.0,
        ankle_l=(0.18, -0.36, 0.08),
        ankle_r=(-0.18, -0.36, 0.08),
        knee_pole_l=(0.21, -0.38, 0.50),
        knee_pole_r=(-0.21, -0.38, 0.50),
        hand_target_sym=(0.34, -0.02, 1.06),
        elbow_pole_sym=(0.38, -0.02, 0.74),
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_level_yaw_deg=12.0,
    ),
    "seated_press_top": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.32),
        torso_lean_deg=-6.0,
        ankle_l=(0.18, -0.36, 0.08),
        ankle_r=(-0.18, -0.36, 0.08),
        knee_pole_l=(0.21, -0.38, 0.50),
        knee_pole_r=(-0.21, -0.38, 0.50),
        hand_target_sym=(0.23, 0.04, 1.48),
        elbow_pole_sym=(0.34, 0.00, 1.24),
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_level_yaw_deg=0.0,
    ),
    "pike_pushup_top": PoseSpec(
        pelvis_offset=(0.0, 0.08, -0.02),
        torso_lean_deg=134.0,
        ankle_l=(0.16, 0.54, 0.08),
        ankle_r=(-0.16, 0.54, 0.08),
        knee_pole_l=(0.16, 0.28, 0.44),
        knee_pole_r=(-0.16, 0.28, 0.44),
        hand_target_sym=(0.26, -0.44, 0.035),
        elbow_pole_sym=(0.34, -0.26, 0.34),
        fist_curl=0.0,
        skip_hand_collision=True,
        hand_flat_floor=True,
    ),
    "pike_pushup_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.02, -0.14),
        torso_lean_deg=142.0,
        ankle_l=(0.16, 0.54, 0.08),
        ankle_r=(-0.16, 0.54, 0.08),
        knee_pole_l=(0.16, 0.28, 0.42),
        knee_pole_r=(-0.16, 0.28, 0.42),
        hand_target_sym=(0.26, -0.44, 0.035),
        elbow_pole_sym=(0.42, -0.24, 0.34),
        fist_curl=0.0,
        skip_hand_collision=True,
        hand_flat_floor=True,
    ),

    # === PULL HORIZONTAL ===
    "row_hang": PoseSpec(
        pelvis_offset=(0.0, 0.24, -0.09),
        torso_lean_deg=70.0,
        chest_ext_deg=-4.0,
        stance_half_x=0.18,
        toe_out_deg=12.0,
        knee_pole_x=0.22,
        hand_target_sym=(0.21, -0.22, 0.45),
        elbow_pole_sym=(0.27, -0.08, 0.71),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        prop_clearance_m=0.090,
    ),
    "row_pull": PoseSpec(
        pelvis_offset=(0.0, 0.24, -0.09),
        torso_lean_deg=70.0,
        chest_ext_deg=-8.0,
        stance_half_x=0.18,
        toe_out_deg=12.0,
        knee_pole_x=0.22,
        hand_target_sym=(0.26, -0.02, 0.78),
        elbow_pole_sym=(0.33, 0.34, 1.12),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        prop_clearance_m=0.090,
    ),
    "bb_row_hang": PoseSpec(
        pelvis_offset=(0.0, 0.24, -0.09),
        torso_lean_deg=66.0,
        chest_ext_deg=-4.0,
        stance_half_x=0.18,
        toe_out_deg=12.0,
        knee_pole_x=0.22,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.24, 0.45),
            grip_half_x=0.30,
            palm_dir=(0.0, 0.94, 0.34),
            knuckle_dir=(0.0, -0.34, -0.94),
        ),
        elbow_pole_sym=(0.32, -0.04, 0.76),
        fist_curl=1.0,
    ),
    "bb_row_pull": PoseSpec(
        pelvis_offset=(0.0, 0.24, -0.09),
        torso_lean_deg=66.0,
        chest_ext_deg=-8.0,
        stance_half_x=0.18,
        toe_out_deg=12.0,
        knee_pole_x=0.22,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.10, 0.78),
            grip_half_x=0.30,
            palm_dir=(0.0, 0.94, 0.34),
            knuckle_dir=(0.0, -0.34, -0.94),
        ),
        elbow_pole_sym=(0.38, 0.28, 1.12),
        fist_curl=1.0,
    ),
    "sa_row_hang": PoseSpec(
        pelvis_offset=(-0.10, 0.26, -0.02),
        torso_lean_deg=82.0,
        torso_yaw_deg=-4.0,
        ankle_l=(0.00, 0.385, 0.50),
        ankle_r=(-0.34, 0.26, 0.08),
        knee_pole_l=(0.00, -0.35, 0.48),
        knee_pole_r=(-0.34, -0.15, 0.44),
        hand_l=(0.06, -0.42, 0.51),
        elbow_pole_l=(0.16, -0.22, 0.72),
        hand_r=(-0.34, -0.30, 0.32),
        elbow_pole_r=(-0.38, -0.18, 0.60),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "sa_row_pull": PoseSpec(
        pelvis_offset=(-0.10, 0.26, -0.02),
        torso_lean_deg=82.0,
        torso_yaw_deg=8.0,
        ankle_l=(0.00, 0.385, 0.50),
        ankle_r=(-0.34, 0.26, 0.08),
        knee_pole_l=(0.00, -0.35, 0.48),
        knee_pole_r=(-0.34, -0.15, 0.44),
        hand_l=(0.06, -0.42, 0.51),
        elbow_pole_l=(0.16, -0.22, 0.72),
        hand_r=(-0.33, -0.06, 0.74),
        elbow_pole_r=(-0.42, 0.22, 1.06),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "seated_row_start": PoseSpec(
        pelvis_offset=(0.0, 0.12, -0.34),
        torso_lean_deg=14.0,
        ankle_l=(0.16, -0.58, 0.18),
        ankle_r=(-0.16, -0.58, 0.18),
        knee_pole_l=(0.18, -0.28, 0.46),
        knee_pole_r=(-0.18, -0.28, 0.46),
        hand_target_sym=(0.10, -0.54, 0.88),
        elbow_pole_sym=(0.24, -0.22, 0.84),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "seated_row_pull": PoseSpec(
        pelvis_offset=(0.0, 0.12, -0.34),
        torso_lean_deg=-4.0,
        chest_ext_deg=-6.0,
        ankle_l=(0.16, -0.58, 0.18),
        ankle_r=(-0.16, -0.58, 0.18),
        knee_pole_l=(0.18, -0.28, 0.46),
        knee_pole_r=(-0.18, -0.28, 0.46),
        hand_target_sym=(0.16, -0.14, 0.82),
        elbow_pole_sym=(0.28, 0.34, 0.82),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "face_pull_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.015),
        torso_lean_deg=4.0,
        stance_half_x=0.17,
        foot_y_l=-0.16,
        foot_y_r=0.16,
        hand_target_sym=(0.12, -0.54, 1.40),
        elbow_pole_sym=(0.28, -0.24, 1.36),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "face_pull_end": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.015),
        torso_lean_deg=-4.0,
        chest_ext_deg=-6.0,
        stance_half_x=0.17,
        foot_y_l=-0.16,
        foot_y_r=0.16,
        hand_target_sym=(0.28, -0.06, 1.54),
        elbow_pole_sym=(0.44, 0.18, 1.44),
        forearm_roll_deg=70.0,
        fist_curl=1.0,
    ),
    "reverse_fly_start": PoseSpec(
        pelvis_offset=(0.0, 0.24, -0.09),
        torso_lean_deg=72.0,
        chest_ext_deg=-4.0,
        stance_half_x=0.18,
        hand_target_sym=(0.14, -0.24, 0.46),
        elbow_pole_sym=(0.24, -0.12, 0.70),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_arc_sym=(0.14, 0.0, -0.08),
    ),
    "reverse_fly_end": PoseSpec(
        pelvis_offset=(0.0, 0.24, -0.09),
        torso_lean_deg=72.0,
        chest_ext_deg=-6.0,
        stance_half_x=0.18,
        hand_target_sym=(0.62, -0.12, 0.88),
        elbow_pole_sym=(0.48, -0.06, 0.96),
        forearm_roll_deg=110.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_arc_sym=(0.14, 0.0, -0.08),
    ),

    # === PULL VERTICAL ===
    "pullup_hang": PoseSpec(
        pelvis_offset=(0.0, 0.0, 0.36),
        torso_lean_deg=0.0,
        ankle_l=(0.12, 0.12, 0.44),
        ankle_r=(-0.12, 0.12, 0.44),
        knee_pole_l=(0.14, -0.16, 0.76),
        knee_pole_r=(-0.14, -0.16, 0.76),
        hand_target_sym=(0.34, 0.0, 2.15),
        elbow_pole_sym=(0.36, -0.06, 1.92),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "pullup_top": PoseSpec(
        pelvis_offset=(0.0, 0.02, 0.78),
        torso_lean_deg=-6.0,
        chest_ext_deg=-6.0,
        ankle_l=(0.12, 0.18, 0.84),
        ankle_r=(-0.12, 0.18, 0.84),
        knee_pole_l=(0.14, -0.16, 1.18),
        knee_pole_r=(-0.14, -0.16, 1.18),
        hand_target_sym=(0.34, 0.0, 2.15),
        elbow_pole_sym=(0.40, 0.08, 1.78),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "lat_pulldown_top": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.32),
        torso_lean_deg=-4.0,
        ankle_l=(0.22, -0.34, 0.08),
        ankle_r=(-0.22, -0.34, 0.08),
        knee_pole_l=(0.24, -0.36, 0.50),
        knee_pole_r=(-0.24, -0.36, 0.50),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.10, 1.54),
            grip_half_x=0.38,
            palm_dir=(0.0, -0.94, -0.34),
            knuckle_dir=(0.0, -0.34, 0.94),
        ),
        elbow_pole_sym=(0.42, -0.08, 1.28),
        fist_curl=1.0,
    ),
    "lat_pulldown_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.32),
        torso_lean_deg=-20.0,
        chest_ext_deg=-8.0,
        ankle_l=(0.22, -0.34, 0.08),
        ankle_r=(-0.22, -0.34, 0.08),
        knee_pole_l=(0.24, -0.36, 0.50),
        knee_pole_r=(-0.24, -0.36, 0.50),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.06, 1.04),
            grip_half_x=0.38,
            palm_dir=(0.0, -0.96, -0.28),
            knuckle_dir=(0.0, -0.28, 0.96),
        ),
        elbow_pole_sym=(0.42, 0.16, 0.78),
        fist_curl=1.0,
    ),
    "pullover_top": PoseSpec(
        pelvis_offset=(0.0, -0.28, -0.30),
        torso_lean_deg=-90.0,
        ankle_l=(0.26, -0.66, 0.08),
        ankle_r=(-0.26, -0.66, 0.08),
        knee_pole_l=(0.28, -0.68, 0.54),
        knee_pole_r=(-0.28, -0.68, 0.54),
        hand_target_sym=(0.15, 0.06, 1.06),
        elbow_pole_sym=(0.24, 0.08, 0.80),
        fist_curl=1.0,
        prop_clearance_m=0.088,
        neutral_sagittal_grip=True,
        hand_arc_sym=(0.0, 0.14, 0.16),
    ),
    "pullover_stretch": PoseSpec(
        pelvis_offset=(0.0, -0.28, -0.30),
        torso_lean_deg=-90.0,
        ankle_l=(0.26, -0.66, 0.08),
        ankle_r=(-0.26, -0.66, 0.08),
        knee_pole_l=(0.28, -0.68, 0.54),
        knee_pole_r=(-0.28, -0.68, 0.54),
        hand_target_sym=(0.15, 0.68, 0.54),
        elbow_pole_sym=(0.24, 0.46, 0.56),
        fist_curl=1.0,
        prop_clearance_m=0.088,
        skip_hand_collision=True,
        neutral_sagittal_grip=True,
        hand_arc_sym=(0.0, 0.14, 0.16),
    ),
    "upright_row_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        toe_out_deg=10.0,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.14, 0.82),
            grip_half_x=0.20,
            palm_dir=(0.0, 0.96, 0.28),
            knuckle_dir=(0.0, -0.28, -0.96),
        ),
        elbow_pole_sym=(0.26, 0.08, 1.08),
        fist_curl=1.0,
    ),
    "upright_row_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        toe_out_deg=10.0,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.16, 1.28),
            grip_half_x=0.20,
            palm_dir=(0.0, 0.96, -0.28),
            knuckle_dir=(0.0, -0.28, -0.96),
        ),
        elbow_pole_sym=(0.44, -0.06, 1.46),
        fist_curl=1.0,
    ),

    # === ARMS & SHOULDERS / ISOLATION ===
    "curl_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        toe_out_deg=10.0,
        knee_pole_x=0.19,
        hand_target_sym=None,
        relaxed_arm_out_deg=8.0,
        elbow_flex_deg=12.0,
        forearm_roll_deg=80.0,
        fist_curl=1.0,
    ),
    "curl_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        toe_out_deg=10.0,
        knee_pole_x=0.19,
        hand_target_sym=None,
        relaxed_arm_out_deg=8.0,
        elbow_flex_deg=132.0,
        forearm_roll_deg=0.0,
        fist_curl=1.0,
    ),
    "curl_bb_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        toe_out_deg=10.0,
        knee_pole_x=0.19,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.14, 0.82),
            grip_half_x=0.24,
            palm_dir=(0.0, -0.94, 0.34),
            knuckle_dir=(0.0, -0.34, -0.94),
            bar_arc_y=-0.09,
            grip_pronate_deg=20.0,
        ),
        elbow_pole_sym=(0.24, 0.12, 1.04),
        fist_curl=1.0,
    ),
    "curl_bb_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        toe_out_deg=10.0,
        knee_pole_x=0.19,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.21, 1.24),
            grip_half_x=0.24,
            palm_dir=(0.0, 0.97, 0.26),
            knuckle_dir=(0.0, -0.26, 0.97),
            bar_arc_y=-0.09,
            grip_pronate_deg=20.0,
        ),
        elbow_pole_sym=(0.24, 0.10, 1.04),
        fist_curl=1.0,
    ),
    "triceps_pushdown_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_lean_deg=8.0,
        stance_half_x=0.16,
        hand_target_sym=None,
        relaxed_arm_out_deg=6.0,
        elbow_flex_deg=108.0,
        forearm_roll_deg=155.0,
        fist_curl=1.0,
    ),
    "triceps_pushdown_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_lean_deg=8.0,
        stance_half_x=0.16,
        hand_target_sym=None,
        relaxed_arm_out_deg=6.0,
        elbow_flex_deg=10.0,
        forearm_roll_deg=155.0,
        fist_curl=1.0,
    ),
    "oh_triceps_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        stance_half_x=0.16,
        hand_target_sym=(0.15, 0.20, 1.56),
        elbow_pole_sym=(0.18, -0.18, 1.76),
        fist_curl=1.0,
        skip_hand_collision=True,
        neutral_sagittal_grip=True,
        hand_arc_sym=(0.0, 0.08, 0.10),
    ),
    "oh_triceps_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        stance_half_x=0.16,
        hand_target_sym=(0.15, -0.01, 1.98),
        elbow_pole_sym=(0.18, -0.18, 1.76),
        fist_curl=1.0,
        skip_hand_collision=True,
        neutral_sagittal_grip=True,
        hand_arc_sym=(0.0, 0.08, 0.10),
    ),
    "skullcrusher_top": PoseSpec(
        pelvis_offset=(0.0, -0.28, -0.30),
        torso_lean_deg=-90.0,
        ankle_l=(0.26, -0.66, 0.08),
        ankle_r=(-0.26, -0.66, 0.08),
        knee_pole_l=(0.28, -0.68, 0.54),
        knee_pole_r=(-0.28, -0.68, 0.54),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.18, 1.06),
            grip_half_x=0.22,
            palm_dir=(0.0, -0.988, 0.15),
            knuckle_dir=(0.0, 0.15, 0.988),
            grip_pronate_deg=18.0,
        ),
        elbow_pole_sym=(0.24, 0.18, 0.80),
        fist_curl=1.0,
    ),
    "skullcrusher_bottom": PoseSpec(
        pelvis_offset=(0.0, -0.28, -0.30),
        torso_lean_deg=-90.0,
        ankle_l=(0.26, -0.66, 0.08),
        ankle_r=(-0.26, -0.66, 0.08),
        knee_pole_l=(0.28, -0.68, 0.54),
        knee_pole_r=(-0.28, -0.68, 0.54),
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, 0.44, 0.72),
            grip_half_x=0.22,
            palm_dir=(0.0, -0.66, 0.75),
            knuckle_dir=(0.0, 0.75, 0.66),
            grip_pronate_deg=18.0,
        ),
        elbow_pole_sym=(0.24, 0.18, 0.80),
        fist_curl=1.0,
    ),
    "lateral_raise_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        hand_target_sym=(0.25, -0.06, 0.84),
        elbow_pole_sym=(0.28, 0.08, 1.10),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_arc_sym=(0.16, 0.0, -0.08),
    ),
    "lateral_raise_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        hand_target_sym=(0.66, -0.12, 1.38),
        elbow_pole_sym=(0.45, 0.04, 1.38),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_arc_sym=(0.16, 0.0, -0.08),
    ),
    "front_raise_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        hand_target_sym=(0.20, -0.14, 0.84),
        elbow_pole_sym=(0.24, 0.06, 1.10),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_arc_sym=(0.0, -0.16, -0.06),
    ),
    "front_raise_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        hand_target_sym=(0.22, -0.52, 1.38),
        elbow_pole_sym=(0.26, -0.24, 1.32),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        prop_clearance_m=0.088,
        hand_arc_sym=(0.0, -0.16, -0.06),
    ),
    "shrug_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.006),
        stance_half_x=0.16,
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "shrug_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, 0.014),
        chest_ext_deg=-4.0,
        stance_half_x=0.16,
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "wrist_curl_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.32),
        torso_lean_deg=16.0,
        ankle_l=(0.18, -0.34, 0.08),
        ankle_r=(-0.18, -0.34, 0.08),
        knee_pole_l=(0.20, -0.36, 0.50),
        knee_pole_r=(-0.20, -0.36, 0.50),
        hand_target_sym=(0.19, -0.44, 0.52),
        elbow_pole_sym=(0.21, -0.18, 0.58),
        forearm_roll_deg=10.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "wrist_curl_top": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.32),
        torso_lean_deg=16.0,
        ankle_l=(0.18, -0.34, 0.08),
        ankle_r=(-0.18, -0.34, 0.08),
        knee_pole_l=(0.20, -0.36, 0.50),
        knee_pole_r=(-0.20, -0.36, 0.50),
        hand_target_sym=(0.19, -0.42, 0.62),
        elbow_pole_sym=(0.21, -0.18, 0.58),
        forearm_roll_deg=10.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "leg_ext_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.32),
        torso_lean_deg=-6.0,
        ankle_l=(0.16, -0.34, 0.14),
        ankle_r=(-0.16, -0.34, 0.14),
        knee_pole_l=(0.17, -0.36, 0.52),
        knee_pole_r=(-0.17, -0.36, 0.52),
        hand_target_sym=(0.24, 0.02, 0.46),
        elbow_pole_sym=(0.28, 0.16, 0.72),
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "leg_ext_top": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.32),
        torso_lean_deg=-6.0,
        ankle_l=(0.16, -0.68, 0.52),
        ankle_r=(-0.16, -0.68, 0.52),
        knee_pole_l=(0.17, -0.36, 0.54),
        knee_pole_r=(-0.17, -0.36, 0.54),
        hand_target_sym=(0.24, 0.02, 0.46),
        elbow_pole_sym=(0.28, 0.16, 0.72),
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "leg_curl_start": PoseSpec(
        pelvis_offset=(0.0, -0.02, -0.30),
        torso_lean_deg=88.0,
        ankle_l=(0.14, 0.75, 0.53),
        ankle_r=(-0.14, 0.75, 0.53),
        knee_pole_l=(0.14, 0.40, 0.46),
        knee_pole_r=(-0.14, 0.40, 0.46),
        hand_target_sym=(0.22, -0.44, 0.44),
        elbow_pole_sym=(0.30, -0.24, 0.46),
        fist_curl=1.0,
        skip_hand_collision=True,
        ankle_arc_sym=(0.0, 0.03, 0.22),
    ),
    "leg_curl_peak": PoseSpec(
        pelvis_offset=(0.0, -0.02, -0.30),
        torso_lean_deg=88.0,
        ankle_l=(0.14, 0.20, 0.82),
        ankle_r=(-0.14, 0.20, 0.82),
        knee_pole_l=(0.14, 0.40, 0.46),
        knee_pole_r=(-0.14, 0.40, 0.46),
        hand_target_sym=(0.22, -0.44, 0.44),
        elbow_pole_sym=(0.30, -0.24, 0.46),
        fist_curl=1.0,
        skip_hand_collision=True,
        ankle_arc_sym=(0.0, 0.03, 0.22),
    ),
    "calf_raise_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.01),
        stance_half_x=0.14,
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "calf_raise_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, 0.08),
        stance_half_x=0.14,
        ankle_l=(0.14, 0.0, 0.14),
        ankle_r=(-0.14, 0.0, 0.14),
        knee_pole_l=(0.15, -0.45, 0.56),
        knee_pole_r=(-0.15, -0.45, 0.56),
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "kickback_start": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.03),
        torso_lean_deg=20.0,
        ankle_l=(0.12, 0.0, 0.08),
        ankle_r=(-0.12, -0.10, 0.14),
        knee_pole_l=(0.12, -0.45, 0.46),
        knee_pole_r=(-0.12, -0.34, 0.46),
        hand_target_sym=(0.20, -0.46, 1.24),
        elbow_pole_sym=(0.26, -0.22, 1.12),
        fist_curl=1.0,
    ),
    "kickback_peak": PoseSpec(
        pelvis_offset=(0.0, 0.06, -0.03),
        torso_lean_deg=24.0,
        ankle_l=(0.12, 0.0, 0.08),
        ankle_r=(-0.12, 0.64, 0.44),
        knee_pole_l=(0.12, -0.45, 0.46),
        knee_pole_r=(-0.12, 0.28, 0.54),
        hand_target_sym=(0.20, -0.46, 1.22),
        elbow_pole_sym=(0.26, -0.22, 1.10),
        fist_curl=1.0,
    ),
    "hip_abd_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.01),
        ankle_l=(0.12, 0.0, 0.08),
        ankle_r=(-0.14, 0.0, 0.10),
        knee_pole_l=(0.12, -0.45, 0.48),
        knee_pole_r=(-0.14, -0.45, 0.48),
        hand_target_sym=(0.22, -0.04, 0.90),
        elbow_pole_sym=(0.28, 0.08, 1.12),
        fist_curl=0.5,
    ),
    "hip_abd_peak": PoseSpec(
        pelvis_offset=(0.04, 0.0, -0.01),
        torso_roll_deg=6.0,
        ankle_l=(0.12, 0.0, 0.08),
        ankle_r=(-0.56, 0.0, 0.28),
        knee_pole_l=(0.12, -0.45, 0.48),
        knee_pole_r=(-0.38, -0.40, 0.52),
        hand_target_sym=(0.22, -0.04, 0.90),
        elbow_pole_sym=(0.28, 0.08, 1.12),
        fist_curl=0.5,
    ),

    # === CORE ===
    "plank_hold": PoseSpec(
        pelvis_offset=(0.0, 0.10, -0.52),
        torso_lean_deg=86.0,
        ankle_l=(0.12, 0.84, 0.08),
        ankle_r=(-0.12, 0.84, 0.08),
        knee_pole_l=(0.12, 0.46, 0.18),
        knee_pole_r=(-0.12, 0.46, 0.18),
        hand_target_sym=(0.16, -0.62, 0.06),
        elbow_pole_sym=(0.20, -0.36, 0.07),
        forearm_roll_deg=90.0,
        fist_curl=0.8,
        skip_hand_collision=True,
    ),
    "plank_breathe": PoseSpec(
        pelvis_offset=(0.0, 0.10, -0.49),
        torso_lean_deg=84.0,
        ankle_l=(0.12, 0.84, 0.08),
        ankle_r=(-0.12, 0.84, 0.08),
        knee_pole_l=(0.12, 0.46, 0.20),
        knee_pole_r=(-0.12, 0.46, 0.20),
        hand_target_sym=(0.16, -0.62, 0.06),
        elbow_pole_sym=(0.20, -0.36, 0.07),
        forearm_roll_deg=90.0,
        fist_curl=0.8,
        skip_hand_collision=True,
    ),
    "hanging_leg_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, 0.34),
        torso_lean_deg=0.0,
        ankle_l=(0.10, -0.04, 0.40),
        ankle_r=(-0.10, -0.04, 0.40),
        knee_pole_l=(0.11, -0.22, 0.78),
        knee_pole_r=(-0.11, -0.22, 0.78),
        hand_target_sym=(0.28, 0.0, 2.15),
        elbow_pole_sym=(0.30, -0.06, 1.90),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "hanging_leg_top": PoseSpec(
        pelvis_offset=(0.0, 0.04, 0.36),
        torso_lean_deg=-10.0,
        ankle_l=(0.10, -0.70, 1.18),
        ankle_r=(-0.10, -0.70, 1.18),
        knee_pole_l=(0.11, -0.38, 1.24),
        knee_pole_r=(-0.11, -0.38, 1.24),
        hand_target_sym=(0.28, 0.0, 2.15),
        elbow_pole_sym=(0.30, -0.06, 1.90),
        forearm_roll_deg=155.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "crunch_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.72),
        torso_lean_deg=-86.0,
        ankle_l=(0.16, -0.58, 0.08),
        ankle_r=(-0.16, -0.58, 0.08),
        knee_pole_l=(0.18, -0.36, 0.44),
        knee_pole_r=(-0.18, -0.36, 0.44),
        hand_target_sym=(0.16, 0.50, 0.24),
        elbow_pole_sym=(0.34, 0.38, 0.22),
        fist_curl=0.3,
        skip_hand_collision=True,
    ),
    "crunch_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.72),
        torso_lean_deg=-42.0,
        ankle_l=(0.16, -0.58, 0.08),
        ankle_r=(-0.16, -0.58, 0.08),
        knee_pole_l=(0.18, -0.36, 0.44),
        knee_pole_r=(-0.18, -0.36, 0.44),
        hand_target_sym=(0.16, 0.20, 0.62),
        elbow_pole_sym=(0.32, 0.14, 0.56),
        fist_curl=0.3,
        skip_hand_collision=True,
    ),
    "rotation_left": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.04),
        torso_lean_deg=8.0,
        torso_yaw_deg=38.0,
        stance_half_x=0.24,
        hand_l=(0.46, -0.26, 1.38),
        hand_r=(0.38, -0.30, 1.36),
        elbow_pole_l=(0.38, -0.04, 1.24),
        elbow_pole_r=(0.16, -0.28, 1.18),
        fist_curl=1.0,
    ),
    "rotation_right": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.04),
        torso_lean_deg=12.0,
        torso_yaw_deg=-38.0,
        stance_half_x=0.24,
        hand_l=(-0.38, -0.34, 0.88),
        hand_r=(-0.46, -0.28, 0.86),
        elbow_pole_l=(-0.16, -0.30, 1.02),
        elbow_pole_r=(-0.38, -0.06, 1.02),
        fist_curl=1.0,
    ),
    "side_bend_left": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_roll_deg=24.0,
        stance_half_x=0.18,
        hand_l=(0.36, -0.04, 0.68),
        hand_r=(-0.18, -0.04, 0.98),
        elbow_pole_l=(0.36, 0.08, 0.96),
        elbow_pole_r=(-0.26, 0.08, 1.22),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "side_bend_right": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.008),
        torso_roll_deg=-24.0,
        stance_half_x=0.18,
        hand_l=(0.18, -0.04, 0.98),
        hand_r=(-0.36, -0.04, 0.68),
        elbow_pole_l=(0.26, 0.08, 1.22),
        elbow_pole_r=(-0.36, 0.08, 0.96),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),

    # === EXPLOSIVE ===
    "clean_start": PoseSpec(
        pelvis_offset=(0.0, 0.26, -0.26),
        torso_lean_deg=52.0,
        chest_ext_deg=-5.0,
        stance_half_x=0.16,
        toe_out_deg=12.0,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.15, 0.25),
            grip_half_x=0.28,
            palm_dir=(0.0, 0.96, 0.28),
            knuckle_dir=(0.0, -0.28, -0.96),
        ),
        elbow_pole_sym=(0.30, 0.05, 0.58),
        fist_curl=1.0,
    ),
    "clean_catch": PoseSpec(
        pelvis_offset=(0.0, 0.14, -0.22),
        torso_lean_deg=12.0,
        chest_ext_deg=-4.0,
        stance_half_x=0.21,
        toe_out_deg=15.0,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.04, 1.22),
            grip_half_x=0.24,
            palm_dir=(0.0, -0.10, 0.995),
            knuckle_dir=(0.0, 0.995, 0.10),
            palm_len_frac=0.42,
        ),
        elbow_pole_sym=(0.34, -0.62, 1.12),
        fist_curl=0.72,
    ),
    "box_jump_load": PoseSpec(
        pelvis_offset=(0.0, 0.22, -0.28),
        torso_lean_deg=34.0,
        stance_half_x=0.18,
        foot_y_l=0.16,
        foot_y_r=0.16,
        hand_target_sym=(0.26, 0.34, 0.78),
        elbow_pole_sym=(0.30, 0.26, 0.98),
        fist_curl=0.6,
    ),
    "box_jump_land": PoseSpec(
        pelvis_offset=(0.0, -0.26, 0.38),
        torso_lean_deg=16.0,
        ankle_l=(0.18, -0.34, 0.58),
        ankle_r=(-0.18, -0.34, 0.58),
        knee_pole_l=(0.22, -0.64, 0.90),
        knee_pole_r=(-0.22, -0.64, 0.90),
        hand_target_sym=(0.22, -0.58, 1.48),
        elbow_pole_sym=(0.28, -0.34, 1.38),
        fist_curl=0.6,
        foot_flat_l=True,
        foot_flat_r=True,
    ),
    "slam_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, 0.02),
        torso_lean_deg=-6.0,
        stance_half_x=0.20,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.08, 1.84),
            grip_half_x=0.17,
            palm_dir=(0.0, -0.95, 0.30),
            knuckle_dir=(0.0, 0.30, 0.95),
            grip_pronate_deg=70.0,
        ),
        elbow_pole_sym=(0.28, -0.14, 1.56),
        fist_curl=0.4,
    ),
    "slam_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.22, -0.32),
        torso_lean_deg=48.0,
        stance_half_x=0.20,
        barbell_anchor=BarbellAnchor(
            bar_pos=(0.0, -0.38, 0.42),
            grip_half_x=0.17,
            palm_dir=(0.0, 0.60, -0.80),
            knuckle_dir=(0.0, -0.80, -0.60),
            grip_pronate_deg=70.0,
        ),
        elbow_pole_sym=(0.28, -0.18, 0.72),
        fist_curl=0.4,
    ),

    # === CARRY & LOCOMOTION ===
    "carry_step_l": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.015),
        torso_lean_deg=2.0,
        stance_half_x=0.15,
        foot_y_l=-0.18,
        foot_y_r=0.18,
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "carry_step_r": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.015),
        torso_lean_deg=2.0,
        stance_half_x=0.15,
        foot_y_l=0.18,
        foot_y_r=-0.18,
        hand_target_sym=None,
        relaxed_arm_out_deg=12.0,
        elbow_flex_deg=3.0,
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "sled_step_l": PoseSpec(
        pelvis_offset=(0.0, 0.38, -0.16),
        torso_lean_deg=50.0,
        ankle_l=(0.14, 0.28, 0.08),
        ankle_r=(-0.14, 0.76, 0.12),
        knee_pole_l=(0.15, -0.08, 0.44),
        knee_pole_r=(-0.15, 0.42, 0.44),
        hand_target_sym=(0.20, -0.42, 0.96),
        elbow_pole_sym=(0.24, -0.16, 0.90),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "sled_step_r": PoseSpec(
        pelvis_offset=(0.0, 0.38, -0.16),
        torso_lean_deg=50.0,
        ankle_l=(0.14, 0.76, 0.12),
        ankle_r=(-0.14, 0.28, 0.08),
        knee_pole_l=(0.15, 0.42, 0.44),
        knee_pole_r=(-0.15, -0.08, 0.44),
        hand_target_sym=(0.20, -0.42, 0.96),
        elbow_pole_sym=(0.24, -0.16, 0.90),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
        skip_hand_collision=True,
    ),
    "crawl_a": PoseSpec(
        pelvis_offset=(0.0, 0.10, -0.34),
        torso_lean_deg=86.0,
        ankle_l=(0.16, 0.42, 0.08),
        ankle_r=(-0.16, 0.64, 0.08),
        knee_pole_l=(0.16, 0.14, 0.18),
        knee_pole_r=(-0.16, 0.34, 0.18),
        hand_l=(0.20, -0.32, 0.035),
        hand_r=(-0.20, -0.56, 0.035),
        elbow_pole_l=(0.24, -0.24, 0.32),
        elbow_pole_r=(-0.24, -0.44, 0.32),
        fist_curl=0.0,
        skip_hand_collision=True,
        hand_flat_floor=True,
    ),
    "crawl_b": PoseSpec(
        pelvis_offset=(0.0, 0.10, -0.34),
        torso_lean_deg=86.0,
        ankle_l=(0.16, 0.64, 0.08),
        ankle_r=(-0.16, 0.42, 0.08),
        knee_pole_l=(0.16, 0.34, 0.18),
        knee_pole_r=(-0.16, 0.14, 0.18),
        hand_l=(0.20, -0.56, 0.035),
        hand_r=(-0.20, -0.32, 0.035),
        elbow_pole_l=(0.24, -0.44, 0.32),
        elbow_pole_r=(-0.24, -0.24, 0.32),
        fist_curl=0.0,
        skip_hand_collision=True,
        hand_flat_floor=True,
    ),

    # === MOBILITY ===
    "fold_top": PoseSpec(
        pelvis_offset=(0.0, 0.0, 0.0),
        torso_lean_deg=0.0,
        stance_half_x=0.13,
        hand_target_sym=(0.20, -0.06, 1.80),
        elbow_pole_sym=(0.24, -0.04, 1.56),
        fist_curl=0.1,
    ),
    "fold_bottom": PoseSpec(
        pelvis_offset=(0.0, 0.16, -0.04),
        torso_lean_deg=118.0,
        stance_half_x=0.13,
        hand_target_sym=(0.14, -0.26, 0.14),
        elbow_pole_sym=(0.18, -0.26, 0.42),
        fist_curl=0.1,
        skip_hand_collision=True,
    ),
    "cobra_pose": PoseSpec(
        pelvis_offset=(0.0, 0.08, -0.68),
        torso_lean_deg=38.0,
        chest_ext_deg=-16.0,
        ankle_l=(0.12, 0.84, 0.08),
        ankle_r=(-0.12, 0.84, 0.08),
        knee_pole_l=(0.12, 0.46, 0.12),
        knee_pole_r=(-0.12, 0.46, 0.12),
        hand_target_sym=(0.22, -0.34, 0.035),
        elbow_pole_sym=(0.26, -0.14, 0.30),
        fist_curl=0.0,
        skip_hand_collision=True,
        hand_flat_floor=True,
    ),
    "downdog_pose": PoseSpec(
        pelvis_offset=(0.0, 0.12, 0.04),
        torso_lean_deg=136.0,
        ankle_l=(0.16, 0.64, 0.08),
        ankle_r=(-0.16, 0.64, 0.08),
        knee_pole_l=(0.16, 0.38, 0.46),
        knee_pole_r=(-0.16, 0.38, 0.46),
        hand_target_sym=(0.24, -0.52, 0.035),
        elbow_pole_sym=(0.28, -0.30, 0.34),
        fist_curl=0.0,
        skip_hand_collision=True,
        hand_flat_floor=True,
    ),
    "warrior_start": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.14),
        torso_lean_deg=2.0,
        stance_half_x=0.16,
        foot_y_l=-0.42,
        foot_y_r=0.46,
        knee_pole_l=(0.18, -0.66, 0.48),
        knee_pole_r=(-0.16, 0.18, 0.44),
        hand_target_sym=(0.22, -0.06, 1.38),
        elbow_pole_sym=(0.28, 0.06, 1.12),
        fist_curl=0.1,
    ),
    "warrior_deep": PoseSpec(
        pelvis_offset=(0.0, -0.04, -0.26),
        torso_lean_deg=-6.0,
        chest_ext_deg=-6.0,
        stance_half_x=0.16,
        foot_y_l=-0.42,
        foot_y_r=0.46,
        knee_pole_l=(0.18, -0.68, 0.44),
        knee_pole_r=(-0.16, 0.18, 0.38),
        hand_target_sym=(0.18, -0.02, 1.66),
        elbow_pole_sym=(0.24, -0.04, 1.40),
        fist_curl=0.1,
    ),

    # === CARDIO ===
    "run_stride_a": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.04),
        torso_lean_deg=12.0,
        ankle_l=(0.13, -0.34, 0.16),
        ankle_r=(-0.13, 0.42, 0.24),
        knee_pole_l=(0.14, -0.58, 0.56),
        knee_pole_r=(-0.14, 0.08, 0.44),
        hand_l=(0.24, 0.14, 1.04),
        hand_r=(-0.22, -0.32, 1.24),
        elbow_pole_l=(0.26, 0.26, 1.12),
        elbow_pole_r=(-0.26, -0.06, 1.06),
        forearm_roll_deg=90.0,
        fist_curl=0.8,
    ),
    "run_stride_b": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.04),
        torso_lean_deg=12.0,
        ankle_l=(0.13, 0.42, 0.24),
        ankle_r=(-0.13, -0.34, 0.16),
        knee_pole_l=(0.14, 0.08, 0.44),
        knee_pole_r=(-0.14, -0.58, 0.56),
        hand_l=(0.22, -0.32, 1.24),
        hand_r=(-0.24, 0.14, 1.04),
        elbow_pole_l=(0.26, -0.06, 1.06),
        elbow_pole_r=(-0.26, 0.26, 1.12),
        forearm_roll_deg=90.0,
        fist_curl=0.8,
    ),
    "cycle_a": PoseSpec(
        pelvis_offset=(0.0, 0.08, -0.14),
        torso_lean_deg=34.0,
        ankle_l=(0.14, -0.26, 0.44),
        ankle_r=(-0.14, -0.06, 0.14),
        knee_pole_l=(0.16, -0.44, 0.68),
        knee_pole_r=(-0.16, -0.28, 0.46),
        hand_target_sym=(0.22, -0.52, 1.02),
        elbow_pole_sym=(0.26, -0.26, 1.06),
        forearm_roll_deg=140.0,
        fist_curl=1.0,
    ),
    "cycle_b": PoseSpec(
        pelvis_offset=(0.0, 0.08, -0.14),
        torso_lean_deg=34.0,
        ankle_l=(0.14, -0.06, 0.14),
        ankle_r=(-0.14, -0.26, 0.44),
        knee_pole_l=(0.16, -0.28, 0.46),
        knee_pole_r=(-0.16, -0.44, 0.68),
        hand_target_sym=(0.22, -0.52, 1.02),
        elbow_pole_sym=(0.26, -0.26, 1.06),
        forearm_roll_deg=140.0,
        fist_curl=1.0,
    ),
    "rower_catch": PoseSpec(
        pelvis_offset=(0.0, -0.12, -0.42),
        torso_lean_deg=26.0,
        ankle_l=(0.14, -0.56, 0.18),
        ankle_r=(-0.14, -0.56, 0.18),
        knee_pole_l=(0.16, -0.34, 0.56),
        knee_pole_r=(-0.16, -0.34, 0.56),
        hand_target_sym=(0.16, -0.64, 0.78),
        elbow_pole_sym=(0.26, -0.36, 0.78),
        forearm_roll_deg=140.0,
        fist_curl=1.0,
    ),
    "rower_finish": PoseSpec(
        pelvis_offset=(0.0, 0.22, -0.42),
        torso_lean_deg=-18.0,
        ankle_l=(0.14, -0.56, 0.18),
        ankle_r=(-0.14, -0.56, 0.18),
        knee_pole_l=(0.16, -0.18, 0.36),
        knee_pole_r=(-0.16, -0.18, 0.36),
        hand_target_sym=(0.18, 0.06, 0.78),
        elbow_pole_sym=(0.30, 0.42, 0.78),
        forearm_roll_deg=140.0,
        fist_curl=1.0,
    ),
    "boxing_guard": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.04),
        torso_lean_deg=8.0,
        torso_yaw_deg=-18.0,
        stance_half_x=0.18,
        foot_y_l=-0.20,
        foot_y_r=0.20,
        hand_l=(0.14, -0.32, 1.44),
        hand_r=(-0.14, -0.24, 1.44),
        elbow_pole_l=(0.24, -0.14, 1.14),
        elbow_pole_r=(-0.24, -0.06, 1.14),
        forearm_roll_deg=90.0,
        fist_curl=1.0,
    ),
    "boxing_punch": PoseSpec(
        pelvis_offset=(0.0, 0.0, -0.04),
        torso_lean_deg=10.0,
        torso_yaw_deg=24.0,
        stance_half_x=0.18,
        foot_y_l=-0.20,
        foot_y_r=0.20,
        hand_l=(0.14, -0.24, 1.44),
        hand_r=(-0.06, -0.62, 1.44),
        elbow_pole_l=(0.24, -0.06, 1.14),
        elbow_pole_r=(-0.22, -0.32, 1.38),
        forearm_roll_deg=145.0,
        fist_curl=1.0,
    ),
}


HAND_FIST_RADIUS_M = 0.045


def _closest_point_on_segment(p: Vector, a: Vector, b: Vector) -> Vector:
    ab = b - a
    denom = ab.length_squared
    if denom < 1e-8:
        return a.copy()
    t = max(0.0, min(1.0, (p - a).dot(ab) / denom))
    return a + ab * t


def _resolve_hand_collisions(
    arm_obj: bpy.types.Object,
    target: Vector,
    sgn: float,
    hand_radius: float,
) -> Vector:
    """
    Project a world-space hand/prop target cleanly outside the live posed body
    volumes (elliptical torso/ribcage, head, thighs) and away from the opposite
    hand across the midline (`x = 0`).
    """
    pbones = arm_obj.pose.bones
    mw = arm_obj.matrix_world
    p = target.copy()

    hips_head = mw @ pbones["hips"].head
    chest_tail = mw @ pbones["chest"].tail
    spine_rot = (mw @ pbones["spine"].matrix).to_3x3()
    torso_x = spine_rot.col[0].normalized()
    torso_z = spine_rot.col[2].normalized()

    neck_head = mw @ pbones["neck"].head
    head_tail = mw @ pbones["head"].tail
    thigh_segs = [
        (mw @ pbones[f"thigh.{s}"].head, mw @ pbones[f"thigh.{s}"].tail)
        for s in ("L", "R")
    ]

    rx = 0.165 + hand_radius
    rz = 0.118 + hand_radius
    r_head = 0.105 + hand_radius
    r_thigh = 0.088 + hand_radius
    min_midline_x = hand_radius + 0.008

    for _ in range(2):
        c_torso = _closest_point_on_segment(p, hips_head, chest_tail)
        d_t = p - c_torso
        dx = d_t.dot(torso_x)
        dz = d_t.dot(torso_z)
        u = math.sqrt((dx / rx) ** 2 + (dz / rz) ** 2)
        if u < 1.0:
            if u < 1e-4:
                p += torso_x * (sgn * rx)
            else:
                scale = 1.0 / u
                p += torso_x * (dx * (scale - 1.0)) + torso_z * (dz * (scale - 1.0))

        c_head = _closest_point_on_segment(p, neck_head, head_tail)
        d_h = p - c_head
        dist_h = d_h.length
        if dist_h < r_head:
            n_h = d_h / dist_h if dist_h > 1e-5 else Vector((sgn, -0.3, 0.0)).normalized()
            p = c_head + n_h * r_head

        for ta, tb in thigh_segs:
            c_th = _closest_point_on_segment(p, ta, tb)
            d_th = p - c_th
            dist_th = d_th.length
            if dist_th < r_thigh:
                n_th = d_th / dist_th if dist_th > 1e-5 else Vector((0.0, -1.0, 0.0))
                p = c_th + n_th * r_thigh

        if sgn * p.x < min_midline_x:
            p.x = sgn * min_midline_x

    return p


def _aim_cable_bone(
    arm_obj: bpy.types.Object,
    bname: str,
    start: Vector,
    end: Vector,
) -> None:
    pb = arm_obj.pose.bones.get(bname)
    if pb is None:
        return
    bone = arm_obj.data.bones[bname]
    rest_rot = bone.matrix_local.to_3x3()
    rest_inv = rest_rot.inverted()

    seg = end - start
    length = max(seg.length, 1e-4)
    z_axis = seg / length
    ref = Vector((1.0, 0.0, 0.0)) if abs(z_axis.x) < 0.9 else Vector((0.0, 1.0, 0.0))
    x_axis = (ref - z_axis * ref.dot(z_axis)).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    r_world = Matrix((x_axis, y_axis, z_axis)).transposed()

    pb.location = rest_inv @ (start - bone.head_local)
    pb.rotation_quaternion = (rest_inv @ r_world @ rest_rot).to_quaternion()
    pb.scale = (1.0, length, 1.0)


def _compute_rear_cable_wrap(
    arm_obj: bpy.types.Object,
    side: str,
    pulley: Vector,
    grip: Vector,
) -> Vector:
    """
    Compute a lateral wrap/rub point so a rear-pulley cable stays cleanly on the
    outside of the deltoid, upper arm, and forearm instead of clipping through.
    """
    pbones = arm_obj.pose.bones
    mw = arm_obj.matrix_world
    sgn = 1.0 if side == "L" else -1.0

    pb_ua = pbones.get(f"upper_arm.{side}")
    pb_fa = pbones.get(f"forearm.{side}")
    if pb_ua is None or pb_fa is None:
        return 0.5 * (pulley + grip)

    sh = mw @ pb_ua.head
    el = mw @ pb_ua.tail
    wr = mw @ pb_fa.tail

    # Sample outer lateral surface of deltoid/upper-arm and forearm
    samples = [
        (sh.lerp(el, 0.05), 0.088),
        (sh.lerp(el, 0.35), 0.078),
        (sh.lerp(el, 0.70), 0.068),
        (el, 0.062),
        (el.lerp(wr, 0.35), 0.054),
        (el.lerp(wr, 0.65), 0.048),
    ]

    dy_pg = grip.y - pulley.y
    if abs(dy_pg) < 1e-4:
        return 0.5 * (pulley + grip)

    def _line_pt_at_y(a: Vector, b: Vector, y_val: float) -> Optional[Vector]:
        dy = b.y - a.y
        if abs(dy) < 1e-5:
            return None
        t = (y_val - a.y) / dy
        if t <= 0.02 or t >= 0.98:
            return None
        return a.lerp(b, t)

    best_pen = 0.0
    wrap = 0.5 * (pulley + grip)
    for pt, rad in samples:
        lp = _line_pt_at_y(pulley, grip, pt.y)
        if lp is None:
            continue
        if abs(lp.z - pt.z) > rad + 0.14:
            continue
        req_x = sgn * pt.x + rad
        pen = req_x - sgn * lp.x
        if pen > best_pen:
            best_pen = pen
            wrap = Vector((sgn * req_x, pt.y, lp.z))

    # Ensure both pulley->wrap and wrap->grip segments clear every arm/delt sample
    if best_pen > 0.0:
        for _ in range(3):
            extra = 0.0
            for pt, rad in samples:
                seg_a, seg_b = (pulley, wrap) if pt.y > wrap.y else (wrap, grip)
                lp = _line_pt_at_y(seg_a, seg_b, pt.y)
                if lp is None or abs(lp.z - pt.z) > rad + 0.14:
                    continue
                pen = (sgn * pt.x + rad) - sgn * lp.x
                if pen > extra:
                    extra = pen
            if extra < 1e-4:
                break
            wrap.x += sgn * extra

    return wrap


def apply_pose_ik(
    arm_obj: bpy.types.Object,
    pose: PoseSpec,
    cable_anchors: Optional[Tuple[Tuple[float, float, float], Optional[Tuple[float, float, float]]]] = None,
) -> None:
    """
    Solve and apply a complete world-space `PoseSpec` onto `arm_obj`'s pose bones
    using quaternions (zero Euler gimbal lock). Must be called in POSE mode.
    """
    bones = arm_obj.data.bones
    pbones = arm_obj.pose.bones

    for pb in pbones:
        pb.rotation_mode = "QUATERNION"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

    # 1. Pelvis translation
    pb_hips = pbones["hips"]
    hips_rest_inv = bones["hips"].matrix_local.to_3x3().inverted()
    pb_hips.location = hips_rest_inv @ Vector(pose.pelvis_offset)
    bpy.context.view_layer.update()

    # 2. 360-degree singularity-free torso orientation (works upright, hinged, supine -90, prone +90)
    lean_rad = math.radians(pose.torso_lean_deg)
    ext_rad = math.radians(pose.chest_ext_deg)
    r_extra = (
        Matrix.Rotation(math.radians(pose.torso_yaw_deg), 3, "Z")
        @ Matrix.Rotation(math.radians(pose.torso_roll_deg), 3, "Y")
    )

    def _pitch_basis(angle_rad: float) -> Tuple[Vector, Vector]:
        up = Vector((0.0, -math.sin(angle_rad), math.cos(angle_rad)))
        front = Vector((0.0, -math.cos(angle_rad), -math.sin(angle_rad)))
        return (r_extra @ up).normalized(), (r_extra @ front).normalized()

    hips_dir, hips_front = _pitch_basis(lean_rad)
    chest_dir, chest_front = _pitch_basis(lean_rad + ext_rad)

    if abs(pose.torso_lean_deg) > 80.0:
        neck_dir, neck_front = _pitch_basis(lean_rad * 0.94)
        head_dir, head_front = _pitch_basis(lean_rad * 0.90)
    else:
        neck_dir, neck_front = _pitch_basis(lean_rad * 0.65)
        head_dir, head_front = _pitch_basis(lean_rad * 0.40)

    _align_bone_world(arm_obj, "hips", hips_dir, hips_front, "Z")
    _align_bone_world(arm_obj, "spine", hips_dir, hips_front, "Z")
    _align_bone_world(arm_obj, "chest", chest_dir, chest_front, "Z")
    _align_bone_world(arm_obj, "neck", neck_dir, neck_front, "Z")
    _align_bone_world(arm_obj, "head", head_dir, head_front, "Z")

    # 3a. Floor-grounding auto-clamp for standing poses (ankle_l/r is None):
    # Prevent wide stances (e.g. sumo_deadlift) or tall peaks (shrug/slam) from
    # exceeding l1 + l2 and lifting the feet off z = 0.
    if pose.ankle_l is None and pose.ankle_r is None:
        drop_z = 0.0
        for side, sgn, fy in (("L", 1.0, pose.foot_y_l), ("R", -1.0, pose.foot_y_r)):
            th_b = bones[f"thigh.{side}"]
            sh_b = bones[f"shin.{side}"]
            max_reach = (th_b.length + sh_b.length) - 0.008
            rest_ankle_z = sh_b.tail_local.z
            hip_world = (arm_obj.matrix_world @ pbones[f"thigh.{side}"].matrix).translation
            horiz = math.hypot(sgn * pose.stance_half_x - hip_world.x, fy - hip_world.y)
            if horiz < max_reach:
                max_dz = math.sqrt(max_reach * max_reach - horiz * horiz)
                req_hip_z = rest_ankle_z + max_dz
                if hip_world.z > req_hip_z:
                    drop_z = max(drop_z, hip_world.z - req_hip_z)
        if drop_z > 1e-4:
            pb_hips.location = pb_hips.location + (hips_rest_inv @ Vector((0.0, 0.0, -drop_z)))
            bpy.context.view_layer.update()

    # 3. Legs: exact world-space 2-bone IK from current hip socket -> ankle
    for side, sgn, fy, ank_ov, kp_ov, flat_ov in (
        ("L", 1.0, pose.foot_y_l, pose.ankle_l, pose.knee_pole_l, pose.foot_flat_l),
        ("R", -1.0, pose.foot_y_r, pose.ankle_r, pose.knee_pole_r, pose.foot_flat_r),
    ):
        th_b = bones[f"thigh.{side}"]
        sh_b = bones[f"shin.{side}"]
        l1 = th_b.length
        l2 = sh_b.length
        rest_ankle_z = sh_b.tail_local.z

        hip_world = (arm_obj.matrix_world @ pbones[f"thigh.{side}"].matrix).translation
        if ank_ov is not None:
            ankle_target = Vector(ank_ov)
        else:
            ankle_target = Vector((sgn * pose.stance_half_x, fy, rest_ankle_z))

        if kp_ov is not None:
            knee_pole = Vector(kp_ov)
        else:
            knee_pole = Vector((sgn * pose.knee_pole_x, pose.knee_pole_y + fy, hip_world.z * 0.65))

        knee_world, ankle_world = _solve_two_bone_ik(hip_world, ankle_target, l1, l2, knee_pole)

        toe_rad = math.radians(pose.toe_out_deg)
        leg_x_ref = Vector((math.cos(sgn * toe_rad * 0.6), math.sin(sgn * toe_rad * 0.6), 0.0))

        thigh_dir = knee_world - hip_world
        _align_bone_world(arm_obj, f"thigh.{side}", thigh_dir, leg_x_ref, "X")

        shin_dir = ankle_world - knee_world
        _align_bone_world(arm_obj, f"shin.{side}", shin_dir, leg_x_ref, "X")

        if not flat_ov and ank_ov is not None and ank_ov[2] > 0.12:
            # Elevated / hanging / supine foot: point perpendicular to shin cleanly
            # (shin_dir x leg_x_ref = (-Z) x (+X) = -Y anterior/forward)
            foot_fwd = shin_dir.cross(leg_x_ref).normalized()
            if foot_fwd.length < 1e-4:
                foot_fwd = Vector((0.0, -1.0, 0.0))
            _align_bone_world(arm_obj, f"foot.{side}", foot_fwd, leg_x_ref, "X")
        else:
            foot_fwd = Vector((sgn * math.sin(toe_rad), -math.cos(toe_rad), -0.22)).normalized()
            _align_bone_world(arm_obj, f"foot.{side}", foot_fwd, Vector((0.0, 0.0, -1.0)), "Z")

    # 4. Arms: Prop-first `barbell_anchor`, asymmetric `hand_l`/`hand_r`, symmetric IK, or pinned elbow
    if pose.barbell_anchor is not None:
        anc = pose.barbell_anchor
        bar_center = Vector(anc.bar_pos)
        r_bar = Euler(tuple(math.radians(a) for a in anc.bar_rot_deg), "XYZ").to_matrix()
        bar_axis = (r_bar @ Vector((1.0, 0.0, 0.0))).normalized()

        k_raw = Vector(anc.knuckle_dir)
        hand_y = k_raw - bar_axis * k_raw.dot(bar_axis)
        if hand_y.length < 1e-5:
            hand_y = Vector((0.0, 0.0, 1.0))
        hand_y.normalize()

        z_raw = -Vector(anc.palm_dir)
        hand_z = z_raw - bar_axis * z_raw.dot(bar_axis) - hand_y * z_raw.dot(hand_y)
        if hand_z.length < 1e-5:
            hand_z = bar_axis.cross(hand_y)
        hand_z.normalize()

        hand_x = hand_y.cross(hand_z).normalized()
        hand_z = hand_x.cross(hand_y).normalized()
        r_hand = Matrix((hand_x, hand_y, hand_z)).transposed()

        ex, ey, ez = pose.elbow_pole_sym
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            ua_b = bones[f"upper_arm.{side}"]
            fa_b = bones[f"forearm.{side}"]
            ha_b = bones[f"hand.{side}"]
            l1 = ua_b.length
            l2 = fa_b.length

            if abs(anc.grip_pronate_deg) > 1e-3:
                q_in = Quaternion(hand_y, sgn * math.radians(anc.grip_pronate_deg))
                r_hand_side = q_in.to_matrix() @ r_hand
                hand_x_side = r_hand_side.col[0].normalized()
            else:
                r_hand_side = r_hand
                hand_x_side = hand_x

            palm_local = Vector((0.0, ha_b.length * anc.palm_len_frac, -anc.palm_depth_m))
            grip_world = bar_center + bar_axis * (sgn * anc.grip_half_x)
            wrist_target = grip_world - (r_hand_side @ palm_local)

            sh_world = (arm_obj.matrix_world @ pbones[f"upper_arm.{side}"].matrix).translation
            elbow_pole = Vector((sgn * ex, ey, ez))
            elbow_world, wrist_world = _solve_two_bone_ik(sh_world, wrist_target, l1, l2, elbow_pole)

            ua_dir = elbow_world - sh_world
            fa_dir = wrist_world - elbow_world
            _align_bone_world(arm_obj, f"upper_arm.{side}", ua_dir, None)
            # Share ~45% of pronation/supination twist smoothly into upper_arm so
            # overhand straight-arm grips (deadlifts/sumo/rows) never pinch at the
            # elbow or flip across the +-180 deg atan2 branch cut.
            pb_ua = pbones.get(f"upper_arm.{side}")
            if pb_ua is not None:
                m_ua = arm_obj.matrix_world @ pb_ua.matrix
                ua_y = m_ua.to_3x3().col[1].normalized()
                cur_x = m_ua.to_3x3().col[0] - ua_y * m_ua.to_3x3().col[0].dot(ua_y)
                tgt_x = hand_x_side - ua_y * hand_x_side.dot(ua_y)
                if cur_x.length > 1e-4 and tgt_x.length > 1e-4:
                    cur_x.normalize()
                    tgt_x.normalize()
                    cos_t = max(-1.0, min(1.0, cur_x.dot(tgt_x)))
                    sin_t = cur_x.cross(tgt_x).dot(ua_y)
                    twist = math.atan2(sin_t, cos_t)
                    # Near the +-180 deg overhand-pronation antipode, lock the sign to
                    # anatomical internal rotation (+sgn around ua_y) so arms never spin.
                    if cos_t < -0.35:
                        twist = sgn * abs(twist)
                    r_ua_new = Quaternion(ua_y, twist * 0.45).to_matrix() @ m_ua.to_3x3()
                    m_ua_tgt = r_ua_new.to_4x4()
                    m_ua_tgt.translation = m_ua.translation
                    pb_ua.matrix = arm_obj.matrix_world.inverted() @ m_ua_tgt
                    bpy.context.view_layer.update()
            _align_bone_world(arm_obj, f"forearm.{side}", fa_dir, hand_x_side, "X")

            pb_h = pbones.get(f"hand.{side}")
            if pb_h is not None:
                bpy.context.view_layer.update()
                m_h_cur = arm_obj.matrix_world @ pb_h.matrix
                m_h_tgt = r_hand_side.to_4x4()
                m_h_tgt.translation = m_h_cur.translation
                pb_h.matrix = arm_obj.matrix_world.inverted() @ m_h_tgt
                bpy.context.view_layer.update()
    elif pose.hand_l is not None or pose.hand_r is not None or pose.hand_target_sym is not None:
        ex, ey, ez = pose.elbow_pole_sym
        hand_radius = max(HAND_FIST_RADIUS_M, pose.prop_clearance_m)
        for side, sgn, h_ov, ep_ov in (
            ("L", 1.0, pose.hand_l, pose.elbow_pole_l),
            ("R", -1.0, pose.hand_r, pose.elbow_pole_r),
        ):
            if h_ov is not None:
                raw_wrist = Vector(h_ov)
            elif pose.hand_target_sym is not None:
                hx, hy, hz = pose.hand_target_sym
                raw_wrist = Vector((sgn * hx, hy, hz))
            else:
                continue

            ua_b = bones[f"upper_arm.{side}"]
            fa_b = bones[f"forearm.{side}"]
            l1 = ua_b.length
            l2 = fa_b.length

            sh_world = (arm_obj.matrix_world @ pbones[f"upper_arm.{side}"].matrix).translation
            wrist_target = (
                raw_wrist
                if (pose.skip_hand_collision or h_ov is not None)
                else _resolve_hand_collisions(arm_obj, raw_wrist, sgn, hand_radius)
            )
            elbow_pole = Vector(ep_ov) if ep_ov is not None else Vector((sgn * ex, ey, ez))

            elbow_world, wrist_world = _solve_two_bone_ik(sh_world, wrist_target, l1, l2, elbow_pole)

            ua_dir = elbow_world - sh_world
            fa_dir = wrist_world - elbow_world
            if pose.neutral_sagittal_grip:
                _align_bone_world(arm_obj, f"upper_arm.{side}", ua_dir, Vector((1.0, 0.0, 0.0)), "X")
                _align_bone_world(arm_obj, f"forearm.{side}", fa_dir, Vector((sgn, 0.0, 0.0)), "Z")
                continue
            _align_bone_world(arm_obj, f"upper_arm.{side}", ua_dir, None)
            if pose.hand_flat_floor:
                splay = math.radians(8.0)
                hand_y = Vector((sgn * math.sin(splay), -math.cos(splay), 0.0)).normalized()
                hand_z = Vector((0.0, 0.0, 1.0))
                hand_x = hand_y.cross(hand_z).normalized()
                r_hand = Matrix((hand_x, hand_y, hand_z)).transposed()
                _align_bone_world(arm_obj, f"forearm.{side}", fa_dir, hand_x, "X")
                pb_h = pbones.get(f"hand.{side}")
                if pb_h is not None:
                    bpy.context.view_layer.update()
                    m_h_cur = arm_obj.matrix_world @ pb_h.matrix
                    m_h_tgt = r_hand.to_4x4()
                    m_h_tgt.translation = m_h_cur.translation
                    pb_h.matrix = arm_obj.matrix_world.inverted() @ m_h_tgt
                    bpy.context.view_layer.update()
            elif pose.hand_level_yaw_deg is not None:
                ext_rad = math.radians(10.0)
                r_yaw = Matrix.Rotation(-sgn * math.radians(pose.hand_level_yaw_deg), 3, "Z")
                hand_x = (r_yaw @ Vector((-1.0, 0.0, 0.0))).normalized()
                hand_y = (r_yaw @ Vector((0.0, math.sin(ext_rad), math.cos(ext_rad)))).normalized()
                hand_z = hand_x.cross(hand_y).normalized()
                r_hand = Matrix((hand_x, hand_y, hand_z)).transposed()
                _align_bone_world(arm_obj, f"forearm.{side}", fa_dir, hand_x, "X")
                pb_h = pbones.get(f"hand.{side}")
                if pb_h is not None:
                    bpy.context.view_layer.update()
                    m_h_cur = arm_obj.matrix_world @ pb_h.matrix
                    m_h_tgt = r_hand.to_4x4()
                    m_h_tgt.translation = m_h_cur.translation
                    pb_h.matrix = arm_obj.matrix_world.inverted() @ m_h_tgt
                    bpy.context.view_layer.update()
            else:
                _align_bone_world(arm_obj, f"forearm.{side}", fa_dir, None)
                if abs(pose.forearm_roll_deg) > 0.1:
                    pb_fa = pbones.get(f"forearm.{side}")
                    if pb_fa is not None:
                        pb_fa.rotation_quaternion = (
                            pb_fa.rotation_quaternion
                            @ Quaternion((0.0, 1.0, 0.0), sgn * math.radians(pose.forearm_roll_deg))
                        )
    elif pose.elbow_flex_deg is not None:
        abduct_rad = math.radians(pose.relaxed_arm_out_deg)
        flex_rad = math.radians(pose.elbow_flex_deg)
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            ua_dir = Vector((sgn * math.sin(abduct_rad), 0.0, -math.cos(abduct_rad))).normalized()
            _align_bone_world(arm_obj, f"upper_arm.{side}", ua_dir, Vector((0.0, 1.0, 0.0)), "Z")
            pb_fa = pbones.get(f"forearm.{side}")
            if pb_fa is not None:
                q_hinge = Quaternion((1.0, 0.0, 0.0), -flex_rad)
                if abs(pose.forearm_roll_deg) > 0.1:
                    q_hinge = q_hinge @ Quaternion((0.0, 1.0, 0.0), sgn * math.radians(pose.forearm_roll_deg))
                pb_fa.rotation_quaternion = q_hinge
            bpy.context.view_layer.update()

    # 5. Finger curl + opposable thumb wrap into closed athletic fists
    # (-112 deg at MCP compensates for Z-Anatomy's ~25 deg rest-pose dorsal extension)
    if abs(pose.fist_curl) > 1e-3:
        c = pose.fist_curl
        q_prox = Quaternion((1.0, 0.0, 0.0), math.radians(-112.0 * c))
        q_dist = Quaternion((1.0, 0.0, 0.0), math.radians(-96.0 * c))
        q_thumb_tip = Quaternion((1.0, 0.0, 0.0), math.radians(-55.0 * c))
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            pb_f = pbones.get(f"fingers.{side}")
            if pb_f is not None:
                pb_f.rotation_quaternion = q_prox
            pb_ft = pbones.get(f"fingers_tip.{side}")
            if pb_ft is not None:
                pb_ft.rotation_quaternion = q_dist
            pb_th = pbones.get(f"thumb.{side}")
            if pb_th is not None:
                # Swing thumb medially across palm (+Z for L, -Z for R) + palmar flexion (-X)
                pb_th.rotation_quaternion = (
                    Quaternion((0.0, 0.0, 1.0), math.radians(sgn * 62.0 * c))
                    @ Quaternion((1.0, 0.0, 0.0), math.radians(-48.0 * c))
                )
            pb_tht = pbones.get(f"thumb_tip.{side}")
            if pb_tht is not None:
                pb_tht.rotation_quaternion = q_thumb_tip

    # 6. Position unweighted `prop_bar` socket
    pb_bar = pbones.get("prop_bar")
    if pb_bar is not None:
        bar_bone = bones["prop_bar"]
        bar_rest_inv = bar_bone.matrix_local.to_3x3().inverted()
        if pose.barbell_anchor is not None:
            anc = pose.barbell_anchor
            r_bar = Euler(tuple(math.radians(a) for a in anc.bar_rot_deg), "XYZ").to_matrix()
            if "hand.L" in pbones and "hand.R" in pbones:
                bpy.context.view_layer.update()
                palm_l = Vector((0.0, bones["hand.L"].length * anc.palm_len_frac, -anc.palm_depth_m))
                palm_r = Vector((0.0, bones["hand.R"].length * anc.palm_len_frac, -anc.palm_depth_m))
                grip_l = (arm_obj.matrix_world @ pbones["hand.L"].matrix) @ palm_l
                grip_r = (arm_obj.matrix_world @ pbones["hand.R"].matrix) @ palm_r
                bar_center = 0.5 * (grip_l + grip_r)
            else:
                bar_center = Vector(anc.bar_pos)
            pb_bar.location = bar_rest_inv @ (bar_center - bar_bone.head_local)
            pb_bar.rotation_quaternion = (bar_rest_inv @ r_bar @ bar_bone.matrix_local.to_3x3()).to_quaternion()
        elif "fingers.L" in pbones and "fingers.R" in pbones:
            bpy.context.view_layer.update()
            grip_l = (arm_obj.matrix_world @ pbones["fingers.L"].matrix).translation
            grip_r = (arm_obj.matrix_world @ pbones["fingers.R"].matrix).translation
            bar_mid = 0.5 * (grip_l + grip_r)
            pb_bar.location = bar_rest_inv @ (bar_mid - bar_bone.head_local)

    # 7. Position unweighted `prop_kb.L` / `prop_kb.R` kettlebell sockets
    bpy.context.view_layer.update()
    mw = arm_obj.matrix_world
    for side in ("L", "R"):
        pb_kb = pbones.get(f"prop_kb.{side}")
        pb_h = pbones.get(f"hand.{side}")
        pb_fa = pbones.get(f"forearm.{side}")
        if pb_kb is None or pb_h is None:
            continue
        kb_bone = bones[f"prop_kb.{side}"]
        kb_rest_inv = kb_bone.matrix_local.to_3x3().inverted()
        m_h = mw @ pb_h.matrix
        hand_x = m_h.to_3x3().col[0].normalized()
        hand_y = m_h.to_3x3().col[1].normalized()
        hand_z = m_h.to_3x3().col[2].normalized()

        palm_local = Vector((0.0, bones[f"hand.{side}"].length * 0.94, -0.024))
        grip_world = m_h @ palm_local

        g_vec = Vector((0.0, 0.0, -1.0))
        hang_dir = g_vec - hand_x * g_vec.dot(hand_x)
        if hang_dir.length < 1e-4:
            hang_dir = hand_y.copy()
        hang_dir.normalize()

        rack_dir = (-0.42 * hand_y + 0.91 * hand_z).normalized()
        t_rack = max(0.0, min(1.0, (hand_y.z - 0.0) / 0.35))
        t_rack = t_rack * t_rack * (3.0 - 2.0 * t_rack)
        bell_dir = hang_dir.lerp(rack_dir, t_rack)
        bell_dir = bell_dir - hand_x * bell_dir.dot(hand_x)
        if bell_dir.length < 1e-4:
            bell_dir = rack_dir.copy()
        bell_dir.normalize()

        if pb_fa is not None and t_rack > 0.15:
            fa_a = mw @ pb_fa.head
            fa_b = mw @ pb_fa.tail
            min_clear = 0.132
            for step_deg in range(0, 50, 5):
                cand = bell_dir
                if step_deg > 0:
                    ang = math.radians(step_deg)
                    cand = bell_dir * math.cos(ang) + hand_z * math.sin(ang)
                    cand = (cand - hand_x * cand.dot(hand_x)).normalized()
                bell_center = grip_world + cand * 0.145
                c_fa = _closest_point_on_segment(bell_center, fa_a, fa_b)
                if (bell_center - c_fa).length >= min_clear:
                    bell_dir = cand
                    break

        kb_x = hand_x
        kb_z = (-bell_dir).normalized()
        kb_y = kb_z.cross(kb_x).normalized()
        kb_z = kb_x.cross(kb_y).normalized()
        r_kb = Matrix((kb_x, kb_y, kb_z)).transposed()

        pb_kb.location = kb_rest_inv @ (grip_world - kb_bone.head_local)
        pb_kb.rotation_quaternion = (kb_rest_inv @ r_kb @ kb_bone.matrix_local.to_3x3()).to_quaternion()

    # 8. Aim unweighted `prop_cable.L/R` (and `prop_cable2.L/R` wrap segments) from pulley to grip/ankle
    if cable_anchors is not None:
        bpy.context.view_layer.update()
        anc_l, anc_r = cable_anchors
        if anc_r == "ankle.R":
            # Single low-pulley ankle cable (e.g. glute kickback) -> right ankle
            pb_sh = pbones.get("shin.R")
            if pb_sh is not None:
                ankle_end = mw @ pb_sh.tail
                _aim_cable_bone(arm_obj, "prop_cable.L", Vector(anc_l), ankle_end)
            for bname in ("prop_cable.R", "prop_cable2.L", "prop_cable2.R"):
                pb_c = pbones.get(bname)
                if pb_c is not None:
                    pb_c.scale = (0.0001, 0.0001, 0.0001)
        elif anc_r is None:
            # Single center cable (e.g. lat pulldown) -> prop_bar swivel eyelet
            if pb_bar is not None:
                bar_end = (mw @ pb_bar.matrix).translation + Vector((0.0, 0.0, 0.030))
                _aim_cable_bone(arm_obj, "prop_cable.L", Vector(anc_l), bar_end)
            for bname in ("prop_cable.R", "prop_cable2.L", "prop_cable2.R"):
                pb_c = pbones.get(bname)
                if pb_c is not None:
                    pb_c.scale = (0.0001, 0.0001, 0.0001)
        else:
            for side, anc in (("L", anc_l), ("R", anc_r)):
                pb_h = pbones.get(f"hand.{side}")
                if pb_h is not None and anc is not None:
                    pulley_pt = Vector(anc)
                    grip_pt = (mw @ pb_h.matrix) @ Vector((0.0, 0.078, -0.022))
                    if pulley_pt.y > grip_pt.y + 0.10:
                        wrap_pt = _compute_rear_cable_wrap(arm_obj, side, pulley_pt, grip_pt)
                        _aim_cable_bone(arm_obj, f"prop_cable.{side}", pulley_pt, wrap_pt)
                        _aim_cable_bone(arm_obj, f"prop_cable2.{side}", wrap_pt, grip_pt)
                    else:
                        _aim_cable_bone(arm_obj, f"prop_cable.{side}", pulley_pt, grip_pt)
                        pb_c2 = pbones.get(f"prop_cable2.{side}")
                        if pb_c2 is not None:
                            pb_c2.scale = (0.0001, 0.0001, 0.0001)
    else:
        for bname in ("prop_cable.L", "prop_cable.R", "prop_cable2.L", "prop_cable2.R"):
            pb_c = pbones.get(bname)
            if pb_c is not None:
                pb_c.scale = (0.0001, 0.0001, 0.0001)


def build_ik_action(
    arm_obj: bpy.types.Object,
    name: str,
    start_pose: PoseSpec,
    peak_pose: PoseSpec,
    total_frames: int = 44,
    step: int = 4,
    cable_anchors: Optional[Tuple[Tuple[float, float, float], Optional[Tuple[float, float, float]]]] = None,
) -> None:
    """
    Sample a smooth looping rep (`start_pose -> peak_pose -> start_pose`) using
    world-space IK every `step` frames so planted feet never drift mid-rep.
    """
    action = bpy.data.actions.new(name=name)
    arm_obj.animation_data.action = action
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")

    sample_frames = list(range(1, total_frames, step))
    if sample_frames[-1] != total_frames:
        sample_frames.append(total_frames)

    prev_quats: Dict[str, Quaternion] = {}
    for f in sample_frames:
        bpy.context.scene.frame_set(f)
        phase = (f - 1) / max(total_frames - 1, 1)
        blend = 0.5 * (1.0 - math.cos(2.0 * math.pi * phase))
        pose = lerp_pose(start_pose, peak_pose, blend)
        apply_pose_ik(arm_obj, pose, cable_anchors=cable_anchors)

        for pb in arm_obj.pose.bones:
            q = pb.rotation_quaternion.copy()
            pq = prev_quats.get(pb.name)
            if pq is not None and pq.dot(q) < 0.0:
                q.negate()
                pb.rotation_quaternion = q
            prev_quats[pb.name] = q
            pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
            if pb.name in (
                "hips", "prop_bar", "prop_kb.L", "prop_kb.R",
                "prop_cable.L", "prop_cable.R", "prop_cable2.L", "prop_cable2.R",
            ):
                pb.keyframe_insert(data_path="location", frame=f)
            if pb.name in (
                "prop_cable.L", "prop_cable.R", "prop_cable2.L", "prop_cable2.R",
            ):
                pb.keyframe_insert(data_path="scale", frame=f)

    bpy.ops.object.mode_set(mode="OBJECT")
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 1, action)
    arm_obj.animation_data.action = None


def build_static_pose_action(
    arm_obj: bpy.types.Object,
    name: str,
    pose: PoseSpec,
) -> None:
    """
    Bake a single frozen start/end `PoseSpec` as a 2-frame static NLA clip so
    the in-app HD 3D Pose Lab can inspect any pose at 360 degrees.
    """
    action = bpy.data.actions.new(name=name)
    arm_obj.animation_data.action = action
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")

    for f in (1, 2):
        bpy.context.scene.frame_set(f)
        apply_pose_ik(arm_obj, pose)
        for pb in arm_obj.pose.bones:
            pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
            if pb.name in ("hips", "prop_kb.L", "prop_kb.R", "prop_bar"):
                pb.keyframe_insert(data_path="location", frame=f)

    bpy.ops.object.mode_set(mode="OBJECT")
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 1, action)
    arm_obj.animation_data.action = None


# Complete pattern-grouped exercise clip definitions: (clip_name, start_key, peak_key, frames, step)
CLIPS: List[Tuple[str, str, str, int, int]] = [
    # Neutral
    ("idle", "stand_neutral", "stand_breathe", 48, 8),

    # Squat
    ("squat", "squat_start", "squat_bottom", 48, 4),
    ("barbell_squat", "bb_squat_start", "bb_squat_bottom", 48, 3),
    ("front_squat", "front_squat_start", "front_squat_bottom", 48, 3),
    ("leg_press", "leg_press_start", "leg_press_bottom", 44, 4),
    ("pistol_squat", "pistol_start", "pistol_bottom", 48, 4),
    ("lateral_squat", "lateral_squat_start", "lateral_squat_bottom", 48, 4),

    # Hinge
    ("hinge", "hinge_top", "hinge_bottom", 48, 4),
    ("deadlift", "deadlift_bottom", "deadlift_top", 48, 3),
    ("sumo_deadlift", "sumo_bottom", "sumo_top", 48, 3),
    ("single_leg_rdl", "sl_rdl_top", "sl_rdl_bottom", 48, 4),
    ("good_morning", "good_morning_top", "good_morning_bottom", 48, 3),
    ("hip_thrust", "hip_thrust_bottom", "hip_thrust_top", 44, 3),
    ("kettlebell_swing", "kb_swing_bottom", "kb_swing_top", 40, 4),
    ("back_extension", "back_ext_bottom", "back_ext_top", 44, 4),

    # Lunge
    ("lunge", "lunge_start", "lunge_bottom", 48, 4),
    ("step_up", "step_up_start", "step_up_top", 48, 4),

    # Push Horizontal
    ("bench_press", "bench_press_top", "bench_press_bottom", 48, 3),
    ("incline_bench", "incline_press_top", "incline_press_bottom", 48, 3),
    ("decline_bench", "decline_press_top", "decline_press_bottom", 48, 3),
    ("pushup", "pushup_top", "pushup_bottom", 44, 4),
    ("dip", "dip_top", "dip_bottom", 44, 4),
    ("chest_fly", "chest_fly_open", "chest_fly_close", 48, 4),
    ("standing_chest_press", "standing_press_start", "standing_press_end", 44, 4),

    # Push Vertical
    ("overhead_press", "press_db_start", "press_overhead", 48, 4),
    ("barbell_press", "press_bb_start", "press_bb_overhead", 48, 2),
    ("arnold_press", "press_arnold_start", "press_overhead", 48, 4),
    ("seated_press", "seated_press_start", "seated_press_top", 48, 4),
    ("pike_pushup", "pike_pushup_top", "pike_pushup_bottom", 44, 4),

    # Pull Horizontal
    ("row", "row_hang", "row_pull", 48, 4),
    ("barbell_row", "bb_row_hang", "bb_row_pull", 48, 3),
    ("single_arm_row", "sa_row_hang", "sa_row_pull", 44, 4),
    ("seated_row", "seated_row_start", "seated_row_pull", 44, 4),
    ("face_pull", "face_pull_start", "face_pull_end", 44, 4),
    ("reverse_fly", "reverse_fly_start", "reverse_fly_end", 44, 4),

    # Pull Vertical
    ("pullup", "pullup_hang", "pullup_top", 48, 4),
    ("lat_pulldown", "lat_pulldown_top", "lat_pulldown_bottom", 48, 3),
    ("pullover", "pullover_top", "pullover_stretch", 48, 4),
    ("upright_row", "upright_row_bottom", "upright_row_top", 44, 3),

    # Isolation (Arms, Shoulders & Lower)
    ("curl", "curl_bottom", "curl_top", 48, 4),
    ("barbell_curl", "curl_bb_bottom", "curl_bb_top", 48, 2),
    ("triceps_pushdown", "triceps_pushdown_top", "triceps_pushdown_bottom", 44, 4),
    ("overhead_triceps", "oh_triceps_bottom", "oh_triceps_top", 44, 4),
    ("skullcrusher", "skullcrusher_top", "skullcrusher_bottom", 48, 3),
    ("lateral_raise", "lateral_raise_bottom", "lateral_raise_top", 44, 4),
    ("front_raise", "front_raise_bottom", "front_raise_top", 44, 4),
    ("shrug", "shrug_bottom", "shrug_top", 40, 4),
    ("wrist_curl", "wrist_curl_bottom", "wrist_curl_top", 40, 4),
    ("leg_extension", "leg_ext_bottom", "leg_ext_top", 44, 4),
    ("leg_curl", "leg_curl_start", "leg_curl_peak", 44, 4),
    ("calf_raise", "calf_raise_bottom", "calf_raise_top", 40, 4),
    ("glute_kickback", "kickback_start", "kickback_peak", 44, 4),
    ("hip_abduction", "hip_abd_start", "hip_abd_peak", 44, 4),

    # Core
    ("plank", "plank_hold", "plank_breathe", 48, 8),
    ("hanging_leg_raise", "hanging_leg_bottom", "hanging_leg_top", 48, 4),
    ("crunch", "crunch_bottom", "crunch_top", 44, 4),
    ("core_rotation", "rotation_left", "rotation_right", 44, 4),
    ("side_bend", "side_bend_left", "side_bend_right", 44, 4),

    # Explosive
    ("clean_snatch", "clean_start", "clean_catch", 44, 3),
    ("box_jump", "box_jump_load", "box_jump_land", 44, 4),
    ("med_ball_slam", "slam_top", "slam_bottom", 40, 3),

    # Carry & Locomotion
    ("farmers_carry", "carry_step_l", "carry_step_r", 40, 4),
    ("sled_push", "sled_step_l", "sled_step_r", 40, 4),
    ("bear_crawl", "crawl_a", "crawl_b", 40, 4),

    # Mobility
    ("forward_fold", "fold_top", "fold_bottom", 48, 4),
    ("cobra_dog", "cobra_pose", "downdog_pose", 48, 4),
    ("warrior_lunge", "warrior_start", "warrior_deep", 48, 4),

    # Cardio
    ("run_walk", "run_stride_a", "run_stride_b", 36, 4),
    ("cycle", "cycle_a", "cycle_b", 36, 4),
    ("rower", "rower_catch", "rower_finish", 44, 4),
    ("boxing", "boxing_guard", "boxing_punch", 32, 4),
]


# Pulley-to-grip/ankle cable anchor coordinates (Blender world space) for cable clips.
# (left_pulley_xyz, right_pulley_xyz), (center_pulley_xyz, None) for lat bar, or (low_pulley_xyz, "ankle.R").
CABLE_CLIP_ANCHORS: Dict[str, Tuple[Tuple[float, float, float], object]] = {
    "standing_chest_press": ((0.28, 0.81, 1.22), (-0.28, 0.81, 1.22)),
    "seated_row": ((0.0, -0.79, 1.08), (0.0, -0.79, 1.08)),
    "face_pull": ((0.0, -0.79, 2.06), (0.0, -0.79, 2.06)),
    "triceps_pushdown": ((0.0, -0.79, 2.06), (0.0, -0.79, 2.06)),
    "core_rotation": ((0.0, -0.79, 1.08), (0.0, -0.79, 1.08)),
    "lat_pulldown": ((0.0, -0.79, 2.06), None),
    "glute_kickback": ((0.0, -0.79, 0.24), "ankle.R"),
}


def create_library_animations(arm_obj: bpy.types.Object) -> list:
    """Build all 71 looping exercise clips (keeps GLB compact for Filament Metal)."""
    arm_obj.animation_data_create()

    exported_names = []
    for clip_name, start_key, peak_key, frames, step in CLIPS:
        build_ik_action(
            arm_obj,
            clip_name,
            POSES[start_key],
            POSES[peak_key],
            total_frames=frames,
            step=step,
            cable_anchors=CABLE_CLIP_ANCHORS.get(clip_name),
        )
        exported_names.append(clip_name)

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.scene.frame_set(1)
    return exported_names

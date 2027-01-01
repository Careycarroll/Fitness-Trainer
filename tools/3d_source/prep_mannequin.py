#!/usr/bin/env python3
"""
Headless Blender pipeline for Fitness-Trainer (Issue #296).

Converts the CharacterZone "Male base muscular anatomy" FBX into a mobile-ready,
rigged, 23-material-slot GLB (`flutter_app/assets/models/mannequin.glb`) with:
  - Normalized scale (1.78 m tall, feet at Z=0, facing -Y in Blender -> +Z in glTF)
  - 23 named PBR materials: `body_neutral` + the 22 canonical muscles from
    `flutter_app/assets/data/exercises.seed.json`
  - Downscaled 1024x1024 packed normal map for crisp sculpted striations
  - Auto-fitted 22-bone humanoid armature with heat-map weights (`ARMATURE_AUTO`)
    and nearest-bone fallback so zero vertices are unweighted
  - 3 starter skeletal animation clips (`idle`, `squat`, `overhead_press`)
  - Front & back color-coded muscle-map verification renders (`preview_front.png`,
    `preview_back.png`) + editable `.blend` snapshot

Usage:
    /Applications/Blender.app/Contents/MacOS/Blender --background \
        --python tools/3d_source/prep_mannequin.py
"""

import heapq
import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector

# ---------------------------------------------------------------------------
# Paths & Constants
# ---------------------------------------------------------------------------
SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent.parent
SRC_DIR = SCRIPT_DIR / "characterzone"
FBX_PATH = SRC_DIR / "source" / "Body builder.fbx"
NORMAL_MAP_PATH = SRC_DIR / "textures" / "Body_Normal.jpeg"
OCCLUSION_MAP_PATH = SRC_DIR / "textures" / "Body_Occlusion.jpeg"
SEED_MASK_PATH = SRC_DIR / "muscle_mask_seed.png"
EDITED_MASK_PATH = SRC_DIR / "muscle_mask_edited.png"
OUT_GLB_PATH = REPO_ROOT / "flutter_app" / "assets" / "models" / "mannequin.glb"
OUT_BLEND_PATH = SRC_DIR / "mannequin_prepped.blend"
PREVIEW_FRONT_PATH = SRC_DIR / "preview_front.png"
PREVIEW_BACK_PATH = SRC_DIR / "preview_back.png"

TARGET_HEIGHT_M = 1.78

# Exact 22 canonical muscle tokens from flutter_app/assets/data/exercises.seed.json
CANONICAL_MUSCLES = [
    "glutes",
    "quads",
    "chest",
    "front_delts",
    "lats",
    "triceps",
    "abs",
    "hamstrings",
    "biceps",
    "traps",
    "mid_back",
    "forearms",
    "obliques",
    "calves",
    "rear_delts",
    "erectors",
    "hip_flexors",
    "side_delts",
    "adductors",
    "upper_back",
    "abductors",
    "neck",
]

MATERIAL_SLOTS = ["body_neutral"] + CANONICAL_MUSCLES

# Distinct debug colors used ONLY for the verification PNG renders (exported GLB is neutral gray)
DEBUG_COLORS = {
    "body_neutral": (0.72, 0.74, 0.78, 1.0),
    "chest": (0.92, 0.24, 0.24, 1.0),
    "abs": (0.95, 0.52, 0.16, 1.0),
    "obliques": (0.95, 0.76, 0.18, 1.0),
    "front_delts": (0.88, 0.30, 0.55, 1.0),
    "side_delts": (0.75, 0.22, 0.78, 1.0),
    "rear_delts": (0.52, 0.24, 0.85, 1.0),
    "biceps": (0.20, 0.65, 0.92, 1.0),
    "triceps": (0.16, 0.42, 0.85, 1.0),
    "forearms": (0.20, 0.80, 0.82, 1.0),
    "traps": (0.92, 0.38, 0.38, 1.0),
    "upper_back": (0.68, 0.32, 0.82, 1.0),
    "mid_back": (0.45, 0.48, 0.92, 1.0),
    "lats": (0.18, 0.72, 0.58, 1.0),
    "erectors": (0.88, 0.62, 0.24, 1.0),
    "neck": (0.82, 0.56, 0.72, 1.0),
    "glutes": (0.90, 0.28, 0.42, 1.0),
    "quads": (0.24, 0.78, 0.36, 1.0),
    "hamstrings": (0.16, 0.56, 0.32, 1.0),
    "adductors": (0.62, 0.84, 0.24, 1.0),
    "abductors": (0.92, 0.46, 0.64, 1.0),
    "hip_flexors": (0.95, 0.66, 0.32, 1.0),
    "calves": (0.30, 0.62, 0.95, 1.0),
}

NEUTRAL_BASE_COLOR = (0.78, 0.80, 0.84, 1.0)  # Clean sculpted matte gray


def log(msg: str) -> None:
    print(f"[prep_mannequin] {msg}", flush=True)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def world_bbox(obj):
    pts = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    return Vector((min(xs), min(ys), min(zs))), Vector((max(xs), max(ys), max(zs)))


def import_and_clean_fbx() -> bpy.types.Object:
    if not FBX_PATH.exists():
        raise FileNotFoundError(f"FBX not found at {FBX_PATH}")

    log(f"Importing FBX: {FBX_PATH}")
    bpy.ops.import_scene.fbx(filepath=str(FBX_PATH))

    # Remove non-mesh objects (cameras, lights, empties)
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)

    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    log(f"Imported {len(meshes)} mesh object(s):")
    for m in meshes:
        bmin, bmax = world_bbox(m)
        dims = bmax - bmin
        log(
            f"  - {m.name}: {len(m.data.vertices)} verts, "
            f"{len(m.data.polygons)} polys, dims=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f})"
        )

    # Filter out flat ground planes / AO planes
    main_meshes = []
    max_poly = max(len(m.data.polygons) for m in meshes)
    for m in meshes:
        name_l = m.name.lower()
        bmin, bmax = world_bbox(m)
        dims = bmax - bmin
        is_ground = (
            "ground" in name_l
            or "plane" in name_l
            or "floor" in name_l
            or (len(m.data.polygons) <= 12 and dims.z < 0.05 * max(dims.x, dims.y, 1e-6))
        )
        if is_ground and len(m.data.polygons) < max_poly:
            log(f"Removing ground/backdrop mesh: {m.name}")
            bpy.data.objects.remove(m, do_unlink=True)
        else:
            main_meshes.append(m)

    # Join remaining body meshes (e.g., body + eyes) into one clean mesh
    bpy.ops.object.select_all(action="DESELECT")
    main_meshes.sort(key=lambda o: len(o.data.polygons), reverse=True)
    body = main_meshes[0]
    for m in main_meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = body
    if len(main_meshes) > 1:
        bpy.ops.object.join()
    body.name = "MannequinBody"

    # Apply existing transforms
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Ensure tallest axis is Z
    bmin, bmax = world_bbox(body)
    dims = bmax - bmin
    if dims.y > dims.z * 1.2:
        log("Mesh is Y-up; rotating +90 deg around X to Blender Z-up.")
        body.rotation_euler = Euler((math.radians(90.0), 0.0, 0.0), "XYZ")
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    elif dims.x > dims.z * 1.2:
        log("Mesh is X-up; rotating -90 deg around Y to Blender Z-up.")
        body.rotation_euler = Euler((0.0, math.radians(-90.0), 0.0), "XYZ")
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

    # Verify facing direction: face & toes must point toward -Y (Blender front -> glTF +Z).
    # Compare foot protrusion relative to the ankle centroid (toes extend further than heels).
    bmin, bmax = world_bbox(body)
    height = bmax.z - bmin.z
    foot_ys = [
        v.co.y for v in body.data.vertices if v.co.z <= bmin.z + 0.05 * height
    ]
    ankle_ys = [
        v.co.y for v in body.data.vertices
        if bmin.z + 0.06 * height < v.co.z <= bmin.z + 0.11 * height
    ]
    if foot_ys and ankle_ys:
        ankle_y = sum(ankle_ys) / len(ankle_ys)
        fwd_neg = ankle_y - min(foot_ys)
        fwd_pos = max(foot_ys) - ankle_y
        log(f"Foot protrusion relative to ankle: -Y={fwd_neg:.4f}, +Y={fwd_pos:.4f}")
        if fwd_pos > fwd_neg:
            log("Detected +Y facing mesh; rotating 180 deg around Z to face -Y (glTF +Z).")
            body.rotation_euler = Euler((0.0, 0.0, math.radians(180.0)), "XYZ")
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

    # Scale to 1.78 m tall, center X/Y, feet on Z = 0
    bmin, bmax = world_bbox(body)
    height = bmax.z - bmin.z
    scale_factor = TARGET_HEIGHT_M / max(height, 1e-6)
    body.scale = (scale_factor, scale_factor, scale_factor)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    bmin, bmax = world_bbox(body)
    cx = 0.5 * (bmin.x + bmax.x)
    cy = 0.5 * (bmin.y + bmax.y)
    body.location = (-cx, -cy, -bmin.z)
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    # Smooth shading
    bpy.ops.object.shade_smooth()

    bmin, bmax = world_bbox(body)
    dims = bmax - bmin
    log(
        f"Normalized MannequinBody: verts={len(body.data.vertices)}, "
        f"polys={len(body.data.polygons)}, "
        f"dims=({dims.x:.3f}m, {dims.y:.3f}m, {dims.z:.3f}m), "
        f"z=[{bmin.z:.3f}, {bmax.z:.3f}]"
    )
    return body


def measure_anatomy(body: bpy.types.Object) -> dict:
    """Measure key anatomical landmarks directly from the normalized vertex cloud."""
    verts = [v.co for v in body.data.vertices]
    h = max(v.z for v in verts)

    def x_span_at(z_lo, z_hi):
        xs = [abs(v.x) for v in verts if z_lo * h <= v.z <= z_hi * h]
        return max(xs) if xs else 0.20

    def y_bounds_at(z_lo, z_hi, max_abs_x=0.22):
        ys = [
            v.y for v in verts
            if z_lo * h <= v.z <= z_hi * h and abs(v.x) <= max_abs_x
        ]
        if not ys:
            return (-0.12, 0.12)
        return (min(ys), max(ys))

    # Torso half-width around mid-chest / waist
    torso_half_w = min(x_span_at(0.60, 0.68), 0.21)
    hip_half_w = min(x_span_at(0.47, 0.54), 0.22)
    shoulder_z = 0.815 * h
    shoulder_x = min(torso_half_w * 0.94, 0.195)

    # Straight T/A-pose arm measurement: shoulder -> elbow -> wrist along outermost arm span
    max_x = max(abs(v.x) for v in verts)
    outer_arm_verts = [v for v in verts if abs(v.x) >= max_x * 0.85 and v.z >= 0.45 * h]
    wrist_z = sum(v.z for v in outer_arm_verts) / max(len(outer_arm_verts), 1)
    wrist_y = sum(v.y for v in outer_arm_verts) / max(len(outer_arm_verts), 1)
    wrist_x = max_x * 0.86
    elbow_x = 0.5 * (shoulder_x + wrist_x)
    elbow_z = 0.5 * (shoulder_z + wrist_z)
    elbow_y = 0.5 * (0.0 + wrist_y)

    torso_y_min, torso_y_max = y_bounds_at(0.55, 0.80, max_abs_x=torso_half_w)
    torso_y_mid = 0.5 * (torso_y_min + torso_y_max)

    # Leg centers at thigh & ankle
    thigh_xs = [abs(v.x) for v in verts if 0.30 * h <= v.z <= 0.42 * h and abs(v.x) > 0.01]
    leg_center_x = (sum(thigh_xs) / len(thigh_xs)) if thigh_xs else 0.105
    ankle_xs = [abs(v.x) for v in verts if 0.05 * h <= v.z <= 0.10 * h and abs(v.x) > 0.01]
    ankle_center_x = (sum(ankle_xs) / len(ankle_xs)) if ankle_xs else leg_center_x

    metrics = {
        "h": h,
        "max_x": max_x,
        "torso_half_w": torso_half_w,
        "hip_half_w": hip_half_w,
        "shoulder_x": shoulder_x,
        "shoulder_z": shoulder_z,
        "elbow_x": elbow_x,
        "elbow_y": elbow_y,
        "elbow_z": elbow_z,
        "wrist_x": wrist_x,
        "wrist_y": wrist_y,
        "wrist_z": wrist_z,
        "torso_y_mid": torso_y_mid,
        "leg_center_x": leg_center_x,
        "ankle_center_x": ankle_center_x,
    }
    log(
        f"Landmarks: h={h:.3f}m, max_x={max_x:.3f}m, shoulder=({shoulder_x:.3f}, {shoulder_z:.3f}), "
        f"wrist=({wrist_x:.3f}, {wrist_z:.3f}), leg_cx={leg_center_x:.3f}m"
    )
    return metrics


def load_downscaled_normal_map():
    """Load Body_Normal.jpeg and downscale to 1024x1024 for compact mobile GLB."""
    if not NORMAL_MAP_PATH.exists():
        log("Normal map not found; skipping normal map wiring.")
        return None
    img = bpy.data.images.load(str(NORMAL_MAP_PATH))
    img.colorspace_settings.name = "Non-Color"
    if img.size[0] > 1024 or img.size[1] > 1024:
        log(f"Downscaling normal map {img.size[0]}x{img.size[1]} -> 1024x1024")
        img.scale(1024, 1024)
    img.pack()
    return img


def create_materials(body: bpy.types.Object, normal_img) -> dict:
    """Create the 23 named PBR material slots on `body`."""
    body.data.materials.clear()
    slot_index = {}
    for idx, name in enumerate(MATERIAL_SLOTS):
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = NEUTRAL_BASE_COLOR
        bsdf.inputs["Roughness"].default_value = 0.56
        bsdf.inputs["Metallic"].default_value = 0.0

        if normal_img is not None:
            tex_node = nt.nodes.new("ShaderNodeTexImage")
            tex_node.image = normal_img
            tex_node.location = (-550, -180)
            norm_node = nt.nodes.new("ShaderNodeNormalMap")
            norm_node.inputs["Strength"].default_value = 0.75
            norm_node.location = (-260, -180)
            nt.links.new(tex_node.outputs["Color"], norm_node.inputs["Color"])
            nt.links.new(norm_node.outputs["Normal"], bsdf.inputs["Normal"])

        body.data.materials.append(mat)
        slot_index[name] = idx
    return slot_index


def point_to_segment_t_and_dist(p: Vector, a: Vector, b: Vector):
    ab = b - a
    denom = ab.length_squared
    if denom < 1e-8:
        return 0.0, (p - a).length
    t = max(0.0, min(1.0, (p - a).dot(ab) / denom))
    proj = a + ab * t
    return t, (p - proj).length


def sample_ao_groove_per_polygon(mesh: bpy.types.Mesh) -> list:
    """Sample Body_Occlusion.jpeg at each polygon's UV centroid -> groove darkness [0..1]."""
    n_polys = len(mesh.polygons)
    if not OCCLUSION_MAP_PATH.exists() or not mesh.uv_layers.active:
        log("Occlusion map or UV layer missing; using geometric concavity only.")
        return [0.0] * n_polys

    ao_img = bpy.data.images.load(str(OCCLUSION_MAP_PATH))
    ao_img.colorspace_settings.name = "Non-Color"
    if ao_img.size[0] > 512 or ao_img.size[1] > 512:
        ao_img.scale(512, 512)
    w, h = ao_img.size[0], ao_img.size[1]
    pixels = list(ao_img.pixels)
    uv_data = mesh.uv_layers.active.data

    ao_dark = [0.0] * n_polys
    for idx, poly in enumerate(mesh.polygons):
        u_sum = 0.0
        v_sum = 0.0
        cnt = len(poly.loop_indices)
        for li in poly.loop_indices:
            uv = uv_data[li].uv
            u_sum += uv.x
            v_sum += uv.y
        u = max(0.0, min(0.9999, u_sum / cnt))
        v = max(0.0, min(0.9999, v_sum / cnt))
        px = int(u * w)
        py = int(v * h)
        base = (py * w + px) * 4
        lum = pixels[base]  # grayscale AO: 1.0 = raised belly, 0.0 = deep crease
        ao_dark[idx] = max(0.0, min(1.0, 1.0 - lum))

    bpy.data.images.remove(ao_img)
    log(f"Sampled AO muscle grooves across {n_polys} polygons (max darkness={max(ao_dark):.2f}).")
    return ao_dark


def seed_muscle_core(center: Vector, normal: Vector, m: dict):
    """
    Return a high-confidence anatomical SEED label for polygon centroids lying squarely
    inside a muscle belly or neutral landmark; returns None in transition zones so the
    AO-groove + concavity watershed snaps boundaries onto the real sculpted creases.
    """
    h = m["h"]
    z = center.z / h
    ax = abs(center.x)
    y = center.y - m["torso_y_mid"]  # negative = front (-Y), positive = back (+Y)

    # --- Neutral landmark cores (head, hands, knees, shins, ankles, feet, pelvis center) ---
    if z > 0.885 or z < 0.055:
        return "body_neutral"
    if ax > m["wrist_x"] + 0.025:
        return "body_neutral"
    if 0.250 <= z <= 0.280 and y < 0.02:
        return "body_neutral"
    if 0.075 <= z <= 0.235 and y < -0.020 and normal.y < -0.35:
        return "body_neutral"
    if 0.455 <= z <= 0.515 and ax < 0.052 and y < 0.015:
        return "body_neutral"

    # --- Arms (shoulder -> wrist) ---
    sh = Vector((m["shoulder_x"], m["torso_y_mid"], m["shoulder_z"]))
    wr = Vector((m["wrist_x"], m["wrist_y"], m["wrist_z"]))
    p_sym = Vector((ax, center.y, center.z))
    arm_t, arm_dist = point_to_segment_t_and_dist(p_sym, sh, wr)

    if ax > m["torso_half_w"] * 0.90 and arm_dist < 0.145 and 0.67 <= z <= 0.88:
        # Deltoid cores (teardrop cap around shoulder joint)
        if 0.03 <= arm_t <= 0.19:
            if normal.y < -0.50:
                return "front_delts"
            if normal.y > 0.50:
                return "rear_delts"
            if abs(normal.y) < 0.28 and normal.z > 0.15:
                return "side_delts"
        # Biceps & Triceps cores
        if 0.28 <= arm_t <= 0.50:
            if normal.y < -0.30 and normal.z > -0.25:
                return "biceps"
            if normal.y > 0.30 or normal.z < -0.45:
                return "triceps"
        # Forearm core
        if 0.63 <= arm_t <= 0.90:
            return "forearms"
        return None

    # --- Neck core ---
    if 0.840 <= z <= 0.870 and ax < 0.058:
        return "neck"

    # --- Traps core (upper shoulder slope + upper back diamond) ---
    if 0.818 <= z <= 0.848 and 0.035 <= ax <= 0.135 and (y > -0.015 or normal.z > 0.45):
        return "traps"

    # --- Front Torso cores (curved pecs, narrow 6-pack abs, lateral obliques) ---
    if y < -0.025 and normal.y < -0.35 and ax <= m["torso_half_w"] * 1.05:
        # Curved pectoral lower border: arches slightly higher at sternum & outer sweep
        pec_bot = 0.715 + 0.018 * ((ax - 0.085) / 0.085) ** 2
        pec_top = 0.805 - 0.015 * (ax / 0.18)
        if pec_bot <= z <= pec_top and 0.018 <= ax <= 0.165:
            return "chest"
        # 6-pack rectus abdominis (tapers slightly narrower near waist)
        abs_half_w = 0.068 + 0.014 * max(0.0, (z - 0.55) / 0.15)
        if 0.555 <= z <= 0.688 and ax <= abs_half_w:
            return "abs"
        # Obliques (flank outside 6-pack)
        if 0.555 <= z <= 0.675 and 0.105 <= ax <= m["torso_half_w"] * 1.02:
            return "obliques"

    # --- Back Torso cores (upper_back, mid_back, V-taper lats, erectors) ---
    if y > 0.025 and normal.y > 0.35 and ax <= m["torso_half_w"] * 1.05:
        # Upper back (rhomboids / upper scapular zone)
        if 0.752 <= z <= 0.798 and 0.020 <= ax <= 0.115:
            return "upper_back"
        # Mid back (central mid-trapezius)
        if 0.668 <= z <= 0.725 and ax <= 0.072:
            return "mid_back"
        # V-taper Lats (wide high up, tapers inward toward lower back)
        lat_inner = 0.080 + 0.035 * max(0.0, (0.76 - z) / 0.14)
        if 0.640 <= z <= 0.770 and ax >= lat_inner:
            return "lats"
        # Erectors (lower back paraspinal columns)
        if 0.558 <= z <= 0.642 and ax <= 0.095:
            return "erectors"
        # Lower lateral waist -> obliques
        if 0.558 <= z <= 0.618 and ax >= 0.125:
            return "obliques"

    # Side torso core (lats upper, obliques lower)
    if abs(normal.x) > 0.65 and ax >= 0.115:
        if 0.665 <= z <= 0.765:
            return "lats"
        if 0.555 <= z <= 0.635:
            return "obliques"

    # --- Pelvis / Hips (glutes, abductors, hip_flexors) ---
    if 0.472 <= z <= 0.538:
        if y > 0.030 and normal.y > 0.45 and ax <= 0.155:
            return "glutes"
        if ax >= m["hip_half_w"] * 0.84 and abs(normal.x) > 0.50:
            return "abductors"
        if y < -0.020 and normal.y < -0.35 and 0.075 <= ax <= 0.135 and 0.495 <= z <= 0.535:
            return "hip_flexors"

    # --- Thighs (curved quad sweep, hamstrings, inner adductors, upper-outer abductors) ---
    if 0.295 <= z <= 0.452:
        leg_dx = ax - m["leg_center_x"]
        # Inner thigh adductors (upper-inner thigh triangle)
        if leg_dx < -0.055 and 0.350 <= z <= 0.448:
            return "adductors"
        # Outer upper hip/thigh abductors (TFL / glute medius)
        if leg_dx > 0.068 and 0.425 <= z <= 0.465:
            return "abductors"
        # Quads (front + outer sweep of thigh, arched teardrop above knee)
        if y < -0.015 and normal.y < -0.25 and leg_dx >= -0.035:
            if z >= 0.305:
                return "quads"
        # Hamstrings (back of thigh)
        if y > 0.025 and normal.y > 0.35 and leg_dx >= -0.035:
            if 0.305 <= z <= 0.445:
                return "hamstrings"

    # --- Calves (back of lower leg, tapered gastrocnemius/soleus) ---
    if 0.095 <= z <= 0.232 and y > 0.018 and normal.y > 0.30:
        return "calves"

    return None


# Exact 8-bit RGB palette matching tools/3d_source/muscle_painter.html
PAINTER_PALETTE_RGB = {
    name: (int(round(c[0] * 255)), int(round(c[1] * 255)), int(round(c[2] * 255)))
    for name, c in DEBUG_COLORS.items()
}


def assign_from_edited_mask(mesh: bpy.types.Mesh) -> list:
    """Map each polygon's UV centroid to the nearest muscle color in muscle_mask_edited.png."""
    img = bpy.data.images.load(str(EDITED_MASK_PATH))
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size[0], img.size[1]
    pixels = list(img.pixels)
    uv_data = mesh.uv_layers.active.data
    palette_items = list(PAINTER_PALETTE_RGB.items())

    labels = []
    for poly in mesh.polygons:
        u_sum = 0.0
        v_sum = 0.0
        cnt = len(poly.loop_indices)
        for li in poly.loop_indices:
            uv = uv_data[li].uv
            u_sum += uv.x
            v_sum += uv.y
        u = max(0.0, min(0.9999, u_sum / cnt))
        v = max(0.0, min(0.9999, v_sum / cnt))
        px = int(u * w)
        py = int(v * h)
        base = (py * w + px) * 4
        r = int(round(pixels[base] * 255))
        g = int(round(pixels[base + 1] * 255))
        b = int(round(pixels[base + 2] * 255))
        best_name = min(
            palette_items,
            key=lambda kv: (r - kv[1][0]) ** 2 + (g - kv[1][1]) ** 2 + (b - kv[1][2]) ** 2,
        )[0]
        labels.append(best_name)

    bpy.data.images.remove(img)
    log(f"Loaded hand-painted 2D muscle mask from {EDITED_MASK_PATH}")
    return labels


def export_uv_seed_mask(mesh: bpy.types.Mesh, labels: list) -> None:
    """Rasterize current polygon muscle labels into a 1024x1024 UV PNG for the browser painter."""
    if not mesh.uv_layers.active:
        return
    size = 1024
    buf = [0.72, 0.74, 0.78, 1.0] * (size * size)
    uv_data = mesh.uv_layers.active.data

    for pidx, poly in enumerate(mesh.polygons):
        col = DEBUG_COLORS.get(labels[pidx], DEBUG_COLORS["body_neutral"])
        uvs = [uv_data[li].uv for li in poly.loop_indices]
        us = [max(0.0, min(0.999, p.x)) * (size - 1) for p in uvs]
        vs = [max(0.0, min(0.999, p.y)) * (size - 1) for p in uvs]
        x0 = max(0, int(min(us)))
        x1 = min(size - 1, int(max(us)) + 1)
        y0 = max(0, int(min(vs)))
        y1 = min(size - 1, int(max(vs)) + 1)
        for py in range(y0, y1 + 1):
            row = py * size
            for px in range(x0, x1 + 1):
                i4 = (row + px) * 4
                buf[i4] = col[0]
                buf[i4 + 1] = col[1]
                buf[i4 + 2] = col[2]
                buf[i4 + 3] = 1.0

    img = bpy.data.images.new("MuscleMaskSeed", width=size, height=size, alpha=True)
    img.pixels.foreach_set(buf)
    img.filepath_raw = str(SEED_MASK_PATH)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    log(f"Exported 1024x1024 starting UV mask for browser painter: {SEED_MASK_PATH}")


def assign_muscle_slots(body: bpy.types.Object, slot_index: dict, m: dict) -> None:
    """
    Assign polygons to the 23 canonical material slots. If `muscle_mask_edited.png`
    exists (from the 2D browser painter), uses it directly; otherwise runs the
    AO-groove & concavity weighted geodesic watershed and exports `muscle_mask_seed.png`.
    """
    mesh = body.data
    n_polys = len(mesh.polygons)

    if EDITED_MASK_PATH.exists() and mesh.uv_layers.active:
        labels = assign_from_edited_mask(mesh)
        counts = {name: 0 for name in MATERIAL_SLOTS}
        for pidx, poly in enumerate(mesh.polygons):
            lab = labels[pidx]
            poly.material_index = slot_index[lab]
            counts[lab] += 1
        log("Polygon count per material slot (from edited 2D mask):")
        for name in MATERIAL_SLOTS:
            log(f"  - {name:14s}: {counts[name]:6d} polys")
        return

    ao_dark = sample_ao_groove_per_polygon(mesh)

    # Build polygon adjacency graph via shared edges
    edge_to_polys = {}
    for pidx, poly in enumerate(mesh.polygons):
        for ek in poly.edge_keys:
            edge_to_polys.setdefault(ek, []).append(pidx)

    adj = [[] for _ in range(n_polys)]
    centers = [p.center.copy() for p in mesh.polygons]
    normals = [p.normal.copy() for p in mesh.polygons]

    for plist in edge_to_polys.values():
        if len(plist) == 2:
            a, b = plist[0], plist[1]
            delta = centers[b] - centers[a]
            dist = max(delta.length, 1e-5)
            dir_ab = delta / dist
            # Positive concavity when normals tilt toward each other (a sculpted valley/groove)
            concavity = max(0.0, dir_ab.dot(normals[a] - normals[b]))
            groove = max(ao_dark[a], ao_dark[b])
            cost = dist * (1.0 + 16.0 * (groove ** 1.4) + 9.0 * concavity)
            adj[a].append((b, cost, groove))
            adj[b].append((a, cost, groove))

    # Seed high-confidence anatomical cores into priority queue
    labels = [None] * n_polys
    best_cost = [float("inf")] * n_polys
    pq = []
    seeded = 0

    for pidx in range(n_polys):
        seed = seed_muscle_core(centers[pidx], normals[pidx], m)
        if seed is not None:
            labels[pidx] = seed
            best_cost[pidx] = 0.0
            heapq.heappush(pq, (0.0, pidx, seed))
            seeded += 1

    log(f"Watershed seeded {seeded}/{n_polys} core polygons; flooding to sculpted grooves...")

    # Multi-source Dijkstra watershed
    while pq:
        cur_cost, u, lab = heapq.heappop(pq)
        if cur_cost > best_cost[u]:
            continue
        for v, step_cost, _ in adj[u]:
            nc = cur_cost + step_cost
            if nc < best_cost[v]:
                best_cost[v] = nc
                labels[v] = lab
                heapq.heappush(pq, (nc, v, lab))

    # Fallback for any disconnected island (e.g. eyeballs)
    for pidx in range(n_polys):
        if labels[pidx] is None:
            labels[pidx] = "body_neutral"

    # 2 passes of edge-preserving majority smoothing to remove 1-poly sawtooth spikes
    for _ in range(2):
        new_labels = list(labels)
        for u in range(n_polys):
            if not adj[u]:
                continue
            votes = {}
            for v, _, groove in adj[u]:
                # Down-weight votes across deep AO creases so smoothing respects real grooves
                w_vote = 0.35 if groove > 0.28 else 1.0
                votes[labels[v]] = votes.get(labels[v], 0.0) + w_vote
            best_lab, best_w = max(votes.items(), key=lambda kv: kv[1])
            cur_w = votes.get(labels[u], 0.0)
            if best_lab != labels[u] and best_w >= 2.2 and best_w > cur_w * 1.4:
                new_labels[u] = best_lab
        labels = new_labels

    # Apply labels to polygon material slots
    counts = {name: 0 for name in MATERIAL_SLOTS}
    for pidx, poly in enumerate(mesh.polygons):
        lab = labels[pidx]
        poly.material_index = slot_index[lab]
        counts[lab] += 1

    log("Polygon count per material slot:")
    empty_slots = []
    for name in MATERIAL_SLOTS:
        c = counts[name]
        log(f"  - {name:14s}: {c:6d} polys")
        if c == 0:
            empty_slots.append(name)
    if empty_slots:
        log(f"WARNING: empty muscle slots detected: {empty_slots}")
    else:
        log("All 23 material slots populated cleanly!")
    export_uv_seed_mask(mesh, labels)


def build_and_bind_armature(body: bpy.types.Object, m: dict) -> bpy.types.Object:
    h = m["h"]
    arm_data = bpy.data.armatures.new("MannequinRigData")
    arm_obj = bpy.data.objects.new("MannequinRig", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)

    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, parent=None, connected=False, roll_axis=None):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent is not None:
            b.parent = parent
            b.use_connect = connected
        if roll_axis is not None:
            b.align_roll(Vector(roll_axis))
        return b

    y0 = m["torso_y_mid"]
    hips = add_bone("hips", (0.0, y0, 0.51 * h), (0.0, y0, 0.59 * h))
    spine = add_bone("spine", (0.0, y0, 0.59 * h), (0.0, y0, 0.70 * h), hips, True)
    chest = add_bone("chest", (0.0, y0, 0.70 * h), (0.0, y0, 0.82 * h), spine, True)
    neck = add_bone("neck", (0.0, y0, 0.82 * h), (0.0, y0, 0.88 * h), chest, True)
    add_bone("head", (0.0, y0, 0.88 * h), (0.0, y0, 0.99 * h), neck, True)

    for side, sgn in (("L", 1.0), ("R", -1.0)):
        clav = add_bone(
            f"shoulder.{side}",
            (sgn * 0.03, y0, 0.80 * h),
            (sgn * m["shoulder_x"], y0, m["shoulder_z"]),
            chest,
            False,
            roll_axis=(0.0, 0.0, 1.0),
        )
        uarm = add_bone(
            f"upper_arm.{side}",
            clav.tail,
            (sgn * m["elbow_x"], m["elbow_y"], m["elbow_z"]),
            clav,
            True,
            roll_axis=(0.0, 0.0, 1.0),
        )
        farm = add_bone(
            f"forearm.{side}",
            uarm.tail,
            (sgn * m["wrist_x"], m["wrist_y"], m["wrist_z"]),
            uarm,
            True,
            roll_axis=(0.0, 0.0, 1.0),
        )
        hand_dir = (Vector(farm.tail) - Vector(farm.head)).normalized()
        add_bone(
            f"hand.{side}",
            farm.tail,
            Vector(farm.tail) + hand_dir * 0.11,
            farm,
            True,
            roll_axis=(0.0, 0.0, 1.0),
        )

        thigh = add_bone(
            f"thigh.{side}",
            (sgn * m["leg_center_x"], y0, 0.50 * h),
            (sgn * m["leg_center_x"], y0 - 0.01, 0.27 * h),
            hips,
            False,
        )
        shin = add_bone(
            f"shin.{side}",
            thigh.tail,
            (sgn * m["ankle_center_x"], y0 + 0.01, 0.055 * h),
            thigh,
            True,
        )
        add_bone(
            f"foot.{side}",
            shin.tail,
            (sgn * m["ankle_center_x"], y0 - 0.11, 0.02 * h),
            shin,
            True,
        )

    bpy.ops.object.mode_set(mode="OBJECT")

    # Parent mesh to armature with automatic heat-map weights
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")

    # Verify zero unweighted vertices (fallback to nearest bone if heat-map missed any)
    bone_centers = []
    for b in arm_data.bones:
        mid = 0.5 * (b.head_local + b.tail_local)
        vg = body.vertex_groups.get(b.name)
        if vg is None:
            vg = body.vertex_groups.new(name=b.name)
        bone_centers.append((mid, vg))

    fixed = 0
    for v in body.data.vertices:
        if not v.groups:
            nearest_vg = min(bone_centers, key=lambda pair: (v.co - pair[0]).length)[1]
            nearest_vg.add([v.index], 1.0, "REPLACE")
            fixed += 1

    # Smooth & normalize weights so shoulders, hips, and knees deform cleanly
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=3)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    bpy.ops.object.mode_set(mode="OBJECT")

    log(f"Bound {len(arm_data.bones)} bones via ARMATURE_AUTO + 3x smooth (fixed {fixed} orphan verts).")
    return arm_obj


def create_starter_animations(arm_obj: bpy.types.Object) -> None:
    """Author 3 clean looping NLA actions (`idle`, `squat`, `overhead_press`) for GPU playback."""
    arm_obj.animation_data_create()

    def build_action(name: str, frames: dict):
        action = bpy.data.actions.new(name=name)
        arm_obj.animation_data.action = action
        bpy.context.view_layer.objects.active = arm_obj
        bpy.ops.object.mode_set(mode="POSE")

        # Reset pose
        for pb in arm_obj.pose.bones:
            pb.rotation_mode = "XYZ"
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_euler = (0.0, 0.0, 0.0)

        for frame_num, bone_poses in frames.items():
            bpy.context.scene.frame_set(frame_num)
            for pb in arm_obj.pose.bones:
                pb.location = (0.0, 0.0, 0.0)
                pb.rotation_euler = (0.0, 0.0, 0.0)
            for bname, vals in bone_poses.items():
                pb = arm_obj.pose.bones.get(bname)
                if pb is None:
                    continue
                if "loc" in vals:
                    pb.location = vals["loc"]
                    pb.keyframe_insert(data_path="location", frame=frame_num)
                if "rot" in vals:
                    rx, ry, rz = vals["rot"]
                    pb.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
                    pb.keyframe_insert(data_path="rotation_euler", frame=frame_num)
            # Also keyframe neutral bones at start/end so clips loop cleanly
            for bname in {bn for fp in frames.values() for bn in fp.keys()}:
                pb = arm_obj.pose.bones.get(bname)
                if pb and bname not in bone_poses:
                    pb.keyframe_insert(data_path="rotation_euler", frame=frame_num)
                    pb.keyframe_insert(data_path="location", frame=frame_num)

        bpy.ops.object.mode_set(mode="OBJECT")
        track = arm_obj.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, int(min(frames.keys())), action)
        arm_obj.animation_data.action = None

    # 1. Idle (subtle breathing)
    build_action(
        "idle",
        {
            1: {"chest": {"rot": (0, 0, 0)}},
            30: {"chest": {"rot": (-2.5, 0, 0)}, "shoulder.L": {"rot": (0, 0, 2)}, "shoulder.R": {"rot": (0, 0, -2)}},
            60: {"chest": {"rot": (0, 0, 0)}},
        },
    )

    # 2. Squat (arms start at sides -> extend straight forward symmetrically at bottom)
    build_action(
        "squat",
        {
            1: {
                "hips": {"loc": (0, 0, 0)},
                "spine": {"rot": (0, 0, 0)},
                "upper_arm.L": {"rot": (-68, 0, 0)},
                "upper_arm.R": {"rot": (-68, 0, 0)},
            },
            30: {
                "hips": {"loc": (0, 0.08, -0.34)},
                "spine": {"rot": (20, 0, 0)},
                "thigh.L": {"rot": (-86, 0, 8)},
                "thigh.R": {"rot": (-86, 0, -8)},
                "shin.L": {"rot": (90, 0, 0)},
                "shin.R": {"rot": (90, 0, 0)},
                "foot.L": {"rot": (-10, 0, 0)},
                "foot.R": {"rot": (-10, 0, 0)},
                "upper_arm.L": {"rot": (-12, 0, -78)},
                "upper_arm.R": {"rot": (-12, 0, 78)},
            },
            60: {
                "hips": {"loc": (0, 0, 0)},
                "spine": {"rot": (0, 0, 0)},
                "upper_arm.L": {"rot": (-68, 0, 0)},
                "upper_arm.R": {"rot": (-68, 0, 0)},
            },
        },
    )

    # 3. Overhead Press (rack position -> press straight overhead symmetrically)
    build_action(
        "overhead_press",
        {
            1: {
                "upper_arm.L": {"rot": (-10, 0, -15)},
                "upper_arm.R": {"rot": (-10, 0, 15)},
                "forearm.L": {"rot": (90, 0, 0)},
                "forearm.R": {"rot": (90, 0, 0)},
            },
            30: {
                "upper_arm.L": {"rot": (72, 0, -8)},
                "upper_arm.R": {"rot": (72, 0, 8)},
                "forearm.L": {"rot": (6, 0, 0)},
                "forearm.R": {"rot": (6, 0, 0)},
            },
            60: {
                "upper_arm.L": {"rot": (-10, 0, -15)},
                "upper_arm.R": {"rot": (-10, 0, 15)},
                "forearm.L": {"rot": (90, 0, 0)},
                "forearm.R": {"rot": (90, 0, 0)},
            },
        },
    )
    # Reset pose bones to neutral rest pose before exporting & rendering
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.scene.frame_set(1)
    log("Authored 3 NLA actions: idle, squat, overhead_press (reset to rest pose).")


def export_glb() -> None:
    OUT_GLB_PATH.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB_PATH),
        export_format="GLB",
        use_selection=False,
        export_apply=False,
        export_yup=True,
        export_materials="EXPORT",
        export_skins=True,
        export_animations=True,
        export_nla_strips=True,
    )
    size_mb = OUT_GLB_PATH.stat().st_size / (1024 * 1024)
    log(f"Exported mobile GLB: {OUT_GLB_PATH} ({size_mb:.2f} MB)")


def render_verification_previews(body: bpy.types.Object, arm_obj: bpy.types.Object) -> None:
    """Render front & back color-coded muscle-map PNGs (without altering exported GLB)."""
    scene = bpy.context.scene
    # Pick best fast engine available in this Blender version
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = eng
            break
        except Exception:
            continue
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 16

    scene.render.resolution_x = 768
    scene.render.resolution_y = 1024
    scene.render.film_transparent = False

    # Neutral dark slate studio background
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.08, 0.09, 0.11, 1.0)
        bg.inputs["Strength"].default_value = 0.8

    # Temporary color-coding of the 23 materials
    for mat in body.data.materials:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf and mat.name in DEBUG_COLORS:
            bsdf.inputs["Base Color"].default_value = DEBUG_COLORS[mat.name]

    # Add studio lights + camera
    def add_light(name, loc, energy):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = 2.0
        lobj = bpy.data.objects.new(name, ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.location = loc
        direction = Vector((0.0, 0.0, 0.95)) - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lobj

    add_light("KeyFront", (2.2, -3.0, 2.2), 260)
    add_light("KeyBack", (-2.2, 3.0, 2.2), 260)
    add_light("RimTop", (0.0, 0.0, 3.2), 120)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    def shoot(loc, out_path):
        cam_obj.location = loc
        direction = Vector((0.0, 0.0, 0.92)) - Vector(loc)
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(out_path)
        bpy.ops.render.render(write_still=True)
        log(f"Rendered preview: {out_path}")

    # Mute NLA tracks AND explicitly clear pose bone transforms for true T-pose front/back renders
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = True
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()
    shoot((0.0, -3.4, 0.95), PREVIEW_FRONT_PATH)
    shoot((0.0, 3.4, 0.95), PREVIEW_BACK_PATH)

    # Render an animated squat preview with quads (primary red) + glutes/hamstrings (secondary amber)
    for mat in body.data.materials:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if not bsdf:
            continue
        if mat.name == "quads":
            bsdf.inputs["Base Color"].default_value = (0.94, 0.22, 0.20, 1.0)
        elif mat.name in ("glutes", "hamstrings"):
            bsdf.inputs["Base Color"].default_value = (0.95, 0.62, 0.16, 1.0)
        else:
            bsdf.inputs["Base Color"].default_value = NEUTRAL_BASE_COLOR
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = (tr.name != "squat")
    bpy.context.scene.frame_set(30)
    shoot((2.1, -2.5, 0.85), SRC_DIR / "preview_squat.png")

    # Restore neutral colors and unmute NLA before saving .blend
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = False
    bpy.context.scene.frame_set(1)
    for mat in body.data.materials:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = NEUTRAL_BASE_COLOR


def main() -> None:
    clear_scene()
    body = import_and_clean_fbx()
    metrics = measure_anatomy(body)
    normal_img = load_downscaled_normal_map()
    slot_index = create_materials(body, normal_img)
    assign_muscle_slots(body, slot_index, metrics)
    arm_obj = build_and_bind_armature(body, metrics)
    create_starter_animations(arm_obj)
    export_glb()
    render_verification_previews(body, arm_obj)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND_PATH))
    log(f"Saved editable Blender file: {OUT_BLEND_PATH}")
    log("DONE!")


if __name__ == "__main__":
    main()

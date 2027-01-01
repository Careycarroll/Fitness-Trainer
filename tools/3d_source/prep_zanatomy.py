#!/usr/bin/env python3
"""
Headless Z-Anatomy -> Fitness-Trainer Mobile Mannequin Pipeline (Issue #296).

Reads `tools/3d_source/z_anatomy/Z-Anatomy/Startup.blend`, strips all unneeded
anatomical systems (organs, vessels, nerves, lymph, bursae, insertions, facial
muscles, skull/teeth), maps the remaining superficial muscles directly by exact
anatomical name into our 22 canonical muscle material slots, swaps in a clean
smooth featureless mannequin head from CharacterZone, decimates to mobile-ready
polycount (~45k-60k tris), builds a medically-aligned 19-bone humanoid rig from
the real skeletal joint pivots, authors 3 starter animations (`idle`, `squat`,
`overhead_press`), exports `flutter_app/assets/models/mannequin.glb`, and renders
front/back/squat verification previews.
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))
from exercise_pose_lib import create_library_animations
REPO_ROOT = SCRIPT_DIR.parent.parent
ZA_DIR = SCRIPT_DIR / "z_anatomy"
CZ_FBX_PATH = SCRIPT_DIR / "characterzone" / "source" / "Body builder.fbx"
OUT_GLB_PATH = REPO_ROOT / "flutter_app" / "assets" / "models" / "mannequin.glb"
OUT_BLEND_PATH = ZA_DIR / "mannequin_zanatomy.blend"
PREVIEW_FRONT_PATH = ZA_DIR / "preview_front.png"
PREVIEW_BACK_PATH = ZA_DIR / "preview_back.png"
PREVIEW_SQUAT_PATH = ZA_DIR / "preview_squat.png"

TARGET_HEIGHT_M = 1.78
HEAD_SOURCE = "zanatomy"  # "zanatomy" (native Z-Anatomy head), "characterzone", or "none"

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

# Distinct debug colors for verification PNG renders (exported GLB uses clean neutral gray)
DEBUG_COLORS = {
    "body_neutral": (0.58, 0.61, 0.66, 1.0),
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

NEUTRAL_MUSCLE_COLOR = (0.76, 0.78, 0.82, 1.0)
NEUTRAL_CORE_COLOR = (0.56, 0.59, 0.64, 1.0)


def log(msg: str) -> None:
    print(f"[prep_zanatomy] {msg}", flush=True)


# ---------------------------------------------------------------------------
# Exact Anatomical Name -> Canonical Muscle Slot Mapping
# ---------------------------------------------------------------------------
# Order matters: more specific substrings come first.
MUSCLE_RULES = [
    # Chest
    ("pectoralis major", "chest"),
    ("pectoralis minor", "chest"),
    # Abs
    ("rectus abdominis", "abs"),
    ("pyramidalis muscle", "abs"),
    # Obliques (+ serratus anterior for clean athletic flank)
    ("external abdominal oblique", "obliques"),
    ("internal abdominal oblique", "obliques"),
    ("serratus anterior", "obliques"),
    # Delts (3 distinct heads!)
    ("clavicular part of deltoid", "front_delts"),
    ("acromial part of deltoid", "side_delts"),
    ("scapular spinal part of deltoid", "rear_delts"),
    # Biceps
    ("biceps brachii", "biceps"),
    ("brachialis muscle", "biceps"),
    ("coracobrachialis", "biceps"),
    # Triceps
    ("triceps brachii", "triceps"),
    ("anconeus muscle", "triceps"),
    # Forearms
    ("brachioradialis", "forearms"),
    ("pronator teres", "forearms"),
    ("flexor carpi", "forearms"),
    ("palmaris longus", "forearms"),
    ("flexor digitorum superficialis", "forearms"),
    ("flexor digitorum profundus", "forearms"),
    ("flexor pollicis longus", "forearms"),
    ("extensor carpi", "forearms"),
    ("extensor digitorum", "forearms"),
    ("extensor digiti minimi", "forearms"),
    ("extensor pollicis", "forearms"),
    ("abductor pollicis longus", "forearms"),
    ("extensor indicis", "forearms"),
    ("supinator", "forearms"),
    # Traps (upper & transverse)
    ("descending part of trapezius", "traps"),
    ("transverse part of trapezius", "traps"),
    # Mid back (lower/ascending trapezius)
    ("ascending part of trapezius", "mid_back"),
    # Upper back (rhomboids & rotator cuff / teres)
    ("rhomboid major", "upper_back"),
    ("rhomboid minor", "upper_back"),
    ("infraspinatus", "upper_back"),
    ("supraspinatus", "upper_back"),
    ("teres minor", "upper_back"),
    ("teres major", "upper_back"),
    ("levator scapulae", "upper_back"),
    # Lats
    ("latissimus dorsi", "lats"),
    # Erectors (lower/mid paraspinal columns)
    ("iliocostalis lumborum", "erectors"),
    ("iliocostalis thoracis", "erectors"),
    ("longissimus thoracis", "erectors"),
    ("spinalis thoracis", "erectors"),
    ("quadratus lumborum", "erectors"),
    # Neck
    ("sternocleidomastoid", "neck"),
    ("splenius capitis", "neck"),
    ("splenius colli", "neck"),
    ("scalenus ", "neck"),
    # Glutes
    ("gluteus maximus", "glutes"),
    # Abductors (glute med/min + TFL)
    ("gluteus medius", "abductors"),
    ("gluteus minimus", "abductors"),
    ("tensor fasciae latae", "abductors"),
    # Hip flexors
    ("iliacus muscle", "hip_flexors"),
    ("psoas major", "hip_flexors"),
    ("sartorius muscle", "hip_flexors"),
    ("pectineus muscle", "hip_flexors"),
    # Quads
    ("rectus femoris", "quads"),
    ("vastus lateralis", "quads"),
    ("vastus medialis", "quads"),
    ("vastus intermedius", "quads"),
    # Hamstrings
    ("biceps femoris", "hamstrings"),
    ("semitendinosus", "hamstrings"),
    ("semimembranosus", "hamstrings"),
    # Adductors
    ("adductor magnus", "adductors"),
    ("adductor longus", "adductors"),
    ("adductor brevis", "adductors"),
    ("adductor minimus", "adductors"),
    ("gracilis muscle", "adductors"),
    # Calves
    ("gastrocnemius", "calves"),
    ("soleus muscle", "calves"),
    ("plantaris muscle", "calves"),
]

# Structural tendons, shin muscles, and hand/foot muscles kept in `body_neutral`
# so extremities and joints look solid without lighting up as primary muscle groups.
NEUTRAL_MUSCULAR_KEEP = (
    "linea alba",
    "iliotibial tract",
    "posterior layer of thoracolumbar fascia",
    "calcaneal tendon",
    "patellar retinaculum",
    "inguinal ligament",
    "tibialis anterior",
    "fibularis longus",
    "fibularis brevis",
    "fibularis tertius",
    "extensor hallucis longus",
    "extensor digitorum longus",
    "retinaculum of ankle",
    "palmar aponeurosis",
    "plantar aponeurosis",
    "of hand",
    "pollicis brevis",
    "adductor pollicis",
    "opponens pollicis",
    "of foot",
    "hallucis",
    "digitorum brevis",
    "quadratus plantae",
)

# Bones to EXCLUDE from the lightweight neutral inner skeleton (head/skull/teeth/larynx/ears)
SKULL_AND_HEAD_BONE_EXCLUDE = (
    "parietal",
    "frontal",
    "occipital",
    "temporal",
    "sphenoid",
    "ethmoid",
    "nasal",
    "lacrimal",
    "maxilla",
    "palatine",
    "zygomatic",
    "vomer",
    "concha",
    "mandible",
    "hyoid",
    "malleus",
    "incus",
    "stapes",
    "incisor",
    "canine",
    "premolar",
    "molar",
    "tooth",
    "teeth",
    "thyroid cartilage",
    "cricoid",
    "arytenoid",
    "corniculate",
    "alar cartilage",
    "septal cartilage",
    "auricular",
    "epiglott",
    "sinus",
    "coccyx",
)


def classify_muscle_object(name: str):
    """Return canonical slot name for a mesh in `4: Muscular system`, or None to discard."""
    nl = name.lower()
    # Skip Z-Anatomy label/group placeholder objects (.j, .g, .i) and bursae/sheaths
    if nl.endswith((".j", ".g", ".i")):
        return None
    if "bursa" in nl or "sheath" in nl or "septum" in nl:
        return None
    # Check neutral muscular structures first for things like "extensor digitorum longus" (foot/shin)
    # vs "extensor digitorum" (forearm)
    for kw in NEUTRAL_MUSCULAR_KEEP:
        if kw in nl:
            return "body_neutral"
    for kw, slot in MUSCLE_RULES:
        if kw in nl:
            return slot
    return None


def keep_skeleton_object(name: str) -> bool:
    """Return True if a mesh in `1: Skeletal system` should be kept as neutral inner core."""
    nl = name.lower()
    if nl.endswith((".j", ".g", ".i")):
        return False
    for bad in SKULL_AND_HEAD_BONE_EXCLUDE:
        if bad in nl:
            return False
    return True


def world_bbox_of_objects(objs):
    xs, ys, zs = [], [], []
    for o in objs:
        for corner in o.bound_box:
            p = o.matrix_world @ Vector(corner)
            xs.append(p.x)
            ys.append(p.y)
            zs.append(p.z)
    return Vector((min(xs), min(ys), min(zs))), Vector((max(xs), max(ys), max(zs)))


def obj_world_bounds(obj):
    pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    return (
        Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))),
        Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts))),
    )


def build_clean_mannequin_head(neck_top: Vector, target_head_height: float, skull_bounds=None) -> bpy.types.Object:
    """
    Build a smooth, featureless athletic mannequin head in `body_neutral`.
    Extracts the clean sculpted head from CharacterZone's FBX if available;
    otherwise creates a smooth sculpted ellipsoid head.
    """
    if CZ_FBX_PATH.exists():
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=str(CZ_FBX_PATH))
        added = [o for o in bpy.data.objects if o not in before]
        meshes = [o for o in added if o.type == "MESH"]
        for o in added:
            if o.type != "MESH":
                bpy.data.objects.remove(o, do_unlink=True)
        meshes.sort(key=lambda o: len(o.data.polygons), reverse=True)
        cz_body = meshes[0]
        for extra in meshes[1:]:
            bpy.data.objects.remove(extra, do_unlink=True)

        # Normalize CZ body upright facing -Y
        bpy.ops.object.select_all(action="DESELECT")
        cz_body.select_set(True)
        bpy.context.view_layer.objects.active = cz_body
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

        bmin, bmax = obj_world_bounds(cz_body)
        dims = bmax - bmin
        if dims.y > dims.z * 1.2:
            cz_body.rotation_euler = Euler((math.radians(90.0), 0.0, 0.0), "XYZ")
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
        elif dims.x > dims.z * 1.2:
            cz_body.rotation_euler = Euler((0.0, math.radians(-90.0), 0.0), "XYZ")
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

        # Ensure facing -Y (check toes vs ankles)
        bmin, bmax = obj_world_bounds(cz_body)
        h_cz = bmax.z - bmin.z
        foot_ys = [v.co.y for v in cz_body.data.vertices if v.co.z <= bmin.z + 0.05 * h_cz]
        ankle_ys = [
            v.co.y for v in cz_body.data.vertices
            if bmin.z + 0.06 * h_cz < v.co.z <= bmin.z + 0.11 * h_cz
        ]
        if foot_ys and ankle_ys:
            ay = sum(ankle_ys) / len(ankle_ys)
            if (max(foot_ys) - ay) > (ay - min(foot_ys)):
                cz_body.rotation_euler = Euler((0.0, 0.0, math.radians(180.0)), "XYZ")
                bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

        # Slice cleanly at upper-mid neck (z >= 0.856 * h) and taper the bottom edge
        # smoothly inward into the neck so there is zero horizontal rim or pasted-on seam!
        bmin, bmax = obj_world_bounds(cz_body)
        cut_z = bmin.z + 0.856 * (bmax.z - bmin.z)
        bm = bmesh.new()
        bm.from_mesh(cz_body.data)
        to_del = [v for v in bm.verts if v.co.z < cut_z]
        bmesh.ops.delete(bm, geom=to_del, context="VERTS")

        # Smooth face features into a sleek, cohesive featureless athletic mannequin head
        for _ in range(8):
            bmesh.ops.smooth_vert(bm, verts=bm.verts[:], factor=0.55, use_axis_x=True, use_axis_y=True, use_axis_z=True)

        # Funnel-taper the bottom 18% of the head/neck smoothly inward toward the neck axis
        # so it seats seamlessly inside Z-Anatomy's sternocleidomastoid & upper traps
        zs = [v.co.z for v in bm.verts]
        z_lo, z_hi = min(zs), max(zs)
        taper_band = 0.18 * (z_hi - z_lo)
        cx_loc = 0.5 * (min(v.co.x for v in bm.verts) + max(v.co.x for v in bm.verts))
        cy_loc = 0.5 * (min(v.co.y for v in bm.verts) + max(v.co.y for v in bm.verts))
        for v in bm.verts:
            dz = v.co.z - z_lo
            if dz < taper_band:
                t = dz / max(taper_band, 1e-6)  # 0 at bottom rim -> 1 above band
                # Smoothstep radial tuck toward neck core (0.65 at very bottom -> 1.0 above)
                s = 0.65 + 0.35 * (t * t * (3.0 - 2.0 * t))
                v.co.x = cx_loc + (v.co.x - cx_loc) * s
                v.co.y = cy_loc + (v.co.y - cy_loc) * s

        # Close neck bottom hole cleanly
        boundary_edges = [e for e in bm.edges if e.is_boundary]
        if boundary_edges:
            bmesh.ops.holes_fill(bm, edges=boundary_edges, sides=0)
        bm.to_mesh(cz_body.data)
        bm.free()

        # Decimate head lightly so it stays compact
        mod = cz_body.modifiers.new(name="DecimateHead", type="DECIMATE")
        mod.ratio = 0.35
        bpy.ops.object.modifier_apply(modifier=mod.name)

        # Scale & align head 1-to-1 against Z-Anatomy's real skull bounding box (+1cm soft tissue)
        bmin, bmax = obj_world_bounds(cz_body)
        cur_dims = bmax - bmin
        if skull_bounds is not None:
            smin, smax = skull_bounds
            sdims = smax - smin
            # Match skull height (+1.4cm scalp/chin tissue) and skull width (+1.6cm ears/skin)
            target_h = sdims.z + 0.014
            target_w = sdims.x + 0.016
            sc = 0.5 * (target_h / max(cur_dims.z, 1e-5) + target_w / max(cur_dims.x, 1e-5))
            cz_body.scale = (sc, sc, sc)
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

            bmin, bmax = obj_world_bounds(cz_body)
            cx = 0.5 * (bmin.x + bmax.x)
            cy = 0.5 * (bmin.y + bmax.y)
            scx = 0.5 * (smin.x + smax.x)
            scy = 0.5 * (smin.y + smax.y)
            # Align crown right over Z-Anatomy's skull crown (+0.8cm scalp)
            cz_body.location = (scx - cx, scy - cy, (smax.z + 0.008) - bmax.z)
            log(f"Matched mannequin head to Z-Anatomy skull: skull={sdims.x:.3f}x{sdims.y:.3f}x{sdims.z:.3f}m -> head_h={(bmax.z - bmin.z):.3f}m")
        else:
            sc = 0.195 / max(cur_dims.z, 1e-5)
            cz_body.scale = (sc, sc, sc)
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
            bmin, bmax = obj_world_bounds(cz_body)
            cx = 0.5 * (bmin.x + bmax.x)
            cy = 0.5 * (bmin.y + bmax.y)
            cz_body.location = (neck_top.x - cx, neck_top.y - cy - 0.004, neck_top.z - bmin.z - 0.095)
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

        # Add a slim inner throat/neck core tucked cleanly inside the sternocleidomastoid muscles
        hmin, hmax = obj_world_bounds(cz_body)
        neck_z_bot = neck_top.z - 0.155
        neck_z_top = hmin.z + 0.035
        neck_h = max(neck_z_top - neck_z_bot, 0.05)
        bpy.ops.mesh.primitive_cone_add(
            vertices=24,
            radius1=0.042,
            radius2=0.036,
            depth=neck_h,
            location=(neck_top.x, neck_top.y + 0.006, 0.5 * (neck_z_bot + neck_z_top)),
        )
        throat = bpy.context.active_object
        bpy.ops.object.select_all(action="DESELECT")
        cz_body.select_set(True)
        throat.select_set(True)
        bpy.context.view_layer.objects.active = cz_body
        bpy.ops.object.join()
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
        cz_body.name = "MannequinHead"
        log(f"Built clean sculpted mannequin head from CharacterZone ({len(cz_body.data.polygons)} polys).")
        return cz_body

    # Fallback: smooth geometric mannequin head
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.095, location=(neck_top.x, neck_top.y, neck_top.z + 0.10))
    head = bpy.context.active_object
    head.scale = (0.85, 1.0, 1.22)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    head.name = "MannequinHead"
    return head


def build_headless_neck_cap(neck_top: Vector) -> bpy.types.Object:
    """
    Build a smooth, rounded neutral neck core/cap tucked cleanly inside
    the sternocleidomastoid and splenius muscles for a sleek headless mannequin.
    """
    z_bot = neck_top.z - 0.145
    z_top = neck_top.z - 0.025
    depth = max(z_top - z_bot, 0.06)
    cx = neck_top.x
    cy = neck_top.y + 0.008

    bpy.ops.mesh.primitive_cone_add(
        vertices=28,
        radius1=0.043,
        radius2=0.036,
        depth=depth,
        location=(cx, cy, 0.5 * (z_bot + z_top)),
    )
    shaft = bpy.context.active_object

    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=28,
        ring_count=14,
        radius=0.036,
        location=(cx, cy, z_top),
    )
    dome = bpy.context.active_object
    dome.scale = (1.0, 1.0, 0.42)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    bpy.ops.object.select_all(action="DESELECT")
    shaft.select_set(True)
    dome.select_set(True)
    bpy.context.view_layer.objects.active = shaft
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    shaft.name = "MannequinNeckCap"
    log(f"Built clean headless neck cap ({len(shaft.data.polygons)} polys).")
    return shaft


def decimate_object(obj: bpy.types.Object, ratio: float, min_polys: int = 80) -> None:
    if len(obj.data.polygons) <= min_polys or ratio >= 0.99:
        return
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    mod = obj.modifiers.new(name="Decimate", type="DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = max(ratio, min_polys / max(len(obj.data.polygons), 1))
    try:
        bpy.ops.object.modifier_apply(modifier=mod.name)
    except Exception:
        obj.modifiers.remove(mod)


def create_materials(body: bpy.types.Object) -> dict:
    body.data.materials.clear()
    slot_index = {}
    for idx, name in enumerate(MATERIAL_SLOTS):
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (
            NEUTRAL_CORE_COLOR if name == "body_neutral" else NEUTRAL_MUSCLE_COLOR
        )
        bsdf.inputs["Roughness"].default_value = 0.72 if name != "body_neutral" else 0.80
        bsdf.inputs["Metallic"].default_value = 0.0
        body.data.materials.append(mat)
        slot_index[name] = idx
    return slot_index


def point_to_segment_dist(p: Vector, a: Vector, b: Vector) -> float:
    ab = b - a
    denom = ab.length_squared
    if denom < 1e-8:
        return (p - a).length
    t = max(0.0, min(1.0, (p - a).dot(ab) / denom))
    return (p - (a + ab * t)).length


def build_and_bind_armature(body: bpy.types.Object, joints: dict) -> bpy.types.Object:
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
        if (b.tail - b.head).length < 1e-4:
            b.tail = b.head + Vector((0, 0, 0.05))
        if parent is not None:
            b.parent = parent
            b.use_connect = connected
        if roll_axis is not None:
            b.align_roll(Vector(roll_axis))
        return b

    hips = add_bone("hips", joints["hips"], joints["spine"])
    spine = add_bone("spine", joints["spine"], joints["chest"], hips, True)
    chest = add_bone("chest", joints["chest"], joints["neck"], spine, True)
    neck = add_bone("neck", joints["neck"], joints["head_base"], chest, True)
    add_bone("head", joints["head_base"], joints["head_top"], neck, True)

    for side in ("L", "R"):
        sh = joints[f"shoulder.{side}"]
        el = joints[f"elbow.{side}"]
        wr = joints[f"wrist.{side}"]
        ha = joints[f"hand.{side}"]
        hi = joints[f"hip.{side}"]
        kn = joints[f"knee.{side}"]
        an = joints[f"ankle.{side}"]
        fo = joints[f"foot.{side}"]

        knu = joints[f"knuckle.{side}"]
        fmid = joints[f"fingers_mid.{side}"]
        ftip = joints[f"fingers_tip.{side}"]
        tbase = joints[f"thumb_base.{side}"]
        tmid = joints[f"thumb_mid.{side}"]
        ttip = joints[f"thumb_tip.{side}"]

        clav_head = Vector((0.03 * (1.0 if side == "L" else -1.0), joints["chest"].y, joints["chest"].z + 0.02))
        clav = add_bone(f"shoulder.{side}", clav_head, sh, chest, False, roll_axis=(0.0, 1.0, 0.0))
        uarm = add_bone(f"upper_arm.{side}", sh, el, clav, True, roll_axis=(0.0, 1.0, 0.0))
        farm = add_bone(f"forearm.{side}", el, wr, uarm, True, roll_axis=(0.0, 1.0, 0.0))
        hand_b = add_bone(f"hand.{side}", wr, knu, farm, True, roll_axis=(0.0, 1.0, 0.0))
        fing_b = add_bone(f"fingers.{side}", knu, fmid, hand_b, True, roll_axis=(0.0, 1.0, 0.0))
        add_bone(f"fingers_tip.{side}", fmid, ftip, fing_b, True, roll_axis=(0.0, 1.0, 0.0))
        thumb_b = add_bone(f"thumb.{side}", tbase, tmid, hand_b, False, roll_axis=(0.0, 1.0, 0.0))
        add_bone(f"thumb_tip.{side}", tmid, ttip, thumb_b, True, roll_axis=(0.0, 1.0, 0.0))

        thigh = add_bone(f"thigh.{side}", hi, kn, hips, False)
        shin = add_bone(f"shin.{side}", kn, an, thigh, True)
        add_bone(f"foot.{side}", an, fo, shin, True)

    # Unweighted world-aligned socket bones for held props:
    # - `prop_bar`: two-handed bars (barbell, EZ bar, weight plate)
    # - `prop_kb.L` / `prop_kb.R`: eccentric single-hand props (kettlebells) with
    #   live gravity-hang vs. dorsal-forearm rack orientation & zero forearm clipping
    add_bone("prop_bar", Vector((0.0, 0.0, 1.00)), Vector((0.0, 0.0, 1.20)))
    add_bone("prop_kb.L", Vector((0.25, 0.0, 1.00)), Vector((0.25, 0.0, 1.20)))
    add_bone("prop_kb.R", Vector((-0.25, 0.0, 1.00)), Vector((-0.25, 0.0, 1.20)))
    add_bone("prop_cable.L", Vector((0.0, 0.0, 1.00)), Vector((0.0, 0.0, 1.20)))
    add_bone("prop_cable.R", Vector((0.0, 0.0, 1.00)), Vector((0.0, 0.0, 1.20)))
    add_bone("prop_cable2.L", Vector((0.0, 0.0, 1.00)), Vector((0.0, 0.0, 1.20)))
    add_bone("prop_cable2.R", Vector((0.0, 0.0, 1.00)), Vector((0.0, 0.0, 1.20)))

    bpy.ops.object.mode_set(mode="OBJECT")

    # Parent with Armature modifier + smooth capsule-distance weights
    # (far more reliable than bone heat on multi-shell anatomical meshes!)
    body.parent = arm_obj
    mod = body.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj

    # Read pre-join anatomical region tags (__reg_HEAD, __reg_ARM, __reg_SHOULDER,
    # __reg_LEG, __reg_HIP_FLEX, __reg_TORSO, __reg_TORSO_ARM) so arm bones NEVER
    # pull thigh/IT-band vertices and leg bones NEVER pull hand/forearm vertices!
    region_vgs = {}
    for vg in list(body.vertex_groups):
        if vg.name.startswith("__reg_"):
            region_vgs[vg.index] = vg.name[len("__reg_"):]

    vert_region = {}
    for v in body.data.vertices:
        for g in v.groups:
            if g.group in region_vgs:
                vert_region[v.index] = region_vgs[g.group]
                break

    # Remove temporary region tag groups before adding bone vertex groups
    for vg in [g for g in list(body.vertex_groups) if g.name.startswith("__reg_")]:
        body.vertex_groups.remove(vg)

    ALLOWED_BONES = {
        "HEAD": {"head", "neck"},
        "ARM": {
            "shoulder.L", "shoulder.R", "upper_arm.L", "upper_arm.R",
            "forearm.L", "forearm.R", "hand.L", "hand.R",
            "fingers.L", "fingers.R", "fingers_tip.L", "fingers_tip.R",
            "thumb.L", "thumb.R", "thumb_tip.L", "thumb_tip.R",
        },
        "SHOULDER": {"chest", "shoulder.L", "shoulder.R", "upper_arm.L", "upper_arm.R"},
        "GLUTE": {"hips", "thigh.L", "thigh.R"},
        "LEG": {"hips", "thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R"},
        "HIP_FLEX": {"hips", "spine", "thigh.L", "thigh.R", "shin.L", "shin.R"},
        "TORSO": {"hips", "spine", "chest", "neck", "shoulder.L", "shoulder.R"},
        "TORSO_ARM": {"hips", "spine", "chest", "neck", "shoulder.L", "shoulder.R", "upper_arm.L", "upper_arm.R"},
    }

    hip_z = 0.5 * (joints["hip.L"].z + joints["hip.R"].z)
    knee_z = 0.5 * (joints["knee.L"].z + joints["knee.R"].z)
    shoulder_z = 0.5 * (joints["shoulder.L"].z + joints["shoulder.R"].z)
    shoulder_x = 0.5 * (abs(joints["shoulder.L"].x) + abs(joints["shoulder.R"].x))
    wrist_z = 0.5 * (joints["wrist.L"].z + joints["wrist.R"].z)
    knuckle_z = 0.5 * (joints["knuckle.L"].z + joints["knuckle.R"].z)
    knuckle_x = 0.5 * (abs(joints["knuckle.L"].x) + abs(joints["knuckle.R"].x))
    bone_segs = []
    vg_by_name = {}
    for b in arm_data.bones:
        vg = body.vertex_groups.new(name=b.name)
        vg_by_name[b.name] = vg
        bone_segs.append((b.name, b.head_local.copy(), b.tail_local.copy(), vg))

    # Region-locked + L/R-locked capsule skinning
    for v in body.data.vertices:
        p = v.co
        reg = vert_region.get(v.index, "TORSO")
        # Anatomical vertical pelvis-to-femur ramp for gluteus max/med/min & TFL so
        # lateral pelvis origins stay firmly anchored to `hips` (never stolen by `thigh`).
        if reg == "GLUTE":
            t = max(0.0, min(1.0, (p.z - (hip_z - 0.11)) / 0.16))
            s = t * t * (3.0 - 2.0 * t)  # 0 at lower gluteal fold -> 1 at upper iliac wing
            w_hips = 0.20 + 0.80 * s
            w_thigh = 1.0 - w_hips
            vg_by_name["hips"].add([v.index], w_hips, "REPLACE")
            if w_thigh > 0.02:
                side_t = "thigh.L" if p.x >= 0.0 else "thigh.R"
                vg_by_name[side_t].add([v.index], w_thigh, "REPLACE")
            continue
        # Anchor upper LEG/HIP_FLEX structures that originate on the pelvis (IT band,
        # sartorius, upper rectus femoris, iliacus/psoas) smoothly onto `hips` above
        # the hip socket so the IT band hugs the hip instead of poking out behind the glute.
        if reg in ("LEG", "HIP_FLEX") and p.z > (hip_z - 0.06):
            t = max(0.0, min(1.0, (p.z - (hip_z - 0.06)) / 0.11))
            s = t * t * (3.0 - 2.0 * t)  # 0 at hip_z - 6cm -> 1 at hip_z + 5cm
            side_t = "thigh.L" if p.x >= 0.0 else "thigh.R"
            if s > 0.02:
                vg_by_name["hips"].add([v.index], s, "REPLACE")
            if (1.0 - s) > 0.02:
                vg_by_name[side_t].add([v.index], 1.0 - s, "REPLACE")
            continue
        allowed = ALLOWED_BONES.get(reg, ALLOWED_BONES["TORSO"])
        scored = []
        for bname, a, b_pt, vg in bone_segs:
            if bname not in allowed:
                continue
            if bname.endswith(".L") and p.x < -0.015:
                continue
            if bname.endswith(".R") and p.x > 0.015:
                continue
            # Isolate radial thumb zone cleanly from the 4 fingers so thumb opposes without dragging index finger
            is_thumb_vert = (
                reg == "ARM"
                and abs(p.x) > (knuckle_x + 0.020)
                and (knuckle_z - 0.010) < p.z < (wrist_z - 0.018)
            )
            if reg == "ARM" and bname.startswith("thumb") and not is_thumb_vert:
                continue
            if is_thumb_vert and bname.startswith("fingers"):
                continue
            # Keep finger curl bones strictly below the MCP knuckle line so the palm stays solid
            if reg == "ARM" and bname.startswith("fingers") and p.z > (knuckle_z + 0.006):
                continue
            # Keep palm (`hand.`) from pulling proximal phalanges backward during fist curl
            if reg == "ARM" and bname.startswith("hand.") and p.z < (knuckle_z - 0.008):
                continue
            # Prevent forearm from grabbing fingers below the wrist
            if reg == "ARM" and bname.startswith("forearm.") and p.z < (wrist_z - 0.012):
                continue
            # Prevent upper_arm from pulling ribcage/mid-back lat & lower pec vertices into a wing
            if reg == "TORSO_ARM" and bname.startswith("upper_arm.") and (abs(p.x) < shoulder_x * 0.80 or p.z < shoulder_z - 0.075):
                continue
            # Keep lower knee-crossing tendons (sartorius, IT band) attached to shin below the knee
            if reg in ("LEG", "HIP_FLEX") and bname.startswith("thigh.") and p.z < (knee_z - 0.025):
                continue
            d = point_to_segment_dist(p, a, b_pt)
            scored.append((d, vg))
        if not scored:
            for bname, a, b_pt, vg in bone_segs:
                scored.append((point_to_segment_dist(p, a, b_pt), vg))
        scored.sort(key=lambda t: t[0])
        top = scored[:3]
        if reg == "ARM" and p.z < wrist_z + 0.01:
            sigma = 0.011
        elif reg in ("LEG", "HIP_FLEX") and abs(p.z - hip_z) < 0.15:
            sigma = 0.072  # Smooth glute/hip/upper-quad blend across deep squats & 70 deg hinges
        else:
            sigma = 0.050
        raw_w = [math.exp(-((d / sigma) ** 2)) for d, _ in top]
        total = sum(raw_w)
        if total < 1e-12:
            top[0][1].add([v.index], 1.0, "REPLACE")
        else:
            for (_, vg), w in zip(top, raw_w):
                nw = w / total
                if nw > 0.02:
                    vg.add([v.index], nw, "REPLACE")

    # Smooth + normalize weights for buttery knee/hip/shoulder bends
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.40, repeat=3)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Re-apply crisp un-smeared skinning weights below the wrist so `fingers`,
    # `fingers_tip`, `thumb`, and `hand` don't bleed together and weaken fist curl.
    hand_bone_names = {
        "forearm.L", "forearm.R", "hand.L", "hand.R",
        "fingers.L", "fingers.R", "fingers_tip.L", "fingers_tip.R",
        "thumb.L", "thumb.R", "thumb_tip.L", "thumb_tip.R",
    }
    hand_bone_segs = [t for t in bone_segs if t[0] in hand_bone_names]
    for v in body.data.vertices:
        if vert_region.get(v.index) != "ARM":
            continue
        p = v.co
        if p.z >= (wrist_z - 0.005):
            continue
        for _, _, _, vg in hand_bone_segs:
            vg.remove([v.index])
        is_thumb_vert = (
            abs(p.x) > (knuckle_x + 0.020)
            and (knuckle_z - 0.010) < p.z < (wrist_z - 0.018)
        )
        scored = []
        for bname, a, b_pt, vg in hand_bone_segs:
            if bname.endswith(".L") and p.x < -0.015:
                continue
            if bname.endswith(".R") and p.x > 0.015:
                continue
            if bname.startswith("thumb") and not is_thumb_vert:
                continue
            if is_thumb_vert and bname.startswith("fingers"):
                continue
            if bname.startswith("fingers") and p.z > (knuckle_z + 0.006):
                continue
            if bname.startswith("hand.") and p.z < (knuckle_z - 0.008):
                continue
            if bname.startswith("forearm.") and p.z < (wrist_z - 0.012):
                continue
            scored.append((point_to_segment_dist(p, a, b_pt), vg))
        if not scored:
            continue
        scored.sort(key=lambda t: t[0])
        top = scored[:2]
        raw_w = [math.exp(-((d / 0.011) ** 2)) for d, _ in top]
        total = sum(raw_w)
        if total < 1e-12:
            top[0][1].add([v.index], 1.0, "REPLACE")
        else:
            for (_, vg), w in zip(top, raw_w):
                nw = w / total
                if nw > 0.02:
                    vg.add([v.index], nw, "REPLACE")

    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    bpy.ops.object.mode_set(mode="OBJECT")

    log(f"Bound {len(arm_data.bones)} medically-aligned bones with smooth capsule skinning.")
    return arm_obj


def create_starter_animations(arm_obj: bpy.types.Object) -> None:
    """Author looping NLA clips via the world-space IK Pose Library (`pose_library.py`)."""
    names = create_library_animations(arm_obj)
    log(f"Authored {len(names)} IK pose-library animations: {', '.join(names)}.")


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
    scene = bpy.context.scene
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

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.08, 0.09, 0.11, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    # Color-code all 23 slots for verification renders
    for mat in body.data.materials:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf and mat.name in DEBUG_COLORS:
            bsdf.inputs["Base Color"].default_value = DEBUG_COLORS[mat.name]

    def add_light(name, loc, energy):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = 2.2
        lobj = bpy.data.objects.new(name, ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.location = loc
        direction = Vector((0.0, 0.0, 0.92)) - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lobj

    add_light("KeyFront", (2.2, -3.0, 2.2), 280)
    add_light("KeyBack", (-2.2, 3.0, 2.2), 280)
    add_light("RimTop", (0.0, 0.0, 3.2), 140)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    def shoot(loc, out_path):
        cam_obj.location = loc
        direction = Vector((0.0, 0.0, 0.90)) - Vector(loc)
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(out_path)
        bpy.ops.render.render(write_still=True)
        log(f"Rendered preview: {out_path}")

    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = True
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()
    shoot((0.0, -3.4, 0.94), PREVIEW_FRONT_PATH)
    shoot((0.0, 3.4, 0.94), PREVIEW_BACK_PATH)

    # Squat action preview: quads red, glutes/hamstrings amber, everything else neutral
    for mat in body.data.materials:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if not bsdf:
            continue
        if mat.name == "quads":
            bsdf.inputs["Base Color"].default_value = (0.94, 0.22, 0.20, 1.0)
        elif mat.name in ("glutes", "hamstrings"):
            bsdf.inputs["Base Color"].default_value = (0.95, 0.62, 0.16, 1.0)
        elif mat.name == "body_neutral":
            bsdf.inputs["Base Color"].default_value = NEUTRAL_CORE_COLOR
        else:
            bsdf.inputs["Base Color"].default_value = NEUTRAL_MUSCLE_COLOR

    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = (tr.name != "squat")
    bpy.context.scene.frame_set(30)
    shoot((2.1, -2.5, 0.85), PREVIEW_SQUAT_PATH)

    # Restore neutral colors and unmute NLA
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = False
    bpy.context.scene.frame_set(1)
    for mat in body.data.materials:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (
                NEUTRAL_CORE_COLOR if mat.name == "body_neutral" else NEUTRAL_MUSCLE_COLOR
            )


def main() -> None:
    blend_candidates = list(ZA_DIR.rglob("*.blend"))
    # Avoid picking our own output blend if re-running
    blend_candidates = [p for p in blend_candidates if p.name != OUT_BLEND_PATH.name]
    if not blend_candidates:
        raise FileNotFoundError(f"No Z-Anatomy .blend found under {ZA_DIR}")
    blend_path = sorted(blend_candidates, key=lambda p: p.stat().st_size, reverse=True)[0]
    log(f"Opening Z-Anatomy source: {blend_path}")
    bpy.ops.wm.open_mainfile(filepath=str(blend_path))

    # Find top-level collections for Muscular system & Skeletal system
    musc_col = bpy.data.collections.get("4: Muscular system")
    skel_col = bpy.data.collections.get("1: Skeletal system")
    if musc_col is None or skel_col is None:
        raise RuntimeError("Expected collections '4: Muscular system' and '1: Skeletal system' not found.")

    keep_map = {}  # obj -> slot_name
    skel_objs = []

    for obj in musc_col.objects:
        if obj.type != "MESH" or len(obj.data.polygons) == 0:
            continue
        slot = classify_muscle_object(obj.name)
        if slot is not None:
            keep_map[obj] = slot

    skull_ref_kws = ("frontal", "occipital", "parietal", "mandible", "temporal", "maxilla", "zygomatic")
    skull_raw_pts = []
    for obj in skel_col.objects:
        if obj.type != "MESH" or len(obj.data.polygons) == 0:
            continue
        nl = obj.name.lower()
        if not nl.endswith((".j", ".g", ".i")) and any(k in nl for k in skull_ref_kws):
            for corner in obj.bound_box:
                skull_raw_pts.append(obj.matrix_world @ Vector(corner))
        if keep_skeleton_object(obj.name):
            keep_map[obj] = "body_neutral"
            skel_objs.append(obj)

    native_head_orig_set = set()
    if HEAD_SOURCE == "zanatomy":
        for col_name in ("Regions of head", "Suprahyoid region"):
            col = bpy.data.collections.get(col_name)
            if col is None:
                continue
            for obj in col.all_objects:
                if obj.type != "MESH" or len(obj.data.polygons) == 0:
                    continue
                if obj.name.lower().endswith((".j", ".g", ".i")):
                    continue
                keep_map[obj] = "body_neutral"
                native_head_orig_set.add(obj)
        log(f"Selected {len(native_head_orig_set)} native Z-Anatomy head/under-chin surface meshes.")

    # Pull Z-Anatomy's native outer hand & wrist surface shell so palms/knuckles/fingers are completely solid
    native_hands_orig_set = set()
    for col_name in ("Region of hand", "Carpal region"):
        col = bpy.data.collections.get(col_name)
        if col is None:
            continue
        for obj in col.all_objects:
            if obj.type != "MESH" or len(obj.data.polygons) == 0:
                continue
            if obj.name.lower().endswith((".j", ".g", ".i")):
                continue
            keep_map[obj] = "body_neutral"
            native_hands_orig_set.add(obj)
    log(f"Selected {len(native_hands_orig_set)} native Z-Anatomy hand/wrist surface meshes.")

    log(f"Selected {len(keep_map)} meshes ({len(keep_map) - len(skel_objs) - len(native_head_orig_set) - len(native_hands_orig_set)} muscles/tendons + {len(skel_objs)} core bones + {len(native_head_orig_set)} head + {len(native_hands_orig_set)} hand patches).")

    # Bake all kept objects via depsgraph into independent meshes inside a brand-new
    # clean Scene (preserves Mirror modifiers, prevents shared-mesh double-transforms,
    # and eliminates Z-Anatomy's Freestyle/Compositor template settings!).
    depsgraph = bpy.context.evaluated_depsgraph_get()
    clean_scene = bpy.data.scenes.new("CleanMannequin")
    clean_col = clean_scene.collection

    clean_keep_map = {}
    clean_skel_set = set()
    clean_native_head_set = set()
    clean_native_hands_set = set()
    skel_orig_set = set(skel_objs)

    for obj, slot in keep_map.items():
        eval_obj = obj.evaluated_get(depsgraph)
        try:
            mesh_copy = bpy.data.meshes.new_from_object(eval_obj)
        except Exception:
            mesh_copy = obj.data.copy()
        if len(mesh_copy.polygons) == 0:
            bpy.data.meshes.remove(mesh_copy)
            continue
        mesh_copy.transform(obj.matrix_world)
        new_obj = bpy.data.objects.new(obj.name, mesh_copy)
        clean_col.objects.link(new_obj)
        clean_keep_map[new_obj] = slot
        if obj in skel_orig_set:
            clean_skel_set.add(new_obj)
        if obj in native_head_orig_set:
            clean_native_head_set.add(new_obj)
        if obj in native_hands_orig_set:
            clean_native_hands_set.add(new_obj)

    # Switch to the clean scene and batch-remove the old Z-Anatomy scene + ~4,500 old objects
    old_scenes = [s for s in bpy.data.scenes if s != clean_scene]
    bpy.context.window.scene = clean_scene
    for s in old_scenes:
        bpy.data.scenes.remove(s)

    keep_set = set(clean_keep_map.keys())
    stale_objs = [o for o in bpy.data.objects if o not in keep_set]
    stale_cols = list(bpy.data.collections)
    log(f"Switched to clean scene; batch-removing {len(stale_objs)} old objects and {len(stale_cols)} collections...")
    if stale_objs:
        bpy.data.batch_remove(ids=stale_objs)
    if stale_cols:
        bpy.data.batch_remove(ids=stale_cols)
    bpy.context.view_layer.update()

    keep_map = clean_keep_map
    skel_objs = list(clean_skel_set)
    kept_objs = list(keep_map.keys())

    # Measure scale ONLY from core major muscles so any stray outlier can't distort scale
    core_muscle_slots = {"calves", "quads", "glutes", "chest", "traps", "neck", "biceps", "forearms"}
    core_objs = [o for o in kept_objs if keep_map[o] in core_muscle_slots] or kept_objs
    bmin, bmax = world_bbox_of_objects(core_objs)
    dims = bmax - bmin
    log(f"Raw core-muscle bounds: min=({bmin.x:.3f}, {bmin.y:.3f}, {bmin.z:.3f}), max=({bmax.x:.3f}, {bmax.y:.3f}, {bmax.z:.3f}), dims=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f})")

    if dims.y > dims.z * 1.2:
        rot_x = Matrix.Rotation(math.radians(90.0), 4, "X")
        for obj in kept_objs:
            obj.data.transform(rot_x)
        skull_raw_pts = [rot_x @ p for p in skull_raw_pts]
        bmin, bmax = world_bbox_of_objects(core_objs)

    # Feet bottom (from all kept objects within reasonable range of core muscles)
    all_z_min = min(obj_world_bounds(o)[0].z for o in kept_objs if (obj_world_bounds(o)[0] - bmin).length < max(dims.length * 1.5, 0.5))
    neck_z_max = bmax.z
    headless_target_h = TARGET_HEIGHT_M * 0.865
    cur_h = max(neck_z_max - all_z_min, 1e-5)
    sc = headless_target_h / cur_h
    cx = 0.5 * (bmin.x + bmax.x)
    cy = 0.5 * (bmin.y + bmax.y)
    mat_norm = Matrix.Translation((-cx * sc, -cy * sc, -all_z_min * sc)) @ Matrix.Scale(sc, 4)
    for obj in kept_objs:
        obj.data.transform(mat_norm)
    skull_raw_pts = [mat_norm @ p for p in skull_raw_pts]

    # Verify facing direction (-Y front): compare foot toe protrusion vs ankle
    foot_ys = []
    ankle_ys = []
    for obj in kept_objs:
        for v in obj.data.vertices:
            if 0.0 <= v.co.z <= 0.07:
                foot_ys.append(v.co.y)
            elif 0.09 <= v.co.z <= 0.16:
                ankle_ys.append(v.co.y)
    if foot_ys and ankle_ys:
        ay = sum(ankle_ys) / len(ankle_ys)
        if (max(foot_ys) - ay) > (ay - min(foot_ys)):
            log("Flipping Z-Anatomy 180 deg around Z so front faces -Y (glTF +Z).")
            rot_z = Matrix.Rotation(math.radians(180.0), 4, "Z")
            for obj in kept_objs:
                obj.data.transform(rot_z)
            skull_raw_pts = [rot_z @ p for p in skull_raw_pts]

    skull_bounds = None
    if skull_raw_pts:
        skull_bounds = (
            Vector((min(p.x for p in skull_raw_pts), min(p.y for p in skull_raw_pts), min(p.z for p in skull_raw_pts))),
            Vector((max(p.x for p in skull_raw_pts), max(p.y for p in skull_raw_pts), max(p.z for p in skull_raw_pts))),
        )

    # Sanity-log normalized core muscle dimensions
    nbmin, nbmax = world_bbox_of_objects(core_objs)
    ndims = nbmax - nbmin
    log(f"Normalized core-muscle bounds: x=[{nbmin.x:.3f}, {nbmax.x:.3f}], y=[{nbmin.y:.3f}, {nbmax.y:.3f}], z=[{nbmin.z:.3f}, {nbmax.z:.3f}] (dims={ndims.x:.2f}x{ndims.y:.2f}x{ndims.z:.2f}m)")

    # Extract medically-exact joint pivots from the real bones BEFORE decimation/join!
    def find_bone_obj(prefix):
        pl = prefix.lower()
        for o in kept_objs:
            if o.name.lower() == pl:
                return o
        for o in kept_objs:
            if pl in o.name.lower():
                return o
        return None

    def center_at_z_frac(obj, frac):
        o_min, o_max = obj_world_bounds(obj)
        return Vector((0.5 * (o_min.x + o_max.x), 0.5 * (o_min.y + o_max.y), o_min.z + frac * (o_max.z - o_min.z)))

    bmin, bmax = world_bbox_of_objects(kept_objs)
    h_full = TARGET_HEIGHT_M
    neck_top = Vector((0.0, 0.0, bmax.z - 0.01))
    c1 = find_bone_obj("Atlas (C1)")
    if c1:
        cmin, cmax = obj_world_bounds(c1)
        neck_top = Vector((0.5 * (cmin.x + cmax.x), 0.5 * (cmin.y + cmax.y), cmax.z))

    # Build head from native Z-Anatomy head surface, CharacterZone, or headless neck cap
    head_obj = None
    neck_cap_obj = None
    if HEAD_SOURCE == "zanatomy" and clean_native_head_set:
        nh_objs = [o for o in kept_objs if o in clean_native_head_set]
        for o in nh_objs:
            keep_map.pop(o, None)
            kept_objs.remove(o)
        bpy.ops.object.select_all(action="DESELECT")
        for o in nh_objs:
            o.select_set(True)
        head_obj = nh_objs[0]
        bpy.context.view_layer.objects.active = head_obj
        if len(nh_objs) > 1:
            bpy.ops.object.join()
        # Weld anatomical region seams and smooth lightly for a seamless native Z-Anatomy head
        bm = bmesh.new()
        bm.from_mesh(head_obj.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0025)
        for _ in range(3):
            bmesh.ops.smooth_vert(bm, verts=bm.verts[:], factor=0.35, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        # Smoothly curve & tuck the lower-back occipital rim inward into the upper neck muscles
        # so there is no hard horizontal cutoff shelf at the back of the skull
        hy_mid = 0.5 * (min(v.co.y for v in bm.verts) + max(v.co.y for v in bm.verts))
        back_verts = [v for v in bm.verts if v.co.y > hy_mid]
        if back_verts:
            bz_lo = min(v.co.z for v in back_verts)
            blend_h = 0.055
            for v in back_verts:
                dz = v.co.z - bz_lo
                if dz < blend_h:
                    t = dz / blend_h  # 0 at bottom occipital edge -> 1 above band
                    w = (1.0 - t) ** 1.6  # strong smooth tuck right at the hairline edge
                    # Blend laterally and anteriorly into the neck core
                    y_factor = min(1.0, max(0.0, (v.co.y - hy_mid) / 0.05))
                    v.co.y -= 0.018 * w * y_factor
                    v.co.x = neck_top.x + (v.co.x - neck_top.x) * (1.0 - 0.24 * w * y_factor)
                    v.co.z -= 0.012 * w * y_factor
        bm.to_mesh(head_obj.data)
        bm.free()
        # Add a slim inner throat core tucked forward inside the sternocleidomastoid muscles
        # (front is -Y, C1 is posterior, so shift -0.018m forward to avoid poking out the nape)
        neck_z_bot = neck_top.z - 0.150
        neck_z_top = neck_top.z - 0.022
        bpy.ops.mesh.primitive_cone_add(
            vertices=24,
            radius1=0.030,
            radius2=0.025,
            depth=max(neck_z_top - neck_z_bot, 0.05),
            location=(neck_top.x, neck_top.y - 0.018, 0.5 * (neck_z_bot + neck_z_top)),
        )
        throat = bpy.context.active_object
        bpy.ops.object.select_all(action="DESELECT")
        head_obj.select_set(True)
        throat.select_set(True)
        bpy.context.view_layer.objects.active = head_obj
        bpy.ops.object.join()
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
        head_obj.name = "MannequinHead"
        keep_map[head_obj] = "body_neutral"
        kept_objs.append(head_obj)
        log(f"Welded native Z-Anatomy head surface ({len(head_obj.data.polygons)} polys).")
    elif HEAD_SOURCE == "characterzone":
        head_height = max(h_full - neck_top.z + 0.015, 0.22)
        head_obj = build_clean_mannequin_head(neck_top, head_height, skull_bounds=skull_bounds)
        keep_map[head_obj] = "body_neutral"
        kept_objs.append(head_obj)
    else:
        top_neck_bones = [o for o in kept_objs if any(k in o.name.lower() for k in ("atlas (c1)", "axis (c2)"))]
        for o in top_neck_bones:
            keep_map.pop(o, None)
            if o in kept_objs:
                kept_objs.remove(o)
            if o in skel_objs:
                skel_objs.remove(o)
            bpy.data.objects.remove(o, do_unlink=True)
        neck_cap_obj = build_headless_neck_cap(neck_top)
        keep_map[neck_cap_obj] = "body_neutral"
        kept_objs.append(neck_cap_obj)

    # Weld native Z-Anatomy outer hand & wrist surface shell into one smooth solid mannequin pair
    hands_obj = None
    if clean_native_hands_set:
        ha_objs = [o for o in kept_objs if o in clean_native_hands_set]
        if ha_objs:
            for o in ha_objs:
                keep_map.pop(o, None)
                kept_objs.remove(o)
            bpy.ops.object.select_all(action="DESELECT")
            for o in ha_objs:
                o.select_set(True)
            hands_obj = ha_objs[0]
            bpy.context.view_layer.objects.active = hands_obj
            if len(ha_objs) > 1:
                bpy.ops.object.join()
            bm = bmesh.new()
            bm.from_mesh(hands_obj.data)
            bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0025)
            for _ in range(2):
                bmesh.ops.smooth_vert(bm, verts=bm.verts[:], factor=0.30, use_axis_x=True, use_axis_y=True, use_axis_z=True)
            bm.to_mesh(hands_obj.data)
            bm.free()
            hands_obj.name = "MannequinHands"
            keep_map[hands_obj] = "body_neutral"
            kept_objs.append(hands_obj)
            log(f"Welded native Z-Anatomy hand/wrist surface ({len(hands_obj.data.polygons)} polys).")

    # Measure skeletal joint pivots (note: Z-Anatomy `.l` = anatomical left = +X when facing -Y)
    joints = {
        "hips": Vector((0.0, 0.0, 0.51 * h_full)),
        "spine": Vector((0.0, 0.0, 0.59 * h_full)),
        "chest": Vector((0.0, 0.0, 0.70 * h_full)),
        "neck": Vector((0.0, neck_top.y, 0.815 * h_full)),
        "head_base": Vector((0.0, neck_top.y, neck_top.z)),
        "head_top": Vector((0.0, neck_top.y, h_full)),
    }
    for side, zside, sgn in (("L", "l", 1.0), ("R", "r", -1.0)):
        hum = find_bone_obj(f"Humerus.{zside}")
        rad = find_bone_obj(f"Radius.{zside}")
        fem = find_bone_obj(f"Femur.{zside}")
        tib = find_bone_obj(f"Tibia.{zside}")

        if hum:
            joints[f"shoulder.{side}"] = center_at_z_frac(hum, 0.92)
            joints[f"elbow.{side}"] = center_at_z_frac(hum, 0.05)
        else:
            joints[f"shoulder.{side}"] = Vector((sgn * 0.19, 0.0, 0.81 * h_full))
            joints[f"elbow.{side}"] = Vector((sgn * 0.25, 0.0, 0.63 * h_full))

        if rad:
            joints[f"wrist.{side}"] = center_at_z_frac(rad, 0.04)
        else:
            joints[f"wrist.{side}"] = Vector((sgn * 0.30, 0.0, 0.48 * h_full))
        # Place knuckle & finger pivots directly inside the real hand mesh (Z-Anatomy hands
        # angle ~5-7cm forward in -Y from the wrist; extrapolating arm_dir misses the knuckles!)
        arm_dir = (joints[f"wrist.{side}"] - joints[f"elbow.{side}"]).normalized()
        wz = joints[f"wrist.{side}"].z
        def _hand_slice_center(z_target, fallback_pt):
            if hands_obj is None:
                return fallback_pt
            pts = [
                v.co for v in hands_obj.data.vertices
                if (v.co.x * sgn > 0.15) and abs(v.co.z - z_target) <= 0.015
            ]
            if len(pts) < 10:
                return fallback_pt
            return Vector((
                sum(p.x for p in pts) / len(pts),
                sum(p.y for p in pts) / len(pts),
                z_target,
            ))
        joints[f"knuckle.{side}"] = _hand_slice_center(wz - 0.078, joints[f"wrist.{side}"] + arm_dir * 0.082)
        joints[f"fingers_mid.{side}"] = _hand_slice_center(wz - 0.120, joints[f"knuckle.{side}"] + arm_dir * 0.044)
        joints[f"fingers_tip.{side}"] = _hand_slice_center(wz - 0.162, joints[f"fingers_mid.{side}"] + arm_dir * 0.044)
        joints[f"hand.{side}"] = joints[f"knuckle.{side}"]
        wr_p = joints[f"wrist.{side}"]
        joints[f"thumb_base.{side}"] = wr_p + Vector((sgn * 0.036, -0.032, -0.034))
        joints[f"thumb_mid.{side}"] = wr_p + Vector((sgn * 0.060, -0.056, -0.066))
        joints[f"thumb_tip.{side}"] = wr_p + Vector((sgn * 0.072, -0.072, -0.094))

        if fem:
            joints[f"hip.{side}"] = center_at_z_frac(fem, 0.94)
            joints[f"knee.{side}"] = center_at_z_frac(fem, 0.04)
        else:
            joints[f"hip.{side}"] = Vector((sgn * 0.10, 0.0, 0.50 * h_full))
            joints[f"knee.{side}"] = Vector((sgn * 0.10, 0.0, 0.27 * h_full))

        if tib:
            joints[f"ankle.{side}"] = center_at_z_frac(tib, 0.03)
        else:
            joints[f"ankle.{side}"] = Vector((sgn * 0.10, 0.0, 0.055 * h_full))
        joints[f"foot.{side}"] = joints[f"ankle.{side}"] + Vector((0.0, -0.12, -0.035))

    # Anchor `hips` root directly on the true anatomical femoral-head axis so hip
    # hinges, rows, and deep squats pivot cleanly on the hip sockets without glute tearing.
    hip_mid = 0.5 * (joints["hip.L"] + joints["hip.R"])
    joints["hips"] = Vector((0.0, hip_mid.y, hip_mid.z))

    # Trim the anterior aponeurosis sheet of External/Internal abdominal oblique
    # where it overlaps the front of Rectus abdominis so the sculpted six-pack abs show clearly!
    abs_objs = [o for o in kept_objs if keep_map[o] == "abs"]
    if abs_objs:
        abs_min, abs_max = world_bbox_of_objects(abs_objs)
        abs_half_x = max(abs(abs_min.x), abs(abs_max.x)) * 0.94
        trimmed_faces = 0
        for obj in kept_objs:
            if keep_map[obj] == "obliques" and "oblique" in obj.name.lower():
                bm = bmesh.new()
                bm.from_mesh(obj.data)
                del_faces = []
                for f in bm.faces:
                    fc = f.calc_center_median()
                    if abs(fc.x) < abs_half_x and fc.y < -0.02 and (abs_min.z - 0.02) <= fc.z <= (abs_max.z + 0.02):
                        del_faces.append(f)
                if del_faces:
                    trimmed_faces += len(del_faces)
                    bmesh.ops.delete(bm, geom=del_faces, context="FACES")
                    bm.to_mesh(obj.data)
                bm.free()
        log(f"Trimmed {trimmed_faces} anterior oblique aponeurosis faces to expose sculpted abs.")

    # Shrink & tuck inner pelvic skeleton bones (sacrum, hip bone / ischium) anteriorly
    # and slightly upward so they stay hidden inside the glutes during 60-75 deg hip hinges.
    pelvic_tuck_kws = ("sacrum", "hip bone", "pelvis", "ilium", "ischium", "pubis", "pubic")
    tucked_pelvis = 0
    for obj in skel_objs:
        nl = obj.name.lower()
        if any(k in nl for k in pelvic_tuck_kws):
            verts = obj.data.vertices
            if len(verts) == 0:
                continue
            c = sum((v.co for v in verts), Vector((0.0, 0.0, 0.0))) / len(verts)
            for v in verts:
                v.co = c + (v.co - c) * 0.82 + Vector((0.0, -0.028, 0.014))
            obj.data.update()
            tucked_pelvis += 1
    if tucked_pelvis:
        log(f"Tucked {tucked_pelvis} inner pelvic skeleton mesh(es) inside glute volume.")

    def classify_skin_region(obj, slot: str) -> str:
        if head_obj is not None and obj == head_obj:
            return "HEAD"
        if slot in ("biceps", "triceps", "forearms"):
            return "ARM"
        if slot in ("front_delts", "side_delts", "rear_delts"):
            return "SHOULDER"
        if slot in ("glutes", "abductors"):
            return "GLUTE"
        if slot in ("quads", "hamstrings", "adductors", "calves"):
            return "LEG"
        if slot == "hip_flexors":
            return "HIP_FLEX"
        if slot in ("chest", "lats"):
            return "TORSO_ARM"
        if slot != "body_neutral":
            return "TORSO"
        nl = obj.name.lower()
        arm_kws = (
            "humerus", "radius", "ulna", "carpal", "metacarpal", "hand", "palmar",
            "pollicis", "wrist", "scaphoid", "lunate", "triquetrum", "pisiform",
            "trapezium", "trapezoid", "capitate", "hamate", "phalanx of hand",
        )
        leg_kws = (
            "iliotibial", "patella", "calcane", "tibialis", "fibularis", "femur",
            "tibia", "fibula", "foot", "tarsal", "metatarsal", "hallucis", "plantar",
            "ankle", "talus", "navicular", "cuboid", "cuneiform", "digitorum brevis",
            "quadratus plantae", "extensor hallucis", "extensor digitorum longus",
        )
        if any(k in nl for k in arm_kws):
            return "ARM"
        if any(k in nl for k in leg_kws):
            return "LEG"
        return "TORSO"

    # Group by (bucket_key, skin_region) so every bucket preserves exact anatomical
    # skinning boundaries across join() and decimates cleanly for mobile GLB.
    log("Grouping into slot/region buckets and decimating for mobile GLB...")
    skel_set = set(skel_objs)
    buckets = {}
    for obj in kept_objs:
        slot = keep_map[obj]
        reg = classify_skin_region(obj, slot)
        if head_obj is not None and obj == head_obj:
            bkey = ("__head__", "HEAD")
        elif hands_obj is not None and obj == hands_obj:
            bkey = ("__hands__", "ARM")
        elif neck_cap_obj is not None and obj == neck_cap_obj:
            bkey = ("__neck_cap__", "TORSO")
        elif obj in skel_set:
            bkey = ("__skel__", reg)
        else:
            bkey = (slot, reg)
        buckets.setdefault(bkey, []).append(obj)

    temp_mats = {
        slot_name: bpy.data.materials.new(name=f"__tmp_{slot_name}")
        for slot_name in MATERIAL_SLOTS
    }

    merged_parts = []
    for (bname, reg), objs in buckets.items():
        slot = "body_neutral" if bname in ("__head__", "__hands__", "__neck_cap__", "__skel__") else bname
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        lead = objs[0]
        bpy.context.view_layer.objects.active = lead
        if len(objs) > 1:
            bpy.ops.object.join()

        if bname == "__skel__":
            decimate_object(lead, ratio=0.020, min_polys=400)
        elif bname == "body_neutral":
            decimate_object(lead, ratio=0.040, min_polys=450)
        elif bname in ("forearms", "obliques", "erectors"):
            decimate_object(lead, ratio=0.085, min_polys=1200)
        elif bname not in ("__head__", "__hands__", "__neck_cap__"):
            decimate_object(lead, ratio=0.120, min_polys=1400)

        # Tag all vertices with their anatomical skinning region (preserved across final join)
        lead.vertex_groups.clear()
        rvg = lead.vertex_groups.new(name=f"__reg_{reg}")
        rvg.add(list(range(len(lead.data.vertices))), 1.0, "REPLACE")

        lead.data.materials.clear()
        lead.data.materials.append(temp_mats[slot])
        for p in lead.data.polygons:
            p.material_index = 0
            p.use_smooth = True
        merged_parts.append(lead)

    # Join all 24 decimated buckets into one clean `MannequinBody`
    bpy.ops.object.select_all(action="DESELECT")
    for obj in merged_parts:
        obj.select_set(True)
    body = merged_parts[0]
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = "MannequinBody"

    # Remap joined material indices onto our exact ordered 23 MATERIAL_SLOTS
    old_idx_to_slot = {}
    for idx, m in enumerate(body.data.materials):
        if m and m.name.startswith("__tmp_"):
            old_idx_to_slot[idx] = m.name[len("__tmp_"):]
        else:
            old_idx_to_slot[idx] = "body_neutral"
    poly_slots = [old_idx_to_slot.get(p.material_index, "body_neutral") for p in body.data.polygons]

    slot_index = create_materials(body)
    wrist_cut_z = 0.5 * (joints["wrist.L"].z + joints["wrist.R"].z) + 0.012
    counts = {name: 0 for name in MATERIAL_SLOTS}
    for p, sname in zip(body.data.polygons, poly_slots):
        # Keep hands & wrist joint cleanly neutral (no forearm finger tendons poking through palms/knuckles)
        if sname == "forearms" and p.center.z < wrist_cut_z:
            sname = "body_neutral"
        p.material_index = slot_index[sname]
        counts[sname] += 1

    # Batch-purge orphaned materials
    unused_mats = [m for m in bpy.data.materials if m.name.startswith("__tmp_") or m.users == 0]
    if unused_mats:
        bpy.data.batch_remove(ids=unused_mats)

    log(f"Joined MannequinBody: {len(body.data.vertices):,} verts, {len(body.data.polygons):,} polys.")
    empty_slots = []
    for name in MATERIAL_SLOTS:
        c = counts[name]
        log(f"  - {name:14s}: {c:6d} polys")
        if c == 0:
            empty_slots.append(name)
    if empty_slots:
        log(f"WARNING: empty muscle slots: {empty_slots}")
    else:
        log("All 23 material slots populated cleanly from exact anatomical meshes!")

    arm_obj = build_and_bind_armature(body, joints)
    create_starter_animations(arm_obj)
    export_glb()
    render_verification_previews(body, arm_obj)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND_PATH))
    log(f"Saved editable Blender file: {OUT_BLEND_PATH}")
    log("DONE!")


if __name__ == "__main__":
    main()

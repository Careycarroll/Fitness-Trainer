#!/usr/bin/env python3
"""
Procedural Static Gym Prop Generator for Fitness-Trainer (Issue #296).

Generates lightweight, exact-metric static GLB props in
`flutter_app/assets/models/props/`:
  - barbell.glb  : 2.20 m Olympic bar + 450 mm matte-charcoal bumper plates (origin at shaft center, bar along X)
  - dumbbell.glb : Beveled hex rubber dumbbell (origin at grip center, handle along X)
  - bench.glb    : Commercial 45 cm flat utility bench (origin on floor z=0 at center, length along Y)

Run via:
  bash tools/3d_source/run_props.sh
"""

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent.parent
OUT_DIR = REPO_ROOT / "flutter_app" / "assets" / "models" / "props"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(
    name: str,
    color: tuple,
    metallic: float = 0.0,
    roughness: float = 0.75,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_cylinder_x(
    name: str,
    x_center: float,
    length: float,
    radius: float,
    vertices: int,
    mat: bpy.types.Material,
    bevel_width: float = 0.0,
    y_center: float = 0.0,
    z_center: float = 0.0,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices,
        radius=radius,
        depth=length,
        location=(x_center, y_center, z_center),
        rotation=(0.0, math.radians(90.0), 0.0),
    )
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel_width > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel_width
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = (vertices >= 16)
    return obj


def add_box(
    name: str,
    center: tuple,
    size: tuple,
    mat: bpy.types.Material,
    bevel_width: float = 0.0,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel_width > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel_width
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = (bevel_width > 0.0)
    return obj


def join_and_export(objs: list, out_path: Path, root_name: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    lead = objs[0]
    bpy.context.view_layer.objects.active = lead
    if len(objs) > 1:
        bpy.ops.object.join()
    lead.name = root_name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    # Keep object origin at world (0, 0, 0)
    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )
    kb = out_path.stat().st_size / 1024.0
    print(f"[build_props] Exported {out_path.name} ({len(lead.data.polygons)} polys, {kb:.1f} KB)")


def build_barbell() -> None:
    clear_scene()
    steel = make_material("BarSteel", (0.56, 0.59, 0.63, 1.0), metallic=0.82, roughness=0.34)
    knurl = make_material("BarKnurl", (0.36, 0.38, 0.42, 1.0), metallic=0.78, roughness=0.52)
    rubber = make_material("BumperRubber", (0.10, 0.11, 0.13, 1.0), metallic=0.0, roughness=0.82)
    collar = make_material("CollarLock", (0.24, 0.27, 0.32, 1.0), metallic=0.55, roughness=0.45)

    parts = []
    # Main 28 mm shaft (1.31 m)
    parts.append(add_cylinder_x("Shaft", 0.0, 1.31, 0.014, 24, steel))

    for sgn in (-1.0, 1.0):
        # Grip knurl bands (IPF 810 mm ring marks)
        parts.append(add_cylinder_x(f"Knurl_{sgn}", sgn * 0.405, 0.34, 0.0144, 24, knurl))
        # Inner sleeve flange collar
        parts.append(add_cylinder_x(f"Flange_{sgn}", sgn * 0.670, 0.030, 0.038, 24, steel, bevel_width=0.003))
        # 50 mm Olympic sleeve
        parts.append(add_cylinder_x(f"Sleeve_{sgn}", sgn * 0.892, 0.415, 0.025, 24, steel, bevel_width=0.002))
        # 450 mm Olympic bumper plate (45 lb / 20 kg)
        parts.append(add_cylinder_x(f"Plate_{sgn}", sgn * 0.720, 0.056, 0.225, 36, rubber, bevel_width=0.008))
        # Brushed steel center hub on bumper plate
        parts.append(add_cylinder_x(f"Hub_{sgn}", sgn * 0.720, 0.060, 0.056, 24, steel, bevel_width=0.003))
        # Quick-lock collar outside plate
        parts.append(add_cylinder_x(f"Lock_{sgn}", sgn * 0.770, 0.038, 0.036, 20, collar, bevel_width=0.004))

    join_and_export(parts, OUT_DIR / "barbell.glb", "OlympicBarbell")


def build_dumbbell() -> None:
    clear_scene()
    steel = make_material("DbSteel", (0.60, 0.63, 0.67, 1.0), metallic=0.85, roughness=0.30)
    rubber = make_material("DbRubber", (0.11, 0.12, 0.14, 1.0), metallic=0.0, roughness=0.80)

    parts = []
    # 32 mm chrome grip handle (132 mm long, centered at origin along X)
    parts.append(add_cylinder_x("Handle", 0.0, 0.132, 0.016, 24, steel))
    for sgn in (-1.0, 1.0):
        # Flared steel collar
        parts.append(add_cylinder_x(f"Collar_{sgn}", sgn * 0.068, 0.014, 0.022, 20, steel, bevel_width=0.002))
        # Beveled hexagonal rubber head (6 vertices = crisp hex dumbbell!)
        parts.append(add_cylinder_x(f"HexHead_{sgn}", sgn * 0.116, 0.088, 0.082, 6, rubber, bevel_width=0.010))

    join_and_export(parts, OUT_DIR / "dumbbell.glb", "HexDumbbell")


def build_bench() -> None:
    clear_scene()
    pad_mat = make_material("BenchLeather", (0.12, 0.13, 0.15, 1.0), metallic=0.0, roughness=0.72)
    frame_mat = make_material("BenchSteel", (0.20, 0.22, 0.26, 1.0), metallic=0.65, roughness=0.42)
    rubber_mat = make_material("BenchFootRubber", (0.08, 0.09, 0.10, 1.0), metallic=0.0, roughness=0.88)

    parts = []
    # Upholstered flat pad: top surface at exact z = 0.45 m, 1.22 m long (along Y), 0.30 m wide (along X)
    parts.append(add_box("Pad", (0.0, 0.0, 0.4175), (0.30, 1.22, 0.065), pad_mat, bevel_width=0.012))
    # Main steel spine beam under pad
    parts.append(add_box("SpineBeam", (0.0, 0.0, 0.350), (0.075, 0.98, 0.070), frame_mat, bevel_width=0.004))
    # Two vertical steel posts
    for y_post in (-0.44, 0.44):
        parts.append(add_box(f"Post_{y_post}", (0.0, y_post, 0.195), (0.070, 0.070, 0.310), frame_mat, bevel_width=0.004))
    # Stabilizer T-feet resting cleanly at z = 0.0
    parts.append(add_box("RearFoot", (0.0, 0.44, 0.025), (0.48, 0.075, 0.050), frame_mat, bevel_width=0.004))
    parts.append(add_box("FrontFoot", (0.0, -0.44, 0.025), (0.38, 0.075, 0.050), frame_mat, bevel_width=0.004))
    # Rubber end caps on stabilizer feet
    for x_cap in (-0.24, 0.24):
        parts.append(add_box(f"RearCap_{x_cap}", (x_cap, 0.44, 0.026), (0.036, 0.082, 0.052), rubber_mat, bevel_width=0.004))
    for x_cap in (-0.19, 0.19):
        parts.append(add_box(f"FrontCap_{x_cap}", (x_cap, -0.44, 0.026), (0.036, 0.082, 0.052), rubber_mat, bevel_width=0.004))

    join_and_export(parts, OUT_DIR / "bench.glb", "FlatBench")


def build_kettlebell() -> None:
    clear_scene()
    iron = make_material("KbIron", (0.12, 0.13, 0.15, 1.0), metallic=0.35, roughness=0.68)
    band = make_material("KbBand", (0.82, 0.22, 0.18, 1.0), metallic=0.10, roughness=0.55)

    parts = []
    # Spherical cast-iron bell centered at z = -0.145 m (radius 95 mm) with flat machined base
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=28, ring_count=18, radius=0.095, location=(0.0, 0.0, -0.145)
    )
    bell = bpy.context.active_object
    bell.name = "KbBell"
    bm = bmesh.new()
    bm.from_mesh(bell.data)
    # Flatten bottom at z = -0.225 m so the kettlebell sits flush on any flat surface
    for v in bm.verts:
        if v.co.z < -0.225:
            v.co.z = -0.225
    bm.to_mesh(bell.data)
    bm.free()
    bell.data.materials.append(iron)
    for p in bell.data.polygons:
        p.use_smooth = True
    parts.append(bell)

    # Top handle grip bar centered at exact origin (0, 0, 0) along X (34 mm diameter, 124 mm wide)
    parts.append(add_cylinder_x("KbGrip", 0.0, 0.124, 0.017, 20, iron))

    # Left & right curved handle horns connecting grip ends down into the bell shoulders
    for sgn in (-1.0, 1.0):
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=16, ring_count=12, radius=0.017, location=(sgn * 0.062, 0.0, 0.0)
        )
        corner = bpy.context.active_object
        corner.name = f"KbCorner_{sgn}"
        corner.data.materials.append(iron)
        for p in corner.data.polygons:
            p.use_smooth = True
        parts.append(corner)

        bpy.ops.mesh.primitive_cylinder_add(
            vertices=18,
            radius=0.0165,
            depth=0.095,
            location=(sgn * 0.066, 0.0, -0.046),
            rotation=(0.0, math.radians(-sgn * 6.0), 0.0),
        )
        horn = bpy.context.active_object
        horn.name = f"KbHorn_{sgn}"
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        horn.data.materials.append(iron)
        for p in horn.data.polygons:
            p.use_smooth = True
        parts.append(horn)

        # Subtle color-coded competition weight band on each horn base
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=18,
            radius=0.0176,
            depth=0.016,
            location=(sgn * 0.068, 0.0, -0.072),
            rotation=(0.0, math.radians(-sgn * 6.0), 0.0),
        )
        ring = bpy.context.active_object
        ring.name = f"KbBand_{sgn}"
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        ring.data.materials.append(band)
        for p in ring.data.polygons:
            p.use_smooth = True
        parts.append(ring)

    join_and_export(parts, OUT_DIR / "kettlebell.glb", "Kettlebell")


def build_ez_bar() -> None:
    clear_scene()
    steel = make_material("EzSteel", (0.58, 0.61, 0.65, 1.0), metallic=0.84, roughness=0.32)
    knurl = make_material("EzKnurl", (0.36, 0.39, 0.43, 1.0), metallic=0.78, roughness=0.52)
    rubber = make_material("EzRubber", (0.11, 0.12, 0.14, 1.0), metallic=0.0, roughness=0.82)
    collar = make_material("EzCollar", (0.24, 0.27, 0.32, 1.0), metallic=0.55, roughness=0.45)

    parts = []
    # Cambered W-shaped 1.20 m EZ-curl bar path in the X-Y plane (origin at center, shaft along X).
    # The angled knurled grip segments (±0.18 to ±0.30 m) cross y = 0.00 at exact x = ±0.24 m
    # at a ~20 deg ergonomic camber so the shaft stays seated inside the palm crease with zero
    # pass-through on the back of the hand.
    pts = [
        Vector((-0.41,  0.000, 0.0)),
        Vector((-0.35,  0.000, 0.0)),
        Vector((-0.30,  0.022, 0.0)),
        Vector((-0.18, -0.022, 0.0)),
        Vector((-0.08,  0.015, 0.0)),
        Vector(( 0.00,  0.015, 0.0)),
        Vector(( 0.08,  0.015, 0.0)),
        Vector(( 0.18, -0.022, 0.0)),
        Vector(( 0.30,  0.022, 0.0)),
        Vector(( 0.35,  0.000, 0.0)),
        Vector(( 0.41,  0.000, 0.0)),
    ]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        seg = b - a
        mid = 0.5 * (a + b)
        quat = Vector((0.0, 0.0, 1.0)).rotation_difference(seg.normalized())
        mat = knurl if i in (2, 7) else steel
        r = 0.0143 if mat == knurl else 0.014
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=20, radius=r, depth=seg.length, location=mid
        )
        cyl = bpy.context.active_object
        cyl.name = f"EzSeg_{i}"
        cyl.rotation_mode = "QUATERNION"
        cyl.rotation_quaternion = quat
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        cyl.data.materials.append(mat)
        for p in cyl.data.polygons:
            p.use_smooth = True
        parts.append(cyl)

        if 0 < i < len(pts) - 1:
            bpy.ops.mesh.primitive_uv_sphere_add(
                segments=14, ring_count=10, radius=0.0143, location=a
            )
            sp = bpy.context.active_object
            sp.name = f"EzJoint_{i}"
            sp.data.materials.append(steel)
            for p in sp.data.polygons:
                p.use_smooth = True
            parts.append(sp)

    # Compact 50 mm sleeves + 25 lb (310 mm) rubber plates
    for sgn in (-1.0, 1.0):
        parts.append(add_cylinder_x(f"EzFlange_{sgn}", sgn * 0.420, 0.024, 0.036, 20, steel, bevel_width=0.003))
        parts.append(add_cylinder_x(f"EzSleeve_{sgn}", sgn * 0.515, 0.175, 0.024, 20, steel, bevel_width=0.002))
        parts.append(add_cylinder_x(f"EzPlate_{sgn}", sgn * 0.460, 0.044, 0.155, 32, rubber, bevel_width=0.006))
        parts.append(add_cylinder_x(f"EzHub_{sgn}", sgn * 0.460, 0.048, 0.044, 20, steel, bevel_width=0.002))
        parts.append(add_cylinder_x(f"EzLock_{sgn}", sgn * 0.502, 0.032, 0.034, 18, collar, bevel_width=0.003))

    join_and_export(parts, OUT_DIR / "ez_bar.glb", "EzCurlBar")


def build_pullup_bar() -> None:
    clear_scene()
    frame = make_material("RigSteel", (0.14, 0.15, 0.18, 1.0), metallic=0.55, roughness=0.50)
    grip = make_material("RigGrip", (0.28, 0.30, 0.34, 1.0), metallic=0.70, roughness=0.45)
    rubber = make_material("RigFoot", (0.08, 0.09, 0.10, 1.0), metallic=0.0, roughness=0.88)

    parts = []
    # Main horizontal pull-up crossbar at z = 2.15 m (32 mm diameter, 1.24 m span)
    parts.append(add_cylinder_x("PullupCrossbar", 0.0, 1.24, 0.016, 24, grip, z_center=2.15))
    # Rear stabilizer top crossbeam at y = +0.42 m, z = 2.15 m
    parts.append(add_box("TopRearBeam", (0.0, 0.42, 2.15), (1.28, 0.055, 0.055), frame, bevel_width=0.004))

    for sgn in (-1.0, 1.0):
        x_u = sgn * 0.62
        # Vertical 60x60 mm steel uprights (set back at y = +0.42 m so front view is unobstructed)
        parts.append(add_box(f"Upright_{sgn}", (x_u, 0.42, 1.08), (0.060, 0.060, 2.16), frame, bevel_width=0.004))
        # Cantilever top arms reaching forward from uprights (y=+0.42) to crossbar (y=0.0)
        parts.append(add_box(f"TopArm_{sgn}", (x_u, 0.21, 2.15), (0.055, 0.46, 0.055), frame, bevel_width=0.004))
        # Angled gusset brace under cantilever arm
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x_u, 0.30, 1.98))
        gusset = bpy.context.active_object
        gusset.name = f"Gusset_{sgn}"
        gusset.scale = (0.042, 0.32, 0.042)
        gusset.rotation_euler = (math.radians(-42.0), 0.0, 0.0)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        gusset.data.materials.append(frame)
        parts.append(gusset)
        # Floor base rails grounded cleanly at z = 0.0
        parts.append(add_box(f"BaseRail_{sgn}", (x_u, 0.22, 0.028), (0.065, 0.86, 0.056), frame, bevel_width=0.004))
        parts.append(add_box(f"FrontCap_{sgn}", (x_u, -0.21, 0.028), (0.072, 0.040, 0.058), rubber, bevel_width=0.004))
        parts.append(add_box(f"RearCap_{sgn}", (x_u, 0.65, 0.028), (0.072, 0.040, 0.058), rubber, bevel_width=0.004))

    parts.append(add_box("RearFloorTie", (0.0, 0.56, 0.028), (1.24, 0.055, 0.050), frame, bevel_width=0.004))

    join_and_export(parts, OUT_DIR / "pullup_bar.glb", "PullupRig")


def build_incline_bench() -> None:
    clear_scene()
    pad_mat = make_material("IncLeather", (0.12, 0.13, 0.15, 1.0), metallic=0.0, roughness=0.72)
    frame_mat = make_material("IncSteel", (0.20, 0.22, 0.26, 1.0), metallic=0.65, roughness=0.42)
    rubber_mat = make_material("IncRubber", (0.08, 0.09, 0.10, 1.0), metallic=0.0, roughness=0.88)

    parts = []
    parts.append(add_box("IncBaseBeam", (0.0, 0.06, 0.16), (0.070, 1.06, 0.065), frame_mat, bevel_width=0.004))
    parts.append(add_box("IncFrontPost", (0.0, -0.22, 0.27), (0.065, 0.065, 0.24), frame_mat, bevel_width=0.004))
    parts.append(add_box("IncRearPost", (0.0, 0.44, 0.30), (0.065, 0.065, 0.32), frame_mat, bevel_width=0.004))
    parts.append(add_box("IncFrontFoot", (0.0, -0.44, 0.025), (0.40, 0.075, 0.050), frame_mat, bevel_width=0.004))
    parts.append(add_box("IncRearFoot", (0.0, 0.56, 0.025), (0.50, 0.075, 0.050), frame_mat, bevel_width=0.004))
    for x_c in (-0.20, 0.20):
        parts.append(add_box(f"IncFrontCap_{x_c}", (x_c, -0.44, 0.026), (0.036, 0.082, 0.052), rubber_mat, bevel_width=0.004))
    for x_c in (-0.25, 0.25):
        parts.append(add_box(f"IncRearCap_{x_c}", (x_c, 0.56, 0.026), (0.036, 0.082, 0.052), rubber_mat, bevel_width=0.004))

    # Compact saddle seat pad (narrower & shorter so thighs/knees clear cleanly)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.18, 0.42))
    seat = bpy.context.active_object
    seat.name = "IncSeatPad"
    seat.scale = (0.20, 0.24, 0.055)
    seat.rotation_euler = (math.radians(-6.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    mod = seat.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = 0.012
    mod.segments = 2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    seat.data.materials.append(pad_mat)
    for p in seat.data.polygons:
        p.use_smooth = True
    parts.append(seat)

    # Backrest pad angled at 35 deg incline
    inc_rad = math.radians(35.0)
    back_len = 0.84
    back_center = (
        0.0,
        -0.02 + 0.5 * back_len * math.cos(inc_rad),
        0.43 + 0.5 * back_len * math.sin(inc_rad),
    )
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=back_center)
    back = bpy.context.active_object
    back.name = "IncBackPad"
    back.scale = (0.29, back_len, 0.065)
    back.rotation_euler = (inc_rad, 0.0, 0.0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    mod = back.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = 0.012
    mod.segments = 2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    back.data.materials.append(pad_mat)
    for p in back.data.polygons:
        p.use_smooth = True
    parts.append(back)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.42, 0.56))
    strut = bpy.context.active_object
    strut.name = "IncBackStrut"
    strut.scale = (0.050, 0.050, 0.44)
    strut.rotation_euler = (math.radians(-22.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    strut.data.materials.append(frame_mat)
    parts.append(strut)

    join_and_export(parts, OUT_DIR / "incline_bench.glb", "InclineBench")


def build_weight_plate() -> None:
    clear_scene()
    rubber = make_material("PlateRubber", (0.11, 0.12, 0.14, 1.0), metallic=0.0, roughness=0.80)
    steel = make_material("PlateHub", (0.58, 0.61, 0.65, 1.0), metallic=0.82, roughness=0.34)
    accent = make_material("PlateAccent", (0.22, 0.46, 0.85, 1.0), metallic=0.05, roughness=0.55)

    parts = []
    # Main 450 mm Olympic plate disc (oriented flat in X-Z plane so two hands grip left/right edges)
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=36,
        radius=0.225,
        depth=0.044,
        location=(0.0, 0.0, 0.0),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    disc = bpy.context.active_object
    disc.name = "PlateDisc"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    mod = disc.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = 0.008
    mod.segments = 2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    disc.data.materials.append(rubber)
    for p in disc.data.polygons:
        p.use_smooth = True
    parts.append(disc)

    bpy.ops.mesh.primitive_torus_add(
        major_segments=36,
        minor_segments=12,
        major_radius=0.212,
        minor_radius=0.012,
        location=(0.0, 0.0, 0.0),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    rim = bpy.context.active_object
    rim.name = "PlateRim"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    rim.data.materials.append(accent)
    for p in rim.data.polygons:
        p.use_smooth = True
    parts.append(rim)

    bpy.ops.mesh.primitive_cylinder_add(
        vertices=24,
        radius=0.056,
        depth=0.048,
        location=(0.0, 0.0, 0.0),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    hub = bpy.context.active_object
    hub.name = "PlateHub"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    hub.data.materials.append(steel)
    for p in hub.data.polygons:
        p.use_smooth = True
    parts.append(hub)

    join_and_export(parts, OUT_DIR / "weight_plate.glb", "WeightPlate")


def build_decline_bench() -> None:
    clear_scene()
    pad_mat = make_material("DecLeather", (0.12, 0.13, 0.15, 1.0), metallic=0.0, roughness=0.72)
    frame_mat = make_material("DecSteel", (0.20, 0.22, 0.26, 1.0), metallic=0.65, roughness=0.42)
    rubber_mat = make_material("DecRubber", (0.08, 0.09, 0.10, 1.0), metallic=0.0, roughness=0.88)
    foam_mat = make_material("DecFoam", (0.16, 0.17, 0.20, 1.0), metallic=0.0, roughness=0.85)

    parts = []
    # Main spine & floor stabilizers grounded cleanly at z = 0
    parts.append(add_box("DecBaseBeam", (0.0, 0.05, 0.16), (0.070, 1.08, 0.065), frame_mat, bevel_width=0.004))
    parts.append(add_box("DecFrontPost", (0.0, -0.36, 0.30), (0.065, 0.065, 0.42), frame_mat, bevel_width=0.004))
    parts.append(add_box("DecRearPost", (0.0, 0.46, 0.16), (0.065, 0.065, 0.22), frame_mat, bevel_width=0.004))
    parts.append(add_box("DecFrontFoot", (0.0, -0.44, 0.025), (0.42, 0.075, 0.050), frame_mat, bevel_width=0.004))
    parts.append(add_box("DecRearFoot", (0.0, 0.54, 0.025), (0.48, 0.075, 0.050), frame_mat, bevel_width=0.004))
    for x_c in (-0.21, 0.21):
        parts.append(add_box(f"DecFrontCap_{x_c}", (x_c, -0.44, 0.026), (0.036, 0.082, 0.052), rubber_mat, bevel_width=0.004))
    for x_c in (-0.24, 0.24):
        parts.append(add_box(f"DecRearCap_{x_c}", (x_c, 0.54, 0.026), (0.036, 0.082, 0.052), rubber_mat, bevel_width=0.004))

    # Decline pad: slopes down toward head (+Y) at -16 deg (hips high at y=-0.30 z=0.52, head at y=+0.55 z=0.28)
    dec_rad = math.radians(-16.0)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.12, 0.40))
    pad = bpy.context.active_object
    pad.name = "DecPad"
    pad.scale = (0.30, 1.06, 0.065)
    pad.rotation_euler = (dec_rad, 0.0, 0.0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    mod = pad.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = 0.012
    mod.segments = 2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    pad.data.materials.append(pad_mat)
    for p in pad.data.polygons:
        p.use_smooth = True
    parts.append(pad)

    # Padded knee-crook top roller & forward-offset ankle-lock bottom roller
    parts.append(add_box("DecRollerPost", (0.0, -0.41, 0.36), (0.050, 0.050, 0.38), frame_mat, bevel_width=0.003))
    parts.append(add_box("DecRollerBotArm", (0.0, -0.49, 0.40), (0.044, 0.18, 0.044), frame_mat, bevel_width=0.003))
    parts.append(add_cylinder_x("DecRollerTop", 0.0, 0.44, 0.050, 20, foam_mat, bevel_width=0.008, y_center=-0.41, z_center=0.55))
    parts.append(add_cylinder_x("DecRollerBot", 0.0, 0.44, 0.045, 20, foam_mat, bevel_width=0.008, y_center=-0.57, z_center=0.40))

    join_and_export(parts, OUT_DIR / "decline_bench.glb", "DeclineBench")


def build_seated_bench() -> None:
    clear_scene()
    pad_mat = make_material("SeatLeather", (0.12, 0.13, 0.15, 1.0), metallic=0.0, roughness=0.72)
    frame_mat = make_material("SeatSteel", (0.20, 0.22, 0.26, 1.0), metallic=0.65, roughness=0.42)
    rubber_mat = make_material("SeatRubber", (0.08, 0.09, 0.10, 1.0), metallic=0.0, roughness=0.88)

    parts = []
    # Base & posts grounded at z = 0
    parts.append(add_box("SeatBaseBeam", (0.0, 0.04, 0.15), (0.070, 0.78, 0.065), frame_mat, bevel_width=0.004))
    parts.append(add_box("SeatFrontPost", (0.0, -0.22, 0.26), (0.065, 0.065, 0.30), frame_mat, bevel_width=0.004))
    parts.append(add_box("SeatRearPost", (0.0, 0.26, 0.42), (0.065, 0.065, 0.62), frame_mat, bevel_width=0.004))
    parts.append(add_box("SeatFrontFoot", (0.0, -0.32, 0.025), (0.42, 0.075, 0.050), frame_mat, bevel_width=0.004))
    parts.append(add_box("SeatRearFoot", (0.0, 0.38, 0.025), (0.48, 0.075, 0.050), frame_mat, bevel_width=0.004))
    for x_c in (-0.21, 0.21):
        parts.append(add_box(f"SeatFCap_{x_c}", (x_c, -0.32, 0.026), (0.036, 0.082, 0.052), rubber_mat, bevel_width=0.004))
    for x_c in (-0.24, 0.24):
        parts.append(add_box(f"SeatRCap_{x_c}", (x_c, 0.38, 0.026), (0.036, 0.082, 0.052), rubber_mat, bevel_width=0.004))

    # Flat seat pad (top at z = 0.45 m)
    parts.append(add_box("SeatPad", (0.0, -0.02, 0.418), (0.30, 0.42, 0.064), pad_mat, bevel_width=0.012))

    # 85-deg upright backrest pad behind seated lifter (y ~ +0.23, z = 0.46..1.16 m)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.23, 0.81))
    back = bpy.context.active_object
    back.name = "SeatBackPad"
    back.scale = (0.28, 0.065, 0.72)
    back.rotation_euler = (math.radians(-6.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    mod = back.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = 0.012
    mod.segments = 2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    back.data.materials.append(pad_mat)
    for p in back.data.polygons:
        p.use_smooth = True
    parts.append(back)

    join_and_export(parts, OUT_DIR / "seated_bench.glb", "SeatedBench")


def build_dip_bars() -> None:
    clear_scene()
    frame = make_material("DipSteel", (0.16, 0.17, 0.20, 1.0), metallic=0.60, roughness=0.45)
    grip = make_material("DipGrip", (0.08, 0.09, 0.11, 1.0), metallic=0.0, roughness=0.86)
    rubber = make_material("DipFoot", (0.08, 0.09, 0.10, 1.0), metallic=0.0, roughness=0.88)

    parts = []
    # Two parallel horizontal dip rails at x = ±0.30 m, z = 1.12 m, y = -0.34..+0.26 m
    for sgn in (-1.0, 1.0):
        x_r = sgn * 0.30
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=20,
            radius=0.019,
            depth=0.62,
            location=(x_r, -0.04, 1.12),
            rotation=(math.radians(90.0), 0.0, 0.0),
        )
        rail = bpy.context.active_object
        rail.name = f"DipRail_{sgn}"
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        rail.data.materials.append(grip)
        for p in rail.data.polygons:
            p.use_smooth = True
        parts.append(rail)

        # Front & rear vertical steel posts
        parts.append(add_box(f"DipPostF_{sgn}", (x_r, -0.32, 0.56), (0.052, 0.052, 1.12), frame, bevel_width=0.004))
        parts.append(add_box(f"DipPostR_{sgn}", (x_r, 0.24, 0.56), (0.052, 0.052, 1.12), frame, bevel_width=0.004))
        # Floor base runner grounded at z = 0
        parts.append(add_box(f"DipBase_{sgn}", (x_r, -0.04, 0.026), (0.060, 0.84, 0.052), frame, bevel_width=0.004))
        parts.append(add_box(f"DipCapF_{sgn}", (x_r, -0.46, 0.026), (0.068, 0.036, 0.054), rubber, bevel_width=0.004))
        parts.append(add_box(f"DipCapR_{sgn}", (x_r, 0.38, 0.026), (0.068, 0.036, 0.054), rubber, bevel_width=0.004))

    # Front cross-braces (flipped 180 deg to front posts so rear stays open for tucked legs)
    parts.append(add_box("DipFrontTieLow", (0.0, -0.32, 0.026), (0.60, 0.052, 0.048), frame, bevel_width=0.004))
    parts.append(add_box("DipFrontTieMid", (0.0, -0.32, 0.24), (0.60, 0.045, 0.045), frame, bevel_width=0.004))

    join_and_export(parts, OUT_DIR / "dip_bars.glb", "DipStation")


def build_plyo_box() -> None:
    clear_scene()
    wood = make_material("PlyoWood", (0.58, 0.44, 0.28, 1.0), metallic=0.0, roughness=0.72)
    top_mat = make_material("PlyoRubberTop", (0.11, 0.12, 0.14, 1.0), metallic=0.0, roughness=0.86)
    trim = make_material("PlyoTrim", (0.28, 0.22, 0.15, 1.0), metallic=0.0, roughness=0.78)

    parts = []
    # 50 cm (20") plyo box centered at y = -0.34 m, grounded at z = 0, top surface at z = 0.50 m
    parts.append(add_box("PlyoBody", (0.0, -0.34, 0.242), (0.60, 0.50, 0.484), wood, bevel_width=0.010))
    parts.append(add_box("PlyoTopMat", (0.0, -0.34, 0.492), (0.59, 0.49, 0.016), top_mat, bevel_width=0.005))
    # Recessed dark handle accents on left & right walls
    for sgn in (-1.0, 1.0):
        parts.append(add_box(f"PlyoHandle_{sgn}", (sgn * 0.302, -0.34, 0.34), (0.008, 0.14, 0.042), trim, bevel_width=0.003))

    join_and_export(parts, OUT_DIR / "plyo_box.glb", "PlyoBox")


def build_med_ball() -> None:
    clear_scene()
    rubber = make_material("MedBallRubber", (0.14, 0.15, 0.18, 1.0), metallic=0.0, roughness=0.78)
    accent = make_material("MedBallAccent", (0.86, 0.32, 0.18, 1.0), metallic=0.05, roughness=0.60)

    parts = []
    # 35 cm (14") slam/medicine ball centered at origin (attaches to prop_bar)
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=28, ring_count=18, radius=0.175, location=(0.0, 0.0, 0.0)
    )
    ball = bpy.context.active_object
    ball.name = "MedBallCore"
    ball.data.materials.append(rubber)
    for p in ball.data.polygons:
        p.use_smooth = True
    parts.append(ball)

    # Raised equator & meridian grip bands
    for rot in ((0.0, 0.0, 0.0), (math.radians(90.0), 0.0, 0.0)):
        bpy.ops.mesh.primitive_torus_add(
            major_segments=32,
            minor_segments=10,
            major_radius=0.174,
            minor_radius=0.008,
            location=(0.0, 0.0, 0.0),
            rotation=rot,
        )
        band = bpy.context.active_object
        band.name = f"MedBallBand_{rot[0]:.1f}"
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        band.data.materials.append(accent)
        for p in band.data.polygons:
            p.use_smooth = True
        parts.append(band)

    join_and_export(parts, OUT_DIR / "med_ball.glb", "MedicineBall")


def build_sled() -> None:
    clear_scene()
    frame = make_material("SledSteel", (0.14, 0.15, 0.18, 1.0), metallic=0.62, roughness=0.45)
    accent = make_material("SledRed", (0.76, 0.18, 0.16, 1.0), metallic=0.30, roughness=0.45)
    rubber = make_material("SledPlate", (0.10, 0.11, 0.13, 1.0), metallic=0.0, roughness=0.82)

    parts = []
    # Two floor ski runners in front of athlete (y = -0.44..-1.18 m, grounded at z = 0)
    for sgn in (-1.0, 1.0):
        parts.append(add_box(f"SledSki_{sgn}", (sgn * 0.26, -0.80, 0.022), (0.090, 0.78, 0.044), frame, bevel_width=0.006))
        # Vertical 42 mm push poles at y = -0.50 m, x = ±0.18 m, z = 0.06..1.18 m
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=18, radius=0.021, depth=1.12, location=(sgn * 0.18, -0.50, 0.62)
        )
        pole = bpy.context.active_object
        pole.name = f"SledPole_{sgn}"
        pole.data.materials.append(accent)
        for p in pole.data.polygons:
            p.use_smooth = True
        parts.append(pole)

    # Cross deck tray + center weight pin + stacked bumper plates
    parts.append(add_box("SledDeck", (0.0, -0.80, 0.070), (0.58, 0.54, 0.042), frame, bevel_width=0.005))
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.024, depth=0.44, location=(0.0, -0.84, 0.30))
    pin = bpy.context.active_object
    pin.name = "SledPin"
    pin.data.materials.append(frame)
    for p in pin.data.polygons:
        p.use_smooth = True
    parts.append(pin)

    for idx, z_p in enumerate((0.125, 0.185)):
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.220, depth=0.052, location=(0.0, -0.84, z_p))
        pl = bpy.context.active_object
        pl.name = f"SledPlate_{idx}"
        pl.data.materials.append(rubber)
        for p in pl.data.polygons:
            p.use_smooth = True
        parts.append(pl)

    join_and_export(parts, OUT_DIR / "sled.glb", "PushSled")


def build_cable_tower() -> None:
    clear_scene()
    frame = make_material("CabSteel", (0.16, 0.17, 0.21, 1.0), metallic=0.62, roughness=0.44)
    stack = make_material("CabStack", (0.10, 0.11, 0.13, 1.0), metallic=0.25, roughness=0.65)
    chrome = make_material("CabChrome", (0.64, 0.67, 0.72, 1.0), metallic=0.86, roughness=0.28)
    pin_mat = make_material("CabPin", (0.85, 0.20, 0.18, 1.0), metallic=0.10, roughness=0.45)

    parts = []
    # Positioned in front of the lifter at y = -1.05 m, grounded cleanly at z = 0
    y0 = -1.05
    parts.append(add_box("CabBase", (0.0, y0, 0.030), (0.64, 0.52, 0.060), frame, bevel_width=0.005))
    parts.append(add_box("CabTopCap", (0.0, y0, 2.16), (0.60, 0.44, 0.065), frame, bevel_width=0.005))
    for sgn in (-1.0, 1.0):
        parts.append(add_box(f"CabPost_{sgn}", (sgn * 0.25, y0, 1.10), (0.060, 0.070, 2.12), frame, bevel_width=0.004))
        bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.012, depth=2.04, location=(sgn * 0.10, y0, 1.10))
        rod = bpy.context.active_object
        rod.name = f"CabRod_{sgn}"
        rod.data.materials.append(chrome)
        for p in rod.data.polygons:
            p.use_smooth = True
        parts.append(rod)

    # Weight stack bricks (10 plates)
    for i in range(10):
        parts.append(add_box(f"CabBrick_{i}", (0.0, y0, 0.14 + i * 0.085), (0.36, 0.16, 0.068), stack, bevel_width=0.004))
    # Red selector pin
    parts.append(add_box("CabSelectorPin", (0.0, y0 + 0.10, 0.14 + 4 * 0.085), (0.026, 0.065, 0.026), pin_mat, bevel_width=0.003))

    # Front pulley trolley column & top/mid/low center pulley wheels
    parts.append(add_box("CabTrolleyPost", (0.0, y0 + 0.22, 1.10), (0.055, 0.055, 2.08), chrome, bevel_width=0.004))
    for name, z_p in (("TopPulley", 2.06), ("MidPulley", 1.08), ("LowPulley", 0.24)):
        parts.append(add_cylinder_x(name, 0.0, 0.036, 0.055, 20, frame, bevel_width=0.003, y_center=y0 + 0.26, z_center=z_p))

    # Dual outer mid-height swivel pulleys for chest presses (x = +-0.28, y = -0.81, z = 1.22)
    for sgn in (-1.0, 1.0):
        parts.append(add_box(f"CabSideArm_{sgn}", (sgn * 0.265, y0 + 0.12, 1.22), (0.042, 0.26, 0.042), frame, bevel_width=0.003))
        parts.append(add_cylinder_x(f"CabSidePulley_{sgn}", sgn * 0.28, 0.032, 0.048, 20, frame, bevel_width=0.003, y_center=y0 + 0.24, z_center=1.22))

    join_and_export(parts, OUT_DIR / "cable_tower.glb", "CableTower")


def build_cable_handle() -> None:
    clear_scene()
    grip = make_material("CabHandleGrip", (0.11, 0.12, 0.14, 1.0), metallic=0.0, roughness=0.84)
    steel = make_material("CabHandleSteel", (0.64, 0.67, 0.72, 1.0), metallic=0.86, roughness=0.28)

    parts = []
    # 28 mm knurled/rubberized D-handle grip bar centered at (0, 0, 0) along X
    parts.append(add_cylinder_x("CabGripBar", 0.0, 0.126, 0.014, 20, grip, bevel_width=0.002))
    for sgn in (-1.0, 1.0):
        parts.append(add_cylinder_x(f"CabGripCap_{sgn}", sgn * 0.065, 0.010, 0.017, 18, steel, bevel_width=0.002))
    # Compact central steel swivel D-ring / carabiner eye
    bpy.ops.mesh.primitive_torus_add(
        major_segments=20,
        minor_segments=10,
        major_radius=0.022,
        minor_radius=0.0045,
        location=(0.0, 0.0, 0.024),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    ring = bpy.context.active_object
    ring.name = "CabHandleRing"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    ring.data.materials.append(steel)
    for p in ring.data.polygons:
        p.use_smooth = True
    parts.append(ring)

    join_and_export(parts, OUT_DIR / "cable_handle.glb", "CableHandle")


def build_cable_line() -> None:
    clear_scene()
    cable_mat = make_material("CabSteelWire", (0.48, 0.51, 0.56, 1.0), metallic=0.78, roughness=0.38)

    # 1.0 m coated steel cable along +Z from z=0.0 to z=1.0 (stretched along bone +Y by prop_cable.L/R)
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=12,
        radius=0.0038,
        depth=1.0,
        location=(0.0, 0.0, 0.5),
    )
    wire = bpy.context.active_object
    wire.name = "CableWire"
    wire.data.materials.append(cable_mat)
    for p in wire.data.polygons:
        p.use_smooth = True

    join_and_export([wire], OUT_DIR / "cable_line.glb", "CableLine")


def build_lat_bar() -> None:
    clear_scene()
    steel = make_material("LatSteel", (0.58, 0.61, 0.66, 1.0), metallic=0.84, roughness=0.32)
    grip = make_material("LatGrip", (0.12, 0.13, 0.16, 1.0), metallic=0.0, roughness=0.84)

    parts = []
    # 1.15 m wide lat pulldown / cable bar centered at (0, 0, 0) along X (attaches to prop_bar)
    parts.append(add_cylinder_x("LatCenterShaft", 0.0, 0.72, 0.015, 22, steel))
    # Center swivel eyelet on top of bar
    bpy.ops.mesh.primitive_torus_add(
        major_segments=20,
        minor_segments=10,
        major_radius=0.024,
        minor_radius=0.006,
        location=(0.0, 0.0, 0.030),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    eye = bpy.context.active_object
    eye.name = "LatSwivelEye"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    eye.data.materials.append(steel)
    for p in eye.data.polygons:
        p.use_smooth = True
    parts.append(eye)

    # Angled outer rubberized grip handles (22 deg downward sweep)
    for sgn in (-1.0, 1.0):
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=14, ring_count=10, radius=0.0155, location=(sgn * 0.36, 0.0, 0.0)
        )
        joint = bpy.context.active_object
        joint.name = f"LatJoint_{sgn}"
        joint.data.materials.append(steel)
        for p in joint.data.polygons:
            p.use_smooth = True
        parts.append(joint)

        bpy.ops.mesh.primitive_cylinder_add(
            vertices=20,
            radius=0.018,
            depth=0.24,
            location=(sgn * 0.47, 0.0, -0.044),
            rotation=(0.0, math.radians(90.0 + sgn * 22.0), 0.0),
        )
        handle = bpy.context.active_object
        handle.name = f"LatGrip_{sgn}"
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        handle.data.materials.append(grip)
        for p in handle.data.polygons:
            p.use_smooth = True
        parts.append(handle)

    join_and_export(parts, OUT_DIR / "lat_bar.glb", "LatPulldownBar")


def main() -> None:
    build_barbell()
    build_dumbbell()
    build_bench()
    build_kettlebell()
    build_ez_bar()
    build_pullup_bar()
    build_incline_bench()
    build_weight_plate()
    build_decline_bench()
    build_seated_bench()
    build_dip_bars()
    build_plyo_box()
    build_med_ball()
    build_sled()
    build_cable_tower()
    build_cable_handle()
    build_cable_line()
    build_lat_bar()
    print("[build_props] DONE! (18 props exported)")


if __name__ == "__main__":
    main()

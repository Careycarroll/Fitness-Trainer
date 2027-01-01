#!/usr/bin/env python3
"""
Inspect Z-Anatomy's Startup.blend collections and muscle object names headlessly,
writing a clean JSON inventory to `tools/3d_source/z_anatomy/inventory.json`.
"""

import json
from pathlib import Path
import bpy

SCRIPT_DIR = Path(__file__).resolve().parent
ZA_DIR = SCRIPT_DIR / "z_anatomy"
OUT_JSON = ZA_DIR / "inventory.json"


def walk_collection(col, prefix=""):
    path = f"{prefix}/{col.name}" if prefix else col.name
    entries = []
    meshes = [o for o in col.objects if o.type == "MESH"]
    entries.append(
        {
            "collection": path,
            "mesh_count": len(meshes),
            "poly_count": sum(len(o.data.polygons) for o in meshes),
            "sample_names": [o.name for o in meshes[:15]],
            "all_names": [o.name for o in meshes] if "musc" in path.lower() or "myo" in path.lower() or "tendon" in path.lower() else [],
        }
    )
    for child in col.children:
        entries.extend(walk_collection(child, path))
    return entries


def main():
    blend_candidates = list(ZA_DIR.rglob("*.blend"))
    if not blend_candidates:
        raise FileNotFoundError(f"No .blend file found under {ZA_DIR}")
    blend_path = sorted(blend_candidates, key=lambda p: p.stat().st_size, reverse=True)[0]
    print(f"[inspect_zanatomy] Opening {blend_path} ({blend_path.stat().st_size / 1e6:.1f} MB)", flush=True)

    bpy.ops.wm.open_mainfile(filepath=str(blend_path))
    inv = walk_collection(bpy.context.scene.collection)

    # Compute overall mesh bounding box
    all_meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    summary = {
        "blend_path": str(blend_path),
        "total_mesh_objects": len(all_meshes),
        "total_polygons": sum(len(o.data.polygons) for o in all_meshes),
        "collections": inv,
    }
    OUT_JSON.write_text(json.dumps(summary, indent=2))
    print(f"[inspect_zanatomy] Wrote {OUT_JSON} ({len(all_meshes)} meshes, {summary['total_polygons']:,} polys)", flush=True)
    for c in inv:
        if c["mesh_count"] > 0:
            print(f"  {c['collection']:55s} | {c['mesh_count']:4d} meshes | {c['poly_count']:8,d} polys", flush=True)


if __name__ == "__main__":
    main()

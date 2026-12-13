#!/usr/bin/env python3
"""
Wave 10 Master Map Builder:
  - Pure Python fast mode: `python3 build_all.py --spec-only` (< 0.2s, writes map_specs.json for audit_maps.py)
  - Full Headless Blender export: `blender --background --python build_all.py` (exports all 6 .snapmesh + map_specs.json)
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

from map_oilyard import build_oilyard
from map_concourse import build_concourse
from map_boneyard import build_boneyard

REPO_ROOT = "/Users/daleblack/Documents/dev/GroupTherapyOrg/play-snapshot"
MESH_OUT = os.path.join(REPO_ROOT, "static", "assets", "meshes")
SPEC_OUT_SCRATCH = os.path.join(HERE, "map_specs_wave10.json")
SPEC_OUT_REPO = os.path.join(REPO_ROOT, "tools", "blender", "map_specs.json")


def main():
    spec_only = "--spec-only" in sys.argv
    only_map = None
    for arg in sys.argv:
        if arg.startswith("--only="):
            only_map = arg.split("=", 1)[1]

    builders = [
        ("oilyard", build_oilyard),
        ("concourse", build_concourse),
        ("boneyard", build_boneyard),
    ]

    all_specs = {}
    for name, fn in builders:
        if only_map and name != only_map:
            continue
        m, spec = fn(spec_only=spec_only)
        all_specs[name] = spec
        print(f"[Wave10] Built {name}: {len(spec['colliders'])} colliders, {len(spec['waypoints'])} WPs, {len(spec['nav_edges'])} edges")
        if not spec_only:
            props_path = os.path.join(MESH_OUT, f"{name}_props.snapmesh")
            ext_path = os.path.join(MESH_OUT, f"{name}_exterior.snapmesh")
            m.b.export(
                props_path,
                bvh_ao=True,
                ao_rays=14,
                verify_inner_terrain=True,
                inner_hx=spec["arena_hx"] - 0.2,
                inner_hz=spec["arena_hz"] - 0.2,
            )
            m.ext.export(
                ext_path,
                bvh_ao=True,
                ao_rays=10,
                verify_exterior_terrain=True,
            )

    if only_map and os.path.exists(SPEC_OUT_SCRATCH):
        with open(SPEC_OUT_SCRATCH, "r") as f:
            existing = json.load(f)
        merged_maps = existing.get("maps", {})
        merged_maps.update(all_specs)
        all_specs = merged_maps

    payload = {
        "version": 2,
        "collider_format": "[x0, x1, y0, y1, z0, z1, mat]",
        "nav_edge_indexing": "0-based",
        "maps": all_specs,
    }
    with open(SPEC_OUT_SCRATCH, "w") as f:
        json.dump(payload, f, indent=2)
    print(f"[Wave10] Wrote {SPEC_OUT_SCRATCH}")
    if not spec_only:
        with open(SPEC_OUT_REPO, "w") as f:
            json.dump(payload, f, indent=2)
        print(f"[Wave10] Synced {SPEC_OUT_REPO}")


if __name__ == "__main__":
    main()

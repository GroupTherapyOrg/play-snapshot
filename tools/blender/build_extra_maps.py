"""
build_extra_maps.py - Headless Blender 5.3+ clean-room generator for 2 NEW classic-inspired maps
for PLAY.SNAPSHOT (play.snapshot.show):
  1. CONCOURSE (MW2 Terminal-inspired sunlit airport concourse, mezzanine, jetbridge & parked airliner)
     -> static/assets/meshes/concourse_props.snapmesh
     -> static/assets/meshes/concourse_exterior.snapmesh
  2. BONEYARD  (MW2 Scrapyard-inspired desert aircraft boneyard, twin hangars & broken fuselages)
     -> static/assets/meshes/boneyard_props.snapmesh
     -> static/assets/meshes/boneyard_exterior.snapmesh
  3. Exact 1:1 collider, spawn, Domination flag, and navgraph JSON:
     -> tools/blender/map_specs.json

All playable geometry fits inside X in [-21, 21], Z in [-21, 21] for crisp 48m shadow frustum coverage,
with grounded Y = 0 playable floor (hard verified: 100% of inner floor tris have ny > 0.9).

Run via:
  blender --background --python tools/blender/build_extra_maps.py
"""

import json
import math
import os
import sys
import bmesh
from mathutils import Matrix, Vector, noise

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from snapmesh_export import SnapMeshBuilder

OUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "static", "assets", "meshes"))
SPEC_PATH = os.path.join(SCRIPT_DIR, "map_specs.json")
os.makedirs(OUT_DIR, exist_ok=True)

# Material IDs matching SnapWebGPU WGSL PBR shader & 11-layer 512x512 PBR texture arrays
MAT_SAND    = 1   # layer_0: Desert Sand & Dry Gravel
MAT_CONC    = 2   # layer_1: Weathered Cast Concrete / Terrazzo / Asphalt
MAT_RUST    = 3   # layer_2: Corrugated Rusted Steel
MAT_HAZARD  = 4   # layer_3: Chipped Industrial Hazard Enamel
MAT_STEEL   = 5   # layer_4: Structural Industrial Steel / Aluminum Fuselage
MAT_OLIVE   = 6   # layer_2: Corrugated Olive Container / Crate
MAT_BLUE    = 8   # layer_2: Corrugated Blue / Navy Accent Panel
MAT_INVIS   = 9   # SnapSim collider-only solid AABB (rendered by detailed Blender mesh)
MAT_GUNMET  = 10  # layer_5: Parkerized Brushed Gunmetal
MAT_CLOTH   = 11  # layer_6: Fabric / Rubber Tires / Luggage
MAT_BRASS   = 12  # layer_7: Brushed Brass / Chrome Trim
MAT_GLASS   = 13  # layer_7: Tinted Airport / Cockpit Glass
MAT_WOOD    = 14  # layer_8: Weathered Industrial Timber / Crates / Pallets
MAT_DRUM    = 15  # layer_9: Smooth Painted Industrial Steel (drums, vehicles, nacelles)
MAT_POLYMER = 16  # layer_10: Matte Tactical Polymer / Molded Plastic
MAT_ARCH    = 17  # Clean modern painted aluminum / brushed architectural laminate
MAT_STRUCT  = 18  # Weathered brushed aircraft aluminum & clean structural steel (zero red rust / rivets)
MAT_EMISS   = 20  # Linear HDR emissive

# Convert world (x, y, z) -> exporter Z-mirrored coords so export() negates Z back to exact world Z
W = lambda x, y, z: (x, y, -z)


def _smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / max(1e-6, e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


class MapSpecRecorder:
    """Tracks exact [x0, x1, y0, y1, z0, z1, mat] colliders in 1:1 parity with Blender meshes."""
    def __init__(self, name):
        self.name = name
        self.colliders = []
        self.collider_labels = []

    def add_aabb(self, x0, x1, y0, y1, z0, z1, mat, label=""):
        x0, x1 = round(min(x0, x1), 3), round(max(x0, x1), 3)
        y0, y1 = round(min(y0, y1), 3), round(max(y0, y1), 3)
        z0, z1 = round(min(z0, z1), 3), round(max(z0, z1), 3)
        assert (x1 - x0) > 1e-4 and (y1 - y0) > 1e-4 and (z1 - z0) > 1e-4, f"Degenerate AABB {label}"
        self.colliders.append([x0, x1, y0, y1, z0, z1, int(mat)])
        self.collider_labels.append(label)

    def add_box_mesh_and_aabb(self, b, x0, x1, y0, y1, z0, z1, color, mesh_mat, col_mat=None,
                              bevel=0.02, segments=1, sink_y=0.0, label=""):
        """Create a Blender box and its exact 1:1 SnapSim AABB collider simultaneously."""
        if col_mat is None:
            col_mat = mesh_mat
        cx = 0.5 * (x0 + x1)
        cy_vis = 0.5 * ((y0 - sink_y) + y1)
        cz = 0.5 * (z0 + z1)
        hx = 0.5 * (x1 - x0)
        hy_vis = 0.5 * (y1 - (y0 - sink_y))
        hz = 0.5 * (z1 - z0)
        b.add_box(W(cx, cy_vis, cz), (hx, hy_vis, hz), color, mesh_mat, bevel=bevel, segments=segments)
        self.add_aabb(x0, x1, y0, y1, z0, z1, col_mat, label=label)

    def add_stepped_ramp_colliders(self, x0, x1, z_start, z_end, y0, y1, steps, mat=MAT_INVIS, axis='Z', label="ramp"):
        """
        Add smooth walkable stepped AABB slabs with rise <= 0.32m (well below IW4_STEP_SIZE=0.4572m)
        so both players and bots walk seamlessly up/down ramps, escalators, and stairs.
        """
        for i in range(steps):
            t0 = i / float(steps)
            t1 = (i + 1) / float(steps)
            step_top = y0 + (y1 - y0) * t1
            step_bot = max(0.0, step_top - 0.36) if i > 0 else y0
            if axis == 'Z':
                za = z_start + (z_end - z_start) * t0
                zb = z_start + (z_end - z_start) * t1
                self.add_aabb(x0, x1, step_bot, step_top, min(za, zb), max(za, zb), mat, label=f"{label}_s{i}")
            else:
                xa = x0 + (x1 - x0) * t0
                xb = x0 + (x1 - x0) * t1
                self.add_aabb(min(xa, xb), max(xa, xb), step_bot, step_top, z_start, z_end, mat, label=f"{label}_s{i}")


def _add_sloped_ramp_visual(b, x0, x1, z_start, z_end, y0, y1, steps, color, mat_id, rail_color, axis='Z'):
    """Render clean sloped escalator/staircase treads + side stringer balustrades matching exact step heights."""
    for i in range(steps):
        t0 = i / float(steps)
        t1 = (i + 1) / float(steps)
        top_y = y0 + (y1 - y0) * t1
        bot_y = max(0.0, y0 + (y1 - y0) * t0 - 0.14) if i > 0 else (y0 - 0.06)
        if axis == 'Z':
            za = z_start + (z_end - z_start) * t0
            zb = z_start + (z_end - z_start) * t1
            b.add_box(W(0.5 * (x0 + x1), 0.5 * (bot_y + top_y), 0.5 * (za + zb)),
                      (0.5 * (x1 - x0), 0.5 * (top_y - bot_y), 0.5 * abs(zb - za) + 0.02),
                      color, mat_id, bevel=0.012, segments=1)
        else:
            xa = x0 + (x1 - x0) * t0
            xb = x0 + (x1 - x0) * t1
            b.add_box(W(0.5 * (xa + xb), 0.5 * (bot_y + top_y), 0.5 * (z_start + z_end)),
                      (0.5 * abs(xb - xa) + 0.02, 0.5 * (top_y - bot_y), 0.5 * abs(z_end - z_start)),
                      color, mat_id, bevel=0.012, segments=1)

    # Sloped side handrail tubes along both sides
    if axis == 'Z':
        for rx in (x0 + 0.06, x1 - 0.06):
            b.add_cyl(W(rx, y0 + 0.92, z_start), W(rx, y1 + 0.92, z_end), 0.042, 0.042, segs=8, color=rail_color, mat_id=MAT_STEEL)
            b.add_cyl(W(rx, y0 + 0.45, z_start), W(rx, y1 + 0.45, z_end), 0.032, 0.032, segs=6, color=rail_color, mat_id=MAT_STEEL)
            for k in range(4):
                tk = k / 3.0
                zk = z_start + (z_end - z_start) * tk
                yk = y0 + (y1 - y0) * tk
                b.add_cyl(W(rx, yk, zk), W(rx, yk + 0.92, zk), 0.028, 0.028, segs=6, color=rail_color, mat_id=MAT_STEEL)
    else:
        for rz in (z_start + 0.06, z_end - 0.06):
            b.add_cyl(W(x0, y0 + 0.92, rz), W(x1, y1 + 0.92, rz), 0.042, 0.042, segs=8, color=rail_color, mat_id=MAT_STEEL)
            b.add_cyl(W(x0, y0 + 0.45, rz), W(x1, y1 + 0.45, rz), 0.032, 0.032, segs=6, color=rail_color, mat_id=MAT_STEEL)
            for k in range(4):
                tk = k / 3.0
                xk = x0 + (x1 - x0) * tk
                yk = y0 + (y1 - y0) * tk
                b.add_cyl(W(xk, yk, rz), W(xk, yk + 0.92, rz), 0.028, 0.028, segs=6, color=rail_color, mat_id=MAT_STEEL)


def _add_weather_fn(base_rgb, top_y=4.0, dust=0.14):
    br, bg, bb = base_rgb
    def fn(co, n):
        n1 = noise.noise(co * 0.42 + Vector((1.3, 0.7, 2.9)))
        h_t = min(1.0, max(0.0, co.y / max(0.2, top_y)))
        b_d = max(0.0, 1.0 - h_t * 3.0) * dust
        f = 1.0 + 0.06 * n1 - b_d
        return (min(1.0, max(0.08, br * f)), min(1.0, max(0.08, bg * f)), min(1.0, max(0.08, bb * f)))
    return fn


def _add_distant_plane_silhouette(b, cx, cz, base_y, yaw=0.0, scale=1.0, body_col=(0.82, 0.83, 0.85), tail_col=(0.20, 0.34, 0.54), tail_mat=MAT_ARCH):
    """Low-poly distant parked commercial airliner silhouette for airport/boneyard exterior backdrops."""
    ca, sa = math.cos(yaw), math.sin(yaw)
    def P(lx, ly, lz):
        wx = cx + (lx * ca - lz * sa) * scale
        wz = cz + (lx * sa + lz * ca) * scale
        return W(wx, base_y + ly * scale, wz)

    # Fuselage tube + tapered nose & tail
    b.add_cyl(P(0, 2.2, -11.0), P(0, 2.2, 10.0), 1.65 * scale, 1.65 * scale, segs=12, color=body_col, mat_id=MAT_STEEL)
    b.add_cyl(P(0, 2.2, -11.0), P(0, 1.85, -15.5), 1.65 * scale, 0.25 * scale, segs=10, color=body_col, mat_id=MAT_STEEL)
    b.add_cyl(P(0, 2.2,  10.0), P(0, 2.85,  15.5), 1.65 * scale, 0.30 * scale, segs=10, color=body_col, mat_id=MAT_STEEL)
    # Swept main wings
    b.add_box(P(-8.5, 1.9, 0.5), (8.0 * scale, 0.22 * scale, 2.2 * scale), body_col, MAT_STEEL, rot_xyz=(0, -yaw + 0.26, 0))
    b.add_box(P( 8.5, 1.9, 0.5), (8.0 * scale, 0.22 * scale, 2.2 * scale), body_col, MAT_STEEL, rot_xyz=(0, -yaw - 0.26, 0))
    # Tail fin & horizontal stabilizers
    b.add_box(P(0, 5.4, 12.6), (0.22 * scale, 3.0 * scale, 2.0 * scale), tail_col, tail_mat, rot_xyz=(0.25, -yaw, 0))
    b.add_box(P(0, 2.8, 13.4), (4.6 * scale, 0.16 * scale, 1.2 * scale), body_col, MAT_STEEL, rot_xyz=(0, -yaw, 0))
    # Twin under-wing engines
    for sx in (-4.8, 4.8):
        b.add_cyl(P(sx, 1.35, -1.8), P(sx, 1.35, 1.2), 0.72 * scale, 0.65 * scale, segs=10, color=(0.35, 0.37, 0.40), mat_id=MAT_DRUM)



def _add_oriented_box(b, center_w, bx, by, bz, half_size, color, mat_id=MAT_STEEL,
                      bevel=0.0, segments=1, smooth_deg=42.0):
    """Add an oriented box in exact world space (converted via W()) with orthonormal basis (bx, by, bz)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    sx, sy, sz = half_size
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    if bevel > 0.0:
        max_b = min(sx, sy, sz) * 0.45
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=min(bevel, max_b),
            segments=segments,
            profile=0.5,
            affect='EDGES',
            clamp_overlap=True,
        )
    # Build transform directly in exporter (Z-mirrored) coordinates
    cx, cy, cz = center_w
    ex = Vector((bx[0], bx[1], -bx[2]))
    ey = Vector((by[0], by[1], -by[2]))
    ez = Vector((bz[0], bz[1], -bz[2]))
    m = Matrix((
        (ex.x, ey.x, ez.x,  cx),
        (ex.y, ey.y, ez.y,  cy),
        (ex.z, ey.z, ez.z, -cz),
        (0.0,  0.0,  0.0,  1.0),
    ))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    eff_smooth = max(smooth_deg, 55.0) if bevel > 0.0 else smooth_deg
    b._finalize_bm(bm, color, mat_id, eff_smooth)


def _add_airport_counter(b, spec, x0, x1, y0, y1, z0, z1, front_col, silver_col, lam_col,
                         col_mat, label="", add_monitors=True, facing="+Z"):
    """Modern architectural airport counter/kiosk with brushed silver toe-kick, navy body, warm laminate top."""
    cx = 0.5 * (x0 + x1)
    cz = 0.5 * (z0 + z1)
    hx = 0.5 * (x1 - x0)
    hz = 0.5 * (z1 - z0)
    h = y1 - y0
    # 1. Recessed brushed-silver toe-kick base
    tk_h = min(0.14, h * 0.14)
    b.add_box(W(cx, y0 + 0.5 * tk_h - 0.02, cz), (max(0.05, hx - 0.05), 0.5 * tk_h + 0.02, max(0.05, hz - 0.05)),
              silver_col, MAT_ARCH, bevel=0.01, segments=1)
    # 2. Main clean painted architectural body
    top_h = 0.08
    body_y0 = y0 + tk_h
    body_y1 = y1 - top_h
    b.add_box(W(cx, 0.5 * (body_y0 + body_y1), cz), (hx - 0.01, 0.5 * (body_y1 - body_y0), hz - 0.01),
              front_col, MAT_ARCH, bevel=0.018, segments=1)
    # 3. Beveled brushed-aluminum horizontal reveal band & vertical architectural panel dividers
    c_brushed = (0.65, 0.68, 0.72)
    b.add_box(W(cx, body_y0 + 0.52 * (body_y1 - body_y0), cz), (hx + 0.010, 0.024, hz + 0.010),
              c_brushed, MAT_STRUCT, bevel=0.006, segments=1)
    b.add_box(W(cx, body_y0 + 0.025, cz), (hx + 0.006, 0.018, hz + 0.006),
              (0.16, 0.18, 0.21), MAT_STRUCT)
    if (x1 - x0) >= (z1 - z0):
        n_div = max(2, int((x1 - x0) / 1.45))
        for di in range(1, n_div):
            dx = x0 + (x1 - x0) * (di / float(n_div))
            b.add_box(W(dx, 0.5 * (body_y0 + body_y1), cz), (0.016, 0.48 * (body_y1 - body_y0), hz + 0.006),
                      c_brushed, MAT_STRUCT)
    else:
        n_div = max(2, int((z1 - z0) / 1.45))
        for di in range(1, n_div):
            dz = z0 + (z1 - z0) * (di / float(n_div))
            b.add_box(W(cx, 0.5 * (body_y0 + body_y1), dz), (hx + 0.006, 0.48 * (body_y1 - body_y0), 0.016),
                      c_brushed, MAT_STRUCT)
    # 4. Warm off-white cantilevered laminate countertop + beveled brushed-aluminum bullnose edge trim
    b.add_box(W(cx, y1 - 0.5 * top_h, cz), (hx + 0.03, 0.5 * top_h, hz + 0.03),
              lam_col, MAT_ARCH, bevel=0.016, segments=2)
    b.add_box(W(cx, y1 - top_h - 0.014, cz), (hx + 0.036, 0.015, hz + 0.036),
              c_brushed, MAT_STRUCT, bevel=0.006, segments=1)
    # 5. Detailed sculpted check-in monitors, VESA stands, angled keyboards, mice & boarding-pass scanners
    if add_monitors:
        span_x = x1 - x0
        span_z = z1 - z0
        c_bezel = (0.12, 0.14, 0.17)
        c_key = (0.16, 0.18, 0.20)
        if span_x >= span_z:
            n_mon = max(1, min(3, int(span_x / 2.0)))
            fdir = 1.0 if facing == "+Z" else -1.0
            for mi in range(n_mon):
                t = (mi + 0.5) / float(n_mon)
                mx = x0 + 0.55 + (span_x - 1.10) * t if n_mon > 1 else cx
                # VESA weighted baseplate + angled aluminum neck + thin chamfered widescreen LCD bezel
                b.add_box(W(mx, y1 + 0.012, cz - fdir * 0.05), (0.11, 0.012, 0.085), silver_col, MAT_ARCH, bevel=0.004, segments=1)
                b.add_cyl(W(mx, y1 + 0.02, cz - fdir * 0.08), W(mx, y1 + 0.22, cz - fdir * 0.02), 0.022, 0.018, segs=8, color=silver_col, mat_id=MAT_ARCH)
                b.add_box(W(mx, y1 + 0.24, cz), (0.27, 0.16, 0.022), c_bezel, MAT_POLYMER, bevel=0.008, segments=1)
                # Glowing blue flight-manifest header + amber status row inside screen recess
                b.add_box(W(mx, y1 + 0.24, cz + fdir * 0.020), (0.235, 0.125, 0.005), (0.14, 0.36, 0.64), MAT_EMISS)
                b.add_box(W(mx, y1 + 0.315, cz + fdir * 0.024), (0.215, 0.020, 0.004), (0.95, 0.68, 0.18), MAT_EMISS)
                # Angled mechanical keyboard + mouse + barcode boarding-pass reader beside monitor
                b.add_box(W(mx - 0.04, y1 + 0.014, cz + fdir * 0.19), (0.18, 0.012, 0.068), c_key, MAT_POLYMER, bevel=0.004, segments=1, rot_xyz=(-fdir * 0.10, 0.0, 0.0))
                b.add_box(W(mx + 0.21, y1 + 0.014, cz + fdir * 0.19), (0.032, 0.014, 0.052), c_bezel, MAT_POLYMER, bevel=0.008, segments=1)
                b.add_box(W(mx - 0.32, y1 + 0.042, cz + fdir * 0.08), (0.055, 0.042, 0.068), c_bezel, MAT_POLYMER, bevel=0.008, segments=1)
                b.add_box(W(mx - 0.32, y1 + 0.085, cz + fdir * 0.08), (0.042, 0.004, 0.048), (0.20, 0.92, 0.55), MAT_EMISS)
        else:
            n_mon = max(1, min(2, int(span_z / 1.9)))
            fdir = 1.0 if facing == "+X" else -1.0
            for mi in range(n_mon):
                t = (mi + 0.5) / float(n_mon)
                mz = z0 + 0.55 + (span_z - 1.10) * t if n_mon > 1 else cz
                b.add_box(W(cx - fdir * 0.05, y1 + 0.012, mz), (0.085, 0.012, 0.11), silver_col, MAT_ARCH, bevel=0.004, segments=1)
                b.add_cyl(W(cx - fdir * 0.08, y1 + 0.02, mz), W(cx - fdir * 0.02, y1 + 0.22, mz), 0.022, 0.018, segs=8, color=silver_col, mat_id=MAT_ARCH)
                b.add_box(W(cx, y1 + 0.24, mz), (0.022, 0.16, 0.27), c_bezel, MAT_POLYMER, bevel=0.008, segments=1)
                b.add_box(W(cx + fdir * 0.020, y1 + 0.24, mz), (0.005, 0.125, 0.235), (0.14, 0.36, 0.64), MAT_EMISS)
                b.add_box(W(cx + fdir * 0.024, y1 + 0.315, mz), (0.004, 0.020, 0.215), (0.95, 0.68, 0.18), MAT_EMISS)
                b.add_box(W(cx + fdir * 0.19, y1 + 0.014, mz - 0.04), (0.068, 0.012, 0.18), c_key, MAT_POLYMER, bevel=0.004, segments=1, rot_xyz=(0.0, 0.0, fdir * 0.10))
                b.add_box(W(cx + fdir * 0.19, y1 + 0.014, mz + 0.21), (0.052, 0.014, 0.032), c_bezel, MAT_POLYMER, bevel=0.008, segments=1)
    # Exact 1:1 collider AABB preserved!
    spec.add_aabb(x0, x1, y0, y1, z0, z1, col_mat, label=label)


def _add_airport_bench(b, cx, cy, cz, n_seats=4, rot_y=0.0, silver_col=(0.76, 0.79, 0.82),
                       seat_col=(0.20, 0.26, 0.36)):
    """Modern beam-mounted airport terminal seating row with brushed stainless base & looped armrests."""
    ca, sa = math.cos(rot_y), math.sin(rot_y)
    bx = (ca, 0.0, sa)
    by = (0.0, 1.0, 0.0)
    bz = (-sa, 0.0, ca)

    def P(lx, ly, lz):
        return (cx + lx * ca - lz * sa, cy + ly, cz + lx * sa + lz * ca)

    seat_w = 0.56
    total_w = n_seats * seat_w
    # Central horizontal brushed-silver support beam
    _add_oriented_box(b, P(0.0, 0.34, 0.0), bx, by, bz, (total_w * 0.49, 0.042, 0.045), silver_col, MAT_ARCH, bevel=0.01)
    # Sculpted stainless A-frame legs at both ends (and center if 4+ seats)
    leg_xs = [-total_w * 0.40, total_w * 0.40] if n_seats < 4 else [-total_w * 0.42, 0.0, total_w * 0.42]
    for lx in leg_xs:
        _add_oriented_box(b, P(lx, 0.025, 0.0), bx, by, bz, (0.045, 0.025, 0.30), silver_col, MAT_ARCH, bevel=0.008)
        b.add_cyl(W(*P(lx, 0.04, -0.24)), W(*P(lx, 0.34, -0.02)), 0.026, 0.026, segs=8, color=silver_col, mat_id=MAT_ARCH)
        b.add_cyl(W(*P(lx, 0.04,  0.24)), W(*P(lx, 0.34,  0.02)), 0.026, 0.026, segs=8, color=silver_col, mat_id=MAT_ARCH)
    # Individual ergonomic seat cushions & reclined backrests
    for si in range(n_seats):
        sx = -0.5 * total_w + (si + 0.5) * seat_w
        _add_oriented_box(b, P(sx, 0.43, 0.05), bx, by, bz, (0.245, 0.036, 0.23), seat_col, MAT_POLYMER, bevel=0.018, segments=2)
        # Reclined backrest
        tilt = 0.18
        ct, st = math.cos(tilt), math.sin(tilt)
        by_r = (st * sa, ct, -st * ca)
        bz_r = (-ct * sa, st, ct * ca)
        _add_oriented_box(b, P(sx, 0.68, -0.21), bx, by_r, bz_r, (0.245, 0.22, 0.034), seat_col, MAT_POLYMER, bevel=0.018, segments=2)
        # Stainless backrest support spine
        b.add_cyl(W(*P(sx, 0.36, -0.02)), W(*P(sx, 0.64, -0.22)), 0.020, 0.020, segs=6, color=silver_col, mat_id=MAT_ARCH)
    # Looped brushed-silver armrests between every seat & at both outer ends
    for ai in range(n_seats + 1):
        ax = -0.5 * total_w + ai * seat_w
        _add_oriented_box(b, P(ax, 0.60, 0.02), bx, by, bz, (0.018, 0.018, 0.22), silver_col, MAT_ARCH, bevel=0.006)
        b.add_cyl(W(*P(ax, 0.36, -0.18)), W(*P(ax, 0.60, -0.18)), 0.016, 0.016, segs=6, color=silver_col, mat_id=MAT_ARCH)
        b.add_cyl(W(*P(ax, 0.36,  0.20)), W(*P(ax, 0.60,  0.20)), 0.016, 0.016, segs=6, color=silver_col, mat_id=MAT_ARCH)


def _add_luggage_cluster(b, spec, lx, lz, hx, hy, hz, primary_col, silver_col, dark_col, label=""):
    """Multi-piece contoured rolling suitcases, trolley frame, and travel duffel inside exact collider AABB."""
    h_tot = hy * 2.0
    # Stainless steel baggage trolley platform & arched push-bar frame
    b.add_box(W(lx, 0.14, lz), (hx * 0.96, 0.045, hz * 0.94), silver_col, MAT_ARCH, bevel=0.015, segments=1)
    b.add_box(W(lx, 0.14, lz), (hx * 0.99, 0.028, hz * 0.98), dark_col, MAT_POLYMER, bevel=0.012, segments=1)
    for (wx, wz) in ((-hx * 0.78, -hz * 0.72), (hx * 0.78, -hz * 0.72), (-hx * 0.78, hz * 0.72), (hx * 0.78, hz * 0.72)):
        b.add_cyl(W(lx + wx, 0.06, lz + wz - 0.04), W(lx + wx, 0.06, lz + wz + 0.04), 0.065, 0.065, segs=10, color=dark_col, mat_id=MAT_POLYMER)
    # Trolley upright chrome push-frame at one end
    for sz_p in (-hz * 0.72, hz * 0.72):
        b.add_cyl(W(lx - hx * 0.88, 0.14, lz + sz_p), W(lx - hx * 0.88, h_tot * 1.04, lz + sz_p), 0.022, 0.022, segs=8, color=silver_col, mat_id=MAT_ARCH)
    b.add_cyl(W(lx - hx * 0.88, h_tot * 1.04, lz - hz * 0.72), W(lx - hx * 0.88, h_tot * 1.04, lz + hz * 0.72), 0.024, 0.024, segs=8, color=silver_col, mat_id=MAT_ARCH)

    # 2 large contoured hardshell suitcases standing/stacked on trolley
    palettes = [
        primary_col,
        (0.20, 0.30, 0.44),
        (0.46, 0.20, 0.20),
        (0.24, 0.26, 0.29),
    ]
    c1, c2, c3, c4 = palettes[0], palettes[1], palettes[2], palettes[3]
    # Base wide suitcase (left/back)
    b.add_box(W(lx - hx * 0.28, 0.50, lz - hz * 0.12), (hx * 0.50, 0.32, hz * 0.62), c1, MAT_POLYMER, bevel=0.065, segments=2)
    # Ribbed molding bands + dark compression straps on suitcase 1
    for ry in (0.34, 0.50, 0.66):
        b.add_box(W(lx - hx * 0.28, ry, lz - hz * 0.12), (hx * 0.515, 0.016, hz * 0.635), dark_col, MAT_POLYMER)
    # Base upright hardshell spinner suitcase (right)
    b.add_box(W(lx + hx * 0.44, 0.58, lz + hz * 0.08), (hx * 0.36, 0.40, hz * 0.58), c2, MAT_POLYMER, bevel=0.060, segments=2, rot_xyz=(0, 0.14, 0))
    # Extended telescoping chrome handle on upright spinner
    for sh in (-0.11, 0.11):
        b.add_cyl(W(lx + hx * 0.44, 0.96, lz + hz * 0.08 + sh), W(lx + hx * 0.44, h_tot + 0.18, lz + hz * 0.08 + sh),
                  0.012, 0.012, segs=6, color=silver_col, mat_id=MAT_ARCH)
    b.add_box(W(lx + hx * 0.44, h_tot + 0.19, lz + hz * 0.08), (0.022, 0.022, 0.13), dark_col, MAT_POLYMER, bevel=0.008, segments=1)
    # Stacked burgundy carry-on suitcase resting horizontally on base suitcase
    b.add_box(W(lx - hx * 0.22, 0.98, lz - hz * 0.06), (hx * 0.44, 0.17, hz * 0.48), c3, MAT_POLYMER, bevel=0.055, segments=2, rot_xyz=(0, -0.18, 0))
    # Soft sculpted canvas travel duffel bag perched on top
    b.add_subsurf_box(W(lx + hx * 0.10, h_tot + 0.11, lz - hz * 0.10), (hx * 0.34, 0.16, hz * 0.32),
                      (0.42, 0.34, 0.24), MAT_CLOTH, levels=1, rot_xyz=(0, 0.28, 0),
                      crease_amp=0.015, crease_freq=4.0, smooth_deg=82.0)
    # Exact 1:1 collider AABB preserved!
    spec.add_aabb(lx - hx, lx + hx, 0.0, h_tot, lz - hz, lz + hz, MAT_POLYMER, label=label)


def _add_hangar_door_trim(b, axis, pos_fixed, span_a, span_b, height, wall_thick,
                          c_dark, c_steel, c_yellow, is_main_bay=True):
    """Add steel header lintels, vertical jamb posts, and rolled shutter housing boxes around hangar bay openings."""
    mid = 0.5 * (span_a + span_b)
    half_span = 0.5 * (span_b - span_a)
    jamb_t = 0.16 if is_main_bay else 0.12
    lintel_h = 0.22 if is_main_bay else 0.16
    shutter_h = 0.54 if is_main_bay else 0.34
    shutter_r = 0.26 if is_main_bay else 0.17
    protrude = wall_thick * 0.5 + (0.28 if is_main_bay else 0.18)

    if axis == 'X':
        # Wall lies at X = pos_fixed, opening spans Z in [span_a, span_b]
        for zj in (span_a, span_b):
            b.add_box(W(pos_fixed, height * 0.5, zj), (wall_thick * 0.58, height * 0.5 + 0.04, jamb_t * 0.5),
                      c_dark, MAT_STRUCT, bevel=0.015, segments=1)
            # Side roller guide tracks
            for sgn in (-1.0, 1.0):
                b.add_box(W(pos_fixed + sgn * (wall_thick * 0.55), height * 0.5, zj),
                          (0.048, height * 0.5, 0.065), c_steel, MAT_STRUCT, bevel=0.008, segments=1)
        # Heavy steel header lintel + clean bottom flange lip
        b.add_box(W(pos_fixed, height + lintel_h * 0.5, mid),
                  (wall_thick * 0.66, lintel_h * 0.5, half_span + jamb_t), c_dark, MAT_STRUCT, bevel=0.018, segments=1)
        # Clean enclosed rolled-shutter hood seated strictly ABOVE lintel (zero overlapping drum clipping!)
        hood_cy = height + lintel_h + shutter_h * 0.52
        b.add_box(W(pos_fixed, hood_cy, mid),
                  (protrude, shutter_h * 0.48, half_span + 0.16), c_steel, MAT_STRUCT, bevel=0.028, segments=1)
        b.add_box(W(pos_fixed, height + lintel_h + 0.04, mid),
                  (protrude * 0.88, 0.032, half_span + 0.08), c_dark, MAT_STRUCT)
        # End-cap motor housing box flush on south end
        b.add_box(W(pos_fixed, hood_cy, span_b + 0.28),
                  (protrude * 0.82, shutter_h * 0.38, 0.14), c_dark, MAT_STRUCT, bevel=0.018, segments=1)
        if is_main_bay:
            # Safety-yellow bumper bollards tucked tight at left/right bay jambs
            for zj, z_off in ((span_a, -0.26), (span_b, 0.26)):
                b.add_cyl(W(pos_fixed, -0.02, zj + z_off), W(pos_fixed, 1.05, zj + z_off),
                          0.11, 0.11, segs=12, color=c_yellow, mat_id=MAT_HAZARD)
                b.add_cyl(W(pos_fixed, 0.96, zj + z_off), W(pos_fixed, 1.08, zj + z_off),
                          0.115, 0.09, segs=12, color=c_dark, mat_id=MAT_STRUCT)
    else:
        # Wall lies at Z = pos_fixed, opening spans X in [span_a, span_b]
        for xj in (span_a, span_b):
            b.add_box(W(xj, height * 0.5, pos_fixed), (jamb_t * 0.5, height * 0.5 + 0.04, wall_thick * 0.58),
                      c_dark, MAT_STRUCT, bevel=0.015, segments=1)
        b.add_box(W(mid, height + lintel_h * 0.5, pos_fixed),
                  (half_span + jamb_t, lintel_h * 0.5, wall_thick * 0.66), c_dark, MAT_STRUCT, bevel=0.018, segments=1)
        hood_cy = height + lintel_h + shutter_h * 0.52
        b.add_box(W(mid, hood_cy, pos_fixed),
                  (half_span + 0.14, shutter_h * 0.48, protrude), c_steel, MAT_STRUCT, bevel=0.025, segments=1)
        b.add_box(W(mid, height + lintel_h + 0.04, pos_fixed),
                  (half_span + 0.06, 0.030, protrude * 0.88), c_dark, MAT_STRUCT)


def _make_aircraft_alum_fn(base_rgb, soot_axis_val=None, soot_dir=1.0, oil_strength=0.16):
    """Per-vertex weathered brushed aircraft aluminum: subtle panel seam darkening, oil streaks & exhaust soot (ZERO blood-red rust)."""
    br, bg, bb = base_rgb

    def fn(co, n):
        # Rectangular sheet-metal panel grid seam variation
        gx = abs((co.x * 0.85) % 1.0 - 0.5)
        gz = abs((co.z * 0.85) % 1.0 - 0.5)
        gy = abs((co.y * 0.95) % 1.0 - 0.5)
        seam = 0.09 if (gx > 0.465 or gz > 0.465 or gy > 0.465) else 0.0
        # Subtle panel-to-panel brushed oxide tonal variation
        p_var = noise.noise(Vector((math.floor(co.x * 0.85) * 1.3, math.floor(co.y * 0.95) * 1.7, math.floor(co.z * 0.85) * 1.1))) * 0.06
        # Vertical rainwater / hydraulic oil drip streaks
        drip = max(0.0, noise.noise(Vector((co.x * 2.2 + co.z * 2.2, co.y * 0.42, 4.3))) - 0.22) * oil_strength
        # Lower grime / belly dust darkening
        bot_grime = max(0.0, 1.0 - max(0.0, co.y) / 0.85) * 0.12
        dark = seam + drip + bot_grime
        r = max(0.08, min(0.92, br + p_var - dark * 0.88))
        g = max(0.08, min(0.92, bg + p_var - dark * 0.90))
        bl = max(0.08, min(0.94, bb + p_var - dark * 0.92))
        return (r, g, bl)

    return fn


def _add_slatted_crate(b, spec, x0, x1, y0, y1, z0, z1, base_col, mat_id, label="", sink_y=0.04):
    """Detailed timber/military shipping crate with recessed plank walls, perimeter slat framing, diagonal battens & steel corner brackets."""
    cx, cz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
    hx, hz = 0.5 * (x1 - x0), 0.5 * (z1 - z0)
    yb = y0 - sink_y
    cy = 0.5 * (yb + y1)
    hy = 0.5 * (y1 - yb)
    trim_col = (max(0.08, base_col[0] * 0.78), max(0.08, base_col[1] * 0.78), max(0.08, base_col[2] * 0.78))
    iron_col = (0.16, 0.17, 0.19)

    # 1. Recessed inner plank core box
    b.add_box(W(cx, cy, cz), (max(0.05, hx - 0.04), hy - 0.02, max(0.05, hz - 0.04)), base_col, mat_id, bevel=0.012, segments=1)
    # 2. Top & bottom perimeter horizontal timber rails
    for ry in (y0 + 0.08, y1 - 0.07):
        b.add_box(W(cx, ry, z0 + 0.03), (hx, 0.065, 0.032), trim_col, mat_id, bevel=0.008, segments=1)
        b.add_box(W(cx, ry, z1 - 0.03), (hx, 0.065, 0.032), trim_col, mat_id, bevel=0.008, segments=1)
        b.add_box(W(x0 + 0.03, ry, cz), (0.032, 0.065, hz), trim_col, mat_id, bevel=0.008, segments=1)
        b.add_box(W(x1 - 0.03, ry, cz), (0.032, 0.065, hz), trim_col, mat_id, bevel=0.008, segments=1)
    # 3. 4 corner vertical timber stiles + dark steel corner L-brackets
    for sx in (x0 + 0.05, x1 - 0.05):
        for sz in (z0 + 0.05, z1 - 0.05):
            b.add_box(W(sx, cy, sz), (0.055, hy, 0.055), trim_col, mat_id, bevel=0.008, segments=1)
            b.add_box(W(sx, y1 - 0.05, sz), (0.066, 0.055, 0.066), iron_col, MAT_STRUCT, bevel=0.006, segments=1)
            b.add_box(W(sx, y0 + 0.06, sz), (0.066, 0.055, 0.066), iron_col, MAT_STRUCT, bevel=0.006, segments=1)
    # 4. Horizontal mid-slats & diagonal bracing battens on all 4 vertical faces
    ym = 0.5 * (y0 + y1)
    diag_len_x = math.hypot((x1 - x0) - 0.24, (y1 - y0) - 0.24) * 0.46
    ang_x = math.atan2((y1 - y0) - 0.24, max(0.2, (x1 - x0) - 0.24))
    for sz in (z0 + 0.025, z1 - 0.025):
        b.add_box(W(cx, ym, sz), (hx - 0.08, 0.048, 0.026), trim_col, mat_id, bevel=0.006, segments=1)
        b.add_box(W(cx, ym, sz), (diag_len_x, 0.042, 0.022), trim_col, mat_id, bevel=0.005, segments=1, rot_xyz=(0.0, 0.0, ang_x))
    diag_len_z = math.hypot((z1 - z0) - 0.24, (y1 - y0) - 0.24) * 0.46
    ang_z = math.atan2((y1 - y0) - 0.24, max(0.2, (z1 - z0) - 0.24))
    for sx in (x0 + 0.025, x1 - 0.025):
        b.add_box(W(sx, ym, cz), (0.026, 0.048, hz - 0.08), trim_col, mat_id, bevel=0.006, segments=1)
        b.add_box(W(sx, ym, cz), (0.022, 0.042, diag_len_z), trim_col, mat_id, bevel=0.005, segments=1, rot_xyz=(ang_z, 0.0, 0.0))
    # 5. Slatted top lid planks + pallet skid runners underneath
    n_planks = max(3, int((z1 - z0) / 0.34))
    pw = (z1 - z0) / float(n_planks)
    for pi in range(n_planks):
        pz = z0 + (pi + 0.5) * pw
        b.add_box(W(cx, y1 - 0.015, pz), (hx - 0.02, 0.022, pw * 0.44), trim_col if (pi % 2 == 0) else base_col, mat_id, bevel=0.005, segments=1)
    # Exact 1:1 collider AABB preserved!
    spec.add_aabb(x0, x1, y0, y1, z0, z1, mat_id, label=label)


def _add_hero_jet_nacelle(b, nx, nz, yaw_n, c_alum, c_dark, c_steel):
    """Hero stripped jet turbofan nacelle: tapered intake lip, recessed dark duct, nose spinner & 16 titanium fan blades."""
    ca, sa = math.cos(yaw_n), math.sin(yaw_n)
    cy = 0.96
    # Local orthonormal basis in world space:
    # ax = forward->aft axis (ca, 0, sa), rgt = (-sa, 0, ca), up = (0, 1, 0)
    ax = (ca, 0.0, sa)
    rgt = (-sa, 0.0, ca)
    up = (0.0, 1.0, 0.0)

    def P(s, r_off=0.0, u_off=0.0):
        return (
            nx + s * ax[0] + r_off * rgt[0] + u_off * up[0],
            cy + s * ax[1] + r_off * rgt[1] + u_off * up[1],
            nz + s * ax[2] + r_off * rgt[2] + u_off * up[2],
        )

    c_cowl = (0.50, 0.52, 0.55)
    c_titanium = (0.58, 0.62, 0.67)
    c_lip = (0.58, 0.60, 0.63)

    c_cowl_fn = _make_aircraft_alum_fn((0.52, 0.54, 0.57), oil_strength=0.22)
    c_aft_fn  = _make_aircraft_alum_fn((0.36, 0.37, 0.40), oil_strength=0.26)

    # 0. Heavy welded dark-steel engine cradle & wheel/frame chocks firmly sunk into desert sand (y = -0.05!)
    # Twin longitudinal steel ground skid rails anchored at y = -0.05..0.11
    for r_side in (-0.82, 0.82):
        _add_oriented_box(b, P(-0.04, r_side, -cy + 0.03), ax, up, rgt, (1.02, 0.08, 0.11), c_dark, MAT_STRUCT)
    # Front & rear cradle cross-beams + curved saddle stanchions + heavy angled steel chock blocks biting into sand
    for s_crad in (-0.68, 0.56):
        _add_oriented_box(b, P(s_crad, 0.0, -cy + 0.04), ax, up, rgt, (0.11, 0.09, 0.92), c_dark, MAT_STRUCT)
        for r_side in (-0.74, 0.74):
            # Angled cradle upright bracing the lower nacelle arc
            _add_oriented_box(b, P(s_crad, r_side, -cy + 0.24), ax, up, rgt, (0.09, 0.26, 0.10), c_steel, MAT_STRUCT)
            # Heavy wedged steel wheel chock block sunk firmly to y = -0.05 beside skid
            _add_oriented_box(b, P(s_crad, r_side * 1.20, -cy + 0.11), ax, up, rgt, (0.14, 0.16, 0.12), (0.24, 0.23, 0.21), MAT_STRUCT, bevel=0.014, segments=1)

    # 1. Layered rolled anti-ice brushed-aluminum intake lip + dark thermal separation groove (s = -1.36..-1.02)
    b.add_tube(W(*P(-1.36)), W(*P(-1.26)), 0.87, 0.75, segs=20, color=c_lip, mat_id=MAT_STRUCT, smooth_deg=72.0)
    b.add_tube(W(*P(-1.26)), W(*P(-1.22)), 0.90, 0.74, segs=20, color=c_dark, mat_id=MAT_GUNMET, smooth_deg=60.0)
    b.add_tube(W(*P(-1.22)), W(*P(-1.02)), 0.96, 0.72, segs=20, color=c_lip, mat_id=MAT_STRUCT, smooth_deg=72.0)
    # 2. Barrel-contoured weathered aerospace-aluminum cowling with riveted outer skin band grooves & aft soot
    b.add_tube(W(*P(-1.02)), W(*P(-0.36)), 0.99, 0.74, segs=20, color=c_cowl_fn, mat_id=MAT_STRUCT, smooth_deg=72.0)
    b.add_tube(W(*P(-0.36)), W(*P( 0.40)), 0.99, 0.74, segs=20, color=c_cowl_fn, mat_id=MAT_STRUCT, smooth_deg=72.0)
    b.add_tube(W(*P( 0.40)), W(*P( 0.94)), 0.93, 0.68, segs=20, color=c_aft_fn, mat_id=MAT_STRUCT, smooth_deg=72.0)
    b.add_tube(W(*P( 0.94)), W(*P( 1.20)), 0.86, 0.65, segs=20, color=(0.24, 0.24, 0.26), mat_id=MAT_STRUCT, smooth_deg=72.0)
    # 6 riveted dark recessed circumferential outer skin band grooves breaking up the cylinder silhouette
    for s_ring, rr in ((-1.02, 0.985), (-0.68, 1.004), (-0.36, 1.008), (0.04, 1.006), (0.40, 0.996), (0.94, 0.922)):
        b.add_tube(W(*P(s_ring - 0.018)), W(*P(s_ring + 0.018)), rr, rr - 0.032, segs=20, color=c_dark, mat_id=MAT_GUNMET)
    # Longitudinal riveted cowling panel hinge strakes + inspection access plates & latches on both flanks
    for side_s in (-1.0, 1.0):
        _add_oriented_box(b, P(-0.04, side_s * 0.994, 0.36), ax, up, rgt, (0.92, 0.022, 0.018), c_dark, MAT_GUNMET)
        _add_oriented_box(b, P(-0.04, side_s * 0.994, -0.34), ax, up, rgt, (0.92, 0.022, 0.018), c_dark, MAT_GUNMET)
        _add_oriented_box(b, P(-0.04, side_s * 0.985, 0.14), ax, up, rgt, (0.28, 0.16, 0.022), (0.44, 0.46, 0.50), MAT_STRUCT, bevel=0.008, segments=1)
        for lx_s in (-0.22, 0.14):
            _add_oriented_box(b, P(lx_s, side_s * 1.002, 0.02), ax, up, rgt, (0.045, 0.022, 0.015), c_lip, MAT_GUNMET)
    # 3. Deep dark recessed inner intake acoustic duct + rear fan bulkhead
    b.add_tube(W(*P(-1.12)), W(*P(0.24)), 0.735, 0.705, segs=24, color=c_dark, mat_id=MAT_GUNMET, smooth_deg=75.0)
    b.add_cyl(W(*P(0.14)), W(*P(0.36)), 0.71, 0.71, segs=20, color=(0.08, 0.09, 0.10), mat_id=MAT_GUNMET)
    # 4. Central metallic nose spinner cone (tapered bright aluminum cone + hub drum)
    b.add_cyl(W(*P(-0.74)), W(*P(-0.26)), 0.025, 0.23, segs=18, color=c_lip, mat_id=MAT_STEEL, smooth_deg=80.0)
    b.add_cyl(W(*P(-0.26)), W(*P( 0.16)), 0.23,  0.25, segs=18, color=c_dark, mat_id=MAT_GUNMET)
    # White/silver aerodynamic spiral collar on nose spinner
    b.add_cyl(W(*P(-0.62)), W(*P(-0.54)), 0.075, 0.11, segs=16, color=(0.88, 0.89, 0.90), mat_id=MAT_STEEL)
    # 5. 16 ANGLED RADIAL TITANIUM FAN BLADES spanning hub (r=0.20) to duct wall (r=0.70)
    pitch = 0.58  # ~33 deg aerodynamic blade pitch
    cp, sp = math.cos(pitch), math.sin(pitch)
    for bi in range(16):
        ang = bi * (2.0 * math.pi / 16.0)
        cb, sb = math.cos(ang), math.sin(ang)
        # Radial vector along blade span
        rad_v = (
            rgt[0] * cb + up[0] * sb,
            rgt[1] * cb + up[1] * sb,
            rgt[2] * cb + up[2] * sb,
        )
        # Tangential vector perpendicular to radial & axial
        tan_v = (
            -rgt[0] * sb + up[0] * cb,
            -rgt[1] * sb + up[1] * cb,
            -rgt[2] * sb + up[2] * cb,
        )
        # Pitched chord & thickness vectors rotated around radial span axis
        ch_v = (
            ax[0] * cp + tan_v[0] * sp,
            ax[1] * cp + tan_v[1] * sp,
            ax[2] * cp + tan_v[2] * sp,
        )
        th_v = (
            -ax[0] * sp + tan_v[0] * cp,
            -ax[1] * sp + tan_v[1] * cp,
            -ax[2] * sp + tan_v[2] * cp,
        )
        r_mid = 0.455
        b_center = P(-0.14, r_mid * cb, r_mid * sb)
        _add_oriented_box(
            b, b_center, rad_v, ch_v, th_v,
            (0.245, 0.088, 0.0085), c_titanium, MAT_STEEL, bevel=0.0, segments=1, smooth_deg=38.0,
        )
    # 6. Compact rear burnt-steel turbine exhaust core nozzle + inner cone plug + top pylon stub (clean forklift clearance)
    b.add_cyl(W(*P(0.62)), W(*P(1.32)), 0.48, 0.27, segs=16, color=(0.30, 0.30, 0.34), mat_id=MAT_GUNMET)
    b.add_cyl(W(*P(1.12)), W(*P(1.48)), 0.23, 0.05, segs=12, color=(0.24, 0.22, 0.24), mat_id=MAT_GUNMET)
    _add_oriented_box(b, P(0.05, 0.0, 1.00), ax, up, rgt, (0.60, 0.14, 0.16), c_dark, MAT_STRUCT, bevel=0.02, segments=1)


def _add_hero_forklift(b, spec, fx, fz, c_yellow, c_dark, c_steel, c_alum):
    """Hero sculpted yellow industrial forklift with counterweight, engine vents, ROPS cage, hydraulic mast & forks."""
    # Exact 1:1 collider AABB preserved!
    spec.add_aabb(fx - 1.25, fx + 1.25, 0.0, 1.35, fz - 0.88, fz + 0.88, MAT_INVIS, label="yellow_forklift")

    # 1. Lower dark-steel chassis frame + underbody axles
    b.add_box(W(fx - 0.05, 0.34, fz), (1.06, 0.14, 0.64), c_dark, MAT_STEEL, bevel=0.02, segments=1)
    b.add_cyl(W(fx + 0.74, 0.38, fz - 0.86), W(fx + 0.74, 0.38, fz + 0.86), 0.08, 0.08, segs=10, color=c_dark, mat_id=MAT_STEEL)
    b.add_cyl(W(fx - 0.78, 0.32, fz - 0.82), W(fx - 0.78, 0.32, fz + 0.82), 0.07, 0.07, segs=10, color=c_dark, mat_id=MAT_STEEL)

    # 2. Clean weathered matte industrial-yellow counterweight body + engine hood + fenders (MAT_ARCH, zero red/orange rust blotches!)
    def _forklift_yellow_fn(co, n):
        # Subtle dusty lower-skirt grime & gentle weathered paint variation (strictly zero bright red/orange spots)
        dust = max(0.0, 1.0 - max(0.0, co.y - 0.15) / 0.85) * 0.14
        wear = noise.noise(Vector((co.x * 2.1, co.y * 2.1, co.z * 2.1))) * 0.045
        r = max(0.32, min(0.84, c_yellow[0] * 0.92 + wear - dust * 0.75))
        g = max(0.24, min(0.66, c_yellow[1] * 0.90 + wear * 0.82 - dust * 0.65))
        bl = max(0.06, min(0.24, c_yellow[2] * 0.94 + wear * 0.40 + dust * 0.18))
        return (r, g, bl)

    # Compact rounded rear counterweight block kept cleanly within fx - 1.30 for wide separation from adjacent jet nacelle
    b.add_box(W(fx - 0.72, 0.76, fz), (0.38, 0.42, 0.72), _forklift_yellow_fn, MAT_ARCH, bevel=0.12, segments=2)
    b.add_cyl(W(fx - 0.94, 0.36, fz), W(fx - 0.94, 1.14, fz), 0.36, 0.34, segs=14, color=_forklift_yellow_fn, mat_id=MAT_ARCH)
    # Mid sloped yellow engine compartment hood under operator seat
    b.add_box(W(fx - 0.16, 0.72, fz), (0.42, 0.30, 0.68), _forklift_yellow_fn, MAT_ARCH, bevel=0.06, segments=2)
    # Front dashboard cowl & step-through side skirts flanking operator footwell
    b.add_box(W(fx + 0.62, 0.82, fz), (0.28, 0.44, 0.68), _forklift_yellow_fn, MAT_ARCH, bevel=0.05, segments=2)
    for zs in (-0.64, 0.64):
        b.add_box(W(fx + 0.24, 0.46, fz + zs), (0.36, 0.16, 0.10), _forklift_yellow_fn, MAT_ARCH, bevel=0.03, segments=1)
    # Dark charcoal recessed radiator & side engine cooling vents + upright exhaust pipe
    for vi in range(4):
        vy = 0.56 + vi * 0.13
        b.add_box(W(fx - 1.16, vy, fz), (0.14, 0.032, 0.36), c_dark, MAT_STRUCT, bevel=0.008, segments=1)
        for zs in (-0.70, 0.70):
            b.add_box(W(fx - 0.22, vy, fz + zs), (0.30, 0.028, 0.025), c_dark, MAT_STRUCT)
    b.add_cyl(W(fx - 1.02, 1.05, fz - 0.46), W(fx - 1.08, 1.72, fz - 0.46), 0.036, 0.032, segs=8, color=c_dark, mat_id=MAT_STRUCT)

    # 3. Operator bucket seat, angled steering column, circular steering wheel & hydraulic control levers
    b.add_box(W(fx - 0.24, 1.10, fz), (0.24, 0.065, 0.26), (0.14, 0.14, 0.15), MAT_POLYMER, bevel=0.03, segments=2)
    b.add_box(W(fx - 0.46, 1.38, fz), (0.065, 0.26, 0.25), (0.14, 0.14, 0.15), MAT_POLYMER, bevel=0.03, segments=2, rot_xyz=(0, 0, 0.18))
    # Dashboard console + steering column + tilted steering wheel
    b.add_box(W(fx + 0.48, 1.24, fz), (0.18, 0.12, 0.44), c_dark, MAT_POLYMER, bevel=0.025, segments=1, rot_xyz=(0, 0, -0.32))
    b.add_cyl(W(fx + 0.56, 1.02, fz), W(fx + 0.28, 1.48, fz), 0.032, 0.028, segs=8, color=c_dark, mat_id=MAT_STEEL)
    b.add_tube(W(fx + 0.31, 1.45, fz), W(fx + 0.25, 1.51, fz), 0.18, 0.145, segs=16, color=(0.12, 0.12, 0.13), mat_id=MAT_POLYMER)
    for li, lz_off in enumerate((-0.24, -0.15, -0.06)):
        b.add_cyl(W(fx + 0.46, 1.26, fz + lz_off), W(fx + 0.38, 1.50, fz + lz_off), 0.012, 0.010, segs=6, color=c_steel, mat_id=MAT_STEEL)
        b.add_sphere(W(fx + 0.38, 1.51, fz + lz_off), 0.022, c_dark, MAT_POLYMER, segs=8, rings=6)

    # 4. Overhead 4-post steel ROPS safety cage with slatted top guard & amber beacon
    for zs in (-0.64, 0.64):
        # Front angled ROPS posts
        b.add_cyl(W(fx + 0.74, 1.18, fz + zs), W(fx + 0.52, 2.38, fz + zs), 0.044, 0.042, segs=8, color=c_dark, mat_id=MAT_STEEL)
        # Rear angled ROPS posts
        b.add_cyl(W(fx - 0.94, 1.14, fz + zs), W(fx - 0.72, 2.38, fz + zs), 0.048, 0.044, segs=8, color=c_dark, mat_id=MAT_STEEL)
        # Top longitudinal cage rails
        b.add_cyl(W(fx - 0.74, 2.38, fz + zs), W(fx + 0.54, 2.38, fz + zs), 0.044, 0.044, segs=8, color=c_dark, mat_id=MAT_STEEL)
    # Front & rear top ROPS crossbars
    for xr in (-0.72, 0.52):
        b.add_cyl(W(fx + xr, 2.38, fz - 0.66), W(fx + xr, 2.38, fz + 0.66), 0.044, 0.044, segs=8, color=c_dark, mat_id=MAT_STEEL)
    # 6 slatted steel top guard bars across the overhead cage
    for si in range(6):
        sz_bar = -0.50 + si * 0.20
        b.add_box(W(fx - 0.10, 2.40, fz + sz_bar), (0.62, 0.026, 0.022), c_dark, MAT_STEEL)
    # Amber rooftop safety strobe beacon
    b.add_cyl(W(fx - 0.66, 2.42, fz), W(fx - 0.66, 2.58, fz), 0.068, 0.056, segs=10, color=(1.0, 0.62, 0.10), mat_id=MAT_EMISS)

    # Counterweight recessed rear tow-pin pocket, rear tail lights, cab grab handles & ROPS front work headlights
    b.add_box(W(fx - 1.22, 0.56, fz), (0.10, 0.10, 0.16), c_dark, MAT_STRUCT, bevel=0.015, segments=1)
    b.add_cyl(W(fx - 1.24, 0.46, fz), W(fx - 1.24, 0.66, fz), 0.026, 0.026, segs=8, color=c_steel, mat_id=MAT_STRUCT)
    for zs in (-0.54, 0.54):
        # Rear red/amber brake & reverse lamps recessed on counterweight shoulders
        b.add_box(W(fx - 1.11, 1.06, fz + zs), (0.04, 0.055, 0.11), (0.85, 0.14, 0.10), MAT_EMISS)
        # Front ROPS cab work floodlights + corner structural gussets + grab handles
        b.add_box(W(fx + 0.58, 2.26, fz + zs), (0.065, 0.055, 0.075), c_dark, MAT_STRUCT, bevel=0.01, segments=1)
        b.add_box(W(fx + 0.64, 2.26, fz + zs), (0.012, 0.042, 0.060), (1.0, 0.95, 0.82), MAT_EMISS)
        b.add_cyl(W(fx + 0.68, 1.38, fz + zs * 1.12), W(fx + 0.60, 1.72, fz + zs * 1.12), 0.018, 0.018, segs=8, color=c_dark, mat_id=MAT_STRUCT)
    # Side convex rear-view mirror on front-left ROPS post
    b.add_box(W(fx + 0.54, 2.08, fz - 0.74), (0.028, 0.075, 0.105), c_dark, MAT_POLYMER, bevel=0.01, segments=1)

    # 5. Twin vertical hydraulic mast channels, central lift cylinder, dual leaf chains, sheaves & hoses
    for mz in (-0.42, 0.42):
        # Outer C-channel rail
        b.add_box(W(fx + 1.16, 1.56, fz + mz), (0.095, 1.38, 0.068), c_dark, MAT_STRUCT, bevel=0.012, segments=1)
        # Inner sliding rail channel
        b.add_box(W(fx + 1.24, 1.62, fz + mz * 0.84), (0.055, 1.32, 0.042), c_steel, MAT_STRUCT, bevel=0.008, segments=1)
    for my in (0.44, 1.58, 2.86):
        b.add_box(W(fx + 1.16, my, fz), (0.075, 0.065, 0.44), c_dark, MAT_STRUCT, bevel=0.01, segments=1)
    # Central hydraulic lift cylinder barrel & polished chrome ram rod
    b.add_cyl(W(fx + 1.10, 0.36, fz), W(fx + 1.10, 1.95, fz), 0.068, 0.068, segs=12, color=c_dark, mat_id=MAT_STRUCT)
    b.add_cyl(W(fx + 1.10, 1.95, fz), W(fx + 1.10, 2.82, fz), 0.042, 0.042, segs=12, color=c_alum, mat_id=MAT_BRASS)
    # Twin vertical mast lift chains + upper chain sheaves/pulleys + hydraulic hoses
    for cz_ch in (-0.18, 0.18):
        b.add_cyl(W(fx + 1.15, 2.74, fz + cz_ch - 0.032), W(fx + 1.15, 2.74, fz + cz_ch + 0.032), 0.085, 0.085, segs=14, color=c_steel, mat_id=MAT_STRUCT)
        b.add_box(W(fx + 1.21, 1.72, fz + cz_ch), (0.018, 1.02, 0.032), (0.20, 0.21, 0.23), MAT_GUNMET, bevel=0.004, segments=1)
        for lk_y in range(8):
            b.add_box(W(fx + 1.22, 0.82 + lk_y * 0.24, fz + cz_ch), (0.024, 0.036, 0.042), c_dark, MAT_GUNMET)
    b.add_catenary(W(fx + 0.96, 0.95, fz - 0.28), W(fx + 1.08, 2.45, fz - 0.26), sag=0.14, radius=0.018, steps=8, segs=6, color=c_dark, mat_id=MAT_POLYMER)
    b.add_catenary(W(fx + 0.96, 0.95, fz + 0.28), W(fx + 1.08, 2.45, fz + 0.26), sag=0.14, radius=0.018, steps=8, segs=6, color=c_dark, mat_id=MAT_POLYMER)
    # Slatted steel carriage backrest
    b.add_box(W(fx + 1.31, 0.68, fz), (0.032, 0.48, 0.56), c_dark, MAT_STEEL, bevel=0.008, segments=1)
    for by_c in (0.28, 0.58, 0.88, 1.14):
        b.add_box(W(fx + 1.33, by_c, fz), (0.036, 0.035, 0.56), c_dark, MAT_STEEL)
    for bz_c in (-0.48, -0.24, 0.0, 0.24, 0.48):
        b.add_box(W(fx + 1.33, 0.72, fz + bz_c), (0.030, 0.44, 0.022), c_dark, MAT_STEEL)

    # 6. Two tapered steel forks resting cleanly near ground
    for fz_m in (-0.34, 0.34):
        # Vertical fork shank hooked onto carriage
        b.add_box(W(fx + 1.37, 0.38, fz + fz_m), (0.036, 0.30, 0.068), c_steel, MAT_STEEL, bevel=0.008, segments=1)
        # Tapered horizontal fork blade (heel thick -> sleek tapered tip near ground y=0.08!)
        b.add_box(W(fx + 1.66, 0.095, fz + fz_m), (0.31, 0.028, 0.068), c_steel, MAT_STEEL, bevel=0.008, segments=1)
        b.add_box(W(fx + 2.16, 0.082, fz + fz_m), (0.24, 0.015, 0.062), c_steel, MAT_STEEL, bevel=0.006, segments=1, rot_xyz=(0, 0, -0.04))

    # 7. 4 chunky treaded rubber wheels with yellow hubs (larger front drive, smaller rear steer)
    wheels = [
        (fx + 0.74, 0.40, fz - 0.80, 0.40, 0.14),
        (fx + 0.74, 0.40, fz + 0.80, 0.40, 0.14),
        (fx - 0.78, 0.32, fz - 0.76, 0.32, 0.12),
        (fx - 0.78, 0.32, fz + 0.76, 0.32, 0.12),
    ]
    for (wx, wy, wz, wr, ww) in wheels:
        # Chunky rubber tire
        b.add_cyl(W(wx, wy, wz - ww), W(wx, wy, wz + ww), wr, wr, segs=18, color=(0.11, 0.11, 0.12), mat_id=MAT_POLYMER)
        # Molded tire sidewall shoulders
        b.add_cyl(W(wx, wy, wz - ww - 0.018), W(wx, wy, wz + ww + 0.018), wr * 0.86, wr * 0.86, segs=18, color=(0.14, 0.14, 0.15), mat_id=MAT_POLYMER)
        # Clean weathered matte painted yellow steel wheel hub (MAT_ARCH, zero rust blotches!)
        b.add_cyl(W(wx, wy, wz - ww - 0.026), W(wx, wy, wz + ww + 0.026), wr * 0.52, wr * 0.52, segs=14, color=_forklift_yellow_fn, mat_id=MAT_ARCH)
        # Dark center axle hub cap
        b.add_cyl(W(wx, wy, wz - ww - 0.036), W(wx, wy, wz + ww + 0.036), wr * 0.22, wr * 0.22, segs=10, color=c_dark, mat_id=MAT_STEEL)


def _add_hero_boneyard_fuselage(b, spec, c_alum, c_olive, c_rust, c_dark, c_steel):
    """
    Hero curved cylindrical ribbed aluminum walk-through airliner fuselage (X in [-5.2, 5.2], Z in [-2.05, 2.05]).
    Preserves EXACT 1:1 walkable floor, doorway, and firing-window colliders in map_specs.json!
    """
    # 1. Preserve EXACT 7 AABB colliders (1:1 parity with map_specs.json!)
    spec.add_aabb(-5.2, -1.8, 0.0,  2.55, -2.05, -1.55, MAT_INVIS, label="fus_n_w")
    spec.add_aabb( 1.8,  5.2, 0.0,  2.55, -2.05, -1.55, MAT_INVIS, label="fus_n_e")
    spec.add_aabb(-1.8,  1.8, 0.0,  1.08, -2.05, -1.55, MAT_INVIS, label="fus_n_win_sill")
    spec.add_aabb(-5.2, -1.8, 0.0,  2.55,  1.55,  2.05, MAT_INVIS, label="fus_s_w")
    spec.add_aabb( 1.8,  5.2, 0.0,  2.55,  1.55,  2.05, MAT_INVIS, label="fus_s_e")
    spec.add_aabb(-1.8,  1.8, 0.0,  1.08,  1.55,  2.05, MAT_INVIS, label="fus_s_win_sill")
    spec.add_aabb(-5.2,  5.2, 2.55, 3.05, -1.95,  1.95, MAT_INVIS, label="fus_roof")

    # 2. Internal cabin floor planks & dual recessed seat-track rails (flush Y = 0.0..0.05m)
    for zi in range(-3, 4):
        pz = zi * 0.44
        col_pl = (0.36, 0.37, 0.39) if (zi % 2 == 0) else (0.31, 0.32, 0.35)
        b.add_box(W(0.0, 0.02, pz), (5.16, 0.028, 0.205), col_pl, MAT_STEEL, bevel=0.005, segments=1)
    for tz in (-0.92, -0.32, 0.32, 0.92):
        b.add_box(W(0.0, 0.048, tz), (5.14, 0.010, 0.028), c_dark, MAT_GUNMET)

    # 3. Curved elliptical cylindrical fuselage shell geometry
    # Ellipse center (yc=1.22, zc=0.0), outer radii (ry=1.96, rz=2.04), wall thickness 0.16m
    yc = 1.22
    ry_out, rz_out = 1.96, 2.04
    wall_t = 0.16
    ry_mid, rz_mid = ry_out - wall_t * 0.5, rz_out - wall_t * 0.5

    # Angles from South floor (-38 deg) up over crown (90 deg) to North floor (218 deg)
    # 18 smooth angular arc segments around the barrel!
    ang_start = math.radians(-38.0)
    ang_end   = math.radians(218.0)
    n_seg = 18

    def _add_hull_arc_strip(x_a, x_b, a0, a1, col, mat_id=MAT_STEEL, rad_off=0.0, thick=wall_t):
        am = 0.5 * (a0 + a1)
        p0y = yc + (ry_mid + rad_off) * math.sin(a0)
        p0z = (rz_mid + rad_off) * math.cos(a0)
        p1y = yc + (ry_mid + rad_off) * math.sin(a1)
        p1z = (rz_mid + rad_off) * math.cos(a1)
        cy_s = 0.5 * (p0y + p1y)
        cz_s = 0.5 * (p0z + p1z)
        dy = p1y - p0y
        dz = p1z - p0z
        seg_len = math.hypot(dy, dz)
        ty, tz = dy / max(1e-6, seg_len), dz / max(1e-6, seg_len)
        # Outward radial normal in YZ plane
        ny, nz = -tz, ty
        # Verify outward normal points away from (yc, 0)
        if ny * (cy_s - yc) + nz * cz_s < 0.0:
            ny, nz = -ny, -nz
        _add_oriented_box(
            b,
            (0.5 * (x_a + x_b), cy_s, cz_s),
            (1.0, 0.0, 0.0),
            (0.0, ty, tz),
            (0.0, ny, nz),
            (0.5 * (x_b - x_a), seg_len * 0.52, thick * 0.5),
            col, mat_id, bevel=0.012, segments=1, smooth_deg=60.0,
        )

    c_alum_roof  = _make_aircraft_alum_fn((0.74, 0.75, 0.77), oil_strength=0.12)
    c_alum_mid   = _make_aircraft_alum_fn((0.66, 0.68, 0.71), oil_strength=0.18)
    c_alum_belly = _make_aircraft_alum_fn((0.50, 0.52, 0.55), oil_strength=0.24)

    for si in range(n_seg):
        a0 = ang_start + (ang_end - ang_start) * (si / float(n_seg))
        a1 = ang_start + (ang_end - ang_start) * ((si + 1) / float(n_seg))
        ym = yc + ry_mid * math.sin(0.5 * (a0 + a1))
        # Weathered brushed aircraft aluminum panel seams & oil streaks (MAT_STRUCT, zero rivets/red blotches!)
        seg_col = c_alum_roof if ym > 2.3 else (c_alum_mid if ym > 1.0 else c_alum_belly)
        in_window_band = (1.04 < ym < 2.48)
        if in_window_band:
            _add_hull_arc_strip(-5.20, -1.80, a0, a1, seg_col, MAT_STRUCT)
            _add_hull_arc_strip( 1.80,  5.20, a0, a1, seg_col, MAT_STRUCT)
        else:
            _add_hull_arc_strip(-5.20,  5.20, a0, a1, seg_col, MAT_STRUCT)

    # Window sill & header aluminum trim bars framing the North & South open firing windows (X in [-1.8, 1.8])
    for sgn in (-1.0, 1.0):
        b.add_box(W(0.0, 1.08, sgn * 1.96), (1.84, 0.055, 0.14), c_dark, MAT_STEEL, bevel=0.012, segments=1)
        b.add_box(W(0.0, 2.40, sgn * 1.62), (1.84, 0.055, 0.14), c_dark, MAT_STEEL, bevel=0.012, segments=1)

    # 4. Internal curved structural aircraft frame ribs (C-rings in zinc-chromate olive primer!)
    rib_xs = (-5.08, -3.55, -1.84, -0.60, 0.60, 1.84, 3.55, 5.08)
    for xr in rib_xs:
        is_mid = (-1.75 < xr < 1.75)
        for si in range(n_seg):
            a0 = ang_start + (ang_end - ang_start) * (si / float(n_seg))
            a1 = ang_start + (ang_end - ang_start) * ((si + 1) / float(n_seg))
            ym = yc + ry_mid * math.sin(0.5 * (a0 + a1))
            if is_mid and (1.04 < ym < 2.48):
                continue
            _add_hull_arc_strip(xr - 0.055, xr + 0.055, a0, a1, c_olive, MAT_STEEL, rad_off=-0.11, thick=0.09)

    # 5. Curved exterior weathered aviation slate-navy cheatline + dark panel seam straps + framed oval cabin windows
    c_livery_navy = (0.22, 0.30, 0.40)
    for sgn in (-1.0, 1.0):
        ang_c0 = math.radians(2.0) if sgn > 0 else math.radians(166.0)
        ang_c1 = math.radians(14.0) if sgn > 0 else math.radians(178.0)
        _add_hull_arc_strip(-5.16, -1.84, ang_c0, ang_c1, c_livery_navy, MAT_ARCH, rad_off=0.085, thick=0.028)
        _add_hull_arc_strip( 1.84,  5.16, ang_c0, ang_c1, c_livery_navy, MAT_ARCH, rad_off=0.085, thick=0.028)

        # Framed oval/rounded cabin windows on solid West & East flanks (X = -4.25, -3.45, -2.65, 2.65, 3.45, 4.25)
        w_ang = math.radians(19.0) if sgn > 0 else math.radians(161.0)
        wy = yc + (ry_out + 0.01) * math.sin(w_ang)
        wz = (rz_out + 0.01) * math.cos(w_ang)
        # Tangent & outward normal at window angle
        ty = ry_out * math.cos(w_ang)
        tz = -rz_out * math.sin(w_ang)
        tl = math.hypot(ty, tz)
        ty, tz = ty / tl, tz / tl
        ny, nz = -tz, ty
        if ny * (wy - yc) + nz * wz < 0.0:
            ny, nz = -ny, -nz
        for xw in (-4.30, -3.50, -2.70, 2.70, 3.50, 4.30):
            # Outer weathered oxidized aluminum oval bezel frame
            _add_oriented_box(b, (xw, wy, wz), (1.0, 0.0, 0.0), (0.0, ty, tz), (0.0, ny, nz),
                              (0.20, 0.25, 0.030), (0.42, 0.44, 0.46), MAT_STEEL, bevel=0.06, segments=2)
            # Recessed dark tinted oval glass pane
            _add_oriented_box(b, (xw, wy + ny * 0.015, wz + nz * 0.015), (1.0, 0.0, 0.0), (0.0, ty, tz), (0.0, ny, nz),
                              (0.145, 0.195, 0.022), (0.07, 0.11, 0.15), MAT_GLASS, bevel=0.05, segments=2)

    # 6. Torn metallic end bulkhead flanges & jagged torn aluminum tabs around West (X=-5.2) & East (X=+5.2) rims
    for end_x, sgn_x in ((-5.22, -1.0), (5.22, 1.0)):
        for si in range(n_seg):
            a0 = ang_start + (ang_end - ang_start) * (si / float(n_seg))
            a1 = ang_start + (ang_end - ang_start) * ((si + 1) / float(n_seg))
            # Staggered jagged torn aluminum skin overhang (0.08m to 0.34m!)
            jag = 0.08 + 0.24 * ((si * 7 + (3 if sgn_x > 0 else 1)) % 5) / 4.0
            xa = end_x - jag if sgn_x < 0 else end_x
            xb = end_x if sgn_x < 0 else end_x + jag
            col_t = c_dark if (si % 3 == 0) else c_alum_belly
            _add_hull_arc_strip(xa, xb, a0, a1, col_t, MAT_STEEL, rad_off=0.01, thick=0.06)


# =============================================================================
# MAP 1: CONCOURSE (MW2 Terminal-inspired sunlit airport concourse & tarmac)
# =============================================================================
def build_concourse():
    print("\n=== Building Map 1: CONCOURSE (Sunlit Airport Concourse & Tarmac) ===")
    b = SnapMeshBuilder(world_ao_mode=True)
    spec = MapSpecRecorder("concourse")

    c_terrazzo = (0.80, 0.78, 0.73)
    c_wall     = _add_weather_fn((0.83, 0.82, 0.79), top_y=5.5, dust=0.04)
    c_navy     = (0.17, 0.27, 0.40)   # Muted slate-navy international airport architecture (MAT_ARCH)
    c_silver   = (0.76, 0.79, 0.82)   # Brushed architectural aluminum/silver (MAT_ARCH)
    c_laminate = (0.86, 0.84, 0.80)   # Warm off-white architectural laminate (MAT_ARCH)
    c_steel    = (0.42, 0.45, 0.49)
    c_dark     = (0.14, 0.15, 0.17)
    c_white    = (0.88, 0.89, 0.90)
    c_glass    = (0.10, 0.17, 0.22)
    c_tug      = (0.82, 0.66, 0.16)
    c_counter  = (0.24, 0.36, 0.52)
    c_wood     = (0.50, 0.39, 0.27)
    c_haz      = (0.78, 0.62, 0.14)

    # 1. GROUNDED PLAYABLE FLOOR (Y = 0.0, 100% ny = 1.0 verified!)
    def concourse_floor_h(x, z_exp):
        return 0.0

    def concourse_floor_col(co, _n):
        x, zw = co.x, -co.z
        if x < 2.2:
            # Sunlit travertine/terrazzo airport terminal floor tiles with warm grout lines
            tx = abs((x * 0.5) % 1.0 - 0.5)
            tz = abs((zw * 0.5) % 1.0 - 0.5)
            grout = 0.08 if (tx > 0.46 or tz > 0.46) else 0.0
            n = noise.noise(Vector((x * 0.18, zw * 0.18, 1.0))) * 0.03
            # Subtle blue-grey walkway runner leading toward the boarding gate
            in_lane = (-3.2 < zw < 3.2) and (-16.0 < x < 2.0)
            if in_lane:
                return (0.56 - grout + n, 0.61 - grout + n, 0.66 - grout + n)
            return (0.76 - grout + n, 0.73 - grout + n, 0.67 - grout + n)
        else:
            # Sunlit concrete/asphalt airport tarmac apron with painted yellow safety lead-in line
            n1 = noise.noise(Vector((x * 0.22, zw * 0.22, 3.1))) * 0.04
            r, g, bl = 0.46 + n1, 0.46 + n1, 0.45 + n1
            # Yellow aircraft nose-gear lead-in guideline at X = 13.6
            if abs(x - 13.6) < 0.18 and -17.5 < zw < 17.5:
                return (0.82, 0.66, 0.16)
            # Painted white safety apron boundary near X = 3.2
            if abs(x - 3.2) < 0.14 and -18.5 < zw < 18.5:
                return (0.80, 0.80, 0.78)
            # Dark tire/oil scuffing beneath airliner & jetbridge stanchion
            d_ac = math.hypot(x - 13.6, zw)
            if d_ac < 6.5:
                oil = (1.0 - d_ac / 6.5) * 0.18
                r -= oil; g -= oil; bl -= oil
            return (max(0.18, r), max(0.18, g), max(0.18, bl))

    b.add_terrain_grid(64, 64, -20.6, 20.6, -20.6, 20.6, concourse_floor_h, concourse_floor_col, mat_id=MAT_CONC, smooth_deg=85.0)
    spec.add_aabb(-20.4, 20.4, -0.5, 0.0, -20.4, 20.4, MAT_CONC, label="concourse_floor")

    # 2. PERIMETER WALLS (X in [-20.4, 20.4], Z in [-20.4, 20.4])
    # West Terminal Skylight Curtain Wall (terrazzo knee-wall + tall mullions + arched skylight roof ribs!)
    spec.add_box_mesh_and_aabb(b, -20.4, -19.8, 0.0, 5.4, -20.4, 20.4, c_wall, MAT_CONC, sink_y=0.08, label="west_terminal_wall")
    # Continuous West & East upper clerestory ring-beams + skylight curtain framing (ZERO floating roof sockets!)
    b.add_box(W(-19.72, 6.76, 0.0), (0.24, 0.24, 20.1), c_navy, MAT_ARCH, bevel=0.015, segments=1)
    b.add_box(W(-19.72, 5.45, 0.0), (0.22, 0.12, 20.1), c_silver, MAT_ARCH, bevel=0.012, segments=1)
    b.add_box(W( 2.22, 6.76, 0.0), (0.28, 0.26, 20.1), c_navy, MAT_ARCH, bevel=0.015, segments=1)
    b.add_box(W( 2.22, 4.84, 0.0), (0.28, 0.16, 20.1), c_silver, MAT_ARCH, bevel=0.012, segments=1)
    # Clerestory tinted architectural glass strips between Y=4.95..6.56 along East gate facade & West upper curtain
    b.add_box(W( 2.22, 5.76, 0.0), (0.06, 0.78, 19.8), (0.14, 0.25, 0.34), MAT_GLASS)
    b.add_box(W(-19.72, 6.10, 0.0), (0.06, 0.54, 19.8), (0.14, 0.25, 0.34), MAT_GLASS)

    # Full-height East doorway jamb structural steel columns (Y=-0.06..6.88) supporting the continuous ring beam
    for zj in (-15.2, -11.4, -2.4, 2.4, 10.2, 14.4):
        b.add_box(W(2.22, 3.41, zj), (0.26, 3.47, 0.18), c_silver, MAT_ARCH, bevel=0.018, segments=1)
        b.add_box(W(2.22, 0.12, zj), (0.32, 0.14, 0.24), c_dark, MAT_STRUCT, bevel=0.012, segments=1)

    for zm in range(-18, 20, 4):
        # West vertical structural mullion rising continuously from floor to arch socket
        b.add_box(W(-19.72, 3.44, zm), (0.16, 3.50, 0.18), c_silver, MAT_ARCH, bevel=0.015, segments=1)
        b.add_box(W(-19.68, 6.76, zm), (0.26, 0.34, 0.34), c_navy, MAT_ARCH, bevel=0.025, segments=1)
        b.add_cyl(W(-19.78, 6.80, zm), W(-19.22, 6.95, zm), 0.22, 0.19, segs=12, color=c_silver, mat_id=MAT_ARCH)

        # East roof arch socket ALWAYS anchored down via continuous structural steel mullion column (ZERO floating blocks!)
        b.add_box(W( 2.18, 6.76, zm), (0.28, 0.34, 0.34), c_navy, MAT_ARCH, bevel=0.025, segments=1)
        b.add_cyl(W( 2.22, 6.80, zm), W( 1.66, 6.95, zm), 0.22, 0.19, segs=12, color=c_silver, mat_id=MAT_ARCH)
        # Check if zm falls inside an open doorway ([-15.2,-11.4], [-2.4,2.4], [10.2,14.4]):
        in_doorway = (-15.0 < zm < -11.6) or (-2.3 < zm < 2.3) or (10.4 < zm < 14.2)
        if in_doorway:
            # Anchored continuously from East ring beam / gate header (Y=4.74) directly into socket (Y=6.88)
            b.add_box(W(2.22, 5.81, zm), (0.22, 1.08, 0.22), c_silver, MAT_ARCH, bevel=0.015, segments=1)
        else:
            # Continuous full-height fluted structural mullion column from floor (Y=-0.06) to socket (Y=6.88)
            b.add_box(W(2.22, 3.41, zm), (0.22, 3.47, 0.22), c_silver, MAT_ARCH, bevel=0.015, segments=1)
            b.add_box(W(2.22, 0.12, zm), (0.28, 0.14, 0.28), c_dark, MAT_STRUCT, bevel=0.012, segments=1)

        # Smooth 18-segment curved brushed-aluminum vaulted roof arches from West (X=-19.8) to East (X=2.2) (no hidden internal caps!)
        n_arc = 18
        for ai in range(n_arc):
            t0 = ai / float(n_arc)
            t1 = (ai + 1) / float(n_arc)
            ax0 = -19.8 + 22.0 * t0
            ax1 = -19.8 + 22.0 * t1
            ay0 = 6.8 + 1.85 * math.sin(t0 * math.pi)
            ay1 = 6.8 + 1.85 * math.sin(t1 * math.pi)
            b.add_cyl(W(ax0, ay0, zm), W(ax1, ay1, zm), 0.15, 0.15, segs=8, color=c_silver, mat_id=MAT_ARCH, cap_ends=False, smooth_deg=78.0)

        # Recessed linear LED ceiling light fixtures suspended cleanly beneath each arch's opaque eaves!
        for lx_f in (-16.8, -0.8):
            ly_f = 6.8 + 1.85 * math.sin(((lx_f + 19.8) / 22.0) * math.pi) - 0.26
            b.add_box(W(lx_f, ly_f + 0.04, zm), (1.35, 0.045, 0.14), c_silver, MAT_ARCH, bevel=0.008, segments=1)
            b.add_box(W(lx_f, ly_f - 0.01, zm), (1.25, 0.018, 0.095), (1.0, 0.96, 0.88), MAT_EMISS)

    # Opaque architectural roof overhangs on outer West (X=-19.8..-14.4) & East (X=-3.2..2.2) curved eaves
    # (creates authentic MW2 Terminal interior-vs-exterior sunlit skylight contrast without darkening center hall!)
    for (t_a, t_b) in ((0.00, 0.12), (0.12, 0.24), (0.76, 0.88), (0.88, 1.00)):
        ax0, ax1 = -19.8 + 22.0 * t_a, -19.8 + 22.0 * t_b
        ay0 = 6.8 + 1.85 * math.sin(t_a * math.pi) + 0.16
        ay1 = 6.8 + 1.85 * math.sin(t_b * math.pi) + 0.16
        mx, my = 0.5 * (ax0 + ax1), 0.5 * (ay0 + ay1)
        seg_l = math.hypot(ax1 - ax0, ay1 - ay0)
        ang_r = math.atan2(ay1 - ay0, ax1 - ax0)
        b.add_box(W(mx, my, 0.0), (seg_l * 0.52, 0.09, 20.1), c_laminate, MAT_ARCH, rot_xyz=(0.0, 0.0, ang_r))

    # Exact vaulted roof arch height helper for purlins, column capitals & FIDS ceiling mounting beams
    def _concourse_arch_y(x_pos):
        t_a = max(0.0, min(1.0, (x_pos + 19.8) / 22.0))
        return 6.8 + 1.85 * math.sin(t_a * math.pi)

    # Central Vaulted Skylight: slim brushed-aluminum architectural sun-baffle purlins (ZERO opaque black glass planks!)
    c_anodized = (0.62, 0.65, 0.70)
    for px in (-14.4, -11.6, -8.8, -6.0, -3.2):
        py = _concourse_arch_y(px)
        b.add_cyl(W(px, py, -20.0), W(px, py, 20.0), 0.085, 0.085, segs=8, color=c_silver, mat_id=MAT_ARCH)
        # Sleek anodized brushed-aluminum sun-baffle blade above each skylight purlin (leaves bright blue sky wide open!)
        if -12.5 < px < -5.0:
            b.add_box(W(px, py + 0.11, 0.0), (0.11, 0.036, 19.9), c_anodized, MAT_STRUCT, bevel=0.008, segments=1)
    # Continuous central structural ridge spine beam at X=-8.2 tying vaulted roof arches & security column capitals together
    b.add_box(W(-8.2, _concourse_arch_y(-8.2) - 0.04, 0.0), (0.12, 0.11, 19.9), c_anodized, MAT_STRUCT, bevel=0.012, segments=1)

    # North, South & East Perimeter Enclosures
    spec.add_box_mesh_and_aabb(b, -20.4,  2.4, 0.0, 5.4, -20.4, -19.8, c_wall, MAT_CONC, sink_y=0.08, label="north_terminal_wall")
    # Clean modern Airport Departures header fascia (MAT_ARCH = 17, zero rusted shipping-container steel!)
    b.add_box(W(-9.0, 4.75, -19.70), (10.5, 0.42, 0.08), c_navy, MAT_ARCH, bevel=0.018, segments=1)
    b.add_box(W(-9.0, 5.18, -19.66), (10.55, 0.05, 0.10), c_silver, MAT_ARCH, bevel=0.01, segments=1)
    b.add_box(W(-9.0, 4.32, -19.66), (10.55, 0.05, 0.10), c_silver, MAT_ARCH, bevel=0.01, segments=1)
    spec.add_box_mesh_and_aabb(b,   2.4, 20.4, 0.0, 4.2, -20.4, -19.8, c_wall, MAT_CONC, sink_y=0.08, label="north_tarmac_wall")
    spec.add_box_mesh_and_aabb(b, -20.4,  2.4, 0.0, 5.4,  19.8,  20.4, c_wall, MAT_CONC, sink_y=0.08, label="south_terminal_wall")
    spec.add_box_mesh_and_aabb(b,   2.4, 20.4, 0.0, 4.2,  19.8,  20.4, c_wall, MAT_CONC, sink_y=0.08, label="south_tarmac_wall")
    spec.add_box_mesh_and_aabb(b,  19.8, 20.4, 0.0, 4.2, -20.4,  20.4, c_steel, MAT_STEEL, sink_y=0.08, label="east_blast_fence")
    # Angled jet-blast deflector louvers along East tarmac fence
    for zb in range(-16, 20, 4):
        b.add_box(W(19.65, 2.2, zb), (0.14, 2.0, 1.85), (0.42, 0.44, 0.48), MAT_STEEL, bevel=0.02, segments=1, rot_xyz=(0, 0, 0.16))

    # 3. TERMINAL-TO-TARMAC GLASS FACADE WALL (X in [2.0, 2.45])
    # Clean painted aluminum gate headers (MAT_ARCH = 17, col_mat=MAT_BLUE preserved for 1:1 map_specs parity!)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 0.0, 4.8, -19.8, -15.2, c_laminate, MAT_ARCH, col_mat=MAT_CONC, sink_y=0.06, label="gate_wall_n_end")
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 3.2, 4.8, -15.2, -11.4, c_navy, MAT_ARCH, col_mat=MAT_BLUE, label="gate_wall_n_door_header")
    b.add_box(W(2.22, 3.22, -13.3), (0.26, 0.06, 1.92), c_silver, MAT_ARCH, bevel=0.01, segments=1)
    # Mid-North glazed wall (clean architectural sill Y=0..1.15m + open window sightline + MAT_ARCH header Y=3.4..4.8m)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 0.0, 1.15, -11.4, -2.4, c_laminate, MAT_ARCH, col_mat=MAT_CONC, sink_y=0.06, label="gate_wall_mn_sill")
    b.add_box(W(2.22, 1.16, -6.9), (0.26, 0.04, 4.52), c_silver, MAT_ARCH, bevel=0.01, segments=1)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 3.4, 4.8, -11.4, -2.4, c_navy, MAT_ARCH, col_mat=MAT_BLUE, label="gate_wall_mn_header")
    b.add_box(W(2.22, 3.42, -6.9), (0.26, 0.06, 4.52), c_silver, MAT_ARCH, bevel=0.01, segments=1)
    for zm in (-8.4, -5.4):
        b.add_box(W(2.22, 2.25, zm), (0.12, 1.15, 0.12), c_silver, MAT_ARCH, bevel=0.012, segments=1)
    # Mid-South glazed wall (clean sill Y=0..1.15m + open window sightline + MAT_ARCH header Y=3.4..4.8m)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 0.0, 1.15, 2.4, 10.2, c_laminate, MAT_ARCH, col_mat=MAT_CONC, sink_y=0.06, label="gate_wall_ms_sill")
    b.add_box(W(2.22, 1.16, 6.3), (0.26, 0.04, 3.92), c_silver, MAT_ARCH, bevel=0.01, segments=1)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 3.4, 4.8, 2.4, 10.2, c_navy, MAT_ARCH, col_mat=MAT_BLUE, label="gate_wall_ms_header")
    b.add_box(W(2.22, 3.42, 6.3), (0.26, 0.06, 3.92), c_silver, MAT_ARCH, bevel=0.01, segments=1)
    for zm in (5.0, 7.6):
        b.add_box(W(2.22, 2.25, zm), (0.12, 1.15, 0.12), c_silver, MAT_ARCH, bevel=0.012, segments=1)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 3.2, 4.8, 10.2, 14.4, c_navy, MAT_ARCH, col_mat=MAT_BLUE, label="gate_wall_s_door_header")
    b.add_box(W(2.22, 3.22, 12.3), (0.26, 0.06, 2.12), c_silver, MAT_ARCH, bevel=0.01, segments=1)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 0.0, 4.8, 14.4, 19.8, c_laminate, MAT_ARCH, col_mat=MAT_CONC, sink_y=0.06, label="gate_wall_s_end")

    # 4. ELEVATED NORTH MEZZANINE BALCONY (Y = 3.2m, X in [-19.8, 2.0], Z in [-19.8, -11.5])
    # + 2 CLEAN SLOPED ESCALATOR RAMPS (West X in [-18.8, -16.2] & East X in [-2.2, 0.4], Z in [-11.5, -3.5])
    spec.add_box_mesh_and_aabb(b, -19.8, 2.0, 2.95, 3.20, -19.8, -11.5, c_terrazzo, MAT_CONC, bevel=0.02, label="north_mezzanine_deck")
    # Clean brushed-silver mezzanine deck edge fascia trim
    b.add_box(W(-8.9, 3.07, -11.46), (10.9, 0.14, 0.05), c_silver, MAT_ARCH, bevel=0.012, segments=1)
    # Fluted & paneled architectural mezzanine support columns (at Z = -11.8)
    for px in (-14.2, -9.0, -3.8):
        spec.add_box_mesh_and_aabb(b, px - 0.35, px + 0.35, 0.0, 2.95, -12.15, -11.45, c_silver, MAT_ARCH, col_mat=MAT_STEEL, sink_y=0.06, label=f"mezz_col_{px}")
        b.add_box(W(px, 0.14, -11.8), (0.40, 0.14, 0.40), c_dark, MAT_STRUCT, bevel=0.015, segments=1)
        b.add_box(W(px, 2.86, -11.8), (0.41, 0.09, 0.41), c_navy, MAT_ARCH, bevel=0.012, segments=1)
        for fl_off in (-0.18, 0.0, 0.18):
            b.add_box(W(px + fl_off, 1.50, -11.44), (0.045, 1.24, 0.025), c_laminate, MAT_ARCH)
            b.add_box(W(px + fl_off, 1.50, -12.16), (0.045, 1.24, 0.025), c_laminate, MAT_ARCH)
    # Waist-high mezzanine parapet walls + tempered glass balustrade partition & brushed stainless stanchions!
    spec.add_box_mesh_and_aabb(b, -15.8, -11.2, 3.20, 4.25, -11.85, -11.50, c_laminate, MAT_ARCH, col_mat=MAT_CONC, label="mezz_parapet_w")
    b.add_box(W(-13.5, 4.27, -11.675), (2.32, 0.04, 0.21), c_silver, MAT_ARCH, bevel=0.012, segments=1)
    b.add_box(W(-13.5, 3.72, -11.48), (2.30, 0.08, 0.03), c_navy, MAT_ARCH)
    # Tempered glass balustrade panel + stainless stanchions atop West mezzanine parapet
    b.add_box(W(-13.5, 4.56, -11.675), (2.22, 0.25, 0.018), (0.12, 0.24, 0.34), MAT_GLASS)
    b.add_cyl(W(-15.75, 4.82, -11.675), W(-11.25, 4.82, -11.675), 0.026, 0.026, segs=10, color=c_silver, mat_id=MAT_ARCH)
    for st_x in (-15.70, -13.50, -11.30):
        b.add_cyl(W(st_x, 4.26, -11.675), W(st_x, 4.82, -11.675), 0.022, 0.022, segs=8, color=c_silver, mat_id=MAT_ARCH)

    spec.add_box_mesh_and_aabb(b,  -9.6,  -4.2, 3.20, 4.25, -11.85, -11.50, c_laminate, MAT_ARCH, col_mat=MAT_CONC, label="mezz_parapet_e")
    b.add_box(W(-6.9, 4.27, -11.675), (2.72, 0.04, 0.21), c_silver, MAT_ARCH, bevel=0.012, segments=1)
    b.add_box(W(-6.9, 3.72, -11.48), (2.70, 0.08, 0.03), c_navy, MAT_ARCH)
    # Tempered glass balustrade panel + stainless stanchions atop East mezzanine parapet
    b.add_box(W(-6.9, 4.56, -11.675), (2.62, 0.25, 0.018), (0.12, 0.24, 0.34), MAT_GLASS)
    b.add_cyl(W(-9.55, 4.82, -11.675), W(-4.25, 4.82, -11.675), 0.026, 0.026, segs=10, color=c_silver, mat_id=MAT_ARCH)
    for st_x in (-9.50, -6.90, -4.30):
        b.add_cyl(W(st_x, 4.26, -11.675), W(st_x, 4.82, -11.675), 0.022, 0.022, segs=8, color=c_silver, mat_id=MAT_ARCH)
    # Upper mezzanine cafe counter (MAT_ARCH = 17, brushed silver base, airport navy body, warm laminate top!)
    _add_airport_counter(b, spec, -12.5, -6.5, 3.20, 4.35, -17.2, -15.8,
                         c_navy, c_silver, c_laminate, MAT_BLUE, label="mezz_cafe_counter", add_monitors=True, facing="+Z")
    # West Escalator Ramp (Z=-3.5 Y=0 -> Z=-11.5 Y=3.2m, 10 steps of 0.32m rise)
    _add_sloped_ramp_visual(b, -18.8, -16.2, -3.5, -11.5, 0.0, 3.20, 10, (0.42, 0.44, 0.48), MAT_STEEL, c_silver, axis='Z')
    spec.add_stepped_ramp_colliders(-18.8, -16.2, -3.5, -11.5, 0.0, 3.20, 10, mat=MAT_INVIS, axis='Z', label="west_escalator")
    # East Concourse Escalator Ramp (Z=-3.5 Y=0 -> Z=-11.5 Y=3.2m, 10 steps of 0.32m rise)
    _add_sloped_ramp_visual(b, -2.2, 0.4, -3.5, -11.5, 0.0, 3.20, 10, (0.42, 0.44, 0.48), MAT_STEEL, c_silver, axis='Z')
    spec.add_stepped_ramp_colliders(-2.2, 0.4, -3.5, -11.5, 0.0, 3.20, 10, mat=MAT_INVIS, axis='Z', label="east_escalator")

    # 5. FULL-HEIGHT SECURITY COLUMNS WITH ROOF V-STRUT CAPITALS + ANCHORED FIDS DEPARTURE BOARDS
    arch_zs = list(range(-18, 20, 4))  # [-18, -14, -10, -6, -2, 2, 6, 10, 14, 18]
    def _bracket_arch_z(z_val):
        z_lo = arch_zs[0]
        z_hi = arch_zs[-1]
        for zi in range(len(arch_zs) - 1):
            if arch_zs[zi] <= z_val <= arch_zs[zi + 1]:
                z_lo, z_hi = arch_zs[zi], arch_zs[zi + 1]
                break
        return z_lo, z_hi

    for zp in (-6.8, 0.0, 6.8):
        spec.add_box_mesh_and_aabb(b, -8.8, -7.6, 0.0, 4.8, zp - 0.55, zp + 0.55, c_laminate, MAT_ARCH, col_mat=MAT_CONC, sink_y=0.06, label=f"sec_pillar_{zp}")
        # Stainless kick-plinth, recessed dark architectural panel seams, vertical brushed-aluminum flutes & wayfinding band
        b.add_box(W(-8.2, 0.16, zp), (0.65, 0.16, 0.60), c_dark, MAT_STRUCT, bevel=0.015, segments=1)
        b.add_box(W(-8.2, 0.34, zp), (0.63, 0.04, 0.58), c_silver, MAT_ARCH, bevel=0.01, segments=1)
        b.add_box(W(-8.2, 3.25, zp), (0.64, 0.26, 0.59), c_navy, MAT_ARCH, bevel=0.012, segments=1)
        b.add_box(W(-8.2, 3.25, zp), (0.655, 0.035, 0.605), (0.98, 0.72, 0.18), MAT_EMISS)
        b.add_box(W(-8.2, 4.68, zp), (0.65, 0.14, 0.60), c_silver, MAT_ARCH, bevel=0.015, segments=1)
        # Vertical fluted cladding ribs & recessed horizontal panel reveals on all 4 column faces
        for fl_z in (-0.34, -0.12, 0.12, 0.34):
            b.add_box(W(-8.82, 1.80, zp + fl_z), (0.026, 1.38, 0.048), c_silver, MAT_ARCH)
            b.add_box(W(-7.58, 1.80, zp + fl_z), (0.026, 1.38, 0.048), c_silver, MAT_ARCH)
        for fl_x in (-0.36, -0.12, 0.12, 0.36):
            b.add_box(W(-8.2 + fl_x, 1.80, zp - 0.57), (0.048, 1.38, 0.026), c_silver, MAT_ARCH)
            b.add_box(W(-8.2 + fl_x, 1.80, zp + 0.57), (0.048, 1.38, 0.026), c_silver, MAT_ARCH)
        for ry_rev in (1.45, 2.45):
            b.add_box(W(-8.2, ry_rev, zp), (0.615, 0.022, 0.565), c_dark, MAT_STRUCT)
        # Upper architectural brushed-steel structural column shaft & 4-arm V-strut roof capital (y = 4.72..8.65, ZERO mid-air stops!)
        ridge_y = _concourse_arch_y(-8.2)
        b.add_cyl(W(-8.2, 4.72, zp), W(-8.2, 7.22, zp), 0.25, 0.21, segs=12, color=c_anodized, mat_id=MAT_STRUCT)
        # Machined steel capital collar hub at y = 7.20
        b.add_cyl(W(-8.2, 7.12, zp), W(-8.2, 7.34, zp), 0.30, 0.28, segs=12, color=c_dark, mat_id=MAT_STRUCT)
        # Central pin strut directly into ridge spine beam + 4 angled V-struts into overhead purlins (-8.8 & -6.0) and spine beam
        b.add_cyl(W(-8.2, 7.24, zp), W(-8.2, ridge_y, zp), 0.10, 0.09, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
        for sx_p in (-8.8, -6.0):
            py_p = _concourse_arch_y(sx_p)
            for dz_v in (-1.35, 1.35):
                b.add_cyl(W(-8.2, 7.22, zp), W(sx_p, py_p, zp + dz_v), 0.075, 0.068, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
        # Longitudinal V-struts locking into the ridge spine beam at adjacent arch bays
        for dz_s in (-1.65, 1.65):
            b.add_cyl(W(-8.2, 7.22, zp), W(-8.2, ridge_y - 0.04, zp + dz_s), 0.078, 0.070, segs=8, color=c_anodized, mat_id=MAT_STRUCT)

    # Hanging Glowing Slate-Navy & Amber FIDS Departure Boards (every hanger rod bolted to steel ceiling beams tied into roof arches!)
    def _add_fids_board(fx, fy, fz, width_x, facing_z=True):
        if facing_z:
            is_wall_mounted = (fz < -19.0)
            if is_wall_mounted:
                # Wall-mounted North terminal fascia board: twin horizontal steel brackets straight into North wall (ZERO floating sky rods!)
                for rx_h in (-width_x * 0.38, width_x * 0.38):
                    b.add_cyl(W(fx + rx_h, fy + 0.30, fz - 0.06), W(fx + rx_h, fy + 0.30, -19.82), 0.040, 0.040, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
                    b.add_cyl(W(fx + rx_h, fy - 0.30, fz - 0.06), W(fx + rx_h, fy - 0.30, -19.82), 0.040, 0.040, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
            else:
                # Suspended overhead FIDS: compute EXACT arch height at each rod's X + tie longitudinal steel ceiling mounting beams into nearest arch ribs!
                z_lo, z_hi = _bracket_arch_z(fz)
                rod_xs = (fx - width_x * 0.38, fx + width_x * 0.38)
                rod_tops = []
                for rx_abs in rod_xs:
                    top_y = _concourse_arch_y(rx_abs)
                    rod_tops.append((rx_abs, top_y))
                    # Vertical suspension rod with top ceiling flange clevis
                    b.add_cyl(W(rx_abs, fy + 0.55, fz), W(rx_abs, top_y, fz), 0.032, 0.032, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
                    b.add_box(W(rx_abs, top_y - 0.04, fz), (0.085, 0.035, 0.095), c_dark, MAT_STRUCT)
                    # Horizontal longitudinal steel ceiling mounting beam running from arch z_lo to arch z_hi at exact arch height!
                    b.add_cyl(W(rx_abs, top_y, z_lo), W(rx_abs, top_y, z_hi), 0.062, 0.062, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
                # Transverse horizontal spreader beam connecting the twin rod tops
                b.add_cyl(W(rod_tops[0][0], rod_tops[0][1] - 0.05, fz), W(rod_tops[1][0], rod_tops[1][1] - 0.05, fz),
                          0.052, 0.052, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
            # Dark anodized housing + beveled brushed-aluminum perimeter frame
            b.add_box(W(fx, fy, fz), (width_x * 0.5, 0.56, 0.085), c_dark, MAT_POLYMER, bevel=0.018, segments=1)
            b.add_box(W(fx, fy + 0.56, fz), (width_x * 0.52, 0.038, 0.105), c_anodized, MAT_STRUCT, bevel=0.01, segments=1)
            b.add_box(W(fx, fy - 0.56, fz), (width_x * 0.52, 0.032, 0.100), c_anodized, MAT_STRUCT, bevel=0.01, segments=1)
            # Crisp multi-column FIDS gate/flight/destination/time/status screen bars on front & back
            for sgn_f in (-1.0, 1.0):
                b.add_box(W(fx, fy, fz + sgn_f * 0.086), (width_x * 0.47, 0.49, 0.008), (0.04, 0.08, 0.16), MAT_EMISS)
                b.add_box(W(fx, fy + 0.39, fz + sgn_f * 0.092), (width_x * 0.45, 0.070, 0.006), (0.14, 0.46, 0.84), MAT_EMISS)
                for row_i in range(4):
                    ry_row = fy + 0.19 - row_i * 0.155
                    # Col 1: Flight / Gate code chip (crisp cyan-white)
                    b.add_box(W(fx - width_x * 0.35, ry_row, fz + sgn_f * 0.093), (width_x * 0.075, 0.026, 0.005), (0.64, 0.88, 1.00), MAT_EMISS)
                    # Col 2: Destination bar (amber / warm white alternating)
                    dcol = (0.98, 0.74, 0.18) if (row_i % 2 == 0) else (0.86, 0.90, 0.96)
                    b.add_box(W(fx - width_x * 0.08, ry_row, fz + sgn_f * 0.093), (width_x * 0.165, 0.026, 0.005), dcol, MAT_EMISS)
                    # Col 3: Scheduled departure time block
                    b.add_box(W(fx + width_x * 0.16, ry_row, fz + sgn_f * 0.093), (width_x * 0.055, 0.026, 0.005), (0.96, 0.78, 0.24), MAT_EMISS)
                    # Col 4: Boarding / On-Time / Delayed status pill
                    scol = (0.20, 0.92, 0.46) if row_i != 2 else (1.00, 0.48, 0.14)
                    b.add_box(W(fx + width_x * 0.33, ry_row, fz + sgn_f * 0.093), (width_x * 0.090, 0.028, 0.005), scol, MAT_EMISS)
        else:
            # East gate-header boards (fx = 1.88): compute exact arch height + tie rods directly into longitudinal ceiling beam & East ring-beam!
            top_y = _concourse_arch_y(fx)
            z_lo, z_hi = _bracket_arch_z(fz)
            for rz_h in (-width_x * 0.38, width_x * 0.38):
                b.add_cyl(W(fx, fy + 0.52, fz + rz_h), W(fx, top_y, fz + rz_h), 0.032, 0.032, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
                # Horizontal steel tie strut from each rod top directly into East clerestory ring-beam (x = 2.22, y = 6.76)
                b.add_cyl(W(fx, top_y, fz + rz_h), W(2.22, 6.76, fz + rz_h), 0.048, 0.048, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
            # Longitudinal steel ceiling mounting beam anchoring rod tops directly between arch z_lo and arch z_hi
            b.add_cyl(W(fx, top_y, min(z_lo, fz - width_x * 0.42)), W(fx, top_y, max(z_hi, fz + width_x * 0.42)),
                      0.058, 0.058, segs=8, color=c_anodized, mat_id=MAT_STRUCT)
            b.add_box(W(fx, fy, fz), (0.085, 0.52, width_x * 0.5), c_dark, MAT_POLYMER, bevel=0.018, segments=1)
            b.add_box(W(fx, fy + 0.52, fz), (0.100, 0.034, width_x * 0.52), c_anodized, MAT_STRUCT, bevel=0.01, segments=1)
            b.add_box(W(fx - 0.086, fy, fz), (0.008, 0.46, width_x * 0.46), (0.04, 0.08, 0.16), MAT_EMISS)
            b.add_box(W(fx - 0.092, fy + 0.35, fz), (0.006, 0.072, width_x * 0.44), (0.14, 0.46, 0.84), MAT_EMISS)
            for row_i in range(3):
                ry_r = fy + 0.13 - row_i * 0.18
                b.add_box(W(fx - 0.093, ry_r, fz - width_x * 0.14), (0.005, 0.032, width_x * 0.24), (0.98, 0.74, 0.18) if row_i != 1 else (0.76, 0.90, 1.00), MAT_EMISS)
                b.add_box(W(fx - 0.093, ry_r, fz + width_x * 0.24), (0.005, 0.032, width_x * 0.12), (0.20, 0.92, 0.46) if row_i != 2 else (1.00, 0.48, 0.14), MAT_EMISS)

    # Central concourse overhead FIDS departure boards & North/South wall backlit arrival boards
    _add_fids_board(-13.5, 5.15,  -4.0, 3.8, facing_z=True)
    _add_fids_board( -3.5, 5.15,   4.0, 3.8, facing_z=True)
    _add_fids_board( -9.0, 4.75, -19.55, 6.4, facing_z=True)
    # Illuminated Gate B1 / Gate B4 (Jetbridge) / Gate B6 headers along East concourse glass wall
    _add_fids_board(  1.88, 4.25, -13.3, 2.8, facing_z=False)
    _add_fids_board(  1.88, 4.30,   0.0, 3.6, facing_z=False)
    _add_fids_board(  1.88, 4.25,  12.3, 2.8, facing_z=False)

    # Sleek brushed-stainless glass partition stanchions flanking check-in & lounge edges (non-blocking)
    for (sx_g, sz_a, sz_b) in ((-11.1, 14.0, 15.8), (-18.4, 3.8, 6.4)):
        mz_g = 0.5 * (sz_a + sz_b)
        hz_g = 0.5 * abs(sz_b - sz_a)
        b.add_box(W(sx_g, 0.62, mz_g), (0.022, 0.46, hz_g), (0.14, 0.26, 0.36), MAT_GLASS)
        for z_p in (sz_a, sz_b):
            b.add_cyl(W(sx_g, -0.02, z_p), W(sx_g, 1.12, z_p), 0.028, 0.028, segs=8, color=c_silver, mat_id=MAT_ARCH)
            b.add_cyl(W(sx_g, -0.02, z_p), W(sx_g, 0.04, z_p), 0.085, 0.075, segs=12, color=c_dark, mat_id=MAT_STRUCT)
        b.add_cyl(W(sx_g, 1.12, sz_a), W(sx_g, 1.12, sz_b), 0.022, 0.022, segs=8, color=c_silver, mat_id=MAT_ARCH)
    # 2 Walk-through Metal Detector Arches (wide 1.8m walk-through clearance!) + X-ray baggage scanner booths
    for (za, lbl) in ((-3.4, "md_n"), (3.4, "md_s")):
        b.add_box(W(-8.2, 1.35, za - 1.05), (0.36, 1.35, 0.14), c_laminate, MAT_ARCH, bevel=0.022, segments=1)
        b.add_box(W(-8.2, 1.35, za + 1.05), (0.36, 1.35, 0.14), c_laminate, MAT_ARCH, bevel=0.022, segments=1)
        b.add_box(W(-8.2, 2.65, za), (0.38, 0.22, 1.22), c_navy, MAT_ARCH, bevel=0.022, segments=1)
        b.add_box(W(-8.2, 2.86, za), (0.40, 0.04, 1.24), c_silver, MAT_ARCH, bevel=0.01, segments=1)
        b.add_box(W(-8.59, 2.68, za), (0.02, 0.06, 0.55), (0.20, 1.0, 0.42), MAT_EMISS)  # Green clearance indicator bar
        # Airport X-ray baggage conveyor tunnel beside arch (keeps exact 1:1 collider AABB unchanged!)
        spec.add_aabb(-10.4, -9.2, 0.0, 1.15, za - 0.85, za + 0.85, MAT_STEEL, label=f"{lbl}_xray")
        # Dark recessed caster kickplate base (y = -0.04..0.10)
        b.add_box(W(-9.8, 0.03, za), (0.54, 0.07, 0.79), c_dark, MAT_POLYMER)
        # Lower brushed-steel conveyor chassis (y = 0.10..0.72, full AABB footprint) + stainless rub rail
        b.add_box(W(-9.8, 0.41, za), (0.60, 0.31, 0.85), c_silver, MAT_ARCH, bevel=0.018, segments=1)
        b.add_box(W(-9.8, 0.71, za), (0.615, 0.022, 0.86), c_steel, MAT_STRUCT, bevel=0.008, segments=1)
        # Recessed dark side ventilation louver panels on both +/-X chassis flanks
        for sx_l in (-0.602, 0.602):
            b.add_box(W(-9.8 + sx_l, 0.38, za), (0.010, 0.14, 0.48), c_dark, MAT_STRUCT)
            for ly_v in (0.30, 0.38, 0.46):
                b.add_box(W(-9.8 + sx_l * 1.008, ly_v, za), (0.008, 0.010, 0.46), c_steel, MAT_STRUCT)
        # Dark rubber conveyor belt + stainless entry/exit roller beds (y = 0.68..0.74) & side guide rails
        b.add_box(W(-9.8, 0.732, za), (0.44, 0.014, 0.84), (0.14, 0.15, 0.17), MAT_POLYMER)
        for sx_r in (-0.49, 0.49):
            for sz_r in (-0.68, 0.68):
                b.add_box(W(-9.8 + sx_r, 0.77, za + sz_r), (0.035, 0.032, 0.16), c_silver, MAT_STRUCT, bevel=0.006, segments=1)
        for rz_c in (-0.80, -0.69, -0.58, 0.58, 0.69, 0.80):
            b.add_cyl(W(-10.22, 0.742, za + rz_c), W(-9.38, 0.742, za + rz_c), 0.022, 0.022, segs=8, color=c_silver, mat_id=MAT_STRUCT)
        # Raised central slate-navy/charcoal radiation tunnel hood (y = 0.72..1.38, z half-extent 0.50)
        b.add_box(W(-9.8, 1.05, za), (0.58, 0.33, 0.50), c_navy, MAT_ARCH, bevel=0.026, segments=1)
        b.add_box(W(-9.8, 1.39, za), (0.54, 0.016, 0.46), c_silver, MAT_STRUCT, bevel=0.008, segments=1)
        b.add_box(W(-9.8, 1.415, za), (0.04, 0.016, 0.04), (0.98, 0.58, 0.12), MAT_EMISS)
        # Both +/-Z tunnel portals: brushed stainless trim frames + dark recessed flexible rubber strip-curtains (y = 0.74..1.28)
        for sgn_z in (-1.0, 1.0):
            zp_f = za + sgn_z * 0.502
            b.add_box(W(-9.8, 1.325, zp_f), (0.48, 0.026, 0.016), c_silver, MAT_STRUCT, bevel=0.005, segments=1)
            for sx_j in (-0.45, 0.45):
                b.add_box(W(-9.8 + sx_j, 1.03, zp_f), (0.028, 0.29, 0.016), c_silver, MAT_STRUCT, bevel=0.005, segments=1)
            b.add_box(W(-9.8, 1.01, za + sgn_z * 0.494), (0.43, 0.27, 0.012), (0.06, 0.07, 0.09), MAT_POLYMER)
            for si_c in (-2, -1, 0, 1, 2):
                b.add_box(W(-9.8 + si_c * 0.165, 1.01, za + sgn_z * 0.508), (0.072, 0.26, 0.008), (0.11, 0.12, 0.14), MAT_POLYMER)
        # Slim angled security operator monitor arm on the inner (+X) side facing the checkpoint arch
        b.add_cyl(W(-9.18, 0.72, za - 0.18), W(-9.14, 1.40, za - 0.18), 0.022, 0.018, segs=8, color=c_silver, mat_id=MAT_STRUCT)
        b.add_cyl(W(-9.14, 1.38, za - 0.18), W(-9.02, 1.44, za - 0.12), 0.016, 0.015, segs=6, color=c_dark, mat_id=MAT_STRUCT)
        b.add_box(W(-9.00, 1.48, za - 0.10), (0.016, 0.15, 0.23), c_dark, MAT_POLYMER, bevel=0.006, segments=1, rot_xyz=(0.0, -0.32, 0.0))
        b.add_box(W(-8.982, 1.48, za - 0.095), (0.004, 0.125, 0.205), (0.14, 0.52, 0.74), MAT_EMISS, rot_xyz=(0.0, -0.32, 0.0))
    # South Security Checkpoint Desk (MAT_ARCH clean brushed silver + navy + warm laminate!)
    _add_airport_counter(b, spec, -8.8, -7.2, 0.0, 1.18, 9.8, 13.8,
                         c_navy, c_silver, c_laminate, MAT_CONC, label="sec_south_desk", add_monitors=True, facing="-X")

    # 6. CHECK-IN COUNTERS, MODERN AIRPORT SEATING BENCHES & MULTI-PIECE CONTOURED LUGGAGE
    _add_airport_counter(b, spec, -17.6, -11.4, 0.0, 1.15, 14.2, 15.6,
                         c_navy, c_silver, c_laminate, MAT_CONC, label="checkin_counter_sw", add_monitors=True, facing="-Z")
    _add_airport_counter(b, spec, -16.8, -14.0, 0.0, 1.15, 4.2, 6.2,
                         c_laminate, c_silver, c_navy, MAT_CONC, label="concourse_kiosk_w", add_monitors=True, facing="+X")
    # Clean modern terminal waiting benches with stainless bases & armrests (placed cleanly along lounge edges)
    _add_airport_bench(b, -18.8, 0.0,  8.2, n_seats=4, rot_y=math.pi * 0.5, silver_col=c_silver)
    _add_airport_bench(b, -18.8, 0.0, 11.8, n_seats=4, rot_y=math.pi * 0.5, silver_col=c_silver)
    _add_airport_bench(b,   0.9, 0.0, -6.8, n_seats=4, rot_y=-math.pi * 0.5, silver_col=c_silver)
    _add_airport_bench(b,   0.9, 0.0,  6.2, n_seats=4, rot_y=-math.pi * 0.5, silver_col=c_silver)
    _add_airport_bench(b, -15.5, 3.2, -18.8, n_seats=4, rot_y=0.0, silver_col=c_silver)
    # Multi-piece contoured luggage stacks on stainless baggage trolleys (exact 1:1 collider footprints!)
    for (lx, lz, hx, hy, hz, col, lbl) in [
        (-13.8, 9.6, 1.05, 0.55, 0.72, (0.34, 0.20, 0.18), "luggage_stack_1"),
        (-4.5,  7.4, 1.15, 0.56, 0.68, (0.20, 0.30, 0.44), "luggage_stack_2"),
        (-4.2, -7.8, 1.10, 0.56, 0.68, (0.38, 0.32, 0.24), "luggage_stack_3"),
        (-14.2,-6.8, 1.05, 0.58, 0.75, (0.26, 0.32, 0.28), "luggage_stack_4"),
    ]:
        _add_luggage_cluster(b, spec, lx, lz, hx, hy, hz, col, c_silver, c_dark, label=lbl)

    # 7. ENCLOSED BOARDING JETBRIDGE (Y = 1.60m, X in [2.0, 10.4], Z in [-2.4, 2.4])
    # + Terminal boarding ramp ascending cleanly from X = -3.0 (Y=0.0) to X = 2.0 (Y=1.60m)!
    _add_sloped_ramp_visual(b, -3.0, 2.0, -2.0, 2.0, 0.0, 1.60, 5, (0.38, 0.42, 0.48), MAT_STEEL, c_navy, axis='X')
    spec.add_stepped_ramp_colliders(-3.0, 2.0, -2.0, 2.0, 0.0, 1.60, 5, mat=MAT_INVIS, axis='X', label="gate_boarding_ramp")
    # Jetbridge walkable floor slab (Y = 1.40..1.60m)
    spec.add_box_mesh_and_aabb(b, 2.0, 10.6, 1.40, 1.60, -2.4, 2.4, c_steel, MAT_STEEL, label="jetbridge_floor")
    # Jetbridge North & South side waist walls (Y = 1.60..2.75m, open shooting windows above!) + roof (Y = 4.05..4.30m)
    spec.add_box_mesh_and_aabb(b, 2.2, 10.4, 1.60, 2.75, -2.45, -2.18, c_white, MAT_STEEL, label="jetbridge_wall_n")
    spec.add_box_mesh_and_aabb(b, 2.2, 10.4, 1.60, 2.75,  2.18,  2.45, c_white, MAT_STEEL, label="jetbridge_wall_s")
    spec.add_box_mesh_and_aabb(b, 2.0, 10.6, 4.05, 4.32, -2.50,  2.50, c_white, MAT_STEEL, label="jetbridge_roof")
    # Jetbridge structural window mullions + ribbed rubber accordion bellows + tarmac support stanchion
    for jx in (3.6, 5.6, 7.6, 9.6):
        b.add_box(W(jx, 3.40, -2.32), (0.10, 0.68, 0.12), c_navy, MAT_STEEL)
        b.add_box(W(jx, 3.40,  2.32), (0.10, 0.68, 0.12), c_navy, MAT_STEEL)
    b.add_box(W(10.55, 2.85, 0.0), (0.30, 1.45, 2.45), c_dark, MAT_POLYMER, bevel=0.04, segments=1)  # Accordion seal
    # Twin hydraulic tarmac support column under jetbridge (at X = 6.2, Z = 0)
    spec.add_box_mesh_and_aabb(b, 5.8, 6.6, 0.0, 1.40, -0.45, 0.45, c_steel, MAT_STEEL, sink_y=0.06, label="jetbridge_stanchion")

    # 8. SLEEK PARKED COMMERCIAL AIRLINER FUSELAGE (X in [10.4, 17.2], Z in [-10.5, 10.5])
    # Walkable hollow cabin at Y = 1.60m, open West boarding doorway (Z in [-2.0, 2.0]),
    # open South rear boarding air-stairs (Z in [7.2, 12.2]), and North cockpit sightline!
    # Main cabin floor slab (X in [10.8, 16.4], Z in [-8.2, 7.8], Y = 1.40..1.60m)
    spec.add_box_mesh_and_aabb(b, 10.8, 16.4, 1.40, 1.60, -8.2, 7.8, (0.36, 0.40, 0.46), MAT_STEEL, label="plane_cabin_floor")
    # Airliner curved lower belly & landing gear resting on tarmac
    b.add_box(W(13.6, 1.24, -0.2), (2.35, 0.18, 7.8), (0.66, 0.68, 0.72), MAT_STEEL, bevel=0.14, segments=2)
    # Landing gear struts & tires grounded at Y = 0.0
    for (gx, gz) in ((13.6, -7.8), (11.6, 1.2), (15.6, 1.2)):
        b.add_cyl(W(gx, 0.35, gz), W(gx, 1.42, gz), 0.14, 0.12, segs=10, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(gx - 0.28, 0.38, gz), W(gx + 0.28, 0.38, gz), 0.38, 0.38, segs=14, color=c_dark, mat_id=MAT_CLOTH)
    # West cabin hull wall (split for open jetbridge doorway Z in [-2.1, 2.1]!)
    spec.add_box_mesh_and_aabb(b, 10.6, 11.1, 1.60, 4.15, -7.8, -2.1, c_white, MAT_STEEL, col_mat=MAT_INVIS, label="plane_wall_w_north")
    spec.add_box_mesh_and_aabb(b, 10.6, 11.1, 1.60, 4.15,  2.1,  7.4, c_white, MAT_STEEL, col_mat=MAT_INVIS, label="plane_wall_w_south")
    # East cabin hull wall (solid white/navy curved side with passenger window strip!)
    spec.add_box_mesh_and_aabb(b, 16.1, 16.6, 1.60, 4.15, -7.8,  7.4, c_white, MAT_STEEL, col_mat=MAT_INVIS, label="plane_wall_east")
    # Iconic navy-blue airline cheatline stripes & passenger window recesses on exterior fuselage
    b.add_box(W(16.65, 2.75, -0.2), (0.06, 0.32, 7.6), c_navy, MAT_ARCH)
    b.add_box(W(10.55, 2.75, -5.0), (0.06, 0.32, 2.8), c_navy, MAT_ARCH)
    b.add_box(W(10.55, 2.75,  4.8), (0.06, 0.32, 2.6), c_navy, MAT_ARCH)
    for zw in range(-6, 7, 2):
        b.add_box(W(16.68, 3.15, zw), (0.04, 0.22, 0.32), c_glass, MAT_GLASS)
        if abs(zw) > 2.2:
            b.add_box(W(10.52, 3.15, zw), (0.04, 0.22, 0.32), c_glass, MAT_GLASS)
    # Arched white cabin roof crown (Y = 4.15..4.75m, clear 2.55m interior headroom!)
    spec.add_box_mesh_and_aabb(b, 10.7, 16.5, 4.15, 4.55, -7.8, 7.6, c_white, MAT_STEEL, col_mat=MAT_INVIS, label="plane_cabin_roof")
    b.add_box(W(13.6, 4.65, -0.1), (2.15, 0.26, 7.6), c_white, MAT_STEEL, bevel=0.22, segments=2)
    # Interior cabin seat-row cover blocks (waist-high airline seat banks flanking center aisle X in [12.7, 14.5]!)
    spec.add_box_mesh_and_aabb(b, 11.2, 12.6, 1.60, 2.62, -6.2, -3.4, c_navy, MAT_POLYMER, label="plane_seats_nw")
    spec.add_box_mesh_and_aabb(b, 14.6, 16.0, 1.60, 2.62, -6.2, -3.4, c_navy, MAT_POLYMER, label="plane_seats_ne")
    spec.add_box_mesh_and_aabb(b, 11.2, 12.6, 1.60, 2.62,  3.2,  6.0, c_navy, MAT_POLYMER, label="plane_seats_sw")
    spec.add_box_mesh_and_aabb(b, 14.6, 16.0, 1.60, 2.62,  3.2,  6.0, c_navy, MAT_POLYMER, label="plane_seats_se")
    # North Cockpit Nosecone with open panoramic forward sightline window!
    spec.add_box_mesh_and_aabb(b, 11.4, 15.8, 1.60, 2.68, -9.8, -7.8, c_white, MAT_STEEL, col_mat=MAT_INVIS, label="plane_cockpit_sill")
    b.add_cyl(W(13.6, 2.55, -8.2), W(13.6, 2.10, -11.4), 2.35, 0.42, segs=16, color=c_white, mat_id=MAT_STEEL)
    b.add_box(W(13.6, 3.15, -9.4), (1.85, 0.45, 0.35), c_glass, MAT_GLASS, bevel=0.06, segments=1)
    # South Rear Tailcone + Towering Navy-Blue Vertical Tail Fin!
    b.add_cyl(W(13.6, 3.25, 7.6), W(13.6, 3.60, 11.8), 2.10, 0.48, segs=14, color=c_white, mat_id=MAT_STEEL)
    b.add_box(W(13.6, 6.20, 9.4), (0.28, 2.35, 1.95), c_navy, MAT_ARCH, bevel=0.08, segments=1, rot_xyz=(0.24, 0, 0))
    b.add_box(W(13.6, 3.65, 10.2), (3.40, 0.16, 1.05), c_white, MAT_STEEL, bevel=0.04, segments=1)
    # Rear Boarding Air-Stair Ramp (South-West rear door Z=7.4 Y=1.60 -> Z=12.4 Y=0.0, 5 smooth steps!)
    _add_sloped_ramp_visual(b, 11.6, 14.2, 12.4, 7.4, 0.0, 1.60, 5, (0.48, 0.50, 0.54), MAT_STEEL, c_haz, axis='Z')
    spec.add_stepped_ramp_colliders(11.6, 14.2, 12.4, 7.4, 0.0, 1.60, 5, mat=MAT_INVIS, axis='Z', label="plane_rear_airstairs")
    # Swept aluminum main wings (high clearance over tarmac + under-wing turbofan engine!)
    b.add_box(W(18.0, 2.45, 0.8), (1.75, 0.20, 3.2), (0.76, 0.78, 0.81), MAT_STEEL, bevel=0.05, segments=1)
    b.add_cyl(W(17.8, 1.55, -2.0), W(17.8, 1.55, 1.2), 0.78, 0.70, segs=16, color=c_steel, mat_id=MAT_DRUM)
    b.add_cyl(W(17.8, 1.55, -2.05), W(17.8, 1.55, -1.75), 0.74, 0.74, segs=16, color=c_dark, mat_id=MAT_GUNMET)

    # 9. TARMAC GROUND SUPPORT PROPS: BAGGAGE TRACTOR, LUGGAGE CART, CARGO PALLETS & FUEL BARRELS
    # Yellow Baggage Tractor (X in [5.4, 7.6], Z in [12.6, 15.2], Y = 0..1.55m)
    spec.add_box_mesh_and_aabb(b, 5.4, 7.6, 0.0, 1.35, 12.6, 15.2, c_tug, MAT_DRUM, col_mat=MAT_INVIS, sink_y=0.02, label="tarmac_baggage_tractor")
    b.add_box(W(6.5, 1.68, 13.9), (0.95, 0.38, 0.80), c_dark, MAT_STEEL, bevel=0.03, segments=1)
    for (wx, wz) in ((5.35, 13.0), (7.65, 13.0), (5.35, 14.8), (7.65, 14.8)):
        b.add_cyl(W(wx - 0.14, 0.34, wz), W(wx + 0.14, 0.34, wz), 0.34, 0.34, segs=12, color=c_dark, mat_id=MAT_CLOTH)
    # Towed Luggage Cart behind tractor (X in [5.5, 7.5], Z in [16.0, 18.4])
    spec.add_box_mesh_and_aabb(b, 5.5, 7.5, 0.0, 1.15, 16.0, 18.4, c_steel, MAT_STEEL, col_mat=MAT_INVIS, sink_y=0.02, label="tarmac_luggage_cart")
    b.add_box(W(6.5, 1.35, 17.2), (0.85, 0.25, 0.98), (0.34, 0.26, 0.22), MAT_CLOTH, bevel=0.04, segments=1)
    # Aluminum Air-Cargo ULD Container & Wooden Cargo Pallets on North Tarmac
    spec.add_box_mesh_and_aabb(b, 5.6, 8.2, 0.0, 1.48, -10.8, -8.4, (0.64, 0.66, 0.70), MAT_STEEL, sink_y=0.04, label="tarmac_cargo_uld_n")
    spec.add_box_mesh_and_aabb(b, 13.8, 16.8, 0.0, 1.24, -16.8, -14.6, c_wood, MAT_WOOD, sink_y=0.04, label="tarmac_cargo_pallet_ne")
    spec.add_box_mesh_and_aabb(b, 5.8, 8.2, 0.0, 1.10, 5.4, 7.2, c_wood, MAT_WOOD, sink_y=0.04, label="tarmac_crate_se")
    # Jet-A Fuel Barrels cluster on tarmac
    for idx, (dx, dz, dcol) in enumerate(((16.8, 15.2, (0.60, 0.22, 0.14)), (17.6, 14.8, (0.20, 0.34, 0.50)), (8.6, -15.6, (0.62, 0.50, 0.14)))):
        b.add_cyl(W(dx, -0.04, dz), W(dx, 0.92, dz), 0.32, 0.32, segs=16, color=dcol, mat_id=MAT_DRUM)
        b.add_cyl(W(dx, 0.30, dz), W(dx, 0.35, dz), 0.34, 0.34, segs=16, color=c_dark, mat_id=MAT_STEEL)
        b.add_cyl(W(dx, 0.64, dz), W(dx, 0.69, dz), 0.34, 0.34, segs=16, color=c_dark, mat_id=MAT_STEEL)
        spec.add_aabb(dx - 0.34, dx + 0.34, 0.0, 0.94, dz - 0.34, dz + 0.34, MAT_INVIS, label=f"tarmac_barrel_{idx}")

    b.export(
        os.path.join(OUT_DIR, "concourse_props.snapmesh"),
        bvh_ao=True, ao_rays=16, ao_max_dist=2.0, ao_strength=0.42,
        verify_inner_terrain=True,
    )

    # --- CONCOURSE EXTERIOR (ATC Tower, Runway Markings, Hangars, Sunlit Horizon Hills) ---
    be = SnapMeshBuilder(world_ao_mode=True)

    def ext_h(x, z_exp):
        zw = -z_exp
        d = max(abs(x), abs(zw))
        if d < 20.0:
            return -0.25
        # Flat concrete airport runway apron out to 62m, gently rising into sunlit distant hills
        t_hill = _smoothstep(60.0, 108.0, d)
        h_n = 0.5 + 0.5 * noise.noise(Vector((x * 0.015 + 1.4, zw * 0.015 - 2.1, 4.0)))
        h_n2 = 0.5 + 0.5 * noise.noise(Vector((x * 0.035 - 3.2, zw * 0.035 + 1.7, 7.2)))
        return -0.04 + t_hill * (14.5 * h_n + 4.5 * h_n2)

    def ext_col(co, n):
        x, zw = co.x, -co.z
        d = max(abs(x), abs(zw))
        if d < 62.0:
            # Airport tarmac & East runway markings
            if 34.0 < x < 54.0:
                # Active North-South asphalt runway with crisp white centerline dashes & threshold bars!
                if abs(x - 44.0) < 0.75 and (int(math.floor(zw * 0.12)) % 2 == 0):
                    return (0.88, 0.88, 0.86)
                if abs(abs(zw) - 42.0) < 3.5 and (int(math.floor((x - 34.0) * 0.6)) % 2 == 0):
                    return (0.86, 0.86, 0.84)
                return (0.30, 0.31, 0.33)
            if abs(x - 28.0) < 0.35:
                return (0.82, 0.66, 0.16)  # Yellow taxiway line
            return (0.48, 0.48, 0.46)
        # Soft sunlit arid coastal hills around the airport perimeter
        t = _smoothstep(60.0, 95.0, d)
        return (0.58 * t + 0.48 * (1.0 - t), 0.54 * t + 0.47 * (1.0 - t), 0.44 * t + 0.44 * (1.0 - t))

    be.add_terrain_grid(
        80, 80, -115.0, 115.0, -115.0, 115.0,
        ext_h, ext_col, mat_id=MAT_CONC, smooth_deg=82.0,
        skip_cell_fn=lambda cx, cz_e: abs(cx) < 19.6 and abs(-cz_e) < 19.6,
    )

    # Iconic Airport Air Traffic Control (ATC) Tower at (-46, -48)
    ax, az = -46.0, -48.0
    ab = ext_h(ax, -az) - 0.5
    be.add_box(W(ax, ab + 2.5, az), (6.5, 2.8, 5.5), (0.72, 0.70, 0.66), MAT_CONC, bevel=0.08, segments=1)
    be.add_cyl(W(ax, ab + 4.5, az), W(ax, ab + 23.0, az), 2.8, 2.2, segs=8, color=(0.74, 0.73, 0.70), mat_id=MAT_CONC)
    # Flared cantilevered glass ATC observation cab + rooftop radar dome
    be.add_cyl(W(ax, ab + 22.8, az), W(ax, ab + 26.8, az), 2.5, 4.4, segs=8, color=c_glass, mat_id=MAT_GLASS)
    be.add_cyl(W(ax, ab + 26.8, az), W(ax, ab + 27.6, az), 4.7, 4.2, segs=8, color=c_white, mat_id=MAT_STEEL)
    be.add_cyl(W(ax, ab + 27.6, az), W(ax, ab + 29.8, az), 0.9, 0.7, segs=10, color=c_steel, mat_id=MAT_STEEL)
    be.add_sphere(W(ax, ab + 30.8, az), (1.35, 1.35, 1.35), c_white, MAT_STEEL, segs=12, rings=8)
    be.add_sphere(W(ax, ab + 32.3, az), 0.25, (1.0, 0.16, 0.10), MAT_EMISS, segs=8, rings=6)

    # Distant Airport Maintenance Hangars + Terminal Concourse Wing Extensions
    for (hx, hz, sx, sy, sz, hcol) in [
        (-48.0,  18.0, 12.0, 4.8, 16.0, (0.72, 0.71, 0.68)),
        ( 68.0, -40.0, 11.0, 5.5, 14.0, (0.58, 0.62, 0.68)),
        ( 70.0,  26.0, 11.0, 5.2, 13.0, (0.64, 0.62, 0.58)),
    ]:
        hb = ext_h(hx, -hz) - 0.5
        be.add_box(W(hx, hb + sy, hz), (sx, sy, sz), hcol, MAT_STEEL, bevel=0.15, segments=1)
        be.add_box(W(hx, hb + sy * 2.0 + 0.6, hz), (sx * 0.85, 0.8, sz * 1.02), c_navy, MAT_ARCH, bevel=0.10, segments=1)

    # Distant parked commercial airliners on outer apron
    _add_distant_plane_silhouette(be, 56.0, -8.0, ext_h(56.0, 8.0), yaw=-0.35, scale=0.85)
    _add_distant_plane_silhouette(be, -8.0, -54.0, ext_h(-8.0, 54.0), yaw=1.45, scale=0.80)

    # Apron Floodlight Masts around exterior tarmac
    for (lx, lz) in ((24.0, -24.0), (24.0, 24.0), (-24.0, -24.0), (-24.0, 24.0)):
        ly0 = ext_h(lx, -lz) - 0.3
        be.add_cyl(W(lx, ly0, lz), W(lx, 14.5, lz), 0.24, 0.14, segs=8, color=c_steel, mat_id=MAT_STEEL)
        be.add_box(W(lx, 14.6, lz), (1.1, 0.16, 0.22), c_steel, MAT_STEEL)
        be.add_box(W(lx, 14.5, lz + (-0.24 if lz > 0 else 0.24)), (0.9, 0.14, 0.08), (1.0, 0.96, 0.86), MAT_EMISS)

    be.export(
        os.path.join(OUT_DIR, "concourse_exterior.snapmesh"),
        bvh_ao=True, ao_rays=12, ao_max_dist=4.0, ao_strength=0.35,
        verify_exterior_terrain=True,
    )

    # Spawns (12), Domination Flags (A/B/C), and 24-node Connected Navgraph (max degree <= 4)
    spawns = [
        [-17.2, 0.0,  17.2, -0.6], [-10.5, 0.0,  17.5,  0.0], [ -2.5, 0.0,  17.2,  0.3],
        [-16.8, 0.0,  -1.0,  1.2], [-12.5, 3.2, -14.2,  3.1], [ -4.5, 3.2, -14.2,  3.1],
        [  6.5, 0.0, -17.5,  2.5], [ 17.5, 0.0, -17.0,  2.8], [ 17.8, 0.0,   4.0,  1.6],
        [ 17.2, 0.0,  17.5,  0.6], [  8.8, 0.0,  17.5,  0.2], [ 13.6, 1.6,   0.0, -1.57],
    ]
    flags = {
        "A": [-13.5, 0.0, 11.5],   # Terminal Check-In Lobby
        "B": [ -3.5, 0.0,  0.0],   # Center Gate Security / Jetbridge Approach
        "C": [ 13.6, 1.6,  0.0],   # Inside Parked Airliner Cabin
    }
    navnodes = [
        [ -9.8, 0.0,  16.8],  # 0: SW Check-In Hall
        [ -4.5, 0.0,  16.8],  # 1: South Concourse
        [ -6.8, 0.0,  10.5],  # 2: South Security Approach
        [-11.8, 0.0,   6.8],  # 3: West Concourse South
        [-11.8, 0.0,   0.0],  # 4: West Concourse Mid
        [-11.8, 0.0, -13.5],  # 5: Under-Mezzanine West Hall
        [-17.5, 0.0,  -2.4],  # 6: West Escalator Foot
        [-17.5, 3.2, -13.0],  # 7: Mezzanine West
        [ -9.0, 3.2, -13.5],  # 8: Mezzanine Center
        [ -0.9, 3.2, -13.0],  # 9: Mezzanine East
        [ -0.9, 0.0,  -2.75], # 10: East Escalator Foot
        [ -5.8, 0.0,  -3.4],  # 11: North Security Pass
        [ -6.2, 0.0,   3.6],  # 12: South Security Pass
        [ -3.8, 0.0,   0.0],  # 13: Jetbridge Ramp Foot
        [  6.2, 1.6,   0.0],  # 14: Jetbridge Mid
        [ 13.6, 1.6,   0.0],  # 15: Airliner Cabin Center
        [ 13.6, 1.6,  -5.5],  # 16: Airliner Forward Cabin
        [ 13.6, 1.6,   6.2],  # 17: Airliner Rear Door
        [ 11.4, 0.0,  13.8],  # 18: Airliner Rear Stairs Foot
        [  3.5, 0.0,  10.4],  # 19: South Tarmac Doorway
        [  4.2, 0.0, -13.2],  # 20: North Tarmac Doorway
        [ 11.2, 0.0, -13.5],  # 21: North Tarmac Nose
        [ 17.8, 0.0,  -8.0],  # 22: East Tarmac North
        [ 17.8, 0.0,   8.0],  # 23: East Tarmac South
    ]
    nav_edges = [
        [0, 1], [0, 3], [1, 2], [1, 19], [2, 12], [2, 19],
        [3, 4], [3, 12], [4, 5], [4, 6], [5, 20], [6, 7],
        [7, 8], [8, 9], [9, 10], [10, 11], [10, 13],
        [11, 13], [12, 13], [13, 14], [14, 15], [15, 16], [15, 17],
        [17, 18], [18, 19], [18, 23], [20, 21], [21, 22], [22, 23],
    ]
    return {
        "name": "concourse",
        "bounds": [-20.0, 20.0, -20.0, 20.0],
        "floor_y": 0.0,
        "meshes": {
            "props": "/assets/meshes/concourse_props.snapmesh",
            "exterior": "/assets/meshes/concourse_exterior.snapmesh",
        },
        "collider_format": "[x0, x1, y0, y1, z0, z1, mat]",
        "colliders": spec.colliders,
        "collider_labels": spec.collider_labels,
        "spawns": spawns,
        "flags": flags,
        "navnodes": navnodes,
        "nav_edges": nav_edges,
    }


# =============================================================================
# MAP 2: BONEYARD (MW2 Scrapyard-inspired desert aircraft boneyard)
# =============================================================================
def build_boneyard():
    print("\n=== Building Map 2: BONEYARD (Desert Aircraft Boneyard) ===")
    b = SnapMeshBuilder(world_ao_mode=True)
    spec = MapSpecRecorder("boneyard")

    c_hangar_w = _add_weather_fn((0.36, 0.43, 0.49), top_y=6.5, dust=0.16)
    c_hangar_e = _add_weather_fn((0.55, 0.36, 0.25), top_y=6.5, dust=0.16)
    c_conc     = _add_weather_fn((0.60, 0.56, 0.49), top_y=4.5, dust=0.16)
    c_steel    = (0.34, 0.36, 0.40)
    c_alum     = (0.68, 0.69, 0.71)
    c_olive    = (0.38, 0.42, 0.30)
    c_rust     = (0.52, 0.27, 0.17)
    c_dark     = (0.14, 0.15, 0.16)
    c_wood     = (0.50, 0.39, 0.27)
    c_yellow   = (0.84, 0.64, 0.14)

    # 1. GROUNDED PLAYABLE DESERT AIRFIELD FLOOR (Y = 0.0, 100% ny > 0.9 verified!)
    def yard_h(x, z_exp):
        zw = -z_exp
        # Keep hangar interiors & fuselage footprint dead-flat
        if abs(x) > 10.0 and abs(zw) < 9.5:
            return 0.0
        if abs(x) < 6.0 and abs(zw) < 3.0:
            return 0.0
        return 0.008 * noise.noise(Vector((x * 0.15, zw * 0.15, 2.0)))

    def yard_col(co, _n):
        x, zw = co.x, -co.z
        # Poured concrete tarmac slab grids inside & extending out of West & East hangar aprons
        if (abs(x) > 7.8 and abs(x) < 19.6) and abs(zw) < 10.2:
            n = noise.noise(Vector((x * 0.25, zw * 0.25, 1.4))) * 0.045
            sx_j = abs((x * 0.35) % 1.0 - 0.5)
            sz_j = abs((zw * 0.35) % 1.0 - 0.5)
            joint = 0.11 if (sx_j > 0.47 or sz_j > 0.47) else 0.0
            # Faded yellow apron safety threshold stripe near hangar bay doors
            if (abs(abs(x) - 10.2) < 0.22) and abs(zw) < 4.8:
                return (0.76 - joint, 0.58 - joint, 0.18 - joint * 0.5)
            return (0.58 + n - joint, 0.55 + n - joint, 0.50 + n - joint)
        # Cracked weathered asphalt taxiway pad running N-S across center yard with dark aircraft tire skids!
        if abs(x) < 6.8 and abs(zw) < 18.0:
            n_asp = noise.noise(Vector((x * 0.22, zw * 0.22, 2.3))) * 0.05
            crack = abs(noise.noise(Vector((x * 0.65, zw * 0.65, 6.2))))
            is_crack = 0.12 if crack < 0.032 else 0.0
            # Blend broken asphalt edges naturally into desert hardpack sand
            edge_t = _smoothstep(4.6, 6.8, abs(x))
            ar, ag, ab = 0.44 + n_asp - is_crack, 0.42 + n_asp - is_crack, 0.39 + n_asp - is_crack
            # Curved dark rubber aircraft tire skid arcs across taxiway
            skid1 = math.exp(-((abs(x - 1.6 - math.sin(zw * 0.14) * 1.1) - 0.22) ** 2) * 28.0) * 0.14
            skid2 = math.exp(-((abs(x + 2.1 + math.cos(zw * 0.12) * 0.9) - 0.22) ** 2) * 28.0) * 0.12
            skid = min(0.20, skid1 + skid2)
            ar -= skid; ag -= skid; ab -= skid
            # Blend toward hardpack sand near edges
            n1 = noise.noise(Vector((x * 0.12, zw * 0.12, 0.8))) * 0.05
            sr, sg, sb = 0.80 + n1, 0.72 + n1, 0.56 + n1
            r = ar * (1.0 - edge_t) + sr * edge_t
            g = ag * (1.0 - edge_t) + sg * edge_t
            bl = ab * (1.0 - edge_t) + sb * edge_t
        else:
            # Bright sunlit desert boneyard hardpack sand & gravel
            n1 = noise.noise(Vector((x * 0.12, zw * 0.12, 0.8))) * 0.05
            n2 = noise.noise(Vector((x * 0.40, zw * 0.40, 4.1))) * 0.025
            r, g, bl = 0.80 + n1 + n2, 0.72 + n1 + n2, 0.56 + n1
        # Oil & hydraulic fluid stains beneath fuselage and jet nacelles
        d_fus = math.hypot(x * 0.6, zw)
        if d_fus < 4.5:
            oil = (1.0 - d_fus / 4.5) * 0.22
            r *= (1.0 - oil); g *= (1.0 - oil * 1.04); bl *= (1.0 - oil * 1.06)
        return (max(0.16, min(1.0, r)), max(0.15, min(1.0, g)), max(0.12, min(1.0, bl)))

    b.add_terrain_grid(64, 64, -20.6, 20.6, -20.6, 20.6, yard_h, yard_col, mat_id=MAT_SAND, smooth_deg=85.0)
    spec.add_aabb(-20.4, 20.4, -0.5, 0.0, -20.4, 20.4, MAT_SAND, label="boneyard_floor")

    # 2. PERIMETER CONCRETE & CORRUGATED SCRAPYARD WALLS (±20.2m)
    spec.add_box_mesh_and_aabb(b, -20.4, 20.4, 0.0, 4.4, -20.4, -19.8, c_conc, MAT_CONC, sink_y=0.08, label="perim_north")
    spec.add_box_mesh_and_aabb(b, -20.4, 20.4, 0.0, 4.4,  19.8,  20.4, c_conc, MAT_CONC, sink_y=0.08, label="perim_south")
    spec.add_box_mesh_and_aabb(b, -20.4, -19.8, 0.0, 4.4, -20.4, 20.4, c_conc, MAT_CONC, sink_y=0.08, label="perim_west")
    spec.add_box_mesh_and_aabb(b,  19.8,  20.4, 0.0, 4.4, -20.4, 20.4, c_conc, MAT_CONC, sink_y=0.08, label="perim_east")

    # 3. WEST HANGAR (X in [-19.5, -10.5], Z in [-9.0, 9.0])
    # Hollow corrugated steel hangar: wide open East bay doors (Z in [-4.5, 4.5]),
    # flanking N/S side doors (X in [-16.2, -13.4]), upper NW catwalk office (Y=3.2m) + interior stairs!
    # West solid wall (X in [-19.5, -19.15])
    spec.add_box_mesh_and_aabb(b, -19.5, -19.15, 0.0, 6.4, -9.0, 9.0, c_hangar_w, MAT_BLUE, sink_y=0.06, label="wh_west_wall")
    # East wall split for massive 9m wide open bay door (Z in [-4.5, 4.5], height 4.8m!)
    spec.add_box_mesh_and_aabb(b, -10.85, -10.5, 0.0, 6.4, -9.0, -4.5, c_hangar_w, MAT_BLUE, sink_y=0.06, label="wh_east_n_pier")
    spec.add_box_mesh_and_aabb(b, -10.85, -10.5, 0.0, 6.4,  4.5,  9.0, c_hangar_w, MAT_BLUE, sink_y=0.06, label="wh_east_s_pier")
    spec.add_box_mesh_and_aabb(b, -10.85, -10.5, 4.8, 6.4, -4.5,  4.5, c_hangar_w, MAT_BLUE, label="wh_east_header")
    # North wall with open side door (X in [-16.2, -13.4], height 2.8m)
    spec.add_box_mesh_and_aabb(b, -19.5, -16.2, 0.0, 6.4, -9.0, -8.65, c_hangar_w, MAT_BLUE, sink_y=0.06, label="wh_north_w_pier")
    spec.add_box_mesh_and_aabb(b, -13.4, -10.5, 0.0, 6.4, -9.0, -8.65, c_hangar_w, MAT_BLUE, sink_y=0.06, label="wh_north_e_pier")
    spec.add_box_mesh_and_aabb(b, -16.2, -13.4, 2.8, 6.4, -9.0, -8.65, c_hangar_w, MAT_BLUE, label="wh_north_header")
    # South wall with open side door (X in [-16.2, -13.4], height 2.8m)
    spec.add_box_mesh_and_aabb(b, -19.5, -16.2, 0.0, 6.4,  8.65, 9.0, c_hangar_w, MAT_BLUE, sink_y=0.06, label="wh_south_w_pier")
    spec.add_box_mesh_and_aabb(b, -13.4, -10.5, 0.0, 6.4,  8.65, 9.0, c_hangar_w, MAT_BLUE, sink_y=0.06, label="wh_south_e_pier")
    spec.add_box_mesh_and_aabb(b, -16.2, -13.4, 2.8, 6.4,  8.65, 9.0, c_hangar_w, MAT_BLUE, label="wh_south_header")
    # Hangar gabled roof panels + steel trusses (open center skylight slot!)
    b.add_box(W(-17.4, 6.65, 0.0), (2.3, 0.16, 9.2), c_steel, MAT_STEEL, rot_xyz=(0, 0, 0.14))
    b.add_box(W(-12.6, 6.65, 0.0), (2.3, 0.16, 9.2), c_steel, MAT_STEEL, rot_xyz=(0, 0, -0.14))
    for zt in (-6.0, -2.0, 2.0, 6.0):
        b.add_box(W(-15.0, 6.35, zt), (4.4, 0.14, 0.14), c_dark, MAT_STEEL)
    # Upper Catwalk Office (Y = 3.20m, X in [-19.15, -10.85], Z in [-8.65, -3.5]) + overlooking window + stairs!
    spec.add_box_mesh_and_aabb(b, -19.15, -10.85, 2.98, 3.20, -8.65, -3.5, c_steel, MAT_STEEL, label="wh_catwalk_deck")
    spec.add_box_mesh_and_aabb(b, -16.8,  -10.85, 3.20, 4.25, -3.75, -3.5, c_steel, MAT_STEEL, label="wh_catwalk_rail_s")
    # East office window cutout wall (low sill Y=3.2..4.25m, lintel Y=5.5..6.4m)
    spec.add_box_mesh_and_aabb(b, -11.05, -10.85, 3.20, 4.25, -8.65, -4.5, c_steel, MAT_STEEL, label="wh_office_window_sill")
    # Interior steel staircase along West wall (Z=+4.5 Y=0.0 -> Z=-3.5 Y=3.20m, 10 steps of 0.32m rise)
    _add_sloped_ramp_visual(b, -19.10, -17.00, 4.5, -3.5, 0.0, 3.20, 10, c_steel, MAT_STEEL, c_yellow, axis='Z')
    spec.add_stepped_ramp_colliders(-19.10, -17.00, 4.5, -3.5, 0.0, 3.20, 10, mat=MAT_INVIS, axis='Z', label="wh_stairs")
    # Steel header lintels, vertical jamb posts & rolled shutter boxes around West Hangar bay openings
    _add_hangar_door_trim(b, 'X', -10.675, -4.5, 4.5, 4.8, 0.35, c_dark, c_steel, c_yellow, is_main_bay=True)
    _add_hangar_door_trim(b, 'Z',  -8.825, -16.2, -13.4, 2.8, 0.35, c_dark, c_steel, c_yellow, is_main_bay=False)
    _add_hangar_door_trim(b, 'Z',   8.825, -16.2, -13.4, 2.8, 0.35, c_dark, c_steel, c_yellow, is_main_bay=False)
    # Interior hangar crates
    _add_slatted_crate(b, spec, -14.8, -12.6, 0.0, 1.24, 3.6, 5.8, c_wood, MAT_WOOD, label="wh_crate_s", sink_y=0.04)

    # 4. EAST WAREHOUSE (X in [10.5, 19.5], Z in [-9.0, 9.0])
    # Opposing hollow weathered corrugated steel warehouse with open West bay doors, shipping crates & SE catwalk loft!
    spec.add_box_mesh_and_aabb(b, 19.15, 19.5, 0.0, 6.4, -9.0, 9.0, c_hangar_e, MAT_RUST, sink_y=0.06, label="eh_east_wall")
    spec.add_box_mesh_and_aabb(b, 10.5, 10.85, 0.0, 6.4, -9.0, -4.5, c_hangar_e, MAT_RUST, sink_y=0.06, label="eh_west_n_pier")
    spec.add_box_mesh_and_aabb(b, 10.5, 10.85, 0.0, 6.4,  4.5,  9.0, c_hangar_e, MAT_RUST, sink_y=0.06, label="eh_west_s_pier")
    spec.add_box_mesh_and_aabb(b, 10.5, 10.85, 4.8, 6.4, -4.5,  4.5, c_hangar_e, MAT_RUST, label="eh_west_header")
    # North & South walls with flanking side doorways (X in [13.4, 16.2], height 2.8m)
    spec.add_box_mesh_and_aabb(b, 10.5, 13.4, 0.0, 6.4, -9.0, -8.65, c_hangar_e, MAT_RUST, sink_y=0.06, label="eh_north_w_pier")
    spec.add_box_mesh_and_aabb(b, 16.2, 19.5, 0.0, 6.4, -9.0, -8.65, c_hangar_e, MAT_RUST, sink_y=0.06, label="eh_north_e_pier")
    spec.add_box_mesh_and_aabb(b, 13.4, 16.2, 2.8, 6.4, -9.0, -8.65, c_hangar_e, MAT_RUST, label="eh_north_header")
    spec.add_box_mesh_and_aabb(b, 10.5, 13.4, 0.0, 6.4,  8.65, 9.0, c_hangar_e, MAT_RUST, sink_y=0.06, label="eh_south_w_pier")
    spec.add_box_mesh_and_aabb(b, 16.2, 19.5, 0.0, 6.4,  8.65, 9.0, c_hangar_e, MAT_RUST, sink_y=0.06, label="eh_south_e_pier")
    spec.add_box_mesh_and_aabb(b, 13.4, 16.2, 2.8, 6.4,  8.65, 9.0, c_hangar_e, MAT_RUST, label="eh_south_header")
    # Warehouse roof panels + trusses
    b.add_box(W(12.6, 6.65, 0.0), (2.3, 0.16, 9.2), c_steel, MAT_STEEL, rot_xyz=(0, 0, 0.14))
    b.add_box(W(17.4, 6.65, 0.0), (2.3, 0.16, 9.2), c_steel, MAT_STEEL, rot_xyz=(0, 0, -0.14))
    for zt in (-6.0, -2.0, 2.0, 6.0):
        b.add_box(W(15.0, 6.35, zt), (4.4, 0.14, 0.14), c_dark, MAT_STEEL)
    # Upper SE Catwalk Loft (Y = 3.20m, X in [10.85, 19.15], Z in [3.5, 8.65]) + stairs along East wall!
    spec.add_box_mesh_and_aabb(b, 10.85, 19.15, 2.98, 3.20, 3.5, 8.65, c_steel, MAT_STEEL, label="eh_catwalk_deck")
    spec.add_box_mesh_and_aabb(b, 10.85, 16.80, 3.20, 4.25, 3.5, 3.75, c_steel, MAT_STEEL, label="eh_catwalk_rail_n")
    _add_sloped_ramp_visual(b, 17.00, 19.10, -4.5, 3.5, 0.0, 3.20, 10, c_steel, MAT_STEEL, c_yellow, axis='Z')
    spec.add_stepped_ramp_colliders(17.00, 19.10, -4.5, 3.5, 0.0, 3.20, 10, mat=MAT_INVIS, axis='Z', label="eh_stairs")
    # Steel header lintels, vertical jamb posts & rolled shutter boxes around East Hangar bay openings
    _add_hangar_door_trim(b, 'X', 10.675, -4.5, 4.5, 4.8, 0.35, c_dark, c_steel, c_yellow, is_main_bay=True)
    _add_hangar_door_trim(b, 'Z', -8.825, 13.4, 16.2, 2.8, 0.35, c_dark, c_steel, c_yellow, is_main_bay=False)
    _add_hangar_door_trim(b, 'Z',  8.825, 13.4, 16.2, 2.8, 0.35, c_dark, c_steel, c_yellow, is_main_bay=False)
    # Slatted shipping crate stacks inside East Warehouse (exact 1:1 collider parity!)
    _add_slatted_crate(b, spec, 12.2, 14.8, 0.0, 1.32, -6.2, -3.4, c_olive, MAT_OLIVE, label="eh_crate_stack_n", sink_y=0.04)
    _add_slatted_crate(b, spec, 12.4, 14.4, 1.32, 2.38, -5.8, -3.8, c_wood, MAT_WOOD, label="eh_crate_top_n", sink_y=0.0)

    # 5. CENTER YARD: 2 WEATHERED BROKEN AIRLINER FUSELAGE SECTIONS (brushed aluminum, panel seams & oil streaks!)
    _add_hero_boneyard_fuselage(b, spec, c_alum, c_olive, c_rust, c_dark, c_steel)

    # 5B. Broken Rear Tail-Section Airliner Hulk in North Yard (X in [-4.5, 4.2], Z in [-15.0, -11.4])
    c_tail_alum = _make_aircraft_alum_fn((0.68, 0.70, 0.72), oil_strength=0.18)
    b.add_cyl(W(-4.5, 1.55, -13.2), W(4.0, 1.85, -12.6), 1.68, 0.68, segs=24, color=c_tail_alum, mat_id=MAT_STRUCT, smooth_deg=78.0)
    b.add_cyl(W(-4.55, 1.55, -13.2), W(-4.25, 1.55, -13.2), 1.72, 1.40, segs=24, color=c_dark, mat_id=MAT_GUNMET)
    # Dark panel seam collars + rear APU exhaust soot ring along tail cone
    for tx_s, rt_s in ((-2.4, 1.45), (0.0, 1.18), (2.2, 0.90)):
        b.add_cyl(W(tx_s - 0.03, 1.55 + (tx_s + 4.5) * 0.035, -13.2 + (tx_s + 4.5) * 0.07),
                  W(tx_s + 0.03, 1.55 + (tx_s + 4.5) * 0.035, -13.2 + (tx_s + 4.5) * 0.07),
                  rt_s, rt_s, segs=24, color=c_dark, mat_id=MAT_GUNMET)
    b.add_cyl(W(3.6, 1.84, -12.63), W(4.25, 1.87, -12.58), 0.72, 0.42, segs=18, color=(0.18, 0.18, 0.20), mat_id=MAT_GUNMET)
    # Towering weathered slate-navy & ochre vertical tail stabilizer + brushed aluminum horizontal stabilizers (zero blood-red blotches!)
    b.add_box(W(2.4, 4.15, -12.7), (1.85, 2.25, 0.26), (0.24, 0.32, 0.42), MAT_ARCH, bevel=0.06, segments=1, rot_xyz=(0, 0.08, -0.24))
    b.add_box(W(2.15, 4.35, -12.7), (1.72, 0.32, 0.28), (0.76, 0.58, 0.24), MAT_ARCH, bevel=0.02, segments=1, rot_xyz=(0, 0.08, -0.24))
    b.add_box(W(3.2, 2.05, -12.6), (1.15, 0.16, 3.10), c_tail_alum, MAT_STRUCT, bevel=0.04, segments=1)
    spec.add_aabb(-4.6, 4.2, 0.0, 3.10, -14.8, -11.5, MAT_INVIS, label="broken_tail_fuselage")

    # 6. HERO JET TURBINE NACELLES (x3), BENT WINGS, HERO YELLOW FORKLIFT, SLATTED CRATES & FUEL DRUMS
    for idx, (nx, nz, yaw_n) in enumerate(((-6.2, 10.6, 0.35), (6.4, 11.2, -0.45), (7.0, -7.2, 1.20))):
        _add_hero_jet_nacelle(b, nx, nz, yaw_n, c_alum, c_dark, c_steel)
        spec.add_aabb(nx - 1.25, nx + 1.25, 0.0, 1.85, nz - 1.25, nz + 1.25, MAT_INVIS, label=f"jet_nacelle_{idx}")

    # 2 Leaning Bent Brushed-Aluminum Aircraft Wing Sections (MAT_STRUCT + inspection ribs)
    b.add_box(W(-7.8, 0.78, -13.8), (2.25, 0.14, 0.95), c_tail_alum, MAT_STRUCT, bevel=0.03, segments=1, rot_xyz=(0.62, 0.22, 0.10))
    spec.add_aabb(-10.0, -5.6, 0.0, 1.38, -14.8, -12.8, MAT_INVIS, label="bent_wing_nw")
    b.add_box(W(1.6, 0.78, 15.2), (2.40, 0.14, 0.95), c_tail_alum, MAT_STRUCT, bevel=0.03, segments=1, rot_xyz=(-0.58, -0.18, -0.08))
    spec.add_aabb(-0.8, 4.0, 0.0, 1.38, 14.2, 16.2, MAT_INVIS, label="bent_wing_south")

    # Hero Sculpted Yellow Industrial Forklift in South-Center Yard (exact 1:1 collider parity!)
    _add_hero_forklift(b, spec, -2.1, 10.8, c_yellow, c_dark, c_steel, c_alum)

    # Slatted Tactical Wooden & Military Crates across North/South Yard Lanes (exact 1:1 collider parity!)
    _add_slatted_crate(b, spec, -8.2, -5.8, 0.0, 1.22, -6.8, -4.6, c_wood, MAT_WOOD, label="yard_crate_nw", sink_y=0.04)
    _add_slatted_crate(b, spec,  5.6,  8.2, 0.0, 1.22,  4.8,  6.8, c_olive, MAT_OLIVE, label="yard_crate_se", sink_y=0.04)
    _add_slatted_crate(b, spec, 12.2, 16.2, 0.0, 1.24, 14.2, 16.0, c_wood, MAT_WOOD, label="yard_crate_far_se", sink_y=0.04)
    _add_slatted_crate(b, spec, -16.2, -12.4, 0.0, 1.24, -16.4, -14.6, c_olive, MAT_OLIVE, label="yard_crate_far_nw", sink_y=0.04)

    # Flush Concrete Tarmac Slabs, Cracked Asphalt Apron Pads, Scrap Aluminum Debris & Arid Desert Scrub Clusters
    for (tx_s, tz_s, thx, thz) in [
        (-8.6, 0.0, 1.6, 4.2), (8.6, 0.0, 1.6, 4.2),
        (0.0, -7.8, 3.6, 2.4), (0.0, 6.4, 3.4, 2.2),
    ]:
        b.add_box(W(tx_s, 0.008, tz_s), (thx, 0.018, thz), (0.52, 0.50, 0.46), MAT_CONC, bevel=0.008, segments=1)

    # Low-profile aircraft scrap aluminum panels & loose tire/chock debris tucked cleanly along edges (visual only)
    for (dx_s, dz_s, yaw_s) in [(-18.2, 16.4, 0.4), (17.8, -16.2, -0.6), (-3.8, -18.4, 0.2), (9.8, 17.6, 0.9)]:
        b.add_box(W(dx_s, 0.04, dz_s), (0.72, 0.025, 0.48), c_alum, MAT_STRUCT, bevel=0.008, segments=1, rot_xyz=(0.06, yaw_s, 0.04))
        b.add_cyl(W(dx_s + 0.55, 0.08, dz_s - 0.35), W(dx_s + 0.55, 0.24, dz_s - 0.35), 0.34, 0.34, segs=12, color=c_dark, mat_id=MAT_POLYMER)

    # Arid Southwest dry desert scrub tufts tucked along perimeter concrete walls & fence corners
    c_scrub_a = (0.34, 0.36, 0.22)
    c_scrub_b = (0.42, 0.38, 0.24)
    for (bx_s, bz_s, bsc) in [
        (-18.6, -18.4, 1.0), (-18.4, 18.2, 1.15), (18.4, -18.2, 1.05), (18.5, 18.0, 0.95),
        (-11.2, 18.6, 0.90), ( 10.6, -18.6, 1.0), (-18.8, 11.4, 0.85), (18.8, -11.6, 0.90),
    ]:
        for ti in range(5):
            ang_t = ti * 1.25 + bx_s * 0.3
            len_t = (0.42 + 0.14 * (ti % 2)) * bsc
            dx_t = math.cos(ang_t) * len_t * 0.65
            dz_t = math.sin(ang_t) * len_t * 0.65
            b.add_cyl(
                W(bx_s, -0.04, bz_s),
                W(bx_s + dx_t, len_t * 0.72, bz_s + dz_t),
                0.032 * bsc, 0.012 * bsc, segs=5,
                color=c_scrub_a if (ti % 2 == 0) else c_scrub_b, mat_id=MAT_CLOTH,
            )
    for idx, (dx, dz, dcol) in enumerate(((-7.4, 4.2, c_rust), (-6.7, 4.7, (0.24, 0.34, 0.44)), (7.2, -14.2, c_rust), (8.0, -13.8, c_olive))):
        b.add_cyl(W(dx, -0.04, dz), W(dx, 0.92, dz), 0.32, 0.32, segs=16, color=dcol, mat_id=MAT_DRUM)
        b.add_cyl(W(dx, 0.30, dz), W(dx, 0.35, dz), 0.34, 0.34, segs=16, color=c_dark, mat_id=MAT_STEEL)
        b.add_cyl(W(dx, 0.64, dz), W(dx, 0.69, dz), 0.34, 0.34, segs=16, color=c_dark, mat_id=MAT_STEEL)
        spec.add_aabb(dx - 0.34, dx + 0.34, 0.0, 0.94, dz - 0.34, dz + 0.34, MAT_INVIS, label=f"yard_drum_{idx}")

    b.export(
        os.path.join(OUT_DIR, "boneyard_props.snapmesh"),
        bvh_ao=True, ao_rays=16, ao_max_dist=2.0, ao_strength=0.42,
        verify_inner_terrain=True,
    )

    # --- BONEYARD EXTERIOR (Desert Airfield, Distant Parked Aircraft Silhouettes, Mountains & Power Poles) ---
    be = SnapMeshBuilder(world_ao_mode=True)

    def b_ext_h(x, z_exp):
        zw = -z_exp
        d = max(abs(x), abs(zw))
        if d < 20.0:
            return -0.25
        # Flat desert airfield boneyard rows out to 58m, rising smoothly into distant desert mountains
        t_mtn = _smoothstep(54.0, 106.0, d)
        r1 = 1.0 - abs(noise.noise(Vector((x * 0.014 + 3.1, zw * 0.014 - 1.5, 4.2))))
        r2 = 1.0 - abs(noise.noise(Vector((x * 0.032 - 2.4, zw * 0.032 + 2.8, 8.1))))
        swell = 0.5 + 0.5 * noise.noise(Vector((x * 0.020, zw * 0.020, 1.5)))
        t_flat = _smoothstep(20.6, 56.0, d)
        return -0.05 + t_flat * 0.9 * swell + t_mtn * (22.0 * (r1 ** 1.35) + 6.5 * (r2 ** 1.4))

    def b_ext_col(co, n):
        slope = 1.0 - max(0.0, n.y)
        strata = 0.5 + 0.5 * math.sin(co.y * 1.15)
        rt = _smoothstep(0.16, 0.55, slope)
        sr, sg, sb = 0.82 + 0.03 * strata, 0.74 + 0.03 * strata, 0.58 + 0.02 * strata
        rr, rg, rb = 0.60 + 0.09 * strata, 0.44 + 0.07 * strata, 0.32 + 0.05 * strata
        return (sr * (1.0 - rt) + rr * rt, sg * (1.0 - rt) + rg * rt, sb * (1.0 - rt) + rb * rt)

    be.add_terrain_grid(
        96, 96, -115.0, 115.0, -115.0, 115.0,
        b_ext_h, b_ext_col, mat_id=MAT_SAND, smooth_deg=82.0,
        skip_cell_fn=lambda cx, cz_e: abs(cx) < 19.6 and abs(-cz_e) < 19.6,
    )

    # 4 Distant Parked Derelict Aircraft Silhouettes lined up in arid boneyard storage rows
    for (px, pz, pyaw, psc, bcol, tcol) in [
        (-44.0, -34.0,  0.42, 0.95, (0.76, 0.74, 0.70), (0.54, 0.26, 0.18)),
        ( 46.0, -38.0, -0.50, 0.92, (0.72, 0.73, 0.75), (0.20, 0.32, 0.46)),
        (-48.0,  34.0,  1.25, 0.90, (0.68, 0.67, 0.64), (0.44, 0.42, 0.30)),
        ( 44.0,  36.0, -1.10, 0.95, (0.78, 0.76, 0.72), (0.58, 0.24, 0.16)),
    ]:
        _add_distant_plane_silhouette(be, px, pz, b_ext_h(px, -pz) - 0.15, yaw=pyaw, scale=psc, body_col=bcol, tail_col=tcol, tail_mat=MAT_DRUM)

    # Wooden Utility Power Poles + Catenary Wires framing desert airfield perimeter
    pole_coords = [(-25.0, -24.0), (-25.0, 0.0), (-25.0, 24.0), (25.0, -24.0), (25.0, 0.0), (25.0, 24.0)]
    ptops = []
    for (px, pz) in pole_coords:
        py0 = b_ext_h(px, -pz) - 0.4
        ty = py0 + 10.0
        be.add_cyl(W(px, py0, pz), W(px, ty, pz), 0.18, 0.12, segs=8, color=c_wood, mat_id=MAT_WOOD)
        be.add_box(W(px, ty - 0.5, pz), (1.2, 0.10, 0.10), c_wood, MAT_WOOD)
        ptops.append((px, ty - 0.3, pz))
    for (ia, ib) in ((0, 1), (1, 2), (3, 4), (4, 5)):
        pa, pb = ptops[ia], ptops[ib]
        for ox in (-1.0, 1.0):
            be.add_catenary(W(pa[0] + ox, pa[1], pa[2]), W(pb[0] + ox, pb[1], pb[2]), sag=0.80, radius=0.022, steps=10, color=c_dark)

    be.export(
        os.path.join(OUT_DIR, "boneyard_exterior.snapmesh"),
        bvh_ao=True, ao_rays=12, ao_max_dist=4.0, ao_strength=0.35,
        verify_exterior_terrain=True,
    )

    # Spawns (12), Domination Flags (A/B/C), and 24-node Connected Navgraph (max degree <= 4)
    spawns = [
        [-17.2, 0.0,  16.8, -0.5], [ -9.2, 0.0,  17.2,  0.0], [  8.8, 0.0,  17.2,  0.2],
        [ 17.2, 0.0,  16.8,  0.6], [ 17.4, 0.0, -16.8,  2.6], [  8.2, 0.0, -17.2,  3.0],
        [ -8.8, 0.0, -17.2, -2.9], [-17.4, 0.0, -16.8, -2.5], [-15.0, 0.0,   0.0, -1.57],
        [ 15.0, 0.0,   0.0,  1.57], [-14.0, 3.2, -6.0, -1.2], [ 14.0, 3.2,   6.0,  1.9],
    ]
    flags = {
        "A": [-14.8, 0.0,  0.0],   # West Hangar Main Bay
        "B": [  0.0, 0.0,  0.0],   # Center Broken Airliner Fuselage
        "C": [ 14.8, 0.0,  0.0],   # East Warehouse Main Bay
    }
    navnodes = [
        [-14.8, 0.0,   0.0],  # 0: West Hangar Center
        [-14.8, 0.0, -11.2],  # 1: North of West Hangar
        [-14.8, 0.0,  11.2],  # 2: South of West Hangar
        [-18.0, 0.0,   5.2],  # 3: West Hangar Stairs Foot
        [-14.2, 3.2,  -6.0],  # 4: West Hangar Catwalk Office
        [ -7.8, 0.0,   0.0],  # 5: West Yard Mid (Fuselage West End)
        [  0.0, 0.0,   0.0],  # 6: Inside Hollow Central Fuselage
        [  7.8, 0.0,   0.0],  # 7: East Yard Mid (Fuselage East End)
        [ 14.8, 0.0,   0.0],  # 8: East Warehouse Center
        [ 14.8, 0.0, -11.2],  # 9: North of East Warehouse
        [ 14.8, 0.0,  11.2],  # 10: South of East Warehouse
        [ 18.0, 0.0,  -5.2],  # 11: East Warehouse Stairs Foot
        [ 14.2, 3.2,   6.0],  # 12: East Warehouse Catwalk Loft
        [ -9.2, 0.0,  -9.5],  # 13: NW Yard Lane
        [  0.0, 0.0,  -8.5],  # 14: North Center Yard
        [  9.2, 0.0,  -9.5],  # 15: NE Yard Lane
        [ -9.2, 0.0,   9.5],  # 16: SW Yard Lane
        [  0.0, 0.0,   7.5],  # 17: South Center Yard
        [  9.2, 0.0,   9.5],  # 18: SE Yard Lane
        [-10.2, 0.0, -17.2],  # 19: NW Yard Perimeter
        [  0.0, 0.0, -17.5],  # 20: North Perimeter behind Tail Hulk
        [ 15.5, 0.0, -17.5],  # 21: NE Corner Spawn
        [-10.0, 0.0,  17.2],  # 22: SW Yard Perimeter
        [  9.8, 0.0,  17.2],  # 23: SE Yard Perimeter
    ]
    nav_edges = [
        [0, 1], [0, 2], [0, 3], [0, 5],
        [3, 4], [1, 13], [1, 19], [2, 16], [2, 22],
        [5, 6], [5, 13], [5, 16], [6, 7],
        [7, 8], [7, 15], [7, 18],
        [8, 9], [8, 10], [8, 11], [11, 12],
        [9, 15], [9, 21], [10, 18], [10, 23],
        [13, 14], [14, 15], [16, 17], [17, 18],
        [19, 20], [20, 21], [22, 23], [23, 17],
    ]
    return {
        "name": "boneyard",
        "bounds": [-20.0, 20.0, -20.0, 20.0],
        "floor_y": 0.0,
        "meshes": {
            "props": "/assets/meshes/boneyard_props.snapmesh",
            "exterior": "/assets/meshes/boneyard_exterior.snapmesh",
        },
        "collider_format": "[x0, x1, y0, y1, z0, z1, mat]",
        "colliders": spec.colliders,
        "collider_labels": spec.collider_labels,
        "spawns": spawns,
        "flags": flags,
        "navnodes": navnodes,
        "nav_edges": nav_edges,
    }


def _validate_map_spec(mspec):
    name = mspec["name"]
    cols = mspec["colliders"]
    assert 20 <= len(cols) <= 185, f"{name}: collider count {len(cols)} out of SnapSim budget (<=192)"
    for idx, c in enumerate(cols):
        x0, x1, y0, y1, z0, z1, mat = c
        assert x0 < x1 and y0 < y1 and z0 < z1, f"{name}: inverted AABB #{idx}: {c}"
    nodes = mspec["navnodes"]
    deg = [0] * len(nodes)
    for (a, b) in mspec["nav_edges"]:
        assert 0 <= a < len(nodes) and 0 <= b < len(nodes) and a != b, f"{name}: invalid nav edge {(a, b)}"
        deg[a] += 1
        deg[b] += 1
    assert max(deg) <= 4, f"{name}: navnode max degree {max(deg)} exceeds SNAP_WP_MAX_DEG=4"
    print(
        f"[MapSpec OK] {name}: {len(cols)} colliders, {len(mspec['spawns'])} spawns, "
        f"3 flags, {len(nodes)} navnodes (max_deg={max(deg)})"
    )


if __name__ == "__main__":
    concourse_spec = build_concourse()
    boneyard_spec = build_boneyard()
    _validate_map_spec(concourse_spec)
    _validate_map_spec(boneyard_spec)

    payload = {
        "version": 1,
        "collider_format": "[x0, x1, y0, y1, z0, z1, mat]",
        "nav_edge_indexing": "0-based",
        "maps": {
            "concourse": concourse_spec,
            "boneyard": boneyard_spec,
        },
    }
    with open(SPEC_PATH, "w", encoding="utf-8") as f:
        json.dump(payload, f, indent=2)
    print(f"[MapSpec] Wrote exact 1:1 collider & layout JSON to {SPEC_PATH}")

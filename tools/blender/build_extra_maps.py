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
from mathutils import Vector, noise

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


def _add_distant_plane_silhouette(b, cx, cz, base_y, yaw=0.0, scale=1.0, body_col=(0.82, 0.83, 0.85), tail_col=(0.18, 0.28, 0.48)):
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
    b.add_box(P(0, 5.4, 12.6), (0.22 * scale, 3.0 * scale, 2.0 * scale), tail_col, MAT_BLUE, rot_xyz=(0.25, -yaw, 0))
    b.add_box(P(0, 2.8, 13.4), (4.6 * scale, 0.16 * scale, 1.2 * scale), body_col, MAT_STEEL, rot_xyz=(0, -yaw, 0))
    # Twin under-wing engines
    for sx in (-4.8, 4.8):
        b.add_cyl(P(sx, 1.35, -1.8), P(sx, 1.35, 1.2), 0.72 * scale, 0.65 * scale, segs=10, color=(0.35, 0.37, 0.40), mat_id=MAT_DRUM)


# =============================================================================
# MAP 1: CONCOURSE (MW2 Terminal-inspired sunlit airport concourse & tarmac)
# =============================================================================
def build_concourse():
    print("\n=== Building Map 1: CONCOURSE (Sunlit Airport Concourse & Tarmac) ===")
    b = SnapMeshBuilder(world_ao_mode=True)
    spec = MapSpecRecorder("concourse")

    c_terrazzo = (0.76, 0.74, 0.69)
    c_wall     = _add_weather_fn((0.78, 0.77, 0.74), top_y=5.5, dust=0.06)
    c_navy     = (0.14, 0.24, 0.40)
    c_steel    = (0.34, 0.37, 0.41)
    c_dark     = (0.14, 0.15, 0.17)
    c_white    = (0.88, 0.89, 0.90)
    c_glass    = (0.10, 0.17, 0.22)
    c_tug      = (0.82, 0.66, 0.16)
    c_counter  = (0.30, 0.34, 0.40)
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
    for zm in range(-18, 20, 4):
        b.add_box(W(-19.72, 4.2, zm), (0.14, 4.2, 0.16), c_steel, MAT_STEEL, bevel=0.015, segments=1)
        # Curved arched steel skylight roof ribs sweeping from West skylight (X=-19.8) to Gate Wall (X=2.2)!
        n_arc = 8
        for ai in range(n_arc):
            t0 = ai / float(n_arc)
            t1 = (ai + 1) / float(n_arc)
            ax0 = -19.8 + 22.0 * t0
            ax1 = -19.8 + 22.0 * t1
            ay0 = 6.8 + 1.85 * math.sin(t0 * math.pi)
            ay1 = 6.8 + 1.85 * math.sin(t1 * math.pi)
            b.add_cyl(W(ax0, ay0, zm), W(ax1, ay1, zm), 0.16, 0.16, segs=8, color=c_steel, mat_id=MAT_STEEL)
    # Longitudinal skylight roof purlins along West concourse
    for px in (-16.0, -10.0, -4.0, 1.8):
        py = 6.8 + 1.85 * math.sin(((px + 19.8) / 22.0) * math.pi)
        b.add_cyl(W(px, py, -20.0), W(px, py, 20.0), 0.09, 0.09, segs=6, color=c_navy, mat_id=MAT_STEEL)

    # North, South & East Perimeter Enclosures
    spec.add_box_mesh_and_aabb(b, -20.4,  2.4, 0.0, 5.4, -20.4, -19.8, c_wall, MAT_CONC, sink_y=0.08, label="north_terminal_wall")
    b.add_box(W(-9.0, 4.75, -19.70), (10.5, 0.42, 0.08), c_navy, MAT_BLUE, bevel=0.015, segments=1)  # Airport Departures header fascia
    spec.add_box_mesh_and_aabb(b,   2.4, 20.4, 0.0, 4.2, -20.4, -19.8, c_wall, MAT_CONC, sink_y=0.08, label="north_tarmac_wall")
    spec.add_box_mesh_and_aabb(b, -20.4,  2.4, 0.0, 5.4,  19.8,  20.4, c_wall, MAT_CONC, sink_y=0.08, label="south_terminal_wall")
    spec.add_box_mesh_and_aabb(b,   2.4, 20.4, 0.0, 4.2,  19.8,  20.4, c_wall, MAT_CONC, sink_y=0.08, label="south_tarmac_wall")
    spec.add_box_mesh_and_aabb(b,  19.8, 20.4, 0.0, 4.2, -20.4,  20.4, c_steel, MAT_STEEL, sink_y=0.08, label="east_blast_fence")
    # Angled jet-blast deflector louvers along East tarmac fence
    for zb in range(-16, 20, 4):
        b.add_box(W(19.65, 2.2, zb), (0.14, 2.0, 1.85), (0.42, 0.44, 0.48), MAT_STEEL, bevel=0.02, segments=1, rot_xyz=(0, 0, 0.16))

    # 3. TERMINAL-TO-TARMAC GLASS FACADE WALL (X in [2.0, 2.45])
    # Open North tarmac exit Z in [-15.2, -11.4], Jetbridge gate Z in [-2.2, 2.2], Open South tarmac exit Z in [10.2, 14.4]
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 0.0, 4.8, -19.8, -15.2, c_wall, MAT_CONC, sink_y=0.06, label="gate_wall_n_end")
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 3.2, 4.8, -15.2, -11.4, c_navy, MAT_BLUE, label="gate_wall_n_door_header")
    # Mid-North glazed wall (low concrete sill Y=0..1.15m + open window sightline + header Y=3.4..4.8m!)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 0.0, 1.15, -11.4, -2.4, c_wall, MAT_CONC, sink_y=0.06, label="gate_wall_mn_sill")
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 3.4, 4.8, -11.4, -2.4, c_navy, MAT_BLUE, label="gate_wall_mn_header")
    for zm in (-8.4, -5.4):
        b.add_box(W(2.22, 2.25, zm), (0.14, 1.15, 0.14), c_steel, MAT_STEEL)
    # Mid-South glazed wall (low sill Y=0..1.15m + open window sightline + header Y=3.4..4.8m)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 0.0, 1.15, 2.4, 10.2, c_wall, MAT_CONC, sink_y=0.06, label="gate_wall_ms_sill")
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 3.4, 4.8, 2.4, 10.2, c_navy, MAT_BLUE, label="gate_wall_ms_header")
    for zm in (5.0, 7.6):
        b.add_box(W(2.22, 2.25, zm), (0.14, 1.15, 0.14), c_steel, MAT_STEEL)
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 3.2, 4.8, 10.2, 14.4, c_navy, MAT_BLUE, label="gate_wall_s_door_header")
    spec.add_box_mesh_and_aabb(b, 2.0, 2.45, 0.0, 4.8, 14.4, 19.8, c_wall, MAT_CONC, sink_y=0.06, label="gate_wall_s_end")

    # 4. ELEVATED NORTH MEZZANINE BALCONY (Y = 3.2m, X in [-19.8, 2.0], Z in [-19.8, -11.5])
    # + 2 CLEAN SLOPED ESCALATOR RAMPS (West X in [-18.8, -16.2] & East X in [-2.2, 0.4], Z in [-11.5, -3.5])
    spec.add_box_mesh_and_aabb(b, -19.8, 2.0, 2.95, 3.20, -19.8, -11.5, c_terrazzo, MAT_CONC, bevel=0.02, label="north_mezzanine_deck")
    # Support pillars under mezzanine edge (at Z = -11.8)
    for px in (-14.2, -9.0, -3.8):
        spec.add_box_mesh_and_aabb(b, px - 0.35, px + 0.35, 0.0, 2.95, -12.15, -11.45, c_steel, MAT_STEEL, sink_y=0.06, label=f"mezz_col_{px}")
    # Waist-high mezzanine parapet walls with clean tactical overlooking gaps (Y = 3.20..4.25m)
    spec.add_box_mesh_and_aabb(b, -15.8, -11.2, 3.20, 4.25, -11.85, -11.50, c_counter, MAT_CONC, label="mezz_parapet_w")
    spec.add_box_mesh_and_aabb(b,  -9.6,  -4.2, 3.20, 4.25, -11.85, -11.50, c_counter, MAT_CONC, label="mezz_parapet_e")
    # Upper mezzanine concession counter cover (Y = 3.20..4.35m)
    spec.add_box_mesh_and_aabb(b, -12.5, -6.5, 3.20, 4.35, -17.2, -15.8, c_navy, MAT_BLUE, label="mezz_cafe_counter")
    # West Escalator Ramp (Z=-3.5 Y=0 -> Z=-11.5 Y=3.2m, 10 steps of 0.32m rise)
    _add_sloped_ramp_visual(b, -18.8, -16.2, -3.5, -11.5, 0.0, 3.20, 10, (0.38, 0.40, 0.44), MAT_STEEL, c_navy, axis='Z')
    spec.add_stepped_ramp_colliders(-18.8, -16.2, -3.5, -11.5, 0.0, 3.20, 10, mat=MAT_INVIS, axis='Z', label="west_escalator")
    # East Concourse Escalator Ramp (Z=-3.5 Y=0 -> Z=-11.5 Y=3.2m, 10 steps of 0.32m rise)
    _add_sloped_ramp_visual(b, -2.2, 0.4, -3.5, -11.5, 0.0, 3.20, 10, (0.38, 0.40, 0.44), MAT_STEEL, c_navy, axis='Z')
    spec.add_stepped_ramp_colliders(-2.2, 0.4, -3.5, -11.5, 0.0, 3.20, 10, mat=MAT_INVIS, axis='Z', label="east_escalator")

    # 5. SECURITY CHECKPOINT PILLARS & METAL-DETECTOR ARCHES (X = -8.2)
    for zp in (-6.8, 0.0, 6.8):
        spec.add_box_mesh_and_aabb(b, -8.8, -7.6, 0.0, 4.8, zp - 0.55, zp + 0.55, c_wall, MAT_CONC, sink_y=0.06, label=f"sec_pillar_{zp}")
    # 2 Walk-through Metal Detector Arches (wide 1.8m walk-through clearance!) + X-ray baggage scanner booths
    for (za, lbl) in ((-3.4, "md_n"), (3.4, "md_s")):
        # Side detector legs (visual + thin collider) + top arch bridge at Y=2.45..2.85m
        b.add_box(W(-8.2, 1.35, za - 1.05), (0.36, 1.35, 0.14), (0.58, 0.60, 0.63), MAT_POLYMER, bevel=0.02, segments=1)
        b.add_box(W(-8.2, 1.35, za + 1.05), (0.36, 1.35, 0.14), (0.58, 0.60, 0.63), MAT_POLYMER, bevel=0.02, segments=1)
        b.add_box(W(-8.2, 2.65, za), (0.38, 0.22, 1.22), c_navy, MAT_POLYMER, bevel=0.02, segments=1)
        b.add_box(W(-8.59, 2.68, za), (0.02, 0.06, 0.55), (0.20, 1.0, 0.42), MAT_EMISS)  # Green clearance indicator bar
        # X-ray conveyor chest-high cover beside arch
        spec.add_box_mesh_and_aabb(b, -10.4, -9.2, 0.0, 1.15, za - 0.85, za + 0.85, c_counter, MAT_STEEL, sink_y=0.04, label=f"{lbl}_xray")
    # South Security Checkpoint Desk
    spec.add_box_mesh_and_aabb(b, -8.8, -7.2, 0.0, 1.18, 9.8, 13.8, c_counter, MAT_CONC, sink_y=0.04, label="sec_south_desk")

    # 6. CHECK-IN COUNTERS & LUGGAGE STACKS (West & South-West Concourse)
    spec.add_box_mesh_and_aabb(b, -17.6, -11.4, 0.0, 1.15, 14.2, 15.6, c_navy, MAT_CONC, sink_y=0.04, label="checkin_counter_sw")
    spec.add_box_mesh_and_aabb(b, -16.8, -14.0, 0.0, 1.15, 4.2, 6.2, c_counter, MAT_CONC, sink_y=0.04, label="concourse_kiosk_w")
    # Stacked colorful luggage & baggage carts (chest-high cover)
    for (lx, lz, hx, hy, hz, col, lbl) in [
        (-13.8, 9.6, 1.05, 0.55, 0.72, (0.32, 0.22, 0.20), "luggage_stack_1"),
        (-4.5,  7.4, 1.15, 0.56, 0.68, (0.22, 0.28, 0.36), "luggage_stack_2"),
        (-4.2, -7.8, 1.10, 0.56, 0.68, (0.38, 0.32, 0.24), "luggage_stack_3"),
        (-14.2,-6.8, 1.05, 0.58, 0.75, c_wood,             "luggage_stack_4"),
    ]:
        spec.add_box_mesh_and_aabb(b, lx - hx, lx + hx, 0.0, hy * 2.0, lz - hz, lz + hz, col, MAT_POLYMER, sink_y=0.03, label=lbl)
        b.add_box(W(lx, hy * 2.0 + 0.14, lz), (hx * 0.62, 0.14, hz * 0.65), (0.48, 0.34, 0.22), MAT_CLOTH, bevel=0.03, segments=1)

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
    b.add_box(W(16.65, 2.75, -0.2), (0.06, 0.32, 7.6), c_navy, MAT_BLUE)
    b.add_box(W(10.55, 2.75, -5.0), (0.06, 0.32, 2.8), c_navy, MAT_BLUE)
    b.add_box(W(10.55, 2.75,  4.8), (0.06, 0.32, 2.6), c_navy, MAT_BLUE)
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
    b.add_box(W(13.6, 6.20, 9.4), (0.28, 2.35, 1.95), c_navy, MAT_BLUE, bevel=0.08, segments=1, rot_xyz=(0.24, 0, 0))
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
        bvh_ao=True, ao_rays=16, ao_max_dist=3.2, ao_strength=0.62,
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
        be.add_box(W(hx, hb + sy * 2.0 + 0.6, hz), (sx * 0.85, 0.8, sz * 1.02), c_navy, MAT_BLUE, bevel=0.10, segments=1)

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
        bvh_ao=True, ao_rays=12, ao_max_dist=5.0, ao_strength=0.45,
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
        # Poured concrete hangar slabs inside West & East hangars
        if (abs(x) > 10.4 and abs(x) < 19.6) and abs(zw) < 9.1:
            n = noise.noise(Vector((x * 0.25, zw * 0.25, 1.4))) * 0.04
            return (0.52 + n, 0.50 + n, 0.47 + n)
        # Sun-baked desert boneyard hardpack dirt & gravel + oil stains around aircraft hulks
        n1 = noise.noise(Vector((x * 0.12, zw * 0.12, 0.8))) * 0.06
        n2 = noise.noise(Vector((x * 0.40, zw * 0.40, 4.1))) * 0.03
        r, g, bl = 0.72 + n1 + n2, 0.60 + n1 + n2, 0.45 + n1
        d_fus = math.hypot(x * 0.6, zw)
        if d_fus < 4.5:
            oil = (1.0 - d_fus / 4.5) * 0.24
            r *= (1.0 - oil); g *= (1.0 - oil * 1.04); bl *= (1.0 - oil * 1.06)
        return (max(0.18, min(1.0, r)), max(0.16, min(1.0, g)), max(0.12, min(1.0, bl)))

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
    # Interior hangar crates
    spec.add_box_mesh_and_aabb(b, -14.8, -12.6, 0.0, 1.24, 3.6, 5.8, c_wood, MAT_WOOD, sink_y=0.04, label="wh_crate_s")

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
    # Shipping crate stacks inside East Warehouse
    spec.add_box_mesh_and_aabb(b, 12.2, 14.8, 0.0, 1.32, -6.2, -3.4, c_olive, MAT_OLIVE, sink_y=0.04, label="eh_crate_stack_n")
    spec.add_box_mesh_and_aabb(b, 12.4, 14.4, 1.32, 2.38, -5.8, -3.8, c_wood, MAT_WOOD, label="eh_crate_top_n")

    # 5. CENTER YARD: 2 WEATHERED BROKEN AIRLINER FUSELAGE SECTIONS!
    # 5A. Central Hollow Walk-Through Broken Fuselage Tube (X in [-5.2, 5.2], Z in [-2.0, 2.0])
    # Open West & East torn ends + open North & South firing windows (X in [-1.8, 1.8])!
    # Interior floor walk plate (Y = 0.0..0.10m, seamless step-in!)
    b.add_box(W(0.0, 0.03, 0.0), (5.2, 0.05, 1.65), (0.38, 0.38, 0.40), MAT_STEEL)
    # North fuselage curved wall (split for open firing window X in [-1.8, 1.8], sill Y=1.08m, lintel Y=2.25m)
    spec.add_box_mesh_and_aabb(b, -5.2, -1.8, 0.0, 2.55, -2.05, -1.55, c_alum, MAT_STEEL, col_mat=MAT_INVIS, sink_y=0.06, label="fus_n_w")
    spec.add_box_mesh_and_aabb(b,  1.8,  5.2, 0.0, 2.55, -2.05, -1.55, c_alum, MAT_STEEL, col_mat=MAT_INVIS, sink_y=0.06, label="fus_n_e")
    spec.add_box_mesh_and_aabb(b, -1.8,  1.8, 0.0, 1.08, -2.05, -1.55, c_alum, MAT_STEEL, col_mat=MAT_INVIS, sink_y=0.06, label="fus_n_win_sill")
    # South fuselage curved wall (matching open firing window X in [-1.8, 1.8], sill Y=1.08m!)
    spec.add_box_mesh_and_aabb(b, -5.2, -1.8, 0.0, 2.55,  1.55,  2.05, c_alum, MAT_STEEL, col_mat=MAT_INVIS, sink_y=0.06, label="fus_s_w")
    spec.add_box_mesh_and_aabb(b,  1.8,  5.2, 0.0, 2.55,  1.55,  2.05, c_alum, MAT_STEEL, col_mat=MAT_INVIS, sink_y=0.06, label="fus_s_e")
    spec.add_box_mesh_and_aabb(b, -1.8,  1.8, 0.0, 1.08,  1.55,  2.05, c_alum, MAT_STEEL, col_mat=MAT_INVIS, sink_y=0.06, label="fus_s_win_sill")
    # Arched aluminum fuselage roof vault (Y = 2.55..3.15m, clear 2.5m walk-through height!)
    spec.add_box_mesh_and_aabb(b, -5.2, 5.2, 2.55, 3.05, -1.95, 1.95, c_alum, MAT_STEEL, col_mat=MAT_INVIS, label="fus_roof")
    b.add_box(W(0.0, 3.12, 0.0), (5.05, 0.24, 1.48), c_alum, MAT_STEEL, bevel=0.20, segments=2)
    # Structural interior aircraft frame ribs + oxidized red cheatline stripe + torn rivet flanges
    for xr in (-4.8, -3.2, -1.8, 0.0, 1.8, 3.2, 4.8):
        b.add_box(W(xr, 2.58, 0.0), (0.12, 0.10, 1.75), c_olive, MAT_STEEL)
    b.add_box(W(-3.5, 1.35, -2.07), (1.65, 0.20, 0.04), c_rust, MAT_DRUM)
    b.add_box(W( 3.5, 1.35, -2.07), (1.65, 0.20, 0.04), c_rust, MAT_DRUM)
    b.add_box(W(-3.5, 1.35,  2.07), (1.65, 0.20, 0.04), c_rust, MAT_DRUM)
    b.add_box(W( 3.5, 1.35,  2.07), (1.65, 0.20, 0.04), c_rust, MAT_DRUM)

    # 5B. Broken Rear Tail-Section Airliner Hulk in North Yard (X in [-4.5, 4.2], Z in [-15.0, -11.4])
    b.add_cyl(W(-4.5, 1.55, -13.2), W(4.0, 1.85, -12.6), 1.68, 0.68, segs=18, color=c_alum, mat_id=MAT_STEEL)
    b.add_cyl(W(-4.55, 1.55, -13.2), W(-4.25, 1.55, -13.2), 1.72, 1.40, segs=18, color=c_dark, mat_id=MAT_STEEL)  # Torn open cross-section rim
    # Iconic towering chipped red-and-white vertical tail stabilizer!
    b.add_box(W(2.4, 4.15, -12.7), (1.85, 2.25, 0.28), c_rust, MAT_DRUM, bevel=0.06, segments=1, rot_xyz=(0, 0.08, -0.24))
    b.add_box(W(3.2, 2.05, -12.6), (1.15, 0.16, 3.10), c_alum, MAT_STEEL, bevel=0.04, segments=1)
    spec.add_aabb(-4.6, 4.2, 0.0, 3.10, -14.8, -11.5, MAT_INVIS, label="broken_tail_fuselage")

    # 6. SCATTERED JET TURBINE NACELLES, BENT WINGS, YELLOW FORKLIFT, CRATES & FUEL DRUMS
    # 3 Hollow Stripped Jet Turbine Engine Nacelles (high-detail cover!)
    for idx, (nx, nz, yaw_n) in enumerate(((-6.2, 10.6, 0.35), (6.4, 11.2, -0.45), (7.0, -7.2, 1.20))):
        ca, sa = math.cos(yaw_n), math.sin(yaw_n)
        p0 = W(nx - 1.35 * ca, 0.92, nz - 1.35 * sa)
        p1 = W(nx + 1.35 * ca, 0.92, nz + 1.35 * sa)
        b.add_tube(p0, p1, 0.94, 0.72, segs=18, color=(0.54, 0.56, 0.60), mat_id=MAT_DRUM)
        b.add_cyl(W(nx - 0.15 * ca, 0.92, nz - 0.15 * sa), W(nx + 0.15 * ca, 0.92, nz + 0.15 * sa), 0.70, 0.70, segs=14, color=c_dark, mat_id=MAT_GUNMET)
        b.add_cyl(W(nx - 0.55 * ca, 0.92, nz - 0.55 * sa), W(nx - 0.12 * ca, 0.92, nz - 0.12 * sa), 0.10, 0.28, segs=10, color=c_alum, mat_id=MAT_STEEL)
        spec.add_aabb(nx - 1.25, nx + 1.25, 0.0, 1.85, nz - 1.25, nz + 1.25, MAT_INVIS, label=f"jet_nacelle_{idx}")

    # 2 Leaning Bent Aluminum Aircraft Wing Sections
    b.add_box(W(-7.8, 0.78, -13.8), (2.25, 0.14, 0.95), c_alum, MAT_STEEL, bevel=0.03, segments=1, rot_xyz=(0.62, 0.22, 0.10))
    spec.add_aabb(-10.0, -5.6, 0.0, 1.38, -14.8, -12.8, MAT_INVIS, label="bent_wing_nw")
    b.add_box(W(1.6, 0.78, 15.2), (2.40, 0.14, 0.95), c_alum, MAT_STEEL, bevel=0.03, segments=1, rot_xyz=(-0.58, -0.18, -0.08))
    spec.add_aabb(-0.8, 4.0, 0.0, 1.38, 14.2, 16.2, MAT_INVIS, label="bent_wing_south")

    # Iconic Yellow Industrial Forklift in South-Center Yard (X in [-3.4, -0.8], Z in [9.8, 11.8])
    fx, fz = -2.1, 10.8
    spec.add_box_mesh_and_aabb(b, fx - 1.25, fx + 1.25, 0.0, 1.35, fz - 0.88, fz + 0.88, c_yellow, MAT_DRUM, col_mat=MAT_INVIS, sink_y=0.02, label="yellow_forklift")
    # Counterweight rear + steel overhead ROPS cage + vertical lifting mast + steel forks
    b.add_box(W(fx - 0.85, 0.82, fz), (0.48, 0.55, 0.84), c_dark, MAT_STEEL, bevel=0.05, segments=1)
    for (cx_p, cz_p) in ((-0.55, -0.68), (0.45, -0.68), (-0.55, 0.68), (0.45, 0.68)):
        b.add_cyl(W(fx + cx_p, 1.32, fz + cz_p), W(fx + cx_p, 2.38, fz + cz_p), 0.045, 0.045, segs=8, color=c_dark, mat_id=MAT_STEEL)
    b.add_box(W(fx - 0.05, 2.40, fz), (0.62, 0.05, 0.74), c_dark, MAT_STEEL)
    # Front twin lifting mast rails + fork tines
    for fz_m in (-0.38, 0.38):
        b.add_box(W(fx + 1.28, 1.50, fz + fz_m), (0.09, 1.48, 0.09), c_dark, MAT_STEEL)
        b.add_box(W(fx + 1.95, 0.14, fz + fz_m), (0.65, 0.04, 0.09), c_steel, MAT_STEEL)
    for (wx, wz) in ((fx - 0.78, fz - 0.84), (fx - 0.78, fz + 0.84), (fx + 0.78, fz - 0.84), (fx + 0.78, fz + 0.84)):
        b.add_cyl(W(wx, 0.36, wz - 0.14), W(wx, 0.36, wz + 0.14), 0.36, 0.36, segs=12, color=c_dark, mat_id=MAT_CLOTH)

    # Tactical Crates & Rusted Fuel Drums across North/South Yard Lanes
    spec.add_box_mesh_and_aabb(b, -8.2, -5.8, 0.0, 1.22, -6.8, -4.6, c_wood, MAT_WOOD, sink_y=0.04, label="yard_crate_nw")
    spec.add_box_mesh_and_aabb(b,  5.6,  8.2, 0.0, 1.22,  4.8,  6.8, c_olive, MAT_OLIVE, sink_y=0.04, label="yard_crate_se")
    spec.add_box_mesh_and_aabb(b, 12.2, 16.2, 0.0, 1.24, 14.2, 16.0, c_wood, MAT_WOOD, sink_y=0.04, label="yard_crate_far_se")
    spec.add_box_mesh_and_aabb(b, -16.2, -12.4, 0.0, 1.24, -16.4, -14.6, c_olive, MAT_OLIVE, sink_y=0.04, label="yard_crate_far_nw")
    for idx, (dx, dz, dcol) in enumerate(((-7.4, 4.2, c_rust), (-6.7, 4.7, (0.24, 0.34, 0.44)), (7.2, -14.2, c_rust), (8.0, -13.8, c_olive))):
        b.add_cyl(W(dx, -0.04, dz), W(dx, 0.92, dz), 0.32, 0.32, segs=16, color=dcol, mat_id=MAT_DRUM)
        b.add_cyl(W(dx, 0.30, dz), W(dx, 0.35, dz), 0.34, 0.34, segs=16, color=c_dark, mat_id=MAT_STEEL)
        b.add_cyl(W(dx, 0.64, dz), W(dx, 0.69, dz), 0.34, 0.34, segs=16, color=c_dark, mat_id=MAT_STEEL)
        spec.add_aabb(dx - 0.34, dx + 0.34, 0.0, 0.94, dz - 0.34, dz + 0.34, MAT_INVIS, label=f"yard_drum_{idx}")

    b.export(
        os.path.join(OUT_DIR, "boneyard_props.snapmesh"),
        bvh_ao=True, ao_rays=16, ao_max_dist=3.4, ao_strength=0.66,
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
        sr, sg, sb = 0.75 + 0.03 * strata, 0.63 + 0.03 * strata, 0.48 + 0.02 * strata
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
        _add_distant_plane_silhouette(be, px, pz, b_ext_h(px, -pz) - 0.15, yaw=pyaw, scale=psc, body_col=bcol, tail_col=tcol)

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
        bvh_ao=True, ao_rays=12, ao_max_dist=5.0, ao_strength=0.45,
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

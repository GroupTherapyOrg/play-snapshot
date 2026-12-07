"""
build_world_and_bots.py — Headless Blender 5.3+ generator for:
  1. static/assets/meshes/operator_torso.snapmesh  (articulated 3rd-person tactical operator upper body + rifle)
  2. static/assets/meshes/operator_leg.snapmesh    (articulated tactical leg + kneepad + combat boot)
  3. static/assets/meshes/oilyard_props.snapmesh   (high-detail desert refinery landmarks: smokestack, trusses,
                                                    cylindrical oil silos, flanged pipelines, tanker truck, ladders)
100% clean-room geometry for SNAPSHOT (play.snapshot.show).
"""

import math
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from snapmesh_export import SnapMeshBuilder

OUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "static", "assets", "meshes"))
os.makedirs(OUT_DIR, exist_ok=True)

# Material IDs matching SnapWebGPU WGSL PBR shader
MAT_SAND    = 1
MAT_CONC    = 2
MAT_RUST    = 3
MAT_HAZARD  = 4
MAT_STEEL   = 5
MAT_OLIVE   = 6
MAT_BLUE    = 8
MAT_GUNMET  = 10
MAT_CLOTH   = 11
MAT_BRASS   = 12
MAT_EMISS   = 20


def build_operator_torso():
    """Origin at hip center (y=0.72 in world). Oriented +Z forward (exported -Z forward)."""
    b = SnapMeshBuilder()
    c_tan   = (0.56, 0.48, 0.36)
    c_vest  = (0.36, 0.21, 0.17)  # Distinct warm desert-terracotta tactical vest for crisp target readability
    c_pouch = (0.26, 0.24, 0.20)
    c_dark  = (0.15, 0.16, 0.17)
    c_helm  = (0.27, 0.26, 0.22)
    c_gun   = (0.14, 0.15, 0.17)

    # Pelvis / tactical belt + holster
    b.add_box((0.0, 0.04, 0.0), (0.19, 0.08, 0.13), c_dark, MAT_CLOTH, bevel=0.025, segments=2)
    b.add_box((0.20, 0.02, 0.02), (0.04, 0.07, 0.06), c_pouch, MAT_CLOTH, bevel=0.01)

    # Torso + sculpted ballistic plate carrier + chest mag pouches + hydration pack on back
    b.add_box((0.0, 0.30, 0.0), (0.21, 0.24, 0.135), c_tan, MAT_CLOTH, bevel=0.04, segments=2)
    b.add_box((0.0, 0.33, 0.01), (0.225, 0.20, 0.165), c_vest, MAT_CLOTH, bevel=0.035, segments=2)
    for px in (-0.11, 0.0, 0.11):
        b.add_box((px, 0.22, 0.175), (0.042, 0.075, 0.032), c_pouch, MAT_CLOTH, bevel=0.008)
    b.add_box((0.0, 0.34, -0.185), (0.14, 0.18, 0.055), c_pouch, MAT_CLOTH, bevel=0.02) # Back pack
    # Radio whip antenna on left shoulder
    b.add_cyl((-0.17, 0.48, -0.16), (-0.19, 0.92, -0.18), 0.005, 0.003, segs=6, color=c_dark, mat_id=MAT_GUNMET)

    # Neck + balaclava head + MICH ballistic helmet + NVG shroud + glowing amber-red goggles
    b.add_cyl((0.0, 0.54, 0.0), (0.0, 0.64, 0.0), 0.068, 0.065, segs=12, color=c_dark, mat_id=MAT_CLOTH)
    b.add_sphere((0.0, 0.75, 0.01), (0.125, 0.145, 0.135), c_dark, MAT_CLOTH, segs=14, rings=10)
    # Sculpted MICH helmet dome + side ear flared shells + NVG mount
    b.add_sphere((0.0, 0.81, -0.005), (0.155, 0.135, 0.165), c_helm, MAT_STEEL, segs=16, rings=10)
    b.add_box((0.0, 0.77, -0.02), (0.155, 0.065, 0.155), c_helm, MAT_STEEL, bevel=0.03, segments=2)
    b.add_box((0.0, 0.85, 0.155), (0.035, 0.032, 0.025), c_dark, MAT_GUNMET, bevel=0.006)
    # Iconic bright orange-red ballistic goggles (instant target acquisition!)
    b.add_box((0.0, 0.76, 0.132), (0.105, 0.036, 0.028), c_dark, MAT_GUNMET, bevel=0.008)
    b.add_box((0.0, 0.76, 0.152), (0.088, 0.025, 0.014), (1.0, 0.34, 0.12), MAT_EMISS, bevel=0.004)

    # Shoulders + articulated arms aiming 3rd-person assault rifle
    b.add_sphere((-0.26, 0.46, 0.0), (0.095, 0.095, 0.095), c_tan, MAT_CLOTH, segs=10, rings=8)
    b.add_sphere(( 0.26, 0.46, 0.0), (0.095, 0.095, 0.095), c_tan, MAT_CLOTH, segs=10, rings=8)
    # Right arm (shoulder -> elbow -> rifle grip)
    b.add_cyl((0.26, 0.45, 0.0), (0.28, 0.26, 0.08), 0.068, 0.056, segs=10, color=c_tan, mat_id=MAT_CLOTH)
    b.add_cyl((0.28, 0.26, 0.08), (0.18, 0.28, 0.28), 0.054, 0.044, segs=10, color=c_tan, mat_id=MAT_CLOTH)
    b.add_sphere((0.18, 0.28, 0.29), 0.046, c_dark, MAT_CLOTH, segs=8, rings=6)
    # Left arm (shoulder -> elbow -> rifle forend)
    b.add_cyl((-0.26, 0.45, 0.0), (-0.22, 0.27, 0.16), 0.068, 0.056, segs=10, color=c_tan, mat_id=MAT_CLOTH)
    b.add_cyl((-0.22, 0.27, 0.16), (0.12, 0.31, 0.48), 0.054, 0.044, segs=10, color=c_tan, mat_id=MAT_CLOTH)
    b.add_sphere((0.14, 0.31, 0.49), 0.045, c_dark, MAT_CLOTH, segs=8, rings=6)

    # 3rd-person Assault Rifle held at chest ready position
    b.add_box((0.17, 0.34, 0.38), (0.028, 0.042, 0.17), c_gun, MAT_GUNMET, bevel=0.006)
    b.add_cyl((0.17, 0.35, 0.54), (0.17, 0.35, 0.78), 0.015, 0.013, segs=10, color=c_dark, mat_id=MAT_GUNMET)
    b.add_box((0.17, 0.24, 0.41), (0.018, 0.075, 0.028), c_pouch, MAT_GUNMET, bevel=0.004, rot_xyz=(0.15, 0, 0))
    b.add_box((0.17, 0.33, 0.14), (0.022, 0.045, 0.10), c_dark, MAT_CLOTH, bevel=0.006) # Stock
    b.add_box((0.17, 0.40, 0.36), (0.022, 0.024, 0.045), c_dark, MAT_GUNMET, bevel=0.004) # Optic

    return b.export(os.path.join(OUT_DIR, "operator_torso.snapmesh"))


def build_operator_leg():
    """Origin at hip socket (y=0.72 in world), extends down to y=-0.72 (ground)."""
    b = SnapMeshBuilder()
    c_tan  = (0.54, 0.47, 0.35)
    c_pad  = (0.18, 0.18, 0.17)
    c_boot = (0.28, 0.23, 0.17)

    # Thigh + cargo pocket + sculpted kneepad + shin + desert combat boot
    b.add_cyl((0.0, -0.02, 0.0), (0.0, -0.34, 0.02), 0.092, 0.074, segs=12, color=c_tan, mat_id=MAT_CLOTH)
    b.add_box((0.0, -0.35, 0.065), (0.056, 0.062, 0.032), c_pad, MAT_GUNMET, bevel=0.015, segments=2) # Kneepad
    b.add_cyl((0.0, -0.34, 0.01), (0.0, -0.62, -0.01), 0.070, 0.058, segs=12, color=c_tan, mat_id=MAT_CLOTH)
    # Combat boot (ankle + toe box + heavy sole)
    b.add_box((0.0, -0.66, 0.045), (0.065, 0.060, 0.115), c_boot, MAT_CLOTH, bevel=0.018, segments=2)
    b.add_box((0.0, -0.705, 0.045), (0.068, 0.018, 0.122), c_pad, MAT_CLOTH, bevel=0.005)

    return b.export(os.path.join(OUT_DIR, "operator_leg.snapmesh"))


def add_ladder_mesh(b, x, z, y0, y1, width=0.58, face='S'):
    """Detailed industrial steel rung ladder (visual mesh; collision handled by SnapSim mat=7)."""
    c_steel = (0.28, 0.30, 0.33)
    c_rung  = (0.52, 0.46, 0.30)
    hw = width * 0.5
    if face in ('S', 'N'):
        b.add_cyl((x - hw, y0, z), (x - hw, y1, z), 0.028, 0.028, segs=8, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl((x + hw, y0, z), (x + hw, y1, z), 0.028, 0.028, segs=8, color=c_steel, mat_id=MAT_STEEL)
        y = y0 + 0.32
        while y < y1 - 0.15:
            b.add_cyl((x - hw, y, z), (x + hw, y, z), 0.016, 0.016, segs=8, color=c_rung, mat_id=MAT_STEEL)
            y += 0.36
    else:
        b.add_cyl((x, y0, z - hw), (x, y1, z - hw), 0.028, 0.028, segs=8, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl((x, y0, z + hw), (x, y1, z + hw), 0.028, 0.028, segs=8, color=c_steel, mat_id=MAT_STEEL)
        y = y0 + 0.32
        while y < y1 - 0.15:
            b.add_cyl((x, y, z - hw), (x, y, z + hw), 0.016, 0.016, segs=8, color=c_rung, mat_id=MAT_STEEL)
            y += 0.36


def add_flanged_pipe(b, p0, p1, radius=0.42, color=(0.48, 0.34, 0.24), mat_id=MAT_RUST):
    """Industrial cylindrical oil pipeline with bolted steel flange rings along its length."""
    b.add_cyl(p0, p1, radius, radius, segs=18, color=color, mat_id=mat_id)
    dx, dy, dz = p1[0]-p0[0], p1[1]-p0[1], p1[2]-p0[2]
    length = math.hypot(dx, math.hypot(dy, dz))
    if length < 0.8:
        return
    steps = max(2, int(length / 3.2))
    for i in range(steps + 1):
        t = i / steps
        t0 = max(0.0, t - 0.018)
        t1 = min(1.0, t + 0.018)
        q0 = (p0[0]+dx*t0, p0[1]+dy*t0, p0[2]+dz*t0)
        q1 = (p0[0]+dx*t1, p0[1]+dy*t1, p0[2]+dz*t1)
        b.add_cyl(q0, q1, radius * 1.18, radius * 1.18, segs=18, color=(0.24, 0.25, 0.27), mat_id=MAT_STEEL)


def build_oilyard_props():
    """
    High-detail architectural landmarks for the 12-zone Desert Oil-Yard (~40x40m, exact mp_rust layout).
    NOTE: World space in SnapSim/WebGPU uses +X = East, +Y = Up, +Z = South (-Z = North).
    Because snapmesh_export.py mirrors Z -> -Z for viewmodels, we pass -z_world here so every prop
    lands at exact (x_world, y_world, z_world) in SnapSim world coordinates!
    """
    b = SnapMeshBuilder()
    W = lambda x, y, z: (x, y, -z)  # Convert world (x, y, z_south) -> exporter input

    c_rust  = (0.56, 0.30, 0.18)
    c_steel = (0.26, 0.29, 0.32)
    c_silo  = (0.64, 0.57, 0.45)
    c_pipe  = (0.50, 0.36, 0.24)
    c_truck = (0.46, 0.39, 0.29)
    c_dark  = (0.14, 0.15, 0.16)
    c_drum  = (0.58, 0.22, 0.15)

    # 1. CENTRAL REFINERY TOWER — Towering Smokestack, Cross-Trusses, Top Antenna & Safety Railings!
    # Giant industrial smokestack rising from center-north of tower (y=0 -> y=16.5m)
    b.add_cyl(W(-1.1, 0.0, -1.1), W(-1.1, 15.8, -1.1), 0.72, 0.56, segs=20, color=c_rust, mat_id=MAT_RUST)
    b.add_cyl(W(-1.1, 15.2, -1.1), W(-1.1, 16.4, -1.1), 0.64, 0.64, segs=20, color=c_dark, mat_id=MAT_STEEL)
    # Reinforcement collars up the smokestack
    for sy in (3.0, 6.2, 9.5, 12.8):
        b.add_cyl(W(-1.1, sy, -1.1), W(-1.1, sy + 0.24, -1.1), 0.78, 0.78, segs=20, color=c_steel, mat_id=MAT_STEEL)
    # Secondary vent pipe beside smokestack
    b.add_cyl(W(1.2, 2.5, -1.2), W(1.2, 11.4, -1.2), 0.32, 0.28, segs=14, color=c_steel, mat_id=MAT_STEEL)
    # Diagonal X-bracing steel struts on all 4 tower faces (lower & upper bays)
    corners = [(-3.0, -3.0), (3.0, -3.0), (3.0, 3.0), (-3.0, 3.0)]
    for i in range(4):
        x0, z0 = corners[i]
        x1, z1 = corners[(i + 1) % 4]
        if i != 2:  # Leave south face clear for main ladder
            b.add_cyl(W(x0, 2.7, z0), W(x1, 5.25, z1), 0.09, 0.09, segs=8, color=c_steel, mat_id=MAT_STEEL)
            b.add_cyl(W(x1, 2.7, z1), W(x0, 5.25, z0), 0.09, 0.09, segs=8, color=c_steel, mat_id=MAT_STEEL)
    # Top deck steel safety posts & rails (y = 5.45 .. 6.55)
    for (cx, cz) in [(-3.0,-3.0),(0.0,-3.0),(3.0,-3.0),(3.0,0.0),(3.0,3.0),(-3.0,3.0),(-3.0,0.0)]:
        b.add_cyl(W(cx, 5.4, cz), W(cx, 6.55, cz), 0.055, 0.055, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W(-3.0, 6.5, -3.0), W( 3.0, 6.5, -3.0), 0.045, 0.045, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W( 3.0, 6.5, -3.0), W( 3.0, 6.5,  3.0), 0.045, 0.045, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W(-3.0, 6.5, -3.0), W(-3.0, 6.5,  3.0), 0.045, 0.045, segs=8, color=c_steel, mat_id=MAT_STEEL)
    # Main Vertical Climbable Steel Ladder (South face: x=0, z=3.22, y=0..5.65)
    add_ladder_mesh(b, 0.0, -3.22, 0.0, 5.65, width=0.62, face='S')
    # Side Maintenance Ladder (East face: x=3.22, z=1.6, y=0..2.75)
    add_ladder_mesh(b, 3.22, -1.6, 0.0, 2.75, width=0.58, face='E')

    # 2. NORTH ELEVATED PIPELINE + NW OIL DERRICK CURVED ASCENT PIPE & WEST EXHAUST RAMP PIPE
    # Long elevated northern pipeline (x=-13.5 .. +13.5 at z=-12.8, y=2.55)
    add_flanged_pipe(b, W(-14.0, 2.30, -12.8), W(13.5, 2.30, -12.8), radius=0.48, color=c_pipe, mat_id=MAT_RUST)
    # Pipe support A-frames along northern pipeline
    for px in (-10.0, -4.0, 2.0, 8.0, 12.5):
        b.add_cyl(W(px, 0.0, -13.3), W(px, 2.25, -12.8), 0.12, 0.10, segs=8, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(px, 0.0, -12.3), W(px, 2.25, -12.8), 0.12, 0.10, segs=8, color=c_steel, mat_id=MAT_STEEL)
    # Connecting pipe bridge from North Pipeline straight into Central Tower mid-deck
    add_flanged_pipe(b, W(0.0, 2.35, -12.8), W(0.0, 2.35, -3.2), radius=0.46, color=c_pipe, mat_id=MAT_RUST)
    # West sloped exhaust pipe ramp leading from West yard up to Tower mid-deck
    add_flanged_pipe(b, W(-8.8, 0.35, 0.0), W(-3.1, 2.42, 0.0), radius=0.52, color=c_rust, mat_id=MAT_RUST)
    # NW Oil Derrick corner derrick mast + curved ascent pipe
    b.add_cyl(W(-15.5, 0.0, -15.5), W(-15.5, 9.8, -15.5), 0.34, 0.16, segs=12, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W(-13.8, 0.0, -15.5), W(-15.4, 9.4, -15.5), 0.10, 0.08, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W(-15.5, 0.0, -13.8), W(-15.5, 9.4, -15.4), 0.10, 0.08, segs=8, color=c_steel, mat_id=MAT_STEEL)
    add_flanged_pipe(b, W(-15.2, 0.35, -7.8), W(-14.6, 2.32, -12.8), radius=0.48, color=c_pipe, mat_id=MAT_RUST)

    # 3. SE FUEL DEPOT — Twin Cylindrical Oil Storage Silos + Desert Tanker Truck!
    for (sx, sz, h) in [(14.6, 14.5, 4.4), (14.6, 10.6, 3.6)]:
        b.add_cyl(W(sx, 0.0, sz), W(sx, h, sz), 1.55, 1.55, segs=24, color=c_silo, mat_id=MAT_CONC)
        b.add_cyl(W(sx, h, sz), W(sx, h + 0.65, sz), 1.62, 0.28, segs=24, color=c_rust, mat_id=MAT_RUST) # Conical roof
        for ry in (1.2, 2.6):
            b.add_cyl(W(sx, ry, sz), W(sx, ry + 0.12, sz), 1.60, 1.60, segs=24, color=c_steel, mat_id=MAT_STEEL)
    # Overhead pipe linking the twin oil silos
    add_flanged_pipe(b, W(14.6, 3.3, 14.5), W(14.6, 3.3, 10.6), radius=0.26, color=c_steel, mat_id=MAT_STEEL)

    # Desert Fuel Tanker Truck parked at SE Fuel Depot (x=9.8, z=14.0, facing West)
    tx, tz = 9.8, 14.0
    # Chassis & cylindrical fuel tank
    b.add_box(W(tx, 0.72, tz), (2.45, 0.22, 0.98), c_dark, MAT_STEEL, bevel=0.05)
    b.add_cyl(W(tx - 0.55, 1.55, tz), W(tx + 2.35, 1.55, tz), 0.88, 0.88, segs=20, color=c_silo, mat_id=MAT_RUST)
    # Truck cab + hood + windshield visor
    b.add_box(W(tx - 1.55, 1.48, tz), (0.85, 0.62, 0.94), c_truck, MAT_RUST, bevel=0.08, segments=2)
    b.add_box(W(tx - 2.52, 1.15, tz), (0.48, 0.36, 0.82), c_truck, MAT_RUST, bevel=0.06, segments=2)
    b.add_box(W(tx - 2.10, 1.68, tz), (0.06, 0.26, 0.78), (0.14, 0.20, 0.24), MAT_STEEL)
    # 6 heavy truck tires
    for wx in (-2.25, 0.65, 1.85):
        for wz in (-0.98, 0.98):
            b.add_cyl(W(tx + wx, 0.48, tz + wz - 0.16), W(tx + wx, 0.48, tz + wz + 0.16), 0.48, 0.48, segs=16, color=c_dark, mat_id=MAT_CLOTH)
            b.add_cyl(W(tx + wx, 0.48, tz + wz - 0.18), W(tx + wx, 0.48, tz + wz + 0.18), 0.22, 0.22, segs=12, color=c_steel, mat_id=MAT_STEEL)

    # 4. SCATTERED INDUSTRIAL OIL DRUMS & PERIMETER LIGHT TOWERS
    drums = [(-8.2, 6.2), (-7.4, 6.6), (6.8, -6.2), (7.5, -5.6), (-11.2, -7.2), (11.0, 6.4), (3.4, 13.8)]
    for (dx, dz) in drums:
        b.add_cyl(W(dx, 0.0, dz), W(dx, 0.96, dz), 0.32, 0.32, segs=14, color=c_drum, mat_id=MAT_RUST)
        b.add_cyl(W(dx, 0.32, dz), W(dx, 0.38, dz), 0.34, 0.34, segs=14, color=c_dark, mat_id=MAT_STEEL)
        b.add_cyl(W(dx, 0.64, dz), W(dx, 0.70, dz), 0.34, 0.34, segs=14, color=c_dark, mat_id=MAT_STEEL)

    # Distant perimeter floodlight poles outside corners (silhouette richness!)
    for (lx, lz) in [(-20.2, -20.2), (20.2, -20.2), (-20.2, 20.2), (20.2, 20.2)]:
        b.add_cyl(W(lx, 0.0, lz), W(lx, 11.5, lz), 0.18, 0.11, segs=10, color=c_steel, mat_id=MAT_STEEL)
        b.add_box(W(lx, 11.6, lz), (0.85, 0.25, 0.22), c_dark, MAT_STEEL, bevel=0.04)

    return b.export(os.path.join(OUT_DIR, "oilyard_props.snapmesh"))


if __name__ == "__main__":
    build_operator_torso()
    build_operator_leg()
    build_oilyard_props()
    print("[SnapMesh] All operator & desert Oil-Yard world meshes built successfully!")

"""
build_weapons.py — Headless Blender 5.3+ clean-room 3D weapon viewmodel generator for SNAPSHOT.
Run via:
  blender --background --python tools/blender/build_weapons.py
Outputs:
  static/assets/meshes/m4_carbine.snapmesh
  static/assets/meshes/interceptor_408.snapmesh
  static/assets/meshes/ump45_smg.snapmesh
"""

import math
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from snapmesh_export import SnapMeshBuilder

OUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "static", "assets", "meshes"))
os.makedirs(OUT_DIR, exist_ok=True)

# Material Palette (matches SnapWebGPU PBR WGSL)
MAT_METAL   = 10  # Parkerized gunmetal / aluminum
MAT_POLY    = 11  # Matte polymer / tactical fabric / desert tan coating
MAT_STEEL   = 12  # Brushed bolt / steel / brass hardware
MAT_GLASS   = 13  # Coated optic lens
MAT_EMISSIVE = 20 # Glowing red-dot / tritium reticle

COL_GUNMETAL = (0.16, 0.17, 0.19)
COL_DARKMET  = (0.10, 0.11, 0.13)
COL_POLY     = (0.14, 0.14, 0.15)
COL_TAN      = (0.54, 0.46, 0.34)
COL_TAN_DARK = (0.38, 0.33, 0.25)
COL_STEEL    = (0.44, 0.46, 0.50)
COL_GLOVE    = (0.20, 0.19, 0.17)
COL_KNUCKLE  = (0.12, 0.12, 0.12)
COL_SLEEVE   = (0.48, 0.42, 0.32)
COL_CUFF     = (0.30, 0.27, 0.22)


def add_picatinny_rail(b, x, y, z0, z1, width=0.015, step=0.014, color=COL_GUNMETAL):
    """Segmented beveled Picatinny rail spine with machined cross-slots."""
    length = z1 - z0
    b.add_box((x, y, (z0 + z1) * 0.5), (width * 0.85, 0.0035, length * 0.5), color, MAT_METAL, bevel=0.001, segments=1)
    n = max(1, int(length / step))
    for i in range(n):
        zc = z0 + (i + 0.5) * (length / n)
        b.add_box((x, y + 0.0042, zc), (width, 0.0022, step * 0.28), color, MAT_METAL, bevel=0.0006, segments=1)


def _loft_sleeve(b, p0, p1, r0, r1, color, cloth_amp=0.0035):
    from mathutils import Vector
    v0, v1 = Vector(p0), Vector(p1)
    t = (v1 - v0).normalized()
    eul = Vector((0.0, 1.0, 0.0)).rotation_difference(t).to_euler('XYZ')
    rot = (eul.x, eul.y, eul.z)
    rings = []
    for k in range(5):
        f = k / 4.0
        pos = v0.lerp(v1, f)
        r = r0 + (r1 - r0) * f + math.sin(f * math.pi) * 0.004
        rings.append(((pos.x, pos.y, pos.z), r, r * 0.94, rot))
    b.add_organic_loft(rings, segs=14, color=color, mat_id=MAT_POLY, subsurf_levels=1, cloth_amp=cloth_amp, cloth_freq=34.0, smooth_deg=88.0)


def add_tactical_hands(b, r_grip=(0.0, -0.072, -0.085), l_grip=(-0.012, -0.025, 0.185), right_arm_off=(0.06, -0.19, -0.26), left_arm_off=(-0.125, -0.165, -0.01)):
    """Organic Catmull-Clark subdivided gloved hands, carbon-fiber knuckles, wrist watch & cloth-folded sleeves."""
    rx, ry, rz = r_grip
    lx, ly, lz = l_grip

    # --- RIGHT HAND (pistol grip + trigger finger) ---
    b.add_subsurf_box((rx + 0.016, ry + 0.005, rz - 0.004), (0.015, 0.032, 0.027), COL_GLOVE, MAT_POLY, levels=2, crease_amp=0.0012)
    b.add_subsurf_box((rx + 0.025, ry + 0.012, rz + 0.008), (0.007, 0.022, 0.014), COL_KNUCKLE, MAT_METAL, levels=1)
    for fi in range(3):
        fy = ry + 0.010 - fi * 0.016
        b.add_cyl((rx + 0.018, fy, rz + 0.018), (rx - 0.018, fy, rz + 0.016), 0.0074, 0.0066, segs=12, color=COL_GLOVE, mat_id=MAT_POLY)
    b.add_cyl((rx + 0.022, ry + 0.026, rz + 0.005), (rx + 0.014, ry + 0.028, rz + 0.048), 0.0068, 0.0055, segs=12, color=COL_GLOVE, mat_id=MAT_POLY)
    b.add_cyl((rx - 0.014, ry + 0.026, rz - 0.006), (rx - 0.024, ry + 0.034, rz + 0.018), 0.008, 0.0065, segs=12, color=COL_GLOVE, mat_id=MAT_POLY)
    rw = (rx + 0.024, ry - 0.028, rz - 0.038)
    _loft_sleeve(b, (rx + 0.016, ry - 0.004, rz - 0.016), rw, 0.026, 0.030, COL_GLOVE, cloth_amp=0.0015)
    b.add_cyl(rw, (rw[0] + 0.008, rw[1] - 0.012, rw[2] - 0.022), 0.033, 0.035, segs=14, color=COL_CUFF, mat_id=MAT_POLY)
    _loft_sleeve(b, (rw[0] + 0.006, rw[1] - 0.010, rw[2] - 0.018), right_arm_off, 0.036, 0.047, COL_SLEEVE, cloth_amp=0.0040)

    # --- LEFT SUPPORT HAND (cradling handguard / forend) ---
    b.add_subsurf_box((lx - 0.010, ly - 0.014, lz), (0.025, 0.016, 0.035), COL_GLOVE, MAT_POLY, levels=2, crease_amp=0.0012)
    b.add_subsurf_box((lx - 0.027, ly - 0.008, lz + 0.004), (0.007, 0.012, 0.024), COL_KNUCKLE, MAT_METAL, levels=1)
    for fi in range(4):
        fz = lz - 0.022 + fi * 0.015
        b.add_cyl((lx + 0.014, ly - 0.016, fz), (lx + 0.024, ly + 0.008, fz), 0.0068, 0.0058, segs=12, color=COL_GLOVE, mat_id=MAT_POLY)
    b.add_cyl((lx - 0.024, ly + 0.004, lz - 0.012), (lx - 0.024, ly + 0.018, lz + 0.028), 0.0082, 0.0068, segs=12, color=COL_GLOVE, mat_id=MAT_POLY)
    lw = (lx - 0.034, ly - 0.036, lz - 0.044)
    _loft_sleeve(b, (lx - 0.018, ly - 0.016, lz - 0.018), lw, 0.026, 0.030, COL_GLOVE, cloth_amp=0.0015)
    # Tactical field watch on left wrist!
    b.add_cyl(lw, (lw[0] - 0.014, lw[1] - 0.014, lw[2] - 0.020), 0.033, 0.035, segs=14, color=COL_CUFF, mat_id=MAT_POLY)
    b.add_cyl((lw[0] - 0.005, lw[1] + 0.026, lw[2] - 0.005), (lw[0] - 0.005, lw[1] + 0.034, lw[2] - 0.005), 0.016, 0.015, segs=14, color=COL_KNUCKLE, mat_id=MAT_METAL)
    b.add_cyl((lw[0] - 0.005, lw[1] + 0.033, lw[2] - 0.005), (lw[0] - 0.005, lw[1] + 0.036, lw[2] - 0.005), 0.013, 0.013, segs=14, color=(0.05, 0.08, 0.10), mat_id=MAT_GLASS)
    _loft_sleeve(b, (lw[0] - 0.012, lw[1] - 0.012, lw[2] - 0.018), left_arm_off, 0.036, 0.049, COL_SLEEVE, cloth_amp=0.0040)


def build_m4_carbine():
    b = SnapMeshBuilder()

    # Upper receiver (chamfered monolithic profile)
    b.add_box((0.0, 0.014, 0.005), (0.022, 0.023, 0.118), COL_GUNMETAL, MAT_METAL, bevel=0.0045, segments=2)
    # Lower receiver & flared magwell
    b.add_box((0.0, -0.016, -0.006), (0.020, 0.019, 0.098), COL_DARKMET, MAT_METAL, bevel=0.0035, segments=2)
    b.add_box((0.0, -0.034, 0.044), (0.021, 0.016, 0.035), COL_DARKMET, MAT_METAL, bevel=0.003, segments=2)
    # Ejection port recess + brushed steel bolt carrier + brass deflector + forward assist
    b.add_box((0.021, 0.014, 0.028), (0.003, 0.009, 0.032), COL_STEEL, MAT_STEEL, bevel=0.001, segments=1)
    b.add_box((0.024, 0.002, 0.028), (0.0025, 0.006, 0.034), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1) # Open dust cover
    b.add_box((0.026, 0.015, -0.016), (0.008, 0.009, 0.010), COL_GUNMETAL, MAT_METAL, bevel=0.002, segments=1) # Brass deflector
    b.add_cyl((0.022, 0.007, -0.042), (0.034, 0.004, -0.072), 0.007, 0.0085, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL) # Forward assist
    # Charging handle T-latch
    b.add_box((0.0, 0.028, -0.116), (0.024, 0.005, 0.009), COL_DARKMET, MAT_METAL, bevel=0.0015, segments=1)

    # Delta ring + Quad-rail RIS Handguard (cylindrical core + 4 rails + desert tan rail covers!)
    b.add_cyl((0.0, 0.011, 0.118), (0.0, 0.011, 0.144), 0.026, 0.024, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.011, 0.142), (0.0, 0.011, 0.345), 0.023, 0.023, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)
    # Desert tan ribbed rail covers on left, right, bottom of RIS
    b.add_box((-0.025, 0.011, 0.242), (0.0055, 0.011, 0.088), COL_TAN, MAT_POLY, bevel=0.002, segments=2)
    b.add_box(( 0.025, 0.011, 0.242), (0.0055, 0.011, 0.088), COL_TAN, MAT_POLY, bevel=0.002, segments=2)
    b.add_box(( 0.000,-0.014, 0.242), (0.011, 0.0055, 0.088), COL_TAN_DARK, MAT_POLY, bevel=0.002, segments=2)
    # Top full-length machined Picatinny rail (receiver + handguard)
    add_picatinny_rail(b, 0.0, 0.039, -0.105, 0.340, width=0.014, step=0.013, color=COL_GUNMETAL)

    # Free-floating barrel + gas block + iconic A2 triangular front sight post + birdcage flash hider
    b.add_cyl((0.0, 0.011, 0.340), (0.0, 0.011, 0.515), 0.011, 0.0095, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    # A2 Front Sight triangle + protective ears
    b.add_prism_strip([(0.012, 0.352), (0.012, 0.398), (0.068, 0.382), (0.068, 0.368)], 0.0065, COL_DARKMET, MAT_METAL, bevel=0.0012)
    b.add_box((-0.0085, 0.072, 0.375), (0.0022, 0.011, 0.006), COL_DARKMET, MAT_METAL, bevel=0.0005, segments=1)
    b.add_box(( 0.0085, 0.072, 0.375), (0.0022, 0.011, 0.006), COL_DARKMET, MAT_METAL, bevel=0.0005, segments=1)
    b.add_cyl((0.0, 0.064, 0.375), (0.0, 0.078, 0.375), 0.002, 0.0015, segs=8, color=COL_STEEL, mat_id=MAT_METAL)
    # Birdcage flash hider (hollow muzzle crown)
    b.add_tube((0.0, 0.011, 0.512), (0.0, 0.011, 0.562), 0.0135, 0.0075, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)

    # Curved 3-segment STANAG 30-rd magazine
    b.add_box((0.0, -0.064, 0.044), (0.013, 0.026, 0.029), COL_TAN_DARK, MAT_METAL, bevel=0.0025, segments=2, rot_xyz=(0.06, 0.0, 0.0))
    b.add_box((0.0, -0.108, 0.052), (0.013, 0.026, 0.029), COL_TAN_DARK, MAT_METAL, bevel=0.0025, segments=2, rot_xyz=(0.18, 0.0, 0.0))
    b.add_box((0.0, -0.146, 0.064), (0.014, 0.014, 0.031), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1, rot_xyz=(0.24, 0.0, 0.0))

    # Ergonomic angled pistol grip + trigger guard + curved trigger
    b.add_box((0.0, -0.066, -0.076), (0.015, 0.046, 0.021), COL_POLY, MAT_POLY, bevel=0.005, segments=2, rot_xyz=(-0.32, 0.0, 0.0))
    b.add_box((0.0, -0.046, -0.024), (0.006, 0.003, 0.032), COL_DARKMET, MAT_METAL, bevel=0.001, segments=1)
    b.add_box((0.0, -0.031, -0.032), (0.003, 0.012, 0.004), COL_STEEL, MAT_STEEL, rot_xyz=(0.25, 0.0, 0.0))

    # Buffer tube + Collapsible SOPMOD Crane stock
    b.add_cyl((0.0, 0.010, -0.112), (0.0, 0.010, -0.295), 0.016, 0.016, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((0.0, 0.004, -0.235), (0.024, 0.024, 0.072), COL_TAN, MAT_POLY, bevel=0.006, segments=2)
    b.add_prism_strip([(0.026, -0.172), (-0.010, -0.172), (-0.065, -0.298), (0.026, -0.298)], 0.015, COL_POLY, MAT_POLY, bevel=0.004)
    b.add_box((0.0, -0.020, -0.304), (0.018, 0.046, 0.010), COL_DARKMET, MAT_POLY, bevel=0.003, segments=1)

    # --- BEVELED RED-DOT REFLEX OPTIC (exact optical center at y=0.088, z=-0.015) ---
    b.add_box((0.0, 0.052, -0.015), (0.022, 0.010, 0.044), COL_DARKMET, MAT_METAL, bevel=0.0025, segments=2) # Base mount
    b.add_cyl((-0.026, 0.051, -0.022), (-0.034, 0.051, -0.022), 0.007, 0.007, segs=12, color=COL_STEEL, mat_id=MAT_METAL) # Thumb knob
    # Arched protective aluminum hood (left/right pillars + beveled top bridge + slim inner rim)
    b.add_box((-0.024, 0.084, -0.015), (0.0045, 0.024, 0.030), COL_GUNMETAL, MAT_METAL, bevel=0.0018, segments=2)
    b.add_box(( 0.024, 0.084, -0.015), (0.0045, 0.024, 0.030), COL_GUNMETAL, MAT_METAL, bevel=0.0018, segments=2)
    b.add_box(( 0.000, 0.109, -0.015), (0.026,  0.0045,0.030), COL_GUNMETAL, MAT_METAL, bevel=0.0018, segments=2)
    # Crisp glowing red-dot reticle dead-center at (0.0, 0.086, -0.015)
    b.add_sphere((0.0, 0.086, -0.015), 0.0026, (1.0, 0.14, 0.08), MAT_EMISSIVE, segs=10, rings=6)

    # Sculpted tactical gloved hands & sleeves
    add_tactical_hands(b, r_grip=(0.0, -0.068, -0.078), l_grip=(-0.004, -0.010, 0.215))

    return b.export(os.path.join(OUT_DIR, "m4_carbine.snapmesh"))


def build_interceptor_408():
    b = SnapMeshBuilder()

    # Iconic desert-tan angular monolithic sniper chassis & long tubular forend
    b.add_box((0.0, 0.006, 0.020), (0.026, 0.030, 0.175), COL_TAN, MAT_POLY, bevel=0.005, segments=2)
    b.add_box((0.0, -0.012, 0.035), (0.024, 0.018, 0.155), COL_TAN_DARK, MAT_POLY, bevel=0.004, segments=2)
    b.add_cyl((0.0, 0.014, 0.190), (0.0, 0.014, 0.340), 0.024, 0.020, segs=14, color=COL_TAN, mat_id=MAT_POLY) # Tapered shroud
    # Top Picatinny scope rail
    add_picatinny_rail(b, 0.0, 0.039, -0.130, 0.220, width=0.015, step=0.014, color=COL_DARKMET)

    # Ejection port + Cylindrical Stainless Bolt + Swept Bolt Handle + Tactical Knob
    b.add_cyl((0.0, 0.018, -0.095), (0.0, 0.018, 0.045), 0.013, 0.013, segs=14, color=COL_STEEL, mat_id=MAT_STEEL)
    b.add_cyl((0.018, 0.016, -0.072), (0.056, 0.006, -0.084), 0.0055, 0.005, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_sphere((0.062, 0.003, -0.086), 0.011, COL_DARKMET, MAT_METAL, segs=12, rings=8)

    # Heavy Free-Floating Fluted Barrel + Oversized Slotted Muzzle Brake!
    b.add_cyl((0.0, 0.016, 0.320), (0.0, 0.016, 0.680), 0.016, 0.0135, segs=20, color=COL_DARKMET, mat_id=MAT_METAL)
    # Radial barrel fluting ribs (6 longitudinal flutes)
    for fi in range(6):
        ang = fi * math.pi / 3.0
        fx, fy = math.cos(ang) * 0.0145, 0.016 + math.sin(ang) * 0.0145
        b.add_cyl((fx, fy, 0.350), (fx * 0.88, 0.016 + math.sin(ang) * 0.0128, 0.640), 0.0024, 0.0020, segs=6, color=COL_STEEL, mat_id=MAT_METAL)
    # Massive rectangular multi-baffle muzzle brake
    b.add_box((0.0, 0.016, 0.718), (0.022, 0.017, 0.044), COL_DARKMET, MAT_METAL, bevel=0.0035, segments=2)
    b.add_tube((0.0, 0.016, 0.752), (0.0, 0.016, 0.768), 0.013, 0.008, segs=14, color=COL_DARKMET, mat_id=MAT_METAL)

    # Detachable heavy .408 box magazine + angled tactical pistol grip
    b.add_box((0.0, -0.056, 0.048), (0.017, 0.044, 0.044), COL_DARKMET, MAT_METAL, bevel=0.003, segments=2)
    b.add_box((0.0, -0.068, -0.092), (0.016, 0.046, 0.022), COL_POLY, MAT_POLY, bevel=0.005, segments=2, rot_xyz=(-0.30, 0.0, 0.0))
    b.add_box((0.0, -0.046, -0.042), (0.006, 0.003, 0.036), COL_DARKMET, MAT_METAL, bevel=0.001, segments=1)

    # Sliding skeletonized stock rails + raised cheek rest + buttpad
    b.add_cyl((-0.018, 0.014, -0.150), (-0.018, 0.014, -0.340), 0.0065, 0.0065, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_cyl(( 0.018, 0.014, -0.150), ( 0.018, 0.014, -0.340), 0.0065, 0.0065, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_box((0.0, 0.032, -0.245), (0.022, 0.012, 0.055), COL_POLY, MAT_POLY, bevel=0.004, segments=2) # Cheek rest
    b.add_box((0.0, -0.012, -0.345), (0.022, 0.054, 0.014), COL_DARKMET, MAT_POLY, bevel=0.004, segments=2)

    # Folded dual tubular bipod legs tucked along the forend
    for side in (-1.0, 1.0):
        b.add_cyl((side * 0.028, -0.018, 0.210), (side * 0.028, -0.020, 0.445), 0.0065, 0.006, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
        b.add_cyl((side * 0.028, -0.020, 0.440), (side * 0.028, -0.020, 0.462), 0.010, 0.009, segs=10, color=COL_POLY, mat_id=MAT_POLY)

    # --- HIGH-MAGNIFICATION VARIABLE SNIPER SCOPE (optical axis y=0.084) ---
    # Dual machined scope rings
    for zr in (-0.025, 0.095):
        b.add_box((0.0, 0.056, zr), (0.017, 0.016, 0.012), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1)
        b.add_tube((0.0, 0.084, zr - 0.011), (0.0, 0.084, zr + 0.011), 0.021, 0.0155, segs=18, color=COL_GUNMETAL, mat_id=MAT_METAL)
    # Main scope tube + ocular eyepiece bell + magnification ring + flared sunshade objective bell
    b.add_cyl((0.0, 0.084, -0.095), (0.0, 0.084, 0.165), 0.016, 0.016, segs=22, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.084, -0.155), (0.0, 0.084, -0.092), 0.023, 0.018, segs=22, color=COL_DARKMET, mat_id=MAT_METAL) # Eyepiece bell
    b.add_cyl((0.0, 0.084, -0.092), (0.0, 0.084, -0.072), 0.022, 0.017, segs=20, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.084, 0.160), (0.0, 0.084, 0.215), 0.016, 0.028, segs=22, color=COL_DARKMET, mat_id=MAT_METAL) # Objective flare
    b.add_tube((0.0, 0.084, 0.212), (0.0, 0.084, 0.278), 0.0285, 0.0245, segs=22, color=COL_DARKMET, mat_id=MAT_METAL) # Sunshade hood
    # Knurled elevation, windage, and parallax turrets
    b.add_cyl((0.0, 0.098, 0.035), (0.0, 0.118, 0.035), 0.0105, 0.0105, segs=14, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.014, 0.084, 0.035), (0.034, 0.084, 0.035), 0.0095, 0.0095, segs=14, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((-0.014, 0.084, 0.035), (-0.032, 0.084, 0.035), 0.009, 0.009, segs=14, color=COL_GUNMETAL, mat_id=MAT_METAL)
    # Recessed coated ocular lens disk
    b.add_cyl((0.0, 0.084, -0.140), (0.0, 0.084, -0.136), 0.0175, 0.0175, segs=18, color=(0.08, 0.16, 0.20), mat_id=MAT_GLASS)

    add_tactical_hands(b, r_grip=(0.0, -0.068, -0.092), l_grip=(-0.004, -0.016, 0.235))
    return b.export(os.path.join(OUT_DIR, "interceptor_408.snapmesh"))


def build_ump45_smg():
    b = SnapMeshBuilder()

    # Angular matte-polymer monolithic upper receiver + ventilated forend
    b.add_box((0.0, 0.014, 0.010), (0.023, 0.028, 0.160), COL_POLY, MAT_POLY, bevel=0.0045, segments=2)
    b.add_box((0.0, -0.018, -0.028), (0.020, 0.016, 0.095), COL_DARKMET, MAT_POLY, bevel=0.0035, segments=2)
    # Cooling slots along forend sides (dark recessed bars)
    for zi in range(4):
        zpos = 0.080 + zi * 0.022
        b.add_box((-0.0235, 0.018, zpos), (0.002, 0.008, 0.006), COL_DARKMET, MAT_METAL)
        b.add_box(( 0.0235, 0.018, zpos), (0.002, 0.008, 0.006), COL_DARKMET, MAT_METAL)
    # Ejection port + steel bolt + left folding charging handle
    b.add_box((0.0225, 0.016, 0.015), (0.0025, 0.009, 0.026), COL_STEEL, MAT_STEEL, bevel=0.001, segments=1)
    b.add_cyl((-0.022, 0.026, 0.125), (-0.044, 0.026, 0.118), 0.005, 0.0055, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)

    # Heavy shrouded .45 ACP cylindrical barrel + muzzle flange
    b.add_cyl((0.0, 0.004, 0.162), (0.0, 0.004, 0.258), 0.0125, 0.012, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.004, 0.246), (0.0, 0.004, 0.268), 0.0145, 0.008, segs=16, color=COL_GUNMETAL, mat_id=MAT_METAL)

    # Iconic long straight vertical .45 ACP magazine + ergonomic grip + trigger guard
    b.add_box((0.0, -0.096, 0.046), (0.014, 0.088, 0.019), COL_POLY, MAT_POLY, bevel=0.003, segments=2)
    b.add_box((0.0, -0.184, 0.046), (0.016, 0.008, 0.022), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1) # Floorplate
    b.add_box((0.0, -0.068, -0.072), (0.016, 0.046, 0.021), COL_POLY, MAT_POLY, bevel=0.005, segments=2, rot_xyz=(-0.28, 0.0, 0.0))
    b.add_box((0.0, -0.048, -0.020), (0.006, 0.003, 0.032), COL_POLY, MAT_POLY, bevel=0.001, segments=1)

    # Side-folding skeletal polymer stock
    b.add_box((0.0, 0.022, -0.228), (0.010, 0.008, 0.082), COL_POLY, MAT_POLY, bevel=0.002, segments=1)
    b.add_box((0.0, -0.022, -0.228), (0.010, 0.008, 0.082), COL_POLY, MAT_POLY, bevel=0.002, segments=1, rot_xyz=(0.14, 0.0, 0.0))
    b.add_box((0.0, -0.008, -0.312), (0.016, 0.048, 0.012), COL_DARKMET, MAT_POLY, bevel=0.003, segments=2)

    # Top Picatinny rail + Protected Rear Ghost-Ring Aperture + Hooded Tritium Front Sight (aligned y=0.070)
    add_picatinny_rail(b, 0.0, 0.044, -0.125, 0.140, width=0.014, step=0.013, color=COL_DARKMET)
    # Rear sight ears + ring
    b.add_box((-0.015, 0.068, -0.118), (0.0035, 0.018, 0.012), COL_GUNMETAL, MAT_METAL, bevel=0.001, segments=1)
    b.add_box(( 0.015, 0.068, -0.118), (0.0035, 0.018, 0.012), COL_GUNMETAL, MAT_METAL, bevel=0.001, segments=1)
    b.add_tube((0.0, 0.070, -0.122), (0.0, 0.070, -0.114), 0.011, 0.0075, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)
    # Front sight hood + glowing emerald tritium dot at exact (0.0, 0.070, 0.148)
    b.add_tube((0.0, 0.070, 0.142), (0.0, 0.070, 0.156), 0.013, 0.010, segs=16, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_box((0.0, 0.059, 0.148), (0.002, 0.010, 0.003), COL_DARKMET, MAT_METAL)
    b.add_sphere((0.0, 0.070, 0.148), 0.0024, (0.20, 1.0, 0.50), MAT_EMISSIVE, segs=8, rings=6)

    add_tactical_hands(b, r_grip=(0.0, -0.068, -0.074), l_grip=(-0.004, -0.006, 0.118), left_arm_off=(-0.12, -0.16, -0.06))
    return b.export(os.path.join(OUT_DIR, "ump45_smg.snapmesh"))


if __name__ == "__main__":
    build_m4_carbine()
    build_interceptor_408()
    build_ump45_smg()
    print("[SnapMesh] All 3 clean-room weapon viewmodels built successfully!")

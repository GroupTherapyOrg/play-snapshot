"""
build_weapons.py - Headless Blender 5.3+ clean-room 3D weapon viewmodel generator for SNAPSHOT.
Run via:
  blender --background --python tools/blender/build_weapons.py
Outputs:
  static/assets/meshes/m4_carbine.snapmesh
  static/assets/meshes/interceptor_408.snapmesh
  static/assets/meshes/ump45_smg.snapmesh
  static/assets/meshes/deagle_sidearm.snapmesh
"""

import math
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)
from snapmesh_export import SnapMeshBuilder

OUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "static", "assets", "meshes"))
os.makedirs(OUT_DIR, exist_ok=True)

# Material Palette (matches SnapWebGPU WGSL PBR shader & 11-layer texture array)
MAT_METAL    = 10  # layer_5: Parkerized gunmetal / machined weapon aluminum
MAT_CLOTH    = 11  # layer_6: Tactical ripstop sleeves & gloves ONLY (never on firearms!)
MAT_STEEL    = 12  # layer_7: Brushed stainless steel / chrome slide / bolt hardware
MAT_GLASS    = 13  # layer_7: Recessed dark coated optic lens glass
MAT_POLYMER  = 16  # layer_10: Matte micro-stippled tactical polymer & anodized aluminum
MAT_EMISSIVE = 20  # Crisp glowing reticle / tritium sight dots

COL_GUNMETAL = (0.17, 0.18, 0.20)
COL_DARKMET  = (0.11, 0.12, 0.14)
COL_POLY     = (0.14, 0.14, 0.15)
COL_TAN      = (0.54, 0.46, 0.34)
COL_TAN_DARK = (0.39, 0.34, 0.26)
COL_STEEL    = (0.48, 0.50, 0.54)
COL_CHROME   = (0.79, 0.81, 0.85)
COL_GLOVE    = (0.21, 0.20, 0.18)
COL_KNUCKLE  = (0.13, 0.13, 0.14)
COL_SLEEVE   = (0.46, 0.41, 0.32)
COL_CUFF     = (0.27, 0.25, 0.21)
COL_LENS     = (0.04, 0.08, 0.11)


def add_picatinny_rail(b, x, y, z0, z1, width=0.015, step=0.014, color=COL_GUNMETAL):
    """Segmented beveled Picatinny rail spine with machined cross-slots."""
    length = z1 - z0
    b.add_box((x, y, (z0 + z1) * 0.5), (width * 0.85, 0.0035, length * 0.5), color, MAT_METAL, bevel=0.001, segments=1)
    n = max(1, int(length / step))
    for i in range(n):
        zc = z0 + (i + 0.5) * (length / n)
        b.add_box((x, y + 0.0042, zc), (width, 0.0022, step * 0.28), color, MAT_METAL, bevel=0.0006, segments=1)


def _loft_arm(b, pts_radii, color, mat_id=MAT_CLOTH, cloth_amp=0.0014, cloth_freq=18.0, segs=12):
    """Smooth continuous organic arm/wrist/sleeve loft with subtle natural fabric crease (zero corduroy)."""
    from mathutils import Vector
    rings = []
    n = len(pts_radii)
    for i, (pos, rx, rz) in enumerate(pts_radii):
        p = Vector(pos)
        if i == 0:
            t = (Vector(pts_radii[1][0]) - p).normalized()
        elif i == n - 1:
            t = (p - Vector(pts_radii[i - 1][0])).normalized()
        else:
            t = (Vector(pts_radii[i + 1][0]) - Vector(pts_radii[i - 1][0])).normalized()
        eul = Vector((0.0, 1.0, 0.0)).rotation_difference(t).to_euler('XYZ')
        rings.append((pos, rx, rz, (eul.x, eul.y, eul.z)))
    b.add_organic_loft(
        rings, segs=segs, color=color, mat_id=mat_id,
        cap_start=True, cap_end=True, subsurf_levels=1,
        cloth_amp=cloth_amp, cloth_freq=cloth_freq, smooth_deg=88.0,
    )


def add_tactical_hands(
    b,
    r_grip=(0.0, -0.072, -0.085),
    l_grip=(-0.012, -0.025, 0.185),
    right_arm_off=(0.06, -0.19, -0.26),
    left_arm_off=(-0.125, -0.165, -0.01),
):
    """Natural sculpted tactical gloved hands & seamless sleeves (no flat wrist puck, no heavy corduroy stripes)."""
    rx, ry, rz = r_grip
    lx, ly, lz = l_grip

    # --- RIGHT HAND (ergonomic gloved grip + trigger finger) ---
    b.add_subsurf_box((rx + 0.016, ry + 0.005, rz - 0.004), (0.015, 0.031, 0.026), COL_GLOVE, MAT_CLOTH, levels=1, crease_amp=0.0008)
    b.add_subsurf_box((rx + 0.024, ry + 0.012, rz + 0.008), (0.006, 0.021, 0.013), COL_KNUCKLE, MAT_POLYMER, levels=1)
    for fi in range(3):
        fy = ry + 0.010 - fi * 0.0155
        b.add_cyl((rx + 0.017, fy, rz + 0.017), (rx - 0.017, fy, rz + 0.015), 0.0072, 0.0064, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    # Trigger finger + thumb
    b.add_cyl((rx + 0.021, ry + 0.025, rz + 0.005), (rx + 0.014, ry + 0.027, rz + 0.046), 0.0066, 0.0054, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl((rx - 0.014, ry + 0.025, rz - 0.006), (rx - 0.023, ry + 0.033, rz + 0.017), 0.0078, 0.0064, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    # Continuous seamless wrist -> glove cuff -> forearm sleeve (no flat cylinder puck!)
    rw0 = (rx + 0.016, ry - 0.004, rz - 0.016)
    rw1 = (rx + 0.024, ry - 0.028, rz - 0.040)
    rw2 = (rx + 0.030, ry - 0.044, rz - 0.062)
    _loft_arm(b, [(rw0, 0.025, 0.022), (rw1, 0.028, 0.025), (rw2, 0.031, 0.028)], COL_GLOVE, MAT_CLOTH, cloth_amp=0.0008, segs=10)
    _loft_arm(b, [
        (rw1, 0.031, 0.029),
        (rw2, 0.034, 0.032),
        ((rw2[0] + right_arm_off[0]) * 0.5, (rw2[1] + right_arm_off[1]) * 0.5, (rw2[2] + right_arm_off[2]) * 0.5, ),
    ][:2] + [
        (((rw2[0] + right_arm_off[0]) * 0.5, (rw2[1] + right_arm_off[1]) * 0.5, (rw2[2] + right_arm_off[2]) * 0.5), 0.040, 0.038),
        (right_arm_off, 0.046, 0.044),
    ], COL_SLEEVE, MAT_CLOTH, cloth_amp=0.0014, cloth_freq=16.0, segs=10)

    # --- LEFT SUPPORT HAND (cradling handguard / forend) ---
    b.add_subsurf_box((lx - 0.010, ly - 0.014, lz), (0.024, 0.015, 0.034), COL_GLOVE, MAT_CLOTH, levels=1, crease_amp=0.0008)
    b.add_subsurf_box((lx - 0.026, ly - 0.008, lz + 0.004), (0.006, 0.011, 0.022), COL_KNUCKLE, MAT_POLYMER, levels=1)
    for fi in range(4):
        fz = lz - 0.021 + fi * 0.0145
        b.add_cyl((lx + 0.013, ly - 0.015, fz), (lx + 0.023, ly + 0.007, fz), 0.0066, 0.0056, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl((lx - 0.023, ly + 0.004, lz - 0.011), (lx - 0.023, ly + 0.017, lz + 0.026), 0.0080, 0.0066, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    lw0 = (lx - 0.018, ly - 0.015, lz - 0.018)
    lw1 = (lx - 0.034, ly - 0.036, lz - 0.044)
    lw2 = (lx - 0.048, ly - 0.052, lz - 0.064)
    _loft_arm(b, [(lw0, 0.025, 0.023), (lw1, 0.029, 0.027), (lw2, 0.032, 0.030)], COL_GLOVE, MAT_CLOTH, cloth_amp=0.0008, segs=10)
    # Subtle low-profile matte watch case nestled flush on outer left wrist (no protruding puck!)
    b.add_box((lw1[0] - 0.004, lw1[1] + 0.024, lw1[2] - 0.004), (0.013, 0.0045, 0.014), COL_KNUCKLE, MAT_POLYMER, bevel=0.002, segments=1)
    b.add_box((lw1[0] - 0.004, lw1[1] + 0.0275, lw1[2] - 0.004), (0.010, 0.0015, 0.011), COL_LENS, MAT_GLASS, bevel=0.0005, segments=1)
    _loft_arm(b, [
        (lw1, 0.031, 0.029),
        (lw2, 0.035, 0.033),
        (((lw2[0] + left_arm_off[0]) * 0.5, (lw2[1] + left_arm_off[1]) * 0.5, (lw2[2] + left_arm_off[2]) * 0.5), 0.042, 0.040),
        (left_arm_off, 0.048, 0.046),
    ], COL_SLEEVE, MAT_CLOTH, cloth_amp=0.0014, cloth_freq=16.0, segs=10)


def add_pistol_two_hand_grip(b, grip_center=(0.0, -0.058, -0.042)):
    """Two-handed modern tactical Weaver/isosceles pistol grip for Desert Eagle .50 AE."""
    gx, gy, gz = grip_center

    # Right firing hand wrapping rear & right side of polymer grip
    b.add_subsurf_box((gx + 0.017, gy + 0.006, gz - 0.006), (0.013, 0.032, 0.026), COL_GLOVE, MAT_CLOTH, levels=1, crease_amp=0.0008)
    b.add_subsurf_box((gx + 0.024, gy + 0.014, gz + 0.006), (0.005, 0.020, 0.013), COL_KNUCKLE, MAT_POLYMER, levels=1)
    # 3 right fingers wrapped around front strap
    for fi in range(3):
        fy = gy + 0.008 - fi * 0.015
        b.add_cyl((gx + 0.017, fy, gz + 0.020), (gx - 0.014, fy, gz + 0.019), 0.0068, 0.0062, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    # Right trigger finger reaching cleanly inside trigger guard
    b.add_cyl((gx + 0.020, gy + 0.026, gz + 0.008), (gx + 0.010, gy + 0.028, gz + 0.048), 0.0062, 0.0052, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    # Right thumb resting high along left-rear tang
    b.add_cyl((gx - 0.015, gy + 0.030, gz - 0.012), (gx - 0.022, gy + 0.038, gz + 0.018), 0.0074, 0.0062, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)

    # Left support hand cupping cleanly over right fingers with thumbs forward!
    b.add_subsurf_box((gx - 0.019, gy + 0.001, gz + 0.004), (0.013, 0.032, 0.028), COL_GLOVE, MAT_CLOTH, levels=1, crease_amp=0.0008)
    b.add_subsurf_box((gx - 0.027, gy + 0.006, gz + 0.016), (0.005, 0.020, 0.013), COL_KNUCKLE, MAT_POLYMER, levels=1)
    # 4 left support fingers wrapping smoothly around outside of right fingers
    for fi in range(4):
        fy = gy + 0.010 - fi * 0.0145
        b.add_cyl((gx - 0.018, fy, gz + 0.028), (gx + 0.016, fy, gz + 0.028), 0.0068, 0.0060, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    # Left support thumb indexed forward along left frame dust cover
    b.add_cyl((gx - 0.022, gy + 0.026, gz + 0.010), (gx - 0.020, gy + 0.036, gz + 0.056), 0.0072, 0.0060, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)

    # Natural converging dual forearms tapering smoothly back toward player shoulders
    rw0 = (gx + 0.022, gy - 0.006, gz - 0.022)
    rw1 = (gx + 0.044, gy - 0.032, gz - 0.064)
    r_end = (0.145, -0.175, -0.265)
    _loft_arm(b, [(rw0, 0.024, 0.022), (rw1, 0.028, 0.026)], COL_GLOVE, MAT_CLOTH, cloth_amp=0.0008, segs=10)
    _loft_arm(b, [
        (rw1, 0.030, 0.028),
        (((rw1[0] + r_end[0]) * 0.5, (rw1[1] + r_end[1]) * 0.5, (rw1[2] + r_end[2]) * 0.5), 0.038, 0.036),
        (r_end, 0.046, 0.044),
    ], COL_SLEEVE, MAT_CLOTH, cloth_amp=0.0014, cloth_freq=16.0, segs=10)

    lw0 = (gx - 0.024, gy - 0.010, gz - 0.016)
    lw1 = (gx - 0.048, gy - 0.036, gz - 0.058)
    l_end = (-0.150, -0.175, -0.255)
    _loft_arm(b, [(lw0, 0.024, 0.022), (lw1, 0.028, 0.026)], COL_GLOVE, MAT_CLOTH, cloth_amp=0.0008, segs=10)
    b.add_box((lw1[0] - 0.004, lw1[1] + 0.022, lw1[2] - 0.003), (0.012, 0.004, 0.013), COL_KNUCKLE, MAT_POLYMER, bevel=0.002, segments=1)
    b.add_box((lw1[0] - 0.004, lw1[1] + 0.025, lw1[2] - 0.003), (0.009, 0.0015, 0.010), COL_LENS, MAT_GLASS, bevel=0.0005, segments=1)
    _loft_arm(b, [
        (lw1, 0.030, 0.028),
        (((lw1[0] + l_end[0]) * 0.5, (lw1[1] + l_end[1]) * 0.5, (lw1[2] + l_end[2]) * 0.5), 0.038, 0.036),
        (l_end, 0.046, 0.044),
    ], COL_SLEEVE, MAT_CLOTH, cloth_amp=0.0014, cloth_freq=16.0, segs=10)


def build_m4_carbine():
    b = SnapMeshBuilder()

    # Upper receiver (chamfered monolithic profile)
    b.add_box((0.0, 0.014, 0.005), (0.022, 0.023, 0.118), COL_GUNMETAL, MAT_METAL, bevel=0.0045, segments=2)
    # Lower receiver & flared magwell
    b.add_box((0.0, -0.016, -0.006), (0.020, 0.019, 0.098), COL_DARKMET, MAT_METAL, bevel=0.0035, segments=2)
    b.add_box((0.0, -0.034, 0.044), (0.021, 0.016, 0.035), COL_DARKMET, MAT_METAL, bevel=0.003, segments=2)
    # Clean recessed ejection port + matte metallic bolt carrier + brass deflector + forward assist
    b.add_box((0.0215, 0.014, 0.028), (0.0025, 0.0085, 0.032), COL_STEEL, MAT_METAL, bevel=0.001, segments=1)
    b.add_box((0.024, 0.002, 0.028), (0.0022, 0.0055, 0.034), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1)
    b.add_box((0.0255, 0.015, -0.016), (0.0075, 0.0085, 0.0095), COL_GUNMETAL, MAT_METAL, bevel=0.002, segments=1)
    b.add_cyl((0.022, 0.007, -0.042), (0.033, 0.004, -0.070), 0.0065, 0.0080, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL)
    # Clean matte metallic charging handle T-latch
    b.add_box((0.0, 0.028, -0.115), (0.022, 0.0045, 0.008), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)
    b.add_box((-0.018, 0.028, -0.119), (0.006, 0.0045, 0.004), COL_STEEL, MAT_METAL, bevel=0.001, segments=1)

    # Delta ring + Quad-rail RIS Handguard (cylindrical core + matte polymer tan rail covers = MAT_POLYMER!)
    b.add_cyl((0.0, 0.011, 0.118), (0.0, 0.011, 0.144), 0.026, 0.024, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.011, 0.142), (0.0, 0.011, 0.345), 0.023, 0.023, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((-0.025, 0.011, 0.242), (0.0055, 0.011, 0.088), COL_TAN, MAT_POLYMER, bevel=0.002, segments=2)
    b.add_box(( 0.025, 0.011, 0.242), (0.0055, 0.011, 0.088), COL_TAN, MAT_POLYMER, bevel=0.002, segments=2)
    b.add_box(( 0.000,-0.014, 0.242), (0.011, 0.0055, 0.088), COL_TAN_DARK, MAT_POLYMER, bevel=0.002, segments=2)
    add_picatinny_rail(b, 0.0, 0.039, -0.105, 0.340, width=0.014, step=0.013, color=COL_GUNMETAL)

    # Free-floating barrel + gas block + A2 triangular front sight post + birdcage flash hider
    b.add_cyl((0.0, 0.011, 0.340), (0.0, 0.011, 0.515), 0.011, 0.0095, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_prism_strip([(0.012, 0.352), (0.012, 0.398), (0.068, 0.382), (0.068, 0.368)], 0.0065, COL_DARKMET, MAT_METAL, bevel=0.0012)
    b.add_box((-0.0085, 0.072, 0.375), (0.0022, 0.011, 0.006), COL_DARKMET, MAT_METAL, bevel=0.0005, segments=1)
    b.add_box(( 0.0085, 0.072, 0.375), (0.0022, 0.011, 0.006), COL_DARKMET, MAT_METAL, bevel=0.0005, segments=1)
    b.add_cyl((0.0, 0.064, 0.375), (0.0, 0.078, 0.375), 0.0018, 0.0014, segs=8, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.011, 0.512), (0.0, 0.011, 0.562), 0.0135, 0.0075, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)

    # Curved 3-segment STANAG 30-rd magazine
    b.add_box((0.0, -0.064, 0.044), (0.013, 0.026, 0.029), COL_TAN_DARK, MAT_METAL, bevel=0.0025, segments=2, rot_xyz=(0.06, 0.0, 0.0))
    b.add_box((0.0, -0.108, 0.052), (0.013, 0.026, 0.029), COL_TAN_DARK, MAT_METAL, bevel=0.0025, segments=2, rot_xyz=(0.18, 0.0, 0.0))
    b.add_box((0.0, -0.146, 0.064), (0.014, 0.014, 0.031), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1, rot_xyz=(0.24, 0.0, 0.0))

    # Ergonomic angled matte-polymer pistol grip + trigger guard + curved trigger
    b.add_box((0.0, -0.066, -0.076), (0.015, 0.046, 0.021), COL_POLY, MAT_POLYMER, bevel=0.005, segments=2, rot_xyz=(-0.32, 0.0, 0.0))
    b.add_box((0.0, -0.046, -0.024), (0.006, 0.003, 0.032), COL_DARKMET, MAT_METAL, bevel=0.001, segments=1)
    b.add_box((0.0, -0.031, -0.032), (0.003, 0.012, 0.004), COL_STEEL, MAT_STEEL, rot_xyz=(0.25, 0.0, 0.0))

    # Buffer tube + Collapsible SOPMOD Crane stock (matte polymer MAT_POLYMER = 16!)
    b.add_cyl((0.0, 0.010, -0.112), (0.0, 0.010, -0.295), 0.016, 0.016, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((0.0, 0.004, -0.235), (0.024, 0.024, 0.072), COL_TAN, MAT_POLYMER, bevel=0.006, segments=2)
    b.add_prism_strip([(0.026, -0.172), (-0.010, -0.172), (-0.065, -0.298), (0.026, -0.298)], 0.015, COL_POLY, MAT_POLYMER, bevel=0.004)
    b.add_box((0.0, -0.020, -0.304), (0.018, 0.046, 0.010), COL_DARKMET, MAT_POLYMER, bevel=0.003, segments=1)

    # --- SLEEK BEVELED EOTECH / AIMPOINT REFLEX OPTIC (exact optical center y=0.086, z=-0.015) ---
    # Low-profile machined rail mount + forward battery housing + side locking lever
    b.add_box((0.0, 0.050, -0.008), (0.019, 0.0075, 0.042), COL_DARKMET, MAT_METAL, bevel=0.0022, segments=2)
    b.add_box((0.0, 0.058,  0.024), (0.018, 0.011, 0.016), COL_POLY, MAT_POLYMER, bevel=0.003, segments=2) # Forward battery cap
    b.add_cyl((-0.022, 0.050, -0.018), (-0.029, 0.050, -0.018), 0.0055, 0.0055, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    # Sleek thin beveled protective aluminum hood (chamfered arch frame, not a blocky box!)
    b.add_box((-0.0205, 0.082, -0.015), (0.0032, 0.024, 0.026), COL_GUNMETAL, MAT_METAL, bevel=0.0014, segments=2)
    b.add_box(( 0.0205, 0.082, -0.015), (0.0032, 0.024, 0.026), COL_GUNMETAL, MAT_METAL, bevel=0.0014, segments=2)
    b.add_box(( 0.0000, 0.1055,-0.015), (0.0215, 0.0032,0.026), COL_GUNMETAL, MAT_METAL, bevel=0.0014, segments=2)
    b.add_box(( 0.0000, 0.059, -0.015), (0.020,  0.0030,0.026), COL_DARKMET,  MAT_METAL, bevel=0.0010, segments=1)
    # Open see-through inner bezel trim (ZERO opaque glass pane blocking the sight aperture!)
    b.add_box((-0.0178, 0.082, -0.015), (0.0014, 0.0205, 0.018), COL_DARKMET, MAT_POLYMER, bevel=0.0006, segments=1)
    b.add_box(( 0.0178, 0.082, -0.015), (0.0014, 0.0205, 0.018), COL_DARKMET, MAT_POLYMER, bevel=0.0006, segments=1)
    b.add_box(( 0.0000, 0.1022,-0.015), (0.0178, 0.0014, 0.018), COL_DARKMET, MAT_POLYMER, bevel=0.0005, segments=1)
    b.add_box(( 0.0000, 0.0622,-0.015), (0.0178, 0.0014, 0.018), COL_DARKMET, MAT_POLYMER, bevel=0.0005, segments=1)
    # Windage & elevation adjustment turret caps on right side
    b.add_cyl((0.021, 0.072, -0.012), (0.026, 0.072, -0.012), 0.0042, 0.0042, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
    # Crisp tiny central glowing red-dot reticle cleanly suspended in open frame at (0.0, 0.086, -0.015)
    b.add_sphere((0.0, 0.086, -0.015), 0.0014, (1.0, 0.14, 0.08), MAT_EMISSIVE, segs=10, rings=6)

    # Sculpted natural tactical gloved hands & sleeves
    add_tactical_hands(b, r_grip=(0.0, -0.068, -0.078), l_grip=(-0.004, -0.010, 0.215))

    return b.export(os.path.join(OUT_DIR, "m4_carbine.snapmesh"))


def build_interceptor_408():
    b = SnapMeshBuilder()

    # Iconic desert-tan angular monolithic sniper chassis & tubular forend (MAT_POLYMER = 16!)
    b.add_box((0.0, 0.006, 0.020), (0.026, 0.030, 0.175), COL_TAN, MAT_POLYMER, bevel=0.005, segments=2)
    b.add_box((0.0, -0.012, 0.035), (0.024, 0.018, 0.155), COL_TAN_DARK, MAT_POLYMER, bevel=0.004, segments=2)
    b.add_cyl((0.0, 0.014, 0.190), (0.0, 0.014, 0.340), 0.024, 0.020, segs=14, color=COL_TAN, mat_id=MAT_POLYMER)
    add_picatinny_rail(b, 0.0, 0.039, -0.130, 0.220, width=0.015, step=0.014, color=COL_DARKMET)

    # Ejection port + Cylindrical Stainless Bolt + Swept Bolt Handle + Tactical Knob
    b.add_cyl((0.0, 0.018, -0.095), (0.0, 0.018, 0.045), 0.013, 0.013, segs=14, color=COL_STEEL, mat_id=MAT_STEEL)
    b.add_cyl((0.018, 0.016, -0.072), (0.056, 0.006, -0.084), 0.0055, 0.005, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_sphere((0.062, 0.003, -0.086), 0.011, COL_DARKMET, MAT_METAL, segs=12, rings=8)

    # Heavy Free-Floating Fluted Barrel + Oversized Slotted Muzzle Brake
    b.add_cyl((0.0, 0.016, 0.320), (0.0, 0.016, 0.680), 0.016, 0.0135, segs=20, color=COL_DARKMET, mat_id=MAT_METAL)
    for fi in range(6):
        ang = fi * math.pi / 3.0
        fx, fy = math.cos(ang) * 0.0145, 0.016 + math.sin(ang) * 0.0145
        b.add_cyl((fx, fy, 0.350), (fx * 0.88, 0.016 + math.sin(ang) * 0.0128, 0.640), 0.0024, 0.0020, segs=6, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_box((0.0, 0.016, 0.718), (0.022, 0.017, 0.044), COL_DARKMET, MAT_METAL, bevel=0.0035, segments=2)
    b.add_tube((0.0, 0.016, 0.752), (0.0, 0.016, 0.768), 0.013, 0.008, segs=14, color=COL_DARKMET, mat_id=MAT_METAL)

    # Detachable heavy .408 box magazine + matte polymer tactical pistol grip
    b.add_box((0.0, -0.056, 0.048), (0.017, 0.044, 0.044), COL_DARKMET, MAT_METAL, bevel=0.003, segments=2)
    b.add_box((0.0, -0.068, -0.092), (0.016, 0.046, 0.022), COL_POLY, MAT_POLYMER, bevel=0.005, segments=2, rot_xyz=(-0.30, 0.0, 0.0))
    b.add_box((0.0, -0.046, -0.042), (0.006, 0.003, 0.036), COL_DARKMET, MAT_METAL, bevel=0.001, segments=1)

    # Sliding skeletonized stock rails + matte polymer cheek rest + buttpad
    b.add_cyl((-0.018, 0.014, -0.150), (-0.018, 0.014, -0.340), 0.0065, 0.0065, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_cyl(( 0.018, 0.014, -0.150), ( 0.018, 0.014, -0.340), 0.0065, 0.0065, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_box((0.0, 0.032, -0.245), (0.022, 0.012, 0.055), COL_POLY, MAT_POLYMER, bevel=0.004, segments=2)
    b.add_box((0.0, -0.012, -0.345), (0.022, 0.054, 0.014), COL_DARKMET, MAT_POLYMER, bevel=0.004, segments=2)

    # Folded dual tubular bipod legs tucked along the forend
    for side in (-1.0, 1.0):
        b.add_cyl((side * 0.028, -0.018, 0.210), (side * 0.028, -0.020, 0.445), 0.0065, 0.006, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
        b.add_cyl((side * 0.028, -0.020, 0.440), (side * 0.028, -0.020, 0.462), 0.010, 0.009, segs=10, color=COL_POLY, mat_id=MAT_POLYMER)

    # --- HIGH-MAGNIFICATION VARIABLE SNIPER SCOPE (optical axis y=0.084) ---
    for zr in (-0.025, 0.095):
        b.add_box((0.0, 0.056, zr), (0.017, 0.016, 0.012), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1)
        b.add_tube((0.0, 0.084, zr - 0.011), (0.0, 0.084, zr + 0.011), 0.021, 0.0155, segs=18, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.084, -0.095), (0.0, 0.084, 0.165), 0.016, 0.016, segs=22, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.084, -0.155), (0.0, 0.084, -0.092), 0.023, 0.018, segs=22, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.084, -0.092), (0.0, 0.084, -0.072), 0.022, 0.017, segs=20, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.084, 0.160), (0.0, 0.084, 0.215), 0.016, 0.028, segs=22, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.084, 0.212), (0.0, 0.084, 0.278), 0.0285, 0.0245, segs=22, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.098, 0.035), (0.0, 0.118, 0.035), 0.0105, 0.0105, segs=14, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.014, 0.084, 0.035), (0.034, 0.084, 0.035), 0.0095, 0.0095, segs=14, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((-0.014, 0.084, 0.035), (-0.032, 0.084, 0.035), 0.009, 0.009, segs=14, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.084, -0.140), (0.0, 0.084, -0.136), 0.0175, 0.0175, segs=18, color=COL_LENS, mat_id=MAT_GLASS)

    add_tactical_hands(b, r_grip=(0.0, -0.068, -0.092), l_grip=(-0.004, -0.016, 0.235))
    return b.export(os.path.join(OUT_DIR, "interceptor_408.snapmesh"))


def build_ump45_smg():
    b = SnapMeshBuilder()

    # Angular matte-polymer monolithic upper receiver + ventilated forend (MAT_POLYMER = 16, zero cloth weave!)
    b.add_box((0.0, 0.014, 0.010), (0.023, 0.028, 0.160), COL_POLY, MAT_POLYMER, bevel=0.0045, segments=2)
    b.add_box((0.0, -0.018, -0.028), (0.020, 0.016, 0.095), COL_DARKMET, MAT_POLYMER, bevel=0.0035, segments=2)
    # Cooling slots along forend sides
    for zi in range(4):
        zpos = 0.080 + zi * 0.022
        b.add_box((-0.0235, 0.018, zpos), (0.002, 0.008, 0.006), COL_DARKMET, MAT_METAL)
        b.add_box(( 0.0235, 0.018, zpos), (0.002, 0.008, 0.006), COL_DARKMET, MAT_METAL)
    # Ejection port + matte brushed steel bolt + left folding charging handle
    b.add_box((0.0225, 0.016, 0.015), (0.0025, 0.009, 0.026), COL_STEEL, MAT_STEEL, bevel=0.001, segments=1)
    b.add_cyl((-0.022, 0.026, 0.125), (-0.044, 0.026, 0.118), 0.005, 0.0055, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)

    # Heavy shrouded .45 ACP cylindrical barrel + muzzle flange
    b.add_cyl((0.0, 0.004, 0.162), (0.0, 0.004, 0.258), 0.0125, 0.012, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.004, 0.246), (0.0, 0.004, 0.268), 0.0145, 0.008, segs=16, color=COL_GUNMETAL, mat_id=MAT_METAL)

    # Iconic long straight vertical .45 ACP polymer magazine + ergonomic grip + trigger guard
    b.add_box((0.0, -0.096, 0.046), (0.014, 0.088, 0.019), COL_POLY, MAT_POLYMER, bevel=0.003, segments=2)
    b.add_box((0.0, -0.184, 0.046), (0.016, 0.008, 0.022), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1)
    b.add_box((0.0, -0.068, -0.072), (0.016, 0.046, 0.021), COL_POLY, MAT_POLYMER, bevel=0.005, segments=2, rot_xyz=(-0.28, 0.0, 0.0))
    b.add_box((0.0, -0.048, -0.020), (0.006, 0.003, 0.032), COL_POLY, MAT_POLYMER, bevel=0.001, segments=1)

    # Side-folding skeletal matte polymer stock (MAT_POLYMER = 16!)
    b.add_box((0.0, 0.022, -0.228), (0.010, 0.008, 0.082), COL_POLY, MAT_POLYMER, bevel=0.002, segments=1)
    b.add_box((0.0, -0.022, -0.228), (0.010, 0.008, 0.082), COL_POLY, MAT_POLYMER, bevel=0.002, segments=1, rot_xyz=(0.14, 0.0, 0.0))
    b.add_box((0.0, -0.008, -0.312), (0.016, 0.048, 0.012), COL_DARKMET, MAT_POLYMER, bevel=0.003, segments=2)

    # Top Picatinny rail + Low-Profile Tactical Reflex Optic mounted flush (centered at y=0.070!)
    # (Replaces the old glowing green lollipop orb on a thin stalk!)
    add_picatinny_rail(b, 0.0, 0.044, -0.125, 0.140, width=0.014, step=0.013, color=COL_DARKMET)
    # Flush reflex rail clamp base (y=0.049..0.056)
    b.add_box((0.0, 0.052, -0.018), (0.017, 0.0055, 0.030), COL_DARKMET, MAT_METAL, bevel=0.0018, segments=2)
    b.add_cyl((-0.018, 0.052, -0.022), (-0.023, 0.052, -0.022), 0.0040, 0.0040, segs=8, color=COL_STEEL, mat_id=MAT_METAL)
    # Sleek beveled open-aperture micro-reflex hood (x in [-0.017, +0.017], y in [0.056, 0.084], center y=0.070)
    b.add_box((-0.0168, 0.070, -0.018), (0.0026, 0.0145, 0.019), COL_GUNMETAL, MAT_POLYMER, bevel=0.0012, segments=2)
    b.add_box(( 0.0168, 0.070, -0.018), (0.0026, 0.0145, 0.019), COL_GUNMETAL, MAT_POLYMER, bevel=0.0012, segments=2)
    b.add_box(( 0.0000, 0.084, -0.018), (0.0176, 0.0026, 0.019), COL_GUNMETAL, MAT_POLYMER, bevel=0.0012, segments=2)
    # Completely open see-through sight window (ZERO opaque glass pane!) + crisp emerald central dot at (0.0, 0.070, -0.018)
    b.add_sphere((0.0, 0.070, -0.018), 0.0013, (0.18, 1.0, 0.44), MAT_EMISSIVE, segs=10, rings=6)
    # Low-profile folded backup iron sights fore and aft (sleek, unobstructed sight picture)
    b.add_box((0.0, 0.050, -0.118), (0.013, 0.005, 0.012), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)
    b.add_box((0.0, 0.050,  0.132), (0.011, 0.005, 0.010), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)

    add_tactical_hands(b, r_grip=(0.0, -0.068, -0.074), l_grip=(-0.004, -0.006, 0.118), left_arm_off=(-0.12, -0.16, -0.06))
    return b.export(os.path.join(OUT_DIR, "ump45_smg.snapmesh"))


def build_deagle_sidearm():
    """
    Iconic MW2 Desert Eagle .50 AE secondary sidearm viewmodel.
    Oriented +Z forward, sightline dead-center at y=0.070 (matches SnapScene.jl sight_y=0.070).
    Features sculpted angular brushed-chrome/gunmetal slide, vented triangular barrel rib,
    matte micro-stippled wraparound polymer grip (MAT_POLYMER=16), beaver-tail, external hammer,
    3-dot green tritium combat iron sights, and two-handed tactical pistol grip.
    """
    b = SnapMeshBuilder()

    # 1. HEAVY ANGULAR BRUSHED STAINLESS/CHROME SLIDE (rear reciprocating block + angled cuts)
    # Rear slide housing (z in [-0.088, +0.025], y in [0.020, 0.060])
    b.add_box((0.0, 0.040, -0.032), (0.0185, 0.020, 0.058), COL_CHROME, MAT_STEEL, bevel=0.0032, segments=2)
    # Forward slide side rails flanking the iconic fixed barrel (z in [0.024, 0.112])
    b.add_box((-0.015, 0.034, 0.068), (0.0045, 0.014, 0.046), COL_CHROME, MAT_STEEL, bevel=0.0018, segments=1)
    b.add_box(( 0.015, 0.034, 0.068), (0.0045, 0.014, 0.046), COL_CHROME, MAT_STEEL, bevel=0.0018, segments=1)
    # Dramatic open top/right ejection port recess + dark steel breech block
    b.add_box((0.002, 0.042, 0.046), (0.012, 0.012, 0.024), COL_DARKMET, MAT_METAL, bevel=0.0015, segments=1)
    # Rear angled cocking serrations (7 crisp machined grooves on both sides of slide)
    for si in range(7):
        zs = -0.078 + si * 0.0068
        b.add_box((-0.0188, 0.040, zs), (0.0014, 0.0155, 0.0020), COL_GUNMETAL, MAT_METAL, rot_xyz=(0.14, 0.0, 0.0))
        b.add_box(( 0.0188, 0.040, zs), (0.0014, 0.0155, 0.0020), COL_GUNMETAL, MAT_METAL, rot_xyz=(0.14, 0.0, 0.0))
    # Ambidextrous wing thumb safety levers at rear of slide
    for side in (-1.0, 1.0):
        b.add_box((side * 0.0215, 0.034, -0.068), (0.0040, 0.0055, 0.013), COL_DARKMET, MAT_METAL, bevel=0.0012, segments=1)

    # 2. ICONIC FIXED TRIANGULAR BARREL & VENTED TOP RIB (z in [0.042, 0.218])
    # Sculpted chamfered barrel shroud (wide at base, sleek flat top rib!)
    b.add_box((0.0, 0.037, 0.130), (0.0155, 0.016, 0.088), COL_CHROME, MAT_STEEL, bevel=0.0038, segments=2)
    b.add_box((0.0, 0.054, 0.128), (0.0105, 0.006, 0.086), COL_CHROME, MAT_STEEL, bevel=0.0022, segments=2)
    # 2 machined dovetail vent slots along top barrel rib
    for zv in (0.105, 0.158):
        b.add_box((0.0, 0.0595, zv), (0.0110, 0.0022, 0.008), COL_DARKMET, MAT_METAL, bevel=0.0005, segments=1)
    # Massive .50 AE hollow polygonal muzzle crown (inner bore ~12.7mm!)
    b.add_tube((0.0, 0.039, 0.205), (0.0, 0.039, 0.224), 0.0118, 0.0064, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)
    # Lower gas-system front recoil plug under barrel
    b.add_cyl((0.0, 0.019, 0.195), (0.0, 0.019, 0.219), 0.0072, 0.0068, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL)

    # 3. SCULPTED LOWER FRAME, DUST COVER, TRIGGER GUARD, BEAVER-TAIL & EXTERNAL HAMMER
    # Full-length heavy lower receiver & under-barrel dust cover
    b.add_box((0.0, 0.014, 0.068), (0.0162, 0.011, 0.144), COL_GUNMETAL, MAT_METAL, bevel=0.0028, segments=2)
    # Sculpted rear beaver-tail tang extending cleanly over hand web
    b.add_prism_strip(
        [(0.022, -0.072), (0.022, -0.104), (0.011, -0.098), (0.008, -0.068)],
        0.013, COL_GUNMETAL, MAT_METAL, bevel=0.0022,
    )
    # Skeletonized external spur hammer tucked cleanly under slide rear
    b.add_prism_strip(
        [(0.025, -0.084), (0.044, -0.098), (0.036, -0.106), (0.018, -0.092)],
        0.0042, COL_DARKMET, MAT_METAL, bevel=0.0012,
    )
    # Angular squared combat trigger guard (bottom bar + angled front finger-rest + curved trigger)
    b.add_box((0.0, -0.025, 0.016), (0.0065, 0.0032, 0.032), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1)
    b.add_box((0.0, -0.006, 0.046), (0.0065, 0.021, 0.0038), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1, rot_xyz=(-0.16, 0.0, 0.0))
    b.add_box((0.0, -0.005, 0.012), (0.0032, 0.014, 0.0036), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1, rot_xyz=(0.28, 0.0, 0.0))
    # Slide-stop lever & takedown latch on left frame
    b.add_box((-0.0175, 0.019, 0.010), (0.0022, 0.0040, 0.024), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1)

    # 4. MATTE MICRO-STIPPLED WRAPAROUND POLYMER GRIP (MAT_POLYMER = 16!) + MAG FLOORPLATE
    # Structural metal grip frame core
    b.add_box((0.0, -0.056, -0.042), (0.0155, 0.056, 0.026), COL_GUNMETAL, MAT_METAL, bevel=0.0035, segments=2, rot_xyz=(-0.26, 0.0, 0.0))
    # Ergonomic matte black wraparound rubberized polymer grip panels (MAT_POLYMER!)
    b.add_box((0.0, -0.058, -0.045), (0.0188, 0.050, 0.025), COL_POLY, MAT_POLYMER, bevel=0.0055, segments=2, rot_xyz=(-0.26, 0.0, 0.0))
    # Brushed steel heavy .50 AE magazine baseplate
    b.add_box((0.0, -0.114, -0.057), (0.0175, 0.0085, 0.030), COL_CHROME, MAT_STEEL, bevel=0.0022, segments=1, rot_xyz=(-0.26, 0.0, 0.0))

    # 5. CRISP 3-DOT GREEN TRITIUM COMBAT IRON SIGHTS (exact sightline y = 0.070!)
    # Rear Novak-style low-profile sight dovetail base + twin rear blades + 2 tiny emerald tritium dots
    b.add_box((0.0, 0.062, -0.072), (0.0145, 0.0040, 0.0085), COL_DARKMET, MAT_METAL, bevel=0.0010, segments=1)
    b.add_box((-0.0085, 0.0695, -0.072), (0.0048, 0.0058, 0.0075), COL_DARKMET, MAT_METAL, bevel=0.0010, segments=1)
    b.add_box(( 0.0085, 0.0695, -0.072), (0.0048, 0.0058, 0.0075), COL_DARKMET, MAT_METAL, bevel=0.0010, segments=1)
    b.add_sphere((-0.0068, 0.070, -0.0762), 0.0011, (0.16, 1.0, 0.36), MAT_EMISSIVE, segs=8, rings=6)
    b.add_sphere(( 0.0068, 0.070, -0.0762), 0.0011, (0.16, 1.0, 0.36), MAT_EMISSIVE, segs=8, rings=6)
    # Ramped matte-black front sight blade + 1 crisp emerald tritium dot at (0.0, 0.070, 0.196)
    b.add_prism_strip(
        [(0.058, 0.194), (0.058, 0.214), (0.073, 0.200), (0.073, 0.194)],
        0.0024, COL_DARKMET, MAT_METAL, bevel=0.0006,
    )
    b.add_sphere((0.0, 0.070, 0.1932), 0.0012, (0.18, 1.0, 0.38), MAT_EMISSIVE, segs=8, rings=6)

    # 6. TWO-HANDED TACTICAL PISTOL GRIP
    add_pistol_two_hand_grip(b, grip_center=(0.0, -0.058, -0.042))

    return b.export(os.path.join(OUT_DIR, "deagle_sidearm.snapmesh"))


if __name__ == "__main__":
    build_m4_carbine()
    build_interceptor_408()
    build_ump45_smg()
    build_deagle_sidearm()
    print("[SnapMesh] All 4 clean-room weapon viewmodels built successfully!")

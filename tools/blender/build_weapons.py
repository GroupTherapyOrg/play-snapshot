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
from mathutils import Vector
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
COL_CHROME   = (0.48, 0.50, 0.53)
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


def _add_contoured_wrist_watch(b, p_prev, p_curr, p_next, wrist_rx=0.029, wrist_rz=0.027):
    """Sculpt a sleek tactical watch strap and circular bezel contoured tightly along the forearm cylinder normal."""
    p0 = Vector(p_prev)
    p1 = Vector(p_curr)
    p2 = Vector(p_next)
    tang = (p2 - p0).normalized()
    # Upward-outward normal facing the player camera on the left wrist
    up_ref = Vector((-0.32, 0.92, 0.22)).normalized()
    side = tang.cross(up_ref).normalized()
    norm = side.cross(tang).normalized()

    # 1. Tightly hugging matte-polymer watch strap ring wrapped cleanly around the forearm tangent
    strap_r = max(wrist_rx, wrist_rz) + 0.0022
    s_a = p1 - tang * 0.0085
    s_b = p1 + tang * 0.0085
    b.add_tube(tuple(s_a), tuple(s_b), strap_r, max(0.012, strap_r - 0.0045), segs=16, color=COL_KNUCKLE, mat_id=MAT_POLYMER)

    # 2. Low-profile circular tactical watch bezel & recessed smoked dial flush against the strap surface
    bezel_base = p1 + norm * (strap_r - 0.0020)
    bezel_top  = p1 + norm * (strap_r + 0.0036)
    dial_base  = p1 + norm * (strap_r + 0.0028)
    dial_top   = p1 + norm * (strap_r + 0.0042)
    b.add_cyl(tuple(bezel_base), tuple(bezel_top), 0.0132, 0.0120, segs=16, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl(tuple(dial_base), tuple(dial_top), 0.0098, 0.0098, segs=16, color=COL_LENS, mat_id=MAT_GLASS)
    # Tiny side crown knob flush on bezel edge
    cr_a = p1 + norm * (strap_r + 0.0010) + tang * 0.0115
    cr_b = p1 + norm * (strap_r + 0.0010) + tang * 0.0148
    b.add_cyl(tuple(cr_a), tuple(cr_b), 0.0022, 0.0020, segs=8, color=COL_STEEL, mat_id=MAT_METAL)


def add_tactical_hands(
    b,
    r_grip=(0.0, -0.072, -0.085),
    l_grip=(-0.012, -0.025, 0.185),
    right_arm_off=(0.06, -0.19, -0.26),
    left_arm_off=(-0.125, -0.165, -0.01),
):
    """Natural sculpted tactical gloved hands with fuller jointed fingers and seamless sleeves."""
    rx, ry, rz = r_grip
    lx, ly, lz = l_grip

    # --- RIGHT HAND (ergonomic fuller gloved grip + jointed fingers + trigger finger) ---
    b.add_subsurf_box((rx + 0.016, ry + 0.005, rz - 0.004), (0.016, 0.033, 0.028), COL_GLOVE, MAT_CLOTH, levels=1, crease_amp=0.0008)
    b.add_subsurf_box((rx + 0.026, ry + 0.012, rz + 0.009), (0.007, 0.022, 0.014), COL_KNUCKLE, MAT_POLYMER, levels=1)
    # 3 fuller jointed gloved fingers wrapping cleanly around frontstrap
    for fi in range(3):
        fy = ry + 0.011 - fi * 0.0155
        p_kn = (rx + 0.021, fy, rz + 0.016)
        p_md = (rx + 0.006, fy - 0.002, rz + 0.024)
        p_tp = (rx - 0.018, fy - 0.001, rz + 0.015)
        b.add_cyl(p_kn, p_md, 0.0080, 0.0074, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH)
        b.add_cyl(p_md, p_tp, 0.0072, 0.0064, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH)
        b.add_sphere(p_md, 0.0074, COL_KNUCKLE, MAT_POLYMER, segs=8, rings=6)
    # Jointed trigger finger + contoured thumb with knuckle pad
    b.add_cyl((rx + 0.022, ry + 0.026, rz + 0.006), (rx + 0.021, ry + 0.028, rz + 0.028), 0.0074, 0.0068, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl((rx + 0.021, ry + 0.028, rz + 0.028), (rx + 0.013, ry + 0.027, rz + 0.048), 0.0066, 0.0056, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl((rx - 0.014, ry + 0.025, rz - 0.008), (rx - 0.024, ry + 0.032, rz + 0.008), 0.0086, 0.0076, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl((rx - 0.024, ry + 0.032, rz + 0.008), (rx - 0.022, ry + 0.034, rz + 0.024), 0.0074, 0.0064, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)

    # Continuous seamless wrist -> glove cuff -> forearm sleeve
    rw0 = (rx + 0.016, ry - 0.004, rz - 0.016)
    rw1 = (rx + 0.024, ry - 0.028, rz - 0.040)
    rw2 = (rx + 0.030, ry - 0.044, rz - 0.062)
    _loft_arm(b, [(rw0, 0.026, 0.023), (rw1, 0.029, 0.026), (rw2, 0.032, 0.029)], COL_GLOVE, MAT_CLOTH, cloth_amp=0.0008, segs=12)
    _loft_arm(b, [
        (rw1, 0.031, 0.029),
        (rw2, 0.034, 0.032),
        (((rw2[0] + right_arm_off[0]) * 0.5, (rw2[1] + right_arm_off[1]) * 0.5, (rw2[2] + right_arm_off[2]) * 0.5), 0.040, 0.038),
        (right_arm_off, 0.046, 0.044),
    ], COL_SLEEVE, MAT_CLOTH, cloth_amp=0.0014, cloth_freq=16.0, segs=12)

    # --- LEFT SUPPORT HAND (fuller contoured gloved grip cradling handguard / forend) ---
    b.add_subsurf_box((lx - 0.011, ly - 0.014, lz), (0.026, 0.016, 0.036), COL_GLOVE, MAT_CLOTH, levels=1, crease_amp=0.0008)
    b.add_subsurf_box((lx - 0.027, ly - 0.008, lz + 0.004), (0.007, 0.012, 0.024), COL_KNUCKLE, MAT_POLYMER, levels=1)
    for fi in range(4):
        fz = lz - 0.022 + fi * 0.0148
        p_b = (lx + 0.012, ly - 0.016, fz)
        p_m = (lx + 0.023, ly - 0.006, fz)
        p_t = (lx + 0.024, ly + 0.010, fz)
        b.add_cyl(p_b, p_m, 0.0076, 0.0070, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH)
        b.add_cyl(p_m, p_t, 0.0068, 0.0060, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH)
        b.add_sphere(p_m, 0.0070, COL_KNUCKLE, MAT_POLYMER, segs=8, rings=6)
    # Fuller left thumb indexed along left side of handguard
    b.add_cyl((lx - 0.024, ly + 0.002, lz - 0.012), (lx - 0.025, ly + 0.014, lz + 0.008), 0.0088, 0.0078, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl((lx - 0.025, ly + 0.014, lz + 0.008), (lx - 0.023, ly + 0.020, lz + 0.030), 0.0076, 0.0066, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)

    lw0 = (lx - 0.018, ly - 0.015, lz - 0.018)
    lw1 = (lx - 0.034, ly - 0.036, lz - 0.044)
    lw2 = (lx - 0.048, ly - 0.052, lz - 0.064)
    _loft_arm(b, [(lw0, 0.026, 0.024), (lw1, 0.030, 0.028), (lw2, 0.033, 0.031)], COL_GLOVE, MAT_CLOTH, cloth_amp=0.0008, segs=12)
    # Sleek wrist watch strap & circular bezel contoured strictly along forearm tangent/normal (ZERO floating slab!)
    _add_contoured_wrist_watch(b, lw0, lw1, lw2, wrist_rx=0.030, wrist_rz=0.028)
    _loft_arm(b, [
        (lw1, 0.031, 0.029),
        (lw2, 0.035, 0.033),
        (((lw2[0] + left_arm_off[0]) * 0.5, (lw2[1] + left_arm_off[1]) * 0.5, (lw2[2] + left_arm_off[2]) * 0.5), 0.042, 0.040),
        (left_arm_off, 0.048, 0.046),
    ], COL_SLEEVE, MAT_CLOTH, cloth_amp=0.0014, cloth_freq=16.0, segs=12)


def add_pistol_two_hand_grip(b, grip_center=(0.0, -0.058, -0.042)):
    """Two-handed modern tactical Weaver/isosceles pistol grip with fuller contoured gloved fingers."""
    gx, gy, gz = grip_center

    # Right firing hand hugging rear & right side of polymer grip cleanly
    b.add_subsurf_box((gx + 0.016, gy + 0.007, gz - 0.005), (0.0135, 0.034, 0.028), COL_GLOVE, MAT_CLOTH, levels=1, crease_amp=0.0008)
    b.add_subsurf_box((gx + 0.024, gy + 0.014, gz + 0.007), (0.0058, 0.021, 0.014), COL_KNUCKLE, MAT_POLYMER, levels=1)
    # 3 fuller jointed right fingers wrapped around front strap
    for fi in range(3):
        fy = gy + 0.009 - fi * 0.015
        p_kn = (gx + 0.019, fy, gz + 0.018)
        p_md = (gx + 0.003, fy - 0.001, gz + 0.025)
        p_tp = (gx - 0.015, fy, gz + 0.019)
        b.add_cyl(p_kn, p_md, 0.0076, 0.0070, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH)
        b.add_cyl(p_md, p_tp, 0.0068, 0.0062, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH)
    # Right jointed trigger finger reaching cleanly inside trigger guard
    b.add_cyl((gx + 0.021, gy + 0.026, gz + 0.007), (gx + 0.018, gy + 0.028, gz + 0.028), 0.0070, 0.0064, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl((gx + 0.018, gy + 0.028, gz + 0.028), (gx + 0.010, gy + 0.028, gz + 0.049), 0.0062, 0.0054, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    # Right thumb resting high along left-rear tang
    b.add_cyl((gx - 0.015, gy + 0.030, gz - 0.012), (gx - 0.023, gy + 0.037, gz + 0.006), 0.0080, 0.0072, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl((gx - 0.023, gy + 0.037, gz + 0.006), (gx - 0.022, gy + 0.039, gz + 0.022), 0.0070, 0.0060, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)

    # Left support hand cupping snugly over polymer grip & right fingers with thumbs-forward grip
    b.add_subsurf_box((gx - 0.018, gy + 0.002, gz + 0.003), (0.0135, 0.034, 0.030), COL_GLOVE, MAT_CLOTH, levels=1, crease_amp=0.0008)
    b.add_subsurf_box((gx - 0.026, gy + 0.007, gz + 0.015), (0.0058, 0.021, 0.014), COL_KNUCKLE, MAT_POLYMER, levels=1)
    # 4 fuller jointed left support fingers wrapping smoothly around outside of right fingers
    for fi in range(4):
        fy = gy + 0.011 - fi * 0.0145
        p_kn = (gx - 0.020, fy, gz + 0.026)
        p_md = (gx - 0.001, fy - 0.001, gz + 0.033)
        p_tp = (gx + 0.017, fy, gz + 0.027)
        b.add_cyl(p_kn, p_md, 0.0075, 0.0069, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH)
        b.add_cyl(p_md, p_tp, 0.0068, 0.0060, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH)
        b.add_sphere(p_md, 0.0068, COL_KNUCKLE, MAT_POLYMER, segs=6, rings=4)
    # Left support thumb indexed forward along left frame dust cover
    b.add_cyl((gx - 0.023, gy + 0.025, gz + 0.009), (gx - 0.022, gy + 0.034, gz + 0.034), 0.0080, 0.0070, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl((gx - 0.022, gy + 0.034, gz + 0.034), (gx - 0.020, gy + 0.038, gz + 0.058), 0.0068, 0.0058, segs=10, color=COL_GLOVE, mat_id=MAT_CLOTH)

    # Natural converging dual forearms tapering smoothly back toward player shoulders
    rw0 = (gx + 0.022, gy - 0.006, gz - 0.022)
    rw1 = (gx + 0.044, gy - 0.032, gz - 0.064)
    r_end = (0.145, -0.175, -0.265)
    _loft_arm(b, [(rw0, 0.025, 0.023), (rw1, 0.029, 0.027)], COL_GLOVE, MAT_CLOTH, cloth_amp=0.0008, segs=12)
    _loft_arm(b, [
        (rw1, 0.030, 0.028),
        (((rw1[0] + r_end[0]) * 0.5, (rw1[1] + r_end[1]) * 0.5, (rw1[2] + r_end[2]) * 0.5), 0.038, 0.036),
        (r_end, 0.046, 0.044),
    ], COL_SLEEVE, MAT_CLOTH, cloth_amp=0.0014, cloth_freq=16.0, segs=12)

    lw0 = (gx - 0.024, gy - 0.010, gz - 0.016)
    lw1 = (gx - 0.048, gy - 0.036, gz - 0.058)
    l_end = (-0.150, -0.175, -0.255)
    _loft_arm(b, [(lw0, 0.025, 0.023), (lw1, 0.029, 0.027)], COL_GLOVE, MAT_CLOTH, cloth_amp=0.0008, segs=12)
    # Tightly contoured wrist watch strap & bezel seated cleanly at glove-to-sleeve wrist cuff (ZERO floating slab!)
    lw_watch = (lw0[0] * 0.25 + lw1[0] * 0.75, lw0[1] * 0.25 + lw1[1] * 0.75, lw0[2] * 0.25 + lw1[2] * 0.75)
    _add_contoured_wrist_watch(b, lw0, lw_watch, l_end, wrist_rx=0.0285, wrist_rz=0.0265)
    _loft_arm(b, [
        (lw1, 0.030, 0.028),
        (((lw1[0] + l_end[0]) * 0.5, (lw1[1] + l_end[1]) * 0.5, (lw1[2] + l_end[2]) * 0.5), 0.038, 0.036),
        (l_end, 0.046, 0.044),
    ], COL_SLEEVE, MAT_CLOTH, cloth_amp=0.0014, cloth_freq=16.0, segs=12)


def build_m4_carbine():
    b = SnapMeshBuilder()

    # Upper receiver (chamfered monolithic profile with upper rail deck shoulder)
    b.add_box((0.0, 0.014, 0.005), (0.022, 0.023, 0.118), COL_GUNMETAL, MAT_METAL, bevel=0.0048, segments=2)
    # Lower receiver & flared magwell + recessed side magwell lightening cut
    b.add_box((0.0, -0.016, -0.006), (0.020, 0.019, 0.098), COL_DARKMET, MAT_METAL, bevel=0.0038, segments=2)
    b.add_box((0.0, -0.034, 0.044), (0.0215, 0.016, 0.035), COL_DARKMET, MAT_METAL, bevel=0.0032, segments=2)
    b.add_box((0.0, -0.048, 0.044), (0.0228, 0.0032, 0.037), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1)
    # Crisp receiver pins (front pivot + rear takedown + trigger/hammer pins on both sides)
    for zp in (-0.088, 0.084):
        b.add_cyl((-0.0215, -0.006, zp), (0.0215, -0.006, zp), 0.0038, 0.0038, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    for zp in (-0.024, -0.046):
        b.add_cyl((-0.0212, -0.022, zp), (0.0212, -0.022, zp), 0.0022, 0.0022, segs=8, color=COL_STEEL, mat_id=MAT_METAL)
    # Ambidextrous fire selector switch, left bolt catch paddle, right magazine release button
    b.add_cyl((-0.022, -0.016, -0.072), (0.022, -0.016, -0.072), 0.0046, 0.0046, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((-0.0235, -0.016, -0.062), (0.0026, 0.0032, 0.011), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
    b.add_box((-0.0220, -0.006,  0.024), (0.0026, 0.0110, 0.0075), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
    b.add_box(( 0.0220, -0.016,  0.026), (0.0028, 0.0055, 0.0085), COL_STEEL, MAT_METAL, bevel=0.0008, segments=1)

    # Recessed ejection port cavity + machined bolt carrier group + hinged open dust cover + brass deflector + teardrop forward assist
    b.add_box((0.0205, 0.014, 0.028), (0.0022, 0.0095, 0.034), (0.04, 0.04, 0.05), MAT_METAL, bevel=0.0006, segments=1)
    b.add_box((0.0216, 0.014, 0.028), (0.0018, 0.0072, 0.029), COL_STEEL, MAT_STEEL, bevel=0.0008, segments=1)
    # Hinged open dust cover plate + spring rod + detent nub
    b.add_box((0.0245, 0.000, 0.028), (0.0024, 0.0062, 0.035), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1, rot_xyz=(0.0, 0.0, -0.22))
    b.add_cyl((0.0232, 0.0055, -0.008), (0.0232, 0.0055, 0.064), 0.0016, 0.0016, segs=6, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_box((0.0268, -0.001, 0.028), (0.0020, 0.0025, 0.0040), COL_STEEL, MAT_METAL)
    # Angular shell brass deflector + teardrop forward assist housing & plunger
    b.add_box((0.0255, 0.015, -0.016), (0.0075, 0.0085, 0.0095), COL_GUNMETAL, MAT_METAL, bevel=0.0022, segments=1)
    b.add_cyl((0.021, 0.007, -0.036), (0.031, 0.004, -0.066), 0.0068, 0.0076, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.031, 0.004, -0.064), (0.036, 0.003, -0.078), 0.0086, 0.0092, segs=12, color=COL_DARKMET, mat_id=MAT_METAL)
    # Clean matte metallic charging handle T-latch
    b.add_box((0.0, 0.028, -0.115), (0.022, 0.0045, 0.008), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)
    b.add_box((-0.018, 0.028, -0.119), (0.006, 0.0045, 0.004), COL_STEEL, MAT_METAL, bevel=0.001, segments=1)

    # Delta ring + Quad-rail RIS Handguard with GROOVED / VENTED tan rail covers (NOT a flat plank!)
    b.add_cyl((0.0, 0.011, 0.118), (0.0, 0.011, 0.144), 0.026, 0.024, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    # Inner dark perforated barrel shroud tube + visible stainless gas tube above barrel
    b.add_cyl((0.0, 0.011, 0.142), (0.0, 0.011, 0.345), 0.0195, 0.0195, segs=16, color=(0.06, 0.065, 0.07), mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.026, 0.142), (0.0, 0.026, 0.352), 0.0030, 0.0030, segs=8, color=COL_STEEL, mat_id=MAT_STEEL)
    # Exposed dark aluminum quad-rail side & bottom bars + cooling vent ribs
    for sx in (-1.0, 1.0):
        b.add_box((sx * 0.0215, 0.011, 0.244), (0.0040, 0.0085, 0.098), COL_DARKMET, MAT_METAL, bevel=0.0012, segments=1)
        # Segmented KAC-style grooved tan polymer rail cover ribs (12 distinct tactile grip slats with dark heat-vent gaps!)
        for ri in range(12):
            rz_rib = 0.156 + ri * 0.0155
            col_r = COL_TAN if (ri % 2 == 0) else (0.58, 0.50, 0.37)
            b.add_box((sx * 0.0262, 0.011, rz_rib), (0.0042, 0.0115, 0.0056), col_r, MAT_POLYMER, bevel=0.0014, segments=1)
        # Upper & lower cooling vent bridge rails
        b.add_box((sx * 0.0175, 0.0255, 0.244), (0.0032, 0.0035, 0.096), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
        b.add_box((sx * 0.0175, -0.0035, 0.244), (0.0032, 0.0035, 0.096), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
        for vi in range(7):
            vz = 0.166 + vi * 0.0255
            b.add_box((sx * 0.0195, 0.024, vz), (0.0018, 0.0038, 0.0075), (0.04, 0.045, 0.05), MAT_METAL)
            b.add_box((sx * 0.0195, -0.002, vz), (0.0018, 0.0038, 0.0075), (0.04, 0.045, 0.05), MAT_METAL)
    # Bottom ribbed tan rail cover slats
    b.add_box((0.0, -0.0105, 0.244), (0.0085, 0.0040, 0.098), COL_DARKMET, MAT_METAL, bevel=0.0012, segments=1)
    for ri in range(12):
        rz_rib = 0.156 + ri * 0.0155
        b.add_box((0.0, -0.0152, rz_rib), (0.0115, 0.0040, 0.0056), COL_TAN_DARK, MAT_POLYMER, bevel=0.0014, segments=1)
    # Front handguard endcap ring
    b.add_cyl((0.0, 0.011, 0.340), (0.0, 0.011, 0.350), 0.0245, 0.0235, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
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

    # Buffer tube + Collapsible SOPMOD Crane stock (matte polymer MAT_POLYMER = 16)
    b.add_cyl((0.0, 0.010, -0.112), (0.0, 0.010, -0.295), 0.016, 0.016, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((0.0, 0.004, -0.235), (0.024, 0.024, 0.072), COL_TAN, MAT_POLYMER, bevel=0.006, segments=2)
    b.add_prism_strip([(0.026, -0.172), (-0.010, -0.172), (-0.065, -0.298), (0.026, -0.298)], 0.015, COL_POLY, MAT_POLYMER, bevel=0.004)
    b.add_box((0.0, -0.020, -0.304), (0.018, 0.046, 0.010), COL_DARKMET, MAT_POLYMER, bevel=0.003, segments=1)

    # --- SLIMMER CHAMFERED EOTECH EXPS3 REFLEX OPTIC (exact optical center y=0.086, z=-0.015) ---
    # Low-profile QD rail mount + transverse CR123 battery drum + side throw lever
    b.add_box((0.0, 0.049, -0.008), (0.018, 0.0065, 0.042), COL_DARKMET, MAT_METAL, bevel=0.0020, segments=2)
    b.add_cyl((-0.016, 0.056, 0.022), (0.016, 0.056, 0.022), 0.0095, 0.0095, segs=14, color=COL_POLY, mat_id=MAT_POLYMER)
    b.add_cyl((0.015, 0.056, 0.022), (0.020, 0.056, 0.022), 0.0085, 0.0085, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_box((-0.0205, 0.049, -0.016), (0.0030, 0.0042, 0.016), COL_STEEL, MAT_METAL, bevel=0.0010, segments=1)
    # Slim chamfered aluminum upper hood arch (vertical lower walls + 45-deg chamfered upper shoulders + slim top arch!)
    b.add_box((-0.0202, 0.0785, -0.015), (0.0024, 0.0185, 0.024), COL_GUNMETAL, MAT_METAL, bevel=0.0010, segments=2)
    b.add_box(( 0.0202, 0.0785, -0.015), (0.0024, 0.0185, 0.024), COL_GUNMETAL, MAT_METAL, bevel=0.0010, segments=2)
    b.add_box((-0.0168, 0.1005, -0.015), (0.0024, 0.0072, 0.024), COL_GUNMETAL, MAT_METAL, bevel=0.0010, segments=2, rot_xyz=(0.0, 0.0, -0.785))
    b.add_box(( 0.0168, 0.1005, -0.015), (0.0024, 0.0072, 0.024), COL_GUNMETAL, MAT_METAL, bevel=0.0010, segments=2, rot_xyz=(0.0, 0.0,  0.785))
    b.add_box(( 0.0000, 0.1052, -0.015), (0.0138, 0.0024, 0.024), COL_GUNMETAL, MAT_METAL, bevel=0.0010, segments=2)
    b.add_box(( 0.0000, 0.0585, -0.015), (0.0195, 0.0028, 0.025), COL_DARKMET,  MAT_METAL, bevel=0.0010, segments=1)
    # Recessed dark inner optical lens bezel (clean open aperture, ZERO opaque glass blocking reticle!)
    b.add_box((-0.0176, 0.080, -0.015), (0.0013, 0.0175, 0.015), COL_DARKMET, MAT_POLYMER, bevel=0.0005, segments=1)
    b.add_box(( 0.0176, 0.080, -0.015), (0.0013, 0.0175, 0.015), COL_DARKMET, MAT_POLYMER, bevel=0.0005, segments=1)
    b.add_box((-0.0148, 0.0985,-0.015), (0.0013, 0.0056, 0.015), COL_DARKMET, MAT_POLYMER, bevel=0.0004, segments=1, rot_xyz=(0.0, 0.0, -0.785))
    b.add_box(( 0.0148, 0.0985,-0.015), (0.0013, 0.0056, 0.015), COL_DARKMET, MAT_POLYMER, bevel=0.0004, segments=1, rot_xyz=(0.0, 0.0,  0.785))
    b.add_box(( 0.0000, 0.1024,-0.015), (0.0124, 0.0013, 0.015), COL_DARKMET, MAT_POLYMER, bevel=0.0004, segments=1)
    b.add_box(( 0.0000, 0.0616,-0.015), (0.0176, 0.0013, 0.015), COL_DARKMET, MAT_POLYMER, bevel=0.0004, segments=1)
    # Recessed rear rubber brightness buttons + right-side windage/elevation turrets
    b.add_box((-0.006, 0.056, -0.039), (0.0038, 0.0032, 0.0018), COL_POLY, MAT_POLYMER)
    b.add_box(( 0.006, 0.056, -0.039), (0.0038, 0.0032, 0.0018), COL_POLY, MAT_POLYMER)
    b.add_cyl((0.020, 0.072, -0.011), (0.025, 0.072, -0.011), 0.0038, 0.0038, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.020, 0.064, -0.021), (0.025, 0.064, -0.021), 0.0038, 0.0038, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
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

    # Chamfered monolithic UMP-45 upper receiver (rear body + top chamfered spine + recessed cooling-slot forend)
    # Rear solid upper receiver housing (z in [-0.150, +0.065])
    b.add_box((0.0, 0.014, -0.042), (0.0225, 0.027, 0.108), COL_POLY, MAT_POLYMER, bevel=0.0050, segments=2)
    # Upper chamfered receiver shoulders along full length
    for sx in (-1.0, 1.0):
        b.add_box((sx * 0.0185, 0.034, 0.010), (0.0055, 0.0075, 0.158), COL_POLY, MAT_POLYMER, bevel=0.0022, segments=1, rot_xyz=(0.0, 0.0, -sx * 0.42))
    # Lower receiver & flared magazine well + crisp upper/lower receiver seam line + takedown pins
    b.add_box((0.0, -0.017, -0.028), (0.0195, 0.016, 0.096), COL_DARKMET, MAT_POLYMER, bevel=0.0038, segments=2)
    b.add_box((0.0, -0.028,  0.046), (0.0205, 0.016, 0.026), COL_POLY, MAT_POLYMER, bevel=0.0032, segments=2)
    b.add_cyl((-0.022, -0.004, -0.105), (0.022, -0.004, -0.105), 0.0036, 0.0036, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_cyl((-0.022, -0.004,  0.022), (0.022, -0.004,  0.022), 0.0036, 0.0036, segs=10, color=COL_STEEL, mat_id=MAT_METAL)

    # Real recessed cooling slots along ventilated forend (z in [0.064, 0.172])
    # Dark recessed inner barrel cavity core + upper/lower polymer bridges + 6 vertical separator ribs forming 5 real recessed slots
    b.add_box((0.0, 0.012, 0.118), (0.0165, 0.022, 0.054), (0.04, 0.045, 0.05), MAT_METAL, bevel=0.0020, segments=1)
    b.add_box((0.0, 0.032, 0.118), (0.0222, 0.0085, 0.055), COL_POLY, MAT_POLYMER, bevel=0.0030, segments=2)
    b.add_box((0.0, -0.007, 0.118), (0.0220, 0.0080, 0.055), COL_POLY, MAT_POLYMER, bevel=0.0030, segments=2)
    for ri in range(6):
        zr = 0.068 + ri * 0.020
        b.add_box((-0.0205, 0.0125, zr), (0.0035, 0.0165, 0.0046), COL_POLY, MAT_POLYMER, bevel=0.0012, segments=1)
        b.add_box(( 0.0205, 0.0125, zr), (0.0035, 0.0165, 0.0046), COL_POLY, MAT_POLYMER, bevel=0.0012, segments=1)
    # Short side accessory Picatinny rails on lower forend cheeks
    for sx in (-1.0, 1.0):
        b.add_box((sx * 0.0238, -0.004, 0.118), (0.0028, 0.0055, 0.046), COL_DARKMET, MAT_METAL, bevel=0.0010, segments=1)

    # Recessed ejection port + brushed steel bolt + left folding HK charging handle
    b.add_box((0.0212, 0.016, 0.015), (0.0022, 0.010, 0.028), (0.04, 0.045, 0.05), MAT_METAL)
    b.add_box((0.0224, 0.016, 0.015), (0.0020, 0.0082, 0.024), COL_STEEL, MAT_STEEL, bevel=0.001, segments=1)
    b.add_cyl((-0.022, 0.026, 0.125), (-0.045, 0.026, 0.116), 0.0050, 0.0058, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)

    # Heavy shrouded .45 ACP cylindrical barrel + muzzle flange + crown recess
    b.add_cyl((0.0, 0.004, 0.162), (0.0, 0.004, 0.258), 0.0125, 0.012, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.004, 0.246), (0.0, 0.004, 0.268), 0.0145, 0.008, segs=16, color=COL_GUNMETAL, mat_id=MAT_METAL)

    # Iconic long straight vertical .45 ACP polymer magazine with witness-window ribs
    b.add_box((0.0, -0.096, 0.046), (0.014, 0.088, 0.019), COL_POLY, MAT_POLYMER, bevel=0.0032, segments=2)
    for my in (-0.058, -0.086, -0.114, -0.142):
        b.add_box((0.0, my, 0.046), (0.0148, 0.004, 0.016), COL_DARKMET, MAT_POLYMER)
    b.add_box((0.0, -0.184, 0.046), (0.0165, 0.0085, 0.0225), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1)

    # Contoured ergonomic pistol grip with finger-grooved frontstrap + ambidextrous selector + curved trigger
    b.add_box((0.0, -0.066, -0.072), (0.0155, 0.046, 0.021), COL_POLY, MAT_POLYMER, bevel=0.0055, segments=2, rot_xyz=(-0.28, 0.0, 0.0))
    b.add_box((0.0, -0.068, -0.073), (0.0170, 0.036, 0.015), COL_DARKMET, MAT_POLYMER, bevel=0.0030, segments=1, rot_xyz=(-0.28, 0.0, 0.0))
    for fi in range(3):
        b.add_cyl((-0.011, -0.048 - fi * 0.017, -0.048 - fi * 0.005), (0.011, -0.048 - fi * 0.017, -0.048 - fi * 0.005), 0.0052, 0.0052, segs=8, color=COL_POLY, mat_id=MAT_POLYMER)
    b.add_box((-0.021, -0.016, -0.064), (0.003, 0.0036, 0.012), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
    b.add_box((0.0, -0.048, -0.020), (0.006, 0.0032, 0.032), COL_POLY, MAT_POLYMER, bevel=0.0012, segments=1)
    b.add_box((0.0, -0.032, -0.026), (0.003, 0.012, 0.0038), COL_STEEL, MAT_METAL, rot_xyz=(0.24, 0.0, 0.0))

    # Side-folding skeletal matte polymer stock + hinge knuckle
    b.add_cyl((-0.022, 0.002, -0.150), (-0.022, 0.028, -0.150), 0.0065, 0.0065, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((0.0, 0.022, -0.228), (0.010, 0.008, 0.082), COL_POLY, MAT_POLYMER, bevel=0.002, segments=1)
    b.add_box((0.0, -0.022, -0.228), (0.010, 0.008, 0.082), COL_POLY, MAT_POLYMER, bevel=0.002, segments=1, rot_xyz=(0.14, 0.0, 0.0))
    b.add_box((0.0, -0.008, -0.312), (0.016, 0.048, 0.012), COL_DARKMET, MAT_POLYMER, bevel=0.003, segments=2)

    # Top Picatinny rail + Slim Chamfered Tactical Reflex Optic mounted flush (exact optical center y=0.070!)
    add_picatinny_rail(b, 0.0, 0.044, -0.125, 0.140, width=0.014, step=0.013, color=COL_DARKMET)
    b.add_box((0.0, 0.0515, -0.018), (0.0165, 0.0052, 0.030), COL_DARKMET, MAT_METAL, bevel=0.0018, segments=2)
    b.add_cyl((-0.0175, 0.0515, -0.022), (-0.0225, 0.0515, -0.022), 0.0038, 0.0038, segs=8, color=COL_STEEL, mat_id=MAT_METAL)
    # Slim beveled open-aperture micro-reflex hood with 45-degree chamfered upper shoulders (center y=0.070)
    b.add_box((-0.0164, 0.0680, -0.018), (0.0020, 0.0115, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0009, segments=2)
    b.add_box(( 0.0164, 0.0680, -0.018), (0.0020, 0.0115, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0009, segments=2)
    b.add_box((-0.0136, 0.0812, -0.018), (0.0020, 0.0052, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0009, segments=2, rot_xyz=(0.0, 0.0, -0.785))
    b.add_box(( 0.0136, 0.0812, -0.018), (0.0020, 0.0052, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0009, segments=2, rot_xyz=(0.0, 0.0,  0.785))
    b.add_box(( 0.0000, 0.0846, -0.018), (0.0110, 0.0020, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0009, segments=2)
    b.add_box(( 0.0000, 0.0575, -0.018), (0.0160, 0.0020, 0.018), COL_DARKMET,  MAT_POLYMER, bevel=0.0006, segments=1)
    # Crisp emerald central dot at (0.0, 0.070, -0.018) inside open aperture
    b.add_sphere((0.0, 0.070, -0.018), 0.0013, (0.18, 1.0, 0.44), MAT_EMISSIVE, segs=10, rings=6)
    # Low-profile folded backup iron sights fore and aft
    b.add_box((0.0, 0.050, -0.118), (0.013, 0.005, 0.012), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)
    b.add_box((0.0, 0.050,  0.132), (0.011, 0.005, 0.010), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)

    add_tactical_hands(b, r_grip=(0.0, -0.068, -0.074), l_grip=(-0.004, -0.006, 0.118), left_arm_off=(-0.12, -0.16, -0.06))
    return b.export(os.path.join(OUT_DIR, "ump45_smg.snapmesh"))


def build_deagle_sidearm():
    """
    Iconic MW2 Desert Eagle .50 AE secondary sidearm viewmodel.
    Oriented +Z forward, sightline dead-center at y=0.070 (matches SnapScene.jl sight_y=0.070).
    Features crisp machined angular brushed-chrome slide bevels, triangular fluted barrel shroud,
    9 angled cocking serrations, matte micro-stippled wraparound polymer grip (MAT_POLYMER=16),
    beaver-tail, external hammer, 3-dot green tritium sights, and two-handed tactical grip.
    """
    b = SnapMeshBuilder()

    # 1. HEAVY ANGULAR BRUSHED STAINLESS SLIDE WITH CRISP MACHINED 45-DEG BEVELS
    # Forward smooth slide flank (z in [-0.028, +0.027]) + rear tail cap (z in [-0.089, -0.083])
    b.add_box((0.0, 0.036, -0.0005), (0.0186, 0.016, 0.0275), COL_CHROME, MAT_STEEL, bevel=0.0024, segments=2)
    b.add_box((0.0, 0.036, -0.0860), (0.0186, 0.016, 0.0032), COL_CHROME, MAT_STEEL, bevel=0.0016, segments=1)
    # Inset serration-zone inner core (half-width 0.0173) so machined cocking grooves sit truly recessed inside 0.0186 flank
    b.add_box((0.0, 0.036, -0.0555), (0.0173, 0.0156, 0.0295), COL_CHROME, MAT_STEEL, bevel=0.0020, segments=1)
    # Machined angled upper slide bevels & flat top deck (angular trapezoidal profile!)
    b.add_box((0.0, 0.055, -0.031), (0.0132, 0.0065, 0.057), COL_CHROME, MAT_STEEL, bevel=0.0022, segments=2)
    for sx in (-1.0, 1.0):
        b.add_box((sx * 0.0156, 0.0535, -0.031), (0.0036, 0.0068, 0.056), COL_CHROME, MAT_STEEL, bevel=0.0014, segments=1, rot_xyz=(0.0, 0.0, -sx * 0.68))
    # Recessed rear firing-pin stop plate + flush extractor plate on right slide flank
    b.add_box((0.0, 0.041, -0.089), (0.0068, 0.012, 0.0018), COL_DARKMET, MAT_METAL, bevel=0.0005, segments=1)
    b.add_box((0.0182, 0.044, 0.010), (0.0006, 0.0036, 0.015), COL_GUNMETAL, MAT_METAL)
    # Forward slide side rails flanking the iconic fixed barrel (z in [0.024, 0.114])
    b.add_box((-0.0152, 0.034, 0.068), (0.0044, 0.014, 0.046), COL_CHROME, MAT_STEEL, bevel=0.0018, segments=1)
    b.add_box(( 0.0152, 0.034, 0.068), (0.0044, 0.014, 0.046), COL_CHROME, MAT_STEEL, bevel=0.0018, segments=1)
    # Dramatic open top/right ejection port recess + dark steel breech block & bolt face
    b.add_box((0.002, 0.042, 0.046), (0.012, 0.012, 0.025), COL_DARKMET, MAT_METAL, bevel=0.0015, segments=1)
    # 9 flush-machined angled rear cocking serrations (steel lands flush at 0.0186 + dark recessed groove strips at x=+/-0.0176, width 0.0009)
    for si in range(9):
        zs = -0.079 + si * 0.0056
        for sx in (-1.0, 1.0):
            # Flush brushed-steel land rib between grooves (outer face = 0.0186, zero protrusion!)
            b.add_box((sx * 0.0179, 0.0365, zs + 0.0028), (0.0007, 0.0130, 0.0016), COL_CHROME, MAT_STEEL, rot_xyz=(0.18, 0.0, 0.0))
            # Dark recessed groove strip cleanly inset at x = +/-0.0176 (full width 0.0009 <= 0.0010)
            b.add_box((sx * 0.0176, 0.0365, zs), (0.00045, 0.0128, 0.0011), COL_DARKMET, MAT_METAL, rot_xyz=(0.18, 0.0, 0.0))
    # Slim beveled ambidextrous wing thumb safety levers flush against rear slide flanks
    for side in (-1.0, 1.0):
        b.add_box(
            (side * 0.0196, 0.0355, -0.0685),
            (0.0020, 0.0046, 0.0135),
            COL_DARKMET, MAT_METAL,
            bevel=0.0009, segments=1,
            rot_xyz=(0.10, -side * 0.08, 0.0),
        )

    # 2. ICONIC FIXED TRIANGULAR BARREL SHROUD WITH FLUTING & WEAVER TOP RIB (z in [0.042, 0.218])
    # Wide lower barrel core + angled triangular sloped side flats + crisp narrow flat top rib
    b.add_box((0.0, 0.034, 0.130), (0.0156, 0.0135, 0.088), COL_CHROME, MAT_STEEL, bevel=0.0032, segments=2)
    b.add_box((0.0, 0.0535, 0.128), (0.0098, 0.0068, 0.087), COL_CHROME, MAT_STEEL, bevel=0.0020, segments=2)
    for sx in (-1.0, 1.0):
        # Triangular angled upper barrel flanks
        b.add_box((sx * 0.0128, 0.0455, 0.130), (0.0042, 0.0095, 0.086), COL_CHROME, MAT_STEEL, bevel=0.0018, segments=2, rot_xyz=(0.0, 0.0, -sx * 0.56))
        # Recessed dark triangular barrel fluting groove running along each angled barrel flank!
        b.add_box((sx * 0.0142, 0.0462, 0.140), (0.0018, 0.0032, 0.062), COL_GUNMETAL, MAT_METAL, bevel=0.0006, segments=1, rot_xyz=(0.0, 0.0, -sx * 0.56))
    # 3 machined Weaver dovetail cross-slots along top barrel rib
    for zv in (0.082, 0.124, 0.166):
        b.add_box((0.0, 0.0598, zv), (0.0104, 0.0022, 0.0068), COL_DARKMET, MAT_METAL, bevel=0.0005, segments=1)
    # Massive .50 AE hollow polygonal muzzle crown (inner bore ~12.7mm)
    b.add_tube((0.0, 0.039, 0.205), (0.0, 0.039, 0.224), 0.0120, 0.0064, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    # Lower gas-system front recoil plug under barrel
    b.add_cyl((0.0, 0.019, 0.195), (0.0, 0.019, 0.219), 0.0072, 0.0068, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL)

    # 3. SCULPTED LOWER FRAME, DUST COVER, TRIGGER GUARD, BEAVER-TAIL & EXTERNAL HAMMER
    b.add_box((0.0, 0.014, 0.068), (0.0162, 0.011, 0.144), COL_GUNMETAL, MAT_METAL, bevel=0.0028, segments=2)
    b.add_prism_strip(
        [(0.022, -0.072), (0.022, -0.104), (0.011, -0.098), (0.008, -0.068)],
        0.013, COL_GUNMETAL, MAT_METAL, bevel=0.0022,
    )
    # Contoured chamfered hammer spur + sleek rounded skeletonized commander ring profile
    b.add_prism_strip(
        [(0.022, -0.083), (0.035, -0.088), (0.040, -0.095), (0.035, -0.101), (0.023, -0.097), (0.017, -0.090)],
        0.0034, COL_DARKMET, MAT_METAL, bevel=0.0011, smooth_deg=55.0,
    )
    b.add_tube(
        (-0.0034, 0.0365, -0.0975), (0.0034, 0.0365, -0.0975),
        0.0066, 0.0035, segs=8, color=COL_DARKMET, mat_id=MAT_METAL, smooth_deg=65.0,
    )
    b.add_box((0.0, -0.025, 0.016), (0.0065, 0.0032, 0.032), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1)
    b.add_box((0.0, -0.006, 0.046), (0.0065, 0.021, 0.0038), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1, rot_xyz=(-0.16, 0.0, 0.0))
    b.add_box((0.0, -0.005, 0.012), (0.0032, 0.014, 0.0036), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1, rot_xyz=(0.28, 0.0, 0.0))
    b.add_box((-0.0175, 0.019, 0.010), (0.0022, 0.0040, 0.024), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1)

    # 4. MATTE MICRO-STIPPLED WRAPAROUND POLYMER GRIP (MAT_POLYMER = 16) + MAG FLOORPLATE
    b.add_box((0.0, -0.056, -0.042), (0.0155, 0.056, 0.026), COL_GUNMETAL, MAT_METAL, bevel=0.0035, segments=2, rot_xyz=(-0.26, 0.0, 0.0))
    b.add_box((0.0, -0.058, -0.045), (0.0188, 0.050, 0.025), COL_POLY, MAT_POLYMER, bevel=0.0055, segments=2, rot_xyz=(-0.26, 0.0, 0.0))
    b.add_box((0.0, -0.114, -0.057), (0.0175, 0.0085, 0.030), COL_CHROME, MAT_STEEL, bevel=0.0022, segments=1, rot_xyz=(-0.26, 0.0, 0.0))

    # 5. AUTHENTIC LOW-PROFILE NOVAK 3-DOT GREEN TRITIUM COMBAT SIGHTS (exact sightline y = 0.070!)
    b.add_box((0.0, 0.0625, -0.070), (0.0108, 0.0022, 0.0092), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1)
    # Sleek forward-swept low-profile Novak rear sight wings flanking crisp U-notch
    b.add_box((-0.0064, 0.0672, -0.073), (0.0029, 0.0036, 0.0056), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1, rot_xyz=(-0.20, 0.0, 0.0))
    b.add_box(( 0.0064, 0.0672, -0.073), (0.0029, 0.0036, 0.0056), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1, rot_xyz=(-0.20, 0.0, 0.0))
    b.add_sphere((-0.0062, 0.0692, -0.0780), 0.0010, (0.16, 1.0, 0.36), MAT_EMISSIVE, segs=6, rings=4)
    b.add_sphere(( 0.0062, 0.0692, -0.0780), 0.0010, (0.16, 1.0, 0.36), MAT_EMISSIVE, segs=6, rings=4)
    b.add_prism_strip(
        [(0.058, 0.194), (0.058, 0.214), (0.073, 0.200), (0.073, 0.194)],
        0.0024, COL_DARKMET, MAT_METAL, bevel=0.0006,
    )
    b.add_sphere((0.0, 0.070, 0.1932), 0.0012, (0.18, 1.0, 0.38), MAT_EMISSIVE, segs=6, rings=4)

    # 6. TWO-HANDED TACTICAL PISTOL GRIP
    add_pistol_two_hand_grip(b, grip_center=(0.0, -0.058, -0.042))

    return b.export(os.path.join(OUT_DIR, "deagle_sidearm.snapmesh"))


if __name__ == "__main__":
    build_m4_carbine()
    build_interceptor_408()
    build_ump45_smg()
    build_deagle_sidearm()
    print("[SnapMesh] All 4 clean-room weapon viewmodels built successfully!")

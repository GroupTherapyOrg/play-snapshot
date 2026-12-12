"""
Build High-Detail 14-Bone Articulated 3rd-Person Tactical Operator Skeleton & Weapons (Wave 11 Overhaul)
========================================================================================================
Run with:
  blender --background --python tools/blender/build_operator_skeleton.py

Anatomically sculpted MW2 Task Force 141 / US Ranger Special Operations soldier:
- Organic human proportions: trapezoidal shoulder yoke, V-taper torso, natural bicep/quad curves, zero Playmobil tubes
- Swimmer-cut Crye JPC 2.0 plate carrier with angled SAPI bevels, curved PMAG pouches, bungee tabs, admin pouch,
  chem-lights, CAT tourniquet, PRC-152 radio + whip antenna, hydration pack + drinking tube
- Fitted Ronin war belt (zero floating hula-hoop!), bronze Cobra buckle, drop-leg holster, IFAK, dump pouch
- Integrated Crye G3 combat trousers with bloused knee pleats, flush AirFlex kneepads, laced Vibram desert boots
- Sculpted facial planes under balaclava, folded shemagh neck wrap, wraparound ballistic goggles,
  Ops-Core FAST helmet with ARC rails, Peltor ComTac headset + boom mic, Wilcox mount + dual PVS-31 NVGs
- Local Blender axes: +X = operator right, +Y = up, +Z = operator forward (exported Z-mirrored to -Z)
- Total standing height: 1.778m (exact IW4 70-inch soldier).
"""
import math
import os
import sys
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)
from snapmesh_export import SnapMeshBuilder

OUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "static", "assets", "meshes"))
os.makedirs(OUT_DIR, exist_ok=True)

MAT_GUNMET  = 10
MAT_CLOTH   = 11
MAT_STEEL   = 12
MAT_GLASS   = 13
MAT_POLYMER = 16
MAT_PATCH   = 19

# Rich MW2 Ranger / Task Force 141 multi-tone tactical palette
C_SHIRT    = (0.42, 0.37, 0.28)   # Crye combat shirt torso (khaki-sage)
C_SLEEVE   = (0.47, 0.41, 0.31)   # MultiCam arid sleeve
C_PANT     = (0.45, 0.39, 0.29)   # MultiCam combat trouser
C_PANT_DK  = (0.35, 0.30, 0.23)   # Bellows pocket / reinforced knee trim
C_CARRIER  = (0.28, 0.25, 0.19)   # Coyote-brown Crye JPC plate carrier
C_CARR_DK  = (0.19, 0.18, 0.15)   # Plate carrier backing / cummerbund
C_MOLLE    = (0.34, 0.30, 0.22)   # Coyote webbing rows
C_POUCH    = (0.50, 0.43, 0.31)   # Tan mag / utility pouches
C_SHEMAGH  = (0.54, 0.48, 0.37)   # Desert scarf wrap around neck
C_HELM     = (0.38, 0.34, 0.26)   # Matte desert Ops-Core shell
C_BALA     = (0.16, 0.16, 0.15)   # Charcoal tactical balaclava
C_DARK     = (0.13, 0.13, 0.14)   # Matte polymer / Cordura hardware
C_BELT     = (0.22, 0.20, 0.17)   # Coyote/ranger battle belt
C_COBRA    = (0.64, 0.50, 0.24)   # Anodized bronze Cobra buckle
C_GLOVE    = (0.17, 0.16, 0.15)   # Mechanix charcoal glove
C_KNUCKLE  = (0.10, 0.10, 0.11)   # Molded carbon knuckle guard
C_BOOT     = (0.38, 0.30, 0.21)   # Suede desert combat boot
C_SOLE     = (0.12, 0.11, 0.10)   # Lugged Vibram outsole
C_LENS     = (0.05, 0.08, 0.12)   # Smoked ballistic goggle lens
C_NVG_LENS = (0.08, 0.24, 0.30)   # PVS-31 coated objective lens
C_PATCH    = (0.86, 0.86, 0.86)   # Team-tinted Velcro IFF strip
C_CHEM_R   = (0.72, 0.14, 0.12)   # Red IR/tactical chem-light
C_CHEM_G   = (0.16, 0.58, 0.24)   # Green tactical chem-light
C_GUN      = (0.25, 0.27, 0.30)
C_TAN      = (0.52, 0.45, 0.33)
C_CHROME   = (0.80, 0.82, 0.85)


def _torso_profile(chest_bulge=0.0, back_hollow=0.0, trap_pinch=0.0):
    """Anatomical cross-section: flat muscular pectorals in front (+Z), spine groove in back (-Z)."""
    def prof(th):
        c = math.cos(th)
        s = math.sin(th)  # +s = front (+Z), -s = back (-Z)
        front = max(0.0, s)
        back = max(0.0, -s)
        # Pectoral fullness on left/right front + slight sternal valley
        pec = front * (0.10 * (1.0 - abs(c) * 0.35) - 0.04 * math.exp(-c * c * 14.0)) * chest_bulge
        # Spine furrow down center back
        spine = -0.09 * back * math.exp(-c * c * 16.0) * back_hollow
        # Subtle lateral rib squaring (avoids sausage-cylinder look!)
        sq = 0.055 * (abs(c) ** 2.4) * (1.0 - trap_pinch)
        sr = 1.0 + pec + spine + sq
        dz = 0.010 * pec
        return (sr, 0.0, dz)
    return prof


def _pelvis_profile():
    """Realistic human hip/glute trouser cross-section (flat front fly, fuller rear glutes, squared hips)."""
    def prof(th):
        c = math.cos(th)
        s = math.sin(th)
        glute = max(0.0, -s) * (0.14 * (1.0 - 0.35 * math.exp(-c * c * 14.0)))
        hip_sq = 0.06 * (abs(c) ** 2.2)
        front_flat = -0.04 * max(0.0, s)
        return (1.0 + glute + hip_sq + front_flat, 0.0, -0.008 * glute)
    return prof


def _head_face_profile(jaw=0.0, nose=0.0, brow=0.0):
    """Sculpted human cranium & facial planes under balaclava."""
    def prof(th):
        c = math.cos(th)
        s = math.sin(th)
        front = max(0.0, s)
        center_f = front * math.exp(-c * c * 12.0)
        cheek = front * math.exp(-(abs(c) - 0.58) ** 2 * 10.0)
        sr = 1.0 + 0.14 * center_f * nose + 0.09 * center_f * jaw + 0.07 * cheek * brow
        dz = 0.014 * center_f * (nose + jaw * 0.6)
        return (sr, 0.0, dz)
    return prof


def _limb_muscle_profile(front_bulge=0.0, rear_bulge=0.0, flat_in=0.0):
    def prof(th):
        c = math.cos(th)
        s = math.sin(th)
        f = max(0.0, s) * front_bulge
        r = max(0.0, -s) * rear_bulge
        sq = 0.03 * abs(c) ** 2.0 - flat_in * max(0.0, -c)
        return (1.0 + f + r + sq, 0.0, 0.0)
    return prof


def _add_limb_loft(b, pts_r, color, mat_id=MAT_CLOTH, segs=12, subsurf=1, cloth_amp=0.003):
    rings = []
    n = len(pts_r)
    for i, (p, rx, rz) in enumerate(pts_r):
        pv = Vector(p)
        if i == 0:
            t = (Vector(pts_r[1][0]) - pv).normalized()
        elif i == n - 1:
            t = (pv - Vector(pts_r[i - 1][0])).normalized()
        else:
            t = (Vector(pts_r[i + 1][0]) - Vector(pts_r[i - 1][0])).normalized()
        eul = Vector((0.0, 1.0, 0.0)).rotation_difference(t).to_euler("XYZ")
        rings.append((p, rx, rz, (eul.x, eul.y, eul.z)))
    b.add_organic_loft(
        rings, segs=segs, color=color, mat_id=mat_id,
        cap_start=True, cap_end=True, subsurf_levels=subsurf,
        cloth_amp=cloth_amp, cloth_freq=18.0, smooth_deg=88.0,
    )


def _add_3p_gloved_hand(b, wrist_y=-0.265, side=1.0):
    """Sleek sculpted 3rd-person Mechanix gloved hand with 4 curled fingers, knuckle plate & opposed thumb."""
    palm_rings = [
        ((0.0,           wrist_y + 0.010, 0.000), 0.029, 0.021, (0.0, 0, 0)),
        ((0.0,           wrist_y - 0.016, 0.003), 0.034, 0.019, (0.06, 0, 0)),
        ((side * 0.003,  wrist_y - 0.046, 0.008), 0.037, 0.016, (0.10, 0, 0)),
        ((side * 0.004,  wrist_y - 0.068, 0.012), 0.035, 0.014, (0.12, 0, 0)),
    ]
    b.add_organic_loft(palm_rings, segs=10, color=C_GLOVE, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0004, smooth_deg=86.0)
    b.add_subsurf_box((side * 0.015, wrist_y - 0.062, 0.011), (0.007, 0.012, 0.030), C_KNUCKLE, MAT_POLYMER, levels=1)
    b.add_cyl((0.0, wrist_y + 0.005, 0.0), (0.0, wrist_y - 0.008, 0.0), 0.031, 0.031, segs=12, color=C_DARK, mat_id=MAT_POLYMER)

    f_defs = [
        (+0.022, 0.032, 0.026, 0.0076),
        (+0.007, 0.036, 0.029, 0.0080),
        (-0.008, 0.033, 0.027, 0.0075),
        (-0.021, 0.026, 0.022, 0.0066),
    ]
    for fz, l1, l2, r0 in f_defs:
        p0 = Vector((side * 0.006, wrist_y - 0.066, 0.011 + fz))
        p1 = p0 + Vector((-side * l1 * 0.62, -l1 * 0.78, 0.0))
        p2 = p1 + Vector((-side * l2 * 0.90,  l2 * 0.34, 0.0))
        b.add_cyl(tuple(p0), tuple(p1), r0, r0 * 0.88, segs=8, color=C_GLOVE, mat_id=MAT_CLOTH)
        b.add_sphere(tuple(p1), r0 * 0.86, C_KNUCKLE, MAT_POLYMER, segs=6, rings=5)
        b.add_cyl(tuple(p1), tuple(p2), r0 * 0.82, r0 * 0.62, segs=8, color=C_GLOVE, mat_id=MAT_CLOTH)
        b.add_sphere(tuple(p2), r0 * 0.60, C_GLOVE, MAT_CLOTH, segs=6, rings=5)

    t0 = Vector((-side * 0.004, wrist_y - 0.030, 0.022))
    t1 = Vector((-side * 0.018, wrist_y - 0.052, 0.038))
    t2 = Vector((-side * 0.024, wrist_y - 0.066, 0.028))
    b.add_cyl(tuple(t0), tuple(t1), 0.0096, 0.0084, segs=8, color=C_GLOVE, mat_id=MAT_CLOTH)
    b.add_cyl(tuple(t1), tuple(t2), 0.0082, 0.0066, segs=8, color=C_GLOVE, mat_id=MAT_CLOTH)
    b.add_sphere(tuple(t2), 0.0064, C_GLOVE, MAT_CLOTH, segs=6, rings=5)


def build_op_pelvis():
    """Sculpted BDU trouser pelvis + fitted Ronin war belt (zero floating hula-hoop / zero plastic diaper!)."""
    b = SnapMeshBuilder(world_ao_mode=False)
    # Full bloused tactical trouser seat wrapping smoothly down over both hip sockets (y = -0.105..+0.125)
    pelvis_rings = [
        ((0.0, -0.095, -0.006), 0.168, 0.118, (0, 0, 0), _pelvis_profile()),
        ((0.0, -0.035, -0.002), 0.184, 0.128, (0, 0, 0), _pelvis_profile()),
        ((0.0,  0.030,  0.002), 0.178, 0.124, (0, 0, 0), _pelvis_profile()),
        ((0.0,  0.088,  0.004), 0.168, 0.118, (0, 0, 0), _pelvis_profile()),
        ((0.0,  0.128,  0.004), 0.158, 0.112, (0, 0, 0), None),
    ]
    b.add_organic_loft(pelvis_rings, segs=16, color=C_PANT, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0045, cloth_freq=22.0, smooth_deg=88.0)

    # Trouser fly placket + tucked shirt blousing ring right above belt
    b.add_box((0.0, -0.018, 0.118), (0.018, 0.056, 0.012), C_PANT_DK, MAT_CLOTH, bevel=0.004, segments=1)

    # Contoured 2-layer Ronin tactical war belt (curved organic band seated FLUSH on waist — zero hovering box!)
    belt_rings = [
        ((0.0, 0.018, 0.002), 0.184, 0.130, (0, 0, 0), _pelvis_profile()),
        ((0.0, 0.044, 0.002), 0.186, 0.132, (0, 0, 0), _pelvis_profile()),
        ((0.0, 0.070, 0.002), 0.183, 0.129, (0, 0, 0), _pelvis_profile()),
    ]
    b.add_organic_loft(belt_rings, segs=16, color=C_BELT, mat_id=MAT_POLYMER, subsurf_levels=0, cloth_amp=0.0005, smooth_deg=72.0)

    # Anodized bronze Cobra quick-release belt buckle + D-ring clasp
    b.add_box((0.0, 0.044, 0.132), (0.038, 0.022, 0.012), C_COBRA, MAT_STEEL, bevel=0.004, segments=1)
    b.add_box((0.0, 0.044, 0.141), (0.018, 0.013, 0.005), C_DARK, MAT_GUNMET, bevel=0.002, segments=1)

    # Right hip: Safariland ALS drop-leg pistol holster mount + sculpted polymer holster shell
    b.add_box((0.184, 0.012, 0.010), (0.016, 0.056, 0.034), C_DARK, MAT_POLYMER, bevel=0.005, segments=1)
    b.add_subsurf_box((0.194, -0.055, 0.016), (0.024, 0.068, 0.042), C_CARRIER, MAT_POLYMER, levels=1)
    # Left hip: angled dual fast-mag pistol pouches + tactical carabiner
    for dz_m in (-0.016, 0.026):
        b.add_box((-0.186, 0.038, dz_m), (0.018, 0.046, 0.018), C_POUCH, MAT_CLOTH, bevel=0.004, segments=1, rot_xyz=(0.14, 0, 0))
        b.add_box((-0.186, 0.084, dz_m + 0.006), (0.011, 0.012, 0.013), C_DARK, MAT_GUNMET, bevel=0.002, segments=1, rot_xyz=(0.14, 0, 0))
    # Rear 6-o'clock: horizontal IFAK medical roll + folded Cordura dump pouch
    b.add_subsurf_box((0.018, 0.034, -0.148), (0.072, 0.046, 0.036), C_POUCH, MAT_CLOTH, levels=1, crease_amp=0.003)
    b.add_box((0.018, 0.034, -0.184), (0.020, 0.008, 0.004), C_CHEM_R, MAT_POLYMER, bevel=0.001, segments=1)
    b.add_box((-0.092, 0.010, -0.132), (0.046, 0.058, 0.026), C_CARR_DK, MAT_CLOTH, bevel=0.008, segments=1, rot_xyz=(0, -0.35, 0))

    return b.export(os.path.join(OUT_DIR, "op_pelvis.snapmesh"), bvh_ao=True, ao_rays=20, ao_max_dist=0.35, ao_strength=0.60)


def build_op_chest():
    """Anatomical V-taper torso + folded shemagh + Crye JPC 2.0 plate carrier + radio/antenna/chem-lights."""
    b = SnapMeshBuilder(world_ao_mode=False)
    # Sculpted athletic V-taper torso with broad trapezoidal shoulders bridging seamlessly into upper arms!
    torso_rings = [
        ((0.0, -0.072, 0.000), 0.156, 0.112, (0, 0, 0), _torso_profile(0.15, 0.35, 0.1)),
        ((0.0,  0.035, 0.003), 0.168, 0.120, (0, 0, 0), _torso_profile(0.35, 0.55, 0.0)),
        ((0.0,  0.175, 0.006), 0.194, 0.136, (0, 0, 0), _torso_profile(0.85, 0.85, 0.0)),
        ((0.0,  0.315, 0.008), 0.228, 0.144, (0, 0, 0), _torso_profile(1.00, 0.90, 0.0)),
        ((0.0,  0.405, 0.006), 0.244, 0.134, (0, 0, 0), _torso_profile(0.65, 0.65, 0.0)),  # broad deltoid bridge!
        ((0.0,  0.468, 0.004), 0.162, 0.106, (0, 0, 0), _torso_profile(0.20, 0.30, 0.5)),  # sloping trapezius yoke
        ((0.0,  0.510, 0.006), 0.092, 0.084, (0, 0, 0), None),
    ]
    b.add_organic_loft(torso_rings, segs=16, color=C_SHIRT, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0045, cloth_freq=20.0, smooth_deg=88.0)

    # Layered folded desert Shemagh tactical scarf draped around collar & clavicle!
    shemagh_rings = [
        ((0.0, 0.448, 0.020), 0.150, 0.132, ( 0.16, 0, 0), None),
        ((0.0, 0.484, 0.016), 0.128, 0.118, ( 0.08, 0, 0), None),
        ((0.0, 0.520, 0.010), 0.106, 0.102, ( 0.02, 0, 0), None),
    ]
    b.add_organic_loft(shemagh_rings, segs=14, color=C_SHEMAGH, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0065, cloth_freq=28.0, smooth_deg=86.0)

    # Swimmer-Cut Crye JPC 2.0 Plate Carrier (sculpted trapezoidal SAPI plate bag hugging the chest, NOT a brick!)
    front_plate = [
        ((0.0, 0.098, 0.138), 0.144, 0.028, (0, 0, 0)),
        ((0.0, 0.195, 0.152), 0.146, 0.032, (0, 0, 0)),
        ((0.0, 0.295, 0.154), 0.132, 0.030, (0, 0, 0)),
        ((0.0, 0.378, 0.138), 0.098, 0.024, (0, 0, 0)),  # angled swimmer-cut upper chest bevel!
    ]
    b.add_organic_loft(front_plate, segs=12, color=C_CARRIER, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0018, smooth_deg=80.0)

    back_plate = [
        ((0.0, 0.108, -0.134), 0.142, 0.026, (0, 0, 0)),
        ((0.0, 0.210, -0.146), 0.144, 0.030, (0, 0, 0)),
        ((0.0, 0.315, -0.144), 0.130, 0.028, (0, 0, 0)),
        ((0.0, 0.390, -0.124), 0.098, 0.022, (0, 0, 0)),
    ]
    b.add_organic_loft(back_plate, segs=12, color=C_CARRIER, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0018, smooth_deg=80.0)

    # Contoured skeletal 3-band MOLLE cummerbund hugging ribs tightly (NO floating black bricks!)
    for cy_b in (0.125, 0.165, 0.205):
        for sx in (-1.0, 1.0):
            _add_limb_loft(b, [
                ((sx * 0.132, cy_b,  0.126), 0.012, 0.015),
                ((sx * 0.192, cy_b,  0.048), 0.012, 0.015),
                ((sx * 0.190, cy_b, -0.048), 0.012, 0.015),
                ((sx * 0.130, cy_b, -0.122), 0.012, 0.015),
            ], C_CARR_DK, MAT_CLOTH, segs=6, subsurf=0, cloth_amp=0.0005)

    # Padded shoulder straps curving anatomically over the trapezius yoke
    for sx in (-0.118, 0.118):
        _add_limb_loft(b, [
            ((sx * 0.84, 0.355,  0.148), 0.038, 0.016),
            ((sx * 1.00, 0.445,  0.064), 0.042, 0.018),
            ((sx * 1.00, 0.445, -0.040), 0.042, 0.018),
            ((sx * 0.84, 0.365, -0.134), 0.038, 0.016),
        ], C_CARRIER, MAT_CLOTH, segs=8, subsurf=0, cloth_amp=0.001)

    # Horizontal PALS/MOLLE webbing strips across chest
    for my in (0.258, 0.292, 0.326):
        w_m = 0.114 if my < 0.31 else 0.094
        b.add_box((0.0, my, 0.180), (w_m, 0.009, 0.006), C_MOLLE, MAT_CLOTH, bevel=0.0015, segments=1)

    # Triple sculpted Magpul PMAG pouches across lower chest + exposed curved magazine tops + bungee pull tabs
    for idx_p, px in enumerate((-0.088, 0.0, 0.088)):
        yaw_p = -0.14 if idx_p == 0 else (0.14 if idx_p == 2 else 0.0)
        z_p = 0.180 if idx_p == 1 else 0.172
        b.add_subsurf_box((px, 0.148, z_p), (0.035, 0.064, 0.025), C_POUCH, MAT_CLOTH, levels=1, crease_amp=0.002)
        b.add_box((px, 0.214, z_p - 0.004), (0.024, 0.024, 0.014), C_DARK, MAT_POLYMER, bevel=0.003, segments=1, rot_xyz=(0.08, yaw_p, 0))
        # Bungee retention pull-tab cord loop
        b.add_cyl((px, 0.228, z_p + 0.008), (px, 0.195, z_p + 0.024), 0.0035, 0.0035, segs=6, color=C_MOLLE, mat_id=MAT_POLYMER)

    # Chest Admin Velcro IFF Patch (MAT_PATCH=19) + U94 PTT radio switch + red/green chem-lights + CAT tourniquet!
    b.add_box((0.0, 0.314, 0.184), (0.084, 0.033, 0.003), C_PATCH, MAT_PATCH, bevel=0.0012, segments=1)
    b.add_box((-0.106, 0.342, 0.166), (0.019, 0.030, 0.015), C_DARK, MAT_POLYMER, bevel=0.004, segments=1)
    # Tucked tactical chem-lights (red + green) on right upper chest MOLLE
    b.add_cyl((0.086, 0.270, 0.184), (0.086, 0.352, 0.178), 0.0055, 0.0055, segs=8, color=C_CHEM_R, mat_id=MAT_POLYMER)
    b.add_cyl((0.102, 0.268, 0.178), (0.102, 0.346, 0.172), 0.0055, 0.0055, segs=8, color=C_CHEM_G, mat_id=MAT_POLYMER)
    # Horizontal CAT tourniquet tucked under mag pouches
    b.add_cyl((-0.056, 0.082, 0.168), (0.056, 0.082, 0.168), 0.014, 0.014, segs=8, color=C_DARK, mat_id=MAT_POLYMER)
    b.add_box((0.0, 0.082, 0.181), (0.016, 0.010, 0.006), C_CHEM_R, MAT_POLYMER, bevel=0.002, segments=1)

    # Left rear side: PRC-152 tactical radio + tall flexible blade whip antenna rising past left shoulder!
    b.add_box((-0.164, 0.195, -0.095), (0.030, 0.072, 0.036), C_DARK, MAT_POLYMER, bevel=0.006, segments=1, rot_xyz=(0, -0.35, 0))
    b.add_cyl((-0.164, 0.265, -0.105), (-0.155, 0.565, -0.128), 0.0045, 0.0022, segs=6, color=C_DARK, mat_id=MAT_STEEL)

    # Contoured tactical hydration pack on back + woven drag handle + drinking hose over right shoulder
    b.add_subsurf_box((0.0, 0.235, -0.192), (0.118, 0.162, 0.048), C_POUCH, MAT_CLOTH, levels=1, crease_amp=0.004)
    b.add_box((0.0, 0.365, -0.188), (0.058, 0.014, 0.010), C_CARR_DK, MAT_CLOTH, bevel=0.003, segments=1)
    _add_limb_loft(b, [
        ((0.068, 0.368, -0.168), 0.007, 0.007),
        ((0.118, 0.454, -0.042), 0.007, 0.007),
        ((0.118, 0.448,  0.068), 0.007, 0.007),
        ((0.104, 0.368,  0.156), 0.007, 0.007),
    ], C_CARR_DK, MAT_POLYMER, segs=6, subsurf=0, cloth_amp=0.0)

    return b.export(os.path.join(OUT_DIR, "op_chest.snapmesh"), bvh_ao=True, ao_rays=22, ao_max_dist=0.40, ao_strength=0.62)


def build_op_head():
    """Sculpted human head under balaclava + Ops-Core FAST helmet + ComTac headset + dual PVS-31 NVGs + goggles."""
    b = SnapMeshBuilder(world_ao_mode=False)
    # Anatomical neck + sculpted jawline/chin/nose/brow planes (NO bowling-pin cylinder!)
    head_rings = [
        ((0.0, -0.058, -0.002), 0.090, 0.088, (0, 0, 0), None),
        ((0.0,  0.008,  0.004), 0.072, 0.074, (0, 0, 0), None),                         # slim muscular neck
        ((0.0,  0.068,  0.016), 0.076, 0.094, (0, 0, 0), _head_face_profile(jaw=1.0)),  # sculpted chin & jaw
        ((0.0,  0.128,  0.018), 0.088, 0.108, (0, 0, 0), _head_face_profile(nose=1.0, brow=0.5)),  # nose & cheekbones
        ((0.0,  0.180,  0.012), 0.094, 0.114, (0, 0, 0), _head_face_profile(brow=1.0)), # brow ridge
        ((0.0,  0.236,  0.000), 0.095, 0.112, (0, 0, 0), None),
        ((0.0,  0.278, -0.006), 0.056, 0.068, (0, 0, 0), None),
    ]
    b.add_organic_loft(head_rings, segs=16, color=C_BALA, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0014, smooth_deg=88.0)

    # Ops-Core FAST High-Cut Ballistic Helmet shell with crisp rear lip & brow edge
    helm_rings = [
        ((0.0, 0.172, -0.006), 0.116, 0.138, (-0.10, 0, 0), None),
        ((0.0, 0.214, -0.002), 0.126, 0.146, (-0.04, 0, 0), None),
        ((0.0, 0.262, -0.005), 0.112, 0.128, ( 0.00, 0, 0), None),
        ((0.0, 0.302, -0.007), 0.048, 0.058, ( 0.00, 0, 0), None),
    ]
    b.add_organic_loft(helm_rings, segs=16, color=C_HELM, mat_id=MAT_POLYMER, subsurf_levels=1, cloth_amp=0.0004, smooth_deg=88.0)

    # Helmet chinstrap Y-harness wrapping cleanly under the jawline
    for sx in (-1.0, 1.0):
        _add_limb_loft(b, [
            ((sx * 0.108, 0.168,  0.020), 0.006, 0.003),
            ((sx * 0.086, 0.092,  0.036), 0.006, 0.003),
            ((sx * 0.028, 0.056,  0.068), 0.006, 0.003),
        ], C_CARRIER, MAT_CLOTH, segs=6, subsurf=0, cloth_amp=0.0)

    # ARC side accessory rails, Velcro IFF panels, rear battery counterweight & top IR strobe
    for sx in (-0.124, 0.124):
        b.add_box((sx, 0.186, 0.016), (0.010, 0.015, 0.074), C_DARK, MAT_POLYMER, bevel=0.003, segments=1)
        b.add_box((sx * 0.945, 0.228, -0.006), (0.003, 0.020, 0.044), C_PATCH, MAT_PATCH, bevel=0.0012, segments=1, rot_xyz=(0.0, 0.0, -0.18 if sx > 0 else 0.18))
    # Side helmet mounted tactical flashlight on right ARC rail
    b.add_cyl((0.132, 0.194, -0.010), (0.132, 0.194, 0.072), 0.011, 0.013, segs=10, color=C_DARK, mat_id=MAT_GUNMET)
    b.add_box((0.0, 0.166, -0.144), (0.056, 0.030, 0.024), C_POUCH, MAT_POLYMER, bevel=0.008, segments=1)
    b.add_box((0.0, 0.218, -0.138), (0.045, 0.019, 0.003), C_PATCH, MAT_PATCH, bevel=0.0012, segments=1)
    b.add_box((0.0, 0.296, -0.046), (0.022, 0.012, 0.030), C_DARK, MAT_POLYMER, bevel=0.003, segments=1)

    # Peltor ComTac active hearing protection earcups + rail mount arms + boom mic
    for sx in (-0.114, 0.114):
        b.add_subsurf_box((sx, 0.124, -0.004), (0.024, 0.042, 0.034), C_POUCH, MAT_POLYMER, levels=1)
        b.add_cyl((sx * 1.06, 0.136, -0.004), (sx * 1.08, 0.184, 0.002), 0.0045, 0.0045, segs=6, color=C_DARK, mat_id=MAT_STEEL)
    _add_limb_loft(b, [
        ((-0.112, 0.112, 0.022), 0.004, 0.004),
        ((-0.086, 0.088, 0.088), 0.004, 0.004),
        ((-0.032, 0.084, 0.122), 0.007, 0.007),
    ], C_DARK, MAT_POLYMER, segs=6, subsurf=0, cloth_amp=0.0)

    # Wilcox L4G24 NVG Shroud + Dual PVS-31 Binocular Night Vision Tubes (flipped semi-up)
    b.add_box((0.0, 0.222, 0.138), (0.034, 0.028, 0.014), C_DARK, MAT_GUNMET, bevel=0.003, segments=1)
    b.add_box((0.0, 0.246, 0.152), (0.058, 0.012, 0.018), C_DARK, MAT_GUNMET, bevel=0.003, segments=1, rot_xyz=(-0.38, 0, 0))
    for nx in (-0.036, 0.036):
        b.add_cyl((nx, 0.258, 0.120), (nx, 0.240, 0.180), 0.0155, 0.0180, segs=12, color=C_DARK, mat_id=MAT_POLYMER)
        b.add_cyl((nx, 0.240, 0.178), (nx, 0.238, 0.186), 0.014, 0.014, segs=12, color=C_NVG_LENS, mat_id=MAT_GLASS)
        # Bungee retention cord from ARC rail to NVG arm
        b.add_cyl((nx * 3.2, 0.194, 0.068), (nx * 1.1, 0.244, 0.152), 0.0028, 0.0028, segs=5, color=C_CARRIER, mat_id=MAT_POLYMER)

    # Wraparound smoked ballistic Oakley goggles with sculpted nose-bridge cutout
    goggle_rings = [
        ((-0.092, 0.148, 0.088), 0.010, 0.024, (0,  0.68, 0)),
        ((-0.048, 0.150, 0.128), 0.010, 0.027, (0,  0.26, 0)),
        (( 0.000, 0.154, 0.140), 0.010, 0.020, (0,  0.00, 0)),
        (( 0.048, 0.150, 0.128), 0.010, 0.027, (0, -0.26, 0)),
        (( 0.092, 0.148, 0.088), 0.010, 0.024, (0, -0.68, 0)),
    ]
    b.add_organic_loft(goggle_rings, segs=8, color=C_DARK, mat_id=MAT_POLYMER, subsurf_levels=0, smooth_deg=75.0)
    lens_rings = [
        ((-0.078, 0.148, 0.106), 0.008, 0.020, (0,  0.48, 0)),
        (( 0.000, 0.152, 0.146), 0.008, 0.017, (0,  0.00, 0)),
        (( 0.078, 0.148, 0.106), 0.008, 0.020, (0, -0.48, 0)),
    ]
    b.add_organic_loft(lens_rings, segs=8, color=C_LENS, mat_id=MAT_GLASS, subsurf_levels=0, smooth_deg=85.0)
    return b.export(os.path.join(OUT_DIR, "op_head.snapmesh"), bvh_ao=True, ao_rays=20, ao_max_dist=0.35, ao_strength=0.60)


def build_op_uarm(side=1.0, name="op_uarm_r"):
    """Muscular deltoid-to-bicep tactical combat sleeve (origin at shoulder joint, zero detached hotdog look!)."""
    b = SnapMeshBuilder(world_ao_mode=False)
    # Shoulder dome tapers inward toward torso (-side*X) so it bridges seamlessly into the trapezius yoke!
    rings = [
        ((-side * 0.028,  0.054, 0.000), 0.078, 0.076, (0, 0, 0), None),
        ((-side * 0.010,  0.006, 0.002), 0.096, 0.092, (0, 0, 0), _limb_muscle_profile(0.06, 0.06)),
        (( 0.000,        -0.095, 0.004), 0.084, 0.082, (0, 0, 0), _limb_muscle_profile(0.08, 0.05)),
        (( 0.000,        -0.205, 0.002), 0.072, 0.070, (0, 0, 0), None),
        (( 0.000,        -0.292, 0.000), 0.066, 0.064, (0, 0, 0), None),
        (( 0.000,        -0.326, 0.000), 0.048, 0.048, (0, 0, 0), None),
    ]
    b.add_organic_loft(rings, segs=14, color=C_SLEEVE, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0042, cloth_freq=22.0, smooth_deg=88.0)
    # Angled Crye bicep zipper pocket + flush MAT_PATCH Velcro IFF strip
    b.add_subsurf_box((side * 0.064, -0.068, 0.006), (0.020, 0.056, 0.044), C_POUCH, MAT_CLOTH, levels=1)
    b.add_box((side * 0.085, -0.062, 0.006), (0.003, 0.034, 0.032), C_PATCH, MAT_PATCH, bevel=0.0012, segments=1)
    return b.export(os.path.join(OUT_DIR, f"{name}.snapmesh"), bvh_ao=True, ao_rays=18, ao_max_dist=0.30, ao_strength=0.58)


def build_op_farm(side=1.0, name="op_farm_r"):
    """Muscular tapered forearm + Crye elbow pad + rolled Velcro cuff + sculpted 5-finger tactical glove."""
    b = SnapMeshBuilder(world_ao_mode=False)
    rings = [
        ((0.0,  0.034, 0.000), 0.054, 0.054, (0, 0, 0), None),
        ((0.0,  0.000, 0.000), 0.070, 0.068, (0, 0, 0), None),
        ((0.0, -0.085, 0.004), 0.066, 0.062, (0, 0, 0), _limb_muscle_profile(0.06, 0.06)),
        ((0.0, -0.185, 0.002), 0.052, 0.046, (0, 0, 0), None),
        ((0.0, -0.214, 0.000), 0.055, 0.048, (0, 0, 0), None),  # stitched cuff flare
        ((0.0, -0.228, 0.000), 0.038, 0.032, (0, 0, 0), None),
    ]
    b.add_organic_loft(rings, segs=14, color=C_SLEEVE, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0038, cloth_freq=22.0, smooth_deg=88.0)
    # Flush rear elbow reinforcement pad
    b.add_subsurf_box((0.0, -0.012, -0.062), (0.040, 0.046, 0.016), C_DARK, MAT_POLYMER, levels=1)
    # Wrist gauntlet bridge into sculpted 5-finger tactical glove
    b.add_cyl((0.0, -0.218, 0.0), (0.0, -0.268, 0.0), 0.030, 0.028, segs=12, color=C_GLOVE, mat_id=MAT_CLOTH)
    if side < 0.0:
        b.add_cyl((0.0, -0.236, 0.0), (0.0, -0.252, 0.0), 0.032, 0.032, segs=12, color=C_KNUCKLE, mat_id=MAT_POLYMER)
        b.add_cyl((-0.024, -0.244, 0.006), (-0.036, -0.244, 0.008), 0.012, 0.011, segs=10, color=C_DARK, mat_id=MAT_POLYMER)
    _add_3p_gloved_hand(b, wrist_y=-0.265, side=side)
    return b.export(os.path.join(OUT_DIR, f"{name}.snapmesh"), bvh_ao=True, ao_rays=18, ao_max_dist=0.28, ao_strength=0.58)


def build_op_thigh():
    """Sculpted muscular BDU combat trouser thigh with bloused fabric folds & reinforced cargo pocket panels."""
    b = SnapMeshBuilder(world_ao_mode=False)
    rings = [
        ((0.0,  0.072, 0.000), 0.098, 0.096, (0, 0, 0), None),
        ((0.0,  0.000, 0.000), 0.124, 0.120, (0, 0, 0), _limb_muscle_profile(0.08, 0.08)),
        ((0.0, -0.145, 0.008), 0.118, 0.114, (0, 0, 0), _limb_muscle_profile(0.10, 0.07)),
        ((0.0, -0.295, 0.006), 0.104, 0.098, (0, 0, 0), _limb_muscle_profile(0.06, 0.04)),
        ((0.0, -0.410, 0.002), 0.092, 0.088, (0, 0, 0), None),  # bloused knee fold
        ((0.0, -0.460, 0.000), 0.064, 0.064, (0, 0, 0), None),
    ]
    b.add_organic_loft(rings, segs=14, color=C_PANT, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0058, cloth_freq=20.0, smooth_deg=88.0)
    # Sculpted symmetric Crye front/side cargo pocket panels + angled top flap seam
    b.add_subsurf_box((0.0, -0.185, 0.012), (0.116, 0.078, 0.066), C_PANT_DK, MAT_CLOTH, levels=1, crease_amp=0.003)
    b.add_subsurf_box((0.0, -0.116, 0.014), (0.104, 0.014, 0.060), C_CARRIER, MAT_CLOTH, levels=1)
    return b.export(os.path.join(OUT_DIR, "op_thigh.snapmesh"), bvh_ao=True, ao_rays=18, ao_max_dist=0.30, ao_strength=0.58)


def build_op_shin():
    """Bloused BDU combat calf + flush integrated Crye AirFlex kneepad (ZERO hovering plastic straps!)."""
    b = SnapMeshBuilder(world_ao_mode=False)
    rings = [
        ((0.0,  0.042, 0.000), 0.074, 0.074, (0, 0, 0), None),
        ((0.0,  0.000, 0.004), 0.094, 0.092, (0, 0, 0), None),
        ((0.0, -0.115, 0.000), 0.096, 0.094, (0, 0, 0), _limb_muscle_profile(0.02, 0.12)),  # gastrocnemius calf curve
        ((0.0, -0.265, -0.004), 0.084, 0.082, (0, 0, 0), None),
        ((0.0, -0.365, -0.002), 0.082, 0.082, (0, 0, 0), None),  # bloused trouser cuff over boot collar
        ((0.0, -0.398, -0.004), 0.062, 0.062, (0, 0, 0), None),
    ]
    b.add_organic_loft(rings, segs=14, color=C_PANT, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0055, cloth_freq=22.0, smooth_deg=88.0)
    # Integrated Crye AirFlex knee pad seated FLUSH in recessed Cordura surround (no floating strap!)
    b.add_subsurf_box((0.0, -0.008, 0.080), (0.068, 0.076, 0.022), C_PANT_DK, MAT_CLOTH, levels=1, crease_amp=0.001)
    b.add_subsurf_box((0.0, -0.008, 0.092), (0.054, 0.062, 0.018), C_DARK, MAT_POLYMER, levels=1, crease_amp=0.001)
    # Lower ankle calf utility pocket
    b.add_subsurf_box((0.0, -0.280, 0.000), (0.088, 0.048, 0.044), C_PANT_DK, MAT_CLOTH, levels=1)
    return b.export(os.path.join(OUT_DIR, "op_shin.snapmesh"), bvh_ao=True, ao_rays=18, ao_max_dist=0.30, ao_strength=0.58)


def build_op_boot():
    """Detailed Lowa Zephyr desert tactical combat boot: laced vamp, heel counter, toe cap & lugged Vibram sole."""
    b = SnapMeshBuilder(world_ao_mode=False)
    boot_rings = [
        ((0.0,  0.064, -0.004), 0.066, 0.068, (0, 0, 0), None),
        ((0.0,  0.010,  0.008), 0.070, 0.082, (0, 0, 0), None),
        ((0.0, -0.034,  0.056), 0.076, 0.136, (0, 0, 0), None),
    ]
    b.add_organic_loft(boot_rings, segs=14, color=C_BOOT, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0012, smooth_deg=82.0)
    # Suede/Cordura padded ankle collar & laced tongue ridges
    for ly, lz in ((0.036, 0.062), (0.018, 0.072), (0.000, 0.086), (-0.014, 0.104)):
        b.add_cyl((-0.024, ly, lz), (0.024, ly, lz), 0.0045, 0.0045, segs=6, color=C_CARRIER, mat_id=MAT_CLOTH)
    # Molded rubber stability exoskeleton frame + reinforced toe bumper + heel counter
    b.add_box((0.0, -0.040, 0.184), (0.054, 0.024, 0.026), C_SOLE, MAT_POLYMER, bevel=0.008, segments=1)
    b.add_box((0.0, -0.032, -0.068), (0.062, 0.030, 0.022), C_CARRIER, MAT_POLYMER, bevel=0.006, segments=1)
    # Thick lugged Vibram midsole + outsole resting cleanly at y = -0.075m!
    b.add_box((0.0, -0.054, 0.058), (0.074, 0.012, 0.138), C_CARRIER, MAT_POLYMER, bevel=0.004, segments=1)
    b.add_box((0.0, -0.066, 0.058), (0.076, 0.009, 0.142), C_SOLE, MAT_POLYMER, bevel=0.003, segments=1)
    return b.export(os.path.join(OUT_DIR, "op_boot.snapmesh"), bvh_ao=True, ao_rays=16, ao_max_dist=0.25, ao_strength=0.55)


def build_op_weapons():
    """4 crisp 3rd-person weapon silhouettes, each with origin at right-hand pistol grip, +Z forward."""
    # 1. M4A1 SOPMOD Carbine
    b = SnapMeshBuilder(world_ao_mode=False)
    b.add_box((0.0, 0.068, 0.072), (0.024, 0.038, 0.115), C_GUN, MAT_GUNMET, bevel=0.005, segments=1)
    b.add_box((0.0, 0.000, 0.000), (0.017, 0.055, 0.022), C_DARK, MAT_POLYMER, bevel=0.004, segments=1, rot_xyz=(-0.30, 0, 0))
    b.add_cyl((0.0, 0.076, -0.042), (0.0, 0.076, -0.190), 0.016, 0.016, segs=8, color=C_DARK, mat_id=MAT_GUNMET)
    b.add_box((0.0, 0.056, -0.172), (0.024, 0.054, 0.078), C_POUCH, MAT_POLYMER, bevel=0.008, segments=1)
    b.add_box((0.0, 0.070,  0.260), (0.026, 0.028, 0.105), C_TAN, MAT_POLYMER, bevel=0.004, segments=1)
    b.add_box((0.0, 0.108,  0.295), (0.018, 0.014, 0.042), C_POUCH, MAT_POLYMER, bevel=0.003, segments=1)
    b.add_cyl((0.0, 0.072,  0.360), (0.0, 0.072,  0.545), 0.011, 0.010, segs=8, color=C_DARK, mat_id=MAT_GUNMET)
    b.add_cyl((0.0, 0.072,  0.540), (0.0, 0.072,  0.590), 0.013, 0.013, segs=8, color=C_GUN, mat_id=MAT_GUNMET)
    b.add_box((0.0, -0.026, 0.122), (0.014, 0.078, 0.028), C_POUCH, MAT_GUNMET, bevel=0.004, segments=1, rot_xyz=(0.16, 0, 0))
    b.add_box((0.0, 0.120,  0.072), (0.022, 0.026, 0.048), C_DARK, MAT_GUNMET, bevel=0.004, segments=1)
    b.export(os.path.join(OUT_DIR, "op_weap_m4.snapmesh"), bvh_ao=True, ao_rays=10, ao_max_dist=0.30, ao_strength=0.45)

    # 2. UMP-45 SMG
    b = SnapMeshBuilder(world_ao_mode=False)
    b.add_box((0.0, 0.068, 0.085), (0.026, 0.044, 0.135), C_DARK, MAT_POLYMER, bevel=0.005, segments=1)
    b.add_box((0.0, 0.000, 0.000), (0.017, 0.052, 0.021), C_DARK, MAT_POLYMER, bevel=0.004, segments=1, rot_xyz=(-0.28, 0, 0))
    b.add_box((0.0, 0.062, -0.140), (0.018, 0.048, 0.088), C_DARK, MAT_POLYMER, bevel=0.005, segments=1)
    b.add_box((0.0, 0.066,  0.245), (0.022, 0.028, 0.068), C_GUN, MAT_POLYMER, bevel=0.004, segments=1)
    b.add_cyl((0.0, 0.066,  0.305), (0.0, 0.066,  0.395), 0.011, 0.011, segs=8, color=C_DARK, mat_id=MAT_GUNMET)
    b.add_box((0.0, -0.055, 0.142), (0.013, 0.095, 0.022), C_DARK, MAT_POLYMER, bevel=0.003, segments=1, rot_xyz=(0.06, 0, 0))
    b.add_box((0.0, 0.122,  0.082), (0.019, 0.020, 0.036), C_GUN, MAT_GUNMET, bevel=0.003, segments=1)
    b.export(os.path.join(OUT_DIR, "op_weap_ump45.snapmesh"), bvh_ao=True, ao_rays=10, ao_max_dist=0.30, ao_strength=0.45)

    # 3. CheyTac M200 Intervention .408 Sniper
    b = SnapMeshBuilder(world_ao_mode=False)
    b.add_box((0.0, 0.066, 0.110), (0.026, 0.040, 0.155), C_TAN, MAT_GUNMET, bevel=0.005, segments=1)
    b.add_box((0.0, 0.000, 0.000), (0.017, 0.054, 0.022), C_DARK, MAT_POLYMER, bevel=0.004, segments=1, rot_xyz=(-0.26, 0, 0))
    b.add_cyl((0.0, 0.072, -0.045), (0.0, 0.072, -0.245), 0.013, 0.013, segs=8, color=C_DARK, mat_id=MAT_GUNMET)
    b.add_box((0.0, 0.050, -0.230), (0.024, 0.054, 0.042), C_DARK, MAT_POLYMER, bevel=0.006, segments=1)
    b.add_cyl((0.0, 0.072,  0.260), (0.0, 0.072,  0.460), 0.024, 0.022, segs=10, color=C_TAN, mat_id=MAT_GUNMET)
    b.add_cyl((0.0, 0.072,  0.455), (0.0, 0.072,  0.790), 0.013, 0.012, segs=10, color=C_DARK, mat_id=MAT_GUNMET)
    b.add_box((0.0, 0.072,  0.805), (0.020, 0.018, 0.036), C_GUN, MAT_GUNMET, bevel=0.003, segments=1)
    b.add_cyl((0.0, 0.132,  0.045), (0.0, 0.132,  0.340), 0.020, 0.025, segs=10, color=C_DARK, mat_id=MAT_GUNMET)
    b.add_box((0.0, -0.020, 0.155), (0.015, 0.068, 0.038), C_DARK, MAT_GUNMET, bevel=0.004, segments=1)
    b.export(os.path.join(OUT_DIR, "op_weap_sniper.snapmesh"), bvh_ao=True, ao_rays=10, ao_max_dist=0.30, ao_strength=0.45)

    # 4. Desert Eagle .50 AE
    b = SnapMeshBuilder(world_ao_mode=False)
    b.add_box((0.0, 0.066, 0.062), (0.019, 0.026, 0.128), C_CHROME, MAT_STEEL, bevel=0.004, segments=1)
    b.add_box((0.0, 0.042, 0.052), (0.018, 0.016, 0.105), C_CHROME, MAT_STEEL, bevel=0.003, segments=1)
    b.add_box((0.0, -0.006, -0.004), (0.017, 0.056, 0.024), C_DARK, MAT_POLYMER, bevel=0.004, segments=1, rot_xyz=(-0.28, 0, 0))
    b.export(os.path.join(OUT_DIR, "op_weap_deagle.snapmesh"), bvh_ao=True, ao_rays=10, ao_max_dist=0.25, ao_strength=0.45)


def main():
    print("[Wave11] Exporting sculpted 14-bone 3rd-person operator skeleton & 4 3rd-person weapons...")
    build_op_pelvis()
    build_op_chest()
    build_op_head()
    build_op_uarm(side= 1.0, name="op_uarm_r")
    build_op_uarm(side=-1.0, name="op_uarm_l")
    build_op_farm(side= 1.0, name="op_farm_r")
    build_op_farm(side=-1.0, name="op_farm_l")
    build_op_thigh()
    build_op_shin()
    build_op_boot()
    build_op_weapons()
    print("[Wave11] All 14 sculpted 3rd-person operator + weapon meshes exported cleanly!")


if __name__ == "__main__":
    main()

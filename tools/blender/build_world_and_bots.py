"""
build_world_and_bots.py — Headless Blender 5.3+ hyper-realistic organic & architectural asset generator:
  1. static/assets/meshes/operator_torso.snapmesh  (Catmull-Clark subdivided anatomical operator + gear + M4)
  2. static/assets/meshes/operator_leg.snapmesh    (Catmull-Clark bloused tactical trouser + kneepad + boot)
  3. static/assets/meshes/oilyard_props.snapmesh   (Full architectural 12-zone Desert Oil-Yard + sculpted terrain,
                                                    corrugated containers, H-beams, T-walls, organic sandbags,
                                                    eroded sandstone rocks, 3D desert mesas & distant pumpjacks!)
100% clean-room original geometry for PLAY.SNAPSHOT (play.snapshot.show).
"""

import math
import os
import sys
from mathutils import Vector, noise

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from snapmesh_export import SnapMeshBuilder

OUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "static", "assets", "meshes"))
os.makedirs(OUT_DIR, exist_ok=True)

# Material IDs matching SnapWebGPU WGSL PBR shader & 8-layer 512x512 PBR texture arrays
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
MAT_GLASS   = 13
MAT_EMISS   = 20


# =============================================================================
# 1. ORGANIC CATMULL-CLARK SUBDIVIDED ANATOMICAL OPERATOR (UPPER + LOWER)
# =============================================================================
def _torso_profile(chest_bulge=0.0):
    def fn(th):
        # th=0 -> +X (right), th=pi/2 -> +Z (front/chest), th=-pi/2 -> -Z (back/spine)
        c, s = math.cos(th), math.sin(th)
        # Subtle chest pectoral definition on +Z and spine furrow on -Z
        pec = chest_bulge * max(0.0, s) * (0.65 + 0.35 * math.cos(2.0 * th))
        spine = -0.05 * max(0.0, -s) * (1.0 - abs(c))
        return (1.0 + pec + spine, 0.0, 0.0)
    return fn


def _head_profile(jaw_t=0.0):
    def fn(th):
        # Slight brow/nose projection forward (+Z) and tapered jaw
        s = math.sin(th)
        c = math.cos(th)
        nose = 0.09 * max(0.0, s) ** 3 * (1.0 - 0.6 * jaw_t)
        cheek = 0.04 * abs(c) * max(0.0, s)
        return (1.0 + nose + cheek, 0.0, 0.0)
    return fn


def _add_organic_limb(b, pts_radii, color, mat_id=MAT_CLOTH, segs=12, subsurf=1, cloth_amp=0.0045):
    """Build a continuous curved organic limb along 3D joint centers with tangent-aligned cross-sections."""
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
        # Rotate local +Y axis onto tangent t
        q = Vector((0.0, 1.0, 0.0)).rotation_difference(t)
        eul = q.to_euler('XYZ')
        rings.append((pos, rx, rz, (eul.x, eul.y, eul.z)))
    b.add_organic_loft(
        rings, segs=segs, color=color, mat_id=mat_id,
        cap_start=True, cap_end=True, subsurf_levels=subsurf,
        cloth_amp=cloth_amp, cloth_freq=22.0, fold_axis=1, smooth_deg=88.0,
    )


def build_operator_torso():
    """
    True Catmull-Clark subdivided anatomical special-forces operator upper body.
    Origin at hip center (y=0.72m world). Oriented +Z forward (mirrored to -Z on export).
    """
    b = SnapMeshBuilder(world_ao_mode=False)

    # Grounded realistic desert multicam / coyote / charcoal tactical palette (ZERO cartoon neon!)
    c_shirt   = (0.48, 0.43, 0.34)   # Arid coyote combat shirt with cloth creases
    c_sleeve  = (0.44, 0.39, 0.31)   # Slightly weathered ripstop sleeves
    c_carrier = (0.31, 0.25, 0.20)   # Coyote-umber Crye JPC plate carrier (crisp dark silhouette vs bright sand!)
    c_pouch   = (0.24, 0.21, 0.17)   # Cordura nylon pouches & MOLLE
    c_bala    = (0.16, 0.16, 0.15)   # Matte charcoal ripstop balaclava
    c_helm    = (0.30, 0.28, 0.23)   # Matte tan-olive FAST ballistic helmet
    c_dark    = (0.12, 0.13, 0.14)   # Anodized rails / gunmetal / gloves
    c_lens    = (0.06, 0.08, 0.10)   # Smoked reflective ballistic goggle polycarbonate (MAT_GLASS!)
    c_gun     = (0.13, 0.14, 0.16)   # Parkerized M4 Carbine
    c_skin    = (0.58, 0.44, 0.35)   # Subtle natural skin tone around eye bridge

    # 1. ANATOMICAL V-TAPER TORSO + WAIST + NECK COLLAR (Catmull-Clark + cloth folds!)
    torso_rings = [
        ((0.0, -0.02,  0.00), 0.165, 0.115, (0, 0, 0), _torso_profile(0.00)),  # Pelvis/hip
        ((0.0,  0.08,  0.00), 0.158, 0.112, (0, 0, 0), _torso_profile(0.02)),  # Athletic waist
        ((0.0,  0.20,  0.005),0.178, 0.126, (0, 0, 0), _torso_profile(0.05)),  # Mid ribcage
        ((0.0,  0.34,  0.010),0.208, 0.142, (0, 0, 0), _torso_profile(0.11)),  # Broad chest / pectorals
        ((0.0,  0.45,  0.005),0.222, 0.132, (0, 0, 0), _torso_profile(0.08)),  # Clavicle / shoulder shelf
        ((0.0,  0.52, -0.005),0.135, 0.095, (0, 0, 0), _torso_profile(0.00)),  # Trapezius slope
        ((0.0,  0.56, -0.005),0.082, 0.080, (0, 0, 0), None),                  # Combat shirt collar
    ]
    b.add_organic_loft(
        torso_rings, segs=18, color=c_shirt, mat_id=MAT_CLOTH,
        subsurf_levels=1, cloth_amp=0.0055, cloth_freq=18.0, smooth_deg=88.0,
    )

    # 2. BATTLE BELT + COBRA BUCKLE + DUMP POUCH + DROP-LEG HOLSTER
    belt_rings = [
        ((0.0, 0.00, 0.0), 0.180, 0.128, (0, 0, 0)),
        ((0.0, 0.035,0.0), 0.185, 0.132, (0, 0, 0)),
        ((0.0, 0.070,0.0), 0.180, 0.128, (0, 0, 0)),
    ]
    b.add_organic_loft(belt_rings, segs=18, color=c_pouch, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.002)
    b.add_box((0.0, 0.035, 0.136), (0.032, 0.022, 0.010), c_dark, MAT_GUNMET, bevel=0.004)  # Cobra buckle
    b.add_subsurf_box((0.195, -0.02, 0.015), (0.036, 0.072, 0.055), c_dark, MAT_CLOTH, levels=1, crease_amp=0.002)  # Holster
    b.add_subsurf_box((-0.14, 0.01, -0.115), (0.055, 0.068, 0.042), c_pouch, MAT_CLOTH, levels=1, crease_amp=0.004) # Dump pouch

    # 3. SCULPTED CRYE JPC BALLISTIC PLATE CARRIER + 3D MOLLE + ANGLED MAG POUCHES + HYDRATION PACK
    # Front & Back contoured SAPI ballistic plates (Catmull-Clark subdivided!)
    b.add_subsurf_box((0.0, 0.31,  0.145), (0.142, 0.168, 0.034), c_carrier, MAT_CLOTH, levels=2, rot_xyz=(-0.05, 0, 0), crease_amp=0.003)
    b.add_subsurf_box((0.0, 0.32, -0.138), (0.145, 0.175, 0.036), c_carrier, MAT_CLOTH, levels=2, rot_xyz=( 0.04, 0, 0), crease_amp=0.003)
    # Contoured cummerbund side bands wrapping ribcage
    b.add_subsurf_box((-0.178, 0.24, 0.0), (0.042, 0.075, 0.132), c_carrier, MAT_CLOTH, levels=1, crease_amp=0.002)
    b.add_subsurf_box(( 0.178, 0.24, 0.0), (0.042, 0.075, 0.132), c_carrier, MAT_CLOTH, levels=1, crease_amp=0.002)
    # Padded shoulder straps curving over trapezius
    for sx in (-0.118, 0.118):
        _add_organic_limb(b, [
            ((sx, 0.44,  0.115), 0.036, 0.014),
            ((sx, 0.50,  0.045), 0.038, 0.016),
            ((sx, 0.50, -0.045), 0.038, 0.016),
            ((sx, 0.44, -0.115), 0.036, 0.014),
        ], c_carrier, MAT_CLOTH, segs=8, subsurf=1, cloth_amp=0.0015)
    # Triple 5.56 STANAG mag pouches on front plate + exposed curved magazine tops
    for px in (-0.088, 0.0, 0.088):
        b.add_subsurf_box((px, 0.225, 0.184), (0.036, 0.068, 0.028), c_pouch, MAT_CLOTH, levels=1, crease_amp=0.002)
        b.add_box((px, 0.295, 0.182), (0.025, 0.024, 0.014), c_dark, MAT_GUNMET, bevel=0.003)  # Mag pull tab
    # Admin Velcro panel + PTT comms box on upper chest
    b.add_subsurf_box((0.0, 0.395, 0.178), (0.085, 0.042, 0.016), c_pouch, MAT_CLOTH, levels=1, crease_amp=0.0015)
    b.add_box((-0.105, 0.415, 0.165), (0.022, 0.034, 0.018), c_dark, MAT_GUNMET, bevel=0.004)  # PTT unit
    # Sculpted tactical assault hydration pack on back + PRC-152 whip antenna
    b.add_subsurf_box((0.0, 0.31, -0.205), (0.128, 0.175, 0.056), c_pouch, MAT_CLOTH, levels=2, crease_amp=0.006, crease_freq=14.0)
    b.add_cyl((-0.145, 0.45, -0.175), (-0.175, 0.88, -0.205), 0.0045, 0.0025, segs=6, color=c_dark, mat_id=MAT_GUNMET)

    # 4. ANATOMICAL NECK + SCULPTED BALACLAVA HEAD + HIGH-CUT FAST BALLISTIC HELMET
    head_rings = [
        ((0.0, 0.55,  0.000), 0.064, 0.064, (0, 0, 0), None),
        ((0.0, 0.61,  0.005), 0.066, 0.072, (0, 0, 0), None),
        ((0.0, 0.66,  0.018), 0.078, 0.095, (0, 0, 0), _head_profile(0.9)),  # Jaw / chin
        ((0.0, 0.72,  0.016), 0.094, 0.108, (0, 0, 0), _head_profile(0.4)),  # Cheekbones / nose bridge
        ((0.0, 0.78,  0.008), 0.102, 0.118, (0, 0, 0), _head_profile(0.1)),  # Brow
        ((0.0, 0.84, -0.002), 0.098, 0.114, (0, 0, 0), None),                # Cranium
        ((0.0, 0.885,-0.008), 0.062, 0.074, (0, 0, 0), None),                # Crown
    ]
    b.add_organic_loft(
        head_rings, segs=16, color=c_bala, mat_id=MAT_CLOTH,
        subsurf_levels=1, cloth_amp=0.0022, cloth_freq=26.0, smooth_deg=88.0,
    )
    # Subtle skin strip visible behind smoked ballistic goggles
    b.add_subsurf_box((0.0, 0.755, 0.108), (0.062, 0.022, 0.016), c_skin, MAT_CLOTH, levels=1)

    # High-Cut Sculpted OPS-CORE / FAST Ballistic Helmet Shell (smooth organic curvature!)
    helm_rings = [
        ((0.0, 0.765, -0.018), 0.122, 0.136, (-0.10, 0, 0), None),  # High-cut rim above ears
        ((0.0, 0.805, -0.012), 0.128, 0.144, (-0.06, 0, 0), None),  # Mid shell
        ((0.0, 0.855, -0.006), 0.122, 0.138, ( 0.00, 0, 0), None),  # Upper dome
        ((0.0, 0.895, -0.006), 0.092, 0.108, ( 0.00, 0, 0), None),  # Crown
        ((0.0, 0.918, -0.008), 0.042, 0.052, ( 0.00, 0, 0), None),  # Apex
    ]
    b.add_organic_loft(helm_rings, segs=18, color=c_helm, mat_id=MAT_STEEL, subsurf_levels=1, cloth_amp=0.0008, smooth_deg=88.0)
    # Side ARC Accessory Rails + Rear Counterweight Battery Pack
    for sx in (-0.126, 0.126):
        b.add_box((sx, 0.795, 0.012), (0.010, 0.016, 0.072), c_dark, MAT_GUNMET, bevel=0.003)
    b.add_subsurf_box((0.0, 0.775, -0.145), (0.055, 0.032, 0.024), c_pouch, MAT_CLOTH, levels=1)  # Counterweight

    # Peltor ComTac Tactical Ear-Pro Headset + Curved Boom Mic!
    for sx in (-0.118, 0.118):
        b.add_subsurf_box((sx, 0.735, -0.006), (0.024, 0.044, 0.036), c_pouch, MAT_GUNMET, levels=1)
    _add_organic_limb(b, [
        ((-0.118, 0.722, 0.022), 0.004, 0.004),
        ((-0.092, 0.695, 0.088), 0.004, 0.004),
        ((-0.035, 0.692, 0.122), 0.006, 0.006),
    ], c_dark, MAT_GUNMET, segs=6, subsurf=0, cloth_amp=0.0)

    # Wilcox NVG Shroud + Dual-Tube Articulated Binocular NVGs (flipped up on helmet brow!)
    b.add_box((0.0, 0.838, 0.132), (0.034, 0.030, 0.018), c_dark, MAT_GUNMET, bevel=0.004)
    b.add_box((0.0, 0.868, 0.156), (0.052, 0.014, 0.018), c_dark, MAT_GUNMET, bevel=0.003)  # NVG bridge
    for nx in (-0.036, 0.036):
        b.add_cyl((nx, 0.862, 0.142), (nx, 0.905, 0.195), 0.019, 0.021, segs=12, color=c_dark, mat_id=MAT_GUNMET)
        b.add_cyl((nx, 0.903, 0.192), (nx, 0.910, 0.200), 0.016, 0.016, segs=12, color=(0.08, 0.16, 0.22), mat_id=MAT_GLASS)

    # Realistic Curved Smoked-Glass Ballistic Goggles (dark glossy reflective polycarbonate, NOT glowing orange!)
    goggle_rings = [
        ((-0.092, 0.758, 0.088), 0.012, 0.026, (0, 0.65, 0)),
        ((-0.052, 0.758, 0.126), 0.012, 0.028, (0, 0.25, 0)),
        (( 0.000, 0.760, 0.138), 0.012, 0.026, (0, 0.00, 0)),
        (( 0.052, 0.758, 0.126), 0.012, 0.028, (0,-0.25, 0)),
        (( 0.092, 0.758, 0.088), 0.012, 0.026, (0,-0.65, 0)),
    ]
    b.add_organic_loft(goggle_rings, segs=10, color=c_dark, mat_id=MAT_GUNMET, subsurf_levels=1, smooth_deg=70.0)
    lens_rings = [
        ((-0.076, 0.758, 0.106), 0.008, 0.020, (0, 0.45, 0)),
        (( 0.000, 0.760, 0.145), 0.008, 0.021, (0, 0.00, 0)),
        (( 0.076, 0.758, 0.106), 0.008, 0.020, (0,-0.45, 0)),
    ]
    b.add_organic_loft(lens_rings, segs=10, color=c_lens, mat_id=MAT_GLASS, subsurf_levels=1, smooth_deg=85.0)

    # 5. SCULPTED ANATOMICAL ARMS + ELBOW PADS + TACTICAL GLOVES (holding M4 Carbine naturally!)
    # Right arm (deltoid -> bicep -> bent elbow -> tapered forearm -> trigger hand)
    _add_organic_limb(b, [
        ((0.205, 0.455, -0.005), 0.076, 0.074),  # Deltoid cap
        ((0.255, 0.375,  0.025), 0.066, 0.064),  # Bicep
        ((0.275, 0.275,  0.085), 0.056, 0.056),  # Elbow
        ((0.228, 0.285,  0.195), 0.052, 0.050),  # Forearm
        ((0.180, 0.295,  0.275), 0.036, 0.034),  # Wrist cuff
    ], c_sleeve, MAT_CLOTH, segs=12, subsurf=1, cloth_amp=0.0045)
    b.add_subsurf_box((0.175, 0.295, 0.300), (0.036, 0.038, 0.044), c_dark, MAT_CLOTH, levels=1)  # Right gloved hand

    # Left arm (deltoid -> bicep -> elbow -> forearm reaching to Picatinny handguard -> support hand)
    _add_organic_limb(b, [
        ((-0.205, 0.455, -0.005), 0.076, 0.074),
        ((-0.245, 0.365,  0.065), 0.066, 0.064),
        ((-0.215, 0.275,  0.175), 0.056, 0.056),
        ((-0.055, 0.295,  0.345), 0.050, 0.048),
        (( 0.115, 0.312,  0.475), 0.036, 0.034),
    ], c_sleeve, MAT_CLOTH, segs=12, subsurf=1, cloth_amp=0.0045)
    b.add_subsurf_box((0.145, 0.318, 0.495), (0.036, 0.036, 0.045), c_dark, MAT_CLOTH, levels=1)  # Left gloved hand

    # 6. HIGH-DETAIL 3RD-PERSON M4A1 SOPMOD CARBINE
    gx = 0.168
    # Upper & lower receiver + pistol grip + SOPMOD crane stock
    b.add_box((gx, 0.345, 0.355), (0.024, 0.038, 0.115), c_gun, MAT_GUNMET, bevel=0.005)
    b.add_box((gx, 0.280, 0.282), (0.017, 0.055, 0.022), c_dark, MAT_CLOTH, bevel=0.004, rot_xyz=(-0.30, 0, 0))
    b.add_cyl((gx, 0.355, 0.240), (gx, 0.355, 0.095), 0.016, 0.016, segs=10, color=c_dark, mat_id=MAT_GUNMET)
    b.add_box((gx, 0.335, 0.115), (0.024, 0.052, 0.075), c_pouch, MAT_CLOTH, bevel=0.008)  # Crane stock
    # Quad-rail handguard + PEQ-15 laser module + vertical foregrip
    b.add_box((gx, 0.348, 0.540), (0.026, 0.028, 0.105), c_dark, MAT_GUNMET, bevel=0.004)
    b.add_box((gx, 0.386, 0.575), (0.018, 0.014, 0.042), c_pouch, MAT_CLOTH, bevel=0.003)  # Tan PEQ-15
    b.add_cyl((gx, 0.320, 0.515), (gx, 0.260, 0.515), 0.012, 0.011, segs=8, color=c_dark, mat_id=MAT_CLOTH)
    # Free-float barrel + gas block + A2 birdcage flash hider
    b.add_cyl((gx, 0.350, 0.640), (gx, 0.350, 0.820), 0.011, 0.010, segs=10, color=c_dark, mat_id=MAT_GUNMET)
    b.add_cyl((gx, 0.350, 0.815), (gx, 0.350, 0.865), 0.013, 0.013, segs=10, color=c_gun, mat_id=MAT_GUNMET)
    # Curved 30-rd STANAG magazine + EOTech holographic optic
    b.add_box((gx, 0.250, 0.405), (0.014, 0.078, 0.028), c_pouch, MAT_GUNMET, bevel=0.004, rot_xyz=(0.16, 0, 0))
    b.add_box((gx, 0.398, 0.355), (0.022, 0.026, 0.048), c_dark, MAT_GUNMET, bevel=0.004)

    return b.export(os.path.join(OUT_DIR, "operator_torso.snapmesh"))


def build_operator_leg():
    """
    Catmull-Clark subdivided bloused tactical combat trouser + Crye kneepad + sculpted desert combat boot.
    Origin at hip socket (y=0.72 world), extends cleanly down to y=-0.72 (ground).
    """
    b = SnapMeshBuilder(world_ao_mode=False)
    c_pant  = (0.47, 0.42, 0.33)   # Arid multicam combat trouser
    c_pad   = (0.18, 0.17, 0.15)   # Molded Crye kneepad
    c_boot  = (0.36, 0.29, 0.21)   # Suede desert combat boot
    c_sole  = (0.15, 0.14, 0.13)   # Lugged Vibram rubber outsole

    # 1. ORGANIC BLOUSED COMBAT TROUSER (hip -> muscular thigh -> knee -> bloused calf -> ankle cuff!)
    leg_rings = [
        ((0.0,  0.00,  0.000), 0.094, 0.092, (0, 0, 0)),  # Hip socket
        ((0.0, -0.11,  0.008), 0.092, 0.090, (0, 0, 0)),  # Upper thigh
        ((0.0, -0.24,  0.014), 0.082, 0.080, (0, 0, 0)),  # Lower thigh
        ((0.0, -0.34,  0.018), 0.068, 0.068, (0, 0, 0)),  # Knee joint
        ((0.0, -0.45,  0.002), 0.072, 0.072, (0, 0, 0)),  # Bloused calf
        ((0.0, -0.56, -0.006), 0.064, 0.064, (0, 0, 0)),  # Tapered lower shin
        ((0.0, -0.60, -0.004), 0.056, 0.056, (0, 0, 0)),  # Bloused boot cuff
    ]
    b.add_organic_loft(
        leg_rings, segs=14, color=c_pant, mat_id=MAT_CLOTH,
        subsurf_levels=1, cloth_amp=0.0055, cloth_freq=18.0, smooth_deg=88.0,
    )
    # Cargo pocket on outer thigh + Crye curved hard-shell kneepad
    b.add_subsurf_box((0.068, -0.18, 0.006), (0.026, 0.068, 0.052), (0.42, 0.37, 0.29), MAT_CLOTH, levels=1, crease_amp=0.003)
    b.add_subsurf_box((0.0, -0.34, 0.066), (0.054, 0.064, 0.026), c_pad, MAT_GUNMET, levels=2, crease_amp=0.001)

    # 2. SCULPTED DESERT COMBAT BOOT (curved ankle shaft + rounded toe cap + lugged Vibram sole)
    boot_rings = [
        ((0.0, -0.57, -0.002), 0.054, 0.056, (0, 0, 0)),
        ((0.0, -0.635, 0.012), 0.056, 0.072, (0, 0, 0)),
        ((0.0, -0.675, 0.048), 0.060, 0.112, (0, 0, 0)),
        ((0.0, -0.700, 0.052), 0.062, 0.118, (0, 0, 0)),
    ]
    b.add_organic_loft(boot_rings, segs=14, color=c_boot, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0015, smooth_deg=82.0)
    b.add_subsurf_box((0.0, -0.710, 0.052), (0.064, 0.016, 0.122), c_sole, MAT_CLOTH, levels=1)

    return b.export(os.path.join(OUT_DIR, "operator_leg.snapmesh"))


# =============================================================================
# 2. HYPER-REALISTIC ARCHITECTURAL HELPERS FOR DESERT OIL-YARD
# =============================================================================
W = lambda x, y, z: (x, y, -z)  # Convert world (x, y, z_south) -> exporter Z-mirrored coords


def add_ibeam(b, p0, p1, w=0.58, d=0.58, flange=0.09, web=0.09, color=(0.26, 0.28, 0.31), mat_id=MAT_STEEL):
    """Real H-profile structural steel I-beam (two flanges + central web, not a flat grey stick!)."""
    x0, y0, z0 = p0
    x1, y1, z1 = p1
    cx, cy, cz = (x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5
    hy = abs(y1 - y0) * 0.5
    if hy > 0.1:
        # Vertical H-beam column
        b.add_box(W(cx, cy, cz), (w * 0.5, hy, web * 0.5), color, mat_id, bevel=0.012, segments=1)
        b.add_box(W(cx, cy, cz - d * 0.5 + flange * 0.5), (w * 0.5, hy, flange * 0.5), color, mat_id, bevel=0.012, segments=1)
        b.add_box(W(cx, cy, cz + d * 0.5 - flange * 0.5), (w * 0.5, hy, flange * 0.5), color, mat_id, bevel=0.012, segments=1)
        # Concrete anchor pedestal + steel baseplate
        b.add_box(W(cx, y0 + 0.12, cz), (w * 0.62, 0.12, d * 0.62), (0.58, 0.54, 0.47), MAT_CONC, bevel=0.03)
        b.add_box(W(cx, y0 + 0.25, cz), (w * 0.56, 0.03, d * 0.56), (0.20, 0.21, 0.23), MAT_STEEL, bevel=0.008)


def add_ladder_mesh(b, x, z, y0, y1, width=0.60, face='S'):
    """Detailed industrial steel rung ladder with side stringers, stand-off brackets & anti-slip rungs."""
    c_steel = (0.25, 0.27, 0.30)
    c_rung  = (0.50, 0.44, 0.30)
    hw = width * 0.5
    if face in ('S', 'N'):
        b.add_cyl(W(x - hw, y0, z), W(x - hw, y1, z), 0.028, 0.028, segs=8, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(x + hw, y0, z), W(x + hw, y1, z), 0.028, 0.028, segs=8, color=c_steel, mat_id=MAT_STEEL)
        y = y0 + 0.30
        while y < y1 - 0.12:
            b.add_cyl(W(x - hw, y, z), W(x + hw, y, z), 0.016, 0.016, segs=8, color=c_rung, mat_id=MAT_STEEL)
            y += 0.34
    else:
        b.add_cyl(W(x, y0, z - hw), W(x, y1, z - hw), 0.028, 0.028, segs=8, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(x, y0, z + hw), W(x, y1, z + hw), 0.028, 0.028, segs=8, color=c_steel, mat_id=MAT_STEEL)
        y = y0 + 0.30
        while y < y1 - 0.12:
            b.add_cyl(W(x, y, z - hw), W(x, y, z + hw), 0.016, 0.016, segs=8, color=c_rung, mat_id=MAT_STEEL)
            y += 0.34


def add_flanged_pipe(b, p0, p1, radius=0.45, color=(0.50, 0.32, 0.21), mat_id=MAT_RUST):
    """Industrial cylindrical oil pipeline with bolted steel expansion collar flanges."""
    b.add_cyl(W(*p0), W(*p1), radius, radius, segs=20, color=color, mat_id=mat_id)
    dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
    length = math.hypot(dx, math.hypot(dy, dz))
    if length < 0.8:
        return
    steps = max(2, int(length / 2.8))
    for i in range(steps + 1):
        t = i / steps
        t0 = max(0.0, t - 0.018)
        t1 = min(1.0, t + 0.018)
        q0 = (p0[0] + dx * t0, p0[1] + dy * t0, p0[2] + dz * t0)
        q1 = (p0[0] + dx * t1, p0[1] + dy * t1, p0[2] + dz * t1)
        b.add_cyl(W(*q0), W(*q1), radius * 1.18, radius * 1.18, segs=20, color=(0.24, 0.25, 0.27), mat_id=MAT_STEEL)


def add_valve_wheel(b, center, axis='Z', radius=0.26, color=(0.62, 0.17, 0.13)):
    """Industrial spoked red refinery shutoff valve handwheel."""
    cx, cy, cz = center
    if axis == 'Z':
        b.add_cyl(W(cx, cy, cz - 0.18), W(cx, cy, cz), 0.032, 0.032, segs=8, color=(0.25, 0.26, 0.28), mat_id=MAT_STEEL)
        b.add_tube(W(cx, cy, cz - 0.025), W(cx, cy, cz + 0.025), radius, radius - 0.035, segs=16, color=color, mat_id=MAT_RUST)
        for a in (0.0, math.pi / 3.0, 2.0 * math.pi / 3.0):
            dx, dy = math.cos(a) * radius, math.sin(a) * radius
            b.add_cyl(W(cx - dx, cy - dy, cz), W(cx + dx, cy + dy, cz), 0.016, 0.016, segs=6, color=color, mat_id=MAT_RUST)
    else:
        b.add_cyl(W(cx - 0.18, cy, cz), W(cx, cy, cz), 0.032, 0.032, segs=8, color=(0.25, 0.26, 0.28), mat_id=MAT_STEEL)
        b.add_tube(W(cx - 0.025, cy, cz), W(cx + 0.025, cy, cz), radius, radius - 0.035, segs=16, color=color, mat_id=MAT_RUST)
        for a in (0.0, math.pi / 3.0, 2.0 * math.pi / 3.0):
            dz, dy = math.cos(a) * radius, math.sin(a) * radius
            b.add_cyl(W(cx, cy - dy, cz - dz), W(cx, cy + dy, cz + dz), 0.016, 0.016, segs=6, color=color, mat_id=MAT_RUST)


def add_corrugated_container(b, cx, cy, cz, hx, hy, hz, color, mat_id, hollow=False, open_doors_ns=False):
    """
    True 3D corrugated steel ISO shipping container with sculpted vertical ribs, corner posts,
    ISO twist-lock corner castings, structural header beams, and cargo doors with vertical locking rods!
    """
    c_frame = (color[0] * 0.78, color[1] * 0.78, color[2] * 0.78)
    c_lock  = (0.20, 0.21, 0.23)
    c_bar   = (0.52, 0.53, 0.55)
    long_z  = hz >= hx

    if hollow:
        # Hollow walk-through container (South Blue Container!)
        wall_t = 0.12
        b.add_box(W(cx - hx + wall_t * 0.5, cy, cz), (wall_t * 0.5, hy, hz), color, mat_id, bevel=0.015)
        b.add_box(W(cx + hx - wall_t * 0.5, cy, cz), (wall_t * 0.5, hy, hz), color, mat_id, bevel=0.015)
        b.add_box(W(cx, cy + hy - 0.09, cz), (hx, 0.09, hz), c_frame, mat_id, bevel=0.02)
        # Weathered plank steel floor inside hollow container
        b.add_box(W(cx, cy - hy + 0.03, cz), (hx - 0.10, 0.03, hz), (0.34, 0.30, 0.25), MAT_STEEL, bevel=0.005)
        if open_doors_ns:
            # Double steel cargo doors swung realistically open against outer walls!
            for sgn_z in (-1.0, 1.0):
                dz_hinge = cz + sgn_z * hz
                for sgn_x in (-1.0, 1.0):
                    b.add_box(
                        W(cx + sgn_x * (hx + 0.07), cy, dz_hinge - sgn_z * 0.65),
                        (0.045, hy - 0.14, 0.62), color, mat_id, bevel=0.012,
                        rot_xyz=(0, sgn_x * sgn_z * 0.12, 0),
                    )
    else:
        # Solid core recessed slightly so 3D corrugations cast crisp deep shadows!
        inset = 0.045
        b.add_box(W(cx, cy, cz), (hx - inset, hy - 0.04, hz - inset), color, mat_id, bevel=0.02)

    # Heavy structural perimeter corner posts & top/bottom ISO frame rails
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            b.add_box(W(cx + sx * (hx - 0.08), cy, cz + sz * (hz - 0.08)), (0.09, hy, 0.09), c_frame, mat_id, bevel=0.018)
            # ISO corner twist-lock castings (top & bottom)
            for sy in (-1.0, 1.0):
                b.add_box(W(cx + sx * (hx - 0.08), cy + sy * (hy - 0.09), cz + sz * (hz - 0.08)), (0.105, 0.105, 0.105), c_lock, MAT_STEEL, bevel=0.015)
    for sy in (-1.0, 1.0):
        y_rail = cy + sy * (hy - 0.08)
        b.add_box(W(cx - hx + 0.07, y_rail, cz), (0.08, 0.09, hz), c_frame, mat_id, bevel=0.015)
        b.add_box(W(cx + hx - 0.07, y_rail, cz), (0.08, 0.09, hz), c_frame, mat_id, bevel=0.015)
        b.add_box(W(cx, y_rail, cz - hz + 0.07), (hx, 0.09, 0.08), c_frame, mat_id, bevel=0.015)
        b.add_box(W(cx, y_rail, cz + hz - 0.07), (hx, 0.09, 0.08), c_frame, mat_id, bevel=0.015)

    # Real 3D vertical corrugated steel ribs along the long sides + roof!
    rib_step = 0.42
    if long_z:
        z = cz - hz + 0.34
        while z < cz + hz - 0.30:
            b.add_box(W(cx - hx + 0.02, cy, z), (0.042, hy - 0.18, 0.085), color, mat_id, bevel=0.015, segments=1)
            b.add_box(W(cx + hx - 0.02, cy, z), (0.042, hy - 0.18, 0.085), color, mat_id, bevel=0.015, segments=1)
            b.add_box(W(cx, cy + hy - 0.015, z), (hx - 0.16, 0.032, 0.085), c_frame, mat_id, bevel=0.010, segments=1)
            z += rib_step
        if not hollow:
            # Closed cargo door vertical steel locking bars on both ends
            for sgn_z in (-1.0, 1.0):
                z_end = cz + sgn_z * (hz + 0.01)
                for lx in (-0.42, -0.18, 0.18, 0.42):
                    b.add_cyl(W(cx + lx, cy - hy + 0.15, z_end), W(cx + lx, cy + hy - 0.15, z_end), 0.018, 0.018, segs=6, color=c_bar, mat_id=MAT_STEEL)
    else:
        x = cx - hx + 0.34
        while x < cx + hx - 0.30:
            b.add_box(W(x, cy, cz - hz + 0.02), (0.085, hy - 0.18, 0.042), color, mat_id, bevel=0.015, segments=1)
            b.add_box(W(x, cy, cz + hz - 0.02), (0.085, hy - 0.18, 0.042), color, mat_id, bevel=0.015, segments=1)
            b.add_box(W(x, cy + hy - 0.015, cz), (0.085, 0.032, hz - 0.16), c_frame, mat_id, bevel=0.010, segments=1)
            x += rib_step
        if not hollow:
            for sgn_x in (-1.0, 1.0):
                x_end = cx + sgn_x * (hx + 0.01)
                for lz in (-0.42, -0.18, 0.18, 0.42):
                    b.add_cyl(W(x_end, cy - hy + 0.15, cz + lz), W(x_end, cy + hy - 0.15, cz + lz), 0.018, 0.018, segs=6, color=c_bar, mat_id=MAT_STEEL)


def add_jersey_barrier(b, cx, cy, cz, hx, hy, hz, color=(0.64, 0.59, 0.50)):
    """Authentic sloped military concrete Jersey barrier with beveled foot & recessed lifting slots."""
    # Wide sloped base + narrow upper stem matching the exact collider footprint
    b.add_box(W(cx, cy - hy * 0.55, cz), (hx, hy * 0.45, hz), (color[0]*0.92, color[1]*0.92, color[2]*0.92), MAT_CONC, bevel=0.06, segments=2)
    b.add_box(W(cx, cy + hy * 0.15, cz), (hx * 0.96 if hx > hz else hx * 0.65, hy * 0.85, hz * 0.65 if hx > hz else hz * 0.96), color, MAT_CONC, bevel=0.08, segments=2)
    # Dark forklift/crane lifting slots near bottom
    b.add_box(W(cx, 0.10, cz), (hx * 0.25 if hx > hz else hx + 0.01, 0.08, hz + 0.01 if hx > hz else hz * 0.25), (0.18, 0.16, 0.14), MAT_CONC)


def add_military_crate(b, cx, cy, cz, hx, hy, hz, color=(0.35, 0.40, 0.27), mat_id=MAT_OLIVE):
    """Banded military supply crate with recessed wood/composite panels, corner steel brackets & pallet runners."""
    c_trim = (color[0] * 0.72, color[1] * 0.72, color[2] * 0.72)
    c_iron = (0.20, 0.21, 0.22)
    # Pallet skids underneath
    for sgn in (-0.65, 0.0, 0.65):
        if hx >= hz:
            b.add_box(W(cx + sgn * hx, 0.05, cz), (0.09, 0.05, hz * 0.96), (0.44, 0.34, 0.22), MAT_CONC, bevel=0.01)
        else:
            b.add_box(W(cx, 0.05, cz + sgn * hz), (hx * 0.96, 0.05, 0.09), (0.44, 0.34, 0.22), MAT_CONC, bevel=0.01)
    # Main recessed crate body + top lid overhang + perimeter battens + corner steel latches
    b.add_box(W(cx, cy + 0.03, cz), (hx - 0.05, hy - 0.05, hz - 0.05), color, mat_id, bevel=0.025)
    b.add_box(W(cx, cy + hy - 0.05, cz), (hx, 0.055, hz), c_trim, mat_id, bevel=0.02)
    b.add_box(W(cx, cy - hy + 0.13, cz), (hx, 0.055, hz), c_trim, mat_id, bevel=0.02)
    # Steel corner reinforcement brackets
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            b.add_box(W(cx + sx * (hx - 0.04), cy + 0.03, cz + sz * (hz - 0.04)), (0.06, hy - 0.04, 0.06), c_iron, MAT_STEEL, bevel=0.01)


def add_sandbag_cluster(b, cx, cz, count_x=3, rows=2, yaw=0.0):
    """Organic Catmull-Clark subdivided burlap sandbags sagging naturally over each other!"""
    c_bag = (0.60, 0.53, 0.40)
    ca, sa = math.cos(yaw), math.sin(yaw)
    for r in range(rows):
        n = count_x - (r % 2)
        for i in range(n):
            lx = (i - (n - 1) * 0.5) * 0.56
            ly = 0.11 + r * 0.19
            lz = (0.03 if (i + r) % 2 == 0 else -0.03)
            wx = cx + lx * ca - lz * sa
            wz = cz + lx * sa + lz * ca
            b.add_subsurf_box(
                W(wx, ly, wz), (0.29, 0.11, 0.16),
                (c_bag[0] * (0.94 + 0.08 * ((i + r) % 2)), c_bag[1] * (0.94 + 0.08 * ((i + r) % 2)), c_bag[2]),
                MAT_CLOTH, levels=2, rot_xyz=(0.04 * ((i % 2) - 0.5), -yaw + 0.05 * ((r % 2) - 0.5), 0.03 * ((i % 3) - 1)),
                crease_amp=0.016, crease_freq=9.5, smooth_deg=85.0,
            )


def add_concrete_building(b, cx, cz, hx, hy, hz, roof_y, door_face='N', win_face='W'):
    """Weathered industrial concrete refinery bunker with parapet coping, recessed blast door, barred window & HVAC!"""
    c_wall = (0.64, 0.58, 0.49)
    c_trim = (0.48, 0.44, 0.38)
    c_door = (0.25, 0.27, 0.29)
    c_dark = (0.14, 0.15, 0.16)
    # Main weathered concrete shell + concrete plinth base
    b.add_box(W(cx, hy, cz), (hx, hy, hz), c_wall, MAT_CONC, bevel=0.05, segments=2)
    b.add_box(W(cx, 0.18, cz), (hx + 0.06, 0.18, hz + 0.06), c_trim, MAT_CONC, bevel=0.03)
    # Overhanging concrete parapet roof slab + lip edge
    b.add_box(W(cx, roof_y, cz), (hx + 0.12, 0.12, hz + 0.12), (0.34, 0.35, 0.36), MAT_STEEL, bevel=0.03)
    # Recessed steel blast door frame + lever handle
    if door_face == 'N':
        dz = cz - hz - 0.02
        b.add_box(W(cx - 0.45, 1.05, dz), (0.56, 1.05, 0.08), c_dark, MAT_STEEL, bevel=0.015)
        b.add_box(W(cx - 0.45, 1.05, dz - 0.02), (0.46, 0.98, 0.04), c_door, MAT_STEEL, bevel=0.01)
        b.add_box(W(cx - 0.10, 1.02, dz - 0.06), (0.09, 0.025, 0.03), (0.68, 0.65, 0.56), MAT_BRASS, bevel=0.005)
    elif door_face == 'W':
        dx = cx - hx - 0.02
        b.add_box(W(dx, 1.05, cz + 0.25), (0.08, 1.05, 0.56), c_dark, MAT_STEEL, bevel=0.015)
        b.add_box(W(dx - 0.02, 1.05, cz + 0.25), (0.04, 0.98, 0.46), c_door, MAT_STEEL, bevel=0.01)
    # Security-barred observation window with dark reflective glass!
    if win_face == 'W':
        wx = cx - hx - 0.02
        b.add_box(W(wx, 1.55, cz - 0.2), (0.07, 0.42, 0.72), c_dark, MAT_STEEL, bevel=0.015)
        b.add_box(W(wx - 0.01, 1.55, cz - 0.2), (0.03, 0.34, 0.64), (0.07, 0.10, 0.13), MAT_GLASS)
        for bz in (-0.65, -0.42, -0.18, 0.05, 0.28):
            b.add_cyl(W(wx - 0.05, 1.20, cz + bz), W(wx - 0.05, 1.90, cz + bz), 0.012, 0.012, segs=6, color=c_dark, mat_id=MAT_STEEL)
    elif win_face == 'S':
        wz = cz + hz + 0.02
        b.add_box(W(cx + 0.25, 1.62, wz), (0.72, 0.42, 0.07), c_dark, MAT_STEEL, bevel=0.015)
        b.add_box(W(cx + 0.25, 1.62, wz + 0.01), (0.64, 0.34, 0.03), (0.07, 0.10, 0.13), MAT_GLASS)
        for bx in (-0.25, 0.0, 0.25, 0.50, 0.75):
            b.add_cyl(W(cx + bx, 1.28, wz + 0.05), W(cx + bx, 1.96, wz + 0.05), 0.012, 0.012, segs=6, color=c_dark, mat_id=MAT_STEEL)
    # Rooftop HVAC condenser unit + exhaust louver + conduit pipe
    b.add_box(W(cx + hx * 0.25, roof_y + 0.42, cz + hz * 0.15), (0.62, 0.34, 0.56), (0.48, 0.47, 0.44), MAT_STEEL, bevel=0.03)
    b.add_cyl(W(cx + hx * 0.25, roof_y + 0.76, cz + hz * 0.15), W(cx + hx * 0.25, roof_y + 0.80, cz + hz * 0.15), 0.36, 0.36, segs=14, color=c_dark, mat_id=MAT_GUNMET)
    b.add_cyl(W(cx - hx * 0.45, roof_y + 0.10, cz - hz * 0.35), W(cx - hx * 0.45, roof_y + 2.4, cz - hz * 0.35), 0.028, 0.016, segs=8, color=c_dark, mat_id=MAT_STEEL)


def add_pumpjack(b, cx, cz, yaw=0.0, scale=1.0):
    """Iconic distant desert oilfield nodding pumpjack outside compound perimeter!"""
    c_rust = (0.44, 0.26, 0.18)
    c_dark = (0.22, 0.23, 0.24)
    ca, sa = math.cos(yaw), math.sin(yaw)
    def P(lx, ly, lz):
        return W(cx + (lx * ca - lz * sa) * scale, ly * scale, cz + (lx * sa + lz * ca) * scale)
    # Concrete base pad
    b.add_box(P(0, 0.25, 0), (3.4 * scale, 0.25 * scale, 1.6 * scale), (0.56, 0.50, 0.42), MAT_CONC, rot_xyz=(0, -yaw, 0))
    # Sampson A-frame steel legs
    for sz in (-0.85, 0.85):
        b.add_cyl(P(-1.3, 0.4, sz), P(0.0, 5.2, sz * 0.35), 0.14 * scale, 0.11 * scale, segs=6, color=c_rust, mat_id=MAT_STEEL)
        b.add_cyl(P( 1.3, 0.4, sz), P(0.0, 5.2, sz * 0.35), 0.14 * scale, 0.11 * scale, segs=6, color=c_rust, mat_id=MAT_STEEL)
    # Tilted walking beam + curved horsehead
    b.add_cyl(P(-3.4, 4.3, 0.0), P(3.6, 6.2, 0.0), 0.26 * scale, 0.26 * scale, segs=8, color=c_dark, mat_id=MAT_STEEL)
    b.add_box(P(3.8, 5.6, 0.0), (0.55 * scale, 1.45 * scale, 0.38 * scale), c_rust, MAT_RUST, bevel=0.12, rot_xyz=(0, -yaw, 0.22))
    # Polished sucker rod dropping into wellhead
    b.add_cyl(P(4.2, 0.3, 0.0), P(4.2, 5.0, 0.0), 0.06 * scale, 0.06 * scale, segs=6, color=c_dark, mat_id=MAT_STEEL)
    # Rear counterweight crank + pitman arms
    b.add_cyl(P(-2.8, 1.6, -0.9), P(-2.8, 1.6, 0.9), 0.95 * scale, 0.95 * scale, segs=12, color=c_dark, mat_id=MAT_STEEL)
    b.add_cyl(P(-2.8, 1.8, 0.0), P(-3.2, 4.3, 0.0), 0.10 * scale, 0.10 * scale, segs=6, color=c_rust, mat_id=MAT_STEEL)


# =============================================================================
# 3. FULL HYPER-REALISTIC 12-ZONE DESERT OIL-YARD ARCHITECTURAL WORLD MESH
# =============================================================================
def build_oilyard_props():
    """
    100% architectural replacement for all SnapSim world colliders + sculpted desert terrain,
    eroded sandstone boulders, 3D exterior dunes & mesas, corrugated shipping containers, H-beams,
    beveled concrete T-walls, organic sandbags, refinery tower, pipelines, silos & fuel tanker!
    """
    b = SnapMeshBuilder(world_ao_mode=True)

    c_sand  = (0.76, 0.65, 0.50)
    c_conc  = (0.64, 0.59, 0.50)
    c_rust  = (0.54, 0.29, 0.18)
    c_red   = (0.54, 0.22, 0.16)
    c_blue  = (0.24, 0.37, 0.48)
    c_olive = (0.34, 0.40, 0.27)
    c_steel = (0.28, 0.30, 0.33)
    c_haz   = (0.78, 0.62, 0.14)
    c_silo  = (0.66, 0.59, 0.47)
    c_pipe  = (0.50, 0.33, 0.22)
    c_truck = (0.48, 0.41, 0.31)
    c_dark  = (0.14, 0.15, 0.16)

    # -------------------------------------------------------------------------
    # A. SCULPTED DESERT SAND PLAYABLE TERRAIN (56x56) + EXTERIOR 3D DUNES & MESAS!
    # -------------------------------------------------------------------------
    def yard_height(x, z_exp):
        zw = -z_exp
        # Subtle micro-relief (+/- 0.032m) so physics ground at y=0 stays exact while light catches sand ripples & ruts!
        rip = 0.018 * math.sin(x * 0.55 + zw * 0.35 + noise.noise(Vector((x * 0.18, zw * 0.18, 1.0))) * 2.5)
        n = noise.noise(Vector((x * 0.14, zw * 0.14, 2.7))) * 0.024
        # Soft wind-blown sand drifts piled near perimeter walls (|x|>18.2 or |z|>18.2)
        edge = max(0.0, max(abs(x), abs(zw)) - 18.0) / 2.2
        drift = min(0.24, edge * edge * 0.20) * (0.7 + 0.3 * noise.noise(Vector((x * 0.3, zw * 0.3, 4.1))))
        # Flatten concrete refinery pad directly under central tower
        r_tower = math.hypot(x, zw)
        pad_mask = min(1.0, max(0.0, (r_tower - 4.2) / 2.0))
        return -0.015 + (rip + n) * pad_mask + drift

    def yard_color(co, _n):
        x, zw = co.x, -co.z
        # Base warm desert sand with organic wind-swept ochre / alkali / gravel variation
        n1 = noise.noise(Vector((x * 0.11, zw * 0.11, 0.5)))
        n2 = noise.noise(Vector((x * 0.35, zw * 0.35, 3.2)))
        r = 0.77 + 0.07 * n1 + 0.04 * n2
        g = 0.66 + 0.06 * n1 + 0.03 * n2
        bl = 0.50 + 0.05 * n1 + 0.02 * n2
        # Dark oil-stained grime beneath central tower & around SE fuel tanker/silos!
        d_tower = math.hypot(x, zw)
        if d_tower < 5.2:
            oil = max(0.0, 1.0 - d_tower / 5.2) * (0.65 + 0.35 * n2)
            r *= (1.0 - 0.42 * oil); g *= (1.0 - 0.44 * oil); bl *= (1.0 - 0.42 * oil)
        d_tanker = math.hypot(x - 11.2, zw - 13.5)
        if d_tanker < 5.5:
            oil = max(0.0, 1.0 - d_tanker / 5.5) * 0.55
            r *= (1.0 - 0.38 * oil); g *= (1.0 - 0.40 * oil); bl *= (1.0 - 0.38 * oil)
        # Tire track ruts leading from NE Front Gate toward SE Fuel Tanker!
        for tx in (8.2, 9.8):
            dt = abs(x - tx)
            if dt < 0.55 and -18.0 < zw < 14.0:
                rut = (1.0 - dt / 0.55) * 0.22
                r *= (1.0 - rut); g *= (1.0 - rut * 1.05); bl *= (1.0 - rut * 1.1)
        return (min(1.0, max(0.18, r)), min(1.0, max(0.16, g)), min(1.0, max(0.12, bl)))

    b.add_terrain_grid(56, 56, -20.6, 20.6, -20.6, 20.6, yard_height, yard_color, mat_id=MAT_SAND, smooth_deg=85.0)

    # Surrounding 3D Desert Dunes & Jagged Arid Sandstone Mesas outside the ±20.5m compound walls!
    def mesa_height(x, z_exp):
        zw = -z_exp
        d_box = max(abs(x), abs(zw))
        if d_box < 20.2:
            return -1.4  # Tucked cleanly below playable floor
        t = min(1.0, max(0.0, (d_box - 21.5) / 28.0))
        dunes = 2.6 * t * (0.5 + 0.5 * noise.noise(Vector((x * 0.025, zw * 0.025, 1.2))))
        # Dramatic flat-topped arid desert mesas & ridges in the far horizon (48m .. 115m)!
        t_far = min(1.0, max(0.0, (d_box - 44.0) / 42.0))
        ridge = abs(noise.noise(Vector((x * 0.018 + 3.1, zw * 0.018 - 1.7, 5.4))))
        # Stepped sandstone strata plateau effect
        mesa = 24.0 * (t_far ** 1.35) * min(1.0, max(0.0, ridge * 1.85 - 0.15))
        mesa = math.floor(mesa / 4.5) * 3.2 + (mesa % 4.5) * 0.72 if mesa > 5.0 else mesa
        return -0.08 + dunes + mesa

    def mesa_color(co, n):
        # Warm sun-baked terracotta sandstone strata on steep mesa cliffs + golden desert sand dunes
        slope = 1.0 - max(0.0, n.y)
        strata = 0.5 + 0.5 * math.sin(co.y * 1.35 + noise.noise(co * 0.06) * 2.2)
        r = 0.74 - 0.14 * slope + 0.07 * strata
        g = 0.61 - 0.18 * slope + 0.04 * strata
        bl = 0.45 - 0.16 * slope + 0.02 * strata
        return (min(1.0, max(0.22, r)), min(1.0, max(0.18, g)), min(1.0, max(0.14, bl)))

    b.add_terrain_grid(44, 44, -115.0, 115.0, -115.0, 115.0, mesa_height, mesa_color, mat_id=MAT_SAND, smooth_deg=72.0)

    # 32 Sculpted Eroded Desert Sandstone Boulders & Rock Outcrops (corners, wall bases & exterior dunes!)
    rock_spots = [
        (-19.0, 0.22, -19.0, (0.95, 0.52, 0.78)), (-18.1, 0.15, -18.5, (0.52, 0.30, 0.46)),
        ( 18.8, 0.24, -18.8, (1.05, 0.56, 0.85)), ( 17.6, 0.14, -19.2, (0.48, 0.28, 0.45)),
        (-19.0, 0.22,  18.8, (0.92, 0.48, 0.82)), ( 19.0, 0.20,  18.9, (0.85, 0.44, 0.74)),
        (-19.1, 0.14,  -8.2, (0.58, 0.30, 0.65)), (-19.1, 0.16,   9.0, (0.62, 0.34, 0.55)),
        ( 19.1, 0.15,  -4.2, (0.55, 0.28, 0.62)), ( 19.0, 0.16,   7.5, (0.60, 0.32, 0.58)),
        ( -8.5, 0.14, -19.2, (0.64, 0.32, 0.48)), (  6.4, 0.15, -19.2, (0.72, 0.34, 0.50)),
        ( -6.8, 0.14,  19.1, (0.65, 0.30, 0.52)), (  5.4, 0.14,  19.1, (0.58, 0.28, 0.48)),
        # Large dramatic sandstone rock outcrops outside perimeter fence!
        (-30.0, 1.4, -28.0, (4.2, 2.4, 3.5)), ( 34.0, 1.8, -32.0, (5.0, 3.0, 4.2)),
        (-36.0, 1.6,  24.0, (4.6, 2.6, 3.8)), ( 32.0, 1.5,  30.0, (4.4, 2.4, 3.6)),
        (  0.0, 2.0, -44.0, (6.5, 3.6, 4.5)), ( 44.0, 2.2,   4.0, (5.2, 3.2, 4.8)),
        (-46.0, 2.0,  -4.0, (5.8, 3.0, 4.4)), ( -8.0, 1.8,  42.0, (5.4, 2.8, 4.0)),
    ]
    for idx, (rx, ry, rz, rads) in enumerate(rock_spots):
        b.add_sculpted_rock(W(rx, ry, rz), rads, (0.64, 0.53, 0.41), MAT_SAND, seed=idx * 1.37 + 0.5, subdiv=2, crag=0.34)

    # Distant Arid Oilfield Landmarks outside compound: 3 Nodding Pumpjacks + Flare Tower!
    add_pumpjack(b, -32.0, -34.0, yaw= 0.45, scale=1.25)
    add_pumpjack(b,  36.0, -26.0, yaw=-0.85, scale=1.18)
    add_pumpjack(b, -38.0,  16.0, yaw= 1.20, scale=1.15)
    # Distant refinery flare stack with subtle glowing orange flame tip
    b.add_cyl(W(42.0, 0.0, -42.0), W(42.0, 26.0, -42.0), 0.70, 0.42, segs=12, color=c_steel, mat_id=MAT_STEEL)
    b.add_sphere(W(42.0, 26.8, -42.0), (0.65, 1.25, 0.65), (1.0, 0.52, 0.14), MAT_EMISS, segs=10, rings=8)

    # -------------------------------------------------------------------------
    # B. PERIMETER CONCRETE T-WALL BLAST BARRIERS + Y-BRACKET SECURITY FENCE + FLOODLIGHTS
    # -------------------------------------------------------------------------
    # Build segmented military concrete T-walls around ±20.2m (with angled foot buttresses & expansion seams!)
    seg_len = 4.0
    for side in ('N', 'S', 'W', 'E'):
        for k in range(-5, 5):
            pos = (k + 0.5) * seg_len
            if side in ('N', 'S'):
                z_w = -20.2 if side == 'N' else 20.2
                sgn = 1.0 if side == 'N' else -1.0
                # Beveled T-wall vertical panel + inner sloped buttress footing + top hazard steel coping!
                b.add_box(W(pos, 2.50, z_w), (seg_len * 0.492, 2.50, 0.42), c_conc, MAT_CONC, bevel=0.045, segments=1)
                b.add_box(W(pos, 0.34, z_w + sgn * 0.48), (seg_len * 0.48, 0.34, 0.24), (0.56, 0.52, 0.44), MAT_CONC, bevel=0.06, segments=1)
                b.add_box(W(pos, 5.14, z_w), (seg_len * 0.495, 0.16, 0.50), c_haz, MAT_HAZARD, bevel=0.02, segments=1)
            else:
                x_w = -20.2 if side == 'W' else 20.2
                sgn = 1.0 if side == 'W' else -1.0
                b.add_box(W(x_w, 2.50, pos), (0.42, 2.50, seg_len * 0.492), c_conc, MAT_CONC, bevel=0.045, segments=1)
                b.add_box(W(x_w + sgn * 0.48, 0.34, pos), (0.24, 0.34, seg_len * 0.48), (0.56, 0.52, 0.44), MAT_CONC, bevel=0.06, segments=1)
                b.add_box(W(x_w, 5.14, pos), (0.50, 0.16, seg_len * 0.495), c_haz, MAT_HAZARD, bevel=0.02, segments=1)

    # Perimeter chain-link/barbed-wire security fence posts & taut steel wires on top of T-walls!
    for s in range(-18, 22, 4):
        for (px, pz) in ((s, -20.2), (s, 20.2), (-20.2, s), (20.2, s)):
            b.add_cyl(W(px, 5.25, pz), W(px, 7.15, pz), 0.042, 0.038, segs=6, color=c_steel, mat_id=MAT_STEEL)
    for ry in (5.95, 6.55, 7.10):
        b.add_cyl(W(-20.2, ry, -20.2), W( 20.2, ry, -20.2), 0.018, 0.018, segs=6, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(-20.2, ry,  20.2), W( 20.2, ry,  20.2), 0.018, 0.018, segs=6, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(-20.2, ry, -20.2), W(-20.2, ry,  20.2), 0.018, 0.018, segs=6, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W( 20.2, ry, -20.2), W( 20.2, ry,  20.2), 0.018, 0.018, segs=6, color=c_steel, mat_id=MAT_STEEL)

    # 4 Industrial Perimeter Floodlight Towers (corners of compound!)
    for (lx, lz) in ((-19.4, -19.4), (19.4, -19.4), (-19.4, 19.4), (19.4, 19.4)):
        b.add_cyl(W(lx, 0.0, lz), W(lx, 12.6, lz), 0.24, 0.14, segs=10, color=c_steel, mat_id=MAT_STEEL)
        b.add_box(W(lx, 12.7, lz), (1.05, 0.14, 0.18), c_steel, MAT_STEEL, bevel=0.02)
        for ox in (-0.65, 0.0, 0.65):
            b.add_box(W(lx + ox, 12.65, lz + (-0.20 if lz > 0 else 0.20)), (0.20, 0.14, 0.08), (1.0, 0.94, 0.78), MAT_EMISS)

    # -------------------------------------------------------------------------
    # C. ZONE 1: CENTRAL 3-TIER STEEL REFINERY TOWER (H-Beams, Decks, Smokestack, Guy-Wires!)
    # -------------------------------------------------------------------------
    # 4 Heavy Flanged H-Profile Steel I-Beam Corner Columns at (±3.0, ±3.0)
    for (cx, cz) in ((-3.0, -3.0), (3.0, -3.0), (-3.0, 3.0), (3.0, 3.0)):
        add_ibeam(b, (cx, 0.0, cz), (cx, 5.70, cz), w=0.62, d=0.62, flange=0.10, web=0.10, color=c_steel, mat_id=MAT_STEEL)

    # Under-tower concrete blast foundation piers & dark steel crawlspace ceiling slab (y=1.32..1.80)
    b.add_box(W(-1.8, 0.66, 0.0), (0.72, 0.66, 2.20), c_conc, MAT_CONC, bevel=0.06, segments=2)
    b.add_box(W( 1.8, 0.66, 0.0), (0.72, 0.66, 2.20), c_conc, MAT_CONC, bevel=0.06, segments=2)
    b.add_box(W( 0.0, 1.56, 0.0), (2.45, 0.24, 2.20), c_steel, MAT_STEEL, bevel=0.03)
    # Exposed steel joists under crawlspace ceiling
    for jz in (-1.6, -0.8, 0.0, 0.8, 1.6):
        b.add_box(W(0.0, 1.32, jz), (2.40, 0.05, 0.08), c_dark, MAT_STEEL)

    # Mid Wrap-Around Grated Platform (y=2.43..2.55) + structural edge fascia + guardrails!
    b.add_box(W(0.0, 2.43, 0.0), (3.35, 0.12, 3.35), c_steel, MAT_STEEL, bevel=0.025)
    # Mid-deck chest-high armored cover plates matching SnapSim colliders exactly!
    for (gx, gy, gz, ghx, ghy, ghz) in [
        (-2.1, 3.08, -3.25, 0.95, 0.52, 0.14),
        ( 2.1, 3.08, -3.25, 0.95, 0.52, 0.14),
        (-2.1, 3.08,  3.25, 0.95, 0.52, 0.14),
        ( 2.1, 3.08,  3.25, 0.95, 0.52, 0.14),
        ( 3.25, 3.08, -1.4, 0.14, 0.52, 1.55),
    ]:
        b.add_box(W(gx, gy, gz), (ghx, ghy, ghz), (0.31, 0.33, 0.36), MAT_STEEL, bevel=0.025)
        b.add_box(W(gx, gy + ghy + 0.02, gz), (ghx + 0.02, 0.03, ghz + 0.02), c_dark, MAT_STEEL, bevel=0.01)

    # Top Sniper Nest Deck (y=5.23..5.35) with hazard steel kickplate rim + corner shield plates!
    b.add_box(W(0.0, 5.23, 0.0), (3.15, 0.12, 3.15), c_haz, MAT_HAZARD, bevel=0.025)
    b.add_box(W(0.0, 5.34, 0.0), (2.98, 0.025, 2.98), (0.32, 0.34, 0.36), MAT_STEEL)
    for (gx, gy, gz, ghx, ghy, ghz) in [
        (-1.7, 5.85, -3.05, 1.15, 0.50, 0.12),
        ( 1.7, 5.85, -3.05, 1.15, 0.50, 0.12),
        (-3.05, 5.85,  0.0, 0.12, 0.50, 1.85),
        ( 3.05, 5.85,  0.0, 0.12, 0.50, 1.85),
    ]:
        b.add_box(W(gx, gy, gz), (ghx, ghy, ghz), (0.30, 0.32, 0.35), MAT_STEEL, bevel=0.025)

    # Diagonal Steel X-Bracing struts on all open tower bays + bolted corner gusset plates
    corners = [(-3.0, -3.0), (3.0, -3.0), (3.0, 3.0), (-3.0, 3.0)]
    for i in range(4):
        x0, z0 = corners[i]
        x1, z1 = corners[(i + 1) % 4]
        if i != 2:  # Keep south ladder clear
            b.add_cyl(W(x0, 2.65, z0), W(x1, 5.20, z1), 0.085, 0.085, segs=8, color=c_steel, mat_id=MAT_STEEL)
            b.add_cyl(W(x1, 2.65, z1), W(x0, 5.20, z0), 0.085, 0.085, segs=8, color=c_steel, mat_id=MAT_STEEL)
    # Top deck tubular safety posts & rails
    for (cx, cz) in [(-3.0,-3.0),(0.0,-3.0),(3.0,-3.0),(3.0,0.0),(3.0,3.0),(-3.0,3.0),(-3.0,0.0)]:
        b.add_cyl(W(cx, 5.38, cz), W(cx, 6.55, cz), 0.052, 0.048, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W(-3.0, 6.50, -3.0), W( 3.0, 6.50, -3.0), 0.042, 0.042, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W( 3.0, 6.50, -3.0), W( 3.0, 6.50,  3.0), 0.042, 0.042, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W(-3.0, 6.50, -3.0), W(-3.0, 6.50,  3.0), 0.042, 0.042, segs=8, color=c_steel, mat_id=MAT_STEEL)

    # Towering Rusted Multi-Section Refinery Smokestack (y=0..19.5m) + Guy-Wires + Red FAA Beacon!
    b.add_cyl(W(-1.05, 0.0, -1.05), W(-1.05, 18.8, -1.05), 0.74, 0.54, segs=22, color=c_rust, mat_id=MAT_RUST)
    b.add_cyl(W(-1.05, 18.2, -1.05), W(-1.05, 19.6, -1.05), 0.62, 0.62, segs=22, color=c_dark, mat_id=MAT_STEEL)
    for sy in (2.8, 6.0, 9.2, 12.4, 15.6):
        b.add_cyl(W(-1.05, sy, -1.05), W(-1.05, sy + 0.24, -1.05), 0.80 - sy * 0.01, 0.80 - sy * 0.01, segs=22, color=c_steel, mat_id=MAT_STEEL)
    # Red FAA aviation warning beacon on top of smokestack
    b.add_cyl(W(-1.05, 19.6, -1.05), W(-1.05, 20.4, -1.05), 0.03, 0.03, segs=6, color=c_dark, mat_id=MAT_STEEL)
    b.add_sphere(W(-1.05, 20.5, -1.05), 0.14, (1.0, 0.18, 0.10), MAT_EMISS, segs=8, rings=6)
    # Secondary exhaust stack + guy-wires anchoring smokestack to outer refinery structures!
    b.add_cyl(W(1.25, 2.5, -1.25), W(1.25, 12.2, -1.25), 0.34, 0.28, segs=16, color=c_steel, mat_id=MAT_STEEL)
    b.add_catenary(W(-1.05, 14.5, -1.05), W(-14.5, 5.2, -14.5), sag=0.55, radius=0.018, color=c_dark)
    b.add_catenary(W(-1.05, 14.5, -1.05), W( 14.5, 4.4,  14.5), sag=0.55, radius=0.018, color=c_dark)
    b.add_catenary(W(-1.05, 12.2, -1.05), W( 13.0, 5.2,  -7.8), sag=0.40, radius=0.016, color=c_dark)

    # Flush Industrial Steel Rung Ladders (Main South + East Maintenance)
    add_ladder_mesh(b, 0.0, 3.44, 0.0, 5.60, width=0.60, face='S')
    add_ladder_mesh(b, 3.44, 1.60, 0.0, 2.72, width=0.58, face='E')

    # -------------------------------------------------------------------------
    # D. ZONE 2 & 3: NORTH ELEVATED PIPELINE + WEST PIPE RAMP + NW OIL DERRICK
    # -------------------------------------------------------------------------
    # Smooth Large-Diameter West Exhaust Pipe Ramp (replaces blocky stepped stairs cleanly!)
    add_flanged_pipe(b, (-8.8, 0.36, 0.0), (-3.1, 2.40, 0.0), radius=0.54, color=c_rust, mat_id=MAT_RUST)
    for (px, py) in ((-7.6, 0.38), (-5.8, 0.92), (-4.0, 1.50)):
        b.add_box(W(px, py * 0.5, 0.0), (0.34, py * 0.5, 0.72), c_conc, MAT_CONC, bevel=0.04)
    # Bolted hazard intake collar where West Pipe joins Central Tower
    b.add_box(W(-3.35, 1.55, 0.0), (0.35, 0.95, 0.85), c_haz, MAT_HAZARD, bevel=0.03)
    add_valve_wheel(b, (-3.9, 1.85, 0.72), axis='Z', radius=0.28)

    # Elevated Northern Pipeline Catwalk (z=-12.8) + Tower Connector Bridge
    add_flanged_pipe(b, (-14.2, 2.22, -12.8), (13.6, 2.22, -12.8), radius=0.50, color=c_pipe, mat_id=MAT_RUST)
    b.add_box(W(-0.5, 2.48, -12.8), (13.8, 0.07, 0.66), c_steel, MAT_STEEL, bevel=0.015)  # Grated steel top walkway
    add_flanged_pipe(b, (0.0, 2.22, -12.8), (0.0, 2.22, -3.1), radius=0.46, color=c_pipe, mat_id=MAT_RUST)
    b.add_box(W(0.0, 2.48, -8.0), (0.62, 0.07, 4.9), c_steel, MAT_STEEL, bevel=0.015)
    add_valve_wheel(b, (-1.1, 2.25, -12.1), axis='Z', radius=0.26)
    add_valve_wheel(b, ( 6.5, 2.25, -12.1), axis='Z', radius=0.26)
    # Steel A-frame trestle legs with concrete footings under North Pipeline
    for px in (-10.0, -4.0, 2.0, 8.0, 12.6):
        b.add_cyl(W(px, 0.0, -13.35), W(px, 2.22, -12.8), 0.11, 0.09, segs=8, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(px, 0.0, -12.25), W(px, 2.22, -12.8), 0.11, 0.09, segs=8, color=c_steel, mat_id=MAT_STEEL)
        b.add_box(W(px, 0.14, -12.8), (0.34, 0.14, 0.72), c_conc, MAT_CONC, bevel=0.03)

    # NW Oil Derrick Elevated Corner Platform + Tunnel Support Walls + Smooth Sloped Ascent Pipe!
    b.add_box(W(-14.8, 2.30, -14.8), (3.0, 0.15, 2.6), c_steel, MAT_STEEL, bevel=0.03)
    b.add_box(W(-17.5, 1.15, -14.8), (0.35, 1.15, 2.5), c_steel, MAT_STEEL, bevel=0.03)
    b.add_box(W(-14.8, 1.15, -17.1), (2.9, 1.15, 0.35), c_conc, MAT_CONC, bevel=0.04)
    add_flanged_pipe(b, (-15.0, 0.32, -7.2), (-15.0, 2.22, -13.2), radius=0.50, color=c_pipe, mat_id=MAT_RUST)
    for (pz, py) in ((-8.6, 0.48), (-10.6, 1.05)):
        b.add_box(W(-15.0, py * 0.5, pz), (0.68, py * 0.5, 0.34), c_conc, MAT_CONC, bevel=0.03)
    # Derrick steel crane mast rising from NW platform
    for (dx, dz) in ((-16.8, -16.6), (-13.2, -16.6), (-16.8, -13.4), (-13.2, -13.4)):
        b.add_cyl(W(dx, 2.45, dz), W(-15.0, 9.8, -15.0), 0.10, 0.07, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_box(W(-15.0, 9.8, -15.0), (0.58, 0.28, 0.58), c_rust, MAT_RUST, bevel=0.04)

    # -------------------------------------------------------------------------
    # E. ZONE 4, 5 & 10: REAL 3D CORRUGATED STEEL SHIPPING CONTAINERS!
    # -------------------------------------------------------------------------
    # North solid Blue Container (x=-14.2, z=-3.6)
    add_corrugated_container(b, -14.2, 1.32, -3.6, 1.45, 1.32, 3.10, c_blue, MAT_BLUE, hollow=False)
    # South HOLLOW Walk-Through Blue Container (x=-14.2, z=4.4) with swung-open double cargo doors!
    add_corrugated_container(b, -14.2, 1.32,  4.4, 1.50, 1.32, 3.20, c_blue, MAT_BLUE, hollow=True, open_doors_ns=True)
    # SW Loading Dock Olive Container (x=-13.6, z=14.8)
    add_corrugated_container(b, -13.6, 1.32, 14.8, 3.60, 1.32, 1.35, c_olive, MAT_OLIVE, hollow=False)
    # East Red Shipping Container (x=14.6, z=1.8)
    add_corrugated_container(b,  14.6, 1.32,  1.8, 1.45, 1.32, 3.60, c_red, MAT_RUST, hollow=False)

    # -------------------------------------------------------------------------
    # F. ZONE 6, 7, 8 & 11: ARCHITECTURAL BUILDINGS (CONTROL ROOM, COMMS SHACK, GENERATORS)
    # -------------------------------------------------------------------------
    # South-West Diesel Generator Housing (louvered radiator vents + twin chrome exhaust stacks + skid!)
    b.add_box(W(-5.4, 0.10, 10.2), (2.15, 0.10, 1.40), c_dark, MAT_STEEL, bevel=0.02)
    b.add_box(W(-5.4, 0.96, 10.2), (2.05, 0.84, 1.30), (0.34, 0.36, 0.38), MAT_STEEL, bevel=0.05, segments=2)
    for lx in (-6.6, -5.8, -5.0, -4.2):
        b.add_box(W(lx, 1.05, 8.89), (0.28, 0.44, 0.04), c_dark, MAT_GUNMET, bevel=0.01)
    b.add_cyl(W(-6.8, 1.78, 10.6), W(-6.8, 2.75, 10.6), 0.085, 0.075, segs=12, color=(0.56, 0.56, 0.54), mat_id=MAT_BRASS)
    b.add_cyl(W(-6.4, 1.78, 10.6), W(-6.4, 2.55, 10.6), 0.075, 0.068, segs=12, color=(0.56, 0.56, 0.54), mat_id=MAT_BRASS)
    add_military_crate(b, -5.4, 0.44, 8.3, 1.2, 0.44, 0.65, c_olive, MAT_OLIVE)  # Step crate onto Generators

    # Control Room (x=0.2, z=11.4, roof y=2.50)
    add_concrete_building(b,  0.2, 11.4, 2.1, 1.22, 1.65, 2.50, door_face='N', win_face='W')
    # Comms Station L-Shack (x=13.0, z=-7.8, roof y=3.04)
    add_concrete_building(b, 13.0, -7.8, 2.2, 1.48, 1.65, 3.04, door_face='W', win_face='S')

    # -------------------------------------------------------------------------
    # G. ZONE 9: SE FUEL DEPOT (TWIN WELDED OIL SILOS + DETAILED DESERT FUEL TANKER TRUCK!)
    # -------------------------------------------------------------------------
    for (sx, sz, sh) in ((14.6, 14.5, 4.4), (14.6, 10.6, 3.6)):
        b.add_cyl(W(sx, 0.0, sz), W(sx, sh, sz), 1.46, 1.46, segs=24, color=c_silo, mat_id=MAT_CONC)
        b.add_cyl(W(sx, sh, sz), W(sx, sh + 0.52, sz), 1.48, 0.36, segs=24, color=c_steel, mat_id=MAT_STEEL)
        for ry in (0.18, sh * 0.42, sh * 0.78, sh - 0.14):
            b.add_cyl(W(sx, ry, sz), W(sx, ry + 0.12, sz), 1.50, 1.50, segs=24, color=c_rust, mat_id=MAT_RUST)
        # Concrete containment ring base
        b.add_cyl(W(sx, 0.0, sz), W(sx, 0.24, sz), 1.65, 1.62, segs=24, color=(0.54, 0.50, 0.43), mat_id=MAT_CONC)
    add_flanged_pipe(b, (14.6, 3.2, 14.5), (14.6, 3.2, 10.6), radius=0.22, color=c_steel, mat_id=MAT_STEEL)

    # Detailed Desert Fuel Tanker Truck at (10.2, 14.0)
    tx, tz = 10.2, 14.0
    b.add_box(W(tx, 0.56, tz), (2.48, 0.18, 0.86), c_dark, MAT_STEEL, bevel=0.03)  # Steel chassis frame
    b.add_box(W(tx - 1.68, 1.32, tz), (0.76, 0.78, 0.90), c_truck, MAT_STEEL, bevel=0.08, segments=2)  # Cab
    b.add_box(W(tx - 2.40, 0.92, tz), (0.16, 0.36, 0.88), c_truck, MAT_STEEL, bevel=0.05)  # Hood nose
    b.add_box(W(tx - 2.52, 0.88, tz), (0.04, 0.26, 0.62), c_dark, MAT_GUNMET, bevel=0.01)  # Radiator grille
    b.add_box(W(tx - 2.40, 1.56, tz), (0.05, 0.34, 0.74), (0.07, 0.11, 0.14), MAT_GLASS)   # Dark reflective windshield!
    b.add_box(W(tx - 2.55, 0.54, tz), (0.08, 0.12, 0.94), c_steel, MAT_STEEL, bevel=0.02)  # Front bumper
    for lz in (-0.68, 0.68):
        b.add_box(W(tx - 2.54, 0.82, tz + lz), (0.04, 0.08, 0.12), (0.95, 0.88, 0.68), MAT_EMISS)  # Headlights
    b.add_cyl(W(tx - 0.92, 0.85, tz - 0.94), W(tx - 0.92, 2.48, tz - 0.94), 0.055, 0.050, segs=10, color=(0.56, 0.56, 0.54), mat_id=MAT_BRASS)  # Exhaust stack
    # Cylindrical fuel tank + reinforcing ribs + manhole hatches + rear ladder
    b.add_cyl(W(tx - 0.72, 1.48, tz), W(tx + 2.28, 1.48, tz), 0.78, 0.78, segs=22, color=c_silo, mat_id=MAT_STEEL)
    for rx in (-0.30, 0.55, 1.40, 2.05):
        b.add_cyl(W(tx + rx, 1.48, tz), W(tx + rx + 0.10, 1.48, tz), 0.81, 0.81, segs=22, color=c_rust, mat_id=MAT_RUST)
    for mx in (0.15, 1.05, 1.85):
        b.add_cyl(W(tx + mx, 2.22, tz), W(tx + mx, 2.34, tz), 0.18, 0.16, segs=12, color=c_dark, mat_id=MAT_STEEL)
    # 6 Heavy rubber tires with recessed steel hubs
    for wx in (tx - 1.75, tx + 0.68, tx + 1.82):
        for wz in (tz - 0.90, tz + 0.90):
            b.add_cyl(W(wx, 0.44, wz - 0.14), W(wx, 0.44, wz + 0.14), 0.44, 0.44, segs=16, color=c_dark, mat_id=MAT_CLOTH)
            b.add_cyl(W(wx, 0.44, wz - 0.16), W(wx, 0.44, wz + 0.16), 0.22, 0.22, segs=12, color=(0.44, 0.44, 0.46), mat_id=MAT_STEEL)

    # -------------------------------------------------------------------------
    # H. ALL TACTICAL COVER COLLIDERS -> JERSEY BARRIERS, MILITARY CRATES & ORGANIC SANDBAGS!
    # -------------------------------------------------------------------------
    # Concrete Jersey Barriers (matching every mat=2 cover brush in SnapSim.jl!)
    add_jersey_barrier(b, -16.8, 0.61,  10.6, 1.20, 0.61, 0.85, c_conc)
    add_jersey_barrier(b, -10.5, 0.61,   1.2, 0.65, 0.61, 1.85, c_conc)
    add_jersey_barrier(b,  15.2, 0.61, -15.2, 1.80, 0.61, 0.55, c_conc)
    add_jersey_barrier(b,   6.8, 0.61,  -8.2, 1.30, 0.61, 0.65, c_conc)

    # Banded Military Supply Crates (matching every mat=6 & mat=3 low cover brush!)
    add_military_crate(b,  5.6, 0.61,  9.8, 1.50, 0.61, 0.95, c_olive, MAT_OLIVE)
    add_military_crate(b,  6.2, 0.61,  5.2, 0.95, 0.61, 1.10, c_rust,  MAT_RUST)
    add_military_crate(b, 12.6, 0.61,  1.8, 0.65, 0.61, 1.25, c_olive, MAT_OLIVE)
    add_military_crate(b, -6.8, 0.61, -7.8, 1.10, 0.61, 1.10, c_olive, MAT_OLIVE)

    # Organic Catmull-Clark Subdivided Stacked Sandbag Fortifications at iconic sightlines!
    add_sandbag_cluster(b,  15.2, -14.3, count_x=4, rows=2, yaw=0.05)
    add_sandbag_cluster(b,  -9.6,   1.2, count_x=3, rows=2, yaw=math.pi * 0.5)
    add_sandbag_cluster(b,   6.8,  -7.3, count_x=3, rows=2, yaw=-0.08)
    add_sandbag_cluster(b,  -2.2,   4.1, count_x=3, rows=2, yaw=0.12)

    # Ribbed 55-Gallon Oil Drums & Wooden Industrial Cable Spools
    for (dx, dz, col) in [
        (-8.6,  5.4, (0.58, 0.22, 0.14)), (-7.8,  5.9, (0.54, 0.24, 0.15)),
        ( 7.6, -4.4, (0.52, 0.26, 0.16)), ( 8.4, -4.8, (0.24, 0.34, 0.42)),
        ( 9.5,  8.6, (0.58, 0.22, 0.14)), (10.3,  8.2, (0.34, 0.38, 0.26)),
        (-11.2, -10.2, (0.54, 0.24, 0.15)),
    ]:
        b.add_cyl(W(dx, 0.0, dz), W(dx, 0.92, dz), 0.31, 0.31, segs=16, color=col, mat_id=MAT_RUST)
        for ry in (0.28, 0.64):
            b.add_cyl(W(dx, ry, dz), W(dx, ry + 0.045, dz), 0.335, 0.335, segs=16, color=c_dark, mat_id=MAT_STEEL)

    for (sx, sz) in ((-11.2, 8.2), (10.6, -2.5), (-3.8, -15.4)):
        b.add_cyl(W(sx, 0.0, sz), W(sx, 0.12, sz), 0.68, 0.68, segs=18, color=(0.50, 0.38, 0.25), mat_id=MAT_CONC)
        b.add_cyl(W(sx, 0.12, sz), W(sx, 0.80, sz), 0.38, 0.38, segs=16, color=c_dark, mat_id=MAT_CLOTH)
        b.add_cyl(W(sx, 0.80, sz), W(sx, 0.92, sz), 0.68, 0.68, segs=18, color=(0.50, 0.38, 0.25), mat_id=MAT_CONC)

    return b.export(os.path.join(OUT_DIR, "oilyard_props.snapmesh"))


if __name__ == "__main__":
    print("=== Building PLAY.SNAPSHOT Hyper-Realistic Organic Operators & Architectural Oil-Yard ===")
    build_operator_torso()
    build_operator_leg()
    build_oilyard_props()
    print("=== World & Operator Blender Build Complete ===")

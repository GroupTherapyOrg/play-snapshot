"""
build_world_and_bots.py - Headless Blender 5.3+ hyper-realistic asset generator for PLAY.SNAPSHOT.
Generates:
  1. static/assets/meshes/operator_torso.snapmesh   (Catmull-Clark anatomical operator + gear + BVH AO)
  2. static/assets/meshes/operator_leg.snapmesh     (bloused combat trouser + Crye kneepad + grounded boot)
  3. static/assets/meshes/oilyard_props.snapmesh    (inner playable arena |x|,|z|<=21m, tight shadow bounds)
  4. static/assets/meshes/oilyard_exterior.snapmesh (230m sculpted sandstone mesas, dunes, pumpjacks, poles)

Run via:
  blender --background --python tools/blender/build_world_and_bots.py
"""

import math
import os
import sys
import bmesh
from mathutils import Vector, noise

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from snapmesh_export import SnapMeshBuilder

OUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "static", "assets", "meshes"))
os.makedirs(OUT_DIR, exist_ok=True)

# Material IDs matching SnapWebGPU WGSL PBR shader & 11-layer 512x512 PBR texture arrays
MAT_SAND    = 1   # layer_0: Desert Sand & Dry Gravel
MAT_CONC    = 2   # layer_1: Weathered Cast Concrete
MAT_RUST    = 3   # layer_2: Corrugated Rusted Steel (shipping containers only)
MAT_HAZARD  = 4   # layer_3: Chipped Industrial Hazard Enamel
MAT_STEEL   = 5   # layer_4: Structural Industrial Steel
MAT_OLIVE   = 6   # layer_2: Corrugated Olive Container / Military Crate
MAT_BLUE    = 8   # layer_2: Corrugated Blue Shipping Container
MAT_GUNMET  = 10  # layer_5: Parkerized Brushed Gunmetal
MAT_CLOTH   = 11  # layer_6: Tactical Desert Ripstop Camo Fabric
MAT_BRASS   = 12  # layer_7: Brushed Brass & Hardware
MAT_GLASS   = 13  # layer_7: Smoked Ballistic/Window Glass
MAT_WOOD    = 14  # layer_8: Weathered Industrial Timber & Rough-Sawn Planks
MAT_DRUM    = 15  # layer_9: Smooth Painted & Pitted Industrial Steel (oil drums, pipes, silos, stack)
MAT_POLYMER = 16  # layer_10: Matte Micro-Stippled Tactical Polymer & Anodized Aluminum
MAT_STRUCT  = 18  # layer_5: Clean oxidized structural steel I-beams & girders (zero rivets)
MAT_PATCH   = 19  # layer_6: Sculpted Velcro operator team accent strips (dynamic team tint)
MAT_EMISS   = 20  # Linear HDR emissive


# =============================================================================
# 1. ORGANIC CATMULL-CLARK SUBDIVIDED ANATOMICAL OPERATOR (UPPER + LOWER)
# =============================================================================
def _torso_profile(chest_bulge=0.0):
    def fn(th):
        c, s = math.cos(th), math.sin(th)
        pec = chest_bulge * max(0.0, s) * (0.65 + 0.35 * math.cos(2.0 * th))
        spine = -0.05 * max(0.0, -s) * (1.0 - abs(c))
        return (1.0 + pec + spine, 0.0, 0.0)
    return fn


def _head_profile(jaw_t=0.0):
    def fn(th):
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
    Athletic combat stance with broader shoulders/traps, high-contrast tactical gear breakup,
    contoured FAST helmet with tucked angled NVG bridge (zero vertical antennae), and sculpted
    Velcro shoulder/chest/helmet team accent strips (MAT_PATCH=19, no floating cubes).
    Origin at hip center (y=0.72m world). Oriented +Z forward (mirrored to -Z on export).
    """
    b = SnapMeshBuilder(world_ao_mode=False)

    # High-contrast tactical gear breakup: dark slate shirt/carrier vs coyote pouches & arid helmet
    c_shirt   = (0.28, 0.29, 0.30)   # Charcoal-slate combat shirt torso (high contrast vs desert sand)
    c_sleeve  = (0.34, 0.32, 0.27)   # Muted arid-slate ripstop sleeves
    c_carrier = (0.19, 0.20, 0.21)   # Matte dark charcoal Crye JPC plate carrier
    c_pouch   = (0.45, 0.38, 0.28)   # Coyote-tan Cordura nylon pouches (strong visual breakup!)
    c_molle   = (0.27, 0.25, 0.22)   # Raised MOLLE webbing straps
    c_bala    = (0.13, 0.13, 0.14)   # Matte charcoal ripstop balaclava
    c_helm    = (0.34, 0.31, 0.24)   # Matte coyote-olive FAST ballistic helmet
    c_dark    = (0.11, 0.12, 0.13)   # Anodized rails / gunmetal / gloves
    c_lens    = (0.06, 0.10, 0.14)   # Smoked reflective ballistic goggle polycarbonate
    c_gun     = (0.13, 0.14, 0.16)   # Parkerized M4 Carbine
    c_patch   = (0.58, 0.50, 0.36)   # Subdued khaki Velcro team accent strip (tinted dynamically in TDM/DOM!)

    # 1. ATHLETIC BROAD-SHOULDERED V-TAPER TORSO + TRAPEZIUS + FORWARD COMBAT LEAN
    torso_rings = [
        ((0.0, -0.02,  0.000), 0.166, 0.116, (0, 0, 0), _torso_profile(0.00)),
        ((0.0,  0.08,  0.006), 0.162, 0.114, (0, 0, 0), _torso_profile(0.03)),
        ((0.0,  0.20,  0.015), 0.192, 0.132, (0, 0, 0), _torso_profile(0.07)),
        ((0.0,  0.34,  0.024), 0.232, 0.148, (0, 0, 0), _torso_profile(0.13)),
        ((0.0,  0.45,  0.020), 0.248, 0.138, (0, 0, 0), _torso_profile(0.09)),
        ((0.0,  0.525, 0.010), 0.162, 0.104, (0, 0, 0), _torso_profile(0.02)),
        ((0.0,  0.57,  0.008), 0.088, 0.084, (0, 0, 0), None),
    ]
    b.add_organic_loft(
        torso_rings, segs=12, color=c_shirt, mat_id=MAT_CLOTH,
        subsurf_levels=1, cloth_amp=0.0048, cloth_freq=18.0, smooth_deg=88.0,
    )

    # 2. BATTLE BELT + COBRA BUCKLE + DUMP POUCH + DROP-LEG HOLSTER
    belt_rings = [
        ((0.0, 0.00, 0.004), 0.184, 0.130, (0, 0, 0)),
        ((0.0, 0.036,0.006), 0.190, 0.136, (0, 0, 0)),
        ((0.0, 0.072,0.008), 0.184, 0.130, (0, 0, 0)),
    ]
    b.add_organic_loft(belt_rings, segs=12, color=c_pouch, mat_id=MAT_CLOTH, subsurf_levels=0, cloth_amp=0.0015)
    b.add_box((0.0, 0.036, 0.142), (0.036, 0.024, 0.012), c_dark, MAT_GUNMET, bevel=0.004, segments=1)
    b.add_box((0.202, -0.02, 0.018), (0.036, 0.072, 0.056), c_dark, MAT_POLYMER, bevel=0.010, segments=1)
    b.add_box((-0.145, 0.01, -0.114), (0.058, 0.070, 0.044), c_pouch, MAT_CLOTH, bevel=0.012, segments=1)

    # 3. SCULPTED CRYE JPC BALLISTIC PLATE CARRIER + HIGH-CONTRAST COYOTE POUCHES + HYDRATION PACK
    b.add_subsurf_box((0.0, 0.315,  0.158), (0.152, 0.174, 0.036), c_carrier, MAT_CLOTH, levels=1, rot_xyz=(-0.06, 0, 0), crease_amp=0.003)
    b.add_subsurf_box((0.0, 0.325, -0.128), (0.154, 0.180, 0.038), c_carrier, MAT_CLOTH, levels=1, rot_xyz=( 0.04, 0, 0), crease_amp=0.003)
    # Contoured cummerbund side bands wrapping ribcage
    b.add_box((-0.194, 0.245, 0.014), (0.044, 0.078, 0.138), c_carrier, MAT_CLOTH, bevel=0.014, segments=1)
    b.add_box(( 0.194, 0.245, 0.014), (0.044, 0.078, 0.138), c_carrier, MAT_CLOTH, bevel=0.014, segments=1)
    # Raised horizontal MOLLE webbing straps across front chest
    for my in (0.348, 0.384, 0.420):
        b.add_box((0.0, my, 0.188), (0.118, 0.009, 0.007), c_molle, MAT_CLOTH, bevel=0.0015, segments=1)
    # Broad padded shoulder straps curving over trapezius
    for sx in (-0.132, 0.132):
        _add_organic_limb(b, [
            ((sx, 0.445,  0.128), 0.042, 0.016),
            ((sx, 0.515,  0.055), 0.044, 0.018),
            ((sx, 0.515, -0.035), 0.044, 0.018),
            ((sx, 0.445, -0.105), 0.042, 0.016),
        ], c_carrier, MAT_CLOTH, segs=6, subsurf=0, cloth_amp=0.001)
    # Triple coyote-tan 5.56 STANAG mag pouches on dark carrier + exposed steel magazine tops
    for px in (-0.092, 0.0, 0.092):
        b.add_box((px, 0.228, 0.196), (0.038, 0.070, 0.028), c_pouch, MAT_CLOTH, bevel=0.009, segments=1)
        b.add_box((px, 0.298, 0.194), (0.026, 0.024, 0.015), c_dark, MAT_GUNMET, bevel=0.003, segments=1)
    # Sculpted Chest Admin Velcro Team Accent Strip (MAT_PATCH=19, contoured flush on upper chest!)
    b.add_box((0.0, 0.402, 0.1915), (0.086, 0.036, 0.003), c_patch, MAT_PATCH, bevel=0.0012, segments=1)
    b.add_box((-0.114, 0.422, 0.178), (0.022, 0.034, 0.018), c_dark, MAT_POLYMER, bevel=0.004, segments=1)
    # Sculpted tactical assault hydration pack on back + low-profile folded blade radio (ZERO vertical whip antenna!)
    b.add_subsurf_box((0.0, 0.315, -0.196), (0.132, 0.178, 0.056), c_pouch, MAT_CLOTH, levels=1, crease_amp=0.005, crease_freq=14.0)
    b.add_box((-0.135, 0.34, -0.185), (0.024, 0.072, 0.032), c_dark, MAT_POLYMER, bevel=0.006, segments=1)

    # 4. ANATOMICAL NECK + SCULPTED BALACLAVA HEAD + CONTOURED HIGH-CUT FAST BALLISTIC HELMET
    head_rings = [
        ((0.0, 0.56,  0.012), 0.068, 0.068, (0, 0, 0), None),
        ((0.0, 0.63,  0.020), 0.072, 0.078, (0, 0, 0), None),
        ((0.0, 0.69,  0.030), 0.086, 0.100, (0, 0, 0), _head_profile(0.8)),
        ((0.0, 0.77,  0.024), 0.100, 0.115, (0, 0, 0), _head_profile(0.25)),
        ((0.0, 0.85,  0.010), 0.099, 0.114, (0, 0, 0), None),
        ((0.0, 0.892, 0.004), 0.062, 0.074, (0, 0, 0), None),
    ]
    b.add_organic_loft(
        head_rings, segs=12, color=c_bala, mat_id=MAT_CLOTH,
        subsurf_levels=1, cloth_amp=0.0018, cloth_freq=24.0, smooth_deg=88.0,
    )
    # Contoured High-Cut Ops-Core FAST Ballistic Helmet shell with distinct brow cut
    helm_rings = [
        ((0.0, 0.786, 0.008), 0.120, 0.138, (-0.08, 0, 0), None),
        ((0.0, 0.832, 0.009), 0.128, 0.146, (-0.03, 0, 0), None),
        ((0.0, 0.880, 0.006), 0.114, 0.128, ( 0.00, 0, 0), None),
        ((0.0, 0.920, 0.004), 0.052, 0.062, ( 0.00, 0, 0), None),
    ]
    b.add_organic_loft(helm_rings, segs=12, color=c_helm, mat_id=MAT_POLYMER, subsurf_levels=1, cloth_amp=0.0005, smooth_deg=88.0)
    # Side ARC Accessory Rails + Rear Counterweight Battery Pack + Low-profile Helmet IR Strobe
    for sx in (-0.128, 0.128):
        b.add_box((sx, 0.802, 0.024), (0.010, 0.016, 0.074), c_dark, MAT_POLYMER, bevel=0.003, segments=1)
        # Sculpted Side Helmet Velcro Team Accent Strips flush on FAST shell (MAT_PATCH=19)
        b.add_box((sx * 0.945, 0.844, 0.004), (0.003, 0.021, 0.046), c_patch, MAT_PATCH, bevel=0.0012, segments=1, rot_xyz=(0.0, 0.0, -0.18 if sx > 0 else 0.18))
    # Rear helmet counterweight + rear Velcro callsign accent strip
    b.add_box((0.0, 0.782, -0.134), (0.056, 0.032, 0.024), c_pouch, MAT_POLYMER, bevel=0.008, segments=1)
    b.add_box((0.0, 0.832, -0.1290), (0.046, 0.020, 0.003), c_patch, MAT_PATCH, bevel=0.0012, segments=1)
    b.add_box((0.0, 0.912, -0.040), (0.022, 0.012, 0.030), c_dark, MAT_POLYMER, bevel=0.003, segments=1)

    # Peltor ComTac Tactical Ear-Pro Headset + Curved Boom Mic
    for sx in (-0.120, 0.120):
        b.add_box((sx, 0.742, 0.006), (0.024, 0.044, 0.036), c_pouch, MAT_POLYMER, bevel=0.010, segments=1)
    _add_organic_limb(b, [
        ((-0.120, 0.728, 0.034), 0.004, 0.004),
        ((-0.092, 0.702, 0.100), 0.004, 0.004),
        ((-0.035, 0.698, 0.134), 0.006, 0.006),
    ], c_dark, MAT_POLYMER, segs=5, subsurf=0, cloth_amp=0.0)

    # Wilcox NVG Shroud + Tucked Angled Low-Profile Binocular NVG Bridge (folded tight against brow, NOT vertical!)
    b.add_box((0.0, 0.838, 0.146), (0.034, 0.028, 0.016), c_dark, MAT_GUNMET, bevel=0.003, segments=1)
    b.add_box((0.0, 0.858, 0.156), (0.054, 0.012, 0.018), c_dark, MAT_GUNMET, bevel=0.003, segments=1, rot_xyz=(-0.38, 0, 0))
    for nx in (-0.036, 0.036):
        # Compact NVG tubes tucked closely along the helmet brow curvature
        b.add_cyl((nx, 0.866, 0.134), (nx, 0.852, 0.178), 0.016, 0.018, segs=10, color=c_dark, mat_id=MAT_POLYMER)
        b.add_cyl((nx, 0.852, 0.176), (nx, 0.850, 0.184), 0.014, 0.014, segs=10, color=(0.08, 0.18, 0.24), mat_id=MAT_GLASS)

    # Curved Smoked-Glass Ballistic Goggles
    goggle_rings = [
        ((-0.092, 0.766, 0.100), 0.012, 0.026, (0, 0.65, 0)),
        ((-0.052, 0.766, 0.138), 0.012, 0.028, (0, 0.25, 0)),
        (( 0.000, 0.768, 0.150), 0.012, 0.026, (0, 0.00, 0)),
        (( 0.052, 0.766, 0.138), 0.012, 0.028, (0,-0.25, 0)),
        (( 0.092, 0.766, 0.100), 0.012, 0.026, (0,-0.65, 0)),
    ]
    b.add_organic_loft(goggle_rings, segs=8, color=c_dark, mat_id=MAT_POLYMER, subsurf_levels=0, smooth_deg=75.0)
    lens_rings = [
        ((-0.076, 0.766, 0.118), 0.008, 0.020, (0, 0.45, 0)),
        (( 0.000, 0.768, 0.157), 0.008, 0.021, (0, 0.00, 0)),
        (( 0.076, 0.766, 0.118), 0.008, 0.020, (0,-0.45, 0)),
    ]
    b.add_organic_loft(lens_rings, segs=8, color=c_lens, mat_id=MAT_GLASS, subsurf_levels=0, smooth_deg=85.0)

    # 5. BROADER ATHLETIC SCULPTED ARMS + DELTOID VELCRO TEAM ACCENT STRIPS + TACTICAL GLOVES
    # Right arm (firing side)
    _add_organic_limb(b, [
        ((0.232, 0.460,  0.008), 0.084, 0.080),
        ((0.282, 0.355,  0.048), 0.068, 0.066),
        ((0.278, 0.278,  0.128), 0.056, 0.055),
        ((0.184, 0.296,  0.285), 0.038, 0.036),
    ], c_sleeve, MAT_CLOTH, segs=8, subsurf=1, cloth_amp=0.0040)
    # Sculpted contoured Velcro shoulder pocket + team accent strip flush on right deltoid (MAT_PATCH=19)
    b.add_subsurf_box((0.278, 0.408, 0.028), (0.028, 0.056, 0.046), c_pouch, MAT_CLOTH, levels=1, rot_xyz=(0.0, 0.0, -0.22))
    b.add_box((0.310, 0.415, 0.030), (0.003, 0.035, 0.033), c_patch, MAT_PATCH, bevel=0.0012, segments=1, rot_xyz=(0.0, 0.0, -0.22))
    b.add_box((0.178, 0.296, 0.310), (0.038, 0.038, 0.046), c_dark, MAT_CLOTH, bevel=0.012, segments=1)

    # Left arm (support hand cradling carbine forend)
    _add_organic_limb(b, [
        ((-0.232, 0.460,  0.008), 0.084, 0.080),
        ((-0.262, 0.355,  0.088), 0.068, 0.066),
        ((-0.192, 0.284,  0.225), 0.056, 0.054),
        (( 0.118, 0.314,  0.485), 0.038, 0.036),
    ], c_sleeve, MAT_CLOTH, segs=8, subsurf=1, cloth_amp=0.0040)
    # Sculpted contoured Velcro shoulder pocket + team accent strip flush on left deltoid (MAT_PATCH=19)
    b.add_subsurf_box((-0.272, 0.408, 0.046), (0.028, 0.056, 0.046), c_pouch, MAT_CLOTH, levels=1, rot_xyz=(0.0, 0.0, 0.22))
    b.add_box((-0.304, 0.415, 0.048), (0.003, 0.035, 0.033), c_patch, MAT_PATCH, bevel=0.0012, segments=1, rot_xyz=(0.0, 0.0, 0.22))
    b.add_box((0.148, 0.320, 0.505), (0.038, 0.038, 0.046), c_dark, MAT_CLOTH, bevel=0.012, segments=1)

    # 6. HIGH-DETAIL 3RD-PERSON M4A1 SOPMOD CARBINE
    gx = 0.172
    b.add_box((gx, 0.348, 0.365), (0.024, 0.038, 0.115), c_gun, MAT_GUNMET, bevel=0.005, segments=1)
    b.add_box((gx, 0.282, 0.292), (0.017, 0.055, 0.022), c_dark, MAT_POLYMER, bevel=0.004, segments=1, rot_xyz=(-0.30, 0, 0))
    b.add_cyl((gx, 0.358, 0.250), (gx, 0.358, 0.105), 0.016, 0.016, segs=8, color=c_dark, mat_id=MAT_GUNMET)
    b.add_box((gx, 0.338, 0.125), (0.024, 0.052, 0.075), c_pouch, MAT_POLYMER, bevel=0.008, segments=1)
    b.add_box((gx, 0.350, 0.550), (0.026, 0.028, 0.105), c_dark, MAT_GUNMET, bevel=0.004, segments=1)
    b.add_box((gx, 0.388, 0.585), (0.018, 0.014, 0.042), c_pouch, MAT_POLYMER, bevel=0.003, segments=1)
    b.add_cyl((gx, 0.322, 0.525), (gx, 0.262, 0.525), 0.012, 0.011, segs=6, color=c_dark, mat_id=MAT_POLYMER)
    b.add_cyl((gx, 0.352, 0.650), (gx, 0.352, 0.830), 0.011, 0.010, segs=8, color=c_dark, mat_id=MAT_GUNMET)
    b.add_cyl((gx, 0.352, 0.825), (gx, 0.352, 0.875), 0.013, 0.013, segs=8, color=c_gun, mat_id=MAT_GUNMET)
    b.add_box((gx, 0.252, 0.415), (0.014, 0.078, 0.028), c_pouch, MAT_GUNMET, bevel=0.004, segments=1, rot_xyz=(0.16, 0, 0))
    b.add_box((gx, 0.400, 0.365), (0.022, 0.026, 0.048), c_dark, MAT_GUNMET, bevel=0.004, segments=1)

    return b.export(os.path.join(OUT_DIR, "operator_torso.snapmesh"), bvh_ao=True, ao_rays=16, ao_max_dist=0.45, ao_strength=0.62)


def build_operator_leg():
    """
    Catmull-Clark subdivided bloused tactical combat trouser with athletic slight knee bend,
    Crye hard-shell kneepad, and wider grounded desert combat boot.
    Origin at hip socket (y=0.72 world), boot outsole contacts ground cleanly at y=-0.724 (world y=-0.004).
    """
    b = SnapMeshBuilder(world_ao_mode=False)
    c_pant  = (0.44, 0.39, 0.30)
    c_pad   = (0.15, 0.15, 0.14)
    c_boot  = (0.34, 0.27, 0.19)
    c_sole  = (0.12, 0.12, 0.11)

    # Athletic slight knee bend: thigh angles forward to knee (+0.048 Z), shin angles back toward planted boot (+0.008 Z)
    leg_rings = [
        ((0.0,  0.018,  0.000), 0.100, 0.098, ( 0.00, 0, 0)),
        ((0.0, -0.140,  0.026), 0.094, 0.092, ( 0.12, 0, 0)),
        ((0.0, -0.320,  0.048), 0.074, 0.074, ( 0.06, 0, 0)),
        ((0.0, -0.465,  0.024), 0.075, 0.075, (-0.12, 0, 0)),
        ((0.0, -0.585,  0.006), 0.062, 0.062, (-0.06, 0, 0)),
    ]
    b.add_organic_loft(
        leg_rings, segs=10, color=c_pant, mat_id=MAT_CLOTH,
        subsurf_levels=1, cloth_amp=0.0052, cloth_freq=18.0, smooth_deg=88.0,
    )
    # Gusseted cargo pocket + Crye curved hard-shell kneepad seated cleanly over bent knee
    b.add_box((0.072, -0.18, 0.024), (0.028, 0.070, 0.054), (0.38, 0.33, 0.25), MAT_CLOTH, bevel=0.010, segments=1)
    b.add_subsurf_box((0.0, -0.330, 0.102), (0.056, 0.066, 0.028), c_pad, MAT_POLYMER, levels=1, crease_amp=0.001)
    # Elastic knee-pad retention strap wrapping rear of knee
    b.add_box((0.0, -0.330, 0.022), (0.074, 0.020, 0.058), c_pad, MAT_CLOTH, bevel=0.006, segments=1)

    # Wider grounded desert combat boot + Vibram lugged outsole seated cleanly at y=-0.724
    boot_rings = [
        ((0.0, -0.565, 0.006), 0.060, 0.062, (0, 0, 0)),
        ((0.0, -0.635, 0.026), 0.064, 0.086, (0, 0, 0)),
        ((0.0, -0.692, 0.060), 0.070, 0.128, (0, 0, 0)),
    ]
    b.add_organic_loft(boot_rings, segs=10, color=c_boot, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0012, smooth_deg=82.0)
    # Reinforced toe bumper, heel counter & heavy wide lugged Vibram outsole
    b.add_box((0.0, -0.710, 0.062), (0.072, 0.014, 0.132), c_sole, MAT_POLYMER, bevel=0.005, segments=1)
    b.add_box((0.0, -0.692, 0.178), (0.052, 0.020, 0.022), c_sole, MAT_POLYMER, bevel=0.008, segments=1)

    return b.export(os.path.join(OUT_DIR, "operator_leg.snapmesh"), bvh_ao=True, ao_rays=16, ao_max_dist=0.35, ao_strength=0.58)


# =============================================================================
# 2. ARCHITECTURAL HELPERS & WEATHERING SHADERS FOR DESERT OIL-YARD
# =============================================================================
W = lambda x, y, z: (x, y, -z)  # Convert world (x, y, z_south) -> exporter Z-mirrored coords


def _make_wall_weather_fn(base_rgb, top_y=5.0, rust_streak=0.16, base_dust=0.14):
    """Per-vertex weathering: base sand-splash/damp darkening + vertical rust/rain runoff streaks."""
    br, bg, bb = base_rgb

    def fn(co, n):
        # Vertical streak noise (stretched vertically)
        sn = noise.noise(Vector((co.x * 1.45 + co.z * 1.45, co.y * 0.22, 2.7)))
        top_t = max(0.0, min(1.0, (co.y - (top_y - 2.2)) / 2.2))
        streak = max(0.0, sn - 0.15) * top_t * rust_streak
        # Damp & dusty base splash near ground y < 0.75m
        bot_t = max(0.0, 1.0 - max(0.0, co.y) / 0.75)
        grime = bot_t * base_dust
        # Slight panel-to-panel discoloration
        var = 0.95 + 0.08 * noise.noise(co * 0.42 + Vector((4.1, 1.3, 6.2)))
        r = br * var * (1.0 - grime * 0.85) - streak * 0.22
        g = bg * var * (1.0 - grime * 0.95) - streak * 0.48
        b_c = bb * var * (1.0 - grime * 1.05) - streak * 0.65
        return (min(1.0, max(0.10, r)), min(1.0, max(0.09, g)), min(1.0, max(0.08, b_c)))

    return fn


def _make_container_weather_fn(base_rgb):
    """Subtle desert dust along bottom rail + rust/sun-bleach variation on container sides and roof."""
    br, bg, bb = base_rgb

    def fn(co, n):
        bot_dust = max(0.0, 1.0 - max(0.0, co.y) / 0.55) * 0.26
        vn = noise.noise(Vector((co.x * 0.85, co.y * 0.30, co.z * 0.85)))
        rust_s = max(0.0, vn - 0.28) * 0.28
        roof_fade = 0.08 if n.y > 0.75 else 0.0
        r = br * (1.0 - bot_dust - rust_s * 0.25) + 0.72 * bot_dust + 0.34 * rust_s + roof_fade
        g = bg * (1.0 - bot_dust - rust_s * 0.55) + 0.60 * bot_dust + 0.13 * rust_s + roof_fade * 0.9
        b_c = bb * (1.0 - bot_dust - rust_s * 0.70) + 0.44 * bot_dust + 0.05 * rust_s + roof_fade * 0.8
        return (min(1.0, max(0.08, r)), min(1.0, max(0.07, g)), min(1.0, max(0.06, b_c)))

    return fn


def _make_smokestack_color_fn(base_rgb):
    """Refinery smokestack: rust-oxide body transitioning into heavy black-brown charred soot near top."""
    br, bg, bb = base_rgb

    def fn(co, _n):
        # Soot begins around y=12.5m and becomes deep charred soot by y=18.5m
        n1 = noise.noise(Vector((co.x * 1.6, co.y * 0.35, co.z * 1.6)))
        soot_t = max(0.0, min(1.0, (co.y - 12.2 + n1 * 1.8) / 6.4))
        soot = soot_t * soot_t * 0.82
        # Vertical oil/rust streaking down stack walls
        st = max(0.0, noise.noise(Vector((co.x * 2.8, co.y * 0.14, co.z * 2.8))) - 0.1) * 0.20
        r = (br * (1.0 - st * 0.4) + 0.18 * st) * (1.0 - soot) + 0.10 * soot
        g = (bg * (1.0 - st * 0.6) + 0.09 * st) * (1.0 - soot) + 0.09 * soot
        b_c = (bb * (1.0 - st * 0.7) + 0.05 * st) * (1.0 - soot) + 0.08 * soot
        return (min(1.0, max(0.06, r)), min(1.0, max(0.06, g)), min(1.0, max(0.06, b_c)))

    return fn


def _make_drum_oil_fn(base_rgb):
    """Oil drum weathering: dark oil grime pooling near top lip and bottom rim."""
    br, bg, bb = base_rgb

    def fn(co, _n):
        drip = max(0.0, noise.noise(Vector((co.x * 5.0, co.y * 1.1, co.z * 5.0))) - 0.15) * 0.35
        bot_oil = max(0.0, 1.0 - max(0.0, co.y) / 0.25) * 0.32
        top_oil = max(0.0, (co.y - 0.72) / 0.20) * 0.24
        g_amt = min(0.62, drip + bot_oil + top_oil)
        return (
            max(0.06, br * (1.0 - g_amt * 0.68)),
            max(0.06, bg * (1.0 - g_amt * 0.72)),
            max(0.05, bb * (1.0 - g_amt * 0.74)),
        )

    return fn


def add_ibeam(b, p0, p1, w=0.58, d=0.58, flange=0.09, web=0.09, color=(0.26, 0.28, 0.31), mat_id=MAT_STRUCT):
    """True structural H-profile / I-beam steel column (clean oxidized structural steel, zero rivet bleeding)."""
    x0, y0, z0 = p0
    x1, y1, z1 = p1
    cy = 0.5 * (y0 + y1)
    hy = 0.5 * abs(y1 - y0)
    b.add_box(W(x0, cy, z0 - d * 0.5 + flange * 0.5), (w * 0.5, hy, flange * 0.5), color, mat_id, bevel=0.015, segments=1)
    b.add_box(W(x0, cy, z0 + d * 0.5 - flange * 0.5), (w * 0.5, hy, flange * 0.5), color, mat_id, bevel=0.015, segments=1)
    b.add_box(W(x0, cy, z0), (web * 0.5, hy, d * 0.5 - flange * 0.5), color, mat_id, bevel=0.012, segments=1)
    # Bolted steel baseplate sunk -0.10m into sand so column never floats
    b.add_box(W(x0, -0.02, z0), (w * 0.68, 0.08, d * 0.68), (0.20, 0.21, 0.22), MAT_STRUCT, bevel=0.018, segments=1)


def add_ladder_mesh(b, x, z, y0, y1, width=0.60, face='S'):
    """Detailed industrial steel rung ladder with side rails, rungs, and wall-standoff brackets."""
    c_rail = (0.26, 0.28, 0.30)
    c_rung = (0.36, 0.37, 0.38)
    hw = width * 0.5
    y_bot = min(y0, -0.06)
    if face in ('S', 'N'):
        b.add_cyl(W(x - hw, y_bot, z), W(x - hw, y1, z), 0.032, 0.032, segs=8, color=c_rail, mat_id=MAT_STEEL)
        b.add_cyl(W(x + hw, y_bot, z), W(x + hw, y1, z), 0.032, 0.032, segs=8, color=c_rail, mat_id=MAT_STEEL)
        y = y0 + 0.28
        while y < y1 - 0.12:
            b.add_cyl(W(x - hw, y, z), W(x + hw, y, z), 0.018, 0.018, segs=8, color=c_rung, mat_id=MAT_STEEL)
            y += 0.32
        dz = -0.22 if face == 'S' else 0.22
        for by in (y0 + 0.9, 0.5 * (y0 + y1), y1 - 0.6):
            if y0 < by < y1:
                b.add_box(W(x - hw, by, z + dz * 0.5), (0.025, 0.03, abs(dz) * 0.5), c_rail, MAT_STEEL)
                b.add_box(W(x + hw, by, z + dz * 0.5), (0.025, 0.03, abs(dz) * 0.5), c_rail, MAT_STEEL)
    else:
        b.add_cyl(W(x, y_bot, z - hw), W(x, y1, z - hw), 0.032, 0.032, segs=8, color=c_rail, mat_id=MAT_STEEL)
        b.add_cyl(W(x, y_bot, z + hw), W(x, y1, z + hw), 0.032, 0.032, segs=8, color=c_rail, mat_id=MAT_STEEL)
        y = y0 + 0.28
        while y < y1 - 0.12:
            b.add_cyl(W(x, y, z - hw), W(x, y, z + hw), 0.018, 0.018, segs=8, color=c_rung, mat_id=MAT_STEEL)
            y += 0.32
        dx = -0.22 if face == 'E' else 0.22
        for by in (y0 + 0.8, y1 - 0.5):
            if y0 < by < y1:
                b.add_box(W(x + dx * 0.5, by, z - hw), (abs(dx) * 0.5, 0.03, 0.025), c_rail, MAT_STEEL)
                b.add_box(W(x + dx * 0.5, by, z + hw), (abs(dx) * 0.5, 0.03, 0.025), c_rail, MAT_STEEL)


def add_flanged_pipe(b, p0, p1, radius=0.45, color=(0.50, 0.32, 0.21), mat_id=MAT_DRUM):
    """Smooth cylindrical welded refinery steel pipeline with bolted flange collars (uses MAT_DRUM)."""
    v0 = Vector(W(*p0))
    v1 = Vector(W(*p1))
    b.add_cyl(v0, v1, radius, radius, segs=22, color=color, mat_id=mat_id, smooth_deg=75.0)
    length = (v1 - v0).length
    if length > 1.2:
        steps = max(2, int(length / 2.6))
        c_flange = (color[0] * 0.55, color[1] * 0.55, color[2] * 0.55)
        for i in range(steps + 1):
            t = i / steps
            c = v0.lerp(v1, t)
            d = (v1 - v0).normalized()
            b.add_cyl(c - d * 0.06, c + d * 0.06, radius * 1.15, radius * 1.15, segs=22, color=c_flange, mat_id=MAT_STEEL, smooth_deg=45.0)


def add_valve_wheel(b, center, pipe_anchor=None, axis='Z', radius=0.25, color=(0.32, 0.14, 0.12)):
    """Industrial red cast-iron refinery handwheel valve with solid steel stem & bolted flanged bonnet seated into pipe wall."""
    cx, cy, cz = center
    c = Vector(W(cx, cy, cz))
    if pipe_anchor is not None:
        a = Vector(W(*pipe_anchor))
    else:
        a = c + Vector((0.0, 0.0, 0.55 if axis == 'Z' else 0.0))
    stem_vec = c - a
    stem_len = max(0.05, stem_vec.length)
    stem_dir = stem_vec / stem_len
    ref_up = Vector((0.0, 1.0, 0.0)) if abs(stem_dir.y) < 0.92 else Vector((1.0, 0.0, 0.0))
    u_ax = stem_dir.cross(ref_up).normalized()
    v_ax = stem_dir.cross(u_ax).normalized()

    # 1. Bolted flanged cast-iron valve bonnet collar seated directly into pipe wall (ZERO air gap!)
    flange_pos = a + stem_dir * max(0.0, stem_len - 0.30)
    bonnet_end = a + stem_dir * max(0.0, stem_len - 0.10)
    b.add_cyl(a, flange_pos + stem_dir * 0.07, 0.145, 0.145, segs=16, color=(0.24, 0.25, 0.27), mat_id=MAT_STRUCT)
    b.add_cyl(flange_pos + stem_dir * 0.04, bonnet_end, 0.095, 0.068, segs=14, color=(0.28, 0.29, 0.31), mat_id=MAT_STRUCT)
    # 4 perimeter flange bolts around bonnet collar
    for bi in range(4):
        ba = bi * math.pi * 0.5 + 0.35
        bp = flange_pos + (u_ax * math.cos(ba) + v_ax * math.sin(ba)) * 0.115
        b.add_cyl(bp - stem_dir * 0.02, bp + stem_dir * 0.09, 0.018, 0.018, segs=6, color=(0.46, 0.46, 0.48), mat_id=MAT_STRUCT)

    # 2. Solid cylindrical steel valve stem running continuously from deep inside pipe to wheel hub + center locknut
    b.add_cyl(a, c + stem_dir * 0.025, 0.036, 0.034, segs=12, color=(0.36, 0.37, 0.39), mat_id=MAT_STRUCT)
    b.add_cyl(c - stem_dir * 0.030, c + stem_dir * 0.036, 0.056, 0.050, segs=12, color=color, mat_id=MAT_DRUM)

    # 3. 16-segment smooth cast-iron handwheel rim & 4 spokes perpendicular to stem axis
    segs = 16
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        p0 = c + (u_ax * math.cos(a0) + v_ax * math.sin(a0)) * radius
        p1 = c + (u_ax * math.cos(a1) + v_ax * math.sin(a1)) * radius
        b.add_cyl(p0, p1, 0.030, 0.030, segs=8, color=color, mat_id=MAT_DRUM)
    # 5 angled chunky cast-iron spokes (industrial silhouette, zero crosshair ambiguity!)
    for k in range(5):
        ak = k * (2.0 * math.pi / 5.0) + 0.34
        b.add_cyl(c, c + (u_ax * math.cos(ak) + v_ax * math.sin(ak)) * radius, 0.024, 0.020, segs=8, color=color, mat_id=MAT_DRUM)


def add_corrugated_container(b, cx, cy, cz, hx, hy, hz, color, mat_id, hollow=False, open_doors_ns=False):
    """ISO shipping container with 3D corrugated steel ribs, corner castings, weathered paint, grounded at y<0."""
    c_frame = (color[0] * 0.78, color[1] * 0.78, color[2] * 0.78)
    c_lock  = (0.22, 0.23, 0.24)
    c_bar   = (0.48, 0.49, 0.50)
    col_fn  = _make_container_weather_fn(color)
    frm_fn  = _make_container_weather_fn(c_frame)
    long_z  = hz >= hx

    if hollow:
        wall_t = 0.12
        b.add_box(W(cx - hx + wall_t * 0.5, cy - 0.04, cz), (wall_t * 0.5, hy + 0.04, hz), col_fn, mat_id, bevel=0.015)
        b.add_box(W(cx + hx - wall_t * 0.5, cy - 0.04, cz), (wall_t * 0.5, hy + 0.04, hz), col_fn, mat_id, bevel=0.015)
        b.add_box(W(cx, cy + hy - 0.09, cz), (hx, 0.09, hz), frm_fn, mat_id, bevel=0.02)
        # Weathered plank wooden cargo floor inside hollow container (MAT_WOOD!)
        b.add_box(W(cx, -0.02, cz), (hx - 0.08, 0.04, hz), (0.44, 0.35, 0.24), MAT_WOOD, bevel=0.005)
        if open_doors_ns:
            for sgn_z in (-1.0, 1.0):
                dz_hinge = cz + sgn_z * hz
                for sgn_x in (-1.0, 1.0):
                    b.add_box(
                        W(cx + sgn_x * (hx + 0.07), cy, dz_hinge - sgn_z * 0.65),
                        (0.045, hy - 0.14, 0.62), col_fn, mat_id, bevel=0.012,
                        rot_xyz=(0, sgn_x * sgn_z * 0.12, 0),
                    )
    else:
        inset = 0.045
        b.add_box(W(cx, cy - 0.04, cz), (hx - inset, hy + 0.04, hz - inset), col_fn, mat_id, bevel=0.02)

    # Heavy structural perimeter corner posts & top/bottom ISO frame rails (sunk -0.06m into sand!)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            b.add_box(W(cx + sx * (hx - 0.08), cy - 0.03, cz + sz * (hz - 0.08)), (0.09, hy + 0.03, 0.09), frm_fn, mat_id, bevel=0.018)
            for sy in (-1.0, 1.0):
                b.add_box(W(cx + sx * (hx - 0.08), cy + sy * (hy - 0.09), cz + sz * (hz - 0.08)), (0.105, 0.105, 0.105), c_lock, MAT_STEEL, bevel=0.015)
    for sy in (-1.0, 1.0):
        y_rail = (cy - hy + 0.04) if sy < 0 else (cy + hy - 0.08)
        hy_r = 0.11 if sy < 0 else 0.09
        b.add_box(W(cx - hx + 0.07, y_rail, cz), (0.08, hy_r, hz), frm_fn, mat_id, bevel=0.015)
        b.add_box(W(cx + hx - 0.07, y_rail, cz), (0.08, hy_r, hz), frm_fn, mat_id, bevel=0.015)
        b.add_box(W(cx, y_rail, cz - hz + 0.07), (hx, hy_r, 0.08), frm_fn, mat_id, bevel=0.015)
        b.add_box(W(cx, y_rail, cz + hz - 0.07), (hx, hy_r, 0.08), frm_fn, mat_id, bevel=0.015)

    # Real 3D vertical corrugated steel ribs along the long sides + roof
    rib_step = 0.42
    if long_z:
        z = cz - hz + 0.34
        while z < cz + hz - 0.30:
            b.add_box(W(cx - hx + 0.02, cy, z), (0.042, hy - 0.18, 0.085), col_fn, mat_id, bevel=0.015, segments=1)
            b.add_box(W(cx + hx - 0.02, cy, z), (0.042, hy - 0.18, 0.085), col_fn, mat_id, bevel=0.015, segments=1)
            b.add_box(W(cx, cy + hy - 0.015, z), (hx - 0.16, 0.032, 0.085), frm_fn, mat_id, bevel=0.010, segments=1)
            z += rib_step
        if not hollow:
            for sgn_z in (-1.0, 1.0):
                z_end = cz + sgn_z * (hz + 0.01)
                for lx in (-0.42, -0.18, 0.18, 0.42):
                    b.add_cyl(W(cx + lx, cy - hy + 0.15, z_end), W(cx + lx, cy + hy - 0.15, z_end), 0.018, 0.018, segs=6, color=c_bar, mat_id=MAT_STEEL)
    else:
        x = cx - hx + 0.34
        while x < cx + hx - 0.30:
            b.add_box(W(x, cy, cz - hz + 0.02), (0.085, hy - 0.18, 0.042), col_fn, mat_id, bevel=0.015, segments=1)
            b.add_box(W(x, cy, cz + hz - 0.02), (0.085, hy - 0.18, 0.042), col_fn, mat_id, bevel=0.015, segments=1)
            b.add_box(W(x, cy + hy - 0.015, cz), (0.085, 0.032, hz - 0.16), frm_fn, mat_id, bevel=0.010, segments=1)
            x += rib_step
        if not hollow:
            for sgn_x in (-1.0, 1.0):
                x_end = cx + sgn_x * (hx + 0.01)
                for lz in (-0.42, -0.18, 0.18, 0.42):
                    b.add_cyl(W(x_end, cy - hy + 0.15, cz + lz), W(x_end, cy + hy - 0.15, cz + lz), 0.018, 0.018, segs=6, color=c_bar, mat_id=MAT_STEEL)


def add_jersey_barrier(b, cx, cy, cz, hx, hy, hz, color=(0.64, 0.59, 0.50)):
    """Sloped military concrete Jersey barrier with beveled foot sunk -0.08m into desert sand."""
    w_fn = _make_wall_weather_fn(color, top_y=cy + hy, rust_streak=0.08, base_dust=0.18)
    b.add_box(W(cx, cy - hy * 0.55 - 0.04, cz), (hx, hy * 0.45 + 0.06, hz), w_fn, MAT_CONC, bevel=0.05, segments=2)
    b.add_box(W(cx, cy + hy * 0.15, cz), (hx * 0.96 if hx > hz else hx * 0.65, hy * 0.85, hz * 0.65 if hx > hz else hz * 0.96), w_fn, MAT_CONC, bevel=0.08, segments=2)
    b.add_box(W(cx, 0.10, cz), (hx * 0.25 if hx > hz else hx + 0.01, 0.08, hz + 0.01 if hx > hz else hz * 0.25), (0.18, 0.16, 0.14), MAT_CONC)


def add_military_crate(b, cx, cy, cz, hx, hy, hz, color=(0.35, 0.40, 0.27), mat_id=MAT_OLIVE):
    """Banded military supply crate with weathered timber pallet base, recessed lid plank seams, varied wood grain & steel corner brackets."""
    # Richer weathered crate base color (deeper desert-seasoned timber / olive, never flat pale)
    base_col = (color[0] * 0.88, color[1] * 0.86, color[2] * 0.82) if mat_id == MAT_WOOD else color
    c_body = _make_wall_weather_fn(base_col, top_y=cy + hy, rust_streak=0.09, base_dust=0.14)
    c_trim = (base_col[0] * 0.72, base_col[1] * 0.70, base_col[2] * 0.66)
    c_seam = (base_col[0] * 0.34, base_col[1] * 0.31, base_col[2] * 0.27)
    c_iron = (0.17, 0.18, 0.20)
    c_wood = (0.44, 0.34, 0.23)

    def _plank_col_fn(tint_scale, seed_p):
        br = base_col[0] * tint_scale
        bg = base_col[1] * tint_scale
        bb = base_col[2] * tint_scale
        def fn(co, _n):
            g1 = noise.noise(Vector((co.x * 2.8 + seed_p, co.y * 1.4, co.z * 2.8 - seed_p))) * 0.075
            g2 = noise.noise(Vector((co.x * 8.5, co.y * 3.0, co.z * 8.5 + seed_p))) * 0.045
            edge_wear = max(0.0, 1.0 - max(0.0, (co.y - (cy - hy))) / max(0.2, hy * 2.0)) * 0.08
            return (
                max(0.06, min(0.82, br + g1 + g2 - edge_wear)),
                max(0.05, min(0.76, bg + g1 * 0.92 + g2 * 0.88 - edge_wear)),
                max(0.04, min(0.68, bb + g1 * 0.82 + g2 * 0.78 - edge_wear)),
            )
        return fn

    # Heavy rough-sawn timber pallet runners & deck slats sunk -0.08m into sand (MAT_WOOD!)
    b.add_box(W(cx, 0.01, cz), (hx * 0.99, 0.09, hz * 0.99), c_wood, MAT_WOOD, bevel=0.015, segments=1)
    # Main recessed dark-seam inner crate core
    b.add_box(W(cx, cy + 0.02, cz), (hx - 0.048, hy - 0.025, hz - 0.048), c_seam, mat_id)
    # Individual horizontal weathered plank bands wrapping crate sides with visible recessed seams
    n_planks = max(3, int(round((hy * 2.0) / 0.28)))
    span_y = hy * 2.0 - 0.24
    for pi in range(n_planks):
        py = (cy - hy + 0.15) + (pi + 0.5) * (span_y / n_planks)
        ph = max(0.045, (span_y / n_planks) * 0.42)
        t_sc = 0.84 + 0.18 * ((pi * 3 + 1) % 4) / 3.0
        b.add_box(W(cx, py, cz), (hx - 0.022, ph, hz - 0.022), _plank_col_fn(t_sc, pi * 2.3), mat_id)
    # Bottom perimeter sill rail
    b.add_box(W(cx, cy - hy + 0.10, cz), (hx, 0.055, hz), c_trim, mat_id, bevel=0.014, segments=1)
    # Top lid: dark recessed backing board + individual spaced weathered timber lid planks + outer perimeter rim
    top_y = cy + hy
    b.add_box(W(cx, top_y - 0.050, cz), (hx - 0.012, 0.032, hz - 0.012), c_seam, mat_id)
    # Perimeter framing rails around top lid edges
    b.add_box(W(cx, top_y - 0.026, cz - hz + 0.042), (hx, 0.028, 0.042), c_trim, mat_id)
    b.add_box(W(cx, top_y - 0.026, cz + hz - 0.042), (hx, 0.028, 0.042), c_trim, mat_id)
    b.add_box(W(cx - hx + 0.042, top_y - 0.026, cz), (0.042, 0.028, hz - 0.080), c_trim, mat_id)
    b.add_box(W(cx + hx - 0.042, top_y - 0.026, cz), (0.042, 0.028, hz - 0.080), c_trim, mat_id)
    # Individual spaced lid planks across the shorter horizontal axis so top lid NEVER looks like a flat pale rectangle
    if hx >= hz:
        inner_z = max(0.20, (hz - 0.086) * 2.0)
        n_lid = max(4, min(6, int(round(inner_z / 0.26))))
        pw = inner_z / float(n_lid)
        for li in range(n_lid):
            pz = (cz - inner_z * 0.5) + (li + 0.5) * pw
            t_sc = 0.78 + 0.24 * (((li * 5 + 2) % 5) / 4.0)
            b.add_box(W(cx, top_y - 0.014, pz), (hx - 0.086, 0.016, pw * 0.445), _plank_col_fn(t_sc, li * 4.1 + 1.3), mat_id)
    else:
        inner_x = max(0.20, (hx - 0.086) * 2.0)
        n_lid = max(4, min(6, int(round(inner_x / 0.26))))
        pw = inner_x / float(n_lid)
        for li in range(n_lid):
            px = (cx - inner_x * 0.5) + (li + 0.5) * pw
            t_sc = 0.78 + 0.24 * (((li * 5 + 2) % 5) / 4.0)
            b.add_box(W(px, top_y - 0.014, cz), (pw * 0.445, 0.016, hz - 0.086), _plank_col_fn(t_sc, li * 4.1 + 1.3), mat_id)
    # Center vertical timber battens on sides + forged dark-steel corner vertical angles & wrapped top/bottom L-brackets
    b.add_box(W(cx, cy + 0.01, cz), (0.045, hy - 0.06, hz + 0.004), c_trim, mat_id)
    b.add_box(W(cx, cy + 0.01, cz), (hx + 0.004, hy - 0.06, 0.045), c_trim, mat_id)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            vx = cx + sx * (hx - 0.032)
            vz = cz + sz * (hz - 0.032)
            # Full-height forged steel corner protector angle
            b.add_box(W(vx, cy + 0.02, vz), (0.052, hy - 0.03, 0.052), c_iron, MAT_STEEL)
            # Heavy wrapped top & bottom corner metal L-brackets extending across lid corners
            b.add_box(W(cx + sx * (hx - 0.085), top_y - 0.012, vz), (0.105, 0.024, 0.056), c_iron, MAT_STEEL)
            b.add_box(W(vx, top_y - 0.012, cz + sz * (hz - 0.085)), (0.056, 0.024, 0.105), c_iron, MAT_STEEL)


def add_wooden_pallet_stack(b, cx, cz, layers=2, yaw=0.0, sx=0.72, sz=0.62):
    """Grounded weathered timber shipping pallet stack (MAT_WOOD)."""
    c_wood = (0.52, 0.41, 0.28)
    c_dark_w = (0.42, 0.33, 0.22)
    for l in range(layers):
        by = -0.03 + l * 0.15
        # 3 stringer runners + top deck boards
        for r_off in (-sz * 0.75, 0.0, sz * 0.75):
            ca, sa = math.cos(yaw), math.sin(yaw)
            wx = cx - r_off * sa
            wz = cz + r_off * ca
            b.add_box(W(wx, by + 0.045, wz), (sx, 0.045, 0.065), c_dark_w, MAT_WOOD, bevel=0.008, rot_xyz=(0, -yaw, 0))
        b.add_box(W(cx, by + 0.115, cz), (sx, 0.028, sz), c_wood, MAT_WOOD, bevel=0.008, rot_xyz=(0, -yaw, 0))


def add_sandbag_cluster(b, cx, cz, count_x=3, rows=2, yaw=0.0):
    """Organic Catmull-Clark subdivided burlap sandbags sagging naturally over each other."""
    c_bag = (0.60, 0.53, 0.40)
    ca, sa = math.cos(yaw), math.sin(yaw)
    for r in range(rows):
        n = count_x - (r % 2)
        for i in range(n):
            lx = (i - (n - 1) * 0.5) * 0.56
            ly = 0.060 + r * 0.175
            lz = (0.03 if (i + r) % 2 == 0 else -0.03)
            wx = cx + lx * ca - lz * sa
            wz = cz + lx * sa + lz * ca
            b.add_subsurf_box(
                W(wx, ly, wz), (0.29, 0.11, 0.16),
                (c_bag[0] * (0.94 + 0.08 * ((i + r) % 2)), c_bag[1] * (0.94 + 0.08 * ((i + r) % 2)), c_bag[2]),
                MAT_CLOTH, levels=1, rot_xyz=(0.04 * ((i % 2) - 0.5), -yaw + 0.05 * ((r % 2) - 0.5), 0.03 * ((i % 3) - 1)),
                crease_amp=0.016, crease_freq=9.5, smooth_deg=85.0,
            )


def add_hollow_control_room(b):
    """
    Hollow walk-through Concrete Control Room at cx=0.2, cz=11.4 (X in [-1.90, 2.30], Z in [9.75, 13.05]).
    Real open North doorway (x in [-0.85, 0.45]), open East doorway (z in [10.75, 12.05]),
    open West sightline window (z in [10.65, 12.15], y in [1.05, 1.96]), clean interior floor,
    wall-mounted console against South wall, ceiling bulkhead light, and rooftop HVAC.
    """
    c_wall = _make_wall_weather_fn((0.64, 0.58, 0.49), top_y=2.50, rust_streak=0.14, base_dust=0.16)
    c_floor = (0.62, 0.58, 0.52)
    c_dark = (0.14, 0.15, 0.16)
    c_door = (0.26, 0.28, 0.30)

    # Flush concrete interior floor slab (y in [-0.10, 0.01]) + exterior foundation skirt
    b.add_box(W(0.20, -0.045, 11.40), (2.14, 0.055, 1.69), c_floor, MAT_CONC, bevel=0.01)

    # Exact hollow wall segments (each sunk -0.08m into ground, top y=2.44)
    # 1. South solid wall: cx=0.20, cz=12.93, hx=2.10, hz=0.12
    b.add_box(W(0.20, 1.18, 12.93), (2.10, 1.26, 0.12), c_wall, MAT_CONC, bevel=0.025, segments=1)
    # 2. North wall (doorway x in [-0.85, 0.45], height 2.16m)
    b.add_box(W(-1.375, 1.18, 9.87), (0.525, 1.26, 0.12), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W( 1.375, 1.18, 9.87), (0.925, 1.26, 0.12), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(-0.20,  2.30, 9.87), (0.65,  0.14, 0.12), c_wall, MAT_CONC, bevel=0.020, segments=1)
    # North doorway steel frame + propped-open blast door leaf against exterior wall
    b.add_box(W(-0.85, 1.08, 9.87), (0.04, 1.08, 0.14), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W( 0.45, 1.08, 9.87), (0.04, 1.08, 0.14), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(-0.20, 2.15, 9.87), (0.68, 0.04, 0.14), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W( 0.96, 1.06, 9.67), (0.52, 1.04, 0.035), c_door, MAT_STEEL, bevel=0.01, rot_xyz=(0, -0.14, 0))

    # 3. East wall (doorway z in [10.75, 12.05], height 2.16m)
    b.add_box(W(2.18, 1.18, 10.37), (0.12, 1.26, 0.38), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(2.18, 1.18, 12.43), (0.12, 1.26, 0.38), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(2.18, 2.30, 11.40), (0.12, 0.14, 0.65), c_wall, MAT_CONC, bevel=0.020, segments=1)
    b.add_box(W(2.18, 1.08, 10.75), (0.14, 1.08, 0.04), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(2.18, 1.08, 12.05), (0.14, 1.08, 0.04), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(2.18, 2.15, 11.40), (0.14, 0.04, 0.68), c_dark, MAT_STEEL, bevel=0.008)

    # 4. West wall (open observation window z in [10.65, 12.15], sill y=1.05, header y=1.96)
    b.add_box(W(-1.78, 1.18, 10.32), (0.12, 1.26, 0.33), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(-1.78, 1.18, 12.48), (0.12, 1.26, 0.33), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(-1.78, 0.485, 11.40), (0.12, 0.565, 0.75), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(-1.78, 2.20,  11.40), (0.12, 0.24,  0.75), c_wall, MAT_CONC, bevel=0.020, segments=1)
    # Recessed steel window sill + lintel trim (100% open sightline, no glass blocking bullets!)
    b.add_box(W(-1.78, 1.06, 11.40), (0.15, 0.03, 0.77), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(-1.78, 1.95, 11.40), (0.15, 0.03, 0.77), c_dark, MAT_STEEL, bevel=0.008)

    # 5. Roof slab (y in [2.40, 2.62]) + rooftop HVAC unit + antenna
    b.add_box(W(0.20, 2.51, 11.40), (2.22, 0.11, 1.77), (0.34, 0.35, 0.36), MAT_STEEL, bevel=0.03)
    b.add_box(W(0.75, 2.94, 11.65), (0.62, 0.34, 0.56), (0.48, 0.47, 0.44), MAT_STEEL, bevel=0.03)
    b.add_cyl(W(0.75, 3.28, 11.65), W(0.75, 3.33, 11.65), 0.36, 0.36, segs=14, color=c_dark, mat_id=MAT_GUNMET)
    b.add_cyl(W(-0.75, 2.60, 10.80), W(-0.75, 4.90, 10.80), 0.028, 0.016, segs=8, color=c_dark, mat_id=MAT_STEEL)

    # 6. Interior refinery control console desk tucked against South wall + ceiling bulkhead light
    b.add_box(W(0.15, 0.42, 12.52), (0.95, 0.44, 0.28), (0.28, 0.30, 0.32), MAT_STEEL, bevel=0.02)
    b.add_box(W(0.15, 0.90, 12.66), (0.92, 0.14, 0.14), (0.20, 0.22, 0.24), MAT_GUNMET, bevel=0.015, rot_xyz=(-0.35, 0, 0))
    b.add_box(W(0.20, 2.36, 11.40), (0.42, 0.04, 0.12), (0.98, 0.88, 0.68), MAT_EMISS)


def add_hollow_comms_shack(b):
    """
    Hollow walk-through Concrete Comms Station at cx=13.0, cz=-7.8 (X in [10.80, 15.20], Z in [-9.45, -6.15]).
    Real open West doorway (z in [-8.35, -7.05]), open North doorway (x in [12.35, 13.65]),
    open South sightline window (x in [12.25, 13.75], y in [1.05, 2.00]), clean interior floor,
    radio equipment rack against East wall, ceiling bulkhead light, and rooftop comms mast + HVAC.
    """
    c_wall = _make_wall_weather_fn((0.63, 0.57, 0.48), top_y=3.04, rust_streak=0.16, base_dust=0.16)
    c_floor = (0.62, 0.58, 0.52)
    c_dark = (0.14, 0.15, 0.16)
    c_door = (0.26, 0.28, 0.30)

    # Flush concrete interior floor slab (y in [-0.10, 0.01])
    b.add_box(W(13.00, -0.045, -7.80), (2.24, 0.055, 1.69), c_floor, MAT_CONC, bevel=0.01)

    # 1. East solid wall: cx=15.08, cz=-7.80, hx=0.12, hz=1.65 (y in [-0.08, 2.94])
    b.add_box(W(15.08, 1.43, -7.80), (0.12, 1.51, 1.65), c_wall, MAT_CONC, bevel=0.025, segments=1)

    # 2. West wall (open doorway z in [-8.35, -7.05], height 2.20m)
    b.add_box(W(10.92, 1.43, -8.90), (0.12, 1.51, 0.55), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(10.92, 1.43, -6.60), (0.12, 1.51, 0.45), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(10.92, 2.57, -7.70), (0.12, 0.37, 0.65), c_wall, MAT_CONC, bevel=0.020, segments=1)
    b.add_box(W(10.92, 1.10, -8.35), (0.14, 1.10, 0.04), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(10.92, 1.10, -7.05), (0.14, 1.10, 0.04), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(10.92, 2.19, -7.70), (0.14, 0.04, 0.68), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(10.72, 1.08, -8.82), (0.035, 1.06, 0.50), c_door, MAT_STEEL, bevel=0.01, rot_xyz=(0, 0.14, 0))

    # 3. North wall (open doorway x in [12.35, 13.65], height 2.20m)
    b.add_box(W(11.695, 1.43, -9.33), (0.655, 1.51, 0.12), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(14.305, 1.43, -9.33), (0.655, 1.51, 0.12), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(13.00,  2.57, -9.33), (0.65,  0.37, 0.12), c_wall, MAT_CONC, bevel=0.020, segments=1)
    b.add_box(W(12.35, 1.10, -9.33), (0.04, 1.10, 0.14), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(13.65, 1.10, -9.33), (0.04, 1.10, 0.14), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(13.00, 2.19, -9.33), (0.68, 0.04, 0.14), c_dark, MAT_STEEL, bevel=0.008)

    # 4. South wall (open observation window x in [12.25, 13.75], sill y=1.05, header y=2.00)
    b.add_box(W(11.645, 1.43,  -6.27), (0.605, 1.51,  0.12), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(14.355, 1.43,  -6.27), (0.605, 1.51,  0.12), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(13.00,  0.485, -6.27), (0.75,  0.565, 0.12), c_wall, MAT_CONC, bevel=0.025, segments=1)
    b.add_box(W(13.00,  2.47,  -6.27), (0.75,  0.47,  0.12), c_wall, MAT_CONC, bevel=0.020, segments=1)
    b.add_box(W(13.00, 1.06, -6.27), (0.77, 0.03, 0.15), c_dark, MAT_STEEL, bevel=0.008)
    b.add_box(W(13.00, 1.99, -6.27), (0.77, 0.03, 0.15), c_dark, MAT_STEEL, bevel=0.008)

    # 5. Roof slab (y in [2.92, 3.16]) + rooftop HVAC + tall comms mast
    b.add_box(W(13.00, 3.04, -7.80), (2.32, 0.12, 1.77), (0.34, 0.35, 0.36), MAT_STEEL, bevel=0.03)
    b.add_box(W(13.60, 3.48, -7.50), (0.62, 0.34, 0.56), (0.48, 0.47, 0.44), MAT_STEEL, bevel=0.03)
    b.add_cyl(W(13.60, 3.82, -7.50), W(13.60, 3.87, -7.50), 0.36, 0.36, segs=14, color=c_dark, mat_id=MAT_GUNMET)
    b.add_cyl(W(12.05, 3.14, -8.35), W(12.05, 6.20, -8.35), 0.034, 0.018, segs=8, color=c_dark, mat_id=MAT_STEEL)
    b.add_box(W(12.05, 5.45, -8.35), (0.48, 0.03, 0.03), c_dark, MAT_STEEL)

    # 6. Interior radio equipment cabinet flush against East wall + warm ceiling bulkhead light
    b.add_box(W(14.66, 0.88, -7.75), (0.28, 0.90, 0.62), (0.26, 0.28, 0.30), MAT_STEEL, bevel=0.02)
    b.add_box(W(14.37, 1.25, -7.75), (0.02, 0.12, 0.45), (0.16, 0.18, 0.20), MAT_GUNMET)
    b.add_box(W(13.00, 2.88, -7.80), (0.45, 0.04, 0.12), (0.98, 0.88, 0.68), MAT_EMISS)


def add_pumpjack(b, cx, cz, base_y=0.0, yaw=0.0, scale=1.0):
    """Distant desert oilfield nodding pumpjack firmly planted into exterior dune terrain."""
    c_rust = (0.44, 0.26, 0.18)
    c_dark = (0.22, 0.23, 0.24)
    ca, sa = math.cos(yaw), math.sin(yaw)

    def P(lx, ly, lz):
        return W(cx + (lx * ca - lz * sa) * scale, base_y + ly * scale, cz + (lx * sa + lz * ca) * scale)

    # Deep concrete foundation pad sunk well into dune slope so corners never float
    b.add_box(P(0, -0.15, 0), (3.5 * scale, 0.65 * scale, 1.7 * scale), (0.56, 0.50, 0.42), MAT_CONC, rot_xyz=(0, -yaw, 0))
    for sz in (-0.85, 0.85):
        b.add_cyl(P(-1.3, 0.35, sz), P(0.0, 5.2, sz * 0.35), 0.14 * scale, 0.11 * scale, segs=6, color=c_rust, mat_id=MAT_STEEL)
        b.add_cyl(P( 1.3, 0.35, sz), P(0.0, 5.2, sz * 0.35), 0.14 * scale, 0.11 * scale, segs=6, color=c_rust, mat_id=MAT_STEEL)
    b.add_cyl(P(-3.4, 4.3, 0.0), P(3.6, 6.2, 0.0), 0.26 * scale, 0.26 * scale, segs=8, color=c_dark, mat_id=MAT_STEEL)
    b.add_box(P(3.8, 5.6, 0.0), (0.55 * scale, 1.45 * scale, 0.38 * scale), c_rust, MAT_DRUM, bevel=0.12, rot_xyz=(0, -yaw, 0.22))
    b.add_cyl(P(4.2, 0.2, 0.0), P(4.2, 5.0, 0.0), 0.06 * scale, 0.06 * scale, segs=6, color=c_dark, mat_id=MAT_STEEL)
    b.add_cyl(P(-2.8, 1.6, -0.9), P(-2.8, 1.6, 0.9), 0.95 * scale, 0.95 * scale, segs=12, color=c_dark, mat_id=MAT_STEEL)
    b.add_cyl(P(-2.8, 1.8, 0.0), P(-3.2, 4.3, 0.0), 0.10 * scale, 0.10 * scale, segs=6, color=c_rust, mat_id=MAT_STEEL)


# =============================================================================
# 3. INNER PLAYABLE OIL-YARD ARENA (oilyard_props.snapmesh, |x|,|z| <= 21m)
# =============================================================================
def build_oilyard_props():
    """
    Tight-bounded shadow-casting playable Oil-Yard inner arena (|x|<=21m, |z|<=21m).
    Zero exterior dunes so the directional shadow map stays razor-sharp across the playable arena!
    """
    b = SnapMeshBuilder(world_ao_mode=True)

    c_conc  = (0.65, 0.61, 0.54)
    c_rust  = (0.54, 0.29, 0.18)
    c_red   = (0.54, 0.22, 0.16)
    c_blue  = (0.24, 0.37, 0.48)
    c_olive = (0.34, 0.40, 0.27)
    c_steel = (0.28, 0.30, 0.33)
    c_haz   = (0.78, 0.62, 0.14)
    c_silo  = (0.64, 0.58, 0.47)
    c_pipe  = (0.50, 0.33, 0.22)
    c_truck = (0.48, 0.41, 0.31)
    c_dark  = (0.14, 0.15, 0.16)
    c_wood  = (0.52, 0.40, 0.27)

    # Oil drum cluster locations (reused for ground oil-stain baking!)
    drum_spots = [
        (-8.6,  5.4, (0.58, 0.22, 0.14)), (-7.8,  5.9, (0.54, 0.24, 0.15)),
        ( 7.6, -4.4, (0.52, 0.26, 0.16)), ( 8.4, -4.8, (0.24, 0.34, 0.42)),
        ( 9.5,  8.6, (0.58, 0.22, 0.14)), (10.3,  8.2, (0.34, 0.38, 0.26)),
        (-11.2, -10.2, (0.54, 0.24, 0.15)),
    ]

    # -------------------------------------------------------------------------
    # A. PLAYABLE DESERT SAND FLOOR (64x64, strictly upward +Y normals!)
    # -------------------------------------------------------------------------
    def yard_height(x, z_exp):
        zw = -z_exp
        rip = 0.008 * math.sin(x * 0.55 + zw * 0.35 + noise.noise(Vector((x * 0.18, zw * 0.18, 1.0))) * 2.2)
        n = noise.noise(Vector((x * 0.14, zw * 0.14, 2.7))) * 0.010
        # Soft wind-blown sand drifts banked against perimeter T-walls (|x|>18.4 or |z|>18.4)
        edge = max(0.0, max(abs(x), abs(zw)) - 18.4) / 1.8
        drift = min(0.22, edge * edge * 0.17) * (0.7 + 0.3 * noise.noise(Vector((x * 0.3, zw * 0.3, 4.1))))
        r_tower = math.hypot(x, zw)
        pad_mask = min(1.0, max(0.0, (r_tower - 4.0) / 2.0))
        # Keep interior floors of hollowed Control Room & Comms Shack flat
        in_ctrl = (-2.1 < x < 2.5) and (9.5 < zw < 13.3)
        in_comm = (10.6 < x < 15.4) and (-9.7 < zw < -5.9)
        if in_ctrl or in_comm:
            return -0.02
        return 0.0 + (rip + n) * pad_mask + drift

    def yard_color(co, _n):
        x, zw = co.x, -co.z
        n1 = noise.noise(Vector((x * 0.11, zw * 0.11, 0.5)))
        n2 = noise.noise(Vector((x * 0.35, zw * 0.35, 3.2)))
        n3 = noise.noise(Vector((x * 0.90, zw * 0.90, 7.1)))
        r = 0.82 + 0.06 * n1 + 0.03 * n2 + 0.02 * n3
        g = 0.74 + 0.05 * n1 + 0.03 * n2 + 0.015 * n3
        bl = 0.58 + 0.04 * n1 + 0.02 * n2 + 0.01 * n3

        # Dark oil-stained grime beneath central tower, SE tanker, silos & west pipe joints
        d_tower = math.hypot(x, zw)
        if d_tower < 5.4:
            oil = max(0.0, 1.0 - d_tower / 5.4) * (0.65 + 0.35 * n2)
            r *= (1.0 - 0.44 * oil); g *= (1.0 - 0.46 * oil); bl *= (1.0 - 0.44 * oil)
        d_tanker = math.hypot(x - 11.2, zw - 13.5)
        if d_tanker < 5.8:
            oil = max(0.0, 1.0 - d_tanker / 5.8) * 0.58
            r *= (1.0 - 0.40 * oil); g *= (1.0 - 0.42 * oil); bl *= (1.0 - 0.40 * oil)
        d_pipe_w = math.hypot(x + 6.0, zw)
        if d_pipe_w < 3.4:
            oil = max(0.0, 1.0 - d_pipe_w / 3.4) * 0.34
            r *= (1.0 - oil); g *= (1.0 - oil * 1.05); bl *= (1.0 - oil * 1.05)

        # Oil leakage puddles beneath every oil drum cluster
        for (dx, dz, _) in drum_spots:
            dd = math.hypot(x - dx, zw - dz)
            if dd < 1.85:
                spill = ((1.0 - dd / 1.85) ** 1.4) * 0.48 * (0.75 + 0.25 * n3)
                r *= (1.0 - spill); g *= (1.0 - spill * 1.05); bl *= (1.0 - spill * 1.05)

        # Tire track ruts leading from NE Front Gate toward SE Fuel Tanker
        for tx in (8.2, 9.8):
            dt = abs(x - tx)
            if dt < 0.55 and -18.0 < zw < 14.0:
                rut = (1.0 - dt / 0.55) * 0.24
                r *= (1.0 - rut); g *= (1.0 - rut * 1.05); bl *= (1.0 - rut * 1.1)

        # Slight gravel/damp edge darkening against perimeter T-walls
        edge_d = max(abs(x), abs(zw))
        if edge_d > 18.2:
            ed = min(1.0, (edge_d - 18.2) / 2.2) * 0.16
            r *= (1.0 - ed); g *= (1.0 - ed * 1.04); bl *= (1.0 - ed * 1.08)

        return (min(1.0, max(0.14, r)), min(1.0, max(0.13, g)), min(1.0, max(0.10, bl)))

    b.add_terrain_grid(64, 64, -20.8, 20.8, -20.8, 20.8, yard_height, yard_color, mat_id=MAT_SAND, smooth_deg=85.0)

    # Inner perimeter sandstone boulders tucked naturally into T-wall corners & footings (all embedded below y=0)
    inner_rocks = [
        (-19.0, 0.14, -19.0, (0.95, 0.50, 0.78)), (-18.1, 0.08, -18.5, (0.52, 0.28, 0.46)),
        ( 18.8, 0.15, -18.8, (1.05, 0.52, 0.85)), ( 17.6, 0.08, -19.2, (0.48, 0.26, 0.45)),
        (-19.0, 0.14,  18.8, (0.92, 0.46, 0.82)), ( 19.0, 0.12,  18.9, (0.85, 0.42, 0.74)),
        (-19.1, 0.08,  -8.2, (0.58, 0.28, 0.65)), (-19.1, 0.10,   9.0, (0.62, 0.32, 0.55)),
        ( 19.1, 0.08,  -4.2, (0.55, 0.26, 0.62)), ( 19.0, 0.10,   7.5, (0.60, 0.30, 0.58)),
        ( -8.5, 0.08, -19.2, (0.64, 0.30, 0.48)), (  6.4, 0.09, -19.2, (0.72, 0.32, 0.50)),
        ( -6.8, 0.08,  19.1, (0.65, 0.28, 0.52)), (  5.4, 0.08,  19.1, (0.58, 0.26, 0.48)),
    ]
    for idx, (rx, ry, rz, rads) in enumerate(inner_rocks):
        b.add_sculpted_rock(W(rx, ry, rz), rads, (0.64, 0.53, 0.41), MAT_SAND, seed=idx * 1.37 + 0.5, subdiv=2, crag=0.34)

    # -------------------------------------------------------------------------
    # B. PERIMETER CONCRETE T-WALLS + CHAINLINK FENCE + Y-BRACKET BARBED WIRE
    # -------------------------------------------------------------------------
    twall_col = _make_wall_weather_fn(c_conc, top_y=5.0, rust_streak=0.22, base_dust=0.18)
    butt_col  = _make_wall_weather_fn((0.62, 0.58, 0.51), top_y=0.8, rust_streak=0.06, base_dust=0.16)
    seg_len = 4.0
    for side in ('N', 'S', 'W', 'E'):
        for k in range(-5, 5):
            pos = (k + 0.5) * seg_len
            if side in ('N', 'S'):
                z_w = -20.2 if side == 'N' else 20.2
                sgn = 1.0 if side == 'N' else -1.0
                # Sunk -0.12m below ground, top at 5.00m
                b.add_box(W(pos, 2.44, z_w), (seg_len * 0.492, 2.56, 0.42), twall_col, MAT_CONC, bevel=0.045, segments=1)
                b.add_box(W(pos, 0.28, z_w + sgn * 0.48), (seg_len * 0.48, 0.40, 0.24), butt_col, MAT_CONC, bevel=0.06, segments=1)
                b.add_box(W(pos, 5.14, z_w), (seg_len * 0.495, 0.16, 0.50), c_haz, MAT_HAZARD, bevel=0.02, segments=1)
            else:
                x_w = -20.2 if side == 'W' else 20.2
                sgn = 1.0 if side == 'W' else -1.0
                b.add_box(W(x_w, 2.44, pos), (0.42, 2.56, seg_len * 0.492), twall_col, MAT_CONC, bevel=0.045, segments=1)
                b.add_box(W(x_w + sgn * 0.48, 0.28, pos), (0.24, 0.40, seg_len * 0.48), butt_col, MAT_CONC, bevel=0.06, segments=1)
                b.add_box(W(x_w, 5.14, pos), (0.50, 0.16, seg_len * 0.495), c_haz, MAT_HAZARD, bevel=0.02, segments=1)

    # Security fence posts + angled Y-bracket barbed wire arms + horizontal wire strands
    for s in range(-18, 22, 4):
        for (px, pz, ax, az) in (
            (s, -20.2, 0.0, 0.35), (s, 20.2, 0.0, -0.35),
            (-20.2, s, 0.35, 0.0), (20.2, s, -0.35, 0.0),
        ):
            b.add_cyl(W(px, 5.25, pz), W(px, 6.85, pz), 0.042, 0.038, segs=6, color=c_steel, mat_id=MAT_STEEL)
            # Angled Y-bracket barbed-wire outrigger arms
            b.add_cyl(W(px, 6.82, pz), W(px + ax, 7.25, pz + az), 0.026, 0.022, segs=6, color=c_steel, mat_id=MAT_STEEL)
            b.add_cyl(W(px, 6.82, pz), W(px - ax, 7.25, pz - az), 0.026, 0.022, segs=6, color=c_steel, mat_id=MAT_STEEL)
    for ry in (5.85, 6.40, 6.85):
        b.add_cyl(W(-20.2, ry, -20.2), W( 20.2, ry, -20.2), 0.018, 0.018, segs=6, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(-20.2, ry,  20.2), W( 20.2, ry,  20.2), 0.018, 0.018, segs=6, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(-20.2, ry, -20.2), W(-20.2, ry,  20.2), 0.018, 0.018, segs=6, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W( 20.2, ry, -20.2), W( 20.2, ry,  20.2), 0.018, 0.018, segs=6, color=c_steel, mat_id=MAT_STEEL)
    # Top barbed wire strands along angled Y-arms
    for off in (-0.34, 0.34):
        b.add_cyl(W(-20.2, 7.24, -20.2 + off), W( 20.2, 7.24, -20.2 + off), 0.012, 0.012, segs=5, color=c_dark, mat_id=MAT_STEEL)
        b.add_cyl(W(-20.2, 7.24,  20.2 + off), W( 20.2, 7.24,  20.2 + off), 0.012, 0.012, segs=5, color=c_dark, mat_id=MAT_STEEL)
        b.add_cyl(W(-20.2 + off, 7.24, -20.2), W(-20.2 + off, 7.24,  20.2), 0.012, 0.012, segs=5, color=c_dark, mat_id=MAT_STEEL)
        b.add_cyl(W( 20.2 + off, 7.24, -20.2), W( 20.2 + off, 7.24,  20.2), 0.012, 0.012, segs=5, color=c_dark, mat_id=MAT_STEEL)

    # -------------------------------------------------------------------------
    # C. ZONE 1: CENTRAL 3-TIER STEEL REFINERY TOWER + SOOT-STAINED SMOKESTACK
    # -------------------------------------------------------------------------
    for (cx, cz) in ((-3.0, -3.0), (3.0, -3.0), (-3.0, 3.0), (3.0, 3.0)):
        add_ibeam(b, (cx, -0.08, cz), (cx, 5.70, cz), w=0.62, d=0.62, flange=0.10, web=0.10, color=c_steel, mat_id=MAT_STRUCT)

    # Under-tower concrete blast foundation piers (sunk -0.08m) & crawlspace ceiling
    pier_col = _make_wall_weather_fn(c_conc, top_y=1.32, rust_streak=0.12, base_dust=0.22)
    b.add_box(W(-1.8, 0.62, 0.0), (0.72, 0.70, 2.20), pier_col, MAT_CONC, bevel=0.06, segments=2)
    b.add_box(W( 1.8, 0.62, 0.0), (0.72, 0.70, 2.20), pier_col, MAT_CONC, bevel=0.06, segments=2)
    b.add_box(W( 0.0, 1.56, 0.0), (2.45, 0.24, 2.20), c_steel, MAT_STEEL, bevel=0.03)
    for jz in (-1.6, -0.8, 0.0, 0.8, 1.6):
        b.add_box(W(0.0, 1.32, jz), (2.40, 0.05, 0.08), c_dark, MAT_STEEL)

    # Mid Wrap-Around Grated Platform (y=2.43..2.55) + chest-high cover plates
    b.add_box(W(0.0, 2.43, 0.0), (3.35, 0.12, 3.35), c_steel, MAT_STEEL, bevel=0.025)
    for (gx, gy, gz, ghx, ghy, ghz) in [
        (-2.1, 3.08, -3.25, 0.95, 0.52, 0.14),
        ( 2.1, 3.08, -3.25, 0.95, 0.52, 0.14),
        (-2.1, 3.08,  3.25, 0.95, 0.52, 0.14),
        ( 2.1, 3.08,  3.25, 0.95, 0.52, 0.14),
        ( 3.25, 3.08, -1.4, 0.14, 0.52, 1.55),
    ]:
        b.add_box(W(gx, gy, gz), (ghx, ghy, ghz), (0.31, 0.33, 0.36), MAT_STEEL, bevel=0.025)
        b.add_box(W(gx, gy + ghy + 0.02, gz), (ghx + 0.02, 0.03, ghz + 0.02), c_dark, MAT_STEEL, bevel=0.01)

    # Top Sniper Nest Deck (y=5.23..5.35): dark weathered steel deck & underside ceiling (NEVER hazard underside!),
    # with MAT_HAZARD applied EXCLUSIVELY to the 4 vertical outer beam fascia strips!
    c_ceil_steel = (0.24, 0.26, 0.29)
    b.add_box(W(0.0, 5.23, 0.0), (3.11, 0.12, 3.11), c_ceil_steel, MAT_STEEL, bevel=0.02, segments=1)
    b.add_box(W(0.0, 5.34, 0.0), (2.98, 0.025, 2.98), (0.32, 0.34, 0.36), MAT_STEEL)
    # Underside structural steel cross-joists visible when looking up from mid-deck
    for jpos in (-2.0, -1.0, 0.0, 1.0, 2.0):
        b.add_box(W(0.0, 5.09, jpos), (3.02, 0.05, 0.08), c_dark, MAT_STRUCT)
        b.add_box(W(jpos, 5.09, 0.0), (0.08, 0.05, 3.02), c_dark, MAT_STRUCT)
    # Vertical outer beam fascia ONLY (recessed above ceiling underside y=5.14..5.34 so underside stays 100% MAT_STEEL!)
    b.add_box(W( 0.0,   5.245, -3.135), (3.15, 0.095, 0.028), c_haz, MAT_HAZARD, bevel=0.008, segments=1)
    b.add_box(W( 0.0,   5.245,  3.135), (3.15, 0.095, 0.028), c_haz, MAT_HAZARD, bevel=0.008, segments=1)
    b.add_box(W(-3.135, 5.245,  0.0  ), (0.028, 0.095, 3.11), c_haz, MAT_HAZARD, bevel=0.008, segments=1)
    b.add_box(W( 3.135, 5.245,  0.0  ), (0.028, 0.095, 3.11), c_haz, MAT_HAZARD, bevel=0.008, segments=1)
    for (gx, gy, gz, ghx, ghy, ghz) in [
        (-1.7, 5.85, -3.05, 1.15, 0.50, 0.12),
        ( 1.7, 5.85, -3.05, 1.15, 0.50, 0.12),
        (-3.05, 5.85,  0.0, 0.12, 0.50, 1.85),
        ( 3.05, 5.85,  0.0, 0.12, 0.50, 1.85),
    ]:
        b.add_box(W(gx, gy, gz), (ghx, ghy, ghz), (0.30, 0.32, 0.35), MAT_STEEL, bevel=0.025)

    # Diagonal X-Bracing struts welded into explicit steel gusset plates flush in I-beam webs (+-2.95, zero floating cut ends!)
    corners = [(-2.95, -2.95), (2.95, -2.95), (2.95, 2.95), (-2.95, 2.95)]
    for i in range(4):
        x0, z0 = corners[i]
        x1, z1 = corners[(i + 1) % 4]
        if i != 2:
            # Extend struts continuously from inside mid-deck (y=2.48) into top sniper deck (y=5.24)
            b.add_cyl(W(x0, 2.48, z0), W(x1, 5.24, z1), 0.082, 0.082, segs=10, color=c_steel, mat_id=MAT_STRUCT)
            b.add_cyl(W(x1, 2.48, z1), W(x0, 5.24, z0), 0.082, 0.082, segs=10, color=c_steel, mat_id=MAT_STRUCT)
            # Welded steel corner gusset plates enveloping every strut termination inside the I-beam pocket
            dx_bay = x1 - x0
            dz_bay = z1 - z0
            along_x = abs(dx_bay) > abs(dz_bay)
            gx_size = (0.34, 0.30, 0.14) if along_x else (0.14, 0.30, 0.34)
            for (gx, gz) in ((x0, z0), (x1, z1)):
                ix = gx + (0.18 if gx < 0 else -0.18) if along_x else gx
                iz = gz if along_x else gz + (0.18 if gz < 0 else -0.18)
                b.add_box(W(ix, 2.66, iz), gx_size, c_dark, MAT_STRUCT, bevel=0.012, segments=1)
                b.add_box(W(ix, 5.04, iz), gx_size, c_dark, MAT_STRUCT, bevel=0.012, segments=1)
            # Bolted central X-intersection splice plate where the two diagonals cross
            mx, mz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
            sp_size = (0.24, 0.24, 0.12) if along_x else (0.12, 0.24, 0.24)
            b.add_box(W(mx, 3.86, mz), sp_size, c_dark, MAT_STRUCT, bevel=0.012, segments=1)
    for (cx, cz) in [(-3.0,-3.0),(0.0,-3.0),(3.0,-3.0),(3.0,0.0),(3.0,3.0),(-3.0,3.0),(-3.0,0.0)]:
        b.add_cyl(W(cx, 5.34, cz), W(cx, 6.55, cz), 0.052, 0.048, segs=10, color=c_steel, mat_id=MAT_STRUCT)
    b.add_cyl(W(-3.0, 6.50, -3.0), W( 3.0, 6.50, -3.0), 0.042, 0.042, segs=10, color=c_steel, mat_id=MAT_STRUCT)
    b.add_cyl(W( 3.0, 6.50, -3.0), W( 3.0, 6.50,  3.0), 0.042, 0.042, segs=10, color=c_steel, mat_id=MAT_STRUCT)
    b.add_cyl(W(-3.0, 6.50, -3.0), W(-3.0, 6.50,  3.0), 0.042, 0.042, segs=10, color=c_steel, mat_id=MAT_STRUCT)

    # Multi-section Smooth Welded Refinery Smokestack (MAT_DRUM!) with soot gradient near top!
    stack_col = _make_smokestack_color_fn((0.52, 0.30, 0.19))
    # Build in 6 stacked vertical sections so vertex-baked soot gradient transitions smoothly
    y_levels = [(-0.10, 0.74), (3.2, 0.71), (6.4, 0.67), (9.6, 0.63), (12.8, 0.60), (16.0, 0.56), (18.8, 0.54)]
    for i in range(len(y_levels) - 1):
        ya, ra = y_levels[i]
        yb, rb = y_levels[i + 1]
        b.add_cyl(W(-1.05, ya, -1.05), W(-1.05, yb, -1.05), ra, rb, segs=22, color=stack_col, mat_id=MAT_DRUM, smooth_deg=75.0)
    # Charred top crown + collar rings + red FAA aviation warning beacon
    b.add_cyl(W(-1.05, 18.2, -1.05), W(-1.05, 19.6, -1.05), 0.62, 0.62, segs=22, color=(0.10, 0.10, 0.10), mat_id=MAT_DRUM)
    for sy in (3.1, 6.3, 9.5, 12.7, 15.9):
        b.add_cyl(W(-1.05, sy, -1.05), W(-1.05, sy + 0.24, -1.05), 0.80 - sy * 0.01, 0.80 - sy * 0.01, segs=22, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W(-1.05, 19.6, -1.05), W(-1.05, 20.4, -1.05), 0.03, 0.03, segs=6, color=c_dark, mat_id=MAT_STEEL)
    b.add_sphere(W(-1.05, 20.5, -1.05), 0.14, (1.0, 0.18, 0.10), MAT_EMISS, segs=8, rings=6)
    # Secondary exhaust stack (MAT_DRUM) + guy wires anchored cleanly inside |x|,|z| <= 20.0
    b.add_cyl(W(1.25, 2.45, -1.25), W(1.25, 12.2, -1.25), 0.34, 0.28, segs=16, color=c_steel, mat_id=MAT_DRUM)
    c_wire = (0.14, 0.14, 0.15)
    b.add_catenary(W(-1.05, 14.5, -1.05), W(-15.0,  9.65, -15.0), sag=0.62, radius=0.020, steps=12, color=c_wire, mat_id=MAT_STRUCT)
    b.add_catenary(W(-1.05, 14.5, -1.05), W( 19.8,  5.25,  19.8), sag=0.78, radius=0.020, steps=12, color=c_wire, mat_id=MAT_STRUCT)
    b.add_catenary(W(-1.05, 12.4, -1.05), W( 19.8,  5.25, -19.8), sag=0.70, radius=0.018, steps=12, color=c_wire, mat_id=MAT_STRUCT)
    b.add_catenary(W(-1.05, 12.4, -1.05), W(-19.8,  5.25,  19.8), sag=0.70, radius=0.018, steps=12, color=c_wire, mat_id=MAT_STRUCT)

    # Flush Industrial Steel Rung Ladders
    add_ladder_mesh(b, 0.0, 3.44, 0.0, 5.60, width=0.60, face='S')
    add_ladder_mesh(b, 3.44, 1.60, 0.0, 2.72, width=0.58, face='E')

    # -------------------------------------------------------------------------
    # D. ZONE 2 & 3: NORTH ELEVATED PIPELINE + WEST PIPE RAMP + NW OIL DERRICK
    # -------------------------------------------------------------------------
    add_flanged_pipe(b, (-8.8, 0.36, 0.0), (-3.1, 2.40, 0.0), radius=0.54, color=c_rust, mat_id=MAT_DRUM)
    for (px, py) in ((-7.6, 0.38), (-5.8, 0.92), (-4.0, 1.50)):
        b.add_box(W(px, py * 0.5 - 0.04, 0.0), (0.34, py * 0.5 + 0.04, 0.72), c_conc, MAT_CONC, bevel=0.04)
    # Grounded Oil Yard hazard pier (y=-0.08..2.50, cy=1.21, hy=1.29 + buried concrete footing plinth, ZERO air gap!)
    b.add_box(W(-3.35, 1.21, 0.0), (0.35, 1.29, 0.85), c_haz, MAT_HAZARD, bevel=0.03)
    b.add_box(W(-3.35, 0.02, 0.0), (0.42, 0.12, 0.92), c_conc, MAT_CONC, bevel=0.025)
    add_valve_wheel(b, (-3.9, 2.08, 0.72), pipe_anchor=(-3.9, 2.08, 0.0), axis='Z', radius=0.28)

    add_flanged_pipe(b, (-14.2, 2.22, -12.8), (13.6, 2.22, -12.8), radius=0.50, color=c_pipe, mat_id=MAT_DRUM)
    b.add_box(W(-0.5, 2.48, -12.8), (13.8, 0.07, 0.66), c_steel, MAT_STRUCT, bevel=0.015)
    add_flanged_pipe(b, (0.0, 2.22, -12.8), (0.0, 2.22, -3.1), radius=0.46, color=c_pipe, mat_id=MAT_DRUM)
    b.add_box(W(0.0, 2.48, -8.0), (0.62, 0.07, 4.9), c_steel, MAT_STRUCT, bevel=0.015)
    add_valve_wheel(b, (-1.1, 2.22, -12.16), pipe_anchor=(-1.1, 2.22, -12.8), axis='Z', radius=0.26)
    add_valve_wheel(b, ( 6.5, 2.22, -12.16), pipe_anchor=( 6.5, 2.22, -12.8), axis='Z', radius=0.26)
    for px in (-10.0, -4.0, 2.0, 8.0, 12.6):
        b.add_cyl(W(px, -0.06, -13.35), W(px, 2.22, -12.8), 0.11, 0.09, segs=10, color=c_steel, mat_id=MAT_STRUCT)
        b.add_cyl(W(px, -0.06, -12.25), W(px, 2.22, -12.8), 0.11, 0.09, segs=10, color=c_steel, mat_id=MAT_STRUCT)
        b.add_box(W(px, 0.06, -12.8), (0.36, 0.18, 0.74), c_conc, MAT_CONC, bevel=0.03)

    # NW Oil Derrick Elevated Corner Platform + Tunnel Support Walls + Smooth Ascent Pipe
    b.add_box(W(-14.8, 2.30, -14.8), (3.0, 0.15, 2.6), c_steel, MAT_STEEL, bevel=0.03)
    b.add_box(W(-17.5, 1.11, -14.8), (0.35, 1.19, 2.5), c_steel, MAT_STEEL, bevel=0.03)
    b.add_box(W(-14.8, 1.11, -17.1), (2.9, 1.19, 0.35), pier_col, MAT_CONC, bevel=0.04)
    add_flanged_pipe(b, (-15.0, 0.32, -7.2), (-15.0, 2.22, -13.2), radius=0.50, color=c_pipe, mat_id=MAT_DRUM)
    for (pz, py) in ((-8.6, 0.48), (-10.6, 1.05)):
        b.add_box(W(-15.0, py * 0.5 - 0.04, pz), (0.68, py * 0.5 + 0.04, 0.34), c_conc, MAT_CONC, bevel=0.03)
    for (dx, dz) in ((-16.8, -16.6), (-13.2, -16.6), (-16.8, -13.4), (-13.2, -13.4)):
        b.add_cyl(W(dx, 2.45, dz), W(-15.0, 9.8, -15.0), 0.10, 0.07, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_box(W(-15.0, 9.8, -15.0), (0.58, 0.28, 0.58), c_rust, MAT_DRUM, bevel=0.04)

    # -------------------------------------------------------------------------
    # E. ZONE 4, 5 & 10: CORRUGATED STEEL SHIPPING CONTAINERS + NORTH BLUE CLIMB CRATE!
    # -------------------------------------------------------------------------
    add_corrugated_container(b, -14.2, 1.32, -3.6, 1.45, 1.32, 3.10, c_blue, MAT_BLUE, hollow=False)
    # Dedicated North Blue Container climb crate flush against East wall (x=-12.75), top y=1.32m!
    # Exact AABB: cx=-12.05, cy=0.66, cz=-3.60, hx=0.70, hy=0.66, hz=1.15
    add_military_crate(b, -12.05, 0.66, -3.60, 0.70, 0.66, 1.15, c_wood, MAT_WOOD)

    add_corrugated_container(b, -14.2, 1.32,  4.4, 1.50, 1.32, 3.20, c_blue, MAT_BLUE, hollow=True, open_doors_ns=True)
    add_corrugated_container(b, -13.6, 1.32, 14.8, 3.60, 1.32, 1.35, c_olive, MAT_OLIVE, hollow=False)
    add_corrugated_container(b,  14.6, 1.32,  1.8, 1.45, 1.32, 3.60, c_red, MAT_RUST, hollow=False)

    # -------------------------------------------------------------------------
    # F. ZONE 6, 7, 8 & 11: GENERATORS + HOLLOW CONTROL ROOM + HOLLOW COMMS SHACK
    # -------------------------------------------------------------------------
    b.add_box(W(-5.4, 0.04, 10.2), (2.18, 0.16, 1.42), c_dark, MAT_STEEL, bevel=0.02)
    b.add_box(W(-5.4, 0.96, 10.2), (2.05, 0.84, 1.30), (0.34, 0.36, 0.38), MAT_STEEL, bevel=0.05, segments=2)
    for lx in (-6.6, -5.8, -5.0, -4.2):
        b.add_box(W(lx, 1.05, 8.89), (0.28, 0.44, 0.04), c_dark, MAT_GUNMET, bevel=0.01)
    b.add_cyl(W(-6.8, 1.78, 10.6), W(-6.8, 2.75, 10.6), 0.085, 0.075, segs=12, color=(0.56, 0.56, 0.54), mat_id=MAT_BRASS)
    b.add_cyl(W(-6.4, 1.78, 10.6), W(-6.4, 2.55, 10.6), 0.075, 0.068, segs=12, color=(0.56, 0.56, 0.54), mat_id=MAT_BRASS)
    add_military_crate(b, -5.4, 0.44, 8.3, 1.2, 0.44, 0.65, c_olive, MAT_OLIVE)

    # Hollow walk-through Control Room & Comms Shack!
    add_hollow_control_room(b)
    add_hollow_comms_shack(b)

    # -------------------------------------------------------------------------
    # G. ZONE 9: SE FUEL DEPOT (TWIN WELDED STEEL OIL SILOS + DESERT FUEL TANKER)
    # -------------------------------------------------------------------------
    for (sx, sz, sh) in ((14.6, 14.5, 4.4), (14.6, 10.6, 3.6)):
        b.add_cyl(W(sx, -0.08, sz), W(sx, sh, sz), 1.46, 1.46, segs=24, color=c_silo, mat_id=MAT_DRUM)
        b.add_cyl(W(sx, sh, sz), W(sx, sh + 0.52, sz), 1.48, 0.36, segs=24, color=c_steel, mat_id=MAT_STEEL)
        for ry in (0.18, sh * 0.42, sh * 0.78, sh - 0.14):
            b.add_cyl(W(sx, ry, sz), W(sx, ry + 0.12, sz), 1.50, 1.50, segs=24, color=c_rust, mat_id=MAT_DRUM)
        b.add_cyl(W(sx, -0.12, sz), W(sx, 0.24, sz), 1.66, 1.62, segs=24, color=(0.54, 0.50, 0.43), mat_id=MAT_CONC)
    add_flanged_pipe(b, (14.6, 3.2, 14.5), (14.6, 3.2, 10.6), radius=0.22, color=c_steel, mat_id=MAT_DRUM)

    # Desert Fuel Tanker Truck at (10.2, 14.0) with tires slightly pressed into sand (min_y = -0.015)
    tx, tz = 10.2, 14.0
    b.add_box(W(tx, 0.55, tz), (2.48, 0.18, 0.86), c_dark, MAT_STEEL, bevel=0.03)
    b.add_box(W(tx - 1.68, 1.31, tz), (0.76, 0.78, 0.90), c_truck, MAT_DRUM, bevel=0.08, segments=2)
    b.add_box(W(tx - 2.40, 0.91, tz), (0.16, 0.36, 0.88), c_truck, MAT_DRUM, bevel=0.05)
    b.add_box(W(tx - 2.52, 0.87, tz), (0.04, 0.26, 0.62), c_dark, MAT_GUNMET, bevel=0.01)
    b.add_box(W(tx - 2.40, 1.55, tz), (0.05, 0.34, 0.74), (0.07, 0.11, 0.14), MAT_GLASS)
    b.add_box(W(tx - 2.55, 0.53, tz), (0.08, 0.12, 0.94), c_steel, MAT_STEEL, bevel=0.02)
    for lz in (-0.68, 0.68):
        b.add_box(W(tx - 2.54, 0.81, tz + lz), (0.04, 0.08, 0.12), (0.95, 0.88, 0.68), MAT_EMISS)
    b.add_cyl(W(tx - 0.92, 0.84, tz - 0.94), W(tx - 0.92, 2.48, tz - 0.94), 0.055, 0.050, segs=10, color=(0.56, 0.56, 0.54), mat_id=MAT_BRASS)
    b.add_cyl(W(tx - 0.72, 1.47, tz), W(tx + 2.28, 1.47, tz), 0.78, 0.78, segs=22, color=c_silo, mat_id=MAT_DRUM)
    for rx in (-0.30, 0.55, 1.40, 2.05):
        b.add_cyl(W(tx + rx, 1.47, tz), W(tx + rx + 0.10, 1.47, tz), 0.81, 0.81, segs=22, color=c_rust, mat_id=MAT_DRUM)
    for mx in (0.15, 1.05, 1.85):
        b.add_cyl(W(tx + mx, 2.21, tz), W(tx + mx, 2.33, tz), 0.18, 0.16, segs=12, color=c_dark, mat_id=MAT_STEEL)
    for wx in (tx - 1.75, tx + 0.68, tx + 1.82):
        for wz in (tz - 0.90, tz + 0.90):
            b.add_cyl(W(wx, 0.425, wz - 0.14), W(wx, 0.425, wz + 0.14), 0.44, 0.44, segs=16, color=c_dark, mat_id=MAT_CLOTH)
            b.add_cyl(W(wx, 0.425, wz - 0.16), W(wx, 0.425, wz + 0.16), 0.22, 0.22, segs=12, color=(0.44, 0.44, 0.46), mat_id=MAT_STEEL)

    # -------------------------------------------------------------------------
    # H. TACTICAL COVER: JERSEY BARRIERS, MILITARY CRATES, SANDBAGS, OIL DRUMS, WOODEN SPOOLS
    # -------------------------------------------------------------------------
    add_jersey_barrier(b, -16.8, 0.61,  10.6, 1.20, 0.61, 0.85, c_conc)
    add_jersey_barrier(b, -10.5, 0.61,   1.2, 0.65, 0.61, 1.85, c_conc)
    add_jersey_barrier(b,  15.2, 0.61, -15.2, 1.80, 0.61, 0.55, c_conc)
    add_jersey_barrier(b,   6.8, 0.61,  -8.2, 1.30, 0.61, 0.65, c_conc)

    add_military_crate(b,  5.6, 0.61,  9.8, 1.50, 0.61, 0.95, c_olive, MAT_OLIVE)
    add_military_crate(b,  6.2, 0.61,  5.2, 0.95, 0.61, 1.10, c_wood,  MAT_WOOD)
    add_military_crate(b, 12.6, 0.61,  1.8, 0.65, 0.61, 1.25, c_olive, MAT_OLIVE)
    add_military_crate(b, -6.8, 0.61, -7.8, 1.10, 0.61, 1.10, c_olive, MAT_OLIVE)

    # Extra grounded weathered timber pallet stacks near loading dock & yard corners
    add_wooden_pallet_stack(b, -17.5, 13.0, layers=2, yaw=0.18)
    add_wooden_pallet_stack(b,   4.8, 14.2, layers=2, yaw=-0.25)

    add_sandbag_cluster(b,  15.2, -14.3, count_x=4, rows=2, yaw=0.05)
    add_sandbag_cluster(b,  -9.6,   1.2, count_x=3, rows=2, yaw=math.pi * 0.5)
    add_sandbag_cluster(b,   6.8,  -7.3, count_x=3, rows=2, yaw=-0.08)
    add_sandbag_cluster(b,  -2.2,   4.1, count_x=3, rows=2, yaw=0.12)

    # Ribbed 55-Gallon Oil Drums (MAT_DRUM = 15, smooth painted/pitted steel, ZERO corrugated ribs!)
    for (dx, dz, col) in drum_spots:
        d_col = _make_drum_oil_fn(col)
        b.add_cyl(W(dx, -0.06, dz), W(dx, 0.92, dz), 0.31, 0.31, segs=18, color=d_col, mat_id=MAT_DRUM, smooth_deg=75.0)
        for ry in (0.28, 0.64):
            b.add_cyl(W(dx, ry, dz), W(dx, ry + 0.045, dz), 0.334, 0.334, segs=18, color=c_dark, mat_id=MAT_DRUM)
        # Top drum chime rim & bung caps
        b.add_cyl(W(dx, 0.90, dz), W(dx, 0.94, dz), 0.315, 0.315, segs=18, color=c_dark, mat_id=MAT_STEEL)
        b.add_cyl(W(dx + 0.14, 0.92, dz), W(dx + 0.14, 0.96, dz), 0.032, 0.032, segs=8, color=c_steel, mat_id=MAT_STEEL)

    # Smooth 32-segment Wooden Industrial Cable Spools with grooved recessed cable coils & timber flange battens
    c_cable = (0.11, 0.11, 0.12)
    c_cable_hi = (0.18, 0.18, 0.20)
    c_groove = (0.05, 0.05, 0.06)
    for sp_idx, (sx, sz) in enumerate(((-11.2, 8.2), (10.6, -2.5), (-3.8, -15.4))):
        # Smooth 32-segment wooden drum flanges + chamfered perimeter rim trim + cross battens
        b.add_cyl(W(sx, -0.06, sz), W(sx, 0.11, sz), 0.68, 0.68, segs=32, color=c_wood, mat_id=MAT_WOOD, smooth_deg=78.0)
        b.add_cyl(W(sx, 0.11, sz), W(sx, 0.125, sz), 0.67, 0.65, segs=32, color=(0.43, 0.33, 0.22), mat_id=MAT_WOOD, smooth_deg=78.0)
        b.add_cyl(W(sx, 0.81, sz), W(sx, 0.92, sz), 0.68, 0.68, segs=32, color=c_wood, mat_id=MAT_WOOD, smooth_deg=78.0)
        b.add_cyl(W(sx, 0.795, sz), W(sx, 0.81, sz), 0.65, 0.67, segs=32, color=(0.43, 0.33, 0.22), mat_id=MAT_WOOD, smooth_deg=78.0)
        for ang_b in (0.0, math.pi * 0.5):
            b.add_box(W(sx, 0.926, sz), (0.61, 0.015, 0.088), (0.44, 0.34, 0.23), MAT_WOOD, bevel=0.006, segments=1, rot_xyz=(0, ang_b + sp_idx * 0.4, 0))
        # Inner wooden core drum (28 segs)
        b.add_cyl(W(sx, 0.11, sz), W(sx, 0.81, sz), 0.38, 0.38, segs=28, color=(0.35, 0.27, 0.18), mat_id=MAT_WOOD, smooth_deg=78.0)
        # 9 tightly-wound grooved recessed industrial power cable coils (32 segs!) with recessed shadow grooves between wraps
        n_turns = 9
        for ti in range(n_turns):
            ty = 0.155 + ti * 0.074
            r_outer = 0.530 + 0.018 * math.sin(ti * 1.35 + sp_idx)
            r_inner = 0.39
            c_turn = c_cable if (ti % 2 == 0) else c_cable_hi
            # Rounded coil ridge (tapered crown)
            b.add_tube(W(sx, ty - 0.026, sz), W(sx, ty + 0.026, sz), r_outer, r_inner, segs=32, color=c_turn, mat_id=MAT_POLYMER, smooth_deg=82.0)
            # Recessed dark shadow groove between adjacent coils
            if ti < n_turns - 1:
                b.add_tube(W(sx, ty + 0.025, sz), W(sx, ty + 0.049, sz), r_outer - 0.028, r_inner, segs=32, color=c_groove, mat_id=MAT_POLYMER, smooth_deg=82.0)
        # Trailing loose cable tail exiting drum smoothly onto sand
        b.add_catenary(W(sx + 0.50, 0.20, sz), W(sx + 0.90, 0.03, sz + 0.28), sag=0.06, radius=0.032, steps=8, segs=10, color=c_cable, mat_id=MAT_POLYMER)
        # Center bolted steel axle hub & 4 perimeter tie-rod bolts
        b.add_cyl(W(sx, 0.92, sz), W(sx, 0.96, sz), 0.13, 0.12, segs=18, color=c_dark, mat_id=MAT_STRUCT)
        for bi in range(4):
            ba = bi * math.pi * 0.5 + 0.4
            b.add_cyl(W(sx + math.cos(ba) * 0.28, 0.92, sz + math.sin(ba) * 0.28),
                      W(sx + math.cos(ba) * 0.28, 0.955, sz + math.sin(ba) * 0.28),
                      0.024, 0.024, segs=8, color=c_steel, mat_id=MAT_STRUCT)

    return b.export(
        os.path.join(OUT_DIR, "oilyard_props.snapmesh"),
        bvh_ao=True,
        ao_rays=18,
        ao_max_dist=2.0,
        ao_strength=0.42,
        verify_inner_terrain=True,
    )


# =============================================================================
# 4. EXTERIOR DESERT DUNES, LAYERED SANDSTONE MESAS & HORIZON LANDMARKS
#    (oilyard_exterior.snapmesh - rendered OUTSIDE the tight inner shadow frustum!)
# =============================================================================
def build_oilyard_exterior():
    """
    230m exterior arid Southwest desert: wind-sculpted smooth sand dunes, sweeping stratified
    sandstone mesa ridges blending smoothly into outer terrain (zero isolated dark horizon blobs),
    nodding oilfield pumpjacks, distant refinery storage silos + 4-leg lattice flare derrick with
    burner shroud & multi-tongued ember flame tip, perimeter floodlight poles,
    and wooden utility poles with catenary power lines.
    """
    b = SnapMeshBuilder(world_ao_mode=True)

    c_steel = (0.28, 0.30, 0.33)
    c_silo  = (0.62, 0.56, 0.45)
    c_rust  = (0.50, 0.28, 0.18)
    c_dark  = (0.14, 0.15, 0.16)
    c_wood  = (0.44, 0.34, 0.23)

    def _smoothstep(e0, e1, x):
        t = min(1.0, max(0.0, (x - e0) / max(1e-6, e1 - e0)))
        return t * t * (3.0 - 2.0 * t)

    def mesa_height(x, z_exp):
        zw = -z_exp
        d_box = max(abs(x), abs(zw))
        if d_box < 20.0:
            return -0.20

        # Smooth wind-sculpted desert dunes rolling continuously outward from compound (20.4m .. 58m)
        t_dune = _smoothstep(20.4, 52.0, d_box)
        warp_d = noise.noise(Vector((x * 0.022, zw * 0.022, 1.2))) * 2.1
        # Asymmetric smooth wind-swept dune crests (no sharp kinks or isolated mounds)
        phase_d = x * 0.068 + zw * 0.038 + warp_d
        dune_w = 0.5 + 0.38 * math.sin(phase_d) + 0.12 * math.sin(phase_d * 2.0 - 0.5)
        swell = 0.5 + 0.5 * noise.noise(Vector((x * 0.016, zw * 0.016, 3.1)))
        dunes = t_dune * (2.2 * dune_w + 2.4 * swell)

        # Layered rocky desert mesa ridges, eroded sandstone benches & rugged Southwest escarpments (36m .. 118m)
        t_far = _smoothstep(36.0, 78.0, d_box)
        r1 = 1.0 - abs(noise.noise(Vector((x * 0.015 + 2.3, zw * 0.015 - 1.9, 5.1))))
        r2 = 1.0 - abs(noise.noise(Vector((x * 0.034 - 4.1, zw * 0.034 + 3.4, 8.7))))
        r3 = 1.0 - abs(noise.noise(Vector((x * 0.072 + 1.1, zw * 0.072 - 5.2, 3.3))))
        ridge_env = _smoothstep(0.18, 0.76, 0.5 + 0.5 * noise.noise(Vector((x * 0.011 - 1.4, zw * 0.011 + 2.2, 2.5))))
        ridged = (r1 ** 1.50) * 0.58 + (r2 ** 1.65) * 0.28 + (r3 ** 1.80) * 0.14
        # Keep NE flare stack pad around (48, -38) gently sloped for stable footing
        d_flare = math.hypot(x - 48.0, zw + 38.0)
        flare_damp = _smoothstep(6.0, 18.0, d_flare)
        raw_mesa = 28.0 * t_far * (0.28 + 0.72 * ridge_env) * max(0.0, ridged * 1.38 - 0.14) * (0.35 + 0.65 * flare_damp)

        # Crisp geological sandstone caprock terraces + talus benches (eliminates Play-Doh domes!)
        if raw_mesa > 1.8:
            step_h = 3.8
            band = math.floor(raw_mesa / step_h)
            frac = (raw_mesa / step_h) - band
            terrace = band + _smoothstep(0.08, 0.42, frac) * 0.86 + frac * 0.14
            mesa = terrace * step_h
            if mesa > 21.0:
                mesa = 21.0 + (mesa - 21.0) * 0.24
        else:
            mesa = raw_mesa

        # Subtle crisp rocky gully micro-relief along mid-ground embankments
        rock_detail = t_dune * 0.55 * noise.noise(Vector((x * 0.09, zw * 0.09, 7.4)))
        return -0.06 + dunes * 0.78 + mesa + rock_detail

    def mesa_color(co, n):
        # Warm golden desert sand grading crisply into stratified terracotta/ochre sandstone cliff bands
        slope = 1.0 - max(0.0, n.y)
        n_warp = noise.noise(co * 0.055 + Vector((1.2, 0.4, 3.1))) * 1.6
        strata_a = 0.5 + 0.5 * math.sin((co.y + n_warp) * 1.65)
        strata_b = 0.5 + 0.5 * math.sin((co.y + n_warp * 0.5) * 4.2 + 1.1)
        strata_band = _smoothstep(0.35, 0.75, strata_a)
        rock_t = _smoothstep(0.12, 0.44, slope)
        sand_r = 0.82 + 0.04 * strata_a
        sand_g = 0.73 + 0.03 * strata_a
        sand_b = 0.56 + 0.02 * strata_a
        # Layered ochre-terracotta & dark ironstone strata on steep cliff faces
        rock_r = 0.58 + 0.15 * strata_band - 0.07 * strata_b
        rock_g = 0.42 + 0.11 * strata_band - 0.06 * strata_b
        rock_b = 0.29 + 0.07 * strata_band - 0.04 * strata_b
        r = sand_r * (1.0 - rock_t) + rock_r * rock_t
        g = sand_g * (1.0 - rock_t) + rock_g * rock_t
        bl = sand_b * (1.0 - rock_t) + rock_b * rock_t
        return (min(1.0, max(0.22, r)), min(1.0, max(0.16, g)), min(1.0, max(0.11, bl)))

    # Cut out interior playable square so exterior terrain never pokes through the inner floor
    def skip_inner(cx, cz_exp):
        return abs(cx) < 19.2 and abs(-cz_exp) < 19.2

    # High-resolution layered rocky desert mesa & dune grid (120x120 for crisp cliff strata!)
    b.add_terrain_grid(
        120, 120, -118.0, 118.0, -118.0, 118.0,
        mesa_height, mesa_color, mat_id=MAT_SAND, smooth_deg=68.0, skip_cell_fn=skip_inner,
    )

    # Angular Fractured Stepped Sandstone Crag Strata & Faceted Talus Escarpments (MAT_SAND, deeply rooted -3.5m!)
    def _add_sandstone_outcrop(ox, oz, sx, sy, sz, yaw=0.0):
        ground_y = mesa_height(ox, -oz)
        # Embed deeply (-3.5m) into sloped desert terrain so zero rock skirts EVER float
        root_y = ground_y - 3.5
        seed_base = ox * 0.17 + oz * 0.23
        cy_cos, cy_sin = math.cos(yaw), math.sin(yaw)

        def _sandstone_col_fn(tier_rgb, y_lo, y_hi):
            tr, tg, tb = tier_rgb
            def fn(co, n):
                # Sedimentary horizontal sandstone strata banding + crevice darkening
                strata = math.sin(co.y * 1.45 + seed_base) * 0.045
                crag_n = noise.noise(Vector((co.x * 0.16, co.y * 0.24, co.z * 0.16))) * 0.065
                crevice = max(0.0, 1.0 - max(0.0, co.y - (ground_y - 1.2)) / max(1.5, sy * 0.45)) * 0.14
                steep_ao = max(0.0, 1.0 - abs(n.y)) * 0.055
                # Blend cleanly within warm ochre/terracotta sandstone (0.46, 0.35, 0.24) .. (0.58, 0.45, 0.30)
                r = max(0.32, min(0.60, tr + strata + crag_n - crevice - steep_ao))
                g = max(0.24, min(0.47, tg + strata * 0.85 + crag_n * 0.82 - crevice * 0.90 - steep_ao * 0.85))
                bl = max(0.16, min(0.32, tb + strata * 0.65 + crag_n * 0.65 - crevice * 0.80 - steep_ao * 0.75))
                return (r, g, bl)
            return fn

        # 3 angular fractured polygonal rock strata wedges tapering into stepped desert mesa caprock
        tiers = [
            (root_y,                ground_y + sy * 0.38, 1.08, 0.92, (0.50, 0.38, 0.26), 0.0),
            (ground_y + sy * 0.32,  ground_y + sy * 0.72, 0.86, 0.74, (0.56, 0.43, 0.29), 0.22),
            (ground_y + sy * 0.66,  ground_y + sy * 1.00, 0.66, 0.56, (0.58, 0.45, 0.30), -0.18),
        ]
        for ti, (y0, y1, r_bot, r_top, tcol, t_off) in enumerate(tiers):
            bm = bmesh.new()
            n_sides = 8
            y_mid = y0 + (y1 - y0) * 0.54
            rings_v = []
            ring_specs = [
                (y0,    r_bot, 0.00),
                (y_mid, 0.5 * (r_bot + r_top) * 1.03, 0.06),
                (y1,    r_top, -0.04),
            ]
            for ri, (ry, r_sc, ledge_bias) in enumerate(ring_specs):
                rv = []
                for si in range(n_sides):
                    ang = (si / float(n_sides)) * 2.0 * math.pi + t_off + ti * 0.31
                    # Deterministic angular fracture facet offset (no soft round pillows!)
                    crag = 0.82 + 0.34 * abs(math.sin(ang * 2.5 + seed_base + ti * 1.7 + ri * 0.45))
                    lx = math.cos(ang) * sx * r_sc * crag * (1.0 + ledge_bias)
                    lz = math.sin(ang) * sz * r_sc * crag * (1.0 + ledge_bias)
                    # Rotate by outcrop yaw & convert to exporter coords via W()
                    wx = ox + lx * cy_cos - lz * cy_sin
                    wz = oz + lx * cy_sin + lz * cy_cos
                    # Subtle uneven stepped caprock ledge height
                    wy = ry + (math.sin(ang * 3.0 + seed_base) * 0.35 if ri == 2 else 0.0)
                    rv.append(bm.verts.new(W(wx, wy, wz)))
                rings_v.append(rv)
            for ri in range(len(rings_v) - 1):
                rA, rB = rings_v[ri], rings_v[ri + 1]
                for si in range(n_sides):
                    sn = (si + 1) % n_sides
                    bm.faces.new((rA[si], rA[sn], rB[sn], rB[si]))
            bm.faces.new(rings_v[-1])
            bm.faces.new(list(reversed(rings_v[0])))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            b._finalize_bm(bm, _sandstone_col_fn(tcol, y0, y1), MAT_SAND, smooth_deg=22.0)

        # 3 angular faceted boulder talus wedges embedded deeply into the base slope (MAT_SAND!)
        for bi in range(3):
            ba = yaw + bi * 2.15 + 0.45
            bx = ox + math.cos(ba) * sx * 0.92
            bz = oz + math.sin(ba) * sz * 0.92
            by = mesa_height(bx, -bz) - 0.95
            bsx = sx * (0.34 + 0.08 * (bi % 2))
            bsy = sy * (0.24 + 0.06 * ((bi + 1) % 2))
            bsz = sz * (0.32 + 0.07 * (bi % 3))
            b.add_sculpted_rock(
                W(bx, by + bsy * 0.35, bz), (bsx, bsy, bsz),
                _sandstone_col_fn((0.46, 0.35, 0.24), by - 1.0, by + bsy),
                mat_id=MAT_SAND, seed=seed_base + bi * 3.7, subdiv=1, crag=0.38, smooth_deg=24.0,
            )

    for (ox, oz, sx, sy, sz, yaw) in [
        (-58.0, -46.0, 11.5, 11.0,  7.5,  0.32),
        (-66.0,   8.0,  9.5,  9.5, 13.0, -0.25),
        (-48.0,  56.0, 13.0, 10.5,  8.0,  0.55),
        ( 12.0,  62.0, 14.5, 12.0,  8.5, -0.18),
        ( 64.0,  34.0, 10.0, 10.5, 12.5,  0.42),
        ( 62.0, -12.0,  9.0,  8.5, 10.5, -0.35),
        ( -8.0, -64.0, 15.0, 13.0,  8.0,  0.12),
    ]:
        _add_sandstone_outcrop(ox, oz, sx, sy, sz, yaw=yaw)

    # Distant NW Industrial Refinery Cracking Tower + Twin LPG Horton Spheres (layered horizon silhouette!)
    cr_x, cr_z = -46.0, -54.0
    cr_b = mesa_height(cr_x, -cr_z) - 0.5
    b.add_cyl(W(cr_x, cr_b, cr_z), W(cr_x, cr_b + 21.0, cr_z), 1.65, 1.35, segs=16, color=(0.48, 0.46, 0.42), mat_id=MAT_STRUCT)
    b.add_cyl(W(cr_x + 4.4, cr_b, cr_z - 1.5), W(cr_x + 4.4, cr_b + 16.5, cr_z - 1.5), 1.15, 0.95, segs=14, color=c_silo, mat_id=MAT_DRUM)
    b.add_cyl(W(cr_x, cr_b + 13.0, cr_z), W(cr_x + 4.4, cr_b + 13.0, cr_z - 1.5), 0.36, 0.36, segs=10, color=c_steel, mat_id=MAT_STRUCT)
    for py_c in (cr_b + 7.0, cr_b + 14.0):
        b.add_box(W(cr_x + 2.2, py_c, cr_z - 0.7), (3.8, 0.14, 1.45), c_dark, MAT_STRUCT)
    # Twin distant weathered matte-painted LPG Horton spheres with dark equatorial weld band & cross-braced legs
    def _lpg_matte_col(co, n):
        dust = max(0.0, 1.0 - max(0.0, n.y * 0.5 + 0.5)) * 0.10
        v = noise.noise(Vector((co.x * 0.35, co.y * 0.35, co.z * 0.35))) * 0.04
        return (0.54 + v - dust, 0.50 + v - dust, 0.44 + v - dust * 0.85)

    for (hx, hz) in ((-35.0, -56.0), (-28.5, -54.0)):
        hb = mesa_height(hx, -hz) - 0.65
        # Dusty matte desert-khaki painted tank sphere (MAT_CONC -> matte industrial paint, zero soap-bubble shine!)
        b.add_sphere(W(hx, hb + 4.4, hz), 2.55, _lpg_matte_col, MAT_CONC, segs=16, rings=10)
        # Dark weathered-steel equatorial weld seam band + top relief valve neck
        b.add_tube(W(hx, hb + 4.28, hz), W(hx, hb + 4.52, hz), 2.59, 2.48, segs=16, color=(0.24, 0.23, 0.22), mat_id=MAT_STRUCT)
        b.add_cyl(W(hx, hb + 6.85, hz), W(hx, hb + 7.45, hz), 0.24, 0.20, segs=8, color=c_steel, mat_id=MAT_STRUCT)
        # 6 structural steel support legs + diagonal cross-bracing tie rods seated deeply into desert slope
        n_legs = 6
        leg_pts = []
        for li in range(n_legs):
            la = li * (2.0 * math.pi / n_legs) + 0.25
            lx = hx + math.cos(la) * 2.22
            lz = hz + math.sin(la) * 2.22
            leg_pts.append((lx, lz))
            b.add_cyl(W(lx, hb - 0.35, lz), W(lx, hb + 4.4, lz), 0.16, 0.14, segs=6, color=(0.26, 0.26, 0.27), mat_id=MAT_STRUCT)
        for li in range(n_legs):
            ax_l, az_l = leg_pts[li]
            bx_l, bz_l = leg_pts[(li + 1) % n_legs]
            b.add_cyl(W(ax_l, hb + 0.9, az_l), W(bx_l, hb + 3.1, bz_l), 0.055, 0.055, segs=5, color=c_dark, mat_id=MAT_STRUCT)
            b.add_cyl(W(bx_l, hb + 0.9, bz_l), W(ax_l, hb + 3.1, az_l), 0.055, 0.055, segs=5, color=c_dark, mat_id=MAT_STRUCT)

    # 3 Distant Arid Oilfield Nodding Pumpjacks seated firmly on exterior dune height
    add_pumpjack(b, -32.0, -34.0, base_y=mesa_height(-32.0,  34.0) - 0.15, yaw= 0.45, scale=1.25)
    add_pumpjack(b,  36.0, -26.0, base_y=mesa_height( 36.0,  26.0) - 0.15, yaw=-0.85, scale=1.18)
    add_pumpjack(b, -38.0,  16.0, base_y=mesa_height(-38.0, -16.0) - 0.15, yaw= 1.20, scale=1.15)

    # Distant NE Refinery Silo Cluster + Elevated Pipe Bridge + Realistic Lattice Flare Derrick!
    silo_base = mesa_height(42.0, 42.0) - 0.4
    for (sx, sz, rad, sh) in (
        (36.0, -44.0, 3.4, 11.5),
        (44.5, -45.5, 3.0,  9.8),
        (39.0, -52.5, 3.2, 10.6),
    ):
        sb = mesa_height(sx, -sz) - 0.4
        b.add_cyl(W(sx, sb, sz), W(sx, sb + sh, sz), rad, rad, segs=20, color=c_silo, mat_id=MAT_DRUM)
        b.add_cyl(W(sx, sb + sh, sz), W(sx, sb + sh + 1.2, sz), rad * 1.02, rad * 0.25, segs=20, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(sx, sb + sh * 0.5, sz), W(sx, sb + sh * 0.5 + 0.25, sz), rad * 1.03, rad * 1.03, segs=20, color=c_rust, mat_id=MAT_DRUM)
    # Pipe connecting distant silos
    b.add_cyl(W(36.0, silo_base + 8.0, -44.0), W(44.5, silo_base + 8.0, -45.5), 0.35, 0.35, segs=12, color=c_steel, mat_id=MAT_DRUM)

    # REALISTIC REFINERY FLARE STACK:
    # Dark-steel 4-leg tapered lattice derrick + central gas riser + burner shroud cage
    # + multi-tongued tapered ember flame tip (alpha smoke wisps emitted dynamically at runtime)
    fx, fz = 48.0, -38.0
    fb = mesa_height(fx, -fz) - 0.5
    fh = 25.5
    c_derrick = (0.16, 0.17, 0.19)
    # Concrete footing pad
    b.add_box(W(fx, fb + 0.35, fz), (1.95, 0.45, 1.95), (0.56, 0.52, 0.44), MAT_CONC, bevel=0.05, segments=1)
    # Central gas riser pipe rising inside the lattice derrick
    b.add_cyl(W(fx, fb + 0.5, fz), W(fx, fb + fh + 0.6, fz), 0.30, 0.22, segs=12, color=c_derrick, mat_id=MAT_DRUM)
    # 4 tapered steel lattice corner legs + 6 structural bays (horizontal girts + X-bracing)
    n_bays = 6
    def _derrick_half(t_h):
        return 1.55 * (1.0 - t_h) + 0.46 * t_h
    corner_signs = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)]
    for (sx_c, sz_c) in corner_signs:
        h0 = _derrick_half(0.0)
        h1 = _derrick_half(1.0)
        b.add_cyl(
            W(fx + sx_c * h0, fb + 0.5, fz + sz_c * h0),
            W(fx + sx_c * h1, fb + fh,  fz + sz_c * h1),
            0.11, 0.075, segs=6, color=c_derrick, mat_id=MAT_STEEL,
        )
    for bi in range(n_bays):
        t0 = bi / float(n_bays)
        t1 = (bi + 1) / float(n_bays)
        y0 = fb + 0.5 + (fh - 0.5) * t0
        y1 = fb + 0.5 + (fh - 0.5) * t1
        hw0 = _derrick_half(t0)
        hw1 = _derrick_half(t1)
        for ci in range(4):
            sx0, sz0 = corner_signs[ci]
            sx1, sz1 = corner_signs[(ci + 1) % 4]
            p00 = W(fx + sx0 * hw0, y0, fz + sz0 * hw0)
            p10 = W(fx + sx1 * hw0, y0, fz + sz1 * hw0)
            p01 = W(fx + sx0 * hw1, y1, fz + sz0 * hw1)
            p11 = W(fx + sx1 * hw1, y1, fz + sz1 * hw1)
            # Top horizontal girt of bay
            b.add_cyl(p01, p11, 0.052, 0.052, segs=5, color=c_derrick, mat_id=MAT_STEEL)
            # Alternating X-bracing struts
            b.add_cyl(p00, p11, 0.042, 0.042, segs=5, color=c_derrick, mat_id=MAT_STEEL)
            b.add_cyl(p10, p01, 0.042, 0.042, segs=5, color=c_derrick, mat_id=MAT_STEEL)
    # Top maintenance catwalk ring + cylindrical louvered burner shroud cage
    top_y = fb + fh
    b.add_tube(W(fx, top_y - 0.15, fz), W(fx, top_y + 0.05, fz), 0.78, 0.44, segs=12, color=c_steel, mat_id=MAT_STEEL)
    b.add_tube(W(fx, top_y + 0.15, fz), W(fx, top_y + 1.35, fz), 0.52, 0.40, segs=12, color=(0.11, 0.11, 0.12), mat_id=MAT_STEEL)
    # Shroud cage vertical ribs & top wind ring
    for ri in range(8):
        ra = ri * math.pi * 0.25
        rx_c = fx + math.cos(ra) * 0.56
        rz_c = fz + math.sin(ra) * 0.56
        b.add_cyl(W(rx_c, top_y + 0.05, rz_c), W(rx_c, top_y + 1.55, rz_c), 0.032, 0.028, segs=5, color=c_dark, mat_id=MAT_STEEL)
    b.add_tube(W(fx, top_y + 1.48, fz), W(fx, top_y + 1.62, fz), 0.60, 0.48, segs=12, color=c_dark, mat_id=MAT_STEEL)

    # Dark scorched-steel burner crown collar + 3 pilot igniter nozzles + compact glowing pilot core
    # (Rigid geometric flame cones removed; runtime emits soft alpha-blended flame & smoke wisps!)
    flame_y = top_y + 1.32
    b.add_tube(W(fx, top_y + 1.25, fz), W(fx, top_y + 1.78, fz), 0.46, 0.34, segs=12, color=(0.09, 0.09, 0.10), mat_id=MAT_STRUCT)
    for pi_a in range(3):
        ang_p = pi_a * (2.0 * math.pi / 3.0) + 0.4
        px_p = fx + math.cos(ang_p) * 0.48
        pz_p = fz + math.sin(ang_p) * 0.48
        b.add_cyl(W(px_p, top_y + 0.90, pz_p), W(fx + math.cos(ang_p) * 0.34, top_y + 1.72, fz + math.sin(ang_p) * 0.34),
                  0.042, 0.028, segs=6, color=(0.12, 0.12, 0.13), mat_id=MAT_STRUCT)
    # Subtle compact glowing pilot ember core nestled cleanly inside burner lip (zero tall yellow pyramid!)
    b.add_sphere(W(fx, flame_y + 0.24, fz), (0.24, 0.28, 0.24), (1.0, 0.56, 0.14), MAT_EMISS, segs=10, rings=6)
    flare_tip_x = fx
    flare_tip_y = flame_y + 0.52
    flare_tip_z = fz
    print(f"[OilYard Flare] Burner base=({fx:.3f}, {flame_y:.3f}, {fz:.3f}), Ember tip=({flare_tip_x:.3f}, {flare_tip_y:.3f}, {flare_tip_z:.3f})")

    # 4 Industrial Perimeter Floodlight Towers positioned just outside compound corners (±20.9, ±20.9)
    flood_corners = [(-20.9, -20.9), (20.9, -20.9), (20.9, 20.9), (-20.9, 20.9)]
    for (lx, lz) in flood_corners:
        ly0 = mesa_height(lx, -lz) - 0.35
        b.add_cyl(W(lx, ly0, lz), W(lx, 12.6, lz), 0.25, 0.14, segs=10, color=c_steel, mat_id=MAT_STEEL)
        b.add_box(W(lx, 12.7, lz), (1.05, 0.14, 0.18), c_steel, MAT_STEEL, bevel=0.02)
        for ox in (-0.65, 0.0, 0.65):
            b.add_box(W(lx + ox, 12.65, lz + (-0.20 if lz > 0 else 0.20)), (0.20, 0.14, 0.08), (1.0, 0.94, 0.78), MAT_EMISS)

    # Exterior Wooden Utility Power Poles (MAT_WOOD!) + Drooping Catenary Power Lines!
    pole_coords = [
        (-25.0, -25.0), (-25.0,   0.0), (-25.0,  25.0),
        ( 25.0, -25.0), ( 25.0,   0.0), ( 25.0,  25.0),
    ]
    pole_tops = []
    for (px, pz) in pole_coords:
        py0 = mesa_height(px, -pz) - 0.45
        top_y = py0 + 10.2
        b.add_cyl(W(px, py0, pz), W(px, top_y, pz), 0.19, 0.13, segs=10, color=c_wood, mat_id=MAT_WOOD)
        # Wooden crossarm + ceramic insulators
        b.add_box(W(px, top_y - 0.55, pz), (1.25, 0.10, 0.10), c_wood, MAT_WOOD, bevel=0.015)
        for ix in (-1.05, 0.0, 1.05):
            b.add_cyl(W(px + ix, top_y - 0.45, pz), W(px + ix, top_y - 0.26, pz), 0.045, 0.032, segs=6, color=(0.45, 0.48, 0.50), mat_id=MAT_STEEL)
        pole_tops.append((px, top_y - 0.30, pz))

    # Connect utility poles along West and East lines + tap lines with smooth multi-segment catenary sag & weathered-steel albedo
    c_line = (0.14, 0.14, 0.15)
    for (ia, ib) in ((0, 1), (1, 2), (3, 4), (4, 5)):
        pa, pb = pole_tops[ia], pole_tops[ib]
        for ox in (-1.05, 1.05):
            b.add_catenary(W(pa[0] + ox, pa[1], pa[2]), W(pb[0] + ox, pb[1], pb[2]), sag=1.18, radius=0.025, steps=12, segs=6, color=c_line, mat_id=MAT_STRUCT)
    # Tap catenary lines from outer poles to corner floodlight masts
    b.add_catenary(W(pole_tops[0][0], pole_tops[0][1], pole_tops[0][2]), W(-20.9, 12.2, -20.9), sag=0.50, radius=0.021, steps=10, segs=6, color=c_line, mat_id=MAT_STRUCT)
    b.add_catenary(W(pole_tops[2][0], pole_tops[2][1], pole_tops[2][2]), W(-20.9, 12.2,  20.9), sag=0.50, radius=0.021, steps=10, segs=6, color=c_line, mat_id=MAT_STRUCT)
    b.add_catenary(W(pole_tops[3][0], pole_tops[3][1], pole_tops[3][2]), W( 20.9, 12.2, -20.9), sag=0.50, radius=0.021, steps=10, segs=6, color=c_line, mat_id=MAT_STRUCT)
    b.add_catenary(W(pole_tops[5][0], pole_tops[5][1], pole_tops[5][2]), W( 20.9, 12.2,  20.9), sag=0.50, radius=0.021, steps=10, segs=6, color=c_line, mat_id=MAT_STRUCT)

    return b.export(
        os.path.join(OUT_DIR, "oilyard_exterior.snapmesh"),
        bvh_ao=True,
        ao_rays=14,
        ao_max_dist=6.0,
        ao_strength=0.38,
        verify_exterior_terrain=True,
    )


if __name__ == "__main__":
    print("=== Building PLAY.SNAPSHOT Round 1 Operators, Inner Arena & Exterior Mesas ===")
    build_operator_torso()
    build_operator_leg()
    build_oilyard_props()
    build_oilyard_exterior()
    print("=== World & Operator Blender Build Complete ===")

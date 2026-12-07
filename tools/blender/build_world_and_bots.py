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
    Origin at hip center (y=0.72m world). Oriented +Z forward (mirrored to -Z on export).
    Includes true BVH contact AO baking under vest, pouches, helmet brim, and arms.
    """
    b = SnapMeshBuilder(world_ao_mode=False)

    c_shirt   = (0.49, 0.44, 0.35)   # Arid coyote combat shirt
    c_sleeve  = (0.45, 0.40, 0.32)   # Weathered ripstop sleeves
    c_carrier = (0.30, 0.24, 0.19)   # Coyote-umber Crye JPC plate carrier (crisp dark silhouette vs sand)
    c_pouch   = (0.23, 0.20, 0.16)   # Cordura nylon pouches & MOLLE
    c_molle   = (0.36, 0.31, 0.24)   # Raised MOLLE webbing straps
    c_bala    = (0.15, 0.15, 0.14)   # Matte charcoal ripstop balaclava
    c_helm    = (0.31, 0.29, 0.23)   # Matte tan-olive FAST ballistic helmet
    c_dark    = (0.12, 0.13, 0.14)   # Anodized rails / gunmetal / gloves
    c_lens    = (0.06, 0.09, 0.12)   # Smoked reflective ballistic goggle polycarbonate
    c_gun     = (0.13, 0.14, 0.16)   # Parkerized M4 Carbine
    c_patch   = (0.46, 0.42, 0.34)   # Subdued Velcro shoulder/helmet IR patch

    # 1. ANATOMICAL V-TAPER TORSO + WAIST + NECK COLLAR
    torso_rings = [
        ((0.0, -0.02,  0.00), 0.165, 0.115, (0, 0, 0), _torso_profile(0.00)),
        ((0.0,  0.08,  0.00), 0.158, 0.112, (0, 0, 0), _torso_profile(0.02)),
        ((0.0,  0.20,  0.005),0.178, 0.126, (0, 0, 0), _torso_profile(0.05)),
        ((0.0,  0.34,  0.010),0.208, 0.142, (0, 0, 0), _torso_profile(0.11)),
        ((0.0,  0.45,  0.005),0.222, 0.132, (0, 0, 0), _torso_profile(0.08)),
        ((0.0,  0.52, -0.005),0.135, 0.095, (0, 0, 0), _torso_profile(0.00)),
        ((0.0,  0.56, -0.005),0.082, 0.080, (0, 0, 0), None),
    ]
    b.add_organic_loft(
        torso_rings, segs=10, color=c_shirt, mat_id=MAT_CLOTH,
        subsurf_levels=1, cloth_amp=0.0050, cloth_freq=18.0, smooth_deg=88.0,
    )

    # 2. BATTLE BELT + COBRA BUCKLE + DUMP POUCH + DROP-LEG HOLSTER
    belt_rings = [
        ((0.0, 0.00, 0.0), 0.180, 0.128, (0, 0, 0)),
        ((0.0, 0.035,0.0), 0.186, 0.133, (0, 0, 0)),
        ((0.0, 0.070,0.0), 0.180, 0.128, (0, 0, 0)),
    ]
    b.add_organic_loft(belt_rings, segs=12, color=c_pouch, mat_id=MAT_CLOTH, subsurf_levels=0, cloth_amp=0.0015)
    b.add_box((0.0, 0.035, 0.136), (0.034, 0.022, 0.012), c_dark, MAT_GUNMET, bevel=0.004, segments=1)
    b.add_box((0.196, -0.02, 0.015), (0.036, 0.072, 0.055), c_dark, MAT_POLYMER, bevel=0.010, segments=1)
    b.add_box((-0.14, 0.01, -0.115), (0.055, 0.068, 0.042), c_pouch, MAT_CLOTH, bevel=0.012, segments=1)

    # 3. SCULPTED CRYE JPC BALLISTIC PLATE CARRIER + 3D MOLLE STRIPS + MAG POUCHES + HYDRATION PACK
    b.add_subsurf_box((0.0, 0.31,  0.145), (0.144, 0.170, 0.034), c_carrier, MAT_CLOTH, levels=1, rot_xyz=(-0.05, 0, 0), crease_amp=0.003)
    b.add_subsurf_box((0.0, 0.32, -0.138), (0.146, 0.176, 0.036), c_carrier, MAT_CLOTH, levels=1, rot_xyz=( 0.04, 0, 0), crease_amp=0.003)
    # Contoured cummerbund side bands wrapping ribcage
    b.add_box((-0.178, 0.24, 0.0), (0.042, 0.075, 0.132), c_carrier, MAT_CLOTH, bevel=0.014, segments=1)
    b.add_box(( 0.178, 0.24, 0.0), (0.042, 0.075, 0.132), c_carrier, MAT_CLOTH, bevel=0.014, segments=1)
    # Raised horizontal MOLLE webbing straps across front chest
    for my in (0.345, 0.382, 0.418):
        b.add_box((0.0, my, 0.174), (0.112, 0.009, 0.007), c_molle, MAT_CLOTH, bevel=0.0015, segments=1)
    # Padded shoulder straps curving over trapezius
    for sx in (-0.118, 0.118):
        _add_organic_limb(b, [
            ((sx, 0.44,  0.115), 0.036, 0.014),
            ((sx, 0.50,  0.045), 0.038, 0.016),
            ((sx, 0.50, -0.045), 0.038, 0.016),
            ((sx, 0.44, -0.115), 0.036, 0.014),
        ], c_carrier, MAT_CLOTH, segs=6, subsurf=0, cloth_amp=0.001)
    # Triple 5.56 STANAG mag pouches on front plate + exposed magazine tops
    for px in (-0.088, 0.0, 0.088):
        b.add_box((px, 0.225, 0.184), (0.036, 0.068, 0.028), c_pouch, MAT_CLOTH, bevel=0.009, segments=1)
        b.add_box((px, 0.295, 0.182), (0.025, 0.024, 0.014), c_dark, MAT_GUNMET, bevel=0.003, segments=1)
    # Admin Velcro patch + PTT comms box
    b.add_box((0.0, 0.398, 0.178), (0.072, 0.034, 0.012), c_patch, MAT_CLOTH, bevel=0.004, segments=1)
    b.add_box((-0.105, 0.418, 0.166), (0.022, 0.034, 0.018), c_dark, MAT_POLYMER, bevel=0.004, segments=1)
    # Sculpted tactical assault hydration pack on back + PRC-152 whip antenna
    b.add_subsurf_box((0.0, 0.31, -0.205), (0.128, 0.175, 0.056), c_pouch, MAT_CLOTH, levels=1, crease_amp=0.005, crease_freq=14.0)
    b.add_cyl((-0.145, 0.45, -0.175), (-0.175, 0.88, -0.205), 0.0045, 0.0025, segs=5, color=c_dark, mat_id=MAT_POLYMER)

    # 4. ANATOMICAL NECK + SCULPTED BALACLAVA HEAD + HIGH-CUT FAST BALLISTIC HELMET
    head_rings = [
        ((0.0, 0.55,  0.000), 0.064, 0.064, (0, 0, 0), None),
        ((0.0, 0.62,  0.008), 0.068, 0.076, (0, 0, 0), None),
        ((0.0, 0.68,  0.018), 0.084, 0.098, (0, 0, 0), _head_profile(0.8)),
        ((0.0, 0.76,  0.012), 0.099, 0.114, (0, 0, 0), _head_profile(0.25)),
        ((0.0, 0.84, -0.002), 0.098, 0.114, (0, 0, 0), None),
        ((0.0, 0.885,-0.008), 0.062, 0.074, (0, 0, 0), None),
    ]
    b.add_organic_loft(
        head_rings, segs=10, color=c_bala, mat_id=MAT_CLOTH,
        subsurf_levels=1, cloth_amp=0.0018, cloth_freq=24.0, smooth_deg=88.0,
    )
    # High-Cut Ops-Core FAST Ballistic Helmet shell with distinct brow overhang
    helm_rings = [
        ((0.0, 0.780, -0.004), 0.118, 0.136, (-0.08, 0, 0), None),
        ((0.0, 0.825, -0.003), 0.126, 0.144, (-0.03, 0, 0), None),
        ((0.0, 0.875, -0.006), 0.114, 0.128, ( 0.00, 0, 0), None),
        ((0.0, 0.916, -0.008), 0.052, 0.062, ( 0.00, 0, 0), None),
    ]
    b.add_organic_loft(helm_rings, segs=10, color=c_helm, mat_id=MAT_POLYMER, subsurf_levels=1, cloth_amp=0.0005, smooth_deg=88.0)
    # Side ARC Accessory Rails + Rear Counterweight Battery Pack + Helmet IR Strobe
    for sx in (-0.126, 0.126):
        b.add_box((sx, 0.795, 0.012), (0.010, 0.016, 0.072), c_dark, MAT_POLYMER, bevel=0.003, segments=1)
    b.add_box((0.0, 0.775, -0.145), (0.055, 0.032, 0.024), c_pouch, MAT_POLYMER, bevel=0.008, segments=1)
    b.add_box((0.0, 0.905, -0.052), (0.022, 0.014, 0.032), c_dark, MAT_POLYMER, bevel=0.003, segments=1)

    # Peltor ComTac Tactical Ear-Pro Headset + Curved Boom Mic
    for sx in (-0.118, 0.118):
        b.add_box((sx, 0.735, -0.006), (0.024, 0.044, 0.036), c_pouch, MAT_POLYMER, bevel=0.010, segments=1)
    _add_organic_limb(b, [
        ((-0.118, 0.722, 0.022), 0.004, 0.004),
        ((-0.092, 0.695, 0.088), 0.004, 0.004),
        ((-0.035, 0.692, 0.122), 0.006, 0.006),
    ], c_dark, MAT_POLYMER, segs=5, subsurf=0, cloth_amp=0.0)

    # Wilcox NVG Shroud + Dual-Tube Articulated Binocular NVGs (flipped up on helmet brow)
    b.add_box((0.0, 0.838, 0.132), (0.034, 0.030, 0.018), c_dark, MAT_GUNMET, bevel=0.003, segments=1)
    b.add_box((0.0, 0.868, 0.156), (0.052, 0.014, 0.018), c_dark, MAT_GUNMET, bevel=0.003, segments=1)
    for nx in (-0.036, 0.036):
        b.add_cyl((nx, 0.862, 0.142), (nx, 0.905, 0.195), 0.019, 0.021, segs=8, color=c_dark, mat_id=MAT_POLYMER)
        b.add_cyl((nx, 0.903, 0.192), (nx, 0.910, 0.200), 0.016, 0.016, segs=8, color=(0.08, 0.16, 0.22), mat_id=MAT_GLASS)

    # Curved Smoked-Glass Ballistic Goggles
    goggle_rings = [
        ((-0.092, 0.758, 0.088), 0.012, 0.026, (0, 0.65, 0)),
        ((-0.052, 0.758, 0.126), 0.012, 0.028, (0, 0.25, 0)),
        (( 0.000, 0.760, 0.138), 0.012, 0.026, (0, 0.00, 0)),
        (( 0.052, 0.758, 0.126), 0.012, 0.028, (0,-0.25, 0)),
        (( 0.092, 0.758, 0.088), 0.012, 0.026, (0,-0.65, 0)),
    ]
    b.add_organic_loft(goggle_rings, segs=8, color=c_dark, mat_id=MAT_POLYMER, subsurf_levels=0, smooth_deg=75.0)
    lens_rings = [
        ((-0.076, 0.758, 0.106), 0.008, 0.020, (0, 0.45, 0)),
        (( 0.000, 0.760, 0.145), 0.008, 0.021, (0, 0.00, 0)),
        (( 0.076, 0.758, 0.106), 0.008, 0.020, (0,-0.45, 0)),
    ]
    b.add_organic_loft(lens_rings, segs=8, color=c_lens, mat_id=MAT_GLASS, subsurf_levels=0, smooth_deg=85.0)

    # 5. SCULPTED ANATOMICAL ARMS + TACTICAL GLOVES
    _add_organic_limb(b, [
        ((0.205, 0.455, -0.005), 0.076, 0.074),
        ((0.260, 0.355,  0.035), 0.064, 0.062),
        ((0.265, 0.278,  0.115), 0.055, 0.054),
        ((0.180, 0.295,  0.275), 0.036, 0.034),
    ], c_sleeve, MAT_CLOTH, segs=6, subsurf=1, cloth_amp=0.0040)
    b.add_box((0.175, 0.295, 0.300), (0.036, 0.038, 0.044), c_dark, MAT_CLOTH, bevel=0.012, segments=1)

    _add_organic_limb(b, [
        ((-0.205, 0.455, -0.005), 0.076, 0.074),
        ((-0.240, 0.355,  0.075), 0.064, 0.062),
        ((-0.180, 0.282,  0.215), 0.054, 0.052),
        (( 0.115, 0.312,  0.475), 0.036, 0.034),
    ], c_sleeve, MAT_CLOTH, segs=6, subsurf=1, cloth_amp=0.0040)
    b.add_box((0.145, 0.318, 0.495), (0.036, 0.036, 0.045), c_dark, MAT_CLOTH, bevel=0.012, segments=1)

    # 6. HIGH-DETAIL 3RD-PERSON M4A1 SOPMOD CARBINE (polymer stock/grip/rails = MAT_POLYMER)
    gx = 0.168
    b.add_box((gx, 0.345, 0.355), (0.024, 0.038, 0.115), c_gun, MAT_GUNMET, bevel=0.005, segments=1)
    b.add_box((gx, 0.280, 0.282), (0.017, 0.055, 0.022), c_dark, MAT_POLYMER, bevel=0.004, segments=1, rot_xyz=(-0.30, 0, 0))
    b.add_cyl((gx, 0.355, 0.240), (gx, 0.355, 0.095), 0.016, 0.016, segs=8, color=c_dark, mat_id=MAT_GUNMET)
    b.add_box((gx, 0.335, 0.115), (0.024, 0.052, 0.075), c_pouch, MAT_POLYMER, bevel=0.008, segments=1)
    b.add_box((gx, 0.348, 0.540), (0.026, 0.028, 0.105), c_dark, MAT_GUNMET, bevel=0.004, segments=1)
    b.add_box((gx, 0.386, 0.575), (0.018, 0.014, 0.042), c_pouch, MAT_POLYMER, bevel=0.003, segments=1)
    b.add_cyl((gx, 0.320, 0.515), (gx, 0.260, 0.515), 0.012, 0.011, segs=6, color=c_dark, mat_id=MAT_POLYMER)
    b.add_cyl((gx, 0.350, 0.640), (gx, 0.350, 0.820), 0.011, 0.010, segs=8, color=c_dark, mat_id=MAT_GUNMET)
    b.add_cyl((gx, 0.350, 0.815), (gx, 0.350, 0.865), 0.013, 0.013, segs=8, color=c_gun, mat_id=MAT_GUNMET)
    b.add_box((gx, 0.250, 0.405), (0.014, 0.078, 0.028), c_pouch, MAT_GUNMET, bevel=0.004, segments=1, rot_xyz=(0.16, 0, 0))
    b.add_box((gx, 0.398, 0.355), (0.022, 0.026, 0.048), c_dark, MAT_GUNMET, bevel=0.004, segments=1)

    return b.export(os.path.join(OUT_DIR, "operator_torso.snapmesh"), bvh_ao=True, ao_rays=16, ao_max_dist=0.45, ao_strength=0.62)


def build_operator_leg():
    """
    Catmull-Clark subdivided bloused tactical combat trouser + Crye kneepad + sculpted desert combat boot.
    Origin at hip socket (y=0.72 world), boot sole contacts ground cleanly at y=-0.722 (world y=-0.002).
    """
    b = SnapMeshBuilder(world_ao_mode=False)
    c_pant  = (0.47, 0.42, 0.33)
    c_pad   = (0.17, 0.16, 0.14)
    c_boot  = (0.36, 0.29, 0.21)
    c_sole  = (0.14, 0.13, 0.12)

    leg_rings = [
        ((0.0,  0.015, 0.000), 0.095, 0.093, (0, 0, 0)),
        ((0.0, -0.14,  0.010), 0.090, 0.088, (0, 0, 0)),
        ((0.0, -0.32,  0.016), 0.070, 0.070, (0, 0, 0)),
        ((0.0, -0.46,  0.000), 0.072, 0.072, (0, 0, 0)),
        ((0.0, -0.59, -0.004), 0.058, 0.058, (0, 0, 0)),
    ]
    b.add_organic_loft(
        leg_rings, segs=8, color=c_pant, mat_id=MAT_CLOTH,
        subsurf_levels=1, cloth_amp=0.0050, cloth_freq=18.0, smooth_deg=88.0,
    )
    # Cargo pocket + Crye curved hard-shell kneepad
    b.add_box((0.068, -0.18, 0.006), (0.026, 0.068, 0.052), (0.42, 0.37, 0.29), MAT_CLOTH, bevel=0.010, segments=1)
    b.add_subsurf_box((0.0, -0.34, 0.068), (0.054, 0.064, 0.026), c_pad, MAT_POLYMER, levels=1, crease_amp=0.001)

    # Sculpted desert combat boot + Vibram lugged outsole seated cleanly at y=-0.722 (ground y=0.0 when hip=0.72)
    boot_rings = [
        ((0.0, -0.57, -0.002), 0.054, 0.056, (0, 0, 0)),
        ((0.0, -0.64,  0.018), 0.057, 0.078, (0, 0, 0)),
        ((0.0, -0.695, 0.050), 0.061, 0.116, (0, 0, 0)),
    ]
    b.add_organic_loft(boot_rings, segs=8, color=c_boot, mat_id=MAT_CLOTH, subsurf_levels=1, cloth_amp=0.0012, smooth_deg=82.0)
    b.add_box((0.0, -0.712, 0.052), (0.062, 0.011, 0.120), c_sole, MAT_POLYMER, bevel=0.005, segments=1)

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


def add_ibeam(b, p0, p1, w=0.58, d=0.58, flange=0.09, web=0.09, color=(0.26, 0.28, 0.31), mat_id=MAT_STEEL):
    """True structural H-profile / I-beam steel column (embedded firmly into ground at bottom)."""
    x0, y0, z0 = p0
    x1, y1, z1 = p1
    cy = 0.5 * (y0 + y1)
    hy = 0.5 * abs(y1 - y0)
    b.add_box(W(x0, cy, z0 - d * 0.5 + flange * 0.5), (w * 0.5, hy, flange * 0.5), color, mat_id, bevel=0.015, segments=1)
    b.add_box(W(x0, cy, z0 + d * 0.5 - flange * 0.5), (w * 0.5, hy, flange * 0.5), color, mat_id, bevel=0.015, segments=1)
    b.add_box(W(x0, cy, z0), (web * 0.5, hy, d * 0.5 - flange * 0.5), color, mat_id, bevel=0.012, segments=1)
    # Bolted steel baseplate sunk -0.10m into sand so column never floats
    b.add_box(W(x0, -0.02, z0), (w * 0.68, 0.08, d * 0.68), (0.20, 0.21, 0.22), MAT_STEEL, bevel=0.018, segments=1)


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


def add_valve_wheel(b, center, axis='Z', radius=0.26, color=(0.62, 0.17, 0.13)):
    """Industrial red cast-iron refinery handwheel valve with stem and 4 spokes."""
    cx, cy, cz = center
    c = Vector(W(cx, cy, cz))
    b.add_cyl(c - Vector((0, 0, 0.18 if axis == 'Z' else 0)), c, 0.032, 0.032, segs=8, color=(0.24, 0.25, 0.26), mat_id=MAT_STEEL)
    segs = 12
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        p0 = c + Vector((math.cos(a0) * radius, math.sin(a0) * radius, 0))
        p1 = c + Vector((math.cos(a1) * radius, math.sin(a1) * radius, 0))
        b.add_cyl(p0, p1, 0.022, 0.022, segs=6, color=color, mat_id=MAT_DRUM)
    for k in range(4):
        a = k * math.pi * 0.5
        b.add_cyl(c, c + Vector((math.cos(a) * radius, math.sin(a) * radius, 0)), 0.016, 0.016, segs=6, color=color, mat_id=MAT_DRUM)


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
    """Banded military supply crate with weathered timber pallet base, beveled side slats & steel corner brackets."""
    c_body = _make_wall_weather_fn(color, top_y=cy + hy, rust_streak=0.08, base_dust=0.14)
    c_trim = (color[0] * 0.76, color[1] * 0.76, color[2] * 0.76)
    c_slat = (color[0] * 0.88, color[1] * 0.88, color[2] * 0.88)
    c_iron = (0.20, 0.21, 0.22)
    c_wood = (0.50, 0.39, 0.27)
    # Heavy rough-sawn timber pallet runners & deck slats sunk -0.08m into sand (MAT_WOOD!)
    b.add_box(W(cx, 0.01, cz), (hx * 0.99, 0.09, hz * 0.99), c_wood, MAT_WOOD, bevel=0.015, segments=1)
    # Main recessed crate body + top lid overhang + bottom sill
    b.add_box(W(cx, cy + 0.02, cz), (hx - 0.045, hy - 0.02, hz - 0.045), c_body, mat_id, bevel=0.022, segments=1)
    # Subtle beveled horizontal plank bands wrapping crate faces
    n_planks = max(2, int(round((hy * 2.0) / 0.32)))
    for pi in range(n_planks):
        py = (cy - hy + 0.16) + (pi + 0.5) * ((hy * 2.0 - 0.24) / n_planks)
        ph = max(0.05, ((hy * 2.0 - 0.24) / n_planks) * 0.43)
        b.add_box(W(cx, py, cz), (hx - 0.025, ph, hz - 0.025), c_slat, mat_id, bevel=0.012, segments=1)
    # Top lid plank framing + bottom rail
    b.add_box(W(cx, cy + hy - 0.045, cz), (hx, 0.050, hz), c_trim, mat_id, bevel=0.018, segments=1)
    b.add_box(W(cx, cy - hy + 0.10, cz), (hx, 0.055, hz), c_trim, mat_id, bevel=0.018, segments=1)
    # Center vertical timber battens on long sides + steel corner brackets
    b.add_box(W(cx, cy + 0.03, cz), (0.045, hy - 0.06, hz + 0.004), c_trim, mat_id, bevel=0.010, segments=1)
    b.add_box(W(cx, cy + 0.03, cz), (hx + 0.004, hy - 0.06, 0.045), c_trim, mat_id, bevel=0.010, segments=1)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            b.add_box(W(cx + sx * (hx - 0.035), cy + 0.03, cz + sz * (hz - 0.035)), (0.055, hy - 0.04, 0.055), c_iron, MAT_STEEL, bevel=0.01, segments=1)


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
    c_floor = (0.48, 0.44, 0.39)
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
    c_floor = (0.47, 0.43, 0.38)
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

    c_conc  = (0.64, 0.59, 0.50)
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
        r = 0.77 + 0.07 * n1 + 0.04 * n2 + 0.02 * n3
        g = 0.65 + 0.06 * n1 + 0.03 * n2 + 0.015 * n3
        bl = 0.49 + 0.05 * n1 + 0.02 * n2 + 0.01 * n3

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
    butt_col  = _make_wall_weather_fn((0.55, 0.50, 0.42), top_y=0.8, rust_streak=0.06, base_dust=0.22)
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
        add_ibeam(b, (cx, -0.08, cz), (cx, 5.70, cz), w=0.62, d=0.62, flange=0.10, web=0.10, color=c_steel, mat_id=MAT_STEEL)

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
        b.add_box(W(0.0, 5.09, jpos), (3.02, 0.05, 0.08), c_dark, MAT_STEEL)
        b.add_box(W(jpos, 5.09, 0.0), (0.08, 0.05, 3.02), c_dark, MAT_STEEL)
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

    # Diagonal X-Bracing struts + top safety rails
    corners = [(-3.0, -3.0), (3.0, -3.0), (3.0, 3.0), (-3.0, 3.0)]
    for i in range(4):
        x0, z0 = corners[i]
        x1, z1 = corners[(i + 1) % 4]
        if i != 2:
            b.add_cyl(W(x0, 2.65, z0), W(x1, 5.20, z1), 0.085, 0.085, segs=8, color=c_steel, mat_id=MAT_STEEL)
            b.add_cyl(W(x1, 2.65, z1), W(x0, 5.20, z0), 0.085, 0.085, segs=8, color=c_steel, mat_id=MAT_STEEL)
    for (cx, cz) in [(-3.0,-3.0),(0.0,-3.0),(3.0,-3.0),(3.0,0.0),(3.0,3.0),(-3.0,3.0),(-3.0,0.0)]:
        b.add_cyl(W(cx, 5.38, cz), W(cx, 6.55, cz), 0.052, 0.048, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W(-3.0, 6.50, -3.0), W( 3.0, 6.50, -3.0), 0.042, 0.042, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W( 3.0, 6.50, -3.0), W( 3.0, 6.50,  3.0), 0.042, 0.042, segs=8, color=c_steel, mat_id=MAT_STEEL)
    b.add_cyl(W(-3.0, 6.50, -3.0), W(-3.0, 6.50,  3.0), 0.042, 0.042, segs=8, color=c_steel, mat_id=MAT_STEEL)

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
    b.add_catenary(W(-1.05, 14.5, -1.05), W(-15.0,  9.65, -15.0), sag=0.45, radius=0.018, color=c_dark)
    b.add_catenary(W(-1.05, 14.5, -1.05), W( 19.8,  5.25,  19.8), sag=0.55, radius=0.018, color=c_dark)
    b.add_catenary(W(-1.05, 12.4, -1.05), W( 19.8,  5.25, -19.8), sag=0.50, radius=0.016, color=c_dark)
    b.add_catenary(W(-1.05, 12.4, -1.05), W(-19.8,  5.25,  19.8), sag=0.50, radius=0.016, color=c_dark)

    # Flush Industrial Steel Rung Ladders
    add_ladder_mesh(b, 0.0, 3.44, 0.0, 5.60, width=0.60, face='S')
    add_ladder_mesh(b, 3.44, 1.60, 0.0, 2.72, width=0.58, face='E')

    # -------------------------------------------------------------------------
    # D. ZONE 2 & 3: NORTH ELEVATED PIPELINE + WEST PIPE RAMP + NW OIL DERRICK
    # -------------------------------------------------------------------------
    add_flanged_pipe(b, (-8.8, 0.36, 0.0), (-3.1, 2.40, 0.0), radius=0.54, color=c_rust, mat_id=MAT_DRUM)
    for (px, py) in ((-7.6, 0.38), (-5.8, 0.92), (-4.0, 1.50)):
        b.add_box(W(px, py * 0.5 - 0.04, 0.0), (0.34, py * 0.5 + 0.04, 0.72), c_conc, MAT_CONC, bevel=0.04)
    b.add_box(W(-3.35, 1.55, 0.0), (0.35, 0.95, 0.85), c_haz, MAT_HAZARD, bevel=0.03)
    add_valve_wheel(b, (-3.9, 1.85, 0.72), axis='Z', radius=0.28)

    add_flanged_pipe(b, (-14.2, 2.22, -12.8), (13.6, 2.22, -12.8), radius=0.50, color=c_pipe, mat_id=MAT_DRUM)
    b.add_box(W(-0.5, 2.48, -12.8), (13.8, 0.07, 0.66), c_steel, MAT_STEEL, bevel=0.015)
    add_flanged_pipe(b, (0.0, 2.22, -12.8), (0.0, 2.22, -3.1), radius=0.46, color=c_pipe, mat_id=MAT_DRUM)
    b.add_box(W(0.0, 2.48, -8.0), (0.62, 0.07, 4.9), c_steel, MAT_STEEL, bevel=0.015)
    add_valve_wheel(b, (-1.1, 2.25, -12.1), axis='Z', radius=0.26)
    add_valve_wheel(b, ( 6.5, 2.25, -12.1), axis='Z', radius=0.26)
    for px in (-10.0, -4.0, 2.0, 8.0, 12.6):
        b.add_cyl(W(px, -0.06, -13.35), W(px, 2.22, -12.8), 0.11, 0.09, segs=8, color=c_steel, mat_id=MAT_STEEL)
        b.add_cyl(W(px, -0.06, -12.25), W(px, 2.22, -12.8), 0.11, 0.09, segs=8, color=c_steel, mat_id=MAT_STEEL)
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

    # Wooden Industrial Cable Spools with multi-turn coiled power cable wraps & timber flange battens (MAT_WOOD = 14)
    c_cable = (0.12, 0.12, 0.13)
    c_cable_hi = (0.18, 0.18, 0.20)
    for sp_idx, (sx, sz) in enumerate(((-11.2, 8.2), (10.6, -2.5), (-3.8, -15.4))):
        # Bottom and top wooden drum flanges (MAT_WOOD) + cross reinforcement battens
        b.add_cyl(W(sx, -0.06, sz), W(sx, 0.11, sz), 0.68, 0.68, segs=20, color=c_wood, mat_id=MAT_WOOD)
        b.add_cyl(W(sx, 0.81, sz), W(sx, 0.92, sz), 0.68, 0.68, segs=20, color=c_wood, mat_id=MAT_WOOD)
        for ang_b in (0.0, math.pi * 0.5):
            b.add_box(W(sx, 0.925, sz), (0.60, 0.015, 0.09), (0.44, 0.34, 0.23), MAT_WOOD, bevel=0.005, segments=1, rot_xyz=(0, ang_b + sp_idx * 0.4, 0))
        # Inner wooden core drum
        b.add_cyl(W(sx, 0.11, sz), W(sx, 0.81, sz), 0.36, 0.36, segs=16, color=(0.36, 0.28, 0.19), mat_id=MAT_WOOD)
        # Coiled heavy industrial rubber-jacketed cable wrapped in 7 stacked turns around the drum
        n_turns = 7
        for ti in range(n_turns):
            ty = 0.165 + ti * 0.095
            # Slight organic radial stagger per layer so coils read distinctly
            r_outer = 0.505 + 0.022 * math.sin(ti * 1.45 + sp_idx)
            r_inner = 0.37
            c_turn = c_cable if (ti % 2 == 0) else c_cable_hi
            b.add_tube(W(sx, ty - 0.040, sz), W(sx, ty + 0.040, sz), r_outer, r_inner, segs=18, color=c_turn, mat_id=MAT_POLYMER, smooth_deg=72.0)
        # Trailing loose cable tail exiting drum onto ground
        b.add_catenary(W(sx + 0.48, 0.22, sz), W(sx + 0.88, 0.03, sz + 0.28), sag=0.06, radius=0.034, steps=6, segs=6, color=c_cable, mat_id=MAT_POLYMER)
        # Center bolted steel axle hub & 4 perimeter tie-rod bolts
        b.add_cyl(W(sx, 0.92, sz), W(sx, 0.96, sz), 0.13, 0.12, segs=12, color=c_dark, mat_id=MAT_STEEL)
        for bi in range(4):
            ba = bi * math.pi * 0.5 + 0.4
            b.add_cyl(W(sx + math.cos(ba) * 0.28, 0.92, sz + math.sin(ba) * 0.28),
                      W(sx + math.cos(ba) * 0.28, 0.95, sz + math.sin(ba) * 0.28),
                      0.024, 0.024, segs=6, color=c_steel, mat_id=MAT_STEEL)

    return b.export(
        os.path.join(OUT_DIR, "oilyard_props.snapmesh"),
        bvh_ao=True,
        ao_rays=18,
        ao_max_dist=3.4,
        ao_strength=0.68,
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
    burner shroud, multi-tongued ember flame & rising exhaust smoke, perimeter floodlight poles,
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

        # Far sweeping desert mesa ridges & smooth flat-topped Southwest buttes (44m .. 118m)
        t_far = _smoothstep(42.0, 82.0, d_box)
        r1 = 1.0 - abs(noise.noise(Vector((x * 0.013 + 2.3, zw * 0.013 - 1.9, 5.1))))
        r2 = 1.0 - abs(noise.noise(Vector((x * 0.028 - 4.1, zw * 0.028 + 3.4, 8.7))))
        # Smooth continuous horizon range envelope (eliminates isolated dark spikes/blobs)
        ridge_env = _smoothstep(0.22, 0.78, 0.5 + 0.5 * noise.noise(Vector((x * 0.010 - 1.4, zw * 0.010 + 2.2, 2.5))))
        ridged = (r1 ** 1.35) * 0.68 + (r2 ** 1.45) * 0.32
        raw_mesa = 24.0 * t_far * (0.35 + 0.65 * ridge_env) * max(0.0, ridged * 1.32 - 0.14)

        # Gentle eroded horizontal strata benches + smooth tabletop caps
        if raw_mesa > 2.2:
            step_h = 4.6
            band = math.floor(raw_mesa / step_h)
            frac = (raw_mesa / step_h) - band
            terrace = band + _smoothstep(0.10, 0.68, frac) * 0.72 + frac * 0.28
            mesa = terrace * step_h
            if mesa > 18.5:
                mesa = 18.5 + (mesa - 18.5) * 0.32
        else:
            mesa = raw_mesa

        return -0.06 + dunes + mesa

    def mesa_color(co, n):
        # Warm golden desert sand smoothly grading into sunlit terracotta sandstone strata on ridges
        slope = 1.0 - max(0.0, n.y)
        n_warp = noise.noise(co * 0.045 + Vector((1.2, 0.4, 3.1))) * 1.4
        strata_a = 0.5 + 0.5 * math.sin((co.y + n_warp) * 1.25)
        strata_b = 0.5 + 0.5 * math.sin((co.y + n_warp * 0.5) * 3.1 + 1.1)
        rock_t = _smoothstep(0.18, 0.58, slope)
        sand_r = 0.78 + 0.04 * strata_a
        sand_g = 0.66 + 0.03 * strata_a
        sand_b = 0.50 + 0.02 * strata_a
        rock_r = 0.65 + 0.11 * strata_a - 0.04 * strata_b
        rock_g = 0.48 + 0.09 * strata_a - 0.04 * strata_b
        rock_b = 0.34 + 0.06 * strata_a - 0.03 * strata_b
        r = sand_r * (1.0 - rock_t) + rock_r * rock_t
        g = sand_g * (1.0 - rock_t) + rock_g * rock_t
        bl = sand_b * (1.0 - rock_t) + rock_b * rock_t
        return (min(1.0, max(0.24, r)), min(1.0, max(0.18, g)), min(1.0, max(0.13, bl)))

    # Cut out interior playable square so exterior terrain never pokes through the inner floor
    def skip_inner(cx, cz_exp):
        return abs(cx) < 19.2 and abs(-cz_exp) < 19.2

    # High-resolution smooth wind-sculpted desert dunes & horizon mesa grid (104x104)
    b.add_terrain_grid(
        104, 104, -118.0, 118.0, -118.0, 118.0,
        mesa_height, mesa_color, mat_id=MAT_SAND, smooth_deg=84.0, skip_cell_fn=skip_inner,
    )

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
    # + multi-tongued tapered ember flame tip + soft dark rising exhaust smoke puffs!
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

    # Multi-tongued tapered ember flame tip (curving naturally with arid desert breeze toward -X/+Z)
    flame_y = top_y + 1.32
    # Incandescent white-gold inner core tongue
    b.add_cyl(W(fx, flame_y, fz), W(fx - 0.18, flame_y + 1.25, fz + 0.12), 0.30, 0.04, segs=8, color=(1.0, 0.86, 0.42), mat_id=MAT_EMISS)
    # 5 layered asymmetric tapered orange-amber flame tongues
    flame_tongues = [
        (( 0.00, 0.00), (-0.42, 2.75,  0.24), 0.34, 0.03, (1.0, 0.56, 0.12)),
        ((-0.14, 0.10), (-0.75, 2.20,  0.42), 0.24, 0.02, (0.98, 0.42, 0.08)),
        (( 0.16,-0.08), (-0.28, 2.35,  0.10), 0.22, 0.02, (1.0, 0.64, 0.16)),
        (( 0.06, 0.16), (-0.52, 1.85,  0.52), 0.20, 0.02, (0.94, 0.34, 0.06)),
        ((-0.12,-0.14), (-0.36, 1.65, -0.06), 0.18, 0.02, (0.96, 0.48, 0.10)),
    ]
    for ((ox0, oz0), (dx1, dy1, dz1), r0_f, r1_f, fcol) in flame_tongues:
        b.add_cyl(
            W(fx + ox0, flame_y + 0.05, fz + oz0),
            W(fx + dx1, flame_y + dy1, fz + dz1),
            r0_f, r1_f, segs=7, color=fcol, mat_id=MAT_EMISS,
        )
    # Soft dark rising exhaust smoke puffs drifting downwind above the burner flame
    smoke_puffs = [
        (-0.85, 3.35, 0.45, (0.68, 0.56, 0.62), (0.14, 0.13, 0.13)),
        (-1.65, 4.55, 0.90, (0.98, 0.76, 0.88), (0.17, 0.16, 0.16)),
        (-2.75, 5.95, 1.45, (1.35, 0.96, 1.18), (0.20, 0.19, 0.18)),
        (-4.10, 7.40, 2.15, (1.72, 1.14, 1.48), (0.24, 0.22, 0.21)),
        (-5.70, 8.85, 2.95, (2.05, 1.25, 1.75), (0.28, 0.26, 0.24)),
    ]
    for s_idx, (sx_p, sy_p, sz_p, srads, scol) in enumerate(smoke_puffs):
        b.add_subsurf_box(
            W(fx + sx_p, flame_y + sy_p, fz + sz_p),
            srads, scol, MAT_CLOTH, levels=1,
            rot_xyz=(0.2 * s_idx, 0.45 * s_idx, 0.15 * s_idx),
            crease_amp=0.14, crease_freq=1.2, smooth_deg=88.0,
        )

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

    # Connect utility poles along West and East lines + tap lines into corner floodlight towers
    for (ia, ib) in ((0, 1), (1, 2), (3, 4), (4, 5)):
        pa, pb = pole_tops[ia], pole_tops[ib]
        for ox in (-1.05, 1.05):
            b.add_catenary(W(pa[0] + ox, pa[1], pa[2]), W(pb[0] + ox, pb[1], pb[2]), sag=0.85, radius=0.022, steps=10, color=c_dark)
    # Tap catenary lines from outer poles to corner floodlight masts
    b.add_catenary(W(pole_tops[0][0], pole_tops[0][1], pole_tops[0][2]), W(-20.9, 12.2, -20.9), sag=0.35, radius=0.018, steps=8, color=c_dark)
    b.add_catenary(W(pole_tops[2][0], pole_tops[2][1], pole_tops[2][2]), W(-20.9, 12.2,  20.9), sag=0.35, radius=0.018, steps=8, color=c_dark)
    b.add_catenary(W(pole_tops[3][0], pole_tops[3][1], pole_tops[3][2]), W( 20.9, 12.2, -20.9), sag=0.35, radius=0.018, steps=8, color=c_dark)
    b.add_catenary(W(pole_tops[5][0], pole_tops[5][1], pole_tops[5][2]), W( 20.9, 12.2,  20.9), sag=0.35, radius=0.018, steps=8, color=c_dark)

    return b.export(
        os.path.join(OUT_DIR, "oilyard_exterior.snapmesh"),
        bvh_ao=True,
        ao_rays=14,
        ao_max_dist=10.0,
        ao_strength=0.58,
        verify_exterior_terrain=True,
    )


if __name__ == "__main__":
    print("=== Building PLAY.SNAPSHOT Round 1 Operators, Inner Arena & Exterior Mesas ===")
    build_operator_torso()
    build_operator_leg()
    build_oilyard_props()
    build_oilyard_exterior()
    print("=== World & Operator Blender Build Complete ===")

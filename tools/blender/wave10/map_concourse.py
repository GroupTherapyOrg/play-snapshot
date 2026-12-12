"""
Wave 10 Full-Scale Map 1: CONCOURSE (84m x 64m = 5,376 m^2, 3.65x original scale!)
Sunlit international airport terminal + wide tarmac apron + 30m curved widebody airliner.
100% original layout with Airport Bistro, Security Checkpoint Hall, climbable Airside Books,
2nd-floor Departure Mezzanine + twin grand escalators, elevated glass jetbridge (2.4m underpass),
walkable widebody cabin/wing/fuel tanker, departure FIDS monitors, gate headers & ATC vista.
"""

import math
from common import (
    IN_BLENDER, W, MapBuilder, weather_fn, alum_fn, smoothstep,
    MAT_SAND, MAT_CONC, MAT_RUST, MAT_HAZARD, MAT_STEEL, MAT_OLIVE,
    MAT_BLUE, MAT_GUNMET, MAT_CLOTH, MAT_GLASS, MAT_WOOD_M, MAT_DRUM,
    MAT_POLYMER, MAT_ARCH, MAT_STRUCT, MAT_EMISS,
    COL_CONC, COL_CORR, COL_STEEL, COL_WOOD, COL_BLUE_CORR, COL_PROP,
)

if IN_BLENDER:
    from mathutils import Vector, noise


def build_concourse(spec_only=False):
    hx, hz = 42.0, 32.0
    m = MapBuilder("concourse", hx, hz, spec_only=spec_only)

    # International Airport Architectural Palette
    c_arch    = (0.86, 0.87, 0.89)
    c_slate   = (0.24, 0.29, 0.36)
    c_navy    = (0.15, 0.22, 0.36)
    c_steel   = (0.44, 0.48, 0.53)
    c_dark    = (0.18, 0.20, 0.24)
    c_conc    = (0.64, 0.65, 0.66)
    c_wood    = (0.50, 0.34, 0.21)
    c_bistro  = (0.58, 0.39, 0.24)
    c_books   = (0.22, 0.34, 0.44)
    c_red     = (0.72, 0.20, 0.18)
    c_yellow  = (0.84, 0.64, 0.14)
    c_alum    = alum_fn((0.88, 0.90, 0.92), oil=0.06)
    c_led     = (1.65, 1.82, 2.00)
    c_cyan    = (0.35, 1.45, 1.95)
    c_amber   = (1.95, 1.25, 0.28)
    c_green   = (0.28, 1.55, 0.55)
    c_crimson = (0.68, 0.16, 0.16)
    c_glass   = (0.36, 0.52, 0.64)

    # ------------------------------------------------------------------
    # 1. FLOOR COLLIDER & TERRAZZO TERMINAL / TARMAC ASPHALT FLOOR GRID
    # ------------------------------------------------------------------
    m.col(-hx - 0.5, hx + 0.5, -0.5, 0.0, -hz - 0.5, hz + 0.5, COL_CONC, label="floor_ground")

    def floor_mat_fn(x, z):
        # MAT_CONC triggers polished 1.25m terrazzo tiles + brass dividers inside (x < 2.25)
        # and weathered 4m tarmac concrete slabs + tar seams + tire skids outside (x >= 2.25)!
        return MAT_CONC

    def floor_col_fn(co, n):
        x, z = co.x, -co.z
        nv = noise.noise(Vector((x * 0.12, 0.0, z * 0.12))) if IN_BLENDER else 0.0
        if x < 2.2:
            # Polished airport terrazzo with slate architectural concourse walkway bands!
            band = (abs(z - 2.5) < 1.8) or (abs(x + 21.0) < 1.5)
            v = (0.58 if band else 0.78) + 0.025 * nv
            return (v * 0.96, v * 0.98, v * 1.01)
        # Tarmac concrete apron with yellow aircraft taxiway safety markings & service road borders
        if (abs(x - 19.0) < 0.45 and abs(z) < 26.0) or (abs(x - 6.0) < 0.35 and abs(z) < 28.0):
            return (0.80, 0.64, 0.18)
        if abs(x - 19.0) < 3.6 and abs(z + 14.5) < 0.38:
            return (0.80, 0.64, 0.18)
        v = 0.44 + 0.04 * nv
        return (v, v, v * 1.02)

    m.add_playable_floor_grid(hx + 0.4, hz + 0.4, floor_col_fn, floor_mat_fn, nx=42, nz=32)

    # ------------------------------------------------------------------
    # 2. TERMINAL SHELL, SKYLIGHT WAFFLE ROOF, TARMAC FENCE & CURTAIN WALL
    # ------------------------------------------------------------------
    # Terminal solid outer walls (West, North, South) & 8.1m high roof collider
    m.box(-42.30, -41.80, 0.0, 8.40, -32.30, 32.30, c_arch, MAT_ARCH, col_mat=COL_CONC, label="term_w")
    m.box(-42.00,   2.20, 0.0, 8.40, -32.30, -31.80, c_arch, MAT_ARCH, col_mat=COL_CONC, label="term_n")
    m.box(-42.00,   2.20, 0.0, 8.40,  31.80,  32.30, c_arch, MAT_ARCH, col_mat=COL_CONC, label="term_s")
    m.col(-42.00, 2.20, 8.10, 8.50, -32.00, 32.00, COL_PROP, label="term_roof_col")
    # Open tarmac perimeter chainlink fencing (North, South, East revealing runways, ATC tower & parked jets!)
    m.chainlink_perimeter(2.20, 42.00, -32.15, -31.85, curb_h=0.55, total_h=4.40, post_step=4.5, label="tarm_perim_n")
    m.chainlink_perimeter(2.20, 42.00,  31.85,  32.15, curb_h=0.55, total_h=4.40, post_step=4.5, label="tarm_perim_s")
    m.chainlink_perimeter(41.85, 42.15, -32.00, 32.00, curb_h=0.55, total_h=4.40, post_step=4.5, label="tarm_perim_e")

    # Finished Architectural Airport Roof (Perimeter Standing-Seam Deck + Central Skylight Vault + HVAC + Signage!)
    if not spec_only:
        # Solid standing-seam aluminum roof decks over West & East terminal bays (leaves 22m wide central glass skylight vault open!)
        m.b.add_box(W(-38.0, 8.42,  0.0), (4.30, 0.16, 32.2), (0.56, 0.59, 0.63), MAT_STRUCT, bevel=0.02)
        m.b.add_box(W( -1.0, 8.42,  0.0), (3.40, 0.16, 32.2), (0.56, 0.59, 0.63), MAT_STRUCT, bevel=0.02)
        m.b.add_box(W(-19.9, 8.42, -28.0), (14.2, 0.16, 4.2), (0.56, 0.59, 0.63), MAT_STRUCT, bevel=0.02)
        m.b.add_box(W(-19.9, 8.42,  28.0), (14.2, 0.16, 4.2), (0.56, 0.59, 0.63), MAT_STRUCT, bevel=0.02)
        # Architectural dark slate roofline fascia coping wrapping entire terminal crown
        m.b.add_box(W(  2.35, 8.65,   0.0), (0.28, 0.42, 32.5), c_slate, MAT_STRUCT, bevel=0.02)
        m.b.add_box(W(-42.35, 8.65,   0.0), (0.28, 0.42, 32.5), c_slate, MAT_STRUCT, bevel=0.02)
        m.b.add_box(W(-19.90, 8.65, -32.35), (22.6, 0.42, 0.28), c_slate, MAT_STRUCT, bevel=0.02)
        m.b.add_box(W(-19.90, 8.65,  32.35), (22.6, 0.42, 0.28), c_slate, MAT_STRUCT, bevel=0.02)
        # Rooftop mechanical HVAC chiller penthouses & cylindrical vent ducts (breaks up silhouette from aerial view!)
        for (hx_r, hz_r, hwx, hwz) in ((-38.0, -22.0, 2.2, 3.8), (-38.0, 6.0, 2.2, 4.4), (-38.0, 24.0, 2.0, 3.2), (-1.2, 26.5, 1.8, 3.0)):
            m.b.add_box(W(hx_r, 9.25, hz_r), (hwx, 0.72, hwz), (0.48, 0.50, 0.54), MAT_STRUCT, bevel=0.03)
            m.b.add_box(W(hx_r, 9.98, hz_r), (hwx * 0.75, 0.08, hwz * 0.75), c_dark, MAT_STEEL)
        # Arched Steel Bowstring Atrium Roof Trusses + Skylight Mullion Grid + Suspended LED Coves (eliminates flat bare-beam look!)
        for rx in (-34.0, -26.0, -18.0, -10.0, -4.2):
            m.b.add_box(W(rx, 8.22, 0.0), (0.28, 0.24, 32.0), c_slate, MAT_STRUCT, bevel=0.02)
        for rz in (-31.8, -24.0, -16.0, -8.0, 0.0, 8.0, 16.0, 24.0, 31.8):
            # Bottom tension tie-chord + arched upper steel truss bow rising 2.1m over central atrium!
            m.b.add_box(W(-19.9, 8.14, rz), (22.0, 0.20, 0.24), c_arch, MAT_ARCH, bevel=0.02)
            arch_pts = [
                (-34.0, 8.25), (-28.5, 9.55), (-19.9, 10.25), (-11.3, 9.55), (-4.2, 8.25)
            ]
            for (ax0, ay0), (ax1, ay1) in zip(arch_pts[:-1], arch_pts[1:]):
                m.b.add_cyl(W(ax0, ay0, rz), W(ax1, ay1, rz), 0.14, 0.14, segs=8, color=c_slate, mat_id=MAT_STRUCT)
            for (vx, vy) in arch_pts[1:-1]:
                m.b.add_cyl(W(vx, 8.20, rz), W(vx, vy, rz), 0.065, 0.065, segs=6, color=c_steel, mat_id=MAT_STEEL)
            if -24.0 <= rz <= 24.0:
                m.b.add_box(W(-19.9, 7.86, rz), (20.2, 0.06, 0.16), c_led, MAT_EMISS)
        # Longitudinal skylight ridge & purlins tying the arched bowstring trusses together!
        for px_s, py_s in ((-28.5, 9.58), (-19.9, 10.28), (-11.3, 9.58)):
            m.b.add_box(W(px_s, py_s, 0.0), (0.14, 0.14, 31.8), c_slate, MAT_STRUCT)
        # Interior terminal perimeter wainscoting, architectural vertical pilasters & backlit wall wayfinding panels
        m.b.add_box(W(-41.72, 0.65, 0.0), (0.06, 0.65, 31.6), c_slate, MAT_STRUCT)
        m.b.add_box(W(-41.72, 4.25, 0.0), (0.07, 0.14, 31.6), c_navy, MAT_ARCH)
        for pz_w in (-26.0, -18.0, -10.0, -2.0, 6.0, 14.0, 22.0):
            m.b.add_box(W(-41.68, 4.10, pz_w), (0.14, 4.05, 0.26), c_slate, MAT_STRUCT, bevel=0.01)
        for px_w in (-34.0, -26.0, -18.0, -10.0, -2.0):
            m.b.add_box(W(px_w, 4.10, -31.68), (0.26, 4.05, 0.14), c_slate, MAT_STRUCT, bevel=0.01)
            m.b.add_box(W(px_w, 4.10,  31.68), (0.26, 4.05, 0.14), c_slate, MAT_STRUCT, bevel=0.01)
        # Large backlit airport departure/gates directory boards mounted on West & North walls
        m.add_fids_board(-41.58, 3.10, -14.0, width=5.6, height=1.65, axis='Z', double_sided=False, hang_top=0.0)
        m.add_fids_board(-41.58, 3.10,   2.0, width=5.6, height=1.65, axis='Z', double_sided=False, hang_top=0.0)
        m.add_fids_board(-19.50, 6.10, -31.58, width=6.4, height=1.45, axis='X', double_sided=False, hang_top=0.0)
        # Exterior cantilevered steel airport canopy fins + mullioned upper curtain glass + glowing Gate B12 / B14 / B16 boards!
        for gz_f in (-28.0, -20.0, -12.0, -4.0, 4.0, 12.0, 20.0, 28.0):
            m.b.add_box(W(3.55, 8.20, gz_f), (1.45, 0.14, 0.18), c_slate, MAT_STEEL, bevel=0.01)
            m.b.add_box(W(2.34, 6.30, gz_f), (0.10, 1.85, 0.14), c_dark, MAT_STEEL, bevel=0.01)
        # Upper tarmac curtain-wall architectural blue glass strips & brushed aluminum spandrel panels
        for gz_a, gz_b in ((-16.2, 0.2), (4.8, 31.4)):
            m.b.add_box(W(2.30, 6.30, 0.5 * (gz_a + gz_b)), (0.04, 1.45, 0.5 * (gz_b - gz_a) - 0.15), (0.14, 0.22, 0.32), MAT_GLASS)
        # Exterior navy/crimson airline gate fascia band running along tarmac overhang
        m.b.add_box(W(2.32, 4.38, 0.0), (0.09, 0.22, 31.8), c_navy, MAT_ARCH)
        m.b.add_box(W(2.34, 4.14, 0.0), (0.08, 0.08, 31.8), c_crimson, MAT_ARCH)
        # Glowing Airport Gate Fascia Boards along tarmac curtain wall (Gates B12, B14, B16)
        for gz_g, accent_c in ((-22.5, c_cyan), (-8.5, c_amber), (18.5, c_cyan)):
            m.b.add_box(W(2.40, 6.25, gz_g), (0.14, 0.68, 2.55), c_dark, MAT_GUNMET, bevel=0.02)
            m.b.add_box(W(2.51, 6.48, gz_g), (0.04, 0.14, 2.20), accent_c, MAT_EMISS)
            m.b.add_box(W(2.51, 6.12, gz_g), (0.04, 0.09, 1.80), c_led, MAT_EMISS)
            m.b.add_box(W(2.51, 5.86, gz_g), (0.04, 0.07, 1.30), c_amber, MAT_EMISS)
        # Suspended Double-Sided Multi-Row Overhead Departure FIDS Display Monitors inside Main Concourse Hall!
        for fx_m, fz_m in ((-22.5, -2.0), (-11.0, 4.5), (-4.0, -6.5), (-26.5, 11.5)):
            m.add_fids_board(fx_m, 4.95, fz_m, width=3.8, height=1.24, axis='X', double_sided=True, hang_top=8.05)
        # Painted tarmac zebra crosswalk, aircraft parking envelope & hazard bay strips (pure visual floor decals!)
        for zx_w in range(6):
            m.b.add_box(W(4.5 + zx_w * 0.55, 0.014, -7.2), (0.16, 0.008, 1.45), (0.86, 0.87, 0.88), MAT_ARCH)
            m.b.add_box(W(4.5 + zx_w * 0.55, 0.014, 16.5), (0.16, 0.008, 1.45), (0.86, 0.87, 0.88), MAT_ARCH)
        # Red/white tarmac jetbridge exclusion envelope on apron around x=8..16, z=-2..8
        m.b.add_box(W(11.0, 0.014, -1.8), (4.8, 0.008, 0.12), (0.76, 0.18, 0.16), MAT_ARCH)
        m.b.add_box(W(11.0, 0.014,  6.8), (4.8, 0.008, 0.12), (0.76, 0.18, 0.16), MAT_ARCH)
        # Yellow aircraft nosewheel lead-in & gate box framing the widebody airliner
        m.b.add_box(W(19.0, 0.014, -22.5), (0.18, 0.008, 8.5), c_yellow, MAT_ARCH)
        m.b.add_box(W(19.0, 0.014, -14.2), (2.20, 0.008, 0.18), c_yellow, MAT_ARCH)
        m.b.add_box(W(34.5, 0.014,   0.0), (0.14, 0.008, 28.0), (0.84, 0.85, 0.86), MAT_ARCH)

    # Tarmac Curtain Wall Sections (X in [1.85, 2.25]) leaving wide tarmac gates, jetbridge portal,
    # AND REAL OPEN FRAMED TARMAC VIEWING WINDOWS along cw_mid_n & cw_mid_s (waist-high sill + clear vision to tarmac/airliner!)
    m.box(1.85, 2.25, 0.00, 4.25, -31.80, -25.00, c_arch, MAT_ARCH, col_mat=COL_STEEL, label="cw_n1")
    m.box(1.85, 2.25, 0.00, 4.25, -20.00, -12.00, c_arch, MAT_ARCH, col_mat=COL_STEEL, label="cw_n2")
    m.box(1.85, 2.25, 4.20, 8.20, -16.50,   0.40, c_slate, MAT_STRUCT, col_mat=COL_PROP, label="cw_fascia_n")
    m.box(1.85, 2.25, 5.05, 8.20,   0.40,   4.60, c_slate, MAT_STRUCT, col_mat=COL_PROP, label="cw_fascia_jb")
    m.box(1.85, 2.25, 4.20, 8.20,   4.60,  31.80, c_slate, MAT_STRUCT, col_mat=COL_PROP, label="cw_fascia_s")
    # Real open framed tarmac viewing windows on cw_mid_n (z=-5.0..0.4) & cw_mid_s (z=4.6..14.0): waist sill y=0..1.16, open viewport y=1.16..3.45!
    m.box(1.85, 2.25, 0.00, 1.16,  -5.00,   0.40, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="cw_mid_n_sill")
    m.box(1.85, 2.25, 3.45, 4.25,  -5.00,   0.40, c_arch,  MAT_ARCH,   col_mat=COL_PROP,  label="cw_mid_n_hdr")
    m.box(1.85, 2.25, 0.00, 1.16,   4.60,  14.00, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="cw_mid_s_sill")
    m.box(1.85, 2.25, 3.45, 4.25,   4.60,  14.00, c_arch,  MAT_ARCH,   col_mat=COL_PROP,  label="cw_mid_s_hdr")
    m.box(1.85, 2.25, 0.00, 4.25,  23.00,  31.80, c_arch, MAT_ARCH, col_mat=COL_STEEL, label="cw_s")
    m.box(1.85, 2.15, 4.25, 5.35, -29.00, -22.50, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="cw_mezz_rail_n")
    m.box(1.85, 2.15, 4.25, 5.35, -19.50, -16.50, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="cw_mezz_rail_s")
    m.box(1.60, 2.35, 4.25, 8.20, -31.80, -28.00, c_slate, MAT_STRUCT, col_mat=COL_CONC, label="cw_ne_baffle")
    if not spec_only:
        # Full-height vertical steel curtain-wall jamb mullions + thin mullions framing the open tarmac viewing windows!
        for jz in (-25.0, -20.0, -12.0, -5.0, 0.4, 4.6, 14.0, 23.0):
            m.b.add_box(W(2.05, 4.10, jz), (0.24, 4.10, 0.13), c_dark, MAT_STEEL, bevel=0.01)
        for mz_o in (-2.3, 7.7, 10.9):
            m.b.add_box(W(2.05, 2.30, mz_o), (0.10, 1.16, 0.065), c_dark, MAT_STEEL)
        # Brushed aluminum window sills along open tarmac bays
        m.b.add_box(W(2.05, 1.18, -2.30), (0.26, 0.04, 2.68), c_steel, MAT_STRUCT)
        m.b.add_box(W(2.05, 1.18,  9.30), (0.26, 0.04, 4.68), c_steel, MAT_STRUCT)
        for (wa, wb) in ((-31.4, -25.4), (-19.6, -12.4), (23.4, 31.4)):
            zc, zh = 0.5 * (wa + wb), 0.5 * (wb - wa)
            m.b.add_box(W(2.29, 0.65, zc), (0.04, 0.65, zh), c_slate, MAT_STRUCT)
            m.b.add_box(W(2.29, 2.55, zc), (0.04, 1.05, zh - 0.15), (0.14, 0.22, 0.32), MAT_GLASS)
            m.b.add_box(W(1.81, 0.65, zc), (0.04, 0.65, zh), c_slate, MAT_STRUCT)
            m.b.add_box(W(1.81, 2.55, zc), (0.04, 1.05, zh - 0.15), (0.14, 0.22, 0.32), MAT_GLASS)

    # ------------------------------------------------------------------
    # 3. 2ND-FLOOR DEPARTURE MEZZANINE (X in [-38, 2], Z in [-31.6, -15.5], y=4.25m)
    #    Twin Grand Escalators + East Tarmac Bypass Stair + Lounge Seating & Desks!
    # ------------------------------------------------------------------
    m.box(-38.00, 2.00, 3.97, 4.25, -31.60, -15.50, c_conc, MAT_CONC, col_mat=COL_PROP, label="mezz_slab")
    for px in (-34.0, -22.0, -10.0, -1.0):
        for pz in (-16.075, -24.075):
            m.box(px - 0.42, px + 0.42, 0.0, 3.97, pz - 0.425, pz + 0.425, c_arch, MAT_ARCH, col_mat=COL_CONC, label=f"mezz_col_{px}_{pz}")
    # Mezzanine overlook railings (leaving escalator landings clear)
    m.box(-38.00, -34.20, 4.25, 5.37, -15.80, -15.50, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="mezz_rail_1")
    m.box(-30.20, -13.20, 4.25, 5.37, -15.80, -15.50, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="mezz_rail_2")
    m.box( -9.20,   1.85, 4.25, 5.37, -15.80, -15.50, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="mezz_rail_3")
    # Mezzanine lounge tandem seating rows & departure check-in desks (replaces flat blocks!)
    m.airport_seating(-26.00, -22.00, 4.25, 5.37, -24.50, -24.16, col_mat=COL_WOOD,  kind="desk",  label="mezz_cov_1")
    m.airport_seating(-17.00, -13.00, 4.25, 5.37, -21.00, -20.66, col_mat=COL_WOOD,  kind="desk",  label="mezz_cov_2")
    m.airport_seating( -7.50,  -4.00, 4.25, 5.37, -26.00, -25.66, col_mat=COL_STEEL, kind="bench", label="mezz_cov_3")
    m.airport_seating(-31.00, -28.00, 4.25, 5.37, -28.00, -27.66, col_mat=COL_WOOD,  kind="desk",  label="mezz_cov_4")
    m.box(-20.00, -19.66, 4.25, 6.25, -28.50, -23.50, c_navy, MAT_STRUCT, col_mat=COL_STEEL, label="mezz_div_tall")
    m.airport_seating(-36.00, -33.00, 4.25, 5.37, -22.00, -21.66, col_mat=COL_WOOD,  kind="desk",  label="mezz_cov_5")
    m.airport_seating(-12.50,  -9.50, 4.25, 5.37, -28.50, -28.16, col_mat=COL_STEEL, kind="bench", label="mezz_cov_6")
    m.airport_seating( -3.00,  -0.40, 4.25, 5.37, -21.00, -20.66, col_mat=COL_STEEL, kind="bench", label="mezz_cov_7")
    m.airport_seating(-25.00, -22.00, 4.25, 5.37, -18.80, -18.46, col_mat=COL_WOOD,  kind="desk",  label="mezz_cov_8")
    m.airport_seating(-10.00,  -7.00, 4.25, 5.37, -19.50, -19.16, col_mat=COL_WOOD,  kind="desk",  label="mezz_cov_9")
    m.airport_seating(-36.50, -36.16, 4.25, 5.37, -29.00, -26.00, col_mat=COL_WOOD,  kind="desk",  label="mezz_cov_10")

    # Twin Brushed-Steel Airport Grand Escalators (solid balustrades, yellow comb treads, rubber handrails & steel piers!)
    m.stair(-34.00, -30.40, -6.50, -15.50, 0.0, 4.25, steps=13, tread_col=c_steel, tread_mat=MAT_STRUCT,
            rail_col=c_dark, axis='Z', escalator=True, label="esc_w")
    m.stair(-13.00,  -9.40, -6.50, -15.50, 0.0, 4.25, steps=13, tread_col=c_steel, tread_mat=MAT_STRUCT,
            rail_col=c_dark, axis='Z', escalator=True, label="esc_e")
    # East Exterior Tarmac Bypass Landing & Stair with framed overhead steel doorway portal & railings!
    m.box(2.00, 5.00, 3.97, 4.25, -22.50, -19.50, c_conc, MAT_CONC, col_mat=COL_PROP, label="tarm_mezz_land")
    if not spec_only:
        for lz_c in (-22.30, -19.70):
            m.b.add_box(W(4.82, 1.985, lz_c), (0.16, 1.985, 0.16), c_dark, MAT_STEEL, bevel=0.01)
        # Outer landing steel guardrail + overhead framed doorway portal at x=2.05
        m.b.add_cyl(W(4.92, 5.18, -22.45), W(4.92, 5.18, -19.55), 0.038, 0.038, segs=6, color=c_steel, mat_id=MAT_STEEL)
        m.b.add_cyl(W(4.92, 5.18, -22.45), W(2.10, 5.18, -22.45), 0.038, 0.038, segs=6, color=c_steel, mat_id=MAT_STEEL)
        m.b.add_cyl(W(4.92, 4.25, -22.45), W(4.92, 5.20, -22.45), 0.030, 0.030, segs=6, color=c_steel, mat_id=MAT_STEEL)
        m.b.add_box(W(2.05, 6.75, -21.00), (0.28, 0.16, 1.60), c_dark, MAT_STEEL)
    m.stair(2.30, 5.00, -10.50, -19.50, 0.0, 4.25, steps=13, tread_col=c_steel, tread_mat=MAT_STRUCT,
            rail_col=c_steel, axis='Z', label="tarm_mezz_stair")

    # ------------------------------------------------------------------
    # 4. AIRPORT BISTRO (West-Mid: X in [-38.5, -26.0], Z in [-5.0, 8.0])
    # ------------------------------------------------------------------
    m.box(-38.50, -34.50, 0.0, 3.20, -5.00, -4.72, c_bistro, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_n1")
    m.box(-31.00, -26.00, 0.0, 3.20, -5.00, -4.72, c_bistro, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_n2")
    m.box(-38.50, -34.50, 0.0, 3.20,  7.72,  8.00, c_bistro, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_s1")
    m.box(-31.00, -26.00, 0.0, 3.20,  7.72,  8.00, c_bistro, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_s2")
    m.box(-38.50, -38.22, 0.0, 3.20, -4.72,  0.00, c_bistro, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_w1")
    m.box(-38.50, -38.22, 0.0, 3.20,  3.00,  7.72, c_bistro, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_w2")
    m.box(-26.28, -26.00, 0.0, 3.20, -4.72, -1.50, c_bistro, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_e1")
    m.box(-26.28, -26.00, 0.0, 3.20,  4.50,  7.72, c_bistro, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_e2")
    m.box(-38.50, -26.00, 3.20, 3.48, -5.00, 8.00, c_slate, MAT_STRUCT, col_mat=COL_PROP, label="bis_roof")
    m.box(-36.80, -35.80, 0.0, 1.12, -3.00, 4.80, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_counter")
    m.box(-31.50, -28.50, 0.0, 1.12,  0.20, 0.52, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_booth1")
    m.box(-31.50, -28.50, 0.0, 1.12,  3.60, 3.92, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="bis_booth2")
    if not spec_only:
        # Bistro backlit menu board, warm café fascia sign, espresso machine, pendant lamps & glass pastry display!
        m.b.add_box(W(-25.92, 3.22, 1.50), (0.08, 0.34, 4.40), c_dark, MAT_GUNMET, bevel=0.01)
        m.b.add_box(W(-25.86, 3.22, 1.50), (0.03, 0.14, 3.80), c_amber, MAT_EMISS)
        m.b.add_box(W(-36.30, 1.38, -1.20), (0.36, 0.26, 0.72), c_steel, MAT_STEEL, bevel=0.02)
        m.b.add_box(W(-36.30, 1.42,  2.20), (0.40, 0.30, 1.25), c_glass, MAT_GLASS, bevel=0.02)
        m.b.add_box(W(-38.12, 2.35,  1.20), (0.06, 0.45, 2.80), c_dark, MAT_GUNMET)
        m.b.add_box(W(-38.07, 2.40,  1.20), (0.02, 0.28, 2.40), c_amber, MAT_EMISS)
        for pz_p in (-1.5, 1.5, 4.5):
            m.b.add_cyl(W(-36.2, 2.55, pz_p), W(-36.2, 3.20, pz_p), 0.02, 0.02, segs=6, color=c_dark, mat_id=MAT_STEEL)
            m.b.add_cyl(W(-36.2, 2.38, pz_p), W(-36.2, 2.56, pz_p), 0.18, 0.06, segs=10, color=c_amber, mat_id=MAT_EMISS)

    # ------------------------------------------------------------------
    # 5. SW SECURITY CHECKPOINT HALL + 4 METAL DETECTOR ARCHES + X-RAY SCANNERS
    # ------------------------------------------------------------------
    m.box(-38.50, -22.00, 0.0, 4.05, 14.00, 14.38, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_baffle_n")
    m.box(-41.80, -38.50, 2.75, 4.05, 14.00, 14.38, c_slate, MAT_STRUCT, col_mat=COL_CONC, label="sec_baffle_nw_hdr")
    m.box(-22.38, -22.00, 2.75, 4.05, 14.38, 18.80, c_slate, MAT_STRUCT, col_mat=COL_CONC, label="sec_baffle_e_hdr")
    m.box(-22.38, -22.00, 0.0, 4.25, 18.80, 31.80, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_baffle_e")
    # Interior security foyer chicane baffles (3.5m+ vestibules, blocking ALL elevated sightlines into SW spawns!)
    m.box(-26.00, -25.62, 0.0, 3.68, 14.38, 24.60, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_chicane_e")
    m.box(-41.80, -37.20, 0.0, 3.68, 16.80, 17.18, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_chicane_nw")
    # Grounded airport baggage-claim ceiling soffit sealing all elevated (Mezzanine/Books/Jetbridge) spawn-sniping angles!
    m.box(-41.80, -22.00, 3.68, 4.05, 14.00, 31.80, c_arch, MAT_ARCH, col_mat=COL_PROP, label="sec_ceiling")
    if not spec_only:
        for sz_l in (18.5, 24.5, 29.2):
            m.b.add_box(W(-32.0, 3.64, sz_l), (7.5, 0.04, 0.14), c_led, MAT_EMISS)
    # Baggage claim carousel + center display kiosk inside SW Security hall
    m.box(-35.00, -27.50, 0.0, 1.08, 21.00, 24.50, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="bag_carousel")
    m.box(-32.20, -30.20, 1.08, 2.55, 22.00, 23.50, c_navy, MAT_ARCH, col_mat=COL_STEEL, label="bag_kiosk")
    m.airport_seating(-36.50, -31.50, 0.0, 1.12, 16.50, 16.86, col_mat=COL_STEEL, kind="desk", label="sec_desk_1")
    m.airport_seating(-29.80, -26.50, 0.0, 1.12, 16.50, 16.86, col_mat=COL_STEEL, kind="desk", label="sec_desk_2")  # trimmed clear of sec_chicane_e!
    m.airport_seating(-39.00, -35.50, 0.0, 1.12, 27.00, 27.36, col_mat=COL_STEEL, kind="desk", label="sec_desk_3")
    m.airport_seating(-32.50, -28.50, 0.0, 1.12, 27.20, 27.56, col_mat=COL_STEEL, kind="desk", label="sec_desk_4")
    # 4 Walk-Through Metal Detector Arches (x centers: -17.5, -14.2, -10.9, -7.6; z in [10.6, 11.4])
    for idx_m, mx in enumerate((-17.50, -14.20, -10.90, -7.60)):
        m.box(mx - 0.85, mx - 0.55, 0.0, 2.35, 10.60, 11.40, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label=f"md_{idx_m}_l")
        m.box(mx + 0.55, mx + 0.85, 0.0, 2.35, 10.60, 11.40, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label=f"md_{idx_m}_r")
        m.box(mx - 0.85, mx + 0.85, 2.20, 2.55, 10.60, 11.40, c_slate, MAT_STRUCT, col_mat=COL_PROP, label=f"md_{idx_m}_top")
        if not spec_only:
            m.b.add_box(W(mx, 2.40, 10.58), (0.48, 0.05, 0.03), c_green, MAT_EMISS)
            m.b.add_box(W(mx, 2.40, 11.42), (0.48, 0.05, 0.03), c_green, MAT_EMISS)
    # 3 X-Ray Baggage Conveyor Scanners between arches
    for idx_x, xx in enumerate((-15.85, -12.55, -9.25)):
        m.box(xx - 0.42, xx + 0.42, 0.0, 1.12, 8.60, 13.40, c_slate, MAT_STEEL, col_mat=COL_STEEL, label=f"xray_{idx_x}")
        if not spec_only:
            m.b.add_box(W(xx, 1.48, 11.00), (0.44, 0.36, 0.82), c_dark, MAT_GUNMET, bevel=0.02)
            m.b.add_box(W(xx, 1.32,  9.35), (0.24, 0.20, 0.34), c_crimson if idx_x == 1 else c_navy, MAT_POLYMER, bevel=0.03)
    m.airport_seating(-14.50, -10.50, 0.0, 1.15, 15.80, 16.18, col_mat=COL_STEEL, kind="desk", label="sec_q1")
    m.airport_seating(-19.50, -16.00, 0.0, 1.25,  6.20,  6.48, col_mat=COL_STEEL, kind="desk", label="sec_div_nw")
    m.airport_seating(-10.50,  -6.50, 0.0, 1.25,  6.20,  6.48, col_mat=COL_STEEL, kind="desk", label="sec_div_ne")
    if not spec_only:
        for (lx, lz, lcol) in ((-33.6, 22.8, c_crimson), (-29.2, 21.8, c_navy), (-30.8, 24.0, c_yellow), (-34.2, 21.6, c_slate)):
            m.b.add_box(W(lx, 1.28, lz), (0.28, 0.20, 0.38), lcol, MAT_POLYMER, bevel=0.03)

    # ------------------------------------------------------------------
    # 6. CLIMBABLE AIRSIDE BOOKS (South-Mid: X in [-16.0, -4.0], Z in [21.5, 31.4], roof y=3.05m)
    # ------------------------------------------------------------------
    m.box(-16.00, -11.50, 0.0, 2.85, 21.50, 21.78, c_books, MAT_WOOD_M, col_mat=COL_WOOD, label="bk_n1")
    m.box( -8.00,  -4.00, 0.0, 2.85, 21.50, 21.78, c_books, MAT_WOOD_M, col_mat=COL_WOOD, label="bk_n2")
    m.box(-16.00, -15.72, 0.0, 2.85, 21.78, 25.00, c_books, MAT_WOOD_M, col_mat=COL_WOOD, label="bk_w1")
    m.box(-16.00, -15.72, 0.0, 2.85, 28.20, 31.40, c_books, MAT_WOOD_M, col_mat=COL_WOOD, label="bk_w2")
    m.box( -4.28,  -4.00, 0.0, 2.85, 21.78, 25.00, c_books, MAT_WOOD_M, col_mat=COL_WOOD, label="bk_e1")
    m.box( -4.28,  -4.00, 0.0, 2.85, 28.20, 31.40, c_books, MAT_WOOD_M, col_mat=COL_WOOD, label="bk_e2")
    m.box(-16.00,  -4.00, 2.82, 3.05, 21.50, 31.40, c_conc, MAT_CONC, col_mat=COL_PROP, label="bk_roof")
    m.box(-15.00,  -4.00, 3.05, 4.10, 21.50, 21.78, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="bk_para_n")
    m.box(-16.00, -15.66, 3.05, 5.30, 24.80, 31.40, c_arch,  MAT_ARCH,   col_mat=COL_CONC,  label="bk_para_w_tall")
    m.box(-13.80, -10.80, 0.00, 5.40, -1.80, -0.40, c_navy,  MAT_STRUCT, col_mat=COL_CONC,  label="hall_pillar_mid")
    m.box( -4.28,  -4.00, 3.05, 4.10, 21.78, 28.80, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="bk_para_e")
    m.box(-12.50,  -9.20, 3.05, 4.15, 27.70, 28.04, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="bk_roof_ac")
    m.box(-13.80, -10.80, 0.0, 1.32, 24.40, 24.72, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="bk_shelf1")
    m.box( -8.50,  -5.80, 0.0, 1.32, 24.40, 24.72, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="bk_shelf2")
    m.box(-12.50,  -7.50, 0.0, 1.12, 28.20, 28.56, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="bk_counter")
    if not spec_only:
        m.b.add_box(W(-10.0, 2.95, 21.42), (4.60, 0.30, 0.08), c_dark, MAT_GUNMET, bevel=0.01)
        m.b.add_box(W(-10.0, 2.95, 21.37), (4.00, 0.13, 0.03), c_cyan, MAT_EMISS)
        book_cols = (c_crimson, c_navy, c_yellow, (0.22, 0.52, 0.36), c_arch)
        for sx_b, w_b in ((-12.3, 1.35), (-7.15, 1.25)):
            for row_i, ry in enumerate((0.42, 0.82, 1.18)):
                m.b.add_box(W(sx_b, ry, 24.56), (w_b, 0.12, 0.19), book_cols[row_i % len(book_cols)], MAT_ARCH)
        m.b.add_box(W(-12.30, 3.65, -0.36), (1.35, 0.38, 0.05), c_dark, MAT_GUNMET)
        m.b.add_box(W(-12.30, 3.65, -0.32), (1.10, 0.12, 0.02), c_cyan, MAT_EMISS)
        m.b.add_box(W(-12.30, 3.65, -1.84), (1.35, 0.38, 0.05), c_dark, MAT_GUNMET)
        m.b.add_box(W(-12.30, 3.65, -1.88), (1.10, 0.12, 0.02), c_amber, MAT_EMISS)
    m.stair(-18.20, -16.00, 29.80, 22.80, 0.0, 3.05, steps=10, tread_col=c_steel, tread_mat=MAT_STRUCT,
            rail_col=c_steel, axis='Z', label="bk_stair_w")
    m.ladder(-3.86, 29.80, 0.0, 3.05, face='E', width=0.76, label="bk_lad_e")

    # ------------------------------------------------------------------
    # 7. MAIN CONCOURSE GATE TANDEM SEATING ROWS & CHECK-IN DESKS (0 Overlaps, 0 Blue Tombstones!)
    # ------------------------------------------------------------------
    concourse_benches = [
        (-20.20, -17.20,  -8.40,  -8.00, COL_STEEL),  # clear of nw_podium, WP18 & edge (7,20)
        (-16.70, -16.30,  -5.50,  -2.50, COL_STEEL),
        ( -8.00,  -5.00, -10.70, -10.30, COL_STEEL),
        ( -2.20,  -1.80, -10.00,  -7.00, COL_STEEL),
        (-23.00, -20.00,   1.80,   2.20, COL_STEEL),
        ( -4.40,  -4.00,   7.00,  10.00, COL_STEEL),
        (-22.00, -19.00, -22.70, -22.30, COL_STEEL),
        (-28.70, -28.30, -21.50, -18.50, COL_STEEL),
        ( -8.00,  -5.00, -22.70, -22.30, COL_STEEL),
        (-17.00, -14.00, -27.70, -27.30, COL_STEEL),
        (-34.20, -33.80, -28.00, -25.00, COL_STEEL),
        (-21.40, -21.00,  22.80,  25.80, COL_STEEL),  # parallel to sec_baffle_e, clear of edge (4,11)
        ( -1.70,  -1.30,  18.00,  21.00, COL_STEEL),
        (-26.00, -23.00,  10.30,  10.70, COL_WOOD),
        (-14.00, -11.00,   1.60,   2.00, COL_WOOD),   # shifted clear of hall_pillar_mid
        ( -5.50,  -2.50, -14.20, -13.80, COL_WOOD),
        (-39.00, -36.00, -13.70, -13.30, COL_STEEL),
        (-39.70, -39.30, -27.00, -24.00, COL_STEEL),
        (-29.50, -26.50, -28.70, -28.30, COL_WOOD),
        (-11.50,  -8.50, -29.20, -28.80, COL_STEEL),
        ( -2.20,  -1.80, -30.00, -27.00, COL_STEEL),
        (-19.40, -16.40,  18.80,  19.20, COL_STEEL),  # clear of edge (4,11)
        (-31.00, -28.00,  10.60,  11.00, COL_WOOD),
        (-38.00, -35.00,  10.80,  11.20, COL_STEEL),
        ( -2.70,   0.30,  27.80,  28.20, COL_WOOD),
        ( -8.20,  -7.80,   0.00,   3.00, COL_STEEL),
    ]
    for bi, (bx0, bx1, bz0, bz1, bmat) in enumerate(concourse_benches):
        kind_b = "desk" if bmat == COL_WOOD else "bench"
        m.airport_seating(bx0, bx1, 0.0, 1.12, bz0, bz1, col_mat=bmat, kind=kind_b, label=f"hall_bench_{bi}")

    # ------------------------------------------------------------------
    # 8. ELEVATED GLASS JETBRIDGE (X in [2.0, 16.2], Z in [0.5, 4.5], floor y=2.60m, 2.40m UNDERPASS!)
    # ------------------------------------------------------------------
    # Terminal-side boarding ramp up to Jetbridge (x=-5.5 -> 2.0, z in [1.0, 4.0], 9 steps)
    m.stair(-5.50, 2.00, 1.00, 4.00, 0.0, 2.60, steps=9, tread_col=c_slate, tread_mat=MAT_STRUCT,
            rail_col=c_steel, axis='X', glass_rail=True, label="jb_ramp")
    m.box(2.00, 16.20, 2.40, 2.60, 0.50, 4.50, c_conc, MAT_CONC, col_mat=COL_PROP, label="jb_floor")
    m.box(2.00, 16.20, 5.05, 5.28, 0.50, 4.50, c_slate, MAT_STRUCT, col_mat=COL_PROP, label="jb_roof")
    m.box(2.00, 16.20, 2.60, 3.72, 0.50, 0.74, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="jb_wall_n")
    m.box(2.00, 16.20, 2.60, 3.72, 4.26, 4.50, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="jb_wall_s")
    m.box(12.10, 12.90, 0.0, 2.40, 2.10, 2.90, c_dark, MAT_STEEL, col_mat=COL_PROP, label="jb_pedestal")
    if not spec_only:
        # Jetbridge architectural overhaul: corrugated bellows ribs, dark glass mullions, navy/crimson airline band, rooftop AC unit, rotunda & rubber docking canopy!
        m.b.add_box(W(9.10, 5.36, 2.50), (6.90, 0.08, 1.85), (0.34, 0.37, 0.42), MAT_STRUCT, bevel=0.02)
        m.b.add_box(W(8.60, 5.66, 2.50), (1.35, 0.28, 0.95), (0.58, 0.60, 0.64), MAT_STRUCT, bevel=0.02)  # Rooftop jetbridge HVAC unit
        m.b.add_box(W(8.60, 5.96, 2.50), (0.95, 0.05, 0.65), c_dark, MAT_STEEL)
        # Exterior airline stripe bands along both sides of jetbridge tunnel
        for sz_jb in (0.47, 4.53):
            m.b.add_box(W(9.10, 3.30, sz_jb), (7.05, 0.14, 0.04), c_navy, MAT_ARCH)
            m.b.add_box(W(9.10, 3.08, sz_jb), (7.05, 0.06, 0.04), c_crimson, MAT_ARCH)
            m.b.add_box(W(9.10, 2.48, sz_jb), (7.05, 0.10, 0.05), c_yellow, MAT_HAZARD)
        # Structural vertical mullions + recessed dark-tinted panoramic window frames + overhead interior LED strip
        for jx in (3.6, 5.6, 7.6, 9.6, 11.6, 13.6, 15.4):
            m.b.add_box(W(jx, 4.38, 0.56), (0.09, 0.68, 0.10), c_dark, MAT_STEEL)
            m.b.add_box(W(jx, 4.38, 4.44), (0.09, 0.68, 0.10), c_dark, MAT_STEEL)
            # Corrugated telescoping expansion rib wrapping roof & sides
            m.b.add_box(W(jx, 5.31, 2.50), (0.08, 0.08, 2.04), c_dark, MAT_STEEL)
        m.b.add_box(W(9.10, 5.01, 2.50), (6.60, 0.04, 0.16), c_led, MAT_EMISS)
        # Ribbed charcoal rubber aircraft docking hood flush against airliner doorway (x=15.9..16.25)
        for rx_b in (15.72, 15.92, 16.10):
            m.b.add_box(W(rx_b, 5.20, 2.50), (0.07, 0.16, 2.06), (0.14, 0.15, 0.17), MAT_CLOTH)
            m.b.add_box(W(rx_b, 3.85, 0.48), (0.07, 1.32, 0.12), (0.14, 0.15, 0.17), MAT_CLOTH)
            m.b.add_box(W(rx_b, 3.85, 4.52), (0.07, 1.32, 0.12), (0.14, 0.15, 0.17), MAT_CLOTH)
        # Twin hydraulic drive legs + yellow safety wheel fenders + heavy rubber bogie tires!
        m.b.add_cyl(W(12.5, 0.55, 1.85), W(12.5, 2.40, 1.85), 0.16, 0.16, segs=8, color=c_steel, mat_id=MAT_STEEL)
        m.b.add_cyl(W(12.5, 0.55, 3.15), W(12.5, 2.40, 3.15), 0.16, 0.16, segs=8, color=c_steel, mat_id=MAT_STEEL)
        m.b.add_box(W(12.5, 0.72, 2.50), (0.58, 0.22, 0.85), c_yellow, MAT_HAZARD, bevel=0.02)
        m.b.add_cyl(W(11.95, 0.46, 1.82), W(13.05, 0.46, 1.82), 0.45, 0.45, segs=12, color=c_dark, mat_id=MAT_CLOTH)
        m.b.add_cyl(W(11.95, 0.46, 3.18), W(13.05, 0.46, 3.18), 0.45, 0.45, segs=12, color=c_dark, mat_id=MAT_CLOTH)

    # ------------------------------------------------------------------
    # 9. 30m CURVED WIDEBODY AIRLINER (X in [16.2, 21.8], Z in [-13.2, 15.2], floor y=2.60m!)
    #    Full contoured 360-deg curved aluminum belly + REAL OPEN FRAMED CABIN WINDOWS +
    #    5 paired seat rows + twin turbofans + walkable starboard wing + mobile wheeled air-stair trucks!
    # ------------------------------------------------------------------
    m.col(16.80, 21.20, 0.00, 2.42, -13.00, 15.00, COL_PROP, label="plane_keel")
    m.box(16.20, 21.80, 2.40, 2.60, -13.20, 15.20, c_slate, MAT_STRUCT, col_mat=COL_PROP, label="plane_floor")
    m.col(16.40, 21.60, 5.15, 5.45, -13.20, 15.20, COL_PROP, label="plane_roof")
    # Split penetrable aluminum cabin walls: waist sill (y=2.60..3.66) + REAL OPEN CABIN WINDOWS (y=3.66..4.42) + upper crown (y=4.42..5.15)!
    for (sx0, sx1, tag, spans) in (
        (16.05, 16.33, "w", ((-13.20, -10.00), (-7.20, 0.60), (4.40, 15.20))),
        (21.67, 21.95, "e", ((-13.20,   0.50), ( 3.20, 11.20), (14.00, 15.20))),
    ):
        for si, (za, zb) in enumerate(spans):
            m.col(sx0, sx1, 2.60, 3.66, za, zb, COL_STEEL, label=f"plane_{tag}{si}_low")
            m.col(sx0, sx1, 4.42, 5.15, za, zb, COL_STEEL, label=f"plane_{tag}{si}_hi")
            if zb - za >= 2.2:
                m.col(sx0, sx1, 3.66, 4.42, za, za + 0.55, COL_STEEL, label=f"plane_{tag}{si}_pa")
                m.col(sx0, sx1, 3.66, 4.42, zb - 0.55, zb, COL_STEEL, label=f"plane_{tag}{si}_pb")
            else:
                m.col(sx0, sx1, 3.66, 4.42, za, zb, COL_STEEL, label=f"plane_{tag}{si}_mid")
    m.col(16.20, 21.80, 2.60, 5.15, -13.45, -13.15, COL_STEEL, label="plane_nose_bulk")
    m.col(16.20, 21.80, 2.60, 5.15,  15.15,  15.45, COL_STEEL, label="plane_tail_bulk")
    # 5 Paired Passenger Seat Rows (penetrable headglitch cover down center cabin aisle!)
    for sz_s in (-11.2, -5.0, -2.0, 6.2, 9.2):
        m.box(16.45, 17.75, 2.60, 3.65, sz_s - 0.35, sz_s + 0.35, c_navy, MAT_CLOTH, col_mat=COL_WOOD, label=f"seat_l_{sz_s}")
        m.box(20.25, 21.55, 2.60, 3.65, sz_s - 0.35, sz_s + 0.35, c_navy, MAT_CLOTH, col_mat=COL_WOOD, label=f"seat_r_{sz_s}")
        if not spec_only:
            m.b.add_box(W(17.10, 3.68, sz_s), (0.60, 0.05, 0.28), c_arch, MAT_CLOTH)
            m.b.add_box(W(20.90, 3.68, sz_s), (0.60, 0.05, 0.28), c_arch, MAT_CLOTH)

    # Full 360-deg Curved 28.4m Widebody Aluminum Fuselage Shell + Exact Door Cutouts + REAL OPEN CABIN WINDOWS!
    m.curved_fuselage_shell(
        cx=19.0, cy_center=3.65, z0=-13.2, z1=15.2, rx=2.95, ry=2.05, thickness=0.22,
        color=c_alum, mat_id=MAT_STRUCT,
        door_gaps=[('W', -10.0, -7.2), ('W', 0.6, 4.4), ('E', 0.5, 3.2), ('E', 11.2, 14.0)],
        open_windows=[
            ('W', -12.6, -10.4, 3.66, 4.42), ('W', -6.6, 0.0, 3.66, 4.42), ('W', 5.0, 14.6, 3.66, 4.42),
            ('E', -12.6,   0.0, 3.66, 4.42), ('E',  3.8, 10.6, 3.66, 4.42),
        ],
        segs=24, open_bottom_angle=None, interior_ribs=True, axis='Z',
    )
    if not spec_only:
        # Crisp navy & crimson international airline livery cheatline running cleanly below the open cabin windows!
        for sx_l in (16.02, 21.98):
            m.b.add_box(W(sx_l, 3.45, -11.6), (0.06, 0.13, 1.55), c_navy, MAT_ARCH)
            m.b.add_box(W(sx_l, 3.26, -11.6), (0.06, 0.07, 1.55), c_crimson, MAT_ARCH)
            m.b.add_box(W(sx_l, 3.45,  -3.3), (0.06, 0.13, 3.80), c_navy, MAT_ARCH)
            m.b.add_box(W(sx_l, 3.26,  -3.3), (0.06, 0.07, 3.80), c_crimson, MAT_ARCH)
            m.b.add_box(W(sx_l, 3.45,   7.8), (0.06, 0.13, 3.30), c_navy, MAT_ARCH)
            m.b.add_box(W(sx_l, 3.26,   7.8), (0.06, 0.07, 3.30), c_crimson, MAT_ARCH)
        # Tapered aerodynamic nose cone matched to elliptical hull height (ry=2.05) + flush cockpit windshield!
        m.b.add_cyl(W(19.0, 3.60, -13.1), W(19.0, 3.12, -18.2), 2.08, 0.48, segs=16, color=c_alum, mat_id=MAT_STRUCT)
        m.b.add_cyl(W(19.0, 3.12, -18.2), W(19.0, 3.04, -19.0), 0.48, 0.14, segs=12, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W(19.0, 4.02, -13.9), W(19.0, 3.74, -15.5), 1.54, 1.08, segs=14, color=(0.07, 0.11, 0.17), mat_id=MAT_GLASS)
        # Tapered tailcone + smooth 11.4m swept airfoil airline vertical stabilizer fin + swept horizontal tailplanes!
        m.b.add_cyl(W(19.0, 3.68, 15.1), W(19.0, 4.48, 22.8), 2.06, 0.40, segs=14, color=c_alum, mat_id=MAT_STRUCT)
        m.add_swept_fin(19.0, 17.0, 4.95, 12.6, chord0=5.6, chord1=2.2, sweep=4.4,
                        thick0=0.58, thick1=0.22, axis='Z',
                        color_base=c_navy, color_stripe=c_crimson, mat_id=MAT_ARCH)
        m.add_swept_wing(19.4, 20.0, 26.6, 22.4, y_root=4.48, y_tip=4.68,
                         chord_root=3.1, chord_tip=1.35, thick_root=0.22, thick_tip=0.10,
                         chord_axis='Z', color=c_alum, mat_id=MAT_STRUCT)
        m.add_swept_wing(18.6, 20.0, 11.4, 22.4, y_root=4.48, y_tip=4.68,
                         chord_root=3.1, chord_tip=1.35, thick_root=0.22, thick_tip=0.10,
                         chord_axis='Z', color=c_alum, mat_id=MAT_STRUCT)
        # Overhead cabin LED ceiling strip + overhead luggage bin bulkheads + dorsal VHF & Satcom radome
        m.b.add_box(W(19.0, 5.08, 1.0), (0.35, 0.05, 13.0), c_led, MAT_EMISS)
        m.b.add_box(W(17.15, 4.65, 1.0), (0.55, 0.24, 12.8), c_arch, MAT_ARCH, bevel=0.04)
        m.b.add_box(W(20.85, 4.65, 1.0), (0.55, 0.24, 12.8), c_arch, MAT_ARCH, bevel=0.04)
        m.b.add_box(W(19.0, 5.88, -5.0), (0.05, 0.28, 0.42), c_arch, MAT_ARCH)
        m.b.add_box(W(19.0, 5.86,  6.5), (0.28, 0.20, 1.15), c_arch, MAT_ARCH, bevel=0.06)
        # Aerodynamic wing-root belly fairing canoe (replaces ugly boxy gray keel!) + multi-wheel landing gear bogies + open wheel bays!
        m.b.add_cyl(W(19.0, 1.92, -12.4), W(19.0, 1.92, 14.4), 1.65, 1.55, segs=14, color=(0.74, 0.77, 0.80), mat_id=MAT_STRUCT)
        for gx, gz in ((19.0, -14.2), (16.9, 1.0), (21.1, 1.0)):
            m.b.add_cyl(W(gx, 0.45, gz), W(gx, 2.35, gz), 0.20, 0.24, segs=10, color=c_steel, mat_id=MAT_STEEL)
            m.b.add_cyl(W(gx, 0.45, gz - 0.35), W(gx, 2.05, gz), 0.10, 0.10, segs=6, color=c_dark, mat_id=MAT_STEEL)
            for dz_b in ((-0.52, 0.52) if gz > 0 else (0.0,)):
                m.b.add_cyl(W(gx - 0.52, 0.52, gz + dz_b), W(gx + 0.52, 0.52, gz + dz_b), 0.50, 0.50, segs=12, color=c_dark, mat_id=MAT_CLOTH)
                m.b.add_cyl(W(gx - 0.55, 0.52, gz + dz_b), W(gx + 0.55, 0.52, gz + dz_b), 0.24, 0.24, segs=10, color=c_steel, mat_id=MAT_STEEL)
        # Belly air-cargo baggage belt loader & ground power cable tucked neatly under aft belly!
        m.b.add_box(W(19.0, 0.65, 8.8), (1.35, 0.55, 2.40), c_arch, MAT_STRUCT, bevel=0.04)
        m.b.add_box(W(19.0, 0.75, 8.8), (1.38, 0.14, 2.44), c_navy, MAT_ARCH)
        for wz_bl in (7.4, 10.2):
            m.b.add_cyl(W(17.5, 0.34, wz_bl), W(20.5, 0.34, wz_bl), 0.34, 0.34, segs=10, color=c_dark, mat_id=MAT_CLOTH)

    # Twin Underwing Turbofan Engines (eng_stbd lowered to y=2.00 -> cleanly clears wing_stbd at y=2.02!)
    m.col(10.70, 12.90, 0.0, 2.35, -3.30, 1.20, COL_PROP, label="eng_port")
    m.col(25.10, 27.30, 0.0, 2.00, -3.30, 1.20, COL_PROP, label="eng_stbd")
    if not spec_only:
        for ex, ey_c in ((11.80, 1.22), (26.20, 1.04)):
            m.b.add_cyl(W(ex, ey_c, -3.30), W(ex, ey_c, 1.20), 1.08, 0.92, segs=16, color=c_alum, mat_id=MAT_STRUCT)
            m.b.add_cyl(W(ex, ey_c, -3.36), W(ex, ey_c, -3.14), 1.10, 1.08, segs=16, color=(0.86, 0.88, 0.90), mat_id=MAT_GUNMET)
            m.b.add_cyl(W(ex, ey_c, -3.16), W(ex, ey_c, -2.75), 0.94, 0.90, segs=16, color=(0.12, 0.14, 0.18), mat_id=MAT_STEEL)
            m.b.add_cyl(W(ex, ey_c, -3.12), W(ex, ey_c, -2.55), 0.14, 0.32, segs=10, color=c_dark, mat_id=MAT_GUNMET)
            m.b.add_cyl(W(ex, ey_c,  1.20), W(ex, ey_c,  2.15), 0.68, 0.45, segs=14, color=(0.24, 0.25, 0.28), mat_id=MAT_GUNMET)
            m.b.add_box(W(ex, ey_c + 0.88, -0.55), (0.20, 0.45, 1.75), c_alum, MAT_STRUCT, bevel=0.02)
    # Walkable Starboard Wing (x=21.8..33.5, y=2.02..2.25) & Port Wing (x=6.5..16.2, y=2.55..2.82) — smooth swept airfoil visuals!
    m.col(21.80, 33.50, 2.02, 2.25, -1.50, 4.80, COL_PROP, label="wing_stbd")
    m.col( 6.50, 16.20, 2.55, 2.82, -2.20, 0.20, COL_PROP, label="wing_port")
    if not spec_only:
        m.add_swept_wing(21.50, 1.1, 34.20, 3.1, y_root=2.14, y_tip=2.18,
                         chord_root=6.4, chord_tip=3.1, thick_root=0.25, thick_tip=0.14,
                         chord_axis='Z', color=c_alum, mat_id=MAT_STRUCT, winglet_h=1.95)
        m.add_swept_wing(16.50, -0.7, 5.60, 1.2, y_root=2.68, y_tip=2.72,
                         chord_root=5.2, chord_tip=2.4, thick_root=0.26, thick_tip=0.14,
                         chord_axis='Z', color=c_alum, mat_id=MAT_STRUCT, winglet_h=1.80)
        m.b.add_box(W(34.25, 2.24, 2.00), (0.14, 0.12, 0.22), c_green, MAT_EMISS)
        m.b.add_box(W( 5.55, 2.78, 0.35), (0.14, 0.12, 0.22), (1.95, 0.22, 0.16), MAT_EMISS)
    # Front West & Rear East Mobile Wheeled Airport Air-Stair Trucks (grounded chassis, tires, scissor struts & safety guardrails!)
    m.box(13.40, 16.20, 2.40, 2.60, -9.80, -7.20, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="airstair_f_land")
    m.stair(13.40, 16.00, -16.20, -9.80, 0.0, 2.60, steps=9, tread_col=c_steel, tread_mat=MAT_STRUCT,
            rail_col=c_arch, axis='Z', label="airstair_f")
    m.box(21.80, 24.60, 2.40, 2.60, 11.40, 14.00, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="airstair_r_land")
    m.stair(22.00, 24.60, 20.40, 14.00, 0.0, 2.60, steps=9, tread_col=c_steel, tread_mat=MAT_STRUCT,
            rail_col=c_arch, axis='Z', label="airstair_r")
    if not spec_only:
        for (ax_c, az_c, side_out) in ((14.8, -8.5, -1.0), (23.2, 12.7, 1.0)):
            # Grounded mobile air-stair truck chassis, dual rubber axles, hydraulic support columns & outer guardrail
            m.b.add_box(W(ax_c, 0.48, az_c), (1.28, 0.24, 1.32), c_arch, MAT_STRUCT, bevel=0.02)
            m.b.add_box(W(ax_c, 0.56, az_c), (1.30, 0.08, 1.34), c_navy, MAT_ARCH)
            for wz_as in (az_c - 0.85, az_c + 0.85):
                m.b.add_cyl(W(ax_c - 1.34, 0.34, wz_as), W(ax_c + 1.34, 0.34, wz_as), 0.34, 0.34, segs=10, color=c_dark, mat_id=MAT_CLOTH)
            for sx_c in (ax_c - 1.12, ax_c + 1.12):
                for sz_c in (az_c - 1.12, az_c + 1.12):
                    m.b.add_cyl(W(sx_c, 0.65, sz_c), W(sx_c, 2.42, sz_c), 0.09, 0.09, segs=8, color=c_dark, mat_id=MAT_STEEL)
            rx_o = ax_c + side_out * 1.28
            m.b.add_cyl(W(rx_o, 3.50, az_c - 1.25), W(rx_o, 3.50, az_c + 1.25), 0.036, 0.036, segs=6, color=c_arch, mat_id=MAT_STEEL)
            m.b.add_cyl(W(rx_o, 2.60, az_c - 1.25), W(rx_o, 3.52, az_c - 1.25), 0.028, 0.028, segs=6, color=c_arch, mat_id=MAT_STEEL)
            m.b.add_cyl(W(rx_o, 2.60, az_c + 1.25), W(rx_o, 3.52, az_c + 1.25), 0.028, 0.028, segs=6, color=c_arch, mat_id=MAT_STEEL)

    # ------------------------------------------------------------------
    # 10. TARMAC FUEL TANKER, CATERING/LUGGAGE TUG, ULD CONTAINERS & NE BAFFLE
    # ------------------------------------------------------------------
    # Walkable Tarmac Jet-A1 Fuel Tanker (x=28..33, z=6.8..11.2, y=2.60m) + boarding ramp + bridge to starboard wing!
    m.box(28.00, 33.00, 0.0, 2.60,  6.80, 11.20, (0.80, 0.82, 0.84), MAT_STRUCT, col_mat=COL_PROP, label="fuel_tanker")
    m.box(28.80, 32.20, 0.0, 1.38, 11.20, 13.00, (0.86, 0.64, 0.16), MAT_ARCH, col_mat=COL_STEEL, label="fuel_cab")
    if not spec_only:
        m.b.add_box(W(30.50, 1.55,  9.00), (2.54, 0.24, 2.24), c_crimson, MAT_ARCH)
        m.b.add_box(W(30.50, 0.42,  9.00), (2.56, 0.36, 2.15), c_dark, MAT_STEEL)
        m.b.add_box(W(30.50, 1.12, 13.02), (1.35, 0.24, 0.04), (0.12, 0.18, 0.24), MAT_GLASS)
        m.b.add_box(W(30.50, 1.48, 12.10), (0.18, 0.12, 0.18), c_amber, MAT_EMISS)
        for tz_f in (7.8, 10.2, 12.2):
            m.b.add_cyl(W(27.85, 0.48, tz_f), W(33.15, 0.48, tz_f), 0.46, 0.46, segs=10, color=c_dark, mat_id=MAT_CLOTH)
    m.stair(33.00, 35.40, 12.80, 6.80, 0.0, 2.60, steps=9, tread_col=c_steel, tread_mat=MAT_STRUCT,
            rail_col=c_arch, axis='Z', label="fuel_stair")
    m.box(28.80, 32.00, 2.22, 2.42,  4.80,  6.80, c_steel, MAT_STEEL, col_mat=COL_PROP, label="fuel_wing_bridge")
    m.box(28.00, 28.32, 2.60, 3.68,  7.00, 11.00, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="fuel_para_w")
    m.box(28.40, 32.80, 2.60, 3.68, 10.88, 11.20, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="fuel_para_s")
    # Realistic wing-mounted maintenance service deck cases (0.34m slim profile -> no bogus walkable top cell!)
    m.crate(25.40, 28.20, 2.25, 3.30, -0.32, 0.02, color=(0.48, 0.50, 0.54), mesh_mat=MAT_STRUCT, col_mat=COL_STEEL, label="wing_cov_1")
    m.crate(31.20, 33.20, 2.25, 3.32,  1.84, 2.18, color=(0.76, 0.58, 0.18), mesh_mat=MAT_ARCH,   col_mat=COL_STEEL, label="wing_cov_2")

    # Raised Information / Check-In Kiosk inside NW Hall (x=-26..-21.5, z=-14.5..-10.0, y=1.35m)
    m.box(-26.00, -21.50, 0.0, 1.35, -14.50, -10.00, c_conc, MAT_CONC, col_mat=COL_PROP, label="nw_podium")
    m.stair(-26.00, -23.20, -6.20, -10.00, 0.0, 1.35, steps=4, tread_col=c_conc, tread_mat=MAT_CONC,
            rail_col=c_dark, axis='Z', label="nw_podium_stair")
    m.box(-25.80, -21.60, 1.35, 2.45, -14.50, -14.22, c_navy, MAT_STEEL, col_mat=COL_STEEL, label="nw_podium_rail")

    # Tarmac Airline Catering High-Lift Truck + Clean Painted Airport Luggage Tug + 2 Baggage Trailers (ZERO bumblebee hazard cubes!)
    m.box(7.00, 10.40, 0.0, 2.45, -20.50, -14.50, c_arch, MAT_STRUCT, col_mat=COL_PROP, label="tarm_cater_body")
    m.box(7.30, 10.10, 0.0, 1.35, -14.50, -12.60, c_navy, MAT_ARCH, col_mat=COL_STEEL, label="tarm_cater_cab")
    m.box(7.20, 10.20, 0.0, 1.30,  11.50,  14.20, (0.86, 0.66, 0.18), MAT_ARCH, col_mat=COL_STEEL, label="tarm_lug_tug")
    m.box(7.40, 10.00, 0.0, 1.25,  15.20,  18.20, c_slate,  MAT_STEEL,  col_mat=COL_STEEL, label="tarm_lug_c1")
    m.box(7.40, 10.00, 0.0, 1.25,  19.20,  22.20, c_slate,  MAT_STEEL,  col_mat=COL_STEEL, label="tarm_lug_c2")
    if not spec_only:
        m.b.add_box(W(8.70, 1.68, -17.50), (1.74, 0.22, 3.04), c_navy, MAT_ARCH)
        m.b.add_box(W(8.70, 1.36, -17.50), (1.74, 0.08, 3.04), c_crimson, MAT_ARCH)
        m.b.add_box(W(8.70, 0.36, -17.50), (1.74, 0.34, 2.95), c_dark, MAT_STEEL)
        m.b.add_box(W(8.70, 1.05, -12.56), (1.22, 0.24, 0.04), (0.12, 0.18, 0.24), MAT_GLASS)
        m.b.add_box(W(8.70, 1.44, -13.55), (0.16, 0.11, 0.16), c_amber, MAT_EMISS)
        for tz_c in (-19.4, -15.6, -13.4):
            m.b.add_cyl(W(6.88, 0.44, tz_c), W(10.52, 0.44, tz_c), 0.44, 0.44, segs=10, color=c_dark, mat_id=MAT_CLOTH)
        # Luggage tug windshield, black rubber bumper, tires, trailer hitches & colorful stacked checked suitcases!
        m.b.add_box(W(8.70, 0.38, 12.85), (1.54, 0.16, 1.40), c_dark, MAT_STEEL)
        m.b.add_box(W(8.70, 1.04, 11.46), (1.22, 0.22, 0.04), (0.12, 0.18, 0.24), MAT_GLASS)
        m.b.add_box(W(8.70, 1.38, 12.85), (0.14, 0.10, 0.14), c_amber, MAT_EMISS)
        for tz_l in (12.2, 13.6, 16.0, 17.4, 20.0, 21.4):
            m.b.add_cyl(W(7.24, 0.32, tz_l), W(10.16, 0.32, tz_l), 0.32, 0.32, segs=8, color=c_dark, mat_id=MAT_CLOTH)
        m.b.add_cyl(W(8.70, 0.40, 14.2), W(8.70, 0.40, 15.2), 0.07, 0.07, segs=6, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W(8.70, 0.40, 18.2), W(8.70, 0.40, 19.2), 0.07, 0.07, segs=6, color=c_dark, mat_id=MAT_STEEL)
        for (sx_b, sz_b, scol) in ((8.1, 16.2, c_crimson), (9.2, 17.2, c_navy), (8.6, 20.4, c_yellow), (8.2, 21.3, c_books)):
            m.b.add_box(W(sx_b, 1.44, sz_b), (0.36, 0.20, 0.44), scol, MAT_POLYMER, bevel=0.03)

    # 3 Hollow Walk-Through Air-Cargo ULD Containers on East/South Tarmac!
    m.hollow_container(36.0, -2.0, length=6.8, width=3.0, height=2.55, axis='Z',
                       color=c_steel, mesh_mat=MAT_STEEL, col_mat=COL_STEEL, label="uld_e_mid")
    m.hollow_container(35.0, 18.5, length=6.8, width=3.0, height=2.55, axis='Z',
                       color=c_books, mesh_mat=MAT_BLUE, col_mat=COL_BLUE_CORR, label="uld_se")
    m.hollow_container(16.0, 26.5, length=7.2, width=3.0, height=2.55, axis='X',
                       color=c_steel, mesh_mat=MAT_STEEL, col_mat=COL_STEEL, label="uld_s")

    # NE Tarmac Maintenance Canopy & Dual-Exit Baffle shielding NE spawns (4.25m NW exit + 6.4m SE exit, 0 spawn LOS!)
    m.box(22.20, 22.65, 0.0, 4.40, -27.60, -18.50, c_conc, MAT_CONC, col_mat=COL_CONC, label="ne_baffle_w")
    m.box(22.20, 22.65, 2.75, 4.40, -31.80, -27.60, c_slate, MAT_STRUCT, col_mat=COL_CONC, label="ne_baffle_nw_hdr")
    m.box(17.40, 17.85, 0.0, 4.20, -31.80, -23.60, c_conc, MAT_CONC, col_mat=COL_CONC, label="ne_screen_nw")
    m.box(22.20, 35.40, 0.0, 4.20, -18.85, -18.40, c_conc, MAT_CONC, col_mat=COL_CONC, label="ne_baffle_s")
    # Utility / GPU power carts & structural signage kiosks
    for ui, (ux0, ux1, uy1, uz0, uz1) in enumerate((
        (  5.60,   6.60, 2.25,  23.20,  24.00),
        (  8.60,   9.60, 2.25, -27.50, -26.70),
        ( 38.00,  39.00, 2.25,  -9.50,  -8.70),
        ( 37.50,  38.50, 2.25,  22.80,  23.60),
        (-14.60, -13.80, 2.40, -10.00,  -9.20),
        ( 12.20,  13.00, 2.40,  15.80,  16.60),
        ( -3.60,  -2.80, 2.40,  -1.40,  -0.60),
    )):
        m.box(ux0, ux1, 0.0, uy1, uz0, uz1, c_slate, MAT_STEEL, col_mat=COL_STEEL, label=f"util_cab_{ui}")
    m.box(31.80, 41.85, 0.0, 4.20, -13.20, -12.60, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="ne_screen_s")
    m.box(22.50, 39.50, 4.20, 4.55, -31.20, -18.80, c_slate, MAT_STRUCT, col_mat=COL_PROP, label="ne_canopy_roof")
    if not spec_only:
        for cx_p, cz_p in ((39.25, -30.95), (39.25, -19.05), (31.00, -30.95)):
            m.b.add_box(W(cx_p, 2.10, cz_p), (0.18, 2.10, 0.18), c_dark, MAT_STEEL, bevel=0.01)
    m.crate(29.00, 32.00, 0.0, 1.18, -22.50, -22.15, label="ne_crate_1")
    m.crate(35.50, 35.85, 0.0, 1.18, -26.00, -22.50, label="ne_crate_2")

    # Tarmac Jersey Barriers, Air-Freight Crates & Steel Apron Screens (0 overlaps, dense cover cadence <= 2.0m median!)
    tarmac_cover = [
        (  4.60,   7.40, 1.12, -27.80, -27.20, COL_CONC),
        ( 14.30,  14.70, 1.18, -28.80, -26.20, COL_WOOD),
        ( 16.20,  18.80, 1.18, -22.18, -21.82, COL_STEEL),
        ( 10.20,  12.80, 1.18, -24.70, -24.30, COL_WOOD),
        (  5.50,   6.10, 1.12,  -7.90,  -5.10, COL_CONC),
        (  9.20,  11.80, 1.18,  -7.20,  -6.80, COL_WOOD),
        (  5.10,   7.90, 1.12,   6.50,   7.10, COL_CONC),
        ( 14.30,  14.70, 1.18,   6.90,   9.50, COL_WOOD),
        (  4.10,   6.90, 1.12,  26.20,  26.80, COL_CONC),
        ( 24.30,  24.70, 1.18,  25.20,  27.80, COL_WOOD),
        ( 28.10,  30.90, 1.12,  22.20,  22.80, COL_CONC),
        ( 28.32,  28.68, 1.18,  14.20,  16.80, COL_STEEL),
        ( 37.20,  39.80, 1.18,   8.30,   8.70, COL_WOOD),
        ( 37.60,  40.40, 1.12, -11.80, -11.20, COL_CONC),
        ( 32.30,  32.70, 1.18, -10.80,  -8.20, COL_WOOD),
        ( 25.20,  27.80, 1.18,  -7.68,  -7.32, COL_STEEL),
        ( 24.80,  25.20, 1.18, -15.30, -12.70, COL_WOOD),
        ( 31.10,  33.90, 1.12, -15.10, -14.50, COL_CONC),
        ( 28.20,  30.80, 1.18,  -2.70,  -2.30, COL_WOOD),
        ( 14.20,  16.80, 1.18,  19.32,  19.68, COL_STEEL),
        (  6.00,   6.40, 1.18,  15.20,  17.80, COL_WOOD),
        ( 23.40,  26.00, 1.18, -26.70, -26.30, COL_WOOD),   # inside NE yard, keeps NW spawn exit 100% open!
        ( 37.10,  39.90, 1.12,  25.20,  25.80, COL_CONC),
        ( 30.20,  32.80, 1.18,  27.30,  27.70, COL_WOOD),
        ( 10.30,  10.70, 1.18,  26.20,  28.80, COL_WOOD),
        ( 38.32,  38.68, 1.18,   1.20,   3.80, COL_STEEL),
        ( 30.20,  32.80, 1.18,   1.80,   2.20, COL_WOOD),
        (  4.62,   4.98, 1.18,  -1.10,   1.50, COL_STEEL),
        (  8.20,  10.80, 1.18,   2.30,   2.70, COL_WOOD),
        ( 14.30,  14.70, 1.18,   1.20,   3.80, COL_WOOD),
        ( 11.40,  11.80, 1.18, -10.80,  -8.20, COL_WOOD),   # shifted clear of airstair_f
        (  5.60,   8.20, 1.18, -17.70, -17.30, COL_WOOD),   # shifted clear of tarm_mezz_stair
        (  2.40,   5.00, 1.18,  23.00,  23.40, COL_WOOD),   # clear of util_cab_0 & edge (13,40)
        (  3.62,   3.98, 1.18,  27.90,  30.50, COL_STEEL),
        ( 38.82,  39.18, 1.18, -27.80, -25.20, COL_STEEL),
        ( 31.70,  34.30, 1.18, -26.70, -26.30, COL_WOOD),
        ( 23.20,  25.80, 1.18,  29.00,  29.40, COL_WOOD),
        ( 37.20,  39.80, 1.18,  13.80,  14.20, COL_WOOD),
        ( 26.70,  29.30, 1.18,  28.80,  29.20, COL_WOOD),
        (  3.30,   3.70, 1.18, -29.30, -26.70, COL_WOOD),
        ( 19.30,  19.70, 1.18,  20.70,  23.30, COL_WOOD),
        ( 13.80,  14.20, 1.18,  15.20,  17.80, COL_WOOD),   # shifted clear of util_cab_5
    ]
    for ti, (tx0, tx1, ty1, tz0, tz1, tmat) in enumerate(tarmac_cover):
        if tmat == COL_CONC:
            ax = 'X' if (tx1 - tx0) > (tz1 - tz0) else 'Z'
            ln = (tx1 - tx0) if ax == 'X' else (tz1 - tz0)
            m.jersey(0.5 * (tx0 + tx1), 0.5 * (tz0 + tz1), length=ln, axis=ax, height=ty1, color=c_conc, label=f"tcov_{ti}")
        elif tmat == COL_WOOD:
            m.crate(tx0, tx1, 0.0, ty1, tz0, tz1, color=c_wood, label=f"tcov_{ti}")
        else:
            m.salvage_panel(tx0, tx1, 0.0, ty1, tz0, tz1, color=c_slate, mesh_mat=MAT_STEEL, col_mat=COL_STEEL, label=f"tcov_{ti}")

    # ------------------------------------------------------------------
    # 11. FULL 260m LIVING INTERNATIONAL AIRPORT OUTER WORLD:
    #     PARALLEL RUNWAYS, TAXIWAYS, CONCOURSE A & C WINGS, PARKING GARAGE,
    #     ATC TOWER + RADAR DOME, CARGO HANGARS, FUEL FARM, FLOODLIGHTS & 7 AIRLINERS!
    # ------------------------------------------------------------------
    def ext_airfield_fn(co, n):
        x, z = co.x, -co.z
        nv = noise.noise(Vector((x * 0.02, 0.0, z * 0.02))) if IN_BLENDER else 0.0
        # Grassy airfield median infield between runways & perimeter aprons, concrete apron near terminal!
        if x > 92.0 or abs(z) > 102.0:
            h = smoothstep(1.5, 10.0, co.y)
            return (
                0.36 * (1.0 - h) + 0.54 * h + 0.04 * nv,
                0.42 * (1.0 - h) + 0.57 * h + 0.04 * nv,
                0.32 * (1.0 - h) + 0.56 * h + 0.03 * nv,
            )
        return (0.44 + 0.03 * nv, 0.45 + 0.03 * nv, 0.47 + 0.03 * nv)

    m.add_exterior_terrain_skirt(hx + 0.2, hz + 0.2, outer_r=260.0, ridge_amp=11.0, color_fn=ext_airfield_fn, mat_id=MAT_CONC)
    if not spec_only:
        # Parallel Dark Asphalt Runways 27L (x=114) & 27R (x=172) + Yellow-Striped Connecting Taxiways!
        m.add_ext_runway(114.0,  0.0, length=260.0, width=26.0, axis='Z', markings=True)
        m.add_ext_runway(172.0,  0.0, length=260.0, width=24.0, axis='Z', markings=True)
        m.add_ext_taxiway( 42.0,  -46.0, 172.0,  -46.0, width=11.0)
        m.add_ext_taxiway( 42.0,   46.0, 172.0,   46.0, width=11.0)
        m.add_ext_taxiway( 76.0, -120.0,  76.0,  120.0, width=12.0)
        # Adjacent North Terminal Wing (Concourse A) & South Terminal Wing (Concourse C) with glass facades & jetbridges!
        m.add_ext_terminal_wing(-24.0, -82.0, length=74.0, depth=26.0, height=10.5, axis='Z', glass_dir=1.0, jetbridges=3, accent_col=c_navy)
        m.add_ext_terminal_wing(-24.0,  82.0, length=74.0, depth=26.0, height=10.5, axis='Z', glass_dir=1.0, jetbridges=3, accent_col=c_crimson)
        # West Multi-Level Airport Parking Garage & Elevated Departure Viaduct (visible from aerial & terminal west skyline!)
        m.ext.add_box(W(-78.0, 5.5, 0.0), (16.0, 5.5, 58.0), (0.62, 0.63, 0.65), MAT_CONC)
        for fy in (2.8, 5.8, 8.8):
            m.ext.add_box(W(-61.8, fy, 0.0), (0.35, 0.42, 58.4), (0.82, 0.83, 0.85), MAT_ARCH)
        m.ext.add_box(W(-52.5, 3.8, 0.0), (9.5, 0.35, 110.0), (0.28, 0.29, 0.31), MAT_CONC)  # Elevated departures roadway
        for pz_v in (-75.0, -45.0, -15.0, 15.0, 45.0, 75.0):
            m.ext.add_cyl(W(-52.5, -1.0, pz_v), W(-52.5, 3.6, pz_v), 0.75, 0.65, segs=8, color=(0.56, 0.57, 0.59), mat_id=MAT_CONC)
        # Iconic 38m International Airport ATC Control Tower + Primary Surveillance Radar Dome!
        m.ext.add_cyl(W(64.0, -1.0, -68.0), W(64.0, 26.0, -68.0), 4.0, 2.9, segs=12, color=c_arch, mat_id=MAT_ARCH)
        m.ext.add_cyl(W(64.0, 25.0, -68.0), W(64.0, 26.4, -68.0), 4.4, 4.4, segs=12, color=c_slate, mat_id=MAT_STRUCT)
        m.ext.add_cyl(W(64.0, 26.4, -68.0), W(64.0, 32.0, -68.0), 3.6, 5.8, segs=12, color=(0.12, 0.19, 0.28), mat_id=MAT_GLASS)
        m.ext.add_cyl(W(64.0, 32.0, -68.0), W(64.0, 33.8, -68.0), 6.2, 5.0, segs=12, color=c_arch, mat_id=MAT_ARCH)
        m.ext.add_cyl(W(64.0, 33.8, -68.0), W(64.0, 39.5, -68.0), 0.28, 0.08, segs=8, color=c_steel, mat_id=MAT_STEEL)
        m.ext.add_box(W(64.0, 39.8, -68.0), (0.38, 0.38, 0.38), (1.95, 0.22, 0.16), MAT_EMISS)
        m.add_ext_radar_dome(84.0, -96.0, height=16.0)
        # 2 Massive Arched Aviation Cargo Hangars + 4-Tank Airport Jet-A1 Fuel Farm
        m.add_ext_hangar(58.0,  86.0, length=42.0, width=26.0, height=12.0, axis='Z', body_col=(0.66, 0.68, 0.71), accent_col=c_navy, arched=True)
        m.add_ext_hangar(18.0, -108.0, length=46.0, width=28.0, height=12.5, axis='X', body_col=(0.62, 0.65, 0.68), accent_col=c_crimson, arched=True)
        for (fx_t, fz_t) in ((76.0, 118.0), (92.0, 118.0), (76.0, 134.0), (92.0, 134.0)):
            m.ext.add_cyl(W(fx_t, -1.0, fz_t), W(fx_t, 8.2, fz_t), 5.6, 5.6, segs=14, color=(0.86, 0.87, 0.88), mat_id=MAT_ARCH)
            m.ext.add_cyl(W(fx_t, 8.2, fz_t), W(fx_t, 9.0, fz_t), 5.6, 1.2, segs=14, color=(0.76, 0.78, 0.80), mat_id=MAT_STRUCT)
        # 6 High-Mast Airport Apron Floodlight Towers ringing the airfield!
        for (lx_f, lz_f) in ((48.0, -34.0), (48.0, 34.0), (54.0, -82.0), (54.0, 82.0), (92.0, -28.0), (92.0, 28.0)):
            m.add_ext_floodlight_tower(lx_f, lz_f, height=22.0)
        # 7 Detailed Widebody Airliners across Concourse A/C gates, Taxiway Alpha & Runway 27L!
        for (px, pz, pyaw, psc, tcol) in (
            ( 16.0, -64.0,  1.52, 1.15, c_navy),
            ( 16.0, -98.0,  1.52, 1.12, c_crimson),
            ( 16.0,  64.0,  1.52, 1.15, c_yellow),
            ( 16.0,  98.0,  1.52, 1.10, c_navy),
            ( 74.0,  -4.0,  0.08, 1.20, c_crimson),
            ( 78.0,  46.0, -1.45, 1.18, c_navy),
            (114.0, -36.0,  0.00, 1.25, c_books),
        ):
            m.add_distant_plane(px, pz, base_y=0.0, yaw=pyaw, scale=psc, body_col=(0.88, 0.90, 0.92), tail_col=tcol, target_ext=True)
        # Outer apron ground-support vehicles (fuel tankers & baggage tugs)
        for (vx, vz, vyaw, vk) in ((54.0, -12.0, 0.3, 'tanker'), (56.0, 18.0, -0.8, 'tug'), (32.0, -52.0, 1.2, 'tanker'), (36.0, 52.0, -0.4, 'tug')):
            m.add_ext_ground_vehicle(vx, vz, yaw=vyaw, kind=vk, target_ext=True)


    # ------------------------------------------------------------------
    # 12. SPAWNS, DOMINATION FLAGS, POWER POSITIONS & 52-NODE NAVGRAPH
    # ------------------------------------------------------------------
    spawns_sw = [
        [-39.8, 0.0, 29.8], [-36.5, 0.0, 29.8], [-33.0, 0.0, 29.8], [-29.5, 0.0, 29.8],
        [-39.8, 0.0, 25.5], [-39.8, 0.0, 21.5], [-29.4, 0.0, 18.6], [-36.5, 0.0, 25.5],
    ]
    spawns_ne = [
        [39.8, 0.0, -29.8], [36.5, 0.0, -29.8], [33.0, 0.0, -29.8], [29.5, 0.0, -29.8],
        [27.8, 0.0, -27.4], [37.2, 0.0, -25.8], [33.0, 0.0, -24.8], [27.5, 0.0, -24.5],
    ]
    dom_flags = [
        [-17.8, 0.0,  17.6],  # A: Security Hall South Concourse
        [ -3.8, 0.0,  -4.4],  # B: Central Concourse Gate Hub
        [ 20.5, 0.0, -16.5],  # C: North-East Airliner Nose Apron
    ]
    power_positions = [
        [  0.5, 4.25, -21.0], # Departure Mezzanine Overlook
        [-10.0, 3.05,  24.5], # Airside Books Rooftop
        [ 19.0, 2.60,   2.5], # Widebody Airliner Mid Cabin
        [ 30.5, 2.60,   9.0], # Fuel Tanker Overlook
    ]
    # Unobstructed sunlit spawn looking straight down main concourse toward escalators, FIDS, tarmac & airliner!
    start_spawn = [-19.2, 0.0, 4.2, 0.56]

    waypoints = [
        [-37.1, 0.0, 26.6], [-39.8, 0.0, 12.2], [-24.2, 0.0, 26.8], [-20.0, 0.0, 16.5],
        [-21.5, 0.0, 11.0], [-39.8, 0.0, -5.2], [-32.5, 0.0, 1.5], [-23.5, 0.0, 1.5],
        [-10.3, 0.0, 13.4], [-4.5, 0.0, 11.0], [-10.0, 0.0, 26.5], [-18.8, 0.0, 29.5],
        [-2.7, 0.0, 29.8], [0.5, 0.0, 18.0], [-10.0, 3.05, 24.5], [-5.2, 3.05, 29.8],
        [-32.2, 0.0, -5.2], [-11.2, 0.0, -5.2], [-22.0, 0.0, -8.0], [-30.2, 0.0, -18.0],
        [-18.0, 0.0, -21.0], [-4.0, 0.0, -22.5], [0.5, 0.0, -8.0], [-6.8, 0.0, 2.5],
        [3.5, 0.0, 2.5], [-32.2, 4.25, -18.5], [-22.0, 4.25, -21.5], [-11.2, 4.25, -18.5],
        [0.4, 4.25, -21.0], [3.6, 4.25, -21.0], [3.8, 0.0, -9.5], [4.5, 0.0, -22.5],
        [14.5, 0.0, -17.5], [19.8, 0.0, -22.6], [26.5, 0.0, -29.2], [36.8, 0.0, -21.4],
        [28.0, 0.0, -10.5], [39.8, 0.0, -14.2], [36.0, 0.0, -2.0], [7.5, 0.0, 2.5],
        [9.4, 0.0, 25.3], [16.0, 0.0, 26.5], [22.8, 0.0, 26.5], [35.0, 0.0, 23.0],
        [34.2, 0.0, 13.8], [36.0, 0.0, 4.2], [9.0, 2.6, 2.5], [19.0, 2.6, 2.5],
        [19.0, 2.6, -8.5], [19.0, 2.6, 12.5], [27.5, 2.25, 2.0], [30.5, 2.6, 9.0],
        [-24.2, 0.0, 18.0], [20.2, 0.0, -29.2], [36.0, 0.0, -7.2], [-32.0, 0.0, 26.0],
    ]
    nav_edges = [
        [0, 2], [0, 55], [1, 4], [1, 5], [2, 52], [2, 55], [3, 4], [3, 8],
        [3, 52], [4, 7], [4, 11], [5, 16], [6, 7], [6, 16], [7, 18], [7, 19],
        [7, 20], [8, 10], [8, 13], [9, 10], [9, 12], [9, 13], [9, 23], [9, 24],
        [11, 14], [12, 15], [13, 40], [14, 15], [16, 25], [17, 18], [17, 27], [19, 20],
        [20, 31], [21, 22], [21, 31], [22, 23], [22, 30], [23, 46], [24, 30], [24, 39],
        [25, 26], [26, 27], [26, 28], [28, 29], [29, 30], [30, 39], [32, 33], [32, 36],
        [32, 48], [33, 53], [34, 35], [34, 37], [34, 53], [35, 37], [36, 45], [38, 45],
        [38, 54], [40, 41], [41, 42], [41, 43], [42, 49], [43, 44], [43, 45], [44, 51],
        [45, 54], [46, 47], [47, 48], [47, 49], [47, 50], [50, 51],
    ]

    spec = {
        "name": "concourse",
        "bounds": [-hx, hx, -hz, hz],
        "arena_hx": hx,
        "arena_hz": hz,
        "floor_y": 0.0,
        "uav_sonar_range": 48.0,
        "radar_range": 42.0,
        "meshes": {
            "props": "/assets/meshes/concourse_props.snapmesh",
            "exterior": "/assets/meshes/concourse_exterior.snapmesh",
        },
        "colliders": m.colliders,
        "spawns_sw": spawns_sw,
        "spawns_ne": spawns_ne,
        "dom_flags": dom_flags,
        "power_positions": power_positions,
        "start_spawn": start_spawn,
        "waypoints": waypoints,
        "nav_edges": [list(e) for e in nav_edges],
    }
    return m, spec

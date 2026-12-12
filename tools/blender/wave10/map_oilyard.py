"""
Wave 10 Full-Scale Map 0: OIL YARD (48m x 48m = 2,304 m^2)
Micro-vertical desert oil refinery inspired by classic Rust pacing, 100% original layout.
"""

import math
from common import (
    IN_BLENDER, W, MapBuilder, weather_fn, smoothstep,
    MAT_SAND, MAT_CONC, MAT_RUST, MAT_HAZARD, MAT_STEEL, MAT_OLIVE,
    MAT_BLUE, MAT_GUNMET, MAT_CLOTH, MAT_GLASS, MAT_WOOD_M, MAT_DRUM, MAT_ARCH, MAT_STRUCT, MAT_EMISS,
    COL_CONC, COL_CORR, COL_STEEL, COL_WOOD, COL_BLUE_CORR, COL_PROP,
)

if IN_BLENDER:
    from mathutils import Vector, noise


def build_oilyard(spec_only=False):
    hx, hz = 24.0, 24.0
    m = MapBuilder("oilyard", hx, hz, spec_only=spec_only)

    # Color palette (warm sun-baked West Texas / Permian oil refinery)
    c_conc = weather_fn((0.64, 0.59, 0.50), top_y=4.2, dust=0.18)
    c_steel = weather_fn((0.36, 0.38, 0.40), top_y=7.0, dust=0.14)
    c_rust = weather_fn((0.52, 0.30, 0.19), top_y=5.5, dust=0.16)
    c_blue = weather_fn((0.24, 0.35, 0.46), top_y=3.5, dust=0.14)
    c_olive = weather_fn((0.35, 0.40, 0.27), top_y=3.5, dust=0.14)
    c_hazard = (0.76, 0.56, 0.16)
    c_wood = (0.58, 0.44, 0.27)
    c_pipe = (0.54, 0.34, 0.22)
    c_tank = (0.68, 0.65, 0.58)
    c_dark = (0.20, 0.21, 0.23)

    # ------------------------------------------------------------------
    # 1. GROUND FLOOR COLLIDER & MULTI-MATERIAL DESERT + ASPHALT FLOOR
    # ------------------------------------------------------------------
    m.col(-hx - 0.5, hx + 0.5, -0.5, 0.0, -hz - 0.5, hz + 0.5, COL_CONC, label="floor_ground")

    def floor_mat_fn(x, z):
        # Crisp axis-aligned concrete pads (zero diagonal grid stair-stepping!)
        if abs(x) <= 6.4 and abs(z) <= 6.4:
            return MAT_CONC
        if (-21.0 <= x <= -11.0 and -18.5 <= z <= -10.5) or (11.0 <= x <= 21.0 and 10.5 <= z <= 18.5):
            return MAT_CONC
        if (x <= -13.5 and z >= 14.0) or (x >= 13.5 and z <= -14.0):
            return MAT_CONC
        return MAT_SAND

    def floor_col_fn(co, n):
        x, z = co.x, -co.z
        nv = noise.noise(Vector((x * 0.16, 0.0, z * 0.16))) if IN_BLENDER else 0.0
        if abs(x) <= 6.4 and abs(z) <= 6.4:
            v = 0.56 + 0.05 * nv
            return (v, v * 0.96, v * 0.88)
        if (-21.0 <= x <= -11.0 and -18.5 <= z <= -10.5) or (11.0 <= x <= 21.0 and 10.5 <= z <= 18.5):
            v = 0.54 + 0.05 * nv
            return (v, v * 0.94, v * 0.85)
        if (x <= -13.5 and z >= 14.0) or (x >= 13.5 and z <= -14.0):
            v = 0.44 + 0.04 * nv
            return (v, v * 0.96, v * 0.90)
        # Warm Permian desert sand
        return (0.72 + 0.06 * nv, 0.58 + 0.05 * nv, 0.41 + 0.04 * nv)

    m.add_playable_floor_grid(hx + 0.4, hz + 0.4, floor_col_fn, floor_mat_fn, nx=32, nz=32)

    # ------------------------------------------------------------------
    # 2. OPEN PERIMETER FENCING (North & West Chainlink; South & East Low Wall + Fence)
    # ------------------------------------------------------------------
    # North & West: open chainlink revealing desert refinery, pumpjacks & flare!
    m.chainlink_perimeter(-hx, hx, -hz - 0.15, -hz + 0.15, curb_h=0.45, total_h=4.6, post_step=4.0, label="perim_n")
    m.chainlink_perimeter(-hx - 0.15, -hx + 0.15, -hz, hz, curb_h=0.45, total_h=4.6, post_step=4.0, label="perim_w")
    # South & East: weathered low precast retaining wall (1.6m) + open chainlink upper posts
    m.chainlink_perimeter(-hx, hx, hz - 0.15, hz + 0.15, curb_h=1.55, total_h=4.6, post_step=4.0, label="perim_s")
    m.chainlink_perimeter(hx - 0.15, hx + 0.15, -hz, hz, curb_h=1.55, total_h=4.6, post_step=4.0, label="perim_e")

    # ------------------------------------------------------------------
    # 3. 4-TIER CENTRAL CRACKING RIG (X in [-5.2, 5.2], Z in [-5.2, 5.2])
    #    Ground (y=0.0) -> Tier 1 (y=2.65) -> Tier 2 NW Switchback (y=4.15) -> Tier 3 Top Deck (y=5.65)
    # ------------------------------------------------------------------
    # 4 corner steel H-columns (ground to 5.65m)
    for cx_p in (-4.7, 4.7):
        for cz_p in (-4.7, 4.7):
            m.box(cx_p - 0.30, cx_p + 0.30, 0.0, 5.65, cz_p - 0.30, cz_p + 0.30,
                  c_steel, MAT_STRUCT, col_mat=COL_PROP, label=f"rig_col_{cx_p}_{cz_p}")
    # Under-rig ground headglitch pump manifolds (leave Flag B at (0,0,0) clear & approachable from 4 sides!)
    m.box(-2.4, -1.5, 0.0, 1.15, -0.45, 0.45, c_pipe, MAT_DRUM, col_mat=COL_STEEL, label="rig_pump_w")
    m.box(1.5, 2.4, 0.0, 1.15, -0.45, 0.45, c_pipe, MAT_DRUM, col_mat=COL_STEEL, label="rig_pump_e")
    m.box(-0.45, 0.45, 0.0, 1.12, -2.5, -1.7, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="rig_valve_n")
    m.box(-0.45, 0.45, 0.0, 1.12, 1.7, 2.5, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="rig_valve_s")

    # Tier 1 Deck (y = 2.65m, thickness 0.25m -> [2.40, 2.65])
    m.box(-4.8, 4.8, 2.40, 2.65, -4.8, 4.8, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="rig_t1_deck")
    # Tier 1 penetrable steel chest-high kick-plates / railings (leaving openings for S stair, E ramp, W ladder, N edge)
    m.box(-4.8, -1.6, 2.65, 3.72, 4.52, 4.80, c_rust, MAT_RUST, col_mat=COL_STEEL, label="rig_t1_rail_sw")
    m.box(1.6, 4.8, 2.65, 3.72, 4.52, 4.80, c_rust, MAT_RUST, col_mat=COL_STEEL, label="rig_t1_rail_se")
    m.box(-4.8, -1.4, 2.65, 3.72, -4.80, -4.52, c_rust, MAT_RUST, col_mat=COL_STEEL, label="rig_t1_rail_nw")
    m.box(1.4, 4.8, 2.65, 3.72, -4.80, -4.52, c_rust, MAT_RUST, col_mat=COL_STEEL, label="rig_t1_rail_ne")
    m.box(4.52, 4.80, 2.65, 3.72, 0.6, 4.5, c_rust, MAT_RUST, col_mat=COL_STEEL, label="rig_t1_rail_es")
    m.box(-4.80, -4.52, 2.65, 3.72, -4.5, 0.0, c_rust, MAT_RUST, col_mat=COL_STEEL, label="rig_t1_rail_wn")
    m.box(-4.80, -4.52, 2.65, 3.72, 0.4, 3.1, c_rust, MAT_RUST, col_mat=COL_STEEL, label="rig_t1_rail_ws")

    # Tier 1 Access 1: South Main Steel Staircase (z = 10.0 -> 4.8, y = 0.0 -> 2.65)
    m.stair(-1.4, 1.4, 10.0, 4.8, 0.0, 2.65, steps=9, tread_col=c_steel, tread_mat=MAT_STRUCT, axis='Z',
            support_to_y=0.0, label="rig_stair_s")
    # Tier 1 Access 2: East Pipe-Walk Ramp (x = 10.2 -> 4.8, z = -3.4..-0.8, y = 0.0 -> 2.65)
    m.stair(10.2, 4.8, -3.4, -0.8, 0.0, 2.65, steps=9, tread_col=c_steel, tread_mat=MAT_STEEL, axis='X',
            support_to_y=0.0, label="rig_ramp_e")
    # Tier 1 Access 3: West Steel Ladder (x = -4.92, z = 3.85, y = 0.0..2.65 -> open headroom dismount right beside Tier 1->2 stair!)
    m.ladder(-4.92, 3.85, 0.0, 2.65, face='W', width=0.80, label="rig_lad_w")

    # Tier 2 NW Switchback Mid-Deck (y = 4.15m, X in [-4.7, -1.6], Z in [-4.6, 0.2])
    m.box(-4.7, -1.6, 3.92, 4.15, -4.6, 0.2, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="rig_t2_deck")
    # Stair from Tier 1 (z=3.1, y=2.65) up to Tier 2 (z=0.2, y=4.15) — shifted west so 100% clear of rig_t3_deck overhang!
    m.stair(-4.55, -2.90, 3.1, 0.2, 2.65, 4.15, steps=5, tread_col=c_steel, tread_mat=MAT_STRUCT, axis='Z',
            support_to_y=2.65, label="rig_stair_t1_t2")
    # Tier 2 penetrable west louver screen
    m.box(-4.70, -4.42, 4.15, 5.25, -4.4, -0.4, c_rust, MAT_RUST, col_mat=COL_STEEL, label="rig_t2_rail_w")

    # Tier 3 Top Rig Overlook Deck (y = 5.65m, X in [-2.8, 3.4], Z in [-3.4, 3.4]) + central H-beam core stanchion
    m.box(-2.8, 3.4, 5.42, 5.65, -3.4, 3.4, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="rig_t3_deck")
    m.box(-0.32, 0.32, 2.65, 5.42, -2.28, -1.72, c_dark, MAT_STRUCT, col_mat=COL_STEEL, label="rig_t3_core_col")
    # Tier 3 Access 1: Upper Stair from Tier 2 cleanly north of rig_t3_deck (Z=[-4.60, -3.40]) into open 1.40m portal!
    # North rail only so south exit onto Tier 3 top deck is 100% unobstructed!
    m.stair(-1.6, 0.6, -4.60, -3.40, 4.15, 5.65, steps=5, tread_col=c_steel, tread_mat=MAT_STRUCT, axis='X',
            rail_sides=('N',), support_to_y=2.65, label="rig_stair_t2_t3")
    # Tier 3 Access 2: South-East Vertical Ladder from Tier 1 (y=2.65) to Tier 3 (y=5.65) at x=3.52, z=1.2
    m.ladder(3.52, 1.2, 2.65, 5.65, face='E', width=0.80, label="rig_lad_t1_t3")

    # Tier 3 Top Deck Chest-High Penetrable Parapets + Detailed Industrial Cooling-Tower Louvers (SW & NE corners!)
    # Exact collider bounds preserved so 0/64 spawn LOS stays guaranteed, with rich framed slatted louver geometry!
    louver_specs = [
        (-2.80, -0.60, 5.65, 7.65,  2.85,  3.40, 'X', "rig_t3_louver_sw_s"),
        (-2.80, -2.42, 5.65, 7.65,  0.40,  3.40, 'Z', "rig_t3_louver_sw_w"),
        ( 0.80,  3.40, 5.65, 7.65, -3.40, -2.85, 'X', "rig_t3_louver_ne_n"),
        ( 3.02,  3.40, 5.65, 7.65, -3.40, -0.60, 'Z', "rig_t3_louver_ne_e"),
    ]
    for (lx0, lx1, ly0, ly1, lz0, lz1, lax, llbl) in louver_specs:
        m.col(lx0, lx1, ly0, ly1, lz0, lz1, COL_STEEL, label=llbl)
        if not spec_only:
            cx_l, cy_l, cz_l = 0.5 * (lx0 + lx1), 0.5 * (ly0 + ly1), 0.5 * (lz0 + lz1)
            hx_l, hy_l, hz_l = 0.5 * (lx1 - lx0), 0.5 * (ly1 - ly0), 0.5 * (lz1 - lz0)
            # Outer heavy dark-steel structural frame + top/bottom headers
            m.b.add_box(W(cx_l, ly0 + 0.09, cz_l), (hx_l, 0.09, hz_l), c_dark, MAT_STEEL, bevel=0.01)
            m.b.add_box(W(cx_l, ly1 - 0.09, cz_l), (hx_l, 0.09, hz_l), c_dark, MAT_STEEL, bevel=0.01)
            # Solid inner acoustic/baffle core plate (thin dark steel core so zero light leaks)
            if lax == 'X':
                m.b.add_box(W(cx_l, cy_l, cz_l), (hx_l - 0.08, hy_l - 0.14, 0.05), c_dark, MAT_STRUCT)
                for px_st in (lx0 + 0.08, cx_l, lx1 - 0.08):
                    m.b.add_box(W(px_st, cy_l, cz_l), (0.08, hy_l, hz_l), c_dark, MAT_STEEL, bevel=0.008)
                # Horizontal ribbed industrial louver slats along both faces
                for k_sl in range(7):
                    sy_sl = ly0 + 0.28 + k_sl * 0.24
                    m.b.add_box(W(cx_l, sy_sl, cz_l), (hx_l - 0.10, 0.075, hz_l - 0.03), c_rust, MAT_RUST, bevel=0.008)
            else:
                m.b.add_box(W(cx_l, cy_l, cz_l), (0.05, hy_l - 0.14, hz_l - 0.08), c_dark, MAT_STRUCT)
                for pz_st in (lz0 + 0.08, cz_l, lz1 - 0.08):
                    m.b.add_box(W(cx_l, cy_l, pz_st), (hx_l, hy_l, 0.08), c_dark, MAT_STEEL, bevel=0.008)
                for k_sl in range(7):
                    sy_sl = ly0 + 0.28 + k_sl * 0.24
                    m.b.add_box(W(cx_l, sy_sl, cz_l), (hx_l - 0.03, 0.075, hz_l - 0.10), c_rust, MAT_RUST, bevel=0.008)

    # Waist-high penetrable rails on open NW and SE overlook edges (leaving 1.40m stair entry portal X=[-0.60, 0.80]!)
    m.box(-2.80, -0.60, 5.65, 6.72, -3.40, -3.12, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="rig_t3_rail_nw")
    m.box(-0.50, 3.40, 5.65, 6.72, 3.12, 3.40, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="rig_t3_rail_se")
    m.box(3.12, 3.40, 5.65, 6.72, 1.85, 3.12, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="rig_t3_rail_e")

    # Iconic Top Crown Silhouette + Engineered Structural Support (zero floating slabs!)
    if not spec_only:
        # 4 heavy steel H-beam stanchions firmly anchoring Tier 3 Top Deck (y=5.42) down to Tier 1 Deck (y=2.65)!
        for sx_c, sz_c in ((-2.65, -3.25), (-2.65, 3.25), (3.25, -3.25), (3.25, 3.25)):
            m.b.add_box(W(sx_c, 4.04, sz_c), (0.17, 1.39, 0.17), c_dark, MAT_STRUCT, bevel=0.015)
        # 3 heavy steel H-beam stanchions firmly grounding Tier 2 NW Switchback Deck (y=3.92) down to Tier 1 Deck (y=2.65)!
        for sx_t2, sz_t2 in ((-4.58, 0.08), (-1.72, 0.08), (-1.72, -4.48)):
            m.b.add_box(W(sx_t2, 3.29, sz_t2), (0.14, 0.64, 0.14), c_dark, MAT_STRUCT, bevel=0.012)
        # Overhead steel truss girders tying the 4 outer rig H-columns (±4.7) into the Tier 3 Top Deck corners!
        for sz_g in (-3.25, 3.25):
            m.b.add_box(W(-3.65, 5.45, sz_g), (1.05, 0.14, 0.14), c_dark, MAT_STEEL, bevel=0.01)
            m.b.add_box(W(3.95, 5.45, sz_g), (0.78, 0.14, 0.14), c_dark, MAT_STEEL, bevel=0.01)
        for sx_g in (-4.70, 4.70):
            m.b.add_box(W(sx_g, 5.45, 0.0), (0.14, 0.14, 4.70), c_dark, MAT_STEEL, bevel=0.01)
        # Industrial diagonal knee-braces beneath Tier 1 girders (start at y=1.92 -> cleanly above 1.80m player head height!)
        for sx_b in (-4.70, 4.70):
            for sz_b in (-4.70, 4.70):
                dx_in = -0.95 if sx_b > 0 else 0.95
                dz_in = -0.95 if sz_b > 0 else 0.95
                m.b.add_cyl(W(sx_b, 1.92, sz_b), W(sx_b + dx_in, 2.42, sz_b), 0.070, 0.070, segs=6, color=c_dark, mat_id=MAT_STEEL)
                m.b.add_cyl(W(sx_b, 1.92, sz_b), W(sx_b, 2.42, sz_b + dz_in), 0.070, 0.070, segs=6, color=c_dark, mat_id=MAT_STEEL)
        # Angled crude-oil transfer pipe running alongside East Pipe-Walk Ramp into Rig Tier 1
        m.b.add_cyl(W(10.3, 0.36, -0.55), W(4.7, 2.85, -0.55), 0.18, 0.18, segs=10, color=c_pipe, mat_id=MAT_DRUM)
        m.b.add_cyl(W(10.3, 0.0, -0.55), W(10.3, 0.42, -0.55), 0.22, 0.22, segs=10, color=c_dark, mat_id=MAT_STEEL)
        # Yellow-black hazard fascia strips along Tier 1 & Tier 3 deck rims
        m.b.add_box(W(0.0, 2.52, 4.82), (4.82, 0.11, 0.03), c_hazard, MAT_HAZARD, bevel=0.005)
        m.b.add_box(W(0.0, 2.52, -4.82), (4.82, 0.11, 0.03), c_hazard, MAT_HAZARD, bevel=0.005)
        m.b.add_box(W(0.3, 5.53, 3.42), (3.12, 0.10, 0.03), c_hazard, MAT_HAZARD, bevel=0.005)
        # Crisp concrete curb bordering the central ±6.4m concrete pad (eliminates jagged floor-grid transition!)
        for cz_k in (-6.4, 6.4):
            m.b.add_box(W(0.0, 0.025, cz_k), (6.52, 0.028, 0.16), (0.54, 0.50, 0.43), MAT_CONC, bevel=0.01)
        for cx_k in (-6.4, 6.4):
            m.b.add_box(W(cx_k, 0.025, 0.0), (0.16, 0.028, 6.52), (0.54, 0.50, 0.43), MAT_CONC, bevel=0.01)
        # Stainless cracking drum on NE corner of top deck with bolted steel hoop bands, manifold downpipe & top vent
        m.b.add_cyl(W(2.2, 5.65, -2.2), W(2.2, 11.4, -2.2), 0.72, 0.72, segs=14, color=c_tank, mat_id=MAT_STRUCT)
        m.b.add_cyl(W(2.2, 11.4, -2.2), W(2.2, 12.1, -2.2), 0.72, 0.25, segs=14, color=c_tank, mat_id=MAT_STRUCT)
        for by in (7.0, 8.6, 10.2):
            m.b.add_cyl(W(2.2, by - 0.05, -2.2), W(2.2, by + 0.05, -2.2), 0.76, 0.76, segs=14, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W(2.2, 5.65, -2.95), W(2.2, 9.4, -2.95), 0.14, 0.14, segs=8, color=c_pipe, mat_id=MAT_RUST)
        m.b.add_cyl(W(2.2, 9.4, -2.95), W(2.2, 9.4, -2.2), 0.14, 0.14, segs=8, color=c_pipe, mat_id=MAT_RUST)
        # Twin tall smokestacks with aviation warning stripes + warm refinery flare tip!
        for sx_st, sz_st, h_st in ((-2.2, 2.2, 14.5), (-1.2, 2.4, 12.8)):
            m.b.add_cyl(W(sx_st, 5.65, sz_st), W(sx_st, h_st, sz_st), 0.36, 0.28, segs=12, color=c_dark, mat_id=MAT_STEEL)
            m.b.add_cyl(W(sx_st, h_st - 1.4, sz_st), W(sx_st, h_st - 0.6, sz_st), 0.31, 0.30, segs=12, color=(0.76, 0.18, 0.12), mat_id=MAT_HAZARD)
            m.b.add_cyl(W(sx_st, h_st - 0.6, sz_st), W(sx_st, h_st, sz_st), 0.30, 0.29, segs=12, color=(0.86, 0.85, 0.82), mat_id=MAT_ARCH)
        m.b.add_cyl(W(-2.2, 14.5, 2.2), W(-2.2, 15.6, 2.2), 0.28, 0.06, segs=8, color=(1.8, 0.78, 0.18), mat_id=MAT_EMISS)
        # 8.4m Cantilevered Industrial Jib Crane (turret pedestal, rear counterweight, twin lattice boom chords & hook block)
        m.b.add_box(W(1.8, 6.00, 2.2), (0.55, 0.35, 0.55), c_dark, MAT_STRUCT, bevel=0.02)
        m.b.add_cyl(W(1.8, 6.20, 2.2), W(1.8, 9.4, 2.2), 0.26, 0.22, segs=10, color=(0.70, 0.52, 0.18), mat_id=MAT_ARCH)
        m.b.add_box(W(1.15, 8.65, 1.75), (0.45, 0.35, 0.38), c_dark, MAT_STEEL, bevel=0.02)
        # Twin boom chords + lattice struts
        for boff in (-0.18, 0.18):
            m.b.add_cyl(W(1.8 + boff, 8.65, 2.2 - boff), W(8.2 + boff * 0.6, 11.45, 6.2 - boff * 0.6), 0.09, 0.075, segs=6, color=(0.72, 0.54, 0.18), mat_id=MAT_ARCH)
            m.b.add_cyl(W(1.8 + boff, 9.10, 2.2 - boff), W(8.2 + boff * 0.6, 11.75, 6.2 - boff * 0.6), 0.08, 0.065, segs=6, color=(0.72, 0.54, 0.18), mat_id=MAT_ARCH)
        for ti_cr in range(1, 6):
            ft = ti_cr / 6.0
            bx_c = 1.8 + ft * (8.2 - 1.8)
            by_c = 8.85 + ft * (11.6 - 8.85)
            bz_c = 2.2 + ft * (6.2 - 2.2)
            m.b.add_cyl(W(bx_c - 0.15, by_c - 0.20, bz_c + 0.15), W(bx_c + 0.15, by_c + 0.18, bz_c - 0.15), 0.04, 0.04, segs=5, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W(1.8, 9.35, 2.2), W(7.6, 11.5, 5.8), 0.04, 0.04, segs=6, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W(8.0, 11.5, 6.0), W(8.0, 8.2, 6.0), 0.025, 0.025, segs=6, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_box(W(8.0, 8.0, 6.0), (0.22, 0.28, 0.22), c_hazard, MAT_HAZARD, bevel=0.02)
        # Grounded NW steel cable anchor mast extending Tier 3 NW H-column + anchored catenary cables (zero floating endpoints!)
        m.b.add_cyl(W(-2.65, 5.65, -3.25), W(-2.65, 7.65, -3.25), 0.07, 0.055, segs=8, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W(-11.63, 3.00, -11.63), W(-11.63, 4.45, -11.63), 0.055, 0.045, segs=6, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W(11.63, 3.00, 11.63), W(11.63, 4.45, 11.63), 0.055, 0.045, segs=6, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_catenary(W(-2.65, 7.50, -3.25), W(-11.63, 4.35, -11.63), sag=0.55, radius=0.024)
        m.b.add_catenary(W(1.80, 8.35, 2.20), W(11.63, 4.35, 11.63), sag=0.55, radius=0.024)
        # NW Control House & SE Comms Shack exterior pipe manifolds + radio mast + rooftop HVAC + ceiling lamps
        for (bx, bz, sgn) in ((-15.0, -14.5, -1.0), (15.0, 14.5, 1.0)):
            m.b.add_box(W(bx, 2.90, bz + sgn * 3.04), (3.52, 0.10, 0.04), c_hazard, MAT_HAZARD, bevel=0.005)
            m.b.add_cyl(W(bx + sgn * 3.62, 0.0, bz - 1.2), W(bx + sgn * 3.62, 3.6, bz - 1.2), 0.14, 0.14, segs=8, color=c_pipe, mat_id=MAT_RUST)
            m.b.add_cyl(W(bx + sgn * 3.62, 0.0, bz + 1.2), W(bx + sgn * 3.62, 3.6, bz + 1.2), 0.14, 0.14, segs=8, color=c_pipe, mat_id=MAT_RUST)
            # Corner radio mast on Comms Shack / anemometer on Control House
            m.b.add_cyl(W(bx + sgn * 3.1, 3.0, bz + sgn * 2.6), W(bx + sgn * 3.1, 6.8, bz + sgn * 2.6), 0.045, 0.025, segs=6, color=c_dark, mat_id=MAT_STEEL)
            m.b.add_box(W(bx + sgn * 3.1, 6.85, bz + sgn * 2.6), (0.09, 0.09, 0.09), (1.8, 0.25, 0.15), MAT_EMISS, bevel=0.01)
            # Interior ceiling fluorescent strip lighting inside Control House / Comms Shack
            m.b.add_box(W(bx, 2.75, bz), (1.40, 0.04, 0.12), (1.45, 1.55, 1.75), MAT_EMISS)
            # Rooftop industrial vent cowl tucked cleanly on the outer back corner (outside walkway)
            m.b.add_box(W(bx + sgn * 2.55, 3.32, bz + sgn * 2.25), (0.48, 0.32, 0.42), c_steel, MAT_STEEL, bevel=0.015)
            m.b.add_box(W(bx + sgn * 2.55, 3.34, bz + sgn * 1.82), (0.38, 0.22, 0.03), c_dark, MAT_GUNMET)
        # Bolted steel pipe collar flanges along overhead oil pipelines (y=3.25, z=-1.45 & -0.45)
        for px_f in (-14.2, -11.6, -9.0, -6.4, -5.02):
            for pz_f in (-1.45, -0.45):
                m.b.add_cyl(W(px_f - 0.07, 3.25, pz_f), W(px_f + 0.07, 3.25, pz_f), 0.42, 0.42, segs=10, color=c_dark, mat_id=MAT_STEEL)
        # Under-rig red pressure valve handwheels & manifold pipes on ground-level pumps
        for vx_p in (-1.95, 1.95):
            m.b.add_cyl(W(vx_p, 1.15, 0.0), W(vx_p, 1.38, 0.0), 0.06, 0.06, segs=8, color=c_dark, mat_id=MAT_STEEL)
            m.b.add_cyl(W(vx_p, 1.36, 0.0), W(vx_p, 1.42, 0.0), 0.24, 0.24, segs=10, color=(0.74, 0.16, 0.12), mat_id=MAT_DRUM)
        # Rig Tier 1 overhead industrial sodium worklamps illuminating central Flag B
        for lx_r in (-2.6, 2.6):
            m.b.add_box(W(lx_r, 2.36, 0.0), (0.45, 0.05, 0.14), (1.85, 1.35, 0.55), MAT_EMISS)
        # Glowing industrial telemetry monitors inside NW Control House & SE Comms Shack consoles
        m.b.add_box(W(-16.7, 1.34, -16.35), (0.68, 0.22, 0.14), c_dark, MAT_GUNMET)
        m.b.add_box(W(-16.7, 1.36, -16.19), (0.56, 0.15, 0.02), (0.28, 1.45, 0.65), MAT_EMISS)
        m.b.add_box(W( 16.7, 1.34,  16.35), (0.68, 0.22, 0.14), c_dark, MAT_GUNMET)
        m.b.add_box(W( 16.7, 1.36,  16.19), (0.56, 0.15, 0.02), (1.85, 1.15, 0.25), MAT_EMISS)


    # ------------------------------------------------------------------
    # 4. NW QUADRANT: CLIMBABLE CONTROL HOUSE (y=0 hollow + y=3.0 roof) + NW PUMP DECK (y=1.55)
    #    X in [-18.5, -11.5], Z in [-17.5, -11.5]
    # ------------------------------------------------------------------
    # Thin 0.28m penetrable MAT_STEEL walls with 2 doorways (East z in [-15.8,-13.4], South x in [-16.2,-13.8])
    m.box(-18.5, -11.5, 0.0, 2.80, -17.5, -17.22, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label="ctrl_w_n")
    m.box(-18.5, -18.22, 0.0, 2.80, -17.22, -11.5, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label="ctrl_w_w")
    m.box(-18.5, -16.2, 0.0, 2.80, -11.78, -11.5, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label="ctrl_w_sw")
    m.box(-13.8, -11.5, 0.0, 2.80, -11.78, -11.5, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label="ctrl_w_se")
    m.box(-11.78, -11.5, 0.0, 2.80, -17.22, -15.8, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label="ctrl_w_en")
    m.box(-11.78, -11.5, 0.0, 2.80, -13.4, -11.78, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label="ctrl_w_es")
    # Walkable Roof (y = 3.00m, cleanly flush above 2.80m walls -> zero Z-fighting!) + penetrable steel parapet (1.06m headglitch)
    m.box(-18.5, -11.5, 2.80, 3.00, -17.5, -11.5, c_conc, MAT_CONC, col_mat=COL_PROP, label="ctrl_roof")
    m.box(-18.5, -12.6, 3.00, 4.06, -11.76, -11.5, c_blue, MAT_BLUE, col_mat=COL_BLUE_CORR, label="ctrl_para_s")
    m.box(-11.76, -11.5, 3.00, 4.06, -16.4, -11.76, c_blue, MAT_BLUE, col_mat=COL_BLUE_CORR, label="ctrl_para_e")
    # Interior control console headglitch
    m.box(-17.8, -15.6, 0.0, 1.12, -16.8, -15.9, c_dark, MAT_GUNMET, col_mat=COL_STEEL, label="ctrl_console")
    # 2 Rooftop Access Routes: North Steel Ladder + West Pump-Deck Step-Up Stair!
    m.ladder(-15.0, -17.64, 0.0, 3.00, face='N', width=0.80, label="ctrl_lad_n")
    m.box(-22.2, -18.5, 0.0, 1.55, -17.0, -12.5, c_conc, MAT_CONC, col_mat=COL_PROP, label="nw_pump_deck")
    m.stair(-22.0, -19.2, -9.2, -12.5, 0.0, 1.55, steps=5, tread_col=c_steel, tread_mat=MAT_STEEL, axis='Z',
            support_to_y=0.0, label="nw_pump_stair")
    m.stair(-21.2, -18.5, -16.8, -14.8, 1.55, 3.00, steps=5, tread_col=c_steel, tread_mat=MAT_STEEL, axis='X',
            support_to_y=1.55, label="nw_ctrl_stair")

    # ------------------------------------------------------------------
    # 5. SE QUADRANT: CLIMBABLE COMMS SHACK (y=0 hollow + y=3.0 roof) + TWIN OIL SILOS (y=2.6)
    #    Point-symmetric twin of NW Control House: X in [11.5, 18.5], Z in [11.5, 17.5]
    # ------------------------------------------------------------------
    m.box(11.5, 18.5, 0.0, 2.80, 17.22, 17.5, c_rust, MAT_RUST, col_mat=COL_CORR, label="comms_w_s")
    m.box(18.22, 18.5, 0.0, 2.80, 11.5, 17.22, c_rust, MAT_RUST, col_mat=COL_CORR, label="comms_w_e")
    m.box(16.2, 18.5, 0.0, 2.80, 11.5, 11.78, c_rust, MAT_RUST, col_mat=COL_CORR, label="comms_w_ne")
    m.box(11.5, 13.8, 0.0, 2.80, 11.5, 11.78, c_rust, MAT_RUST, col_mat=COL_CORR, label="comms_w_nw")
    m.box(11.5, 11.78, 0.0, 2.80, 15.8, 17.22, c_rust, MAT_RUST, col_mat=COL_CORR, label="comms_w_ws")
    m.box(11.5, 11.78, 0.0, 2.80, 11.78, 13.4, c_rust, MAT_RUST, col_mat=COL_CORR, label="comms_w_wn")
    # Walkable Roof (y=3.00, flush above 2.80m walls) + penetrable steel parapet
    m.box(11.5, 18.5, 2.80, 3.00, 11.5, 17.5, c_conc, MAT_CONC, col_mat=COL_PROP, label="comms_roof")
    m.box(12.6, 18.5, 3.00, 4.06, 11.5, 11.76, c_rust, MAT_RUST, col_mat=COL_CORR, label="comms_para_n")
    m.box(11.5, 11.76, 3.00, 4.06, 11.76, 16.4, c_rust, MAT_RUST, col_mat=COL_CORR, label="comms_para_w")
    m.box(15.6, 17.8, 0.0, 1.12, 15.9, 16.8, c_dark, MAT_GUNMET, col_mat=COL_STEEL, label="comms_desk")
    # 2 Rooftop Access Routes: South Steel Ladder + East Silo Deck Step-Up!
    m.ladder(15.0, 17.64, 0.0, 3.00, face='S', width=0.80, label="comms_lad_s")
    m.box(18.5, 22.2, 0.0, 1.55, 12.5, 17.0, c_conc, MAT_CONC, col_mat=COL_PROP, label="se_silo_deck")
    m.stair(19.2, 22.0, 9.2, 12.5, 0.0, 1.55, steps=5, tread_col=c_steel, tread_mat=MAT_STEEL, axis='Z',
            support_to_y=0.0, label="se_silo_stair")
    m.stair(21.2, 18.5, 14.8, 16.8, 1.55, 3.00, steps=5, tread_col=c_steel, tread_mat=MAT_STEEL, axis='X',
            support_to_y=1.55, label="se_comms_stair")
    # Twin cylindrical Oil Silos beside SE deck
    if not spec_only:
        for sz_s in (18.8, 21.4):
            m.b.add_cyl(W(20.6, 0.0, sz_s), W(20.6, 5.4, sz_s), 1.15, 1.15, segs=16, color=c_tank, mat_id=MAT_DRUM)
            m.b.add_cyl(W(20.6, 5.4, sz_s), W(20.6, 5.8, sz_s), 1.15, 0.4, segs=16, color=c_tank, mat_id=MAT_DRUM)
    m.col(19.3, 21.9, 0.0, 5.4, 17.6, 22.6, COL_PROP, label="se_twin_silos")

    # ------------------------------------------------------------------
    # 6. POINT-SYMMETRIC DUAL-EXIT BAFFLED SW & NE SPAWN COMPOUNDS (0/64 LOS, 0 FullDeck->Spawn leaks!)
    # ------------------------------------------------------------------
    # SW Loading Canopy & Offset L-Baffle: opens full 3.45m West exit (x in [-23.85, -20.4]) + 3.25m East exit (z in [20.6, 23.85])!
    m.box(-20.4, -13.2, 0.0, 3.85, 13.8, 14.25, c_conc, MAT_CONC, col_mat=COL_CONC, label="sw_baffle_n")
    m.box(-13.65, -13.2, 0.0, 3.85, 13.8, 20.6, c_conc, MAT_CONC, col_mat=COL_CONC, label="sw_baffle_e")
    # Grounded steel loading canopy roof (4 steel corner columns to y=0.0 -> zero floating slab + shields Tier 3 LOS!)
    m.box(-23.2, -13.2, 3.60, 4.10, 13.8, 22.8, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="sw_canopy_roof")
    if not spec_only:
        for (px_c, pz_c) in ((-23.0, 14.0), (-23.0, 22.6), (-13.4, 22.6), (-20.2, 14.0)):
            m.b.add_box(W(px_c, 1.80, pz_c), (0.16, 1.80, 0.16), c_dark, MAT_STEEL, bevel=0.01)
    # Penetrable wood crate wall & drums inside SW pocket
    m.crate(-19.5, -17.5, 0.0, 1.18, 16.0, 16.40, label="sw_crate_wb")
    m.drum_cluster(-20.4, 15.6, label="sw_drums")
    m.box(-17.8, -16.8, 0.0, 2.25, 14.3, 15.2, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="sw_elec_cab")
    # SW Guard Booth offset cleanly to leave >3.0m East exit while blocking Comms Shack Roof -> SW spawn diagonal!
    m.box(-10.4, -9.2, 0.0, 3.30, 19.6, 22.8, c_blue, MAT_BLUE, col_mat=COL_BLUE_CORR, label="sw_guard_booth")
    # Secondary outer West baffle screening the open 3.45m West exit from West lane & Rig Tier 3!
    m.box(-23.4, -17.2, 0.0, 3.60, 9.2, 9.60, c_blue, MAT_BLUE, col_mat=COL_BLUE_CORR, label="sw_west_screen")

    # NE Gatehouse Arch & Offset L-Baffle (exact point-symmetric twin of SW!)
    m.box(13.2, 20.4, 0.0, 3.85, -14.25, -13.8, c_conc, MAT_CONC, col_mat=COL_CONC, label="ne_baffle_s")
    m.box(13.2, 13.65, 0.0, 3.85, -20.6, -13.8, c_conc, MAT_CONC, col_mat=COL_CONC, label="ne_baffle_w")
    m.box(13.2, 23.2, 3.60, 4.10, -22.8, -13.8, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="ne_gate_roof")
    if not spec_only:
        for (px_c, pz_c) in ((23.0, -14.0), (23.0, -22.6), (13.4, -22.6), (20.2, -14.0)):
            m.b.add_box(W(px_c, 1.80, pz_c), (0.16, 1.80, 0.16), c_dark, MAT_STEEL, bevel=0.01)
    m.crate(17.5, 19.5, 0.0, 1.18, -16.40, -16.0, label="ne_crate_wb")
    m.drum_cluster(20.4, -15.6, label="ne_drums")
    m.box(16.8, 17.8, 0.0, 2.25, -15.2, -14.3, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="ne_elec_cab")
    m.box(9.2, 10.4, 0.0, 3.30, -22.8, -19.6, c_rust, MAT_RUST, col_mat=COL_CORR, label="ne_guard_booth")
    m.box(17.2, 23.4, 0.0, 3.60, -9.60, -9.2, c_rust, MAT_RUST, col_mat=COL_CORR, label="ne_east_screen")

    # ------------------------------------------------------------------
    # 7. MID-LANE TACTICAL ANCHORS (Hollow Containers, Pipe Shed, Tanker, Crates, Sandbags)
    #    Point-symmetric pairs keep Domination B-race & A/C parity ~0.00s while varied props keep identity rich!
    # ------------------------------------------------------------------
    # North Hollow Blue Shipping Container (penetrable 0.26m walls + climbable via W pallet stack!)
    m.hollow_container(-1.0, -15.6, length=7.4, width=2.8, height=2.65, axis='X',
                       color=c_blue, mesh_mat=MAT_BLUE, col_mat=COL_BLUE_CORR, label="cont_n_blue")
    m.crate(-6.0, -4.7, 0.0, 1.32, -16.4, -14.8, label="cont_n_step")
    # South Hollow Olive Shipping Container (penetrable 0.26m walls + climbable via E crate stack!)
    m.hollow_container(1.0, 15.6, length=7.4, width=2.8, height=2.65, axis='X',
                       color=c_olive, mesh_mat=MAT_OLIVE, col_mat=COL_WOOD, label="cont_s_olive")
    m.crate(4.7, 6.0, 0.0, 1.32, 14.8, 16.4, label="cont_s_step")

    # West Hollow Pipe Shed (near Flag A at (-13.5, 0, 4.5))
    m.hollow_container(-17.8, -0.5, length=7.2, width=3.2, height=2.80, axis='Z',
                       color=c_rust, mesh_mat=MAT_RUST, col_mat=COL_CORR, label="west_pipe_shed")
    # Overhead refinery pipe bridge spanning West Pipe Shed -> Grounded Steel Riser Manifold beside Rig Tier 1!
    if not spec_only:
        # Steel pipe-rack support gantry midway at x=-10.8 (cleanly outside nav routes, grounded on concrete plinths)
        for pz_p in (-1.45, -0.45):
            # Horizontal overhead crude-oil pipelines from shed roof (x=-16.55) to rig west manifold (x=-5.02)
            m.b.add_cyl(W(-16.55, 3.25, pz_p), W(-5.02, 3.25, pz_p), 0.34, 0.34, segs=10, color=c_pipe, mat_id=MAT_DRUM)
            # West shed roof risers + bolted flange collars
            m.b.add_cyl(W(-16.55, 2.65, pz_p), W(-16.55, 3.55, pz_p), 0.34, 0.34, segs=10, color=c_pipe, mat_id=MAT_DRUM)
            m.b.add_cyl(W(-16.55, 2.80, pz_p), W(-16.55, 2.94, pz_p), 0.42, 0.42, segs=10, color=c_dark, mat_id=MAT_STEEL)
            # East end: grounded vertical steel drop risers into concrete manifold pad right outside Tier 1 west rail!
            m.b.add_cyl(W(-5.02, 0.0, pz_p), W(-5.02, 3.55, pz_p), 0.34, 0.34, segs=10, color=c_pipe, mat_id=MAT_DRUM)
            m.b.add_cyl(W(-5.02, 1.35, pz_p), W(-5.02, 1.49, pz_p), 0.43, 0.43, segs=10, color=c_dark, mat_id=MAT_STEEL)
            m.b.add_cyl(W(-5.02, 2.55, pz_p), W(-5.02, 2.69, pz_p), 0.43, 0.43, segs=10, color=c_dark, mat_id=MAT_STEEL)
            # Short horizontal tie-in stubs into Rig Tier 1 frame
            m.b.add_cyl(W(-5.02, 3.05, pz_p), W(-4.65, 3.05, pz_p), 0.22, 0.22, segs=8, color=c_dark, mat_id=MAT_STEEL)
        # Concrete manifold footing under west rig risers (flush at ground)
        m.b.add_box(W(-5.02, 0.14, -0.95), (0.46, 0.14, 1.05), c_conc, MAT_CONC, bevel=0.015)

    # East Fuel Tanker Truck (twin anchor on East lane near Flag C at (13.5, 0, -4.5))
    # Clean 2-box collider with full articulated industrial fuel tanker truck visuals (zero solid brick!)
    m.col(16.3, 19.3, 0.0, 2.65, -2.5, 3.8, COL_PROP, label="east_tanker_body")
    m.col(16.6, 19.0, 0.0, 1.35, -4.3, -2.5, COL_STEEL, label="east_tanker_hood")
    if not spec_only:
        c_cab = (0.70, 0.50, 0.16)
        # Heavy steel chassis frame rails + front/rear bumpers + mudflaps
        for fx_r in (17.25, 18.35):
            m.b.add_box(W(fx_r, 0.72, -0.25), (0.12, 0.14, 3.95), c_dark, MAT_STRUCT, bevel=0.01)
        m.b.add_box(W(17.8, 0.56, -4.28), (1.22, 0.18, 0.10), c_dark, MAT_STEEL, bevel=0.015)
        m.b.add_box(W(17.8, 0.58,  3.76), (1.26, 0.16, 0.10), c_dark, MAT_STEEL, bevel=0.015)
        # 3 heavy truck axles + dual tires with recessed steel wheel rims + wheel arch fenders
        for wz in (-3.45, 0.55, 2.55):
            m.b.add_cyl(W(16.75, 0.52, wz), W(18.85, 0.52, wz), 0.11, 0.11, segs=8, color=c_dark, mat_id=MAT_STEEL)
            for wx_side in (16.58, 19.02):
                m.b.add_cyl(W(wx_side - 0.18, 0.52, wz), W(wx_side + 0.18, 0.52, wz), 0.52, 0.52, segs=14, color=(0.15, 0.16, 0.17), mat_id=MAT_CLOTH)
                m.b.add_cyl(W(wx_side - 0.19, 0.52, wz), W(wx_side + 0.19, 0.52, wz), 0.26, 0.26, segs=12, color=(0.56, 0.58, 0.60), mat_id=MAT_STEEL)
        # Under-chassis side diesel saddle tanks + tool lockers
        for fx_st in (16.65, 18.95):
            m.b.add_cyl(W(fx_st, 0.62, -1.75), W(fx_st, 0.62, -0.35), 0.28, 0.28, segs=10, color=c_steel, mat_id=MAT_STEEL)
        # Brushed aluminum pressurized fuel tank cylinder + domed endcaps + bolted steel cradle saddles
        m.b.add_cyl(W(17.8, 1.72, -1.85), W(17.8, 1.72, 3.35), 1.06, 1.06, segs=18, color=c_tank, mat_id=MAT_STRUCT)
        m.b.add_cyl(W(17.8, 1.72, -2.18), W(17.8, 1.72, -1.85), 0.72, 1.06, segs=18, color=c_tank, mat_id=MAT_STRUCT)
        m.b.add_cyl(W(17.8, 1.72,  3.35), W(17.8, 1.72,  3.68), 1.06, 0.72, segs=18, color=c_tank, mat_id=MAT_STRUCT)
        for sz_cr in (-1.2, 0.75, 2.75):
            m.b.add_box(W(17.8, 1.00, sz_cr), (1.02, 0.26, 0.16), c_dark, MAT_STRUCT, bevel=0.01)
            m.b.add_cyl(W(17.8, 1.72, sz_cr - 0.05), W(17.8, 1.72, sz_cr + 0.05), 1.09, 1.09, segs=18, color=c_dark, mat_id=MAT_STEEL)
        # Tank top safety catwalk + twin dome filler hatches + rear discharge valve rack
        m.b.add_box(W(17.8, 2.80, 0.75), (0.34, 0.04, 2.35), c_dark, MAT_STEEL, bevel=0.006)
        for hz_tk in (-0.65, 0.75, 2.15):
            m.b.add_cyl(W(17.8, 2.74, hz_tk), W(17.8, 2.90, hz_tk), 0.24, 0.24, segs=10, color=c_steel, mat_id=MAT_STEEL)
        m.b.add_box(W(17.8, 1.15, 3.65), (0.86, 0.34, 0.16), c_dark, MAT_GUNMET, bevel=0.01)
        # Articulated Industrial Truck Cab & Engine Hood (painted weathered airport/refinery ochre, MAT_ARCH)
        m.b.add_box(W(17.8, 1.14, -3.55), (1.08, 0.44, 0.74), c_cab, MAT_ARCH, bevel=0.03)      # engine hood
        m.b.add_box(W(17.8, 1.14, -4.27), (0.86, 0.34, 0.04), c_dark, MAT_GUNMET, bevel=0.01)   # radiator grille
        m.b.add_box(W(17.8, 1.74, -2.62), (1.16, 0.88, 0.56), c_cab, MAT_ARCH, bevel=0.03)      # cab body
        m.b.add_box(W(17.8, 1.98, -3.19), (1.02, 0.36, 0.04), (0.12, 0.18, 0.24), MAT_GLASS)    # tinted windshield
        for sx_ex in (16.58, 19.02):
            m.b.add_cyl(W(sx_ex, 1.10, -2.18), W(sx_ex, 2.88, -2.18), 0.065, 0.065, segs=8, color=(0.68, 0.70, 0.72), mat_id=MAT_STEEL)
        # Headlights & amber roof warning beacon
        for hx_hl in (16.95, 18.65):
            m.b.add_box(W(hx_hl, 0.92, -4.29), (0.16, 0.09, 0.03), (1.85, 1.75, 1.35), MAT_EMISS)
        m.b.add_box(W(17.8, 2.70, -2.62), (0.16, 0.10, 0.16), (1.92, 1.25, 0.25), MAT_EMISS)

    # Dense symmetric tactical cover cadence (0 overlaps, median <= 2.2m, P90 <= 3.8m, 0% > 6.0m, >= 32 wallbangs, >= 35 headglitches!)
    # Thin wooden & grounded steel salvage cover partitions (wallbangable + 1.18-1.22m headglitch!)
    cover_pairs = [
        # (x, z, axis, kind) mirrored to (-x, -z)
        (-9.5, -6.5, 'Z', 'wb_wood'),
        (-9.6,  5.2, 'X', 'jersey'),
        (-10.2, 8.8, 'Z', 'sandbag'),
        (-16.5, 7.2, 'X', 'wb_wood'),
        (-7.2, -10.5, 'X', 'wb_steel'),
        (-3.4, -10.5, 'X', 'jersey'),
        (-14.2, -7.2, 'X', 'drums'),
        (-20.8, -6.5, 'X', 'wb_wood'),
        (-20.8,  3.8, 'X', 'sandbag'),
        (-7.4, -19.8, 'Z', 'wb_steel'),
        ( 2.8, -20.2, 'X', 'jersey'),
        ( 9.5, -15.6, 'Z', 'wb_wood'),
        (-11.4, 18.4, 'X', 'wb_wood'),
        (-6.2,  20.2, 'Z', 'sandbag'),
        ( 7.8,  10.8, 'X', 'wb_steel'),
        (11.8,   5.8, 'Z', 'drums'),
        ( 6.5,  -8.2, 'X', 'wb_wood'),
        (-6.8,  11.8, 'X', 'drums'),
    ]
    for idx, (cx_c, cz_c, ax, kind) in enumerate(cover_pairs):
        for sgn, tag in ((1.0, "a"), (-1.0, "b")):
            px, pz = cx_c * sgn, cz_c * sgn
            lbl = f"cov_{idx}_{tag}"
            if kind == 'jersey':
                m.jersey(px, pz, length=2.6, axis=ax, label=lbl)
            elif kind == 'sandbag':
                m.sandbag_wall(px, pz, length=2.6, axis=ax, label=lbl)
            elif kind == 'drums':
                m.drum_cluster(px, pz, label=lbl)
            elif kind == 'wb_wood':
                if ax == 'X':
                    m.crate(px - 1.25, px + 1.25, 0.0, 1.18, pz - 0.18, pz + 0.18, label=lbl)
                else:
                    m.crate(px - 0.18, px + 0.18, 0.0, 1.18, pz - 1.25, pz + 1.25, label=lbl)
            elif kind == 'wb_steel':
                if ax == 'X':
                    m.salvage_panel(px - 1.25, px + 1.25, 0.0, 1.22, pz - 0.16, pz + 0.16, color=c_steel,
                                    mesh_mat=MAT_STEEL, col_mat=COL_STEEL, label=lbl)
                else:
                    m.salvage_panel(px - 0.16, px + 0.16, 0.0, 1.22, pz - 1.25, pz + 1.25, color=c_steel,
                                    mesh_mat=MAT_STEEL, col_mat=COL_STEEL, label=lbl)

    # ------------------------------------------------------------------
    # 8. FULL 220m LIVING PERMIAN DESERT REFINERY OUTER WORLD
    #    Multi-pipe racks, 4 distillation towers, 3 LPG spheres, 6 storage tanks,
    #    8 nodding pumpjacks, desert access highway, power pylons & red-rock mesas!
    # ------------------------------------------------------------------
    def ext_sand_fn(co, n):
        nv = noise.noise(Vector((co.x * 0.025, 0.0, co.z * 0.025))) if IN_BLENDER else 0.0
        h = smoothstep(2.0, 14.0, co.y)
        return (
            0.70 * (1.0 - h) + 0.56 * h + 0.05 * nv,
            0.55 * (1.0 - h) + 0.41 * h + 0.04 * nv,
            0.39 * (1.0 - h) + 0.28 * h + 0.03 * nv,
        )

    m.add_exterior_terrain_skirt(hx + 0.2, hz + 0.2, outer_r=220.0, ridge_amp=16.0, color_fn=ext_sand_fn, mat_id=MAT_SAND)
    if not spec_only:
        # 8 nodding oil pumpjacks across the sunlit Permian desert perimeter
        for (px, pz, pyaw, psc) in (
            (-42.0, -34.0,  0.40, 1.25),
            (-48.0,  10.0,  1.30, 1.15),
            (-16.0, -44.0,  2.20, 1.30),
            ( 24.0, -46.0, -0.50, 1.20),
            ( 46.0,  22.0,  1.80, 1.15),
            (-64.0,  42.0,  0.85, 1.20),
            ( 68.0, -14.0, -1.10, 1.25),
            ( 14.0,  72.0,  2.60, 1.15),
        ):
            m.add_pumpjack(px, pz, base_y=0.0, yaw=pyaw, scale=psc, target_ext=True)
        # 6 Bermed Refinery Storage Tanks (West Tank Farm + East Tank Farm) with concrete plinths & conical roofs
        for (tx, tz, tr, th) in (
            (-38.0, -14.0, 4.4,  9.5), (-38.0, -25.0, 4.4,  9.5), (-52.0,  -4.0, 5.2, 10.5),
            ( 42.0, -28.0, 5.0, 10.5), ( 56.0, -28.0, 5.0, 10.5), ( 48.0, -44.0, 4.6,  9.5),
        ):
            m.ext.add_cyl(W(tx, -2.0, tz), W(tx, 0.55, tz), tr + 0.65, tr + 0.50, segs=14, color=(0.44, 0.42, 0.38), mat_id=MAT_CONC)
            m.ext.add_cyl(W(tx, 0.0, tz), W(tx, th, tz), tr, tr, segs=14, color=(0.74, 0.71, 0.65), mat_id=MAT_STRUCT)
            m.ext.add_cyl(W(tx, th, tz), W(tx, th + 1.1, tz), tr, tr * 0.25, segs=14, color=(0.64, 0.61, 0.56), mat_id=MAT_STRUCT)
        # 4 Multi-Tier Petrochemical Distillation / Cracking Towers with catwalks & red aviation beacons!
        m.add_ext_refinery_tower(-54.0, -20.0, height=28.0, radius=3.2, body_col=(0.50, 0.35, 0.24))
        m.add_ext_refinery_tower(-46.0, -28.0, height=22.0, radius=2.3, body_col=(0.62, 0.60, 0.56))
        m.add_ext_refinery_tower( 48.0,  -8.0, height=25.0, radius=2.6, body_col=(0.56, 0.54, 0.50))
        m.add_ext_refinery_tower(-34.0, -56.0, height=26.0, radius=2.8, body_col=(0.54, 0.36, 0.24))
        # 3 Iconic White Spherical Pressurized LPG Horton Spheres on braced steel legs!
        m.add_ext_lpg_sphere( 54.0,  46.0, radius=4.8)
        m.add_ext_lpg_sphere( 68.0,  46.0, radius=4.8)
        m.add_ext_lpg_sphere( 61.0,  60.0, radius=4.5)
        # Elevated Industrial Multi-Pipe Rack extending North (z=-24..-72) & West (x=-24..-58) on concrete H-bents
        # Grounded at EVERY endpoint with 90-degree vertical drop risers into concrete manifold vaults!
        for pz_pr in (-30.0, -42.0, -54.0, -66.0):
            m.ext.add_box(W(-2.5, 2.2, pz_pr), (0.35, 2.5, 0.35), (0.48, 0.46, 0.42), MAT_CONC)
            m.ext.add_box(W( 2.5, 2.2, pz_pr), (0.35, 2.5, 0.35), (0.48, 0.46, 0.42), MAT_CONC)
            m.ext.add_box(W( 0.0, 4.4, pz_pr), (2.9, 0.28, 0.35), (0.48, 0.46, 0.42), MAT_CONC)
        for px_p in (-1.6, 0.0, 1.6):
            m.ext.add_cyl(W(px_p, 4.85, -24.5), W(px_p, 4.85, -72.0), 0.36, 0.36, segs=8, color=(0.56, 0.36, 0.24), mat_id=MAT_RUST)
            m.ext.add_cyl(W(px_p, -1.0, -24.5), W(px_p, 5.15, -24.5), 0.36, 0.36, segs=8, color=(0.56, 0.36, 0.24), mat_id=MAT_RUST)
            m.ext.add_cyl(W(px_p, -1.0, -72.0), W(px_p, 5.15, -72.0), 0.36, 0.36, segs=8, color=(0.56, 0.36, 0.24), mat_id=MAT_RUST)
        m.ext.add_box(W(0.0, 0.65, -24.5), (2.4, 0.85, 0.85), (0.46, 0.44, 0.40), MAT_CONC)
        m.ext.add_box(W(0.0, 0.65, -72.0), (2.4, 0.85, 0.85), (0.46, 0.44, 0.40), MAT_CONC)
        for px_pr in (-30.0, -42.0, -54.0):
            m.ext.add_box(W(px_pr, 2.2, -3.5), (0.35, 2.5, 0.35), (0.48, 0.46, 0.42), MAT_CONC)
            m.ext.add_box(W(px_pr, 2.2,  1.5), (0.35, 2.5, 0.35), (0.48, 0.46, 0.42), MAT_CONC)
            m.ext.add_box(W(px_pr, 4.4, -1.0), (0.35, 0.28, 2.9), (0.48, 0.46, 0.42), MAT_CONC)
        for pz_p in (-2.4, -1.0, 0.4):
            m.ext.add_cyl(W(-24.5, 4.85, pz_p), W(-58.0, 4.85, pz_p), 0.36, 0.36, segs=8, color=(0.64, 0.62, 0.58), mat_id=MAT_STRUCT)
            m.ext.add_cyl(W(-24.5, -1.0, pz_p), W(-24.5, 5.15, pz_p), 0.36, 0.36, segs=8, color=(0.64, 0.62, 0.58), mat_id=MAT_STRUCT)
            m.ext.add_cyl(W(-58.0, -1.0, pz_p), W(-58.0, 5.15, pz_p), 0.36, 0.36, segs=8, color=(0.64, 0.62, 0.58), mat_id=MAT_STRUCT)
        m.ext.add_box(W(-24.5, 0.65, -1.0), (0.85, 0.85, 2.2), (0.46, 0.44, 0.40), MAT_CONC)
        m.ext.add_box(W(-58.0, 0.65, -1.0), (0.85, 0.85, 2.2), (0.46, 0.44, 0.40), MAT_CONC)
        # 2 Tall Refinery Gas Flare Towers burning bright amber-orange against the desert sky!
        for (fx_s, fz_s, fh_s) in ((-8.0, -52.0, 29.0), (34.0, -68.0, 26.0)):
            m.ext.add_cyl(W(fx_s, -2.0, fz_s), W(fx_s, 0.90, fz_s), 1.85, 1.50, segs=10, color=(0.42, 0.40, 0.37), mat_id=MAT_CONC)
            m.ext.add_cyl(W(fx_s, 0.0, fz_s), W(fx_s, fh_s, fz_s), 0.90, 0.34, segs=10, color=(0.30, 0.31, 0.33), mat_id=MAT_STEEL)
            m.ext.add_cyl(W(fx_s, fh_s, fz_s), W(fx_s, fh_s + 3.6, fz_s), 0.88, 0.14, segs=8, color=(1.9, 0.88, 0.22), mat_id=MAT_EMISS)
        # Dusty Asphalt Refinery Access Highway (South outer vista z=46m) + Parked Fuel Tankers + Floodlight Towers!
        m.add_ext_taxiway(-150.0, 46.0, 150.0, 46.0, width=10.5)
        m.add_ext_ground_vehicle(-22.0, 42.0, yaw=1.55, kind='tanker', target_ext=True)
        m.add_ext_ground_vehicle( 26.0, 48.0, yaw=-1.52, kind='tanker', target_ext=True)
        for (lx_o, lz_o) in ((-30.0, 32.0), (32.0, -34.0), (-32.0, -38.0), (36.0, 34.0)):
            m.add_ext_floodlight_tower(lx_o, lz_o, height=20.0)
        # 4 High-Voltage Desert Steel Transmission Pylons marching across the North/East horizon
        for (tx_p, tz_p) in ((-72.0, -84.0), (-16.0, -92.0), (42.0, -96.0), (96.0, -88.0)):
            m.add_ext_power_pylon(tx_p, tz_p, height=24.0, yaw=0.15)
        # 7 Sculpted Stratified Southwest Red-Rock Desert Mesas & Buttes ringing the far horizon!
        for (mx, mz, mrx, mrz, mh, mcol) in (
            (-115.0, -110.0, 34.0, 26.0, 32.0, (0.58, 0.38, 0.25)),
            ( -18.0, -142.0, 42.0, 28.0, 36.0, (0.62, 0.42, 0.28)),
            (  98.0, -124.0, 38.0, 26.0, 34.0, (0.56, 0.37, 0.24)),
            ( 138.0,  -12.0, 32.0, 28.0, 29.0, (0.60, 0.40, 0.27)),
            ( 116.0,  112.0, 36.0, 26.0, 31.0, (0.57, 0.38, 0.25)),
            ( -92.0,  122.0, 40.0, 30.0, 33.0, (0.61, 0.41, 0.27)),
            (-144.0,   14.0, 34.0, 26.0, 30.0, (0.58, 0.39, 0.26)),
        ):
            m.add_ext_rock_mesa(mx, mz, rx=mrx, rz=mrz, height=mh, col_rock=mcol)


    # ------------------------------------------------------------------
    # 9. SPAWNS, DOMINATION FLAGS, POWER POSITIONS & 44-NODE NAVGRAPH
    # ------------------------------------------------------------------
    # 8 SW Spawns safely inside baffled SW Loading Compound (X in [-22.4,-15.0], Z in [15.5,22.4])
    spawns_sw = [
        [-22.2, 0.0, 22.4], [-19.2, 0.0, 22.4], [-16.2, 0.0, 22.4],
        [-22.2, 0.0, 19.7], [-19.2, 0.0, 19.7], [-16.2, 0.0, 19.7],
        [-22.2, 0.0, 16.8], [-15.2, 0.0, 16.8],
    ]
    # 8 NE Spawns exact point-symmetric mirror inside NE Gatehouse Compound
    spawns_ne = [[-p[0], p[1], -p[2]] for p in spawns_sw]

    # Point-symmetric Domination Flags -> 0.00s B-flag race parity & 0.00s home flag parity!
    dom_flags = [
        [-13.5, 0.0,  4.5],  # A: West Pipeline Yard
        [  0.0, 0.0,  0.0],  # B: Under Central Cracking Rig
        [ 13.5, 0.0, -4.5],  # C: East Tank Farm
    ]

    # Power positions audited for 0 LOS into spawns
    power_positions = [
        [  0.4, 5.65,  0.2],  # Rig Top Overlook Deck
        [ -3.2, 4.15, -2.0],  # Rig Tier 2 NW Switchback
        [-14.5, 3.00, -14.5], # NW Control House Roof
        [ 14.5, 3.00,  14.5], # SE Comms Shack Roof
    ]

    # Initial match spawn framing the 4-tier Central Cracking Rig cleanly (> 18m unobstructed view!)
    start_spawn = [-12.0, 0.0, 6.5, 0.92]  # facing NE toward the central cracking rig

    # 48-node strongly-connected multi-tier navgraph (0 dead ends, 0 waist/chest/head clips, deg in [2..5])
    waypoints = [
        [-18.0, 0.0, 20.5], [-21.5, 0.0, 12.2], [-12.0, 0.0, 21.2], [-14.2, 0.0, 5.5],
        [-18.5, 0.0, 1.3], [-14.2, 0.0, -5.5], [-20.6, 0.0, -8.2], [-15.0, 0.0, -14.5],
        [-15.0, 0.0, -18.8], [-8.2, 0.0, -15.5], [-1.0, 0.0, -15.6], [6.5, 0.0, -15.5],
        [12.0, 0.0, -21.2], [18.0, 0.0, -20.5], [21.5, 0.0, -12.2], [14.2, 0.0, -5.5],
        [18.5, 0.0, 6.5], [14.2, 0.0, 5.5], [20.6, 0.0, 8.2], [15.0, 0.0, 14.5],
        [15.0, 0.0, 18.8], [8.2, 0.0, 15.5], [1.0, 0.0, 15.6], [-6.5, 0.0, 15.5],
        [0.0, 0.0, 0.0], [0.0, 0.0, 11.2], [11.2, 0.0, -2.0], [-6.0, 0.0, 3.85],
        [0.0, 0.0, -7.8], [-7.0, 0.0, 6.2], [7.0, 0.0, -6.2], [-7.8, 0.0, -7.8],
        [7.8, 0.0, 7.8], [0.0, 2.65, 3.4], [3.2, 2.65, -2.0], [-3.6, 2.65, 3.85],
        [3.2, 2.65, 1.2], [-3.2, 4.15, -2.0], [0.4, 5.65, 0.4], [2.4, 5.65, 1.2],
        [-21.5, 1.55, -13.5], [-15.0, 3.0, -14.5], [21.5, 1.55, 13.5], [15.0, 3.0, 14.5],
        [-21.8, 0.0, 17.5], [21.8, 0.0, -17.5], [-21.5, 0.0, 5.2], [21.5, 0.0, -5.2],
    ]

    nav_edges = [
        [0, 2], [0, 44], [1, 22], [1, 44], [2, 23], [3, 4], [3, 5], [3, 29],
        [3, 31], [3, 46], [4, 7], [5, 6], [5, 27], [6, 40], [7, 9], [8, 10],
        [8, 41], [9, 30], [10, 11], [10, 14], [11, 12], [11, 24], [11, 28], [12, 13],
        [13, 45], [14, 45], [15, 17], [15, 26], [15, 30], [15, 32], [15, 47], [16, 17],
        [16, 18], [17, 18], [17, 26], [18, 42], [19, 21], [19, 25], [20, 22], [20, 43],
        [21, 25], [22, 23], [23, 25], [24, 27], [25, 29], [25, 33], [26, 32], [26, 34],
        [27, 29], [27, 31], [27, 35], [28, 30], [28, 31], [29, 46], [30, 47], [33, 34],
        [33, 35], [33, 36], [34, 35], [34, 36], [35, 37], [36, 39], [37, 38], [38, 39],
        [40, 41], [42, 43],
    ]

    spec = {
        "name": "oilyard",
        "bounds": [-hx, hx, -hz, hz],
        "arena_hx": hx,
        "arena_hz": hz,
        "floor_y": 0.0,
        "uav_sonar_range": 30.0,
        "radar_range": 26.0,
        "meshes": {
            "props": "/assets/meshes/oilyard_props.snapmesh",
            "exterior": "/assets/meshes/oilyard_exterior.snapmesh",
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

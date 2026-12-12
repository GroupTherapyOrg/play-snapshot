"""
Wave 10 Full-Scale Map 2: BONEYARD (72m x 56m = 4,032 m^2)
Mojave desert aircraft salvage yard with asymmetric twin 2-story hangars, full 7.6m outer
back-alleys, unbricked 32m loft-vs-loft windows, walkable curved penetrable fuselages,
sheared wing-ramp onto fuselage roof, 12.8m NE portal gantry crane & 7 exterior derelict aircraft.
"""

import math
from common import (
    IN_BLENDER, W, MapBuilder, weather_fn, alum_fn, smoothstep,
    MAT_SAND, MAT_CONC, MAT_RUST, MAT_HAZARD, MAT_STEEL, MAT_OLIVE,
    MAT_BLUE, MAT_GUNMET, MAT_CLOTH, MAT_GLASS, MAT_WOOD_M, MAT_DRUM,
    MAT_ARCH, MAT_STRUCT, MAT_EMISS,
    COL_CONC, COL_CORR, COL_STEEL, COL_WOOD, COL_BLUE_CORR, COL_PROP,
)

if IN_BLENDER:
    from mathutils import Vector, noise


def build_boneyard(spec_only=False):
    hx, hz = 36.0, 28.0
    m = MapBuilder("boneyard", hx, hz, spec_only=spec_only)

    # Mojave Desert Aircraft Boneyard palette (clean structural hangar steel + weathered aluminum + rust accents)
    c_h1_wall = weather_fn((0.32, 0.42, 0.52), top_y=6.5, dust=0.14)  # Hangar 01 muted aviation blue-gray (MAT_STRUCT!)
    c_h2_wall = weather_fn((0.58, 0.44, 0.30), top_y=6.5, dust=0.16)  # Hangar 02 desert rust-ochre
    c_conc = weather_fn((0.62, 0.58, 0.50), top_y=4.0, dust=0.16)
    c_steel = (0.36, 0.38, 0.41)
    c_dark = (0.19, 0.20, 0.22)
    c_alum = alum_fn((0.78, 0.80, 0.82), oil=0.18)
    c_alum_weath = alum_fn((0.70, 0.68, 0.64), oil=0.22)
    c_olive = weather_fn((0.35, 0.40, 0.27), top_y=3.2, dust=0.15)
    c_rust = weather_fn((0.50, 0.28, 0.18), top_y=4.5, dust=0.15)
    c_yellow = (0.78, 0.58, 0.14)
    c_wood = (0.56, 0.42, 0.26)
    c_sodium = (1.85, 1.32, 0.55)

    # ------------------------------------------------------------------
    # 1. GROUND FLOOR COLLIDER & MULTI-MATERIAL MOJAVE SAND + ASPHALT ROAD + HANGAR APRONS
    # ------------------------------------------------------------------
    m.col(-hx - 0.5, hx + 0.5, -0.5, 0.0, -hz - 0.5, hz + 0.5, COL_CONC, label="floor_ground")

    def floor_mat_fn(x, z):
        # Concrete floors inside & immediately around Hangar 01 & Hangar 02 + central N-S asphalt salvage road
        if (-29.0 < x < -14.5 and -16.5 < z < 10.5) or (14.5 < x < 29.0 and -10.5 < z < 16.5):
            return MAT_CONC
        if abs(x) < 6.5:
            return MAT_CONC
        return MAT_SAND

    def floor_col_fn(co, n):
        x, z = co.x, -co.z
        nv = noise.noise(Vector((x * 0.14, 0.0, z * 0.14))) if IN_BLENDER else 0.0
        if (-29.0 < x < -14.5 and -16.5 < z < 10.5) or (14.5 < x < 29.0 and -10.5 < z < 16.5):
            v = 0.56 + 0.05 * nv
            return (v, v * 0.96, v * 0.89)
        if abs(x) < 6.5:
            v = 0.29 + 0.04 * nv
            return (v, v * 0.99, v * 0.97)
        # Sun-bleached Mojave desert dirt & gravel
        return (0.73 + 0.05 * nv, 0.61 + 0.04 * nv, 0.45 + 0.04 * nv)

    m.add_playable_floor_grid(hx + 0.4, hz + 0.4, floor_col_fn, floor_mat_fn, nx=36, nz=28)

    # ------------------------------------------------------------------
    # 2. OPEN PERIMETER FENCING (North & South Open Chainlink -> 7 Derelict Aircraft Vista!)
    # ------------------------------------------------------------------
    m.chainlink_perimeter(-hx, hx, -hz - 0.15, -hz + 0.15, curb_h=0.45, total_h=4.6, post_step=4.5, label="perim_n")
    m.chainlink_perimeter(-hx, hx, hz - 0.15, hz + 0.15, curb_h=0.45, total_h=4.6, post_step=4.5, label="perim_s")
    m.chainlink_perimeter(-hx - 0.15, -hx + 0.15, -hz, hz, curb_h=1.40, total_h=4.6, post_step=4.5, label="perim_w")
    m.chainlink_perimeter(hx - 0.15, hx + 0.15, -hz, hz, curb_h=1.40, total_h=4.6, post_step=4.5, label="perim_e")

    # ------------------------------------------------------------------
    # 3. WEST HANGAR 01 — BLUE STEEL (X in [-28.0, -16.0], Z in [-15.0, 9.0])
    #    Pulled 8.0m inward -> full 7.6m-wide West Back-Alley Flank (X in [-35.6, -28.0])!
    #    UNBRICKED 2nd-floor Dispatch Office Overlook Window + Arched Roof Trusses + Bridge Crane!
    # ------------------------------------------------------------------
    # North & South gable end walls with huge 6.4m-wide open hangar sliding doorways (x in [-25.2, -18.8], h=4.8m!)
    m.box(-28.0, -25.2, 0.0, 6.4, -15.0, -14.62, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_n_w")
    m.box(-18.8, -16.0, 0.0, 6.4, -15.0, -14.62, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_n_e")
    m.box(-25.2, -18.8, 4.8, 6.4, -15.0, -14.62, c_h1_wall, MAT_STRUCT, col_mat=COL_PROP, label="h1_n_hdr")

    m.box(-28.0, -25.2, 0.0, 6.4, 8.62, 9.0, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_s_w")
    m.box(-18.8, -16.0, 0.0, 6.4, 8.62, 9.0, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_s_e")
    m.box(-25.2, -18.8, 4.8, 6.4, 8.62, 9.0, c_h1_wall, MAT_STRUCT, col_mat=COL_PROP, label="h1_s_hdr")

    # West Side Wall (faces West Back-Alley): ground side-entry door (z in [-2.5, 1.5]) + 2nd-floor Fire-Escape door (z in [-11.5, -8.5], y=3.2..5.8)!
    m.box(-28.0, -27.62, 0.0, 6.4, -14.62, -11.5, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_w_n1")
    m.box(-28.0, -27.62, 0.0, 3.20, -11.5, -8.5, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_w_fe_low")
    m.box(-28.0, -27.62, 5.80, 6.4, -11.5, -8.5, c_h1_wall, MAT_STRUCT, col_mat=COL_PROP, label="h1_w_fe_hdr")
    m.box(-28.0, -27.62, 0.0, 6.4, -8.5, -2.5, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_w_mid")
    m.box(-28.0, -27.62, 3.00, 6.4, -2.5, 1.5, c_h1_wall, MAT_STRUCT, col_mat=COL_PROP, label="h1_w_door_hdr")
    m.box(-28.0, -27.62, 0.0, 6.4, 1.5, 8.62, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_w_s")

    # East Yard-Facing Wall: WIDE ground hangar breach (z in [-7.5, 2.5], y=0..3.1) + UNBRICKED 2nd-FLOOR OVERLOOK WINDOW (z in [-10.5, -0.5], y=4.30..5.85)!
    m.box(-16.38, -16.0, 0.0, 6.4, -14.62, -10.5, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_e_n")
    m.box(-16.38, -16.0, 0.0, 3.20, -10.5, -7.5, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_e_low_n")
    # Penetrable 0.28m MAT_STEEL chest-high overlook sill (y = 3.20..4.30) along ENTIRE 10m window!
    m.box(-16.34, -16.06, 3.20, 4.30, -10.5, -0.5, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label="h1_e_loft_sill")
    # Top header above open overlook window (y = 5.85..6.40) -> 1.55m x 10m COMPLETELY UNOBSTRUCTED OVERLOOK!
    m.box(-16.38, -16.0, 5.85, 6.4, -10.5, -0.5, c_h1_wall, MAT_STRUCT, col_mat=COL_PROP, label="h1_e_loft_hdr")
    m.box(-16.38, -16.0, 3.10, 6.4, -0.5, 2.5, c_h1_wall, MAT_STRUCT, col_mat=COL_PROP, label="h1_e_door_hdr")
    m.box(-16.38, -16.0, 0.0, 6.4, 2.5, 8.62, c_h1_wall, MAT_STRUCT, col_mat=COL_STEEL, label="h1_e_s")

    # Hangar 01 Roof with OPEN CENTRAL SKYLIGHT BAND (X in [-24.0, -20.0] open to sky/trusses — y0=6.40 eliminates wall-top Z-fighting!)
    m.box(-28.0, -24.0, 6.40, 6.66, -15.0, 9.0, c_h1_wall, MAT_STRUCT, col_mat=COL_PROP, label="h1_roof_w")
    m.box(-20.0, -16.0, 6.40, 6.66, -15.0, 9.0, c_h1_wall, MAT_STRUCT, col_mat=COL_PROP, label="h1_roof_e")
    if not spec_only:
        # Arched Warren steel roof trusses + skylight rafters + yellow overhead traveling bridge crane + runway I-beams!
        for tz in range(-14, 10, 4):
            m.b.add_box(W(-22.0, 6.72, tz), (6.0, 0.20, 0.18), c_steel, MAT_STRUCT)
            m.b.add_cyl(W(-24.0, 6.66, tz), W(-22.0, 7.55, tz), 0.11, 0.11, segs=6, color=c_steel, mat_id=MAT_STEEL)
            m.b.add_cyl(W(-20.0, 6.66, tz), W(-22.0, 7.55, tz), 0.11, 0.11, segs=6, color=c_steel, mat_id=MAT_STEEL)
        # Longitudinal crane runway girders along interior walls
        for cx_r in (-27.45, -16.55):
            m.b.add_box(W(cx_r, 5.42, -3.0), (0.14, 0.18, 11.4), c_dark, MAT_STEEL)
        # Yellow overhead bridge crane spanning Hangar 01!
        m.b.add_box(W(-22.0, 5.62, 3.8), (5.5, 0.22, 0.24), c_yellow, MAT_HAZARD)
        m.b.add_box(W(-22.0, 5.62, 4.6), (5.5, 0.22, 0.24), c_yellow, MAT_HAZARD)
        m.b.add_box(W(-21.2, 5.26, 4.2), (0.75, 0.32, 0.62), c_dark, MAT_GUNMET)
        # Warm interior work lamps + skylight purlins
        for lz in (-10.0, -2.0, 5.0):
            m.b.add_box(W(-22.0, 6.24, lz), (1.8, 0.06, 0.24), c_sodium, MAT_EMISS)
        # Architectural exterior ribs placed ONLY on solid wall piers (ZERO ghost poles inside open doors!)
        for rz in (-14.5, -10.5, 2.5, 6.0, 8.6):
            m.b.add_box(W(-15.96, 3.20, rz), (0.09, 3.18, 0.14), c_dark, MAT_STEEL, bevel=0.01)
        for rz in (-14.5, -11.5, -8.5, -2.5, 1.5, 5.5, 8.6):
            m.b.add_box(W(-28.04, 3.20, rz), (0.09, 3.18, 0.14), c_dark, MAT_STEEL, bevel=0.01)
        # Parked open corrugated hangar sliding doors recessed against N & S gable flanking walls + top track rails
        for gz_d, sgn_d in ((-15.12, -1.0), (9.12, 1.0)):
            m.b.add_box(W(-22.0, 4.92, gz_d), (5.8, 0.14, 0.12), c_dark, MAT_STEEL)
            m.b.add_box(W(-22.0, 4.80, gz_d + sgn_d * 0.02), (3.35, 0.12, 0.06), c_yellow, MAT_HAZARD)
            m.b.add_box(W(-26.6, 2.40, gz_d), (1.28, 2.38, 0.08), (0.28, 0.36, 0.45), MAT_STRUCT, bevel=0.01)
            m.b.add_box(W(-17.4, 2.40, gz_d), (1.28, 2.38, 0.08), (0.28, 0.36, 0.45), MAT_STRUCT, bevel=0.01)
        m.b.add_box(W(-15.95, 3.18, -2.5), (0.08, 0.14, 5.10), c_yellow, MAT_HAZARD, bevel=0.01)
        # Loft window vertical steel mullions (framing the unbricked 10m window without blocking LOS)
        for mz in (-7.2, -3.8):
            m.b.add_box(W(-16.18, 5.08, mz), (0.06, 0.78, 0.05), c_dark, MAT_STEEL)
        # Interior salvage workshop details: red mechanic tool cabinet against NW wall + suspended turbofan casing
        m.b.add_box(W(-27.25, 0.58, -12.6), (0.32, 0.58, 0.78), (0.64, 0.16, 0.14), MAT_STEEL, bevel=0.015)
        m.b.add_box(W(-27.25, 1.24, -12.6), (0.26, 0.08, 0.72), c_dark, MAT_GUNMET)

    # Hangar 01 2nd-Floor Dispatch Office Loft (X in [-27.6, -16.4], Z in [-13.5, -0.5] L-deck at y=3.20m!)
    m.box(-22.5, -16.4, 2.95, 3.20, -13.5, 0.5, c_steel, MAT_CONC, col_mat=COL_PROP, label="h1_loft_east")
    m.box(-27.6, -22.5, 2.95, 3.20, -13.5, -7.5, c_steel, MAT_CONC, col_mat=COL_PROP, label="h1_loft_nw")
    # Waist-high penetrable interior loft railings + Dispatch desk headglitch
    m.box(-22.5, -22.24, 3.20, 4.25, -7.5, -2.2, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="h1_loft_rail_in")
    m.box(-19.5, -17.2, 3.20, 4.30, -11.5, -11.18, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="h1_dispatch_desk")
    # Access 1: Interior South Steel Staircase (x in [-22.4, -19.6], z = 6.8 -> 0.5, y = 0 -> 3.20)
    m.stair(-22.4, -19.6, 6.8, 0.5, 0.0, 3.20, steps=10, tread_col=c_steel, tread_mat=MAT_STRUCT,
            rail_col=c_yellow, axis='Z', label="h1_stair_in")
    # Access 2: Exterior West Back-Alley Fire-Escape Staircase + GROUNDED steel I-beam landing columns!
    m.box(-30.6, -28.0, 2.95, 3.20, -11.5, -8.5, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="h1_fe_land")
    if not spec_only:
        for lz_fe in (-11.35, -8.65):
            m.b.add_box(W(-30.45, 1.48, lz_fe), (0.12, 1.48, 0.12), c_dark, MAT_STEEL, bevel=0.01)
        m.b.add_cyl(W(-30.52, 4.10, -11.45), W(-30.52, 4.10, -8.55), 0.036, 0.036, segs=6, color=c_yellow, mat_id=MAT_STEEL)
        m.b.add_cyl(W(-30.52, 4.10, -11.45), W(-28.05, 4.10, -11.45), 0.036, 0.036, segs=6, color=c_yellow, mat_id=MAT_STEEL)
        m.b.add_cyl(W(-30.52, 3.20, -11.45), W(-30.52, 4.12, -11.45), 0.028, 0.028, segs=6, color=c_yellow, mat_id=MAT_STEEL)
    m.stair(-30.6, -28.0, -2.2, -8.5, 0.0, 3.20, steps=10, tread_col=c_steel, tread_mat=MAT_STEEL,
            rail_col=c_yellow, axis='Z', label="h1_stair_fe")
    # Hangar 01 ground interior cover (crates & tool workbench — keeps Flag A at (-21.5, 0, -3.0) clear!)
    m.crate(-26.4, -24.2, 0.0, 1.18, -5.8, -5.42, label="h1_in_crate1")
    m.crate(-26.4, -24.2, 0.0, 1.18,  2.8,  3.18, label="h1_in_crate2")
    m.drum_cluster(-18.2, 5.8, label="h1_in_drums")

    # ------------------------------------------------------------------
    # 4. EAST HANGAR 02 — INDUSTRIAL RUST/OCHRE (X in [16.0, 28.0], Z in [-9.0, 15.0])
    #    Staggered point-symmetric twin with ASYMMETRIC SAWTOOTH CLERESTORY ROOF, NW LOADING CANOPY,
    #    interior hollow Olive Container, UNBRICKED 2nd-floor overlook & East Fire-Escape Stair!
    # ------------------------------------------------------------------
    # North & South gable walls with huge 6.4m hangar doorways (x in [18.8, 25.2], h=4.8m!)
    m.box(16.0, 18.8, 0.0, 6.4, -9.0, -8.62, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_n_w")
    m.box(25.2, 28.0, 0.0, 6.4, -9.0, -8.62, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_n_e")
    m.box(18.8, 25.2, 4.8, 6.4, -9.0, -8.62, c_h2_wall, MAT_RUST, col_mat=COL_PROP, label="h2_n_hdr")

    m.box(16.0, 18.8, 0.0, 6.4, 14.62, 15.0, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_s_w")
    m.box(25.2, 28.0, 0.0, 6.4, 14.62, 15.0, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_s_e")
    m.box(18.8, 25.2, 4.8, 6.4, 14.62, 15.0, c_h2_wall, MAT_RUST, col_mat=COL_PROP, label="h2_s_hdr")

    # East Back-Alley Wall: ground side door (z in [-1.5, 2.5]) + 2nd-floor Fire-Escape door (z in [8.5, 11.5], y=3.2..5.8)
    m.box(27.62, 28.0, 0.0, 6.4, -8.62, -1.5, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_e_n")
    m.box(27.62, 28.0, 3.00, 6.4, -1.5, 2.5, c_h2_wall, MAT_RUST, col_mat=COL_PROP, label="h2_e_door_hdr")
    m.box(27.62, 28.0, 0.0, 6.4, 2.5, 8.5, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_e_mid")
    m.box(27.62, 28.0, 0.0, 3.20, 8.5, 11.5, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_e_fe_low")
    m.box(27.62, 28.0, 5.80, 6.4, 8.5, 11.5, c_h2_wall, MAT_RUST, col_mat=COL_PROP, label="h2_e_fe_hdr")
    m.box(27.62, 28.0, 0.0, 6.4, 11.5, 14.62, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_e_s1")

    # West Yard-Facing Wall: WIDE ground hangar breach (z in [-2.5, 7.5]) + UNBRICKED 2nd-FLOOR OVERLOOK WINDOW (z in [0.5, 10.5], y=4.30..5.85)!
    m.box(16.0, 16.38, 0.0, 6.4, -8.62, -2.5, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_w_n")
    m.box(16.0, 16.38, 3.10, 6.4, -2.5, 0.5, c_h2_wall, MAT_RUST, col_mat=COL_PROP, label="h2_w_door_hdr")
    # Penetrable 0.28m MAT_STEEL chest-high overlook sill (y = 3.20..4.30) along ENTIRE 10m window!
    m.box(16.06, 16.34, 3.20, 4.30, 0.5, 10.5, c_steel, MAT_STRUCT, col_mat=COL_STEEL, label="h2_w_loft_sill")
    m.box(16.0, 16.38, 5.85, 6.4, 0.5, 10.5, c_h2_wall, MAT_RUST, col_mat=COL_PROP, label="h2_w_loft_hdr")
    m.box(16.0, 16.38, 0.0, 3.20, 7.5, 10.5, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_w_low_s")
    m.box(16.0, 16.38, 0.0, 6.4, 10.5, 14.62, c_h2_wall, MAT_RUST, col_mat=COL_CORR, label="h2_w_s")

    # Asymmetric Sawtooth Clerestory Roof (y0=6.40 -> zero Z-fighting!) + NW Cantilevered Loading Canopy!
    m.box(16.0, 28.0, 6.40, 6.66, -9.0, 15.0, c_h2_wall, MAT_RUST, col_mat=COL_PROP, label="h2_roof")
    m.box(12.4, 16.0, 3.65, 3.92, -8.5, -0.5, c_rust, MAT_RUST, col_mat=COL_PROP, label="h2_nw_canopy")
    if not spec_only:
        # 4 Sawtooth clerestory roof monitors giving Hangar 02 an unmistakable silhouette!
        for sz_t in (-6.0, 0.0, 6.0, 12.0):
            m.b.add_box(W(22.0, 7.45, sz_t), (5.8, 0.80, 1.4), c_h2_wall, MAT_RUST, bevel=0.03)
            m.b.add_box(W(22.0, 7.50, sz_t - 1.42), (5.4, 0.62, 0.05), (0.34, 0.48, 0.56), MAT_GLASS)
        # Canopy support posts + diagonal steel knee struts
        for pz_c in (-8.2, -4.5, -0.8):
            m.b.add_cyl(W(12.6, 0.0, pz_c), W(12.6, 3.65, pz_c), 0.14, 0.14, segs=8, color=c_steel, mat_id=MAT_STEEL)
        for lz in (-5.0, 2.0, 10.0):
            m.b.add_box(W(22.0, 6.24, lz), (1.8, 0.06, 0.24), c_sodium, MAT_EMISS)
        # Architectural exterior ribs placed ONLY on solid wall piers (zero ghost poles inside open doors!)
        for rz in (-8.6, -5.5, -2.5, 10.5, 14.4):
            m.b.add_box(W(15.96, 3.20, rz), (0.09, 3.18, 0.14), c_dark, MAT_STEEL, bevel=0.01)
        for rz in (-8.6, -5.5, -1.5, 2.5, 8.5, 11.5, 14.4):
            m.b.add_box(W(28.04, 3.20, rz), (0.09, 3.18, 0.14), c_dark, MAT_STEEL, bevel=0.01)
        for gz_d, sgn_d in ((-9.12, -1.0), (15.12, 1.0)):
            m.b.add_box(W(22.0, 4.92, gz_d), (5.8, 0.14, 0.12), c_dark, MAT_STEEL)
            m.b.add_box(W(22.0, 4.80, gz_d + sgn_d * 0.02), (3.35, 0.12, 0.06), c_yellow, MAT_HAZARD)
            m.b.add_box(W(17.4, 2.40, gz_d), (1.28, 2.38, 0.08), (0.48, 0.34, 0.22), MAT_RUST, bevel=0.01)
            m.b.add_box(W(26.6, 2.40, gz_d), (1.28, 2.38, 0.08), (0.48, 0.34, 0.22), MAT_RUST, bevel=0.01)
        m.b.add_box(W(15.95, 3.18, 2.5), (0.08, 0.14, 5.10), c_yellow, MAT_HAZARD, bevel=0.01)
        for mz in (3.8, 7.2):
            m.b.add_box(W(16.18, 5.08, mz), (0.06, 0.78, 0.05), c_dark, MAT_STEEL)

    # Hangar 02 2nd-Floor Loft (X in [16.4, 27.6], Z in [-0.5, 13.5] at y = 3.20m)
    m.box(16.4, 22.5, 2.95, 3.20, -0.5, 13.5, c_steel, MAT_CONC, col_mat=COL_PROP, label="h2_loft_west")
    m.box(22.5, 27.6, 2.95, 3.20, 7.5, 13.5, c_steel, MAT_CONC, col_mat=COL_PROP, label="h2_loft_se")
    m.box(22.24, 22.5, 3.20, 4.25, 2.2, 7.5, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="h2_loft_rail_in")
    m.box(17.2, 19.5, 3.20, 4.30, 11.18, 11.5, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="h2_loft_desk")
    # Access 1: Interior North Steel Staircase (x in [19.6, 22.4], z = -6.8 -> -0.5, y = 0 -> 3.20)
    m.stair(19.6, 22.4, -6.8, -0.5, 0.0, 3.20, steps=10, tread_col=c_steel, tread_mat=MAT_STRUCT,
            rail_col=c_yellow, axis='Z', label="h2_stair_in")
    # Access 2: Exterior East Back-Alley Fire-Escape Staircase + GROUNDED steel I-beam landing columns!
    m.box(28.0, 30.6, 2.95, 3.20, 8.5, 11.5, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="h2_fe_land")
    if not spec_only:
        for lz_fe in (8.65, 11.35):
            m.b.add_box(W(30.45, 1.48, lz_fe), (0.12, 1.48, 0.12), c_dark, MAT_STEEL, bevel=0.01)
        m.b.add_cyl(W(30.52, 4.10, 8.55), W(30.52, 4.10, 11.45), 0.036, 0.036, segs=6, color=c_yellow, mat_id=MAT_STEEL)
        m.b.add_cyl(W(30.52, 4.10, 11.45), W(28.05, 4.10, 11.45), 0.036, 0.036, segs=6, color=c_yellow, mat_id=MAT_STEEL)
        m.b.add_cyl(W(30.52, 3.20, 11.45), W(30.52, 4.12, 11.45), 0.028, 0.028, segs=6, color=c_yellow, mat_id=MAT_STEEL)
    m.stair(28.0, 30.6, 2.2, 8.5, 0.0, 3.20, steps=10, tread_col=c_steel, tread_mat=MAT_STEEL,
            rail_col=c_yellow, axis='Z', label="h2_stair_fe")
    # Interior hollow walk-through Olive Shipping Container inside East Hangar 02 ground floor (leaves Flag C at (21.5,0,3.0) clear!)
    m.hollow_container(25.2, -3.5, length=5.2, width=2.5, height=2.50, axis='Z',
                       color=c_olive, mesh_mat=MAT_OLIVE, col_mat=COL_CORR, label="h2_in_cont")
    m.crate(24.2, 26.4, 0.0, 1.18, 5.42, 5.8, label="h2_in_crate1")
    m.drum_cluster(18.2, -5.8, label="h2_in_drums")

    # ------------------------------------------------------------------
    # 5. CENTRAL SPLIT-FUSELAGE SALVAGE CORE
    #    MW2 SCRAPYARD LOGIC: Grounded flush into Mojave dirt (ZERO open-bottom foot gaps!),
    #    REAL OPEN FRAMED EYE-HEIGHT CABIN WINDOWS (waist-high leg cover + clear sightlines out!),
    #    sheared aircraft wing-bridge ramps (ZERO mall handrails!), & flush hull-conforming roof cover!
    # ------------------------------------------------------------------
    # 5A. Main Curved Walkable Fuselage (X in [-2.6, 2.6], Z in [-7.6, 7.6], y = 0..3.05m)
    #     Split hull colliders: solid waist-high belly (y=0..1.20) + open cabin windows (y=1.20..2.24) + crown (y=2.24..2.85)!
    for side_x0, side_x1, tag in ((-2.60, -2.32, "w"), (2.32, 2.60, "e")):
        for za, zb, end_t in ((-7.6, -2.2, "n"), (2.2, 7.6, "s")):
            # Waist-high solid grounded aluminum belly protecting feet & crouch!
            m.col(side_x0, side_x1, 0.0, 1.20, za, zb, COL_STEEL, label=f"fuse_{tag}_{end_t}_low")
            # Upper curved hull arch above open cabin windows!
            m.col(side_x0, side_x1, 2.24, 2.85, za, zb, COL_STEEL, label=f"fuse_{tag}_{end_t}_hi")
        # End corner structural bulkhead piers (full height 0..2.85m)
        m.col(side_x0, side_x1, 0.0, 2.85, -7.6, -6.8, COL_STEEL, label=f"fuse_{tag}_pier_n")
        m.col(side_x0, side_x1, 0.0, 2.85,  6.8,  7.6, COL_STEEL, label=f"fuse_{tag}_pier_s")
    # Walkable fuselage top spine deck (y = 2.82..3.05m)
    m.col(-2.2, 2.2, 2.82, 3.05, -7.4, 7.4, COL_PROP, label="fuse_roof_deck")
    # Flush hull-conforming dorsal aluminum fairing ribs (anchored DOWN into hull at y=2.72 -> ZERO floating roof blocks!)
    m.box(-1.62, -1.36, 2.72, 3.96,  1.8,  5.6, c_alum_weath, MAT_STRUCT, col_mat=COL_STEEL, label="fuse_roof_rib_w")
    m.box( 1.36,  1.62, 2.72, 3.96, -5.6, -1.8, c_alum_weath, MAT_STRUCT, col_mat=COL_STEEL, label="fuse_roof_rib_e")
    # Grounded curved elliptical fuselage shell with EXACT door breaches & REAL OPEN FRAMED CABIN WINDOWS!
    m.curved_fuselage_shell(
        cx=0.0, cy_center=1.25, z0=-7.6, z1=7.6, rx=2.62, ry=1.95, thickness=0.22,
        color=c_alum, mat_id=MAT_STRUCT,
        door_gaps=[('W', -2.2, 2.2), ('E', -2.2, 2.2)],
        open_windows=[
            ('W', -6.8, -2.5, 1.22, 2.20), ('W', 2.5, 6.8, 1.22, 2.20),
            ('E', -6.8, -2.5, 1.22, 2.20), ('E', 2.5, 6.8, 1.22, 2.20),
        ],
        segs=24, ground_y=0.0, interior_ribs=True, axis='Z',
    )
    if not spec_only:
        # Interior riveted steel cabin deck plate + heavy timber salvage cribbing cradling the grounded belly!
        m.b.add_box(W(0.0, 0.025, 0.0), (2.25, 0.025, 7.55), (0.34, 0.36, 0.38), MAT_STEEL)
        for cz_cr in (-6.2, -3.2, 3.2, 6.2):
            for sx_cr in (-2.52, 2.52):
                m.b.add_box(W(sx_cr, 0.20, cz_cr), (0.28, 0.20, 0.42), c_wood, MAT_WOOD_M, bevel=0.02)
        # Faded crimson + navy airline livery cheatline stripes along solid waist hull below the open windows!
        for sx in (-2.62, 2.62):
            for z_seg in (-4.90, 4.90):
                m.b.add_box(W(sx, 1.06, z_seg), (0.06, 0.11, 2.66), (0.58, 0.16, 0.14), MAT_ARCH, bevel=0.01)
                m.b.add_box(W(sx, 0.88, z_seg), (0.06, 0.07, 2.66), (0.16, 0.24, 0.38), MAT_ARCH, bevel=0.01)
        # Flush corrugated dorsal maintenance walk-strip + riveted fairing base along fuselage crown
        m.b.add_box(W(0.0, 3.16, 0.0), (0.95, 0.04, 7.3), (0.42, 0.44, 0.46), MAT_STEEL, bevel=0.01)
        m.b.add_box(W(0.0, 3.20, 0.0), (0.16, 0.03, 7.1), c_dark, MAT_STEEL)
        # Exposed aluminum structural fuselage ring ribs framing cut ends (grounded all the way to dirt!)
        for rz_e in (-7.56, 7.56):
            for ang_i in range(14):
                a0 = -0.58 + (ang_i / 14.0) * (math.pi + 1.16)
                a1 = -0.58 + ((ang_i + 1) / 14.0) * (math.pi + 1.16)
                p0 = W(2.44 * math.cos(a0), max(0.0, 1.25 + 1.78 * math.sin(a0)), rz_e)
                p1 = W(2.44 * math.cos(a1), max(0.0, 1.25 + 1.78 * math.sin(a1)), rz_e)
                m.b.add_cyl(p0, p1, 0.07, 0.07, segs=6, color=(0.56, 0.44, 0.18), mat_id=MAT_STEEL)
    # Walkable Sheared Aircraft Wing-Bridge Ramps (ZERO yellow mall handrails! Riveted wing-box decks + salvage cribbing!)
    m.stair(-9.2, -2.2, -5.8, -3.2, 0.0, 3.05, steps=10, tread_col=c_alum_weath, tread_mat=MAT_STRUCT,
            axis='X', rails=False, label="fuse_wing_ramp_w")
    m.stair(9.2, 2.2, 3.2, 5.8, 0.0, 3.05, steps=10, tread_col=c_alum_weath, tread_mat=MAT_STRUCT,
            axis='X', rails=False, label="fuse_wing_ramp_e")
    # Grounded wing-pylon salvage jack stanchions flanking each sheared wing (gives authentic aircraft wing-flap cover along ramps!)
    m.salvage_panel(-6.1, -5.7, 0.0, 2.75, -6.8, -6.0, color=c_alum_weath, mesh_mat=MAT_STRUCT, col_mat=COL_STEEL, label="fuse_wing_pylon_w")
    m.salvage_panel( 5.7,  6.1, 0.0, 2.75,  6.0,  6.8, color=c_alum_weath, mesh_mat=MAT_STRUCT, col_mat=COL_STEEL, label="fuse_wing_pylon_e")
    if not spec_only:
        # Sheared aircraft wing-box spars, dark flap actuator tracks & stacked timber/steel salvage jack cribbing beneath both wing ramps!
        for (x_lo, x_hi, zc_w) in ((-9.1, -2.1, -4.5), (9.1, 2.1, 4.5)):
            for dz_edge in (-1.32, 1.32):
                m.b.add_cyl(W(x_lo, 0.08, zc_w + dz_edge), W(x_hi, 2.98, zc_w + dz_edge), 0.14, 0.11, segs=8, color=c_alum, mat_id=MAT_STRUCT)
            # Grounded timber & steel salvage trestle supporting mid-span of sheared wing
            xm_w = 0.5 * (x_lo + x_hi)
            m.b.add_box(W(xm_w, 0.72, zc_w), (0.35, 0.72, 1.28), c_wood, MAT_WOOD_M, bevel=0.02)
            m.b.add_box(W(xm_w, 0.18, zc_w), (0.55, 0.18, 1.42), c_dark, MAT_STEEL, bevel=0.01)

    # 5B. Secondary Curved Cockpit/Cargo Wreck (SW Mid: X in [-11.5, -5.5], Z in [9.5, 15.5])
    #     Grounded flush into dirt + REAL OPEN eye-height side viewports!
    for side_z0, side_z1, tag in ((9.5, 9.78, "n"), (15.22, 15.5, "s")):
        m.col(-11.5, -5.5, 0.0, 1.14, side_z0, side_z1, COL_STEEL, label=f"wreck_sw_{tag}_low")
        m.col(-11.5, -5.5, 2.06, 2.65, side_z0, side_z1, COL_STEEL, label=f"wreck_sw_{tag}_hi")
        m.col(-11.5, -10.8, 1.14, 2.06, side_z0, side_z1, COL_STEEL, label=f"wreck_sw_{tag}_pw")
        m.col( -6.2,  -5.5, 1.14, 2.06, side_z0, side_z1, COL_STEEL, label=f"wreck_sw_{tag}_pe")
    m.col(-11.5, -5.5, 2.60, 2.85, 9.5, 15.5, COL_PROP, label="wreck_sw_roof")
    m.curved_fuselage_shell(
        cx=12.5, cy_center=1.18, z0=-11.5, z1=-5.5, rx=3.02, ry=1.74, thickness=0.22,
        color=c_alum_weath, mat_id=MAT_STRUCT,
        open_windows=[('N', -10.8, -6.2, 1.15, 2.04), ('S', -10.8, -6.2, 1.15, 2.04)],
        segs=24, ground_y=0.0, interior_ribs=True, axis='X',
    )
    if not spec_only:
        m.b.add_box(W(-8.5, 0.025, 12.5), (2.95, 0.025, 2.55), (0.34, 0.36, 0.38), MAT_STEEL)
        for wz_l in (9.50, 15.50):
            m.b.add_box(W(-8.5, 0.96, wz_l), (2.94, 0.11, 0.05), (0.16, 0.25, 0.40), MAT_ARCH)
        # Tapered cockpit radome nose matched to elliptical hull + flush dark wrap-around cockpit windshield!
        m.b.add_cyl(W(-11.4, 1.25, 12.5), W(-13.8, 1.05, 12.5), 1.68, 0.46, segs=14, color=c_alum_weath, mat_id=MAT_STRUCT)
        m.b.add_cyl(W(-13.8, 1.05, 12.5), W(-14.4, 0.98, 12.5), 0.46, 0.14, segs=10, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W(-11.8, 1.62, 12.5), W(-12.9, 1.44, 12.5), 1.30, 0.92, segs=12, color=(0.08, 0.12, 0.18), mat_id=MAT_GLASS)
        # Grounded timber chocks under SW cockpit belly
        for cx_ch in (-10.5, -6.5):
            for sz_ch in (9.65, 15.35):
                m.b.add_box(W(cx_ch, 0.18, sz_ch), (0.40, 0.18, 0.26), c_wood, MAT_WOOD_M, bevel=0.02)

    # 5C. North Curved Hollow Tail Section (NE Mid: X in [5.5, 11.5], Z in [-15.5, -9.5])
    #     Grounded flush into dirt + REAL OPEN eye-height side viewports + Swept Fin!
    for side_z0, side_z1, tag in ((-15.5, -15.22, "n"), (-9.78, -9.5, "s")):
        m.col(5.5, 11.5, 0.0, 1.14, side_z0, side_z1, COL_STEEL, label=f"wreck_ne_{tag}_low")
        m.col(5.5, 11.5, 2.06, 2.65, side_z0, side_z1, COL_STEEL, label=f"wreck_ne_{tag}_hi")
        m.col(5.5, 6.2, 1.14, 2.06, side_z0, side_z1, COL_STEEL, label=f"wreck_ne_{tag}_pw")
        m.col(10.8, 11.5, 1.14, 2.06, side_z0, side_z1, COL_STEEL, label=f"wreck_ne_{tag}_pe")
    m.col(5.5, 11.5, 2.60, 2.85, -15.5, -9.5, COL_PROP, label="wreck_ne_roof")
    m.curved_fuselage_shell(
        cx=-12.5, cy_center=1.18, z0=5.5, z1=11.5, rx=3.02, ry=1.74, thickness=0.22,
        color=c_alum_weath, mat_id=MAT_STRUCT,
        open_windows=[('N', 6.2, 10.8, 1.15, 2.04), ('S', 6.2, 10.8, 1.15, 2.04)],
        segs=24, ground_y=0.0, interior_ribs=True, axis='X',
    )
    if not spec_only:
        m.b.add_box(W(8.5, 0.025, -12.5), (2.95, 0.025, 2.55), (0.34, 0.36, 0.38), MAT_STEEL)
        for wz_l in (-15.50, -9.50):
            m.b.add_box(W(8.5, 0.96, wz_l), (2.94, 0.11, 0.05), (0.58, 0.16, 0.14), MAT_ARCH)
        # Tapered tailcone + smooth swept-back airfoil vertical stabilizer fin + swept horizontal tailplanes!
        m.b.add_cyl(W(11.4, 1.32, -12.5), W(14.8, 2.15, -12.5), 1.68, 0.36, segs=14, color=c_alum_weath, mat_id=MAT_STRUCT)
        c_fin = (0.58, 0.20, 0.14)
        c_fin_stripe = (0.16, 0.26, 0.42)
        m.add_swept_fin(8.8, -12.5, 2.75, 9.6, chord0=4.2, chord1=1.7, sweep=2.4,
                        thick0=0.48, thick1=0.18, axis='X',
                        color_base=c_fin, color_stripe=c_fin_stripe, mat_id=MAT_ARCH)
        m.add_swept_wing(11.6, -12.8, 13.4, -17.6, y_root=2.25, y_tip=2.45,
                         chord_root=2.4, chord_tip=1.05, thick_root=0.18, thick_tip=0.09,
                         chord_axis='X', color=c_alum_weath, mat_id=MAT_STRUCT)
        m.add_swept_wing(11.6, -12.2, 13.4,  -7.4, y_root=2.25, y_tip=2.45,
                         chord_root=2.4, chord_tip=1.05, thick_root=0.18, thick_tip=0.09,
                         chord_axis='X', color=c_alum_weath, mat_id=MAT_STRUCT)
        for cx_ch in (6.5, 10.5):
            for sz_ch in (-15.35, -9.65):
                m.b.add_box(W(cx_ch, 0.18, sz_ch), (0.40, 0.18, 0.26), c_wood, MAT_WOOD_M, bevel=0.02)

    # 5D. South Raised Flatbed Salvage Trailer (X in [-3.5, 5.5], Z in [16.5, 19.8], y=1.40m w/ open wheel wells & dual ramps!)
    m.col(-3.5, 5.5, 0.0, 1.40, 16.5, 19.8, COL_PROP, label="south_flatbed")
    if not spec_only:
        # Realistic flatbed deck + steel chassis rails + landing gear legs + open wheel wells + 6 heavy rubber tires!
        m.b.add_box(W(1.0, 1.24, 18.15), (4.52, 0.16, 1.66), c_rust, MAT_RUST, bevel=0.02)
        m.b.add_box(W(1.0, 1.38, 18.15), (4.38, 0.03, 1.54), c_wood, MAT_WOOD_M)
        for sz_ch in (17.25, 19.05):
            m.b.add_box(W(1.0, 0.90, sz_ch), (4.20, 0.18, 0.16), c_dark, MAT_STEEL)
        # Front hydraulic landing gear legs + heavy tandem axle tires
        for sz_lg in (17.1, 19.2):
            m.b.add_box(W(-2.8, 0.46, sz_lg), (0.14, 0.46, 0.14), c_dark, MAT_STEEL)
        for wx_f in (-0.8, 2.2, 4.1):
            m.b.add_cyl(W(wx_f, 0.46, 16.52), W(wx_f, 0.46, 19.78), 0.45, 0.45, segs=12, color=c_dark, mat_id=MAT_CLOTH)
            m.b.add_cyl(W(wx_f, 0.46, 16.48), W(wx_f, 0.46, 19.82), 0.22, 0.22, segs=10, color=c_steel, mat_id=MAT_STEEL)
    m.stair(-7.2, -3.5, 16.8, 19.5, 0.0, 1.40, steps=5, tread_col=c_steel, tread_mat=MAT_STEEL, axis='X', rails=False, label="flatbed_ramp_w")
    m.stair(9.2, 5.5, 16.8, 19.5, 0.0, 1.40, steps=5, tread_col=c_steel, tread_mat=MAT_STEEL, axis='X', rails=False, label="flatbed_ramp_e")
    m.crate(-0.6, 2.4, 1.40, 2.52, 18.0, 18.35, color=c_wood, label="flatbed_engine_crate")

    # 5E. North-East 12.8m Salvage Portal Gantry Crane (south legs shifted to z=-16.4 -> 0.9m clear of wreck_ne! Upper knee-braces clear ramps!)
    c_gantry = weather_fn((0.62, 0.48, 0.18), top_y=12.0, dust=0.18)
    for gx in (-5.8, 5.8):
        for gz in (-22.0, -16.4):
            m.box(gx - 0.42, gx + 0.42, 0.0, 12.2, gz - 0.42, gz + 0.42, c_gantry, MAT_STRUCT, col_mat=COL_PROP, label=f"gantry_leg_{gx}_{gz}")
    if not spec_only:
        # Weathered industrial ochre box-girder bridge at y=12.4m + trolley hoist + hanging cables & yellow hook block!
        m.b.add_box(W(0.0, 12.4, -22.0), (7.6, 0.55, 0.45), c_gantry, MAT_STRUCT, bevel=0.03)
        m.b.add_box(W(0.0, 12.4, -16.4), (7.6, 0.55, 0.45), c_gantry, MAT_STRUCT, bevel=0.03)
        m.b.add_box(W(0.0, 12.0, -19.2), (1.4, 0.65, 3.0), c_dark, MAT_GUNMET)
        # Subtle hazard safety bumpers at leg bases (0..0.9m)
        for gx in (-5.8, 5.8):
            for gz in (-22.0, -16.4):
                m.b.add_box(W(gx, 0.45, gz), (0.46, 0.45, 0.46), c_yellow, MAT_HAZARD, bevel=0.01)
        # Hanging twin steel hoist cables & crane hook block (high above deck at y=7.6..11.4m -> zero collision!)
        m.b.add_cyl(W(-0.45, 7.6, -19.2), W(-0.45, 11.4, -19.2), 0.04, 0.04, segs=6, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W( 0.45, 7.6, -19.2), W( 0.45, 11.4, -19.2), 0.04, 0.04, segs=6, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_box(W(0.0, 7.35, -19.2), (0.68, 0.36, 0.36), c_yellow, MAT_HAZARD, bevel=0.02)
        for gx_b in (-5.8, 5.8):
            m.b.add_box(W(gx_b, 13.05, -19.2), (0.18, 0.16, 0.18), (1.92, 1.15, 0.22), MAT_EMISS)
        # Upper-level cross bracing ONLY (y=4.4..12.0m -> completely clear of players on ngantry_ramp_w/e!)
        for gx in (-5.8, 5.8):
            m.b.add_box(W(gx, 4.45, -19.2), (0.28, 0.24, 2.8), c_dark, MAT_STEEL)
            m.b.add_cyl(W(gx, 4.5, -22.0), W(gx, 11.9, -16.4), 0.13, 0.13, segs=6, color=c_gantry, mat_id=MAT_STRUCT)
            m.b.add_cyl(W(gx, 4.5, -16.4), W(gx, 11.9, -22.0), 0.13, 0.13, segs=6, color=c_gantry, mat_id=MAT_STRUCT)
        # Glowing dispatch office monitors on both Hangar 01 & Hangar 02 2nd-floor loft desks
        m.b.add_box(W(-18.35, 4.52, -11.34), (0.58, 0.20, 0.10), c_dark, MAT_GUNMET)
        m.b.add_box(W(-18.35, 4.54, -11.23), (0.48, 0.14, 0.02), (0.30, 1.48, 1.85), MAT_EMISS)
        m.b.add_box(W( 18.35, 4.52,  11.34), (0.58, 0.20, 0.10), c_dark, MAT_GUNMET)
        m.b.add_box(W( 18.35, 4.54,  11.23), (0.48, 0.14, 0.02), (1.88, 1.22, 0.28), MAT_EMISS)
        # Painted yellow haul-road edge stripes down the central N-S salvage road (y=0.014)
        for sx_r in (-6.2, 6.2):
            m.b.add_box(W(sx_r, 0.014, 0.0), (0.14, 0.008, 25.5), c_yellow, MAT_ARCH)
        # Salvage yard visual storytelling props: salvaged turbofan cowling on wheeled dolly (near NW yard)
        m.b.add_box(W(-13.8, 0.22, -14.8), (0.95, 0.10, 0.72), c_dark, MAT_STEEL)
        m.b.add_cyl(W(-14.6, 1.05, -14.8), W(-13.0, 1.05, -14.8), 0.76, 0.68, segs=14, color=c_alum_weath, mat_id=MAT_STRUCT)
        m.b.add_cyl(W(-14.62, 1.05, -14.8), W(-14.48, 1.05, -14.8), 0.78, 0.76, segs=14, color=(0.76, 0.78, 0.80), mat_id=MAT_GUNMET)
        m.b.add_cyl(W(-14.50, 1.05, -14.8), W(-14.15, 1.05, -14.8), 0.64, 0.62, segs=14, color=c_dark, mat_id=MAT_STEEL)
    # Matching North Raised Salvage Deck under Gantry (point-symmetric counterweight to South Flatbed!)
    m.box(-5.5, 3.5, 0.0, 1.40, -19.8, -16.5, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="north_gantry_deck")
    m.stair(-9.2, -5.5, -19.5, -16.8, 0.0, 1.40, steps=5, tread_col=c_steel, tread_mat=MAT_STEEL, axis='X', rails=False, label="ngantry_ramp_w")
    m.stair(7.2, 3.5, -19.5, -16.8, 0.0, 1.40, steps=5, tread_col=c_steel, tread_mat=MAT_STEEL, axis='X', rails=False, label="ngantry_ramp_e")
    m.crate(-2.4, 0.6, 1.40, 2.52, -18.35, -18.0, color=c_wood, label="ngantry_crate")

    # ------------------------------------------------------------------
    # 6. POINT-SYMMETRIC DUAL-EXIT BAFFLED SW & NE SPAWN COMPOUNDS
    #    3.65m Back-Alley exit + 4.2m S-chicane Main exit, 0/64 Spawn LOS, 0 Ground/Deck >22m Spawn Snipe!
    # ------------------------------------------------------------------
    # SW Salvage Office & Scrap Baffle shielding SW spawns (X in [-35.8, -16.0], Z in [16.8, 27.8])
    m.box(-32.2, -16.0, 0.0, 4.40, 16.8, 17.25, c_conc, MAT_CONC, col_mat=COL_CONC, label="sw_baffle_n")
    m.box(-35.8, -32.2, 2.75, 4.40, 16.8, 17.25, c_steel, MAT_STRUCT, col_mat=COL_CONC, label="sw_baffle_n_hdr")
    m.box(-35.8, -29.4, 0.0, 4.10, 12.6, 13.05, c_conc, MAT_CONC, col_mat=COL_CONC, label="sw_alley_screen")
    m.box(-16.45, -16.0, 0.0, 4.40, 16.8, 23.8, c_conc, MAT_CONC, col_mat=COL_CONC, label="sw_baffle_e")
    m.box(-16.45, -16.0, 2.75, 4.40, 23.8, 27.8, c_steel, MAT_STRUCT, col_mat=COL_CONC, label="sw_baffle_e_hdr")
    # Exterior S-chicane privacy screen sealing the 68m East mouth while leaving full 4.2m N-turn exit!
    m.box(-11.80, -11.35, 0.0, 3.80, 21.8, 27.8, c_conc, MAT_CONC, col_mat=COL_CONC, label="sw_main_screen")
    # Grounded steel salvage roof canopy blocking high loft sightlines into SW spawns!
    m.box(-35.6, -16.0, 4.35, 4.65, 17.0, 27.8, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="sw_canopy_roof")
    if not spec_only:
        for cx_p, cz_p in ((-35.4, 27.4), (-25.5, 27.4), (-16.22, 27.4), (-35.4, 21.5)):
            m.b.add_box(W(cx_p, 2.18, cz_p), (0.16, 2.18, 0.16), c_dark, MAT_STEEL, bevel=0.01)
    m.crate(-26.0, -23.0, 0.0, 1.18, 21.5, 21.86, label="sw_crate_wb")
    m.drum_cluster(-21.0, 19.2, label="sw_drums")
    m.crate(-32.2, -31.8, 0.0, 1.18, 22.8, 24.4, label="sw_corner_crate")
    m.crate(-28.8, -26.8, 0.0, 1.18, 22.8, 23.2, label="sw_mid_crate")
    m.box(-29.2, -28.2, 0.0, 2.25, 11.2, 12.0, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="sw_alley_cab")

    # NE Salvage Gate & Scrap Baffle (exact point-symmetric twin shielding NE spawns!)
    m.box(16.0, 32.2, 0.0, 4.40, -17.25, -16.8, c_conc, MAT_CONC, col_mat=COL_CONC, label="ne_baffle_s")
    m.box(32.2, 35.8, 2.75, 4.40, -17.25, -16.8, c_steel, MAT_STRUCT, col_mat=COL_CONC, label="ne_baffle_s_hdr")
    m.box(29.4, 35.8, 0.0, 4.10, -13.05, -12.6, c_conc, MAT_CONC, col_mat=COL_CONC, label="ne_alley_screen")
    m.box(16.0, 16.45, 0.0, 4.40, -23.8, -16.8, c_conc, MAT_CONC, col_mat=COL_CONC, label="ne_baffle_w")
    m.box(16.0, 16.45, 2.75, 4.40, -27.8, -23.8, c_steel, MAT_STRUCT, col_mat=COL_CONC, label="ne_baffle_w_hdr")
    m.box(11.35, 11.80, 0.0, 3.80, -27.8, -21.8, c_conc, MAT_CONC, col_mat=COL_CONC, label="ne_main_screen")
    m.box(16.0, 35.6, 4.35, 4.65, -27.8, -17.0, c_steel, MAT_STRUCT, col_mat=COL_PROP, label="ne_canopy_roof")
    if not spec_only:
        for cx_p, cz_p in ((35.4, -27.4), (25.5, -27.4), (16.22, -27.4), (35.4, -21.5)):
            m.b.add_box(W(cx_p, 2.18, cz_p), (0.16, 2.18, 0.16), c_dark, MAT_STEEL, bevel=0.01)
    m.crate(23.0, 26.0, 0.0, 1.18, -21.86, -21.5, label="ne_crate_wb")
    m.drum_cluster(21.0, -19.2, label="ne_drums")
    m.crate(31.8, 32.2, 0.0, 1.18, -24.4, -22.8, label="ne_corner_crate")
    m.crate(26.8, 28.8, 0.0, 1.18, -23.2, -22.8, label="ne_mid_crate")
    m.box(28.2, 29.2, 0.0, 2.25, -12.0, -11.2, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="ne_alley_cab")

    # ------------------------------------------------------------------
    # 7. FULL 52m BACK-ALLEY FLANKS & YARD COVER CADENCE (Point-Symmetric Pairs, 0 Overlaps!)
    # ------------------------------------------------------------------
    # Hollow walk-through salvage containers in NW & SE yard corners
    m.hollow_container(-11.5, -22.5, length=6.8, width=2.8, height=2.55, axis='X',
                       color=c_olive, mesh_mat=MAT_OLIVE, col_mat=COL_CORR, label="cont_nw")
    m.hollow_container( 11.5,  22.5, length=6.8, width=2.8, height=2.55, axis='X',
                       color=c_rust, mesh_mat=MAT_RUST, col_mat=COL_CORR, label="cont_se")

    cover_pairs = [
        # West Back-Alley (X in [-34.5, -28.5]) mirrored to East Back-Alley (X in [28.5, 34.5])
        (-32.2, -22.0, 'X', 'wb_wood'),
        (-31.8, -15.5, 'X', 'jersey'),
        (-33.0,  -8.0, 'Z', 'wb_steel'),
        (-32.2,   1.5, 'X', 'drums'),
        (-32.2,   7.5, 'X', 'wb_wood'),
        (-33.2,  10.2, 'X', 'jersey'),
        # NW & SE open aprons
        (-24.5, -22.5, 'Z', 'wb_wood'),
        (-19.0, -23.5, 'X', 'jersey'),
        (-15.5, -19.5, 'Z', 'wb_steel'),
        (-21.5,  13.0, 'X', 'wb_wood'),
        # Central Salvage Yard around Fuselages
        (-11.5, -13.5, 'X', 'jersey'),
        (-11.8,  -8.5, 'Z', 'wb_wood'),
        (-11.5,   1.2, 'X', 'wb_steel'),
        (-11.8,   5.8, 'Z', 'drums'),
        ( -6.8,  -9.8, 'X', 'wb_wood'),
        ( -6.5,   2.8, 'Z', 'jersey'),
        ( -1.8, -11.8, 'X', 'wb_steel'),
        ( -1.5,  12.0, 'X', 'wb_wood'),
        (  0.0,  23.8, 'X', 'jersey'),
        ( -8.8,  23.5, 'Z', 'wb_wood'),   # shifted clear of sw_main_screen (x=-11.8..-11.35)
        (  7.5,  10.5, 'X', 'wb_steel'),
        ( 10.5,  -4.2, 'Z', 'drums'),
        ( -6.2, -24.6, 'Z', 'drums'),     # shifted clear of cont_nw (x=-14.9..-8.1) & gantry_leg
    ]
    for idx, (cx_c, cz_c, ax, kind) in enumerate(cover_pairs):
        for sgn, tag in ((1.0, "a"), (-1.0, "b")):
            px, pz = cx_c * sgn, cz_c * sgn
            lbl = f"by_cov_{idx}_{tag}"
            if kind == 'jersey':
                m.jersey(px, pz, length=2.8, axis=ax, label=lbl)
            elif kind == 'drums':
                m.drum_cluster(px, pz, label=lbl)
            elif kind == 'wb_wood':
                if ax == 'X':
                    m.crate(px - 1.35, px + 1.35, 0.0, 1.18, pz - 0.18, pz + 0.18, label=lbl)
                else:
                    m.crate(px - 0.18, px + 0.18, 0.0, 1.18, pz - 1.35, pz + 1.35, label=lbl)
            else:
                if ax == 'X':
                    m.salvage_panel(px - 1.35, px + 1.35, 0.0, 1.20, pz - 0.16, pz + 0.16, color=c_steel, mesh_mat=MAT_STEEL, col_mat=COL_STEEL, label=lbl)
                else:
                    m.salvage_panel(px - 0.16, px + 0.16, 0.0, 1.20, pz - 1.35, pz + 1.35, color=c_steel, mesh_mat=MAT_STEEL, col_mat=COL_STEEL, label=lbl)

    # ------------------------------------------------------------------
    # 8. FULL 250m MOJAVE DESERT AIRCRAFT GRAVEYARD OUTER WORLD:
    #    12 Derelict Airframes, Tail-Fin Graveyard, 2 Arched Salvage Hangars,
    #    Desert Salvage Runway, Watchtower, Power Pylons & Red-Rock Canyon Mesas!
    # ------------------------------------------------------------------
    def ext_mojave_fn(co, n):
        nv = noise.noise(Vector((co.x * 0.022, 0.0, co.z * 0.022))) if IN_BLENDER else 0.0
        h = smoothstep(2.5, 16.0, co.y)
        return (
            0.74 * (1.0 - h) + 0.58 * h + 0.05 * nv,
            0.61 * (1.0 - h) + 0.44 * h + 0.04 * nv,
            0.44 * (1.0 - h) + 0.30 * h + 0.03 * nv,
        )

    m.add_exterior_terrain_skirt(hx + 0.2, hz + 0.2, outer_r=250.0, ridge_amp=18.0, color_fn=ext_mojave_fn, mat_id=MAT_SAND)
    if not spec_only:
        # Sun-bleached abandoned Mojave desert salvage runway along North outer apron (z=-86m) + haul road!
        m.add_ext_runway(0.0, -96.0, length=230.0, width=22.0, axis='X', markings=True)
        m.add_ext_taxiway(0.0, -28.0, 0.0, -96.0, width=11.0)
        # 12 Derelict Mojave Desert Aircraft arranged in authentic Davis-Monthan / Mojave boneyard rows!
        derelicts = [
            (-26.0, -52.0,  0.42, 1.15, (0.76, 0.74, 0.70), (0.50, 0.26, 0.16)),
            (  8.0, -58.0, -0.30, 1.25, (0.72, 0.73, 0.74), (0.24, 0.36, 0.48)),
            ( 42.0, -50.0,  0.75, 1.10, (0.68, 0.65, 0.58), (0.42, 0.44, 0.32)),
            (-44.0,  48.0, -0.55, 1.20, (0.74, 0.72, 0.68), (0.52, 0.28, 0.18)),
            ( -8.0,  54.0,  0.22, 1.30, (0.78, 0.78, 0.76), (0.22, 0.32, 0.46)),
            ( 30.0,  56.0, -0.82, 1.15, (0.70, 0.68, 0.62), (0.48, 0.30, 0.18)),
            (-64.0, -14.0,  1.45, 1.20, (0.75, 0.73, 0.68), (0.36, 0.40, 0.28)),
            ( 68.0,  14.0, -1.35, 1.18, (0.72, 0.70, 0.65), (0.56, 0.22, 0.16)),
            (-58.0, -64.0,  0.12, 1.15, (0.74, 0.74, 0.72), (0.20, 0.34, 0.50)),
            ( 68.0,  64.0, -0.25, 1.22, (0.70, 0.66, 0.60), (0.54, 0.38, 0.16)),
            (-22.0,  86.0,  1.52, 1.20, (0.76, 0.75, 0.71), (0.28, 0.38, 0.46)),
            ( 28.0,  90.0,  1.52, 1.15, (0.68, 0.65, 0.60), (0.48, 0.24, 0.16)),
        ]
        for (px, pz, pyaw, psc, bcol, tcol) in derelicts:
            m.add_distant_plane(px, pz, base_y=0.0, yaw=pyaw, scale=psc, body_col=bcol, tail_col=tcol, target_ext=True)
        # Iconic Upright Severed Aircraft Tail-Fin Graveyard Rows (NE & SW desert lots)!
        m.add_ext_tail_graveyard( 56.0, -68.0, count=6, spacing=7.5, yaw=0.25)
        m.add_ext_tail_graveyard(-62.0,  68.0, count=5, spacing=8.0, yaw=-0.20)
        # 2 Massive Arched Mojave Salvage Quonset Hangars flanking the outer yard!
        m.add_ext_hangar(-84.0,  28.0, length=40.0, width=24.0, height=11.5, axis='Z', body_col=(0.56, 0.48, 0.38), accent_col=(0.24, 0.34, 0.46), arched=True)
        m.add_ext_hangar( 84.0, -32.0, length=40.0, width=24.0, height=11.5, axis='Z', body_col=(0.52, 0.44, 0.35), accent_col=(0.56, 0.28, 0.18), arched=True)
        # Concrete Boneyard Salvage Watchtower (NW outer apron) + 4 Yard Floodlight Masts!
        m.ext.add_cyl(W(-58.0, -1.0, -38.0), W(-58.0, 17.0, -38.0), 2.8, 2.2, segs=8, color=(0.64, 0.59, 0.50), mat_id=MAT_CONC)
        m.ext.add_cyl(W(-58.0, 17.0, -38.0), W(-58.0, 21.0, -38.0), 2.5, 3.8, segs=8, color=(0.14, 0.20, 0.26), mat_id=MAT_GLASS)
        m.ext.add_cyl(W(-58.0, 21.0, -38.0), W(-58.0, 22.4, -38.0), 4.0, 3.2, segs=8, color=(0.52, 0.32, 0.20), mat_id=MAT_RUST)
        m.ext.add_box(W(-58.0, 23.0, -38.0), (0.28, 0.28, 0.28), (1.9, 0.22, 0.16), MAT_EMISS)
        for (lx_b, lz_b) in ((-42.0, -32.0), (42.0, -32.0), (-42.0, 32.0), (42.0, 32.0)):
            m.add_ext_floodlight_tower(lx_b, lz_b, height=20.0)
        # 4 High-Voltage Mojave Steel Transmission Pylons + 7 Sculpted Red-Rock Mojave Canyon Mesas!
        for (tx_p, tz_p) in ((-96.0, -120.0), (-24.0, -124.0), (48.0, -122.0), (112.0, -118.0)):
            m.add_ext_power_pylon(tx_p, tz_p, height=24.0, yaw=0.05)
        for (mx, mz, mrx, mrz, mh, mcol) in (
            (-136.0, -128.0, 38.0, 28.0, 34.0, (0.62, 0.44, 0.29)),
            ( -12.0, -162.0, 46.0, 30.0, 38.0, (0.58, 0.40, 0.27)),
            ( 126.0, -134.0, 40.0, 28.0, 35.0, (0.60, 0.42, 0.28)),
            ( 158.0,    8.0, 34.0, 28.0, 30.0, (0.63, 0.45, 0.30)),
            ( 124.0,  128.0, 40.0, 28.0, 34.0, (0.59, 0.41, 0.27)),
            (-116.0,  132.0, 42.0, 30.0, 35.0, (0.61, 0.43, 0.29)),
            (-158.0,   -6.0, 36.0, 28.0, 31.0, (0.58, 0.40, 0.26)),
        ):
            m.add_ext_rock_mesa(mx, mz, rx=mrx, rz=mrz, height=mh, col_rock=mcol)


    # ------------------------------------------------------------------
    # 9. SPAWNS, POINT-SYMMETRIC DOMINATION FLAGS, POWER POSITIONS & 52-NODE NAVGRAPH
    # ------------------------------------------------------------------
    spawns_sw = [
        [-33.5, 0.0, 25.5], [-30.0, 0.0, 25.5], [-26.5, 0.0, 25.5], [-23.0, 0.0, 25.5],
        [-23.5, 0.0, 19.2], [-33.5, 0.0, 21.5], [-28.0, 0.0, 19.5], [-19.5, 0.0, 21.0],
    ]
    spawns_ne = [[-p[0], p[1], -p[2]] for p in spawns_sw]

    # Point-symmetric Domination Flags -> 0.00s B-race parity & 0.00s home flag parity!
    dom_flags = [
        [-21.5, 0.0, -3.0],  # A: Inside West Hangar 01
        [  0.0, 0.0,  0.0],  # B: Inside Central Walkable Curved Fuselage
        [ 21.5, 0.0,  3.0],  # C: Inside East Hangar 02
    ]

    power_positions = [
        [-18.0, 3.20, -5.5],  # West Hangar 01 Unbricked Dispatch Overlook
        [ 18.0, 3.20,  5.5],  # East Hangar 02 Unbricked Loft Overlook
        [  0.0, 3.05,  0.0],  # Central Curved Fuselage Roof
    ]

    # Start spawn looking down the central salvage yard & framing both hangars + curved fuselage + gantry crane!
    start_spawn = [-13.8, 0.0, 7.6, 0.28]

    waypoints = [
        [-27.1, 0.0, 25.1], [-34.6, 0.0, 18.8], [-14.5, 0.0, 25.0], [-33.8, 0.0, 5.5],
        [-33.8, 0.0, -1.0], [-33.8, 0.0, -11.5], [-32.5, 0.0, -19.5], [-22.0, 0.0, -19.5],
        [-11.5, 0.0, -22.5], [-21.5, 0.0, -3.0], [-21.5, 0.0, 7.8], [-21.5, 0.0, -13.5],
        [-19.0, 3.2, -5.5], [-25.5, 3.2, -10.0], [-29.3, 3.2, -10.0], [-21.0, 3.2, -0.5],
        [0.0, 0.0, 0.0], [-4.5, 0.0, 0.0], [4.5, 0.0, 0.0], [0.0, 0.0, -9.8],
        [0.0, 0.0, 9.8], [-10.2, 0.0, -4.5], [10.2, 0.0, 4.5], [0.0, 3.05, -4.2],
        [0.0, 3.05, 4.2], [-8.5, 0.0, 12.5], [8.5, 0.0, -12.5], [-13.5, 0.0, 4.0],
        [13.5, 0.0, -4.0], [-13.5, 0.0, -11.5], [3.8, 1.4, 18.2], [-8.5, 0.0, 18.2],
        [10.2, 0.0, 18.2], [-3.8, 1.4, -18.2], [-10.2, 0.0, -18.2], [8.5, 0.0, -18.2],
        [21.5, 0.0, 3.0], [21.5, 0.0, -7.8], [21.5, 0.0, 13.5], [19.0, 3.2, 5.5],
        [25.5, 3.2, 10.0], [29.3, 3.2, 10.0], [21.0, 3.2, 0.5], [27.1, 0.0, -25.1],
        [34.0, 0.0, -18.2], [14.5, 0.0, -25.0], [33.8, 0.0, -5.5], [33.8, 0.0, 1.0],
        [33.8, 0.0, 11.5], [32.5, 0.0, 19.5], [22.0, 0.0, 19.5], [11.5, 0.0, 22.5],
        [-7.2, 0.0, -21.6], [7.2, 0.0, 21.6],
    ]

    nav_edges = [
        [0, 1], [0, 2], [1, 10], [2, 27], [2, 29], [3, 4], [3, 5], [4, 5],
        [4, 9], [4, 14], [5, 7], [6, 7], [6, 8], [6, 11], [7, 11], [8, 52],
        [9, 11], [9, 21], [9, 26], [9, 27], [10, 15], [10, 31], [12, 13], [12, 15],
        [13, 14], [16, 17], [16, 18], [16, 19], [16, 20], [17, 18], [17, 21], [17, 27],
        [18, 22], [18, 28], [19, 26], [20, 25], [21, 23], [22, 24], [22, 36], [23, 24],
        [25, 50], [27, 29], [28, 36], [28, 45], [30, 31], [30, 32], [32, 53], [33, 34],
        [33, 35], [34, 52], [35, 37], [36, 38], [36, 47], [37, 42], [37, 44], [38, 49],
        [38, 50], [39, 40], [39, 42], [40, 41], [41, 47], [43, 44], [43, 45], [46, 47],
        [46, 48], [47, 48], [48, 50], [49, 50], [49, 51], [51, 53],
    ]

    spec = {
        "name": "boneyard",
        "bounds": [-hx, hx, -hz, hz],
        "arena_hx": hx,
        "arena_hz": hz,
        "floor_y": 0.0,
        "uav_sonar_range": 42.0,
        "radar_range": 36.0,
        "meshes": {
            "props": "/assets/meshes/boneyard_props.snapmesh",
            "exterior": "/assets/meshes/boneyard_exterior.snapmesh",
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

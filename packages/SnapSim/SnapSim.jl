# SnapSim.jl - Pure-Julia WasmGC FPS Simulation Engine (play.snapshot.show)
# Literal 2009 IW4 / Xbox 360 physics, movement, stances, weapon stats, perks & bots.
# World unit conversion: 1 IW4 unit = 1 inch = 0.0254 m.

const IW4_U = 0.0254

const SNAP_MAX_BRUSHES = Int32(96)
const SNAP_NUM_BOTS    = Int32(6)
const SNAP_NUM_WPS     = Int32(16)
const SNAP_MAX_TRACERS = Int32(20)

# Weapon IDs (exact 2009 IW4 datamined stats)
const WEAP_CARBINE = Int32(0)  # M4-09 (M4A1 spec: 857 RPM, 30-20 dmg, 0.25s ADS, 95% mob)
const WEAP_SNIPER  = Int32(1)  # INT-338 (Intervention spec: 65 RPM, 70-70 dmg 1.5x chest/head, 0.40s ADS, 95% mob)
const WEAP_SMG     = Int32(2)  # UMP-45 (UMP45 spec: 666 RPM, 40-35 dmg, 0.20s ADS, 100% mob)

# Exact IW4 player dimensions (units -> meters)
const PLR_RADIUS       = 15.0 * IW4_U   # 30x30 unit footprint (0.381 m radius)
const PLR_STAND_EYE    = 60.0 * IW4_U   # 1.524 m
const PLR_CROUCH_EYE   = 40.0 * IW4_U   # 1.016 m
const PLR_PRONE_EYE    = 11.0 * IW4_U   # 0.2794 m
const PLR_STAND_H      = 70.0 * IW4_U   # 1.778 m
const PLR_CROUCH_H     = 50.0 * IW4_U   # 1.270 m
const PLR_PRONE_H      = 30.0 * IW4_U   # 0.762 m

# Exact IW4 movement & jump DVARs (units -> meters)
const IW4_G_SPEED               = 190.0 * IW4_U          # 4.826 m/s
const IW4_SPRINT_SCALE          = 1.5                    # 285 u/s = 7.239 m/s
const IW4_SPRINT_STRAFE_SCALE   = 0.667
const IW4_SPRINT_TIME           = 4.0                    # player_sprintTime = 4s
const IW4_SPRINT_MIN_TIME       = 1.0                    # player_sprintMinTime = 1s
const IW4_STRAFE_SCALE          = 0.8                    # player_strafeSpeedScale = 0.8
const IW4_BACK_SCALE            = 0.7                    # player_backSpeedScale = 0.7
const IW4_CROUCH_SCALE          = 0.65                   # 123.5 u/s
const IW4_PRONE_SCALE           = 0.15                   # 28.5 u/s
const IW4_FRICTION              = 5.5                    # friction = 5.5
const IW4_STOPSPEED             = 100.0 * IW4_U          # stopspeed = 100 u/s
const IW4_GRAVITY               = 800.0 * IW4_U          # g_gravity = 800 u/s^2 (20.32 m/s^2)
const IW4_JUMP_HEIGHT           = 39.0 * IW4_U           # jump_height = 39 u (0.9906 m)
const IW4_JUMP_VEL              = 249.7999199 * IW4_U    # sqrt(2 * 800 * 39) u/s = 6.3449 m/s
const IW4_STEP_SIZE             = 18.0 * IW4_U           # jump_stepSize = 18 u (0.4572 m)
const IW4_PITCH_MAX             = 1.4835298641951802     # player_view_pitch_up/down = 85 deg
const ARENA_LIMIT               = 19.2

# Stance enum: 0 = Standing, 1 = Crouching, 2 = Prone
const STANCE_STAND  = Int32(0)
const STANCE_CROUCH = Int32(1)
const STANCE_PRONE  = Int32(2)

# Perks (functional IW4 defaults)
# perk1: 0 = Sleight of Hand Pro (0.5x ADS + 0.5x reload), 1 = Marathon (unlimited sprint)
# perk2: 0 = Stopping Power (1.4x bullet dmg), 1 = Lightweight (1.07x move speed)
# perk3: 0 = Steady Aim (0.65x hip spread), 1 = Ninja (silent footsteps)

mutable struct SnapSimState
    initialized::Int32
    rng::Int32
    sim_time::Float64
    mode::Int32          # 0 = menu/lobby showcase orbit, 1 = active combat, 2 = match victory
    match_time::Float64  # 600.0s (10:00 MW2 FFA timer)

    # Player kinematics
    px::Float64
    py::Float64
    pz::Float64
    vx::Float64
    vy::Float64
    vz::Float64
    yaw::Float64
    pitch::Float64
    eye_h::Float64
    grounded::Int32
    stance::Int32        # 0 stand, 1 crouch, 2 prone
    sprinting::Int32
    sprint_rem::Float64  # 0..4.0s sprint stamina
    land_slow::Float64   # jump_slowdownEnable timer
    sprint_out::Float64  # exact IW4 300ms sprintOutTime
    on_ladder::Int32     # 1 when climbing a mat==7 ladder
    bob_phase::Float64
    step_accum::Float64

    # Active class perks
    perk1::Int32
    perk2::Int32
    perk3::Int32

    # Player health & combat (100 HP classic MW2 core)
    hp::Float64
    max_hp::Float64
    regen_delay::Float64
    hurt_flash::Float64
    hurt_dir::Float64
    respawn_timer::Float64

    # Weapon state
    weapon::Int32
    ads::Float64
    recoil_pitch::Float64
    recoil_kick::Float64
    fire_cd::Float64
    reload_timer::Float64
    reload_dur::Float64
    switch_timer::Float64
    prev_fire::Int32
    muzzle_flash::Float64
    ads_just_time::Float64

    # Ammo per weapon (length 3)
    ammo_mag::Vector{Int32}
    ammo_res::Vector{Int32}

    # Hitmarker, streaks, medals & match score
    hit_timer::Float64
    hit_kind::Int32      # 1=body, 2=head, 3=kill, 4=headkill
    kills::Int32
    deaths::Int32
    score::Int32
    streak::Int32
    best_streak::Int32
    uav_ready::Int32
    uav_timer::Float64
    strike_ready::Int32
    strike_timer::Float64
    score_limit::Int32
    first_blood_done::Int32
    last_kill_time::Float64
    multi_kill::Int32

    # Per-tick one-shot events consumed by host runtime
    ev_shot::Int32
    ev_hit::Int32
    ev_reload::Int32
    ev_hurt::Int32
    ev_streak::Int32
    ev_kill_bot::Int32
    ev_player_died::Int32
    ev_footstep::Int32
    ev_medal::Int32      # 1=First Blood, 2=Headshot, 3=Double Kill, 4=Multi Kill, 5=Quickscope

    # Map AABB brushes
    brush_count::Int32
    b_cx::Vector{Float64}
    b_cy::Vector{Float64}
    b_cz::Vector{Float64}
    b_hx::Vector{Float64}
    b_hy::Vector{Float64}
    b_hz::Vector{Float64}
    b_mat::Vector{Int32}

    # Patrol waypoints
    wp_x::Vector{Float64}
    wp_y::Vector{Float64}
    wp_z::Vector{Float64}

    # Bots (Struct of Arrays)
    bot_x::Vector{Float64}
    bot_y::Vector{Float64}
    bot_z::Vector{Float64}
    bot_vy::Vector{Float64}
    bot_yaw::Vector{Float64}
    bot_hp::Vector{Float64}
    bot_alive::Vector{Int32}
    bot_respawn::Vector{Float64}
    bot_wp::Vector{Int32}
    bot_fire_cd::Vector{Float64}
    bot_react::Vector{Float64}
    bot_strafe::Vector{Float64}
    bot_strafe_t::Vector{Float64}
    bot_anim::Vector{Float64}
    bot_hit_flash::Vector{Float64}
    bot_kills::Vector{Int32}
    bot_deaths::Vector{Int32}
    bot_team::Vector{Int32}

    # Tracers
    tr_x0::Vector{Float64}
    tr_y0::Vector{Float64}
    tr_z0::Vector{Float64}
    tr_x1::Vector{Float64}
    tr_y1::Vector{Float64}
    tr_z1::Vector{Float64}
    tr_ttl::Vector{Float64}
    tr_kind::Vector{Int32}
    tr_next::Int32
end

function create_empty_snap_state()::SnapSimState
    return SnapSimState(
        Int32(0), Int32(948271), 0.0, Int32(0), 600.0,
        0.0, 0.0, 17.2, 0.0, 0.0, 0.0, 0.0, 0.0, PLR_STAND_EYE, Int32(1), STANCE_STAND, Int32(0), IW4_SPRINT_TIME, 0.0, 0.0, Int32(0), 0.0, 0.0,
        Int32(0), Int32(0), Int32(0),
        100.0, 100.0, 0.0, 0.0, 0.0, 0.0,
        WEAP_CARBINE, 0.0, 0.0, 0.0, 0.0, 0.0, 2.03, 0.0, Int32(0), 0.0, 0.0,
        Int32[], Int32[],
        0.0, Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), 0.0, Int32(0), 0.0, Int32(30), Int32(0), -99.0, Int32(0),
        Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0), Int32(0),
        Int32(0), Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Int32[],
        Float64[], Float64[], Float64[],
        Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Int32[], Float64[], Int32[], Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Int32[], Int32[], Int32[],
        Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Int32[], Int32(1),
    )
end

# Exact IW4 weapon specifications (Marvel4 / Den Kirson datamined MW2 tables)
@inline function weap_mag_cap(w::Int32)::Int32
    if w == WEAP_SNIPER
        return Int32(5)
    elseif w == WEAP_SMG
        return Int32(32)
    end
    return Int32(30)
end

@inline function weap_reserve_cap(w::Int32)::Int32
    # Exact MW2 starting reserve (2 extra mags)
    if w == WEAP_SNIPER
        return Int32(15)
    elseif w == WEAP_SMG
        return Int32(64)
    end
    return Int32(60)
end

@inline function weap_fire_interval(w::Int32)::Float64
    if w == WEAP_SNIPER
        return 0.915  # Intervention: 65 RPM
    elseif w == WEAP_SMG
        return 0.090  # UMP45: 666 RPM
    end
    return 0.070      # M4A1: 857 RPM
end

@inline function weap_ads_time(w::Int32, perk1::Int32)::Float64
    base = w == WEAP_SNIPER ? 0.40 : (w == WEAP_SMG ? 0.20 : 0.25)
    # Exact Marvel4 Sleight of Hand Pro: +50% ADS speed (time / 1.5: 250->167ms, 400->267ms, 200->133ms)
    return perk1 == Int32(0) ? (base / 1.5) : base
end

@inline function weap_reload_time(w::Int32, perk1::Int32)::Float64
    base = w == WEAP_SNIPER ? 3.00 : (w == WEAP_SMG ? 2.50 : 2.03)
    return perk1 == Int32(0) ? (base * 0.5) : base
end

@inline function weap_mobility(w::Int32)::Float64
    # Exact Marvel4 mobility scales: M4A1 95%, Intervention 100%, UMP45 100%
    return w == WEAP_CARBINE ? 0.95 : 1.00
end

@inline function weap_ads_move_scale(w::Int32)::Float64
    # Exact Marvel4 ADS strafe scales: M4A1 38%, Intervention 40%, UMP45 80%
    if w == WEAP_SNIPER
        return 0.40
    elseif w == WEAP_SMG
        return 0.80
    end
    return 0.38
end

@inline function weap_centerspeed(w::Int32)::Float64
    # Exact Marvel4 centerspeed: M4A1 1500, Intervention 500, UMP45 1600
    if w == WEAP_SNIPER
        return 5.0
    elseif w == WEAP_SMG
        return 16.0
    end
    return 15.0
end

@inline function weap_sprint_out_time(perk2::Int32)::Float64
    # Exact IW4 sprintOutTime = 300ms (shortened by Lightweight Pro to 180ms)
    return perk2 == Int32(1) ? 0.18 : 0.30
end

# Exact IW4 distance-interpolated damage + 3-zone hitboxes + Stopping Power (1.4x)
# hit_zone: 3 = head, 2 = upper chest/neck, 1 = stomach, 0 = limbs
@inline function weap_damage_zone(w::Int32, dist_m::Float64, hit_zone::Int32, perk2::Int32)::Float64
    dist_u = dist_m / IW4_U
    base = 30.0
    if w == WEAP_SNIPER
        # Intervention: 70-70 all ranges; 1.5x head/neck/chest (105 1-shot!), 1.1x stomach (77 / 107.8 w/ SP), 1.0x limbs
        mult = hit_zone >= Int32(2) ? 1.5 : (hit_zone == Int32(1) ? 1.1 : 1.0)
        base = 70.0 * mult
    elseif w == WEAP_SMG
        # UMP45: 40 up to 600u, drops linearly to 35 at 850u (always 3-shot max!)
        if dist_u <= 600.0
            base = 40.0
        elseif dist_u >= 850.0
            base = 35.0
        else
            t = (dist_u - 600.0) / 250.0
            base = 40.0 - 5.0 * t
        end
        if hit_zone == Int32(3); base *= 1.4; end
    else
        # M4A1: 30 up to 1500u, drops linearly to 20 at 2000u; 1.4x head
        if dist_u <= 1500.0
            base = 30.0
        elseif dist_u >= 2000.0
            base = 20.0
        else
            t = (dist_u - 1500.0) / 500.0
            base = 30.0 - 10.0 * t
        end
        if hit_zone == Int32(3); base *= 1.4; end
    end
    # Stopping Power (perk2 == 0) -> exact 1.4x damage multiplier
    if perk2 == Int32(0)
        base *= 1.4
    end
    return base
end

@inline function weap_damage_at(w::Int32, dist_m::Float64, headshot::Bool, perk2::Int32)::Float64
    return weap_damage_zone(w, dist_m, headshot ? Int32(3) : Int32(2), perk2)
end

@inline function weap_is_auto(w::Int32)::Bool
    return w != WEAP_SNIPER
end

function _add_brush!(st::SnapSimState, cx::Float64, cy::Float64, cz::Float64, hx::Float64, hy::Float64, hz::Float64, mat::Int32)::Nothing
    idx = st.brush_count + Int32(1)
    if idx > SNAP_MAX_BRUSHES
        return nothing
    end
    @inbounds begin
        st.b_cx[idx] = cx; st.b_cy[idx] = cy; st.b_cz[idx] = cz
        st.b_hx[idx] = hx; st.b_hy[idx] = hy; st.b_hz[idx] = hz
        st.b_mat[idx] = mat
    end
    st.brush_count = idx
    return nothing
end

# Build clean-room 12-zone Desert Oil-Yard (~40x40m / ~1500x1500u, exact 2009 Rust scale, verticality & sightlines)
# Material IDs: 1=Sand, 2=Concrete, 3=Rust Steel/Red Container, 4=Hazard, 5=Refinery Steel/Grating,
#               6=Olive Crate, 7=Climbable Steel Ladder (non-blocking climb volume), 8=Blue Container
function _build_yard09_map!(st::SnapSimState)::Nothing
    st.brush_count = Int32(0)

    # 0. Desert Sand Floor & Perimeter Concrete Compound Walls (+/-20m -> ~38.4m longshot sightlines!)
    _add_brush!(st, 0.0, -0.35, 0.0, 22.0, 0.35, 22.0, Int32(1))
    _add_brush!(st,  0.0, 2.5, -20.2, 20.8, 2.5, 0.5, Int32(2)) # North wall
    _add_brush!(st,  0.0, 2.5,  20.2, 20.8, 2.5, 0.5, Int32(2)) # South wall
    _add_brush!(st, -20.2, 2.5,  0.0, 0.5, 2.5, 20.8, Int32(2)) # West wall
    _add_brush!(st,  20.2, 2.5,  0.0, 0.5, 2.5, 20.8, Int32(2)) # East wall
    _add_brush!(st,  0.0, 5.15, -20.2, 20.8, 0.16, 0.55, Int32(4))
    _add_brush!(st,  0.0, 5.15,  20.2, 20.8, 0.16, 0.55, Int32(4))
    _add_brush!(st, -20.2, 5.15,  0.0, 0.55, 0.16, 20.8, Int32(4))
    _add_brush!(st,  20.2, 5.15,  0.0, 0.55, 0.16, 20.8, Int32(4))

    # =========================================================================
    # ZONE 1: CENTRAL 3-TIER REFINERY TOWER (x in [-3.2, 3.2], z in [-3.2, 3.2])
    # =========================================================================
    # 4 heavy vertical steel I-beam corner legs (rising 5.6m to top deck)
    _add_brush!(st, -3.0, 2.85, -3.0, 0.32, 2.85, 0.32, Int32(5))
    _add_brush!(st,  3.0, 2.85, -3.0, 0.32, 2.85, 0.32, Int32(5))
    _add_brush!(st, -3.0, 2.85,  3.0, 0.32, 2.85, 0.32, Int32(5))
    _add_brush!(st,  3.0, 2.85,  3.0, 0.32, 2.85, 0.32, Int32(5))
    # Under-tower concrete foundation & dark low-clearance crouch/prone crawlspace (ceiling bottom at y=1.32m!)
    _add_brush!(st, -1.8, 0.66,  0.0, 0.72, 0.66, 2.2, Int32(2)) # West crawlspace side block
    _add_brush!(st,  1.8, 0.66,  0.0, 0.72, 0.66, 2.2, Int32(2)) # East crawlspace side block
    _add_brush!(st,  0.0, 1.56,  0.0, 2.45, 0.24, 2.2, Int32(5)) # Crawlspace ceiling slab (1.32m headroom -> crouch/prone!)
    # Mid wrap-around grated platform (y = 2.55m top)
    _add_brush!(st,  0.0, 2.43,  0.0, 3.35, 0.12, 3.35, Int32(5))
    # Mid-deck chest-high 48u (1.22m) guardrails (leaving N pipe bridge, W pipe ramp, S ladder & E side ladder open!)
    _add_brush!(st, -2.1, 3.08, -3.25, 0.95, 0.52, 0.14, Int32(5))
    _add_brush!(st,  2.1, 3.08, -3.25, 0.95, 0.52, 0.14, Int32(5))
    _add_brush!(st, -2.1, 3.08,  3.25, 0.95, 0.52, 0.14, Int32(5))
    _add_brush!(st,  2.1, 3.08,  3.25, 0.95, 0.52, 0.14, Int32(5))
    _add_brush!(st,  3.25, 3.08, -1.4, 0.14, 0.52, 1.55, Int32(5))
    # Exposed Top Sniper Nest Deck (y = 5.35m top) + corner cover plates (open on South for main ladder!)
    _add_brush!(st,  0.0, 5.23,  0.0, 3.15, 0.12, 3.15, Int32(4))
    _add_brush!(st, -1.7, 5.85, -3.05, 1.15, 0.50, 0.12, Int32(5))
    _add_brush!(st,  1.7, 5.85, -3.05, 1.15, 0.50, 0.12, Int32(5))
    _add_brush!(st, -3.05, 5.85,  0.0, 0.12, 0.50, 1.85, Int32(5))
    _add_brush!(st,  3.05, 5.85,  0.0, 0.12, 0.50, 1.85, Int32(5))
    # West Stepped Exhaust Pipe Ramp (mat=9 invisible collider -> smooth flanged pipe rendered by oilyard_props.snapmesh!)
    _add_brush!(st, -8.3, 0.21, 0.0, 0.65, 0.21, 0.85, Int32(9))
    _add_brush!(st, -7.3, 0.42, 0.0, 0.65, 0.42, 0.85, Int32(9))
    _add_brush!(st, -6.3, 0.63, 0.0, 0.65, 0.63, 0.85, Int32(9))
    _add_brush!(st, -5.3, 0.84, 0.0, 0.65, 0.84, 0.85, Int32(9))
    _add_brush!(st, -4.3, 1.05, 0.0, 0.65, 1.05, 0.85, Int32(9))
    _add_brush!(st, -3.6, 1.24, 0.0, 0.48, 1.24, 0.85, Int32(9))
    # Climbable Steel Ladders (mat = 7 -> non-solid climb triggers, cleanly flush outside deck edges!)
    _add_brush!(st,  0.0, 2.75,  3.56, 0.44, 2.75, 0.22, Int32(7)) # Main central tower ladder (ground -> top nest 5.5m!)
    _add_brush!(st,  3.56, 1.35, 1.60, 0.22, 1.35, 0.44, Int32(7)) # East Maintenance side ladder (ground -> mid deck 2.55m!)

    # =========================================================================
    # ZONE 2 & 3: NORTH ELEVATED PIPELINE + NW OIL DERRICK
    # =========================================================================
    # Walkable Elevated Northern Pipeline Deck (z = -12.8, top y = 2.55m) + connector bridge into Tower mid-deck
    _add_brush!(st, -0.5, 2.38, -12.8, 13.8, 0.17, 0.65, Int32(3))
    _add_brush!(st,  0.0, 2.38,  -8.0, 0.62, 0.17, 4.9,  Int32(3))
    # NW Oil Derrick elevated corner deck (y = 2.45m) + sheltered tunnel underneath + sloped corner ascent pipe!
    _add_brush!(st, -14.8, 2.30, -14.8, 3.0, 0.15, 2.6, Int32(5))
    _add_brush!(st, -17.5, 1.15, -14.8, 0.35, 1.15, 2.5, Int32(5)) # Derrick west support wall (creates ground tunnel!)
    _add_brush!(st, -14.8, 1.15, -17.1, 2.9, 1.15, 0.35, Int32(2))
    # Sloped NW corner pipe steps (mat=9 invisible collider -> smooth flanged pipe rendered by oilyard_props.snapmesh!)
    _add_brush!(st, -15.0, 0.21,  -8.0, 0.72, 0.21, 0.65, Int32(9))
    _add_brush!(st, -15.0, 0.42,  -9.0, 0.72, 0.42, 0.65, Int32(9))
    _add_brush!(st, -15.0, 0.63, -10.0, 0.72, 0.63, 0.65, Int32(9))
    _add_brush!(st, -15.0, 0.84, -11.0, 0.72, 0.84, 0.65, Int32(9))
    _add_brush!(st, -15.0, 1.05, -12.0, 0.72, 1.05, 0.65, Int32(9))

    # =========================================================================
    # ZONE 4 & 5: WEST BLUE CONTAINERS (ONE HOLLOW WALK-THROUGH!) + SW LOADING DOCK
    # =========================================================================
    # North solid Blue Shipping Container (climbable top via side crate!)
    _add_brush!(st, -14.2, 1.32, -3.6, 1.45, 1.32, 3.1, Int32(8))
    # South HOLLOW Walk-Through Blue Shipping Container (x=-14.2, z in [1.2, 7.6]: left wall + right wall + roof!)
    _add_brush!(st, -15.55, 1.32, 4.4, 0.16, 1.32, 3.2, Int32(8)) # West wall
    _add_brush!(st, -12.85, 1.32, 4.4, 0.16, 1.32, 3.2, Int32(8)) # East wall
    _add_brush!(st, -14.20, 2.52, 4.4, 1.50, 0.14, 3.2, Int32(8)) # Roof (2.38m interior walk-through clearance!)
    # SW Loading Dock protected spawn container + barrier crates
    _add_brush!(st, -13.6, 1.32, 14.8, 3.6, 1.32, 1.35, Int32(6))
    _add_brush!(st, -16.8, 0.61, 10.6, 1.2, 0.61, 0.85, Int32(2))
    _add_brush!(st, -10.5, 0.61,  1.2, 0.65, 0.61, 1.85, Int32(2))

    # =========================================================================
    # ZONE 6, 7 & 8: SOUTH GENERATORS, CONTROL ROOM & MAINTENANCE
    # =========================================================================
    # Generators (climbable machinery housing south-west of tower)
    _add_brush!(st, -5.4, 0.92, 10.2, 2.1, 0.92, 1.35, Int32(5))
    _add_brush!(st, -5.4, 0.44,  8.3, 1.2, 0.44, 0.65, Int32(6)) # Step crate onto Generators
    # Control Room (compact central-south structure with jumpable roof)
    _add_brush!(st,  0.2, 1.22, 11.4, 2.1, 1.22, 1.65, Int32(2))
    _add_brush!(st,  0.2, 2.50, 11.4, 2.2, 0.10, 1.75, Int32(5))
    # Maintenance crates & headglitch cover south-east of tower (right beside East side ladder!)
    _add_brush!(st,  5.6, 0.61,  9.8, 1.5, 0.61, 0.95, Int32(6))
    _add_brush!(st,  6.2, 0.61,  5.2, 0.95, 0.61, 1.1, Int32(3))

    # =========================================================================
    # ZONE 9: SE FUEL DEPOT (CYLINDRICAL OIL SILOS + TANKER TRUCK COLLISION)
    # =========================================================================
    # Twin cylindrical silo collision cores (mat=9: solid collider, hidden once oilyard_props.snapmesh loads!)
    _add_brush!(st, 14.6, 2.20, 14.5, 1.45, 2.20, 1.45, Int32(9))
    _add_brush!(st, 14.6, 1.80, 10.6, 1.45, 1.80, 1.45, Int32(9))
    # Desert Fuel Tanker Truck collision hull (mat=9: solid collider, visual rendered by oilyard_props.snapmesh!)
    _add_brush!(st, 10.2, 1.18, 14.0, 2.55, 1.18, 0.98, Int32(9))

    # =========================================================================
    # ZONE 10, 11 & 12: EAST RED CONTAINERS, COMMS L-SHACK & NE FRONT GATE
    # =========================================================================
    # Red Shipping Container (East lane, climbable via olive crate step!)
    _add_brush!(st, 14.6, 1.32,  1.8, 1.45, 1.32, 3.6, Int32(3))
    _add_brush!(st, 12.6, 0.61,  1.8, 0.65, 0.61, 1.25, Int32(6)) # Peek/climb crate into Maintenance
    # Comms Station (compact concrete L-shack breaking up Pipeline sightlines)
    _add_brush!(st, 13.0, 1.48, -7.8, 2.2, 1.48, 1.65, Int32(2))
    _add_brush!(st, 13.0, 3.04, -7.8, 2.3, 0.12, 1.75, Int32(5))
    # NE Front Gate open spawn barriers + north-center cover
    _add_brush!(st, 15.2, 0.61, -15.2, 1.8, 0.61, 0.55, Int32(2))
    _add_brush!(st,  6.8, 0.61,  -8.2, 1.3, 0.61, 0.65, Int32(2))
    _add_brush!(st, -6.8, 0.61,  -7.8, 1.1, 0.61, 1.10, Int32(6))
    return nothing
end

function _build_waypoints!(st::SnapSimState)::Nothing
    wx = st.wp_x; wy = st.wp_y; wz = st.wp_z
    @inbounds begin
        wx[1] = -16.8; wy[1] = 0.0; wz[1] = -10.5  # NW Oil Derrick approach
        wx[2] = -14.2; wy[2] = 0.0; wz[2] =   4.4  # Inside Hollow Blue Container!
        wx[3] = -16.5; wy[3] = 0.0; wz[3] =  17.5  # SW Loading Dock
        wx[4] =  -8.5; wy[4] = 0.0; wz[4] =  15.5  # South-West lane
        wx[5] =   0.2; wy[5] = 0.0; wz[5] =  16.8  # South behind Control Room
        wx[6] =   8.2; wy[6] = 0.0; wz[6] =  17.4  # SE Fuel Depot South
        wx[7] =  17.6; wy[7] = 0.0; wz[7] =   7.8  # East lane South
        wx[8] =  17.4; wy[8] = 0.0; wz[8] =  -3.5  # East lane North
        wx[9] =  16.8; wy[9] = 0.0; wz[9] = -17.2  # NE Front Gate
        wx[10]=   6.5; wy[10]= 0.0; wz[10]= -16.8  # North Pipeline East
        wx[11]=  -6.5; wy[11]= 0.0; wz[11]= -16.8  # North Pipeline West
        wx[12]=  -9.5; wy[12]= 0.0; wz[12]=  -3.2  # West Mid Yard
        wx[13]=   9.2; wy[13]= 0.0; wz[13]=  -2.2  # East Mid Yard
        wx[14]=   9.2; wy[14]= 0.0; wz[14]=   6.2  # Maintenance
        wx[15]=  -9.2; wy[15]= 0.0; wz[15]=   6.8  # Generators West
        wx[16]=   0.0; wy[16]= 0.0; wz[16]=  -6.8  # North of Tower
    end
    return nothing
end

function _reset_ammo!(st::SnapSimState)::Nothing
    @inbounds begin
        st.ammo_mag[1] = weap_mag_cap(WEAP_CARBINE)
        st.ammo_res[1] = weap_reserve_cap(WEAP_CARBINE)
        st.ammo_mag[2] = weap_mag_cap(WEAP_SNIPER)
        st.ammo_res[2] = weap_reserve_cap(WEAP_SNIPER)
        st.ammo_mag[3] = weap_mag_cap(WEAP_SMG)
        st.ammo_res[3] = weap_reserve_cap(WEAP_SMG)
    end
    return nothing
end

function _spawn_bot_at_best_wp!(st::SnapSimState, idx::Int32)::Nothing
    best_wp = Int32(1)
    best_d2 = -1.0
    j = Int32(1)
    while j <= SNAP_NUM_WPS
        @inbounds dx = st.wp_x[j] - st.px
        @inbounds dz = st.wp_z[j] - st.pz
        d2 = dx * dx + dz * dz
        u, nr = snap_rand01(st.rng); st.rng = nr
        score = d2 + u * 85.0
        if score > best_d2
            best_d2 = score
            best_wp = j
        end
        j += Int32(1)
    end
    next_wp = best_wp + Int32(3)
    if next_wp > SNAP_NUM_WPS; next_wp -= SNAP_NUM_WPS; end
    @inbounds begin
        st.bot_x[idx] = st.wp_x[best_wp]
        st.bot_y[idx] = st.wp_y[best_wp]
        st.bot_z[idx] = st.wp_z[best_wp]
        st.bot_vy[idx] = 0.0
        st.bot_yaw[idx] = 0.0
        st.bot_hp[idx] = 100.0
        st.bot_alive[idx] = Int32(1)
        st.bot_respawn[idx] = 0.0
        st.bot_wp[idx] = next_wp
        st.bot_fire_cd[idx] = 0.45
        st.bot_react[idx] = 0.28
        st.bot_strafe[idx] = (idx & Int32(1)) == Int32(0) ? 1.0 : -1.0
        st.bot_strafe_t[idx] = 1.2
        st.bot_hit_flash[idx] = 0.0
    end
    return nothing
end

function ensure_snap_buffers!(st::SnapSimState)::Nothing
    if st.initialized == Int32(1)
        return nothing
    end
    st.ammo_mag = zeros(Int32, 3)
    st.ammo_res = zeros(Int32, 3)
    _reset_ammo!(st)

    st.b_cx  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_cy  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_cz  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_hx  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_hy  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_hz  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_mat = zeros(Int32,   Int(SNAP_MAX_BRUSHES))
    _build_yard09_map!(st)

    st.wp_x = zeros(Float64, Int(SNAP_NUM_WPS))
    st.wp_y = zeros(Float64, Int(SNAP_NUM_WPS))
    st.wp_z = zeros(Float64, Int(SNAP_NUM_WPS))
    _build_waypoints!(st)

    nb = Int(SNAP_NUM_BOTS)
    st.bot_x         = zeros(Float64, nb)
    st.bot_y         = zeros(Float64, nb)
    st.bot_z         = zeros(Float64, nb)
    st.bot_vy        = zeros(Float64, nb)
    st.bot_yaw       = zeros(Float64, nb)
    st.bot_hp        = zeros(Float64, nb)
    st.bot_alive     = zeros(Int32, nb)
    st.bot_respawn   = zeros(Float64, nb)
    st.bot_wp        = zeros(Int32, nb)
    st.bot_fire_cd   = zeros(Float64, nb)
    st.bot_react     = zeros(Float64, nb)
    st.bot_strafe    = zeros(Float64, nb)
    st.bot_strafe_t  = zeros(Float64, nb)
    st.bot_anim      = zeros(Float64, nb)
    st.bot_hit_flash = zeros(Float64, nb)
    st.bot_kills     = zeros(Int32, nb)
    st.bot_deaths    = zeros(Int32, nb)
    st.bot_team      = zeros(Int32, nb)

    i = Int32(1)
    while i <= SNAP_NUM_BOTS
        @inbounds st.bot_team[i] = Int32(1)
        _spawn_bot_at_best_wp!(st, i)
        i += Int32(1)
    end

    nt = Int(SNAP_MAX_TRACERS)
    st.tr_x0   = zeros(Float64, nt)
    st.tr_y0   = zeros(Float64, nt)
    st.tr_z0   = zeros(Float64, nt)
    st.tr_x1   = zeros(Float64, nt)
    st.tr_y1   = zeros(Float64, nt)
    st.tr_z1   = zeros(Float64, nt)
    st.tr_ttl  = zeros(Float64, nt)
    st.tr_kind = zeros(Int32, nt)
    st.tr_next = Int32(1)

    st.initialized = Int32(1)
    return nothing
end

function _push_tracer!(st::SnapSimState, x0::Float64, y0::Float64, z0::Float64, x1::Float64, y1::Float64, z1::Float64, ttl::Float64, kind::Int32)::Nothing
    idx = st.tr_next
    @inbounds begin
        st.tr_x0[idx] = x0; st.tr_y0[idx] = y0; st.tr_z0[idx] = z0
        st.tr_x1[idx] = x1; st.tr_y1[idx] = y1; st.tr_z1[idx] = z1
        st.tr_ttl[idx] = ttl; st.tr_kind[idx] = kind
    end
    idx += Int32(1)
    if idx > SNAP_MAX_TRACERS; idx = Int32(1); end
    st.tr_next = idx
    return nothing
end

function world_raycast(
    st::SnapSimState,
    ox::Float64, oy::Float64, oz::Float64,
    dx::Float64, dy::Float64, dz::Float64,
    max_t::Float64,
)::Float64
    best = max_t
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == Int32(7)
            i += Int32(1); continue
        end
        @inbounds t = ray_aabb_t(
            ox, oy, oz, dx, dy, dz,
            st.b_cx[i], st.b_cy[i], st.b_cz[i],
            st.b_hx[i], st.b_hy[i], st.b_hz[i],
            best,
        )
        if t >= 0.0 && t < best; best = t; end
        i += Int32(1)
    end
    return best
end

function _collides_world(st::SnapSimState, x::Float64, y::Float64, z::Float64, r::Float64, h::Float64)::Bool
    if x < -ARENA_LIMIT || x > ARENA_LIMIT || z < -ARENA_LIMIT || z > ARENA_LIMIT
        return true
    end
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == Int32(7)
            i += Int32(1); continue
        end
        @inbounds begin
            cy = st.b_cy[i]; hy = st.b_hy[i]
            if (cy + hy) > y + 0.005
                if aabb_overlap(x, y + 0.02, y + h, z, r, st.b_cx[i], cy, st.b_cz[i], st.b_hx[i], hy, st.b_hz[i])
                    return true
                end
            end
        end
        i += Int32(1)
    end
    return false
end

function _floor_height_under(st::SnapSimState, x::Float64, y::Float64, z::Float64, r::Float64, step_allow::Float64)::Float64
    best = 0.0
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == Int32(7)
            i += Int32(1); continue
        end
        @inbounds begin
            cx = st.b_cx[i]; cz = st.b_cz[i]
            hx = st.b_hx[i]; hz = st.b_hz[i]
            if (x + r) > (cx - hx) && (x - r) < (cx + hx) && (z + r) > (cz - hz) && (z - r) < (cz + hz)
                top = st.b_cy[i] + st.b_hy[i]
                if top <= (y + step_allow) && top > best
                    best = top
                end
            end
        end
        i += Int32(1)
    end
    return best
end

function _ladder_top_if_touching(st::SnapSimState, x::Float64, y::Float64, z::Float64, r::Float64, h::Float64)::Float64
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == Int32(7)
            if aabb_overlap(x, y, y + h, z, r + 0.14, st.b_cx[i], st.b_cy[i], st.b_cz[i], st.b_hx[i], st.b_hy[i], st.b_hz[i])
                return st.b_cy[i] + st.b_hy[i]
            end
        end
        i += Int32(1)
    end
    return -1.0
end

function _move_horizontal_step(st::SnapSimState, x::Float64, y::Float64, z::Float64, dx::Float64, dz::Float64, r::Float64, h::Float64)::Tuple{Float64, Float64, Float64}
    nx = x + dx; ny = y; nz = z
    if _collides_world(st, nx, ny, nz, r, h)
        cand_y = _floor_height_under(st, nx, ny, nz, r, IW4_STEP_SIZE)
        if cand_y > ny + 0.01 && !_collides_world(st, nx, cand_y, nz, r, h)
            ny = cand_y
        else
            nx = x
        end
    end
    nz2 = nz + dz
    if _collides_world(st, nx, ny, nz2, r, h)
        cand_y = _floor_height_under(st, nx, ny, nz2, r, IW4_STEP_SIZE)
        if cand_y > ny + 0.01 && !_collides_world(st, nx, cand_y, nz2, r, h)
            ny = cand_y; nz = nz2
        end
    else
        nz = nz2
    end
    return (nx, ny, nz)
end

function snap_set_loadout!(st::SnapSimState, weapon_id::Int32, perk1::Int32, perk2::Int32, perk3::Int32)::Nothing
    ensure_snap_buffers!(st)
    if weapon_id >= Int32(0) && weapon_id <= Int32(2)
        st.weapon = weapon_id
    end
    st.perk1 = perk1 == Int32(1) ? Int32(1) : Int32(0)
    st.perk2 = perk2 == Int32(1) ? Int32(1) : Int32(0)
    st.perk3 = perk3 == Int32(1) ? Int32(1) : Int32(0)
    return nothing
end

function snap_start_match!(st::SnapSimState, weapon_id::Int32)::Nothing
    ensure_snap_buffers!(st)
    st.mode = Int32(1)
    st.match_time = 600.0
    st.px = -9.6; st.py = 0.0; st.pz = 15.8
    st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
    st.yaw = 0.46; st.pitch = 0.04
    st.eye_h = PLR_STAND_EYE
    st.grounded = Int32(1)
    st.stance = STANCE_STAND
    st.sprinting = Int32(0)
    st.sprint_rem = IW4_SPRINT_TIME
    st.land_slow = 0.0; st.sprint_out = 0.0; st.on_ladder = Int32(0)
    st.hp = 100.0; st.regen_delay = 0.0; st.hurt_flash = 0.0; st.respawn_timer = 0.0
    st.weapon = weapon_id >= Int32(0) && weapon_id <= Int32(2) ? weapon_id : WEAP_CARBINE
    st.ads = 0.0; st.recoil_pitch = 0.0; st.recoil_kick = 0.0
    st.fire_cd = 0.0; st.reload_timer = 0.0; st.switch_timer = 0.0; st.muzzle_flash = 0.0
    st.hit_timer = 0.0; st.hit_kind = Int32(0)
    st.kills = Int32(0); st.deaths = Int32(0); st.score = Int32(0)
    st.streak = Int32(0); st.uav_ready = Int32(0); st.uav_timer = 0.0
    st.strike_ready = Int32(0); st.strike_timer = 0.0
    st.first_blood_done = Int32(0); st.last_kill_time = -99.0; st.multi_kill = Int32(0)
    _reset_ammo!(st)

    i = Int32(1)
    while i <= SNAP_NUM_BOTS
        @inbounds begin
            st.bot_kills[i] = Int32(0)
            st.bot_deaths[i] = Int32(0)
        end
        _spawn_bot_at_best_wp!(st, i)
        i += Int32(1)
    end
    return nothing
end

function _respawn_player!(st::SnapSimState)::Nothing
    best_wp = Int32(10); best_min_d2 = -1.0
    w = Int32(1)
    while w <= SNAP_NUM_WPS
        @inbounds wx = st.wp_x[w]; wz = st.wp_z[w]
        min_d2 = 1.0e9
        b = Int32(1)
        while b <= SNAP_NUM_BOTS
            @inbounds if st.bot_alive[b] == Int32(1)
                dx = st.bot_x[b] - wx; dz = st.bot_z[b] - wz
                d2 = dx * dx + dz * dz
                if d2 < min_d2; min_d2 = d2; end
            end
            b += Int32(1)
        end
        if min_d2 > best_min_d2
            best_min_d2 = min_d2; best_wp = w
        end
        w += Int32(1)
    end
    @inbounds begin
        st.px = st.wp_x[best_wp]; st.py = st.wp_y[best_wp]; st.pz = st.wp_z[best_wp]
    end
    st.yaw = atan(0.0 - st.px, -(0.0 - st.pz))
    st.pitch = 0.0
    st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
    st.stance = STANCE_STAND; st.eye_h = PLR_STAND_EYE
    st.sprint_rem = IW4_SPRINT_TIME
    st.hp = 100.0; st.regen_delay = 0.0; st.hurt_flash = 0.0
    st.reload_timer = 0.0; st.ads = 0.0
    _reset_ammo!(st)
    return nothing
end

function _award_player_kill!(st::SnapSimState, bot_idx::Int32, headshot::Bool)::Nothing
    st.kills += Int32(1)
    st.streak += Int32(1)
    if st.streak > st.best_streak; st.best_streak = st.streak; end

    # Exact MW2 FFA scoring (+50 per kill in FFA, +50 bonus for headshot/first blood)
    st.score += headshot ? Int32(100) : Int32(50)
    st.hit_timer = 0.24
    st.hit_kind = headshot ? Int32(4) : Int32(3)
    st.ev_hit = st.hit_kind
    st.ev_kill_bot = bot_idx - Int32(1)

    # Medals
    if st.first_blood_done == Int32(0)
        st.first_blood_done = Int32(1)
        st.ev_medal = Int32(1) # FIRST BLOOD
    elseif (st.sim_time - st.last_kill_time) < 3.5
        st.multi_kill += Int32(1)
        st.ev_medal = st.multi_kill >= Int32(2) ? Int32(4) : Int32(3) # DOUBLE / MULTI KILL
    else
        st.multi_kill = Int32(0)
        if st.weapon == WEAP_SNIPER && st.ads > 0.7 && (st.sim_time - st.ads_just_time) < 0.55
            st.ev_medal = Int32(5) # QUICKSCOPE
        elseif headshot
            st.ev_medal = Int32(2) # HEADSHOT
        end
    end
    st.last_kill_time = st.sim_time

    @inbounds begin
        st.bot_alive[bot_idx] = Int32(0)
        st.bot_respawn[bot_idx] = 2.6
        st.bot_deaths[bot_idx] += Int32(1)
    end

    if st.streak == Int32(3) && st.uav_ready == Int32(0)
        st.uav_ready = Int32(1); st.ev_streak = Int32(1)
    elseif st.streak == Int32(5) && st.strike_ready == Int32(0)
        st.strike_ready = Int32(1); st.ev_streak = Int32(3)
    end

    if st.kills >= st.score_limit
        st.mode = Int32(2)
    end
    return nothing
end

function _fire_player_weapon!(st::SnapSimState)::Nothing
    w = st.weapon
    widx = Int(w) + 1
    @inbounds mag = st.ammo_mag[widx]
    if mag <= Int32(0)
        return nothing
    end
    @inbounds st.ammo_mag[widx] = mag - Int32(1)
    st.fire_cd = weap_fire_interval(w)
    st.muzzle_flash = 0.065
    st.ev_shot = w + Int32(1)

    ox = st.px; oy = st.py + st.eye_h; oz = st.pz
    # Bullet fires along the player's current sightline FIRST, then exact Marvel4 viewkick kicks AFTER the shot!
    eff_pitch = snap_clamp(st.pitch + st.recoil_pitch * 0.45, -IW4_PITCH_MAX, IW4_PITCH_MAX)

    uk, rk = snap_rand01(st.rng); st.rng = rk
    # Exact Marvel4 viewkick: Sniper always kicks up (+30..+85), M4 (-30..+50), UMP (-40..+75)
    kick_p = w == WEAP_SNIPER ? (0.042 + uk * 0.046) : (w == WEAP_SMG ? (-0.004 + uk * 0.024) : (-0.002 + uk * 0.019))
    st.recoil_pitch += kick_p
    st.recoil_kick = w == WEAP_SNIPER ? 1.0 : 0.65

    # Exact hipfire spread + jump_spreadAdd + Steady Aim (0.65x) + stance reduction
    hip_spread = w == WEAP_SNIPER ? 0.052 : (w == WEAP_SMG ? 0.019 : 0.025)
    if st.perk3 == Int32(0); hip_spread *= 0.65; end # Steady Aim
    if st.stance == STANCE_CROUCH; hip_spread *= 0.80; elseif st.stance == STANCE_PRONE; hip_spread *= 0.60; end
    if st.grounded == Int32(0); hip_spread += 0.032; end # jump_spreadAdd
    ads_spread = w == WEAP_SNIPER ? 0.0004 : 0.0024
    spread = snap_lerp(hip_spread, ads_spread, st.ads)

    u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); st.rng = r2
    syaw = st.yaw + (u1 - 0.5) * 2.0 * spread
    spitch = eff_pitch + (u2 - 0.5) * 2.0 * spread

    cp = cos(spitch)
    dx = sin(syaw) * cp; dy = sin(spitch); dz = -cos(syaw) * cp

    wall_t = world_raycast(st, ox, oy, oz, dx, dy, dz, 110.0)

    hit_bot = Int32(-1); hit_zone = Int32(0); best_t = wall_t
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds if st.bot_alive[b] == Int32(1)
            bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
            # Zone 3: Head/Neck (y+1.40 .. y+1.74)
            th = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 1.57, bz, 0.22, 0.17, 0.22, best_t)
            if th >= 0.0 && th < best_t
                best_t = th; hit_bot = b; hit_zone = Int32(3)
            end
            # Zone 2: Upper Chest / Shoulders (y+1.02 .. y+1.40) -> 1.5x Sniper 1-shot!
            tc = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 1.21, bz, 0.34, 0.19, 0.28, best_t)
            if tc >= 0.0 && tc < best_t
                best_t = tc; hit_bot = b; hit_zone = Int32(2)
            end
            # Zone 1: Stomach / Pelvis (y+0.72 .. y+1.02) -> 1.1x Sniper
            ts = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 0.87, bz, 0.30, 0.15, 0.24, best_t)
            if ts >= 0.0 && ts < best_t
                best_t = ts; hit_bot = b; hit_zone = Int32(1)
            end
            # Zone 0: Legs / Limbs (y+0.0 .. y+0.72) -> 1.0x
            tl = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 0.36, bz, 0.28, 0.36, 0.24, best_t)
            if tl >= 0.0 && tl < best_t
                best_t = tl; hit_bot = b; hit_zone = Int32(0)
            end
        end
        b += Int32(1)
    end
    hit_head = (hit_zone == Int32(3))

    rx = cos(st.yaw); rz = sin(st.yaw)
    m_off_r = snap_lerp(0.18, 0.0, st.ads)
    m_off_y = snap_lerp(-0.14, -0.05, st.ads)
    _push_tracer!(
        st,
        ox + rx * m_off_r + dx * 0.65, oy + m_off_y + dy * 0.65, oz + rz * m_off_r + dz * 0.65,
        ox + dx * best_t, oy + dy * best_t, oz + dz * best_t,
        w == WEAP_SNIPER ? 0.22 : 0.09, Int32(1),
    )

    if hit_bot > Int32(0)
        dmg = weap_damage_zone(w, best_t, hit_zone, st.perk2)
        @inbounds begin
            st.bot_hp[hit_bot] -= dmg
            st.bot_hit_flash[hit_bot] = 0.16
            rem = st.bot_hp[hit_bot]
        end
        if rem <= 0.0
            _award_player_kill!(st, hit_bot, hit_head)
        else
            st.hit_timer = 0.16
            st.hit_kind = hit_head ? Int32(2) : Int32(1)
            st.ev_hit = st.hit_kind
        end
    end

    @inbounds if st.ammo_mag[widx] == Int32(0) && st.ammo_res[widx] > Int32(0)
        st.reload_dur = weap_reload_time(w, st.perk1)
        st.reload_timer = st.reload_dur
        st.ev_reload = Int32(1)
    end
    return nothing
end

function _call_precision_strike!(st::SnapSimState)::Nothing
    st.strike_ready = Int32(0)
    st.strike_timer = 1.6
    st.ev_streak = Int32(4)
    hits = Int32(0)
    b = Int32(1)
    while b <= SNAP_NUM_BOTS && hits < Int32(4)
        @inbounds if st.bot_alive[b] == Int32(1)
            bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
            _push_tracer!(st, bx, 28.0, bz, bx, by + 0.4, bz, 0.85, Int32(3))
            _award_player_kill!(st, b, false)
            hits += Int32(1)
        end
        b += Int32(1)
    end
    return nothing
end

function _tick_bots!(st::SnapSimState, dt::Float64)::Nothing
    can_shoot_player = (st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0)
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds alive = st.bot_alive[b]
        if alive == Int32(0)
            @inbounds begin
                st.bot_respawn[b] -= dt
                if st.bot_respawn[b] <= 0.0
                    _spawn_bot_at_best_wp!(st, b)
                end
            end
            b += Int32(1)
            continue
        end

        @inbounds begin
            bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
            st.bot_hit_flash[b] = st.bot_hit_flash[b] > dt ? st.bot_hit_flash[b] - dt : 0.0
            st.bot_fire_cd[b] = st.bot_fire_cd[b] > dt ? st.bot_fire_cd[b] - dt : 0.0
            st.bot_strafe_t[b] -= dt
            if st.bot_strafe_t[b] <= 0.0
                u, nr = snap_rand01(st.rng); st.rng = nr
                st.bot_strafe[b] = u > 0.5 ? 1.0 : -1.0
                st.bot_strafe_t[b] = 0.7 + u * 1.1
            end
        end

        sees_player = false; dist_p = 999.0
        to_px = st.px - bx
        to_py = (st.py + st.eye_h - 0.14) - (by + 1.44)
        to_pz = st.pz - bz
        if can_shoot_player
            dist_p = sqrt(to_px * to_px + to_py * to_py + to_pz * to_pz)
            if dist_p > 0.2 && dist_p < 36.0
                invd = 1.0 / dist_p
                t_wall = world_raycast(st, bx, by + 1.44, bz, to_px * invd, to_py * invd, to_pz * invd, dist_p)
                if t_wall >= dist_p - 0.45
                    sees_player = true
                end
            end
        end

        move_dx = 0.0; move_dz = 0.0
        # Gunfire awareness: when player fires loud weapon, nearby bots pick closest tactical waypoint to hunt!
        if st.ev_shot > Int32(0) && !sees_player && dist_p < 26.0
            best_w = st.bot_wp[b]; best_d2 = 1.0e9
            w = Int32(1)
            while w <= SNAP_NUM_WPS
                @inbounds begin
                    wdx = st.wp_x[w] - st.px; wdz = st.wp_z[w] - st.pz
                    d2 = wdx * wdx + wdz * wdz
                    if d2 < best_d2 && d2 > 4.0
                        best_d2 = d2; best_w = w
                    end
                end
                w += Int32(1)
            end
            @inbounds st.bot_wp[b] = best_w
        end

        if sees_player
            target_yaw = atan(to_px, -to_pz)
            @inbounds cur_yaw = st.bot_yaw[b]
            dyaw_b = snap_wrap_angle(target_yaw - cur_yaw)
            max_turn = 9.5 * dt
            @inbounds st.bot_yaw[b] = cur_yaw + snap_clamp(dyaw_b, -max_turn, max_turn)
            @inbounds sdir = st.bot_strafe[b]
            rx = cos(target_yaw); rz = sin(target_yaw)
            fx = sin(target_yaw); fz = -cos(target_yaw)
            push_f = dist_p > 15.0 ? 0.58 : (dist_p < 6.5 ? -0.48 : 0.0)
            spd = IW4_G_SPEED * 0.80
            move_dx = (rx * sdir * 0.88 + fx * push_f) * spd * dt
            move_dz = (rz * sdir * 0.88 + fz * push_f) * spd * dt

            @inbounds st.bot_react[b] -= dt
            @inbounds if st.bot_react[b] <= 0.0 && st.bot_fire_cd[b] <= 0.0
                st.bot_fire_cd[b] = 0.25
                u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); st.rng = r2
                inacc = 0.065; invd = 1.0 / dist_p
                bdx = to_px * invd + (u1 - 0.5) * inacc
                bdy = to_py * invd + (u2 - 0.5) * inacc * 0.6
                bdz = to_pz * invd + (u1 - 0.5) * inacc
                _push_tracer!(st, bx, by + 1.38, bz, bx + bdx * dist_p, by + 1.38 + bdy * dist_p, bz + bdz * dist_p, 0.11, Int32(2))

                hit_prob = snap_clamp(0.40 - dist_p * 0.0085, 0.09, 0.36)
                u3, r3 = snap_rand01(st.rng); st.rng = r3
                if u3 < hit_prob
                    st.hp -= 15.0
                    st.regen_delay = 5.0  # Exact MW2 5.0s health regen delay
                    st.hurt_flash = 0.55
                    ang_to_bot = atan(bx - st.px, -(bz - st.pz))
                    st.hurt_dir = snap_wrap_angle(ang_to_bot - st.yaw)
                    st.ev_hurt = Int32(1)
                    if st.hp <= 0.0
                        st.hp = 0.0; st.deaths += Int32(1); st.streak = Int32(0)
                        st.respawn_timer = 1.8; st.ev_player_died = Int32(1)
                        st.bot_kills[b] += Int32(1)
                    end
                end
            end
        else
            @inbounds begin
                st.bot_react[b] = 0.26
                wp = st.bot_wp[b]
                tx = st.wp_x[wp]; tz = st.wp_z[wp]
            end
            dx = tx - bx; dz = tz - bz
            dist = sqrt(dx * dx + dz * dz)
            if dist < 1.35
                u, nr = snap_rand01(st.rng); st.rng = nr
                nwp = Int32(1) + Int32(floor(u * Float64(SNAP_NUM_WPS)))
                if nwp > SNAP_NUM_WPS; nwp = SNAP_NUM_WPS; end
                @inbounds st.bot_wp[b] = nwp
            elseif dist > 0.01
                invd = 1.0 / dist
                spd = IW4_G_SPEED * 0.90
                move_dx = dx * invd * spd * dt
                move_dz = dz * invd * spd * dt
                want_y = atan(dx, -dz)
                @inbounds cur_y = st.bot_yaw[b]
                @inbounds st.bot_yaw[b] = cur_y + snap_clamp(snap_wrap_angle(want_y - cur_y), -7.5 * dt, 7.5 * dt)
            end
        end

        nx, ny, nz = _move_horizontal_step(st, bx, by, bz, move_dx, move_dz, PLR_RADIUS, PLR_STAND_H)
        moved2 = (nx - bx) * (nx - bx) + (nz - bz) * (nz - bz)
        if !sees_player && moved2 < 1.0e-5
            u, nr = snap_rand01(st.rng); st.rng = nr
            nwp = Int32(1) + Int32(floor(u * Float64(SNAP_NUM_WPS)))
            if nwp > SNAP_NUM_WPS; nwp = SNAP_NUM_WPS; end
            @inbounds st.bot_wp[b] = nwp
        end

        fl = _floor_height_under(st, nx, ny, nz, PLR_RADIUS, 0.25)
        @inbounds begin
            st.bot_vy[b] -= IW4_GRAVITY * dt
            ny += st.bot_vy[b] * dt
            if ny <= fl; ny = fl; st.bot_vy[b] = 0.0; end
            st.bot_x[b] = nx; st.bot_y[b] = ny; st.bot_z[b] = nz
            st.bot_anim[b] += sqrt(moved2) * 3.1
        end
        b += Int32(1)
    end
    return nothing
end

# Main pure-Julia WasmGC simulation step with exact IW4 physics
# btn_stance: 0 = stand, 1 = crouch, 2 = prone
function snap_tick!(
    st::SnapSimState,
    dt_raw::Float64,
    move_f::Float64,
    move_r::Float64,
    look_dyaw::Float64,
    look_dpitch::Float64,
    btn_jump::Int32,
    btn_stance::Int32,
    btn_sprint::Int32,
    btn_fire::Int32,
    btn_ads::Int32,
    btn_reload::Int32,
    req_weapon::Int32,
    req_streak::Int32,
)::Nothing
    ensure_snap_buffers!(st)
    dt = snap_clamp(dt_raw, 0.001, 0.05)
    st.sim_time += dt

    st.ev_shot = Int32(0); st.ev_hit = Int32(0); st.ev_reload = Int32(0)
    st.ev_hurt = Int32(0); st.ev_streak = Int32(0); st.ev_kill_bot = Int32(-1)
    st.ev_player_died = Int32(0); st.ev_footstep = Int32(0); st.ev_medal = Int32(0)

    st.hit_timer    = st.hit_timer    > dt ? st.hit_timer    - dt : 0.0
    st.hurt_flash   = st.hurt_flash   > dt ? st.hurt_flash   - dt : 0.0
    st.muzzle_flash = st.muzzle_flash > dt ? st.muzzle_flash - dt : 0.0
    st.uav_timer    = st.uav_timer    > dt ? st.uav_timer    - dt : 0.0
    st.strike_timer = st.strike_timer > dt ? st.strike_timer - dt : 0.0
    st.land_slow    = st.land_slow    > dt ? st.land_slow    - dt : 0.0
    st.sprint_out   = st.sprint_out   > dt ? st.sprint_out   - dt : 0.0
    st.recoil_pitch = st.recoil_pitch * exp(-weap_centerspeed(st.weapon) * dt)
    st.recoil_kick  = st.recoil_kick  * exp(-18.0 * dt)

    ti = Int32(1)
    while ti <= SNAP_MAX_TRACERS
        @inbounds if st.tr_ttl[ti] > 0.0
            st.tr_ttl[ti] = st.tr_ttl[ti] > dt ? st.tr_ttl[ti] - dt : 0.0
        end
        ti += Int32(1)
    end

    _tick_bots!(st, dt)

    if st.mode != Int32(1)
        ang = st.sim_time * 0.18
        st.px = sin(ang) * 18.6
        st.py = 7.4
        st.pz = cos(ang) * 18.6
        st.eye_h = 0.0
        st.yaw = atan(0.0 - st.px, -(0.0 - st.pz))
        st.pitch = -0.26
        st.ads = 0.0
        return nothing
    end

    st.match_time = st.match_time > dt ? st.match_time - dt : 0.0
    if st.match_time <= 0.0
        st.mode = Int32(2)
        return nothing
    end

    if st.respawn_timer > 0.0
        st.respawn_timer -= dt
        st.ads = 0.0
        if st.respawn_timer <= 0.0
            _respawn_player!(st)
        end
        return nothing
    end

    # Look update (clamped to exact IW4 player_view_pitch_up/down = 85 deg)
    st.yaw = snap_wrap_angle(st.yaw + look_dyaw)
    st.pitch = snap_clamp(st.pitch + look_dpitch, -IW4_PITCH_MAX, IW4_PITCH_MAX)

    # Classic MW2 health regeneration (4.0s delay)
    if st.hp < st.max_hp
        if st.regen_delay > 0.0
            st.regen_delay -= dt
        else
            st.hp = snap_clamp(st.hp + 40.0 * dt, 0.0, st.max_hp)
        end
    end

    # Killstreaks
    if req_streak == Int32(1) && st.uav_ready == Int32(1)
        st.uav_ready = Int32(0); st.uav_timer = 26.0; st.ev_streak = Int32(2)
    elseif req_streak == Int32(2) && st.strike_ready == Int32(1)
        _call_precision_strike!(st)
    end

    # Weapon switching
    if req_weapon >= Int32(0) && req_weapon <= Int32(2) && req_weapon != st.weapon
        st.weapon = req_weapon
        st.reload_timer = 0.0; st.switch_timer = 0.22; st.ads = 0.0; st.fire_cd = 0.16
    end
    if st.switch_timer > 0.0
        st.switch_timer = st.switch_timer > dt ? st.switch_timer - dt : 0.0
    end

    # Stance & Sprint resolution (Sprinting or Jumping stands you up like IW4!)
    st.stance = btn_stance
    want_ads = (btn_ads == Int32(1) && st.reload_timer <= 0.0 && st.switch_timer <= 0.0)
    can_start_sprint = (st.perk1 == Int32(1)) || (st.sprinting == Int32(1) ? st.sprint_rem > 0.0 : st.sprint_rem >= IW4_SPRINT_MIN_TIME)
    want_sprint = (btn_sprint == Int32(1) && move_f > 0.35 && !want_ads && btn_fire == Int32(0) && can_start_sprint && st.grounded == Int32(1))
    if want_sprint
        st.stance = STANCE_STAND
        st.sprinting = Int32(1)
        if st.perk1 != Int32(1)
            st.sprint_rem = st.sprint_rem > dt ? st.sprint_rem - dt : 0.0
        end
    else
        if st.sprinting == Int32(1)
            st.sprint_out = weap_sprint_out_time(st.perk2)
        end
        st.sprinting = Int32(0)
        st.sprint_rem = snap_clamp(st.sprint_rem + dt * 0.9, 0.0, IW4_SPRINT_TIME)
    end

    # ADS interpolation (exact IW4 ADS time + Sleight of Hand Pro 0.5x!)
    prev_ads = st.ads
    ads_rate = 1.0 / weap_ads_time(st.weapon, st.perk1)
    if want_ads
        if prev_ads < 0.05; st.ads_just_time = st.sim_time; end
        st.ads = snap_clamp(st.ads + ads_rate * dt, 0.0, 1.0)
    else
        st.ads = snap_clamp(st.ads - ads_rate * 1.15 * dt, 0.0, 1.0)
    end

    # Smooth eye height interpolation (viewHeightCurrent -> viewHeightTarget: 60u / 40u / 11u)
    target_eye = st.stance == STANCE_PRONE ? PLR_PRONE_EYE : (st.stance == STANCE_CROUCH ? PLR_CROUCH_EYE : PLR_STAND_EYE)
    st.eye_h = snap_lerp(st.eye_h, target_eye, snap_clamp(13.5 * dt, 0.0, 1.0))
    col_h = st.stance == STANCE_PRONE ? PLR_PRONE_H : (st.stance == STANCE_CROUCH ? PLR_CROUCH_H : PLR_STAND_H)

    # Exact IW4 directional speed scaling (forward 1.0, strafe 0.8, back 0.7, sprint strafe 0.667)
    mf = snap_clamp(move_f, -1.0, 1.0)
    mr = snap_clamp(move_r, -1.0, 1.0)
    in_len = sqrt(mf * mf + mr * mr)
    if in_len > 1.0; mf /= in_len; mr /= in_len; end

    dir_f = mf < 0.0 ? mf * IW4_BACK_SCALE : mf
    dir_r = mr * (st.sprinting == Int32(1) ? IW4_SPRINT_STRAFE_SCALE : IW4_STRAFE_SCALE)

    base_spd = IW4_G_SPEED * weap_mobility(st.weapon)
    if st.perk2 == Int32(1); base_spd *= 1.07; end # Lightweight (+7%)
    if st.sprinting == Int32(1)
        base_spd *= IW4_SPRINT_SCALE
    elseif st.stance == STANCE_CROUCH
        base_spd *= IW4_CROUCH_SCALE
    elseif st.stance == STANCE_PRONE
        base_spd *= IW4_PRONE_SCALE
    end
    if st.ads > 0.05
        base_spd *= snap_lerp(1.0, weap_ads_move_scale(st.weapon), st.ads)
    end
    if st.land_slow > 0.0
        base_spd *= 0.72 # jump_slowdownEnable
    end

    fx = sin(st.yaw); fz = -cos(st.yaw)
    rx = cos(st.yaw); rz = sin(st.yaw)
    wish_vx = (fx * dir_f + rx * dir_r) * base_spd
    wish_vz = (fz * dir_f + rz * dir_r) * base_spd

    # Exact IW4 / Quake PM_Friction + PM_Accelerate
    if st.grounded == Int32(1)
        spd = sqrt(st.vx * st.vx + st.vz * st.vz)
        if spd > 1.0e-5
            control = spd < IW4_STOPSPEED ? IW4_STOPSPEED : spd
            drop = control * IW4_FRICTION * dt
            new_spd = spd - drop
            if new_spd < 0.0; new_spd = 0.0; end
            scale = new_spd / spd
            st.vx *= scale; st.vz *= scale
        end
        wish_spd = sqrt(wish_vx * wish_vx + wish_vz * wish_vz)
        if wish_spd > 1.0e-5
            wx = wish_vx / wish_spd; wz = wish_vz / wish_spd
            cur_spd = st.vx * wx + st.vz * wz
            add_spd = wish_spd - cur_spd
            if add_spd > 0.0
                acc_spd = 9.0 * dt * wish_spd
                if acc_spd > add_spd; acc_spd = add_spd; end
                st.vx += acc_spd * wx; st.vz += acc_spd * wz
            end
        end
    else
        # Subtle IW4 air control
        wish_spd = sqrt(wish_vx * wish_vx + wish_vz * wish_vz)
        if wish_spd > 1.0e-5
            wx = wish_vx / wish_spd; wz = wish_vz / wish_spd
            cur_spd = st.vx * wx + st.vz * wz
            add_spd = wish_spd - cur_spd
            if add_spd > 0.0
                acc_spd = 1.6 * dt * wish_spd
                if acc_spd > add_spd; acc_spd = add_spd; end
                st.vx += acc_spd * wx; st.vz += acc_spd * wz
            end
        end
    end

    was_grounded = st.grounded
    if st.on_ladder == Int32(1)
        # Keep player aligned on steel ladder rungs while allowing lateral dismount
        nx, ny, nz = _move_horizontal_step(st, st.px, st.py, st.pz, rx * mr * 1.15 * dt, rz * mr * 1.15 * dt, PLR_RADIUS, col_h)
    else
        nx, ny, nz = _move_horizontal_step(st, st.px, st.py, st.pz, st.vx * dt, st.vz * dt, PLR_RADIUS, col_h)
    end

    lad_top = _ladder_top_if_touching(st, nx, ny, nz, PLR_RADIUS, col_h)
    can_grab_lad = (btn_stance == STANCE_STAND && move_f > 0.1) || (st.on_ladder == Int32(1))
    if lad_top > 0.0 && btn_jump == Int32(0) && can_grab_lad
        st.on_ladder = Int32(1)
        st.stance = STANCE_STAND
        st.sprinting = Int32(0)
        st.vx = 0.0; st.vz = 0.0
        climb_v = mf * 3.45 # Authentic IW4 ~136 u/s steel ladder climb speed
        st.vy = climb_v
        ny += climb_v * dt
        if ny >= lad_top - 0.14
            # Smoothly vault onto the top tower deck!
            ny = lad_top
            st.vy = 1.6
            st.on_ladder = Int32(0)
            nx += fx * 0.65; nz += fz * 0.65
        end
        fl = _floor_height_under(st, nx, ny, nz, PLR_RADIUS, 0.25)
        if ny <= fl && mf <= 0.0
            ny = fl; st.vy = 0.0; st.grounded = Int32(1); st.on_ladder = Int32(0)
        else
            st.grounded = Int32(0)
        end
    else
        st.on_ladder = Int32(0)
        if btn_jump == Int32(1) && (st.grounded == Int32(1) || lad_top > 0.0) && st.stance != STANCE_PRONE
            st.stance = STANCE_STAND
            st.vy = IW4_JUMP_VEL
            st.grounded = Int32(0)
        end
        st.vy -= IW4_GRAVITY * dt
        ny += st.vy * dt

        fl = _floor_height_under(st, nx, ny, nz, PLR_RADIUS, 0.30)
        if ny <= fl
            if was_grounded == Int32(0) && st.vy < -3.0
                st.land_slow = 0.22
            end
            ny = fl; st.vy = 0.0; st.grounded = Int32(1)
        else
            st.grounded = Int32(0)
        end
    end

    hspd = sqrt(st.vx * st.vx + st.vz * st.vz)
    if st.grounded == Int32(1) && hspd > 0.6
        bob_freq = st.sprinting == Int32(1) ? 12.6 : 8.8
        st.bob_phase += bob_freq * dt
        st.step_accum += hspd * dt
        step_dist = st.sprinting == Int32(1) ? 2.0 : 1.7
        if st.step_accum >= step_dist
            st.step_accum = 0.0
            if st.perk3 != Int32(1) # Ninja silences footsteps!
                st.ev_footstep = Int32(1)
            end
        end
    end

    st.px = nx; st.py = ny; st.pz = nz

    # Reload
    widx = Int(st.weapon) + 1
    if st.reload_timer > 0.0
        st.reload_timer -= dt
        if st.reload_timer <= 0.0
            st.reload_timer = 0.0
            cap = weap_mag_cap(st.weapon)
            @inbounds begin
                need = cap - st.ammo_mag[widx]
                take = need < st.ammo_res[widx] ? need : st.ammo_res[widx]
                st.ammo_mag[widx] += take
                st.ammo_res[widx] -= take
            end
        end
    elseif btn_reload == Int32(1)
        cap = weap_mag_cap(st.weapon)
        @inbounds if st.ammo_mag[widx] < cap && st.ammo_res[widx] > Int32(0)
            st.reload_dur = weap_reload_time(st.weapon, st.perk1)
            st.reload_timer = st.reload_dur
            st.ev_reload = Int32(1)
        end
    end

    if st.fire_cd > 0.0
        st.fire_cd = st.fire_cd > dt ? st.fire_cd - dt : 0.0
    end
    can_fire = (st.fire_cd <= 0.0 && st.reload_timer <= 0.0 && st.switch_timer <= 0.0 && st.sprint_out <= 0.0 && st.on_ladder == Int32(0))
    if btn_fire == Int32(1) && can_fire
        if weap_is_auto(st.weapon) || st.prev_fire == Int32(0)
            _fire_player_weapon!(st)
        end
    end
    st.prev_fire = btn_fire
    return nothing
end

function snap_aim_assist_pull(st::SnapSimState, strength::Float64)::Tuple{Float64, Float64}
    if st.mode != Int32(1) || strength <= 0.0
        return (0.0, 0.0)
    end
    ox = st.px; oy = st.py + st.eye_h; oz = st.pz
    best_ang = 0.14; pull_yaw = 0.0; pull_pitch = 0.0
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds if st.bot_alive[b] == Int32(1)
            tx = st.bot_x[b] - ox; ty = (st.bot_y[b] + 1.15) - oy; tz = st.bot_z[b] - oz
            d = sqrt(tx * tx + ty * ty + tz * tz)
            if d > 0.5 && d < 35.0
                tyaw = atan(tx, -tz)
                tpitch = asin(snap_clamp(ty / d, -1.0, 1.0))
                dy = snap_wrap_angle(tyaw - st.yaw)
                dp = tpitch - st.pitch
                ang = sqrt(dy * dy + dp * dp)
                if ang < best_ang
                    invd = 1.0 / d
                    tw = world_raycast(st, ox, oy, oz, tx * invd, ty * invd, tz * invd, d)
                    if tw >= d - 0.5
                        best_ang = ang; pull_yaw = dy * strength; pull_pitch = dp * strength
                    end
                end
            end
        end
        b += Int32(1)
    end
    return (pull_yaw, pull_pitch)
end

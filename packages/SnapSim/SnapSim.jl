# SnapSim.jl - Pure-Julia WasmGC FPS Simulation Engine (play.snapshot.show)
# Literal 2009 IW4 / Xbox 360 physics, movement, stances, weapon stats, perks & vertical FFA bots.
# World unit conversion: 1 IW4 unit = 1 inch = 0.0254 m.

const IW4_U = 0.0254

const SNAP_MAX_BRUSHES = Int32(192)
const SNAP_NUM_BOTS    = Int32(6)
const SNAP_NUM_WPS     = Int32(30)
const SNAP_WP_MAX_DEG  = Int32(4)
const SNAP_MAX_TRACERS = Int32(20)

# Weapon IDs (exact 2009 IW4 datamined stats)
const WEAP_CARBINE = Int32(0)  # M4-09 (M4A1 spec: 857 RPM, 30-20 dmg, 0.25s ADS, 95% mob)
const WEAP_SNIPER  = Int32(1)  # INT-338 (Intervention spec: 65 RPM, 70-70 dmg 1.5x chest/head, 0.40s ADS, 100% mob)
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
const IW4_FALL_MIN_H            = 3.25                   # bg_fallDamageMinHeight (~128 u)
const IW4_FALL_MAX_H            = 7.62                   # bg_fallDamageMaxHeight (300 u)
const IW4_BREATH_MAX            = 3.5                    # hold breath max duration (s)
const IW4_UAV_SWEEP_PERIOD      = 3.5                    # UAV radar sweep interval (s)
const ARENA_LIMIT               = 19.2

# Stance enum: 0 = Standing, 1 = Crouching, 2 = Prone
const STANCE_STAND  = Int32(0)
const STANCE_CROUCH = Int32(1)
const STANCE_PRONE  = Int32(2)

# Perks (functional IW4 defaults)
# perk1: 0 = Sleight of Hand Pro (0.5x ADS + 0.5x reload), 1 = Marathon (unlimited sprint + fall mitigation)
# perk2: 0 = Stopping Power (1.4x bullet dmg), 1 = Lightweight (1.07x move speed + fall mitigation)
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
    coyote_t::Float64
    jump_buf_t::Float64
    prev_jump::Int32

    # Round 1: Unified recoil yaw, authoritative sniper sway, hold breath & fall punch
    recoil_yaw::Float64
    sway_yaw::Float64
    sway_pitch::Float64
    breath_timer::Float64
    breath_cooldown::Float64
    fall_punch::Float64

    # Round 1: Discrete timed mantle state & fall/jump mechanics
    mantle_t::Float64
    mantle_dur::Float64
    mantle_x0::Float64
    mantle_y0::Float64
    mantle_z0::Float64
    mantle_x1::Float64
    mantle_y1::Float64
    mantle_z1::Float64
    air_peak_y::Float64
    jump_fatigue::Float64

    # Round 1: Authentic MW2 radar sweep + unsuppressed fire pings
    uav_sweep_phase::Float64
    bot_fire_ping::Vector{Float64}
    bot_uav_x::Vector{Float64}
    bot_uav_y::Vector{Float64}
    bot_uav_z::Vector{Float64}
    bot_uav_age::Vector{Float64}

    # Round 1: Delayed sky-occluded Precision Airstrike
    strike_x::Float64
    strike_z::Float64
    strike_blasts_left::Int32
    strike_blast_cd::Float64
    ev_strike_launch::Int32
    ev_strike_impact::Int32

    # Round 1: True vertical FFA bot combat & navgraph state
    ev_bot_shot::Int32
    bot_kill_killer::Int32
    bot_kill_victim::Int32
    wp_adj::Vector{Int32}
    wp_deg::Vector{Int32}
    wp_ladder::Vector{Int32}
    bot_on_ladder::Vector{Int32}
    bot_prev_wp::Vector{Int32}
    bot_target::Vector{Int32}
    bot_stuck_t::Vector{Float64}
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
        0.0, 0.0, Int32(0),
        # Round 1 fields
        0.0, 0.0, 0.0, IW4_BREATH_MAX, 0.0, 0.0,
        0.0, 0.24, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
        0.0, Float64[], Float64[], Float64[], Float64[], Float64[],
        0.0, 0.0, Int32(0), 0.0, Int32(0), Int32(0),
        Int32(0), Int32(-1), Int32(-1), Int32[], Int32[], Int32[], Int32[], Int32[], Int32[], Float64[],
    )
end

# Exact IW4 weapon specifications (Marvel4 / Den Kirson datamined MW2 tables)
@inline function weap_mag_cap(w::Int32)::Int32
    if w == WEAP_SNIPER
        return Int32(5)   # Intervention: 5-round .408 CheyTac box mag
    elseif w == WEAP_SMG
        return Int32(32)  # UMP45: 32-round mag
    end
    return Int32(30)      # M4A1: 30-round STANAG mag
end

@inline function weap_reserve_cap(w::Int32)::Int32
    if w == WEAP_SNIPER
        return Int32(25)
    elseif w == WEAP_SMG
        return Int32(96)
    end
    return Int32(120)
end

@inline function weap_fire_interval(w::Int32)::Float64
    if w == WEAP_SNIPER
        return 0.92   # Intervention: ~65 RPM bolt cycle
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
#               6=Olive Crate, 7=Climbable Steel Ladder (non-blocking climb volume), 8=Blue Container,
#               9=Invisible Solid Prop Collider (visualized by oilyard_props.snapmesh)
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
    # Both central refinery smokestacks (1:1 parity with oilyard_props.snapmesh!)
    _add_brush!(st, -1.05, 9.80, -1.05, 0.60, 9.80, 0.60, Int32(9)) # Main rusted smokestack (y=0..19.6m)
    _add_brush!(st,  1.25, 7.35, -1.25, 0.32, 4.85, 0.32, Int32(9)) # Secondary steel exhaust stack (y=2.5..12.2m)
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
    # North Blue Container Climb Crate (exact 1:1 parity with oilyard_props.snapmesh!)
    _add_brush!(st, -12.05, 0.66, -3.60, 0.70, 0.66, 1.15, Int32(6))
    # South HOLLOW Walk-Through Blue Shipping Container (x=-14.2, z in [1.2, 7.6]: left wall + right wall + roof!)
    _add_brush!(st, -15.55, 1.32, 4.4, 0.16, 1.32, 3.2, Int32(8)) # West wall
    _add_brush!(st, -12.85, 1.32, 4.4, 0.16, 1.32, 3.2, Int32(8)) # East wall
    _add_brush!(st, -14.20, 2.52, 4.4, 1.50, 0.14, 3.2, Int32(8)) # Roof (2.38m interior walk-through clearance!)
    # SW Loading Dock protected spawn container + barrier crates
    _add_brush!(st, -13.6, 1.32, 14.8, 3.6, 1.32, 1.35, Int32(6))
    _add_brush!(st, -16.8, 0.61, 10.6, 1.2, 0.61, 0.85, Int32(2))
    _add_brush!(st, -10.5, 0.61,  1.2, 0.65, 0.61, 1.85, Int32(2))

    # =========================================================================
    # ZONE 6, 7 & 8: SOUTH GENERATORS, HOLLOW CONTROL ROOM & MAINTENANCE
    # =========================================================================
    # Generators (climbable machinery housing south-west of tower)
    _add_brush!(st, -5.4, 0.92, 10.2, 2.1, 0.92, 1.35, Int32(5))
    _add_brush!(st, -5.4, 0.44,  8.3, 1.2, 0.44, 0.65, Int32(6)) # Step crate onto Generators
    # Hollow Control Room (exact 1:1 Blender parity: open N doorway, E doorway, W firing window + roof)
    _add_brush!(st,  0.20,  1.22, 12.93, 2.10,  1.22,  0.12, Int32(2)) # South wall
    _add_brush!(st, -1.375, 1.22,  9.87, 0.525, 1.22,  0.12, Int32(2)) # North wall west pier
    _add_brush!(st,  1.375, 1.22,  9.87, 0.925, 1.22,  0.12, Int32(2)) # North wall east pier
    _add_brush!(st, -0.20,  2.30,  9.87, 0.65,  0.14,  0.12, Int32(2)) # North door lintel
    _add_brush!(st,  2.18,  1.22, 10.37, 0.12,  1.22,  0.38, Int32(2)) # East wall north pier
    _add_brush!(st,  2.18,  1.22, 12.43, 0.12,  1.22,  0.38, Int32(2)) # East wall south pier
    _add_brush!(st,  2.18,  2.30, 11.40, 0.12,  0.14,  0.65, Int32(2)) # East door lintel
    _add_brush!(st, -1.78,  1.22, 10.32, 0.12,  1.22,  0.33, Int32(2)) # West wall north pier
    _add_brush!(st, -1.78,  1.22, 12.48, 0.12,  1.22,  0.33, Int32(2)) # West wall south pier
    _add_brush!(st, -1.78,  0.525,11.40, 0.12,  0.525, 0.75, Int32(2)) # West window sill
    _add_brush!(st, -1.78,  2.20, 11.40, 0.12,  0.24,  0.75, Int32(2)) # West window lintel
    _add_brush!(st,  0.20,  2.51, 11.40, 2.22,  0.11,  1.77, Int32(5)) # Roof slab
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
    # ZONE 10, 11 & 12: EAST RED CONTAINERS, HOLLOW COMMS SHACK & NE FRONT GATE
    # =========================================================================
    # Red Shipping Container (East lane, climbable via olive crate step!)
    _add_brush!(st, 14.6, 1.32,  1.8, 1.45, 1.32, 3.6, Int32(3))
    _add_brush!(st, 12.6, 0.61,  1.8, 0.65, 0.61, 1.25, Int32(6)) # Peek/climb crate into Maintenance
    # Hollow Comms Shack (exact 1:1 Blender parity: open W doorway, N doorway, S firing window + roof)
    _add_brush!(st, 15.08,  1.47, -7.80, 0.12,  1.47,  1.65, Int32(2)) # East wall
    _add_brush!(st, 10.92,  1.47, -8.90, 0.12,  1.47,  0.55, Int32(2)) # West wall north pier
    _add_brush!(st, 10.92,  1.47, -6.60, 0.12,  1.47,  0.45, Int32(2)) # West wall south pier
    _add_brush!(st, 10.92,  2.57, -7.70, 0.12,  0.37,  0.65, Int32(2)) # West door lintel
    _add_brush!(st, 11.695, 1.47, -9.33, 0.655, 1.47,  0.12, Int32(2)) # North wall west pier
    _add_brush!(st, 14.305, 1.47, -9.33, 0.655, 1.47,  0.12, Int32(2)) # North wall east pier
    _add_brush!(st, 13.00,  2.57, -9.33, 0.65,  0.37,  0.12, Int32(2)) # North door lintel
    _add_brush!(st, 11.645, 1.47, -6.27, 0.605, 1.47,  0.12, Int32(2)) # South wall west pier
    _add_brush!(st, 14.355, 1.47, -6.27, 0.605, 1.47,  0.12, Int32(2)) # South wall east pier
    _add_brush!(st, 13.00,  0.525,-6.27, 0.75,  0.525, 0.12, Int32(2)) # South window sill
    _add_brush!(st, 13.00,  2.47, -6.27, 0.75,  0.47,  0.12, Int32(2)) # South window lintel
    _add_brush!(st, 13.00,  3.04, -7.80, 2.32,  0.12,  1.77, Int32(5)) # Roof slab
    # NE Front Gate open spawn barriers + north-center cover
    _add_brush!(st, 15.2, 0.61, -15.2, 1.8, 0.61, 0.55, Int32(2))
    _add_brush!(st,  6.8, 0.61,  -8.2, 1.3, 0.61, 0.65, Int32(2))
    _add_brush!(st, -6.8, 0.61,  -7.8, 1.1, 0.61, 1.10, Int32(6))

    # =========================================================================
    # TACTICAL COVER PROP COLLIDERS (1:1 PARITY WITH oilyard_props.snapmesh)
    # =========================================================================
    # 4 Sandbag barricades
    _add_brush!(st, 15.2, 0.26, -14.3, 1.12, 0.26, 0.24, Int32(9))
    _add_brush!(st, -9.6, 0.26,   1.2, 0.24, 0.26, 0.86, Int32(9))
    _add_brush!(st,  6.8, 0.26,  -7.3, 0.86, 0.26, 0.24, Int32(9))
    _add_brush!(st, -2.2, 0.26,   4.1, 0.86, 0.26, 0.24, Int32(9))

    # 7 Ribbed 55-Gallon Oil Drums (all 4 clusters)
    _add_brush!(st,  -8.6, 0.46,   5.4, 0.31, 0.46, 0.31, Int32(9))
    _add_brush!(st,  -7.8, 0.46,   5.9, 0.31, 0.46, 0.31, Int32(9))
    _add_brush!(st,   7.6, 0.46,  -4.4, 0.31, 0.46, 0.31, Int32(9))
    _add_brush!(st,   8.4, 0.46,  -4.8, 0.31, 0.46, 0.31, Int32(9))
    _add_brush!(st,   9.5, 0.46,   8.6, 0.31, 0.46, 0.31, Int32(9))
    _add_brush!(st,  10.3, 0.46,   8.2, 0.31, 0.46, 0.31, Int32(9))
    _add_brush!(st, -11.2, 0.46, -10.2, 0.31, 0.46, 0.31, Int32(9))

    # 3 Wooden Industrial Cable Spools
    _add_brush!(st, -11.2, 0.46,   8.2, 0.62, 0.46, 0.62, Int32(9))
    _add_brush!(st,  10.6, 0.46,  -2.5, 0.62, 0.46, 0.62, Int32(9))
    _add_brush!(st,  -3.8, 0.46, -15.4, 0.62, 0.46, 0.62, Int32(9))
    return nothing
end

@inline function _wp_link_one!(st::SnapSimState, a::Int32, b::Int32)::Nothing
    @inbounds deg = st.wp_deg[a]
    if deg >= SNAP_WP_MAX_DEG
        return nothing
    end
    base = (a - Int32(1)) * SNAP_WP_MAX_DEG
    @inbounds begin
        st.wp_adj[base + deg + Int32(1)] = b
        st.wp_deg[a] = deg + Int32(1)
    end
    return nothing
end

@inline function _wp_link!(st::SnapSimState, a::Int32, b::Int32)::Nothing
    _wp_link_one!(st, a, b)
    _wp_link_one!(st, b, a)
    return nothing
end

function _build_waypoints!(st::SnapSimState)::Nothing
    wx = st.wp_x; wy = st.wp_y; wz = st.wp_z
    wl = st.wp_ladder
    i = Int32(1)
    while i <= SNAP_NUM_WPS
        @inbounds st.wp_deg[i] = Int32(0)
        @inbounds wl[i] = Int32(0)
        i += Int32(1)
    end
    j = Int32(1)
    tot = SNAP_NUM_WPS * SNAP_WP_MAX_DEG
    while j <= tot
        @inbounds st.wp_adj[j] = Int32(0)
        j += Int32(1)
    end

    @inbounds begin
        # Ground Ring & Mid Lanes (1..16)
        wx[1]  = -15.0; wy[1]  = 0.42; wz[1]  =  -7.75  # NW Oil Derrick pipe foot
        wx[2]  = -14.2; wy[2]  = 0.0;  wz[2]  =   4.4  # Inside Hollow South Blue Container
        wx[3]  = -16.5; wy[3]  = 0.0;  wz[3]  =  17.5  # SW Loading Dock
        wx[4]  =  -8.5; wy[4]  = 0.0;  wz[4]  =  15.5  # South-West lane
        wx[5]  =   0.2; wy[5]  = 0.0;  wz[5]  =  16.8  # South behind Control Room
        wx[6]  =   8.2; wy[6]  = 0.0;  wz[6]  =  17.4  # SE Fuel Depot South
        wx[7]  =  17.6; wy[7]  = 0.0;  wz[7]  =   7.8  # East lane South
        wx[8]  =  17.4; wy[8]  = 0.0;  wz[8]  =  -3.5  # East lane North
        wx[9]  =  16.8; wy[9]  = 0.0;  wz[9]  = -17.2  # NE Front Gate
        wx[10] =   6.5; wy[10] = 0.0;  wz[10] = -16.8  # North Pipeline East ground
        wx[11] =  -6.5; wy[11] = 0.0;  wz[11] = -16.8  # North Pipeline West ground
        wx[12] =  -9.4; wy[12] = 0.0;  wz[12] =  -2.2  # West Mid Yard
        wx[13] =   9.2; wy[13] = 0.0;  wz[13] =  -2.2  # East Mid Yard
        wx[14] =   7.8; wy[14] = 0.0;  wz[14] =   6.2  # Maintenance
        wx[15] =  -9.2; wy[15] = 0.0;  wz[15] =   6.8  # Generators West
        wx[16] =   0.0; wy[16] = 0.0;  wz[16] =  -6.8  # North of Tower ground

        # Ladder Bases, Multi-Tier Tower Decks, Elevated Pipes, Containers & Hollow Rooms (17..30)
        wx[17] =   0.0; wy[17] = 0.0;  wz[17] =   4.3  # South Main Tower Ladder Base
        wl[17] = Int32(1)
        wx[18] =   4.3; wy[18] = 0.0;  wz[18] =   1.6  # East Side Ladder Base
        wl[18] = Int32(2)
        wx[19] =   0.0; wy[19] = 2.55; wz[19] =   2.2  # Mid Tower Deck South (Ladder 1)
        wl[19] = Int32(1)
        wx[20] =   2.2; wy[20] = 2.55; wz[20] =   1.6  # Mid Tower Deck East (Ladder 2)
        wl[20] = Int32(2)
        wx[21] =  -2.3; wy[21] = 2.55; wz[21] =   0.0  # Mid Tower Deck West (West Pipe top)
        wx[22] =   0.0; wy[22] = 2.55; wz[22] =  -2.3  # Mid Tower Deck North (North Pipeline bridge)
        wx[23] =   0.0; wy[23] = 5.35; wz[23] =   1.9  # Top Tower Sniper Nest South (Ladder 1)
        wl[23] = Int32(1)
        wx[24] =   1.5; wy[24] = 5.35; wz[24] =   0.6  # Top Tower Sniper Nest East
        wx[25] =   0.0; wy[25] = 2.55; wz[25] = -12.8  # North Elevated Pipeline Center
        wx[26] =  -8.5; wy[26] = 2.55; wz[26] = -12.8  # North Elevated Pipeline West
        wx[27] = -14.8; wy[27] = 2.45; wz[27] = -14.8  # NW Oil Derrick Elevated Deck
        wx[28] =  -8.55; wy[28] = 0.42; wz[28] =   0.0  # West Exhaust Pipe Ramp Foot
        wx[29] =   0.2; wy[29] = 0.0;  wz[29] =  11.4  # Inside Hollow Control Room
        wx[30] =  13.0; wy[30] = 0.0;  wz[30] =  -7.8  # Inside Hollow Comms Shack
    end

    # Ground perimeter & lane links
    _wp_link!(st, Int32(1),  Int32(12))
    _wp_link!(st, Int32(1),  Int32(27))  # NW pipe climb up/down to Derrick!
    _wp_link!(st, Int32(2),  Int32(15))
    _wp_link!(st, Int32(2),  Int32(3))
    _wp_link!(st, Int32(3),  Int32(4))
    _wp_link!(st, Int32(4),  Int32(5))
    _wp_link!(st, Int32(4),  Int32(15))
    _wp_link!(st, Int32(5),  Int32(6))
    _wp_link!(st, Int32(6),  Int32(7))
    _wp_link!(st, Int32(6),  Int32(14))
    _wp_link!(st, Int32(7),  Int32(8))
    _wp_link!(st, Int32(7),  Int32(14))
    _wp_link!(st, Int32(8),  Int32(9))
    _wp_link!(st, Int32(8),  Int32(13))
    _wp_link!(st, Int32(9),  Int32(10))
    _wp_link!(st, Int32(9),  Int32(30))  # Comms Shack North doorway
    _wp_link!(st, Int32(10), Int32(11))
    _wp_link!(st, Int32(10), Int32(16))
    _wp_link!(st, Int32(11), Int32(16))
    _wp_link!(st, Int32(11), Int32(1))
    _wp_link!(st, Int32(12), Int32(16))
    _wp_link!(st, Int32(12), Int32(28))  # West Exhaust Pipe Foot
    _wp_link!(st, Int32(13), Int32(18))  # To East Ladder Base
    _wp_link!(st, Int32(13), Int32(30))  # Comms Shack West doorway
    _wp_link!(st, Int32(14), Int32(18))
    _wp_link!(st, Int32(14), Int32(29))  # Control Room East doorway
    _wp_link!(st, Int32(15), Int32(17))
    _wp_link!(st, Int32(17), Int32(29))  # Control Room North doorway
    _wp_link!(st, Int32(17), Int32(18))

    # Vertical Tower Ladders & Multi-Tier High Ground Links
    _wp_link!(st, Int32(17), Int32(19))  # South Ladder: Ground <-> Mid Deck
    _wp_link!(st, Int32(19), Int32(23))  # South Ladder: Mid Deck <-> Top Sniper Nest!
    _wp_link!(st, Int32(18), Int32(20))  # East Ladder: Ground <-> Mid Deck
    _wp_link!(st, Int32(19), Int32(20))  # Mid Deck South <-> East
    _wp_link!(st, Int32(19), Int32(21))  # Mid Deck South <-> West
    _wp_link!(st, Int32(20), Int32(22))  # Mid Deck East <-> North
    _wp_link!(st, Int32(21), Int32(28))  # West Exhaust Pipe Ramp!
    _wp_link!(st, Int32(21), Int32(22))  # Mid Deck West <-> North
    _wp_link!(st, Int32(23), Int32(24))  # Top Sniper Nest Patrol
    _wp_link!(st, Int32(22), Int32(25))  # North Pipeline Connector Bridge!
    _wp_link!(st, Int32(25), Int32(26))  # North Elevated Pipeline Run
    _wp_link!(st, Int32(26), Int32(27))  # North Pipeline <-> NW Oil Derrick Deck!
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

function _has_los(st::SnapSimState, x0::Float64, y0::Float64, z0::Float64, x1::Float64, y1::Float64, z1::Float64)::Bool
    dx = x1 - x0; dy = y1 - y0; dz = z1 - z0
    d = sqrt(dx * dx + dy * dy + dz * dz)
    if d < 0.25
        return true
    end
    invd = 1.0 / d
    tw = world_raycast(st, x0, y0, z0, dx * invd, dy * invd, dz * invd, d)
    return tw >= (d - 0.40)
end

# Distance + Line-of-Sight safe spawn waypoint selection (used by BOTH player and bots!)
function _pick_safe_spawn_wp(st::SnapSimState, ignore_bot::Int32, check_player::Bool)::Int32
    best_wp = Int32(1)
    best_score = -1.0e12
    # Candidate spawn nodes: ground perimeter & mid lanes (1..16) plus NW derrick (27)
    cand_idx = Int32(1)
    while cand_idx <= Int32(17)
        w = cand_idx <= Int32(16) ? cand_idx : Int32(27)
        @inbounds begin
            wx = st.wp_x[w]; wy = st.wp_y[w]; wz = st.wp_z[w]
        end
        min_d2 = 1.0e9
        seen_by_enemy = false

        if check_player && st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0
            dx = st.px - wx; dy = st.py - wy; dz = st.pz - wz
            d2 = dx * dx + dy * dy + dz * dz
            if d2 < min_d2; min_d2 = d2; end
            if d2 < 1024.0 && _has_los(st, wx, wy + 1.45, wz, st.px, st.py + st.eye_h, st.pz)
                seen_by_enemy = true
            end
        end

        k = Int32(1)
        while k <= SNAP_NUM_BOTS
            if k != ignore_bot
                @inbounds if st.bot_alive[k] == Int32(1)
                    bx = st.bot_x[k]; by = st.bot_y[k]; bz = st.bot_z[k]
                    dx = bx - wx; dy = by - wy; dz = bz - wz
                    d2 = dx * dx + dy * dy + dz * dz
                    if d2 < min_d2; min_d2 = d2; end
                    if !seen_by_enemy && d2 < 1024.0 && _has_los(st, wx, wy + 1.45, wz, bx, by + 1.45, bz)
                        seen_by_enemy = true
                    end
                end
            end
            k += Int32(1)
        end

        u, nr = snap_rand01(st.rng); st.rng = nr
        dist_term = min_d2 > 450.0 ? 450.0 : min_d2
        los_bonus = seen_by_enemy ? -1000.0 : 500.0
        score = dist_term + los_bonus + u * 35.0
        if score > best_score
            best_score = score
            best_wp = w
        end
        cand_idx += Int32(1)
    end
    return best_wp
end

function _pick_next_nav_wp(st::SnapSimState, cur_wp::Int32, prev_wp::Int32)::Int32
    @inbounds deg = st.wp_deg[cur_wp]
    if deg <= Int32(0)
        u, nr = snap_rand01(st.rng); st.rng = nr
        nwp = Int32(1) + Int32(floor(u * Float64(SNAP_NUM_WPS)))
        if nwp > SNAP_NUM_WPS; nwp = SNAP_NUM_WPS; end
        return nwp
    end
    base = (cur_wp - Int32(1)) * SNAP_WP_MAX_DEG
    # Prefer a neighbor != prev_wp so bots keep flowing through lanes & up ladders/pipes
    u, nr = snap_rand01(st.rng); st.rng = nr
    start_k = Int32(1) + Int32(floor(u * Float64(deg)))
    if start_k > deg; start_k = deg; end
    tries = Int32(0)
    k = start_k
    while tries < deg
        @inbounds cand = st.wp_adj[base + k]
        if cand > Int32(0) && (cand != prev_wp || deg == Int32(1))
            return cand
        end
        k += Int32(1)
        if k > deg; k = Int32(1); end
        tries += Int32(1)
    end
    @inbounds return st.wp_adj[base + Int32(1)]
end

function _spawn_bot_at_best_wp!(st::SnapSimState, idx::Int32)::Nothing
    best_wp = _pick_safe_spawn_wp(st, idx, true)
    next_wp = _pick_next_nav_wp(st, best_wp, Int32(0))
    @inbounds begin
        st.bot_x[idx] = st.wp_x[best_wp]
        st.bot_y[idx] = st.wp_y[best_wp]
        st.bot_z[idx] = st.wp_z[best_wp]
        st.bot_vy[idx] = 0.0
        st.bot_yaw[idx] = atan(0.0 - st.bot_x[idx], -(0.0 - st.bot_z[idx]))
        st.bot_hp[idx] = 100.0
        st.bot_alive[idx] = Int32(1)
        st.bot_respawn[idx] = 0.0
        st.bot_wp[idx] = next_wp
        st.bot_prev_wp[idx] = best_wp
        st.bot_on_ladder[idx] = Int32(0)
        st.bot_target[idx] = Int32(-1)
        st.bot_stuck_t[idx] = 0.0
        st.bot_fire_cd[idx] = 0.45
        st.bot_react[idx] = 0.28
        st.bot_strafe[idx] = (idx & Int32(1)) == Int32(0) ? 1.0 : -1.0
        st.bot_strafe_t[idx] = 1.2
        st.bot_hit_flash[idx] = 0.0
        st.bot_fire_ping[idx] = 0.0
        st.bot_uav_age[idx] = 99.0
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

    nw = Int(SNAP_NUM_WPS)
    st.wp_x      = zeros(Float64, nw)
    st.wp_y      = zeros(Float64, nw)
    st.wp_z      = zeros(Float64, nw)
    st.wp_adj    = zeros(Int32, nw * Int(SNAP_WP_MAX_DEG))
    st.wp_deg    = zeros(Int32, nw)
    st.wp_ladder = zeros(Int32, nw)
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

    st.bot_fire_ping = zeros(Float64, nb)
    st.bot_uav_x     = zeros(Float64, nb)
    st.bot_uav_y     = zeros(Float64, nb)
    st.bot_uav_z     = zeros(Float64, nb)
    st.bot_uav_age   = zeros(Float64, nb)
    st.bot_on_ladder = zeros(Int32, nb)
    st.bot_prev_wp   = zeros(Int32, nb)
    st.bot_target    = zeros(Int32, nb)
    st.bot_stuck_t   = zeros(Float64, nb)

    i = Int32(1)
    while i <= SNAP_NUM_BOTS
        @inbounds begin
            st.bot_team[i] = Int32(1)
            st.bot_uav_age[i] = 99.0
            st.bot_target[i] = Int32(-1)
        end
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

# Checks specifically for overhead ceilings/lintels (bottom above y + 0.35m) so ground-level side props
# never falsely force a standing player into crouch/prone.
function _has_overhead_ceiling(st::SnapSimState, x::Float64, y::Float64, z::Float64, r::Float64, h::Float64)::Bool
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == Int32(7)
            i += Int32(1); continue
        end
        @inbounds begin
            cy = st.b_cy[i]; hy = st.b_hy[i]
            bot = cy - hy
            if bot > y + 0.35 && bot < y + h
                if aabb_overlap(x, y + 0.35, y + h, z, r, st.b_cx[i], cy, st.b_cz[i], st.b_hx[i], hy, st.b_hz[i])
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

function _find_touching_ladder(st::SnapSimState, x::Float64, y::Float64, z::Float64, r::Float64, h::Float64)::Int32
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == Int32(7)
            if aabb_overlap(x, y, y + h, z, r + 0.14, st.b_cx[i], st.b_cy[i], st.b_cz[i], st.b_hx[i], st.b_hy[i], st.b_hz[i])
                return i
            end
        end
        i += Int32(1)
    end
    return Int32(-1)
end

# Compute unit horizontal exit normal pointing from ladder INTO the top deck
function _ladder_exit_normal(st::SnapSimState, li::Int32)::Tuple{Float64, Float64}
    @inbounds begin
        lcx = st.b_cx[li]; lcy = st.b_cy[li]; lcz = st.b_cz[li]
        lhx = st.b_hx[li]; lhy = st.b_hy[li]; lhz = st.b_hz[li]
    end
    ltop = lcy + lhy
    if lhx >= lhz
        fn = _floor_height_under(st, lcx, ltop + 0.25, lcz - 0.90, 0.25, 0.45)
        fs = _floor_height_under(st, lcx, ltop + 0.25, lcz + 0.90, 0.25, 0.45)
        return fn >= fs ? (0.0, -1.0) : (0.0, 1.0)
    else
        fw = _floor_height_under(st, lcx - 0.90, ltop + 0.25, lcz, 0.25, 0.45)
        fe = _floor_height_under(st, lcx + 0.90, ltop + 0.25, lcz, 0.25, 0.45)
        return fw >= fe ? (-1.0, 0.0) : (1.0, 0.0)
    end
end

# Detect when a player standing at the top edge of a ladder moves toward it to climb DOWN
function _find_top_entry_ladder(st::SnapSimState, x::Float64, y::Float64, z::Float64, r::Float64, wish_vx::Float64, wish_vz::Float64)::Int32
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == Int32(7)
            lcx = st.b_cx[i]; lcy = st.b_cy[i]; lcz = st.b_cz[i]
            lhx = st.b_hx[i]; lhy = st.b_hy[i]; lhz = st.b_hz[i]
            ltop = lcy + lhy
            if y >= ltop - 0.55 && y <= ltop + 0.45
                enx, enz = _ladder_exit_normal(st, i)
                # Vector from ladder into deck is (enx, enz); player on deck has positive projection along (enx, enz)
                dx = x - lcx; dz = z - lcz
                along = dx * enx + dz * enz
                lat = snap_abs(dx * (-enz) + dz * enx)
                lat_max = (lhx >= lhz ? lhx : lhz) + r + 0.25
                # Moving toward the ladder means wish velocity has positive dot with (-enx, -enz)
                toward_lad = wish_vx * (-enx) + wish_vz * (-enz)
                if along > 0.05 && along < 1.25 && lat <= lat_max && toward_lad > 0.6
                    return i
                end
            end
        end
        i += Int32(1)
    end
    return Int32(-1)
end

function _ladder_top_if_touching(st::SnapSimState, x::Float64, y::Float64, z::Float64, r::Float64, h::Float64)::Float64
    li = _find_touching_ladder(st, x, y, z, r, h)
    if li > Int32(0)
        @inbounds return st.b_cy[li] + st.b_hy[li]
    end
    return -1.0
end

function _move_horizontal_step(st::SnapSimState, x::Float64, y::Float64, z::Float64, dx::Float64, dz::Float64, r::Float64, h::Float64)::Tuple{Float64, Float64, Float64}
    nx = x; ny = y; nz = z
    # Try full diagonal move first (prevents corner snagging & unnecessary axis splitting)
    if !_collides_world(st, x + dx, y, z + dz, r, h)
        return (x + dx, y, z + dz)
    end
    # Check smooth diagonal step-up (stairs, sloped exhaust pipes, low curbs)
    cand_diag = _floor_height_under(st, x + dx, y, z + dz, r, IW4_STEP_SIZE)
    if cand_diag > y + 0.005 && !_collides_world(st, x + dx, cand_diag, z + dz, r, h)
        return (x + dx, cand_diag, z + dz)
    end
    # Axis-separated slide with 5-step binary bisect so player glides flush against walls with zero sticky gap
    if snap_abs(dx) > 1.0e-7
        tx = nx + dx
        if !_collides_world(st, tx, ny, nz, r, h)
            nx = tx
        else
            cand_y = _floor_height_under(st, tx, ny, nz, r, IW4_STEP_SIZE)
            if cand_y > ny + 0.005 && !_collides_world(st, tx, cand_y, nz, r, h)
                nx = tx; ny = cand_y
            else
                lo = 0.0; hi = 1.0
                it = Int32(0)
                while it < Int32(5)
                    mid = 0.5 * (lo + hi)
                    if _collides_world(st, nx + dx * mid, ny, nz, r, h)
                        hi = mid
                    else
                        lo = mid
                    end
                    it += Int32(1)
                end
                nx += dx * lo
            end
        end
    end
    if snap_abs(dz) > 1.0e-7
        tz = nz + dz
        if !_collides_world(st, nx, ny, tz, r, h)
            nz = tz
        else
            cand_y = _floor_height_under(st, nx, ny, tz, r, IW4_STEP_SIZE)
            if cand_y > ny + 0.005 && !_collides_world(st, nx, cand_y, tz, r, h)
                nz = tz; ny = cand_y
            else
                lo = 0.0; hi = 1.0
                it = Int32(0)
                while it < Int32(5)
                    mid = 0.5 * (lo + hi)
                    if _collides_world(st, nx, ny, nz + dz * mid, r, h)
                        hi = mid
                    else
                        lo = mid
                    end
                    it += Int32(1)
                end
                nz += dz * lo
            end
        end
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
    st.land_slow = 0.0; st.sprint_out = 0.0; st.on_ladder = Int32(0); st.coyote_t = 0.0; st.jump_buf_t = 0.0; st.prev_jump = Int32(0)
    st.hp = 100.0; st.regen_delay = 0.0; st.hurt_flash = 0.0; st.respawn_timer = 0.0
    st.weapon = weapon_id >= Int32(0) && weapon_id <= Int32(2) ? weapon_id : WEAP_CARBINE
    st.ads = 0.0; st.recoil_pitch = 0.0; st.recoil_yaw = 0.0; st.recoil_kick = 0.0
    st.sway_yaw = 0.0; st.sway_pitch = 0.0; st.breath_timer = IW4_BREATH_MAX; st.breath_cooldown = 0.0; st.fall_punch = 0.0
    st.mantle_t = 0.0; st.mantle_dur = 0.24
    st.mantle_x0 = 0.0; st.mantle_y0 = 0.0; st.mantle_z0 = 0.0
    st.mantle_x1 = 0.0; st.mantle_y1 = 0.0; st.mantle_z1 = 0.0
    st.air_peak_y = 0.0; st.jump_fatigue = 0.0
    st.fire_cd = 0.0; st.reload_timer = 0.0; st.switch_timer = 0.0; st.muzzle_flash = 0.0
    st.hit_timer = 0.0; st.hit_kind = Int32(0)
    st.kills = Int32(0); st.deaths = Int32(0); st.score = Int32(0)
    st.streak = Int32(0); st.uav_ready = Int32(0); st.uav_timer = 0.0; st.uav_sweep_phase = 0.0
    st.strike_ready = Int32(0); st.strike_timer = 0.0; st.strike_x = 0.0; st.strike_z = 0.0
    st.strike_blasts_left = Int32(0); st.strike_blast_cd = 0.0
    st.ev_strike_launch = Int32(0); st.ev_strike_impact = Int32(0)
    st.ev_bot_shot = Int32(0); st.bot_kill_killer = Int32(-1); st.bot_kill_victim = Int32(-1)
    st.first_blood_done = Int32(0); st.last_kill_time = -99.0; st.multi_kill = Int32(0)
    _reset_ammo!(st)

    i = Int32(1)
    while i <= SNAP_NUM_BOTS
        @inbounds begin
            st.bot_alive[i] = Int32(0)
            st.bot_kills[i] = Int32(0)
            st.bot_deaths[i] = Int32(0)
            st.bot_fire_ping[i] = 0.0
            st.bot_uav_age[i] = 99.0
        end
        i += Int32(1)
    end
    i = Int32(1)
    while i <= SNAP_NUM_BOTS
        _spawn_bot_at_best_wp!(st, i)
        i += Int32(1)
    end
    return nothing
end

function _respawn_player!(st::SnapSimState)::Nothing
    best_wp = _pick_safe_spawn_wp(st, Int32(0), false)
    @inbounds begin
        st.px = st.wp_x[best_wp]; st.py = st.wp_y[best_wp]; st.pz = st.wp_z[best_wp]
    end
    st.yaw = atan(0.0 - st.px, -(0.0 - st.pz))
    st.pitch = 0.0
    st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
    st.grounded = Int32(1); st.on_ladder = Int32(0)
    st.stance = STANCE_STAND; st.eye_h = PLR_STAND_EYE
    st.sprint_rem = IW4_SPRINT_TIME
    st.land_slow = 0.0; st.sprint_out = 0.0
    st.mantle_t = 0.0; st.air_peak_y = st.py; st.jump_fatigue = 0.0
    st.hp = 100.0; st.regen_delay = 0.0; st.hurt_flash = 0.0; st.fall_punch = 0.0
    st.reload_timer = 0.0; st.ads = 0.0
    st.recoil_pitch = 0.0; st.recoil_yaw = 0.0; st.recoil_kick = 0.0
    st.sway_yaw = 0.0; st.sway_pitch = 0.0; st.breath_timer = IW4_BREATH_MAX; st.breath_cooldown = 0.0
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
        st.bot_on_ladder[bot_idx] = Int32(0)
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
    # Bullet fires along the player's exact unified sightline (1.0 * recoil + 1.0 * sway) FIRST,
    # then Marvel4 vertical + horizontal viewkick applies AFTER the shot!
    eff_pitch = snap_clamp(st.pitch + st.recoil_pitch + st.sway_pitch, -IW4_PITCH_MAX, IW4_PITCH_MAX)
    eff_yaw   = snap_wrap_angle(st.yaw + st.recoil_yaw + st.sway_yaw)

    uk, r_k1 = snap_rand01(st.rng); uy, r_k2 = snap_rand01(r_k1); st.rng = r_k2
    # Exact Marvel4 viewkick: Sniper kicks hard up, M4/UMP kick vertically + horizontal jitter
    kick_p = w == WEAP_SNIPER ? (0.042 + uk * 0.046) : (w == WEAP_SMG ? (-0.004 + uk * 0.024) : (-0.002 + uk * 0.019))
    kick_y = w == WEAP_SNIPER ? ((uy - 0.5) * 0.030) : (w == WEAP_SMG ? ((uy - 0.5) * 0.022) : ((uy - 0.5) * 0.014))
    st.recoil_pitch = snap_clamp(st.recoil_pitch + kick_p, -0.35, 0.35)
    st.recoil_yaw   = snap_clamp(st.recoil_yaw + kick_y, -0.25, 0.25)
    st.recoil_kick  = w == WEAP_SNIPER ? 1.0 : 0.65

    # Exact hipfire spread + jump_spreadAdd + Steady Aim (0.65x) + stance reduction
    hip_spread = w == WEAP_SNIPER ? 0.052 : (w == WEAP_SMG ? 0.019 : 0.025)
    if st.perk3 == Int32(0); hip_spread *= 0.65; end # Steady Aim
    if st.stance == STANCE_CROUCH; hip_spread *= 0.80; elseif st.stance == STANCE_PRONE; hip_spread *= 0.60; end
    if st.grounded == Int32(0); hip_spread += 0.032; end # jump_spreadAdd

    # Quickscope & smooth quadratic ADS spread tightening
    spread = 0.0
    if w == WEAP_SNIPER
        if st.ads >= 0.82
            spread = 0.0
        else
            rem = 1.0 - snap_clamp(st.ads / 0.82, 0.0, 1.0)
            spread = hip_spread * rem * rem
        end
    else
        ads_spread = w == WEAP_SMG ? 0.0018 : 0.0012
        rem = 1.0 - st.ads
        spread = ads_spread + (hip_spread - ads_spread) * (rem * rem)
    end

    u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); st.rng = r2
    syaw = eff_yaw + (u1 - 0.5) * 2.0 * spread
    spitch = snap_clamp(eff_pitch + (u2 - 0.5) * 2.0 * spread, -IW4_PITCH_MAX, IW4_PITCH_MAX)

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

# Delayed Precision Airstrike: locks onto densest enemy cluster (or look point), inbound 2.6s warning,
# then detonates 3 staggered blasts across the bombing line with sky-occlusion raycast check!
function _call_precision_strike!(st::SnapSimState)::Nothing
    st.strike_ready = Int32(0)
    st.strike_timer = 2.6
    st.strike_blasts_left = Int32(3)
    st.strike_blast_cd = 0.0
    st.ev_streak = Int32(4)
    st.ev_strike_launch = Int32(1)

    best_x = snap_clamp(st.px + sin(st.yaw) * 10.0, -14.0, 14.0)
    best_z = snap_clamp(st.pz - cos(st.yaw) * 10.0, -14.0, 14.0)
    best_cnt = Int32(0)
    i = Int32(1)
    while i <= SNAP_NUM_BOTS
        @inbounds if st.bot_alive[i] == Int32(1)
            ix = st.bot_x[i]; iz = st.bot_z[i]
            cnt = Int32(0)
            j = Int32(1)
            while j <= SNAP_NUM_BOTS
                @inbounds if st.bot_alive[j] == Int32(1)
                    dx = st.bot_x[j] - ix; dz = st.bot_z[j] - iz
                    if (dx * dx + dz * dz) <= 81.0
                        cnt += Int32(1)
                    end
                end
                j += Int32(1)
            end
            if cnt > best_cnt
                best_cnt = cnt
                best_x = snap_clamp(ix, -14.5, 14.5)
                best_z = snap_clamp(iz, -14.5, 14.5)
            end
        end
        i += Int32(1)
    end
    st.strike_x = best_x
    st.strike_z = best_z
    return nothing
end

function _detonate_strike_blast!(st::SnapSimState, blast_idx::Int32)::Nothing
    offset = (Float64(blast_idx) - 2.0) * 5.2
    bx = snap_clamp(st.strike_x + offset * 0.82, -18.0, 18.0)
    bz = snap_clamp(st.strike_z - offset * 0.57, -18.0, 18.0)
    t_down = world_raycast(st, bx, 28.0, bz, 0.0, -1.0, 0.0, 28.0)
    by = 28.0 - t_down
    _push_tracer!(st, bx, 28.0, bz, bx, by + 0.2, bz, 0.85, Int32(3))
    st.ev_strike_impact = blast_idx

    # Damage all sky-exposed bots within 7.8m blast radius (sheltered targets survive!)
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds if st.bot_alive[b] == Int32(1)
            ex = st.bot_x[b]; ey = st.bot_y[b]; ez = st.bot_z[b]
            dx = ex - bx; dz = ez - bz
            hd = sqrt(dx * dx + dz * dz)
            if hd < 7.8
                # Sky-occlusion raycast straight up from bot head
                t_sky = world_raycast(st, ex, ey + 1.55, ez, 0.0, 1.0, 0.0, 26.0)
                if t_sky >= 25.5
                    dmg = (1.0 - hd / 7.8) * 180.0 + 45.0
                    @inbounds begin
                        st.bot_hp[b] -= dmg
                        st.bot_hit_flash[b] = 0.22
                        rem = st.bot_hp[b]
                    end
                    if rem <= 0.0
                        _award_player_kill!(st, b, false)
                    end
                end
            end
        end
        b += Int32(1)
    end

    # Camera punch & sky-occluded danger-close self splash for player
    if st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0
        pdx = st.px - bx; pdz = st.pz - bz
        phd = sqrt(pdx * pdx + pdz * pdz)
        if phd < 14.0
            shake = (1.0 - phd / 14.0) * 0.16
            if shake > st.fall_punch; st.fall_punch = shake; end
        end
        if phd < 4.5
            t_sky_p = world_raycast(st, st.px, st.py + st.eye_h, st.pz, 0.0, 1.0, 0.0, 26.0)
            if t_sky_p >= 25.5
                sdmg = (1.0 - phd / 4.5) * 65.0
                st.hp -= sdmg
                st.regen_delay = 5.0
                st.hurt_flash = 0.65
                st.ev_hurt = Int32(1)
                if st.hp <= 0.0
                    st.hp = 0.0; st.deaths += Int32(1); st.streak = Int32(0)
                    st.respawn_timer = 1.8; st.ev_player_died = Int32(1)
                end
            end
        end
    end
    return nothing
end

function _tick_uav_radar!(st::SnapSimState, dt::Float64)::Nothing
    prev_phase = st.uav_sweep_phase
    wrapped = false
    uav_active = st.uav_timer > 0.0
    if uav_active
        st.uav_sweep_phase += dt / IW4_UAV_SWEEP_PERIOD
        if st.uav_sweep_phase >= 1.0
            st.uav_sweep_phase -= 1.0
            wrapped = true
        end
    else
        st.uav_sweep_phase = 0.0
    end

    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds begin
            st.bot_fire_ping[b] = st.bot_fire_ping[b] > dt ? st.bot_fire_ping[b] - dt : 0.0
            st.bot_uav_age[b] = st.bot_uav_age[b] < 99.0 ? st.bot_uav_age[b] + dt : 99.0
            if uav_active && st.bot_alive[b] == Int32(1)
                bx_norm = snap_clamp((st.bot_x[b] + 20.0) / 40.0, 0.0, 0.9999)
                crossed = wrapped ? (bx_norm >= prev_phase || bx_norm <= st.uav_sweep_phase) : (bx_norm >= prev_phase && bx_norm <= st.uav_sweep_phase)
                if crossed
                    st.bot_uav_x[b] = st.bot_x[b]
                    st.bot_uav_y[b] = st.bot_y[b]
                    st.bot_uav_z[b] = st.bot_z[b]
                    st.bot_uav_age[b] = 0.0
                end
            end
        end
        b += Int32(1)
    end
    return nothing
end

function _tick_bots!(st::SnapSimState, dt::Float64)::Nothing
    can_shoot_player = (st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0)
    plr_col_h = st.stance == STANCE_PRONE ? PLR_PRONE_H : (st.stance == STANCE_CROUCH ? PLR_CROUCH_H : PLR_STAND_H)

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
            prev_tgt = st.bot_target[b]
        end

        # Evaluate ALL alive FFA targets (0 = player, 1..SNAP_NUM_BOTS = other alive bots)
        best_tgt = Int32(-1)
        best_score = 1.0e9
        best_tx = 0.0; best_ty = 0.0; best_tz = 0.0
        best_dist = 999.0

        # Candidate 0: Player
        if can_shoot_player
            to_x = st.px - bx
            to_y = (st.py + st.eye_h - 0.14) - (by + 1.44)
            to_z = st.pz - bz
            d = sqrt(to_x * to_x + to_y * to_y + to_z * to_z)
            if d > 0.25 && d < 36.0
                invd = 1.0 / d
                tw = world_raycast(st, bx, by + 1.44, bz, to_x * invd, to_y * invd, to_z * invd, d)
                if tw >= d - 0.45
                    sc = prev_tgt == Int32(0) ? (d - 2.0) : d
                    if sc < best_score
                        best_score = sc; best_tgt = Int32(0)
                        best_tx = to_x; best_ty = to_y; best_tz = to_z; best_dist = d
                    end
                end
            end
        end

        # Candidates 1..SNAP_NUM_BOTS: Other alive FFA bots
        k = Int32(1)
        while k <= SNAP_NUM_BOTS
            if k != b
                @inbounds if st.bot_alive[k] == Int32(1)
                    to_x = st.bot_x[k] - bx
                    to_y = (st.bot_y[k] + 1.22) - (by + 1.44)
                    to_z = st.bot_z[k] - bz
                    d = sqrt(to_x * to_x + to_y * to_y + to_z * to_z)
                    if d > 0.25 && d < 36.0
                        invd = 1.0 / d
                        tw = world_raycast(st, bx, by + 1.44, bz, to_x * invd, to_y * invd, to_z * invd, d)
                        if tw >= d - 0.45
                            sc = prev_tgt == k ? (d - 2.0) : d
                            if sc < best_score
                                best_score = sc; best_tgt = k
                                best_tx = to_x; best_ty = to_y; best_tz = to_z; best_dist = d
                            end
                        end
                    end
                end
            end
            k += Int32(1)
        end

        @inbounds st.bot_target[b] = best_tgt

        # Gunfire awareness: when player fires loud weapon, nearby idle bots hunt toward player's nearest waypoint
        if st.ev_shot > Int32(0) && best_tgt < Int32(0) && st.bot_on_ladder[b] == Int32(0)
            pdx = st.px - bx; pdz = st.pz - bz
            if (pdx * pdx + pdz * pdz) < 676.0
                best_w = st.bot_wp[b]; best_d2 = 1.0e9
                w = Int32(1)
                while w <= SNAP_NUM_WPS
                    @inbounds begin
                        wdx = st.wp_x[w] - st.px; wdy = st.wp_y[w] - st.py; wdz = st.wp_z[w] - st.pz
                        d2 = wdx * wdx + wdy * wdy * 2.5 + wdz * wdz
                        if d2 < best_d2 && d2 > 3.0
                            best_d2 = d2; best_w = w
                        end
                    end
                    w += Int32(1)
                end
                @inbounds st.bot_wp[b] = best_w
            end
        end

        @inbounds wp = st.bot_wp[b]
        @inbounds begin
            wtx = st.wp_x[wp]; wty = st.wp_y[wp]; wtz = st.wp_z[wp]
            wlad = st.wp_ladder[wp]
        end

        # Ladder navigation for bots climbing up/down central tower!
        need_ladder = (wlad > Int32(0) && snap_abs(wty - by) > 1.2)
        if need_ladder || st.bot_on_ladder[b] == Int32(1)
            lad_x = wlad == Int32(2) ? 3.56 : 0.0
            lad_z = wlad == Int32(2) ? 1.60 : 3.56
            ldx = lad_x - bx; ldz = lad_z - bz
            ld = sqrt(ldx * ldx + ldz * ldz)
            if st.bot_on_ladder[b] == Int32(0) && ld > 0.65
                # Walk toward ladder column first
                invl = 1.0 / ld
                spd = IW4_G_SPEED * 0.90
                nx, ny, nz = _move_horizontal_step(st, bx, by, bz, ldx * invl * spd * dt, ldz * invl * spd * dt, PLR_RADIUS, PLR_STAND_H)
                fl = _floor_height_under(st, nx, ny, nz, PLR_RADIUS, IW4_STEP_SIZE)
                @inbounds begin
                    st.bot_vy[b] -= IW4_GRAVITY * dt
                    ny += st.bot_vy[b] * dt
                    if ny <= fl; ny = fl; st.bot_vy[b] = 0.0; end
                    st.bot_x[b] = nx; st.bot_y[b] = ny; st.bot_z[b] = nz
                    st.bot_yaw[b] = atan(ldx, -ldz)
                    st.bot_anim[b] += spd * dt * 3.1
                end
            else
                # Climb vertically along the ladder!
                @inbounds st.bot_on_ladder[b] = Int32(1)
                dir_y = wty > by ? 1.0 : -1.0
                ny = by + dir_y * 3.65 * dt
                nx = snap_lerp(bx, lad_x, snap_clamp(10.0 * dt, 0.0, 1.0))
                nz = snap_lerp(bz, lad_z, snap_clamp(10.0 * dt, 0.0, 1.0))
                reached = (dir_y > 0.0 && ny >= wty - 0.10) || (dir_y < 0.0 && ny <= wty + 0.10)
                if reached
                    # Step cleanly onto target deck/ground waypoint
                    nx = wtx; ny = wty; nz = wtz
                    @inbounds begin
                        st.bot_on_ladder[b] = Int32(0)
                        st.bot_vy[b] = 0.0
                        prev_w = st.bot_prev_wp[b]
                        st.bot_prev_wp[b] = wp
                        st.bot_wp[b] = _pick_next_nav_wp(st, wp, prev_w)
                    end
                end
                @inbounds begin
                    st.bot_x[b] = nx; st.bot_y[b] = ny; st.bot_z[b] = nz
                    st.bot_vy[b] = 0.0
                    st.bot_anim[b] += 3.65 * dt * 2.4
                end
            end
            b += Int32(1)
            continue
        end

        move_dx = 0.0; move_dz = 0.0
        if best_tgt >= Int32(0)
            target_yaw = atan(best_tx, -best_tz)
            @inbounds cur_yaw = st.bot_yaw[b]
            dyaw_b = snap_wrap_angle(target_yaw - cur_yaw)
            max_turn = 9.5 * dt
            @inbounds st.bot_yaw[b] = cur_yaw + snap_clamp(dyaw_b, -max_turn, max_turn)
            @inbounds sdir = st.bot_strafe[b]
            rx = cos(target_yaw); rz = sin(target_yaw)
            fx = sin(target_yaw); fz = -cos(target_yaw)
            push_f = best_dist > 15.0 ? 0.58 : (best_dist < 6.5 ? -0.48 : 0.0)
            spd = IW4_G_SPEED * 0.80
            move_dx = (rx * sdir * 0.88 + fx * push_f) * spd * dt
            move_dz = (rz * sdir * 0.88 + fz * push_f) * spd * dt

            @inbounds st.bot_react[b] -= dt
            @inbounds if st.bot_react[b] <= 0.0 && st.bot_fire_cd[b] <= 0.0
                st.bot_fire_cd[b] = 0.26
                st.bot_fire_ping[b] = 1.8
                st.ev_bot_shot = b

                # Fire REAL world_raycast shot with realistic spread
                u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); u3, r3 = snap_rand01(r2); st.rng = r3
                inacc = 0.055
                invd = 1.0 / best_dist
                raw_x = best_tx * invd + (u1 - 0.5) * inacc
                raw_y = best_ty * invd + (u2 - 0.5) * inacc * 0.65
                raw_z = best_tz * invd + (u3 - 0.5) * inacc
                rlen = sqrt(raw_x * raw_x + raw_y * raw_y + raw_z * raw_z)
                bdx = raw_x / rlen; bdy = raw_y / rlen; bdz = raw_z / rlen

                ox = bx; oy = by + 1.38; oz = bz
                wall_t = world_raycast(st, ox, oy, oz, bdx, bdy, bdz, 60.0)
                hit_t = wall_t
                hit_ent = Int32(-1) # 0 = player, 1..N = bot

                if can_shoot_player
                    tp = ray_aabb_t(ox, oy, oz, bdx, bdy, bdz, st.px, st.py + plr_col_h * 0.5, st.pz, PLR_RADIUS * 1.05, plr_col_h * 0.5, PLR_RADIUS * 1.05, hit_t)
                    if tp >= 0.0 && tp < hit_t
                        hit_t = tp; hit_ent = Int32(0)
                    end
                end

                v = Int32(1)
                while v <= SNAP_NUM_BOTS
                    if v != b
                        @inbounds if st.bot_alive[v] == Int32(1)
                            tb = ray_aabb_t(ox, oy, oz, bdx, bdy, bdz, st.bot_x[v], st.bot_y[v] + 0.88, st.bot_z[v], 0.38, 0.88, 0.38, hit_t)
                            if tb >= 0.0 && tb < hit_t
                                hit_t = tb; hit_ent = v
                            end
                        end
                    end
                    v += Int32(1)
                end

                _push_tracer!(st, ox, oy, oz, ox + bdx * hit_t, oy + bdy * hit_t, oz + bdz * hit_t, 0.11, Int32(2))

                if hit_ent == Int32(0)
                    st.hp -= 15.0
                    st.regen_delay = 5.0
                    st.hurt_flash = 0.55
                    ang_to_bot = atan(bx - st.px, -(bz - st.pz))
                    st.hurt_dir = snap_wrap_angle(ang_to_bot - st.yaw)
                    st.ev_hurt = Int32(1)
                    if st.hp <= 0.0
                        st.hp = 0.0; st.deaths += Int32(1); st.streak = Int32(0)
                        st.respawn_timer = 1.8; st.ev_player_died = Int32(1)
                        @inbounds st.bot_kills[b] += Int32(1)
                        st.bot_kill_killer = b; st.bot_kill_victim = Int32(0)
                        @inbounds if st.bot_kills[b] >= st.score_limit
                            st.mode = Int32(2)
                        end
                    end
                elseif hit_ent >= Int32(1)
                    @inbounds begin
                        st.bot_hp[hit_ent] -= 24.0
                        st.bot_hit_flash[hit_ent] = 0.16
                        rem_hp = st.bot_hp[hit_ent]
                    end
                    if rem_hp <= 0.0
                        @inbounds begin
                            st.bot_alive[hit_ent] = Int32(0)
                            st.bot_respawn[hit_ent] = 2.6
                            st.bot_deaths[hit_ent] += Int32(1)
                            st.bot_on_ladder[hit_ent] = Int32(0)
                            st.bot_kills[b] += Int32(1)
                            bkills = st.bot_kills[b]
                        end
                        st.bot_kill_killer = b
                        st.bot_kill_victim = hit_ent
                        if bkills >= st.score_limit
                            st.mode = Int32(2)
                        end
                    end
                end
            end
        else
            @inbounds st.bot_react[b] = 0.24
            dx = wtx - bx; dz = wtz - bz
            dist = sqrt(dx * dx + dz * dz)
            if dist < 1.35 && snap_abs(wty - by) < 1.0
                @inbounds prev_w = st.bot_prev_wp[b]
                nwp = _pick_next_nav_wp(st, wp, prev_w)
                @inbounds begin
                    st.bot_prev_wp[b] = wp
                    st.bot_wp[b] = nwp
                    st.bot_stuck_t[b] = 0.0
                end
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

        # Bot-to-bot separation steering so bots never clump on top of each other
        sep_x = 0.0; sep_z = 0.0
        s = Int32(1)
        while s <= SNAP_NUM_BOTS
            if s != b
                @inbounds if st.bot_alive[s] == Int32(1) && snap_abs(st.bot_y[s] - by) < 1.5
                    sdx = bx - st.bot_x[s]; sdz = bz - st.bot_z[s]
                    sd2 = sdx * sdx + sdz * sdz
                    if sd2 < 2.7225 # 1.65^2
                        if sd2 > 1.0e-5
                            sd = sqrt(sd2)
                            push = ((1.65 - sd) / 1.65) * 2.6 * dt
                            sep_x += (sdx / sd) * push
                            sep_z += (sdz / sd) * push
                        else
                            ang_s = Float64(b) * 1.04719755
                            sep_x += cos(ang_s) * 1.5 * dt
                            sep_z += sin(ang_s) * 1.5 * dt
                        end
                    end
                end
            end
            s += Int32(1)
        end
        move_dx += sep_x
        move_dz += sep_z

        nx, ny, nz = _move_horizontal_step(st, bx, by, bz, move_dx, move_dz, PLR_RADIUS, PLR_STAND_H)
        moved2 = (nx - bx) * (nx - bx) + (nz - bz) * (nz - bz)
        if best_tgt < Int32(0) && moved2 < 1.0e-5
            @inbounds st.bot_stuck_t[b] += dt
            @inbounds if st.bot_stuck_t[b] > 0.35
                st.bot_stuck_t[b] = 0.0
                # Pick nearest reachable ground waypoint or random neighbor to unstick
                nwp = _pick_next_nav_wp(st, wp, Int32(0))
                if nwp == wp
                    u, nr = snap_rand01(st.rng); st.rng = nr
                    nwp = Int32(1) + Int32(floor(u * 16.0))
                    if nwp > Int32(16); nwp = Int32(16); end
                end
                st.bot_wp[b] = nwp
            end
        else
            @inbounds st.bot_stuck_t[b] = 0.0
        end

        fl = _floor_height_under(st, nx, ny, nz, PLR_RADIUS, IW4_STEP_SIZE)
        @inbounds begin
            if st.bot_vy[b] <= 0.0 && ny > fl && (ny - fl) <= IW4_STEP_SIZE
                ny = fl; st.bot_vy[b] = 0.0
            else
                st.bot_vy[b] -= IW4_GRAVITY * dt
                ny += st.bot_vy[b] * dt
                if ny <= fl; ny = fl; st.bot_vy[b] = 0.0; end
            end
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
    st.ev_strike_launch = Int32(0); st.ev_strike_impact = Int32(0)
    st.ev_bot_shot = Int32(0); st.bot_kill_killer = Int32(-1); st.bot_kill_victim = Int32(-1)

    st.hit_timer    = st.hit_timer    > dt ? st.hit_timer    - dt : 0.0
    st.hurt_flash   = st.hurt_flash   > dt ? st.hurt_flash   - dt : 0.0
    st.muzzle_flash = st.muzzle_flash > dt ? st.muzzle_flash - dt : 0.0
    st.uav_timer    = st.uav_timer    > dt ? st.uav_timer    - dt : 0.0
    st.land_slow    = st.land_slow    > dt ? st.land_slow    - dt : 0.0
    st.sprint_out   = st.sprint_out   > dt ? st.sprint_out   - dt : 0.0

    rec_decay = exp(-weap_centerspeed(st.weapon) * dt)
    st.recoil_pitch = st.recoil_pitch * rec_decay
    st.recoil_yaw   = st.recoil_yaw   * rec_decay
    st.recoil_kick  = st.recoil_kick  * exp(-18.0 * dt)
    st.fall_punch   = st.fall_punch   * exp(-10.0 * dt)

    # Delayed Precision Airstrike countdown & staggered 3-blast detonation
    if st.strike_timer > 0.0
        st.strike_timer = st.strike_timer > dt ? st.strike_timer - dt : 0.0
        if st.strike_timer <= 0.0 && st.strike_blasts_left > Int32(0)
            blast_idx = Int32(4) - st.strike_blasts_left
            _detonate_strike_blast!(st, blast_idx)
            st.strike_blasts_left -= Int32(1)
            st.strike_blast_cd = 0.28
        end
    elseif st.strike_blasts_left > Int32(0)
        st.strike_blast_cd -= dt
        if st.strike_blast_cd <= 0.0
            blast_idx = Int32(4) - st.strike_blasts_left
            _detonate_strike_blast!(st, blast_idx)
            st.strike_blasts_left -= Int32(1)
            st.strike_blast_cd = 0.28
        end
    end

    ti = Int32(1)
    while ti <= SNAP_MAX_TRACERS
        @inbounds if st.tr_ttl[ti] > 0.0
            st.tr_ttl[ti] = st.tr_ttl[ti] > dt ? st.tr_ttl[ti] - dt : 0.0
        end
        ti += Int32(1)
    end

    _tick_bots!(st, dt)
    _tick_uav_radar!(st, dt)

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

    # Classic MW2 health regeneration (5.0s delay)
    if st.hp < st.max_hp
        if st.regen_delay > 0.0
            st.regen_delay -= dt
        else
            st.hp = snap_clamp(st.hp + 40.0 * dt, 0.0, st.max_hp)
        end
    end

    # Killstreaks
    if req_streak == Int32(1) && st.uav_ready == Int32(1)
        st.uav_ready = Int32(0); st.uav_timer = 26.0; st.uav_sweep_phase = 0.0; st.ev_streak = Int32(2)
    elseif req_streak == Int32(2) && st.strike_ready == Int32(1)
        _call_precision_strike!(st)
    end

    # Weapon switching
    if req_weapon >= Int32(0) && req_weapon <= Int32(2) && req_weapon != st.weapon
        st.weapon = req_weapon
        st.reload_timer = 0.0; st.switch_timer = 0.22; st.ads = 0.0; st.fire_cd = 0.16
        st.sway_yaw = 0.0; st.sway_pitch = 0.0
    end
    if st.switch_timer > 0.0
        st.switch_timer = st.switch_timer > dt ? st.switch_timer - dt : 0.0
    end

    # Stance & Overhead Clearance resolution (prevents clipping ceilings in crawlspace)
    want_stance = btn_stance
    if want_stance == STANCE_STAND && _has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
        want_stance = _has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_CROUCH_H) ? STANCE_PRONE : STANCE_CROUCH
    elseif want_stance == STANCE_CROUCH && _has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_CROUCH_H)
        want_stance = STANCE_PRONE
    end
    st.stance = want_stance

    want_ads = (btn_ads == Int32(1) && st.reload_timer <= 0.0 && st.switch_timer <= 0.0 && st.mantle_t <= 0.0)
    can_start_sprint = (st.perk1 == Int32(1)) || (st.sprinting == Int32(1) ? st.sprint_rem > 0.0 : st.sprint_rem >= IW4_SPRINT_MIN_TIME)
    can_stand_here = !_has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
    want_sprint = (btn_sprint == Int32(1) && move_f > 0.35 && !want_ads && btn_fire == Int32(0) && can_start_sprint && can_stand_here && st.mantle_t <= 0.0 && (st.grounded == Int32(1) || st.sprinting == Int32(1)))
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
        st.sprint_rem = snap_clamp(st.sprint_rem + dt * 0.95, 0.0, IW4_SPRINT_TIME)
    end

    # ADS interpolation (exact IW4 ADS time + Sleight of Hand Pro 0.5x)
    prev_ads = st.ads
    ads_rate = 1.0 / weap_ads_time(st.weapon, st.perk1)
    if want_ads
        if prev_ads < 0.05; st.ads_just_time = st.sim_time; end
        st.ads = snap_clamp(st.ads + ads_rate * dt, 0.0, 1.0)
    else
        st.ads = snap_clamp(st.ads - ads_rate * 1.15 * dt, 0.0, 1.0)
    end

    # Authoritative IW4 Sniper Figure-8 Idle Sway & Hold Breath (Shift/btn_sprint while ADS > 0.5)
    if st.breath_cooldown > 0.0
        st.breath_cooldown = st.breath_cooldown > dt ? st.breath_cooldown - dt : 0.0
    end
    holding_breath = (st.weapon == WEAP_SNIPER && st.ads > 0.5 && btn_sprint != Int32(0) && st.breath_cooldown <= 0.0 && st.breath_timer > 0.0)
    if holding_breath
        st.breath_timer -= dt
        if st.breath_timer <= 0.0
            st.breath_timer = 0.0
            st.breath_cooldown = 2.4 # Exhausted gasp penalty!
        end
    else
        regen_rate = st.breath_cooldown > 0.0 ? 0.65 : 1.15
        st.breath_timer = snap_clamp(st.breath_timer + regen_rate * dt, 0.0, IW4_BREATH_MAX)
    end

    if st.weapon == WEAP_SNIPER && st.ads > 0.1
        t_s = st.sim_time
        gasp_mult = st.breath_cooldown > 0.0 ? (1.0 + 0.95 * (st.breath_cooldown / 2.4)) : 1.0
        breath_mult = holding_breath ? 0.05 : gasp_mult
        ads_fac = snap_clamp((st.ads - 0.1) / 0.9, 0.0, 1.0)
        tgt_sy = sin(t_s * 1.45) * 0.0052 * ads_fac * breath_mult
        tgt_sp = sin(t_s * 2.90) * 0.0036 * ads_fac * breath_mult
        sway_a = 1.0 - exp(-12.0 * dt)
        st.sway_yaw   = snap_lerp(st.sway_yaw, tgt_sy, sway_a)
        st.sway_pitch = snap_lerp(st.sway_pitch, tgt_sp, sway_a)
    else
        sway_dec = exp(-14.0 * dt)
        st.sway_yaw   *= sway_dec
        st.sway_pitch *= sway_dec
    end

    # Framerate-independent exponential eye height interpolation
    target_eye = st.stance == STANCE_PRONE ? PLR_PRONE_EYE : (st.stance == STANCE_CROUCH ? PLR_CROUCH_EYE : PLR_STAND_EYE)
    st.eye_h = snap_lerp(st.eye_h, target_eye, 1.0 - exp(-16.0 * dt))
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
        base_spd *= 0.80
    end

    fx = sin(st.yaw); fz = -cos(st.yaw)
    rx = cos(st.yaw); rz = sin(st.yaw)
    wish_vx = (fx * dir_f + rx * dir_r) * base_spd
    wish_vz = (fz * dir_f + rz * dir_r) * base_spd

    # 110ms jump input buffer so chaining hops across crates/pipes never drops
    jump_pressed = (btn_jump == Int32(1) && st.prev_jump == Int32(0))
    if jump_pressed
        st.jump_buf_t = 0.11
    elseif btn_jump == Int32(1) && st.grounded == Int32(1)
        st.jump_buf_t = 0.05
    else
        st.jump_buf_t = st.jump_buf_t > dt ? st.jump_buf_t - dt : 0.0
    end
    st.prev_jump = btn_jump

    nx = st.px; ny = st.py; nz = st.pz

    # Discrete Timed Mantle State (smooth 0.24s ledge climb with verified destination clearance)
    if st.mantle_t > 0.0
        st.mantle_t = st.mantle_t > dt ? st.mantle_t - dt : 0.0
        dur = st.mantle_dur > 0.01 ? st.mantle_dur : 0.24
        frac = snap_clamp(1.0 - (st.mantle_t / dur), 0.0, 1.0)
        rem_f = 1.0 - frac
        ey = 1.0 - rem_f * rem_f * rem_f
        ex = frac * frac * (3.0 - 2.0 * frac)
        nx = snap_lerp(st.mantle_x0, st.mantle_x1, ex)
        ny = snap_lerp(st.mantle_y0, st.mantle_y1, ey)
        nz = snap_lerp(st.mantle_z0, st.mantle_z1, ex)
        st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
        st.air_peak_y = ny
        if st.mantle_t <= 0.0
            nx = st.mantle_x1; ny = st.mantle_y1; nz = st.mantle_z1
            st.grounded = Int32(1)
            st.air_peak_y = ny
        else
            st.grounded = Int32(0)
        end
    else
        # Fluid IW4 / Quake PM_Friction + PM_Accelerate (12.5 ground accel, 2.8 air control)
        if st.grounded == Int32(1)
            st.coyote_t = 0.11
            st.air_peak_y = st.py
            st.jump_fatigue = st.jump_fatigue > (dt / 0.8) ? st.jump_fatigue - (dt / 0.8) : 0.0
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
                    acc_spd = 12.5 * dt * wish_spd
                    if acc_spd > add_spd; acc_spd = add_spd; end
                    st.vx += acc_spd * wx; st.vz += acc_spd * wz
                end
            end
        else
            st.coyote_t = st.coyote_t > dt ? st.coyote_t - dt : 0.0
            if st.py > st.air_peak_y; st.air_peak_y = st.py; end
            wish_spd = sqrt(wish_vx * wish_vx + wish_vz * wish_vz)
            if wish_spd > 1.0e-5
                wx = wish_vx / wish_spd; wz = wish_vz / wish_spd
                cur_spd = st.vx * wx + st.vz * wz
                add_spd = wish_spd - cur_spd
                if add_spd > 0.0
                    acc_spd = 2.8 * dt * wish_spd
                    if acc_spd > add_spd; acc_spd = add_spd; end
                    st.vx += acc_spd * wx; st.vz += acc_spd * wz
                end
            end
        end

        was_grounded = st.grounded
        prev_px = st.px; prev_pz = st.pz
        if st.on_ladder == Int32(1)
            nx, ny, nz = _move_horizontal_step(st, st.px, st.py, st.pz, rx * mr * 1.45 * dt, rz * mr * 1.45 * dt, PLR_RADIUS, col_h)
        else
            req_dx = st.vx * dt; req_dz = st.vz * dt
            nx, ny, nz = _move_horizontal_step(st, st.px, st.py, st.pz, req_dx, req_dz, PLR_RADIUS, col_h)
            if snap_abs(req_dx) > 1.0e-5 && snap_abs(nx - prev_px) < snap_abs(req_dx) * 0.25
                st.vx = 0.0
            end
            if snap_abs(req_dz) > 1.0e-5 && snap_abs(nz - prev_pz) < snap_abs(req_dz) * 0.25
                st.vz = 0.0
            end
        end

        # Top-entry ladder climb-down detection when walking toward top edge of a ladder
        top_entry_li = Int32(-1)
        if st.on_ladder == Int32(0) && st.grounded == Int32(1) && btn_jump == Int32(0) && st.stance == STANCE_STAND
            top_entry_li = _find_top_entry_ladder(st, nx, ny, nz, PLR_RADIUS, wish_vx, wish_vz)
        end
        if top_entry_li > Int32(0)
            @inbounds begin
                lcx = st.b_cx[top_entry_li]; lcy = st.b_cy[top_entry_li]; lcz = st.b_cz[top_entry_li]
                ltop = lcy + st.b_hy[top_entry_li]
            end
            enx, enz = _ladder_exit_normal(st, top_entry_li)
            nx = lcx - enx * 0.06
            nz = lcz - enz * 0.06
            ny = ltop - 0.30
            st.on_ladder = Int32(1)
            st.grounded = Int32(0)
            st.sprinting = Int32(0)
            st.vx = 0.0; st.vz = 0.0; st.vy = -1.5
            st.air_peak_y = ny
        end

        lad_i = _find_touching_ladder(st, nx, ny, nz, PLR_RADIUS, col_h)
        can_grab_lad = (btn_stance == STANCE_STAND && move_f > 0.1) || (st.on_ladder == Int32(1))
        if lad_i > Int32(0) && btn_jump == Int32(0) && can_grab_lad
            @inbounds begin
                lcx = st.b_cx[lad_i]; lcy = st.b_cy[lad_i]; lcz = st.b_cz[lad_i]
                lad_top = lcy + st.b_hy[lad_i]
            end
            enx, enz = _ladder_exit_normal(st, lad_i)
            st.on_ladder = Int32(1)
            st.stance = STANCE_STAND
            st.sprinting = Int32(0)
            st.vx = 0.0; st.vz = 0.0

            # Climbing direction: facing away from deck or looking sharply down inverts W into climb-down!
            facing_out = (fx * enx + fz * enz) < -0.35
            climb_sign = (facing_out || st.pitch < -0.35) ? -1.0 : 1.0
            climb_v = mf * 3.85 * climb_sign
            st.vy = climb_v
            ny += climb_v * dt
            st.air_peak_y = ny

            # Validated top dismount along ladder exit normal with +/- lateral offset checks
            if ny >= lad_top - 0.18 && climb_v > 0.0
                lat_x = -enz; lat_z = enx
                dismounted = false
                di = Int32(0)
                while di < Int32(3) && !dismounted
                    dist_cand = di == Int32(0) ? 0.90 : (di == Int32(1) ? 1.12 : 0.72)
                    oi = Int32(0)
                    while oi < Int32(3) && !dismounted
                        off_cand = oi == Int32(0) ? 0.0 : (oi == Int32(1) ? 0.25 : -0.25)
                        tx = lcx + enx * dist_cand + lat_x * off_cand
                        tz = lcz + enz * dist_cand + lat_z * off_cand
                        ty = _floor_height_under(st, tx, lad_top + 0.25, tz, PLR_RADIUS, 0.50)
                        if ty >= lad_top - 0.55 && !_collides_world(st, tx, ty, tz, PLR_RADIUS, PLR_STAND_H)
                            nx = tx; ny = ty; nz = tz
                            st.vy = 0.0; st.on_ladder = Int32(0); st.grounded = Int32(1)
                            st.air_peak_y = ny
                            dismounted = true
                        end
                        oi += Int32(1)
                    end
                    di += Int32(1)
                end
                if !dismounted
                    ny = lad_top - 0.18
                    st.vy = 0.0
                end
            end

            if st.on_ladder == Int32(1)
                fl = _floor_height_under(st, nx, ny, nz, PLR_RADIUS, 0.25)
                if ny <= fl && climb_v <= 0.0
                    ny = fl; st.vy = 0.0; st.grounded = Int32(1); st.on_ladder = Int32(0)
                    st.air_peak_y = ny
                else
                    st.grounded = Int32(0)
                end
            end
        else
            was_on_ladder = st.on_ladder
            st.on_ladder = Int32(0)

            # Check Discrete Timed Mantle trigger BEFORE jumping if facing a climbable low ledge (0.45m..1.35m)
            started_mantle = false
            if (btn_jump == Int32(1) || st.jump_buf_t > 0.0) && st.stance != STANCE_PRONE && mf > 0.15 && st.vy > -3.5
                pi = Int32(0)
                while pi < Int32(2) && !started_mantle
                    pdist = pi == Int32(0) ? 0.64 : 0.90
                    probe_x = nx + fx * pdist
                    probe_z = nz + fz * pdist
                    ledge_y = _floor_height_under(st, probe_x, ny, probe_z, PLR_RADIUS * 0.85, 1.38)
                    dh = ledge_y - ny
                    if dh >= 0.45 && dh <= 1.35 && !_collides_world(st, probe_x, ledge_y, probe_z, PLR_RADIUS, PLR_STAND_H)
                        st.mantle_dur = 0.24
                        st.mantle_t = 0.24
                        st.mantle_x0 = nx; st.mantle_y0 = ny; st.mantle_z0 = nz
                        st.mantle_x1 = probe_x; st.mantle_y1 = ledge_y; st.mantle_z1 = probe_z
                        st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
                        st.grounded = Int32(0); st.sprinting = Int32(0); st.stance = STANCE_STAND
                        st.jump_buf_t = 0.0; st.air_peak_y = ledge_y
                        started_mantle = true
                    end
                    pi += Int32(1)
                end
            end

            if !started_mantle
                did_jump = false
                if st.jump_buf_t > 0.0 && (st.grounded == Int32(1) || st.coyote_t > 0.0 || lad_i > Int32(0) || was_on_ladder == Int32(1)) && st.stance != STANCE_PRONE
                    st.stance = STANCE_STAND
                    fatigue_mult = 1.0 - 0.32 * st.jump_fatigue
                    st.vy = IW4_JUMP_VEL * fatigue_mult
                    st.jump_fatigue = snap_clamp(st.jump_fatigue + 0.50, 0.0, 1.0)
                    st.grounded = Int32(0)
                    st.coyote_t = 0.0
                    st.jump_buf_t = 0.0
                    st.air_peak_y = ny
                    did_jump = true
                end

                st.vy -= IW4_GRAVITY * dt
                next_y = ny + st.vy * dt
                # Ceiling collision check (prevents bonking through crawlspace / container roofs)
                if st.vy > 0.0 && _collides_world(st, nx, next_y, nz, PLR_RADIUS, col_h)
                    st.vy = 0.0
                else
                    ny = next_y
                end
                if ny > st.air_peak_y; st.air_peak_y = ny; end

                # Exact IW4 18-inch (0.4572m) downhill step-down tolerance so running down pipes never bounces!
                fl = _floor_height_under(st, nx, ny, nz, PLR_RADIUS, IW4_STEP_SIZE)
                if was_grounded == Int32(1) && !did_jump && st.vy <= 0.0 && ny > fl && (ny - fl) <= IW4_STEP_SIZE
                    ny = fl; st.vy = 0.0; st.grounded = Int32(1)
                    st.air_peak_y = ny
                elseif ny <= fl
                    if was_grounded == Int32(0)
                        drop = st.air_peak_y - fl
                        if st.vy < -3.2
                            st.land_slow = 0.18
                        end
                        if drop > 1.8
                            lp = snap_clamp((drop - 1.8) * 0.045, 0.0, 0.22)
                            if lp > st.fall_punch; st.fall_punch = lp; end
                        end
                        # Exact IW4 fall damage: linear from 3.25m to 100 dmg at 7.62m
                        if drop > IW4_FALL_MIN_H
                            raw_dmg = ((drop - IW4_FALL_MIN_H) / (IW4_FALL_MAX_H - IW4_FALL_MIN_H)) * 100.0
                            # Safe perk handling: Lightweight (perk2==1) or Marathon (perk1==1) mitigates fall damage
                            if st.perk2 == Int32(1)
                                raw_dmg = raw_dmg * 0.50
                                if raw_dmg > 60.0; raw_dmg = 60.0; end
                            elseif st.perk1 == Int32(1)
                                raw_dmg = raw_dmg * 0.70
                            end
                            if raw_dmg >= 1.0
                                st.hp -= raw_dmg
                                st.regen_delay = 5.0
                                st.hurt_flash = snap_clamp(0.35 + raw_dmg * 0.005, 0.35, 0.85)
                                fp = snap_clamp(0.08 + raw_dmg * 0.0022, 0.08, 0.28)
                                if fp > st.fall_punch; st.fall_punch = fp; end
                                st.ev_hurt = Int32(1)
                                if st.hp <= 0.0
                                    st.hp = 0.0; st.deaths += Int32(1); st.streak = Int32(0)
                                    st.respawn_timer = 1.8; st.ev_player_died = Int32(1)
                                end
                            end
                        end
                    end
                    ny = fl; st.vy = 0.0; st.grounded = Int32(1)
                    st.air_peak_y = ny
                else
                    st.grounded = Int32(0)
                end
            end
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
    can_fire = (st.fire_cd <= 0.0 && st.reload_timer <= 0.0 && st.switch_timer <= 0.0 && st.sprint_out <= 0.0 && st.on_ladder == Int32(0) && st.mantle_t <= 0.0)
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

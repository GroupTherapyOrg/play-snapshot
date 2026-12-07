# SnapSim.jl - Pure-Julia WasmGC FPS Simulation Engine (play.snapshot.show)
# Literal 2009 IW4 / Xbox 360 physics, movement, stances, full MW2 combat sandbox,
# 3 iconic maps (Oil Yard, Concourse, Boneyard), 4 game modes (FFA, TDM, Domination, 1v1),
# Floyd-Warshall tactical bots, remote multiplayer slots, and Final Killcam replay buffer.
# World unit conversion: 1 IW4 unit = 1 inch = 0.0254 m.

const IW4_U = 0.0254

const SNAP_MAX_BRUSHES = Int32(256)
const SNAP_NUM_BOTS    = Int32(6)
const SNAP_NUM_WPS     = Int32(30)
const SNAP_WP_MAX_DEG  = Int32(6)
const SNAP_MAX_TRACERS = Int32(20)
const SNAP_NUM_WEAPS   = Int32(4)
const SNAP_NUM_FLAGS   = Int32(3)
const SNAP_KF_SLOTS    = Int32(4)
const MAX_REMOTES      = Int32(7)
const SNAP_MAX_REMOTES = Int32(7)
const KC_LEN           = Int32(240)
const SNAP_KC_LEN      = Int32(240)

# Map IDs
const MAP_OILYARD   = Int32(0)
const MAP_CONCOURSE = Int32(1)
const MAP_BONEYARD  = Int32(2)

# Mode IDs
const MODE_FFA = Int32(0)
const MODE_TDM = Int32(1)
const MODE_DOM = Int32(2)
const MODE_1V1 = Int32(3)

# Material IDs (penetrable when <= 0.45m thick: MAT_WOOD, MAT_STEEL, MAT_CORR, MAT_BLUE_CORR)
const MAT_SAND      = Int32(1)
const MAT_CONC      = Int32(2)
const MAT_CORR      = Int32(3)
const MAT_HAZARD    = Int32(4)
const MAT_STEEL     = Int32(5)
const MAT_WOOD      = Int32(6)
const MAT_LADDER    = Int32(7)
const MAT_BLUE_CORR = Int32(8)
const MAT_PROP      = Int32(9)

# Weapon IDs (exact 2009 IW4 datamined stats)
const WEAP_CARBINE = Int32(0)  # M4-09 (M4A1 spec: 857 RPM, 30-20 dmg, 0.25s ADS, 95% mob)
const WEAP_SNIPER  = Int32(1)  # INT-338 (Intervention spec: 65 RPM, 70-70 dmg 1.5x chest/head, 0.40s ADS, 100% mob)
const WEAP_SMG     = Int32(2)  # UMP-45 (UMP45 spec: 666 RPM, 40-35 dmg, 0.20s ADS, 100% mob)
const WEAP_DEAGLE  = Int32(3)  # Desert Eagle .50 AE (320 RPM semi-auto, 50-35 dmg, 0.14s ADS, 100% mob)

# Killfeed special weapon IDs
const WEAP_MELEE   = Int32(4)
const WEAP_FRAG    = Int32(5)
const WEAP_STRIKE  = Int32(6)
const WEAP_HARRIER = Int32(7)
const WEAP_FALL    = Int32(8)

# Extended action bitmask flags for snap_tick! btn_extra
const BTN_EXTRA_MELEE   = Int32(1)
const BTN_EXTRA_FRAG    = Int32(2)
const BTN_EXTRA_STUN    = Int32(4)
const BTN_EXTRA_SWAP    = Int32(8)
const BTN_EXTRA_HARRIER = Int32(16)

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
const IW4_UAV_SONAR_RANGE       = 28.0                   # Radial expanding sonar ring max range (m)
const ARENA_LIMIT               = 19.2

# Stance enum: 0 = Standing, 1 = Crouching, 2 = Prone
const STANCE_STAND  = Int32(0)
const STANCE_CROUCH = Int32(1)
const STANCE_PRONE  = Int32(2)

# Perks (functional IW4 defaults)
# perk1: 0 = Sleight of Hand Pro (0.667x ADS + 0.5x reload), 1 = Marathon (unlimited sprint + fall mitigation)
# perk2: 0 = Stopping Power (1.4x bullet dmg), 1 = Lightweight (1.07x move speed + fall mitigation)
# perk3: 0 = Steady Aim (0.65x hip spread), 1 = Ninja (silent footsteps)

mutable struct SnapSimState
    initialized::Int32
    rng::Int32
    sim_time::Float64
    mode::Int32          # 0 = menu/lobby showcase orbit, 1 = active combat, 2 = match victory
    match_time::Float64  # 600.0s (10:00 MW2 match timer)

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

    # Ammo per weapon (length 4: M4A1, Intervention, UMP45, Desert Eagle)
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

    # Round 2: Multi-map, Multi-mode & Domination flags
    map_id::Int32
    mode_id::Int32
    player_team::Int32
    team_score_a::Int32
    team_score_b::Int32
    active_bot_count::Int32
    flag_x::Vector{Float64}
    flag_y::Vector{Float64}
    flag_z::Vector{Float64}
    flag_owner::Vector{Int32}
    flag_prog::Vector{Float32}
    dom_score_accum::Float64

    # Round 2: Remote multiplayer player slots (MAX_REMOTES = 7)
    rem_active::Vector{Int32}
    rem_x::Vector{Float64}
    rem_y::Vector{Float64}
    rem_z::Vector{Float64}
    rem_yaw::Vector{Float64}
    rem_pitch::Vector{Float64}
    rem_hp::Vector{Float64}
    rem_team::Vector{Int32}
    rem_weap::Vector{Int32}
    rem_fire_t::Vector{Float64}
    rem_hit_t::Vector{Float64}
    rem_kills::Vector{Int32}
    rem_deaths::Vector{Int32}
    ev_hit_remote_idx::Int32
    ev_hit_remote_dmg::Float64
    ev_hit_remote_head::Int32

    # Round 2: Secondary loadout, swap, melee, frag, stun, penetration, flinch
    class_primary::Int32
    class_secondary::Int32
    weap_swap_timer::Float32
    melee_timer::Float32
    melee_lunge_t::Float32
    ev_melee::Int32
    prev_extra::Int32

    frag_ammo::Int32
    frag_active::Int32
    frag_x::Float64
    frag_y::Float64
    frag_z::Float64
    frag_vx::Float64
    frag_vy::Float64
    frag_vz::Float64
    frag_fuse::Float64
    ev_frag_boom::Int32
    frag_boom_x::Float64
    frag_boom_y::Float64
    frag_boom_z::Float64

    stun_ammo::Int32
    stun_active::Int32
    stun_x::Float64
    stun_y::Float64
    stun_z::Float64
    stun_vx::Float64
    stun_vy::Float64
    stun_vz::Float64
    stun_fuse::Float64
    ev_stun_boom::Int32
    stun_boom_x::Float64
    stun_boom_y::Float64
    stun_boom_z::Float64
    player_stun_t::Float32

    ev_wallbang::Int32
    flinch_pitch::Float64
    flinch_yaw::Float64

    # Round 2: 7-Kill Harrier / Attack Chopper streak
    streak_harrier_ready::Int32
    harrier_timer::Float32
    harrier_x::Float64
    harrier_y::Float64
    harrier_z::Float64
    harrier_yaw::Float64
    harrier_fire_t::Float32
    harrier_angle::Float64
    ev_harrier_shot::Int32
    harrier_tx::Float64
    harrier_ty::Float64
    harrier_tz::Float64

    # Round 2: Final Killcam circular replay buffer (KC_LEN = 240)
    kc_head::Int32
    kc_count::Int32
    kc_active::Int32
    kc_play_t::Float64
    kc_play_idx::Int32
    kc_killer::Int32
    kc_victim::Int32
    kc_weap::Int32
    kc_px::Vector{Float64}
    kc_py::Vector{Float64}
    kc_pz::Vector{Float64}
    kc_yaw::Vector{Float64}
    kc_pitch::Vector{Float64}
    kc_weap_buf::Vector{Int32}
    kc_ads::Vector{Float64}
    kc_fire::Vector{Int32}
    kc_bx::Vector{Float64}
    kc_by::Vector{Float64}
    kc_bz::Vector{Float64}

    # Round 2: 4-slot per-tick killfeed ring
    ev_kf_count::Int32
    ev_kf_killer::Vector{Int32}
    ev_kf_victim::Vector{Int32}
    ev_kf_weap::Vector{Int32}
    ev_kf_head::Vector{Int32}

    # Round 2: Smart Floyd-Warshall navgraph & tactical bot state
    nav_next::Vector{Int32}
    nav_dist::Vector{Float64}
    wp_sheltered::Vector{Int32}
    bot_weap::Vector{Int32}
    bot_ammo::Vector{Int32}
    bot_reload_t::Vector{Float64}
    bot_stun_t::Vector{Float64}
    bot_alert_t::Vector{Float64}
    bot_alert_x::Vector{Float64}
    bot_alert_z::Vector{Float64}
    bot_goal_wp::Vector{Int32}

    # Round 3: Smooth 100ms remote interpolation, 8-slot mapping, MP kill credit & smooth killcam
    rem_slot::Vector{Int32}
    rem_prev_x::Vector{Float64}
    rem_prev_y::Vector{Float64}
    rem_prev_z::Vector{Float64}
    rem_prev_yaw::Vector{Float64}
    rem_prev_pitch::Vector{Float64}
    rem_tgt_x::Vector{Float64}
    rem_tgt_y::Vector{Float64}
    rem_tgt_z::Vector{Float64}
    rem_tgt_yaw::Vector{Float64}
    rem_tgt_pitch::Vector{Float64}
    rem_interp_t::Vector{Float32}
    ev_kill::Int32
    mp_kf_count::Int32
    mp_kf_killer::Vector{Int32}
    mp_kf_victim::Vector{Int32}
    mp_kf_weap::Vector{Int32}
    mp_kf_head::Vector{Int32}
    mp_ev_kill::Int32
    mp_ev_hit::Int32
    mp_ev_streak::Int32
    mp_ev_medal::Int32
    mp_ev_hurt::Int32
    mp_ev_died::Int32
    mp_ev_wallbang::Int32
    kc_play_idx1::Int32
    kc_play_frac::Float32
    kc_killer_id::Int32
    kc_bot_alive::Vector{Int32}
    kc_byaw::Vector{Float64}
    # Round 4: Full MP stance/weapon hit sync, differentiated spawns & dry-fire
    player_slot::Int32
    desired_bot_cap::Int32
    ev_hit_remote_weap::Int32
    ev_dry_fire::Int32
    rem_flags::Vector{Int32}
    # Round 5: Zero-alloc fixed-capacity pending remote hit queue (multi-target blasts)
    rem_hit_q_idx::Vector{Int32}
    rem_hit_q_dmg::Vector{Float64}
    rem_hit_q_head::Vector{Int32}
    rem_hit_q_weap::Vector{Int32}
    rem_hit_q_cnt::Int32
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
        # Round 2: Multi-map, Multi-mode & Domination flags
        MAP_OILYARD, MODE_FFA, Int32(1), Int32(0), Int32(0), SNAP_NUM_BOTS,
        Float64[], Float64[], Float64[], Int32[], Float32[], 0.0,
        # Round 2: Remote multiplayer slots
        Int32[], Float64[], Float64[], Float64[], Float64[], Float64[], Float64[],
        Int32[], Int32[], Float64[], Float64[], Int32[], Int32[],
        Int32(-1), 0.0, Int32(0),
        # Round 2: Secondary, swap, melee, frag, stun, wallbang, flinch
        WEAP_CARBINE, WEAP_DEAGLE, 0.0f0, 0.0f0, 0.0f0, Int32(0), Int32(0),
        Int32(1), Int32(0), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), 0.0, 0.0, 0.0,
        Int32(2), Int32(0), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), 0.0, 0.0, 0.0, 0.0f0,
        Int32(0), 0.0, 0.0,
        # Round 2: Harrier streak
        Int32(0), 0.0f0, 0.0, 16.5, 0.0, 0.0, 0.0f0, 0.0, Int32(0), 0.0, 0.0, 0.0,
        # Round 2: Killcam buffer
        Int32(1), Int32(0), Int32(0), 0.0, Int32(1), Int32(-1), Int32(-1), Int32(0),
        Float64[], Float64[], Float64[], Float64[], Float64[], Int32[], Float64[], Int32[],
        Float64[], Float64[], Float64[],
        # Round 2: 4-slot killfeed ring
        Int32(0), Int32[], Int32[], Int32[], Int32[],
        # Round 2: Floyd-Warshall & tactical bots
        Int32[], Float64[], Int32[], Int32[], Int32[], Float64[], Float64[], Float64[], Float64[], Float64[], Int32[],
        # Round 3: Smooth remote interpolation, 8-slot mapping, MP latches & smooth killcam
        Int32[],
        Float64[], Float64[], Float64[], Float64[], Float64[],
        Float64[], Float64[], Float64[], Float64[], Float64[],
        Float32[],
        Int32(0),
        Int32(0), Int32[], Int32[], Int32[], Int32[],
        Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0),
        Int32(1), 0.0f0, Int32(-1), Int32[], Float64[],
        # Round 4 fields
        Int32(1), Int32(-1), Int32(0), Int32(0), Int32[],
        # Round 5 fields
        Int32[], Float64[], Int32[], Int32[], Int32(0),
    )
end

# Exact IW4 weapon specifications (Marvel4 / Den Kirson datamined MW2 tables + Desert Eagle .50 AE)
@inline function weap_mag_cap(w::Int32)::Int32
    if w == WEAP_SNIPER
        return Int32(5)   # Intervention: 5-round .408 CheyTac box mag
    elseif w == WEAP_SMG
        return Int32(32)  # UMP45: 32-round mag
    elseif w == WEAP_DEAGLE
        return Int32(7)   # Desert Eagle .50 AE: 7-round mag
    end
    return Int32(30)      # M4A1: 30-round STANAG mag
end

@inline function weap_reserve_cap(w::Int32)::Int32
    if w == WEAP_SNIPER
        return Int32(25)
    elseif w == WEAP_SMG
        return Int32(96)
    elseif w == WEAP_DEAGLE
        return Int32(35)
    end
    return Int32(120)
end

@inline function weap_fire_interval(w::Int32)::Float64
    if w == WEAP_SNIPER
        return 0.92       # Intervention: ~65 RPM bolt cycle
    elseif w == WEAP_SMG
        return 0.090      # UMP45: 666 RPM
    elseif w == WEAP_DEAGLE
        return 0.1875     # Desert Eagle: 320 RPM semi-auto
    end
    return 0.070          # M4A1: 857 RPM
end

@inline function weap_ads_time(w::Int32, perk1::Int32)::Float64
    base = w == WEAP_SNIPER ? 0.40 : (w == WEAP_SMG ? 0.20 : (w == WEAP_DEAGLE ? 0.14 : 0.25))
    # Exact Marvel4 Sleight of Hand Pro: +50% ADS speed (time / 1.5)
    return perk1 == Int32(0) ? (base / 1.5) : base
end

@inline function weap_reload_time(w::Int32, perk1::Int32)::Float64
    base = w == WEAP_SNIPER ? 3.00 : (w == WEAP_SMG ? 2.50 : (w == WEAP_DEAGLE ? 1.55 : 2.03))
    return perk1 == Int32(0) ? (base * 0.5) : base
end

@inline function weap_mobility(w::Int32)::Float64
    # Exact Marvel4 mobility scales: M4A1 95%, Intervention 100%, UMP45 100%, Deagle 100%
    return w == WEAP_CARBINE ? 0.95 : 1.00
end

@inline function weap_ads_move_scale(w::Int32)::Float64
    # Exact Marvel4 ADS strafe scales: M4A1 38%, Intervention 40%, UMP45 80%, Deagle 80%
    if w == WEAP_SNIPER
        return 0.40
    elseif w == WEAP_SMG || w == WEAP_DEAGLE
        return 0.80
    end
    return 0.38
end

@inline function weap_centerspeed(w::Int32)::Float64
    # Exact Marvel4 centerspeed: M4A1 1500, Intervention 500, UMP45 1600, Deagle 1400
    if w == WEAP_SNIPER
        return 5.0
    elseif w == WEAP_SMG
        return 16.0
    elseif w == WEAP_DEAGLE
        return 14.0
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
    elseif w == WEAP_DEAGLE
        # Desert Eagle .50 AE: 50 up to 500u, drops linearly to 35 at 1000u; 1.4x head
        if dist_u <= 500.0
            base = 50.0
        elseif dist_u >= 1000.0
            base = 35.0
        else
            t = (dist_u - 500.0) / 500.0
            base = 50.0 - 15.0 * t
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
    return w == WEAP_CARBINE || w == WEAP_SMG
end

@inline function mode_default_score_limit(mode_id::Int32)::Int32
    if mode_id == MODE_TDM
        return Int32(50)
    elseif mode_id == MODE_DOM
        return Int32(100)
    elseif mode_id == MODE_1V1
        return Int32(15)
    end
    return Int32(30)
end

@inline function _is_hostile_teams(mode_id::Int32, team_a::Int32, team_b::Int32)::Bool
    if mode_id == MODE_FFA || mode_id == MODE_1V1
        return true
    end
    return team_a != team_b
end

@inline function _is_penetrable_mat(mat::Int32)::Bool
    return mat == MAT_WOOD || mat == MAT_STEEL || mat == MAT_CORR || mat == MAT_BLUE_CORR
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

@inline function _add_aabb!(
    st::SnapSimState,
    x0::Float64, x1::Float64,
    y0::Float64, y1::Float64,
    z0::Float64, z1::Float64,
    mat::Int32,
)::Nothing
    return _add_brush!(
        st,
        0.5 * (x0 + x1), 0.5 * (y0 + y1), 0.5 * (z0 + z1),
        0.5 * (x1 - x0), 0.5 * (y1 - y0), 0.5 * (z1 - z0),
        mat,
    )
end

function _set_flag!(st::SnapSimState, idx::Int32, x::Float64, y::Float64, z::Float64)::Nothing
    @inbounds begin
        st.flag_x[idx] = x
        st.flag_y[idx] = y
        st.flag_z[idx] = z
        st.flag_owner[idx] = Int32(0)
        st.flag_prog[idx] = 0.0f0
    end
    return nothing
end

# =============================================================================
# MAP 0: DESERT OIL-YARD (12-ZONE RUST SCALE + FULL BLENDER PROP PARITY)
# =============================================================================
function _build_yard09_map!(st::SnapSimState)::Nothing
    st.brush_count = Int32(0)

    # 0. Desert Sand Floor & Perimeter Concrete Compound Walls (+/-20m -> ~38.4m longshot sightlines!)
    _add_brush!(st, 0.0, -0.35, 0.0, 22.0, 0.35, 22.0, MAT_SAND)
    _add_brush!(st,  0.0, 2.5, -20.2, 20.8, 2.5, 0.5, MAT_CONC) # North wall
    _add_brush!(st,  0.0, 2.5,  20.2, 20.8, 2.5, 0.5, MAT_CONC) # South wall
    _add_brush!(st, -20.2, 2.5,  0.0, 0.5, 2.5, 20.8, MAT_CONC) # West wall
    _add_brush!(st,  20.2, 2.5,  0.0, 0.5, 2.5, 20.8, MAT_CONC) # East wall
    _add_brush!(st,  0.0, 5.15, -20.2, 20.8, 0.16, 0.55, MAT_HAZARD)
    _add_brush!(st,  0.0, 5.15,  20.2, 20.8, 0.16, 0.55, MAT_HAZARD)
    _add_brush!(st, -20.2, 5.15,  0.0, 0.55, 0.16, 20.8, MAT_HAZARD)
    _add_brush!(st,  20.2, 5.15,  0.0, 0.55, 0.16, 20.8, MAT_HAZARD)

    # =========================================================================
    # ZONE 1: CENTRAL 3-TIER REFINERY TOWER (x in [-3.2, 3.2], z in [-3.2, 3.2])
    # =========================================================================
    _add_brush!(st, -3.0, 2.85, -3.0, 0.32, 2.85, 0.32, MAT_STEEL)
    _add_brush!(st,  3.0, 2.85, -3.0, 0.32, 2.85, 0.32, MAT_STEEL)
    _add_brush!(st, -3.0, 2.85,  3.0, 0.32, 2.85, 0.32, MAT_STEEL)
    _add_brush!(st,  3.0, 2.85,  3.0, 0.32, 2.85, 0.32, MAT_STEEL)
    # Under-tower concrete foundation & dark low-clearance crouch/prone crawlspace (ceiling bottom at y=1.32m!)
    _add_brush!(st, -1.8, 0.66,  0.0, 0.72, 0.66, 2.2, MAT_CONC)
    _add_brush!(st,  1.8, 0.66,  0.0, 0.72, 0.66, 2.2, MAT_CONC)
    _add_brush!(st,  0.0, 1.56,  0.0, 2.45, 0.24, 2.2, MAT_STEEL)
    # Mid wrap-around grated platform (y = 2.55m top)
    _add_brush!(st,  0.0, 2.43,  0.0, 3.35, 0.12, 3.35, MAT_STEEL)
    # Mid-deck chest-high 48u (1.22m) guardrails
    _add_brush!(st, -2.1, 3.08, -3.25, 0.95, 0.52, 0.14, MAT_STEEL)
    _add_brush!(st,  2.1, 3.08, -3.25, 0.95, 0.52, 0.14, MAT_STEEL)
    _add_brush!(st, -2.1, 3.08,  3.25, 0.95, 0.52, 0.14, MAT_STEEL)
    _add_brush!(st,  2.1, 3.08,  3.25, 0.95, 0.52, 0.14, MAT_STEEL)
    _add_brush!(st,  3.25, 3.08, -1.4, 0.14, 0.52, 1.55, MAT_STEEL)
    # Exposed Top Sniper Nest Deck (y = 5.35m top) + corner cover plates
    _add_brush!(st,  0.0, 5.23,  0.0, 3.15, 0.12, 3.15, MAT_HAZARD)
    _add_brush!(st, -1.7, 5.85, -3.05, 1.15, 0.50, 0.12, MAT_STEEL)
    _add_brush!(st,  1.7, 5.85, -3.05, 1.15, 0.50, 0.12, MAT_STEEL)
    _add_brush!(st, -3.05, 5.85,  0.0, 0.12, 0.50, 1.85, MAT_STEEL)
    _add_brush!(st,  3.05, 5.85,  0.0, 0.12, 0.50, 1.85, MAT_STEEL)
    # Both central refinery smokestacks
    _add_brush!(st, -1.05, 9.80, -1.05, 0.60, 9.80, 0.60, MAT_PROP)
    _add_brush!(st,  1.25, 7.35, -1.25, 0.32, 4.85, 0.32, MAT_PROP)
    # West Stepped Exhaust Pipe Ramp + 3 concrete support piers beneath pipe
    _add_brush!(st, -8.3, 0.21, 0.0, 0.65, 0.21, 0.85, MAT_PROP)
    _add_brush!(st, -7.3, 0.42, 0.0, 0.65, 0.42, 0.85, MAT_PROP)
    _add_brush!(st, -6.3, 0.63, 0.0, 0.65, 0.63, 0.85, MAT_PROP)
    _add_brush!(st, -5.3, 0.84, 0.0, 0.65, 0.84, 0.85, MAT_PROP)
    _add_brush!(st, -4.3, 1.05, 0.0, 0.65, 1.05, 0.85, MAT_PROP)
    _add_brush!(st, -3.6, 1.24, 0.0, 0.48, 1.24, 0.85, MAT_PROP)
    _add_brush!(st, -7.6, 0.19, 0.0, 0.34, 0.19, 0.72, MAT_CONC)
    _add_brush!(st, -5.8, 0.46, 0.0, 0.34, 0.46, 0.72, MAT_CONC)
    _add_brush!(st, -4.0, 0.75, 0.0, 0.34, 0.75, 0.72, MAT_CONC)
    # Climbable Steel Ladders (mat = 7 -> non-solid climb triggers)
    _add_brush!(st,  0.0, 2.75,  3.56, 0.44, 2.75, 0.22, MAT_LADDER)
    _add_brush!(st,  3.56, 1.35, 1.60, 0.22, 1.35, 0.44, MAT_LADDER)

    # =========================================================================
    # ZONE 2 & 3: NORTH ELEVATED PIPELINE + A-FRAME PIERS + NW OIL DERRICK
    # =========================================================================
    _add_brush!(st, -0.5, 2.38, -12.8, 13.8, 0.17, 0.65, MAT_CORR)
    _add_brush!(st,  0.0, 2.38,  -8.0, 0.62, 0.17, 4.9,  MAT_CORR)
    # 5 North Pipeline steel A-frame support piers (exact build_world_and_bots.py parity!)
    _add_brush!(st, -10.0, 1.11, -12.8, 0.26, 1.11, 0.60, MAT_STEEL)
    _add_brush!(st,  -4.0, 1.11, -12.8, 0.26, 1.11, 0.60, MAT_STEEL)
    _add_brush!(st,   2.0, 1.11, -12.8, 0.26, 1.11, 0.60, MAT_STEEL)
    _add_brush!(st,   8.0, 1.11, -12.8, 0.26, 1.11, 0.60, MAT_STEEL)
    _add_brush!(st,  12.6, 1.11, -12.8, 0.26, 1.11, 0.60, MAT_STEEL)
    # NW Oil Derrick elevated corner deck (y = 2.45m) + sheltered tunnel + 4 Derrick steel legs
    _add_brush!(st, -14.8, 2.30, -14.8, 3.0, 0.15, 2.6, MAT_STEEL)
    _add_brush!(st, -17.5, 1.15, -14.8, 0.35, 1.15, 2.5, MAT_STEEL)
    _add_brush!(st, -14.8, 1.15, -17.1, 2.9, 1.15, 0.35, MAT_CONC)
    # 4 Derrick steel corner legs (exact build_world_and_bots.py corners on elevated deck)
    _add_brush!(st, -16.8, 4.95, -16.6, 0.14, 2.50, 0.14, MAT_STEEL)
    _add_brush!(st, -13.2, 4.95, -16.6, 0.14, 2.50, 0.14, MAT_STEEL)
    _add_brush!(st, -16.8, 4.95, -13.4, 0.14, 2.50, 0.14, MAT_STEEL)
    _add_brush!(st, -13.2, 4.95, -13.4, 0.14, 2.50, 0.14, MAT_STEEL)
    # Sloped NW corner pipe steps + 2 concrete NW pipe support piers
    _add_brush!(st, -15.0, 0.21,  -8.0, 0.72, 0.21, 0.65, MAT_PROP)
    _add_brush!(st, -15.0, 0.42,  -9.0, 0.72, 0.42, 0.65, MAT_PROP)
    _add_brush!(st, -15.0, 0.63, -10.0, 0.72, 0.63, 0.65, MAT_PROP)
    _add_brush!(st, -15.0, 0.84, -11.0, 0.72, 0.84, 0.65, MAT_PROP)
    _add_brush!(st, -15.0, 1.05, -12.0, 0.72, 1.05, 0.65, MAT_PROP)
    _add_brush!(st, -15.0, 0.24,  -8.6, 0.68, 0.24, 0.34, MAT_CONC)
    _add_brush!(st, -15.0, 0.525,-10.6, 0.68, 0.525,0.34, MAT_CONC)

    # =========================================================================
    # ZONE 4 & 5: WEST BLUE CONTAINERS (ONE HOLLOW WALK-THROUGH!) + SW LOADING DOCK
    # =========================================================================
    _add_brush!(st, -14.2, 1.32, -3.6, 1.45, 1.32, 3.1, MAT_BLUE_CORR)
    _add_brush!(st, -12.05, 0.66, -3.60, 0.70, 0.66, 1.15, MAT_WOOD)
    # South HOLLOW Walk-Through Blue Shipping Container (0.32m penetrable walls!)
    _add_brush!(st, -15.55, 1.32, 4.4, 0.16, 1.32, 3.2, MAT_BLUE_CORR)
    _add_brush!(st, -12.85, 1.32, 4.4, 0.16, 1.32, 3.2, MAT_BLUE_CORR)
    _add_brush!(st, -14.20, 2.52, 4.4, 1.50, 0.14, 3.2, MAT_BLUE_CORR)
    # SW Loading Dock protected spawn container + barrier crates
    _add_brush!(st, -13.6, 1.32, 14.8, 3.6, 1.32, 1.35, MAT_WOOD)
    _add_brush!(st, -16.8, 0.61, 10.6, 1.2, 0.61, 0.85, MAT_CONC)
    _add_brush!(st, -10.5, 0.61,  1.2, 0.65, 0.61, 1.85, MAT_CONC)

    # =========================================================================
    # ZONE 6, 7 & 8: SOUTH GENERATORS + EXHAUST STACKS, HOLLOW CONTROL ROOM & MAINTENANCE
    # =========================================================================
    _add_brush!(st, -5.4, 0.92, 10.2, 2.1, 0.92, 1.35, MAT_STEEL)
    _add_brush!(st, -5.4, 0.44,  8.3, 1.2, 0.44, 0.65, MAT_WOOD)
    # Generator twin vertical exhaust stacks (exact build_world_and_bots.py parity)
    _add_brush!(st, -6.8, 2.265, 10.6, 0.11, 0.485, 0.11, MAT_STEEL)
    _add_brush!(st, -6.4, 2.165, 10.6, 0.10, 0.385, 0.10, MAT_STEEL)
    # Hollow Control Room (exact 1:1 Blender parity + interior control console desk!)
    _add_brush!(st,  0.20,  1.22, 12.93, 2.10,  1.22,  0.12, MAT_CONC) # South wall
    _add_brush!(st, -1.375, 1.22,  9.87, 0.525, 1.22,  0.12, MAT_CONC) # North wall west pier
    _add_brush!(st,  1.375, 1.22,  9.87, 0.925, 1.22,  0.12, MAT_CONC) # North wall east pier
    _add_brush!(st, -0.20,  2.30,  9.87, 0.65,  0.14,  0.12, MAT_CONC) # North door lintel
    _add_brush!(st,  2.18,  1.22, 10.37, 0.12,  1.22,  0.38, MAT_CONC) # East wall north pier
    _add_brush!(st,  2.18,  1.22, 12.43, 0.12,  1.22,  0.38, MAT_CONC) # East wall south pier
    _add_brush!(st,  2.18,  2.30, 11.40, 0.12,  0.14,  0.65, MAT_CONC) # East door lintel
    _add_brush!(st, -1.78,  1.22, 10.32, 0.12,  1.22,  0.33, MAT_CONC) # West wall north pier
    _add_brush!(st, -1.78,  1.22, 12.48, 0.12,  1.22,  0.33, MAT_CONC) # West wall south pier
    _add_brush!(st, -1.78,  0.525,11.40, 0.12,  0.525, 0.75, MAT_CONC) # West window sill
    _add_brush!(st, -1.78,  2.20, 11.40, 0.12,  0.24,  0.75, MAT_CONC) # West window lintel
    _add_brush!(st,  0.20,  2.51, 11.40, 2.22,  0.11,  1.77, MAT_STEEL) # Roof slab
    # Control Room interior refinery console desk tucked against South wall
    _add_brush!(st,  0.15,  0.48, 12.52, 0.95,  0.48,  0.28, MAT_STEEL)
    # Maintenance crates & headglitch cover south-east of tower
    _add_brush!(st,  5.6, 0.61,  9.8, 1.5, 0.61, 0.95, MAT_WOOD)
    _add_brush!(st,  6.2, 0.61,  5.2, 0.95, 0.61, 1.1, MAT_CORR)

    # =========================================================================
    # ZONE 9: SE FUEL DEPOT (CYLINDRICAL OIL SILOS + 2-BOX FUEL TANKER HULL)
    # =========================================================================
    _add_brush!(st, 14.6, 2.20, 14.5, 1.45, 2.20, 1.45, MAT_PROP)
    _add_brush!(st, 14.6, 1.80, 10.6, 1.45, 1.80, 1.45, MAT_PROP)
    # Realistic 2-box Fuel Tanker Truck hull: lower engine hood (y=0..1.27) + taller cab/tank (y=0..2.36)!
    _add_brush!(st,  7.95, 0.635, 14.0, 0.65, 0.635, 0.94, MAT_PROP) # Lower front engine hood (shoot cleanly over!)
    _add_brush!(st, 10.65, 1.18,  14.0, 2.05, 1.18,  0.96, MAT_PROP) # Taller cab & cylindrical fuel tank

    # =========================================================================
    # ZONE 10, 11 & 12: EAST RED CONTAINERS, HOLLOW COMMS SHACK & NE FRONT GATE
    # =========================================================================
    _add_brush!(st, 14.6, 1.32,  1.8, 1.45, 1.32, 3.6, MAT_CORR)
    _add_brush!(st, 12.6, 0.61,  1.8, 0.65, 0.61, 1.25, MAT_WOOD)
    # Hollow Comms Shack
    _add_brush!(st, 15.08,  1.47, -7.80, 0.12,  1.47,  1.65, MAT_CONC)
    _add_brush!(st, 10.92,  1.47, -8.90, 0.12,  1.47,  0.55, MAT_CONC)
    _add_brush!(st, 10.92,  1.47, -6.60, 0.12,  1.47,  0.45, MAT_CONC)
    _add_brush!(st, 10.92,  2.57, -7.70, 0.12,  0.37,  0.65, MAT_CONC)
    _add_brush!(st, 11.695, 1.47, -9.33, 0.655, 1.47,  0.12, MAT_CONC)
    _add_brush!(st, 14.305, 1.47, -9.33, 0.655, 1.47,  0.12, MAT_CONC)
    _add_brush!(st, 13.00,  2.57, -9.33, 0.65,  0.37,  0.12, MAT_CONC)
    _add_brush!(st, 11.645, 1.47, -6.27, 0.605, 1.47,  0.12, MAT_CONC)
    _add_brush!(st, 14.355, 1.47, -6.27, 0.605, 1.47,  0.12, MAT_CONC)
    _add_brush!(st, 13.00,  0.525,-6.27, 0.75,  0.525, 0.12, MAT_CONC)
    _add_brush!(st, 13.00,  2.47, -6.27, 0.75,  0.47,  0.12, MAT_CONC)
    _add_brush!(st, 13.00,  3.04, -7.80, 2.32,  0.12,  1.77, MAT_STEEL)
    # NE Front Gate open spawn barriers + north-center cover
    _add_brush!(st, 15.2, 0.61, -15.2, 1.8, 0.61, 0.55, MAT_CONC)
    _add_brush!(st,  6.8, 0.61,  -8.2, 1.3, 0.61, 0.65, MAT_CONC)
    _add_brush!(st, -6.8, 0.61,  -7.8, 1.1, 0.61, 1.10, MAT_WOOD)

    # =========================================================================
    # TACTICAL COVER PROP COLLIDERS (1:1 PARITY WITH oilyard_props.snapmesh)
    # =========================================================================
    # 2 Wooden Pallet Stacks (exact build_world_and_bots.py coordinates)
    _add_brush!(st, -17.5, 0.16, 13.0, 0.74, 0.16, 0.64, MAT_WOOD)
    _add_brush!(st,   4.8, 0.16, 14.2, 0.74, 0.16, 0.64, MAT_WOOD)

    # 4 Sandbag barricades
    _add_brush!(st, 15.2, 0.26, -14.3, 1.12, 0.26, 0.24, MAT_PROP)
    _add_brush!(st, -9.6, 0.26,   1.2, 0.24, 0.26, 0.86, MAT_PROP)
    _add_brush!(st,  6.8, 0.26,  -7.3, 0.86, 0.26, 0.24, MAT_PROP)
    _add_brush!(st, -2.2, 0.26,   4.1, 0.86, 0.26, 0.24, MAT_PROP)

    # 7 Ribbed 55-Gallon Oil Drums
    _add_brush!(st,  -8.6, 0.46,   5.4, 0.31, 0.46, 0.31, MAT_PROP)
    _add_brush!(st,  -7.8, 0.46,   5.9, 0.31, 0.46, 0.31, MAT_PROP)
    _add_brush!(st,   7.6, 0.46,  -4.4, 0.31, 0.46, 0.31, MAT_PROP)
    _add_brush!(st,   8.4, 0.46,  -4.8, 0.31, 0.46, 0.31, MAT_PROP)
    _add_brush!(st,   9.5, 0.46,   8.6, 0.31, 0.46, 0.31, MAT_PROP)
    _add_brush!(st,  10.3, 0.46,   8.2, 0.31, 0.46, 0.31, MAT_PROP)
    _add_brush!(st, -11.2, 0.46, -10.2, 0.31, 0.46, 0.31, MAT_PROP)

    # 3 Wooden Industrial Cable Spools
    _add_brush!(st, -11.2, 0.46,   8.2, 0.62, 0.46, 0.62, MAT_PROP)
    _add_brush!(st,  10.6, 0.46,  -2.5, 0.62, 0.46, 0.62, MAT_PROP)
    _add_brush!(st,  -3.8, 0.46, -15.4, 0.62, 0.46, 0.62, MAT_PROP)

    # Oil Yard Domination Flags (A: SW Yard, B: Central Tower South, C: NE Gate)
    _set_flag!(st, Int32(1), -9.4, 0.0, 11.2)
    _set_flag!(st, Int32(2),  0.0, 0.0, -6.8)
    _set_flag!(st, Int32(3), 13.0, 0.0, -7.8)
    return nothing
end

# =============================================================================
# MAP 1: CONCOURSE (AIRPORT TERMINAL + MEZZANINE + JETBRIDGE + HOLLOW FUSELAGE)
# =============================================================================
function _build_concourse_map!(st::SnapSimState)::Nothing
    st.brush_count = Int32(0)
    _add_aabb!(st, -20.4, 20.4, -0.5, 0.0, -20.4, 20.4, MAT_CONC) # concourse_floor
    _add_aabb!(st, -20.4, -19.8, 0.0, 5.4, -20.4, 20.4, MAT_CONC) # west_terminal_wall
    _add_aabb!(st, -20.4, 2.4, 0.0, 5.4, -20.4, -19.8, MAT_CONC) # north_terminal_wall
    _add_aabb!(st, 2.4, 20.4, 0.0, 4.2, -20.4, -19.8, MAT_CONC) # north_tarmac_wall
    _add_aabb!(st, -20.4, 2.4, 0.0, 5.4, 19.8, 20.4, MAT_CONC) # south_terminal_wall
    _add_aabb!(st, 2.4, 20.4, 0.0, 4.2, 19.8, 20.4, MAT_CONC) # south_tarmac_wall
    _add_aabb!(st, 19.8, 20.4, 0.0, 4.2, -20.4, 20.4, MAT_STEEL) # east_blast_fence
    _add_aabb!(st, 2.0, 2.45, 0.0, 4.8, -19.8, -15.2, MAT_CONC) # gate_wall_n_end
    _add_aabb!(st, 2.0, 2.45, 3.2, 4.8, -15.2, -11.4, MAT_BLUE_CORR) # gate_wall_n_door_header
    _add_aabb!(st, 2.0, 2.45, 0.0, 1.15, -11.4, -2.4, MAT_CONC) # gate_wall_mn_sill
    _add_aabb!(st, 2.0, 2.45, 3.4, 4.8, -11.4, -2.4, MAT_BLUE_CORR) # gate_wall_mn_header
    _add_aabb!(st, 2.0, 2.45, 0.0, 1.15, 2.4, 10.2, MAT_CONC) # gate_wall_ms_sill
    _add_aabb!(st, 2.0, 2.45, 3.4, 4.8, 2.4, 10.2, MAT_BLUE_CORR) # gate_wall_ms_header
    _add_aabb!(st, 2.0, 2.45, 3.2, 4.8, 10.2, 14.4, MAT_BLUE_CORR) # gate_wall_s_door_header
    _add_aabb!(st, 2.0, 2.45, 0.0, 4.8, 14.4, 19.8, MAT_CONC) # gate_wall_s_end
    _add_aabb!(st, -19.8, 2.0, 2.95, 3.2, -19.8, -11.5, MAT_CONC) # north_mezzanine_deck
    _add_aabb!(st, -14.55, -13.85, 0.0, 2.95, -12.15, -11.45, MAT_STEEL) # mezz_col_-14.2
    _add_aabb!(st, -9.35, -8.65, 0.0, 2.95, -12.15, -11.45, MAT_STEEL) # mezz_col_-9.0
    _add_aabb!(st, -4.15, -3.45, 0.0, 2.95, -12.15, -11.45, MAT_STEEL) # mezz_col_-3.8
    _add_aabb!(st, -15.8, -11.2, 3.2, 4.25, -11.85, -11.5, MAT_CONC) # mezz_parapet_w
    _add_aabb!(st, -9.6, -4.2, 3.2, 4.25, -11.85, -11.5, MAT_CONC) # mezz_parapet_e
    _add_aabb!(st, -12.5, -6.5, 3.2, 4.35, -17.2, -15.8, MAT_BLUE_CORR) # mezz_cafe_counter
    _add_aabb!(st, -18.8, -16.2, 0.0, 0.32, -4.3, -3.5, MAT_PROP) # west_escalator_s0
    _add_aabb!(st, -18.8, -16.2, 0.28, 0.64, -5.1, -4.3, MAT_PROP) # west_escalator_s1
    _add_aabb!(st, -18.8, -16.2, 0.6, 0.96, -5.9, -5.1, MAT_PROP) # west_escalator_s2
    _add_aabb!(st, -18.8, -16.2, 0.92, 1.28, -6.7, -5.9, MAT_PROP) # west_escalator_s3
    _add_aabb!(st, -18.8, -16.2, 1.24, 1.6, -7.5, -6.7, MAT_PROP) # west_escalator_s4
    _add_aabb!(st, -18.8, -16.2, 1.56, 1.92, -8.3, -7.5, MAT_PROP) # west_escalator_s5
    _add_aabb!(st, -18.8, -16.2, 1.88, 2.24, -9.1, -8.3, MAT_PROP) # west_escalator_s6
    _add_aabb!(st, -18.8, -16.2, 2.2, 2.56, -9.9, -9.1, MAT_PROP) # west_escalator_s7
    _add_aabb!(st, -18.8, -16.2, 2.52, 2.88, -10.7, -9.9, MAT_PROP) # west_escalator_s8
    _add_aabb!(st, -18.8, -16.2, 2.84, 3.2, -11.5, -10.7, MAT_PROP) # west_escalator_s9
    _add_aabb!(st, -2.2, 0.4, 0.0, 0.32, -4.3, -3.5, MAT_PROP) # east_escalator_s0
    _add_aabb!(st, -2.2, 0.4, 0.28, 0.64, -5.1, -4.3, MAT_PROP) # east_escalator_s1
    _add_aabb!(st, -2.2, 0.4, 0.6, 0.96, -5.9, -5.1, MAT_PROP) # east_escalator_s2
    _add_aabb!(st, -2.2, 0.4, 0.92, 1.28, -6.7, -5.9, MAT_PROP) # east_escalator_s3
    _add_aabb!(st, -2.2, 0.4, 1.24, 1.6, -7.5, -6.7, MAT_PROP) # east_escalator_s4
    _add_aabb!(st, -2.2, 0.4, 1.56, 1.92, -8.3, -7.5, MAT_PROP) # east_escalator_s5
    _add_aabb!(st, -2.2, 0.4, 1.88, 2.24, -9.1, -8.3, MAT_PROP) # east_escalator_s6
    _add_aabb!(st, -2.2, 0.4, 2.2, 2.56, -9.9, -9.1, MAT_PROP) # east_escalator_s7
    _add_aabb!(st, -2.2, 0.4, 2.52, 2.88, -10.7, -9.9, MAT_PROP) # east_escalator_s8
    _add_aabb!(st, -2.2, 0.4, 2.84, 3.2, -11.5, -10.7, MAT_PROP) # east_escalator_s9
    _add_aabb!(st, -8.8, -7.6, 0.0, 4.8, -7.35, -6.25, MAT_CONC) # sec_pillar_-6.8
    _add_aabb!(st, -8.8, -7.6, 0.0, 4.8, -0.55, 0.55, MAT_CONC) # sec_pillar_0.0
    _add_aabb!(st, -8.8, -7.6, 0.0, 4.8, 6.25, 7.35, MAT_CONC) # sec_pillar_6.8
    _add_aabb!(st, -10.4, -9.2, 0.0, 1.15, -4.25, -2.55, MAT_STEEL) # md_n_xray
    _add_aabb!(st, -10.4, -9.2, 0.0, 1.15, 2.55, 4.25, MAT_STEEL) # md_s_xray
    _add_aabb!(st, -8.8, -7.2, 0.0, 1.18, 9.8, 13.8, MAT_CONC) # sec_south_desk
    _add_aabb!(st, -17.6, -11.4, 0.0, 1.15, 14.2, 15.6, MAT_CONC) # checkin_counter_sw
    _add_aabb!(st, -16.8, -14.0, 0.0, 1.15, 4.2, 6.2, MAT_CONC) # concourse_kiosk_w
    _add_aabb!(st, -14.85, -12.75, 0.0, 1.1, 8.88, 10.32, MAT_WOOD) # luggage_stack_1
    _add_aabb!(st, -5.65, -3.35, 0.0, 1.12, 6.72, 8.08, MAT_WOOD) # luggage_stack_2
    _add_aabb!(st, -5.3, -3.1, 0.0, 1.12, -8.48, -7.12, MAT_WOOD) # luggage_stack_3
    _add_aabb!(st, -15.25, -13.15, 0.0, 1.16, -7.55, -6.05, MAT_WOOD) # luggage_stack_4
    _add_aabb!(st, -3.0, -2.0, 0.0, 0.32, -2.0, 2.0, MAT_PROP) # gate_boarding_ramp_s0
    _add_aabb!(st, -2.0, -1.0, 0.28, 0.64, -2.0, 2.0, MAT_PROP) # gate_boarding_ramp_s1
    _add_aabb!(st, -1.0, 0.0, 0.6, 0.96, -2.0, 2.0, MAT_PROP) # gate_boarding_ramp_s2
    _add_aabb!(st, 0.0, 1.0, 0.92, 1.28, -2.0, 2.0, MAT_PROP) # gate_boarding_ramp_s3
    _add_aabb!(st, 1.0, 2.0, 1.24, 1.6, -2.0, 2.0, MAT_PROP) # gate_boarding_ramp_s4
    _add_aabb!(st, 2.0, 10.6, 1.4, 1.6, -2.4, 2.4, MAT_STEEL) # jetbridge_floor
    _add_aabb!(st, 2.2, 10.4, 1.6, 2.75, -2.45, -2.18, MAT_STEEL) # jetbridge_wall_n
    _add_aabb!(st, 2.2, 10.4, 1.6, 2.75, 2.18, 2.45, MAT_STEEL) # jetbridge_wall_s
    _add_aabb!(st, 2.0, 10.6, 4.05, 4.32, -2.5, 2.5, MAT_STEEL) # jetbridge_roof
    _add_aabb!(st, 5.8, 6.6, 0.0, 1.4, -0.45, 0.45, MAT_STEEL) # jetbridge_stanchion
    _add_aabb!(st, 10.8, 16.4, 1.4, 1.6, -8.2, 7.8, MAT_STEEL) # plane_cabin_floor
    _add_aabb!(st, 10.6, 11.1, 1.6, 4.15, -7.8, -2.1, MAT_PROP) # plane_wall_w_north
    _add_aabb!(st, 10.6, 11.1, 1.6, 4.15, 2.1, 7.4, MAT_PROP) # plane_wall_w_south
    _add_aabb!(st, 16.1, 16.6, 1.6, 4.15, -7.8, 7.4, MAT_PROP) # plane_wall_east
    _add_aabb!(st, 10.7, 16.5, 4.15, 4.55, -7.8, 7.6, MAT_PROP) # plane_cabin_roof
    _add_aabb!(st, 11.2, 12.6, 1.6, 2.62, -6.2, -3.4, MAT_WOOD) # plane_seats_nw
    _add_aabb!(st, 14.6, 16.0, 1.6, 2.62, -6.2, -3.4, MAT_WOOD) # plane_seats_ne
    _add_aabb!(st, 11.2, 12.6, 1.6, 2.62, 3.2, 6.0, MAT_WOOD) # plane_seats_sw
    _add_aabb!(st, 14.6, 16.0, 1.6, 2.62, 3.2, 6.0, MAT_WOOD) # plane_seats_se
    _add_aabb!(st, 11.4, 15.8, 1.6, 2.68, -9.8, -7.8, MAT_PROP) # plane_cockpit_sill
    _add_aabb!(st, 11.6, 14.2, 0.0, 0.32, 11.4, 12.4, MAT_PROP) # plane_rear_airstairs_s0
    _add_aabb!(st, 11.6, 14.2, 0.28, 0.64, 10.4, 11.4, MAT_PROP) # plane_rear_airstairs_s1
    _add_aabb!(st, 11.6, 14.2, 0.6, 0.96, 9.4, 10.4, MAT_PROP) # plane_rear_airstairs_s2
    _add_aabb!(st, 11.6, 14.2, 0.92, 1.28, 8.4, 9.4, MAT_PROP) # plane_rear_airstairs_s3
    _add_aabb!(st, 11.6, 14.2, 1.24, 1.6, 7.4, 8.4, MAT_PROP) # plane_rear_airstairs_s4
    _add_aabb!(st, 5.4, 7.6, 0.0, 1.35, 12.6, 15.2, MAT_PROP) # tarmac_baggage_tractor
    _add_aabb!(st, 5.5, 7.5, 0.0, 1.15, 16.0, 18.4, MAT_PROP) # tarmac_luggage_cart
    _add_aabb!(st, 5.6, 8.2, 0.0, 1.48, -10.8, -8.4, MAT_STEEL) # tarmac_cargo_uld_n
    _add_aabb!(st, 13.8, 16.8, 0.0, 1.24, -16.8, -14.6, MAT_WOOD) # tarmac_cargo_pallet_ne
    _add_aabb!(st, 5.8, 8.2, 0.0, 1.1, 5.4, 7.2, MAT_WOOD) # tarmac_crate_se
    _add_aabb!(st, 16.46, 17.14, 0.0, 0.94, 14.86, 15.54, MAT_PROP) # tarmac_barrel_0
    _add_aabb!(st, 17.26, 17.94, 0.0, 0.94, 14.46, 15.14, MAT_PROP) # tarmac_barrel_1
    _add_aabb!(st, 8.26, 8.94, 0.0, 0.94, -15.94, -15.26, MAT_PROP) # tarmac_barrel_2
    _add_aabb!(st, -20.4, 2.4, 6.45, 6.95, -20.4, 20.4, MAT_CONC) # concourse_terminal_roof
    _set_flag!(st, Int32(1), -13.5, 0.0, 11.5) # Flag A
    _set_flag!(st, Int32(2), -3.5, 0.0, 0.0) # Flag B
    _set_flag!(st, Int32(3), 13.6, 1.6, 0.0) # Flag C
    return nothing
end

# =============================================================================
# MAP 2: BONEYARD (TWIN HOLLOW HANGARS + CATWALKS + HOLLOW FUSELAGE + SCRAPYARD)
# =============================================================================
function _build_boneyard_map!(st::SnapSimState)::Nothing
    st.brush_count = Int32(0)
    _add_aabb!(st, -20.4, 20.4, -0.5, 0.0, -20.4, 20.4, MAT_SAND) # boneyard_floor
    _add_aabb!(st, -20.4, 20.4, 0.0, 4.4, -20.4, -19.8, MAT_CONC) # perim_north
    _add_aabb!(st, -20.4, 20.4, 0.0, 4.4, 19.8, 20.4, MAT_CONC) # perim_south
    _add_aabb!(st, -20.4, -19.8, 0.0, 4.4, -20.4, 20.4, MAT_CONC) # perim_west
    _add_aabb!(st, 19.8, 20.4, 0.0, 4.4, -20.4, 20.4, MAT_CONC) # perim_east
    _add_aabb!(st, -19.5, -19.15, 0.0, 6.4, -9.0, 9.0, MAT_BLUE_CORR) # wh_west_wall
    _add_aabb!(st, -10.85, -10.5, 0.0, 6.4, -9.0, -4.5, MAT_BLUE_CORR) # wh_east_n_pier
    _add_aabb!(st, -10.85, -10.5, 0.0, 6.4, 4.5, 9.0, MAT_BLUE_CORR) # wh_east_s_pier
    _add_aabb!(st, -10.85, -10.5, 4.8, 6.4, -4.5, 4.5, MAT_BLUE_CORR) # wh_east_header
    _add_aabb!(st, -19.5, -16.2, 0.0, 6.4, -9.0, -8.65, MAT_BLUE_CORR) # wh_north_w_pier
    _add_aabb!(st, -13.4, -10.5, 0.0, 6.4, -9.0, -8.65, MAT_BLUE_CORR) # wh_north_e_pier
    _add_aabb!(st, -16.2, -13.4, 2.8, 6.4, -9.0, -8.65, MAT_BLUE_CORR) # wh_north_header
    _add_aabb!(st, -19.5, -16.2, 0.0, 6.4, 8.65, 9.0, MAT_BLUE_CORR) # wh_south_w_pier
    _add_aabb!(st, -13.4, -10.5, 0.0, 6.4, 8.65, 9.0, MAT_BLUE_CORR) # wh_south_e_pier
    _add_aabb!(st, -16.2, -13.4, 2.8, 6.4, 8.65, 9.0, MAT_BLUE_CORR) # wh_south_header
    _add_aabb!(st, -19.15, -10.85, 2.98, 3.2, -8.65, -3.5, MAT_STEEL) # wh_catwalk_deck
    _add_aabb!(st, -16.8, -10.85, 3.2, 4.25, -3.75, -3.5, MAT_STEEL) # wh_catwalk_rail_s
    _add_aabb!(st, -11.05, -10.85, 3.2, 4.25, -8.65, -4.5, MAT_STEEL) # wh_office_window_sill
    _add_aabb!(st, -19.1, -17.0, 0.0, 0.32, 3.7, 4.5, MAT_PROP) # wh_stairs_s0
    _add_aabb!(st, -19.1, -17.0, 0.28, 0.64, 2.9, 3.7, MAT_PROP) # wh_stairs_s1
    _add_aabb!(st, -19.1, -17.0, 0.6, 0.96, 2.1, 2.9, MAT_PROP) # wh_stairs_s2
    _add_aabb!(st, -19.1, -17.0, 0.92, 1.28, 1.3, 2.1, MAT_PROP) # wh_stairs_s3
    _add_aabb!(st, -19.1, -17.0, 1.24, 1.6, 0.5, 1.3, MAT_PROP) # wh_stairs_s4
    _add_aabb!(st, -19.1, -17.0, 1.56, 1.92, -0.3, 0.5, MAT_PROP) # wh_stairs_s5
    _add_aabb!(st, -19.1, -17.0, 1.88, 2.24, -1.1, -0.3, MAT_PROP) # wh_stairs_s6
    _add_aabb!(st, -19.1, -17.0, 2.2, 2.56, -1.9, -1.1, MAT_PROP) # wh_stairs_s7
    _add_aabb!(st, -19.1, -17.0, 2.52, 2.88, -2.7, -1.9, MAT_PROP) # wh_stairs_s8
    _add_aabb!(st, -19.1, -17.0, 2.84, 3.2, -3.5, -2.7, MAT_PROP) # wh_stairs_s9
    _add_aabb!(st, -14.8, -12.6, 0.0, 1.24, 3.6, 5.8, MAT_WOOD) # wh_crate_s
    _add_aabb!(st, 19.15, 19.5, 0.0, 6.4, -9.0, 9.0, MAT_CORR) # eh_east_wall
    _add_aabb!(st, 10.5, 10.85, 0.0, 6.4, -9.0, -4.5, MAT_CORR) # eh_west_n_pier
    _add_aabb!(st, 10.5, 10.85, 0.0, 6.4, 4.5, 9.0, MAT_CORR) # eh_west_s_pier
    _add_aabb!(st, 10.5, 10.85, 4.8, 6.4, -4.5, 4.5, MAT_CORR) # eh_west_header
    _add_aabb!(st, 10.5, 13.4, 0.0, 6.4, -9.0, -8.65, MAT_CORR) # eh_north_w_pier
    _add_aabb!(st, 16.2, 19.5, 0.0, 6.4, -9.0, -8.65, MAT_CORR) # eh_north_e_pier
    _add_aabb!(st, 13.4, 16.2, 2.8, 6.4, -9.0, -8.65, MAT_CORR) # eh_north_header
    _add_aabb!(st, 10.5, 13.4, 0.0, 6.4, 8.65, 9.0, MAT_CORR) # eh_south_w_pier
    _add_aabb!(st, 16.2, 19.5, 0.0, 6.4, 8.65, 9.0, MAT_CORR) # eh_south_e_pier
    _add_aabb!(st, 13.4, 16.2, 2.8, 6.4, 8.65, 9.0, MAT_CORR) # eh_south_header
    _add_aabb!(st, 10.85, 19.15, 2.98, 3.2, 3.5, 8.65, MAT_STEEL) # eh_catwalk_deck
    _add_aabb!(st, 10.85, 16.8, 3.2, 4.25, 3.5, 3.75, MAT_STEEL) # eh_catwalk_rail_n
    _add_aabb!(st, 17.0, 19.1, 0.0, 0.32, -4.5, -3.7, MAT_PROP) # eh_stairs_s0
    _add_aabb!(st, 17.0, 19.1, 0.28, 0.64, -3.7, -2.9, MAT_PROP) # eh_stairs_s1
    _add_aabb!(st, 17.0, 19.1, 0.6, 0.96, -2.9, -2.1, MAT_PROP) # eh_stairs_s2
    _add_aabb!(st, 17.0, 19.1, 0.92, 1.28, -2.1, -1.3, MAT_PROP) # eh_stairs_s3
    _add_aabb!(st, 17.0, 19.1, 1.24, 1.6, -1.3, -0.5, MAT_PROP) # eh_stairs_s4
    _add_aabb!(st, 17.0, 19.1, 1.56, 1.92, -0.5, 0.3, MAT_PROP) # eh_stairs_s5
    _add_aabb!(st, 17.0, 19.1, 1.88, 2.24, 0.3, 1.1, MAT_PROP) # eh_stairs_s6
    _add_aabb!(st, 17.0, 19.1, 2.2, 2.56, 1.1, 1.9, MAT_PROP) # eh_stairs_s7
    _add_aabb!(st, 17.0, 19.1, 2.52, 2.88, 1.9, 2.7, MAT_PROP) # eh_stairs_s8
    _add_aabb!(st, 17.0, 19.1, 2.84, 3.2, 2.7, 3.5, MAT_PROP) # eh_stairs_s9
    _add_aabb!(st, 12.2, 14.8, 0.0, 1.32, -6.2, -3.4, MAT_WOOD) # eh_crate_stack_n
    _add_aabb!(st, 12.4, 14.4, 1.32, 2.38, -5.8, -3.8, MAT_WOOD) # eh_crate_top_n
    _add_aabb!(st, -5.2, -1.8, 0.0, 2.55, -2.05, -1.55, MAT_PROP) # fus_n_w
    _add_aabb!(st, 1.8, 5.2, 0.0, 2.55, -2.05, -1.55, MAT_PROP) # fus_n_e
    _add_aabb!(st, -1.8, 1.8, 0.0, 1.08, -2.05, -1.55, MAT_PROP) # fus_n_win_sill
    _add_aabb!(st, -5.2, -1.8, 0.0, 2.55, 1.55, 2.05, MAT_PROP) # fus_s_w
    _add_aabb!(st, 1.8, 5.2, 0.0, 2.55, 1.55, 2.05, MAT_PROP) # fus_s_e
    _add_aabb!(st, -1.8, 1.8, 0.0, 1.08, 1.55, 2.05, MAT_PROP) # fus_s_win_sill
    _add_aabb!(st, -5.2, 5.2, 2.55, 3.05, -1.95, 1.95, MAT_PROP) # fus_roof
    _add_aabb!(st, -4.6, 4.2, 0.0, 3.1, -14.8, -11.5, MAT_PROP) # broken_tail_fuselage
    _add_aabb!(st, -7.45, -4.95, 0.0, 1.85, 9.35, 11.85, MAT_PROP) # jet_nacelle_0
    _add_aabb!(st, 5.15, 7.65, 0.0, 1.85, 9.95, 12.45, MAT_PROP) # jet_nacelle_1
    _add_aabb!(st, 5.75, 8.25, 0.0, 1.85, -8.45, -5.95, MAT_PROP) # jet_nacelle_2
    _add_aabb!(st, -10.0, -5.6, 0.0, 1.38, -14.8, -12.8, MAT_PROP) # bent_wing_nw
    _add_aabb!(st, -0.8, 4.0, 0.0, 1.38, 14.2, 16.2, MAT_PROP) # bent_wing_south
    _add_aabb!(st, -3.35, -0.85, 0.0, 1.35, 9.92, 11.68, MAT_PROP) # yellow_forklift
    _add_aabb!(st, -8.2, -5.8, 0.0, 1.22, -6.8, -4.6, MAT_WOOD) # yard_crate_nw
    _add_aabb!(st, 5.6, 8.2, 0.0, 1.22, 4.8, 6.8, MAT_WOOD) # yard_crate_se
    _add_aabb!(st, 12.2, 16.2, 0.0, 1.24, 14.2, 16.0, MAT_WOOD) # yard_crate_far_se
    _add_aabb!(st, -16.2, -12.4, 0.0, 1.24, -16.4, -14.6, MAT_WOOD) # yard_crate_far_nw
    _add_aabb!(st, -7.74, -7.06, 0.0, 0.94, 3.86, 4.54, MAT_PROP) # yard_drum_0
    _add_aabb!(st, -7.04, -6.36, 0.0, 0.94, 4.36, 5.04, MAT_PROP) # yard_drum_1
    _add_aabb!(st, 6.86, 7.54, 0.0, 0.94, -14.54, -13.86, MAT_PROP) # yard_drum_2
    _add_aabb!(st, 7.66, 8.34, 0.0, 0.94, -14.14, -13.46, MAT_PROP) # yard_drum_3
    _add_aabb!(st, -19.5, -10.5, 6.35, 6.6, -9.0, 9.0, MAT_PROP) # wh_roof_shelter
    _add_aabb!(st, 10.5, 19.5, 6.35, 6.6, -9.0, 9.0, MAT_PROP) # eh_roof_shelter
    _set_flag!(st, Int32(1), -14.8, 0.0, 0.0) # Flag A
    _set_flag!(st, Int32(2), 0.0, 0.0, 0.0) # Flag B
    _set_flag!(st, Int32(3), 14.8, 0.0, 0.0) # Flag C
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

function _clear_waypoints!(st::SnapSimState)::Nothing
    i = Int32(1)
    while i <= SNAP_NUM_WPS
        @inbounds st.wp_deg[i] = Int32(0)
        @inbounds st.wp_ladder[i] = Int32(0)
        i += Int32(1)
    end
    j = Int32(1)
    tot = SNAP_NUM_WPS * SNAP_WP_MAX_DEG
    while j <= tot
        @inbounds st.wp_adj[j] = Int32(0)
        j += Int32(1)
    end
    return nothing
end

function _build_waypoints!(st::SnapSimState)::Nothing
    _clear_waypoints!(st)
    wx = st.wp_x; wy = st.wp_y; wz = st.wp_z
    wl = st.wp_ladder

    @inbounds begin
        # Ground Ring & Mid Lanes (1..16)
        wx[1]  = -15.0; wy[1]  = 0.42; wz[1]  =  -7.75  # NW Oil Derrick pipe foot
        wx[2]  = -14.2; wy[2]  = 0.0;  wz[2]  =   4.4   # Inside Hollow South Blue Container
        wx[3]  = -16.5; wy[3]  = 0.0;  wz[3]  =  17.5   # SW Loading Dock
        wx[4]  =  -8.5; wy[4]  = 0.0;  wz[4]  =  15.5   # South-West lane
        wx[5]  =   0.2; wy[5]  = 0.0;  wz[5]  =  16.8   # South behind Control Room
        wx[6]  =   8.2; wy[6]  = 0.0;  wz[6]  =  17.4   # SE Fuel Depot South
        wx[7]  =  17.6; wy[7]  = 0.0;  wz[7]  =   7.8   # East lane South
        wx[8]  =  17.4; wy[8]  = 0.0;  wz[8]  =  -3.5   # East lane North
        wx[9]  =  16.8; wy[9]  = 0.0;  wz[9]  = -17.2   # NE Front Gate
        wx[10] =   6.5; wy[10] = 0.0;  wz[10] = -16.8   # North Pipeline East ground
        wx[11] =  -6.5; wy[11] = 0.0;  wz[11] = -16.8   # North Pipeline West ground
        wx[12] =  -9.4; wy[12] = 0.0;  wz[12] =  -2.2   # West Mid Yard
        wx[13] =   9.2; wy[13] = 0.0;  wz[13] =  -2.2   # East Mid Yard
        wx[14] =   7.8; wy[14] = 0.0;  wz[14] =   6.2   # Maintenance
        wx[15] =  -9.2; wy[15] = 0.0;  wz[15] =   6.8   # Generators West
        wx[16] =   0.0; wy[16] = 0.0;  wz[16] =  -6.8   # North of Tower ground

        # Ladder Bases, Multi-Tier Tower Decks, Elevated Pipes, Containers & Hollow Rooms (17..30)
        wx[17] =   0.0; wy[17] = 0.0;  wz[17] =   4.3   # South Main Tower Ladder Base
        wl[17] = Int32(1)
        wx[18] =   4.3; wy[18] = 0.0;  wz[18] =   1.6   # East Side Ladder Base
        wl[18] = Int32(2)
        wx[19] =   0.0; wy[19] = 2.55; wz[19] =   2.2   # Mid Tower Deck South (Ladder 1)
        wl[19] = Int32(1)
        wx[20] =   2.2; wy[20] = 2.55; wz[20] =   1.6   # Mid Tower Deck East (Ladder 2)
        wl[20] = Int32(2)
        wx[21] =  -2.3; wy[21] = 2.55; wz[21] =   0.0   # Mid Tower Deck West (West Pipe top)
        wx[22] =   0.0; wy[22] = 2.55; wz[22] =  -2.3   # Mid Tower Deck North (North Pipeline bridge)
        wx[23] =   0.0; wy[23] = 5.35; wz[23] =   1.9   # Top Tower Sniper Nest South (Ladder 1)
        wl[23] = Int32(1)
        wx[24] =   1.5; wy[24] = 5.35; wz[24] =   0.6   # Top Tower Sniper Nest East
        wx[25] =   0.0; wy[25] = 2.55; wz[25] = -12.8   # North Elevated Pipeline Center
        wx[26] =  -8.5; wy[26] = 2.55; wz[26] = -12.8   # North Elevated Pipeline West
        wx[27] = -14.8; wy[27] = 2.45; wz[27] = -14.8   # NW Oil Derrick Elevated Deck
        wx[28] =  -8.55; wy[28] = 0.42; wz[28] =  0.0   # West Exhaust Pipe Ramp Foot
        wx[29] =   0.2; wy[29] = 0.0;  wz[29] =  11.4   # Inside Hollow Control Room
        wx[30] =  13.0; wy[30] = 0.0;  wz[30] =  -7.8   # Inside Hollow Comms Shack
    end

    # Ground perimeter & lane links
    _wp_link!(st, Int32(1),  Int32(12))
    _wp_link!(st, Int32(1),  Int32(27))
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
    _wp_link!(st, Int32(9),  Int32(30))
    _wp_link!(st, Int32(10), Int32(11))
    _wp_link!(st, Int32(10), Int32(16))
    _wp_link!(st, Int32(11), Int32(16))
    _wp_link!(st, Int32(11), Int32(1))
    _wp_link!(st, Int32(12), Int32(16))
    _wp_link!(st, Int32(12), Int32(28))
    _wp_link!(st, Int32(13), Int32(18))
    _wp_link!(st, Int32(13), Int32(30))
    _wp_link!(st, Int32(14), Int32(18))
    _wp_link!(st, Int32(14), Int32(29))
    _wp_link!(st, Int32(15), Int32(17))
    _wp_link!(st, Int32(17), Int32(29))
    _wp_link!(st, Int32(17), Int32(18))

    # Vertical Tower Ladders & Multi-Tier High Ground Links
    _wp_link!(st, Int32(17), Int32(19))
    _wp_link!(st, Int32(19), Int32(23))
    _wp_link!(st, Int32(18), Int32(20))
    _wp_link!(st, Int32(19), Int32(20))
    _wp_link!(st, Int32(19), Int32(21))
    _wp_link!(st, Int32(20), Int32(22))
    _wp_link!(st, Int32(21), Int32(28))
    _wp_link!(st, Int32(21), Int32(22))
    _wp_link!(st, Int32(23), Int32(24))
    _wp_link!(st, Int32(22), Int32(25))
    _wp_link!(st, Int32(25), Int32(26))
    _wp_link!(st, Int32(26), Int32(27))
    return nothing
end

function _build_concourse_waypoints!(st::SnapSimState)::Nothing
    _clear_waypoints!(st)
    @inbounds begin st.wp_x[1] = -9.8; st.wp_y[1] = 0.0; st.wp_z[1] = 16.8; end
    @inbounds begin st.wp_x[2] = -4.5; st.wp_y[2] = 0.0; st.wp_z[2] = 16.8; end
    @inbounds begin st.wp_x[3] = -6.8; st.wp_y[3] = 0.0; st.wp_z[3] = 10.5; end
    @inbounds begin st.wp_x[4] = -11.8; st.wp_y[4] = 0.0; st.wp_z[4] = 6.8; end
    @inbounds begin st.wp_x[5] = -11.8; st.wp_y[5] = 0.0; st.wp_z[5] = 0.0; end
    @inbounds begin st.wp_x[6] = -11.8; st.wp_y[6] = 0.0; st.wp_z[6] = -13.5; end
    @inbounds begin st.wp_x[7] = -17.5; st.wp_y[7] = 0.0; st.wp_z[7] = -2.4; end
    @inbounds begin st.wp_x[8] = -17.5; st.wp_y[8] = 3.2; st.wp_z[8] = -13.0; end
    @inbounds begin st.wp_x[9] = -9.0; st.wp_y[9] = 3.2; st.wp_z[9] = -13.5; end
    @inbounds begin st.wp_x[10] = -0.9; st.wp_y[10] = 3.2; st.wp_z[10] = -13.0; end
    @inbounds begin st.wp_x[11] = -0.9; st.wp_y[11] = 0.0; st.wp_z[11] = -2.75; end
    @inbounds begin st.wp_x[12] = -5.8; st.wp_y[12] = 0.0; st.wp_z[12] = -3.4; end
    @inbounds begin st.wp_x[13] = -6.2; st.wp_y[13] = 0.0; st.wp_z[13] = 3.6; end
    @inbounds begin st.wp_x[14] = -3.8; st.wp_y[14] = 0.0; st.wp_z[14] = 0.0; end
    @inbounds begin st.wp_x[15] = 6.2; st.wp_y[15] = 1.6; st.wp_z[15] = 0.0; end
    @inbounds begin st.wp_x[16] = 13.6; st.wp_y[16] = 1.6; st.wp_z[16] = 0.0; end
    @inbounds begin st.wp_x[17] = 13.6; st.wp_y[17] = 1.6; st.wp_z[17] = -5.5; end
    @inbounds begin st.wp_x[18] = 13.6; st.wp_y[18] = 1.6; st.wp_z[18] = 6.2; end
    @inbounds begin st.wp_x[19] = 11.4; st.wp_y[19] = 0.0; st.wp_z[19] = 13.8; end
    @inbounds begin st.wp_x[20] = 3.5; st.wp_y[20] = 0.0; st.wp_z[20] = 11.4; end
    @inbounds begin st.wp_x[21] = 4.2; st.wp_y[21] = 0.0; st.wp_z[21] = -13.2; end
    @inbounds begin st.wp_x[22] = 11.2; st.wp_y[22] = 0.0; st.wp_z[22] = -13.5; end
    @inbounds begin st.wp_x[23] = 17.8; st.wp_y[23] = 0.0; st.wp_z[23] = -8.0; end
    @inbounds begin st.wp_x[24] = 17.8; st.wp_y[24] = 0.0; st.wp_z[24] = 8.0; end
    @inbounds begin st.wp_x[25] = -17.2; st.wp_y[25] = 0.0; st.wp_z[25] = 17.2; end
    @inbounds begin st.wp_x[26] = -13.5; st.wp_y[26] = 0.0; st.wp_z[26] = 11.5; end
    @inbounds begin st.wp_x[27] = -12.5; st.wp_y[27] = 3.2; st.wp_z[27] = -14.2; end
    @inbounds begin st.wp_x[28] = -4.5; st.wp_y[28] = 3.2; st.wp_z[28] = -14.2; end
    @inbounds begin st.wp_x[29] = 17.5; st.wp_y[29] = 0.0; st.wp_z[29] = -17.0; end
    @inbounds begin st.wp_x[30] = 12.9; st.wp_y[30] = 0.0; st.wp_z[30] = 13.2; end
    _wp_link!(st, Int32(1), Int32(2))
    _wp_link!(st, Int32(1), Int32(4))
    _wp_link!(st, Int32(2), Int32(3))
    _wp_link!(st, Int32(2), Int32(20))
    _wp_link!(st, Int32(3), Int32(13))
    _wp_link!(st, Int32(3), Int32(20))
    _wp_link!(st, Int32(4), Int32(5))
    _wp_link!(st, Int32(4), Int32(13))
    _wp_link!(st, Int32(5), Int32(6))
    _wp_link!(st, Int32(5), Int32(7))
    _wp_link!(st, Int32(6), Int32(21))
    _wp_link!(st, Int32(7), Int32(8))
    _wp_link!(st, Int32(8), Int32(9))
    _wp_link!(st, Int32(9), Int32(10))
    _wp_link!(st, Int32(10), Int32(11))
    _wp_link!(st, Int32(11), Int32(12))
    _wp_link!(st, Int32(11), Int32(14))
    _wp_link!(st, Int32(12), Int32(14))
    _wp_link!(st, Int32(13), Int32(14))
    _wp_link!(st, Int32(14), Int32(15))
    _wp_link!(st, Int32(15), Int32(16))
    _wp_link!(st, Int32(16), Int32(17))
    _wp_link!(st, Int32(16), Int32(18))
    _wp_link!(st, Int32(19), Int32(20))
    _wp_link!(st, Int32(19), Int32(24))
    _wp_link!(st, Int32(21), Int32(22))
    _wp_link!(st, Int32(22), Int32(23))
    _wp_link!(st, Int32(23), Int32(24))
    _wp_link!(st, Int32(25), Int32(1))
    _wp_link!(st, Int32(25), Int32(26))
    _wp_link!(st, Int32(26), Int32(1))
    _wp_link!(st, Int32(26), Int32(4))
    _wp_link!(st, Int32(27), Int32(8))
    _wp_link!(st, Int32(27), Int32(9))
    _wp_link!(st, Int32(28), Int32(9))
    _wp_link!(st, Int32(28), Int32(10))
    _wp_link!(st, Int32(29), Int32(22))
    _wp_link!(st, Int32(29), Int32(23))
    _wp_link!(st, Int32(30), Int32(18))
    _wp_link!(st, Int32(30), Int32(19))
    _wp_link!(st, Int32(30), Int32(24))
    _compute_nav_paths!(st)
    return nothing
end

function _build_boneyard_waypoints!(st::SnapSimState)::Nothing
    _clear_waypoints!(st)
    @inbounds begin st.wp_x[1] = -14.8; st.wp_y[1] = 0.0; st.wp_z[1] = 0.0; end
    @inbounds begin st.wp_x[2] = -14.8; st.wp_y[2] = 0.0; st.wp_z[2] = -11.2; end
    @inbounds begin st.wp_x[3] = -14.8; st.wp_y[3] = 0.0; st.wp_z[3] = 11.2; end
    @inbounds begin st.wp_x[4] = -18.0; st.wp_y[4] = 0.0; st.wp_z[4] = 5.2; end
    @inbounds begin st.wp_x[5] = -14.2; st.wp_y[5] = 3.2; st.wp_z[5] = -6.0; end
    @inbounds begin st.wp_x[6] = -7.8; st.wp_y[6] = 0.0; st.wp_z[6] = 0.0; end
    @inbounds begin st.wp_x[7] = 0.0; st.wp_y[7] = 0.0; st.wp_z[7] = 0.0; end
    @inbounds begin st.wp_x[8] = 7.8; st.wp_y[8] = 0.0; st.wp_z[8] = 0.0; end
    @inbounds begin st.wp_x[9] = 14.8; st.wp_y[9] = 0.0; st.wp_z[9] = 0.0; end
    @inbounds begin st.wp_x[10] = 14.8; st.wp_y[10] = 0.0; st.wp_z[10] = -11.2; end
    @inbounds begin st.wp_x[11] = 14.8; st.wp_y[11] = 0.0; st.wp_z[11] = 11.2; end
    @inbounds begin st.wp_x[12] = 18.0; st.wp_y[12] = 0.0; st.wp_z[12] = -5.2; end
    @inbounds begin st.wp_x[13] = 14.2; st.wp_y[13] = 3.2; st.wp_z[13] = 6.0; end
    @inbounds begin st.wp_x[14] = -9.2; st.wp_y[14] = 0.0; st.wp_z[14] = -9.5; end
    @inbounds begin st.wp_x[15] = 0.0; st.wp_y[15] = 0.0; st.wp_z[15] = -8.5; end
    @inbounds begin st.wp_x[16] = 9.2; st.wp_y[16] = 0.0; st.wp_z[16] = -9.5; end
    @inbounds begin st.wp_x[17] = -9.2; st.wp_y[17] = 0.0; st.wp_z[17] = 9.5; end
    @inbounds begin st.wp_x[18] = 0.0; st.wp_y[18] = 0.0; st.wp_z[18] = 7.5; end
    @inbounds begin st.wp_x[19] = 9.2; st.wp_y[19] = 0.0; st.wp_z[19] = 9.5; end
    @inbounds begin st.wp_x[20] = -10.2; st.wp_y[20] = 0.0; st.wp_z[20] = -17.2; end
    @inbounds begin st.wp_x[21] = 0.0; st.wp_y[21] = 0.0; st.wp_z[21] = -17.5; end
    @inbounds begin st.wp_x[22] = 15.5; st.wp_y[22] = 0.0; st.wp_z[22] = -17.5; end
    @inbounds begin st.wp_x[23] = -10.0; st.wp_y[23] = 0.0; st.wp_z[23] = 17.2; end
    @inbounds begin st.wp_x[24] = 9.8; st.wp_y[24] = 0.0; st.wp_z[24] = 17.2; end
    @inbounds begin st.wp_x[25] = -17.2; st.wp_y[25] = 0.0; st.wp_z[25] = 16.8; end
    @inbounds begin st.wp_x[26] = 17.2; st.wp_y[26] = 0.0; st.wp_z[26] = 16.8; end
    @inbounds begin st.wp_x[27] = 17.4; st.wp_y[27] = 0.0; st.wp_z[27] = -16.8; end
    @inbounds begin st.wp_x[28] = -17.4; st.wp_y[28] = 0.0; st.wp_z[28] = -16.8; end
    @inbounds begin st.wp_x[29] = -17.8; st.wp_y[29] = 3.2; st.wp_z[29] = -6.0; end
    @inbounds begin st.wp_x[30] = 17.8; st.wp_y[30] = 3.2; st.wp_z[30] = 6.0; end
    _wp_link!(st, Int32(1), Int32(2))
    _wp_link!(st, Int32(1), Int32(3))
    _wp_link!(st, Int32(1), Int32(4))
    _wp_link!(st, Int32(1), Int32(6))
    _wp_link!(st, Int32(2), Int32(14))
    _wp_link!(st, Int32(2), Int32(20))
    _wp_link!(st, Int32(3), Int32(17))
    _wp_link!(st, Int32(3), Int32(23))
    _wp_link!(st, Int32(6), Int32(7))
    _wp_link!(st, Int32(6), Int32(14))
    _wp_link!(st, Int32(6), Int32(17))
    _wp_link!(st, Int32(7), Int32(8))
    _wp_link!(st, Int32(8), Int32(9))
    _wp_link!(st, Int32(8), Int32(16))
    _wp_link!(st, Int32(8), Int32(19))
    _wp_link!(st, Int32(9), Int32(10))
    _wp_link!(st, Int32(9), Int32(11))
    _wp_link!(st, Int32(9), Int32(12))
    _wp_link!(st, Int32(10), Int32(16))
    _wp_link!(st, Int32(10), Int32(22))
    _wp_link!(st, Int32(11), Int32(19))
    _wp_link!(st, Int32(11), Int32(24))
    _wp_link!(st, Int32(14), Int32(15))
    _wp_link!(st, Int32(15), Int32(16))
    _wp_link!(st, Int32(17), Int32(18))
    _wp_link!(st, Int32(18), Int32(19))
    _wp_link!(st, Int32(20), Int32(21))
    _wp_link!(st, Int32(21), Int32(22))
    _wp_link!(st, Int32(23), Int32(24))
    _wp_link!(st, Int32(24), Int32(18))
    _wp_link!(st, Int32(25), Int32(3))
    _wp_link!(st, Int32(25), Int32(23))
    _wp_link!(st, Int32(26), Int32(11))
    _wp_link!(st, Int32(26), Int32(24))
    _wp_link!(st, Int32(27), Int32(10))
    _wp_link!(st, Int32(27), Int32(22))
    _wp_link!(st, Int32(28), Int32(2))
    _wp_link!(st, Int32(28), Int32(20))
    _wp_link!(st, Int32(29), Int32(4))
    _wp_link!(st, Int32(29), Int32(5))
    _wp_link!(st, Int32(30), Int32(12))
    _wp_link!(st, Int32(30), Int32(13))
    _compute_nav_paths!(st)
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
        st.ammo_mag[4] = weap_mag_cap(WEAP_DEAGLE)
        st.ammo_res[4] = weap_reserve_cap(WEAP_DEAGLE)
    end
    st.frag_ammo = Int32(1)
    st.stun_ammo = Int32(2)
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
        @inbounds if st.b_mat[i] == MAT_LADDER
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

# Ray-AABB returning both (t_enter, t_exit) for exact bullet wallbang thickness calculation
@inline function ray_aabb_enter_exit(
    ox::Float64, oy::Float64, oz::Float64,
    dx::Float64, dy::Float64, dz::Float64,
    cx::Float64, cy::Float64, cz::Float64,
    hx::Float64, hy::Float64, hz::Float64,
    max_t::Float64,
)::Tuple{Float64, Float64}
    tmin = 0.0
    tmax = 1.0e9

    minx = cx - hx; maxx = cx + hx
    if snap_abs(dx) < 1.0e-9
        if ox < minx || ox > maxx; return (-1.0, -1.0); end
    else
        inv = 1.0 / dx
        t1 = (minx - ox) * inv; t2 = (maxx - ox) * inv
        if t1 > t2; tmp = t1; t1 = t2; t2 = tmp; end
        if t1 > tmin; tmin = t1; end
        if t2 < tmax; tmax = t2; end
        if tmin > tmax; return (-1.0, -1.0); end
    end

    miny = cy - hy; maxy = cy + hy
    if snap_abs(dy) < 1.0e-9
        if oy < miny || oy > maxy; return (-1.0, -1.0); end
    else
        inv = 1.0 / dy
        t1 = (miny - oy) * inv; t2 = (maxy - oy) * inv
        if t1 > t2; tmp = t1; t1 = t2; t2 = tmp; end
        if t1 > tmin; tmin = t1; end
        if t2 < tmax; tmax = t2; end
        if tmin > tmax; return (-1.0, -1.0); end
    end

    minz = cz - hz; maxz = cz + hz
    if snap_abs(dz) < 1.0e-9
        if oz < minz || oz > maxz; return (-1.0, -1.0); end
    else
        inv = 1.0 / dz
        t1 = (minz - oz) * inv; t2 = (maxz - oz) * inv
        if t1 > t2; tmp = t1; t1 = t2; t2 = tmp; end
        if t1 > tmin; tmin = t1; end
        if t2 < tmax; tmax = t2; end
        if tmin > tmax; return (-1.0, -1.0); end
    end

    if tmin >= 0.0 && tmin <= max_t
        return (tmin, tmax)
    end
    return (-1.0, -1.0)
end

# Material bullet penetration raycast (wallbangs through MAT_WOOD / MAT_STEEL / MAT_CORR <= 0.45m thick)
# Returns (t_first_surface, t_after_pen, did_penetrate::Int32)
function world_raycast_pen(
    st::SnapSimState,
    ox::Float64, oy::Float64, oz::Float64,
    dx::Float64, dy::Float64, dz::Float64,
    max_t::Float64,
)::Tuple{Float64, Float64, Int32}
    best_t = max_t
    best_exit = max_t
    best_i = Int32(0)
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == MAT_LADDER
            i += Int32(1); continue
        end
        @inbounds te, tx = ray_aabb_enter_exit(
            ox, oy, oz, dx, dy, dz,
            st.b_cx[i], st.b_cy[i], st.b_cz[i],
            st.b_hx[i], st.b_hy[i], st.b_hz[i],
            best_t,
        )
        if te >= 0.0 && te < best_t
            best_t = te
            best_exit = tx
            best_i = i
        end
        i += Int32(1)
    end

    if best_i > Int32(0)
        @inbounds mat = st.b_mat[best_i]
        thick = best_exit - best_t
        if _is_penetrable_mat(mat) && thick >= 0.0 && thick <= 0.45
            t_start = best_exit + 0.02
            if t_start < max_t
                t_rem = world_raycast(
                    st,
                    ox + dx * t_start, oy + dy * t_start, oz + dz * t_start,
                    dx, dy, dz, max_t - t_start,
                )
                return (best_t, t_start + t_rem, Int32(1))
            end
        end
    end
    return (best_t, best_t, Int32(0))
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

# Zero-alloc Floyd-Warshall all-pairs shortest path precomputation + indoor airstrike shelter classification
function _compute_nav_paths!(st::SnapSimState)::Nothing
    nw = SNAP_NUM_WPS
    n_tot = nw * nw
    idx = Int32(1)
    while idx <= n_tot
        @inbounds begin
            st.nav_dist[idx] = 1.0e9
            st.nav_next[idx] = Int32(0)
        end
        idx += Int32(1)
    end

    i = Int32(1)
    while i <= nw
        @inbounds begin
            diag = (i - Int32(1)) * nw + i
            st.nav_dist[diag] = 0.0
            st.nav_next[diag] = i
            wx = st.wp_x[i]; wy = st.wp_y[i]; wz = st.wp_z[i]
        end
        t_sky = world_raycast(st, wx, wy + 1.55, wz, 0.0, 1.0, 0.0, 26.0)
        @inbounds st.wp_sheltered[i] = t_sky < 25.5 ? Int32(1) : Int32(0)

        @inbounds deg = st.wp_deg[i]
        base = (i - Int32(1)) * SNAP_WP_MAX_DEG
        e = Int32(1)
        while e <= deg
            @inbounds nb = st.wp_adj[base + e]
            if nb >= Int32(1) && nb <= nw
                @inbounds begin
                    dx = st.wp_x[nb] - wx
                    dy = st.wp_y[nb] - wy
                    dz = st.wp_z[nb] - wz
                    w = sqrt(dx * dx + dy * dy * 1.6 + dz * dz)
                    cell = (i - Int32(1)) * nw + nb
                    if w < st.nav_dist[cell]
                        st.nav_dist[cell] = w
                        st.nav_next[cell] = nb
                    end
                end
            end
            e += Int32(1)
        end
        i += Int32(1)
    end

    # Floyd-Warshall relaxation (30^3 = 27,000 iterations, < 0.05 ms)
    k = Int32(1)
    while k <= nw
        krow = (k - Int32(1)) * nw
        i = Int32(1)
        while i <= nw
            irow = (i - Int32(1)) * nw
            @inbounds dik = st.nav_dist[irow + k]
            if dik < 1.0e8
                @inbounds nik = st.nav_next[irow + k]
                j = Int32(1)
                while j <= nw
                    @inbounds dkj = st.nav_dist[krow + j]
                    cand = dik + dkj
                    @inbounds if cand < st.nav_dist[irow + j]
                        st.nav_dist[irow + j] = cand
                        st.nav_next[irow + j] = nik
                    end
                    j += Int32(1)
                end
            end
            i += Int32(1)
        end
        k += Int32(1)
    end
    return nothing
end

@inline function nav_next_hop(st::SnapSimState, from_wp::Int32, goal_wp::Int32)::Int32
    if from_wp < Int32(1) || from_wp > SNAP_NUM_WPS || goal_wp < Int32(1) || goal_wp > SNAP_NUM_WPS
        return goal_wp
    end
    @inbounds nh = st.nav_next[(from_wp - Int32(1)) * SNAP_NUM_WPS + goal_wp]
    return nh >= Int32(1) ? nh : goal_wp
end

function _nearest_wp(st::SnapSimState, x::Float64, y::Float64, z::Float64)::Int32
    best_w = Int32(1)
    best_d2 = 1.0e12
    w = Int32(1)
    while w <= SNAP_NUM_WPS
        @inbounds begin
            dx = st.wp_x[w] - x
            dy = st.wp_y[w] - y
            dz = st.wp_z[w] - z
        end
        d2 = dx * dx + dy * dy * 2.5 + dz * dz
        if d2 < best_d2
            best_d2 = d2
            best_w = w
        end
        w += Int32(1)
    end
    return best_w
end

function _nearest_sheltered_wp(st::SnapSimState, from_wp::Int32)::Int32
    best_w = Int32(0)
    best_d = 1.0e12
    row = (from_wp - Int32(1)) * SNAP_NUM_WPS
    w = Int32(1)
    while w <= SNAP_NUM_WPS
        @inbounds if st.wp_sheltered[w] == Int32(1)
            d = st.nav_dist[row + w]
            if d < best_d
                best_d = d
                best_w = w
            end
        end
        w += Int32(1)
    end
    return best_w
end

@inline function _bot_default_weapon(idx::Int32)::Int32
    rem = (idx - Int32(1)) % Int32(3)
    if rem == Int32(0)
        return WEAP_CARBINE
    elseif rem == Int32(1)
        return WEAP_SMG
    end
    return WEAP_SNIPER
end

@inline function _bot_weapon_mag(w::Int32)::Int32
    if w == WEAP_SNIPER
        return Int32(5)
    elseif w == WEAP_SMG
        return Int32(32)
    end
    return Int32(30)
end

@inline function _push_killfeed!(st::SnapSimState, killer::Int32, victim::Int32, weap::Int32, head::Int32)::Nothing
    cnt = st.ev_kf_count
    if cnt < SNAP_KF_SLOTS
        slot = cnt + Int32(1)
        @inbounds begin
            st.ev_kf_killer[slot] = killer
            st.ev_kf_victim[slot] = victim
            st.ev_kf_weap[slot]   = weap
            st.ev_kf_head[slot]   = head
        end
        st.ev_kf_count = slot
    end
    return nothing
end

# Distance + Line-of-Sight safe spawn waypoint selection (used by BOTH player and bots!)
function _pick_safe_spawn_wp(st::SnapSimState, ignore_bot::Int32, check_player::Bool)::Int32
    best_wp = Int32(1)
    best_score = -1.0e12
    spawn_team = ignore_bot > Int32(0) ? (@inbounds st.bot_team[ignore_bot]) : st.player_team
    # Candidate spawn nodes: perimeter/lanes on Oil Yard, full 30-node tactical spread on Concourse/Boneyard
    cand_limit = st.map_id == MAP_OILYARD ? Int32(17) : SNAP_NUM_WPS
    cand_idx = Int32(1)
    while cand_idx <= cand_limit
        w = (st.map_id == MAP_OILYARD && cand_idx == Int32(17)) ? Int32(27) : cand_idx
        @inbounds begin
            wx = st.wp_x[w]; wy = st.wp_y[w]; wz = st.wp_z[w]
        end
        min_d2 = 1.0e9
        seen_by_enemy = false

        if check_player && st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0 && _is_hostile_teams(st.mode_id, spawn_team, st.player_team)
            dx = st.px - wx; dy = st.py - wy; dz = st.pz - wz
            d2 = dx * dx + dy * dy + dz * dz
            if d2 < min_d2; min_d2 = d2; end
            if d2 < 1024.0 && _has_los(st, wx, wy + 1.45, wz, st.px, st.py + st.eye_h, st.pz)
                seen_by_enemy = true
            end
        end

        k = Int32(1)
        while k <= st.active_bot_count
            if k != ignore_bot
                @inbounds if st.bot_alive[k] == Int32(1) && _is_hostile_teams(st.mode_id, spawn_team, st.bot_team[k])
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

        r = Int32(1)
        while r <= MAX_REMOTES
            @inbounds if st.rem_active[r] == Int32(1) && st.rem_hp[r] > 0.0 && (st.rem_flags[r] & Int32(16)) == Int32(0) && _is_hostile_teams(st.mode_id, spawn_team, st.rem_team[r])
                rx = st.rem_x[r]; ry = st.rem_y[r]; rz = st.rem_z[r]
                dx = rx - wx; dy = ry - wy; dz = rz - wz
                d2 = dx * dx + dy * dy + dz * dz
                if d2 < min_d2; min_d2 = d2; end
                if !seen_by_enemy && d2 < 1024.0 && _has_los(st, wx, wy + 1.45, wz, rx, ry + 1.45, rz)
                    seen_by_enemy = true
                end
            end
            r += Int32(1)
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
    bw = _bot_default_weapon(idx)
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
        st.bot_goal_wp[idx] = next_wp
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
        st.bot_weap[idx] = bw
        st.bot_ammo[idx] = _bot_weapon_mag(bw)
        st.bot_reload_t[idx] = 0.0
        st.bot_stun_t[idx] = 0.0
        st.bot_alert_t[idx] = 0.0
        st.bot_alert_x[idx] = 0.0
        st.bot_alert_z[idx] = 0.0
    end
    return nothing
end

function _recompute_active_bot_count!(st::SnapSimState)::Nothing
    base_bots = st.mode_id == MODE_1V1 ? Int32(1) : SNAP_NUM_BOTS
    rem_cnt = Int32(0)
    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds if st.rem_active[r] == Int32(1)
            rem_cnt += Int32(1)
        end
        r += Int32(1)
    end
    max_fill = base_bots - rem_cnt
    if max_fill < Int32(0); max_fill = Int32(0); end
    target = st.desired_bot_cap >= Int32(0) ? min(st.desired_bot_cap, max_fill) : max_fill
    if target < Int32(0); target = Int32(0); end
    if target > SNAP_NUM_BOTS; target = SNAP_NUM_BOTS; end
    st.active_bot_count = target
    b = target + Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds begin
            st.bot_alive[b] = Int32(0)
            st.bot_respawn[b] = 999.0
            st.bot_on_ladder[b] = Int32(0)
        end
        b += Int32(1)
    end
    return nothing
end

@inline function snap_find_remote_slot(st::SnapSimState, server_slot::Int32)::Int32
    if server_slot < Int32(1) || server_slot > Int32(8)
        return Int32(0)
    end
    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds if st.rem_active[r] == Int32(1) && st.rem_slot[r] == server_slot
            return r
        end
        r += Int32(1)
    end
    return Int32(0)
end

function snap_set_remote_player!(
    st::SnapSimState,
    slot::Int32,
    active::Int32,
    x::Float64,
    y::Float64,
    z::Float64,
    yaw::Float64,
    pitch::Float64,
    hp::Float64,
    team::Int32,
    weap::Int32,
    fire_flag::Int32,
    kills::Int32,
    deaths::Int32,
)::Nothing
    ensure_snap_buffers!(st)
    if slot < Int32(1) || slot > Int32(8)
        return nothing
    end

    # Compact 1..7 remote mapping supporting all 8 server human slots (1..8)
    idx = snap_find_remote_slot(st, slot)
    if active == Int32(0)
        if idx == Int32(0) && slot <= MAX_REMOTES
            @inbounds if st.rem_active[slot] == Int32(1) && (st.rem_slot[slot] == Int32(0) || st.rem_slot[slot] == slot)
                idx = slot
            end
        end
        if idx >= Int32(1) && idx <= MAX_REMOTES
            @inbounds begin
                st.rem_active[idx]   = Int32(0)
                st.rem_slot[idx]     = Int32(0)
                st.rem_interp_t[idx] = 0.0f0
                st.rem_fire_t[idx]   = 0.0
                st.rem_hit_t[idx]    = 0.0
                st.rem_hp[idx]       = 0.0
            end
        end
        _recompute_active_bot_count!(st)
        return nothing
    end

    was_active = idx > Int32(0)
    if !was_active
        if slot <= MAX_REMOTES && (@inbounds st.rem_active[slot] == Int32(0))
            idx = slot
        else
            r = Int32(1)
            while r <= MAX_REMOTES
                @inbounds if st.rem_active[r] == Int32(0)
                    idx = r
                    break
                end
                r += Int32(1)
            end
        end
        if idx == Int32(0)
            return nothing
        end
    end

    @inbounds begin
        if was_active
            dx = x - st.rem_x[idx]
            dy = y - st.rem_y[idx]
            dz = z - st.rem_z[idx]
            if (dx * dx + dy * dy + dz * dz) > 25.0
                # Large respawn/teleport snap: avoid lerping across the map
                st.rem_prev_x[idx]     = x
                st.rem_prev_y[idx]     = y
                st.rem_prev_z[idx]     = z
                st.rem_prev_yaw[idx]   = yaw
                st.rem_prev_pitch[idx] = pitch
                st.rem_tgt_x[idx]      = x
                st.rem_tgt_y[idx]      = y
                st.rem_tgt_z[idx]      = z
                st.rem_tgt_yaw[idx]    = yaw
                st.rem_tgt_pitch[idx]  = pitch
                st.rem_x[idx]          = x
                st.rem_y[idx]          = y
                st.rem_z[idx]          = z
                st.rem_yaw[idx]        = yaw
                st.rem_pitch[idx]      = pitch
                st.rem_interp_t[idx]   = 0.055f0
            else
                # Snapshot current interpolated pose -> prev, store new pose -> tgt, reset interp timer
                st.rem_prev_x[idx]     = st.rem_x[idx]
                st.rem_prev_y[idx]     = st.rem_y[idx]
                st.rem_prev_z[idx]     = st.rem_z[idx]
                st.rem_prev_yaw[idx]   = st.rem_yaw[idx]
                st.rem_prev_pitch[idx] = st.rem_pitch[idx]
                st.rem_tgt_x[idx]      = x
                st.rem_tgt_y[idx]      = y
                st.rem_tgt_z[idx]      = z
                st.rem_tgt_yaw[idx]    = yaw
                st.rem_tgt_pitch[idx]  = pitch
                st.rem_interp_t[idx]   = 0.0f0
            end
        else
            st.rem_prev_x[idx]     = x
            st.rem_prev_y[idx]     = y
            st.rem_prev_z[idx]     = z
            st.rem_prev_yaw[idx]   = yaw
            st.rem_prev_pitch[idx] = pitch
            st.rem_tgt_x[idx]      = x
            st.rem_tgt_y[idx]      = y
            st.rem_tgt_z[idx]      = z
            st.rem_tgt_yaw[idx]    = yaw
            st.rem_tgt_pitch[idx]  = pitch
            st.rem_x[idx]          = x
            st.rem_y[idx]          = y
            st.rem_z[idx]          = z
            st.rem_yaw[idx]        = yaw
            st.rem_pitch[idx]      = pitch
            st.rem_interp_t[idx]   = 0.055f0
        end
        st.rem_active[idx] = Int32(1)
        st.rem_slot[idx]   = slot
        st.rem_hp[idx]     = hp
        st.rem_team[idx]   = team
        st.rem_weap[idx]   = weap
        st.rem_flags[idx] = fire_flag
        if (fire_flag & Int32(1)) != Int32(0)
            if st.rem_fire_t[idx] <= 0.04 && hp > 0.0 && (fire_flag & Int32(16)) == Int32(0)
                cp_r = cos(pitch)
                rdx = sin(yaw) * cp_r; rdy = sin(pitch); rdz = -cos(yaw) * cp_r
                rh = (fire_flag & Int32(8)) != Int32(0) ? 0.42 : ((fire_flag & Int32(4)) != Int32(0) ? 0.92 : 1.28)
                rox = x + sin(yaw) * 0.50 + cos(yaw) * 0.20
                roy = y + rh
                roz = z - cos(yaw) * 0.50 + sin(yaw) * 0.20
                rt = world_raycast(st, rox, roy, roz, rdx, rdy, rdz, 55.0)
                _push_tracer!(st, rox, roy, roz, rox + rdx * rt, roy + rdy * rt, roz + rdz * rt, 0.11, Int32(2))
            end
            st.rem_fire_t[idx] = 0.18
        end
        st.rem_kills[idx]  = kills
        st.rem_deaths[idx] = deaths
    end
    _recompute_active_bot_count!(st)
    return nothing
end

function _assign_bot_teams!(st::SnapSimState)::Nothing
    i = Int32(1)
    while i <= SNAP_NUM_BOTS
        @inbounds if st.mode_id == MODE_TDM || st.mode_id == MODE_DOM
            # Bots 1..2 join Team A (with player), Bots 3..6 form Team B
            st.bot_team[i] = i <= Int32(2) ? Int32(1) : Int32(2)
        else
            st.bot_team[i] = Int32(2)
        end
        i += Int32(1)
    end
    return nothing
end

function snap_init_map!(st::SnapSimState, map_id::Int32, mode_id::Int32)::Nothing
    ensure_snap_buffers!(st)
    mid = (map_id >= MAP_OILYARD && map_id <= MAP_BONEYARD) ? map_id : MAP_OILYARD
    gid = (mode_id >= MODE_FFA && mode_id <= MODE_1V1) ? mode_id : MODE_FFA
    st.map_id = mid
    st.mode_id = gid
    st.score_limit = mode_default_score_limit(gid)
    st.team_score_a = Int32(0)
    st.team_score_b = Int32(0)
    st.dom_score_accum = 0.0

    if mid == MAP_CONCOURSE
        _build_concourse_map!(st)
        _build_concourse_waypoints!(st)
    elseif mid == MAP_BONEYARD
        _build_boneyard_map!(st)
        _build_boneyard_waypoints!(st)
    else
        _build_yard09_map!(st)
        _build_waypoints!(st)
    end
    _compute_nav_paths!(st)
    _assign_bot_teams!(st)
    _recompute_active_bot_count!(st)
    return nothing
end

function snap_init_map!(st::SnapSimState, map_id::Int32)::Nothing
    return snap_init_map!(st, map_id, st.mode_id)
end

function ensure_snap_buffers!(st::SnapSimState)::Nothing
    if st.initialized == Int32(1)
        return nothing
    end
    st.ammo_mag = zeros(Int32, Int(SNAP_NUM_WEAPS))
    st.ammo_res = zeros(Int32, Int(SNAP_NUM_WEAPS))
    _reset_ammo!(st)

    st.flag_x     = zeros(Float64, Int(SNAP_NUM_FLAGS))
    st.flag_y     = zeros(Float64, Int(SNAP_NUM_FLAGS))
    st.flag_z     = zeros(Float64, Int(SNAP_NUM_FLAGS))
    st.flag_owner = zeros(Int32,   Int(SNAP_NUM_FLAGS))
    st.flag_prog  = zeros(Float32, Int(SNAP_NUM_FLAGS))

    st.b_cx  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_cy  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_cz  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_hx  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_hy  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_hz  = zeros(Float64, Int(SNAP_MAX_BRUSHES))
    st.b_mat = zeros(Int32,   Int(SNAP_MAX_BRUSHES))

    nw = Int(SNAP_NUM_WPS)
    st.wp_x         = zeros(Float64, nw)
    st.wp_y         = zeros(Float64, nw)
    st.wp_z         = zeros(Float64, nw)
    st.wp_adj       = zeros(Int32,   nw * Int(SNAP_WP_MAX_DEG))
    st.wp_deg       = zeros(Int32,   nw)
    st.wp_ladder    = zeros(Int32,   nw)
    st.nav_next     = zeros(Int32,   nw * nw)
    st.nav_dist     = zeros(Float64, nw * nw)
    st.wp_sheltered = zeros(Int32,   nw)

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
    st.bot_weap      = zeros(Int32, nb)
    st.bot_ammo      = zeros(Int32, nb)
    st.bot_reload_t  = zeros(Float64, nb)
    st.bot_stun_t    = zeros(Float64, nb)
    st.bot_alert_t   = zeros(Float64, nb)
    st.bot_alert_x   = zeros(Float64, nb)
    st.bot_alert_z   = zeros(Float64, nb)
    st.bot_goal_wp   = zeros(Int32, nb)

    nr = Int(MAX_REMOTES)
    st.rem_active = zeros(Int32, nr)
    st.rem_x      = zeros(Float64, nr)
    st.rem_y      = zeros(Float64, nr)
    st.rem_z      = zeros(Float64, nr)
    st.rem_yaw    = zeros(Float64, nr)
    st.rem_pitch  = zeros(Float64, nr)
    st.rem_hp     = zeros(Float64, nr)
    st.rem_team   = zeros(Int32, nr)
    st.rem_weap   = zeros(Int32, nr)
    st.rem_fire_t = zeros(Float64, nr)
    st.rem_hit_t  = zeros(Float64, nr)
    st.rem_kills      = zeros(Int32, nr)
    st.rem_deaths     = zeros(Int32, nr)
    st.rem_slot       = zeros(Int32, nr)
    st.rem_prev_x     = zeros(Float64, nr)
    st.rem_prev_y     = zeros(Float64, nr)
    st.rem_prev_z     = zeros(Float64, nr)
    st.rem_prev_yaw   = zeros(Float64, nr)
    st.rem_prev_pitch = zeros(Float64, nr)
    st.rem_tgt_x      = zeros(Float64, nr)
    st.rem_tgt_y      = zeros(Float64, nr)
    st.rem_tgt_z      = zeros(Float64, nr)
    st.rem_tgt_yaw    = zeros(Float64, nr)
    st.rem_tgt_pitch  = zeros(Float64, nr)
    st.rem_interp_t   = zeros(Float32, nr)
    st.rem_flags      = zeros(Int32, nr)
    st.rem_hit_q_idx  = zeros(Int32, nr)
    st.rem_hit_q_dmg  = zeros(Float64, nr)
    st.rem_hit_q_head = zeros(Int32, nr)
    st.rem_hit_q_weap = zeros(Int32, nr)
    st.rem_hit_q_cnt  = Int32(0)

    nkc = Int(KC_LEN)
    st.kc_px        = zeros(Float64, nkc)
    st.kc_py        = zeros(Float64, nkc)
    st.kc_pz        = zeros(Float64, nkc)
    st.kc_yaw       = zeros(Float64, nkc)
    st.kc_pitch     = zeros(Float64, nkc)
    st.kc_weap_buf  = zeros(Int32,   nkc)
    st.kc_ads       = zeros(Float64, nkc)
    st.kc_fire      = zeros(Int32,   nkc)
    st.kc_bx        = zeros(Float64, nkc * nb)
    st.kc_by        = zeros(Float64, nkc * nb)
    st.kc_bz        = zeros(Float64, nkc * nb)
    st.kc_bot_alive = zeros(Int32,   nkc)
    st.kc_byaw      = zeros(Float64, nkc * nb)

    nkf = Int(SNAP_KF_SLOTS)
    st.ev_kf_killer = zeros(Int32, nkf)
    st.ev_kf_victim = zeros(Int32, nkf)
    st.ev_kf_weap   = zeros(Int32, nkf)
    st.ev_kf_head   = zeros(Int32, nkf)
    st.mp_kf_killer = zeros(Int32, nkf)
    st.mp_kf_victim = zeros(Int32, nkf)
    st.mp_kf_weap   = zeros(Int32, nkf)
    st.mp_kf_head   = zeros(Int32, nkf)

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
    snap_init_map!(st, st.map_id, st.mode_id)

    i = Int32(1)
    while i <= st.active_bot_count
        @inbounds begin
            st.bot_uav_age[i] = 99.0
            st.bot_target[i] = Int32(-1)
        end
        _spawn_bot_at_best_wp!(st, i)
        i += Int32(1)
    end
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
        @inbounds if st.b_mat[i] == MAT_LADDER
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

function _has_overhead_ceiling(st::SnapSimState, x::Float64, y::Float64, z::Float64, r::Float64, h::Float64)::Bool
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == MAT_LADDER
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
        @inbounds if st.b_mat[i] == MAT_LADDER
            i += Int32(1); continue
        end
        @inbounds begin
            cx = st.b_cx[i]; cy = st.b_cy[i]; cz = st.b_cz[i]
            hx = st.b_hx[i]; hy = st.b_hy[i]; hz = st.b_hz[i]
        end
        if (x + r) > (cx - hx) && (x - r) < (cx + hx) && (z + r) > (cz - hz) && (z - r) < (cz + hz)
            top = cy + hy
            if top <= (y + step_allow) && top > best
                best = top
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
        @inbounds if st.b_mat[i] == MAT_LADDER
            if aabb_overlap(x, y, y + h, z, r + 0.16, st.b_cx[i], st.b_cy[i], st.b_cz[i], st.b_hx[i], st.b_hy[i], st.b_hz[i])
                return i
            end
        end
        i += Int32(1)
    end
    return Int32(-1)
end

function _ladder_exit_normal(st::SnapSimState, li::Int32)::Tuple{Float64, Float64}
    @inbounds begin
        lcx = st.b_cx[li]
        lcz = st.b_cz[li]
        lhx = st.b_hx[li]
        lhz = st.b_hz[li]
    end
    if lhx >= lhz
        return (0.0, lcz >= 0.0 ? -1.0 : 1.0)
    else
        return (lcx >= 0.0 ? -1.0 : 1.0, 0.0)
    end
end

function _find_top_entry_ladder(st::SnapSimState, x::Float64, y::Float64, z::Float64, r::Float64, wish_vx::Float64, wish_vz::Float64)::Int32
    wspd = sqrt(wish_vx * wish_vx + wish_vz * wish_vz)
    if wspd < 0.25
        return Int32(-1)
    end
    wdx = wish_vx / wspd; wdz = wish_vz / wspd
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == MAT_LADDER
            lcx = st.b_cx[i]; lcy = st.b_cy[i]; lcz = st.b_cz[i]
            ltop = lcy + st.b_hy[i]
            if snap_abs(y - ltop) < 0.55
                enx, enz = _ladder_exit_normal(st, i)
                if (wdx * (-enx) + wdz * (-enz)) > 0.35
                    dx = x - lcx; dz = z - lcz
                    along = dx * enx + dz * enz
                    lat = snap_abs(dx * (-enz) + dz * enx)
                    if along > 0.15 && along < (1.05 + r) && lat < 0.65
                        return i
                    end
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
    if !_collides_world(st, x + dx, y, z + dz, r, h)
        return (x + dx, y, z + dz)
    end
    cand_diag = _floor_height_under(st, x + dx, y, z + dz, r, IW4_STEP_SIZE)
    if cand_diag > y + 0.005 && !_collides_world(st, x + dx, cand_diag, z + dz, r, h)
        return (x + dx, cand_diag, z + dz)
    end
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

function equip_weapon!(st::SnapSimState, w::Int32)::Nothing
    ensure_snap_buffers!(st)
    if w >= WEAP_CARBINE && w <= WEAP_DEAGLE
        if w <= WEAP_SMG
            st.class_primary = w
        else
            st.class_secondary = w
        end
        if w != st.weapon
            st.weapon = w
            st.reload_timer = 0.0
            st.weap_swap_timer = 0.22f0
            st.switch_timer = 0.22
            st.ads = 0.0
            st.fire_cd = 0.16
            st.sway_yaw = 0.0
            st.sway_pitch = 0.0
        end
    end
    return nothing
end

# slot: 1 = primary, 2 = secondary, 0 = toggle primary <-> secondary
function snap_swap_weapon!(st::SnapSimState, slot::Int32)::Nothing
    ensure_snap_buffers!(st)
    target = st.weapon
    if slot == Int32(1)
        target = st.class_primary
    elseif slot == Int32(2)
        target = st.class_secondary
    else
        target = (st.weapon == st.class_primary) ? st.class_secondary : st.class_primary
    end
    if target != st.weapon
        st.weapon = target
        st.reload_timer = 0.0
        st.weap_swap_timer = 0.22f0
        st.switch_timer = 0.22
        st.ads = 0.0
        st.fire_cd = 0.16
        st.sway_yaw = 0.0
        st.sway_pitch = 0.0
    end
    return nothing
end

function snap_set_loadout!(st::SnapSimState, weapon_id::Int32, perk1::Int32, perk2::Int32, perk3::Int32)::Nothing
    ensure_snap_buffers!(st)
    if weapon_id >= WEAP_CARBINE && weapon_id <= WEAP_SMG
        st.class_primary = weapon_id
        st.weapon = weapon_id
    elseif weapon_id == WEAP_DEAGLE
        st.class_secondary = WEAP_DEAGLE
        st.weapon = WEAP_DEAGLE
    end
    st.perk1 = perk1 == Int32(1) ? Int32(1) : Int32(0)
    st.perk2 = perk2 == Int32(1) ? Int32(1) : Int32(0)
    st.perk3 = perk3 == Int32(1) ? Int32(1) : Int32(0)
    return nothing
end

function _set_initial_map_spawn!(st::SnapSimState)::Nothing
    slot_idx = st.player_slot >= Int32(1) ? st.player_slot : Int32(1)
    alt_side = (st.mode_id == MODE_TDM || st.mode_id == MODE_DOM) ? (st.player_team == Int32(2)) : ((slot_idx & Int32(1)) == Int32(0))
    s = ((slot_idx - Int32(1)) & Int32(7)) + Int32(1)
    st.py = 0.0
    if st.map_id == MAP_CONCOURSE
        if alt_side
            if s == Int32(1);     st.px = 10.5; st.pz = -14.0
            elseif s == Int32(2); st.px =  6.0; st.pz = -15.5
            elseif s == Int32(3); st.px =  9.0; st.pz = -12.5
            elseif s == Int32(4); st.px =  6.0; st.pz = -14.0
            elseif s == Int32(5); st.px =  7.5; st.pz = -18.5
            elseif s == Int32(6); st.px = 10.5; st.pz = -18.5
            elseif s == Int32(7); st.px =  6.0; st.pz = -17.0
            else;                 st.px =  9.0; st.pz = -17.0
            end
        else
            if s == Int32(1);     st.px = -10.5; st.pz = 17.5
            elseif s == Int32(2); st.px = -13.5; st.pz = 16.5
            elseif s == Int32(3); st.px = -16.5; st.pz = 16.5
            elseif s == Int32(4); st.px = -13.5; st.pz = 12.0
            elseif s == Int32(5); st.px = -16.5; st.pz = 12.0
            elseif s == Int32(6); st.px = -15.0; st.pz = 18.0
            elseif s == Int32(7); st.px = -18.0; st.pz = 16.5
            else;                 st.px = -18.0; st.pz = 12.0
            end
        end
        st.yaw = atan(-3.5 - st.px, -(0.0 - st.pz))
        st.pitch = 0.02
    elseif st.map_id == MAP_BONEYARD
        if alt_side
            if s == Int32(1);     st.px = 15.8; st.pz = -14.8
            elseif s == Int32(2); st.px = 14.0; st.pz = -16.5
            elseif s == Int32(3); st.px = 14.0; st.pz = -13.5
            elseif s == Int32(4); st.px = 12.5; st.pz = -15.0
            elseif s == Int32(5); st.px = 12.5; st.pz = -12.5
            elseif s == Int32(6); st.px = 11.0; st.pz = -17.0
            elseif s == Int32(7); st.px = 11.0; st.pz = -14.0
            else;                 st.px = 14.0; st.pz = -18.5
            end
        else
            if s == Int32(1);     st.px = -17.2; st.pz = 16.8
            elseif s == Int32(2); st.px = -15.5; st.pz = 15.0
            elseif s == Int32(3); st.px = -17.5; st.pz = 14.0
            elseif s == Int32(4); st.px = -14.0; st.pz = 17.0
            elseif s == Int32(5); st.px = -15.5; st.pz = 12.5
            elseif s == Int32(6); st.px = -17.5; st.pz = 11.5
            elseif s == Int32(7); st.px = -12.5; st.pz = 15.5
            else;                 st.px = -14.0; st.pz = 14.0
            end
        end
        st.yaw = atan(0.0 - st.px, -(0.0 - st.pz))
        st.pitch = 0.02
    else
        if alt_side
            # NE Oil Yard spawns verified clear of North Pipeline A-frame pier #47 (x=[12.34,12.86], z=[-13.4,-12.2])
            if s == Int32(1);     st.px = 10.5; st.pz = -13.0
            elseif s == Int32(2); st.px = 11.5; st.pz = -15.5
            elseif s == Int32(3); st.px = 14.5; st.pz = -11.5
            elseif s == Int32(4); st.px = 10.0; st.pz = -10.5
            elseif s == Int32(5); st.px = 11.5; st.pz = -17.5
            elseif s == Int32(6); st.px = 14.5; st.pz = -17.5
            elseif s == Int32(7); st.px = 16.0; st.pz = -11.5
            else;                 st.px = 16.5; st.pz =  -9.5
            end
        else
            # SW Oil Yard spawns preserving iconic single-player slot 1 at (-13.8, 0.0, 12.2)
            if s == Int32(1);     st.px = -13.8; st.pz = 12.2
            elseif s == Int32(2); st.px = -11.5; st.pz = 11.0
            elseif s == Int32(3); st.px = -14.5; st.pz = 10.0
            elseif s == Int32(4); st.px = -10.0; st.pz = 12.5
            elseif s == Int32(5); st.px = -12.5; st.pz = 17.0
            elseif s == Int32(6); st.px = -15.5; st.pz = 17.0
            elseif s == Int32(7); st.px =  -8.5; st.pz = 14.5
            else;                 st.px = -10.0; st.pz = 17.0
            end
        end
        dx = 0.0 - st.px
        dz = 0.0 - st.pz
        dy = 3.2 - PLR_STAND_EYE
        st.yaw = atan(dx, -dz)
        st.pitch = atan(dy, sqrt(dx * dx + dz * dz))
    end
    return nothing
end

function reset_sim!(st::SnapSimState)::Nothing
    return snap_start_match!(st, st.class_primary)
end

function snap_start_match!(st::SnapSimState, weapon_id::Int32)::Nothing
    ensure_snap_buffers!(st)
    st.mode = Int32(1)
    st.match_time = 600.0
    st.score_limit = mode_default_score_limit(st.mode_id)
    st.team_score_a = Int32(0)
    st.team_score_b = Int32(0)
    st.dom_score_accum = 0.0
    fi = Int32(1)
    while fi <= SNAP_NUM_FLAGS
        @inbounds begin
            st.flag_owner[fi] = Int32(0)
            st.flag_prog[fi]  = 0.0f0
        end
        fi += Int32(1)
    end

    _set_initial_map_spawn!(st)
    st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
    st.eye_h = PLR_STAND_EYE
    st.grounded = Int32(1)
    st.stance = STANCE_STAND
    st.sprinting = Int32(0)
    st.sprint_rem = IW4_SPRINT_TIME
    st.land_slow = 0.0; st.sprint_out = 0.0; st.on_ladder = Int32(0); st.coyote_t = 0.0; st.jump_buf_t = 0.0; st.prev_jump = Int32(0)
    st.hp = 100.0; st.max_hp = 100.0; st.regen_delay = 0.0; st.hurt_flash = 0.0; st.hurt_dir = 0.0; st.respawn_timer = 0.0
    if weapon_id >= WEAP_CARBINE && weapon_id <= WEAP_SMG
        st.class_primary = weapon_id
        st.weapon = weapon_id
    elseif weapon_id == WEAP_DEAGLE
        st.weapon = WEAP_DEAGLE
    else
        st.class_primary = WEAP_CARBINE
        st.weapon = WEAP_CARBINE
    end
    st.class_secondary = WEAP_DEAGLE
    st.ads = 0.0; st.recoil_pitch = 0.0; st.recoil_yaw = 0.0; st.recoil_kick = 0.0
    st.flinch_pitch = 0.0; st.flinch_yaw = 0.0
    st.sway_yaw = 0.0; st.sway_pitch = 0.0; st.breath_timer = IW4_BREATH_MAX; st.breath_cooldown = 0.0; st.fall_punch = 0.0
    st.mantle_t = 0.0; st.mantle_dur = 0.24
    st.mantle_x0 = 0.0; st.mantle_y0 = 0.0; st.mantle_z0 = 0.0
    st.mantle_x1 = 0.0; st.mantle_y1 = 0.0; st.mantle_z1 = 0.0
    st.air_peak_y = 0.0; st.jump_fatigue = 0.0
    st.fire_cd = 0.0; st.reload_timer = 0.0; st.switch_timer = 0.0; st.weap_swap_timer = 0.0f0; st.muzzle_flash = 0.0
    st.melee_timer = 0.0f0; st.melee_lunge_t = 0.0f0; st.ev_melee = Int32(0); st.prev_extra = Int32(0)
    st.frag_active = Int32(0); st.frag_fuse = 0.0; st.ev_frag_boom = Int32(0)
    st.stun_active = Int32(0); st.stun_fuse = 0.0; st.ev_stun_boom = Int32(0); st.player_stun_t = 0.0f0
    st.ev_wallbang = Int32(0)
    st.hit_timer = 0.0; st.hit_kind = Int32(0)
    st.kills = Int32(0); st.deaths = Int32(0); st.score = Int32(0)
    st.streak = Int32(0); st.uav_ready = Int32(0); st.uav_timer = 0.0; st.uav_sweep_phase = 0.0
    st.strike_ready = Int32(0); st.strike_timer = 0.0; st.strike_x = 0.0; st.strike_z = 0.0
    st.strike_blasts_left = Int32(0); st.strike_blast_cd = 0.0
    st.streak_harrier_ready = Int32(0); st.harrier_timer = 0.0f0; st.harrier_fire_t = 0.0f0
    st.harrier_x = 0.0; st.harrier_y = 16.5; st.harrier_z = 0.0; st.harrier_yaw = 0.0; st.harrier_angle = 0.0
    st.ev_harrier_shot = Int32(0)
    st.ev_strike_launch = Int32(0); st.ev_strike_impact = Int32(0)
    st.ev_bot_shot = Int32(0); st.bot_kill_killer = Int32(-1); st.bot_kill_victim = Int32(-1)
    st.ev_hurt = Int32(0); st.ev_kill = Int32(0); st.ev_kf_count = Int32(0)
    st.mp_kf_count = Int32(0)
    st.mp_ev_kill = Int32(0); st.mp_ev_hit = Int32(0); st.mp_ev_streak = Int32(0)
    st.mp_ev_medal = Int32(0); st.mp_ev_hurt = Int32(0); st.mp_ev_died = Int32(0); st.mp_ev_wallbang = Int32(0)
    st.ev_hit_remote_idx = Int32(-1); st.ev_hit_remote_dmg = 0.0; st.ev_hit_remote_head = Int32(0); st.ev_hit_remote_weap = Int32(0); st.ev_dry_fire = Int32(0)
    st.rem_hit_q_cnt = Int32(0)
    st.kc_head = Int32(1); st.kc_count = Int32(0); st.kc_active = Int32(0); st.kc_play_t = 0.0
    st.kc_play_idx = Int32(1); st.kc_play_idx1 = Int32(1); st.kc_play_frac = 0.0f0
    st.kc_killer = Int32(-1); st.kc_killer_id = Int32(-1); st.kc_victim = Int32(-1); st.kc_weap = Int32(0)
    st.first_blood_done = Int32(0); st.last_kill_time = -99.0; st.multi_kill = Int32(0)
    _reset_ammo!(st)

    _assign_bot_teams!(st)
    _recompute_active_bot_count!(st)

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
    while i <= st.active_bot_count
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
    st.hp = 100.0; st.max_hp = 100.0; st.regen_delay = 0.0; st.hurt_flash = 0.0; st.hurt_dir = 0.0; st.fall_punch = 0.0
    st.flinch_pitch = 0.0; st.flinch_yaw = 0.0
    st.reload_timer = 0.0; st.ads = 0.0; st.player_stun_t = 0.0f0
    st.melee_timer = 0.0f0; st.melee_lunge_t = 0.0f0
    st.recoil_pitch = 0.0; st.recoil_yaw = 0.0; st.recoil_kick = 0.0
    st.sway_yaw = 0.0; st.sway_pitch = 0.0; st.breath_timer = IW4_BREATH_MAX; st.breath_cooldown = 0.0
    _reset_ammo!(st)
    return nothing
end

# =============================================================================
# FINAL KILLCAM CIRCULAR REPLAY BUFFER (KC_LEN = 240, 4s @ 60Hz)
# =============================================================================
function _record_killcam_frame!(st::SnapSimState)::Nothing
    idx = st.kc_head
    @inbounds begin
        st.kc_px[idx]       = st.px
        st.kc_py[idx]       = st.py
        st.kc_pz[idx]       = st.pz
        st.kc_yaw[idx]      = st.yaw
        st.kc_pitch[idx]    = st.pitch
        st.kc_weap_buf[idx] = st.weapon
        st.kc_ads[idx]      = st.ads
        st.kc_fire[idx]     = st.ev_shot > Int32(0) ? Int32(1) : Int32(0)
    end
    base = (idx - Int32(1)) * SNAP_NUM_BOTS
    alive_mask = Int32(0)
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds begin
            st.kc_bx[base + b]   = st.bot_x[b]
            st.kc_by[base + b]   = st.bot_y[b]
            st.kc_bz[base + b]   = st.bot_z[b]
            st.kc_byaw[base + b] = st.bot_yaw[b]
            if st.bot_alive[b] == Int32(1)
                alive_mask |= (Int32(1) << (b - Int32(1)))
            end
        end
        b += Int32(1)
    end
    @inbounds st.kc_bot_alive[idx] = alive_mask
    nxt = idx + Int32(1)
    if nxt > KC_LEN; nxt = Int32(1); end
    st.kc_head = nxt
    if st.kc_count < KC_LEN
        st.kc_count += Int32(1)
    end
    return nothing
end

function _trigger_final_killcam!(st::SnapSimState, killer::Int32, victim::Int32, weap::Int32)::Nothing
    if st.kc_active == Int32(1) || st.mode == Int32(2)
        return nothing
    end
    # Ensure at least the winning frame is recorded in the replay buffer
    _record_killcam_frame!(st)
    st.kc_active    = Int32(1)
    st.kc_play_t    = 0.0
    st.kc_play_frac = 0.0f0
    st.kc_killer    = killer
    st.kc_killer_id = killer
    st.kc_victim    = victim
    st.kc_weap      = weap
    oldest = st.kc_count < KC_LEN ? Int32(1) : st.kc_head
    st.kc_play_idx  = oldest
    st.kc_play_idx1 = oldest
    return nothing
end

function _tick_killcam!(st::SnapSimState, dt::Float64)::Nothing
    st.kc_play_t += dt
    t = st.kc_play_t
    if t >= 3.6
        st.kc_active = Int32(0)
        st.mode = Int32(2)
        return nothing
    end
    # 3.6s replay: 1.0x speed for [0, 2.4s], 0.45x slow-mo on the final [2.4s, 3.6s]
    eff_t = t < 2.4 ? t : (2.4 + (t - 2.4) * 0.45)
    frac = snap_clamp(eff_t / 2.94, 0.0, 1.0)
    cnt = st.kc_count
    if cnt <= Int32(0)
        st.kc_active = Int32(0)
        st.mode = Int32(2)
        return nothing
    end
    oldest = cnt < KC_LEN ? Int32(1) : st.kc_head
    pos = frac * Float64(cnt - Int32(1))
    off0 = unsafe_trunc(Int32, floor(pos))
    if off0 < Int32(0); off0 = Int32(0); end
    if off0 >= cnt; off0 = cnt - Int32(1); end
    off1 = (off0 + Int32(1) < cnt) ? (off0 + Int32(1)) : off0
    sub64 = snap_clamp(pos - Float64(off0), 0.0, 1.0)
    sub32 = Float32(sub64)

    f0 = ((oldest - Int32(1) + off0) % KC_LEN) + Int32(1)
    f1 = ((oldest - Int32(1) + off1) % KC_LEN) + Int32(1)
    st.kc_play_idx  = f0
    st.kc_play_idx1 = f1
    st.kc_play_frac = sub32

    @inbounds begin
        st.px     = st.kc_px[f0] + (st.kc_px[f1] - st.kc_px[f0]) * sub64
        st.py     = st.kc_py[f0] + (st.kc_py[f1] - st.kc_py[f0]) * sub64
        st.pz     = st.kc_pz[f0] + (st.kc_pz[f1] - st.kc_pz[f0]) * sub64
        st.yaw    = snap_wrap_angle(st.kc_yaw[f0] + snap_wrap_angle(st.kc_yaw[f1] - st.kc_yaw[f0]) * sub64)
        st.pitch  = st.kc_pitch[f0] + (st.kc_pitch[f1] - st.kc_pitch[f0]) * sub64
        st.weapon = st.kc_weap_buf[f0]
        st.ads    = st.kc_ads[f0] + (st.kc_ads[f1] - st.kc_ads[f0]) * sub64
        if st.kc_fire[f0] == Int32(1)
            st.muzzle_flash = 0.05
        end
        amask = st.kc_bot_alive[f0]
    end
    base0 = (f0 - Int32(1)) * SNAP_NUM_BOTS
    base1 = (f1 - Int32(1)) * SNAP_NUM_BOTS
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds begin
            st.bot_x[b]   = st.kc_bx[base0 + b] + (st.kc_bx[base1 + b] - st.kc_bx[base0 + b]) * sub64
            st.bot_y[b]   = st.kc_by[base0 + b] + (st.kc_by[base1 + b] - st.kc_by[base0 + b]) * sub64
            st.bot_z[b]   = st.kc_bz[base0 + b] + (st.kc_bz[base1 + b] - st.kc_bz[base0 + b]) * sub64
            st.bot_yaw[b] = snap_wrap_angle(st.kc_byaw[base0 + b] + snap_wrap_angle(st.kc_byaw[base1 + b] - st.kc_byaw[base0 + b]) * sub64)
            st.bot_alive[b] = (amask & (Int32(1) << (b - Int32(1)))) != Int32(0) ? Int32(1) : Int32(0)
        end
        b += Int32(1)
    end
    return nothing
end

# =============================================================================
# DAMAGE, FLINCH, KILL AWARDS & MULTI-MODE SCORING
# =============================================================================
function _damage_player!(
    st::SnapSimState,
    dmg::Float64,
    from_x::Float64,
    from_z::Float64,
    killer_id::Int32,
    killer_weap::Int32,
    apply_flinch::Bool,
)::Nothing
    if st.mode != Int32(1) || st.hp <= 0.0 || st.respawn_timer > 0.0 || st.kc_active == Int32(1)
        return nothing
    end
    st.hp -= dmg
    st.regen_delay = 5.0
    st.hurt_flash = snap_clamp(0.42 + dmg * 0.005, 0.42, 0.85)
    st.hurt_dir = snap_wrap_angle(atan(from_x - st.px, -(from_z - st.pz)) - st.yaw)
    st.ev_hurt = Int32(1)

    if apply_flinch
        u, nr = snap_rand01(st.rng); st.rng = nr
        kick = (st.weapon == WEAP_SNIPER && st.ads > 0.5) ? 0.052 : 0.032
        st.flinch_pitch = snap_clamp(st.flinch_pitch + kick, -0.18, 0.18)
        st.flinch_yaw   = snap_clamp(st.flinch_yaw + (u - 0.5) * kick * 0.9, -0.14, 0.14)
    end

    if st.hp <= 0.0
        st.hp = 0.0
        st.deaths += Int32(1)
        st.streak = Int32(0)
        st.respawn_timer = 1.8
        st.ev_player_died = Int32(1)
        _push_killfeed!(st, killer_id, Int32(0), killer_weap, Int32(0))
        if killer_id >= Int32(1) && killer_id <= SNAP_NUM_BOTS
            @inbounds begin
                st.bot_kills[killer_id] += Int32(1)
                bkills = st.bot_kills[killer_id]
                bteam = st.bot_team[killer_id]
            end
            st.bot_kill_killer = killer_id
            st.bot_kill_victim = Int32(0)
            if st.mode_id == MODE_TDM
                if bteam == Int32(1); st.team_score_a += Int32(1); else; st.team_score_b += Int32(1); end
                if st.team_score_a >= st.score_limit || st.team_score_b >= st.score_limit
                    _trigger_final_killcam!(st, killer_id, Int32(0), killer_weap)
                end
            elseif st.mode_id == MODE_FFA || st.mode_id == MODE_1V1
                if bkills >= st.score_limit
                    _trigger_final_killcam!(st, killer_id, Int32(0), killer_weap)
                end
            end
        end
    end
    return nothing
end

function _alert_bot_from_damage!(st::SnapSimState, b::Int32, sx::Float64, sz::Float64)::Nothing
    @inbounds begin
        st.bot_alert_t[b] = 2.6
        st.bot_alert_x[b] = sx
        st.bot_alert_z[b] = sz
        # Instant damage-direction reaction snap toward attacker
        dx = sx - st.bot_x[b]
        dz = sz - st.bot_z[b]
        if (dx * dx + dz * dz) > 0.04
            st.bot_yaw[b] = atan(dx, -dz)
        end
    end
    return nothing
end

function _award_player_kill!(st::SnapSimState, bot_idx::Int32, headshot::Bool, kill_weap::Int32)::Nothing
    st.kills += Int32(1)
    st.streak += Int32(1)
    if st.streak > st.best_streak; st.best_streak = st.streak; end

    # Exact MW2 scoring (+50 per kill, +100 headshot; TDM adds +1 team score)
    st.score += headshot ? Int32(100) : Int32(50)
    if st.mode_id == MODE_TDM
        if st.player_team == Int32(1)
            st.team_score_a += Int32(1)
        else
            st.team_score_b += Int32(1)
        end
    end

    st.hit_timer = 0.24
    st.hit_kind = headshot ? Int32(4) : Int32(3)
    st.ev_hit = st.hit_kind
    st.ev_kill = Int32(1)
    st.ev_kill_bot = bot_idx - Int32(1)
    _push_killfeed!(st, Int32(0), bot_idx, kill_weap, headshot ? Int32(1) : Int32(0))

    # Medals
    if st.first_blood_done == Int32(0)
        st.first_blood_done = Int32(1)
        st.ev_medal = Int32(1) # FIRST BLOOD
    elseif (st.sim_time - st.last_kill_time) < 3.5
        st.multi_kill += Int32(1)
        st.ev_medal = st.multi_kill >= Int32(2) ? Int32(4) : Int32(3) # DOUBLE / MULTI KILL
    else
        st.multi_kill = Int32(0)
        if kill_weap == WEAP_SNIPER && st.ads > 0.7 && (st.sim_time - st.ads_just_time) < 0.55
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
        st.bot_stun_t[bot_idx] = 0.0
    end

    # Killstreaks: 3 = UAV, 5 = Precision Airstrike, 7 = Harrier / Attack Chopper
    if st.streak == Int32(3) && st.uav_ready == Int32(0)
        st.uav_ready = Int32(1); st.ev_streak = Int32(1)
    elseif st.streak == Int32(5) && st.strike_ready == Int32(0)
        st.strike_ready = Int32(1); st.ev_streak = Int32(3)
    elseif st.streak == Int32(7) && st.streak_harrier_ready == Int32(0)
        st.streak_harrier_ready = Int32(1); st.ev_streak = Int32(5)
    end

    won = false
    if st.mode_id == MODE_TDM
        won = (st.team_score_a >= st.score_limit || st.team_score_b >= st.score_limit)
    elseif st.mode_id == MODE_FFA || st.mode_id == MODE_1V1
        won = (st.kills >= st.score_limit)
    end
    if won
        _trigger_final_killcam!(st, Int32(0), bot_idx, kill_weap)
    end
    return nothing
end

function _award_player_kill!(st::SnapSimState, bot_idx::Int32, headshot::Bool)::Nothing
    return _award_player_kill!(st, bot_idx, headshot, st.weapon)
end

@inline function _push_mp_killfeed!(st::SnapSimState, killer::Int32, victim::Int32, weap::Int32, head::Int32)::Nothing
    _push_killfeed!(st, killer, victim, weap, head)
    cnt = st.mp_kf_count
    if cnt < SNAP_KF_SLOTS
        slot = cnt + Int32(1)
        @inbounds begin
            st.mp_kf_killer[slot] = killer
            st.mp_kf_victim[slot] = victim
            st.mp_kf_weap[slot]   = weap
            st.mp_kf_head[slot]   = head
        end
        st.mp_kf_count = slot
    end
    return nothing
end

# Authoritative server-confirmed remote human kill credit (P0-3)
function snap_mp_credit_kill!(
    st::SnapSimState,
    target_slot::Int32,
    is_head::Int32,
    is_wallbang::Int32,
    weap::Int32,
)::Nothing
    ensure_snap_buffers!(st)
    head = is_head != Int32(0)
    st.kills += Int32(1)
    st.streak += Int32(1)
    if st.streak > st.best_streak
        st.best_streak = st.streak
    end

    # MW2 scoring (+50 kill, +100 headshot; TDM adds +1 team score)
    st.score += head ? Int32(100) : Int32(50)
    if st.mode_id == MODE_TDM
        if st.player_team == Int32(1)
            st.team_score_a += Int32(1)
        else
            st.team_score_b += Int32(1)
        end
    end

    hk = head ? Int32(4) : Int32(3)
    st.hit_timer = 0.24
    st.hit_kind  = hk
    st.ev_hit    = hk
    st.ev_kill   = Int32(1)
    st.mp_ev_hit  = hk
    st.mp_ev_kill = Int32(1)
    if is_wallbang != Int32(0)
        st.ev_wallbang    = Int32(1)
        st.mp_ev_wallbang = Int32(1)
    end

    # Medals (First Blood / Double / Multi / Quickscope / Headshot)
    medal = Int32(0)
    if st.first_blood_done == Int32(0)
        st.first_blood_done = Int32(1)
        medal = Int32(1)
    elseif (st.sim_time - st.last_kill_time) < 3.5
        st.multi_kill += Int32(1)
        medal = st.multi_kill >= Int32(2) ? Int32(4) : Int32(3)
    else
        st.multi_kill = Int32(0)
        if weap == WEAP_SNIPER && st.ads > 0.7 && (st.sim_time - st.ads_just_time) < 0.55
            medal = Int32(5)
        elseif head
            medal = Int32(2)
        end
    end
    st.last_kill_time = st.sim_time
    if medal > Int32(0)
        st.ev_medal    = medal
        st.mp_ev_medal = medal
    end

    # Killstreaks (3 = UAV, 5 = Precision Airstrike, 7 = Harrier)
    if st.streak == Int32(3) && st.uav_ready == Int32(0)
        st.uav_ready = Int32(1); st.ev_streak = Int32(1); st.mp_ev_streak = Int32(1)
    elseif st.streak == Int32(5) && st.strike_ready == Int32(0)
        st.strike_ready = Int32(1); st.ev_streak = Int32(3); st.mp_ev_streak = Int32(3)
    elseif st.streak == Int32(7) && st.streak_harrier_ready == Int32(0)
        st.streak_harrier_ready = Int32(1); st.ev_streak = Int32(5); st.mp_ev_streak = Int32(5)
    end

    _push_mp_killfeed!(st, Int32(0), Int32(100) + target_slot, weap, head ? Int32(1) : Int32(0))

    won = false
    if st.mode_id == MODE_TDM
        won = (st.team_score_a >= st.score_limit || st.team_score_b >= st.score_limit)
    elseif st.mode_id == MODE_FFA || st.mode_id == MODE_1V1
        won = (st.kills >= st.score_limit)
    end
    if won
        _trigger_final_killcam!(st, Int32(0), Int32(100) + target_slot, weap)
    end
    return nothing
end

# Authoritative incoming remote human damage, directional hurt indicator, flinch & death (P0-3)
function snap_mp_apply_dmg!(
    st::SnapSimState,
    dmg::Float32,
    killed::Int32,
    shooter_slot::Int32,
    weap::Int32,
)::Nothing
    ensure_snap_buffers!(st)
    if st.mode != Int32(1) || st.respawn_timer > 0.0 || st.kc_active == Int32(1)
        return nothing
    end
    st.hp -= Float64(dmg)
    st.regen_delay = 5.0
    st.hurt_flash = 0.72
    st.ev_hurt = Int32(1)
    st.mp_ev_hurt = Int32(1)

    r = snap_find_remote_slot(st, shooter_slot)
    if r > Int32(0)
        @inbounds begin
            fx = st.rem_x[r]
            fz = st.rem_z[r]
        end
        st.hurt_dir = snap_wrap_angle(atan(fx - st.px, -(fz - st.pz)) - st.yaw)
    else
        st.hurt_dir = 0.0
    end

    u, nr = snap_rand01(st.rng); st.rng = nr
    kick = (st.weapon == WEAP_SNIPER && st.ads > 0.5) ? 0.052 : 0.032
    st.flinch_pitch = snap_clamp(st.flinch_pitch + kick, -0.18, 0.18)
    st.flinch_yaw   = snap_clamp(st.flinch_yaw + (u - 0.5) * kick * 0.9, -0.14, 0.14)

    if killed != Int32(0) || st.hp <= 0.0
        st.hp = 0.0
        st.deaths += Int32(1)
        st.streak = Int32(0)
        st.respawn_timer = 1.8
        st.ev_player_died = Int32(1)
        st.mp_ev_died = Int32(1)
        _push_mp_killfeed!(st, Int32(100) + shooter_slot, Int32(0), weap, Int32(0))
    end
    return nothing
end

# Scan hostile bots & active hostile remotes along ray [min_t, max_t]
# Returns (hit_kind::Int32 [0=none, 1=bot, 2=remote], hit_idx::Int32, hit_zone::Int32, hit_t::Float64)
function _raycast_enemies(
    st::SnapSimState,
    ox::Float64, oy::Float64, oz::Float64,
    dx::Float64, dy::Float64, dz::Float64,
    min_t::Float64, max_t::Float64,
)::Tuple{Int32, Int32, Int32, Float64}
    hit_kind = Int32(0)
    hit_idx  = Int32(-1)
    hit_zone = Int32(0)
    best_t   = max_t

    b = Int32(1)
    while b <= st.active_bot_count
        @inbounds if st.bot_alive[b] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[b])
            bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
            th = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 1.57, bz, 0.22, 0.17, 0.22, best_t)
            if th >= min_t && th < best_t
                best_t = th; hit_kind = Int32(1); hit_idx = b; hit_zone = Int32(3)
            end
            tc = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 1.21, bz, 0.34, 0.19, 0.28, best_t)
            if tc >= min_t && tc < best_t
                best_t = tc; hit_kind = Int32(1); hit_idx = b; hit_zone = Int32(2)
            end
            ts = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 0.87, bz, 0.30, 0.15, 0.24, best_t)
            if ts >= min_t && ts < best_t
                best_t = ts; hit_kind = Int32(1); hit_idx = b; hit_zone = Int32(1)
            end
            tl = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 0.36, bz, 0.28, 0.36, 0.24, best_t)
            if tl >= min_t && tl < best_t
                best_t = tl; hit_kind = Int32(1); hit_idx = b; hit_zone = Int32(0)
            end
        end
        b += Int32(1)
    end

    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds if st.rem_active[r] == Int32(1) && st.rem_hp[r] > 0.0 && (st.rem_flags[r] & Int32(16)) == Int32(0) && _is_hostile_teams(st.mode_id, st.player_team, st.rem_team[r])
            rx = st.rem_x[r]; ry = st.rem_y[r]; rz = st.rem_z[r]
            rf = st.rem_flags[r]
            hscale = (rf & Int32(8)) != Int32(0) ? 0.34 : ((rf & Int32(4)) != Int32(0) ? 0.72 : 1.0)
            th = ray_aabb_t(ox, oy, oz, dx, dy, dz, rx, ry + 1.57 * hscale, rz, 0.22, 0.17 * hscale + 0.03, 0.22, best_t)
            if th >= min_t && th < best_t
                best_t = th; hit_kind = Int32(2); hit_idx = r; hit_zone = Int32(3)
            end
            tc = ray_aabb_t(ox, oy, oz, dx, dy, dz, rx, ry + 1.21 * hscale, rz, 0.34, 0.19 * hscale + 0.03, 0.28, best_t)
            if tc >= min_t && tc < best_t
                best_t = tc; hit_kind = Int32(2); hit_idx = r; hit_zone = Int32(2)
            end
            ts = ray_aabb_t(ox, oy, oz, dx, dy, dz, rx, ry + 0.87 * hscale, rz, 0.30, 0.15 * hscale + 0.02, 0.24, best_t)
            if ts >= min_t && ts < best_t
                best_t = ts; hit_kind = Int32(2); hit_idx = r; hit_zone = Int32(1)
            end
            tl = ray_aabb_t(ox, oy, oz, dx, dy, dz, rx, ry + 0.36 * hscale, rz, 0.28, 0.36 * hscale, 0.24, best_t)
            if tl >= min_t && tl < best_t
                best_t = tl; hit_kind = Int32(2); hit_idx = r; hit_zone = Int32(0)
            end
        end
        r += Int32(1)
    end

    return (hit_kind, hit_idx, hit_zone, best_t)
end

function _enqueue_remote_hit!(
    st::SnapSimState,
    slot_idx::Int32,
    dmg::Float64,
    head::Int32,
    weap::Int32,
)::Nothing
    if st.ev_hit_remote_idx < Int32(0)
        st.ev_hit_remote_idx  = slot_idx
        st.ev_hit_remote_dmg  = dmg
        st.ev_hit_remote_head = head
        st.ev_hit_remote_weap = weap
    elseif st.rem_hit_q_cnt < SNAP_MAX_REMOTES
        q = st.rem_hit_q_cnt + Int32(1)
        @inbounds begin
            st.rem_hit_q_idx[q]  = slot_idx
            st.rem_hit_q_dmg[q]  = dmg
            st.rem_hit_q_head[q] = head
            st.rem_hit_q_weap[q] = weap
        end
        st.rem_hit_q_cnt = q
    end
    return nothing
end

function _fire_player_weapon!(st::SnapSimState)::Nothing
    w = st.weapon
    widx = Int(w) + 1
    @inbounds mag = st.ammo_mag[widx]
    if mag <= Int32(0)
        @inbounds res_ammo = st.ammo_res[widx]
        if res_ammo > Int32(0) && st.reload_timer <= 0.0
            st.reload_dur = weap_reload_time(w, st.perk1)
            st.reload_timer = st.reload_dur
            st.ev_reload = Int32(1)
        else
            st.ev_dry_fire = Int32(1)
            st.fire_cd = 0.20
        end
        return nothing
    end
    @inbounds st.ammo_mag[widx] = mag - Int32(1)
    st.fire_cd = weap_fire_interval(w)
    st.muzzle_flash = 0.065
    st.ev_shot = w + Int32(1)

    ox = st.px; oy = st.py + st.eye_h; oz = st.pz
    # Unified sightline includes recoil + sway + incoming hit flinch BEFORE post-shot viewkick!
    eff_pitch = snap_clamp(st.pitch + st.recoil_pitch + st.sway_pitch + st.flinch_pitch, -IW4_PITCH_MAX, IW4_PITCH_MAX)
    eff_yaw   = snap_wrap_angle(st.yaw + st.recoil_yaw + st.sway_yaw + st.flinch_yaw)

    uk, r_k1 = snap_rand01(st.rng); uy, r_k2 = snap_rand01(r_k1); st.rng = r_k2
    kick_p = w == WEAP_SNIPER ? (0.046 + uk * 0.048) : (w == WEAP_DEAGLE ? (0.046 + uk * 0.016) : (w == WEAP_SMG ? (0.006 + uk * 0.024) : (0.005 + uk * 0.019)))
    kick_y = w == WEAP_SNIPER ? ((uy - 0.5) * 0.030) : (w == WEAP_DEAGLE ? ((uy - 0.5) * 0.022) : (w == WEAP_SMG ? ((uy - 0.5) * 0.026) : ((uy - 0.5) * 0.017)))
    st.recoil_pitch = snap_clamp(st.recoil_pitch + kick_p, -0.35, 0.35)
    st.recoil_yaw   = snap_clamp(st.recoil_yaw + kick_y, -0.25, 0.25)
    st.recoil_kick  = (w == WEAP_SNIPER || w == WEAP_DEAGLE) ? 1.0 : 0.65

    # Exact hipfire spread + jump_spreadAdd + Steady Aim (0.65x) + stance reduction
    hip_spread = w == WEAP_SNIPER ? 0.052 : (w == WEAP_SMG ? 0.019 : (w == WEAP_DEAGLE ? 0.022 : 0.025))
    if st.perk3 == Int32(0); hip_spread *= 0.65; end
    if st.stance == STANCE_CROUCH; hip_spread *= 0.80; elseif st.stance == STANCE_PRONE; hip_spread *= 0.60; end
    horiz_spd = sqrt(st.vx * st.vx + st.vz * st.vz)
    move_frac = snap_clamp(horiz_spd / 7.5, 0.0, 1.0)
    hip_spread += move_frac * (w == WEAP_SMG ? 0.011 : 0.017)
    if st.grounded == Int32(0); hip_spread += 0.032; end

    spread = 0.0
    if w == WEAP_SNIPER
        if st.ads >= 0.82
            spread = 0.0
        else
            rem = 1.0 - snap_clamp(st.ads / 0.82, 0.0, 1.0)
            spread = hip_spread * rem * rem
        end
    else
        ads_spread = w == WEAP_SMG ? 0.0018 : (w == WEAP_DEAGLE ? 0.0014 : 0.0012)
        rem = 1.0 - st.ads
        spread = ads_spread + (hip_spread - ads_spread) * (rem * rem)
    end

    u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); st.rng = r2
    syaw = eff_yaw + (u1 - 0.5) * 2.0 * spread
    spitch = snap_clamp(eff_pitch + (u2 - 0.5) * 2.0 * spread, -IW4_PITCH_MAX, IW4_PITCH_MAX)

    cp = cos(spitch)
    dx = sin(syaw) * cp; dy = sin(spitch); dz = -cos(syaw) * cp

    wall_t1, wall_t2, did_pen = world_raycast_pen(st, ox, oy, oz, dx, dy, dz, 110.0)

    # First pass: direct unobstructed hits up to wall_t1
    hit_kind, hit_idx, hit_zone, best_t = _raycast_enemies(st, ox, oy, oz, dx, dy, dz, 0.0, wall_t1)
    is_wallbang = false

    # Second pass: material penetration wallbang (0.58x damage!) if direct pass missed & thin wood/steel/corr hit
    if hit_kind == Int32(0) && did_pen == Int32(1) && wall_t2 > wall_t1
        hk2, hi2, hz2, bt2 = _raycast_enemies(st, ox, oy, oz, dx, dy, dz, wall_t1, wall_t2)
        if hk2 != Int32(0)
            hit_kind = hk2; hit_idx = hi2; hit_zone = hz2; best_t = bt2
            is_wallbang = true
        else
            best_t = wall_t2
        end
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

    if hit_kind != Int32(0)
        dmg = weap_damage_zone(w, best_t, hit_zone, st.perk2)
        if is_wallbang
            dmg *= 0.58
            st.ev_wallbang = Int32(1)
        end
        if hit_kind == Int32(1)
            @inbounds begin
                st.bot_hp[hit_idx] -= dmg
                st.bot_hit_flash[hit_idx] = 0.16
                rem = st.bot_hp[hit_idx]
            end
            if rem <= 0.0
                _award_player_kill!(st, hit_idx, hit_head, w)
            else
                _alert_bot_from_damage!(st, hit_idx, st.px, st.pz)
                st.hit_timer = 0.16
                st.hit_kind = hit_head ? Int32(2) : Int32(1)
                st.ev_hit = st.hit_kind
            end
        elseif hit_kind == Int32(2)
            @inbounds begin
                rslot = st.rem_slot[hit_idx] > Int32(0) ? st.rem_slot[hit_idx] : hit_idx
                st.rem_hit_t[hit_idx] = 0.16
                rem_after = st.rem_hp[hit_idx] - dmg
            end
            _enqueue_remote_hit!(st, rslot, dmg, hit_head ? Int32(1) : Int32(0), w)
            if rem_after <= 0.0
                st.hit_timer = 0.24
                st.hit_kind = hit_head ? Int32(4) : Int32(3)
                st.ev_hit = st.hit_kind
            else
                st.hit_timer = 0.16
                st.hit_kind = hit_head ? Int32(2) : Int32(1)
                st.ev_hit = st.hit_kind
            end
        end
    end

    @inbounds if st.ammo_mag[widx] == Int32(0) && st.ammo_res[widx] > Int32(0)
        st.reload_dur = weap_reload_time(w, st.perk1)
        st.reload_timer = st.reload_dur
        st.ev_reload = Int32(1)
    end
    return nothing
end

# =============================================================================
# MELEE TACTICAL KNIFE (0.42s cooldown, 0.18s lunge, 2.3m & 45 deg cone, 150 dmg)
# =============================================================================
function _do_player_melee!(st::SnapSimState)::Nothing
    st.melee_timer = 0.42f0
    st.ev_melee = Int32(1)
    st.reload_timer = 0.0
    if st.fire_cd < 0.36; st.fire_cd = 0.36; end

    ox = st.px; oy = st.py + st.eye_h; oz = st.pz
    cp = cos(st.pitch)
    fx = sin(st.yaw) * cp; fy = sin(st.pitch); fz = -cos(st.yaw) * cp

    best_kind = Int32(0)
    best_idx  = Int32(-1)
    best_d    = 2.31
    best_tx   = 0.0; best_tz = 0.0

    # cos(45 deg) = 0.70710678
    cone_cos = 0.70710678

    b = Int32(1)
    while b <= st.active_bot_count
        @inbounds if st.bot_alive[b] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[b])
            tx = st.bot_x[b] - ox; ty = (st.bot_y[b] + 1.15) - oy; tz = st.bot_z[b] - oz
            d = sqrt(tx * tx + ty * ty + tz * tz)
            if d > 0.05 && d <= 2.3 && d < best_d
                dot_v = (fx * tx + fy * ty + fz * tz) / d
                if dot_v >= cone_cos && _has_los(st, ox, oy, oz, st.bot_x[b], st.bot_y[b] + 1.15, st.bot_z[b])
                    best_d = d; best_kind = Int32(1); best_idx = b
                    best_tx = tx; best_tz = tz
                end
            end
        end
        b += Int32(1)
    end

    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds if st.rem_active[r] == Int32(1) && st.rem_hp[r] > 0.0 && (st.rem_flags[r] & Int32(16)) == Int32(0) && _is_hostile_teams(st.mode_id, st.player_team, st.rem_team[r])
            tx = st.rem_x[r] - ox; ty = (st.rem_y[r] + 1.15) - oy; tz = st.rem_z[r] - oz
            d = sqrt(tx * tx + ty * ty + tz * tz)
            if d > 0.05 && d <= 2.3 && d < best_d
                dot_v = (fx * tx + fy * ty + fz * tz) / d
                if dot_v >= cone_cos && _has_los(st, ox, oy, oz, st.rem_x[r], st.rem_y[r] + 1.15, st.rem_z[r])
                    best_d = d; best_kind = Int32(2); best_idx = r
                    best_tx = tx; best_tz = tz
                end
            end
        end
        r += Int32(1)
    end

    if best_kind != Int32(0)
        # 0.18s forward lunge velocity boost toward target
        st.melee_lunge_t = 0.18f0
        hd = sqrt(best_tx * best_tx + best_tz * best_tz)
        if hd > 0.05
            st.vx = (best_tx / hd) * 9.5
            st.vz = (best_tz / hd) * 9.5
        end
        if best_kind == Int32(1)
            @inbounds begin
                st.bot_hp[best_idx] -= 150.0
                st.bot_hit_flash[best_idx] = 0.22
            end
            _award_player_kill!(st, best_idx, false, WEAP_MELEE)
        else
            @inbounds begin
                rslot = st.rem_slot[best_idx] > Int32(0) ? st.rem_slot[best_idx] : best_idx
                st.rem_hit_t[best_idx] = 0.22
            end
            _enqueue_remote_hit!(st, rslot, 150.0, Int32(0), WEAP_MELEE)
            st.hit_timer = 0.24
            st.hit_kind = Int32(3)
            st.ev_hit = Int32(3)
        end
    end
    return nothing
end

# =============================================================================
# FRAG GRENADE & STUN GRENADE (ARC, 0.42 BOUNCE RESTITUTION, WALL-OCCLUDED BLAST)
# =============================================================================
function _step_grenade(
    st::SnapSimState,
    x::Float64, y::Float64, z::Float64,
    vx::Float64, vy::Float64, vz::Float64,
    dt::Float64,
)::Tuple{Float64, Float64, Float64, Float64, Float64, Float64}
    vy -= IW4_GRAVITY * dt
    gr = 0.14; gh = 0.24
    nx = x + vx * dt
    if _collides_world(st, nx, y, z, gr, gh) || snap_abs(nx) > ARENA_LIMIT
        vx = -vx * 0.42
        nx = x
    end
    nz = z + vz * dt
    if _collides_world(st, nx, y, nz, gr, gh) || snap_abs(nz) > ARENA_LIMIT
        vz = -vz * 0.42
        nz = z
    end
    ny = y + vy * dt
    fl = _floor_height_under(st, nx, y + 0.15, nz, gr, 0.20)
    if ny <= fl
        ny = fl
        if vy < -0.6
            vy = -vy * 0.42
            vx *= 0.78
            vz *= 0.78
        else
            vy = 0.0
            vx *= 0.84
            vz *= 0.84
        end
    elseif vy > 0.0 && _collides_world(st, nx, ny, nz, gr, gh)
        vy = -vy * 0.42
        ny = y
    end
    return (nx, ny, nz, vx, vy, vz)
end

function _throw_frag!(st::SnapSimState)::Nothing
    if st.frag_ammo <= Int32(0) || st.frag_active == Int32(1)
        return nothing
    end
    st.frag_ammo -= Int32(1)
    st.frag_active = Int32(1)
    st.frag_fuse = 2.6
    cp = cos(st.pitch)
    fx = sin(st.yaw) * cp; fy = sin(st.pitch); fz = -cos(st.yaw) * cp
    st.frag_x = st.px + fx * 0.45
    st.frag_y = st.py + st.eye_h - 0.10
    st.frag_z = st.pz + fz * 0.45
    st.frag_vx = fx * 18.0
    st.frag_vy = fy * 18.0 + 3.2
    st.frag_vz = fz * 18.0
    return nothing
end

function _throw_stun!(st::SnapSimState)::Nothing
    if st.stun_ammo <= Int32(0) || st.stun_active == Int32(1)
        return nothing
    end
    st.stun_ammo -= Int32(1)
    st.stun_active = Int32(1)
    st.stun_fuse = 1.1
    cp = cos(st.pitch)
    fx = sin(st.yaw) * cp; fy = sin(st.pitch); fz = -cos(st.yaw) * cp
    st.stun_x = st.px + fx * 0.45
    st.stun_y = st.py + st.eye_h - 0.10
    st.stun_z = st.pz + fz * 0.45
    st.stun_vx = fx * 20.0
    st.stun_vy = fy * 20.0 + 2.6
    st.stun_vz = fz * 20.0
    return nothing
end

function _detonate_frag!(st::SnapSimState)::Nothing
    fx = st.frag_x; fy = st.frag_y; fz = st.frag_z
    st.frag_active = Int32(0)
    st.ev_frag_boom = Int32(1)
    st.frag_boom_x = fx; st.frag_boom_y = fy; st.frag_boom_z = fz

    b = Int32(1)
    while b <= st.active_bot_count
        @inbounds if st.bot_alive[b] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[b])
            bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
            d = sqrt((bx - fx) * (bx - fx) + (by + 0.9 - fy) * (by + 0.9 - fy) + (bz - fz) * (bz - fz))
            if d < 6.5 && _has_los(st, fx, fy + 0.25, fz, bx, by + 0.95, bz)
                dmg = 190.0 * (1.0 - d / 6.5)
                @inbounds begin
                    st.bot_hp[b] -= dmg
                    st.bot_hit_flash[b] = 0.22
                    rem = st.bot_hp[b]
                end
                if rem <= 0.0
                    _award_player_kill!(st, b, false, WEAP_FRAG)
                else
                    _alert_bot_from_damage!(st, b, fx, fz)
                    st.hit_timer = 0.18; st.hit_kind = Int32(1); st.ev_hit = Int32(1)
                end
            end
        end
        b += Int32(1)
    end

    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds if st.rem_active[r] == Int32(1) && st.rem_hp[r] > 0.0 && (st.rem_flags[r] & Int32(16)) == Int32(0) && _is_hostile_teams(st.mode_id, st.player_team, st.rem_team[r])
            rx = st.rem_x[r]; ry = st.rem_y[r]; rz = st.rem_z[r]
            d = sqrt((rx - fx) * (rx - fx) + (ry + 0.9 - fy) * (ry + 0.9 - fy) + (rz - fz) * (rz - fz))
            if d < 6.5 && _has_los(st, fx, fy + 0.25, fz, rx, ry + 0.95, rz)
                dmg = 190.0 * (1.0 - d / 6.5)
                @inbounds rslot = st.rem_slot[r] > Int32(0) ? st.rem_slot[r] : r
                _enqueue_remote_hit!(st, rslot, dmg, Int32(0), WEAP_FRAG)
                @inbounds st.rem_hit_t[r] = 0.22
                st.hit_timer = 0.18; st.hit_kind = Int32(1); st.ev_hit = Int32(1)
            end
        end
        r += Int32(1)
    end

    # Wall-occluded self splash damage
    if st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0
        pd = sqrt((st.px - fx) * (st.px - fx) + (st.py + 0.9 - fy) * (st.py + 0.9 - fy) + (st.pz - fz) * (st.pz - fz))
        if pd < 5.5 && _has_los(st, fx, fy + 0.25, fz, st.px, st.py + 0.95, st.pz)
            sdmg = 120.0 * (1.0 - pd / 5.5)
            _damage_player!(st, sdmg, fx, fz, Int32(0), WEAP_FRAG, false)
        end
    end
    return nothing
end

function _detonate_stun!(st::SnapSimState)::Nothing
    sx = st.stun_x; sy = st.stun_y; sz = st.stun_z
    st.stun_active = Int32(0)
    st.ev_stun_boom = Int32(1)
    st.stun_boom_x = sx; st.stun_boom_y = sy; st.stun_boom_z = sz

    b = Int32(1)
    while b <= st.active_bot_count
        @inbounds if st.bot_alive[b] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[b])
            bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
            d = sqrt((bx - sx) * (bx - sx) + (by + 0.9 - sy) * (by + 0.9 - sy) + (bz - sz) * (bz - sz))
            if d < 8.5 && _has_los(st, sx, sy + 0.25, sz, bx, by + 0.95, bz)
                @inbounds begin
                    st.bot_stun_t[b] = 3.5
                    st.bot_hit_flash[b] = 0.20
                end
                st.hit_timer = 0.16; st.hit_kind = Int32(1); st.ev_hit = Int32(1)
            end
        end
        b += Int32(1)
    end

    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds if st.rem_active[r] == Int32(1) && st.rem_hp[r] > 0.0 && (st.rem_flags[r] & Int32(16)) == Int32(0) && _is_hostile_teams(st.mode_id, st.player_team, st.rem_team[r])
            rx = st.rem_x[r]; ry = st.rem_y[r]; rz = st.rem_z[r]
            d = sqrt((rx - sx) * (rx - sx) + (ry + 0.9 - sy) * (ry + 0.9 - sy) + (rz - sz) * (rz - sz))
            if d < 8.5 && _has_los(st, sx, sy + 0.25, sz, rx, ry + 0.95, rz)
                @inbounds st.rem_hit_t[r] = 0.20
                st.hit_timer = 0.16; st.hit_kind = Int32(1); st.ev_hit = Int32(1)
            end
        end
        r += Int32(1)
    end

    # Self-stun flash & speed damp if player caught close
    if st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0
        pd = sqrt((st.px - sx) * (st.px - sx) + (st.py + 0.9 - sy) * (st.py + 0.9 - sy) + (st.pz - sz) * (st.pz - sz))
        if pd < 6.5 && _has_los(st, sx, sy + 0.25, sz, st.px, st.py + 0.95, st.pz)
            dur = Float32(2.4 * (1.0 - pd / 6.5))
            if dur > st.player_stun_t
                st.player_stun_t = dur
            end
        end
    end
    return nothing
end

function _tick_grenades!(st::SnapSimState, dt::Float64)::Nothing
    if st.frag_active == Int32(1)
        nx, ny, nz, nvx, nvy, nvz = _step_grenade(st, st.frag_x, st.frag_y, st.frag_z, st.frag_vx, st.frag_vy, st.frag_vz, dt)
        st.frag_x = nx; st.frag_y = ny; st.frag_z = nz
        st.frag_vx = nvx; st.frag_vy = nvy; st.frag_vz = nvz
        st.frag_fuse -= dt
        if st.frag_fuse <= 0.0
            _detonate_frag!(st)
        end
    end
    if st.stun_active == Int32(1)
        nx, ny, nz, nvx, nvy, nvz = _step_grenade(st, st.stun_x, st.stun_y, st.stun_z, st.stun_vx, st.stun_vy, st.stun_vz, dt)
        st.stun_x = nx; st.stun_y = ny; st.stun_z = nz
        st.stun_vx = nvx; st.stun_vy = nvy; st.stun_vz = nvz
        st.stun_fuse -= dt
        if st.stun_fuse <= 0.0
            _detonate_stun!(st)
        end
    end
    return nothing
end

# =============================================================================
# PRECISION AIRSTRIKE (5-KILL) & HARRIER / ATTACK CHOPPER (7-KILL)
# =============================================================================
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
    while i <= st.active_bot_count
        @inbounds if st.bot_alive[i] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[i])
            ix = st.bot_x[i]; iz = st.bot_z[i]
            cnt = Int32(0)
            j = Int32(1)
            while j <= st.active_bot_count
                @inbounds if st.bot_alive[j] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[j])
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

    b = Int32(1)
    while b <= st.active_bot_count
        @inbounds if st.bot_alive[b] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[b])
            ex = st.bot_x[b]; ey = st.bot_y[b]; ez = st.bot_z[b]
            dx = ex - bx; dz = ez - bz
            hd = sqrt(dx * dx + dz * dz)
            if hd < 7.8
                t_sky = world_raycast(st, ex, ey + 1.55, ez, 0.0, 1.0, 0.0, 26.0)
                if t_sky >= 25.5
                    dmg = (1.0 - hd / 7.8) * 180.0 + 45.0
                    @inbounds begin
                        st.bot_hp[b] -= dmg
                        st.bot_hit_flash[b] = 0.22
                        rem = st.bot_hp[b]
                    end
                    if rem <= 0.0
                        _award_player_kill!(st, b, false, WEAP_STRIKE)
                    end
                end
            end
        end
        b += Int32(1)
    end

    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds if st.rem_active[r] == Int32(1) && st.rem_hp[r] > 0.0 && (st.rem_flags[r] & Int32(16)) == Int32(0) && _is_hostile_teams(st.mode_id, st.player_team, st.rem_team[r])
            ex = st.rem_x[r]; ey = st.rem_y[r]; ez = st.rem_z[r]
            dx = ex - bx; dz = ez - bz
            hd = sqrt(dx * dx + dz * dz)
            if hd < 7.8
                t_sky = world_raycast(st, ex, ey + 1.55, ez, 0.0, 1.0, 0.0, 26.0)
                if t_sky >= 25.5
                    dmg = (1.0 - hd / 7.8) * 180.0 + 45.0
                    @inbounds rslot = st.rem_slot[r] > Int32(0) ? st.rem_slot[r] : r
                    _enqueue_remote_hit!(st, rslot, dmg, Int32(0), WEAP_STRIKE)
                    @inbounds st.rem_hit_t[r] = 0.22
                    st.hit_timer = 0.20; st.hit_kind = Int32(1); st.ev_hit = Int32(1)
                end
            end
        end
        r += Int32(1)
    end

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
                _damage_player!(st, sdmg, bx, bz, Int32(0), WEAP_STRIKE, false)
            end
        end
    end
    return nothing
end

function _call_harrier!(st::SnapSimState)::Nothing
    st.streak_harrier_ready = Int32(0)
    st.harrier_timer = 22.0f0
    st.harrier_y = 16.5
    st.harrier_fire_t = 0.45f0
    st.ev_streak = Int32(6)
    return nothing
end

function _tick_harrier!(st::SnapSimState, dt::Float64)::Nothing
    if st.harrier_timer <= 0.0f0
        return nothing
    end
    dt32 = Float32(dt)
    st.harrier_timer = st.harrier_timer > dt32 ? st.harrier_timer - dt32 : 0.0f0
    st.harrier_angle += 0.55 * dt
    st.harrier_x = cos(st.harrier_angle) * 9.5
    st.harrier_y = 16.5
    st.harrier_z = sin(st.harrier_angle) * 9.5
    st.harrier_yaw = snap_wrap_angle(atan(-sin(st.harrier_angle), -cos(st.harrier_angle)))

    if st.harrier_fire_t > 0.0f0
        st.harrier_fire_t = st.harrier_fire_t > dt32 ? st.harrier_fire_t - dt32 : 0.0f0
    end

    # Acquire closest sky-exposed hostile bot
    best_b = Int32(-1)
    best_d2 = 1.0e12
    hx = st.harrier_x; hy = st.harrier_y; hz = st.harrier_z
    b = Int32(1)
    while b <= st.active_bot_count
        @inbounds if st.bot_alive[b] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[b])
            bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
            d2 = (bx - hx) * (bx - hx) + (bz - hz) * (bz - hz)
            if d2 < best_d2 && _has_los(st, hx, hy - 0.6, hz, bx, by + 1.35, bz)
                best_d2 = d2
                best_b = b
            end
        end
        b += Int32(1)
    end

    best_r = Int32(-1)
    r_h = Int32(1)
    while r_h <= MAX_REMOTES
        @inbounds if st.rem_active[r_h] == Int32(1) && st.rem_hp[r_h] > 0.0 && (st.rem_flags[r_h] & Int32(16)) == Int32(0) && _is_hostile_teams(st.mode_id, st.player_team, st.rem_team[r_h])
            rx = st.rem_x[r_h]; ry = st.rem_y[r_h]; rz = st.rem_z[r_h]
            d2 = (rx - hx) * (rx - hx) + (rz - hz) * (rz - hz)
            if d2 < best_d2 && _has_los(st, hx, hy - 0.6, hz, rx, ry + 1.35, rz)
                best_d2 = d2; best_b = Int32(-1); best_r = r_h
            end
        end
        r_h += Int32(1)
    end

    if best_r > Int32(0)
        @inbounds begin
            tx = st.rem_x[best_r]; ty = st.rem_y[best_r] + 1.1; tz = st.rem_z[best_r]
        end
        st.harrier_yaw = atan(tx - hx, -(tz - hz))
        if st.harrier_fire_t <= 0.0f0
            st.harrier_fire_t = 0.42f0
            st.ev_harrier_shot = Int32(1)
            st.harrier_tx = tx; st.harrier_ty = ty; st.harrier_tz = tz
            _push_tracer!(st, hx, hy - 0.5, hz, tx, ty, tz, 0.22, Int32(3))
            @inbounds rslot = st.rem_slot[best_r] > Int32(0) ? st.rem_slot[best_r] : best_r
            _enqueue_remote_hit!(st, rslot, 42.0, Int32(0), WEAP_HARRIER)
            @inbounds st.rem_hit_t[best_r] = 0.16
            st.hit_timer = 0.16; st.hit_kind = Int32(1); st.ev_hit = Int32(1)
        end
    elseif best_b > Int32(0)
        @inbounds begin
            tx = st.bot_x[best_b]; ty = st.bot_y[best_b] + 1.1; tz = st.bot_z[best_b]
        end
        st.harrier_yaw = atan(tx - hx, -(tz - hz))
        if st.harrier_fire_t <= 0.0f0
            st.harrier_fire_t = 0.42f0
            st.ev_harrier_shot = Int32(1)
            st.harrier_tx = tx; st.harrier_ty = ty; st.harrier_tz = tz
            _push_tracer!(st, hx, hy - 0.5, hz, tx, ty, tz, 0.24, Int32(3))
            @inbounds begin
                st.bot_hp[best_b] -= 55.0
                st.bot_hit_flash[best_b] = 0.20
                rem = st.bot_hp[best_b]
            end
            if rem <= 0.0
                _award_player_kill!(st, best_b, false, WEAP_HARRIER)
            else
                st.hit_timer = 0.16; st.hit_kind = Int32(1); st.ev_hit = Int32(1)
            end
        end
    end
    return nothing
end

# =============================================================================
# RADIAL EXPANDING SONAR UAV (100% ROTATION-INVARIANT AT ANY CAMERA YAW)
# =============================================================================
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

    px = st.px; pz = st.pz
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds begin
            st.bot_fire_ping[b] = st.bot_fire_ping[b] > dt ? st.bot_fire_ping[b] - dt : 0.0
            st.bot_uav_age[b] = st.bot_uav_age[b] < 99.0 ? st.bot_uav_age[b] + dt : 99.0
            if uav_active && b <= st.active_bot_count && st.bot_alive[b] == Int32(1)
                dist_xz = sqrt((st.bot_x[b] - px) * (st.bot_x[b] - px) + (st.bot_z[b] - pz) * (st.bot_z[b] - pz))
                r_norm = snap_clamp(dist_xz / IW4_UAV_SONAR_RANGE, 0.0, 0.9999)
                crossed = wrapped ? (r_norm >= prev_phase || r_norm <= st.uav_sweep_phase) : (r_norm >= prev_phase && r_norm <= st.uav_sweep_phase)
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

# =============================================================================
# DOMINATION FLAGS (3 FLAGS A/B/C, CAPTURE PROGRESS -1..+1, +1 SCORE PER 2.5s)
# =============================================================================
function _tick_domination!(st::SnapSimState, dt::Float64)::Nothing
    if st.mode_id != MODE_DOM || st.mode != Int32(1) || st.kc_active == Int32(1)
        return nothing
    end
    dt32 = Float32(dt)
    f = Int32(1)
    while f <= SNAP_NUM_FLAGS
        @inbounds begin
            fx = st.flag_x[f]; fy = st.flag_y[f]; fz = st.flag_z[f]
            owner = st.flag_owner[f]
            prog  = st.flag_prog[f]
        end
        cnt_a = Int32(0)
        cnt_b = Int32(0)

        if st.hp > 0.0 && st.respawn_timer <= 0.0
            d2 = (st.px - fx) * (st.px - fx) + (st.pz - fz) * (st.pz - fz)
            if d2 <= 10.24 && snap_abs(st.py - fy) < 2.2
                if st.player_team == Int32(1); cnt_a += Int32(1); else; cnt_b += Int32(1); end
            end
        end

        b = Int32(1)
        while b <= st.active_bot_count
            @inbounds if st.bot_alive[b] == Int32(1)
                d2 = (st.bot_x[b] - fx) * (st.bot_x[b] - fx) + (st.bot_z[b] - fz) * (st.bot_z[b] - fz)
                if d2 <= 10.24 && snap_abs(st.bot_y[b] - fy) < 2.2
                    if st.bot_team[b] == Int32(1); cnt_a += Int32(1); else; cnt_b += Int32(1); end
                end
            end
            b += Int32(1)
        end

        r = Int32(1)
        while r <= MAX_REMOTES
            @inbounds if st.rem_active[r] == Int32(1) && st.rem_hp[r] > 0.0 && (st.rem_flags[r] & Int32(16)) == Int32(0)
                d2 = (st.rem_x[r] - fx) * (st.rem_x[r] - fx) + (st.rem_z[r] - fz) * (st.rem_z[r] - fz)
                if d2 <= 10.24 && snap_abs(st.rem_y[r] - fy) < 2.2
                    if st.rem_team[r] == Int32(1); cnt_a += Int32(1); else; cnt_b += Int32(1); end
                end
            end
            r += Int32(1)
        end

        if cnt_a > Int32(0) && cnt_b == Int32(0)
            rate = 0.25f0 * (1.0f0 + 0.35f0 * Float32(cnt_a - Int32(1))) * dt32
            prog += rate
            if prog >= 1.0f0
                prog = 1.0f0
                owner = Int32(1)
            elseif owner == Int32(2) && prog >= 0.0f0
                owner = Int32(0)
            end
        elseif cnt_b > Int32(0) && cnt_a == Int32(0)
            rate = 0.25f0 * (1.0f0 + 0.35f0 * Float32(cnt_b - Int32(1))) * dt32
            prog -= rate
            if prog <= -1.0f0
                prog = -1.0f0
                owner = Int32(2)
            elseif owner == Int32(1) && prog <= 0.0f0
                owner = Int32(0)
            end
        elseif cnt_a == Int32(0) && cnt_b == Int32(0)
            # Slowly stabilize toward current owner state
            target_p = owner == Int32(1) ? 1.0f0 : (owner == Int32(2) ? -1.0f0 : 0.0f0)
            step_p = 0.08f0 * dt32
            if prog < target_p
                prog = prog + step_p > target_p ? target_p : prog + step_p
            elseif prog > target_p
                prog = prog - step_p < target_p ? target_p : prog - step_p
            end
        end

        @inbounds begin
            st.flag_owner[f] = owner
            st.flag_prog[f]  = prog
        end
        f += Int32(1)
    end

    st.dom_score_accum += dt
    while st.dom_score_accum >= 2.5
        st.dom_score_accum -= 2.5
        fi = Int32(1)
        while fi <= SNAP_NUM_FLAGS
            @inbounds ow = st.flag_owner[fi]
            if ow == Int32(1)
                st.team_score_a += Int32(1)
            elseif ow == Int32(2)
                st.team_score_b += Int32(1)
            end
            fi += Int32(1)
        end
        if st.team_score_a >= st.score_limit || st.team_score_b >= st.score_limit
            _trigger_final_killcam!(st, Int32(0), Int32(1), st.weapon)
            break
        end
    end
    return nothing
end

# =============================================================================
# SMART TACTICAL BOT AI (FLOYD-WARSHALL, 125-DEG FOV, HEARING, LOADOUTS, SHELTER)
# =============================================================================
function _tick_bots!(st::SnapSimState, dt::Float64)::Nothing
    can_shoot_player = (st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0)
    plr_col_h = st.stance == STANCE_PRONE ? PLR_PRONE_H : (st.stance == STANCE_CROUCH ? PLR_CROUCH_H : PLR_STAND_H)
    plr_hspd = sqrt(st.vx * st.vx + st.vz * st.vz)
    plr_audible = can_shoot_player && st.grounded == Int32(1) && st.perk3 != Int32(1) && plr_hspd > 1.2
    plr_hear_r = st.sprinting == Int32(1) ? 9.5 : 5.5
    strike_active = (st.strike_timer > 0.0 || st.strike_blasts_left > Int32(0))

    b = Int32(1)
    while b <= st.active_bot_count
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
            bteam = st.bot_team[b]
            bw = st.bot_weap[b]
            st.bot_hit_flash[b] = st.bot_hit_flash[b] > dt ? st.bot_hit_flash[b] - dt : 0.0
            st.bot_fire_cd[b] = st.bot_fire_cd[b] > dt ? st.bot_fire_cd[b] - dt : 0.0
            st.bot_stun_t[b] = st.bot_stun_t[b] > dt ? st.bot_stun_t[b] - dt : 0.0
            st.bot_alert_t[b] = st.bot_alert_t[b] > dt ? st.bot_alert_t[b] - dt : 0.0
            if st.bot_reload_t[b] > 0.0
                st.bot_reload_t[b] -= dt
                if st.bot_reload_t[b] <= 0.0
                    st.bot_reload_t[b] = 0.0
                    st.bot_ammo[b] = _bot_weapon_mag(bw)
                end
            end
            st.bot_strafe_t[b] -= dt
            if st.bot_strafe_t[b] <= 0.0
                u, nr = snap_rand01(st.rng); st.rng = nr
                st.bot_strafe[b] = u > 0.5 ? 1.0 : -1.0
                st.bot_strafe_t[b] = 0.7 + u * 1.1
            end
            prev_tgt = st.bot_target[b]
            cur_yaw = st.bot_yaw[b]
            stunned = st.bot_stun_t[b] > 0.0
        end

        # Footstep hearing check (disabled if player has Ninja perk3 == 1!)
        if plr_audible && _is_hostile_teams(st.mode_id, bteam, st.player_team)
            hdx = st.px - bx; hdz = st.pz - bz
            if (hdx * hdx + hdz * hdz) <= (plr_hear_r * plr_hear_r)
                @inbounds begin
                    st.bot_alert_t[b] = 1.6
                    st.bot_alert_x[b] = st.px
                    st.bot_alert_z[b] = st.pz
                end
            end
        end

        # Evaluate hostile targets within 125-degree forward FOV cone (dot > 0.45) OR already engaged/alerted/very close
        bfwd_x = sin(cur_yaw); bfwd_z = -cos(cur_yaw)
        @inbounds alerted = st.bot_alert_t[b] > 0.0
        best_tgt = Int32(-1)
        best_score = 1.0e9
        best_tx = 0.0; best_ty = 0.0; best_tz = 0.0
        best_dist = 999.0

        # Candidate 0: Player
        if can_shoot_player && _is_hostile_teams(st.mode_id, bteam, st.player_team)
            to_x = st.px - bx
            to_y = (st.py + st.eye_h - 0.14) - (by + 1.44)
            to_z = st.pz - bz
            d = sqrt(to_x * to_x + to_y * to_y + to_z * to_z)
            if d > 0.25 && d < 36.0
                hd = sqrt(to_x * to_x + to_z * to_z)
                fdot = hd > 0.01 ? ((bfwd_x * to_x + bfwd_z * to_z) / hd) : 1.0
                in_fov = (fdot > 0.45) || (prev_tgt == Int32(0)) || (d < 2.2) || alerted
                if in_fov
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
        end

        # Candidates 1..active_bot_count: Hostile bots
        k = Int32(1)
        while k <= st.active_bot_count
            if k != b
                @inbounds if st.bot_alive[k] == Int32(1) && _is_hostile_teams(st.mode_id, bteam, st.bot_team[k])
                    to_x = st.bot_x[k] - bx
                    to_y = (st.bot_y[k] + 1.22) - (by + 1.44)
                    to_z = st.bot_z[k] - bz
                    d = sqrt(to_x * to_x + to_y * to_y + to_z * to_z)
                    if d > 0.25 && d < 36.0
                        hd = sqrt(to_x * to_x + to_z * to_z)
                        fdot = hd > 0.01 ? ((bfwd_x * to_x + bfwd_z * to_z) / hd) : 1.0
                        @inbounds fired_recently = st.bot_fire_ping[k] > 0.5
                        in_fov = (fdot > 0.45) || (prev_tgt == k) || (d < 3.0) || fired_recently
                        if in_fov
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
            end
            k += Int32(1)
        end

        # Candidates 100+r: Hostile remote human players
        rr = Int32(1)
        while rr <= MAX_REMOTES
            @inbounds if st.rem_active[rr] == Int32(1) && st.rem_hp[rr] > 0.0 && (st.rem_flags[rr] & Int32(16)) == Int32(0) && _is_hostile_teams(st.mode_id, bteam, st.rem_team[rr])
                to_x = st.rem_x[rr] - bx
                to_y = (st.rem_y[rr] + 1.22) - (by + 1.44)
                to_z = st.rem_z[rr] - bz
                d = sqrt(to_x * to_x + to_y * to_y + to_z * to_z)
                if d > 0.25 && d < 36.0
                    hd = sqrt(to_x * to_x + to_z * to_z)
                    fdot = hd > 0.01 ? ((bfwd_x * to_x + bfwd_z * to_z) / hd) : 1.0
                    in_fov = (fdot > 0.45) || (prev_tgt == Int32(100) + rr) || (d < 3.5) || (st.rem_fire_t[rr] > 0.0)
                    if in_fov
                        invd = 1.0 / d
                        tw = world_raycast(st, bx, by + 1.44, bz, to_x * invd, to_y * invd, to_z * invd, d)
                        if tw >= d - 0.45
                            sc = prev_tgt == Int32(100) + rr ? (d - 2.0) : d
                            if sc < best_score
                                best_score = sc; best_tgt = Int32(100) + rr
                                best_tx = to_x; best_ty = to_y; best_tz = to_z; best_dist = d
                            end
                        end
                    end
                end
            end
            rr += Int32(1)
        end

        @inbounds st.bot_target[b] = best_tgt

        # Tactical Goal Selection via Floyd-Warshall shortest paths:
        # Priority 1: Seek indoor airstrike shelter when airstrike is inbound!
        if strike_active && st.bot_on_ladder[b] == Int32(0)
            t_sky_b = world_raycast(st, bx, by + 1.55, bz, 0.0, 1.0, 0.0, 26.0)
            if t_sky_b >= 25.5
                cur_w = _nearest_wp(st, bx, by, bz)
                sw = _nearest_sheltered_wp(st, cur_w)
                if sw >= Int32(1)
                    @inbounds begin
                        st.bot_goal_wp[b] = sw
                        st.bot_wp[b] = nav_next_hop(st, cur_w, sw)
                    end
                end
            end
        elseif st.ev_shot > Int32(0) && best_tgt < Int32(0) && st.bot_on_ladder[b] == Int32(0) && _is_hostile_teams(st.mode_id, bteam, st.player_team)
            # Priority 2: Gunfire awareness via Floyd-Warshall multi-hop path
            pdx = st.px - bx; pdz = st.pz - bz
            if (pdx * pdx + pdz * pdz) < 676.0
                cur_w = _nearest_wp(st, bx, by, bz)
                goal_w = _nearest_wp(st, st.px, st.py, st.pz)
                @inbounds begin
                    st.bot_goal_wp[b] = goal_w
                    st.bot_wp[b] = nav_next_hop(st, cur_w, goal_w)
                    st.bot_alert_t[b] = 2.0
                    st.bot_alert_x[b] = st.px
                    st.bot_alert_z[b] = st.pz
                end
            end
        elseif st.mode_id == MODE_DOM && best_tgt < Int32(0) && st.bot_on_ladder[b] == Int32(0)
            # Priority 3: Domination objective capture pathing via Floyd-Warshall
            @inbounds cur_goal = st.bot_goal_wp[b]
            best_f = Int32(0); best_fd2 = 1.0e12
            fi = Int32(1)
            while fi <= SNAP_NUM_FLAGS
                @inbounds if st.flag_owner[fi] != bteam
                    fd2 = (st.flag_x[fi] - bx) * (st.flag_x[fi] - bx) + (st.flag_z[fi] - bz) * (st.flag_z[fi] - bz)
                    if fd2 < best_fd2
                        best_fd2 = fd2; best_f = fi
                    end
                end
                fi += Int32(1)
            end
            if best_f >= Int32(1)
                @inbounds fw = _nearest_wp(st, st.flag_x[best_f], st.flag_y[best_f], st.flag_z[best_f])
                if fw != cur_goal
                    cur_w = _nearest_wp(st, bx, by, bz)
                    @inbounds begin
                        st.bot_goal_wp[b] = fw
                        st.bot_wp[b] = nav_next_hop(st, cur_w, fw)
                    end
                end
            end
        end

        @inbounds wp = st.bot_wp[b]
        @inbounds begin
            wtx = st.wp_x[wp]; wty = st.wp_y[wp]; wtz = st.wp_z[wp]
            wlad = st.wp_ladder[wp]
        end

        # Ladder navigation for bots climbing up/down central tower (Oil Yard)
        need_ladder = (wlad > Int32(0) && snap_abs(wty - by) > 1.2)
        if need_ladder || st.bot_on_ladder[b] == Int32(1)
            lad_x = wlad == Int32(2) ? 3.56 : 0.0
            lad_z = wlad == Int32(2) ? 1.60 : 3.56
            ldx = lad_x - bx; ldz = lad_z - bz
            ld = sqrt(ldx * ldx + ldz * ldz)
            if st.bot_on_ladder[b] == Int32(0) && ld > 0.65
                invl = 1.0 / ld
                spd = IW4_G_SPEED * (stunned ? 0.30 : 0.90)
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
                @inbounds st.bot_on_ladder[b] = Int32(1)
                dir_y = wty > by ? 1.0 : -1.0
                climb_spd = stunned ? 1.4 : 3.65
                ny = by + dir_y * climb_spd * dt
                nx = snap_lerp(bx, lad_x, snap_clamp(10.0 * dt, 0.0, 1.0))
                nz = snap_lerp(bz, lad_z, snap_clamp(10.0 * dt, 0.0, 1.0))
                reached = (dir_y > 0.0 && ny >= wty - 0.10) || (dir_y < 0.0 && ny <= wty + 0.10)
                if reached
                    nx = wtx; ny = wty; nz = wtz
                    @inbounds begin
                        st.bot_on_ladder[b] = Int32(0)
                        st.bot_vy[b] = 0.0
                        prev_w = st.bot_prev_wp[b]
                        st.bot_prev_wp[b] = wp
                        gwp = st.bot_goal_wp[b]
                        if gwp >= Int32(1) && gwp != wp
                            st.bot_wp[b] = nav_next_hop(st, wp, gwp)
                        else
                            nwp = _pick_next_nav_wp(st, wp, prev_w)
                            st.bot_wp[b] = nwp
                            st.bot_goal_wp[b] = nwp
                        end
                    end
                end
                @inbounds begin
                    st.bot_x[b] = nx; st.bot_y[b] = ny; st.bot_z[b] = nz
                    st.bot_vy[b] = 0.0
                    st.bot_anim[b] += climb_spd * dt * 2.4
                end
            end
            b += Int32(1)
            continue
        end

        move_dx = 0.0; move_dz = 0.0
        spd_mult = stunned ? 0.30 : 1.0
        turn_mult = stunned ? 0.25 : 1.0

        if best_tgt >= Int32(0)
            target_yaw = atan(best_tx, -best_tz)
            dyaw_b = snap_wrap_angle(target_yaw - cur_yaw)
            max_turn = 9.5 * turn_mult * dt
            @inbounds st.bot_yaw[b] = cur_yaw + snap_clamp(dyaw_b, -max_turn, max_turn)
            @inbounds sdir = st.bot_strafe[b]
            rx = cos(target_yaw); rz = sin(target_yaw)
            fx = sin(target_yaw); fz = -cos(target_yaw)
            push_f = best_dist > 15.0 ? 0.58 : (best_dist < 6.5 ? -0.48 : 0.0)
            spd = IW4_G_SPEED * 0.80 * spd_mult
            move_dx = (rx * sdir * 0.88 + fx * push_f) * spd * dt
            move_dz = (rz * sdir * 0.88 + fz * push_f) * spd * dt

            @inbounds st.bot_react[b] -= dt
            @inbounds if st.bot_react[b] <= 0.0 && st.bot_fire_cd[b] <= 0.0 && st.bot_reload_t[b] <= 0.0
                # Distinct bot loadout fire rate, damage, accuracy & magazine reload!
                fire_cd_w = bw == WEAP_SNIPER ? 1.15 : (bw == WEAP_SMG ? 0.21 : 0.24)
                if stunned; fire_cd_w *= 1.8; end
                st.bot_fire_cd[b] = fire_cd_w
                st.bot_fire_ping[b] = 1.8
                st.ev_bot_shot = b
                st.bot_ammo[b] -= Int32(1)
                if st.bot_ammo[b] <= Int32(0)
                    st.bot_reload_t[b] = bw == WEAP_SNIPER ? 2.8 : (bw == WEAP_SMG ? 2.2 : 2.0)
                end

                u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); u3, r3 = snap_rand01(r2); st.rng = r3
                inacc = (bw == WEAP_SNIPER ? 0.028 : (bw == WEAP_SMG ? 0.062 : 0.052)) * (stunned ? 2.6 : 1.0)
                invd = 1.0 / best_dist
                raw_x = best_tx * invd + (u1 - 0.5) * inacc
                raw_y = best_ty * invd + (u2 - 0.5) * inacc * 0.65
                raw_z = best_tz * invd + (u3 - 0.5) * inacc
                rlen = sqrt(raw_x * raw_x + raw_y * raw_y + raw_z * raw_z)
                bdx = raw_x / rlen; bdy = raw_y / rlen; bdz = raw_z / rlen

                @inbounds byaw_s = st.bot_yaw[b]
                ox = bx + sin(byaw_s) * 0.48 + cos(byaw_s) * 0.20
                oy = by + 1.24
                oz = bz - cos(byaw_s) * 0.48 + sin(byaw_s) * 0.20
                wall_t = world_raycast(st, ox, oy, oz, bdx, bdy, bdz, 60.0)
                hit_t = wall_t
                hit_ent = Int32(-1)

                if can_shoot_player && _is_hostile_teams(st.mode_id, bteam, st.player_team)
                    tp = ray_aabb_t(ox, oy, oz, bdx, bdy, bdz, st.px, st.py + plr_col_h * 0.5, st.pz, PLR_RADIUS * 1.05, plr_col_h * 0.5, PLR_RADIUS * 1.05, hit_t)
                    if tp >= 0.0 && tp < hit_t
                        hit_t = tp; hit_ent = Int32(0)
                    end
                end

                v = Int32(1)
                while v <= st.active_bot_count
                    if v != b
                        @inbounds if st.bot_alive[v] == Int32(1) && _is_hostile_teams(st.mode_id, bteam, st.bot_team[v])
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
                    pdmg = bw == WEAP_SNIPER ? 52.0 : (bw == WEAP_SMG ? 17.0 : 15.0)
                    _damage_player!(st, pdmg, bx, bz, b, bw, true)
                elseif hit_ent >= Int32(1)
                    bdmg = bw == WEAP_SNIPER ? 75.0 : (bw == WEAP_SMG ? 26.0 : 24.0)
                    @inbounds begin
                        st.bot_hp[hit_ent] -= bdmg
                        st.bot_hit_flash[hit_ent] = 0.16
                        rem_hp = st.bot_hp[hit_ent]
                    end
                    if rem_hp <= 0.0
                        @inbounds begin
                            st.bot_alive[hit_ent] = Int32(0)
                            st.bot_respawn[hit_ent] = 2.6
                            st.bot_deaths[hit_ent] += Int32(1)
                            st.bot_on_ladder[hit_ent] = Int32(0)
                            st.bot_stun_t[hit_ent] = 0.0
                            st.bot_kills[b] += Int32(1)
                            bkills = st.bot_kills[b]
                        end
                        st.bot_kill_killer = b
                        st.bot_kill_victim = hit_ent
                        _push_killfeed!(st, b, hit_ent, bw, Int32(0))
                        if st.mode_id == MODE_TDM
                            if bteam == Int32(1); st.team_score_a += Int32(1); else; st.team_score_b += Int32(1); end
                            if st.team_score_a >= st.score_limit || st.team_score_b >= st.score_limit
                                _trigger_final_killcam!(st, b, hit_ent, bw)
                            end
                        elseif st.mode_id == MODE_FFA || st.mode_id == MODE_1V1
                            if bkills >= st.score_limit
                                _trigger_final_killcam!(st, b, hit_ent, bw)
                            end
                        end
                    else
                        _alert_bot_from_damage!(st, hit_ent, bx, bz)
                    end
                end
            end
        else
            @inbounds st.bot_react[b] = 0.24
            dx = wtx - bx; dz = wtz - bz
            dist = sqrt(dx * dx + dz * dz)
            if dist < 1.35 && snap_abs(wty - by) < 1.0
                @inbounds begin
                    prev_w = st.bot_prev_wp[b]
                    gwp = st.bot_goal_wp[b]
                    st.bot_prev_wp[b] = wp
                    st.bot_stuck_t[b] = 0.0
                end
                if gwp >= Int32(1) && gwp != wp
                    nwp = nav_next_hop(st, wp, gwp)
                    @inbounds st.bot_wp[b] = nwp
                else
                    nwp = _pick_next_nav_wp(st, wp, prev_w)
                    @inbounds begin
                        st.bot_wp[b] = nwp
                        st.bot_goal_wp[b] = nwp
                    end
                end
            elseif dist > 0.01
                invd = 1.0 / dist
                spd = IW4_G_SPEED * 0.90 * spd_mult
                move_dx = dx * invd * spd * dt
                move_dz = dz * invd * spd * dt
                if alerted
                    @inbounds want_y = atan(st.bot_alert_x[b] - bx, -(st.bot_alert_z[b] - bz))
                    @inbounds st.bot_yaw[b] = cur_yaw + snap_clamp(snap_wrap_angle(want_y - cur_yaw), -11.0 * turn_mult * dt, 11.0 * turn_mult * dt)
                else
                    want_y = atan(dx, -dz)
                    @inbounds st.bot_yaw[b] = cur_yaw + snap_clamp(snap_wrap_angle(want_y - cur_yaw), -7.5 * turn_mult * dt, 7.5 * turn_mult * dt)
                end
            elseif alerted
                @inbounds want_y = atan(st.bot_alert_x[b] - bx, -(st.bot_alert_z[b] - bz))
                @inbounds st.bot_yaw[b] = cur_yaw + snap_clamp(snap_wrap_angle(want_y - cur_yaw), -11.0 * turn_mult * dt, 11.0 * turn_mult * dt)
            end
        end

        # Bot-to-bot separation steering
        sep_x = 0.0; sep_z = 0.0
        s = Int32(1)
        while s <= st.active_bot_count
            if s != b
                @inbounds if st.bot_alive[s] == Int32(1) && snap_abs(st.bot_y[s] - by) < 1.5
                    sdx = bx - st.bot_x[s]; sdz = bz - st.bot_z[s]
                    sd2 = sdx * sdx + sdz * sdz
                    if sd2 < 2.7225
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
        if best_tgt < Int32(0) && !stunned && moved2 < 1.0e-5
            @inbounds st.bot_stuck_t[b] += dt
            @inbounds if st.bot_stuck_t[b] > 0.35
                st.bot_stuck_t[b] = 0.0
                nwp = _pick_next_nav_wp(st, wp, Int32(0))
                if nwp == wp
                    u, nr = snap_rand01(st.rng); st.rng = nr
                    nwp = Int32(1) + Int32(floor(u * 16.0))
                    if nwp > Int32(16); nwp = Int32(16); end
                end
                st.bot_wp[b] = nwp
                st.bot_goal_wp[b] = nwp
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

# =============================================================================
# MAIN PURE-JULIA WASMGC SIMULATION TICK (14-ARG COMPATIBLE + 15-ARG FULL SANDBOX)
# =============================================================================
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
    btn_extra::Int32,
)::Nothing
    ensure_snap_buffers!(st)
    dt = snap_clamp(dt_raw, 0.001, 0.05)
    dt32 = Float32(dt)
    st.sim_time += dt

    # Reset per-tick one-shot events
    st.ev_shot = Int32(0); st.ev_dry_fire = Int32(0); st.ev_hit = Int32(0); st.ev_reload = Int32(0)
    st.ev_hurt = Int32(0); st.ev_streak = Int32(0); st.ev_kill_bot = Int32(-1)
    st.ev_player_died = Int32(0); st.ev_footstep = Int32(0); st.ev_medal = Int32(0)
    st.ev_strike_launch = Int32(0); st.ev_strike_impact = Int32(0)
    st.ev_bot_shot = Int32(0); st.bot_kill_killer = Int32(-1); st.bot_kill_victim = Int32(-1)
    st.ev_melee = Int32(0); st.ev_frag_boom = Int32(0); st.ev_stun_boom = Int32(0)
    st.ev_wallbang = Int32(0); st.ev_harrier_shot = Int32(0); st.ev_kill = Int32(0)
    st.ev_kf_count = Int32(0)
    st.ev_hit_remote_idx = Int32(-1); st.ev_hit_remote_dmg = 0.0; st.ev_hit_remote_head = Int32(0); st.ev_hit_remote_weap = Int32(0)
    if st.rem_hit_q_cnt > Int32(0)
        @inbounds begin
            st.ev_hit_remote_idx  = st.rem_hit_q_idx[1]
            st.ev_hit_remote_dmg  = st.rem_hit_q_dmg[1]
            st.ev_hit_remote_head = st.rem_hit_q_head[1]
            st.ev_hit_remote_weap = st.rem_hit_q_weap[1]
            qi = Int32(1)
            while qi < st.rem_hit_q_cnt
                st.rem_hit_q_idx[qi]  = st.rem_hit_q_idx[qi + Int32(1)]
                st.rem_hit_q_dmg[qi]  = st.rem_hit_q_dmg[qi + Int32(1)]
                st.rem_hit_q_head[qi] = st.rem_hit_q_head[qi + Int32(1)]
                st.rem_hit_q_weap[qi] = st.rem_hit_q_weap[qi + Int32(1)]
                qi += Int32(1)
            end
        end
        st.rem_hit_q_cnt -= Int32(1)
    end

    # Flush between-frame authoritative multiplayer events so UI/HUD consume them cleanly once
    if st.mp_kf_count > Int32(0)
        mi = Int32(1)
        while mi <= st.mp_kf_count
            @inbounds _push_killfeed!(st, st.mp_kf_killer[mi], st.mp_kf_victim[mi], st.mp_kf_weap[mi], st.mp_kf_head[mi])
            mi += Int32(1)
        end
        st.mp_kf_count = Int32(0)
    end
    if st.mp_ev_kill != Int32(0);     st.ev_kill = st.mp_ev_kill;         st.mp_ev_kill = Int32(0); end
    if st.mp_ev_hit != Int32(0);      st.ev_hit = st.mp_ev_hit;           st.mp_ev_hit = Int32(0); end
    if st.mp_ev_streak != Int32(0);   st.ev_streak = st.mp_ev_streak;     st.mp_ev_streak = Int32(0); end
    if st.mp_ev_medal != Int32(0);    st.ev_medal = st.mp_ev_medal;       st.mp_ev_medal = Int32(0); end
    if st.mp_ev_hurt != Int32(0);     st.ev_hurt = st.mp_ev_hurt;         st.mp_ev_hurt = Int32(0); end
    if st.mp_ev_died != Int32(0);     st.ev_player_died = st.mp_ev_died;  st.mp_ev_died = Int32(0); end
    if st.mp_ev_wallbang != Int32(0); st.ev_wallbang = st.mp_ev_wallbang; st.mp_ev_wallbang = Int32(0); end

    # Final Killcam playback takes over smoothly before Victory screen
    if st.kc_active == Int32(1)
        _tick_killcam!(st, dt)
        return nothing
    end

    st.hit_timer    = st.hit_timer    > dt ? st.hit_timer    - dt : 0.0
    st.hurt_flash   = st.hurt_flash   > dt ? st.hurt_flash   - dt : 0.0
    st.muzzle_flash = st.muzzle_flash > dt ? st.muzzle_flash - dt : 0.0
    st.uav_timer    = st.uav_timer    > dt ? st.uav_timer    - dt : 0.0
    st.land_slow    = st.land_slow    > dt ? st.land_slow    - dt : 0.0
    st.sprint_out   = st.sprint_out   > dt ? st.sprint_out   - dt : 0.0
    st.melee_timer     = st.melee_timer     > dt32 ? st.melee_timer     - dt32 : 0.0f0
    st.melee_lunge_t   = st.melee_lunge_t   > dt32 ? st.melee_lunge_t   - dt32 : 0.0f0
    st.player_stun_t   = st.player_stun_t   > dt32 ? st.player_stun_t   - dt32 : 0.0f0
    st.weap_swap_timer = st.weap_swap_timer > dt32 ? st.weap_swap_timer - dt32 : 0.0f0

    rec_decay = exp(-weap_centerspeed(st.weapon) * dt)
    st.recoil_pitch = st.recoil_pitch * rec_decay
    st.recoil_yaw   = st.recoil_yaw   * rec_decay
    st.recoil_kick  = st.recoil_kick  * exp(-18.0 * dt)
    st.fall_punch   = st.fall_punch   * exp(-10.0 * dt)
    flinch_dec = exp(-18.0 * dt)
    st.flinch_pitch = st.flinch_pitch * flinch_dec
    st.flinch_yaw   = st.flinch_yaw   * flinch_dec

    # Smooth 100ms remote interpolation (0.055s blend window) + decay visual flash timers
    ri = Int32(1)
    while ri <= MAX_REMOTES
        @inbounds begin
            if st.rem_active[ri] == Int32(1)
                nt = st.rem_interp_t[ri] + dt32
                if nt > 0.055f0
                    nt = 0.055f0
                end
                st.rem_interp_t[ri] = nt
                alpha = Float64(nt / 0.055f0)
                if alpha > 1.0
                    alpha = 1.0
                end
                st.rem_x[ri]     = st.rem_prev_x[ri] + (st.rem_tgt_x[ri] - st.rem_prev_x[ri]) * alpha
                st.rem_y[ri]     = st.rem_prev_y[ri] + (st.rem_tgt_y[ri] - st.rem_prev_y[ri]) * alpha
                st.rem_z[ri]     = st.rem_prev_z[ri] + (st.rem_tgt_z[ri] - st.rem_prev_z[ri]) * alpha
                dyaw_r           = snap_wrap_angle(st.rem_tgt_yaw[ri] - st.rem_prev_yaw[ri])
                st.rem_yaw[ri]   = snap_wrap_angle(st.rem_prev_yaw[ri] + dyaw_r * alpha)
                st.rem_pitch[ri] = st.rem_prev_pitch[ri] + (st.rem_tgt_pitch[ri] - st.rem_prev_pitch[ri]) * alpha
            end
            if st.rem_fire_t[ri] > 0.0
                st.rem_fire_t[ri] = st.rem_fire_t[ri] > dt ? st.rem_fire_t[ri] - dt : 0.0
            end
            if st.rem_hit_t[ri] > 0.0
                st.rem_hit_t[ri] = st.rem_hit_t[ri] > dt ? st.rem_hit_t[ri] - dt : 0.0
            end
        end
        ri += Int32(1)
    end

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

    _tick_harrier!(st, dt)
    _tick_grenades!(st, dt)

    ti = Int32(1)
    while ti <= SNAP_MAX_TRACERS
        @inbounds if st.tr_ttl[ti] > 0.0
            st.tr_ttl[ti] = st.tr_ttl[ti] > dt ? st.tr_ttl[ti] - dt : 0.0
        end
        ti += Int32(1)
    end

    _tick_bots!(st, dt)
    _tick_uav_radar!(st, dt)
    _tick_domination!(st, dt)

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

    # Edge-triggered extended sandbox actions
    new_extra = btn_extra & (~st.prev_extra)
    st.prev_extra = btn_extra

    # Killstreaks (1=UAV, 2=Airstrike, 3 or BTN_EXTRA_HARRIER=Harrier)
    if req_streak == Int32(1) && st.uav_ready == Int32(1)
        st.uav_ready = Int32(0); st.uav_timer = 26.0; st.uav_sweep_phase = 0.0; st.ev_streak = Int32(2)
    elseif req_streak == Int32(2) && st.strike_ready == Int32(1)
        _call_precision_strike!(st)
    elseif (req_streak == Int32(3) || (new_extra & BTN_EXTRA_HARRIER) != Int32(0)) && st.streak_harrier_ready == Int32(1)
        _call_harrier!(st)
    end

    # Weapon switching & strict MW2 class loadout swap integrity (Primary <-> Secondary only!)
    if (new_extra & BTN_EXTRA_SWAP) != Int32(0)
        snap_swap_weapon!(st, Int32(0))
    elseif req_weapon == st.class_primary && req_weapon != st.weapon
        snap_swap_weapon!(st, Int32(1))
    elseif req_weapon == st.class_secondary && req_weapon != st.weapon
        snap_swap_weapon!(st, Int32(2))
    end
    if st.switch_timer > 0.0
        st.switch_timer = st.switch_timer > dt ? st.switch_timer - dt : 0.0
    end

    # Melee Tactical Knife & Grenades
    if (new_extra & BTN_EXTRA_MELEE) != Int32(0) && st.melee_timer <= 0.0f0 && st.mantle_t <= 0.0 && st.on_ladder == Int32(0)
        _do_player_melee!(st)
    end
    if (new_extra & BTN_EXTRA_FRAG) != Int32(0) && st.mantle_t <= 0.0 && st.on_ladder == Int32(0)
        _throw_frag!(st)
    end
    if (new_extra & BTN_EXTRA_STUN) != Int32(0) && st.mantle_t <= 0.0 && st.on_ladder == Int32(0)
        _throw_stun!(st)
    end

    # Stance & Overhead Clearance resolution
    want_stance = btn_stance
    if want_stance == STANCE_STAND && _has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
        want_stance = _has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_CROUCH_H) ? STANCE_PRONE : STANCE_CROUCH
    elseif want_stance == STANCE_CROUCH && _has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_CROUCH_H)
        want_stance = STANCE_PRONE
    end
    st.stance = want_stance

    want_ads = (btn_ads == Int32(1) && st.reload_timer <= 0.0 && st.switch_timer <= 0.0 && st.weap_swap_timer <= 0.0f0 && st.mantle_t <= 0.0)
    can_start_sprint = (st.perk1 == Int32(1)) || (st.sprinting == Int32(1) ? st.sprint_rem > 0.0 : st.sprint_rem >= IW4_SPRINT_MIN_TIME)
    can_stand_here = !_has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
    want_sprint = (btn_sprint == Int32(1) && move_f > 0.35 && !want_ads && btn_fire == Int32(0) && can_start_sprint && can_stand_here && st.mantle_t <= 0.0 && (st.grounded == Int32(1) || st.sprinting == Int32(1)))
    if want_sprint
        st.stance = STANCE_STAND
        st.sprinting = Int32(1)
        # Authentic MW2 sprint-cancels-reload!
        if st.reload_timer > 0.0
            st.reload_timer = 0.0
        end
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

    # ADS interpolation
    prev_ads = st.ads
    ads_rate = 1.0 / weap_ads_time(st.weapon, st.perk1)
    if want_ads
        if prev_ads < 0.05; st.ads_just_time = st.sim_time; end
        st.ads = snap_clamp(st.ads + ads_rate * dt, 0.0, 1.0)
    else
        st.ads = snap_clamp(st.ads - ads_rate * 1.15 * dt, 0.0, 1.0)
    end

    # Authoritative IW4 Sniper Figure-8 Idle Sway & Hold Breath
    if st.breath_cooldown > 0.0
        st.breath_cooldown = st.breath_cooldown > dt ? st.breath_cooldown - dt : 0.0
    end
    holding_breath = (st.weapon == WEAP_SNIPER && st.ads > 0.5 && btn_sprint != Int32(0) && st.breath_cooldown <= 0.0 && st.breath_timer > 0.0)
    if holding_breath
        st.breath_timer -= dt
        if st.breath_timer <= 0.0
            st.breath_timer = 0.0
            st.breath_cooldown = 2.4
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

    # Eye height & collision height
    target_eye = st.stance == STANCE_PRONE ? PLR_PRONE_EYE : (st.stance == STANCE_CROUCH ? PLR_CROUCH_EYE : PLR_STAND_EYE)
    st.eye_h = snap_lerp(st.eye_h, target_eye, 1.0 - exp(-16.0 * dt))
    col_h = st.stance == STANCE_PRONE ? PLR_PRONE_H : (st.stance == STANCE_CROUCH ? PLR_CROUCH_H : PLR_STAND_H)

    # Exact IW4 directional speed scaling
    mf = snap_clamp(move_f, -1.0, 1.0)
    mr = snap_clamp(move_r, -1.0, 1.0)
    in_len = sqrt(mf * mf + mr * mr)
    if in_len > 1.0; mf /= in_len; mr /= in_len; end

    dir_f = mf < 0.0 ? mf * IW4_BACK_SCALE : mf
    dir_r = mr * (st.sprinting == Int32(1) ? IW4_SPRINT_STRAFE_SCALE : IW4_STRAFE_SCALE)

    base_spd = IW4_G_SPEED * weap_mobility(st.weapon)
    if st.perk2 == Int32(1); base_spd *= 1.07; end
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
    if st.player_stun_t > 0.0f0
        base_spd *= 0.45
    end

    fx = sin(st.yaw); fz = -cos(st.yaw)
    rx = cos(st.yaw); rz = sin(st.yaw)
    wish_vx = (fx * dir_f + rx * dir_r) * base_spd
    wish_vz = (fz * dir_f + rz * dir_r) * base_spd

    # 110ms jump input buffer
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

    # Discrete Timed Mantle State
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
        # Fluid IW4 / Quake PM_Friction + PM_Accelerate (skipped during active knife lunge burst)
        if st.melee_lunge_t <= 0.0f0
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

        # Player-vs-Bot & Player-vs-Remote cylinder collision pushout (r = 0.62m)
        min_r = 0.62
        min_r2 = min_r * min_r
        cb = Int32(1)
        while cb <= st.active_bot_count
            @inbounds if st.bot_alive[cb] == Int32(1) && snap_abs(st.bot_y[cb] - ny) < 1.65
                cdx = nx - st.bot_x[cb]; cdz = nz - st.bot_z[cb]
                cd2 = cdx * cdx + cdz * cdz
                if cd2 < min_r2
                    if cd2 > 1.0e-8
                        cd = sqrt(cd2)
                        push = min_r - cd
                        pdx = cdx / cd; pdz = cdz / cd
                    else
                        pdx = 1.0; pdz = 0.0; push = min_r
                    end
                    cand_x = nx + pdx * push; cand_z = nz + pdz * push
                    if !_collides_world(st, cand_x, ny, cand_z, PLR_RADIUS, col_h)
                        nx = cand_x; nz = cand_z
                    else
                        @inbounds begin
                            bcx = st.bot_x[cb] - pdx * push
                            bcz = st.bot_z[cb] - pdz * push
                            if !_collides_world(st, bcx, st.bot_y[cb], bcz, PLR_RADIUS, PLR_STAND_H)
                                st.bot_x[cb] = bcx; st.bot_z[cb] = bcz
                            end
                        end
                    end
                end
            end
            cb += Int32(1)
        end

        cr = Int32(1)
        while cr <= MAX_REMOTES
            @inbounds if st.rem_active[cr] == Int32(1) && st.rem_hp[cr] > 0.0 && (st.rem_flags[cr] & Int32(16)) == Int32(0) && snap_abs(st.rem_y[cr] - ny) < 1.65
                cdx = nx - st.rem_x[cr]; cdz = nz - st.rem_z[cr]
                cd2 = cdx * cdx + cdz * cdz
                if cd2 < min_r2
                    if cd2 > 1.0e-8
                        cd = sqrt(cd2)
                        push = min_r - cd
                        pdx = cdx / cd; pdz = cdz / cd
                    else
                        pdx = 1.0; pdz = 0.0; push = min_r
                    end
                    cand_x = nx + pdx * push; cand_z = nz + pdz * push
                    if !_collides_world(st, cand_x, ny, cand_z, PLR_RADIUS, col_h)
                        nx = cand_x; nz = cand_z
                    end
                end
            end
            cr += Int32(1)
        end

        # Top-entry ladder climb-down detection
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

            facing_out = (fx * enx + fz * enz) < -0.35
            climb_sign = (facing_out || st.pitch < -0.35) ? -1.0 : 1.0
            climb_v = mf * 3.85 * climb_sign
            st.vy = climb_v
            ny += climb_v * dt
            st.air_peak_y = ny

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
                if st.vy > 0.0 && _collides_world(st, nx, next_y, nz, PLR_RADIUS, col_h)
                    st.vy = 0.0
                else
                    ny = next_y
                end
                if ny > st.air_peak_y; st.air_peak_y = ny; end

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
                        if drop > IW4_FALL_MIN_H
                            raw_dmg = ((drop - IW4_FALL_MIN_H) / (IW4_FALL_MAX_H - IW4_FALL_MIN_H)) * 100.0
                            if st.perk2 == Int32(1)
                                raw_dmg = raw_dmg * 0.50
                                if raw_dmg > 60.0; raw_dmg = 60.0; end
                            elseif st.perk1 == Int32(1)
                                raw_dmg = raw_dmg * 0.70
                            end
                            if raw_dmg >= 1.0
                                fp = snap_clamp(0.08 + raw_dmg * 0.0022, 0.08, 0.28)
                                if fp > st.fall_punch; st.fall_punch = fp; end
                                _damage_player!(st, raw_dmg, nx, nz, Int32(0), WEAP_FALL, false)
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
            if st.perk3 != Int32(1)
                st.ev_footstep = Int32(1)
            end
        end
    end

    st.px = nx; st.py = ny; st.pz = nz

    # Reload (can be cancelled by sprinting!)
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
    elseif btn_reload == Int32(1) && st.sprinting == Int32(0)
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
    can_fire = (st.fire_cd <= 0.0 && st.reload_timer <= 0.0 && st.switch_timer <= 0.0 && st.weap_swap_timer <= 0.0f0 && st.sprint_out <= 0.0 && st.on_ladder == Int32(0) && st.mantle_t <= 0.0)
    if btn_fire == Int32(1) && can_fire
        if weap_is_auto(st.weapon) || st.prev_fire == Int32(0)
            _fire_player_weapon!(st)
        end
    end
    st.prev_fire = btn_fire

    # Record circular killcam buffer frame while match is active
    if st.mode == Int32(1) && st.kc_active == Int32(0)
        _record_killcam_frame!(st)
    end
    return nothing
end

# 14-argument backwards-compatible wrapper (zero allocations, WasmTarget-safe)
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
    return snap_tick!(
        st, dt_raw, move_f, move_r, look_dyaw, look_dpitch,
        btn_jump, btn_stance, btn_sprint, btn_fire, btn_ads, btn_reload,
        req_weapon, req_streak, Int32(0),
    )
end

function snap_aim_assist_pull(st::SnapSimState, strength::Float64)::Tuple{Float64, Float64}
    if st.mode != Int32(1) || strength <= 0.0
        return (0.0, 0.0)
    end
    ox = st.px; oy = st.py + st.eye_h; oz = st.pz
    best_ang = 0.14; pull_yaw = 0.0; pull_pitch = 0.0
    b = Int32(1)
    while b <= st.active_bot_count
        @inbounds if st.bot_alive[b] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[b])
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

# SnapSim.jl - Pure-Julia WasmGC FPS Simulation Engine (play.snapshot.show)
# Literal 2009 IW4 / Xbox 360 physics, movement, stances, full MW2 combat sandbox,
# 3 iconic maps (Oil Yard, Concourse, Boneyard), 4 game modes (FFA, TDM, Domination, 1v1),
# Floyd-Warshall tactical bots, remote multiplayer slots, and Final Killcam replay buffer.
# World unit conversion: 1 IW4 unit = 1 inch = 0.0254 m.

const IW4_U = 0.0254

const SNAP_MAX_BRUSHES = Int32(1536)
const SNAP_NUM_BOTS    = Int32(6)
const SNAP_NUM_WPS     = Int32(60)
const SNAP_WP_MAX_DEG  = Int32(8)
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
const MAT_PROP         = Int32(9)
const MAT_GLASS        = Int32(10)
const MAT_GLASS_BROKEN = Int32(11)

# Weapon IDs (exact 2009 IW4 datamined stats)
const WEAP_CARBINE = Int32(0)  # M4-09 (M4A1 spec: 857 RPM, 30-20 dmg, 0.25s ADS, 95% mob)
const WEAP_SNIPER  = Int32(1)  # INT-338 (Intervention spec: 65 RPM, 70-70 dmg 1.5x chest/head, 0.40s ADS, 100% mob)
const WEAP_SMG     = Int32(2)  # UMP-45 (UMP45 spec: 666 RPM, 40-35 dmg, 0.20s ADS, 100% mob)
const WEAP_DEAGLE  = Int32(3)  # Desert Eagle .50 AE (759 RPM semi-auto, 50-30 dmg @ 350-1200u, 0.15s ADS, 100% mob)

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
const IW4_BREATH_MAX            = 4.5                    # player_breath_hold_time = 4.5s
const IW4_EXTRA_BREATH          = 5.0                    # perk_extraBreath = 5.0s (Steady Aim Pro -> 9.5s total)
const IW4_QUICKDRAW_SCALE       = 1.5                    # perk_quickDrawSpeedScale = 1.5 (+50% Hip-to-ADS speed)
const IW4_FAST_SNIPE_SCALE      = 2.0                    # perk_fastSnipeScale = 2.0 (2x sniper viewkick recovery w/ SoH Pro)
const IW4_SPRINT_RECOVERY_SCALE = 0.6                    # perk_sprintRecoveryMultiplierActual = 0.6 (Lightweight Pro)
const IW4_UAV_SWEEP_PERIOD      = 3.5                    # UAV radar sweep interval (s)
const IW4_UAV_SONAR_RANGE       = 28.0                   # Radial expanding sonar ring max range (m)
const ARENA_LIMIT               = 19.2

# Stance enum: 0 = Standing, 1 = Crouching, 2 = Prone
const STANCE_STAND  = Int32(0)
const STANCE_CROUCH = Int32(1)
const STANCE_PRONE  = Int32(2)

# Perks (functional IW4 defaults)
# perk1: 0 = Sleight of Hand Pro (1.5x ADS speed, 0.5x reload, 2.0x sniper recovery), 1 = Marathon (unlimited sprint + fall mitigation)
# perk2: 0 = Stopping Power (1.4x bullet dmg), 1 = Lightweight Pro (1.07x move speed, 0.6x sprint-out, fall mitigation)
# perk3: 0 = Steady Aim Pro (0.65x hip spread + 5.0s hold breath), 1 = Ninja (silent footsteps)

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
    ev_glass_break::Int32
    ev_glass_x::Float64
    ev_glass_y::Float64
    ev_glass_z::Float64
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

    # Wave 1+4: IW4 2nd-order recoil/flinch springs, landing event, staged tac/empty reloads & human-like Bot AI
    recoil_vp::Float64
    recoil_vy::Float64
    recoil_roll::Float64
    recoil_vr::Float64
    flinch_vp::Float64
    flinch_vy::Float64
    flinch_roll::Float64
    flinch_vr::Float64
    ev_land_vy::Float64
    reload_empty::Int32
    reload_added::Int32
    reload_stage::Int32
    ev_reload_sfx::Int32
    prone_queued::Int32
    sniper_bolt_stage::Int32
    sniper_bolt_elapsed::Float64

    # Static nav-node tactical cover/overlook precompute (length SNAP_NUM_WPS)
    wp_cover_mask::Vector{Int32}
    wp_full_cover_mask::Vector{Int32}
    wp_overlook::Vector{Float64}

    # Human-like Bot AI SoA (length SNAP_NUM_BOTS)
    bot_role::Vector{Int32}
    bot_state::Vector{Int32}
    bot_state_t::Vector{Float64}
    bot_lkp_x::Vector{Float64}
    bot_lkp_y::Vector{Float64}
    bot_lkp_z::Vector{Float64}
    bot_lkp_t::Vector{Float64}
    bot_lkp_conf::Vector{Float64}
    bot_los_grace::Vector{Float64}
    bot_cue_delay::Vector{Float64}
    bot_aim_yaw::Vector{Float64}
    bot_aim_pitch::Vector{Float64}
    bot_aim_vyaw::Vector{Float64}
    bot_aim_vpitch::Vector{Float64}
    bot_recoil_p::Vector{Float64}
    bot_burst_left::Vector{Int32}
    bot_burst_cd::Vector{Float64}
    bot_stance::Vector{Int32}
    bot_sprint::Vector{Int32}
    bot_ads::Vector{Float64}
    bot_muzzle_t::Vector{Float64}
    bot_dmg_t::Vector{Float64}
    bot_flinch_t::Vector{Float64}
    bot_vx::Vector{Float64}
    bot_vz::Vector{Float64}
    kc_bpitch::Vector{Float64}
    # Wave 4: semi-auto buffer, spawn grace, breath/swap audio cues, bot death collapse, open-yaw scan & full bot killcam
    fire_buf_t::Float64
    player_spawn_grace::Float64
    ev_breath::Int32
    prev_breath::Int32
    prev_sprint::Int32
    ev_swap::Int32
    wp_open_yaw::Vector{Float64}
    bot_death_t::Vector{Float64}
    bot_death_yaw::Vector{Float64}
    kc_bads::Vector{Float64}
    kc_bstance::Vector{Int32}
    kc_bfire::Vector{Int32}
    # Wave 8: First-person grenade throw pose timer & exact weapon-swap duration normalization
    throw_timer::Float32
    throw_kind::Int32
    swap_dur::Float32
    # Wave 9: Authentic MW2 Kill Screen, Pending Class Swap, Accolades & Domination Telemetry
    pending_class::Int32
    pending_weapon::Int32
    pending_perk1::Int32
    pending_perk2::Int32
    pending_perk3::Int32
    last_killer_id::Int32
    last_killer_weap::Int32
    last_killer_head::Int32
    last_killer_dist::Float32
    last_killer_hp::Int32
    last_killer_x::Float64
    last_killer_y::Float64
    last_killer_z::Float64
    death_elapsed::Float64
    death_roll_sign::Float32
    bot_streak::Vector{Int32}
    bot_score::Vector{Int32}
    ev_score_delta::Int32
    ev_accolade_mask::Int32
    mp_ev_score_delta::Int32
    mp_ev_accolade_mask::Int32
    flag_contested::Int32
    plr_dom_flag::Int32
    plr_dom_state::Int32
    plr_dom_prog::Float32
    ev_dom_event::Int32
    last_match_killer::Int32
    last_match_victim::Int32
    last_match_weap::Int32
    mp_human_count::Int32
    # Wave 10: Per-map rectangular bounds, active WP count, dynamic UAV range & safe spawn mask
    arena_hx::Float64
    arena_hz::Float64
    wp_count::Int32
    uav_sonar_range::Float64
    wp_spawn_ok::Vector{Int32}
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
        Int32(0), Int32(0), 0.0, 0.0, 0.0, 0.0, 0.0,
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
        # Wave 1 springs, reload state & human-like Bot AI
        0.0, 0.0, 0.0, 0.0,
        0.0, 0.0, 0.0, 0.0,
        0.0,
        Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), 9.0,
        Int32[], Int32[], Float64[],
        Int32[], Int32[], Float64[],
        Float64[], Float64[], Float64[], Float64[], Float64[],
        Float64[], Float64[],
        Float64[], Float64[], Float64[], Float64[], Float64[],
        Int32[], Float64[],
        Int32[], Int32[], Float64[], Float64[], Float64[], Float64[],
        Float64[], Float64[],
        Float64[],
        # Wave 4 fields
        0.0, 1.5, Int32(0), Int32(0), Int32(0), Int32(0),
        Float64[], Float64[], Float64[],
        Float64[], Int32[], Int32[],
        # Wave 8 fields
        0.0f0, Int32(0), 0.22f0,
        # Wave 9 fields
        Int32(0), WEAP_CARBINE, Int32(0), Int32(0), Int32(0),
        Int32(-1), Int32(0), Int32(0), 0.0f0, Int32(0),
        0.0, 0.0, 0.0, 0.0, 1.0f0,
        Int32[], Int32[],
        Int32(0), Int32(0), Int32(0), Int32(0),
        Int32(0), Int32(0), Int32(0), 0.0f0, Int32(0),
        Int32(0), Int32(1), WEAP_CARBINE, Int32(1),
        20.2, 20.2, Int32(30), 28.0, Int32[],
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
        return 0.915      # Intervention (cheytac_mp): exact Marvel4 0.915s cycle (65.6 RPM)
    elseif w == WEAP_SMG
        return 0.090      # UMP45 (ump45_mp): exact Marvel4 0.090s (666 RPM)
    elseif w == WEAP_DEAGLE
        return 0.079      # Desert Eagle (deserteagle_mp): exact Marvel4 0.079s (759 RPM semi-auto cap)
    end
    return 0.070          # M4A1 (m4_mp): exact Marvel4 0.070s (857 RPM)
end

@inline function weap_ads_time(w::Int32, perk1::Int32)::Float64
    # Exact Marvel4 adsTransInTime: M4A1 0.25s, UMP45 0.20s, Deagle 0.15s, Intervention 0.40s
    base = w == WEAP_SNIPER ? 0.40 : (w == WEAP_SMG ? 0.20 : (w == WEAP_DEAGLE ? 0.15 : 0.25))
    # Exact IW4 Sleight of Hand Pro: perk_quickDrawSpeedScale = 1.5 (+50% ADS speed -> time / 1.5)
    return perk1 == Int32(0) ? (base / IW4_QUICKDRAW_SCALE) : base
end

@inline function weap_ads_out_time(w::Int32)::Float64
    # Exact IW4 adsTransOutTime: Intervention 0.60s (Den Kirson / IW4 sniper zoom-out), M4 0.25s, UMP 0.20s, Deagle 0.15s
    if w == WEAP_SNIPER
        return 0.60
    elseif w == WEAP_SMG
        return 0.20
    elseif w == WEAP_DEAGLE
        return 0.15
    end
    return 0.25
end

@inline function weap_reload_time(w::Int32, perk1::Int32)::Float64
    # Exact Marvel4 tactical reloadTime: M4 2.029s, UMP 2.500s, Deagle 1.960s, Intervention 2.267s
    base = w == WEAP_SNIPER ? 2.267 : (w == WEAP_SMG ? 2.500 : (w == WEAP_DEAGLE ? 1.960 : 2.029))
    return perk1 == Int32(0) ? (base * 0.5) : base
end

@inline function weap_reload_time(w::Int32, perk1::Int32, is_empty::Bool)::Float64
    # Exact Marvel4 reloadEmptyTime vs reloadTime + perk_weapReloadMultiplier = 0.5
    base = if is_empty
        w == WEAP_SNIPER ? 3.867 : (w == WEAP_SMG ? 3.029 : (w == WEAP_DEAGLE ? 2.099 : 2.359))
    else
        w == WEAP_SNIPER ? 2.267 : (w == WEAP_SMG ? 2.500 : (w == WEAP_DEAGLE ? 1.960 : 2.029))
    end
    return perk1 == Int32(0) ? (base * 0.5) : base
end

@inline function weap_reload_add_frac(w::Int32, is_empty::Bool)::Float64
    # Exact Marvel4 reloadAddTime / reloadTime (M4 1.10/2.029, UMP 1.799/2.50, Deagle 1.429/1.96, Int 1.799/2.267)
    if is_empty
        if w == WEAP_SNIPER
            return 2.600 / 3.867
        elseif w == WEAP_SMG
            return 2.150 / 3.029
        elseif w == WEAP_DEAGLE
            return 1.429 / 2.099
        end
        return 1.450 / 2.359
    end
    if w == WEAP_SNIPER
        return 1.799 / 2.267
    elseif w == WEAP_SMG
        return 1.799 / 2.500
    elseif w == WEAP_DEAGLE
        return 1.429 / 1.960
    end
    return 1.100 / 2.029
end

@inline function weap_mobility(w::Int32)::Float64
    # Exact Marvel4 mobility scales: M4A1 95%, Intervention 100%, UMP45 100%, Deagle 100%
    return w == WEAP_CARBINE ? 0.95 : 1.00
end

@inline function weap_ads_move_scale(w::Int32)::Float64
    # Snappy tactical ADS strafe scales (MW2 Stalker-feel responsiveness)
    if w == WEAP_SNIPER
        return 0.62
    elseif w == WEAP_SMG
        return 0.88
    elseif w == WEAP_DEAGLE
        return 0.90
    end
    return 0.68
end

@inline function weap_centerspeed(w::Int32)::Float64
    # Exact Marvel4 centerspeed: M4A1 1500, Intervention 500, UMP45 1600, Deagle 600
    if w == WEAP_SNIPER
        return 5.0
    elseif w == WEAP_SMG
        return 16.0
    elseif w == WEAP_DEAGLE
        return 6.0
    end
    return 15.0
end

@inline function weap_sprint_out_time(perk2::Int32)::Float64
    # Exact IW4 sprintOutTime = 0.30s across all 4 weapons (Lightweight Pro: 0.6x = 0.18s)
    return perk2 == Int32(1) ? (0.30 * IW4_SPRINT_RECOVERY_SCALE) : 0.30
end

@inline function weap_sprint_out_time(w::Int32, perk2::Int32)::Float64
    # Exact Marvel4 sprintOutTime = 0.30s for M4A1, UMP45, Desert Eagle & Intervention
    return perk2 == Int32(1) ? (0.30 * IW4_SPRINT_RECOVERY_SCALE) : 0.30
end

@inline function weap_breath_max(perk3::Int32)::Float64
    # Exact IW4 player_breath_hold_time (4.5s) + Steady Aim Pro perk_extraBreath (+5.0s = 9.5s)
    return perk3 == Int32(0) ? (IW4_BREATH_MAX + IW4_EXTRA_BREATH) : IW4_BREATH_MAX
end

@inline function weap_penetration_scale(w::Int32)::Float64
    # Authentic IW4 material penetration classes: High (.408 Intervention & .45 ACP UMP-45 = 0.78x) vs Medium (M4A1 & Deagle = 0.58x)
    if w == WEAP_SNIPER || w == WEAP_SMG
        return 0.78
    end
    return 0.58
end

@inline function weap_swap_time(from_w::Int32, to_w::Int32)::Float64
    # Exact Marvel4 MW2 drop + raise times:
    # Switching TO handgun uses quickDrop (0.25s) + handgun quickRaise (0.25s) = 0.50s!
    if to_w == WEAP_DEAGLE
        return 0.50
    end
    drop_t = from_w == WEAP_SNIPER ? 1.20 : (from_w == WEAP_SMG ? 0.80 : (from_w == WEAP_DEAGLE ? 0.50 : 0.449))
    raise_t = to_w == WEAP_SNIPER ? 1.00 : (to_w == WEAP_SMG ? 0.759 : 0.75)
    return drop_t + raise_t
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
        # Exact Marvel4 Desert Eagle .50 AE: 50 up to 350u, drops linearly to 30 at 1200u; 1.4x head
        if dist_u <= 350.0
            base = 50.0
        elseif dist_u >= 1200.0
            base = 30.0
        else
            t = (dist_u - 350.0) / 850.0
            base = 50.0 - 20.0 * t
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
@noinline
function _build_yard09_map_p1!(st::SnapSimState)::Nothing
    _add_aabb!(st, -24.500,  24.500, -0.500,  0.000, -24.500,  24.500, MAT_CONC)
    _add_aabb!(st, -24.000,  24.000,  0.000,  4.600, -24.220, -23.780, MAT_CONC)
    _add_aabb!(st, -24.220, -23.780,  0.000,  4.600, -24.000,  24.000, MAT_CONC)
    _add_aabb!(st, -24.000,  24.000,  0.000,  4.600,  23.780,  24.220, MAT_CONC)
    _add_aabb!(st,  23.780,  24.220,  0.000,  4.600, -24.000,  24.000, MAT_CONC)
    _add_aabb!(st,  -5.000,  -4.400,  0.000,  5.650,  -5.000,  -4.400, MAT_PROP)
    _add_aabb!(st,  -5.000,  -4.400,  0.000,  5.650,   4.400,   5.000, MAT_PROP)
    _add_aabb!(st,   4.400,   5.000,  0.000,  5.650,  -5.000,  -4.400, MAT_PROP)
    _add_aabb!(st,   4.400,   5.000,  0.000,  5.650,   4.400,   5.000, MAT_PROP)
    _add_aabb!(st,  -2.400,  -1.500,  0.000,  1.150,  -0.450,   0.450, MAT_STEEL)
    _add_aabb!(st,   1.500,   2.400,  0.000,  1.150,  -0.450,   0.450, MAT_STEEL)
    _add_aabb!(st,  -0.450,   0.450,  0.000,  1.120,  -2.500,  -1.700, MAT_STEEL)
    _add_aabb!(st,  -0.450,   0.450,  0.000,  1.120,   1.700,   2.500, MAT_STEEL)
    _add_aabb!(st,  -4.800,   4.800,  2.400,  2.650,  -4.800,   4.800, MAT_PROP)
    _add_aabb!(st,  -4.800,  -1.600,  2.650,  3.720,   4.520,   4.800, MAT_STEEL)
    _add_aabb!(st,   1.600,   4.800,  2.650,  3.720,   4.520,   4.800, MAT_STEEL)
    _add_aabb!(st,  -4.800,  -1.400,  2.650,  3.720,  -4.800,  -4.520, MAT_STEEL)
    _add_aabb!(st,   1.400,   4.800,  2.650,  3.720,  -4.800,  -4.520, MAT_STEEL)
    _add_aabb!(st,   4.520,   4.800,  2.650,  3.720,   0.600,   4.500, MAT_STEEL)
    _add_aabb!(st,  -4.800,  -4.520,  2.650,  3.720,  -4.500,   0.000, MAT_STEEL)
    _add_aabb!(st,  -4.800,  -4.520,  2.650,  3.720,   0.400,   3.100, MAT_STEEL)
    _add_aabb!(st,  -1.400,   1.400,  0.000,  0.294,   9.422,  10.000, MAT_PROP)
    _add_aabb!(st,  -1.400,   1.400,  0.209,  0.589,   8.844,   9.422, MAT_PROP)
    _add_aabb!(st,  -1.400,   1.400,  0.503,  0.883,   8.267,   8.844, MAT_PROP)
    _add_aabb!(st,  -1.400,   1.400,  0.798,  1.178,   7.689,   8.267, MAT_PROP)
    _add_aabb!(st,  -1.400,   1.400,  1.092,  1.472,   7.111,   7.689, MAT_PROP)
    _add_aabb!(st,  -1.400,   1.400,  1.387,  1.767,   6.533,   7.111, MAT_PROP)
    _add_aabb!(st,  -1.400,   1.400,  1.681,  2.061,   5.956,   6.533, MAT_PROP)
    _add_aabb!(st,  -1.400,   1.400,  1.976,  2.356,   5.378,   5.956, MAT_PROP)
    _add_aabb!(st,  -1.400,   1.400,  2.270,  2.650,   4.800,   5.378, MAT_PROP)
    _add_aabb!(st,   9.600,  10.200,  0.000,  0.294,  -3.400,  -0.800, MAT_PROP)
    _add_aabb!(st,   9.000,   9.600,  0.209,  0.589,  -3.400,  -0.800, MAT_PROP)
    _add_aabb!(st,   8.400,   9.000,  0.503,  0.883,  -3.400,  -0.800, MAT_PROP)
    _add_aabb!(st,   7.800,   8.400,  0.798,  1.178,  -3.400,  -0.800, MAT_PROP)
    _add_aabb!(st,   7.200,   7.800,  1.092,  1.472,  -3.400,  -0.800, MAT_PROP)
    _add_aabb!(st,   6.600,   7.200,  1.387,  1.767,  -3.400,  -0.800, MAT_PROP)
    _add_aabb!(st,   6.000,   6.600,  1.681,  2.061,  -3.400,  -0.800, MAT_PROP)
    _add_aabb!(st,   5.400,   6.000,  1.976,  2.356,  -3.400,  -0.800, MAT_PROP)
    _add_aabb!(st,   4.800,   5.400,  2.270,  2.650,  -3.400,  -0.800, MAT_PROP)
    _add_aabb!(st,  -5.160,  -4.680,  0.000,  2.650,   3.450,   4.250, MAT_LADDER)
    _add_aabb!(st,  -4.700,  -1.600,  3.920,  4.150,  -4.600,   0.200, MAT_PROP)
    _add_aabb!(st,  -4.550,  -2.900,  2.650,  2.950,   2.520,   3.100, MAT_PROP)
    _add_aabb!(st,  -4.550,  -2.900,  2.870,  3.250,   1.940,   2.520, MAT_PROP)
    _add_aabb!(st,  -4.550,  -2.900,  3.170,  3.550,   1.360,   1.940, MAT_PROP)
    _add_aabb!(st,  -4.550,  -2.900,  3.470,  3.850,   0.780,   1.360, MAT_PROP)
    _add_aabb!(st,  -4.550,  -2.900,  3.770,  4.150,   0.200,   0.780, MAT_PROP)
    _add_aabb!(st,  -4.700,  -4.420,  4.150,  5.250,  -4.400,  -0.400, MAT_STEEL)
    _add_aabb!(st,  -2.800,   3.400,  5.420,  5.650,  -3.400,   3.400, MAT_PROP)
    _add_aabb!(st,  -0.320,   0.320,  2.650,  5.420,  -2.280,  -1.720, MAT_STEEL)
    _add_aabb!(st,  -1.600,  -1.160,  4.150,  4.450,  -4.600,  -3.400, MAT_PROP)
    _add_aabb!(st,  -1.160,  -0.720,  4.370,  4.750,  -4.600,  -3.400, MAT_PROP)
    _add_aabb!(st,  -0.720,  -0.280,  4.670,  5.050,  -4.600,  -3.400, MAT_PROP)
    _add_aabb!(st,  -0.280,   0.160,  4.970,  5.350,  -4.600,  -3.400, MAT_PROP)
    _add_aabb!(st,   0.160,   0.600,  5.270,  5.650,  -4.600,  -3.400, MAT_PROP)
    _add_aabb!(st,   3.280,   3.760,  2.650,  5.650,   0.800,   1.600, MAT_LADDER)
    _add_aabb!(st,  -2.800,  -0.600,  5.650,  7.650,   2.850,   3.400, MAT_STEEL)
    _add_aabb!(st,  -2.800,  -2.420,  5.650,  7.650,   0.400,   3.400, MAT_STEEL)
    _add_aabb!(st,   0.800,   3.400,  5.650,  7.650,  -3.400,  -2.850, MAT_STEEL)
    _add_aabb!(st,   3.020,   3.400,  5.650,  7.650,  -3.400,  -0.600, MAT_STEEL)
    _add_aabb!(st,  -2.800,  -0.600,  5.650,  6.720,  -3.400,  -3.120, MAT_STEEL)
    return nothing
end

@noinline
function _build_yard09_map_p2!(st::SnapSimState)::Nothing
    _add_aabb!(st,  -0.500,   3.400,  5.650,  6.720,   3.120,   3.400, MAT_STEEL)
    _add_aabb!(st,   3.120,   3.400,  5.650,  6.720,   1.850,   3.120, MAT_STEEL)
    _add_aabb!(st, -18.500, -11.500,  0.000,  2.800, -17.500, -17.220, MAT_STEEL)
    _add_aabb!(st, -18.500, -18.220,  0.000,  2.800, -17.220, -11.500, MAT_STEEL)
    _add_aabb!(st, -18.500, -16.200,  0.000,  2.800, -11.780, -11.500, MAT_STEEL)
    _add_aabb!(st, -13.800, -11.500,  0.000,  2.800, -11.780, -11.500, MAT_STEEL)
    _add_aabb!(st, -11.780, -11.500,  0.000,  2.800, -17.220, -15.800, MAT_STEEL)
    _add_aabb!(st, -11.780, -11.500,  0.000,  2.800, -13.400, -11.780, MAT_STEEL)
    _add_aabb!(st, -18.500, -11.500,  2.800,  3.000, -17.500, -11.500, MAT_PROP)
    _add_aabb!(st, -18.500, -12.600,  3.000,  4.060, -11.760, -11.500, MAT_BLUE_CORR)
    _add_aabb!(st, -11.760, -11.500,  3.000,  4.060, -16.400, -11.760, MAT_BLUE_CORR)
    _add_aabb!(st, -17.800, -15.600,  0.000,  1.120, -16.800, -15.900, MAT_STEEL)
    _add_aabb!(st, -15.400, -14.600,  0.000,  3.000, -17.880, -17.400, MAT_LADDER)
    _add_aabb!(st, -22.200, -18.500,  0.000,  1.550, -17.000, -12.500, MAT_PROP)
    _add_aabb!(st, -22.000, -19.200,  0.000,  0.310,  -9.860,  -9.200, MAT_PROP)
    _add_aabb!(st, -22.000, -19.200,  0.240,  0.620, -10.520,  -9.860, MAT_PROP)
    _add_aabb!(st, -22.000, -19.200,  0.550,  0.930, -11.180, -10.520, MAT_PROP)
    _add_aabb!(st, -22.000, -19.200,  0.860,  1.240, -11.840, -11.180, MAT_PROP)
    _add_aabb!(st, -22.000, -19.200,  1.170,  1.550, -12.500, -11.840, MAT_PROP)
    _add_aabb!(st, -21.200, -20.660,  1.550,  1.840, -16.800, -14.800, MAT_PROP)
    _add_aabb!(st, -20.660, -20.120,  1.750,  2.130, -16.800, -14.800, MAT_PROP)
    _add_aabb!(st, -20.120, -19.580,  2.040,  2.420, -16.800, -14.800, MAT_PROP)
    _add_aabb!(st, -19.580, -19.040,  2.330,  2.710, -16.800, -14.800, MAT_PROP)
    _add_aabb!(st, -19.040, -18.500,  2.620,  3.000, -16.800, -14.800, MAT_PROP)
    _add_aabb!(st,  11.500,  18.500,  0.000,  2.800,  17.220,  17.500, MAT_CORR)
    _add_aabb!(st,  18.220,  18.500,  0.000,  2.800,  11.500,  17.220, MAT_CORR)
    _add_aabb!(st,  16.200,  18.500,  0.000,  2.800,  11.500,  11.780, MAT_CORR)
    _add_aabb!(st,  11.500,  13.800,  0.000,  2.800,  11.500,  11.780, MAT_CORR)
    _add_aabb!(st,  11.500,  11.780,  0.000,  2.800,  15.800,  17.220, MAT_CORR)
    _add_aabb!(st,  11.500,  11.780,  0.000,  2.800,  11.780,  13.400, MAT_CORR)
    _add_aabb!(st,  11.500,  18.500,  2.800,  3.000,  11.500,  17.500, MAT_PROP)
    _add_aabb!(st,  12.600,  18.500,  3.000,  4.060,  11.500,  11.760, MAT_CORR)
    _add_aabb!(st,  11.500,  11.760,  3.000,  4.060,  11.760,  16.400, MAT_CORR)
    _add_aabb!(st,  15.600,  17.800,  0.000,  1.120,  15.900,  16.800, MAT_STEEL)
    _add_aabb!(st,  14.600,  15.400,  0.000,  3.000,  17.400,  17.880, MAT_LADDER)
    _add_aabb!(st,  18.500,  22.200,  0.000,  1.550,  12.500,  17.000, MAT_PROP)
    _add_aabb!(st,  19.200,  22.000,  0.000,  0.310,   9.200,   9.860, MAT_PROP)
    _add_aabb!(st,  19.200,  22.000,  0.240,  0.620,   9.860,  10.520, MAT_PROP)
    _add_aabb!(st,  19.200,  22.000,  0.550,  0.930,  10.520,  11.180, MAT_PROP)
    _add_aabb!(st,  19.200,  22.000,  0.860,  1.240,  11.180,  11.840, MAT_PROP)
    _add_aabb!(st,  19.200,  22.000,  1.170,  1.550,  11.840,  12.500, MAT_PROP)
    _add_aabb!(st,  20.660,  21.200,  1.550,  1.840,  14.800,  16.800, MAT_PROP)
    _add_aabb!(st,  20.120,  20.660,  1.750,  2.130,  14.800,  16.800, MAT_PROP)
    _add_aabb!(st,  19.580,  20.120,  2.040,  2.420,  14.800,  16.800, MAT_PROP)
    _add_aabb!(st,  19.040,  19.580,  2.330,  2.710,  14.800,  16.800, MAT_PROP)
    _add_aabb!(st,  18.500,  19.040,  2.620,  3.000,  14.800,  16.800, MAT_PROP)
    _add_aabb!(st,  19.300,  21.900,  0.000,  5.400,  17.600,  22.600, MAT_PROP)
    _add_aabb!(st, -20.400, -13.200,  0.000,  3.850,  13.800,  14.250, MAT_CONC)
    _add_aabb!(st, -13.650, -13.200,  0.000,  3.850,  13.800,  20.600, MAT_CONC)
    _add_aabb!(st, -23.200, -13.200,  3.600,  4.100,  13.800,  22.800, MAT_PROP)
    _add_aabb!(st, -19.500, -17.500,  0.000,  1.180,  16.000,  16.400, MAT_WOOD)
    _add_aabb!(st, -21.080, -19.720,  0.000,  1.060,  14.980,  16.220, MAT_STEEL)
    _add_aabb!(st, -17.800, -16.800,  0.000,  2.250,  14.300,  15.200, MAT_STEEL)
    _add_aabb!(st, -10.400,  -9.200,  0.000,  3.300,  19.600,  22.800, MAT_BLUE_CORR)
    _add_aabb!(st, -23.400, -17.200,  0.000,  3.600,   9.200,   9.600, MAT_BLUE_CORR)
    _add_aabb!(st,  13.200,  20.400,  0.000,  3.850, -14.250, -13.800, MAT_CONC)
    _add_aabb!(st,  13.200,  13.650,  0.000,  3.850, -20.600, -13.800, MAT_CONC)
    _add_aabb!(st,  13.200,  23.200,  3.600,  4.100, -22.800, -13.800, MAT_PROP)
    _add_aabb!(st,  17.500,  19.500,  0.000,  1.180, -16.400, -16.000, MAT_WOOD)
    _add_aabb!(st,  19.720,  21.080,  0.000,  1.060, -16.220, -14.980, MAT_STEEL)
    return nothing
end

@noinline
function _build_yard09_map_p3!(st::SnapSimState)::Nothing
    _add_aabb!(st,  16.800,  17.800,  0.000,  2.250, -15.200, -14.300, MAT_STEEL)
    _add_aabb!(st,   9.200,  10.400,  0.000,  3.300, -22.800, -19.600, MAT_CORR)
    _add_aabb!(st,  17.200,  23.400,  0.000,  3.600,  -9.600,  -9.200, MAT_CORR)
    _add_aabb!(st,  -4.700,   2.700,  0.000,  2.430, -17.000, -16.740, MAT_BLUE_CORR)
    _add_aabb!(st,  -4.700,   2.700,  0.000,  2.430, -14.460, -14.200, MAT_BLUE_CORR)
    _add_aabb!(st,  -4.700,   2.700,  2.430,  2.650, -17.000, -14.200, MAT_BLUE_CORR)
    _add_aabb!(st,  -6.000,  -4.700,  0.000,  1.320, -16.400, -14.800, MAT_WOOD)
    _add_aabb!(st,  -2.700,   4.700,  0.000,  2.430,  14.200,  14.460, MAT_WOOD)
    _add_aabb!(st,  -2.700,   4.700,  0.000,  2.430,  16.740,  17.000, MAT_WOOD)
    _add_aabb!(st,  -2.700,   4.700,  2.430,  2.650,  14.200,  17.000, MAT_WOOD)
    _add_aabb!(st,   4.700,   6.000,  0.000,  1.320,  14.800,  16.400, MAT_WOOD)
    _add_aabb!(st, -19.400, -19.140,  0.000,  2.580,  -4.100,   3.100, MAT_CORR)
    _add_aabb!(st, -16.460, -16.200,  0.000,  2.580,  -4.100,   3.100, MAT_CORR)
    _add_aabb!(st, -19.400, -16.200,  2.580,  2.800,  -4.100,   3.100, MAT_CORR)
    _add_aabb!(st,  16.300,  19.300,  0.000,  2.650,  -2.500,   3.800, MAT_PROP)
    _add_aabb!(st,  16.600,  19.000,  0.000,  1.350,  -4.300,  -2.500, MAT_STEEL)
    _add_aabb!(st,  -9.680,  -9.320,  0.000,  1.180,  -7.750,  -5.250, MAT_WOOD)
    _add_aabb!(st,   9.320,   9.680,  0.000,  1.180,   5.250,   7.750, MAT_WOOD)
    _add_aabb!(st, -10.900,  -8.300,  0.000,  1.120,   4.900,   5.500, MAT_CONC)
    _add_aabb!(st,   8.300,  10.900,  0.000,  1.120,  -5.500,  -4.900, MAT_CONC)
    _add_aabb!(st, -10.560,  -9.840,  0.000,  1.100,   7.500,  10.100, MAT_CONC)
    _add_aabb!(st,   9.840,  10.560,  0.000,  1.100, -10.100,  -7.500, MAT_CONC)
    _add_aabb!(st, -17.750, -15.250,  0.000,  1.180,   7.020,   7.380, MAT_WOOD)
    _add_aabb!(st,  15.250,  17.750,  0.000,  1.180,  -7.380,  -7.020, MAT_WOOD)
    _add_aabb!(st,  -8.450,  -5.950,  0.000,  1.220, -10.660, -10.340, MAT_STEEL)
    _add_aabb!(st,   5.950,   8.450,  0.000,  1.220,  10.340,  10.660, MAT_STEEL)
    _add_aabb!(st,  -4.700,  -2.100,  0.000,  1.120, -10.800, -10.200, MAT_CONC)
    _add_aabb!(st,   2.100,   4.700,  0.000,  1.120,  10.200,  10.800, MAT_CONC)
    _add_aabb!(st, -14.880, -13.520,  0.000,  1.060,  -7.820,  -6.580, MAT_STEEL)
    _add_aabb!(st,  13.520,  14.880,  0.000,  1.060,   6.580,   7.820, MAT_STEEL)
    _add_aabb!(st, -22.050, -19.550,  0.000,  1.180,  -6.680,  -6.320, MAT_WOOD)
    _add_aabb!(st,  19.550,  22.050,  0.000,  1.180,   6.320,   6.680, MAT_WOOD)
    _add_aabb!(st, -22.100, -19.500,  0.000,  1.100,   3.440,   4.160, MAT_CONC)
    _add_aabb!(st,  19.500,  22.100,  0.000,  1.100,  -4.160,  -3.440, MAT_CONC)
    _add_aabb!(st,  -7.560,  -7.240,  0.000,  1.220, -21.050, -18.550, MAT_STEEL)
    _add_aabb!(st,   7.240,   7.560,  0.000,  1.220,  18.550,  21.050, MAT_STEEL)
    _add_aabb!(st,   1.500,   4.100,  0.000,  1.120, -20.500, -19.900, MAT_CONC)
    _add_aabb!(st,  -4.100,  -1.500,  0.000,  1.120,  19.900,  20.500, MAT_CONC)
    _add_aabb!(st,   9.320,   9.680,  0.000,  1.180, -16.850, -14.350, MAT_WOOD)
    _add_aabb!(st,  -9.680,  -9.320,  0.000,  1.180,  14.350,  16.850, MAT_WOOD)
    _add_aabb!(st, -12.650, -10.150,  0.000,  1.180,  18.220,  18.580, MAT_WOOD)
    _add_aabb!(st,  10.150,  12.650,  0.000,  1.180, -18.580, -18.220, MAT_WOOD)
    _add_aabb!(st,  -6.560,  -5.840,  0.000,  1.100,  18.900,  21.500, MAT_CONC)
    _add_aabb!(st,   5.840,   6.560,  0.000,  1.100, -21.500, -18.900, MAT_CONC)
    _add_aabb!(st,   6.550,   9.050,  0.000,  1.220,  10.640,  10.960, MAT_STEEL)
    _add_aabb!(st,  -9.050,  -6.550,  0.000,  1.220, -10.960, -10.640, MAT_STEEL)
    _add_aabb!(st,  11.120,  12.480,  0.000,  1.060,   5.180,   6.420, MAT_STEEL)
    _add_aabb!(st, -12.480, -11.120,  0.000,  1.060,  -6.420,  -5.180, MAT_STEEL)
    _add_aabb!(st,   5.250,   7.750,  0.000,  1.180,  -8.380,  -8.020, MAT_WOOD)
    _add_aabb!(st,  -7.750,  -5.250,  0.000,  1.180,   8.020,   8.380, MAT_WOOD)
    _add_aabb!(st,  -7.480,  -6.120,  0.000,  1.060,  11.180,  12.420, MAT_STEEL)
    _add_aabb!(st,   6.120,   7.480,  0.000,  1.060, -12.420, -11.180, MAT_STEEL)
    return nothing
end

function _build_yard09_map!(st::SnapSimState)::Nothing
    st.brush_count = Int32(0)
    st.arena_hx = 24.0
    st.arena_hz = 24.0
    _build_yard09_map_p1!(st)
    _build_yard09_map_p2!(st)
    _build_yard09_map_p3!(st)
    _set_flag!(st, Int32(1), -13.500, 0.000, 4.500)
    _set_flag!(st, Int32(2), 0.000, 0.000, 0.000)
    _set_flag!(st, Int32(3), 13.500, 0.000, -4.500)
    return nothing
end

# =============================================================================
# MAP 1: CONCOURSE (AIRPORT TERMINAL + MEZZANINE + JETBRIDGE + HOLLOW FUSELAGE)
# =============================================================================
@noinline
function _build_concourse_map_p1!(st::SnapSimState)::Nothing
    _add_aabb!(st, -59.000, -33.800,  0.000,  3.660, -11.500,  21.700, MAT_CONC)
    _add_aabb!(st, -34.500,   6.500,  0.000,  3.660, -40.500,  31.800, MAT_CONC)
    _add_aabb!(st, -44.600, -33.800,  0.000,  3.660,  21.700,  31.800, MAT_CONC)
    _add_aabb!(st, -20.500,   6.550,  0.000,  3.660,  31.800,  44.800, MAT_CONC)
    _add_aabb!(st, -33.800, -20.500,  0.000,  3.660,  31.800,  44.800, MAT_CONC)
    _add_aabb!(st,   6.500,  10.200,  0.000,  3.660, -39.500, -13.800, MAT_CONC)
    _add_aabb!(st,  10.200,  15.200,  0.000,  3.660, -39.500, -31.100, MAT_CONC)
    _add_aabb!(st,  10.200,  15.200,  0.000,  3.660, -24.500, -13.800, MAT_CONC)
    _add_aabb!(st, -59.300, -58.870,  3.660,  9.900, -11.500,  21.700, MAT_CONC)
    _add_aabb!(st, -59.300, -34.500,  3.660,  9.900, -11.900, -11.480, MAT_CONC)
    _add_aabb!(st, -59.300, -44.600,  3.660,  9.900,  21.400,  21.900, MAT_CONC)
    _add_aabb!(st, -58.870, -55.310,  3.660,  9.900, -11.480,  -6.930, MAT_CONC)
    _add_aabb!(st, -46.120, -28.690,  3.660,  9.900, -11.480,  -6.930, MAT_CONC)
    _add_aabb!(st, -58.870, -50.740,  3.660,  9.900,  17.670,  21.660, MAT_CONC)
    _add_aabb!(st, -44.400, -42.900,  3.660,  9.900,  -6.930,  -4.490, MAT_CONC)
    _add_aabb!(st, -44.400, -42.900,  3.660,  9.900,   3.060,   6.520, MAT_CONC)
    _add_aabb!(st, -44.400, -42.900,  3.660,  9.900,  15.000,  17.670, MAT_CONC)
    _add_aabb!(st, -44.400, -42.900,  7.460,  9.900,  -4.490,  15.000, MAT_PROP)
    _add_aabb!(st, -38.500, -35.750,  3.740,  6.260,  -2.020,  -1.940, MAT_GLASS)
    _add_aabb!(st, -35.650, -32.900,  3.740,  6.260,  -2.020,  -1.940, MAT_GLASS)
    _add_aabb!(st, -38.500, -35.750,  3.740,  6.260,   0.760,   0.840, MAT_GLASS)
    _add_aabb!(st, -35.650, -32.900,  3.740,  6.260,   0.760,   0.840, MAT_GLASS)
    _add_aabb!(st, -40.560, -40.480,  3.740,  6.260,  -1.930,   0.750, MAT_GLASS)
    _add_aabb!(st, -38.500, -35.750,  3.740,  6.260,   8.560,   8.640, MAT_GLASS)
    _add_aabb!(st, -35.650, -32.900,  3.740,  6.260,   8.560,   8.640, MAT_GLASS)
    _add_aabb!(st, -38.500, -35.750,  3.740,  6.260,  11.330,  11.410, MAT_GLASS)
    _add_aabb!(st, -35.650, -32.900,  3.740,  6.260,  11.330,  11.410, MAT_GLASS)
    _add_aabb!(st, -40.560, -40.480,  3.740,  6.260,   8.650,  11.320, MAT_GLASS)
    _add_aabb!(st, -42.640, -38.540,  3.660,  4.940,  12.680,  13.460, MAT_STEEL)
    _add_aabb!(st, -41.780, -41.100,  3.660,  6.040,  11.080,  11.240, MAT_STEEL)
    _add_aabb!(st, -41.780, -41.100,  3.660,  6.040,  12.200,  12.360, MAT_STEEL)
    _add_aabb!(st, -42.640, -38.540,  3.660,  4.940,   6.610,   7.390, MAT_STEEL)
    _add_aabb!(st, -41.780, -41.100,  3.660,  6.040,   7.710,   7.870, MAT_STEEL)
    _add_aabb!(st, -41.780, -41.100,  3.660,  6.040,   8.830,   8.990, MAT_STEEL)
    _add_aabb!(st, -42.640, -38.540,  3.660,  4.940,   2.190,   2.970, MAT_STEEL)
    _add_aabb!(st, -41.780, -41.100,  3.660,  6.040,   0.590,   0.750, MAT_STEEL)
    _add_aabb!(st, -41.780, -41.100,  3.660,  6.040,   1.710,   1.870, MAT_STEEL)
    _add_aabb!(st, -42.640, -38.540,  3.660,  4.940,  -3.940,  -3.160, MAT_STEEL)
    _add_aabb!(st, -41.780, -41.100,  3.660,  6.040,  -2.840,  -2.680, MAT_STEEL)
    _add_aabb!(st, -41.780, -41.100,  3.660,  6.040,  -1.720,  -1.560, MAT_STEEL)
    _add_aabb!(st, -58.400, -56.200,  3.660,  4.710,  -4.500,   4.000, MAT_CONC)
    _add_aabb!(st, -58.400, -56.200,  3.660,  4.710,   6.500,  15.000, MAT_CONC)
    _add_aabb!(st, -35.275, -33.725,  3.660,  9.900,  -6.925,  -5.375, MAT_CONC)
    _add_aabb!(st, -35.275, -33.725,  3.660,  9.900,   4.005,   5.555, MAT_CONC)
    _add_aabb!(st, -24.890, -20.690,  3.660,  4.580,   2.840,   6.840, MAT_CONC)
    _add_aabb!(st, -23.310, -22.270,  4.580,  8.860,   4.320,   5.360, MAT_WOOD)
    _add_aabb!(st, -23.770, -21.340,  3.660,  4.500,  15.110,  17.740, MAT_STEEL)
    _add_aabb!(st, -23.850, -21.260,  6.400,  6.780,  15.030,  17.820, MAT_STEEL)
    _add_aabb!(st, -23.700, -21.400,  4.520,  6.380,  15.100,  15.180, MAT_GLASS)
    _add_aabb!(st, -23.700, -21.400,  4.520,  6.380,  17.660,  17.740, MAT_GLASS)
    _add_aabb!(st, -23.780, -23.700,  4.520,  6.380,  15.180,  17.660, MAT_GLASS)
    _add_aabb!(st, -21.400, -21.320,  4.520,  6.380,  15.180,  17.660, MAT_GLASS)
    _add_aabb!(st, -23.330, -22.870,  4.500,  4.860,  15.670,  16.130, MAT_STEEL)
    _add_aabb!(st, -22.230, -21.770,  4.500,  4.960,  16.670,  17.130, MAT_STEEL)
    _add_aabb!(st, -22.830, -22.370,  4.500,  4.900,  16.170,  16.630, MAT_STEEL)
    _add_aabb!(st, -25.000, -20.640,  3.660,  9.900,  17.970,  19.540, MAT_CONC)
    _add_aabb!(st, -23.580, -21.980,  3.660,  9.900, -10.920,  -9.320, MAT_CONC)
    _add_aabb!(st, -23.705, -22.155,  3.660,  9.900,  29.315,  30.865, MAT_CONC)
    _add_aabb!(st, -44.640, -43.060,  3.660,  9.900,  17.670,  31.810, MAT_CONC)
    _add_aabb!(st, -44.640, -33.820,  3.660,  9.900,  31.400,  31.900, MAT_CONC)
    return nothing
end

@noinline
function _build_concourse_map_p2!(st::SnapSimState)::Nothing
    _add_aabb!(st, -42.750, -40.550,  3.740,  6.820,  17.680,  17.760, MAT_GLASS)
    _add_aabb!(st, -40.450, -38.250,  3.740,  6.820,  17.680,  17.760, MAT_GLASS)
    _add_aabb!(st, -35.310, -34.920,  3.660,  9.900,  17.760,  24.120, MAT_CONC)
    _add_aabb!(st, -35.310, -34.920,  3.660,  9.900,  26.200,  30.250, MAT_CONC)
    _add_aabb!(st, -43.060, -35.310,  3.660,  9.900,  27.450,  27.950, MAT_CONC)
    _add_aabb!(st, -42.800, -41.100,  3.660,  4.710,  20.900,  27.200, MAT_WOOD)
    _add_aabb!(st, -34.800, -33.500,  3.660,  4.800,  25.600,  30.400, MAT_WOOD)
    _add_aabb!(st, -33.850, -33.234,  3.660,  4.610,  31.780,  32.382, MAT_CONC)
    _add_aabb!(st, -33.294, -32.678,  3.660,  4.610,  32.322,  32.923, MAT_CONC)
    _add_aabb!(st, -32.738, -32.123,  3.660,  4.610,  32.863,  33.465, MAT_CONC)
    _add_aabb!(st, -32.182, -31.567,  3.660,  4.610,  33.405,  34.007, MAT_CONC)
    _add_aabb!(st, -31.627, -31.011,  3.660,  4.610,  33.947,  34.548, MAT_CONC)
    _add_aabb!(st, -31.071, -30.455,  3.660,  4.610,  34.488,  35.090, MAT_CONC)
    _add_aabb!(st, -30.515, -29.899,  3.660,  4.610,  35.030,  35.632, MAT_CONC)
    _add_aabb!(st, -29.959, -29.343,  3.660,  4.610,  35.572,  36.173, MAT_CONC)
    _add_aabb!(st, -29.403, -28.788,  3.660,  4.610,  36.113,  36.715, MAT_CONC)
    _add_aabb!(st, -28.848, -28.232,  3.660,  4.610,  36.655,  37.257, MAT_CONC)
    _add_aabb!(st, -28.292, -27.676,  3.660,  4.610,  37.197,  37.798, MAT_CONC)
    _add_aabb!(st, -27.736, -27.120,  3.660,  4.610,  37.738,  38.340, MAT_CONC)
    _add_aabb!(st, -27.180, -26.564,  3.660,  4.610,  38.280,  38.882, MAT_CONC)
    _add_aabb!(st, -26.624, -26.008,  3.660,  4.610,  38.822,  39.423, MAT_CONC)
    _add_aabb!(st, -26.068, -25.452,  3.660,  4.610,  39.363,  39.965, MAT_CONC)
    _add_aabb!(st, -25.513, -24.897,  3.660,  4.610,  39.905,  40.507, MAT_CONC)
    _add_aabb!(st, -24.957, -24.341,  3.660,  4.610,  40.447,  41.048, MAT_CONC)
    _add_aabb!(st, -24.401, -23.785,  3.660,  4.610,  40.988,  41.590, MAT_CONC)
    _add_aabb!(st, -23.845, -23.229,  3.660,  4.610,  41.530,  42.132, MAT_CONC)
    _add_aabb!(st, -23.289, -22.673,  3.660,  4.610,  42.072,  42.673, MAT_CONC)
    _add_aabb!(st, -22.733, -22.117,  3.660,  4.610,  42.613,  43.215, MAT_CONC)
    _add_aabb!(st, -22.178, -21.562,  3.660,  4.610,  43.155,  43.757, MAT_CONC)
    _add_aabb!(st, -21.622, -21.006,  3.660,  4.610,  43.697,  44.298, MAT_CONC)
    _add_aabb!(st, -21.066, -20.450,  3.660,  4.610,  44.238,  44.840, MAT_CONC)
    _add_aabb!(st, -33.760, -31.212,  4.620,  9.740,  31.870,  34.350, MAT_GLASS)
    _add_aabb!(st, -31.092, -28.544,  4.620,  9.740,  34.470,  36.950, MAT_GLASS)
    _add_aabb!(st, -28.424, -25.876,  4.620,  9.740,  37.070,  39.550, MAT_GLASS)
    _add_aabb!(st, -25.756, -23.208,  4.620,  9.740,  39.670,  42.150, MAT_GLASS)
    _add_aabb!(st, -23.088, -20.540,  4.620,  9.740,  42.270,  44.750, MAT_GLASS)
    _add_aabb!(st, -20.480,   6.550,  3.660,  9.900,  44.400,  44.900, MAT_CONC)
    _add_aabb!(st,   6.350,   6.650,  3.660,  9.900,  30.630,  44.810, MAT_CONC)
    _add_aabb!(st,   6.350,   6.650,  6.510,  9.900,  17.420,  26.580, MAT_CONC)
    _add_aabb!(st,   6.280,   6.620,  3.660,  4.510,  26.530,  30.630, MAT_CONC)
    _add_aabb!(st,   6.350,   6.650,  7.110,  9.900,  26.530,  30.630, MAT_CONC)
    _add_aabb!(st,   6.440,   6.540,  4.540,  7.080,  26.620,  28.560, MAT_GLASS)
    _add_aabb!(st,   6.440,   6.540,  4.540,  7.080,  28.640,  30.560, MAT_GLASS)
    _add_aabb!(st, -10.970,  -6.840,  3.660,  9.900,  30.500,  30.900, MAT_CONC)
    _add_aabb!(st,   3.650,   6.550,  3.660,  9.900,  30.500,  30.900, MAT_CONC)
    _add_aabb!(st, -10.970, -10.560,  3.660,  9.900,  30.630,  36.170, MAT_CONC)
    _add_aabb!(st, -10.970, -10.560,  3.660,  9.900,  38.200,  42.840, MAT_CONC)
    _add_aabb!(st,  -3.250,  -0.060,  3.660,  4.740,  33.170,  34.240, MAT_WOOD)
    _add_aabb!(st, -15.200, -10.000,  3.660,  9.900, -20.350, -19.950, MAT_CONC)
    _add_aabb!(st,  -6.000,  -3.170,  3.660,  9.900, -20.350, -19.950, MAT_CONC)
    _add_aabb!(st, -10.000,  -6.000,  7.060,  9.900, -20.350, -19.950, MAT_PROP)
    _add_aabb!(st, -15.500, -15.100,  3.660,  9.900, -20.230, -11.340, MAT_CONC)
    _add_aabb!(st, -15.500, -15.100,  3.660,  9.900,  -6.930,  -1.930, MAT_CONC)
    _add_aabb!(st, -14.200,   0.450,  3.660,  9.900,  -2.050,  -1.650, MAT_CONC)
    _add_aabb!(st,   0.350,   0.650,  3.660,  9.900, -20.230,  -9.630, MAT_CONC)
    _add_aabb!(st,   0.350,   0.650,  3.660,  9.900,  -5.250,  -1.650, MAT_CONC)
    _add_aabb!(st,  -8.475,  -7.125,  3.660,  8.150, -11.675, -10.325, MAT_CONC)
    _add_aabb!(st, -10.400,  -5.800,  3.660,  4.720, -12.600, -11.700, MAT_WOOD)
    _add_aabb!(st,  -6.600,  -5.800,  3.660,  4.720, -12.600,  -9.200, MAT_WOOD)
    _add_aabb!(st, -15.160, -14.560,  3.660,  5.960, -19.400, -12.200, MAT_WOOD)
    return nothing
end

@noinline
function _build_concourse_map_p3!(st::SnapSimState)::Nothing
    _add_aabb!(st,  -0.320,   0.260,  3.660,  5.960, -19.000, -10.600, MAT_WOOD)
    _add_aabb!(st, -13.800,  -1.450,  3.660,  4.710,  -2.800,  -2.060, MAT_WOOD)
    _add_aabb!(st, -14.600, -13.800,  3.660,  4.810,  -3.600,  -2.800, MAT_CONC)
    _add_aabb!(st,  -1.200,  -0.400,  3.660,  4.810,  -3.600,  -2.800, MAT_CONC)
    _add_aabb!(st, -12.760, -10.840,  3.660,  4.610,  -7.360,  -6.240, MAT_WOOD)
    _add_aabb!(st,  -4.760,  -2.840,  3.660,  4.610, -16.160, -15.040, MAT_WOOD)
    _add_aabb!(st, -14.200,  -9.840,  3.660,  9.900,   7.400,   7.700, MAT_CONC)
    _add_aabb!(st,  -5.680,   0.590,  3.660,  9.900,   7.400,   7.700, MAT_CONC)
    _add_aabb!(st, -10.950, -10.600,  3.660,  9.900,   8.790,  17.970, MAT_CONC)
    _add_aabb!(st,   0.350,   0.650,  3.660,  9.900,   7.400,  13.950, MAT_CONC)
    _add_aabb!(st, -15.420,   0.480,  3.660,  9.900,  19.100,  19.450, MAT_CONC)
    _add_aabb!(st,  -6.000,  -1.000,  3.660,  4.720,  19.450,  22.450, MAT_WOOD)
    _add_aabb!(st, -30.400, -30.030,  3.660,  9.900, -28.510, -11.340, MAT_CONC)
    _add_aabb!(st, -30.400, -25.400,  3.660,  9.900, -35.200, -28.510, MAT_CONC)
    _add_aabb!(st, -25.400, -22.470,  3.660,  9.900, -35.200, -33.300, MAT_CONC)
    _add_aabb!(st, -25.400, -22.470,  3.660,  9.900, -29.000, -28.510, MAT_CONC)
    _add_aabb!(st, -25.400, -22.470,  6.240,  9.900, -33.300, -29.000, MAT_CONC)
    _add_aabb!(st, -22.470, -12.310,  3.660,  9.900, -37.900, -35.030, MAT_CONC)
    _add_aabb!(st, -12.310,  -0.290,  3.660,  9.900, -39.600, -37.700, MAT_CONC)
    _add_aabb!(st,  -0.450,  -0.150,  3.660,  9.900, -39.600, -33.630, MAT_CONC)
    _add_aabb!(st,  -0.450,  -0.150,  3.660,  9.900, -22.040, -13.780, MAT_CONC)
    _add_aabb!(st, -27.800, -22.470,  3.660,  4.740, -28.000, -27.150, MAT_CONC)
    _add_aabb!(st, -23.000, -22.470,  3.660,  4.740, -33.300, -29.000, MAT_CONC)
    _add_aabb!(st, -28.307, -27.553,  3.660,  4.780, -22.392, -20.888, MAT_STEEL)
    _add_aabb!(st, -27.494, -26.186,  3.660,  4.780, -27.936, -27.184, MAT_STEEL)
    _add_aabb!(st, -26.084, -24.776,  3.660,  4.780, -27.936, -27.184, MAT_STEEL)
    _add_aabb!(st, -20.800, -18.200,  3.660,  4.620, -24.820, -23.180, MAT_WOOD)
    _add_aabb!(st, -20.800, -18.200,  3.660,  4.620, -33.020, -31.380, MAT_WOOD)
    _add_aabb!(st, -16.800, -14.200,  3.660,  4.620, -34.020, -32.380, MAT_WOOD)
    _add_aabb!(st, -12.200,  -7.800,  3.660,  4.540, -29.600, -28.000, MAT_CONC)
    _add_aabb!(st, -10.800,  -9.200,  3.660,  4.540, -31.000, -26.600, MAT_CONC)
    _add_aabb!(st, -16.575, -14.925,  3.660,  9.900, -28.325, -26.675, MAT_CONC)
    _add_aabb!(st,  -3.385,  -1.735,  3.660,  9.900, -28.325, -26.675, MAT_CONC)
    _add_aabb!(st,   5.895,   7.545,  3.660,  9.900, -28.325, -26.675, MAT_CONC)
    _add_aabb!(st,  -0.290,  16.710,  3.660, 10.700, -39.800, -39.350, MAT_CONC)
    _add_aabb!(st,   4.200,   7.600,  3.660,  4.710, -28.600, -26.400, MAT_CONC)
    _add_aabb!(st,  15.080,  15.160,  3.760,  4.800, -39.250, -35.250, MAT_GLASS)
    _add_aabb!(st,  15.080,  15.160,  3.760,  4.800, -35.150, -31.180, MAT_GLASS)
    _add_aabb!(st,  15.080,  15.160,  3.760,  4.800, -24.420, -19.350, MAT_GLASS)
    _add_aabb!(st,  15.080,  15.160,  3.760,  4.800, -19.250, -14.200, MAT_GLASS)
    _add_aabb!(st,  10.220,  15.060,  3.760,  4.800, -31.180, -31.100, MAT_GLASS)
    _add_aabb!(st,  10.220,  15.060,  3.760,  4.800, -24.500, -24.420, MAT_GLASS)
    _add_aabb!(st,  19.380,  20.400,  0.000,  0.366, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  18.360,  19.380,  0.216,  0.732, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  17.340,  18.360,  0.582,  1.098, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  16.320,  17.340,  0.948,  1.464, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  15.300,  16.320,  1.314,  1.830, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  14.280,  15.300,  1.680,  2.196, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  13.260,  14.280,  2.046,  2.562, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  12.240,  13.260,  2.412,  2.928, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  11.220,  12.240,  2.778,  3.294, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  10.200,  11.220,  3.144,  3.660, -31.080, -24.550, MAT_PROP)
    _add_aabb!(st,  18.360,  20.400,  0.000,  1.772, -31.140, -30.980, MAT_STEEL)
    _add_aabb!(st,  18.360,  20.400,  0.000,  1.772, -24.620, -24.460, MAT_STEEL)
    _add_aabb!(st,  18.360,  20.400,  0.000,  1.772, -29.060, -28.820, MAT_STEEL)
    _add_aabb!(st,  18.360,  20.400,  0.000,  1.772, -26.860, -26.600, MAT_STEEL)
    _add_aabb!(st,  16.320,  18.360,  0.000,  2.504, -31.140, -30.980, MAT_STEEL)
    _add_aabb!(st,  16.320,  18.360,  0.000,  2.504, -24.620, -24.460, MAT_STEEL)
    _add_aabb!(st,  16.320,  18.360,  0.582,  2.504, -29.060, -28.820, MAT_STEEL)
    _add_aabb!(st,  16.320,  18.360,  0.582,  2.504, -26.860, -26.600, MAT_STEEL)
    return nothing
end

@noinline
function _build_concourse_map_p4!(st::SnapSimState)::Nothing
    _add_aabb!(st,  14.280,  16.320,  0.000,  3.236, -31.140, -30.980, MAT_STEEL)
    _add_aabb!(st,  14.280,  16.320,  0.000,  3.236, -24.620, -24.460, MAT_STEEL)
    _add_aabb!(st,  14.280,  16.320,  1.314,  3.236, -29.060, -28.820, MAT_STEEL)
    _add_aabb!(st,  14.280,  16.320,  1.314,  3.236, -26.860, -26.600, MAT_STEEL)
    _add_aabb!(st,  12.240,  14.280,  2.046,  3.640, -31.140, -30.980, MAT_STEEL)
    _add_aabb!(st,  12.240,  14.280,  2.046,  3.640, -24.620, -24.460, MAT_STEEL)
    _add_aabb!(st,  12.240,  14.280,  2.046,  3.968, -29.060, -28.820, MAT_STEEL)
    _add_aabb!(st,  12.240,  14.280,  2.046,  3.968, -26.860, -26.600, MAT_STEEL)
    _add_aabb!(st,  10.200,  12.240,  2.778,  3.640, -31.140, -30.980, MAT_STEEL)
    _add_aabb!(st,  10.200,  12.240,  2.778,  3.640, -24.620, -24.460, MAT_STEEL)
    _add_aabb!(st,  10.200,  12.240,  2.778,  4.700, -29.060, -28.820, MAT_STEEL)
    _add_aabb!(st,  10.200,  12.240,  2.778,  4.700, -26.860, -26.600, MAT_STEEL)
    _add_aabb!(st,  16.710,  38.000,  0.000, 10.700, -39.850, -39.440, MAT_CONC)
    _add_aabb!(st,  37.950,  45.960,  0.000, 10.700, -34.000, -33.550, MAT_CONC)
    _add_aabb!(st,  45.650,  46.100,  0.000, 10.700, -33.600, -31.340, MAT_CONC)
    _add_aabb!(st,  45.650,  46.100,  0.000, 10.700, -23.290, -20.500, MAT_CONC)
    _add_aabb!(st,  45.600,  45.840,  0.000,  0.900, -31.340, -23.290, MAT_CONC)
    _add_aabb!(st,  45.680,  45.760,  0.940,  3.060, -31.200, -28.660, MAT_GLASS)
    _add_aabb!(st,  45.680,  45.760,  3.240,  6.720, -31.200, -28.660, MAT_GLASS)
    _add_aabb!(st,  45.680,  45.760,  6.880, 10.440, -31.200, -28.660, MAT_GLASS)
    _add_aabb!(st,  45.680,  45.760,  0.940,  3.060, -28.540, -26.060, MAT_GLASS)
    _add_aabb!(st,  45.680,  45.760,  3.240,  6.720, -28.540, -26.060, MAT_GLASS)
    _add_aabb!(st,  45.680,  45.760,  6.880, 10.440, -28.540, -26.060, MAT_GLASS)
    _add_aabb!(st,  45.680,  45.760,  0.940,  3.060, -25.940, -23.400, MAT_GLASS)
    _add_aabb!(st,  45.680,  45.760,  3.240,  6.720, -25.940, -23.400, MAT_GLASS)
    _add_aabb!(st,  45.680,  45.760,  6.880, 10.440, -25.940, -23.400, MAT_GLASS)
    _add_aabb!(st,  38.300,  38.769,  0.000,  0.900, -15.589, -15.120, MAT_CONC)
    _add_aabb!(st,  38.709,  39.179,  0.000,  0.900, -15.999, -15.529, MAT_CONC)
    _add_aabb!(st,  39.119,  39.588,  0.000,  0.900, -16.408, -15.939, MAT_CONC)
    _add_aabb!(st,  39.528,  39.998,  0.000,  0.900, -16.818, -16.348, MAT_CONC)
    _add_aabb!(st,  39.938,  40.407,  0.000,  0.900, -17.227, -16.758, MAT_CONC)
    _add_aabb!(st,  40.347,  40.817,  0.000,  0.900, -17.637, -17.167, MAT_CONC)
    _add_aabb!(st,  40.757,  41.226,  0.000,  0.900, -18.046, -17.577, MAT_CONC)
    _add_aabb!(st,  41.166,  41.636,  0.000,  0.900, -18.456, -17.986, MAT_CONC)
    _add_aabb!(st,  41.576,  42.045,  0.000,  0.900, -18.865, -18.396, MAT_CONC)
    _add_aabb!(st,  41.985,  42.454,  0.000,  0.900, -19.274, -18.805, MAT_CONC)
    _add_aabb!(st,  42.394,  42.864,  0.000,  0.900, -19.684, -19.214, MAT_CONC)
    _add_aabb!(st,  42.804,  43.273,  0.000,  0.900, -20.093, -19.624, MAT_CONC)
    _add_aabb!(st,  43.213,  43.683,  0.000,  0.900, -20.503, -20.033, MAT_CONC)
    _add_aabb!(st,  43.623,  44.092,  0.000,  0.900, -20.912, -20.443, MAT_CONC)
    _add_aabb!(st,  44.032,  44.502,  0.000,  0.900, -21.322, -20.852, MAT_CONC)
    _add_aabb!(st,  44.442,  44.911,  0.000,  0.900, -21.731, -21.262, MAT_CONC)
    _add_aabb!(st,  44.851,  45.321,  0.000,  0.900, -22.141, -21.671, MAT_CONC)
    _add_aabb!(st,  45.261,  45.730,  0.000,  0.900, -22.550, -22.081, MAT_CONC)
    _add_aabb!(st,  38.390,  40.727,  0.940,  3.060, -17.547, -15.210, MAT_GLASS)
    _add_aabb!(st,  38.390,  40.727,  3.240,  6.720, -17.547, -15.210, MAT_GLASS)
    _add_aabb!(st,  38.390,  40.727,  6.880, 10.440, -17.547, -15.210, MAT_GLASS)
    _add_aabb!(st,  40.847,  43.183,  0.940,  3.060, -20.003, -17.667, MAT_GLASS)
    _add_aabb!(st,  40.847,  43.183,  3.240,  6.720, -20.003, -17.667, MAT_GLASS)
    _add_aabb!(st,  40.847,  43.183,  6.880, 10.440, -20.003, -17.667, MAT_GLASS)
    _add_aabb!(st,  43.303,  45.640,  0.940,  3.060, -22.460, -20.123, MAT_GLASS)
    _add_aabb!(st,  43.303,  45.640,  3.240,  6.720, -22.460, -20.123, MAT_GLASS)
    _add_aabb!(st,  43.303,  45.640,  6.880, 10.440, -22.460, -20.123, MAT_GLASS)
    _add_aabb!(st,  26.400,  29.020,  0.040,  3.060, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  33.450,  35.800,  0.040,  3.060, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  35.900,  38.220,  0.040,  3.060, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  26.400,  29.020,  3.240,  6.720, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  26.400,  29.020,  6.880, 10.440, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  29.140,  33.330,  3.240,  6.720, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  29.140,  33.330,  6.880, 10.440, -14.000, -13.920, MAT_GLASS)
    return nothing
end

@noinline
function _build_concourse_map_p5!(st::SnapSimState)::Nothing
    _add_aabb!(st,  33.450,  35.800,  3.240,  6.720, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  33.450,  35.800,  6.880, 10.440, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  35.900,  38.220,  3.240,  6.720, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  35.900,  38.220,  6.880, 10.440, -14.000, -13.920, MAT_GLASS)
    _add_aabb!(st,  14.900,  26.270,  0.000,  7.620, -14.560, -13.780, MAT_CONC)
    _add_aabb!(st,  15.000,  16.440,  7.660, 10.440, -14.020, -13.940, MAT_GLASS)
    _add_aabb!(st,  16.560,  19.740,  7.660, 10.440, -14.020, -13.940, MAT_GLASS)
    _add_aabb!(st,  19.860,  23.040,  7.660, 10.440, -14.020, -13.940, MAT_GLASS)
    _add_aabb!(st,  23.160,  26.150,  7.660, 10.440, -14.020, -13.940, MAT_GLASS)
    _add_aabb!(st,  26.910,  28.710,  0.000, 10.700, -31.350, -29.550, MAT_CONC)
    _add_aabb!(st,  26.910,  28.710,  0.000, 10.700, -25.210, -23.410, MAT_CONC)
    _add_aabb!(st,  24.425,  26.175,  0.000, 10.700, -15.975, -14.225, MAT_CONC)
    _add_aabb!(st,  19.600,  24.200,  0.000,  2.380, -15.080, -14.600, MAT_STEEL)
    _add_aabb!(st,  37.280,  37.789,  0.000,  1.080, -18.049, -17.540, MAT_WOOD)
    _add_aabb!(st,  37.608,  38.117,  0.000,  1.080, -18.377, -17.868, MAT_WOOD)
    _add_aabb!(st,  37.937,  38.446,  0.000,  1.080, -18.706, -18.197, MAT_WOOD)
    _add_aabb!(st,  38.265,  38.775,  0.000,  1.080, -19.035, -18.525, MAT_WOOD)
    _add_aabb!(st,  38.594,  39.103,  0.000,  1.080, -19.363, -18.854, MAT_WOOD)
    _add_aabb!(st,  38.923,  39.432,  0.000,  1.080, -19.692, -19.183, MAT_WOOD)
    _add_aabb!(st,  39.251,  39.760,  0.000,  1.080, -20.020, -19.511, MAT_WOOD)
    _add_aabb!(st,  39.580,  40.089,  0.000,  1.080, -20.349, -19.840, MAT_WOOD)
    _add_aabb!(st,  39.908,  40.417,  0.000,  1.080, -20.677, -20.168, MAT_WOOD)
    _add_aabb!(st,  40.237,  40.746,  0.000,  1.080, -21.006, -20.497, MAT_WOOD)
    _add_aabb!(st,  40.565,  41.075,  0.000,  1.080, -21.335, -20.825, MAT_WOOD)
    _add_aabb!(st,  40.894,  41.403,  0.000,  1.080, -21.663, -21.154, MAT_WOOD)
    _add_aabb!(st,  41.223,  41.732,  0.000,  1.080, -21.992, -21.483, MAT_WOOD)
    _add_aabb!(st,  41.551,  42.060,  0.000,  1.080, -22.320, -21.811, MAT_WOOD)
    _add_aabb!(st,  39.010,  39.384,  0.000,  2.750, -16.904, -16.530, MAT_WOOD)
    _add_aabb!(st,  39.324,  39.699,  0.000,  2.750, -17.219, -16.844, MAT_WOOD)
    _add_aabb!(st,  39.639,  40.013,  0.000,  2.750, -17.533, -17.159, MAT_WOOD)
    _add_aabb!(st,  39.953,  40.327,  0.000,  2.750, -17.847, -17.473, MAT_WOOD)
    _add_aabb!(st,  40.267,  40.641,  0.000,  2.750, -18.161, -17.787, MAT_WOOD)
    _add_aabb!(st,  40.581,  40.956,  0.000,  2.750, -18.476, -18.101, MAT_WOOD)
    _add_aabb!(st,  40.896,  41.270,  0.000,  2.750, -18.790, -18.416, MAT_WOOD)
    _add_aabb!(st,  41.210,  41.584,  0.000,  2.750, -19.104, -18.730, MAT_WOOD)
    _add_aabb!(st,  41.524,  41.899,  0.000,  2.750, -19.419, -19.044, MAT_WOOD)
    _add_aabb!(st,  41.839,  42.213,  0.000,  2.750, -19.733, -19.359, MAT_WOOD)
    _add_aabb!(st,  42.153,  42.527,  0.000,  2.750, -20.047, -19.673, MAT_WOOD)
    _add_aabb!(st,  42.467,  42.841,  0.000,  2.750, -20.361, -19.987, MAT_WOOD)
    _add_aabb!(st,  42.781,  43.156,  0.000,  2.750, -20.676, -20.301, MAT_WOOD)
    _add_aabb!(st,  43.096,  43.470,  0.000,  2.750, -20.990, -20.616, MAT_WOOD)
    _add_aabb!(st,  36.980,  37.460,  0.000,  1.050, -18.520, -18.040, MAT_STEEL)
    _add_aabb!(st,  38.130,  38.610,  0.000,  1.050, -19.670, -19.190, MAT_STEEL)
    _add_aabb!(st,  39.280,  39.760,  0.000,  1.050, -20.820, -20.340, MAT_STEEL)
    _add_aabb!(st,  40.430,  40.910,  0.000,  1.050, -21.970, -21.490, MAT_STEEL)
    _add_aabb!(st,  30.800,  36.000,  0.000,  0.920, -18.875, -17.525, MAT_CONC)
    _add_aabb!(st,  36.825,  38.175,  0.000,  0.920, -29.200, -24.400, MAT_CONC)
    _add_aabb!(st,  23.750,  30.650,  0.000,  1.120, -38.920, -37.980, MAT_WOOD)
    _add_aabb!(st,  31.600,  36.800,  0.000,  0.880, -39.020, -38.080, MAT_CONC)
    _add_aabb!(st,  18.320,  21.100,  4.260,  7.520, -38.960, -38.880, MAT_GLASS)
    _add_aabb!(st,  21.300,  24.100,  4.260,  7.520, -38.960, -38.880, MAT_GLASS)
    _add_aabb!(st,  24.300,  27.100,  4.260,  7.520, -38.960, -38.880, MAT_GLASS)
    _add_aabb!(st,  27.300,  30.100,  4.260,  7.520, -38.960, -38.880, MAT_GLASS)
    _add_aabb!(st,  30.300,  33.100,  4.260,  7.520, -38.960, -38.880, MAT_GLASS)
    _add_aabb!(st,  33.300,  36.100,  4.260,  7.520, -38.960, -38.880, MAT_GLASS)
    _add_aabb!(st,   6.240,   6.520,  3.660,  4.510,  -9.600,  17.420, MAT_CONC)
    _add_aabb!(st,   6.340,   6.420,  4.540,  7.040,  -9.520,  -6.280, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  7.210,  9.760,  -9.520,  -6.280, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  4.540,  7.040,  -6.120,  -2.880, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  7.210,  9.760,  -6.120,  -2.880, MAT_GLASS)
    return nothing
end

@noinline
function _build_concourse_map_p6!(st::SnapSimState)::Nothing
    _add_aabb!(st,   6.340,   6.420,  4.540,  7.040,  -2.720,   0.520, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  7.210,  9.760,  -2.720,   0.520, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  4.540,  7.040,   0.680,   3.920, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  7.210,  9.760,   0.680,   3.920, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  4.540,  7.040,   4.080,   7.320, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  7.210,  9.760,   4.080,   7.320, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  4.540,  7.040,   7.480,  10.720, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  7.210,  9.760,   7.480,  10.720, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  4.540,  7.040,  10.880,  14.120, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  7.210,  9.760,  10.880,  14.120, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  4.540,  7.040,  14.280,  17.340, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  7.210,  9.760,  14.280,  17.340, MAT_GLASS)
    _add_aabb!(st,   6.340,   6.420,  7.210,  9.760, -13.240,  -9.660, MAT_GLASS)
    _add_aabb!(st,   6.440,  14.910,  0.000,  3.660, -13.780,  -3.220, MAT_CONC)
    _add_aabb!(st,  13.000,  14.880,  3.660,  4.520,  -5.250,  -3.450, MAT_STEEL)
    _add_aabb!(st,  13.300,  14.900,  3.660,  5.380,  -6.850,  -5.150, MAT_STEEL)
    _add_aabb!(st,  13.550,  14.900,  3.660,  6.120,  -8.350,  -6.750, MAT_STEEL)
    _add_aabb!(st,  14.910,  25.630,  0.000,  3.660, -13.780,  -3.220, MAT_CONC)
    _add_aabb!(st,  14.910,  25.630,  3.660,  6.700, -13.780, -13.450, MAT_CONC)
    _add_aabb!(st,  14.910,  15.250,  3.660,  6.700, -13.450, -12.100, MAT_CONC)
    _add_aabb!(st,  14.910,  15.250,  3.660,  6.700, -10.200,  -3.220, MAT_CONC)
    _add_aabb!(st,  25.300,  25.630,  3.660,  4.540, -13.450,  -3.220, MAT_CONC)
    _add_aabb!(st,  25.300,  25.630,  5.940,  6.700, -13.450,  -3.220, MAT_CONC)
    _add_aabb!(st,  25.300,  25.630,  4.540,  5.940, -13.450, -11.400, MAT_CONC)
    _add_aabb!(st,  25.300,  25.630,  4.540,  5.940,  -9.000,  -7.800, MAT_CONC)
    _add_aabb!(st,  25.300,  25.630,  4.540,  5.940,  -5.400,  -3.220, MAT_CONC)
    _add_aabb!(st,  25.430,  25.510,  4.560,  5.920, -11.360,  -9.040, MAT_GLASS)
    _add_aabb!(st,  25.430,  25.510,  4.560,  5.920,  -7.760,  -5.440, MAT_GLASS)
    _add_aabb!(st,  14.910,  19.800,  3.660,  4.540,  -3.550,  -3.220, MAT_CONC)
    _add_aabb!(st,  14.910,  19.800,  5.940,  6.700,  -3.550,  -3.220, MAT_CONC)
    _add_aabb!(st,  14.910,  16.400,  4.540,  5.940,  -3.550,  -3.220, MAT_CONC)
    _add_aabb!(st,  19.000,  19.800,  4.540,  5.940,  -3.550,  -3.220, MAT_CONC)
    _add_aabb!(st,  16.440,  18.960,  4.560,  5.920,  -3.420,  -3.340, MAT_GLASS)
    _add_aabb!(st,  22.400,  25.630,  3.660,  6.700,  -3.550,  -3.220, MAT_CONC)
    _add_aabb!(st,  15.650,  17.550,  6.700,  7.840,  -5.980,  -4.420, MAT_STEEL)
    _add_aabb!(st,  22.350,  24.050,  6.700,  7.660,  -5.780,  -4.420, MAT_STEEL)
    _add_aabb!(st,   6.440,  14.840,  6.700,  7.740, -11.720, -11.580, MAT_STEEL)
    _add_aabb!(st,  19.980,  20.120,  3.660,  4.700,  -3.220,  -1.520, MAT_STEEL)
    _add_aabb!(st,  20.000,  22.420,  3.660,  4.700,  -1.640,  -1.520, MAT_STEEL)
    _add_aabb!(st,  14.800,  25.750,  6.400,  6.700, -13.850,  -3.120, MAT_CONC)
    _add_aabb!(st,   6.440,  14.840,  6.420,  6.700, -13.850, -11.600, MAT_CONC)
    _add_aabb!(st,  20.000,  22.400,  3.440,  3.660,  -3.220,  -1.550, MAT_STEEL)
    _add_aabb!(st,  25.956,  26.400,  0.000,  0.407,  -3.180,  -1.580, MAT_PROP)
    _add_aabb!(st,  25.511,  25.956,  0.433,  0.813,  -3.180,  -1.580, MAT_PROP)
    _add_aabb!(st,  25.067,  25.511,  0.840,  1.220,  -3.180,  -1.580, MAT_PROP)
    _add_aabb!(st,  24.622,  25.067,  1.247,  1.627,  -3.180,  -1.580, MAT_PROP)
    _add_aabb!(st,  24.178,  24.622,  1.653,  2.033,  -3.180,  -1.580, MAT_PROP)
    _add_aabb!(st,  23.733,  24.178,  2.060,  2.440,  -3.180,  -1.580, MAT_PROP)
    _add_aabb!(st,  23.289,  23.733,  2.467,  2.847,  -3.180,  -1.580, MAT_PROP)
    _add_aabb!(st,  22.844,  23.289,  2.873,  3.253,  -3.180,  -1.580, MAT_PROP)
    _add_aabb!(st,  22.400,  22.844,  3.280,  3.660,  -3.180,  -1.580, MAT_PROP)
    _add_aabb!(st,  18.600,  21.400,  6.700, 10.950, -12.700,  -8.100, MAT_STEEL)
    _add_aabb!(st,  25.480,  25.960,  0.000,  6.700, -13.090, -12.470, MAT_LADDER)
    _add_aabb!(st,   6.440,   9.860,  3.380,  3.660,  17.420,  26.530, MAT_CONC)
    _add_aabb!(st,   6.440,   9.860,  6.510,  6.860,  17.420,  26.530, MAT_CONC)
    _add_aabb!(st,   6.440,   9.860,  3.660,  6.510,  17.320,  17.680, MAT_CONC)
    _add_aabb!(st,   6.440,   9.860,  3.660,  6.510,  26.200,  26.580, MAT_CONC)
    _add_aabb!(st,   9.550,   9.880,  3.660,  6.510,  17.680,  20.550, MAT_CONC)
    _add_aabb!(st,   9.550,   9.880,  3.660,  6.510,  23.430,  26.200, MAT_CONC)
    _add_aabb!(st,   9.590,  23.670,  3.400,  3.660,  20.550,  23.430, MAT_STEEL)
    return nothing
end

@noinline
function _build_concourse_map_p7!(st::SnapSimState)::Nothing
    _add_aabb!(st,  21.060,  23.670,  3.400,  3.660,  17.420,  20.550, MAT_STEEL)
    _add_aabb!(st,   9.590,  23.670,  6.510,  6.810,  20.550,  23.430, MAT_STEEL)
    _add_aabb!(st,  21.060,  23.670,  6.510,  6.810,  17.420,  20.550, MAT_STEEL)
    _add_aabb!(st,   9.590,  21.060,  3.660,  4.710,  20.420,  20.660, MAT_STEEL)
    _add_aabb!(st,   9.680,  12.140,  4.740,  6.410,  20.500,  20.580, MAT_GLASS)
    _add_aabb!(st,  12.260,  15.340,  4.740,  6.410,  20.500,  20.580, MAT_GLASS)
    _add_aabb!(st,  15.460,  18.540,  4.740,  6.410,  20.500,  20.580, MAT_GLASS)
    _add_aabb!(st,  18.660,  20.940,  4.740,  6.410,  20.500,  20.580, MAT_GLASS)
    _add_aabb!(st,   9.590,  16.090,  3.660,  6.510,  23.320,  23.560, MAT_STEEL)
    _add_aabb!(st,  17.980,  23.670,  3.660,  6.510,  23.320,  23.560, MAT_STEEL)
    _add_aabb!(st,  16.050,  18.020,  5.960,  6.510,  23.320,  23.560, MAT_STEEL)
    _add_aabb!(st,  23.480,  23.740,  3.660,  6.510,  17.420,  23.560, MAT_STEEL)
    _add_aabb!(st,  20.940,  21.180,  3.660,  6.510,  17.420,  20.550, MAT_STEEL)
    _add_aabb!(st,  19.650,  20.350,  0.000,  3.400,  21.350,  22.650, MAT_STEEL)
    _add_aabb!(st,  16.050,  18.250,  3.440,  3.660,  23.430,  25.100, MAT_STEEL)
    _add_aabb!(st,  11.600,  12.045,  0.000,  0.366,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  12.045,  12.490,  0.352,  0.732,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  12.490,  12.935,  0.718,  1.098,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  12.935,  13.380,  1.084,  1.464,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  13.380,  13.825,  1.450,  1.830,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  13.825,  14.270,  1.816,  2.196,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  14.270,  14.715,  2.182,  2.562,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  14.715,  15.160,  2.548,  2.928,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  15.160,  15.605,  2.914,  3.294,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  15.605,  16.050,  3.280,  3.660,  23.480,  25.060, MAT_PROP)
    _add_aabb!(st,  17.400,  50.800,  3.750,  4.000,  12.070,  17.370, MAT_STEEL)
    _add_aabb!(st,  21.000,  23.600,  3.660,  3.840,  17.350,  18.050, MAT_STEEL)
    _add_aabb!(st,  21.000,  23.600,  3.840,  4.000,  16.950,  17.400, MAT_STEEL)
    _add_aabb!(st,  17.400,  51.200,  6.950,  7.500,  12.070,  17.370, MAT_STEEL)
    _add_aabb!(st,  16.200,  17.500,  4.000,  5.120,  12.470,  16.970, MAT_STEEL)
    _add_aabb!(st,  17.340,  17.420,  5.160,  5.880,  13.760,  14.180, MAT_GLASS)
    _add_aabb!(st,  17.340,  17.420,  5.160,  5.880,  14.230,  15.210, MAT_GLASS)
    _add_aabb!(st,  17.340,  17.420,  5.160,  5.880,  15.260,  15.680, MAT_GLASS)
    _add_aabb!(st,  18.350,  19.050,  4.000,  5.240,  13.820,  14.380, MAT_PROP)
    _add_aabb!(st,  18.350,  19.050,  4.000,  5.240,  15.060,  15.620, MAT_PROP)
    _add_aabb!(st,  17.850,  18.700,  4.000,  4.850,  14.500,  14.940, MAT_STEEL)
    _add_aabb!(st,  24.600,  29.200,  4.000,  5.200,  12.190,  13.490, MAT_PROP)
    _add_aabb!(st,  37.000,  49.000,  4.000,  5.200,  12.190,  13.490, MAT_PROP)
    _add_aabb!(st,  24.600,  29.200,  4.000,  5.200,  15.950,  17.250, MAT_PROP)
    _add_aabb!(st,  37.000,  49.000,  4.000,  5.200,  15.950,  17.250, MAT_PROP)
    _add_aabb!(st,  17.400,  19.600,  4.000,  6.950,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  19.500,  29.800,  4.000,  5.160,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  19.500,  29.800,  5.880,  6.950,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  32.600,  50.600,  4.000,  5.160,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  32.600,  50.600,  5.880,  6.950,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  19.500,  21.000,  4.000,  5.160,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  19.500,  21.000,  5.880,  6.950,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  23.600,  33.800,  4.000,  5.160,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  23.600,  33.800,  5.880,  6.950,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  36.400,  50.600,  4.000,  5.160,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  36.400,  50.600,  5.880,  6.950,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  19.500,  19.688,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  19.688,  20.062,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  20.062,  20.438,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  20.438,  20.812,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  20.812,  21.000,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  19.500,  19.688,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  19.688,  20.062,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  20.062,  20.438,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  20.438,  20.812,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    return nothing
end

@noinline
function _build_concourse_map_p8!(st::SnapSimState)::Nothing
    _add_aabb!(st,  20.812,  21.000,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  21.000,  21.217,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  21.217,  21.650,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  21.650,  22.083,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  22.083,  22.517,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  22.517,  22.950,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  22.950,  23.383,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  23.383,  23.600,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  23.600,  23.867,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  23.867,  24.400,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  24.400,  24.933,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  24.933,  25.467,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  25.467,  26.000,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  26.000,  26.533,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  26.533,  26.800,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  23.600,  23.867,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  23.867,  24.400,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  24.400,  24.933,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  24.933,  25.467,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  25.467,  26.000,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  26.000,  26.533,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  26.533,  26.800,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  26.800,  27.050,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  27.050,  27.550,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  27.550,  28.050,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  28.050,  28.550,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  28.550,  29.050,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  29.050,  29.550,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  29.550,  29.800,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  26.800,  27.050,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  27.050,  27.550,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  27.550,  28.050,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  28.050,  28.550,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  28.550,  29.050,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  29.050,  29.550,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  29.550,  29.800,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  29.800,  30.033,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  30.033,  30.500,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  30.500,  30.967,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  30.967,  31.433,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  31.433,  31.900,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  31.900,  32.367,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  32.367,  32.600,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  32.600,  32.900,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  32.900,  33.500,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  33.500,  33.800,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  32.600,  32.900,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  32.900,  33.500,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  33.500,  33.800,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  33.800,  34.017,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  34.017,  34.450,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  34.450,  34.883,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  34.883,  35.317,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  35.317,  35.750,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  35.750,  36.183,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  36.183,  36.400,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  36.400,  36.625,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  36.625,  37.075,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  37.075,  37.525,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  37.525,  37.975,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    return nothing
end

@noinline
function _build_concourse_map_p9!(st::SnapSimState)::Nothing
    _add_aabb!(st,  37.975,  38.425,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  38.425,  38.875,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  38.875,  39.325,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  39.325,  39.775,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  39.775,  40.000,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  36.400,  36.625,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  36.625,  37.075,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  37.075,  37.525,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  37.525,  37.975,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  37.975,  38.425,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  38.425,  38.875,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  38.875,  39.325,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  39.325,  39.775,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  39.775,  40.000,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  40.000,  40.225,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  40.225,  40.675,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  40.675,  41.125,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  41.125,  41.575,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  41.575,  42.025,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  42.025,  42.475,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  42.475,  42.925,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  42.925,  43.375,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  43.375,  43.600,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  40.000,  40.225,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  40.225,  40.675,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  40.675,  41.125,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  41.125,  41.575,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  41.575,  42.025,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  42.025,  42.475,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  42.475,  42.925,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  42.925,  43.375,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  43.375,  43.600,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  43.600,  43.825,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  43.825,  44.275,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  44.275,  44.725,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  44.725,  45.175,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  45.175,  45.625,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  45.625,  46.075,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  46.075,  46.525,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  46.525,  46.975,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  46.975,  47.200,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  43.600,  43.825,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  43.825,  44.275,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  44.275,  44.725,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  44.725,  45.175,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  45.175,  45.625,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  45.625,  46.075,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  46.075,  46.525,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  46.525,  46.975,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  46.975,  47.200,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  47.200,  47.413,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  47.413,  47.838,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  47.838,  48.263,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  48.263,  48.688,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  48.688,  49.113,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  49.113,  49.538,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  49.538,  49.962,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  49.962,  50.388,  5.180,  5.860,  11.990,  12.070, MAT_GLASS)
    _add_aabb!(st,  50.388,  50.600,  5.160,  5.880,  11.850,  12.150, MAT_STEEL)
    _add_aabb!(st,  47.200,  47.413,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    return nothing
end

@noinline
function _build_concourse_map_p10!(st::SnapSimState)::Nothing
    _add_aabb!(st,  47.413,  47.838,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  47.838,  48.263,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  48.263,  48.688,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  48.688,  49.113,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  49.113,  49.538,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  49.538,  49.962,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  49.962,  50.388,  5.180,  5.860,  17.370,  17.450, MAT_GLASS)
    _add_aabb!(st,  50.388,  50.600,  5.160,  5.880,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  17.400,  19.600,  4.000,  6.950,  17.290,  17.590, MAT_STEEL)
    _add_aabb!(st,  22.500,  41.000,  2.420,  3.750,  12.470,  16.970, MAT_STEEL)
    _add_aabb!(st,  49.300,  56.500,  4.650,  6.450,  10.270,  11.930, MAT_STEEL)
    _add_aabb!(st,  49.300,  56.500,  4.650,  6.450,  17.510,  19.170, MAT_STEEL)
    _add_aabb!(st,  35.437,  43.087,  3.381,  4.144,   8.753,  12.070, MAT_STEEL)
    _add_aabb!(st,  39.112,  45.263,  3.684,  4.291,   5.435,   8.753, MAT_STEEL)
    _add_aabb!(st,  42.787,  47.438,  3.986,  4.439,   2.117,   5.435, MAT_STEEL)
    _add_aabb!(st,  46.462,  49.613,  4.289,  4.586,  -1.200,   2.117, MAT_STEEL)
    _add_aabb!(st,  35.437,  43.087,  3.381,  4.144,  17.370,  20.727, MAT_STEEL)
    _add_aabb!(st,  39.112,  45.263,  3.684,  4.291,  20.727,  24.085, MAT_STEEL)
    _add_aabb!(st,  42.787,  47.438,  3.986,  4.439,  24.085,  27.443, MAT_STEEL)
    _add_aabb!(st,  46.462,  49.613,  4.289,  4.586,  27.443,  30.800, MAT_STEEL)
    _add_aabb!(st,  50.400,  51.100,  4.000,  6.950,  12.070,  13.700, MAT_STEEL)
    _add_aabb!(st,  50.400,  51.100,  4.000,  6.950,  15.740,  17.370, MAT_STEEL)
    _add_aabb!(st,  21.200,  22.400,  0.000,  2.450,  14.170,  15.270, MAT_STEEL)
    _add_aabb!(st,  41.500,  43.200,  0.000,  2.450,  10.870,  12.270, MAT_STEEL)
    _add_aabb!(st,  41.500,  43.200,  0.000,  2.450,  17.170,  18.570, MAT_STEEL)
    _add_aabb!(st,  30.000,  32.400,  3.450,  4.000,  11.293,  12.070, MAT_PROP)
    _add_aabb!(st,  30.000,  32.400,  3.050,  3.600,  10.516,  11.293, MAT_PROP)
    _add_aabb!(st,  30.000,  32.400,  2.650,  3.200,   9.739,  10.516, MAT_PROP)
    _add_aabb!(st,  30.000,  32.400,  2.250,  2.800,   8.962,   9.739, MAT_PROP)
    _add_aabb!(st,  30.000,  32.400,  1.850,  2.400,   8.185,   8.962, MAT_PROP)
    _add_aabb!(st,  30.000,  32.400,  1.450,  2.000,   7.408,   8.185, MAT_PROP)
    _add_aabb!(st,  30.000,  32.400,  1.050,  1.600,   6.631,   7.408, MAT_PROP)
    _add_aabb!(st,  30.000,  32.400,  0.650,  1.200,   5.854,   6.631, MAT_PROP)
    _add_aabb!(st,  30.000,  32.400,  0.250,  0.800,   5.077,   5.854, MAT_PROP)
    _add_aabb!(st,  30.000,  32.400,  0.000,  0.400,   4.300,   5.077, MAT_PROP)
    _add_aabb!(st,  33.515,  35.755,  3.450,  4.000,  16.883,  18.782, MAT_PROP)
    _add_aabb!(st,  32.985,  35.225,  3.050,  3.600,  17.448,  19.348, MAT_PROP)
    _add_aabb!(st,  32.455,  34.695,  2.650,  3.200,  18.012,  19.912, MAT_PROP)
    _add_aabb!(st,  31.925,  34.165,  2.250,  2.800,  18.578,  20.477, MAT_PROP)
    _add_aabb!(st,  31.395,  33.635,  1.850,  2.400,  19.143,  21.043, MAT_PROP)
    _add_aabb!(st,  30.865,  33.105,  1.450,  2.000,  19.707,  21.607, MAT_PROP)
    _add_aabb!(st,  30.335,  32.575,  1.050,  1.600,  20.273,  22.172, MAT_PROP)
    _add_aabb!(st,  29.805,  32.045,  0.650,  1.200,  20.838,  22.738, MAT_PROP)
    _add_aabb!(st,  29.275,  31.515,  0.250,  0.800,  21.402,  23.302, MAT_PROP)
    _add_aabb!(st,  28.745,  30.985,  0.000,  0.400,  21.968,  23.867, MAT_PROP)
    _add_aabb!(st,  56.160,  56.800,  0.000,  0.400,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st,  55.520,  56.160,  0.420,  0.800,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st,  54.880,  55.520,  0.820,  1.200,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st,  54.240,  54.880,  1.220,  1.600,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st,  53.600,  54.240,  1.620,  2.000,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st,  52.960,  53.600,  2.020,  2.400,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st,  52.320,  52.960,  2.420,  2.800,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st,  51.680,  52.320,  2.820,  3.200,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st,  51.040,  51.680,  3.220,  3.600,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st,  50.400,  51.040,  3.620,  4.000,  13.750,  15.690, MAT_PROP)
    _add_aabb!(st, -59.300, -33.800,  9.900, 10.400, -11.900,  21.900, MAT_CONC)
    _add_aabb!(st, -34.000,   6.600,  9.900, 10.400, -40.000,  44.800, MAT_CONC)
    _add_aabb!(st,   6.600,  15.200, 10.700, 11.200, -40.000, -13.800, MAT_CONC)
    _add_aabb!(st,  15.200,  46.000, 10.700, 11.200, -40.000, -13.800, MAT_CONC)
    _add_aabb!(st, -44.600, -33.800,  9.900, 10.400,  21.900,  31.900, MAT_CONC)
    return nothing
end

@noinline
function _build_concourse_map_p11!(st::SnapSimState)::Nothing
    _add_aabb!(st,  34.945,  38.775,  0.000,  1.640,  -4.005,  -0.165, MAT_STEEL)
    _add_aabb!(st,  48.485,  52.335,  0.000,  1.640,  -9.205,  -5.365, MAT_STEEL)
    _add_aabb!(st,  44.645,  48.465,  0.000,  3.300,  -7.295,  -3.445, MAT_STEEL)
    _add_aabb!(st,  46.565,  50.395,  0.000,  3.300,  -5.355,  -1.525, MAT_STEEL)
    _add_aabb!(st,  46.545,  50.405,  0.000,  3.300, -11.125,  -7.295, MAT_STEEL)
    _add_aabb!(st,  49.455,  53.305,  0.000,  3.300,   7.395,  11.215, MAT_STEEL)
    _add_aabb!(st,  53.895,  56.165,  0.000,  3.300, -38.355, -34.515, MAT_STEEL)
    _add_aabb!(st,  34.945,  36.855,  0.000,  1.640,  -5.925,  -4.015, MAT_STEEL)
    _add_aabb!(st,  55.145,  57.305,  0.000,  1.640, -28.165, -24.225, MAT_STEEL)
    _add_aabb!(st,  46.025,  47.935,  0.000,  1.640, -22.595, -20.685, MAT_STEEL)
    _add_aabb!(st,  47.275,  49.385,  0.000,  1.640, -38.355, -34.515, MAT_STEEL)
    _add_aabb!(st,  54.175,  58.015,  0.000,  1.640,  16.505,  20.345, MAT_STEEL)
    _add_aabb!(st,  36.425,  40.265,  0.000,  1.640,  28.405,  30.325, MAT_STEEL)
    _add_aabb!(st,  43.675,  47.525,  0.000,  1.640,  11.225,  15.085, MAT_STEEL)
    _add_aabb!(st,  47.555,  51.435,  0.000,  1.640,  11.225,  15.085, MAT_STEEL)
    _add_aabb!(st,  36.575,  38.485,  0.000,  1.640,  10.125,  13.955, MAT_STEEL)
    _add_aabb!(st,  36.575,  38.485,  0.000,  1.640,   8.195,  10.105, MAT_STEEL)
    _add_aabb!(st,  17.375,  21.205,  0.000,  3.300,  -3.195,   0.645, MAT_STEEL)
    _add_aabb!(st,  21.345,  25.185,  0.000,  3.300,   8.575,  12.425, MAT_STEEL)
    _add_aabb!(st,  19.415,  23.255,  0.000,  3.300,   6.645,  10.495, MAT_STEEL)
    _add_aabb!(st,  15.545,  19.395,  0.000,  3.300,   6.645,  10.495, MAT_STEEL)
    _add_aabb!(st,  17.485,  21.345,  0.000,  3.300,  10.085,  14.365, MAT_STEEL)
    _add_aabb!(st,  33.015,  34.925,  0.000,  1.640,  -2.075,  -0.165, MAT_STEEL)
    _add_aabb!(st,  31.530,  36.830,  0.000,  1.480,  -8.020,  -6.140, MAT_STEEL)
    _add_aabb!(st,  57.110,  59.410,  0.000,  2.750,  -2.010,   0.390, MAT_STEEL)
    _add_aabb!(st,  57.140,  59.380,  0.000,  3.050,   0.430,   6.330, MAT_STEEL)
    _add_aabb!(st,  56.840,  57.320,  0.000,  3.050,   1.970,   2.590, MAT_LADDER)
    _add_aabb!(st,  52.530,  53.370,  0.000,  2.200, -19.610, -18.770, MAT_CONC)
    _add_aabb!(st,  13.400,  14.240,  0.000,  2.200,  -2.970,  -2.130, MAT_CONC)
    _add_aabb!(st,  10.020,  10.860,  0.000,  2.200,  10.240,  11.080, MAT_CONC)
    _add_aabb!(st,  49.870,  53.310,  0.000,  1.700, -18.185, -16.095, MAT_STEEL)
    _add_aabb!(st,  12.340,  14.220,  0.000,  0.990,  16.670,  17.270, MAT_CONC)
    _add_aabb!(st,  25.730,  27.610,  0.000,  0.990,  -5.720,  -5.120, MAT_CONC)
    _add_aabb!(st,   1.320,   1.920,  3.660,  4.650,  26.690,  28.570, MAT_CONC)
    _add_aabb!(st,   1.440,   2.040,  3.660,  4.650,  25.730,  26.670, MAT_CONC)
    _add_aabb!(st,  32.089,  32.871,  0.000,  1.020, -37.759, -34.421, MAT_STEEL)
    _add_aabb!(st,  39.661,  42.999,  0.000,  1.020, -33.581, -32.799, MAT_STEEL)
    _add_aabb!(st,  28.556,  31.724,  0.000,  1.020, -33.361, -32.579, MAT_STEEL)
    _add_aabb!(st,  38.169,  38.951,  0.000,  1.020, -29.349, -26.011, MAT_STEEL)
    _add_aabb!(st,  24.171,  27.509,  0.000,  1.020, -33.361, -32.579, MAT_STEEL)
    _add_aabb!(st,  20.621,  23.959,  0.000,  1.020, -33.361, -32.579, MAT_STEEL)
    _add_aabb!(st,  19.629,  20.411,  0.000,  1.020, -39.259, -35.921, MAT_STEEL)
    _add_aabb!(st,  19.629,  20.411,  0.000,  1.020, -37.129, -33.791, MAT_STEEL)
    _add_aabb!(st,  36.569,  37.351,  0.000,  1.020, -37.850, -35.010, MAT_STEEL)
    _add_aabb!(st,  19.711,  23.049,  0.000,  1.020, -23.821, -23.039, MAT_STEEL)
    _add_aabb!(st,  27.379,  28.161,  0.000,  1.020, -21.179, -17.841, MAT_STEEL)
    _add_aabb!(st,  13.929,  14.711,  3.660,  4.680, -20.469, -17.131, MAT_STEEL)
    _add_aabb!(st,  10.370,  13.770,  3.660,  4.680, -40.239, -39.121, MAT_STEEL)
    _add_aabb!(st,  10.504,  13.776,  0.000,  1.020, -41.218, -39.542, MAT_STEEL)
    _add_aabb!(st,  -8.859,  -5.521,  3.660,  4.680, -21.051, -20.269, MAT_STEEL)
    _add_aabb!(st, -12.839,  -9.501,  3.660,  4.680, -21.051, -20.269, MAT_STEEL)
    _add_aabb!(st, -24.469, -21.131,  3.660,  4.680,   2.189,   2.971, MAT_STEEL)
    _add_aabb!(st, -24.469, -21.131,  3.660,  4.680,   6.689,   7.471, MAT_STEEL)
    _add_aabb!(st, -32.719, -29.381,  3.660,  4.680,  16.779,  17.561, MAT_STEEL)
    _add_aabb!(st, -58.841, -58.059,  3.660,  4.680,   5.951,   9.289, MAT_STEEL)
    _add_aabb!(st, -58.841, -58.059,  3.660,  4.680,   9.851,  13.189, MAT_STEEL)
    _add_aabb!(st, -23.869, -21.171,  3.660,  4.680,  14.089,  14.871, MAT_STEEL)
    _add_aabb!(st, -24.761, -23.979,  3.660,  4.680,  15.141,  17.839, MAT_STEEL)
    _add_aabb!(st, -21.101, -20.319,  3.660,  4.680,  15.141,  17.839, MAT_STEEL)
    _add_aabb!(st, -11.791, -11.009,  3.660,  4.680,   9.321,  12.659, MAT_STEEL)
    return nothing
end

@noinline
function _build_concourse_map_p12!(st::SnapSimState)::Nothing
    _add_aabb!(st, -11.781, -10.999,  3.660,  4.680,  13.881,  17.219, MAT_STEEL)
    _add_aabb!(st, -15.319, -11.981,  3.660,  4.680,  17.159,  17.941, MAT_STEEL)
    _add_aabb!(st, -29.995, -27.085,  3.660,  4.680,  31.654,  34.566, MAT_STEEL)
    _add_aabb!(st, -22.445, -19.535,  3.660,  4.680,  39.354,  42.266, MAT_STEEL)
    _add_aabb!(st, -18.919, -15.581,  3.660,  4.680,  42.019,  42.801, MAT_STEEL)
    _add_aabb!(st, -15.319, -11.981,  3.660,  4.680,  42.019,  42.801, MAT_STEEL)
    _add_aabb!(st,   6.587,   9.493,  3.660,  4.680,  25.399,  26.181, MAT_STEEL)
    _add_aabb!(st,   6.587,   9.493,  3.660,  4.680,  17.709,  18.491, MAT_STEEL)
    _add_aabb!(st,   0.599,   1.381,  3.660,  4.680,   9.241,  12.579, MAT_STEEL)
    _add_aabb!(st,   5.459,   6.241,  3.660,  4.680,   3.781,   7.119, MAT_STEEL)
    _add_aabb!(st,   5.459,   6.241,  3.660,  4.680,  -0.999,   2.339, MAT_STEEL)
    _add_aabb!(st,   5.459,   6.241,  3.660,  4.680,  -9.369,  -6.031, MAT_STEEL)
    _add_aabb!(st,  11.672,  13.628,  3.660,  4.580, -15.189, -14.191, MAT_PROP)
    _add_aabb!(st,   8.002,   9.958,  3.660,  4.580, -15.189, -14.191, MAT_PROP)
    _add_aabb!(st,   7.192,   9.148,  3.660,  4.580, -39.099, -38.101, MAT_PROP)
    _add_aabb!(st,   4.032,   5.988,  3.660,  4.580, -39.099, -38.101, MAT_PROP)
    _add_aabb!(st,   0.872,   2.828,  3.660,  4.580, -39.099, -38.101, MAT_PROP)
    _add_aabb!(st,   9.292,  10.288,  3.660,  4.580, -38.108, -36.152, MAT_PROP)
    _add_aabb!(st,  -0.158,   0.838,  3.660,  4.580, -37.988, -36.032, MAT_PROP)
    _add_aabb!(st, -14.168, -13.172,  3.660,  4.580,   0.072,   2.028, MAT_PROP)
    _add_aabb!(st,  -3.448,  -1.492,  3.660,  4.580,  -1.899,  -0.901, MAT_PROP)
    _add_aabb!(st, -41.838, -39.882,  3.660,  4.580,  17.821,  18.819, MAT_PROP)
    _add_aabb!(st,  58.410,  62.050,  0.000,  1.480, -15.862, -14.258, MAT_STEEL)
    _add_aabb!(st,   6.460,  10.100,  0.000,  1.480,  -0.162,   1.442, MAT_STEEL)
    _add_aabb!(st,  23.401,  24.999,  0.000,  1.480,  25.781,  29.419, MAT_STEEL)
    _add_aabb!(st,  58.430,  62.070,  0.000,  1.480, -17.982, -16.378, MAT_STEEL)
    _add_aabb!(st,  -3.892,  -0.048,  3.660,  5.140, -24.176, -22.024, MAT_STEEL)
    _add_aabb!(st,  12.752,  16.668,  3.660,  5.140, -43.428, -40.092, MAT_STEEL)
    _add_aabb!(st, -18.542, -16.938,  3.660,  5.140, -10.000,  -6.360, MAT_STEEL)
    _add_aabb!(st, -28.731, -25.209,  3.660,  5.140,  -0.139,   3.699, MAT_STEEL)
    _add_aabb!(st, -12.272, -10.308,  3.660,  5.140,  25.208,  28.992, MAT_STEEL)
    _add_aabb!(st,  23.612,  24.788,  0.000,  1.050,  29.930,  31.670, MAT_STEEL)
    _add_aabb!(st,  23.612,  24.788,  0.000,  1.050,  32.230,  33.970, MAT_STEEL)
    _add_aabb!(st,  27.080,  28.520,  0.000,  2.350, -29.736, -28.584, MAT_STEEL)
    _add_aabb!(st,   0.415,   1.565,  3.660,  6.010,   2.350,   3.790, MAT_STEEL)
    _add_aabb!(st,   1.884,   4.356,  3.660,  4.540,  -5.317,  -4.403, MAT_STEEL)
    _add_aabb!(st, -19.576, -17.024,  3.660,  4.540,  10.345,  11.695, MAT_STEEL)
    _add_aabb!(st, -14.300, -12.860,  3.660,  6.010,   8.634,   9.786, MAT_STEEL)
    _add_aabb!(st,  33.290,  33.890,  0.000,  0.920, -22.560, -21.960, MAT_CONC)
    _add_aabb!(st,  38.420,  39.020,  0.000,  0.920, -33.500, -32.900, MAT_CONC)
    _add_aabb!(st,  27.500,  28.100,  0.000,  0.920, -25.890, -25.290, MAT_CONC)
    _add_aabb!(st,  27.730,  28.330,  0.000,  0.920, -33.250, -32.650, MAT_CONC)
    _add_aabb!(st,   8.860,   9.460,  3.660,  4.580, -33.310, -32.710, MAT_CONC)
    _add_aabb!(st,  15.040,  15.640,  0.000,  0.920, -32.460, -31.860, MAT_CONC)
    _add_aabb!(st,  14.050,  14.650,  3.660,  4.580, -21.330, -20.730, MAT_CONC)
    _add_aabb!(st,  13.930,  14.530,  3.660,  4.580, -39.890, -39.290, MAT_CONC)
    _add_aabb!(st,  -2.790,  -2.190,  3.660,  4.580, -33.210, -32.610, MAT_CONC)
    _add_aabb!(st, -16.310, -15.710,  3.660,  4.580, -33.540, -32.940, MAT_CONC)
    _add_aabb!(st, -21.830, -21.230,  3.660,  4.580, -10.430,  -9.830, MAT_CONC)
    _add_aabb!(st, -28.530, -27.930,  3.660,  4.580, -10.430,  -9.830, MAT_CONC)
    _add_aabb!(st, -24.330, -23.730,  3.660,  4.580, -10.430,  -9.830, MAT_CONC)
    _add_aabb!(st,   2.100,   2.700,  3.660,  4.580,  -4.120,  -3.520, MAT_CONC)
    _add_aabb!(st, -11.700, -11.100,  3.660,  4.580,  12.990,  13.590, MAT_CONC)
    _add_aabb!(st, -16.180, -15.580,  3.660,  4.580,  17.410,  18.010, MAT_CONC)
    _add_aabb!(st, -30.450, -29.850,  3.660,  4.580,  31.370,  31.970, MAT_CONC)
    _add_aabb!(st, -19.720, -19.120,  3.660,  4.580,  42.110,  42.710, MAT_CONC)
    _add_aabb!(st, -11.720, -11.120,  3.660,  4.580,  42.110,  42.710, MAT_CONC)
    _add_aabb!(st,  23.410,  24.050,  0.000,  0.920,   9.740,  10.380, MAT_STEEL)
    _add_aabb!(st,  46.870,  47.510,  0.000,  0.920,  -1.480,  -0.840, MAT_STEEL)
    _add_aabb!(st,  56.520,  57.160,  0.000,  0.920,   1.220,   1.860, MAT_STEEL)
    return nothing
end

@noinline
function _build_concourse_map_p13!(st::SnapSimState)::Nothing
    _add_aabb!(st,  56.520,  57.160,  0.000,  0.920,   2.020,   2.660, MAT_STEEL)
    _add_aabb!(st,  54.640,  55.280,  0.000,  0.920,   3.910,   4.550, MAT_STEEL)
    _add_aabb!(st,  12.750,  13.390,  0.000,  0.920,  -3.070,  -2.430, MAT_STEEL)
    _add_aabb!(st,  11.980,  12.620,  0.000,  0.920,  -3.060,  -2.420, MAT_STEEL)
    _add_aabb!(st,  53.950,  54.590,  0.000,  0.920, -23.590, -22.950, MAT_STEEL)
    _add_aabb!(st,  17.080,  17.720,  6.710,  7.630, -10.850, -10.210, MAT_STEEL)
    _add_aabb!(st,  17.080,  17.720,  6.710,  7.630, -11.610, -10.970, MAT_STEEL)
    _add_aabb!(st,  12.590,  13.230,  3.660,  4.580,  -4.290,  -3.650, MAT_STEEL)
    _add_aabb!(st,  36.870,  37.350,  0.000,  0.780, -18.740, -18.260, MAT_STEEL)
    _add_aabb!(st,  37.840,  38.320,  0.000,  0.780, -19.540, -19.060, MAT_STEEL)
    _add_aabb!(st,  38.840,  39.320,  0.000,  0.780, -20.590, -20.110, MAT_STEEL)
    _add_aabb!(st,  39.970,  40.450,  0.000,  0.780, -21.180, -20.700, MAT_STEEL)
    _add_aabb!(st,  13.740,  14.220,  3.660,  4.440, -38.930, -38.450, MAT_STEEL)
    _add_aabb!(st, -23.570, -23.090,  3.660,  4.440, -12.710, -12.230, MAT_STEEL)
    _add_aabb!(st, -22.470, -21.990,  3.660,  4.440, -12.710, -12.230, MAT_STEEL)
    _add_aabb!(st, -22.270, -21.790,  3.660,  4.440, -14.070, -13.590, MAT_STEEL)
    _add_aabb!(st, -23.940, -23.460,  3.660,  4.440, -14.070, -13.590, MAT_STEEL)
    _add_aabb!(st, -22.470, -21.990,  3.660,  4.440, -15.370, -14.890, MAT_STEEL)
    _add_aabb!(st, -23.940, -23.460,  3.660,  4.440, -15.370, -14.890, MAT_STEEL)
    _add_aabb!(st,  33.345,  33.815,  0.000,  0.920,  -0.069,   2.329, MAT_CONC)
    _add_aabb!(st,  20.145,  20.615,  0.000,  0.920,  27.781,  30.179, MAT_CONC)
    _add_aabb!(st,  51.831,  54.229,  0.000,  0.920, -22.655, -22.185, MAT_CONC)
    _add_aabb!(st,  33.345,  33.815,  0.000,  0.920,   2.511,   4.909, MAT_CONC)
    _add_aabb!(st,  54.392,  56.789,  0.000,  0.920, -22.665, -22.195, MAT_CONC)
    _add_aabb!(st,  56.961,  59.358,  0.000,  0.920, -22.665, -22.195, MAT_CONC)
    _add_aabb!(st,  38.631,  41.029,  0.000,  0.920,  11.415,  11.885, MAT_CONC)
    _add_aabb!(st,  59.015,  59.485,  0.000,  0.920, -25.139, -22.741, MAT_CONC)
    _add_aabb!(st,  59.015,  59.485,  0.000,  0.920, -27.729, -25.331, MAT_CONC)
    _add_aabb!(st,  59.015,  59.485,  0.000,  0.920, -30.319, -27.921, MAT_CONC)
    _add_aabb!(st,  59.015,  59.485,  0.000,  0.920, -32.919, -30.521, MAT_CONC)
    _add_aabb!(st,  59.015,  59.485,  0.000,  0.920, -35.509, -33.111, MAT_CONC)
    _add_aabb!(st,  59.015,  59.485,  0.000,  0.920, -38.099, -35.701, MAT_CONC)
    _add_aabb!(st,  56.861,  59.259,  0.000,  0.920, -38.775, -38.305, MAT_CONC)
    _add_aabb!(st,  54.291,  56.689,  0.000,  0.920, -39.005, -38.535, MAT_CONC)
    _add_aabb!(st,  51.711,  54.109,  0.000,  0.920, -39.005, -38.535, MAT_CONC)
    _add_aabb!(st,  49.131,  51.529,  0.000,  0.920, -39.005, -38.535, MAT_CONC)
    _add_aabb!(st,  46.053,  48.827,  0.000,  0.920, -39.006, -38.534, MAT_CONC)
    _add_aabb!(st,  59.456,  61.484,  0.000,  0.920, -22.493, -20.467, MAT_CONC)
    _add_aabb!(st,  61.266,  63.294,  0.000,  0.920, -20.693, -18.667, MAT_CONC)
    _add_aabb!(st,  62.905,  63.375,  0.000,  0.920, -18.509, -16.111, MAT_CONC)
    _add_aabb!(st,  62.905,  63.375,  0.000,  0.920, -15.918, -13.042, MAT_CONC)
    _add_aabb!(st,  60.911,  63.309,  0.000,  0.920, -12.925, -12.455, MAT_CONC)
    _add_aabb!(st,  60.305,  60.775,  0.000,  0.920, -12.799, -10.401, MAT_CONC)
    _add_aabb!(st,  60.305,  60.775,  0.000,  0.920, -10.199,  -7.801, MAT_CONC)
    _add_aabb!(st,  60.381,  62.779,  0.000,  0.920,  -7.705,  -7.235, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,  -7.159,  -4.761, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,  -4.589,  -2.191, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,  -2.019,   0.379, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,   0.511,   2.909, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,   3.091,   5.489, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,   5.651,   8.049, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,   8.221,  10.619, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,  10.781,  13.179, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,  13.351,  15.749, MAT_CONC)
    _add_aabb!(st,  62.405,  62.875,  0.000,  0.920,  15.911,  18.309, MAT_CONC)
    _add_aabb!(st,  61.516,  62.864,  0.000,  0.920,  18.462,  20.858, MAT_CONC)
    _add_aabb!(st,  60.228,  61.832,  0.000,  0.920,  20.884,  23.196, MAT_CONC)
    _add_aabb!(st,  58.211,  60.389,  0.000,  0.920,  23.067,  24.913, MAT_CONC)
    _add_aabb!(st,  56.074,  58.346,  0.000,  0.920,  24.635,  26.325, MAT_CONC)
    _add_aabb!(st,  53.934,  56.206,  0.000,  0.920,  26.025,  27.715, MAT_CONC)
    return nothing
end

@noinline
function _build_concourse_map_p14!(st::SnapSimState)::Nothing
    _add_aabb!(st,  51.745,  54.055,  0.000,  0.920,  27.457,  29.063, MAT_CONC)
    _add_aabb!(st,  49.051,  51.809,  0.000,  0.920,  28.740,  30.460, MAT_CONC)
    _add_aabb!(st,  46.621,  49.019,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  44.051,  46.449,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  41.461,  43.858,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  38.892,  41.289,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  36.311,  38.709,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  33.752,  36.149,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  31.162,  33.559,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  28.572,  30.968,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  26.012,  28.409,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  23.451,  25.848,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  20.892,  23.288,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  18.332,  20.729,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  15.771,  18.168,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  13.192,  15.588,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,  10.632,  13.028,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,   8.022,  10.418,  0.000,  0.920,  30.295,  30.765, MAT_CONC)
    _add_aabb!(st,   5.826,   7.854,  0.000,  0.920,  28.627,  30.653, MAT_CONC)
    _add_aabb!(st,   6.850,   9.125,  0.000,  0.560,  -0.190,   1.080, MAT_PROP)
    _add_aabb!(st,   8.685,   9.895,  0.000,  0.560,   0.215,   1.425, MAT_PROP)
    _add_aabb!(st,  28.880,  30.695,  0.000,  0.560,  21.655,  23.750, MAT_PROP)
    _add_aabb!(st,  30.225,  31.435,  0.000,  0.560,  21.235,  22.445, MAT_PROP)
    _add_aabb!(st,  31.195,  33.080,  0.000,  0.560,  19.510,  21.185, MAT_PROP)
    _add_aabb!(st,  59.395,  61.670,  0.000,  0.560, -17.610, -16.340, MAT_PROP)
    _add_aabb!(st,  58.635,  59.845,  0.000,  0.560, -17.965, -16.755, MAT_PROP)
    _add_aabb!(st,  10.745,  11.495,  3.660,  4.220, -39.525, -38.775, MAT_PROP)
    _add_aabb!(st,  14.630,  15.890,  4.410,  4.810, -41.780, -40.520, MAT_PROP)
    _add_aabb!(st,  13.365,  14.575,  3.660,  4.220, -43.065, -41.855, MAT_PROP)
    _add_aabb!(st,  14.510,  15.750,  3.660,  4.220, -41.880, -40.640, MAT_PROP)
    _add_aabb!(st,  13.785,  14.995,  4.070,  4.630, -42.325, -41.115, MAT_PROP)
    _add_aabb!(st,  -2.865,  -2.115,  3.660,  4.220, -33.775, -33.025, MAT_PROP)
    _add_aabb!(st, -27.260, -26.000,  4.410,  4.810,   1.900,   3.160, MAT_PROP)
    _add_aabb!(st, -28.065, -26.855,  3.660,  4.220,   0.285,   1.495, MAT_PROP)
    _add_aabb!(st, -27.340, -25.640,  3.660,  4.220,   1.340,   3.010, MAT_PROP)
    _add_aabb!(st, -27.885, -26.675,  4.070,  4.630,   1.115,   2.325, MAT_PROP)
    _add_aabb!(st, -16.495, -15.285,  3.660,  4.020,  -2.325,  -1.115, MAT_PROP)
    _add_aabb!(st,   3.210,   4.450,  3.660,  4.180,  -4.430,  -3.190, MAT_PROP)
    _add_aabb!(st,   3.210,   4.450,  4.190,  4.570,  -4.430,  -3.190, MAT_PROP)
    _add_aabb!(st,   3.195,   4.465,  0.000,  0.560,  -4.515,  -3.245, MAT_PROP)
    _add_aabb!(st, -12.210, -10.950,  4.410,  4.810,  27.250,  28.510, MAT_PROP)
    _add_aabb!(st, -11.615, -10.405,  3.660,  4.220,  25.515,  26.725, MAT_PROP)
    _add_aabb!(st, -12.160, -10.920,  3.660,  4.220,  27.090,  28.330, MAT_PROP)
    _add_aabb!(st, -12.075, -10.865,  4.070,  4.630,  26.235,  27.445, MAT_PROP)
    _add_aabb!(st,   4.685,   6.185,  3.660,  4.220,  10.955,  12.175, MAT_PROP)
    _add_aabb!(st, -52.310, -51.690,  3.660,  4.220,   3.890,   4.510, MAT_PROP)
    _add_aabb!(st, -50.770, -50.230,  3.660,  4.100,   4.830,   5.370, MAT_PROP)
    _add_aabb!(st, -47.540, -46.860,  3.660,  4.180,  -2.540,  -1.860, MAT_PROP)
    _add_aabb!(st, -46.790, -46.210,  3.660,  4.220,  12.310,  12.890, MAT_PROP)
    _add_aabb!(st, -39.820, -39.180,  3.660,  4.140,   4.480,   5.120, MAT_PROP)
    _add_aabb!(st, -37.480, -36.920,  3.660,  4.220,  11.720,  12.280, MAT_PROP)
    _add_aabb!(st, -18.910, -18.290,  3.660,  4.200,   8.090,   8.710, MAT_PROP)
    _add_aabb!(st, -27.740, -27.060,  3.660,  4.220,  12.160,  12.840, MAT_PROP)
    _add_aabb!(st, -30.500, -29.900,  3.660,  4.180,  27.200,  27.800, MAT_PROP)
    _add_aabb!(st, -24.820, -24.180,  3.660,  4.120,  30.880,  31.520, MAT_PROP)
    _add_aabb!(st, -16.810, -16.190,  3.660,  4.220, -25.510, -24.890, MAT_PROP)
    _add_aabb!(st, -14.080, -13.520,  3.660,  4.100, -24.780, -24.220, MAT_PROP)
    _add_aabb!(st,  -4.520,  -3.880,  3.660,  4.220, -23.320, -22.680, MAT_PROP)
    _add_aabb!(st,   1.900,   2.500,  3.660,  4.180, -26.700, -26.100, MAT_PROP)
    _add_aabb!(st,   5.070,   5.730,  3.660,  4.140, -19.530, -18.870, MAT_PROP)
    return nothing
end

@noinline
function _build_concourse_map_p15!(st::SnapSimState)::Nothing
    _add_aabb!(st,   7.510,   8.090,  3.660,  4.220, -32.890, -32.310, MAT_PROP)
    _add_aabb!(st,  22.480,  23.120,  0.000,  0.560, -21.820, -21.180, MAT_PROP)
    _add_aabb!(st,  24.220,  24.780,  0.000,  0.420, -17.080, -16.520, MAT_PROP)
    _add_aabb!(st,  30.270,  31.650,  0.000,  0.560, -30.750, -29.470, MAT_PROP)
    _add_aabb!(st,  35.490,  36.110,  0.000,  0.540, -22.510, -21.890, MAT_PROP)
    _add_aabb!(st,  38.860,  39.540,  0.000,  0.560, -29.740, -29.060, MAT_PROP)
    _add_aabb!(st,  28.110,  28.690,  0.000,  0.480, -16.290, -15.710, MAT_PROP)
    _add_aabb!(st,  34.880,  35.520,  0.000,  0.560, -15.720, -15.080, MAT_PROP)
    _add_aabb!(st,   1.290,   1.910,  3.660,  4.200,  -6.710,  -6.090, MAT_PROP)
    _add_aabb!(st,   4.510,   5.090,  3.660,  4.120,   9.910,  10.490, MAT_PROP)
    _add_aabb!(st,  29.070,  29.730,  0.000,  0.560,  -5.130,  -4.470, MAT_PROP)
    _add_aabb!(st,  38.290,  38.910,  0.000,  0.520,   0.890,   1.510, MAT_PROP)
    _add_aabb!(st,  43.880,  44.520,  0.000,  0.560,  10.080,  10.720, MAT_PROP)
    _add_aabb!(st,  24.210,  24.790,  0.000,  0.480,  22.510,  23.090, MAT_PROP)
    _add_aabb!(st,  45.960,  60.800,  0.000,  4.400, -39.200, -38.750, MAT_CONC)
    _add_aabb!(st,  59.400,  59.950,  0.000,  4.400, -38.800, -21.500, MAT_CONC)
    _add_aabb!(st,  61.130,  61.570,  0.000,  4.400, -21.500,  21.500, MAT_CONC)
    _add_aabb!(st,   6.550,  51.200,  0.000,  4.400,  30.230,  30.670, MAT_CONC)
    _add_aabb!(st,  60.849,  61.330,  0.000,  0.550,  21.470,  21.903, MAT_CONC)
    _add_aabb!(st,  60.428,  60.909,  0.000,  0.550,  21.843,  22.276, MAT_CONC)
    _add_aabb!(st,  60.007,  60.488,  0.000,  0.550,  22.216,  22.649, MAT_CONC)
    _add_aabb!(st,  59.587,  60.068,  0.000,  0.550,  22.589,  23.022, MAT_CONC)
    _add_aabb!(st,  59.166,  59.647,  0.000,  0.550,  22.962,  23.395, MAT_CONC)
    _add_aabb!(st,  58.745,  59.226,  0.000,  0.550,  23.335,  23.767, MAT_CONC)
    _add_aabb!(st,  58.324,  58.805,  0.000,  0.550,  23.708,  24.140, MAT_CONC)
    _add_aabb!(st,  57.903,  58.384,  0.000,  0.550,  24.080,  24.513, MAT_CONC)
    _add_aabb!(st,  57.482,  57.963,  0.000,  0.550,  24.453,  24.886, MAT_CONC)
    _add_aabb!(st,  57.062,  57.542,  0.000,  0.550,  24.826,  25.259, MAT_CONC)
    _add_aabb!(st,  56.641,  57.122,  0.000,  0.550,  25.199,  25.632, MAT_CONC)
    _add_aabb!(st,  56.220,  56.701,  0.000,  0.550,  25.572,  26.005, MAT_CONC)
    _add_aabb!(st,  55.799,  56.280,  0.000,  0.550,  25.945,  26.378, MAT_CONC)
    _add_aabb!(st,  55.378,  55.859,  0.000,  0.550,  26.318,  26.751, MAT_CONC)
    _add_aabb!(st,  54.957,  55.438,  0.000,  0.550,  26.691,  27.124, MAT_CONC)
    _add_aabb!(st,  54.537,  55.018,  0.000,  0.550,  27.064,  27.497, MAT_CONC)
    _add_aabb!(st,  54.116,  54.597,  0.000,  0.550,  27.437,  27.870, MAT_CONC)
    _add_aabb!(st,  53.695,  54.176,  0.000,  0.550,  27.810,  28.242, MAT_CONC)
    _add_aabb!(st,  53.274,  53.755,  0.000,  0.550,  28.183,  28.615, MAT_CONC)
    _add_aabb!(st,  52.853,  53.334,  0.000,  0.550,  28.555,  28.988, MAT_CONC)
    _add_aabb!(st,  52.432,  52.913,  0.000,  0.550,  28.928,  29.361, MAT_CONC)
    _add_aabb!(st,  52.012,  52.493,  0.000,  0.550,  29.301,  29.734, MAT_CONC)
    _add_aabb!(st,  51.591,  52.072,  0.000,  0.550,  29.674,  30.107, MAT_CONC)
    _add_aabb!(st,  51.170,  51.651,  0.000,  0.550,  30.047,  30.480, MAT_CONC)
    _add_aabb!(st,  60.849,  61.330,  0.550,  4.400,  21.470,  21.903, MAT_STEEL)
    _add_aabb!(st,  60.428,  60.909,  0.550,  4.400,  21.843,  22.276, MAT_STEEL)
    _add_aabb!(st,  60.007,  60.488,  0.550,  4.400,  22.216,  22.649, MAT_STEEL)
    _add_aabb!(st,  59.587,  60.068,  0.550,  4.400,  22.589,  23.022, MAT_STEEL)
    _add_aabb!(st,  59.166,  59.647,  0.550,  4.400,  22.962,  23.395, MAT_STEEL)
    _add_aabb!(st,  58.745,  59.226,  0.550,  4.400,  23.335,  23.767, MAT_STEEL)
    _add_aabb!(st,  58.324,  58.805,  0.550,  4.400,  23.708,  24.140, MAT_STEEL)
    _add_aabb!(st,  57.903,  58.384,  0.550,  4.400,  24.080,  24.513, MAT_STEEL)
    _add_aabb!(st,  57.482,  57.963,  0.550,  4.400,  24.453,  24.886, MAT_STEEL)
    _add_aabb!(st,  57.062,  57.542,  0.550,  4.400,  24.826,  25.259, MAT_STEEL)
    _add_aabb!(st,  56.641,  57.122,  0.550,  4.400,  25.199,  25.632, MAT_STEEL)
    _add_aabb!(st,  56.220,  56.701,  0.550,  4.400,  25.572,  26.005, MAT_STEEL)
    _add_aabb!(st,  55.799,  56.280,  0.550,  4.400,  25.945,  26.378, MAT_STEEL)
    _add_aabb!(st,  55.378,  55.859,  0.550,  4.400,  26.318,  26.751, MAT_STEEL)
    _add_aabb!(st,  54.957,  55.438,  0.550,  4.400,  26.691,  27.124, MAT_STEEL)
    _add_aabb!(st,  54.537,  55.018,  0.550,  4.400,  27.064,  27.497, MAT_STEEL)
    _add_aabb!(st,  54.116,  54.597,  0.550,  4.400,  27.437,  27.870, MAT_STEEL)
    _add_aabb!(st,  53.695,  54.176,  0.550,  4.400,  27.810,  28.242, MAT_STEEL)
    return nothing
end

@noinline
function _build_concourse_map_p16!(st::SnapSimState)::Nothing
    _add_aabb!(st,  53.274,  53.755,  0.550,  4.400,  28.183,  28.615, MAT_STEEL)
    _add_aabb!(st,  52.853,  53.334,  0.550,  4.400,  28.555,  28.988, MAT_STEEL)
    _add_aabb!(st,  52.432,  52.913,  0.550,  4.400,  28.928,  29.361, MAT_STEEL)
    _add_aabb!(st,  52.012,  52.493,  0.550,  4.400,  29.301,  29.734, MAT_STEEL)
    _add_aabb!(st,  51.591,  52.072,  0.550,  4.400,  29.674,  30.107, MAT_STEEL)
    _add_aabb!(st,  51.170,  51.651,  0.550,  4.400,  30.047,  30.480, MAT_STEEL)
    return nothing
end

function _build_concourse_map!(st::SnapSimState)::Nothing
    st.brush_count = Int32(0)
    st.arena_hx = 62.0
    st.arena_hz = 45.5
    _build_concourse_map_p1!(st)
    _build_concourse_map_p2!(st)
    _build_concourse_map_p3!(st)
    _build_concourse_map_p4!(st)
    _build_concourse_map_p5!(st)
    _build_concourse_map_p6!(st)
    _build_concourse_map_p7!(st)
    _build_concourse_map_p8!(st)
    _build_concourse_map_p9!(st)
    _build_concourse_map_p10!(st)
    _build_concourse_map_p11!(st)
    _build_concourse_map_p12!(st)
    _build_concourse_map_p13!(st)
    _build_concourse_map_p14!(st)
    _build_concourse_map_p15!(st)
    _build_concourse_map_p16!(st)
    _set_flag!(st, Int32(1), -31.500, 3.660, 24.500)
    _set_flag!(st, Int32(2), 30.000, 0.000, 2.500)
    _set_flag!(st, Int32(3), 31.500, 0.000, -27.000)
    return nothing
end

# =============================================================================
# MAP 2: BONEYARD (TWIN HOLLOW HANGARS + CATWALKS + HOLLOW FUSELAGE + SCRAPYARD)
# =============================================================================
@noinline
function _build_boneyard_map_p1!(st::SnapSimState)::Nothing
    _add_aabb!(st, -36.500,  36.500, -0.500,  0.000, -28.500,  28.500, MAT_CONC)
    _add_aabb!(st, -36.000,  36.000,  0.000,  4.600, -28.220, -27.780, MAT_CONC)
    _add_aabb!(st, -36.000,  36.000,  0.000,  4.600,  27.780,  28.220, MAT_CONC)
    _add_aabb!(st, -36.220, -35.780,  0.000,  4.600, -28.000,  28.000, MAT_CONC)
    _add_aabb!(st,  35.780,  36.220,  0.000,  4.600, -28.000,  28.000, MAT_CONC)
    _add_aabb!(st, -28.000, -25.200,  0.000,  6.400, -15.000, -14.620, MAT_STEEL)
    _add_aabb!(st, -18.800, -16.000,  0.000,  6.400, -15.000, -14.620, MAT_STEEL)
    _add_aabb!(st, -25.200, -18.800,  4.800,  6.400, -15.000, -14.620, MAT_PROP)
    _add_aabb!(st, -28.000, -25.200,  0.000,  6.400,   8.620,   9.000, MAT_STEEL)
    _add_aabb!(st, -18.800, -16.000,  0.000,  6.400,   8.620,   9.000, MAT_STEEL)
    _add_aabb!(st, -25.200, -18.800,  4.800,  6.400,   8.620,   9.000, MAT_PROP)
    _add_aabb!(st, -28.000, -27.620,  0.000,  6.400, -14.620, -11.500, MAT_STEEL)
    _add_aabb!(st, -28.000, -27.620,  0.000,  3.200, -11.500,  -8.500, MAT_STEEL)
    _add_aabb!(st, -28.000, -27.620,  5.800,  6.400, -11.500,  -8.500, MAT_PROP)
    _add_aabb!(st, -28.000, -27.620,  0.000,  6.400,  -8.500,  -2.500, MAT_STEEL)
    _add_aabb!(st, -28.000, -27.620,  3.000,  6.400,  -2.500,   1.500, MAT_PROP)
    _add_aabb!(st, -28.000, -27.620,  0.000,  6.400,   1.500,   8.620, MAT_STEEL)
    _add_aabb!(st, -16.380, -16.000,  0.000,  6.400, -14.620, -10.500, MAT_STEEL)
    _add_aabb!(st, -16.380, -16.000,  0.000,  3.200, -10.500,  -7.500, MAT_STEEL)
    _add_aabb!(st, -16.340, -16.060,  3.200,  4.300, -10.500,  -0.500, MAT_STEEL)
    _add_aabb!(st, -16.380, -16.000,  5.850,  6.400, -10.500,  -0.500, MAT_PROP)
    _add_aabb!(st, -16.380, -16.000,  3.100,  6.400,  -0.500,   2.500, MAT_PROP)
    _add_aabb!(st, -16.380, -16.000,  0.000,  6.400,   2.500,   8.620, MAT_STEEL)
    _add_aabb!(st, -28.000, -24.000,  6.400,  6.660, -15.000,   9.000, MAT_PROP)
    _add_aabb!(st, -20.000, -16.000,  6.400,  6.660, -15.000,   9.000, MAT_PROP)
    _add_aabb!(st, -22.500, -16.400,  2.950,  3.200, -13.500,   0.500, MAT_PROP)
    _add_aabb!(st, -27.600, -22.500,  2.950,  3.200, -13.500,  -7.500, MAT_PROP)
    _add_aabb!(st, -22.500, -22.240,  3.200,  4.250,  -7.500,  -2.200, MAT_STEEL)
    _add_aabb!(st, -19.500, -17.200,  3.200,  4.300, -11.500, -11.180, MAT_WOOD)
    _add_aabb!(st, -22.400, -19.600,  0.000,  0.320,   6.170,   6.800, MAT_PROP)
    _add_aabb!(st, -22.400, -19.600,  0.260,  0.640,   5.540,   6.170, MAT_PROP)
    _add_aabb!(st, -22.400, -19.600,  0.580,  0.960,   4.910,   5.540, MAT_PROP)
    _add_aabb!(st, -22.400, -19.600,  0.900,  1.280,   4.280,   4.910, MAT_PROP)
    _add_aabb!(st, -22.400, -19.600,  1.220,  1.600,   3.650,   4.280, MAT_PROP)
    _add_aabb!(st, -22.400, -19.600,  1.540,  1.920,   3.020,   3.650, MAT_PROP)
    _add_aabb!(st, -22.400, -19.600,  1.860,  2.240,   2.390,   3.020, MAT_PROP)
    _add_aabb!(st, -22.400, -19.600,  2.180,  2.560,   1.760,   2.390, MAT_PROP)
    _add_aabb!(st, -22.400, -19.600,  2.500,  2.880,   1.130,   1.760, MAT_PROP)
    _add_aabb!(st, -22.400, -19.600,  2.820,  3.200,   0.500,   1.130, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  2.950,  3.200, -11.500,  -8.500, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  0.000,  0.320,  -2.830,  -2.200, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  0.260,  0.640,  -3.460,  -2.830, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  0.580,  0.960,  -4.090,  -3.460, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  0.900,  1.280,  -4.720,  -4.090, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  1.220,  1.600,  -5.350,  -4.720, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  1.540,  1.920,  -5.980,  -5.350, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  1.860,  2.240,  -6.610,  -5.980, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  2.180,  2.560,  -7.240,  -6.610, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  2.500,  2.880,  -7.870,  -7.240, MAT_PROP)
    _add_aabb!(st, -30.600, -28.000,  2.820,  3.200,  -8.500,  -7.870, MAT_PROP)
    _add_aabb!(st, -26.400, -24.200,  0.000,  1.180,  -5.800,  -5.420, MAT_WOOD)
    _add_aabb!(st, -26.400, -24.200,  0.000,  1.180,   2.800,   3.180, MAT_WOOD)
    _add_aabb!(st, -18.880, -17.520,  0.000,  1.060,   5.180,   6.420, MAT_STEEL)
    _add_aabb!(st,  16.000,  18.800,  0.000,  6.400,  -9.000,  -8.620, MAT_CORR)
    _add_aabb!(st,  25.200,  28.000,  0.000,  6.400,  -9.000,  -8.620, MAT_CORR)
    _add_aabb!(st,  18.800,  25.200,  4.800,  6.400,  -9.000,  -8.620, MAT_PROP)
    _add_aabb!(st,  16.000,  18.800,  0.000,  6.400,  14.620,  15.000, MAT_CORR)
    _add_aabb!(st,  25.200,  28.000,  0.000,  6.400,  14.620,  15.000, MAT_CORR)
    _add_aabb!(st,  18.800,  25.200,  4.800,  6.400,  14.620,  15.000, MAT_PROP)
    _add_aabb!(st,  27.620,  28.000,  0.000,  6.400,  -8.620,  -1.500, MAT_CORR)
    return nothing
end

@noinline
function _build_boneyard_map_p2!(st::SnapSimState)::Nothing
    _add_aabb!(st,  27.620,  28.000,  3.000,  6.400,  -1.500,   2.500, MAT_PROP)
    _add_aabb!(st,  27.620,  28.000,  0.000,  6.400,   2.500,   8.500, MAT_CORR)
    _add_aabb!(st,  27.620,  28.000,  0.000,  3.200,   8.500,  11.500, MAT_CORR)
    _add_aabb!(st,  27.620,  28.000,  5.800,  6.400,   8.500,  11.500, MAT_PROP)
    _add_aabb!(st,  27.620,  28.000,  0.000,  6.400,  11.500,  14.620, MAT_CORR)
    _add_aabb!(st,  16.000,  16.380,  0.000,  6.400,  -8.620,  -2.500, MAT_CORR)
    _add_aabb!(st,  16.000,  16.380,  3.100,  6.400,  -2.500,   0.500, MAT_PROP)
    _add_aabb!(st,  16.060,  16.340,  3.200,  4.300,   0.500,  10.500, MAT_STEEL)
    _add_aabb!(st,  16.000,  16.380,  5.850,  6.400,   0.500,  10.500, MAT_PROP)
    _add_aabb!(st,  16.000,  16.380,  0.000,  3.200,   7.500,  10.500, MAT_CORR)
    _add_aabb!(st,  16.000,  16.380,  0.000,  6.400,  10.500,  14.620, MAT_CORR)
    _add_aabb!(st,  16.000,  28.000,  6.400,  6.660,  -9.000,  15.000, MAT_PROP)
    _add_aabb!(st,  12.400,  16.000,  3.650,  3.920,  -8.500,  -0.500, MAT_PROP)
    _add_aabb!(st,  16.400,  22.500,  2.950,  3.200,  -0.500,  13.500, MAT_PROP)
    _add_aabb!(st,  22.500,  27.600,  2.950,  3.200,   7.500,  13.500, MAT_PROP)
    _add_aabb!(st,  22.240,  22.500,  3.200,  4.250,   2.200,   7.500, MAT_STEEL)
    _add_aabb!(st,  17.200,  19.500,  3.200,  4.300,  11.180,  11.500, MAT_WOOD)
    _add_aabb!(st,  19.600,  22.400,  0.000,  0.320,  -6.800,  -6.170, MAT_PROP)
    _add_aabb!(st,  19.600,  22.400,  0.260,  0.640,  -6.170,  -5.540, MAT_PROP)
    _add_aabb!(st,  19.600,  22.400,  0.580,  0.960,  -5.540,  -4.910, MAT_PROP)
    _add_aabb!(st,  19.600,  22.400,  0.900,  1.280,  -4.910,  -4.280, MAT_PROP)
    _add_aabb!(st,  19.600,  22.400,  1.220,  1.600,  -4.280,  -3.650, MAT_PROP)
    _add_aabb!(st,  19.600,  22.400,  1.540,  1.920,  -3.650,  -3.020, MAT_PROP)
    _add_aabb!(st,  19.600,  22.400,  1.860,  2.240,  -3.020,  -2.390, MAT_PROP)
    _add_aabb!(st,  19.600,  22.400,  2.180,  2.560,  -2.390,  -1.760, MAT_PROP)
    _add_aabb!(st,  19.600,  22.400,  2.500,  2.880,  -1.760,  -1.130, MAT_PROP)
    _add_aabb!(st,  19.600,  22.400,  2.820,  3.200,  -1.130,  -0.500, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  2.950,  3.200,   8.500,  11.500, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  0.000,  0.320,   2.200,   2.830, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  0.260,  0.640,   2.830,   3.460, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  0.580,  0.960,   3.460,   4.090, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  0.900,  1.280,   4.090,   4.720, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  1.220,  1.600,   4.720,   5.350, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  1.540,  1.920,   5.350,   5.980, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  1.860,  2.240,   5.980,   6.610, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  2.180,  2.560,   6.610,   7.240, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  2.500,  2.880,   7.240,   7.870, MAT_PROP)
    _add_aabb!(st,  28.000,  30.600,  2.820,  3.200,   7.870,   8.500, MAT_PROP)
    _add_aabb!(st,  23.950,  24.210,  0.000,  2.280,  -6.100,  -0.900, MAT_CORR)
    _add_aabb!(st,  26.190,  26.450,  0.000,  2.280,  -6.100,  -0.900, MAT_CORR)
    _add_aabb!(st,  23.950,  26.450,  2.280,  2.500,  -6.100,  -0.900, MAT_CORR)
    _add_aabb!(st,  24.200,  26.400,  0.000,  1.180,   5.420,   5.800, MAT_WOOD)
    _add_aabb!(st,  17.520,  18.880,  0.000,  1.060,  -6.420,  -5.180, MAT_STEEL)
    _add_aabb!(st,  -2.600,  -2.320,  0.000,  1.200,  -7.600,  -2.200, MAT_STEEL)
    _add_aabb!(st,  -2.600,  -2.320,  2.240,  2.850,  -7.600,  -2.200, MAT_STEEL)
    _add_aabb!(st,  -2.600,  -2.320,  0.000,  1.200,   2.200,   7.600, MAT_STEEL)
    _add_aabb!(st,  -2.600,  -2.320,  2.240,  2.850,   2.200,   7.600, MAT_STEEL)
    _add_aabb!(st,  -2.600,  -2.320,  0.000,  2.850,  -7.600,  -6.800, MAT_STEEL)
    _add_aabb!(st,  -2.600,  -2.320,  0.000,  2.850,   6.800,   7.600, MAT_STEEL)
    _add_aabb!(st,   2.320,   2.600,  0.000,  1.200,  -7.600,  -2.200, MAT_STEEL)
    _add_aabb!(st,   2.320,   2.600,  2.240,  2.850,  -7.600,  -2.200, MAT_STEEL)
    _add_aabb!(st,   2.320,   2.600,  0.000,  1.200,   2.200,   7.600, MAT_STEEL)
    _add_aabb!(st,   2.320,   2.600,  2.240,  2.850,   2.200,   7.600, MAT_STEEL)
    _add_aabb!(st,   2.320,   2.600,  0.000,  2.850,  -7.600,  -6.800, MAT_STEEL)
    _add_aabb!(st,   2.320,   2.600,  0.000,  2.850,   6.800,   7.600, MAT_STEEL)
    _add_aabb!(st,  -2.200,   2.200,  2.820,  3.050,  -7.400,   7.400, MAT_PROP)
    _add_aabb!(st,  -1.620,  -1.360,  2.720,  3.960,   1.800,   5.600, MAT_STEEL)
    _add_aabb!(st,   1.360,   1.620,  2.720,  3.960,  -5.600,  -1.800, MAT_STEEL)
    _add_aabb!(st,  -9.200,  -8.500,  0.000,  0.305,  -5.800,  -3.200, MAT_PROP)
    _add_aabb!(st,  -8.500,  -7.800,  0.230,  0.610,  -5.800,  -3.200, MAT_PROP)
    return nothing
end

@noinline
function _build_boneyard_map_p3!(st::SnapSimState)::Nothing
    _add_aabb!(st,  -7.800,  -7.100,  0.535,  0.915,  -5.800,  -3.200, MAT_PROP)
    _add_aabb!(st,  -7.100,  -6.400,  0.840,  1.220,  -5.800,  -3.200, MAT_PROP)
    _add_aabb!(st,  -6.400,  -5.700,  1.145,  1.525,  -5.800,  -3.200, MAT_PROP)
    _add_aabb!(st,  -5.700,  -5.000,  1.450,  1.830,  -5.800,  -3.200, MAT_PROP)
    _add_aabb!(st,  -5.000,  -4.300,  1.755,  2.135,  -5.800,  -3.200, MAT_PROP)
    _add_aabb!(st,  -4.300,  -3.600,  2.060,  2.440,  -5.800,  -3.200, MAT_PROP)
    _add_aabb!(st,  -3.600,  -2.900,  2.365,  2.745,  -5.800,  -3.200, MAT_PROP)
    _add_aabb!(st,  -2.900,  -2.200,  2.670,  3.050,  -5.800,  -3.200, MAT_PROP)
    _add_aabb!(st,   8.500,   9.200,  0.000,  0.305,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,   7.800,   8.500,  0.230,  0.610,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,   7.100,   7.800,  0.535,  0.915,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,   6.400,   7.100,  0.840,  1.220,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,   5.700,   6.400,  1.145,  1.525,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,   5.000,   5.700,  1.450,  1.830,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,   4.300,   5.000,  1.755,  2.135,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,   3.600,   4.300,  2.060,  2.440,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,   2.900,   3.600,  2.365,  2.745,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,   2.200,   2.900,  2.670,  3.050,   3.200,   5.800, MAT_PROP)
    _add_aabb!(st,  -6.100,  -5.700,  0.000,  2.750,  -6.800,  -6.000, MAT_STEEL)
    _add_aabb!(st,   5.700,   6.100,  0.000,  2.750,   6.000,   6.800, MAT_STEEL)
    _add_aabb!(st, -11.500,  -5.500,  0.000,  1.140,   9.500,   9.780, MAT_STEEL)
    _add_aabb!(st, -11.500,  -5.500,  2.060,  2.650,   9.500,   9.780, MAT_STEEL)
    _add_aabb!(st, -11.500, -10.800,  1.140,  2.060,   9.500,   9.780, MAT_STEEL)
    _add_aabb!(st,  -6.200,  -5.500,  1.140,  2.060,   9.500,   9.780, MAT_STEEL)
    _add_aabb!(st, -11.500,  -5.500,  0.000,  1.140,  15.220,  15.500, MAT_STEEL)
    _add_aabb!(st, -11.500,  -5.500,  2.060,  2.650,  15.220,  15.500, MAT_STEEL)
    _add_aabb!(st, -11.500, -10.800,  1.140,  2.060,  15.220,  15.500, MAT_STEEL)
    _add_aabb!(st,  -6.200,  -5.500,  1.140,  2.060,  15.220,  15.500, MAT_STEEL)
    _add_aabb!(st, -11.500,  -5.500,  2.600,  2.850,   9.500,  15.500, MAT_PROP)
    _add_aabb!(st,   5.500,  11.500,  0.000,  1.140, -15.500, -15.220, MAT_STEEL)
    _add_aabb!(st,   5.500,  11.500,  2.060,  2.650, -15.500, -15.220, MAT_STEEL)
    _add_aabb!(st,   5.500,   6.200,  1.140,  2.060, -15.500, -15.220, MAT_STEEL)
    _add_aabb!(st,  10.800,  11.500,  1.140,  2.060, -15.500, -15.220, MAT_STEEL)
    _add_aabb!(st,   5.500,  11.500,  0.000,  1.140,  -9.780,  -9.500, MAT_STEEL)
    _add_aabb!(st,   5.500,  11.500,  2.060,  2.650,  -9.780,  -9.500, MAT_STEEL)
    _add_aabb!(st,   5.500,   6.200,  1.140,  2.060,  -9.780,  -9.500, MAT_STEEL)
    _add_aabb!(st,  10.800,  11.500,  1.140,  2.060,  -9.780,  -9.500, MAT_STEEL)
    _add_aabb!(st,   5.500,  11.500,  2.600,  2.850, -15.500,  -9.500, MAT_PROP)
    _add_aabb!(st,  -3.500,   5.500,  0.000,  1.400,  16.500,  19.800, MAT_PROP)
    _add_aabb!(st,  -7.200,  -6.460,  0.000,  0.280,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,  -6.460,  -5.720,  0.180,  0.560,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,  -5.720,  -4.980,  0.460,  0.840,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,  -4.980,  -4.240,  0.740,  1.120,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,  -4.240,  -3.500,  1.020,  1.400,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,   8.460,   9.200,  0.000,  0.280,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,   7.720,   8.460,  0.180,  0.560,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,   6.980,   7.720,  0.460,  0.840,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,   6.240,   6.980,  0.740,  1.120,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,   5.500,   6.240,  1.020,  1.400,  16.800,  19.500, MAT_PROP)
    _add_aabb!(st,  -0.600,   2.400,  1.400,  2.520,  18.000,  18.350, MAT_WOOD)
    _add_aabb!(st,  -6.220,  -5.380,  0.000, 12.200, -22.420, -21.580, MAT_PROP)
    _add_aabb!(st,  -6.220,  -5.380,  0.000, 12.200, -16.820, -15.980, MAT_PROP)
    _add_aabb!(st,   5.380,   6.220,  0.000, 12.200, -22.420, -21.580, MAT_PROP)
    _add_aabb!(st,   5.380,   6.220,  0.000, 12.200, -16.820, -15.980, MAT_PROP)
    _add_aabb!(st,  -5.500,   3.500,  0.000,  1.400, -19.800, -16.500, MAT_PROP)
    _add_aabb!(st,  -9.200,  -8.460,  0.000,  0.280, -19.500, -16.800, MAT_PROP)
    _add_aabb!(st,  -8.460,  -7.720,  0.180,  0.560, -19.500, -16.800, MAT_PROP)
    _add_aabb!(st,  -7.720,  -6.980,  0.460,  0.840, -19.500, -16.800, MAT_PROP)
    _add_aabb!(st,  -6.980,  -6.240,  0.740,  1.120, -19.500, -16.800, MAT_PROP)
    _add_aabb!(st,  -6.240,  -5.500,  1.020,  1.400, -19.500, -16.800, MAT_PROP)
    return nothing
end

@noinline
function _build_boneyard_map_p4!(st::SnapSimState)::Nothing
    _add_aabb!(st,   6.460,   7.200,  0.000,  0.280, -19.500, -16.800, MAT_PROP)
    _add_aabb!(st,   5.720,   6.460,  0.180,  0.560, -19.500, -16.800, MAT_PROP)
    _add_aabb!(st,   4.980,   5.720,  0.460,  0.840, -19.500, -16.800, MAT_PROP)
    _add_aabb!(st,   4.240,   4.980,  0.740,  1.120, -19.500, -16.800, MAT_PROP)
    _add_aabb!(st,   3.500,   4.240,  1.020,  1.400, -19.500, -16.800, MAT_PROP)
    _add_aabb!(st,  -2.400,   0.600,  1.400,  2.520, -18.350, -18.000, MAT_WOOD)
    _add_aabb!(st, -32.200, -16.000,  0.000,  4.400,  16.800,  17.250, MAT_CONC)
    _add_aabb!(st, -35.800, -32.200,  2.750,  4.400,  16.800,  17.250, MAT_CONC)
    _add_aabb!(st, -35.800, -29.400,  0.000,  4.100,  12.600,  13.050, MAT_CONC)
    _add_aabb!(st, -16.450, -16.000,  0.000,  4.400,  16.800,  23.800, MAT_CONC)
    _add_aabb!(st, -16.450, -16.000,  2.750,  4.400,  23.800,  27.800, MAT_CONC)
    _add_aabb!(st, -11.800, -11.350,  0.000,  3.800,  21.800,  27.800, MAT_CONC)
    _add_aabb!(st, -35.600, -16.000,  4.350,  4.650,  17.000,  27.800, MAT_PROP)
    _add_aabb!(st, -26.000, -23.000,  0.000,  1.180,  21.500,  21.860, MAT_WOOD)
    _add_aabb!(st, -21.680, -20.320,  0.000,  1.060,  18.580,  19.820, MAT_STEEL)
    _add_aabb!(st, -32.200, -31.800,  0.000,  1.180,  22.800,  24.400, MAT_WOOD)
    _add_aabb!(st, -28.800, -26.800,  0.000,  1.180,  22.800,  23.200, MAT_WOOD)
    _add_aabb!(st, -29.200, -28.200,  0.000,  2.250,  11.200,  12.000, MAT_STEEL)
    _add_aabb!(st,  16.000,  32.200,  0.000,  4.400, -17.250, -16.800, MAT_CONC)
    _add_aabb!(st,  32.200,  35.800,  2.750,  4.400, -17.250, -16.800, MAT_CONC)
    _add_aabb!(st,  29.400,  35.800,  0.000,  4.100, -13.050, -12.600, MAT_CONC)
    _add_aabb!(st,  16.000,  16.450,  0.000,  4.400, -23.800, -16.800, MAT_CONC)
    _add_aabb!(st,  16.000,  16.450,  2.750,  4.400, -27.800, -23.800, MAT_CONC)
    _add_aabb!(st,  11.350,  11.800,  0.000,  3.800, -27.800, -21.800, MAT_CONC)
    _add_aabb!(st,  16.000,  35.600,  4.350,  4.650, -27.800, -17.000, MAT_PROP)
    _add_aabb!(st,  23.000,  26.000,  0.000,  1.180, -21.860, -21.500, MAT_WOOD)
    _add_aabb!(st,  20.320,  21.680,  0.000,  1.060, -19.820, -18.580, MAT_STEEL)
    _add_aabb!(st,  31.800,  32.200,  0.000,  1.180, -24.400, -22.800, MAT_WOOD)
    _add_aabb!(st,  26.800,  28.800,  0.000,  1.180, -23.200, -22.800, MAT_WOOD)
    _add_aabb!(st,  28.200,  29.200,  0.000,  2.250, -12.000, -11.200, MAT_STEEL)
    _add_aabb!(st, -14.900,  -8.100,  0.000,  2.330, -23.900, -23.640, MAT_CORR)
    _add_aabb!(st, -14.900,  -8.100,  0.000,  2.330, -21.360, -21.100, MAT_CORR)
    _add_aabb!(st, -14.900,  -8.100,  2.330,  2.550, -23.900, -21.100, MAT_CORR)
    _add_aabb!(st,   8.100,  14.900,  0.000,  2.330,  21.100,  21.360, MAT_CORR)
    _add_aabb!(st,   8.100,  14.900,  0.000,  2.330,  23.640,  23.900, MAT_CORR)
    _add_aabb!(st,   8.100,  14.900,  2.330,  2.550,  21.100,  23.900, MAT_CORR)
    _add_aabb!(st, -33.550, -30.850,  0.000,  1.180, -22.180, -21.820, MAT_WOOD)
    _add_aabb!(st,  30.850,  33.550,  0.000,  1.180,  21.820,  22.180, MAT_WOOD)
    _add_aabb!(st, -33.200, -30.400,  0.000,  1.120, -15.800, -15.200, MAT_CONC)
    _add_aabb!(st,  30.400,  33.200,  0.000,  1.120,  15.200,  15.800, MAT_CONC)
    _add_aabb!(st, -33.160, -32.840,  0.000,  1.200,  -9.350,  -6.650, MAT_STEEL)
    _add_aabb!(st,  32.840,  33.160,  0.000,  1.200,   6.650,   9.350, MAT_STEEL)
    _add_aabb!(st, -32.880, -31.520,  0.000,  1.060,   0.880,   2.120, MAT_STEEL)
    _add_aabb!(st,  31.520,  32.880,  0.000,  1.060,  -2.120,  -0.880, MAT_STEEL)
    _add_aabb!(st, -33.550, -30.850,  0.000,  1.180,   7.320,   7.680, MAT_WOOD)
    _add_aabb!(st,  30.850,  33.550,  0.000,  1.180,  -7.680,  -7.320, MAT_WOOD)
    _add_aabb!(st, -34.600, -31.800,  0.000,  1.120,   9.900,  10.500, MAT_CONC)
    _add_aabb!(st,  31.800,  34.600,  0.000,  1.120, -10.500,  -9.900, MAT_CONC)
    _add_aabb!(st, -24.680, -24.320,  0.000,  1.180, -23.850, -21.150, MAT_WOOD)
    _add_aabb!(st,  24.320,  24.680,  0.000,  1.180,  21.150,  23.850, MAT_WOOD)
    _add_aabb!(st, -20.400, -17.600,  0.000,  1.120, -23.800, -23.200, MAT_CONC)
    _add_aabb!(st,  17.600,  20.400,  0.000,  1.120,  23.200,  23.800, MAT_CONC)
    _add_aabb!(st, -15.660, -15.340,  0.000,  1.200, -20.850, -18.150, MAT_STEEL)
    _add_aabb!(st,  15.340,  15.660,  0.000,  1.200,  18.150,  20.850, MAT_STEEL)
    _add_aabb!(st, -22.850, -20.150,  0.000,  1.180,  12.820,  13.180, MAT_WOOD)
    _add_aabb!(st,  20.150,  22.850,  0.000,  1.180, -13.180, -12.820, MAT_WOOD)
    _add_aabb!(st, -12.900, -10.100,  0.000,  1.120, -13.800, -13.200, MAT_CONC)
    _add_aabb!(st,  10.100,  12.900,  0.000,  1.120,  13.200,  13.800, MAT_CONC)
    _add_aabb!(st, -11.980, -11.620,  0.000,  1.180,  -9.850,  -7.150, MAT_WOOD)
    _add_aabb!(st,  11.620,  11.980,  0.000,  1.180,   7.150,   9.850, MAT_WOOD)
    return nothing
end

@noinline
function _build_boneyard_map_p5!(st::SnapSimState)::Nothing
    _add_aabb!(st, -12.850, -10.150,  0.000,  1.200,   1.040,   1.360, MAT_STEEL)
    _add_aabb!(st,  10.150,  12.850,  0.000,  1.200,  -1.360,  -1.040, MAT_STEEL)
    _add_aabb!(st, -12.480, -11.120,  0.000,  1.060,   5.180,   6.420, MAT_STEEL)
    _add_aabb!(st,  11.120,  12.480,  0.000,  1.060,  -6.420,  -5.180, MAT_STEEL)
    _add_aabb!(st,  -8.150,  -5.450,  0.000,  1.180,  -9.980,  -9.620, MAT_WOOD)
    _add_aabb!(st,   5.450,   8.150,  0.000,  1.180,   9.620,   9.980, MAT_WOOD)
    _add_aabb!(st,  -6.800,  -6.200,  0.000,  1.120,   1.400,   4.200, MAT_CONC)
    _add_aabb!(st,   6.200,   6.800,  0.000,  1.120,  -4.200,  -1.400, MAT_CONC)
    _add_aabb!(st,  -3.150,  -0.450,  0.000,  1.200, -11.960, -11.640, MAT_STEEL)
    _add_aabb!(st,   0.450,   3.150,  0.000,  1.200,  11.640,  11.960, MAT_STEEL)
    _add_aabb!(st,  -2.850,  -0.150,  0.000,  1.180,  11.820,  12.180, MAT_WOOD)
    _add_aabb!(st,   0.150,   2.850,  0.000,  1.180, -12.180, -11.820, MAT_WOOD)
    _add_aabb!(st,  -1.400,   1.400,  0.000,  1.120,  23.500,  24.100, MAT_CONC)
    _add_aabb!(st,  -1.400,   1.400,  0.000,  1.120, -24.100, -23.500, MAT_CONC)
    _add_aabb!(st,  -8.980,  -8.620,  0.000,  1.180,  22.150,  24.850, MAT_WOOD)
    _add_aabb!(st,   8.620,   8.980,  0.000,  1.180, -24.850, -22.150, MAT_WOOD)
    _add_aabb!(st,   6.150,   8.850,  0.000,  1.200,  10.340,  10.660, MAT_STEEL)
    _add_aabb!(st,  -8.850,  -6.150,  0.000,  1.200, -10.660, -10.340, MAT_STEEL)
    _add_aabb!(st,   9.820,  11.180,  0.000,  1.060,  -4.820,  -3.580, MAT_STEEL)
    _add_aabb!(st, -11.180,  -9.820,  0.000,  1.060,   3.580,   4.820, MAT_STEEL)
    _add_aabb!(st,  -6.880,  -5.520,  0.000,  1.060, -25.220, -23.980, MAT_STEEL)
    _add_aabb!(st,   5.520,   6.880,  0.000,  1.060,  23.980,  25.220, MAT_STEEL)
    return nothing
end

function _build_boneyard_map!(st::SnapSimState)::Nothing
    st.brush_count = Int32(0)
    st.arena_hx = 36.0
    st.arena_hz = 28.0
    _build_boneyard_map_p1!(st)
    _build_boneyard_map_p2!(st)
    _build_boneyard_map_p3!(st)
    _build_boneyard_map_p4!(st)
    _build_boneyard_map_p5!(st)
    _set_flag!(st, Int32(1), -21.500, 0.000, -3.000)
    _set_flag!(st, Int32(2), 0.000, 0.000, 0.000)
    _set_flag!(st, Int32(3), 21.500, 0.000, 3.000)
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
        @inbounds st.wp_spawn_ok[i] = Int32(1)
        i += Int32(1)
    end
    st.wp_count = Int32(30)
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
    st.wp_count = Int32(48)
    wx = st.wp_x; wy = st.wp_y; wz = st.wp_z
    wl = st.wp_ladder; wok = st.wp_spawn_ok
    @inbounds begin
        wx[ 1] = -18.000; wy[ 1] =  0.000; wz[ 1] =  20.500
        wx[ 2] = -21.500; wy[ 2] =  0.000; wz[ 2] =  12.200
        wx[ 3] = -12.000; wy[ 3] =  0.000; wz[ 3] =  21.200
        wx[ 4] = -14.200; wy[ 4] =  0.000; wz[ 4] =   5.500
        wx[ 5] = -18.500; wy[ 5] =  0.000; wz[ 5] =   1.300
        wx[ 6] = -14.200; wy[ 6] =  0.000; wz[ 6] =  -5.500
        wx[ 7] = -20.600; wy[ 7] =  0.000; wz[ 7] =  -8.200
        wx[ 8] = -15.000; wy[ 8] =  0.000; wz[ 8] = -14.500
        wx[ 9] = -15.000; wy[ 9] =  0.000; wz[ 9] = -18.800
        wx[10] =  -8.200; wy[10] =  0.000; wz[10] = -15.500
        wx[11] =  -1.000; wy[11] =  0.000; wz[11] = -15.600
        wx[12] =   6.500; wy[12] =  0.000; wz[12] = -15.500
        wx[13] =  12.000; wy[13] =  0.000; wz[13] = -21.200
        wx[14] =  18.000; wy[14] =  0.000; wz[14] = -20.500
        wx[15] =  21.500; wy[15] =  0.000; wz[15] = -12.200
        wx[16] =  14.200; wy[16] =  0.000; wz[16] =  -5.500
        wx[17] =  18.500; wy[17] =  0.000; wz[17] =   6.500
        wx[18] =  14.200; wy[18] =  0.000; wz[18] =   5.500
        wx[19] =  20.600; wy[19] =  0.000; wz[19] =   8.200
        wx[20] =  15.000; wy[20] =  0.000; wz[20] =  14.500
        wx[21] =  15.000; wy[21] =  0.000; wz[21] =  18.800
        wx[22] =   8.200; wy[22] =  0.000; wz[22] =  15.500
        wx[23] =   1.000; wy[23] =  0.000; wz[23] =  15.600
        wx[24] =  -6.500; wy[24] =  0.000; wz[24] =  15.500
        wx[25] =   0.000; wy[25] =  0.000; wz[25] =   0.000
        wx[26] =   0.000; wy[26] =  0.000; wz[26] =  11.200
        wx[27] =  11.200; wy[27] =  0.000; wz[27] =  -2.000
        wx[28] =  -6.000; wy[28] =  0.000; wz[28] =   3.850
        wx[29] =   0.000; wy[29] =  0.000; wz[29] =  -7.800
        wx[30] =  -7.000; wy[30] =  0.000; wz[30] =   6.200
        wx[31] =   7.000; wy[31] =  0.000; wz[31] =  -6.200
        wx[32] =  -7.800; wy[32] =  0.000; wz[32] =  -7.800
        wx[33] =   7.800; wy[33] =  0.000; wz[33] =   7.800
        wx[34] =   0.000; wy[34] =  2.650; wz[34] =   3.400
        wx[35] =   3.200; wy[35] =  2.650; wz[35] =  -2.000
        wx[36] =  -3.600; wy[36] =  2.650; wz[36] =   3.850
        wx[37] =   3.200; wy[37] =  2.650; wz[37] =   1.200
        wx[38] =  -3.200; wy[38] =  4.150; wz[38] =  -2.000
        wx[39] =   0.400; wy[39] =  5.650; wz[39] =   0.400
        wx[40] =   2.400; wy[40] =  5.650; wz[40] =   1.200
        wx[41] = -21.500; wy[41] =  1.550; wz[41] = -13.500
        wx[42] = -15.000; wy[42] =  3.000; wz[42] = -14.500
        wx[43] =  21.500; wy[43] =  1.550; wz[43] =  13.500
        wx[44] =  15.000; wy[44] =  3.000; wz[44] =  14.500
        wx[45] = -21.800; wy[45] =  0.000; wz[45] =  17.500
        wx[46] =  21.800; wy[46] =  0.000; wz[46] = -17.500
        wx[47] = -21.500; wy[47] =  0.000; wz[47] =   5.200
        wx[48] =  21.500; wy[48] =  0.000; wz[48] =  -5.200
        wl[ 9] = Int32(3)
        wl[21] = Int32(4)
        wl[28] = Int32(1)
        wok[34] = Int32(0)
        wok[35] = Int32(0)
        wl[36] = Int32(1)
        wok[36] = Int32(0)
        wl[37] = Int32(2)
        wok[37] = Int32(0)
        wok[38] = Int32(0)
        wok[39] = Int32(0)
        wl[40] = Int32(2)
        wok[40] = Int32(0)
        wok[41] = Int32(0)
        wl[42] = Int32(3)
        wok[42] = Int32(0)
        wok[43] = Int32(0)
        wl[44] = Int32(4)
        wok[44] = Int32(0)
    end
    _wp_link!(st, Int32(1), Int32(3))
    _wp_link!(st, Int32(1), Int32(45))
    _wp_link!(st, Int32(2), Int32(23))
    _wp_link!(st, Int32(2), Int32(45))
    _wp_link!(st, Int32(3), Int32(24))
    _wp_link!(st, Int32(4), Int32(5))
    _wp_link!(st, Int32(4), Int32(6))
    _wp_link!(st, Int32(4), Int32(30))
    _wp_link!(st, Int32(4), Int32(32))
    _wp_link!(st, Int32(4), Int32(47))
    _wp_link!(st, Int32(5), Int32(8))
    _wp_link!(st, Int32(6), Int32(7))
    _wp_link!(st, Int32(6), Int32(28))
    _wp_link!(st, Int32(7), Int32(41))
    _wp_link!(st, Int32(8), Int32(10))
    _wp_link!(st, Int32(9), Int32(11))
    _wp_link!(st, Int32(9), Int32(42))
    _wp_link!(st, Int32(10), Int32(31))
    _wp_link!(st, Int32(11), Int32(12))
    _wp_link!(st, Int32(11), Int32(15))
    _wp_link!(st, Int32(12), Int32(13))
    _wp_link!(st, Int32(12), Int32(25))
    _wp_link!(st, Int32(12), Int32(29))
    _wp_link!(st, Int32(13), Int32(14))
    _wp_link!(st, Int32(14), Int32(46))
    _wp_link!(st, Int32(15), Int32(46))
    _wp_link!(st, Int32(16), Int32(18))
    _wp_link!(st, Int32(16), Int32(27))
    _wp_link!(st, Int32(16), Int32(31))
    _wp_link!(st, Int32(16), Int32(33))
    _wp_link!(st, Int32(16), Int32(48))
    _wp_link!(st, Int32(17), Int32(18))
    _wp_link!(st, Int32(17), Int32(19))
    _wp_link!(st, Int32(18), Int32(19))
    _wp_link!(st, Int32(18), Int32(27))
    _wp_link!(st, Int32(19), Int32(43))
    _wp_link!(st, Int32(20), Int32(22))
    _wp_link!(st, Int32(20), Int32(26))
    _wp_link!(st, Int32(21), Int32(23))
    _wp_link!(st, Int32(21), Int32(44))
    _wp_link!(st, Int32(22), Int32(26))
    _wp_link!(st, Int32(23), Int32(24))
    _wp_link!(st, Int32(24), Int32(26))
    _wp_link!(st, Int32(25), Int32(28))
    _wp_link!(st, Int32(26), Int32(30))
    _wp_link!(st, Int32(26), Int32(34))
    _wp_link!(st, Int32(27), Int32(33))
    _wp_link!(st, Int32(27), Int32(35))
    _wp_link!(st, Int32(28), Int32(30))
    _wp_link!(st, Int32(28), Int32(32))
    _wp_link!(st, Int32(28), Int32(36))
    _wp_link!(st, Int32(29), Int32(31))
    _wp_link!(st, Int32(29), Int32(32))
    _wp_link!(st, Int32(30), Int32(47))
    _wp_link!(st, Int32(31), Int32(48))
    _wp_link!(st, Int32(34), Int32(35))
    _wp_link!(st, Int32(34), Int32(36))
    _wp_link!(st, Int32(34), Int32(37))
    _wp_link!(st, Int32(35), Int32(36))
    _wp_link!(st, Int32(35), Int32(37))
    _wp_link!(st, Int32(36), Int32(38))
    _wp_link!(st, Int32(37), Int32(40))
    _wp_link!(st, Int32(38), Int32(39))
    _wp_link!(st, Int32(39), Int32(40))
    _wp_link!(st, Int32(41), Int32(42))
    _wp_link!(st, Int32(43), Int32(44))
    _compute_nav_paths!(st)
    return nothing
end

function _build_concourse_waypoints!(st::SnapSimState)::Nothing
    _clear_waypoints!(st)
    st.wp_count = Int32(60)
    wx = st.wp_x; wy = st.wp_y; wz = st.wp_z
    wl = st.wp_ladder; wok = st.wp_spawn_ok
    @inbounds begin
        wx[ 1] = -52.500; wy[ 1] =  3.660; wz[ 1] =  -1.000
        wx[ 2] = -52.500; wy[ 2] =  3.660; wz[ 2] =  10.000
        wx[ 3] = -43.600; wy[ 3] =  3.660; wz[ 3] =  -1.000
        wx[ 4] = -43.600; wy[ 4] =  3.660; wz[ 4] =  10.500
        wx[ 5] = -36.000; wy[ 5] =  3.660; wz[ 5] =  -4.000
        wx[ 6] = -36.000; wy[ 6] =  3.660; wz[ 6] =   5.500
        wx[ 7] = -36.000; wy[ 7] =  3.660; wz[ 7] =  13.500
        wx[ 8] = -28.000; wy[ 8] =  3.660; wz[ 8] =  -4.000
        wx[ 9] = -28.000; wy[ 9] =  3.660; wz[ 9] =   5.000
        wx[10] = -18.500; wy[10] =  3.660; wz[10] =   5.000
        wx[11] = -28.000; wy[11] =  3.660; wz[11] =  15.000
        wx[12] = -38.000; wy[12] =  3.660; wz[12] =  23.500
        wx[13] = -28.000; wy[13] =  3.660; wz[13] =  26.500
        wx[14] = -16.500; wy[14] =  3.660; wz[14] =  26.500
        wx[15] =  -5.000; wy[15] =  3.660; wz[15] =  36.000
        wx[16] =   3.500; wy[16] =  3.660; wz[16] =  28.000
        wx[17] = -18.000; wy[17] =  3.660; wz[17] = -12.000
        wx[18] = -11.500; wy[18] =  3.660; wz[18] = -15.500
        wx[19] =  -8.000; wy[19] =  3.660; wz[19] = -19.500
        wx[20] =  -3.500; wy[20] =  3.660; wz[20] =  -8.000
        wx[21] = -11.500; wy[21] =  3.660; wz[21] =   2.500
        wx[22] =  -3.500; wy[22] =  3.660; wz[22] =   2.500
        wx[23] =  -5.500; wy[23] =  3.660; wz[23] =  13.500
        wx[24] =  58.200; wy[24] =  3.050; wz[24] =   2.300
        wx[25] = -24.000; wy[25] =  3.660; wz[25] = -23.500
        wx[26] = -17.400; wy[26] =  3.660; wz[26] = -31.000
        wx[27] = -10.000; wy[27] =  3.660; wz[27] = -34.000
        wx[28] =  -4.500; wy[28] =  3.660; wz[28] = -25.000
        wx[29] =   3.500; wy[29] =  3.660; wz[29] = -32.000
        wx[30] =   3.500; wy[30] =  3.660; wz[30] = -20.000
        wx[31] =   9.500; wy[31] =  3.660; wz[31] = -27.800
        wx[32] =   3.500; wy[32] =  3.660; wz[32] = -11.500
        wx[33] =   3.500; wy[33] =  3.660; wz[33] =  -2.500
        wx[34] =   3.500; wy[34] =  3.660; wz[34] =   7.000
        wx[35] =   3.500; wy[35] =  3.660; wz[35] =  16.500
        wx[36] =   8.000; wy[36] =  3.660; wz[36] =  22.000
        wx[37] =  21.000; wy[37] =  0.000; wz[37] = -27.800
        wx[38] =  32.600; wy[38] =  0.000; wz[38] = -31.800
        wx[39] =  32.000; wy[39] =  0.000; wz[39] = -24.500
        wx[40] =  31.200; wy[40] =  0.000; wz[40] = -14.800
        wx[41] =  40.500; wy[41] =  0.000; wz[41] = -26.500
        wx[42] =  51.500; wy[42] =  0.000; wz[42] = -28.000
        wx[43] =  10.500; wy[43] =  3.660; wz[43] =  -9.500
        wx[44] =  13.800; wy[44] =  4.800; wz[44] =  -4.500
        wx[45] =  20.000; wy[45] =  3.660; wz[45] =  -8.500
        wx[46] =  21.200; wy[46] =  3.660; wz[46] =  -2.300
        wx[47] =  24.400; wy[47] =  6.700; wz[47] = -12.200
        wx[48] =  17.000; wy[48] =  3.660; wz[48] =  22.000
        wx[49] =  22.300; wy[49] =  4.000; wz[49] =  14.700
        wx[50] =  31.200; wy[50] =  4.000; wz[50] =  14.700
        wx[51] =  35.300; wy[51] =  4.000; wz[51] =  14.700
        wx[52] =  49.600; wy[52] =  4.000; wz[52] =  14.700
        wx[53] =  57.600; wy[53] =  0.000; wz[53] =  14.700
        wx[54] =  10.500; wy[54] =  0.000; wz[54] =  24.300
        wx[55] =  26.800; wy[55] =  0.000; wz[55] = -12.200
        wx[56] =  31.200; wy[56] =  0.000; wz[56] =   2.500
        wx[57] =  42.000; wy[57] =  0.000; wz[57] =  -8.500
        wx[58] =  54.000; wy[58] =  0.000; wz[58] = -14.000
        wx[59] =  55.800; wy[59] =  0.000; wz[59] =   2.300
        wx[60] =  29.000; wy[60] =  0.000; wz[60] =  25.500
        wl[24] = Int32(2)
        wok[24] = Int32(0)
        wok[44] = Int32(0)
        wl[47] = Int32(1)
        wok[47] = Int32(0)
        wok[49] = Int32(0)
        wok[50] = Int32(0)
        wok[51] = Int32(0)
        wok[52] = Int32(0)
        wl[55] = Int32(1)
        wl[59] = Int32(2)
    end
    _wp_link!(st, Int32(1), Int32(2))
    _wp_link!(st, Int32(1), Int32(3))
    _wp_link!(st, Int32(2), Int32(4))
    _wp_link!(st, Int32(3), Int32(5))
    _wp_link!(st, Int32(3), Int32(6))
    _wp_link!(st, Int32(4), Int32(6))
    _wp_link!(st, Int32(4), Int32(7))
    _wp_link!(st, Int32(5), Int32(8))
    _wp_link!(st, Int32(6), Int32(8))
    _wp_link!(st, Int32(6), Int32(9))
    _wp_link!(st, Int32(7), Int32(9))
    _wp_link!(st, Int32(7), Int32(11))
    _wp_link!(st, Int32(8), Int32(9))
    _wp_link!(st, Int32(8), Int32(17))
    _wp_link!(st, Int32(9), Int32(10))
    _wp_link!(st, Int32(9), Int32(11))
    _wp_link!(st, Int32(10), Int32(21))
    _wp_link!(st, Int32(10), Int32(14))
    _wp_link!(st, Int32(10), Int32(17))
    _wp_link!(st, Int32(11), Int32(12))
    _wp_link!(st, Int32(11), Int32(13))
    _wp_link!(st, Int32(12), Int32(13))
    _wp_link!(st, Int32(13), Int32(14))
    _wp_link!(st, Int32(14), Int32(15))
    _wp_link!(st, Int32(14), Int32(16))
    _wp_link!(st, Int32(15), Int32(16))
    _wp_link!(st, Int32(23), Int32(16))
    _wp_link!(st, Int32(16), Int32(36))
    _wp_link!(st, Int32(17), Int32(18))
    _wp_link!(st, Int32(17), Int32(25))
    _wp_link!(st, Int32(18), Int32(19))
    _wp_link!(st, Int32(18), Int32(20))
    _wp_link!(st, Int32(19), Int32(27))
    _wp_link!(st, Int32(19), Int32(28))
    _wp_link!(st, Int32(20), Int32(32))
    _wp_link!(st, Int32(20), Int32(33))
    _wp_link!(st, Int32(21), Int32(22))
    _wp_link!(st, Int32(22), Int32(33))
    _wp_link!(st, Int32(22), Int32(34))
    _wp_link!(st, Int32(23), Int32(35))
    _wp_link!(st, Int32(24), Int32(59))
    _wp_link!(st, Int32(24), Int32(58))
    _wp_link!(st, Int32(25), Int32(26))
    _wp_link!(st, Int32(26), Int32(27))
    _wp_link!(st, Int32(27), Int32(28))
    _wp_link!(st, Int32(28), Int32(29))
    _wp_link!(st, Int32(28), Int32(30))
    _wp_link!(st, Int32(29), Int32(30))
    _wp_link!(st, Int32(29), Int32(31))
    _wp_link!(st, Int32(30), Int32(31))
    _wp_link!(st, Int32(30), Int32(32))
    _wp_link!(st, Int32(32), Int32(33))
    _wp_link!(st, Int32(33), Int32(34))
    _wp_link!(st, Int32(34), Int32(35))
    _wp_link!(st, Int32(35), Int32(36))
    _wp_link!(st, Int32(32), Int32(43))
    _wp_link!(st, Int32(31), Int32(37))
    _wp_link!(st, Int32(37), Int32(38))
    _wp_link!(st, Int32(37), Int32(39))
    _wp_link!(st, Int32(38), Int32(39))
    _wp_link!(st, Int32(38), Int32(41))
    _wp_link!(st, Int32(39), Int32(40))
    _wp_link!(st, Int32(39), Int32(41))
    _wp_link!(st, Int32(41), Int32(42))
    _wp_link!(st, Int32(42), Int32(58))
    _wp_link!(st, Int32(43), Int32(44))
    _wp_link!(st, Int32(43), Int32(45))
    _wp_link!(st, Int32(44), Int32(47))
    _wp_link!(st, Int32(45), Int32(46))
    _wp_link!(st, Int32(46), Int32(55))
    _wp_link!(st, Int32(47), Int32(55))
    _wp_link!(st, Int32(36), Int32(48))
    _wp_link!(st, Int32(48), Int32(49))
    _wp_link!(st, Int32(48), Int32(54))
    _wp_link!(st, Int32(49), Int32(50))
    _wp_link!(st, Int32(50), Int32(51))
    _wp_link!(st, Int32(51), Int32(52))
    _wp_link!(st, Int32(52), Int32(53))
    _wp_link!(st, Int32(50), Int32(56))
    _wp_link!(st, Int32(51), Int32(60))
    _wp_link!(st, Int32(40), Int32(55))
    _wp_link!(st, Int32(40), Int32(57))
    _wp_link!(st, Int32(55), Int32(56))
    _wp_link!(st, Int32(55), Int32(57))
    _wp_link!(st, Int32(56), Int32(57))
    _wp_link!(st, Int32(56), Int32(59))
    _wp_link!(st, Int32(57), Int32(58))
    _wp_link!(st, Int32(57), Int32(59))
    _wp_link!(st, Int32(58), Int32(59))
    _wp_link!(st, Int32(59), Int32(53))
    _wp_link!(st, Int32(53), Int32(60))
    _wp_link!(st, Int32(60), Int32(54))
    _wp_link!(st, Int32(54), Int32(56))
    _compute_nav_paths!(st)
    return nothing
end

function _build_boneyard_waypoints!(st::SnapSimState)::Nothing
    _clear_waypoints!(st)
    st.wp_count = Int32(54)
    wx = st.wp_x; wy = st.wp_y; wz = st.wp_z
    wl = st.wp_ladder; wok = st.wp_spawn_ok
    @inbounds begin
        wx[ 1] = -27.100; wy[ 1] =  0.000; wz[ 1] =  25.100
        wx[ 2] = -34.600; wy[ 2] =  0.000; wz[ 2] =  18.800
        wx[ 3] = -14.500; wy[ 3] =  0.000; wz[ 3] =  25.000
        wx[ 4] = -33.800; wy[ 4] =  0.000; wz[ 4] =   5.500
        wx[ 5] = -33.800; wy[ 5] =  0.000; wz[ 5] =  -1.000
        wx[ 6] = -33.800; wy[ 6] =  0.000; wz[ 6] = -11.500
        wx[ 7] = -32.500; wy[ 7] =  0.000; wz[ 7] = -19.500
        wx[ 8] = -22.000; wy[ 8] =  0.000; wz[ 8] = -19.500
        wx[ 9] = -11.500; wy[ 9] =  0.000; wz[ 9] = -22.500
        wx[10] = -21.500; wy[10] =  0.000; wz[10] =  -3.000
        wx[11] = -21.500; wy[11] =  0.000; wz[11] =   7.800
        wx[12] = -21.500; wy[12] =  0.000; wz[12] = -13.500
        wx[13] = -19.000; wy[13] =  3.200; wz[13] =  -5.500
        wx[14] = -25.500; wy[14] =  3.200; wz[14] = -10.000
        wx[15] = -29.300; wy[15] =  3.200; wz[15] = -10.000
        wx[16] = -21.000; wy[16] =  3.200; wz[16] =  -0.500
        wx[17] =   0.000; wy[17] =  0.000; wz[17] =   0.000
        wx[18] =  -4.500; wy[18] =  0.000; wz[18] =   0.000
        wx[19] =   4.500; wy[19] =  0.000; wz[19] =   0.000
        wx[20] =   0.000; wy[20] =  0.000; wz[20] =  -9.800
        wx[21] =   0.000; wy[21] =  0.000; wz[21] =   9.800
        wx[22] = -10.200; wy[22] =  0.000; wz[22] =  -4.500
        wx[23] =  10.200; wy[23] =  0.000; wz[23] =   4.500
        wx[24] =   0.000; wy[24] =  3.050; wz[24] =  -4.200
        wx[25] =   0.000; wy[25] =  3.050; wz[25] =   4.200
        wx[26] =  -8.500; wy[26] =  0.000; wz[26] =  12.500
        wx[27] =   8.500; wy[27] =  0.000; wz[27] = -12.500
        wx[28] = -13.500; wy[28] =  0.000; wz[28] =   4.000
        wx[29] =  13.500; wy[29] =  0.000; wz[29] =  -4.000
        wx[30] = -13.500; wy[30] =  0.000; wz[30] = -11.500
        wx[31] =   3.800; wy[31] =  1.400; wz[31] =  18.200
        wx[32] =  -8.500; wy[32] =  0.000; wz[32] =  18.200
        wx[33] =  10.200; wy[33] =  0.000; wz[33] =  18.200
        wx[34] =  -3.800; wy[34] =  1.400; wz[34] = -18.200
        wx[35] = -10.200; wy[35] =  0.000; wz[35] = -18.200
        wx[36] =   8.500; wy[36] =  0.000; wz[36] = -18.200
        wx[37] =  21.500; wy[37] =  0.000; wz[37] =   3.000
        wx[38] =  21.500; wy[38] =  0.000; wz[38] =  -7.800
        wx[39] =  21.500; wy[39] =  0.000; wz[39] =  13.500
        wx[40] =  19.000; wy[40] =  3.200; wz[40] =   5.500
        wx[41] =  25.500; wy[41] =  3.200; wz[41] =  10.000
        wx[42] =  29.300; wy[42] =  3.200; wz[42] =  10.000
        wx[43] =  21.000; wy[43] =  3.200; wz[43] =   0.500
        wx[44] =  27.100; wy[44] =  0.000; wz[44] = -25.100
        wx[45] =  34.000; wy[45] =  0.000; wz[45] = -18.200
        wx[46] =  14.500; wy[46] =  0.000; wz[46] = -25.000
        wx[47] =  33.800; wy[47] =  0.000; wz[47] =  -5.500
        wx[48] =  33.800; wy[48] =  0.000; wz[48] =   1.000
        wx[49] =  33.800; wy[49] =  0.000; wz[49] =  11.500
        wx[50] =  32.500; wy[50] =  0.000; wz[50] =  19.500
        wx[51] =  22.000; wy[51] =  0.000; wz[51] =  19.500
        wx[52] =  11.500; wy[52] =  0.000; wz[52] =  22.500
        wx[53] =  -7.200; wy[53] =  0.000; wz[53] = -21.600
        wx[54] =   7.200; wy[54] =  0.000; wz[54] =  21.600
        wok[13] = Int32(0)
        wok[14] = Int32(0)
        wok[15] = Int32(0)
        wok[16] = Int32(0)
        wok[24] = Int32(0)
        wok[25] = Int32(0)
        wok[31] = Int32(0)
        wok[34] = Int32(0)
        wok[40] = Int32(0)
        wok[41] = Int32(0)
        wok[42] = Int32(0)
        wok[43] = Int32(0)
    end
    _wp_link!(st, Int32(1), Int32(2))
    _wp_link!(st, Int32(1), Int32(3))
    _wp_link!(st, Int32(2), Int32(11))
    _wp_link!(st, Int32(3), Int32(28))
    _wp_link!(st, Int32(3), Int32(30))
    _wp_link!(st, Int32(4), Int32(5))
    _wp_link!(st, Int32(4), Int32(6))
    _wp_link!(st, Int32(5), Int32(6))
    _wp_link!(st, Int32(5), Int32(10))
    _wp_link!(st, Int32(5), Int32(15))
    _wp_link!(st, Int32(6), Int32(8))
    _wp_link!(st, Int32(7), Int32(8))
    _wp_link!(st, Int32(7), Int32(9))
    _wp_link!(st, Int32(7), Int32(12))
    _wp_link!(st, Int32(8), Int32(12))
    _wp_link!(st, Int32(9), Int32(53))
    _wp_link!(st, Int32(10), Int32(12))
    _wp_link!(st, Int32(10), Int32(22))
    _wp_link!(st, Int32(10), Int32(27))
    _wp_link!(st, Int32(10), Int32(28))
    _wp_link!(st, Int32(11), Int32(16))
    _wp_link!(st, Int32(11), Int32(32))
    _wp_link!(st, Int32(13), Int32(14))
    _wp_link!(st, Int32(13), Int32(16))
    _wp_link!(st, Int32(14), Int32(15))
    _wp_link!(st, Int32(17), Int32(18))
    _wp_link!(st, Int32(17), Int32(19))
    _wp_link!(st, Int32(17), Int32(20))
    _wp_link!(st, Int32(17), Int32(21))
    _wp_link!(st, Int32(18), Int32(19))
    _wp_link!(st, Int32(18), Int32(22))
    _wp_link!(st, Int32(18), Int32(28))
    _wp_link!(st, Int32(19), Int32(23))
    _wp_link!(st, Int32(19), Int32(29))
    _wp_link!(st, Int32(20), Int32(27))
    _wp_link!(st, Int32(21), Int32(26))
    _wp_link!(st, Int32(22), Int32(24))
    _wp_link!(st, Int32(23), Int32(25))
    _wp_link!(st, Int32(23), Int32(37))
    _wp_link!(st, Int32(24), Int32(25))
    _wp_link!(st, Int32(26), Int32(51))
    _wp_link!(st, Int32(28), Int32(30))
    _wp_link!(st, Int32(29), Int32(37))
    _wp_link!(st, Int32(29), Int32(46))
    _wp_link!(st, Int32(31), Int32(32))
    _wp_link!(st, Int32(31), Int32(33))
    _wp_link!(st, Int32(33), Int32(54))
    _wp_link!(st, Int32(34), Int32(35))
    _wp_link!(st, Int32(34), Int32(36))
    _wp_link!(st, Int32(35), Int32(53))
    _wp_link!(st, Int32(36), Int32(38))
    _wp_link!(st, Int32(37), Int32(39))
    _wp_link!(st, Int32(37), Int32(48))
    _wp_link!(st, Int32(38), Int32(43))
    _wp_link!(st, Int32(38), Int32(45))
    _wp_link!(st, Int32(39), Int32(50))
    _wp_link!(st, Int32(39), Int32(51))
    _wp_link!(st, Int32(40), Int32(41))
    _wp_link!(st, Int32(40), Int32(43))
    _wp_link!(st, Int32(41), Int32(42))
    _wp_link!(st, Int32(42), Int32(48))
    _wp_link!(st, Int32(44), Int32(45))
    _wp_link!(st, Int32(44), Int32(46))
    _wp_link!(st, Int32(47), Int32(48))
    _wp_link!(st, Int32(47), Int32(49))
    _wp_link!(st, Int32(48), Int32(49))
    _wp_link!(st, Int32(49), Int32(51))
    _wp_link!(st, Int32(50), Int32(51))
    _wp_link!(st, Int32(50), Int32(52))
    _wp_link!(st, Int32(52), Int32(54))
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
        @inbounds m_i = st.b_mat[i]
        if m_i == MAT_LADDER || m_i == MAT_GLASS || m_i == MAT_GLASS_BROKEN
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
        @inbounds m_i = st.b_mat[i]
        if m_i == MAT_LADDER || m_i == MAT_GLASS || m_i == MAT_GLASS_BROKEN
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

@inline function _diag_glass_overlap(
    x::Float64, y0::Float64, y1::Float64, z::Float64, r::Float64,
    cx::Float64, cy::Float64, cz::Float64, hx::Float64, hy::Float64, hz::Float64,
)::Bool
    if y1 <= (cy - hy) || y0 >= (cy + hy)
        return false
    end
    rx = x - cx; rz = z - cz
    hl = sqrt(hx * hx + hz * hz)
    # ll_diag (cz < 0): wall tangent (+1, -1)/sqrt(2), normal (+1, +1)/sqrt(2)
    # sw_diag (cz >= 0): wall tangent (+1, +1)/sqrt(2), normal (-1, +1)/sqrt(2)
    inv_s2 = 0.7071067811865475
    if cz < 0.0
        d_along = (rx - rz) * inv_s2
        d_perp  = (rx + rz) * inv_s2
    else
        d_along = (rx + rz) * inv_s2
        d_perp  = (-rx + rz) * inv_s2
    end
    return snap_abs(d_along) < (hl + r) && snap_abs(d_perp) < (0.08 + r)
end

@inline function _diag_glass_ray_t(
    ox::Float64, oy::Float64, oz::Float64,
    dx::Float64, dy::Float64, dz::Float64,
    cx::Float64, cy::Float64, cz::Float64,
    hx::Float64, hy::Float64, hz::Float64,
    max_t::Float64,
)::Float64
    rx = ox - cx; rz = oz - cz
    hl = sqrt(hx * hx + hz * hz)
    inv_s2 = 0.7071067811865475
    if cz < 0.0
        ou = (rx - rz) * inv_s2; ov = (rx + rz) * inv_s2
        du = (dx - dz) * inv_s2; dv = (dx + dz) * inv_s2
    else
        ou = (rx + rz) * inv_s2; ov = (-rx + rz) * inv_s2
        du = (dx + dz) * inv_s2; dv = (-dx + dz) * inv_s2
    end
    return ray_aabb_t(ou, oy, ov, du, dy, dv, 0.0, cy, 0.0, hl, hy, 0.08, max_t)
end

function _shatter_glass_along_ray!(
    st::SnapSimState,
    ox::Float64, oy::Float64, oz::Float64,
    dx::Float64, dy::Float64, dz::Float64,
    max_t::Float64,
)::Int32
    broken = Int32(0)
    best_t = max_t + 1.0
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == MAT_GLASS
            cx = st.b_cx[i]; cy = st.b_cy[i]; cz = st.b_cz[i]
            hx = st.b_hx[i]; hy = st.b_hy[i]; hz = st.b_hz[i]
            t = (hx > 0.35 && hz > 0.35) ?
                _diag_glass_ray_t(ox, oy, oz, dx, dy, dz, cx, cy, cz, hx, hy, hz, max_t) :
                ray_aabb_t(ox, oy, oz, dx, dy, dz, cx, cy, cz, hx, hy, hz, max_t)
            if t >= 0.0 && t <= max_t
                @inbounds st.b_mat[i] = MAT_GLASS_BROKEN
                st.ev_glass_break = Int32(1)
                if t < best_t
                    best_t = t
                    st.ev_glass_x = ox + dx * t
                    st.ev_glass_y = oy + dy * t
                    st.ev_glass_z = oz + dz * t
                end
                broken += Int32(1)
            end
        end
        i += Int32(1)
    end
    return broken
end

function _shatter_glass_radius!(st::SnapSimState, fx::Float64, fy::Float64, fz::Float64, rad::Float64)::Int32
    r2 = rad * rad
    broken = Int32(0)
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == MAT_GLASS
            dx = max(0.0, snap_abs(fx - st.b_cx[i]) - st.b_hx[i])
            dy = max(0.0, snap_abs(fy - st.b_cy[i]) - st.b_hy[i])
            dz = max(0.0, snap_abs(fz - st.b_cz[i]) - st.b_hz[i])
            if (dx * dx + dy * dy + dz * dz) <= r2
                @inbounds st.b_mat[i] = MAT_GLASS_BROKEN
                st.ev_glass_break = Int32(1)
                st.ev_glass_x = st.b_cx[i]
                st.ev_glass_y = st.b_cy[i]
                st.ev_glass_z = st.b_cz[i]
                broken += Int32(1)
            end
        end
        i += Int32(1)
    end
    return broken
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
    nw = st.wp_count > Int32(0) && st.wp_count <= SNAP_NUM_WPS ? st.wp_count : SNAP_NUM_WPS
    stride = SNAP_NUM_WPS
    n_tot = stride * stride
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
            diag = (i - Int32(1)) * stride + i
            st.nav_dist[diag] = 0.0
            st.nav_next[diag] = i
            wx = st.wp_x[i]; wy = st.wp_y[i]; wz = st.wp_z[i]
        end
        t_sky = world_raycast(st, wx, wy + 1.55, wz, 0.0, 1.0, 0.0, 36.0)
        @inbounds st.wp_sheltered[i] = t_sky < 35.5 ? Int32(1) : Int32(0)

        # Precompute 8-direction low-cover (headglitch), full-cover (reload shelter) & overlook score
        c_low = Int32(0)
        c_full = Int32(0)
        los_sum = 0.0
        best_open_t = -1.0
        best_open_ang = 0.0
        di = Int32(0)
        while di < Int32(8)
            ang = Float64(di) * 0.7853981633974483
            ddx = sin(ang); ddz = -cos(ang)
            t_w = world_raycast(st, wx, wy + 0.85, wz, ddx, 0.0, ddz, 16.0)
            t_e = world_raycast(st, wx, wy + 1.45, wz, ddx, 0.0, ddz, 16.0)
            if t_w < 1.65 && t_e > 3.0
                c_low = c_low | (Int32(1) << di)
            end
            if t_w < 2.1 && t_e < 2.1
                c_full = c_full | (Int32(1) << di)
            end
            if t_e > best_open_t
                best_open_t = t_e
                best_open_ang = ang
            end
            los_sum += (t_e < 16.0 ? t_e : 16.0)
            di += Int32(1)
        end
        @inbounds begin
            st.wp_cover_mask[i] = c_low
            st.wp_full_cover_mask[i] = c_full
            st.wp_overlook[i] = wy * 0.42 + (los_sum / 128.0)
            st.wp_open_yaw[i] = best_open_ang
        end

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
                    cell = (i - Int32(1)) * stride + nb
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

    # Floyd-Warshall relaxation (up to 56^3 = 175,616 iterations, < 0.3 ms)
    k = Int32(1)
    while k <= nw
        krow = (k - Int32(1)) * stride
        i = Int32(1)
        while i <= nw
            irow = (i - Int32(1)) * stride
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
    nw = st.wp_count > Int32(0) ? st.wp_count : SNAP_NUM_WPS
    best_w = Int32(1)
    best_d2 = 1.0e12
    w = Int32(1)
    while w <= nw
        @inbounds begin
            dx = st.wp_x[w] - x
            dy = st.wp_y[w] - y
            dz = st.wp_z[w] - z
        end
        d2 = dx * dx + dy * dy * 10.0 + dz * dz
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
    nw = st.wp_count > Int32(0) ? st.wp_count : SNAP_NUM_WPS
    row = (from_wp - Int32(1)) * SNAP_NUM_WPS
    w = Int32(1)
    while w <= nw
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
    # Cap snipers to 1 per 6-bot lobby (idx == 3 only) so Rust-sized arenas never suffer dual cross-map spawn sniping!
    if idx == Int32(3)
        return WEAP_SNIPER
    elseif (idx % Int32(2)) == Int32(0)
        return WEAP_SMG
    end
    return WEAP_CARBINE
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
    nw = st.wp_count > Int32(0) ? st.wp_count : SNAP_NUM_WPS
    w = Int32(1)
    while w <= nw
        @inbounds if st.wp_spawn_ok[w] == Int32(0)
            w += Int32(1); continue
        end
        @inbounds begin
            wx = st.wp_x[w]; wy = st.wp_y[w]; wz = st.wp_z[w]
        end
        min_d2 = 1.0e9
        seen_by_enemy = false

        if check_player && st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0 && _is_hostile_teams(st.mode_id, spawn_team, st.player_team)
            dx = st.px - wx; dy = st.py - wy; dz = st.pz - wz
            d2 = dx * dx + dy * dy + dz * dz
            if d2 < min_d2; min_d2 = d2; end
            if d2 < 7225.0 && _has_los(st, wx, wy + 1.45, wz, st.px, st.py + st.eye_h, st.pz)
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
                    if !seen_by_enemy && d2 < 7225.0 && _has_los(st, wx, wy + 1.45, wz, bx, by + 1.45, bz)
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
                if !seen_by_enemy && d2 < 7225.0 && _has_los(st, wx, wy + 1.45, wz, rx, ry + 1.45, rz)
                    seen_by_enemy = true
                end
            end
            r += Int32(1)
        end

        u, nr = snap_rand01(st.rng); st.rng = nr
        dist_term = min_d2 > 1600.0 ? 1600.0 : min_d2
        prox_pen = min_d2 < 144.0 ? (144.0 - min_d2) * 8.5 : 0.0
        los_bonus = seen_by_enemy ? -1000.0 : 500.0
        score = dist_term - prox_pen + los_bonus + u * 35.0
        if score > best_score
            best_score = score
            best_wp = w
        end
        w += Int32(1)
    end
    return best_wp
end

function _pick_next_nav_wp(st::SnapSimState, cur_wp::Int32, prev_wp::Int32)::Int32
    @inbounds deg = st.wp_deg[cur_wp]
    if deg <= Int32(0)
        u, nr = snap_rand01(st.rng); st.rng = nr
        nw = st.wp_count > Int32(0) ? st.wp_count : SNAP_NUM_WPS
        nwp = Int32(1) + Int32(floor(u * Float64(nw)))
        if nwp > nw; nwp = nw; end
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
        st.bot_yaw[idx] = length(st.wp_open_yaw) >= best_wp ? st.wp_open_yaw[best_wp] : atan(0.0 - st.bot_x[idx], -(0.0 - st.bot_z[idx]))
        if length(st.bot_death_t) >= idx; st.bot_death_t[idx] = 0.0; end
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
        # Archetype role matches loadout: 0=ANCHOR (M4), 1=RUSHER (UMP45), 2=MARKSMAN (Sniper)
        st.bot_role[idx] = bw == WEAP_SMG ? Int32(1) : (bw == WEAP_SNIPER ? Int32(2) : Int32(0))
        st.bot_state[idx] = Int32(0)
        st.bot_state_t[idx] = 0.0
        st.bot_lkp_x[idx] = 0.0
        st.bot_lkp_y[idx] = 0.0
        st.bot_lkp_z[idx] = 0.0
        st.bot_lkp_t[idx] = 0.0
        st.bot_lkp_conf[idx] = 0.0
        st.bot_los_grace[idx] = 0.0
        st.bot_cue_delay[idx] = 0.0
        st.bot_aim_yaw[idx] = st.bot_yaw[idx]
        st.bot_aim_pitch[idx] = 0.0
        st.bot_aim_vyaw[idx] = 0.0
        st.bot_aim_vpitch[idx] = 0.0
        st.bot_recoil_p[idx] = 0.0
        st.bot_burst_left[idx] = Int32(0)
        st.bot_burst_cd[idx] = 0.0
        st.bot_stance[idx] = STANCE_STAND
        st.bot_sprint[idx] = Int32(0)
        st.bot_ads[idx] = 0.0
        st.bot_muzzle_t[idx] = 0.0
        st.bot_dmg_t[idx] = 10.0
        st.bot_flinch_t[idx] = 0.0
        st.bot_vx[idx] = 0.0
        st.bot_vz[idx] = 0.0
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
    if Int32(1) + rem_cnt > st.mp_human_count
        st.mp_human_count = Int32(1) + rem_cnt
    elseif rem_cnt == Int32(0) && st.mp_human_count < Int32(1)
        st.mp_human_count = Int32(1)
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

    st.arena_hx = 20.2
    st.arena_hz = 20.2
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
    st.uav_sonar_range = sqrt(st.arena_hx * st.arena_hx + st.arena_hz * st.arena_hz) * 1.15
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
    st.wp_sheltered       = zeros(Int32,   nw)
    st.wp_cover_mask      = zeros(Int32,   nw)
    st.wp_full_cover_mask = zeros(Int32,   nw)
    st.wp_overlook        = zeros(Float64, nw)
    st.wp_open_yaw        = zeros(Float64, nw)
    st.wp_spawn_ok        = ones(Int32,    nw)

    nb = Int(SNAP_NUM_BOTS)
    st.bot_x         = zeros(Float64, nb)
    st.bot_y         = zeros(Float64, nb)
    st.bot_z         = zeros(Float64, nb)
    st.bot_vy        = zeros(Float64, nb)
    st.bot_yaw       = zeros(Float64, nb)
    st.bot_hp        = zeros(Float64, nb)
    st.bot_alive     = zeros(Int32, nb)
    st.bot_respawn   = zeros(Float64, nb)
    st.bot_streak    = zeros(Int32, nb)
    st.bot_score     = zeros(Int32, nb)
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
    st.bot_goal_wp    = zeros(Int32, nb)
    st.bot_role       = zeros(Int32, nb)
    st.bot_state      = zeros(Int32, nb)
    st.bot_state_t    = zeros(Float64, nb)
    st.bot_lkp_x      = zeros(Float64, nb)
    st.bot_lkp_y      = zeros(Float64, nb)
    st.bot_lkp_z      = zeros(Float64, nb)
    st.bot_lkp_t      = zeros(Float64, nb)
    st.bot_lkp_conf   = zeros(Float64, nb)
    st.bot_los_grace  = zeros(Float64, nb)
    st.bot_cue_delay  = zeros(Float64, nb)
    st.bot_aim_yaw    = zeros(Float64, nb)
    st.bot_aim_pitch  = zeros(Float64, nb)
    st.bot_aim_vyaw   = zeros(Float64, nb)
    st.bot_aim_vpitch = zeros(Float64, nb)
    st.bot_recoil_p   = zeros(Float64, nb)
    st.bot_burst_left = zeros(Int32, nb)
    st.bot_burst_cd   = zeros(Float64, nb)
    st.bot_stance     = zeros(Int32, nb)
    st.bot_sprint     = zeros(Int32, nb)
    st.bot_ads        = zeros(Float64, nb)
    st.bot_muzzle_t   = zeros(Float64, nb)
    st.bot_dmg_t      = zeros(Float64, nb)
    st.bot_flinch_t   = zeros(Float64, nb)
    st.bot_vx         = zeros(Float64, nb)
    st.bot_vz         = zeros(Float64, nb)
    st.bot_death_t    = zeros(Float64, nb)
    st.bot_death_yaw  = zeros(Float64, nb)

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
    st.kc_bpitch    = zeros(Float64, nkc * nb)
    st.kc_bads      = zeros(Float64, nkc * nb)
    st.kc_bstance   = zeros(Int32,   nkc * nb)
    st.kc_bfire     = zeros(Int32,   nkc)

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
    lim_x = st.arena_hx - 0.8
    lim_z = st.arena_hz - 0.8
    if x < -lim_x || x > lim_x || z < -lim_z || z > lim_z
        return true
    end
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds m_i = st.b_mat[i]
        if m_i == MAT_LADDER || m_i == MAT_GLASS_BROKEN
            i += Int32(1); continue
        end
        @inbounds begin
            cy = st.b_cy[i]; hy = st.b_hy[i]
            if (cy + hy) > y + 0.005
                cx = st.b_cx[i]; cz = st.b_cz[i]; hx = st.b_hx[i]; hz = st.b_hz[i]
                if m_i == MAT_GLASS && hx > 0.35 && hz > 0.35
                    if _diag_glass_overlap(x, y + 0.02, y + h, z, r, cx, cy, cz, hx, hy, hz)
                        return true
                    end
                elseif aabb_overlap(x, y + 0.02, y + h, z, r, cx, cy, cz, hx, hy, hz)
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
        @inbounds m_i = st.b_mat[i]
        if m_i == MAT_LADDER || m_i == MAT_GLASS_BROKEN
            i += Int32(1); continue
        end
        @inbounds begin
            cy = st.b_cy[i]; hy = st.b_hy[i]
            bot = cy - hy
            if bot > y + 0.35 && bot < y + h
                cx = st.b_cx[i]; cz = st.b_cz[i]; hx = st.b_hx[i]; hz = st.b_hz[i]
                if m_i == MAT_GLASS && hx > 0.35 && hz > 0.35
                    if _diag_glass_overlap(x, y + 0.35, y + h, z, r, cx, cy, cz, hx, hy, hz)
                        return true
                    end
                elseif aabb_overlap(x, y + 0.35, y + h, z, r, cx, cy, cz, hx, hy, hz)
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
        @inbounds m_i = st.b_mat[i]
        if m_i == MAT_LADDER || m_i == MAT_GLASS_BROKEN
            i += Int32(1); continue
        end
        @inbounds begin
            cx = st.b_cx[i]; cy = st.b_cy[i]; cz = st.b_cz[i]
            hx = st.b_hx[i]; hy = st.b_hy[i]; hz = st.b_hz[i]
        end
        if m_i == MAT_GLASS && hx > 0.35 && hz > 0.35
            if _diag_glass_overlap(x, cy - hy - 0.1, cy + hy + 0.1, z, r, cx, cy, cz, hx, hy, hz)
                top = cy + hy
                if top <= (y + step_allow) && top > best
                    best = top
                end
            end
        elseif (x + r) > (cx - hx) && (x - r) < (cx + hx) && (z + r) > (cz - hz) && (z - r) < (cz + hz)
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
        lcx  = st.b_cx[li]
        lcy  = st.b_cy[li]
        lcz  = st.b_cz[li]
        lhx  = st.b_hx[li]
        lhy  = st.b_hy[li]
        lhz  = st.b_hz[li]
    end
    ltop = lcy + lhy
    if lhx >= lhz
        f_pos = _floor_height_under(st, lcx, ltop + 0.25, lcz + lhz + 0.65, 0.25, 0.45)
        f_neg = _floor_height_under(st, lcx, ltop + 0.25, lcz - lhz - 0.65, 0.25, 0.45)
        d_pos = snap_abs(f_pos - ltop)
        d_neg = snap_abs(f_neg - ltop)
        if d_pos + 0.15 < d_neg
            return (0.0, 1.0)
        elseif d_neg + 0.15 < d_pos
            return (0.0, -1.0)
        end
        return (0.0, lcz >= 0.0 ? -1.0 : 1.0)
    else
        f_pos = _floor_height_under(st, lcx + lhx + 0.65, ltop + 0.25, lcz, 0.25, 0.45)
        f_neg = _floor_height_under(st, lcx - lhx - 0.65, ltop + 0.25, lcz, 0.25, 0.45)
        d_pos = snap_abs(f_pos - ltop)
        d_neg = snap_abs(f_neg - ltop)
        if d_pos + 0.15 < d_neg
            return (1.0, 0.0)
        elseif d_neg + 0.15 < d_pos
            return (-1.0, 0.0)
        end
        return (lcx >= 0.0 ? -1.0 : 1.0, 0.0)
    end
end

function _find_nth_ladder_brush(st::SnapSimState, nth::Int32)::Int32
    seen = Int32(0)
    n = st.brush_count
    i = Int32(1)
    while i <= n
        @inbounds if st.b_mat[i] == MAT_LADDER
            seen += Int32(1)
            if seen == nth
                return i
            end
        end
        i += Int32(1)
    end
    return Int32(0)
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
    # Candidate A: X then Z
    ax = x; ay = y; az = z
    if snap_abs(dx) > 1.0e-7
        tx = ax + dx
        if !_collides_world(st, tx, ay, az, r, h)
            ax = tx
        else
            cand_y = _floor_height_under(st, tx, ay, az, r, IW4_STEP_SIZE)
            if cand_y > ay + 0.005 && !_collides_world(st, tx, cand_y, az, r, h)
                ax = tx; ay = cand_y
            else
                lo = 0.0; hi = 1.0; it = Int32(0)
                while it < Int32(5)
                    mid = 0.5 * (lo + hi)
                    if _collides_world(st, ax + dx * mid, ay, az, r, h); hi = mid; else; lo = mid; end
                    it += Int32(1)
                end
                ax += dx * lo
            end
        end
    end
    if snap_abs(dz) > 1.0e-7
        tz = az + dz
        if !_collides_world(st, ax, ay, tz, r, h)
            az = tz
        else
            cand_y = _floor_height_under(st, ax, ay, tz, r, IW4_STEP_SIZE)
            if cand_y > ay + 0.005 && !_collides_world(st, ax, cand_y, tz, r, h)
                az = tz; ay = cand_y
            else
                lo = 0.0; hi = 1.0; it = Int32(0)
                while it < Int32(5)
                    mid = 0.5 * (lo + hi)
                    if _collides_world(st, ax, ay, az + dz * mid, r, h); hi = mid; else; lo = mid; end
                    it += Int32(1)
                end
                az += dz * lo
            end
        end
    end
    # Candidate B: Z then X (eliminates sticky AABB corner catches on diagonal walls/crates)
    bx = x; by = y; bz = z
    if snap_abs(dz) > 1.0e-7
        tz = bz + dz
        if !_collides_world(st, bx, by, tz, r, h)
            bz = tz
        else
            cand_y = _floor_height_under(st, bx, by, tz, r, IW4_STEP_SIZE)
            if cand_y > by + 0.005 && !_collides_world(st, bx, cand_y, tz, r, h)
                bz = tz; by = cand_y
            else
                lo = 0.0; hi = 1.0; it = Int32(0)
                while it < Int32(5)
                    mid = 0.5 * (lo + hi)
                    if _collides_world(st, bx, by, bz + dz * mid, r, h); hi = mid; else; lo = mid; end
                    it += Int32(1)
                end
                bz += dz * lo
            end
        end
    end
    if snap_abs(dx) > 1.0e-7
        tx = bx + dx
        if !_collides_world(st, tx, by, bz, r, h)
            bx = tx
        else
            cand_y = _floor_height_under(st, tx, by, bz, r, IW4_STEP_SIZE)
            if cand_y > by + 0.005 && !_collides_world(st, tx, cand_y, bz, r, h)
                bx = tx; by = cand_y
            else
                lo = 0.0; hi = 1.0; it = Int32(0)
                while it < Int32(5)
                    mid = 0.5 * (lo + hi)
                    if _collides_world(st, bx + dx * mid, by, bz, r, h); hi = mid; else; lo = mid; end
                    it += Int32(1)
                end
                bx += dx * lo
            end
        end
    end
    da2 = (ax - x) * (ax - x) + (az - z) * (az - z)
    db2 = (bx - x) * (bx - x) + (bz - z) * (bz - z)
    if db2 > da2 + 1.0e-7
        return (bx, by, bz)
    end
    return (ax, ay, az)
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
            prev_w = st.weapon
            sw_t = weap_swap_time(prev_w, w)
            st.weapon = w
            st.reload_timer = 0.0
            st.reload_stage = Int32(0)
            st.reload_empty = Int32(0)
            st.reload_added = Int32(0)
            st.sniper_bolt_elapsed = 2.0
            st.sniper_bolt_stage = Int32(4)
            st.swap_dur = Float32(sw_t)
            st.weap_swap_timer = Float32(sw_t)
            st.switch_timer = sw_t
            st.fire_cd = sw_t * 0.65
            st.sway_yaw = 0.0
            st.sway_pitch = 0.0
            st.ev_swap = Int32(1)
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
        prev_w = st.weapon
        sw_t = weap_swap_time(prev_w, target)
        st.weapon = target
        st.reload_timer = 0.0
        st.reload_stage = Int32(0)
        st.reload_empty = Int32(0)
        st.reload_added = Int32(0)
        st.sniper_bolt_elapsed = 2.0
        st.sniper_bolt_stage = Int32(4)
        st.swap_dur = Float32(sw_t)
        st.weap_swap_timer = Float32(sw_t)
        st.switch_timer = sw_t
        st.fire_cd = sw_t * 0.65
        st.sway_yaw = 0.0
        st.sway_pitch = 0.0
        st.ev_swap = Int32(1)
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
    st.breath_timer = weap_breath_max(st.perk3)
    return nothing
end

function _set_initial_map_spawn!(st::SnapSimState)::Nothing
    slot_idx = st.player_slot >= Int32(1) ? st.player_slot : Int32(1)
    is_team_mode = (st.mode_id == MODE_TDM || st.mode_id == MODE_DOM)
    alt_side = is_team_mode ? (st.player_team == Int32(2)) : ((slot_idx & Int32(1)) == Int32(0))
    s = ((slot_idx - Int32(1)) & Int32(7)) + Int32(1)
    st.py = 0.0
    if st.map_id == MAP_CONCOURSE
        if alt_side
            if s == Int32(1);  st.px =  51.500; st.py =  0.000; st.pz = -32.000
            elseif s == Int32(2);  st.px =  51.500; st.py =  0.000; st.pz = -24.500
            elseif s == Int32(3);  st.px =  54.500; st.py =  0.000; st.pz = -14.000
            elseif s == Int32(4);  st.px =  53.500; st.py =  0.000; st.pz =   4.500
            elseif s == Int32(5);  st.px =  47.500; st.py =  0.000; st.pz =  26.500
            elseif s == Int32(6);  st.px =  43.000; st.py =  0.000; st.pz = -27.500
            elseif s == Int32(7);  st.px =  51.000; st.py =  0.000; st.pz = -35.500
            else;                st.px =  43.500; st.py =  0.000; st.pz =  26.500
            end
            st.yaw = atan(28.00 - st.px, -(-5.00 - st.pz))
        else
            if s == Int32(1)
                if is_team_mode
                    st.px = -52.500; st.py =  3.660; st.pz =   8.500; st.yaw = atan(-25.00 - st.px, -(2.80 - st.pz))
                else
                    st.px = -49.500; st.py =  3.660; st.pz =   1.000; st.yaw = 1.5708
                end
            elseif s == Int32(2)
                st.px = -52.500; st.py =  3.660; st.pz =  -1.500; st.yaw = atan(-25.00 - st.px, -(2.80 - st.pz))
            elseif s == Int32(3)
                st.px = -48.500; st.py =  3.660; st.pz =   1.000; st.yaw = atan(-25.00 - st.px, -(2.80 - st.pz))
            elseif s == Int32(4)
                st.px = -48.500; st.py =  3.660; st.pz =  11.500; st.yaw = atan(-25.00 - st.px, -(2.80 - st.pz))
            elseif s == Int32(5)
                st.px = -46.500; st.py =  3.660; st.pz =  15.500; st.yaw = atan(-25.00 - st.px, -(2.80 - st.pz))
            elseif s == Int32(6)
                st.px = -53.500; st.py =  3.660; st.pz =   3.500; st.yaw = atan(-25.00 - st.px, -(2.80 - st.pz))
            elseif s == Int32(7)
                st.px = -49.500; st.py =  3.660; st.pz =  -4.500; st.yaw = atan(-25.00 - st.px, -(2.80 - st.pz))
            else
                st.px = -39.000; st.py =  3.660; st.pz =  23.500; st.yaw = atan(-25.00 - st.px, -(2.80 - st.pz))
            end
        end
        st.pitch = 0.02
    elseif st.map_id == MAP_BONEYARD
        if alt_side
            if s == Int32(1);  st.px =  33.500; st.py =  0.000; st.pz = -25.500
            elseif s == Int32(2);  st.px =  30.000; st.py =  0.000; st.pz = -25.500
            elseif s == Int32(3);  st.px =  26.500; st.py =  0.000; st.pz = -25.500
            elseif s == Int32(4);  st.px =  23.000; st.py =  0.000; st.pz = -25.500
            elseif s == Int32(5);  st.px =  23.500; st.py =  0.000; st.pz = -19.200
            elseif s == Int32(6);  st.px =  33.500; st.py =  0.000; st.pz = -21.500
            elseif s == Int32(7);  st.px =  28.000; st.py =  0.000; st.pz = -19.500
            else;                st.px =  19.500; st.py =  0.000; st.pz = -21.000
            end
            st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
        else
            if s == Int32(1)
                if is_team_mode
                    st.px = -33.500; st.py =  0.000; st.pz =  25.500; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
                else
                    st.px = -13.800; st.py =  0.000; st.pz =   7.600; st.yaw = 0.2800
                end
            elseif s == Int32(2)
                st.px = -30.000; st.py =  0.000; st.pz =  25.500; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(3)
                st.px = -26.500; st.py =  0.000; st.pz =  25.500; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(4)
                st.px = -23.000; st.py =  0.000; st.pz =  25.500; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(5)
                st.px = -23.500; st.py =  0.000; st.pz =  19.200; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(6)
                st.px = -33.500; st.py =  0.000; st.pz =  21.500; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(7)
                st.px = -28.000; st.py =  0.000; st.pz =  19.500; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            else
                st.px = -19.500; st.py =  0.000; st.pz =  21.000; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            end
        end
        st.pitch = 0.02
    else
        if alt_side
            if s == Int32(1);  st.px =  22.200; st.py =  0.000; st.pz = -22.400
            elseif s == Int32(2);  st.px =  19.200; st.py =  0.000; st.pz = -22.400
            elseif s == Int32(3);  st.px =  16.200; st.py =  0.000; st.pz = -22.400
            elseif s == Int32(4);  st.px =  22.200; st.py =  0.000; st.pz = -19.700
            elseif s == Int32(5);  st.px =  19.200; st.py =  0.000; st.pz = -19.700
            elseif s == Int32(6);  st.px =  16.200; st.py =  0.000; st.pz = -19.700
            elseif s == Int32(7);  st.px =  22.200; st.py =  0.000; st.pz = -16.800
            else;                st.px =  15.200; st.py =  0.000; st.pz = -16.800
            end
            st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
        else
            if s == Int32(1)
                if is_team_mode
                    st.px = -22.200; st.py =  0.000; st.pz =  22.400; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
                else
                    st.px = -12.000; st.py =  0.000; st.pz =   6.500; st.yaw = 0.9200
                end
            elseif s == Int32(2)
                st.px = -19.200; st.py =  0.000; st.pz =  22.400; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(3)
                st.px = -16.200; st.py =  0.000; st.pz =  22.400; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(4)
                st.px = -22.200; st.py =  0.000; st.pz =  19.700; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(5)
                st.px = -19.200; st.py =  0.000; st.pz =  19.700; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(6)
                st.px = -16.200; st.py =  0.000; st.pz =  19.700; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            elseif s == Int32(7)
                st.px = -22.200; st.py =  0.000; st.pz =  16.800; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            else
                st.px = -15.200; st.py =  0.000; st.pz =  16.800; st.yaw = atan(0.00 - st.px, -(0.00 - st.pz))
            end
        end
        st.pitch = 0.02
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
    # Restore all shattered architectural glass panes on match start/reset
    gi_rst = Int32(1)
    nb_rst = st.brush_count
    while gi_rst <= nb_rst
        @inbounds if st.b_mat[gi_rst] == MAT_GLASS_BROKEN
            st.b_mat[gi_rst] = MAT_GLASS
        end
        gi_rst += Int32(1)
    end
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
    st.hp = 100.0; st.max_hp = 100.0; st.regen_delay = 0.0; st.hurt_flash = 0.0; st.hurt_dir = 0.0; st.respawn_timer = 0.0; st.player_spawn_grace = 1.5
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
    st.recoil_vp = 0.0; st.recoil_vy = 0.0; st.recoil_roll = 0.0; st.recoil_vr = 0.0
    st.flinch_pitch = 0.0; st.flinch_yaw = 0.0
    st.flinch_vp = 0.0; st.flinch_vy = 0.0; st.flinch_roll = 0.0; st.flinch_vr = 0.0
    st.sway_yaw = 0.0; st.sway_pitch = 0.0; st.breath_timer = weap_breath_max(st.perk3); st.breath_cooldown = 0.0; st.fall_punch = 0.0
    st.prev_breath = Int32(0); st.prev_sprint = Int32(0); st.prone_queued = Int32(0); st.fire_buf_t = 0.0
    st.mantle_t = 0.0; st.mantle_dur = 0.24
    st.mantle_x0 = 0.0; st.mantle_y0 = 0.0; st.mantle_z0 = 0.0
    st.mantle_x1 = 0.0; st.mantle_y1 = 0.0; st.mantle_z1 = 0.0
    st.air_peak_y = 0.0; st.jump_fatigue = 0.0
    st.fire_cd = 0.0; st.reload_timer = 0.0; st.reload_empty = Int32(0); st.reload_added = Int32(0); st.reload_stage = Int32(0)
    st.sniper_bolt_stage = Int32(4); st.sniper_bolt_elapsed = 2.0
    st.switch_timer = 0.0; st.weap_swap_timer = 0.0f0; st.swap_dur = 0.22f0; st.muzzle_flash = 0.0
    st.melee_timer = 0.0f0; st.melee_lunge_t = 0.0f0; st.ev_melee = Int32(0); st.prev_extra = Int32(0)
    st.throw_timer = 0.0f0; st.throw_kind = Int32(0)
    st.frag_active = Int32(0); st.frag_fuse = 0.0; st.ev_frag_boom = Int32(0)
    st.stun_active = Int32(0); st.stun_fuse = 0.0; st.ev_stun_boom = Int32(0); st.player_stun_t = 0.0f0
    st.ev_wallbang = Int32(0); st.ev_glass_break = Int32(0)
    st.ev_glass_x = 0.0; st.ev_glass_y = 0.0; st.ev_glass_z = 0.0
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
    st.pending_class = Int32(0)
    st.last_killer_id = Int32(-1); st.last_killer_weap = Int32(0); st.last_killer_head = Int32(0)
    st.last_killer_dist = 0.0f0; st.last_killer_hp = Int32(0)
    st.last_killer_x = 0.0; st.last_killer_y = 0.0; st.last_killer_z = 0.0
    st.death_elapsed = 0.0; st.death_roll_sign = 1.0f0
    st.ev_score_delta = Int32(0); st.ev_accolade_mask = Int32(0)
    st.mp_ev_score_delta = Int32(0); st.mp_ev_accolade_mask = Int32(0)
    st.flag_contested = Int32(0); st.plr_dom_flag = Int32(0); st.plr_dom_state = Int32(0); st.plr_dom_prog = 0.0f0
    st.ev_dom_event = Int32(0)
    st.last_match_killer = Int32(0); st.last_match_victim = Int32(1); st.last_match_weap = st.weapon
    _reset_ammo!(st)

    _assign_bot_teams!(st)
    _recompute_active_bot_count!(st)

    i = Int32(1)
    while i <= SNAP_NUM_BOTS
        @inbounds begin
            st.bot_alive[i] = Int32(0)
            st.bot_kills[i] = Int32(0)
            st.bot_deaths[i] = Int32(0)
            if length(st.bot_streak) >= i; st.bot_streak[i] = Int32(0); end
            if length(st.bot_score) >= i; st.bot_score[i] = Int32(0); end
            st.bot_fire_ping[i] = 0.0
            st.bot_uav_age[i] = 99.0
            if length(st.bot_death_t) >= i; st.bot_death_t[i] = 0.0; end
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
        st.yaw = length(st.wp_open_yaw) >= best_wp ? st.wp_open_yaw[best_wp] : atan(0.0 - st.px, -(0.0 - st.pz))
    end
    st.pitch = 0.0
    st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
    st.grounded = Int32(1); st.on_ladder = Int32(0); st.sprinting = Int32(0)
    st.stance = STANCE_STAND; st.eye_h = PLR_STAND_EYE
    st.sprint_rem = IW4_SPRINT_TIME; st.player_spawn_grace = 1.5
    st.land_slow = 0.0; st.sprint_out = 0.0; st.fire_buf_t = 0.0; st.prev_breath = Int32(0); st.prev_sprint = Int32(0)
    st.mantle_t = 0.0; st.air_peak_y = st.py; st.jump_fatigue = 0.0
    st.hp = 100.0; st.max_hp = 100.0; st.regen_delay = 0.0; st.hurt_flash = 0.0; st.hurt_dir = 0.0; st.fall_punch = 0.0
    st.flinch_pitch = 0.0; st.flinch_yaw = 0.0
    st.flinch_vp = 0.0; st.flinch_vy = 0.0; st.flinch_roll = 0.0; st.flinch_vr = 0.0
    st.reload_timer = 0.0; st.reload_empty = Int32(0); st.reload_added = Int32(0); st.reload_stage = Int32(0)
    st.prone_queued = Int32(0); st.sniper_bolt_stage = Int32(0); st.sniper_bolt_elapsed = 9.0
    st.ads = 0.0; st.player_stun_t = 0.0f0
    st.melee_timer = 0.0f0; st.melee_lunge_t = 0.0f0; st.throw_timer = 0.0f0; st.throw_kind = Int32(0); st.swap_dur = 0.22f0
    st.recoil_pitch = 0.0; st.recoil_yaw = 0.0; st.recoil_kick = 0.0
    st.recoil_vp = 0.0; st.recoil_vy = 0.0; st.recoil_roll = 0.0; st.recoil_vr = 0.0
    if st.pending_class != Int32(0)
        pw = st.pending_weapon
        if pw != WEAP_CARBINE && pw != WEAP_SNIPER && pw != WEAP_SMG
            pw = WEAP_CARBINE
        end
        st.class_primary = pw
        st.weapon = pw
        st.perk1 = st.pending_perk1
        st.perk2 = st.pending_perk2
        st.perk3 = st.pending_perk3
        st.pending_class = Int32(0)
    end
    st.death_elapsed = 0.0
    st.sway_yaw = 0.0; st.sway_pitch = 0.0; st.breath_timer = weap_breath_max(st.perk3); st.breath_cooldown = 0.0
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
    bfire_mask = Int32(0)
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds begin
            st.kc_bx[base + b]      = st.bot_x[b]
            st.kc_by[base + b]      = st.bot_y[b]
            st.kc_bz[base + b]      = st.bot_z[b]
            st.kc_byaw[base + b]    = st.bot_aim_yaw[b]
            st.kc_bpitch[base + b]  = st.bot_aim_pitch[b]
            st.kc_bads[base + b]    = st.bot_ads[b]
            st.kc_bstance[base + b] = st.bot_stance[b]
            if st.bot_alive[b] == Int32(1)
                alive_mask |= (Int32(1) << (b - Int32(1)))
            end
            if st.bot_muzzle_t[b] > 0.01
                bfire_mask |= (Int32(1) << (b - Int32(1)))
            end
        end
        b += Int32(1)
    end
    @inbounds st.kc_bot_alive[idx] = alive_mask
    @inbounds st.kc_bfire[idx]     = bfire_mask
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
    st.hit_timer    = 0.0
    st.hit_kind     = Int32(0)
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
    if st.hit_timer > 0.0
        st.hit_timer = st.hit_timer > dt ? st.hit_timer - dt : 0.0
        if st.hit_timer <= 0.0; st.hit_kind = Int32(0); end
    end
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
        if st.kc_killer_id >= Int32(1) && st.kc_killer_id <= SNAP_NUM_BOTS
            kb_0 = (f0 - Int32(1)) * SNAP_NUM_BOTS + st.kc_killer_id
            kb_1 = (f1 - Int32(1)) * SNAP_NUM_BOTS + st.kc_killer_id
            st.weapon = st.kc_weap
            ba0 = length(st.kc_bads) >= kb_0 ? st.kc_bads[kb_0] : 0.0
            ba1 = length(st.kc_bads) >= kb_1 ? st.kc_bads[kb_1] : 0.0
            st.ads = ba0 + (ba1 - ba0) * sub64
            if length(st.kc_bfire) >= f0 && (st.kc_bfire[f0] & (Int32(1) << (st.kc_killer_id - Int32(1)))) != Int32(0)
                st.muzzle_flash = 0.055
            end
        else
            st.weapon = st.kc_weap_buf[f0]
            st.ads    = st.kc_ads[f0] + (st.kc_ads[f1] - st.kc_ads[f0]) * sub64
            if st.kc_fire[f0] == Int32(1)
                st.muzzle_flash = 0.05
            end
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
    is_head::Bool = false,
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
        kick = (st.weapon == WEAP_SNIPER && st.ads > 0.5) ? 0.056 : 0.034
        # Inject velocity impulse into 2nd-order flinch spring + directional camera roll jolt
        st.flinch_vp = snap_clamp(st.flinch_vp + kick * 24.0, -3.5, 3.5)
        st.flinch_vy = snap_clamp(st.flinch_vy + (u - 0.5) * kick * 20.0, -2.8, 2.8)
        st.flinch_vr = snap_clamp(st.flinch_vr + sin(st.hurt_dir) * kick * 24.0, -3.2, 3.2)
    end

    if st.hp <= 0.0
        st.hp = 0.0
        st.deaths += Int32(1)
        st.streak = Int32(0)
        st.respawn_timer = 2.4
        st.death_elapsed = 0.0
        st.death_roll_sign = sin(st.hurt_dir) >= 0.0 ? 1.0f0 : -1.0f0
        st.last_killer_id = killer_id
        st.last_killer_weap = killer_weap
        st.last_killer_head = is_head ? Int32(1) : Int32(0)
        ddx = from_x - st.px
        ddz = from_z - st.pz
        st.last_killer_dist = Float32(sqrt(ddx * ddx + ddz * ddz))
        st.last_killer_x = from_x
        st.last_killer_y = st.py + 1.4
        st.last_killer_z = from_z
        st.last_killer_hp = Int32(0)
        st.reload_timer = 0.0; st.reload_stage = Int32(0); st.reload_empty = Int32(0); st.reload_added = Int32(0)
        st.sniper_bolt_elapsed = 2.0; st.sniper_bolt_stage = Int32(4)
        st.vx = 0.0; st.vz = 0.0; st.sprinting = Int32(0); st.on_ladder = Int32(0); st.mantle_t = 0.0
        st.ev_player_died = Int32(1)
        _push_killfeed!(st, killer_id, Int32(0), killer_weap, is_head ? Int32(1) : Int32(0))
        if killer_id >= Int32(1) && killer_id <= SNAP_NUM_BOTS
            @inbounds begin
                st.bot_kills[killer_id] += Int32(1)
                if length(st.bot_streak) >= killer_id; st.bot_streak[killer_id] += Int32(1); end
                if length(st.bot_score) >= killer_id; st.bot_score[killer_id] += is_head ? Int32(100) : Int32(50); end
                bkills = st.bot_kills[killer_id]
                bteam = st.bot_team[killer_id]
                st.last_killer_x = st.bot_x[killer_id]
                st.last_killer_y = st.bot_y[killer_id] + 1.4
                st.last_killer_z = st.bot_z[killer_id]
                st.last_killer_hp = unsafe_trunc(Int32, snap_clamp(st.bot_hp[killer_id], 0.0, 100.0))
            end
            st.last_match_killer = killer_id
            st.last_match_victim = Int32(0)
            st.last_match_weap = killer_weap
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
    u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); st.rng = r2
    @inbounds begin
        bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
        dx = sx - bx; dz = sz - bz
        d = sqrt(dx * dx + dz * dz)
        # Human damage bearing has +/-22 deg uncertainty and 80-180ms reaction cue delay (no instant 180 snap!)
        jitter = (u1 - 0.5) * 0.76
        ang = (d > 0.2 ? atan(dx, -dz) : st.bot_yaw[b]) + jitter
        est_d = d > 1.5 ? d : 6.0
        st.bot_lkp_x[b] = bx + sin(ang) * est_d
        st.bot_lkp_y[b] = by
        st.bot_lkp_z[b] = bz - cos(ang) * est_d
        st.bot_lkp_t[b] = 4.2
        st.bot_lkp_conf[b] = 0.62
        st.bot_alert_t[b] = 3.2
        st.bot_alert_x[b] = st.bot_lkp_x[b]
        st.bot_alert_z[b] = st.bot_lkp_z[b]
        st.bot_dmg_t[b] = 0.0
        st.bot_flinch_t[b] = 0.14
        st.bot_aim_vpitch[b] += 1.6
        if st.bot_cue_delay[b] <= 0.0
            st.bot_cue_delay[b] = 0.08 + u2 * 0.10
        end
    end
    return nothing
end

function _award_player_kill!(st::SnapSimState, bot_idx::Int32, headshot::Bool, kill_weap::Int32)::Nothing
    st.kills += Int32(1)
    st.streak += Int32(1)
    if st.streak > st.best_streak; st.best_streak = st.streak; end

    # Exact MW2 scoring (+50 per kill, +100 headshot; TDM adds +1 team score)
    k_pts = headshot ? Int32(100) : Int32(50)
    st.score += k_pts
    st.ev_score_delta += k_pts
    st.last_match_killer = Int32(0)
    st.last_match_victim = bot_idx
    st.last_match_weap = kill_weap
    acc = Int32(0)
    if headshot; acc |= Int32(1); end
    if st.ev_wallbang != Int32(0); acc |= Int32(128); end
    @inbounds begin
        kdx = st.bot_x[bot_idx] - st.px
        kdy = st.bot_y[bot_idx] - st.py
        kdz = st.bot_z[bot_idx] - st.pz
        if (kdx * kdx + kdy * kdy + kdz * kdz) >= 784.0
            acc |= Int32(2) # LONGSHOT (>= 28m)
        end
        if length(st.bot_streak) >= bot_idx
            if st.bot_streak[bot_idx] >= Int32(2)
                acc |= Int32(8) # BUZZKILL
            end
            st.bot_streak[bot_idx] = Int32(0)
        end
    end
    if st.last_killer_id == bot_idx
        acc |= Int32(4) # PAYBACK
        st.last_killer_id = Int32(-1)
    end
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

    # Medals & XP Accolades
    if st.first_blood_done == Int32(0)
        st.first_blood_done = Int32(1)
        st.ev_medal = Int32(1) # FIRST BLOOD
        acc |= Int32(16)
    elseif (st.sim_time - st.last_kill_time) < 3.5
        st.multi_kill += Int32(1)
        st.ev_medal = st.multi_kill >= Int32(2) ? Int32(4) : Int32(3) # DOUBLE / MULTI KILL
    else
        st.multi_kill = Int32(0)
        if kill_weap == WEAP_SNIPER && st.ads > 0.7 && (st.sim_time - st.ads_just_time) < 0.55
            st.ev_medal = Int32(5) # QUICKSCOPE
            acc |= Int32(64)
        elseif headshot
            st.ev_medal = Int32(2) # HEADSHOT
        end
    end
    st.ev_accolade_mask |= acc
    st.last_kill_time = st.sim_time

    @inbounds begin
        st.bot_alive[bot_idx] = Int32(0)
        st.bot_death_t[bot_idx] = 1.65
        st.bot_death_yaw[bot_idx] = st.bot_yaw[bot_idx]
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
    mp_pts = head ? Int32(100) : Int32(50)
    st.score += mp_pts
    st.ev_score_delta += mp_pts
    st.mp_ev_score_delta += mp_pts
    st.last_match_killer = Int32(0)
    st.last_match_victim = Int32(100) + target_slot
    st.last_match_weap = weap
    mp_acc = Int32(0)
    if head; mp_acc |= Int32(1); end
    if is_wallbang != Int32(0); mp_acc |= Int32(128); end
    r_tgt = snap_find_remote_slot(st, target_slot)
    if r_tgt > Int32(0)
        @inbounds begin
            rkdx = st.rem_x[r_tgt] - st.px
            rkdy = st.rem_y[r_tgt] - st.py
            rkdz = st.rem_z[r_tgt] - st.pz
            if (rkdx * rkdx + rkdy * rkdy + rkdz * rkdz) >= 784.0
                mp_acc |= Int32(2) # LONGSHOT
            end
        end
    end
    if st.last_killer_id == Int32(100) + target_slot
        mp_acc |= Int32(4) # PAYBACK
        st.last_killer_id = Int32(-1)
    end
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
    if medal == Int32(1); mp_acc |= Int32(16); end
    if medal == Int32(5); mp_acc |= Int32(64); end
    st.ev_accolade_mask |= mp_acc
    st.mp_ev_accolade_mask |= mp_acc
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
    st.flinch_vp = snap_clamp(st.flinch_vp + kick * 24.0, -3.5, 3.5)
    st.flinch_vy = snap_clamp(st.flinch_vy + (u - 0.5) * kick * 20.0, -2.8, 2.8)
    st.flinch_vr = snap_clamp(st.flinch_vr + sin(st.hurt_dir) * kick * 24.0, -3.2, 3.2)

    is_killed = (killed & Int32(1)) != Int32(0)
    is_head   = (killed & Int32(2)) != Int32(0) ? Int32(1) : Int32(0)
    if is_killed || st.hp <= 0.0
        st.hp = 0.0
        st.deaths += Int32(1)
        st.streak = Int32(0)
        st.respawn_timer = 2.4
        st.death_elapsed = 0.0
        st.death_roll_sign = sin(st.hurt_dir) >= 0.0 ? 1.0f0 : -1.0f0
        st.last_killer_id = Int32(100) + shooter_slot
        st.last_killer_weap = weap
        st.last_killer_head = is_head
        if r > Int32(0)
            @inbounds begin
                st.last_killer_x = st.rem_x[r]
                st.last_killer_y = st.rem_y[r] + 1.4
                st.last_killer_z = st.rem_z[r]
                rdx = st.rem_x[r] - st.px
                rdz = st.rem_z[r] - st.pz
                st.last_killer_dist = Float32(sqrt(rdx * rdx + rdz * rdz))
                st.last_killer_hp = unsafe_trunc(Int32, snap_clamp(st.rem_hp[r], 0.0, 100.0))
            end
        else
            st.last_killer_dist = 0.0f0
            st.last_killer_hp = Int32(100)
        end
        st.last_match_killer = Int32(100) + shooter_slot
        st.last_match_victim = Int32(0)
        st.last_match_weap = weap
        st.reload_timer = 0.0; st.reload_stage = Int32(0); st.reload_empty = Int32(0); st.reload_added = Int32(0)
        st.sniper_bolt_elapsed = 2.0; st.sniper_bolt_stage = Int32(4)
        st.vx = 0.0; st.vz = 0.0; st.sprinting = Int32(0); st.on_ladder = Int32(0); st.mantle_t = 0.0
        st.ev_player_died = Int32(1)
        st.mp_ev_died = Int32(1)
        _push_mp_killfeed!(st, Int32(100) + shooter_slot, Int32(0), weap, is_head)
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
            bst = st.bot_stance[b]
            hscale = bst == STANCE_PRONE ? 0.34 : (bst == STANCE_CROUCH ? 0.72 : 1.0)
            th = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 1.57 * hscale, bz, 0.22, 0.17 * hscale + 0.03, 0.22, best_t)
            if th >= min_t && th < best_t
                best_t = th; hit_kind = Int32(1); hit_idx = b; hit_zone = Int32(3)
            end
            tc = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 1.21 * hscale, bz, 0.34, 0.19 * hscale + 0.03, 0.28, best_t)
            if tc >= min_t && tc < best_t
                best_t = tc; hit_kind = Int32(1); hit_idx = b; hit_zone = Int32(2)
            end
            ts = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 0.87 * hscale, bz, 0.30, 0.15 * hscale + 0.02, 0.24, best_t)
            if ts >= min_t && ts < best_t
                best_t = ts; hit_kind = Int32(1); hit_idx = b; hit_zone = Int32(1)
            end
            tl = ray_aabb_t(ox, oy, oz, dx, dy, dz, bx, by + 0.36 * hscale, bz, 0.28, 0.36 * hscale, 0.24, best_t)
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

function _alert_bots_from_gunshot!(st::SnapSimState, sx::Float64, sy::Float64, sz::Float64, shooter_team::Int32, radius::Float64, ignore_bot::Int32)::Nothing
    r2 = radius * radius
    k = Int32(1)
    while k <= st.active_bot_count
        if k != ignore_bot
            @inbounds if st.bot_alive[k] == Int32(1) && _is_hostile_teams(st.mode_id, st.bot_team[k], shooter_team)
                gdx = sx - st.bot_x[k]; gdz = sz - st.bot_z[k]
                if (gdx * gdx + gdz * gdz) < r2
                    u1, r1 = snap_rand01(st.rng); u2, r2s = snap_rand01(r1); u3, r3 = snap_rand01(r2s); st.rng = r3
                    if st.bot_lkp_conf[k] < 0.70 || st.bot_lkp_t[k] < 1.2
                        st.bot_lkp_x[k] = sx + (u1 - 0.5) * 5.5
                        st.bot_lkp_y[k] = sy
                        st.bot_lkp_z[k] = sz + (u2 - 0.5) * 5.5
                        st.bot_lkp_t[k] = 4.0
                        st.bot_lkp_conf[k] = 0.50
                        if st.bot_cue_delay[k] <= 0.0
                            st.bot_cue_delay[k] = 0.14 + u3 * 0.20
                        end
                    end
                end
            end
        end
        k += Int32(1)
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
            st.reload_empty = Int32(1)
            st.reload_added = Int32(0)
            st.reload_stage = Int32(0)
            st.reload_dur = weap_reload_time(w, st.perk1, true)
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
    st.muzzle_flash = 0.026
    st.ev_shot = w + Int32(1)
    st.player_spawn_grace = 0.0
    # Immediately alert nearby hostile bots (fixes dead tick-order gunshot hearing!)
    _alert_bots_from_gunshot!(st, st.px, st.py, st.pz, st.player_team, w == WEAP_SNIPER ? 36.0 : 26.0, Int32(0))
    if w == WEAP_SNIPER && (mag - Int32(1)) > Int32(0)
        st.sniper_bolt_elapsed = 0.0
        st.sniper_bolt_stage = Int32(0)
    else
        st.sniper_bolt_elapsed = 2.0
        st.sniper_bolt_stage = Int32(4)
    end

    ox = st.px; oy = st.py + st.eye_h; oz = st.pz
    # Unified sightline synced 1:1 with SnapScene camera orientation (including fall_punch!)
    eff_pitch = snap_clamp(st.pitch + st.recoil_pitch + st.sway_pitch + st.flinch_pitch - st.fall_punch * 0.45, -IW4_PITCH_MAX, IW4_PITCH_MAX)
    eff_yaw   = snap_wrap_angle(st.yaw + st.recoil_yaw + st.sway_yaw + st.flinch_yaw)

    uk, r_k1 = snap_rand01(st.rng); uy, r_k2 = snap_rand01(r_k1); ur, r_k3 = snap_rand01(r_k2); st.rng = r_k3
    ads_mul = 1.0 - 0.22 * st.ads
    wn_k = w == WEAP_SNIPER ? 11.0 : (w == WEAP_SMG ? 24.0 : (w == WEAP_DEAGLE ? 19.0 : 22.0))
    # Authentic MW2 per-weapon recoil personalities injected as 2nd-order velocity impulses!
    kick_p = if w == WEAP_SNIPER
        (0.068 + uk * 0.022)
    elseif w == WEAP_DEAGLE
        (0.052 + uk * 0.018)
    elseif w == WEAP_SMG
        (0.015 + uk * 0.009)
    else
        (0.011 + uk * 0.007)
    end
    kick_y = if w == WEAP_SNIPER
        (0.010 + (uy - 0.5) * 0.020)
    elseif w == WEAP_DEAGLE
        ((uy - 0.5) * 0.024)
    elseif w == WEAP_SMG
        ((uy - 0.5) * 0.024)
    else
        (0.002 + (uy - 0.5) * 0.012)
    end
    stance_rec = st.stance == STANCE_PRONE ? 0.72 : (st.stance == STANCE_CROUCH ? 0.85 : 1.0)
    roll_imp = w == WEAP_SNIPER ? 0.34 : (w == WEAP_DEAGLE ? 0.28 : (w == WEAP_SMG ? 0.14 : 0.10))
    st.recoil_vp = snap_clamp(st.recoil_vp + kick_p * wn_k * 2.15 * ads_mul * stance_rec, -8.0, 8.0)
    st.recoil_vy = snap_clamp(st.recoil_vy + kick_y * wn_k * 2.10 * ads_mul * stance_rec, -6.0, 6.0)
    st.recoil_vr = snap_clamp(st.recoil_vr + (ur - 0.5) * 2.0 * roll_imp * wn_k * 0.45 * ads_mul * stance_rec, -4.0, 4.0)
    st.recoil_kick = snap_clamp(st.recoil_kick + ((w == WEAP_SNIPER || w == WEAP_DEAGLE) ? 0.95 : 0.48), 0.0, 1.35)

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

    wall_t1, wall_t2, did_pen = world_raycast_pen(st, ox, oy, oz, dx, dy, dz, 150.0)
    _shatter_glass_along_ray!(st, ox, oy, oz, dx, dy, dz, wall_t1)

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
        w == WEAP_SNIPER ? 0.22 : 0.09, w == WEAP_SNIPER ? Int32(4) : Int32(1),
    )

    if hit_kind != Int32(0)
        dmg = weap_damage_zone(w, best_t, hit_zone, st.perk2)
        if is_wallbang
            dmg *= weap_penetration_scale(w)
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
        st.reload_empty = Int32(1)
        st.reload_added = Int32(0)
        st.reload_stage = Int32(0)
        st.reload_dur = weap_reload_time(w, st.perk1, true)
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
    st.reload_stage = Int32(0)
    st.reload_empty = Int32(0)
    st.reload_added = Int32(0)
    st.sniper_bolt_elapsed = 2.0
    st.sniper_bolt_stage = Int32(4)
    if st.fire_cd < 0.36; st.fire_cd = 0.36; end

    ox = st.px; oy = st.py + st.eye_h; oz = st.pz
    cp = cos(st.pitch)
    fx = sin(st.yaw) * cp; fy = sin(st.pitch); fz = -cos(st.yaw) * cp
    melee_wall_t = world_raycast(st, ox, oy, oz, fx, fy, fz, 2.45)
    _shatter_glass_along_ray!(st, ox, oy, oz, fx, fy, fz, melee_wall_t)

    best_kind = Int32(0)
    best_idx  = Int32(-1)
    best_d    = 2.31
    best_tx   = 0.0; best_tz = 0.0

    # cos(45 deg) = 0.70710678
    cone_cos = 0.70710678

    b = Int32(1)
    while b <= st.active_bot_count
        @inbounds if st.bot_alive[b] == Int32(1) && _is_hostile_teams(st.mode_id, st.player_team, st.bot_team[b])
            bst_ml = length(st.bot_stance) >= b ? st.bot_stance[b] : Int32(0)
            ty_off_ml = bst_ml == STANCE_PRONE ? 0.36 : (bst_ml == STANCE_CROUCH ? 0.82 : 1.15)
            tx = st.bot_x[b] - ox; ty = (st.bot_y[b] + ty_off_ml) - oy; tz = st.bot_z[b] - oz
            d = sqrt(tx * tx + ty * ty + tz * tz)
            if d > 0.05 && d <= 2.3 && d < best_d
                dot_v = (fx * tx + fy * ty + fz * tz) / d
                if dot_v >= cone_cos && _has_los(st, ox, oy, oz, st.bot_x[b], st.bot_y[b] + ty_off_ml, st.bot_z[b])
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
            rfl_ml = st.rem_flags[r]
            ry_off_ml = (rfl_ml & Int32(8)) != Int32(0) ? 0.36 : ((rfl_ml & Int32(4)) != Int32(0) ? 0.82 : 1.15)
            tx = st.rem_x[r] - ox; ty = (st.rem_y[r] + ry_off_ml) - oy; tz = st.rem_z[r] - oz
            d = sqrt(tx * tx + ty * ty + tz * tz)
            if d > 0.05 && d <= 2.3 && d < best_d
                dot_v = (fx * tx + fy * ty + fz * tz) / d
                if dot_v >= cone_cos && _has_los(st, ox, oy, oz, st.rem_x[r], st.rem_y[r] + ry_off_ml, st.rem_z[r])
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
    st.throw_timer = 0.52f0
    st.throw_kind = Int32(1)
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
    st.throw_timer = 0.52f0
    st.throw_kind = Int32(2)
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
    _shatter_glass_radius!(st, fx, fy, fz, 6.5)
    _alert_bots_from_gunshot!(st, fx, fy, fz, st.player_team, 34.0, Int32(0))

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
    _alert_bots_from_gunshot!(st, sx, sy, sz, st.player_team, 22.0, Int32(0))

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
                r_norm = snap_clamp(dist_xz / (st.uav_sonar_range > 1.0 ? st.uav_sonar_range : IW4_UAV_SONAR_RANGE), 0.0, 0.9999)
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
    st.flag_contested = Int32(0)
    st.plr_dom_flag = Int32(0)
    st.plr_dom_state = Int32(0)
    st.plr_dom_prog = 0.0f0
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
        prev_owner = owner
        cnt_a = Int32(0)
        cnt_b = Int32(0)
        plr_on = false

        if st.hp > 0.0 && st.respawn_timer <= 0.0
            d2 = (st.px - fx) * (st.px - fx) + (st.pz - fz) * (st.pz - fz)
            if d2 <= 10.24 && snap_abs(st.py - fy) < 1.05
                plr_on = true
                if st.player_team == Int32(1); cnt_a += Int32(1); else; cnt_b += Int32(1); end
            end
        end

        b = Int32(1)
        while b <= st.active_bot_count
            @inbounds if st.bot_alive[b] == Int32(1)
                d2 = (st.bot_x[b] - fx) * (st.bot_x[b] - fx) + (st.bot_z[b] - fz) * (st.bot_z[b] - fz)
                if d2 <= 10.24 && snap_abs(st.bot_y[b] - fy) < 1.05
                    if st.bot_team[b] == Int32(1); cnt_a += Int32(1); else; cnt_b += Int32(1); end
                end
            end
            b += Int32(1)
        end

        r = Int32(1)
        while r <= MAX_REMOTES
            @inbounds if st.rem_active[r] == Int32(1) && st.rem_hp[r] > 0.0 && (st.rem_flags[r] & Int32(16)) == Int32(0)
                d2 = (st.rem_x[r] - fx) * (st.rem_x[r] - fx) + (st.rem_z[r] - fz) * (st.rem_z[r] - fz)
                if d2 <= 10.24 && snap_abs(st.rem_y[r] - fy) < 1.05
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

        if cnt_a > Int32(0) && cnt_b > Int32(0)
            st.flag_contested |= (Int32(1) << (f - Int32(1)))
        end
        if owner != prev_owner
            if owner == st.player_team
                if plr_on
                    st.score += Int32(150)
                    st.ev_score_delta += Int32(150)
                    st.ev_accolade_mask |= Int32(32)
                    st.ev_dom_event = Int32(20) + f
                else
                    st.ev_dom_event = f
                end
            elseif owner != Int32(0)
                st.ev_dom_event = Int32(10) + f
            end
        end
        if plr_on
            st.plr_dom_flag = f
            p_sgn = st.player_team == Int32(1) ? 1.0f0 : -1.0f0
            if cnt_a > Int32(0) && cnt_b > Int32(0)
                st.plr_dom_state = Int32(3) # CONTESTED
                st.plr_dom_prog = Float32(snap_clamp(Float64((prog * p_sgn + 1.0f0) * 0.5f0), 0.0, 1.0))
            elseif owner != st.player_team
                if owner != Int32(0)
                    st.plr_dom_state = Int32(2) # NEUTRALIZING
                    st.plr_dom_prog = Float32(snap_clamp(1.0 - snap_abs(Float64(prog)), 0.0, 1.0))
                else
                    st.plr_dom_state = Int32(1) # CAPTURING
                    st.plr_dom_prog = Float32(snap_clamp(Float64(prog * p_sgn), 0.0, 1.0))
                end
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
            _trigger_final_killcam!(st, st.last_match_killer, st.last_match_victim, st.last_match_weap)
            break
        end
    end
    return nothing
end

# =============================================================================
# HUMAN-LIKE MW2 BOT AI (ARCHETYPES, HONEST FOV/SOUND LKP, PD-SPRING AIM, COVER, REGEN)
# =============================================================================
function _pick_role_waypoint(st::SnapSimState, cur_wp::Int32, prev_wp::Int32, role::Int32)::Int32
    @inbounds deg = st.wp_deg[cur_wp]
    if deg <= Int32(0)
        return cur_wp
    end
    base = (cur_wp - Int32(1)) * SNAP_WP_MAX_DEG
    best_wp = Int32(0)
    best_sc = -1.0e9
    k = Int32(1)
    while k <= deg
        @inbounds cand = st.wp_adj[base + k]
        if cand >= Int32(1) && cand <= SNAP_NUM_WPS
            u, nr = snap_rand01(st.rng); st.rng = nr
            @inbounds ov = st.wp_overlook[cand]
            @inbounds has_cov = st.wp_cover_mask[cand] != Int32(0) ? 1.0 : 0.0
            sc = u * 1.1
            if cand == prev_wp
                sc -= 1.35
            end
            if role == Int32(2)
                # Marksman seeks high overlook power positions
                sc += ov * 1.4 + has_cov * 0.4
            elseif role == Int32(1)
                # Rusher prefers low-exposure flanking routes
                sc += (1.2 - ov) * 0.9
            else
                # Anchor favors cover-rich mid lanes
                sc += has_cov * 0.85 + ov * 0.35
            end
            if sc > best_sc
                best_sc = sc
                best_wp = cand
            end
        end
        k += Int32(1)
    end
    return best_wp >= Int32(1) ? best_wp : _pick_next_nav_wp(st, cur_wp, prev_wp)
end

function _find_cover_wp(st::SnapSimState, bx::Float64, by::Float64, bz::Float64, tx::Float64, ty::Float64, tz::Float64)::Int32
    best_w = Int32(0)
    best_sc = 1.0e9
    w = Int32(1)
    while w <= SNAP_NUM_WPS
        @inbounds begin
            wx = st.wp_x[w]; wy = st.wp_y[w]; wz = st.wp_z[w]
            fc = st.wp_full_cover_mask[w]
        end
        dx = wx - bx; dy = wy - by; dz = wz - bz
        d = sqrt(dx * dx + dy * dy * 2.2 + dz * dz)
        if d > 1.2 && d < 22.0
            # Check if waypoint breaks LOS from threat at standing/crouch height
            if !_has_los(st, wx, wy + 1.05, wz, tx, ty + 1.35, tz)
                sc = d - (fc != Int32(0) ? 2.5 : 0.0)
                if sc < best_sc
                    best_sc = sc
                    best_w = w
                end
            end
        end
        w += Int32(1)
    end
    return best_w
end

function _tick_bots!(st::SnapSimState, dt::Float64)::Nothing
    can_shoot_player = (st.mode == Int32(1) && st.hp > 0.0 && st.respawn_timer <= 0.0)
    plr_col_h = st.stance == STANCE_PRONE ? PLR_PRONE_H : (st.stance == STANCE_CROUCH ? PLR_CROUCH_H : PLR_STAND_H)
    plr_hspd = sqrt(st.vx * st.vx + st.vz * st.vz)
    plr_audible = can_shoot_player && st.grounded == Int32(1) && st.perk3 != Int32(1) && st.stance != STANCE_PRONE && plr_hspd > 1.35
    plr_hear_r = st.sprinting == Int32(1) ? 9.0 : (st.stance == STANCE_CROUCH ? 1.6 : 4.5)
    strike_active = (st.strike_timer > 0.0 || st.strike_blasts_left > Int32(0))

    b = Int32(1)
    while b <= st.active_bot_count
        @inbounds alive = st.bot_alive[b]
        if alive == Int32(0)
            @inbounds begin
                if st.bot_hit_flash[b] > 0.0
                    st.bot_hit_flash[b] = st.bot_hit_flash[b] > dt ? st.bot_hit_flash[b] - dt : 0.0
                end
                if st.bot_death_t[b] > 0.0
                    st.bot_death_t[b] = st.bot_death_t[b] > dt ? st.bot_death_t[b] - dt : 0.0
                end
                st.bot_respawn[b] -= dt
                if st.bot_respawn[b] <= 0.0
                    st.bot_death_t[b] = 0.0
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
            brole = st.bot_role[b]
            st.bot_hit_flash[b] = st.bot_hit_flash[b] > dt ? st.bot_hit_flash[b] - dt : 0.0
            st.bot_fire_cd[b] = st.bot_fire_cd[b] > dt ? st.bot_fire_cd[b] - dt : 0.0
            st.bot_stun_t[b] = st.bot_stun_t[b] > dt ? st.bot_stun_t[b] - dt : 0.0
            st.bot_alert_t[b] = st.bot_alert_t[b] > dt ? st.bot_alert_t[b] - dt : 0.0
            st.bot_lkp_t[b] = st.bot_lkp_t[b] > dt ? st.bot_lkp_t[b] - dt : 0.0
            st.bot_los_grace[b] = st.bot_los_grace[b] > dt ? st.bot_los_grace[b] - dt : 0.0
            st.bot_cue_delay[b] = st.bot_cue_delay[b] > dt ? st.bot_cue_delay[b] - dt : 0.0
            st.bot_burst_cd[b] = st.bot_burst_cd[b] > dt ? st.bot_burst_cd[b] - dt : 0.0
            st.bot_muzzle_t[b] = st.bot_muzzle_t[b] > dt ? st.bot_muzzle_t[b] - dt : 0.0
            st.bot_flinch_t[b] = st.bot_flinch_t[b] > dt ? st.bot_flinch_t[b] - dt : 0.0
            st.bot_state_t[b] = st.bot_state_t[b] > dt ? st.bot_state_t[b] - dt : 0.0
            st.bot_dmg_t[b] += dt
            st.bot_recoil_p[b] *= exp(-9.5 * dt)

            # Authentic MW2 5.0s health regeneration for surviving bots
            if st.bot_hp[b] < 100.0 && st.bot_dmg_t[b] > 5.0
                st.bot_hp[b] = snap_clamp(st.bot_hp[b] + 35.0 * dt, 0.0, 100.0)
            end

            if st.bot_reload_t[b] > 0.0
                st.bot_reload_t[b] -= dt
                if st.bot_reload_t[b] <= 0.0
                    st.bot_reload_t[b] = 0.0
                    st.bot_ammo[b] = _bot_weapon_mag(bw)
                end
            end

            st.bot_strafe_t[b] -= dt
            if st.bot_strafe_t[b] <= 0.0
                u, nr = snap_rand01(st.rng); u2, nr2 = snap_rand01(nr); st.rng = nr2
                # Anchors occasionally pause strafing briefly to steady aim
                if brole == Int32(0) && u2 < 0.24
                    st.bot_strafe[b] = 0.0
                    st.bot_strafe_t[b] = 0.20 + u * 0.25
                else
                    st.bot_strafe[b] = u > 0.5 ? 1.0 : -1.0
                    st.bot_strafe_t[b] = (brole == Int32(1) ? 0.55 : 0.85) + u * 0.95
                end
            end
            prev_tgt = st.bot_target[b]
            cur_yaw = st.bot_yaw[b]
            stunned = st.bot_stun_t[b] > 0.0
            bstance = st.bot_stance[b]
        end

        eye_off = bstance == STANCE_PRONE ? 0.34 : (bstance == STANCE_CROUCH ? 1.02 : 1.44)

        # Honest height-aware footstep hearing with positional uncertainty (no X-ray pinpointing!)
        if plr_audible && _is_hostile_teams(st.mode_id, bteam, st.player_team)
            hdx = st.px - bx; hdy = snap_abs(st.py - by); hdz = st.pz - bz
            if hdy < 2.2 && (hdx * hdx + hdz * hdz) <= (plr_hear_r * plr_hear_r)
                u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); st.rng = r2
                @inbounds if st.bot_lkp_conf[b] < 0.45 || st.bot_lkp_t[b] < 0.8
                    st.bot_lkp_x[b] = st.px + (u1 - 0.5) * 2.2
                    st.bot_lkp_y[b] = st.py
                    st.bot_lkp_z[b] = st.pz + (u2 - 0.5) * 2.2
                    st.bot_lkp_t[b] = 2.6
                    st.bot_lkp_conf[b] = 0.38
                    st.bot_alert_t[b] = 2.0
                    st.bot_alert_x[b] = st.bot_lkp_x[b]
                    st.bot_alert_z[b] = st.bot_lkp_z[b]
                    if st.bot_cue_delay[b] <= 0.0
                        st.bot_cue_delay[b] = 0.14 + u1 * 0.14
                    end
                end
            end
        end

        # Hostile sprinting bot footstep awareness (7.5m, height-aware, staggered)
        kb_h = Int32(1)
        while kb_h <= st.active_bot_count
            if kb_h != b
                @inbounds if st.bot_alive[kb_h] == Int32(1) && st.bot_sprint[kb_h] == Int32(1) && _is_hostile_teams(st.mode_id, bteam, st.bot_team[kb_h])
                    hdx = st.bot_x[kb_h] - bx; hdy = snap_abs(st.bot_y[kb_h] - by); hdz = st.bot_z[kb_h] - bz
                    if hdy < 2.2 && (hdx * hdx + hdz * hdz) < 56.25
                        if st.bot_lkp_conf[b] < 0.42 || st.bot_lkp_t[b] < 0.8
                            u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); st.rng = r2
                            st.bot_lkp_x[b] = st.bot_x[kb_h] + (u1 - 0.5) * 2.2
                            st.bot_lkp_y[b] = st.bot_y[kb_h]
                            st.bot_lkp_z[b] = st.bot_z[kb_h] + (u2 - 0.5) * 2.2
                            st.bot_lkp_t[b] = 2.4
                            st.bot_lkp_conf[b] = 0.36
                            if st.bot_cue_delay[b] <= 0.0; st.bot_cue_delay[b] = 0.16 + u1 * 0.14; end
                        end
                    end
                end
            end
            kb_h += Int32(1)
        end

        # Honest forward vision cone (130 deg primary fdot > 0.42, peripheral > 0.0 adds +0.16s reaction; NO alerted X-ray!)
        bfwd_x = sin(cur_yaw); bfwd_z = -cos(cur_yaw)
        best_tgt = Int32(-1)
        best_score = 1.0e9
        best_tx = 0.0; best_ty = 0.0; best_tz = 0.0
        best_dist = 999.0
        best_periph = false

        # Candidate 0: Local Player
        if can_shoot_player && _is_hostile_teams(st.mode_id, bteam, st.player_team)
            to_x = st.px - bx
            to_y = (st.py + st.eye_h - 0.16) - (by + eye_off)
            to_z = st.pz - bz
            d = sqrt(to_x * to_x + to_y * to_y + to_z * to_z)
            max_vis = brole == Int32(2) ? 72.0 : (brole == Int32(1) ? 52.0 : 42.0)
            if d > 0.25 && d < max_vis
                hd = sqrt(to_x * to_x + to_z * to_z)
                fdot = hd > 0.01 ? ((bfwd_x * to_x + bfwd_z * to_z) / hd) : 1.0
                in_fov = (fdot > 0.42) || (fdot > 0.0 && d < 16.0) || (prev_tgt == Int32(0) && fdot > -0.15) || (d < 2.0)
                if in_fov
                    invd = 1.0 / d
                    tw = world_raycast(st, bx, by + eye_off, bz, to_x * invd, to_y * invd, to_z * invd, d)
                    if tw >= d - 0.45
                        sc = prev_tgt == Int32(0) ? (d - 2.5) : d
                        if sc < best_score
                            best_score = sc; best_tgt = Int32(0)
                            best_tx = to_x; best_ty = to_y; best_tz = to_z; best_dist = d
                            best_periph = (fdot <= 0.42)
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
                    @inbounds k_ey = st.bot_stance[k] == STANCE_PRONE ? 0.30 : (st.bot_stance[k] == STANCE_CROUCH ? 0.90 : 1.22)
                    to_x = st.bot_x[k] - bx
                    to_y = (st.bot_y[k] + k_ey) - (by + eye_off)
                    to_z = st.bot_z[k] - bz
                    d = sqrt(to_x * to_x + to_y * to_y + to_z * to_z)
                    if d > 0.25 && d < 36.0
                        hd = sqrt(to_x * to_x + to_z * to_z)
                        fdot = hd > 0.01 ? ((bfwd_x * to_x + bfwd_z * to_z) / hd) : 1.0
                        in_fov = (fdot > 0.42) || (fdot > 0.0 && d < 14.0) || (prev_tgt == k && fdot > -0.15) || (d < 2.2)
                        if in_fov
                            invd = 1.0 / d
                            tw = world_raycast(st, bx, by + eye_off, bz, to_x * invd, to_y * invd, to_z * invd, d)
                            if tw >= d - 0.45
                                sc = prev_tgt == k ? (d - 2.5) : d
                                if sc < best_score
                                    best_score = sc; best_tgt = k
                                    best_tx = to_x; best_ty = to_y; best_tz = to_z; best_dist = d
                                    best_periph = (fdot <= 0.42)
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
                @inbounds rf = st.rem_flags[rr]
                r_ey = (rf & Int32(8)) != Int32(0) ? 0.30 : ((rf & Int32(4)) != Int32(0) ? 0.90 : 1.22)
                to_x = st.rem_x[rr] - bx
                to_y = (st.rem_y[rr] + r_ey) - (by + eye_off)
                to_z = st.rem_z[rr] - bz
                d = sqrt(to_x * to_x + to_y * to_y + to_z * to_z)
                if d > 0.25 && d < 36.0
                    hd = sqrt(to_x * to_x + to_z * to_z)
                    fdot = hd > 0.01 ? ((bfwd_x * to_x + bfwd_z * to_z) / hd) : 1.0
                    in_fov = (fdot > 0.42) || (fdot > 0.0 && d < 14.0) || (prev_tgt == Int32(100) + rr && fdot > -0.15) || (d < 2.2)
                    if in_fov
                        invd = 1.0 / d
                        tw = world_raycast(st, bx, by + eye_off, bz, to_x * invd, to_y * invd, to_z * invd, d)
                        if tw >= d - 0.45
                            sc = prev_tgt == Int32(100) + rr ? (d - 2.5) : d
                            if sc < best_score
                                best_score = sc; best_tgt = Int32(100) + rr
                                best_tx = to_x; best_ty = to_y; best_tz = to_z; best_dist = d
                                best_periph = (fdot <= 0.42)
                            end
                        end
                    end
                end
            end
            rr += Int32(1)
        end

        @inbounds st.bot_target[b] = best_tgt

        # Fresh visual acquisition: capture prior LKP BEFORE updating! + human triangular reaction + spawn grace
        if best_tgt >= Int32(0)
            @inbounds begin
                had_prior_lkp = st.bot_lkp_t[b] > 0.2
                was_blind = (prev_tgt != best_tgt && st.bot_los_grace[b] <= 0.0)
                st.bot_los_grace[b] = 0.45
                st.bot_lkp_x[b] = bx + best_tx
                st.bot_lkp_y[b] = by + best_ty
                st.bot_lkp_z[b] = bz + best_tz
                st.bot_lkp_t[b] = 4.5
                st.bot_lkp_conf[b] = 1.0
            end
            if was_blind
                u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); st.rng = r2
                tri = (u1 + u2) * 0.5
                r_base = brole == Int32(1) ? 0.18 : (brole == Int32(2) ? 0.32 : 0.21)
                r_span = brole == Int32(1) ? 0.11 : (brole == Int32(2) ? 0.18 : 0.13)
                react_t = r_base + tri * r_span
                if best_periph; react_t += 0.16; end
                @inbounds if st.bot_sprint[b] == Int32(1); react_t += 0.18; end
                if best_tgt == Int32(0) && st.player_spawn_grace > 0.0
                    react_t += 0.35
                end
                if had_prior_lkp
                    ty_chk = atan(best_tx, -best_tz)
                    if snap_abs(snap_wrap_angle(ty_chk - cur_yaw)) < 0.44
                        react_t = react_t > 0.12 ? react_t - 0.07 : react_t
                    end
                end
                @inbounds st.bot_react[b] = react_t
            end
        end

        # Tactical reload out of combat or while safely in cover (never stroll into next duel with 2 bullets!)
        @inbounds if st.bot_reload_t[b] <= 0.0 && ((best_tgt < Int32(0) && st.bot_lkp_t[b] < 0.8) || st.bot_state[b] == Int32(5))
            mag_cap_b = _bot_weapon_mag(bw)
            low_thresh = bw == WEAP_SNIPER ? Int32(2) : Int32(div(mag_cap_b * 4, 10))
            if st.bot_ammo[b] < low_thresh
                base_rt = bw == WEAP_SNIPER ? 3.2 : (bw == WEAP_SMG ? 2.5 : 2.2)
                st.bot_reload_t[b] = base_rt * 0.82
            end
        end

        # Live hostile frag grenade evasion (< 7.0m danger radius with LOS/clink check!)
        frag_danger = false
        frag_flee_open = false
        if st.frag_active == Int32(1) && st.bot_on_ladder[b] == Int32(0) && _is_hostile_teams(st.mode_id, bteam, st.player_team)
            fdx = st.frag_x - bx; fdz = st.frag_z - bz
            fd2_f = fdx * fdx + fdz * fdz
            if fd2_f < 49.0 && snap_abs(st.frag_y - by) < 2.5
                if fd2_f < 20.25 || _has_los(st, st.frag_x, st.frag_y + 0.25, st.frag_z, bx, by + 0.95, bz)
                    frag_danger = true
                end
            end
        end

        # Determine tactical FSM state: RETREAT_COVER (decoupled from 4.5s LKP cap so 5.0s regen actually completes!)
        @inbounds begin
            reloading = st.bot_reload_t[b] > 0.0
            in_cover_now = (st.bot_state[b] == Int32(5))
            gwp_c = st.bot_goal_wp[b]
            at_cover_node = in_cover_now && gwp_c >= Int32(1) && ((st.wp_x[gwp_c] - bx)^2 + (st.wp_z[gwp_c] - bz)^2) < 2.25
            flanked_in_cover = at_cover_node && best_tgt >= Int32(0) && !reloading && !frag_danger
            need_regen = (st.bot_hp[b] < 42.0 || (in_cover_now && st.bot_hp[b] < 76.0)) && st.bot_dmg_t[b] < 7.5 && brole != Int32(1)
            cqc_duel = (best_tgt >= Int32(0) && best_dist < 6.5 && !reloading)
            want_cover = frag_danger || (!cqc_duel && !flanked_in_cover && (reloading || need_regen) && (st.bot_lkp_t[b] > 0.1 || in_cover_now))
            has_lkp = st.bot_lkp_t[b] > 0.1 && st.bot_cue_delay[b] <= 0.0
        end

        if want_cover && st.bot_on_ladder[b] == Int32(0)
            @inbounds begin
                need_new_frag_wp = false
                if frag_danger
                    if st.bot_state[b] != Int32(5)
                        need_new_frag_wp = true
                    elseif gwp_c >= Int32(1)
                        gfd2 = (st.wp_x[gwp_c] - st.frag_x)^2 + (st.wp_z[gwp_c] - st.frag_z)^2
                        if gfd2 < 46.24 && _has_los(st, st.frag_x, st.frag_y + 0.25, st.frag_z, st.wp_x[gwp_c], st.wp_y[gwp_c] + 0.95, st.wp_z[gwp_c])
                            need_new_frag_wp = true
                        end
                    else
                        need_new_frag_wp = true
                    end
                end
                if st.bot_state[b] != Int32(5) || need_new_frag_wp
                    tx_c = frag_danger ? st.frag_x : st.bot_lkp_x[b]
                    ty_c = frag_danger ? st.frag_y : st.bot_lkp_y[b]
                    tz_c = frag_danger ? st.frag_z : st.bot_lkp_z[b]
                    cw = _find_cover_wp(st, bx, by, bz, tx_c, ty_c, tz_c)
                    if cw >= Int32(1)
                        cur_w = _nearest_wp(st, bx, by, bz)
                        st.bot_goal_wp[b] = cw
                        st.bot_wp[b] = nav_next_hop(st, cur_w, cw)
                        st.bot_state[b] = Int32(5)
                    elseif frag_danger
                        frag_flee_open = true
                        st.bot_goal_wp[b] = Int32(0)
                        st.bot_state[b] = Int32(5)
                    elseif reloading
                        st.bot_state[b] = Int32(5)
                    end
                end
            end
        elseif best_tgt >= Int32(0)
            @inbounds st.bot_state[b] = Int32(3)
        elseif has_lkp && st.bot_on_ladder[b] == Int32(0)
            @inbounds if st.bot_state[b] != Int32(4)
                cur_w = _nearest_wp(st, bx, by, bz)
                gw = _nearest_wp(st, st.bot_lkp_x[b], st.bot_lkp_y[b], st.bot_lkp_z[b])
                st.bot_goal_wp[b] = gw
                st.bot_wp[b] = nav_next_hop(st, cur_w, gw)
                st.bot_state[b] = Int32(4)
            end
        elseif st.bot_state[b] == Int32(3) || st.bot_state[b] == Int32(4) || st.bot_state[b] == Int32(5)
            @inbounds st.bot_state[b] = Int32(0)
        end

        # High-priority airstrike shelter & Domination objective pathing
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
        elseif st.mode_id == MODE_DOM && best_tgt < Int32(0) && !want_cover && st.bot_state[b] != Int32(4) && st.bot_on_ladder[b] == Int32(0)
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
            bstate = st.bot_state[b]
        end

        # Ladder navigation for bots climbing up/down central tower
        need_ladder = (wlad > Int32(0) && snap_abs(wty - by) > 1.2)
        if need_ladder || st.bot_on_ladder[b] == Int32(1)
            lbi = _find_nth_ladder_brush(st, wlad > Int32(0) ? wlad : Int32(1))
            lad_x = lbi > Int32(0) ? (@inbounds st.b_cx[lbi]) : 0.0
            lad_z = lbi > Int32(0) ? (@inbounds st.b_cz[lbi]) : 0.0
            ldx = lad_x - bx; ldz = lad_z - bz
            ld = sqrt(ldx * ldx + ldz * ldz)
            @inbounds begin
                st.bot_stance[b] = STANCE_STAND
                st.bot_sprint[b] = Int32(0)
                st.bot_ads[b] = 0.0
            end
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
                    st.bot_aim_yaw[b] = st.bot_yaw[b]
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
                            nwp = _pick_role_waypoint(st, wp, prev_w, brole)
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

        des_vx = 0.0; des_vz = 0.0
        spd_mult = stunned ? 0.30 : 1.0
        turn_mult = (stunned ? 0.25 : 1.0) * (st.bot_flinch_t[b] > 0.0 ? 0.55 : 1.0)
        want_stance = STANCE_STAND
        want_sprint = Int32(0)
        want_ads = 0.0

        if bstate == Int32(3) && best_tgt >= Int32(0)
            # ENGAGE: PD-spring aim tracking + weapon-authentic stance/strafe + burst fire!
            target_yaw = atan(best_tx, -best_tz)
            hd_t = sqrt(best_tx * best_tx + best_tz * best_tz)
            target_pitch = snap_clamp(atan(best_ty, hd_t > 0.1 ? hd_t : 0.1), -0.95, 0.95)

            # Turn body yaw smoothly toward target
            dyaw_b = snap_wrap_angle(target_yaw - cur_yaw)
            max_turn = (brole == Int32(1) ? 9.2 : (brole == Int32(2) ? 6.8 : 7.8)) * turn_mult * dt
            @inbounds st.bot_yaw[b] = snap_wrap_angle(cur_yaw + snap_clamp(dyaw_b, -max_turn, max_turn))

            # PD-spring weapon aim tracking (lags behind fast strafers, slight realistic overshoot)
            kp = (brole == Int32(1) ? 125.0 : (brole == Int32(2) ? 92.0 : 108.0)) * turn_mult
            kd = (brole == Int32(1) ? 16.5 : (brole == Int32(2) ? 14.5 : 15.5))
            @inbounds begin
                err_y = snap_wrap_angle(target_yaw - st.bot_aim_yaw[b])
                err_p = target_pitch - st.bot_aim_pitch[b]
                st.bot_aim_vyaw[b]   += (kp * err_y - kd * st.bot_aim_vyaw[b]) * dt
                st.bot_aim_vpitch[b] += (kp * err_p - kd * st.bot_aim_vpitch[b]) * dt
                st.bot_aim_yaw[b]    = snap_wrap_angle(st.bot_aim_yaw[b] + st.bot_aim_vyaw[b] * dt)
                st.bot_aim_pitch[b]  = snap_clamp(st.bot_aim_pitch[b] + st.bot_aim_vpitch[b] * dt, -1.0, 1.0)
                aim_err_y = snap_abs(snap_wrap_angle(target_yaw - st.bot_aim_yaw[b]))
                aim_err_p = snap_abs(target_pitch - st.bot_aim_pitch[b])
            end

            # Stance & movement by archetype
            want_ads = (bw == WEAP_SNIPER || best_dist > 7.5 || brole == Int32(0)) ? 1.0 : 0.4
            if brole == Int32(2)
                # Marksman crouches and holds steady while scoping, backs off if rushed
                want_stance = STANCE_CROUCH
                fx = sin(target_yaw); fz = -cos(target_yaw)
                if best_dist < 8.5
                    spd = IW4_G_SPEED * 0.65 * spd_mult
                    des_vx = -fx * spd; des_vz = -fz * spd
                    want_stance = STANCE_STAND
                end
            elseif brole == Int32(1)
                # Rusher: aggressive juke-strafe, dropshot when hurt at close range!
                @inbounds if st.bot_hp[b] < 55.0 && best_dist < 7.5
                    want_stance = STANCE_PRONE
                elseif best_dist < 4.5
                    want_stance = STANCE_CROUCH
                end
                @inbounds sdir = st.bot_strafe[b]
                rx = cos(target_yaw); rz = sin(target_yaw)
                fx = sin(target_yaw); fz = -cos(target_yaw)
                push_f = best_dist > 9.0 ? 0.68 : (best_dist < 3.5 ? -0.35 : 0.15)
                spd = IW4_G_SPEED * (want_stance == STANCE_PRONE ? 0.15 : 0.88) * spd_mult
                des_vx = (rx * sdir * 0.85 + fx * push_f) * spd
                des_vz = (rz * sdir * 0.85 + fz * push_f) * spd
            else
                # Anchor: tactical crouch behind low cover or controlled mid-range strafe
                cur_w = _nearest_wp(st, bx, by, bz)
                @inbounds if st.wp_cover_mask[cur_w] != Int32(0) && best_dist > 8.0
                    want_stance = STANCE_CROUCH
                end
                @inbounds sdir = st.bot_strafe[b]
                rx = cos(target_yaw); rz = sin(target_yaw)
                fx = sin(target_yaw); fz = -cos(target_yaw)
                push_f = best_dist > 18.0 ? 0.45 : (best_dist < 8.0 ? -0.45 : 0.0)
                spd = IW4_G_SPEED * (want_stance == STANCE_CROUCH ? 0.55 : 0.72) * spd_mult
                des_vx = (rx * sdir * 0.78 + fx * push_f) * spd
                des_vz = (rz * sdir * 0.78 + fz * push_f) * spd
            end

            # Smooth ADS blend (marksman scope-in windup gives ~580ms readable sniper glint counterplay!)
            ads_spd = bw == WEAP_SNIPER ? 1.9 : 5.2
            @inbounds st.bot_ads[b] = snap_clamp(st.bot_ads[b] + (want_ads - st.bot_ads[b]) * min(1.0, ads_spd * dt), 0.0, 1.0)
            @inbounds st.bot_react[b] = st.bot_react[b] > dt ? st.bot_react[b] - dt : 0.0

            # STRICT FIRING-ANGLE GATE + BURST CADENCE (never shoots out of back!)
            gate_ang = bw == WEAP_SNIPER ? 0.055 : 0.17
            ads_ready = (bw != WEAP_SNIPER) || (@inbounds st.bot_ads[b] >= 0.86)
            @inbounds can_fire_now = (
                st.bot_react[b] <= 0.0 &&
                st.bot_fire_cd[b] <= 0.0 &&
                st.bot_burst_cd[b] <= 0.0 &&
                st.bot_reload_t[b] <= 0.0 &&
                aim_err_y < gate_ang &&
                aim_err_p < gate_ang &&
                ads_ready
            )

            if can_fire_now
                # Start a fresh human burst if burst counter depleted
                @inbounds if st.bot_burst_left[b] <= Int32(0)
                    ub, rb = snap_rand01(st.rng); st.rng = rb
                    st.bot_burst_left[b] = bw == WEAP_SNIPER ? Int32(1) : (bw == WEAP_SMG ? (Int32(5) + Int32(floor(ub * 4.0))) : (Int32(3) + Int32(floor(ub * 3.0))))
                end

                # Authentic MW2 burst cyclic ROF + pause between bursts to recenter recoil
                fire_cd_w = bw == WEAP_SNIPER ? 1.25 : (bw == WEAP_SMG ? 0.095 : 0.105)
                if stunned; fire_cd_w *= 1.8; end
                @inbounds begin
                    st.bot_fire_cd[b] = fire_cd_w
                    st.bot_fire_ping[b] = 1.8
                    st.bot_muzzle_t[b] = 0.055
                    st.ev_bot_shot = b
                    st.bot_ammo[b] -= Int32(1)
                    st.bot_burst_left[b] -= Int32(1)
                    if st.bot_burst_left[b] <= Int32(0) && bw != WEAP_SNIPER
                        up, rp = snap_rand01(st.rng); st.rng = rp
                        st.bot_burst_cd[b] = (bw == WEAP_SMG ? 0.22 : 0.26) + up * 0.16
                    end
                    if st.bot_ammo[b] <= Int32(0)
                        st.bot_reload_t[b] = bw == WEAP_SNIPER ? 3.2 : (bw == WEAP_SMG ? 2.5 : 2.2)
                    end
                end

                # Alert other hostile bots to this bot's gunshot (live reactive FFA/TDM lobby!)
                _alert_bots_from_gunshot!(st, bx, by, bz, bteam, bw == WEAP_SNIPER ? 28.0 : 20.0, b)

                # Fire strictly along bot's actual (bot_aim_yaw, bot_aim_pitch + bot_recoil_p) + weapon spread!
                u1, r1 = snap_rand01(st.rng); u2, r2 = snap_rand01(r1); st.rng = r2
                inacc = (bw == WEAP_SNIPER ? 0.024 : (bw == WEAP_SMG ? 0.054 : 0.042)) * (stunned ? 2.6 : 1.0)
                if want_stance == STANCE_CROUCH; inacc *= 0.84; end
                if best_tgt == Int32(0)
                    inacc += snap_clamp(plr_hspd * 0.0032, 0.0, 0.022)
                    if st.player_spawn_grace > 0.0; inacc *= 1.5; end
                end
                @inbounds begin
                    fyaw = st.bot_aim_yaw[b] + (u1 - 0.5) * inacc
                    fpit = snap_clamp(st.bot_aim_pitch[b] + st.bot_recoil_p[b] + (u2 - 0.5) * inacc * 0.72, -1.2, 1.2)
                    st.bot_recoil_p[b] = snap_clamp(st.bot_recoil_p[b] + (bw == WEAP_SNIPER ? 0.06 : 0.011), 0.0, 0.12)
                end
                cpf = cos(fpit)
                bdx = sin(fyaw) * cpf; bdy = sin(fpit); bdz = -cos(fyaw) * cpf

                ox = bx + sin(fyaw) * 0.48 + cos(fyaw) * 0.18
                oy = by + (eye_off - 0.18)
                oz = bz - cos(fyaw) * 0.48 + sin(fyaw) * 0.18
                wall_t = world_raycast(st, ox, oy, oz, bdx, bdy, bdz, 110.0)
                _shatter_glass_along_ray!(st, ox, oy, oz, bdx, bdy, bdz, wall_t)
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
                            @inbounds vh = st.bot_stance[v] == STANCE_PRONE ? 0.36 : (st.bot_stance[v] == STANCE_CROUCH ? 0.64 : 0.88)
                            tb = ray_aabb_t(ox, oy, oz, bdx, bdy, bdz, st.bot_x[v], st.bot_y[v] + vh, st.bot_z[v], 0.38, vh, 0.38, hit_t)
                            if tb >= 0.0 && tb < hit_t
                                hit_t = tb; hit_ent = v
                            end
                        end
                    end
                    v += Int32(1)
                end

                # Also check hostile remote players with stance-scaled hitboxes
                rm = Int32(1)
                while rm <= MAX_REMOTES
                    @inbounds if st.rem_active[rm] == Int32(1) && st.rem_hp[rm] > 0.0 && (st.rem_flags[rm] & Int32(16)) == Int32(0) && _is_hostile_teams(st.mode_id, bteam, st.rem_team[rm])
                        rf_h = st.rem_flags[rm]
                        rh = (rf_h & Int32(8)) != Int32(0) ? 0.36 : ((rf_h & Int32(4)) != Int32(0) ? 0.64 : 0.88)
                        tr_m = ray_aabb_t(ox, oy, oz, bdx, bdy, bdz, st.rem_x[rm], st.rem_y[rm] + rh, st.rem_z[rm], 0.38, rh, 0.38, hit_t)
                        if tr_m >= 0.0 && tr_m < hit_t
                            hit_t = tr_m; hit_ent = Int32(100) + rm
                        end
                    end
                    rm += Int32(1)
                end

                _push_tracer!(st, ox, oy, oz, ox + bdx * hit_t, oy + bdy * hit_t, oz + bdz * hit_t, 0.10, Int32(2))

                hit_y_w = oy + bdy * hit_t
                falloff = bw == WEAP_SNIPER ? 1.0 : snap_clamp(1.0 - max(0.0, hit_t - 12.0) / 36.0, 0.68, 1.0)
                if hit_ent == Int32(0)
                    pdmg = (bw == WEAP_SNIPER ? 52.0 : (bw == WEAP_SMG ? 16.0 : 15.0)) * falloff
                    is_p_head = (hit_y_w > st.py + st.eye_h - 0.14)
                    if is_p_head; pdmg *= 1.30; end
                    _damage_player!(st, pdmg, bx, bz, b, bw, true, is_p_head)
                elseif hit_ent >= Int32(1) && hit_ent <= SNAP_NUM_BOTS
                    bdmg = (bw == WEAP_SNIPER ? 75.0 : (bw == WEAP_SMG ? 25.0 : 23.0)) * falloff
                    @inbounds begin
                        st.bot_hp[hit_ent] -= bdmg
                        st.bot_hit_flash[hit_ent] = 0.16
                        rem_hp = st.bot_hp[hit_ent]
                    end
                    if rem_hp <= 0.0
                        @inbounds begin
                            st.bot_alive[hit_ent] = Int32(0)
                            st.bot_death_t[hit_ent] = 1.65
                            st.bot_death_yaw[hit_ent] = st.bot_yaw[hit_ent]
                            st.bot_respawn[hit_ent] = 2.6
                            st.bot_deaths[hit_ent] += Int32(1)
                            if length(st.bot_streak) >= hit_ent; st.bot_streak[hit_ent] = Int32(0); end
                            st.bot_on_ladder[hit_ent] = Int32(0)
                            st.bot_stun_t[hit_ent] = 0.0
                            st.bot_kills[b] += Int32(1)
                            if length(st.bot_streak) >= b; st.bot_streak[b] += Int32(1); end
                            if length(st.bot_score) >= b; st.bot_score[b] += Int32(50); end
                            bkills = st.bot_kills[b]
                        end
                        st.last_match_killer = b
                        st.last_match_victim = hit_ent
                        st.last_match_weap = bw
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
            # Non-engaged states: RETREAT_COVER (5), HUNT_LKP (4), HOLD_ANGLE (2), PATROL/SPRINT_ROTATE (0/1)
            did_nonengage_ads = false
            dx = wtx - bx; dz = wtz - bz
            dist = sqrt(dx * dx + dz * dz)

            if frag_flee_open
                # Open-area frag escape when no cover node breaks LOS: sprint directly away from grenade!
                ax_f = bx - st.frag_x; az_f = bz - st.frag_z
                ad_f = sqrt(ax_f * ax_f + az_f * az_f)
                if ad_f < 0.05; ax_f = 1.0; az_f = 0.0; ad_f = 1.0; end
                spd_f = IW4_G_SPEED * 1.32 * spd_mult
                des_vx = (ax_f / ad_f) * spd_f
                des_vz = (az_f / ad_f) * spd_f
                want_sprint = Int32(1)
                wy_f = atan(ax_f, -az_f)
                @inbounds begin
                    st.bot_yaw[b] = snap_wrap_angle(cur_yaw + snap_clamp(snap_wrap_angle(wy_f - cur_yaw), -8.5 * dt, 8.5 * dt))
                    st.bot_aim_yaw[b] = st.bot_yaw[b]
                end
            elseif bstate == Int32(2) && st.bot_state_t[b] > 0.0
                # HOLD_ANGLE: crouch behind cover & scan angle slowly (preserves sniper scope glint!)
                want_stance = STANCE_CROUCH
                want_ads = brole == Int32(2) ? 0.85 : 0.45
                @inbounds st.bot_ads[b] = snap_clamp(st.bot_ads[b] + (want_ads - st.bot_ads[b]) * min(1.0, 4.0 * dt), 0.0, 1.0)
                did_nonengage_ads = true
                @inbounds base_scan = st.bot_lkp_t[b] > 0.1 ? atan(st.bot_lkp_x[b] - bx, -(st.bot_lkp_z[b] - bz)) : st.wp_open_yaw[wp]
                scan_yaw = base_scan + sin(st.sim_time * 1.1 + Float64(b) * 1.7) * 0.48
                dy_h = snap_wrap_angle(scan_yaw - cur_yaw)
                @inbounds begin
                    st.bot_yaw[b] = snap_wrap_angle(cur_yaw + snap_clamp(dy_h, -4.0 * dt, 4.0 * dt))
                    st.bot_aim_yaw[b] = st.bot_yaw[b]
                    st.bot_aim_pitch[b] *= exp(-6.0 * dt)
                end
            elseif dist < 1.35 && snap_abs(wty - by) < 1.0
                if bstate == Int32(5)
                    # Reached cover! Crouch down safely while reloading / regenerating
                    want_stance = STANCE_CROUCH
                    @inbounds if st.bot_lkp_t[b] > 0.1
                        wy_c = atan(st.bot_lkp_x[b] - bx, -(st.bot_lkp_z[b] - bz))
                        st.bot_yaw[b] = snap_wrap_angle(cur_yaw + snap_clamp(snap_wrap_angle(wy_c - cur_yaw), -6.5 * dt, 6.5 * dt))
                        st.bot_aim_yaw[b] = st.bot_yaw[b]
                    end
                else
                    @inbounds begin
                        prev_w = st.bot_prev_wp[b]
                        gwp = st.bot_goal_wp[b]
                        st.bot_prev_wp[b] = wp
                        st.bot_stuck_t[b] = 0.0
                    end
                    # Anchors & Marksmen occasionally hold cover/overlook angles for 1.8-3.6s!
                    u_h, r_h = snap_rand01(st.rng); st.rng = r_h
                    @inbounds good_hold = (brole == Int32(2) && st.wp_overlook[wp] > 0.75) || (brole == Int32(0) && st.wp_cover_mask[wp] != Int32(0))
                    if bstate != Int32(4) && good_hold && u_h < (brole == Int32(2) ? 0.55 : 0.35)
                        @inbounds begin
                            st.bot_state[b] = Int32(2)
                            st.bot_state_t[b] = 1.8 + u_h * 2.0
                        end
                    elseif gwp >= Int32(1) && gwp != wp
                        nwp = nav_next_hop(st, wp, gwp)
                        @inbounds st.bot_wp[b] = nwp
                    elseif bstate == Int32(4)
                        # Reached LKP! Clear stale LKP and sweep corner cleanly (fixes 60 Hz HUNT_LKP oscillation!)
                        @inbounds begin
                            st.bot_lkp_t[b] = 0.0
                            st.bot_lkp_conf[b] = 0.0
                            st.bot_state[b] = Int32(2)
                            st.bot_state_t[b] = 1.25
                        end
                    else
                        nwp = _pick_role_waypoint(st, wp, prev_w, brole)
                        @inbounds begin
                            st.bot_wp[b] = nwp
                            st.bot_goal_wp[b] = nwp
                            st.bot_state[b] = (brole == Int32(1) && u_h > 0.35) ? Int32(1) : Int32(0)
                        end
                    end
                end
            elseif dist < 1.35
                # Wrong elevation below/above an elevated non-ladder waypoint: re-route immediately (prevents permanent deadlock!)
                @inbounds begin
                    st.bot_stuck_t[b] = 0.0
                    cur_w_el = _nearest_wp(st, bx, by, bz)
                    goal_el = _pick_role_waypoint(st, cur_w_el, wp, brole)
                    st.bot_goal_wp[b] = goal_el
                    st.bot_wp[b] = nav_next_hop(st, cur_w_el, goal_el)
                end
            elseif dist > 0.01
                invd = 1.0 / dist
                # Tactical sprinting across open rotations (rushers & retreating bots)
                is_sprint = !stunned && (bstate == Int32(1) || bstate == Int32(5) || (brole == Int32(1) && bstate == Int32(0) && dist > 4.0))
                want_sprint = is_sprint ? Int32(1) : Int32(0)
                spd = IW4_G_SPEED * (is_sprint ? 1.32 : 0.90) * spd_mult
                des_vx = dx * invd * spd
                des_vz = dz * invd * spd
                # Pie corners with pre-ADS when approaching LKP, otherwise look along corridor path
                @inbounds if has_lkp && bstate == Int32(4)
                    lkp_d2 = (st.bot_lkp_x[b] - bx)^2 + (st.bot_lkp_z[b] - bz)^2
                    if lkp_d2 < 100.0 || wp == st.bot_goal_wp[b]
                        want_y = atan(st.bot_lkp_x[b] - bx, -(st.bot_lkp_z[b] - bz))
                        st.bot_ads[b] = snap_clamp(st.bot_ads[b] + (0.65 - st.bot_ads[b]) * min(1.0, 4.5 * dt), 0.0, 1.0)
                        did_nonengage_ads = true
                    else
                        want_y = atan(dx, -dz)
                    end
                else
                    want_y = atan(dx, -dz)
                end
                @inbounds begin
                    st.bot_yaw[b] = snap_wrap_angle(cur_yaw + snap_clamp(snap_wrap_angle(want_y - cur_yaw), -7.5 * turn_mult * dt, 7.5 * turn_mult * dt))
                    st.bot_aim_yaw[b] = st.bot_yaw[b]
                    st.bot_aim_pitch[b] *= exp(-6.0 * dt)
                    st.bot_aim_vyaw[b] *= exp(-8.0 * dt)
                    st.bot_aim_vpitch[b] *= exp(-8.0 * dt)
                end
            end
            if !did_nonengage_ads
                @inbounds st.bot_ads[b] = snap_clamp(st.bot_ads[b] - 4.0 * dt, 0.0, 1.0)
            end
        end

        @inbounds begin
            st.bot_stance[b] = want_stance
            st.bot_sprint[b] = want_sprint
            # Smooth horizontal velocity acceleration (prevents instant robotic strafe snapping!)
            acc_a = min(1.0, 15.0 * dt)
            st.bot_vx[b] += (des_vx - st.bot_vx[b]) * acc_a
            st.bot_vz[b] += (des_vz - st.bot_vz[b]) * acc_a
            move_dx = st.bot_vx[b] * dt
            move_dz = st.bot_vz[b] * dt
        end

        # Soft bot-to-bot cylinder separation
        sep_x = 0.0; sep_z = 0.0
        s = Int32(1)
        while s <= st.active_bot_count
            if s != b
                @inbounds if st.bot_alive[s] == Int32(1) && snap_abs(st.bot_y[s] - by) < 1.6
                    sdx = bx - st.bot_x[s]; sdz = bz - st.bot_z[s]
                    sd2 = sdx * sdx + sdz * sdz
                    if sd2 < 0.7225
                        if sd2 > 1.0e-6
                            sd = sqrt(sd2)
                            push = (0.85 - sd) * 3.5 * dt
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

        # High-ground ledge-fall guard: fixed 0.48m lookahead, prevents railing freeze double-flip!
        ledge_blocked = false
        mv_d2 = move_dx * move_dx + move_dz * move_dz
        if best_tgt >= Int32(0) && by > 0.8 && mv_d2 > 1.0e-7
            mv_inv = 0.48 / sqrt(mv_d2)
            fl_probe = _floor_height_under(st, bx + move_dx * mv_inv, by, bz + move_dz * mv_inv, PLR_RADIUS, IW4_STEP_SIZE)
            if fl_probe < by - 1.0
                @inbounds begin
                    st.bot_strafe[b] = -st.bot_strafe[b]
                    st.bot_strafe_t[b] = 0.85
                    st.bot_vx[b] *= -0.4
                    st.bot_vz[b] *= -0.4
                end
                move_dx = 0.0; move_dz = 0.0
                ledge_blocked = true
            end
        end
        bot_col_h = want_stance == STANCE_PRONE ? PLR_PRONE_H : (want_stance == STANCE_CROUCH ? PLR_CROUCH_H : PLR_STAND_H)
        nx, ny, nz = _move_horizontal_step(st, bx, by, bz, move_dx, move_dz, PLR_RADIUS, bot_col_h)
        moved2 = (nx - bx) * (nx - bx) + (nz - bz) * (nz - bz)
        des_spd2 = (des_vx * des_vx + des_vz * des_vz) * dt * dt

        # Real unstuck detector: flips combat strafe immediately on crate collision (no double-flip on ledge guard!)
        if !ledge_blocked && !stunned && des_spd2 > 1.0e-4 && moved2 < des_spd2 * 0.08
            if best_tgt >= Int32(0)
                @inbounds begin
                    st.bot_strafe[b] = -st.bot_strafe[b]
                    st.bot_strafe_t[b] = 0.75
                    st.bot_vx[b] *= -0.35
                    st.bot_vz[b] *= -0.35
                end
            else
                @inbounds st.bot_stuck_t[b] += dt
                @inbounds if st.bot_stuck_t[b] > 0.40
                    st.bot_stuck_t[b] = 0.0
                    cur_w_u = _nearest_wp(st, bx, by, bz)
                    goal_u = _pick_role_waypoint(st, cur_w_u, wp, brole)
                    st.bot_goal_wp[b] = goal_u
                    st.bot_wp[b] = nav_next_hop(st, cur_w_u, goal_u)
                    st.bot_state[b] = Int32(0)
                end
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
            # Weight leg animation by movement alignment so sideways strafing uses compact tactical steps
            mv = sqrt(moved2)
            by_now = st.bot_yaw[b]
            fwd_dot = mv > 1.0e-5 ? snap_abs(((nx - bx) * sin(by_now) + (nz - bz) * (-cos(by_now))) / mv) : 0.0
            st.bot_anim[b] += mv * (1.55 + 1.55 * fwd_dot)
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
    st.ev_land_vy = 0.0; st.ev_reload_sfx = Int32(0); st.ev_breath = Int32(0); st.ev_swap = Int32(0)
    if st.player_spawn_grace > 0.0
        st.player_spawn_grace = st.player_spawn_grace > dt ? st.player_spawn_grace - dt : 0.0
    end
    if st.fire_buf_t > 0.0
        st.fire_buf_t = st.fire_buf_t > dt ? st.fire_buf_t - dt : 0.0
    end
    st.ev_hurt = Int32(0); st.ev_streak = Int32(0); st.ev_kill_bot = Int32(-1)
    st.ev_player_died = Int32(0); st.ev_footstep = Int32(0); st.ev_medal = Int32(0)
    st.ev_strike_launch = Int32(0); st.ev_strike_impact = Int32(0)
    st.ev_bot_shot = Int32(0); st.bot_kill_killer = Int32(-1); st.bot_kill_victim = Int32(-1)
    st.ev_melee = Int32(0); st.ev_frag_boom = Int32(0); st.ev_stun_boom = Int32(0)
    st.ev_wallbang = Int32(0); st.ev_glass_break = Int32(0); st.ev_harrier_shot = Int32(0); st.ev_kill = Int32(0)
    st.ev_score_delta = Int32(0); st.ev_accolade_mask = Int32(0); st.ev_dom_event = Int32(0)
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
    if st.mp_ev_score_delta != Int32(0); st.ev_score_delta += st.mp_ev_score_delta; st.mp_ev_score_delta = Int32(0); end
    if st.mp_ev_accolade_mask != Int32(0); st.ev_accolade_mask |= st.mp_ev_accolade_mask; st.mp_ev_accolade_mask = Int32(0); end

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
    if st.throw_timer > 0.0f0
        st.throw_timer = st.throw_timer > dt32 ? st.throw_timer - dt32 : 0.0f0
        if st.throw_timer <= 0.0f0
            st.throw_kind = Int32(0)
        end
    end

    # IW4 unconditionally stable semi-implicit 2nd-order recoil & flinch springs
    # Exact IW4 perk_fastSnipeScale = 2.0 doubles sniper viewkick recovery with Sleight of Hand Pro!
    sniper_wn = st.perk1 == Int32(0) ? (11.0 * IW4_FAST_SNIPE_SCALE) : 11.0
    wn_r = st.weapon == WEAP_SNIPER ? sniper_wn : (st.weapon == WEAP_SMG ? 24.0 : (st.weapon == WEAP_DEAGLE ? 13.5 : 22.0))
    wn_r2 = wn_r * wn_r
    c_r = 2.0 * 0.84 * wn_r
    den_r = 1.0 + c_r * dt + wn_r2 * dt * dt
    st.recoil_vp = (st.recoil_vp - wn_r2 * st.recoil_pitch * dt) / den_r
    st.recoil_pitch = snap_clamp(st.recoil_pitch + st.recoil_vp * dt, -0.35, 0.35)
    st.recoil_vy = (st.recoil_vy - wn_r2 * st.recoil_yaw * dt) / den_r
    st.recoil_yaw = snap_clamp(st.recoil_yaw + st.recoil_vy * dt, -0.25, 0.25)
    wn_rr = wn_r * 1.15; wn_rr2 = wn_rr * wn_rr; c_rr = 2.0 * 0.80 * wn_rr
    den_rr = 1.0 + c_rr * dt + wn_rr2 * dt * dt
    st.recoil_vr = (st.recoil_vr - wn_rr2 * st.recoil_roll * dt) / den_rr
    st.recoil_roll = snap_clamp(st.recoil_roll + st.recoil_vr * dt, -0.14, 0.14)
    st.recoil_kick = st.recoil_kick * exp(-18.0 * dt)
    st.fall_punch  = st.fall_punch  * exp(-10.5 * dt)

    wn_f2 = 676.0; c_f = 2.0 * 0.78 * 26.0
    den_f = 1.0 + c_f * dt + wn_f2 * dt * dt
    st.flinch_vp = (st.flinch_vp - wn_f2 * st.flinch_pitch * dt) / den_f
    st.flinch_pitch = snap_clamp(st.flinch_pitch + st.flinch_vp * dt, -0.18, 0.18)
    st.flinch_vy = (st.flinch_vy - wn_f2 * st.flinch_yaw * dt) / den_f
    st.flinch_yaw = snap_clamp(st.flinch_yaw + st.flinch_vy * dt, -0.14, 0.14)
    st.flinch_vr = (st.flinch_vr - wn_f2 * st.flinch_roll * dt) / den_f
    st.flinch_roll = snap_clamp(st.flinch_roll + st.flinch_vr * dt, -0.14, 0.14)

    # Delayed 4-beat Intervention post-shot bolt-cycle foley synced 1:1 with SnapScene (0.18, 0.34, 0.52, 0.72s)
    if st.mode == Int32(1) && st.respawn_timer <= 0.0 && st.weapon == WEAP_SNIPER && st.sniper_bolt_elapsed < 1.2 && st.reload_timer <= 0.0 && st.on_ladder == Int32(0) && st.mantle_t <= 0.0
        st.sniper_bolt_elapsed += dt
        be = st.sniper_bolt_elapsed
        if st.sniper_bolt_stage == Int32(0) && be >= 0.18
            st.sniper_bolt_stage = Int32(1); st.ev_reload_sfx = Int32(11)
        elseif st.sniper_bolt_stage == Int32(1) && be >= 0.34
            st.sniper_bolt_stage = Int32(2); st.ev_reload_sfx = Int32(12)
        elseif st.sniper_bolt_stage == Int32(2) && be >= 0.52
            st.sniper_bolt_stage = Int32(3); st.ev_reload_sfx = Int32(13)
        elseif st.sniper_bolt_stage == Int32(3) && be >= 0.72
            st.sniper_bolt_stage = Int32(4); st.ev_reload_sfx = Int32(14)
        end
    end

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
        orbit_s = st.map_id == MAP_CONCOURSE ? 0.96 : (st.map_id == MAP_BONEYARD ? 0.92 : 0.86)
        st.px = sin(ang) * (st.arena_hx * orbit_s)
        st.py = st.map_id == MAP_CONCOURSE ? 24.5 : (st.map_id == MAP_BONEYARD ? 15.5 : 11.5)
        st.pz = cos(ang) * (st.arena_hz * orbit_s)
        st.eye_h = 0.0
        st.yaw = atan(0.0 - st.px, -(0.0 - st.pz))
        st.pitch = st.map_id == MAP_CONCOURSE ? -0.36 : -0.30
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
        st.death_elapsed += dt
        st.ads = 0.0
        # Authentic MW2 skip-to-respawn after 0.65s death drop on edge of Space/Fire
        skip_edge = (btn_jump != Int32(0) && st.prev_jump == Int32(0)) || (btn_fire != Int32(0) && st.prev_fire == Int32(0))
        st.prev_jump = btn_jump
        st.prev_fire = btn_fire
        if st.death_elapsed >= 0.65 && skip_edge
            st.respawn_timer = 0.0
        end
        if st.respawn_timer <= 0.0
            _respawn_player!(st)
        end
        if st.mode == Int32(1) && st.kc_active == Int32(0)
            _record_killcam_frame!(st)
        end
        return nothing
    end

    # Look update (clamped to exact IW4 player_view_pitch_up/down = 85 deg, smooth pull into prone pitch bounds)
    st.yaw = snap_wrap_angle(st.yaw + look_dyaw)
    p_min = st.stance == STANCE_PRONE ? -0.65 : -IW4_PITCH_MAX
    p_max = st.stance == STANCE_PRONE ? 0.85 : IW4_PITCH_MAX
    if st.pitch < p_min
        p_t = st.pitch + (look_dpitch > 0.0 ? look_dpitch : 0.0)
        st.pitch = p_t < p_min ? (p_t + (p_min - p_t) * (1.0 - exp(-18.0 * dt))) : snap_clamp(p_t, p_min, p_max)
    elseif st.pitch > p_max
        p_t = st.pitch + (look_dpitch < 0.0 ? look_dpitch : 0.0)
        st.pitch = p_t > p_max ? (p_t + (p_max - p_t) * (1.0 - exp(-18.0 * dt))) : snap_clamp(p_t, p_min, p_max)
    else
        st.pitch = snap_clamp(st.pitch + look_dpitch, p_min, p_max)
    end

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

    # Stance & Overhead Clearance resolution (preserve prone over low curbs; queue dropshot if airborne!)
    want_stance = btn_stance
    if st.grounded == Int32(0) && want_stance == STANCE_PRONE && st.stance != STANCE_PRONE
        st.prone_queued = Int32(1)
        want_stance = STANCE_CROUCH
    elseif st.grounded == Int32(1) && st.prone_queued == Int32(1) && btn_stance == STANCE_PRONE
        st.prone_queued = Int32(0)
        want_stance = STANCE_PRONE
    elseif btn_stance != STANCE_PRONE
        st.prone_queued = Int32(0)
    end
    if want_stance == STANCE_STAND && _has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
        want_stance = _has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_CROUCH_H) ? STANCE_PRONE : STANCE_CROUCH
    elseif want_stance == STANCE_CROUCH && _has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_CROUCH_H)
        want_stance = STANCE_PRONE
    end
    prev_stance_tick = st.stance
    st.stance = want_stance

    can_start_sprint = (st.perk1 == Int32(1)) || (st.sprinting == Int32(1) ? st.sprint_rem > 0.0 : st.sprint_rem >= IW4_SPRINT_MIN_TIME)
    can_stand_here = !_has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
    sprint_pressed = (btn_sprint == Int32(1) && st.prev_sprint == Int32(0))
    st.prev_sprint = btn_sprint
    # Authentic MW2 edge-triggered sprint-tap reload-cancel (requires real sprint eligibility; holding Shift while pressing R never cancels!)
    if sprint_pressed && btn_reload == Int32(0) && btn_ads == Int32(0) && btn_stance == STANCE_STAND && can_start_sprint && can_stand_here && st.melee_timer <= 0.0f0 && move_f > 0.35 && st.reload_timer > 0.0 && st.reload_timer < (st.reload_dur - 0.12) && st.mantle_t <= 0.0 && st.grounded == Int32(1)
        st.reload_timer = 0.0
        st.reload_stage = Int32(0)
        st.reload_empty = Int32(0)
        st.reload_added = Int32(0)
    end

    want_ads = (btn_ads == Int32(1) && st.reload_timer <= 0.0 && st.switch_timer <= 0.0 && st.weap_swap_timer <= 0.0f0 && st.mantle_t <= 0.0 && st.on_ladder == Int32(0))
    # Require grounded, stand stance, not reloading/meleeing, and sprint_out == 0 to enter sprint
    want_sprint = (btn_sprint == Int32(1) && move_f > 0.35 && btn_stance == STANCE_STAND && !want_ads && btn_fire == Int32(0) && st.reload_timer <= 0.0 && btn_reload == Int32(0) && st.melee_timer <= 0.0f0 && st.sprint_out <= 0.0 && can_start_sprint && can_stand_here && st.mantle_t <= 0.0 && st.grounded == Int32(1))
    if want_sprint
        st.stance = STANCE_STAND
        st.sprinting = Int32(1)
        st.player_spawn_grace = 0.0
        if st.perk1 != Int32(1)
            st.sprint_rem = st.sprint_rem > dt ? st.sprint_rem - dt : 0.0
        end
    else
        if st.sprinting == Int32(1)
            s_out = weap_sprint_out_time(st.weapon, st.perk2)
            st.sprint_out = st.grounded == Int32(1) ? s_out : (s_out * 0.5)
        end
        st.sprinting = Int32(0)
        st.sprint_rem = snap_clamp(st.sprint_rem + dt * 0.95, 0.0, IW4_SPRINT_TIME)
    end

    # Exact IW4 asymmetric ADS In (adsTransInTime / perk_quickDrawSpeedScale) vs ADS Out (adsTransOutTime, e.g. 0.60s Intervention!)
    prev_ads = st.ads
    ads_in_rate  = 1.0 / weap_ads_time(st.weapon, st.perk1)
    ads_out_rate = (st.switch_timer > 0.0 || st.weap_swap_timer > 0.0f0) ? (ads_in_rate * 3.2) : (1.0 / weap_ads_out_time(st.weapon))
    if want_ads
        if prev_ads < 0.05; st.ads_just_time = st.sim_time; end
        st.ads = snap_clamp(st.ads + ads_in_rate * dt, 0.0, 1.0)
    else
        st.ads = snap_clamp(st.ads - ads_out_rate * dt, 0.0, 1.0)
    end

    # Authoritative IW4 Sniper Figure-8 Idle Sway & Hold Breath
    if st.breath_cooldown > 0.0
        st.breath_cooldown = st.breath_cooldown > dt ? st.breath_cooldown - dt : 0.0
    end
    holding_breath = (st.weapon == WEAP_SNIPER && st.ads > 0.5 && btn_sprint != Int32(0) && st.breath_cooldown <= 0.0 && st.breath_timer > 0.0)
    if holding_breath
        if st.prev_breath == Int32(0); st.ev_breath = Int32(1); end
        st.breath_timer -= dt
        if st.breath_timer <= 0.0
            st.breath_timer = 0.0
            st.breath_cooldown = 1.0
            st.ev_breath = Int32(2)
        end
    else
        bmax = weap_breath_max(st.perk3)
        regen_rate = st.breath_cooldown > 0.0 ? 0.65 : 1.15
        st.breath_timer = snap_clamp(st.breath_timer + regen_rate * dt, 0.0, bmax)
    end
    st.prev_breath = holding_breath ? Int32(1) : Int32(0)

    if st.weapon == WEAP_SNIPER && st.ads > 0.1
        t_s = st.sim_time
        stance_sw = st.stance == STANCE_PRONE ? 0.35 : (st.stance == STANCE_CROUCH ? 0.65 : 1.0)
        gasp_mult = st.breath_cooldown > 0.0 ? (1.0 + 3.5 * snap_clamp(st.breath_cooldown / 1.0, 0.0, 1.0)) : 1.0
        breath_mult = holding_breath ? 0.0 : (gasp_mult * stance_sw)
        ads_fac = snap_clamp((st.ads - 0.1) / 0.9, 0.0, 1.0)
        tgt_sy = (sin(t_s * 1.45) + 0.25 * sin(t_s * 0.73)) * 0.0082 * ads_fac * breath_mult
        tgt_sp = (sin(t_s * 2.90) + 0.20 * cos(t_s * 1.15)) * 0.0054 * ads_fac * breath_mult
        sway_a = 1.0 - exp(-12.0 * dt)
        st.sway_yaw   = snap_lerp(st.sway_yaw, tgt_sy, sway_a)
        st.sway_pitch = snap_lerp(st.sway_pitch, tgt_sp, sway_a)
    else
        sway_dec = exp(-14.0 * dt)
        st.sway_yaw   *= sway_dec
        st.sway_pitch *= sway_dec
    end

    # Smooth exponential ease-out IW4 stance eye height (crisp dropshot settle, weighty stand-up!)
    target_eye = st.stance == STANCE_PRONE ? PLR_PRONE_EYE : (st.stance == STANCE_CROUCH ? PLR_CROUCH_EYE : PLR_STAND_EYE)
    st_exp = target_eye < st.eye_h ? (st.stance == STANCE_PRONE ? 10.5 : 9.5) : (st.eye_h < PLR_CROUCH_EYE ? 6.2 : 8.0)
    st.eye_h += (target_eye - st.eye_h) * (1.0 - exp(-st_exp * dt))
    if snap_abs(target_eye - st.eye_h) < 0.002; st.eye_h = target_eye; end
    col_h = if st.eye_h <= PLR_CROUCH_EYE
        f_ch = snap_clamp((st.eye_h - PLR_PRONE_EYE) / (PLR_CROUCH_EYE - PLR_PRONE_EYE), 0.0, 1.0)
        PLR_PRONE_H + (PLR_CROUCH_H - PLR_PRONE_H) * f_ch
    else
        f_ch = snap_clamp((st.eye_h - PLR_CROUCH_EYE) / (PLR_STAND_EYE - PLR_CROUCH_EYE), 0.0, 1.0)
        PLR_CROUCH_H + (PLR_STAND_H - PLR_CROUCH_H) * f_ch
    end

    # Exact IW4 directional speed scaling: scale axes FIRST, then clamp diagonal magnitude <= 1.0 (zero 10% W+A/D slowdown!)
    mf = snap_clamp(move_f, -1.0, 1.0)
    mr = snap_clamp(move_r, -1.0, 1.0)
    dir_f = mf < 0.0 ? mf * IW4_BACK_SCALE : mf
    dir_r = mr * (st.sprinting == Int32(1) ? IW4_SPRINT_STRAFE_SCALE : IW4_STRAFE_SCALE)
    dir_len = sqrt(dir_f * dir_f + dir_r * dir_r)
    max_dir = mf < 0.0 ? IW4_STRAFE_SCALE : 1.0
    if dir_len > max_dir && dir_len > 1.0e-6
        sc_d = max_dir / dir_len
        dir_f *= sc_d
        dir_r *= sc_d
    end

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
        base_spd *= (1.0 - 0.45 * snap_clamp(st.land_slow / 0.60, 0.0, 1.0))
    end
    if st.player_stun_t > 0.0f0
        base_spd *= 0.45
    end

    fx = sin(st.yaw); fz = -cos(st.yaw)
    rx = cos(st.yaw); rz = sin(st.yaw)
    wish_vx = (fx * dir_f + rx * dir_r) * base_spd
    wish_vz = (fz * dir_f + rz * dir_r) * base_spd

    # Authentic MW2 110ms fresh-press jump buffer (no hold-space auto-pogostick!)
    jump_pressed = (btn_jump == Int32(1) && st.prev_jump == Int32(0))
    if jump_pressed
        st.jump_buf_t = 0.11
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
            if mf > 0.15
                st.vx = fx * base_spd * 0.72
                st.vz = fz * base_spd * 0.72
            end
        else
            st.grounded = Int32(0)
        end
    else
        # Fluid IW4 / Quake PM_Friction + PM_Accelerate (ground=9.0, air=1.15)
        if st.melee_lunge_t <= 0.0f0
            if st.grounded == Int32(1)
                st.coyote_t = 0.11
                st.air_peak_y = st.py
                st.jump_fatigue = st.jump_fatigue > (dt / 1.85) ? st.jump_fatigue - (dt / 1.85) : 0.0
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
                st.coyote_t = st.coyote_t > dt ? st.coyote_t - dt : 0.0
                if st.py > st.air_peak_y; st.air_peak_y = st.py; end
                wish_spd = sqrt(wish_vx * wish_vx + wish_vz * wish_vz)
                if wish_spd > 1.0e-5
                    wx = wish_vx / wish_spd; wz = wish_vz / wish_spd
                    cur_spd = st.vx * wx + st.vz * wz
                    add_spd = wish_spd - cur_spd
                    if add_spd > 0.0
                        acc_spd = 1.15 * dt * wish_spd
                        if acc_spd > add_spd; acc_spd = add_spd; end
                        st.vx += acc_spd * wx; st.vz += acc_spd * wz
                    end
                end
            end
        end

        was_grounded = st.grounded
        prev_px = st.px; prev_py = st.py; prev_pz = st.pz
        if st.on_ladder == Int32(1)
            nx, ny, nz = _move_horizontal_step(st, st.px, st.py, st.pz, rx * mr * 1.45 * dt, rz * mr * 1.45 * dt, PLR_RADIUS, col_h)
        else
            req_dx = st.vx * dt; req_dz = st.vz * dt
            nx, ny, nz = _move_horizontal_step(st, st.px, st.py, st.pz, req_dx, req_dz, PLR_RADIUS, col_h)
            stepped_up = snap_abs(ny - prev_py) > 0.005
            if !stepped_up && snap_abs(req_dx) > 1.0e-5 && snap_abs(nx - prev_px) < snap_abs(req_dx) * 0.08
                st.vx = 0.0
            end
            if !stepped_up && snap_abs(req_dz) > 1.0e-5 && snap_abs(nz - prev_pz) < snap_abs(req_dz) * 0.08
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
            st.reload_timer = 0.0; st.reload_stage = Int32(0); st.reload_empty = Int32(0); st.reload_added = Int32(0)
            st.sniper_bolt_elapsed = 2.0; st.sniper_bolt_stage = Int32(4)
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
            st.reload_timer = 0.0; st.reload_stage = Int32(0); st.reload_empty = Int32(0); st.reload_added = Int32(0)
            st.sniper_bolt_elapsed = 2.0; st.sniper_bolt_stage = Int32(4)
            st.vx = 0.0; st.vz = 0.0

            facing_out = (fx * enx + fz * enz) < -0.35
            climb_sign = (facing_out || st.pitch < -0.35) ? -1.0 : 1.0
            climb_v = mf * (st.perk1 == Int32(1) ? (3.85 * 1.45) : 3.85) * climb_sign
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
            want_mantle = (jump_pressed || (btn_jump == Int32(1) && st.grounded == Int32(0) && st.vy <= 0.8))
            if want_mantle && st.stance != STANCE_PRONE && mf > 0.15 && st.vy > -3.5
                pi = Int32(0)
                while pi < Int32(2) && !started_mantle
                    pdist = pi == Int32(0) ? 0.64 : 0.90
                    probe_x = nx + fx * pdist
                    probe_z = nz + fz * pdist
                    ledge_y = _floor_height_under(st, probe_x, ny, probe_z, PLR_RADIUS * 0.85, 1.38)
                    dh = ledge_y - ny
                    clr_lo = world_raycast(st, nx, ledge_y + 0.35, nz, fx, 0.0, fz, pdist)
                    clr_hi = world_raycast(st, nx, ledge_y + 1.12, nz, fx, 0.0, fz, pdist)
                    if dh >= 0.42 && dh <= 1.38 && clr_lo >= pdist - 0.12 && clr_hi >= pdist - 0.12
                        fit_stand = !_collides_world(st, probe_x, ledge_y, probe_z, PLR_RADIUS, PLR_STAND_H) && !_has_overhead_ceiling(st, nx, ny, nz, PLR_RADIUS, PLR_STAND_H > (dh + PLR_STAND_EYE) ? PLR_STAND_H : (dh + PLR_STAND_EYE))
                        fit_crouch = !fit_stand && !_collides_world(st, probe_x, ledge_y, probe_z, PLR_RADIUS, PLR_CROUCH_H) && !_has_overhead_ceiling(st, nx, ny, nz, PLR_RADIUS, PLR_CROUCH_H > (dh + PLR_CROUCH_EYE) ? PLR_CROUCH_H : (dh + PLR_CROUCH_EYE))
                        if fit_stand || fit_crouch
                            mdur = snap_clamp(0.14 + dh * 0.24, 0.22, 0.46) * (st.perk1 == Int32(1) ? 0.60 : 1.0)
                            st.mantle_dur = mdur
                            st.mantle_t = mdur
                            st.mantle_x0 = nx; st.mantle_y0 = ny; st.mantle_z0 = nz
                            st.mantle_x1 = probe_x; st.mantle_y1 = ledge_y; st.mantle_z1 = probe_z
                            st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
                            st.grounded = Int32(0); st.sprinting = Int32(0); st.stance = fit_stand ? STANCE_STAND : STANCE_CROUCH
                        st.reload_timer = 0.0; st.reload_stage = Int32(0); st.reload_empty = Int32(0); st.reload_added = Int32(0)
                        st.sniper_bolt_elapsed = 2.0; st.sniper_bolt_stage = Int32(4)
                            st.jump_buf_t = 0.0; st.air_peak_y = ledge_y
                            started_mantle = true
                        end
                    end
                    pi += Int32(1)
                end
            end

            if !started_mantle
                did_jump = false
                if st.jump_buf_t > 0.0 && (st.grounded == Int32(1) || st.coyote_t > 0.0 || was_on_ladder == Int32(1)) && st.stance != STANCE_PRONE && prev_stance_tick != STANCE_PRONE && !_has_overhead_ceiling(st, nx, ny, nz, PLR_RADIUS, PLR_STAND_H)
                    st.stance = STANCE_STAND
                    fatigue_mult = 1.0 - 0.42 * st.jump_fatigue
                    st.vy = IW4_JUMP_VEL * fatigue_mult
                    st.jump_fatigue = snap_clamp(st.jump_fatigue + 0.62, 0.0, 1.0)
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
                        if st.vy < -1.2
                            st.ev_land_vy = -st.vy
                        end
                        if st.vy < -2.6
                            im_mul = snap_clamp(1.0 + st.vy * 0.042, 0.62, 0.92)
                            st.vx *= im_mul; st.vz *= im_mul
                            st.land_slow = 0.55 + 0.25 * st.jump_fatigue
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
    if st.on_ladder == Int32(1) && snap_abs(st.vy) > 0.25
        prev_step = floor(st.bob_phase / 3.141592653589793)
        st.bob_phase += (snap_abs(st.vy) * dt) * (3.141592653589793 / 0.58)
        if floor(st.bob_phase / 3.141592653589793) > prev_step
            if st.perk3 != Int32(1)
                st.ev_footstep = Int32(2)
            end
        end
    elseif st.grounded == Int32(1) && st.mantle_t <= 0.0 && hspd > 0.25
        step_dist = st.sprinting == Int32(1) ? 2.05 : (st.stance == STANCE_CROUCH ? 1.25 : (st.stance == STANCE_PRONE ? 0.65 : 1.68))
        prev_step = floor(st.bob_phase / 3.141592653589793)
        st.bob_phase += (hspd * dt) * (3.141592653589793 / step_dist)
        if floor(st.bob_phase / 3.141592653589793) > prev_step
            if st.perk3 != Int32(1)
                st.ev_footstep = Int32(1)
            end
        end
    end

    st.px = nx; st.py = ny; st.pz = nz

    # Staged Tactical vs Empty Reload with authentic IW4 add_time reload-cancel & discrete stage foley!
    widx = Int(st.weapon) + 1
    if st.reload_timer > 0.0
        st.reload_timer -= dt
        rtot = st.reload_dur > 0.05 ? st.reload_dur : 2.0
        u_rel = snap_clamp(1.0 - (st.reload_timer / rtot), 0.0, 1.0)
        is_emp = (st.reload_empty == Int32(1))
        add_f = weap_reload_add_frac(st.weapon, is_emp)

        # Stage foley events synced 1:1 with exact add_f keyframes (sequential checks never skip stages on lag frames!)
        if st.reload_stage == Int32(0) && u_rel >= 0.16
            st.reload_stage = Int32(1)
            st.ev_reload_sfx = Int32(1)  # mag release click
        end
        if st.reload_stage == Int32(1) && u_rel >= 0.24
            st.reload_stage = Int32(2)
            st.ev_reload_sfx = Int32(2)  # mag pull out slide
        end
        if st.reload_stage == Int32(2) && u_rel >= 0.54
            st.reload_stage = Int32(3)
            st.ev_reload_sfx = Int32(3)  # fresh mag guide scrape
        end
        if st.reload_stage == Int32(3) && u_rel >= add_f
            st.reload_stage = Int32(4)
            st.ev_reload_sfx = Int32(4)  # mag seat THUD + latch snap!
            if st.reload_added == Int32(0)
                st.reload_added = Int32(1)
                cap = weap_mag_cap(st.weapon)
                @inbounds begin
                    need = cap - st.ammo_mag[widx]
                    take = need < st.ammo_res[widx] ? need : st.ammo_res[widx]
                    st.ammo_mag[widx] += take
                    st.ammo_res[widx] -= take
                end
            end
        end
        if st.reload_stage == Int32(4) && is_emp && u_rel >= (add_f + 0.05)
            st.reload_stage = Int32(5)
            # Empty-only chambering cue: 5=M4 bolt slap, 6=UMP HK slap, 7=Deagle slide snap, 8=Int bolt rack
            st.ev_reload_sfx = st.weapon == WEAP_SMG ? Int32(6) : (st.weapon == WEAP_DEAGLE ? Int32(7) : (st.weapon == WEAP_SNIPER ? Int32(8) : Int32(5)))
        end

        if st.reload_timer <= 0.0
            st.reload_timer = 0.0
            st.reload_stage = Int32(0)
            if st.reload_added == Int32(0)
                st.reload_added = Int32(1)
                cap = weap_mag_cap(st.weapon)
                @inbounds begin
                    need = cap - st.ammo_mag[widx]
                    take = need < st.ammo_res[widx] ? need : st.ammo_res[widx]
                    st.ammo_mag[widx] += take
                    st.ammo_res[widx] -= take
                end
            end
        end
    elseif btn_reload == Int32(1) && st.on_ladder == Int32(0) && st.mantle_t <= 0.0
        cap = weap_mag_cap(st.weapon)
        @inbounds if st.ammo_mag[widx] < cap && st.ammo_res[widx] > Int32(0)
            st.sprinting = Int32(0)
            is_emp = (st.ammo_mag[widx] == Int32(0))
            st.reload_empty = is_emp ? Int32(1) : Int32(0)
            st.reload_added = Int32(0)
            st.reload_stage = Int32(0)
            st.sniper_bolt_elapsed = 2.0
            st.sniper_bolt_stage = Int32(4)
            st.reload_dur = weap_reload_time(st.weapon, st.perk1, is_emp)
            st.reload_timer = st.reload_dur
            st.ev_reload = Int32(1)
        end
    end

    if st.fire_cd > 0.0
        st.fire_cd = st.fire_cd > dt ? st.fire_cd - dt : 0.0
    end
    if btn_fire == Int32(1) && st.prev_fire == Int32(0)
        st.fire_buf_t = 0.095
    end
    can_fire = (st.fire_cd <= 0.0 && st.reload_timer <= 0.0 && st.switch_timer <= 0.0 && st.weap_swap_timer <= 0.0f0 && st.sprint_out <= 0.0 && st.sprinting == Int32(0) && st.on_ladder == Int32(0) && st.mantle_t <= 0.0)
    if can_fire && ((btn_fire == Int32(1) && weap_is_auto(st.weapon)) || (!weap_is_auto(st.weapon) && st.fire_buf_t > 0.0))
        st.fire_buf_t = 0.0
        _fire_player_weapon!(st)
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
            bst_aa = length(st.bot_stance) >= b ? st.bot_stance[b] : Int32(0)
            ty_off_aa = bst_aa == STANCE_PRONE ? 0.36 : (bst_aa == STANCE_CROUCH ? 0.82 : 1.15)
            tx = st.bot_x[b] - ox; ty = (st.bot_y[b] + ty_off_aa) - oy; tz = st.bot_z[b] - oz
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

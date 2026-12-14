# SnapUI.jl (SnapEngine) - Pure-Julia MW2 Menu, Lobby, Options, Create-a-Class,
# Pause, Scoreboard, Input Scaling/Deadzone/Aim-Assist, and Computed HUD State Machine.
# Zero allocations, statically typed, WasmTarget-safe.

# Screen enum
const UI_TITLE        = Int32(0)
const UI_MAIN         = Int32(1)
const UI_LOBBY        = Int32(2)
const UI_CLASS        = Int32(3)
const UI_OPTIONS      = Int32(4)
const UI_CHOOSE_CLASS = Int32(5)
const UI_PLAYING      = Int32(6)
const UI_VICTORY      = Int32(7)

# Option field enum
const OPT_SENSITIVITY   = Int32(0)
const OPT_BUTTON_LAYOUT = Int32(1)
const OPT_INVERSION     = Int32(2)
const OPT_VIBRATION     = Int32(3)
const OPT_VOLUME        = Int32(4)
const OPT_PERF          = Int32(5)

# Action IDs for snap_ui_action!
const UI_ACT_SET_SCREEN       = Int32(1)
const UI_ACT_BACK             = Int32(2)
const UI_ACT_OPEN_CLASS       = Int32(3)
const UI_ACT_OPEN_OPTIONS     = Int32(4)
const UI_ACT_SET_WEAPON       = Int32(5)
const UI_ACT_SET_PERK1        = Int32(6)
const UI_ACT_SET_PERK2        = Int32(7)
const UI_ACT_SET_PERK3        = Int32(8)
const UI_ACT_OPT_NEXT         = Int32(9)
const UI_ACT_OPT_PREV         = Int32(10)
const UI_ACT_OPT_FOCUS        = Int32(11)
const UI_ACT_LAUNCH_MATCH     = Int32(12)
const UI_ACT_LAUNCH_SNIPER    = Int32(13)
const UI_ACT_TOGGLE_PAUSE     = Int32(14)
const UI_ACT_RESUME           = Int32(15)
const UI_ACT_POINTER_LOCK     = Int32(16)
const UI_ACT_CHANGE_CLASS     = Int32(17)
const UI_ACT_LEAVE_TO_LOBBY   = Int32(18)
const UI_ACT_PAUSE_OPTIONS    = Int32(19)
const UI_ACT_SELECT_ROSTER    = Int32(20)
const UI_ACT_SET_SCOREBOARD   = Int32(21)
const UI_ACT_SYNC_MATCH_END   = Int32(22)
const UI_ACT_ENTER_ONLINE     = Int32(23)
const UI_ACT_ENTER_PRIVATE    = Int32(24)
const UI_ACT_SET_MAP          = Int32(25)
const UI_ACT_SET_MODE         = Int32(26)
const UI_ACT_VOTE_SKIP        = Int32(27)
const UI_ACT_MENU_NAV         = Int32(28)
const UI_ACT_MENU_FOCUS       = Int32(29)
const UI_ACT_HOVER_CLASS      = Int32(30)
const UI_ACT_SWAP_LOADOUT     = Int32(31)
const UI_ACT_SET_BOT_COUNT    = Int32(32)
const UI_ACT_SET_SCORE_LIMIT  = Int32(33)
const UI_ACT_SET_PERF_OVERLAY = Int32(34)
const UI_ACT_PRIVATE_STEP     = Int32(35)
const UI_ACT_CAC_SLOT         = Int32(36)
const UI_ACT_TOGGLE_CONTROLS  = Int32(37)

const SNAP_UI_KF_SLOTS        = Int32(4)
const SNAP_UI_KF_TTL          = 6.0f0

# Raw keyboard/mouse bitmask for snap_ui_process_input! key_mask
const KEY_MASK_FWD     = Int32(1 << 0)
const KEY_MASK_BACK    = Int32(1 << 1)
const KEY_MASK_LEFT    = Int32(1 << 2)
const KEY_MASK_RIGHT   = Int32(1 << 3)
const KEY_MASK_JUMP    = Int32(1 << 4)
const KEY_MASK_SPRINT  = Int32(1 << 5)
const KEY_MASK_CROUCH  = Int32(1 << 6)
const KEY_MASK_PRONE   = Int32(1 << 7)
const KEY_MASK_FIRE    = Int32(1 << 8)
const KEY_MASK_ADS     = Int32(1 << 9)
const KEY_MASK_RELOAD  = Int32(1 << 10)
const KEY_MASK_WEAP1   = Int32(1 << 11)
const KEY_MASK_WEAP2   = Int32(1 << 12)
const KEY_MASK_WEAP3   = Int32(1 << 13)
const KEY_MASK_WEAP4   = Int32(1 << 14)
const KEY_MASK_STREAK1 = Int32(1 << 15)
const KEY_MASK_STREAK2 = Int32(1 << 16)
const KEY_MASK_STREAK3 = Int32(1 << 17)
const KEY_MASK_ADS_TOGGLE = Int32(1 << 18)

# Standard W3C Gamepad button bitmask for snap_ui_process_input! pad_btns
const PAD_BTN_A         = Int32(1 << 0)
const PAD_BTN_B         = Int32(1 << 1)
const PAD_BTN_X         = Int32(1 << 2)
const PAD_BTN_Y         = Int32(1 << 3)
const PAD_BTN_LB        = Int32(1 << 4)
const PAD_BTN_RB        = Int32(1 << 5)
const PAD_BTN_LT        = Int32(1 << 6)
const PAD_BTN_RT        = Int32(1 << 7)
const PAD_BTN_START     = Int32(1 << 9)
const PAD_BTN_L3        = Int32(1 << 10)
const PAD_BTN_R3        = Int32(1 << 11)
const PAD_BTN_DPAD_UP   = Int32(1 << 12)
const PAD_BTN_DPAD_DOWN = Int32(1 << 13)
const PAD_BTN_DPAD_LEFT = Int32(1 << 14)
const PAD_BTN_DPAD_RGHT = Int32(1 << 15)
const PAD_BTN_CONNECTED = Int32(1 << 16)

# Processed button bitmask returned by snap_ui_process_input!
const IN_BTN_JUMP   = Int32(1 << 0)
const IN_BTN_SPRINT = Int32(1 << 1)
const IN_BTN_FIRE   = Int32(1 << 2)
const IN_BTN_ADS    = Int32(1 << 3)
const IN_BTN_RELOAD = Int32(1 << 4)

mutable struct SnapUIState
    screen::Int32
    prev_screen::Int32
    paused::Int32
    had_pointer_lock::Int32
    scoreboard_open::Int32

    # Loadout
    weapon::Int32
    perk1::Int32
    perk2::Int32
    perk3::Int32

    # MW2 Options
    sensitivity::Int32      # 1..10, default 2
    button_layout::Int32    # 0=DEFAULT, 1=TACTICAL
    look_inversion::Int32   # 0=DISABLED, 1=ENABLED
    vibration::Int32        # 0=DISABLED, 1=ENABLED
    volume::Int32           # 0..10, default 8
    focused_opt::Int32

    # Selected lobby roster row (0=player, 1..6=bots)
    selected_roster::Int32

    # Computed weapon base stats (0..100) + perk bonus deltas (0..100)
    stat_dmg::Int32
    stat_rng::Int32
    stat_acc::Int32
    stat_mob::Int32
    stat_rof::Int32
    bonus_dmg::Int32
    bonus_rng::Int32
    bonus_acc::Int32
    bonus_mob::Int32
    bonus_rof::Int32

    # Sorted scoreboard order (len 7: 0=player, 1..6=bots) + scratch score buffer
    sb_order::Vector{Int32}
    sb_scores::Vector{Int32}

    # Round 2: Lobby, Map/Mode, Options Perf, Menu Focus, Hover Class, Timers & Stance
    map_id::Int32
    mode_id::Int32
    is_private::Int32
    score_limit::Int32
    bot_count::Int32
    lobby_countdown::Float32
    vote_skip_done::Int32
    perf_overlay::Int32
    menu_focus::Int32
    hover_class::Int32
    popup_timer::Float32
    popup_val::Int32
    medal_timer::Float32
    medal_id::Int32
    stance_req::Int32

    # Round 2: Computed HUD outputs packed for linear memory (zero HUD math in JS!)
    hud_xhair_gap::Float32
    hud_xhair_alpha::Float32
    hud_scope_on::Int32
    hud_breath_on::Int32
    hud_vignette_alpha::Float32
    hud_stun_alpha::Float32
    hud_low_ammo::Int32
    hud_status_code::Int32
    hud_my_bar_pct::Float32
    hud_en_bar_pct::Float32
    hud_kd_x100::Int32
    hud_streak_uav::Int32
    hud_streak_strike::Int32
    hud_streak_harrier::Int32
    hud_killcam_on::Int32
    hud_reload_prompt::Int32

    # Round 2: Processed gameplay input outputs (zero input math in JS!)
    in_fwd::Float64
    in_right::Float64
    in_dyaw::Float64
    in_dpitch::Float64
    in_btn_mask::Int32
    in_stance::Int32
    in_req_weapon::Int32
    in_req_streak::Int32
    in_btn_extra::Int32
    in_pad_active::Int32
    prev_key_mask::Int32
    prev_pad_btns::Int32
    prev_extra_mask::Int32

    # Round 3: Scoreboard kills/deaths, 3 real Create-a-Class slots & 4-slot persistent killfeed ring
    sb_kills::Vector{Int32}
    sb_deaths::Vector{Int32}
    cac_slot::Int32
    slot_w::Vector{Int32}
    slot_p1::Vector{Int32}
    slot_p2::Vector{Int32}
    slot_p3::Vector{Int32}
    kf_count::Int32
    kf_killer::Vector{Int32}
    kf_victim::Vector{Int32}
    kf_weap::Vector{Int32}
    kf_hs::Vector{Int32}
    kf_age::Vector{Float32}

    # Round 8: ADS toggle (F key), toggleable in-game Controls overlay (H key), audio edge state & pending key edges
    ads_toggled::Int32
    controls_open::Int32
    uav_was_active::Int32
    pending_extra_mask::Int32

    # Wave 9: Authentic MW2 Mid-Match Class Queue, Splash Queue, Callsign Slide-Down, Outcome & Host State
    in_match_class_pick::Int32
    class_notice_timer::Float32
    popup_acc_mask::Int32
    splash_q_cnt::Int32
    splash_q_id::Vector{Int32}
    cs_timer::Float32
    cs_caller_id::Int32
    cs_kind::Int32
    phase_flags::Int32
    match_outcome::Int32
    is_host::Int32
end

@inline function _clamp_i32(x::Int32, lo::Int32, hi::Int32)::Int32
    return x < lo ? lo : (x > hi ? hi : x)
end

@inline function _pad_deadzone(v::Float64)::Float64
    av = v < 0.0 ? -v : v
    if av < 0.14
        return 0.0
    end
    return (v - (v > 0.0 ? 0.14 : -0.14)) / 0.86
end

@inline function _menu_item_count(ui::SnapUIState)::Int32
    scr = ui.screen
    if scr == UI_MAIN
        return Int32(5)
    elseif scr == UI_LOBBY
        return ui.is_private == Int32(1) ? Int32(7) : Int32(5)
    elseif scr == UI_CLASS
        return Int32(5)
    elseif scr == UI_OPTIONS
        return Int32(6)
    elseif scr == UI_CHOOSE_CLASS
        return ui.in_match_class_pick == Int32(1) ? Int32(4) : Int32(5)
    elseif scr == UI_PLAYING && ui.paused == Int32(1)
        return Int32(4)
    elseif scr == UI_VICTORY
        return Int32(2)
    end
    return Int32(1)
end

function snap_ui_recompute_stats!(ui::SnapUIState)::Nothing
    w = ui.weapon
    if w == WEAP_SNIPER
        ui.stat_dmg = Int32(96)
        ui.stat_rng = Int32(98)
        ui.stat_acc = Int32(94)
        ui.stat_mob = Int32(70)
        ui.stat_rof = Int32(24)
    elseif w == WEAP_SMG
        ui.stat_dmg = Int32(68)
        ui.stat_rng = Int32(58)
        ui.stat_acc = Int32(70)
        ui.stat_mob = Int32(94)
        ui.stat_rof = Int32(68)
    elseif w == WEAP_DEAGLE
        ui.stat_dmg = Int32(78)
        ui.stat_rng = Int32(56)
        ui.stat_acc = Int32(72)
        ui.stat_mob = Int32(100)
        ui.stat_rof = Int32(48)
    else
        ui.stat_dmg = Int32(52)
        ui.stat_rng = Int32(74)
        ui.stat_acc = Int32(78)
        ui.stat_mob = Int32(76)
        ui.stat_rof = Int32(82)
    end

    bdmg = ui.perk2 == Int32(0) ? Int32(18) : Int32(0)  # Stopping Power
    brng = Int32(0)
    bacc = ui.perk3 == Int32(0) ? Int32(8) : Int32(0)   # Steady Aim
    bmob = (ui.perk2 == Int32(1) ? Int32(6) : Int32(0)) + (ui.perk1 == Int32(1) ? Int32(4) : Int32(0)) # Lightweight + Marathon
    brof = ui.perk1 == Int32(0) ? Int32(6) : Int32(0)   # Sleight of Hand Pro

    ui.bonus_dmg = _clamp_i32(bdmg, Int32(0), Int32(100) - ui.stat_dmg)
    ui.bonus_rng = _clamp_i32(brng, Int32(0), Int32(100) - ui.stat_rng)
    ui.bonus_acc = _clamp_i32(bacc, Int32(0), Int32(100) - ui.stat_acc)
    ui.bonus_mob = _clamp_i32(bmob, Int32(0), Int32(100) - ui.stat_mob)
    ui.bonus_rof = _clamp_i32(brof, Int32(0), Int32(100) - ui.stat_rof)
    return nothing
end

function create_snap_ui_state()::SnapUIState
    sb_ord = Int32[Int32(0), Int32(1), Int32(2), Int32(3), Int32(4), Int32(5), Int32(6), Int32(-1)]
    sb_sc  = zeros(Int32, 8)
    sb_k   = zeros(Int32, 8)
    sb_d   = zeros(Int32, 8)
    # 3 real Create-a-Class custom/preset loadouts:
    # Slot 0 = Assault (M4A1 + Sleight/Stopping/Steady)
    # Slot 1 = Sniper  (Interceptor .408 + Sleight/Stopping/Steady)
    # Slot 2 = Breacher (UMP-45 + Marathon/Lightweight/Ninja)
    slot_w  = Int32[WEAP_CARBINE, WEAP_SNIPER, WEAP_SMG]
    slot_p1 = Int32[Int32(0), Int32(0), Int32(1)]
    slot_p2 = Int32[Int32(0), Int32(0), Int32(1)]
    slot_p3 = Int32[Int32(0), Int32(0), Int32(1)]
    kf_k    = zeros(Int32, Int(SNAP_UI_KF_SLOTS))
    kf_v    = zeros(Int32, Int(SNAP_UI_KF_SLOTS))
    kf_w    = zeros(Int32, Int(SNAP_UI_KF_SLOTS))
    kf_h    = zeros(Int32, Int(SNAP_UI_KF_SLOTS))
    kf_a    = zeros(Float32, Int(SNAP_UI_KF_SLOTS))
    sq_id   = zeros(Int32, 4)
    ui = SnapUIState(
        UI_TITLE, UI_MAIN, Int32(0), Int32(0), Int32(0),
        WEAP_CARBINE, Int32(0), Int32(0), Int32(0),
        Int32(2), Int32(0), Int32(0), Int32(1), Int32(8), Int32(0),
        Int32(0),
        Int32(52), Int32(74), Int32(78), Int32(76), Int32(82),
        Int32(18), Int32(0), Int32(8), Int32(0), Int32(6),
        sb_ord, sb_sc,
        # Round 2 Lobby, Map/Mode, Perf, Focus, Timers, Stance
        MAP_CONCOURSE, MODE_FFA, Int32(0), Int32(30), SNAP_NUM_BOTS,
        10.0f0, Int32(0), Int32(0), Int32(0), Int32(0),
        0.0f0, Int32(0), 0.0f0, Int32(0), STANCE_STAND,
        # Round 2 Computed HUD outputs
        18.0f0, 1.0f0, Int32(0), Int32(0), 0.0f0, 0.0f0,
        Int32(0), Int32(0), 0.0f0, 0.0f0, Int32(0),
        Int32(0), Int32(0), Int32(0), Int32(0), Int32(0),
        # Round 2 Processed gameplay inputs
        0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(-1), Int32(0), Int32(0), Int32(0),
        Int32(0), Int32(0), Int32(0),
        # Round 3 Scoreboard K/D, 3 CaC slots & 4-slot persistent killfeed ring
        sb_k, sb_d, Int32(0), slot_w, slot_p1, slot_p2, slot_p3,
        Int32(0), kf_k, kf_v, kf_w, kf_h, kf_a,
        Int32(0), Int32(0), Int32(0), Int32(0),
        Int32(0), 0.0f0, Int32(0), Int32(0), sq_id,
        0.0f0, Int32(0), Int32(0), Int32(0), Int32(0), Int32(1),
    )
    snap_ui_recompute_stats!(ui)
    return ui
end

function snap_ui_clear_killfeed!(ui::SnapUIState)::Nothing
    ui.kf_count = Int32(0)
    i = Int32(1)
    while i <= SNAP_UI_KF_SLOTS
        @inbounds begin
            ui.kf_killer[i] = Int32(0)
            ui.kf_victim[i] = Int32(0)
            ui.kf_weap[i]   = Int32(0)
            ui.kf_hs[i]     = Int32(0)
            ui.kf_age[i]    = 0.0f0
        end
        i += Int32(1)
    end
    return nothing
end

function snap_ui_push_killfeed!(
    ui::SnapUIState,
    killer::Int32,
    victim::Int32,
    weap::Int32,
    hs::Int32,
)::Nothing
    cnt = ui.kf_count
    @inbounds begin
        if cnt < SNAP_UI_KF_SLOTS
            slot = cnt + Int32(1)
            ui.kf_killer[slot] = killer
            ui.kf_victim[slot] = victim
            ui.kf_weap[slot]   = weap
            ui.kf_hs[slot]     = hs
            ui.kf_age[slot]    = 0.0f0
            ui.kf_count        = slot
        else
            k = Int32(1)
            while k < SNAP_UI_KF_SLOTS
                ui.kf_killer[k] = ui.kf_killer[k + Int32(1)]
                ui.kf_victim[k] = ui.kf_victim[k + Int32(1)]
                ui.kf_weap[k]   = ui.kf_weap[k + Int32(1)]
                ui.kf_hs[k]     = ui.kf_hs[k + Int32(1)]
                ui.kf_age[k]    = ui.kf_age[k + Int32(1)]
                k += Int32(1)
            end
            ui.kf_killer[SNAP_UI_KF_SLOTS] = killer
            ui.kf_victim[SNAP_UI_KF_SLOTS] = victim
            ui.kf_weap[SNAP_UI_KF_SLOTS]   = weap
            ui.kf_hs[SNAP_UI_KF_SLOTS]     = hs
            ui.kf_age[SNAP_UI_KF_SLOTS]    = 0.0f0
        end
    end
    return nothing
end

function snap_ui_sort_scoreboard!(ui::SnapUIState, st::SnapSimState)::Nothing
    @inbounds begin
        ui.sb_order[1]  = Int32(0)
        ui.sb_scores[1] = st.score
        ui.sb_kills[1]  = st.kills
        ui.sb_deaths[1] = st.deaths
        n = Int32(1)

        # Include active remote human players first (ID = 100 + server_slot)
        r = Int32(1)
        while r <= MAX_REMOTES && n < Int32(8)
            if st.rem_active[r] == Int32(1)
                n += Int32(1)
                rslot = st.rem_slot[r] > Int32(0) ? st.rem_slot[r] : r
                rk = st.rem_kills[r]
                ui.sb_order[n]  = Int32(100) + rslot
                ui.sb_scores[n] = rk * Int32(50)
                ui.sb_kills[n]  = rk
                ui.sb_deaths[n] = st.rem_deaths[r]
            end
            r += Int32(1)
        end

        # Fill remaining scoreboard slots with active AI bots (up to 8 total players)
        bot_cap = st.active_bot_count
        if bot_cap > SNAP_NUM_BOTS
            bot_cap = SNAP_NUM_BOTS
        end
        b = Int32(1)
        while b <= bot_cap && n < Int32(8)
            n += Int32(1)
            bk = st.bot_kills[b]
            bsc = (length(st.bot_score) >= b && st.bot_score[b] > Int32(0)) ? st.bot_score[b] : bk * Int32(50)
            ui.sb_order[n]  = b
            ui.sb_scores[n] = bsc
            ui.sb_kills[n]  = bk
            ui.sb_deaths[n] = st.bot_deaths[b]
            b += Int32(1)
        end
        k = n + Int32(1)
        while k <= Int32(8)
            ui.sb_order[k]  = Int32(-1)
            ui.sb_scores[k] = Int32(0)
            ui.sb_kills[k]  = Int32(0)
            ui.sb_deaths[k] = Int32(0)
            k += Int32(1)
        end

        # In-place insertion sort: team-grouped (allies first) in TDM/DOM, descending by score
        team_mode = (st.mode_id == MODE_TDM || st.mode_id == MODE_DOM)
        i = Int32(2)
        while i <= n
            key_id = ui.sb_order[i]
            key_sc = ui.sb_scores[i]
            key_k  = ui.sb_kills[i]
            key_d  = ui.sb_deaths[i]
            key_ally = Int32(0)
            if team_mode
                if key_id == Int32(0)
                    key_ally = Int32(1)
                elseif key_id >= Int32(1) && key_id <= SNAP_NUM_BOTS
                    key_ally = (length(st.bot_team) >= key_id && st.bot_team[key_id] == st.player_team) ? Int32(1) : Int32(0)
                elseif key_id >= Int32(101)
                    r_k = snap_find_remote_slot(st, key_id - Int32(100))
                    key_ally = (r_k > Int32(0) && st.rem_team[r_k] == st.player_team) ? Int32(1) : Int32(0)
                end
            end
            j = i - Int32(1)
            while j >= Int32(1)
                j_id = ui.sb_order[j]
                j_ally = Int32(0)
                if team_mode
                    if j_id == Int32(0)
                        j_ally = Int32(1)
                    elseif j_id >= Int32(1) && j_id <= SNAP_NUM_BOTS
                        j_ally = (length(st.bot_team) >= j_id && st.bot_team[j_id] == st.player_team) ? Int32(1) : Int32(0)
                    elseif j_id >= Int32(101)
                        r_j = snap_find_remote_slot(st, j_id - Int32(100))
                        j_ally = (r_j > Int32(0) && st.rem_team[r_j] == st.player_team) ? Int32(1) : Int32(0)
                    end
                end
                swap_j = team_mode && (j_ally != key_ally) ? (j_ally < key_ally) : (ui.sb_scores[j] < key_sc || (ui.sb_scores[j] == key_sc && j_id > key_id))
                if !swap_j; break; end
                ui.sb_order[j + Int32(1)]  = j_id
                ui.sb_scores[j + Int32(1)] = ui.sb_scores[j]
                ui.sb_kills[j + Int32(1)]  = ui.sb_kills[j]
                ui.sb_deaths[j + Int32(1)] = ui.sb_deaths[j]
                j -= Int32(1)
            end
            ui.sb_order[j + Int32(1)]  = key_id
            ui.sb_scores[j + Int32(1)] = key_sc
            ui.sb_kills[j + Int32(1)]  = key_k
            ui.sb_deaths[j + Int32(1)] = key_d
            i += Int32(1)
        end
    end
    return nothing
end

@inline function snap_ui_mouse_scale(ui::SnapUIState)::Float64
    return 0.0011 + Float64(ui.sensitivity - Int32(1)) * 0.00045
end

@inline function snap_ui_pad_speed(ui::SnapUIState)::Float64
    return 1.35 + Float64(ui.sensitivity - Int32(1)) * 0.42
end

function _step_option!(ui::SnapUIState, opt_id::Int32, dir::Int32)::Nothing
    fopt = _clamp_i32(opt_id, OPT_SENSITIVITY, OPT_PERF)
    ui.focused_opt = fopt
    ui.menu_focus  = fopt
    if fopt == OPT_SENSITIVITY
        ui.sensitivity = _clamp_i32(ui.sensitivity + dir, Int32(1), Int32(10))
    elseif fopt == OPT_BUTTON_LAYOUT
        ui.button_layout = ui.button_layout == Int32(0) ? Int32(1) : Int32(0)
    elseif fopt == OPT_INVERSION
        ui.look_inversion = ui.look_inversion == Int32(0) ? Int32(1) : Int32(0)
    elseif fopt == OPT_VIBRATION
        ui.vibration = ui.vibration == Int32(0) ? Int32(1) : Int32(0)
    elseif fopt == OPT_VOLUME
        ui.volume = _clamp_i32(ui.volume + dir, Int32(0), Int32(10))
    elseif fopt == OPT_PERF
        ui.perf_overlay = ui.perf_overlay == Int32(0) ? Int32(1) : Int32(0)
    end
    return nothing
end

function _push_splash!(ui::SnapUIState, sid::Int32)::Nothing
    if sid <= Int32(0)
        return nothing
    end
    if ui.medal_timer <= 0.0f0 || (sid < Int32(20) && ui.medal_id >= Int32(20))
        ui.medal_id = sid
        ui.medal_timer = 2.3f0
        return nothing
    end
    if ui.medal_id == sid
        ui.medal_timer = 2.3f0
        return nothing
    end
    cnt = ui.splash_q_cnt
    i = Int32(1)
    while i <= cnt
        @inbounds if ui.splash_q_id[i] == sid
            return nothing
        end
        i += Int32(1)
    end
    if cnt < Int32(4)
        cnt += Int32(1)
        @inbounds ui.splash_q_id[cnt] = sid
        ui.splash_q_cnt = cnt
    else
        @inbounds ui.splash_q_id[4] = sid
    end
    return nothing
end

function _compute_match_outcome(st::SnapSimState)::Int32
    if st.mode_id == MODE_TDM || st.mode_id == MODE_DOM
        my_sc = st.player_team == Int32(1) ? st.team_score_a : st.team_score_b
        en_sc = st.player_team == Int32(1) ? st.team_score_b : st.team_score_a
        return my_sc > en_sc ? Int32(1) : (my_sc < en_sc ? Int32(-1) : Int32(0))
    end
    my_k = st.kills
    en_k = Int32(0)
    bot_lim = st.active_bot_count < Int32(0) ? Int32(0) : (st.active_bot_count > SNAP_NUM_BOTS ? SNAP_NUM_BOTS : st.active_bot_count)
    b = Int32(1)
    while b <= bot_lim
        @inbounds bk = st.bot_kills[b]
        if bk > en_k; en_k = bk; end
        b += Int32(1)
    end
    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds if st.rem_active[r] == Int32(1) && st.rem_kills[r] > en_k
            en_k = st.rem_kills[r]
        end
        r += Int32(1)
    end
    return my_k > en_k ? Int32(1) : (my_k < en_k ? Int32(-1) : Int32(0))
end

function _apply_private_match_rules!(ui::SnapUIState, st::SnapSimState)::Nothing
    if ui.is_private == Int32(1)
        st.score_limit = _clamp_i32(ui.score_limit, Int32(5), Int32(200))
        bc = _clamp_i32(ui.bot_count, Int32(0), SNAP_NUM_BOTS)
        st.desired_bot_cap = bc
        _recompute_active_bot_count!(st)
    end
    return nothing
end

function _launch_match_common!(ui::SnapUIState, st::SnapSimState)::Nothing
    if st.map_id != ui.map_id || st.mode_id != ui.mode_id
        snap_init_map!(st, ui.map_id, ui.mode_id)
    end
    if ui.is_private == Int32(1)
        st.desired_bot_cap = _clamp_i32(ui.bot_count, Int32(0), SNAP_NUM_BOTS)
    else
        st.desired_bot_cap = Int32(-1)
    end
    snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
    snap_ui_recompute_stats!(ui)
    snap_start_match!(st, ui.weapon)
    _apply_private_match_rules!(ui, st)
    ui.screen = UI_PLAYING
    ui.paused = Int32(0)
    ui.in_match_class_pick = Int32(0)
    ui.class_notice_timer = 0.0f0
    ui.had_pointer_lock = Int32(0)
    ui.scoreboard_open = Int32(0)
    ui.menu_focus = Int32(0)
    ui.stance_req = STANCE_STAND
    ui.in_stance = STANCE_STAND
    ui.popup_timer = 0.0f0
    ui.popup_val = Int32(0)
    ui.popup_acc_mask = Int32(0)
    ui.medal_timer = 0.0f0
    ui.medal_id = Int32(0)
    ui.splash_q_cnt = Int32(0)
    ui.cs_timer = 0.0f0
    ui.cs_caller_id = Int32(0)
    ui.cs_kind = Int32(0)
    ui.phase_flags = Int32(1)
    ui.match_outcome = Int32(0)
    ui.prev_key_mask = Int32(0)
    ui.prev_pad_btns = Int32(0)
    ui.prev_extra_mask = Int32(0)
    ui.ads_toggled = Int32(0)
    ui.controls_open = Int32(0)
    ui.pending_extra_mask = Int32(0)
    snap_ui_clear_killfeed!(ui)
    _push_splash!(ui, Int32(21)) # MATCH STARTED
    return nothing
end

function _apply_class_selection!(ui::SnapUIState, st::SnapSimState)::Nothing
    if ui.in_match_class_pick == Int32(1) && st.mode == Int32(1)
        st.pending_class  = Int32(1)
        st.pending_weapon = ui.weapon
        st.pending_perk1  = ui.perk1
        st.pending_perk2  = ui.perk2
        st.pending_perk3  = ui.perk3
        ui.in_match_class_pick = Int32(0)
        ui.screen = UI_PLAYING
        ui.paused = Int32(0)
        ui.menu_focus = Int32(0)
        ui.class_notice_timer = 3.0f0
        snap_ui_recompute_stats!(ui)
        return nothing
    end
    _launch_match_common!(ui, st)
    return nothing
end

function snap_ui_action!(ui::SnapUIState, st::SnapSimState, act_id::Int32, arg::Int32)::Int32
    if act_id == UI_ACT_SET_SCREEN
        next_s = _clamp_i32(arg, UI_TITLE, UI_VICTORY)
        ui.screen = next_s
        ui.menu_focus = Int32(0)
        if next_s != UI_PLAYING
            ui.paused = Int32(0)
            ui.scoreboard_open = Int32(0)
            ui.controls_open = Int32(0)
            ui.ads_toggled = Int32(0)
        end
        if next_s == UI_MAIN || next_s == UI_TITLE
            st.mode = Int32(0)
            st.mp_human_count = Int32(1)
            ui.in_match_class_pick = Int32(0)
            st.pending_class = Int32(0)
            ui.class_notice_timer = 0.0f0
        elseif next_s == UI_LOBBY
            ui.lobby_countdown = ui.is_private == Int32(1) ? -1.0f0 : 10.0f0
            ui.vote_skip_done = Int32(0)
        elseif next_s == UI_CLASS
            snap_ui_recompute_stats!(ui)
        elseif next_s == UI_OPTIONS
            ui.menu_focus = ui.focused_opt
        elseif next_s == UI_CHOOSE_CLASS
            ui.hover_class = Int32(0)
        elseif next_s == UI_VICTORY
            snap_ui_sort_scoreboard!(ui, st)
        end
    elseif act_id == UI_ACT_BACK
        ui.menu_focus = Int32(0)
        if ui.screen == UI_OPTIONS
            ret = ui.prev_screen
            ui.screen = ret
            if ret == UI_PLAYING && st.mode == Int32(1)
                ui.paused = Int32(1)
            end
        elseif ui.screen == UI_CLASS
            ui.screen = ui.prev_screen
        elseif ui.screen == UI_LOBBY
            ui.screen = UI_MAIN
        elseif ui.screen == UI_CHOOSE_CLASS
            if ui.in_match_class_pick == Int32(1) && st.mode == Int32(1)
                ui.in_match_class_pick = Int32(0)
                ui.screen = UI_PLAYING
                ui.paused = Int32(1)
            else
                ui.screen = UI_LOBBY
                ui.lobby_countdown = ui.is_private == Int32(1) ? -1.0f0 : 10.0f0
            end
        elseif ui.screen == UI_VICTORY
            snap_ui_action!(ui, st, UI_ACT_LEAVE_TO_LOBBY, Int32(0))
        elseif ui.screen == UI_PLAYING && st.mode == Int32(1) && st.kc_active == Int32(0)
            ui.paused = ui.paused == Int32(0) ? Int32(1) : Int32(0)
        end
    elseif act_id == UI_ACT_OPEN_CLASS
        ui.prev_screen = ui.screen
        ui.screen = UI_CLASS
        ui.menu_focus = Int32(0)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_OPEN_OPTIONS
        ui.prev_screen = ui.screen
        ui.screen = UI_OPTIONS
        ui.menu_focus = ui.focused_opt
    elseif act_id == UI_ACT_PAUSE_OPTIONS
        ui.prev_screen = UI_PLAYING
        ui.paused = Int32(1)
        ui.screen = UI_OPTIONS
        ui.menu_focus = ui.focused_opt
    elseif act_id == UI_ACT_SET_WEAPON
        ui.weapon = _clamp_i32(arg, Int32(0), Int32(2))
        @inbounds ui.slot_w[ui.cac_slot + Int32(1)] = ui.weapon
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_SET_PERK1
        ui.perk1 = _clamp_i32(arg, Int32(0), Int32(1))
        @inbounds ui.slot_p1[ui.cac_slot + Int32(1)] = ui.perk1
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_SET_PERK2
        ui.perk2 = _clamp_i32(arg, Int32(0), Int32(1))
        @inbounds ui.slot_p2[ui.cac_slot + Int32(1)] = ui.perk2
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_SET_PERK3
        ui.perk3 = _clamp_i32(arg, Int32(0), Int32(1))
        @inbounds ui.slot_p3[ui.cac_slot + Int32(1)] = ui.perk3
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_OPT_NEXT
        _step_option!(ui, arg, Int32(1))
    elseif act_id == UI_ACT_OPT_PREV
        _step_option!(ui, arg, Int32(-1))
    elseif act_id == UI_ACT_OPT_FOCUS
        fopt = _clamp_i32(arg, OPT_SENSITIVITY, OPT_PERF)
        ui.focused_opt = fopt
        ui.menu_focus  = fopt
    elseif act_id == UI_ACT_LAUNCH_MATCH
        if arg <= Int32(-1) && arg >= Int32(-3)
            slot_i = (-arg)
            ui.cac_slot = slot_i - Int32(1)
            @inbounds begin
                ui.weapon = ui.slot_w[slot_i]
                ui.perk1  = ui.slot_p1[slot_i]
                ui.perk2  = ui.slot_p2[slot_i]
                ui.perk3  = ui.slot_p3[slot_i]
            end
            snap_ui_recompute_stats!(ui)
        elseif arg == Int32(0)
            ui.weapon = WEAP_CARBINE; ui.perk1 = Int32(0); ui.perk2 = Int32(0); ui.perk3 = Int32(0)
            snap_ui_recompute_stats!(ui)
        elseif arg == Int32(1)
            ui.weapon = WEAP_SNIPER; ui.perk1 = Int32(0); ui.perk2 = Int32(0); ui.perk3 = Int32(0)
            snap_ui_recompute_stats!(ui)
        elseif arg == Int32(2)
            ui.weapon = WEAP_SMG; ui.perk1 = Int32(1); ui.perk2 = Int32(1); ui.perk3 = Int32(1)
            snap_ui_recompute_stats!(ui)
        end
        _apply_class_selection!(ui, st)
    elseif act_id == UI_ACT_LAUNCH_SNIPER
        ui.perk1 = Int32(0)
        ui.perk2 = Int32(0)
        ui.perk3 = Int32(0)
        ui.weapon = WEAP_SNIPER
        snap_ui_recompute_stats!(ui)
        _apply_class_selection!(ui, st)
    elseif act_id == UI_ACT_TOGGLE_PAUSE
        if ui.screen == UI_PLAYING && st.mode == Int32(1) && st.kc_active == Int32(0)
            ui.paused = ui.paused == Int32(0) ? Int32(1) : Int32(0)
            ui.menu_focus = Int32(0)
        end
    elseif act_id == UI_ACT_RESUME
        ui.paused = Int32(0)
        ui.menu_focus = Int32(0)
    elseif act_id == UI_ACT_POINTER_LOCK
        if arg != Int32(0)
            ui.had_pointer_lock = Int32(1)
            ui.paused = Int32(0)
        else
            # Only auto-pause on pointer-lock exit if pointer lock was previously acquired and not in Final Killcam.
            if ui.screen == UI_PLAYING && st.mode == Int32(1) && st.kc_active == Int32(0) && ui.had_pointer_lock == Int32(1)
                ui.paused = Int32(1)
                ui.menu_focus = Int32(0)
            end
        end
    elseif act_id == UI_ACT_CHANGE_CLASS
        ui.in_match_class_pick = st.mode == Int32(1) ? Int32(1) : Int32(0)
        ui.paused = Int32(0)
        ui.had_pointer_lock = Int32(0)
        ui.scoreboard_open = Int32(0)
        ui.screen = UI_CHOOSE_CLASS
        ui.menu_focus = Int32(0)
        ui.hover_class = Int32(0)
    elseif act_id == UI_ACT_LEAVE_TO_LOBBY
        st.mode = Int32(0)
        st.pending_class = Int32(0)
        ui.in_match_class_pick = Int32(0)
        ui.class_notice_timer = 0.0f0
        ui.paused = Int32(0)
        ui.had_pointer_lock = Int32(0)
        ui.scoreboard_open = Int32(0)
        ui.screen = UI_LOBBY
        ui.menu_focus = Int32(0)
        ui.lobby_countdown = ui.is_private == Int32(1) ? -1.0f0 : 10.0f0
        ui.vote_skip_done = Int32(0)
        snap_ui_clear_killfeed!(ui)
    elseif act_id == UI_ACT_SELECT_ROSTER
        ui.selected_roster = _clamp_i32(arg, Int32(0), Int32(7))
    elseif act_id == UI_ACT_SET_SCOREBOARD
        ui.scoreboard_open = arg != Int32(0) ? Int32(1) : Int32(0)
        if ui.scoreboard_open == Int32(1)
            snap_ui_sort_scoreboard!(ui, st)
        end
    elseif act_id == UI_ACT_SYNC_MATCH_END
        if ui.screen == UI_PLAYING && st.mode == Int32(2) && st.kc_active == Int32(0)
            ui.screen = UI_VICTORY
            ui.paused = Int32(0)
            ui.in_match_class_pick = Int32(0)
            ui.scoreboard_open = Int32(0)
            ui.menu_focus = Int32(0)
            ui.match_outcome = _compute_match_outcome(st)
            snap_ui_sort_scoreboard!(ui, st)
        end
    elseif act_id == UI_ACT_ENTER_ONLINE
        ui.is_private = Int32(0)
        ui.in_match_class_pick = Int32(0)
        ui.screen = UI_LOBBY
        ui.menu_focus = Int32(0)
        ui.lobby_countdown = 10.0f0
        ui.vote_skip_done = Int32(0)
        ui.score_limit = mode_default_score_limit(ui.mode_id)
        ui.bot_count = ui.mode_id == MODE_1V1 ? Int32(1) : SNAP_NUM_BOTS
        st.desired_bot_cap = Int32(-1)
        st.mp_human_count = Int32(1)
        snap_init_map!(st, ui.map_id, ui.mode_id)
    elseif act_id == UI_ACT_ENTER_PRIVATE
        ui.is_private = Int32(1)
        ui.in_match_class_pick = Int32(0)
        ui.screen = UI_LOBBY
        ui.menu_focus = Int32(0)
        ui.lobby_countdown = -1.0f0
        ui.vote_skip_done = Int32(0)
        ui.bot_count = Int32(0)
        st.desired_bot_cap = Int32(0)
        st.mp_human_count = Int32(1)
        snap_init_map!(st, ui.map_id, ui.mode_id)
        _apply_private_match_rules!(ui, st)
    elseif act_id == UI_ACT_SET_MAP
        new_m = arg < Int32(0) ? ((ui.map_id + Int32(1)) % Int32(3)) : _clamp_i32(arg, MAP_OILYARD, MAP_BONEYARD)
        ui.map_id = new_m
        snap_init_map!(st, ui.map_id, ui.mode_id)
        _apply_private_match_rules!(ui, st)
    elseif act_id == UI_ACT_SET_MODE
        new_g = arg < Int32(0) ? ((ui.mode_id + Int32(1)) % Int32(4)) : _clamp_i32(arg, MODE_FFA, MODE_1V1)
        ui.mode_id = new_g
        ui.score_limit = mode_default_score_limit(new_g)
        if ui.is_private == Int32(0)
            ui.bot_count = new_g == MODE_1V1 ? Int32(1) : SNAP_NUM_BOTS
        end
        snap_init_map!(st, ui.map_id, ui.mode_id)
        _apply_private_match_rules!(ui, st)
    elseif act_id == UI_ACT_VOTE_SKIP
        if ui.vote_skip_done == Int32(0)
            ui.vote_skip_done = Int32(1)
            ui.map_id = (ui.map_id + Int32(1)) % Int32(3)
            snap_init_map!(st, ui.map_id, ui.mode_id)
            if ui.is_private == Int32(0)
                ui.lobby_countdown = 10.0f0
            end
        end
    elseif act_id == UI_ACT_MENU_NAV
        if arg == Int32(0)
            # Enter / Activate focused menu item on EVERY screen strictly in Julia
            scr = ui.screen
            mf  = ui.menu_focus
            if scr == UI_TITLE
                ui.screen = UI_MAIN
                ui.menu_focus = Int32(0)
            elseif scr == UI_MAIN
                if mf == Int32(0)
                    snap_ui_action!(ui, st, UI_ACT_ENTER_ONLINE, Int32(0))
                elseif mf == Int32(1)
                    snap_ui_action!(ui, st, UI_ACT_ENTER_PRIVATE, Int32(0))
                elseif mf == Int32(2)
                    snap_ui_action!(ui, st, UI_ACT_OPEN_CLASS, Int32(0))
                elseif mf == Int32(3)
                    snap_ui_action!(ui, st, UI_ACT_OPEN_OPTIONS, Int32(0))
                else
                    snap_ui_action!(ui, st, UI_ACT_SET_SCREEN, UI_TITLE)
                end
            elseif scr == UI_LOBBY
                if mf == Int32(0)
                    snap_ui_action!(ui, st, UI_ACT_SET_SCREEN, UI_CHOOSE_CLASS)
                elseif mf == Int32(1)
                    snap_ui_action!(ui, st, UI_ACT_OPEN_CLASS, Int32(0))
                elseif mf == Int32(2)
                    snap_ui_action!(ui, st, UI_ACT_VOTE_SKIP, Int32(0))
                elseif mf == Int32(3)
                    snap_ui_action!(ui, st, UI_ACT_OPEN_OPTIONS, Int32(0))
                elseif mf == Int32(4)
                    snap_ui_action!(ui, st, UI_ACT_SET_SCREEN, UI_MAIN)
                elseif mf == Int32(5)
                    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(1))
                elseif mf == Int32(6)
                    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(2))
                end
            elseif scr == UI_CLASS
                if mf == Int32(0)
                    snap_ui_action!(ui, st, UI_ACT_CAC_SLOT, (ui.cac_slot + Int32(1)) % Int32(3))
                elseif mf == Int32(1)
                    snap_ui_action!(ui, st, UI_ACT_SET_PERK1, ui.perk1 == Int32(0) ? Int32(1) : Int32(0))
                elseif mf == Int32(2)
                    snap_ui_action!(ui, st, UI_ACT_SET_PERK2, ui.perk2 == Int32(0) ? Int32(1) : Int32(0))
                elseif mf == Int32(3)
                    snap_ui_action!(ui, st, UI_ACT_SET_PERK3, ui.perk3 == Int32(0) ? Int32(1) : Int32(0))
                else
                    snap_ui_action!(ui, st, UI_ACT_BACK, Int32(0))
                end
            elseif scr == UI_OPTIONS
                _step_option!(ui, ui.focused_opt, Int32(1))
            elseif scr == UI_CHOOSE_CLASS
                if mf == Int32(0)
                    snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, -(ui.cac_slot + Int32(1)))
                elseif mf == Int32(1)
                    snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, Int32(0))
                elseif mf == Int32(2)
                    snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, Int32(1))
                elseif mf == Int32(3)
                    snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, Int32(2))
                elseif ui.in_match_class_pick == Int32(0)
                    snap_ui_action!(ui, st, UI_ACT_OPEN_CLASS, Int32(0))
                end
            elseif scr == UI_PLAYING && ui.paused == Int32(1)
                if mf == Int32(0)
                    snap_ui_action!(ui, st, UI_ACT_RESUME, Int32(0))
                elseif mf == Int32(1)
                    snap_ui_action!(ui, st, UI_ACT_CHANGE_CLASS, Int32(0))
                elseif mf == Int32(2)
                    snap_ui_action!(ui, st, UI_ACT_PAUSE_OPTIONS, Int32(0))
                else
                    snap_ui_action!(ui, st, UI_ACT_LEAVE_TO_LOBBY, Int32(0))
                end
            elseif scr == UI_VICTORY
                if mf == Int32(0)
                    snap_ui_action!(ui, st, UI_ACT_LEAVE_TO_LOBBY, Int32(0))
                else
                    snap_ui_action!(ui, st, UI_ACT_SET_SCREEN, UI_MAIN)
                end
            end
        else
            cnt = _menu_item_count(ui)
            dir = arg > Int32(0) ? Int32(1) : Int32(-1)
            nf = mod(ui.menu_focus + dir, cnt)
            ui.menu_focus = nf
            if ui.screen == UI_OPTIONS
                ui.focused_opt = _clamp_i32(nf, OPT_SENSITIVITY, OPT_PERF)
            elseif ui.screen == UI_CHOOSE_CLASS && nf <= Int32(3)
                ui.hover_class = nf
            end
        end
    elseif act_id == UI_ACT_MENU_FOCUS
        cnt = _menu_item_count(ui)
        nf = _clamp_i32(arg, Int32(0), cnt - Int32(1))
        ui.menu_focus = nf
        if ui.screen == UI_OPTIONS
            ui.focused_opt = _clamp_i32(nf, OPT_SENSITIVITY, OPT_PERF)
        elseif ui.screen == UI_CHOOSE_CLASS && nf <= Int32(3)
            ui.hover_class = nf
        end
    elseif act_id == UI_ACT_HOVER_CLASS
        ui.hover_class = _clamp_i32(arg, Int32(0), Int32(3))
    elseif act_id == UI_ACT_SWAP_LOADOUT
        snap_swap_weapon!(st, arg)
    elseif act_id == UI_ACT_SET_BOT_COUNT
        bc = arg < Int32(0) ? ((ui.bot_count + Int32(1)) % (SNAP_NUM_BOTS + Int32(1))) : _clamp_i32(arg, Int32(0), SNAP_NUM_BOTS)
        ui.bot_count = bc
        st.desired_bot_cap = bc
        st.active_bot_count = bc
    elseif act_id == UI_ACT_SET_SCORE_LIMIT
        sl = _clamp_i32(arg, Int32(5), Int32(200))
        ui.score_limit = sl
        st.score_limit = sl
    elseif act_id == UI_ACT_SET_PERF_OVERLAY
        if arg < Int32(0)
            ui.perf_overlay = ui.perf_overlay == Int32(0) ? Int32(1) : Int32(0)
        else
            ui.perf_overlay = arg != Int32(0) ? Int32(1) : Int32(0)
        end
    elseif act_id == UI_ACT_PRIVATE_STEP
        # Pure-Julia Private Match stepper (+1/-1 map, +2/-2 mode, +3/-3 score limit +/-5, +4/-4 bot count wrap 0..6)
        if arg == Int32(1)
            ui.map_id = (ui.map_id + Int32(1)) % Int32(3)
            snap_init_map!(st, ui.map_id, ui.mode_id)
            _apply_private_match_rules!(ui, st)
        elseif arg == Int32(-1)
            ui.map_id = (ui.map_id + Int32(2)) % Int32(3)
            snap_init_map!(st, ui.map_id, ui.mode_id)
            _apply_private_match_rules!(ui, st)
        elseif arg == Int32(2)
            ui.mode_id = (ui.mode_id + Int32(1)) % Int32(4)
            ui.score_limit = mode_default_score_limit(ui.mode_id)
            if ui.is_private == Int32(0)
                ui.bot_count = ui.mode_id == MODE_1V1 ? Int32(1) : SNAP_NUM_BOTS
            end
            snap_init_map!(st, ui.map_id, ui.mode_id)
            _apply_private_match_rules!(ui, st)
        elseif arg == Int32(-2)
            ui.mode_id = (ui.mode_id + Int32(3)) % Int32(4)
            ui.score_limit = mode_default_score_limit(ui.mode_id)
            if ui.is_private == Int32(0)
                ui.bot_count = ui.mode_id == MODE_1V1 ? Int32(1) : SNAP_NUM_BOTS
            end
            snap_init_map!(st, ui.map_id, ui.mode_id)
            _apply_private_match_rules!(ui, st)
        elseif arg == Int32(3)
            ui.score_limit = _clamp_i32(ui.score_limit + Int32(5), Int32(5), Int32(200))
            st.score_limit = ui.score_limit
        elseif arg == Int32(-3)
            ui.score_limit = _clamp_i32(ui.score_limit - Int32(5), Int32(5), Int32(200))
            st.score_limit = ui.score_limit
        elseif arg == Int32(4)
            ui.bot_count = (ui.bot_count + Int32(1)) % (SNAP_NUM_BOTS + Int32(1))
            st.active_bot_count = ui.bot_count
            _apply_private_match_rules!(ui, st)
        elseif arg == Int32(-4)
            ui.bot_count = (ui.bot_count + SNAP_NUM_BOTS) % (SNAP_NUM_BOTS + Int32(1))
            st.active_bot_count = ui.bot_count
            _apply_private_match_rules!(ui, st)
        end
    elseif act_id == UI_ACT_CAC_SLOT
        s = _clamp_i32(arg, Int32(0), Int32(2))
        ui.cac_slot = s
        si = s + Int32(1)
        @inbounds begin
            ui.weapon = ui.slot_w[si]
            ui.perk1  = ui.slot_p1[si]
            ui.perk2  = ui.slot_p2[si]
            ui.perk3  = ui.slot_p3[si]
        end
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_TOGGLE_CONTROLS
        if ui.screen == UI_PLAYING && ui.paused == Int32(0)
            if arg < Int32(0)
                ui.controls_open = ui.controls_open == Int32(0) ? Int32(1) : Int32(0)
            else
                ui.controls_open = arg != Int32(0) ? Int32(1) : Int32(0)
            end
        else
            ui.controls_open = Int32(0)
        end
    end

    if ui.screen != UI_PLAYING || ui.paused != Int32(0)
        ui.controls_open = Int32(0)
        ui.ads_toggled = Int32(0)
    end

    return ui.screen
end

function snap_ui_tick!(ui::SnapUIState, st::SnapSimState, dt::Float64)::Nothing
    fdt = snap_clamp32(Float32(dt), 0.001f0, 0.05f0)

    # 1. Online Lobby countdown (10.0s -> 0.0s, auto-enters Choose Class at 0!)
    if ui.screen == UI_LOBBY && ui.is_private == Int32(0) && ui.lobby_countdown > 0.0f0
        nc = ui.lobby_countdown - fdt
        if nc <= 0.0f0
            ui.lobby_countdown = 0.0f0
            ui.screen = UI_CHOOSE_CLASS
            ui.menu_focus = Int32(0)
            ui.hover_class = Int32(0)
        else
            ui.lobby_countdown = nc
        end
    end

    if st.kc_active == Int32(1) && ui.paused != Int32(0)
        ui.paused = Int32(0)
    end

    # 2. Match end transition (after Final Killcam finishes and st.mode becomes 2)
    if ui.screen == UI_PLAYING && st.mode == Int32(2) && st.kc_active == Int32(0)
        ui.screen = UI_VICTORY
        ui.paused = Int32(0)
        ui.in_match_class_pick = Int32(0)
        ui.scoreboard_open = Int32(0)
        ui.menu_focus = Int32(0)
        ui.match_outcome = _compute_match_outcome(st)
        snap_ui_sort_scoreboard!(ui, st)
    end

    if ui.class_notice_timer > 0.0f0
        ui.class_notice_timer = ui.class_notice_timer > fdt ? ui.class_notice_timer - fdt : 0.0f0
    end

    # 3. Dynamic Score Popup, XP Accolades, Splash Queue & Callsign Slide-Down
    if st.ev_score_delta > Int32(0)
        ui.popup_timer = 1.25f0
        ui.popup_val = st.ev_score_delta
        ui.popup_acc_mask = st.ev_accolade_mask
    elseif st.ev_hit >= Int32(3)
        ui.popup_timer = 1.25f0
        ui.popup_val = st.ev_hit == Int32(4) ? Int32(100) : Int32(50)
        ui.popup_acc_mask = st.ev_accolade_mask
    elseif ui.popup_timer > 0.0f0
        ui.popup_timer = ui.popup_timer > fdt ? ui.popup_timer - fdt : 0.0f0
        if ui.popup_timer <= 0.0f0
            ui.popup_val = Int32(0)
            ui.popup_acc_mask = Int32(0)
        end
    end

    if ui.medal_timer > 0.0f0
        ui.medal_timer = ui.medal_timer > fdt ? ui.medal_timer - fdt : 0.0f0
        if ui.medal_timer <= 0.0f0
            ui.medal_id = Int32(0)
        end
    end
    if st.ev_medal > Int32(0)
        _push_splash!(ui, st.ev_medal)
    end
    if st.ev_streak == Int32(1) || st.ev_streak == Int32(3) || st.ev_streak == Int32(5)
        _push_splash!(ui, Int32(10) + st.ev_streak)
    elseif st.ev_streak == Int32(2) || st.ev_streak == Int32(4) || st.ev_streak == Int32(6)
        ui.cs_timer = 3.2f0
        ui.cs_caller_id = Int32(0)
        ui.cs_kind = st.ev_streak == Int32(2) ? Int32(1) : (st.ev_streak == Int32(4) ? Int32(2) : Int32(3))
    end
    if st.ev_dom_event >= Int32(21) && st.ev_dom_event <= Int32(23)
        _push_splash!(ui, Int32(25))
        ui.cs_timer = 2.6f0
        ui.cs_caller_id = st.ev_dom_event - Int32(20)
        ui.cs_kind = Int32(4)
    elseif st.ev_dom_event >= Int32(1) && st.ev_dom_event <= Int32(3)
        ui.cs_timer = 2.6f0
        ui.cs_caller_id = st.ev_dom_event
        ui.cs_kind = Int32(4)
    elseif st.ev_dom_event >= Int32(11) && st.ev_dom_event <= Int32(13)
        ui.cs_timer = 2.6f0
        ui.cs_caller_id = st.ev_dom_event - Int32(10)
        ui.cs_kind = Int32(5)
    end
    if st.mode == Int32(1) && st.kc_active == Int32(0)
        if st.match_time <= 60.0 && st.match_time > 30.0 && (ui.phase_flags & Int32(2)) == Int32(0)
            ui.phase_flags |= Int32(2)
            _push_splash!(ui, Int32(22)) # ONE MINUTE REMAINING
        elseif st.match_time <= 30.0 && st.match_time > 0.0 && (ui.phase_flags & Int32(4)) == Int32(0)
            ui.phase_flags |= Int32(4)
            _push_splash!(ui, Int32(23)) # 30 SECONDS REMAINING
        end
    end
    # Pop next queued splash once current finishes
    if ui.medal_timer <= 0.0f0 && ui.splash_q_cnt > Int32(0)
        @inbounds ui.medal_id = ui.splash_q_id[1]
        ui.medal_timer = 2.3f0
        qi = Int32(1)
        while qi < ui.splash_q_cnt
            @inbounds ui.splash_q_id[qi] = ui.splash_q_id[qi + Int32(1)]
            qi += Int32(1)
        end
        ui.splash_q_cnt -= Int32(1)
    end
    if ui.cs_timer > 0.0f0
        ui.cs_timer = ui.cs_timer > fdt ? ui.cs_timer - fdt : 0.0f0
        if ui.cs_timer <= 0.0f0
            ui.cs_kind = Int32(0)
        end
    end

    # Keep stance_req reset on death/respawn
    if st.respawn_timer > 0.0 || st.mode != Int32(1)
        ui.stance_req = STANCE_STAND
    end

    # 4. Compute ALL HUD fields strictly in Julia (zero HUD formulas in JS!)
    ads32 = Float32(st.ads)
    rk32  = Float32(st.recoil_kick)
    scoped = (st.weapon == WEAP_SNIPER && ads32 > 0.82f0)

    ui.hud_scope_on = scoped ? Int32(1) : Int32(0)
    holding_shift = (ui.in_btn_mask & IN_BTN_SPRINT) != Int32(0)
    ui.hud_breath_on = (st.kc_active == Int32(0) && scoped && holding_shift && st.breath_timer > 0.05 && st.breath_cooldown <= 0.0) ? Int32(1) : Int32(0)

    w_hip_base = st.weapon == WEAP_SNIPER ? 22.0f0 : (st.weapon == WEAP_SMG ? 8.5f0 : (st.weapon == WEAP_DEAGLE ? 10.0f0 : 12.0f0))
    steady_mul = st.perk3 == Int32(0) ? 0.65f0 : 1.0f0
    hspd_xh = sqrt(Float32(st.vx * st.vx + st.vz * st.vz))
    air_xh = st.grounded == Int32(0) ? 8.0f0 : 0.0f0
    raw_gap = (w_hip_base * (1.0f0 - ads32 * 0.55f0) + hspd_xh * 1.15f0 + air_xh) * steady_mul + rk32 * 14.0f0 - Float32(st.stance) * 2.2f0
    ui.hud_xhair_gap   = snap_max32(5.0f0, floor(raw_gap + 0.5f0))
    hide_xhair = scoped || st.sprinting == Int32(1) || st.reload_timer > 0.0 || st.weap_swap_timer > 0.0f0 || st.respawn_timer > 0.0 || st.mantle_t > 0.0 || st.on_ladder == Int32(1) || st.melee_timer > 0.0f0
    ui.hud_xhair_alpha = hide_xhair ? 0.0f0 : snap_max32(0.0f0, 1.0f0 - ads32 * 1.15f0)

    if st.mode == Int32(1) && st.kc_active == Int32(0)
        hp_vig = snap_max32(0.0f0, (75.0f0 - Float32(st.hp)) / 75.0f0) * 0.78f0
        hurt_vig = Float32(st.hurt_flash) * 1.15f0
        ui.hud_vignette_alpha = snap_min32(0.92f0, snap_max32(hp_vig, hurt_vig))
        ui.hud_stun_alpha = snap_clamp32(st.player_stun_t / 2.2f0, 0.0f0, 1.0f0)
    else
        ui.hud_vignette_alpha = 0.0f0
        ui.hud_stun_alpha = 0.0f0
    end

    widx = Int(st.weapon) + 1
    mag = (widx >= 1 && widx <= length(st.ammo_mag)) ? (@inbounds st.ammo_mag[widx]) : Int32(0)
    res = (widx >= 1 && widx <= length(st.ammo_res)) ? (@inbounds st.ammo_res[widx]) : Int32(0)
    mcap = weap_mag_cap(st.weapon)
    low_t = unsafe_trunc(Int32, floor(Float32(mcap) * 0.2f0))
    if low_t < Int32(2)
        low_t = Int32(2)
    end
    ui.hud_low_ammo = mag <= low_t ? Int32(1) : Int32(0)
    if st.reload_timer <= 0.0 && st.respawn_timer <= 0.0 && st.kc_active == Int32(0)
        if mag == Int32(0) && res == Int32(0)
            ui.hud_reload_prompt = Int32(3) # NO AMMO
        elseif mag <= low_t && res == Int32(0)
            ui.hud_reload_prompt = Int32(2) # LOW AMMO
        elseif mag <= low_t && res > Int32(0)
            ui.hud_reload_prompt = Int32(1) # RELOAD [R]
        else
            ui.hud_reload_prompt = Int32(0)
        end
    else
        ui.hud_reload_prompt = Int32(0)
    end

    # Match status & bars (FFA, 1v1, TDM, Domination)
    slim = st.score_limit > Int32(0) ? Float32(st.score_limit) : 30.0f0
    my_sc = Int32(0)
    en_sc = Int32(0)
    if st.mode_id == MODE_TDM || st.mode_id == MODE_DOM
        my_sc = st.player_team == Int32(1) ? st.team_score_a : st.team_score_b
        en_sc = st.player_team == Int32(1) ? st.team_score_b : st.team_score_a
    else
        my_sc = st.kills
        bot_lim = st.active_bot_count < Int32(0) ? Int32(0) : (st.active_bot_count > SNAP_NUM_BOTS ? SNAP_NUM_BOTS : st.active_bot_count)
        b = Int32(1)
        while b <= bot_lim
            @inbounds bk = st.bot_kills[b]
            if bk > en_sc
                en_sc = bk
            end
            b += Int32(1)
        end
        r = Int32(1)
        while r <= MAX_REMOTES
            @inbounds if st.rem_active[r] == Int32(1) && st.rem_kills[r] > en_sc
                en_sc = st.rem_kills[r]
            end
            r += Int32(1)
        end
    end
    ui.hud_status_code = my_sc > en_sc ? Int32(1) : (my_sc < en_sc ? Int32(-1) : Int32(0))
    ui.hud_my_bar_pct  = snap_clamp32((Float32(my_sc) / slim) * 100.0f0, 0.0f0, 100.0f0)
    ui.hud_en_bar_pct  = snap_clamp32((Float32(en_sc) / slim) * 100.0f0, 0.0f0, 100.0f0)

    d_safe = st.deaths > Int32(0) ? st.deaths : Int32(1)
    ui.hud_kd_x100 = unsafe_trunc(Int32, floor(Float32(st.kills) / Float32(d_safe) * 100.0f0 + 0.5f0))

    ui.hud_streak_uav     = st.uav_timer > 0.0 ? Int32(2) : (st.uav_ready == Int32(1) ? Int32(1) : Int32(0))
    ui.hud_streak_strike  = (st.strike_timer > 0.0 || st.strike_blasts_left > Int32(0)) ? Int32(2) : (st.strike_ready == Int32(1) ? Int32(1) : Int32(0))
    ui.hud_streak_harrier = st.harrier_timer > 0.0f0 ? Int32(2) : (st.streak_harrier_ready == Int32(1) ? Int32(1) : Int32(0))
    ui.hud_killcam_on     = st.kc_active == Int32(1) ? Int32(1) : Int32(0)

    # 5. Persistent 4-slot killfeed ring buffer decay (6.0s TTL) + ingest from SnapSim
    w_idx = Int32(0)
    r_idx = Int32(1)
    cur_kf = ui.kf_count
    while r_idx <= cur_kf
        @inbounds new_age = ui.kf_age[r_idx] + fdt
        if new_age < SNAP_UI_KF_TTL
            w_idx += Int32(1)
            @inbounds begin
                if w_idx != r_idx
                    ui.kf_killer[w_idx] = ui.kf_killer[r_idx]
                    ui.kf_victim[w_idx] = ui.kf_victim[r_idx]
                    ui.kf_weap[w_idx]   = ui.kf_weap[r_idx]
                    ui.kf_hs[w_idx]     = ui.kf_hs[r_idx]
                end
                ui.kf_age[w_idx] = new_age
            end
        end
        r_idx += Int32(1)
    end
    ui.kf_count = w_idx

    ev_kfc = st.ev_kf_count
    if ev_kfc > SNAP_KF_SLOTS
        ev_kfc = SNAP_KF_SLOTS
    end
    ki = Int32(1)
    while ki <= ev_kfc
        @inbounds snap_ui_push_killfeed!(ui, st.ev_kf_killer[ki], st.ev_kf_victim[ki], st.ev_kf_weap[ki], st.ev_kf_head[ki])
        ki += Int32(1)
    end

    # Keep scoreboard scores & order live whenever scoreboard or Victory screen is visible
    if ui.scoreboard_open == Int32(1) || ui.screen == UI_VICTORY
        snap_ui_sort_scoreboard!(ui, st)
    end

    return nothing
end

function snap_ui_process_input!(
    ui::SnapUIState,
    st::SnapSimState,
    mouse_dx::Float64,
    mouse_dy::Float64,
    pad_lx::Float64,
    pad_ly::Float64,
    pad_rx::Float64,
    pad_ry::Float64,
    pad_btns::Int32,
    key_mask::Int32,
    extra_mask::Int32,
    wheel_delta::Float64,
    dt::Float64,
)::Tuple{Float64, Float64, Float64, Float64, Int32, Int32, Int32}
    fdt = snap_clamp(dt, 0.001, 0.05)

    eff_extra = extra_mask | ui.pending_extra_mask
    ui.pending_extra_mask = Int32(0)
    key_edge = key_mask & (~ui.prev_key_mask)
    pad_edge = pad_btns & (~ui.prev_pad_btns)
    ext_edge = eff_extra & (~ui.prev_extra_mask)
    ui.prev_key_mask   = key_mask
    ui.prev_pad_btns   = pad_btns
    ui.prev_extra_mask = eff_extra

    # Gamepad Start button toggles Pause in live match (blocked during Final Killcam)
    if (pad_edge & PAD_BTN_START) != Int32(0) && ui.screen == UI_PLAYING && st.mode == Int32(1) && st.kc_active == Int32(0)
        ui.paused = ui.paused == Int32(0) ? Int32(1) : Int32(0)
        ui.menu_focus = Int32(0)
    end

    pad_lx_dz = _pad_deadzone(pad_lx)
    pad_ly_dz = _pad_deadzone(pad_ly)
    pad_rx_dz = _pad_deadzone(pad_rx)
    pad_ry_dz = _pad_deadzone(pad_ry)
    pad_on = ((pad_btns & PAD_BTN_CONNECTED) != Int32(0)) ||
        (pad_lx_dz != 0.0) || (pad_ly_dz != 0.0) || (pad_rx_dz != 0.0) || (pad_ry_dz != 0.0) ||
        (pad_btns != Int32(0))
    ui.in_pad_active = pad_on ? Int32(1) : Int32(0)

    live = (ui.screen == UI_PLAYING && ui.paused == Int32(0))
    if !live
        ui.ads_toggled = Int32(0)
        ui.in_fwd = 0.0
        ui.in_right = 0.0
        ui.in_dyaw = 0.0
        ui.in_dpitch = 0.0
        ui.in_btn_mask = Int32(0)
        ui.in_stance = ui.stance_req
        ui.in_req_weapon = Int32(-1)
        ui.in_req_streak = Int32(0)
        ui.in_btn_extra = Int32(0)
        return (0.0, 0.0, 0.0, 0.0, Int32(0), ui.stance_req, Int32(0))
    end

    # Movement axes (keyboard + deadzoned left stick)
    fwd = -pad_ly_dz +
        ((key_mask & KEY_MASK_FWD) != Int32(0) ? 1.0 : 0.0) -
        ((key_mask & KEY_MASK_BACK) != Int32(0) ? 1.0 : 0.0)
    right = pad_lx_dz +
        ((key_mask & KEY_MASK_RIGHT) != Int32(0) ? 1.0 : 0.0) -
        ((key_mask & KEY_MASK_LEFT) != Int32(0) ? 1.0 : 0.0)
    fwd   = snap_clamp(fwd, -1.0, 1.0)
    right = snap_clamp(right, -1.0, 1.0)

    # Core action buttons + F-key ADS toggle (trackpad-friendly!)
    b_jump   = ((key_mask & KEY_MASK_JUMP) != Int32(0) || (pad_btns & PAD_BTN_A) != Int32(0)) ? Int32(1) : Int32(0)
    b_sprint = ((key_mask & KEY_MASK_SPRINT) != Int32(0) || (pad_btns & PAD_BTN_L3) != Int32(0)) ? Int32(1) : Int32(0)
    b_fire   = ((key_mask & KEY_MASK_FIRE) != Int32(0) || (pad_btns & PAD_BTN_RT) != Int32(0)) ? Int32(1) : Int32(0)
    b_reload = ((key_mask & KEY_MASK_RELOAD) != Int32(0) || (pad_btns & PAD_BTN_X) != Int32(0)) ? Int32(1) : Int32(0)

    # Button layout: Default (0) vs Tactical (1) swaps Crouch and Melee on BOTH keyboard & gamepad!
    crouch_edge = false
    melee_edge  = false
    if ui.button_layout == Int32(1)
        crouch_edge = ((ext_edge & BTN_EXTRA_MELEE) != Int32(0)) || ((pad_edge & PAD_BTN_R3) != Int32(0))
        melee_edge  = ((key_edge & KEY_MASK_CROUCH) != Int32(0)) || ((pad_edge & PAD_BTN_B) != Int32(0))
    else
        crouch_edge = ((key_edge & KEY_MASK_CROUCH) != Int32(0)) || ((pad_edge & PAD_BTN_B) != Int32(0))
        melee_edge  = ((ext_edge & BTN_EXTRA_MELEE) != Int32(0)) || ((pad_edge & PAD_BTN_R3) != Int32(0))
    end

    if (key_edge & KEY_MASK_ADS_TOGGLE) != Int32(0)
        ui.ads_toggled = ui.ads_toggled == Int32(0) ? Int32(1) : Int32(0)
    end
    hold_ads = ((key_mask & KEY_MASK_ADS) != Int32(0)) || ((pad_btns & PAD_BTN_LT) != Int32(0))
    sprint_edge = ((key_edge & KEY_MASK_SPRINT) != Int32(0)) || ((pad_edge & PAD_BTN_L3) != Int32(0))
    if hold_ads || st.respawn_timer > 0.0 || b_reload != Int32(0) || st.reload_timer > 0.0 ||
       ((sprint_edge || st.sprinting == Int32(1)) && fwd > 0.35 && st.weapon != WEAP_SNIPER) ||
       (key_edge & (KEY_MASK_WEAP1 | KEY_MASK_WEAP2)) != Int32(0) ||
       wheel_delta != 0.0 || (ext_edge & BTN_EXTRA_SWAP) != Int32(0) || melee_edge ||
       st.weap_swap_timer > 0.0f0
        ui.ads_toggled = Int32(0)
    end
    b_ads = (hold_ads || ui.ads_toggled == Int32(1)) ? Int32(1) : Int32(0)

    btn_mask = (b_jump != Int32(0) ? IN_BTN_JUMP : Int32(0)) |
               (b_sprint != Int32(0) ? IN_BTN_SPRINT : Int32(0)) |
               (b_fire != Int32(0) ? IN_BTN_FIRE : Int32(0)) |
               (b_ads != Int32(0) ? IN_BTN_ADS : Int32(0)) |
               (b_reload != Int32(0) ? IN_BTN_RELOAD : Int32(0))
    prone_edge = (key_edge & KEY_MASK_PRONE) != Int32(0)

    # Stance toggle + auto-stand on sprint/jump (respecting SnapSim overhead ceiling check!)
    cur_s = ui.stance_req
    if st.respawn_timer > 0.0
        cur_s = STANCE_STAND
    else
        if crouch_edge
            if cur_s == STANCE_CROUCH
                if !_has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
                    cur_s = STANCE_STAND
                end
            elseif cur_s == STANCE_PRONE
                if !_has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_CROUCH_H)
                    cur_s = STANCE_CROUCH
                end
            else
                cur_s = STANCE_CROUCH
            end
        elseif prone_edge
            if cur_s == STANCE_PRONE
                if !_has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
                    cur_s = STANCE_STAND
                elseif !_has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_CROUCH_H)
                    cur_s = STANCE_CROUCH
                end
            else
                cur_s = STANCE_PRONE
            end
        end
        want_stand_spr = (sprint_edge && fwd > 0.35 && b_ads == Int32(0) && !crouch_edge && !prone_edge)
        if (b_jump == Int32(1) || want_stand_spr) && cur_s != STANCE_STAND
            if !_has_overhead_ceiling(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
                cur_s = STANCE_STAND
            end
        end
    end
    ui.stance_req = cur_s

    # Look scaling: zoom-matched ADS sensitivity (0.24x scoped Intervention, smooth 1.0->0.55x AR/SMG/Deagle) + framerate-independent aim assist
    ads_mul = if st.weapon == WEAP_SNIPER && st.ads > 0.82
        0.24
    elseif st.weapon == WEAP_SNIPER
        1.0 - 0.45 * st.ads
    else
        1.0 - 0.45 * st.ads
    end
    stun_turn = st.player_stun_t > 0.0f0 ? 0.38 : 1.0
    m_scale = snap_ui_mouse_scale(ui) * ads_mul * stun_turn
    p_speed = snap_ui_pad_speed(ui) * ads_mul * stun_turn
    inv_s   = ui.look_inversion == Int32(1) ? -1.0 : 1.0

    dyaw   = mouse_dx * m_scale + pad_rx_dz * p_speed * fdt
    dpitch = (-mouse_dy * m_scale - pad_ry_dz * p_speed * fdt) * inv_s

    if pad_on && st.mode == Int32(1)
        aa_str = 1.0 - exp(-5.3 * fdt)
        aa_yaw, aa_pitch = snap_aim_assist_pull(st, aa_str)
        dyaw   += aa_yaw
        dpitch += aa_pitch
    end

    # Extra combat actions (melee, frag, stun, weapon swap, Harrier) + direct weapon/wheel wrap
    out_extra = Int32(0)
    if melee_edge
        out_extra |= BTN_EXTRA_MELEE
    end
    if ((ext_edge & BTN_EXTRA_FRAG) != Int32(0)) || ((pad_edge & PAD_BTN_RB) != Int32(0))
        out_extra |= BTN_EXTRA_FRAG
    end
    if ((ext_edge & BTN_EXTRA_STUN) != Int32(0)) || ((pad_edge & PAD_BTN_LB) != Int32(0))
        out_extra |= BTN_EXTRA_STUN
    end
    if ((ext_edge & BTN_EXTRA_SWAP) != Int32(0)) || ((pad_edge & PAD_BTN_Y) != Int32(0))
        out_extra |= BTN_EXTRA_SWAP
    end
    if (ext_edge & BTN_EXTRA_HARRIER) != Int32(0)
        out_extra |= BTN_EXTRA_HARRIER
    end

    # Authentic MW2 Class Loadout Integrity: Digit1 = Primary, Digit2 = Secondary (Deagle),
    # Q / Mouse Wheel = toggle Primary <-> Secondary via BTN_EXTRA_SWAP (Digit3/Digit4 never hijack class weapons!)
    req_weap = Int32(-1)
    if (key_edge & KEY_MASK_WEAP1) != Int32(0)
        req_weap = st.class_primary
    elseif (key_edge & KEY_MASK_WEAP2) != Int32(0)
        req_weap = st.class_secondary
    elseif wheel_delta != 0.0
        out_extra |= BTN_EXTRA_SWAP
    end

    req_streak = Int32(0)
    if (key_edge & KEY_MASK_STREAK1) != Int32(0)
        req_streak = Int32(1)
    elseif (key_edge & KEY_MASK_STREAK2) != Int32(0)
        req_streak = Int32(2)
    elseif (key_edge & KEY_MASK_STREAK3) != Int32(0)
        out_extra |= BTN_EXTRA_HARRIER
    elseif (pad_edge & PAD_BTN_DPAD_UP) != Int32(0)
        if st.streak_harrier_ready == Int32(1)
            out_extra |= BTN_EXTRA_HARRIER
        elseif st.strike_ready == Int32(1)
            req_streak = Int32(2)
        elseif st.uav_ready == Int32(1)
            req_streak = Int32(1)
        end
    end

    ui.in_fwd        = fwd
    ui.in_right      = right
    ui.in_dyaw       = dyaw
    ui.in_dpitch     = dpitch
    ui.in_btn_mask   = btn_mask
    ui.in_stance     = cur_s
    ui.in_req_weapon = req_weap
    ui.in_req_streak = req_streak
    ui.in_btn_extra  = out_extra

    return (fwd, right, dyaw, dpitch, btn_mask, cur_s, out_extra)
end

# Pure-Julia keyboard navigation & shortcut router (zero menu/screen key routing in JS!)
# kid: 1=Enter, 2=Space, 3=Escape, 4=ArrowUp, 5=ArrowDown, 6=ArrowLeft, 7=ArrowRight,
#      8=Tab, 9=KeyP, 10=KeyH, 11=KeyV, 12=KeyG, 13=KeyE, 14=KeyQ
# Returns bitmask: bit0=preventDefault, bit1=select sfx, bit2=hover sfx
function snap_ui_key_event!(
    ui::SnapUIState,
    st::SnapSimState,
    kid::Int32,
    down::Int32,
    locked::Int32,
)::Int32
    if down == Int32(0)
        if kid == Int32(8)
            snap_ui_action!(ui, st, UI_ACT_SET_SCOREBOARD, Int32(0))
            return Int32(1)
        end
        return Int32(0)
    end

    scr = ui.screen
    if scr == UI_TITLE && (kid == Int32(1) || kid == Int32(2))
        snap_ui_action!(ui, st, UI_ACT_SET_SCREEN, UI_MAIN)
        return Int32(3)
    end
    if kid == Int32(3) && (scr == UI_CLASS || scr == UI_OPTIONS || scr == UI_CHOOSE_CLASS || scr == UI_LOBBY || scr == UI_VICTORY)
        snap_ui_action!(ui, st, UI_ACT_BACK, Int32(0))
        return Int32(3)
    end
    if scr == UI_OPTIONS && (kid == Int32(6) || kid == Int32(7))
        snap_ui_action!(ui, st, kid == Int32(6) ? UI_ACT_OPT_PREV : UI_ACT_OPT_NEXT, ui.focused_opt)
        return Int32(3)
    end
    if (scr != UI_PLAYING || ui.paused == Int32(1)) && scr != UI_TITLE && (kid == Int32(4) || kid == Int32(5) || kid == Int32(1))
        arg = kid == Int32(1) ? Int32(0) : (kid == Int32(5) ? Int32(1) : Int32(-1))
        snap_ui_action!(ui, st, UI_ACT_MENU_NAV, arg)
        return kid == Int32(1) ? Int32(3) : Int32(5)
    end
    if kid == Int32(8) && scr == UI_PLAYING && ui.paused == Int32(0) && st.kc_active == Int32(0)
        snap_ui_action!(ui, st, UI_ACT_SET_SCOREBOARD, Int32(1))
        return Int32(1)
    end
    if scr == UI_PLAYING && (kid == Int32(9) || (kid == Int32(3) && locked == Int32(0)))
        snap_ui_action!(ui, st, UI_ACT_TOGGLE_PAUSE, Int32(0))
        return Int32(1)
    end
    if scr == UI_PLAYING && ui.paused == Int32(0)
        if kid == Int32(10)
            snap_ui_action!(ui, st, UI_ACT_TOGGLE_CONTROLS, Int32(-1))
            return Int32(3)
        elseif kid == Int32(11)
            ui.pending_extra_mask |= BTN_EXTRA_MELEE
        elseif kid == Int32(12)
            ui.pending_extra_mask |= BTN_EXTRA_FRAG
        elseif kid == Int32(13)
            ui.pending_extra_mask |= BTN_EXTRA_STUN
        elseif kid == Int32(14)
            ui.pending_extra_mask |= BTN_EXTRA_SWAP
        end
    end
    return Int32(0)
end

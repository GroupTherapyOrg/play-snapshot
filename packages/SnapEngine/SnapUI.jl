# SnapUI.jl (SnapEngine) - Pure-Julia MW2 Menu, Options, Create-a-Class, Pause & Scoreboard State Machine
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

# Action IDs for snap_ui_action!
const UI_ACT_SET_SCREEN     = Int32(1)
const UI_ACT_BACK           = Int32(2)
const UI_ACT_OPEN_CLASS     = Int32(3)
const UI_ACT_OPEN_OPTIONS   = Int32(4)
const UI_ACT_SET_WEAPON     = Int32(5)
const UI_ACT_SET_PERK1      = Int32(6)
const UI_ACT_SET_PERK2      = Int32(7)
const UI_ACT_SET_PERK3      = Int32(8)
const UI_ACT_OPT_NEXT       = Int32(9)
const UI_ACT_OPT_PREV       = Int32(10)
const UI_ACT_OPT_FOCUS      = Int32(11)
const UI_ACT_LAUNCH_MATCH   = Int32(12)
const UI_ACT_LAUNCH_SNIPER  = Int32(13)
const UI_ACT_TOGGLE_PAUSE   = Int32(14)
const UI_ACT_RESUME         = Int32(15)
const UI_ACT_POINTER_LOCK   = Int32(16)
const UI_ACT_CHANGE_CLASS   = Int32(17)
const UI_ACT_LEAVE_TO_LOBBY = Int32(18)
const UI_ACT_PAUSE_OPTIONS  = Int32(19)
const UI_ACT_SELECT_ROSTER  = Int32(20)
const UI_ACT_SET_SCOREBOARD = Int32(21)
const UI_ACT_SYNC_MATCH_END = Int32(22)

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
end

@inline function _clamp_i32(x::Int32, lo::Int32, hi::Int32)::Int32
    return x < lo ? lo : (x > hi ? hi : x)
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
    sb_ord = Int32[Int32(0), Int32(1), Int32(2), Int32(3), Int32(4), Int32(5), Int32(6)]
    sb_sc  = zeros(Int32, 7)
    ui = SnapUIState(
        UI_TITLE, UI_MAIN, Int32(0), Int32(0), Int32(0),
        WEAP_CARBINE, Int32(0), Int32(0), Int32(0),
        Int32(2), Int32(0), Int32(0), Int32(1), Int32(8), Int32(0),
        Int32(0),
        Int32(52), Int32(74), Int32(78), Int32(76), Int32(82),
        Int32(18), Int32(0), Int32(8), Int32(0), Int32(6),
        sb_ord, sb_sc,
    )
    snap_ui_recompute_stats!(ui)
    return ui
end

function snap_ui_sort_scoreboard!(ui::SnapUIState, st::SnapSimState)::Nothing
    @inbounds begin
        ui.sb_order[1]  = Int32(0)
        ui.sb_scores[1] = st.score
        b = Int32(1)
        while b <= SNAP_NUM_BOTS
            ui.sb_order[b + Int32(1)]  = b
            ui.sb_scores[b + Int32(1)] = st.bot_kills[b] * Int32(50)
            b += Int32(1)
        end

        # In-place insertion sort descending by score (player / lower index wins ties)
        i = Int32(2)
        while i <= Int32(7)
            key_id = ui.sb_order[i]
            key_sc = ui.sb_scores[i]
            j = i - Int32(1)
            while j >= Int32(1) && (ui.sb_scores[j] < key_sc || (ui.sb_scores[j] == key_sc && ui.sb_order[j] > key_id))
                ui.sb_order[j + Int32(1)]  = ui.sb_order[j]
                ui.sb_scores[j + Int32(1)] = ui.sb_scores[j]
                j -= Int32(1)
            end
            ui.sb_order[j + Int32(1)]  = key_id
            ui.sb_scores[j + Int32(1)] = key_sc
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
    ui.focused_opt = _clamp_i32(opt_id, OPT_SENSITIVITY, OPT_VOLUME)
    if opt_id == OPT_SENSITIVITY
        ui.sensitivity = _clamp_i32(ui.sensitivity + dir, Int32(1), Int32(10))
    elseif opt_id == OPT_BUTTON_LAYOUT
        ui.button_layout = ui.button_layout == Int32(0) ? Int32(1) : Int32(0)
    elseif opt_id == OPT_INVERSION
        ui.look_inversion = ui.look_inversion == Int32(0) ? Int32(1) : Int32(0)
    elseif opt_id == OPT_VIBRATION
        ui.vibration = ui.vibration == Int32(0) ? Int32(1) : Int32(0)
    elseif opt_id == OPT_VOLUME
        ui.volume = _clamp_i32(ui.volume + dir, Int32(0), Int32(10))
    end
    return nothing
end

function snap_ui_action!(ui::SnapUIState, st::SnapSimState, act_id::Int32, arg::Int32)::Int32
    if act_id == UI_ACT_SET_SCREEN
        next_s = _clamp_i32(arg, UI_TITLE, UI_VICTORY)
        ui.screen = next_s
        if next_s != UI_PLAYING
            ui.paused = Int32(0)
            ui.scoreboard_open = Int32(0)
        end
        if next_s == UI_CLASS
            snap_ui_recompute_stats!(ui)
        elseif next_s == UI_VICTORY
            snap_ui_sort_scoreboard!(ui, st)
        end
    elseif act_id == UI_ACT_BACK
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
            ui.screen = UI_LOBBY
        elseif ui.screen == UI_PLAYING && st.mode == Int32(1)
            ui.paused = ui.paused == Int32(0) ? Int32(1) : Int32(0)
        end
    elseif act_id == UI_ACT_OPEN_CLASS
        ui.prev_screen = ui.screen
        ui.screen = UI_CLASS
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_OPEN_OPTIONS
        ui.prev_screen = ui.screen
        ui.screen = UI_OPTIONS
    elseif act_id == UI_ACT_PAUSE_OPTIONS
        ui.prev_screen = UI_PLAYING
        ui.paused = Int32(1)
        ui.screen = UI_OPTIONS
    elseif act_id == UI_ACT_SET_WEAPON
        ui.weapon = _clamp_i32(arg, Int32(0), Int32(2))
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_SET_PERK1
        ui.perk1 = _clamp_i32(arg, Int32(0), Int32(1))
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_SET_PERK2
        ui.perk2 = _clamp_i32(arg, Int32(0), Int32(1))
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_SET_PERK3
        ui.perk3 = _clamp_i32(arg, Int32(0), Int32(1))
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
    elseif act_id == UI_ACT_OPT_NEXT
        _step_option!(ui, arg, Int32(1))
    elseif act_id == UI_ACT_OPT_PREV
        _step_option!(ui, arg, Int32(-1))
    elseif act_id == UI_ACT_OPT_FOCUS
        ui.focused_opt = _clamp_i32(arg, OPT_SENSITIVITY, OPT_VOLUME)
    elseif act_id == UI_ACT_LAUNCH_MATCH
        if arg >= Int32(0) && arg <= Int32(2)
            ui.weapon = arg
        end
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
        snap_start_match!(st, ui.weapon)
        ui.screen = UI_PLAYING
        ui.paused = Int32(0)
        ui.had_pointer_lock = Int32(0)
        ui.scoreboard_open = Int32(0)
    elseif act_id == UI_ACT_LAUNCH_SNIPER
        ui.perk1 = Int32(0)
        ui.weapon = WEAP_SNIPER
        snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
        snap_ui_recompute_stats!(ui)
        snap_start_match!(st, ui.weapon)
        ui.screen = UI_PLAYING
        ui.paused = Int32(0)
        ui.had_pointer_lock = Int32(0)
        ui.scoreboard_open = Int32(0)
    elseif act_id == UI_ACT_TOGGLE_PAUSE
        if ui.screen == UI_PLAYING && st.mode == Int32(1)
            ui.paused = ui.paused == Int32(0) ? Int32(1) : Int32(0)
        end
    elseif act_id == UI_ACT_RESUME
        ui.paused = Int32(0)
    elseif act_id == UI_ACT_POINTER_LOCK
        if arg != Int32(0)
            ui.had_pointer_lock = Int32(1)
            ui.paused = Int32(0)
        else
            # Only auto-pause on pointer-lock exit if pointer lock was previously acquired.
            # Prevents headless / non-pointer-lock environments from ever getting trapped in Pause.
            if ui.screen == UI_PLAYING && st.mode == Int32(1) && ui.had_pointer_lock == Int32(1)
                ui.paused = Int32(1)
            end
        end
    elseif act_id == UI_ACT_CHANGE_CLASS
        ui.paused = Int32(0)
        ui.had_pointer_lock = Int32(0)
        ui.scoreboard_open = Int32(0)
        ui.screen = UI_CHOOSE_CLASS
    elseif act_id == UI_ACT_LEAVE_TO_LOBBY
        st.mode = Int32(0)
        ui.paused = Int32(0)
        ui.had_pointer_lock = Int32(0)
        ui.scoreboard_open = Int32(0)
        ui.screen = UI_LOBBY
    elseif act_id == UI_ACT_SELECT_ROSTER
        ui.selected_roster = _clamp_i32(arg, Int32(0), Int32(6))
    elseif act_id == UI_ACT_SET_SCOREBOARD
        ui.scoreboard_open = arg != Int32(0) ? Int32(1) : Int32(0)
        if ui.scoreboard_open == Int32(1)
            snap_ui_sort_scoreboard!(ui, st)
        end
    elseif act_id == UI_ACT_SYNC_MATCH_END
        if ui.screen == UI_PLAYING && st.mode == Int32(2)
            ui.screen = UI_VICTORY
            ui.paused = Int32(0)
            ui.scoreboard_open = Int32(0)
            snap_ui_sort_scoreboard!(ui, st)
        end
    end

    return ui.screen
end

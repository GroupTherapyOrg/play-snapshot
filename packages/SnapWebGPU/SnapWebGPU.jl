# SnapWebGPU.jl - Pure-Julia WasmGC Zero-Copy Linear Memory Bridge + Thin WebGPU 4x MSAA / Multiplayer FFI
# ALL physics, gunplay, AI, 4x4 matrix math, camera springs, particles, killstreaks, HUD formulas,
# input processing, radar projection, and menu/options/pause/scoreboard state run in compiled Julia Wasm.
# JavaScript in _snap_runtime_js() is strictly the irreducible browser API FFI shim (<= 550 LOC).

function _snap_phase2_exprs(analysis, _sig_idx, _island_mod)
    if !occursin("data-snap-arena", analysis.html)
        return (Expr[], Expr[])
    end

    sig_sync_stmts = if length(analysis.signals) >= 18
        Expr[
            :(_STATE.s_0 = ui.screen),
            :(_STATE.s_1 = ui.paused),
            :(_STATE.s_2 = ui.weapon),
            :(_STATE.s_3 = ui.perk1),
            :(_STATE.s_4 = ui.perk2),
            :(_STATE.s_5 = ui.perk3),
            :(_STATE.s_6 = ui.map_id),
            :(_STATE.s_7 = ui.mode_id),
            :(_STATE.s_8 = ui.is_private),
            :(_STATE.s_9 = ui.sensitivity),
            :(_STATE.s_10 = ui.button_layout),
            :(_STATE.s_11 = ui.look_inversion),
            :(_STATE.s_12 = ui.vibration),
            :(_STATE.s_13 = ui.volume),
            :(_STATE.s_14 = ui.perf_overlay),
            :(_STATE.s_15 = ui.focused_opt),
            :(_STATE.s_16 = ui.selected_roster),
            :(_STATE.s_17 = ui.hover_class),
        ]
    else
        Expr[]
    end

    p2 = Expr[
        quote
            const _MEM_HEADER_OFF    = Int32(0)      # 512 B (128 x 32-bit)
            const _MEM_UI_OFF        = Int32(512)    # 256 B (64 x 32-bit)
            const _MEM_POST_UNI_OFF  = Int32(768)    # 16 B  (4 f32)
            const _MEM_UNI_OFF       = Int32(1024)   # 256 B (64 f32)
            const _MEM_MESH_UNI_OFF  = Int32(1280)   # 16384 B (64 * 64 f32)
            const _MEM_MESH_META_OFF = Int32(17664)  # 768 B (64 * 3 i32)
            const _MEM_INST_OFF      = Int32(18432)  # 49152 B (1024 * 12 f32)
            const _MEM_WISP_OFF      = Int32(67584)  # 2048 B (64 * 8 f32)
            const _MEM_VM_INST_OFF   = Int32(69632)  # 7680 B (160 * 12 f32)
            const _MEM_RADAR_OFF     = Int32(77312)  # 768 B (32 * 6 f32)
            const _MEM_BRUSH_OFF     = Int32(78080)  # 5120 B (256 * 5 f32)
            const _MEM_CUBE_PN_OFF   = Int32(83200)  # 864 B (216 f32)
            const _MEM_TOTAL_BYTES   = Int32(98304)  # < 2 Wasm pages (131072 B)

            const _SNAP_STATE      = Main.create_empty_snap_state()
            const _SNAP_RENDER     = Main.create_snap_render_state()
            const _SNAP_UI         = Main.create_snap_ui_state()
            const _SNAP_MESH_FLAGS = Int32[Int32(0)]
            const _SNAP_BRUSH_CNT  = Int32[Int32(0)]
            const _SNAP_LAST_MAP   = Int32[Int32(-1)]

            @inline function _lm_i32!(base::Int32, idx::Int32, val::Int32)::Nothing
                Main.WasmTarget.linear_mem_store_i32!(base + idx * Int32(4), val)
                return nothing
            end

            @inline function _lm_f32!(base::Int32, idx::Int32, val::Float32)::Nothing
                Main.WasmTarget.linear_mem_store_f32!(base + idx * Int32(4), val)
                return nothing
            end

            function _snap_pack_brushes!(st::Main.SnapSimState)::Int32
                n = st.brush_count
                rc = Int32(0)
                i = Int32(2)
                while i <= n && rc < Int32(256)
                    @inbounds cy = st.b_cy[i]
                    @inbounds mat = st.b_mat[i]
                    if cy <= 4.2 && mat != Int32(7) && mat != Int32(9)
                        base = rc * Int32(5)
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base,            Float32(st.b_cx[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(1), Float32(st.b_cz[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(2), Float32(st.b_hx[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(3), Float32(st.b_hz[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(4), Float32(mat))
                        rc += Int32(1)
                    end
                    i += Int32(1)
                end
                @inbounds _SNAP_BRUSH_CNT[1] = rc
                @inbounds _SNAP_LAST_MAP[1] = st.map_id
                return rc
            end

            function _snap_pack_ui!(ui::Main.SnapUIState, st::Main.SnapSimState)::Nothing
                b = _MEM_UI_OFF
                _lm_i32!(b, Int32(0),  ui.screen)
                _lm_i32!(b, Int32(1),  ui.prev_screen)
                _lm_i32!(b, Int32(2),  ui.paused)
                _lm_i32!(b, Int32(3),  ui.had_pointer_lock)
                _lm_i32!(b, Int32(4),  ui.scoreboard_open)
                _lm_i32!(b, Int32(5),  ui.weapon)
                _lm_i32!(b, Int32(6),  ui.perk1)
                _lm_i32!(b, Int32(7),  ui.perk2)
                _lm_i32!(b, Int32(8),  ui.perk3)
                _lm_i32!(b, Int32(9),  ui.sensitivity)
                _lm_i32!(b, Int32(10), ui.button_layout)
                _lm_i32!(b, Int32(11), ui.look_inversion)
                _lm_i32!(b, Int32(12), ui.vibration)
                _lm_i32!(b, Int32(13), ui.volume)
                _lm_i32!(b, Int32(14), ui.perf_overlay)
                _lm_i32!(b, Int32(15), ui.focused_opt)
                _lm_i32!(b, Int32(16), ui.selected_roster)
                _lm_i32!(b, Int32(17), ui.map_id)
                _lm_i32!(b, Int32(18), ui.mode_id)
                _lm_i32!(b, Int32(19), ui.is_private)
                _lm_i32!(b, Int32(20), ui.score_limit)
                _lm_i32!(b, Int32(21), ui.bot_count)
                _lm_i32!(b, Int32(22), ui.vote_skip_done)
                _lm_i32!(b, Int32(23), ui.menu_focus)
                _lm_i32!(b, Int32(24), ui.hover_class)
                _lm_i32!(b, Int32(25), ui.stat_dmg)
                _lm_i32!(b, Int32(26), ui.stat_rng)
                _lm_i32!(b, Int32(27), ui.stat_acc)
                _lm_i32!(b, Int32(28), ui.stat_mob)
                _lm_i32!(b, Int32(29), ui.stat_rof)
                _lm_i32!(b, Int32(30), ui.bonus_dmg)
                _lm_i32!(b, Int32(31), ui.bonus_rng)
                _lm_i32!(b, Int32(32), ui.bonus_acc)
                _lm_i32!(b, Int32(33), ui.bonus_mob)
                _lm_i32!(b, Int32(34), ui.bonus_rof)
                i = Int32(1)
                while i <= Int32(7)
                    @inbounds _lm_i32!(b, Int32(34) + i, ui.sb_order[i])
                    i += Int32(1)
                end
                k = Int32(1)
                while k <= Main.SNAP_NUM_BOTS
                    @inbounds _lm_i32!(b, Int32(41) + k, st.bot_kills[k])
                    @inbounds _lm_i32!(b, Int32(47) + k, st.bot_deaths[k])
                    k += Int32(1)
                end
                _lm_f32!(b, Int32(54), ui.lobby_countdown)
                _lm_i32!(b, Int32(55), st.player_team)
                _lm_i32!(b, Int32(56), st.active_bot_count)
                @inbounds _lm_i32!(b, Int32(57), _SNAP_BRUSH_CNT[1])
                $(sig_sync_stmts...)
                return nothing
            end

            Base.@ccallable "snap_init_map" function _snap_init_map(map_id::Int32, mode_id::Int32)::Int32
                @noinline
                Main.WasmTarget.linear_mem_ensure!(_MEM_TOTAL_BYTES)
                st = _SNAP_STATE
                rs = _SNAP_RENDER
                ui = _SNAP_UI
                Main.snap_init_map!(st, map_id, mode_id)
                ui.map_id = st.map_id
                ui.mode_id = st.mode_id
                ui.score_limit = st.score_limit
                Main.snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
                Main.snap_ui_recompute_stats!(ui)
                Main.snap_ui_sort_scoreboard!(ui, st)
                Main.WasmTarget.linear_mem_copy_f32!(_MEM_CUBE_PN_OFF, rs.cube_verts_pn, Main.SNAP_CUBE_VERT_PN_FLOATS)
                rc = _snap_pack_brushes!(st)
                _snap_pack_ui!(ui, st)
                return rc
            end

            Base.@ccallable "snap_ui_action" function _snap_ui_action(act_id::Int32, arg::Int32)::Int32
                @noinline
                Main.WasmTarget.linear_mem_ensure!(_MEM_TOTAL_BYTES)
                st = _SNAP_STATE
                ui = _SNAP_UI
                Main.ensure_snap_buffers!(st)
                scr = Main.snap_ui_action!(ui, st, act_id, arg)
                @inbounds if st.map_id != _SNAP_LAST_MAP[1]
                    _snap_pack_brushes!(st)
                end
                Main.snap_ui_sort_scoreboard!(ui, st)
                _snap_pack_ui!(ui, st)
                return scr
            end

            Base.@ccallable "snap_set_meshes" function _snap_set_meshes(mask::Int32)::Int32
                @noinline
                @inbounds _SNAP_MESH_FLAGS[1] = mask
                return mask
            end

            Base.@ccallable "snap_mp_set_remote" function _snap_mp_set_remote(
                idx::Int32, active::Int32,
                x::Float32, y::Float32, z::Float32,
                yaw::Float32, pitch::Float32, hp::Float32,
                team::Int32, weap::Int32, flags::Int32,
                kills::Int32, deaths::Int32,
            )::Int32
                @noinline
                st = _SNAP_STATE
                Main.snap_set_remote_player!(
                    st, idx, active,
                    Float64(x), Float64(y), Float64(z),
                    Float64(yaw), Float64(pitch), Float64(hp),
                    team, weap, (flags & Int32(1)), kills, deaths,
                )
                return st.active_bot_count
            end

            Base.@ccallable "snap_mp_apply_dmg" function _snap_mp_apply_dmg(dmg::Float32, killed::Int32)::Int32
                @noinline
                st = _SNAP_STATE
                if st.mode != Int32(1) || st.respawn_timer > 0.0
                    return Int32(0)
                end
                st.hp = st.hp - Float64(dmg)
                st.hurt_flash = 0.65
                st.ev_hurt = Int32(1)
                st.regen_delay = 4.2
                if killed != Int32(0) || st.hp <= 0.0
                    st.hp = 0.0
                    st.deaths += Int32(1)
                    st.streak = Int32(0)
                    st.respawn_timer = 2.6
                    st.ev_player_died = Int32(1)
                end
                return unsafe_trunc(Int32, floor(st.hp + 0.5))
            end

            Base.@ccallable "snap_mp_sync_room" function _snap_mp_sync_room(
                map_id::Int32, mode_id::Int32, countdown::Float32, humans::Int32,
            )::Int32
                @noinline
                Main.WasmTarget.linear_mem_ensure!(_MEM_TOTAL_BYTES)
                st = _SNAP_STATE
                ui = _SNAP_UI
                Main.ensure_snap_buffers!(st)
                if map_id >= Main.MAP_OILYARD && map_id <= Main.MAP_BONEYARD
                    ui.map_id = map_id
                end
                if mode_id >= Main.MODE_FFA && mode_id <= Main.MODE_1V1
                    ui.mode_id = mode_id
                end
                if st.map_id != ui.map_id || st.mode_id != ui.mode_id
                    Main.snap_init_map!(st, ui.map_id, ui.mode_id)
                    _snap_pack_brushes!(st)
                end
                if ui.is_private == Int32(0) && countdown >= 0.0f0
                    ui.lobby_countdown = countdown
                end
                _snap_pack_ui!(ui, st)
                return st.map_id
            end

            Base.@ccallable "snap_frame_tick" function _snap_frame_tick(
                dt::Float64, aspect::Float64,
                mdx::Float64, mdy::Float64,
                plx::Float64, ply::Float64,
                prx::Float64, pry::Float64,
                pbtns::Int32, kmask::Int32, emask::Int32, wdelta::Int32,
            )::Int32
                @noinline
                Main.WasmTarget.linear_mem_ensure!(_MEM_TOTAL_BYTES)
                st = _SNAP_STATE
                rs = _SNAP_RENDER
                ui = _SNAP_UI
                Main.ensure_snap_buffers!(st)

                # 1. Pure-Julia input processing (deadzones, sensitivity, Tactical layout, aim-assist)
                Main.snap_ui_process_input!(
                    ui, st, mdx, mdy, plx, ply, prx, pry,
                    pbtns, kmask, emask, Float64(wdelta), dt,
                )

                # 2. Pure-Julia simulation tick (strictly gated when paused)
                if ui.paused == Int32(0)
                    bm = ui.in_btn_mask
                    b_jump   = (bm & Main.IN_BTN_JUMP)   != Int32(0) ? Int32(1) : Int32(0)
                    b_sprint = (bm & Main.IN_BTN_SPRINT) != Int32(0) ? Int32(1) : Int32(0)
                    b_fire   = (bm & Main.IN_BTN_FIRE)   != Int32(0) ? Int32(1) : Int32(0)
                    b_ads    = (bm & Main.IN_BTN_ADS)    != Int32(0) ? Int32(1) : Int32(0)
                    b_reload = (bm & Main.IN_BTN_RELOAD) != Int32(0) ? Int32(1) : Int32(0)

                    Main.snap_tick!(
                        st, dt, ui.in_fwd, ui.in_right, ui.in_dyaw, ui.in_dpitch,
                        b_jump, ui.in_stance, b_sprint, b_fire, b_ads, b_reload,
                        ui.in_req_weapon, ui.in_req_streak, ui.in_btn_extra,
                    )

                    if st.ev_shot > Int32(0)
                        Main.snap_spawn_casing!(rs, st.px, st.py + st.eye_h, st.pz, st.yaw, st.pitch, st.weapon)
                        if st.ev_shot == Int32(2)
                            rs.sniper_bolt_t = 0.55f0
                        end
                        ti = Int32(1)
                        while ti <= Main.SNAP_MAX_TRACERS
                            @inbounds if st.tr_kind[ti] == Int32(1) && st.tr_ttl[ti] > 0.06
                                @inbounds Main.snap_spawn_impact!(rs, st.tr_x1[ti], st.tr_y1[ti], st.tr_z1[ti], st.ev_hit > Int32(0) ? Int32(1) : Int32(0))
                                break
                            end
                            ti += Int32(1)
                        end
                    end
                    if st.ev_strike_impact > Int32(0)
                        Main.snap_spawn_explosion!(rs, Float32(st.strike_x), 0.35f0, Float32(st.strike_z), Int32(0))
                    end
                    if st.ev_frag_boom > Int32(0)
                        Main.snap_spawn_explosion!(rs, Float32(st.frag_boom_x), Float32(st.frag_boom_y), Float32(st.frag_boom_z), Int32(0))
                    end
                    if st.ev_stun_boom > Int32(0)
                        Main.snap_spawn_explosion!(rs, Float32(st.stun_boom_x), Float32(st.stun_boom_y), Float32(st.stun_boom_z), Int32(1))
                    end
                    if st.ev_harrier_shot > Int32(0)
                        Main.snap_spawn_impact!(rs, st.harrier_tx, st.harrier_ty, st.harrier_tz, Int32(0))
                    end
                else
                    st.ev_shot = Int32(0); st.ev_hit = Int32(0); st.ev_reload = Int32(0)
                    st.ev_hurt = Int32(0); st.ev_streak = Int32(0); st.ev_kill_bot = Int32(-1)
                    st.ev_player_died = Int32(0); st.ev_footstep = Int32(0); st.ev_medal = Int32(0)
                    st.ev_bot_shot = Int32(0); st.ev_strike_launch = Int32(0); st.ev_strike_impact = Int32(0)
                    st.ev_frag_boom = Int32(0); st.ev_stun_boom = Int32(0); st.ev_melee = Int32(0)
                    st.ev_harrier_shot = Int32(0); st.ev_wallbang = Int32(0); st.ev_kf_count = Int32(0)
                    st.ev_hit_remote_idx = Int32(-1)
                end

                # 3. Pure-Julia UI tick (lobby countdown, victory transition, timers, ALL HUD fields)
                Main.snap_ui_tick!(ui, st, dt)
                @inbounds if st.map_id != _SNAP_LAST_MAP[1]
                    _snap_pack_brushes!(st)
                end

                # 4. Pure-Julia 3D scene & radar staging
                @inbounds mf = _SNAP_MESH_FLAGS[1]
                sim_dt = ui.paused == Int32(0) ? dt : 0.0
                Main.snap_build_render_frame!(
                    rs, st, sim_dt, st.sim_time, Float32(aspect),
                    ui.in_dyaw, ui.in_dpitch, ui.in_right,
                    (mf & Int32(1)) != Int32(0) ? Int32(1) : Int32(0),
                    (mf & Int32(2)) != Int32(0) ? Int32(1) : Int32(0),
                    (mf & Int32(4)) != Int32(0) ? Int32(1) : Int32(0),
                    (mf & Int32(8)) != Int32(0) ? Int32(1) : Int32(0),
                )
                Main.snap_compute_radar!(rs, st)
                Main.snap_ui_sort_scoreboard!(ui, st)

                # Spatialized bot gunfire stereo pan & gain + display score numbers
                bot_pan = 0.0f0
                bot_gain = 0.0f0
                bs = st.ev_bot_shot
                if bs >= Int32(1) && bs <= Main.SNAP_NUM_BOTS
                    @inbounds dx = st.bot_x[bs] - st.px
                    @inbounds dyb = st.bot_y[bs] - st.py
                    @inbounds dz = st.bot_z[bs] - st.pz
                    dist = sqrt(dx * dx + dyb * dyb + dz * dz)
                    if dist > 0.01
                        pan = (dx * cos(st.yaw) + dz * sin(st.yaw)) / dist
                        bot_pan = Main.snap_clamp32(Float32(pan), -1.0f0, 1.0f0)
                        bot_gain = Main.snap_clamp32(Float32(1.0 / (1.0 + dist * dist * 0.0085)), 0.04f0, 0.85f0)
                    end
                end

                my_disp = Int32(0)
                en_disp = Int32(0)
                if st.mode_id == Main.MODE_TDM || st.mode_id == Main.MODE_DOM
                    my_disp = st.player_team == Int32(1) ? st.team_score_a : st.team_score_b
                    en_disp = st.player_team == Int32(1) ? st.team_score_b : st.team_score_a
                else
                    my_disp = st.kills
                    b = Int32(1)
                    while b <= Main.SNAP_NUM_BOTS
                        @inbounds if st.bot_kills[b] > en_disp
                            en_disp = st.bot_kills[b]
                        end
                        b += Int32(1)
                    end
                end

                mp_flags = (st.ev_shot > Int32(0) ? Int32(1) : Int32(0)) |
                           (st.ads > 0.5 ? Int32(2) : Int32(0)) |
                           (st.stance == Main.STANCE_CROUCH ? Int32(4) : Int32(0)) |
                           (st.stance == Main.STANCE_PRONE ? Int32(8) : Int32(0)) |
                           (st.respawn_timer > 0.0 ? Int32(16) : Int32(0))

                widx = Int(st.weapon) + 1
                @inbounds mag = st.ammo_mag[widx]
                @inbounds res = st.ammo_res[widx]
                mcap = Main.weap_mag_cap(st.weapon)
                rfrac = (st.reload_timer > 0.0 && st.reload_dur > 0.0) ? Float32(1.0 - st.reload_timer / st.reload_dur) : 0.0f0

                # 5. Pack Header (i32[0..63], f32[64..95], killfeed i32[96..111])
                h = _MEM_HEADER_OFF
                _lm_i32!(h, Int32(0),  st.mode)
                _lm_i32!(h, Int32(1),  st.weapon)
                _lm_i32!(h, Int32(2),  st.stance)
                _lm_i32!(h, Int32(3),  st.sprinting)
                _lm_i32!(h, Int32(4),  mag)
                _lm_i32!(h, Int32(5),  mcap)
                _lm_i32!(h, Int32(6),  res)
                _lm_i32!(h, Int32(7),  st.hit_kind)
                _lm_i32!(h, Int32(8),  st.kills)
                _lm_i32!(h, Int32(9),  st.deaths)
                _lm_i32!(h, Int32(10), st.score)
                _lm_i32!(h, Int32(11), st.streak)
                _lm_i32!(h, Int32(12), st.best_streak)
                _lm_i32!(h, Int32(13), ui.hud_streak_uav)
                _lm_i32!(h, Int32(14), ui.hud_streak_strike)
                _lm_i32!(h, Int32(15), ui.hud_streak_harrier)
                _lm_i32!(h, Int32(16), st.ev_shot)
                _lm_i32!(h, Int32(17), st.ev_hit)
                _lm_i32!(h, Int32(18), st.ev_reload)
                _lm_i32!(h, Int32(19), st.ev_hurt)
                _lm_i32!(h, Int32(20), st.ev_streak)
                _lm_i32!(h, Int32(21), st.ev_footstep)
                _lm_i32!(h, Int32(22), st.ev_medal)
                _lm_i32!(h, Int32(23), st.ev_bot_shot)
                _lm_i32!(h, Int32(24), st.ev_strike_launch)
                _lm_i32!(h, Int32(25), st.ev_strike_impact)
                _lm_i32!(h, Int32(26), st.ev_frag_boom)
                _lm_i32!(h, Int32(27), st.ev_stun_boom)
                _lm_i32!(h, Int32(28), st.ev_melee)
                _lm_i32!(h, Int32(29), st.ev_harrier_shot)
                _lm_i32!(h, Int32(30), st.ev_wallbang)
                _lm_i32!(h, Int32(31), rs.mesh_draw_count)
                _lm_i32!(h, Int32(32), rs.vm_draw_active)
                _lm_i32!(h, Int32(33), rs.vm_draw_weapon)
                _lm_i32!(h, Int32(34), rs.inst_count)
                _lm_i32!(h, Int32(35), rs.shadow_cast_count)
                _lm_i32!(h, Int32(36), rs.wisp_count)
                _lm_i32!(h, Int32(37), rs.vm_inst_count)
                _lm_i32!(h, Int32(38), rs.radar_blip_count)
                _lm_i32!(h, Int32(39), ui.hud_scope_on)
                _lm_i32!(h, Int32(40), ui.hud_breath_on)
                _lm_i32!(h, Int32(41), ui.hud_low_ammo)
                _lm_i32!(h, Int32(42), ui.hud_reload_prompt)
                _lm_i32!(h, Int32(43), ui.hud_status_code)
                _lm_i32!(h, Int32(44), ui.hud_kd_x100)
                _lm_i32!(h, Int32(45), ui.hud_killcam_on)
                _lm_i32!(h, Int32(46), st.frag_ammo)
                _lm_i32!(h, Int32(47), st.stun_ammo)
                _lm_i32!(h, Int32(48), ui.popup_val)
                _lm_i32!(h, Int32(49), ui.medal_id)
                @inbounds begin
                    _lm_i32!(h, Int32(50), st.flag_owner[1])
                    _lm_i32!(h, Int32(51), st.flag_owner[2])
                    _lm_i32!(h, Int32(52), st.flag_owner[3])
                end
                _lm_i32!(h, Int32(53), st.ev_kf_count)
                _lm_i32!(h, Int32(54), st.ev_hit_remote_idx)
                _lm_i32!(h, Int32(55), st.ev_hit_remote_head)
                _lm_i32!(h, Int32(56), st.kc_killer)
                _lm_i32!(h, Int32(57), st.kc_victim)
                _lm_i32!(h, Int32(58), st.kc_weap)
                _lm_i32!(h, Int32(59), my_disp)
                _lm_i32!(h, Int32(60), en_disp)
                _lm_i32!(h, Int32(61), mp_flags)
                _lm_i32!(h, Int32(62), st.ev_player_died)
                _lm_i32!(h, Int32(63), ui.in_pad_active)

                _lm_f32!(h, Int32(64), ui.hud_xhair_gap)
                _lm_f32!(h, Int32(65), ui.hud_xhair_alpha)
                _lm_f32!(h, Int32(66), ui.hud_vignette_alpha)
                _lm_f32!(h, Int32(67), ui.hud_stun_alpha)
                _lm_f32!(h, Int32(68), ui.hud_my_bar_pct)
                _lm_f32!(h, Int32(69), ui.hud_en_bar_pct)
                _lm_f32!(h, Int32(70), ui.popup_timer)
                _lm_f32!(h, Int32(71), ui.medal_timer)
                _lm_f32!(h, Int32(72), Float32(st.match_time))
                _lm_f32!(h, Int32(73), rfrac)
                _lm_f32!(h, Int32(74), Float32(st.hit_timer))
                _lm_f32!(h, Int32(75), Float32(st.respawn_timer))
                _lm_f32!(h, Int32(76), Float32(st.hp))
                _lm_f32!(h, Int32(77), Float32(st.px))
                _lm_f32!(h, Int32(78), Float32(st.py))
                _lm_f32!(h, Int32(79), Float32(st.pz))
                _lm_f32!(h, Int32(80), Float32(st.yaw))
                _lm_f32!(h, Int32(81), Float32(st.pitch))
                _lm_f32!(h, Int32(82), rs.radar_north_x)
                _lm_f32!(h, Int32(83), rs.radar_north_y)
                _lm_f32!(h, Int32(84), rs.radar_sweep_x)
                _lm_f32!(h, Int32(85), rs.radar_hurt_deg)
                _lm_f32!(h, Int32(86), rs.radar_hurt_alpha)
                _lm_f32!(h, Int32(87), rs.uav_sonar_r)
                _lm_f32!(h, Int32(88), rs.radar_scale)
                _lm_f32!(h, Int32(89), rs.arena_half)
                @inbounds begin
                    _lm_f32!(h, Int32(90), st.flag_prog[1])
                    _lm_f32!(h, Int32(91), st.flag_prog[2])
                    _lm_f32!(h, Int32(92), st.flag_prog[3])
                end
                _lm_f32!(h, Int32(93), bot_pan)
                _lm_f32!(h, Int32(94), bot_gain)
                _lm_f32!(h, Int32(95), Float32(st.ev_hit_remote_dmg))

                kfc = st.ev_kf_count
                if kfc > Main.SNAP_KF_SLOTS
                    kfc = Main.SNAP_KF_SLOTS
                end
                ki = Int32(1)
                while ki <= kfc
                    kb = Int32(96) + (ki - Int32(1)) * Int32(4)
                    @inbounds begin
                        _lm_i32!(h, kb,            st.ev_kf_killer[ki])
                        _lm_i32!(h, kb + Int32(1), st.ev_kf_victim[ki])
                        _lm_i32!(h, kb + Int32(2), st.ev_kf_weap[ki])
                        _lm_i32!(h, kb + Int32(3), st.ev_kf_head[ki])
                    end
                    ki += Int32(1)
                end

                _snap_pack_ui!(ui, st)

                # 6. Zero-copy GPU staging copies directly into Wasm linear memory
                Main.WasmTarget.linear_mem_copy_f32!(_MEM_POST_UNI_OFF, rs.post_uni_buf, Int32(4))
                Main.WasmTarget.linear_mem_copy_f32!(_MEM_UNI_OFF, rs.uni_buf, Int32(64))
                if rs.mesh_draw_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_MESH_UNI_OFF, rs.mesh_uni_buf, rs.mesh_draw_count * Int32(64))
                end
                if rs.vm_draw_active == Int32(1)
                    vm_src = Main.SNAP_VM_MESH_SLOT * Main.SNAP_MESH_SLOT_FLOATS
                    vm_dst = _MEM_MESH_UNI_OFF + Main.SNAP_VM_MESH_SLOT * Int32(256)
                    vi = Int32(0)
                    while vi < Int32(20)
                        @inbounds _lm_f32!(vm_dst, vi, rs.mesh_uni_buf[vm_src + vi + Int32(1)])
                        vi += Int32(1)
                    end
                end
                md = Int32(1)
                while md <= rs.mesh_draw_count
                    base = (md - Int32(1)) * Int32(3)
                    @inbounds _lm_i32!(_MEM_MESH_META_OFF, base,            rs.mesh_draw_slot[md])
                    @inbounds _lm_i32!(_MEM_MESH_META_OFF, base + Int32(1), rs.mesh_draw_kind[md])
                    @inbounds _lm_i32!(_MEM_MESH_META_OFF, base + Int32(2), rs.mesh_draw_shadow[md])
                    md += Int32(1)
                end
                if rs.inst_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_INST_OFF, rs.inst_buf, rs.inst_count * Int32(12))
                end
                if rs.wisp_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_WISP_OFF, rs.wisp_buf, rs.wisp_count * Int32(8))
                end
                if rs.vm_inst_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_VM_INST_OFF, rs.vm_inst_buf, rs.vm_inst_count * Int32(12))
                end
                if rs.radar_blip_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_RADAR_OFF, rs.radar_blip_buf, rs.radar_blip_count * Int32(6))
                end

                return st.mode
            end
        end,
    ]

    keep = Expr[
        :(_snap_init_map(Int32(0), Int32(0))),
        :(_snap_ui_action(Int32(1), Int32(0))),
        :(_snap_set_meshes(Int32(0))),
        :(_snap_frame_tick(0.016, 1.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), Int32(0))),
        :(_snap_mp_set_remote(Int32(1), Int32(0), 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 100.0f0, Int32(1), Int32(0), Int32(0), Int32(0), Int32(0))),
        :(_snap_mp_apply_dmg(0.0f0, Int32(0))),
        :(_snap_mp_sync_room(Int32(0), Int32(0), 10.0f0, Int32(1))),
    ]

    return (p2, keep)
end

function _snap_runtime_js()::String
    return raw"""
(function(){
// Thin irreducible browser FFI ONLY: WebGPU 4x MSAA, WebAudio, raw inputs, Canvas2D radar, WebSocket, DOM patch.
window.__tw_ext = window.__tw_ext || {};
window.__snapGpuErrors = window.__snapGpuErrors || [];

const MEM_HDR = 0, MEM_UI = 128, MEM_POST_UNI = 192, MEM_UNI = 256, MEM_MESH_UNI = 320;
const MEM_MESH_META = 4416, MEM_INST = 4608, MEM_WISP = 16896, MEM_VM_INST = 17408;
const MEM_RADAR = 19328, MEM_BRUSH = 19520, MEM_CUBE_PN = 20800;
const SHADOW_SIZE = 2048, PBR_LAYERS = 11, PBR_SIZE = 512, PBR_MIPS = 5, VM_SLOT = 63, MSAA = 4;

function createAudio(){
  let ctx = null, nBuf = null, vol = 0.8;
  const ensure = () => {
    if (!ctx) ctx = new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state === 'suspended') ctx.resume();
    if (!nBuf){ nBuf = ctx.createBuffer(1, Math.floor(ctx.sampleRate * 0.5), ctx.sampleRate); const d = nBuf.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1; }
  };
  const noise = (dur, freq, q, gain, pan = 0, type = 'bandpass') => {
    if (!ctx || vol <= 0.001) return;
    const t = ctx.currentTime, s = ctx.createBufferSource(), f = ctx.createBiquadFilter(), g = ctx.createGain();
    s.buffer = nBuf; f.type = type; f.frequency.setValueAtTime(freq, t); f.Q.value = q;
    g.gain.setValueAtTime(gain * vol, t); g.gain.exponentialRampToValueAtTime(0.0008, t + dur);
    s.connect(f); f.connect(g);
    if (ctx.createStereoPanner){ const p = ctx.createStereoPanner(); p.pan.value = Math.max(-1, Math.min(1, pan)); g.connect(p); p.connect(ctx.destination); } else g.connect(ctx.destination);
    s.start(t); s.stop(t + dur);
  };
  const tone = (f0, f1, dur, gain, type = 'triangle', dly = 0) => {
    if (!ctx || vol <= 0.001) return;
    const t = ctx.currentTime + dly, o = ctx.createOscillator(), g = ctx.createGain();
    o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(Math.max(30, f1), t + dur);
    g.gain.setValueAtTime(gain * vol, t); g.gain.exponentialRampToValueAtTime(0.0008, t + dur);
    o.connect(g); g.connect(ctx.destination); o.start(t); o.stop(t + dur);
  };
  const WSFX = [[0.10,1200,0.8,0.34,155,48,0.08,0.28],[0.26,700,0.6,0.52,125,36,0.18,0.44],[0.08,1650,1.0,0.28,195,62,0.06,0.22],[0.16,950,0.7,0.44,140,42,0.12,0.36]];
  return {
    ensure, setVol: v => { vol = Math.max(0, Math.min(1, v)); },
    hover:  () => { ensure(); tone(620, 740, 0.032, 0.045, 'sine'); }, select: () => { ensure(); tone(520, 880, 0.055, 0.075, 'triangle'); },
    shot: w => { ensure(); const a = WSFX[w] || WSFX[0]; noise(a[0],a[1],a[2],a[3]); tone(a[4],a[5],a[6],a[7],'sawtooth'); },
    hit:  m => { ensure(); tone(m === 2 ? 1550 : 1200, 680, 0.045, m === 2 ? 0.22 : 0.16, 'square'); },
    kill: () => { ensure(); tone(660, 990, 0.11, 0.16, 'triangle'); tone(990, 1320, 0.14, 0.12, 'sine', 0.055); },
    boom: s => { ensure(); if (s){ tone(2650, 2400, 0.34, 0.18, 'sine'); noise(0.18, 2200, 1.4, 0.25); } else { noise(0.42, 240, 0.5, 0.52, 0, 'lowpass'); tone(95, 28, 0.36, 0.42, 'sawtooth'); } },
    knife: () => { ensure(); noise(0.10, 2400, 1.8, 0.24); tone(380, 140, 0.08, 0.15, 'sawtooth'); },
    botShot: (p, g) => { ensure(); noise(0.08, 1050, 0.9, 0.22 * g, p); }, hurt: () => { ensure(); tone(150, 72, 0.11, 0.20, 'sawtooth'); },
    streak: () => { ensure(); tone(440, 660, 0.10, 0.16, 'triangle'); tone(660, 880, 0.14, 0.16, 'triangle', 0.09); }, uav: () => { ensure(); tone(1180, 1420, 0.07, 0.06, 'sine'); },
  };
}

window.__tw_ext.snap = function(el){
  const q = s => el.querySelector(s), qa = s => el.querySelectorAll(s);
  const copyNode = el.hasAttribute('data-snap-copy') ? el : q('[data-snap-copy]'), COPY = JSON.parse((copyNode && copyNode.getAttribute('data-snap-copy')) || '{}'), audio = createAudio(), keys = Object.create(null);
  let wasmEx = null, gpu = null, rafId = 0, destroyed = false, lastTs = 0, vtxUploaded = false;
  let pointerLocked = false, mouseFire = false, mouseAds = false, pendingDx = 0, pendingDy = 0, pendingWheel = 0, extraMask = 0;
  let lastScreen = -1, lastPaused = -1, lastUiKey = '', lastAmmoKey = '', killfeed = [], fpsAccum = 0, fpsFrames = 0, simMsAvg = 0;
  let ws = null, mpSlot = 0, mpRoom = 'PUBLIC', mpPlayers = [], mpLastPoseTs = 0;
  const urlRoom = new URLSearchParams(location.search).get('room') || '';
  const meshes = { weap: [null, null, null, null], opTorso: null, opLeg: null };
  const mapCache = [0, 1, 2].map(() => ({ props: null, exterior: null, req: false }));
  const liveCanvas = () => q('[data-snap-canvas]');
  const setTxt = (s, v) => { const n = q(s); if (n && n.textContent !== v) n.textContent = v; };
  const cls = (s, c, on) => { const n = q(s); if (n) n.classList.toggle(c, !!on); };
  const safeLock = () => { const c = liveCanvas(); if (c && c.requestPointerLock) try { const p = c.requestPointerLock(); if (p && p.catch) p.catch(()=>{}); } catch{} };

  async function loadMesh(url, onLoad){
    try {
      const r = await fetch(url); if (!r.ok || !gpu) return;
      const b = await r.arrayBuffer(), dv = new DataView(b); if (dv.getUint32(0, true) !== 0x4D504E53) return;
      const vc = dv.getUint32(8, true), ic = dv.getUint32(12, true), vbB = vc * 40;
      const vb = gpu.device.createBuffer({ size: vbB, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
      const ib = gpu.device.createBuffer({ size: ic * 4, usage: GPUBufferUsage.INDEX | GPUBufferUsage.COPY_DST });
      gpu.device.queue.writeBuffer(vb, 0, new Uint8Array(b, 16, vbB)); gpu.device.queue.writeBuffer(ib, 0, new Uint8Array(b, 16 + vbB, ic * 4));
      window.__snapMeshesLoaded = (window.__snapMeshesLoaded || 0) + 1; onLoad({ vb, ib, ic });
    } catch(e){ console.warn('[SnapMesh]', url, e); }
  }
  function ensureMapMeshes(mid){
    const m = mapCache[mid]; if (!m || m.req || !gpu) return; m.req = true;
    const pfx = ['/assets/meshes/oilyard', '/assets/meshes/concourse', '/assets/meshes/boneyard'][mid] || '/assets/meshes/oilyard';
    loadMesh(`${pfx}_props.snapmesh`, g => { m.props = g; }); loadMesh(`${pfx}_exterior.snapmesh`, g => { m.exterior = g; });
  }

  async function initGPU(){
    try {
      const c = liveCanvas(); if (!c || !navigator.gpu) return;
      const ad = await navigator.gpu.requestAdapter({ powerPreference: 'high-performance' }); if (!ad) return;
      const device = await ad.requestDevice();
      device.addEventListener('uncapturederror', ev => { window.__snapGpuErrors.push(ev.error.message); console.error('[WebGPU]', ev.error.message); });
      const ctx = c.getContext('webgpu'), swapFmt = navigator.gpu.getPreferredCanvasFormat();
      ctx.configure({ device, format: swapFmt, alphaMode: 'opaque' });
      const [worldMod, postMod, mipMod] = (await Promise.all(['world_pbr', 'post_bloom', 'mipmap'].map(n => fetch(`/shaders/${n}.wgsl`).then(r => r.text())))).map(code => device.createShaderModule({ code }));
      const B = (b, v, k, x) => ({ binding: b, visibility: v, [k]: x }), VF = GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, FR = GPUShaderStage.FRAGMENT;
      const mkBG = (layout, rs) => device.createBindGroup({ layout, entries: rs.map((resource, binding) => ({ binding, resource })) });
      const shadowBgl  = device.createBindGroupLayout({ entries: [B(0, VF, 'buffer', { type: 'uniform' })] });
      const mainBgl    = device.createBindGroupLayout({ entries: [B(0, VF, 'buffer', { type: 'uniform' }), B(1, FR, 'texture', { sampleType: 'depth' }), B(2, FR, 'sampler', { type: 'comparison' }), B(3, FR, 'texture', { viewDimension: '2d-array' }), B(4, FR, 'texture', { viewDimension: '2d-array' }), B(5, FR, 'sampler', { type: 'filtering' })] });
      const meshBgl    = device.createBindGroupLayout({ entries: [B(0, VF, 'buffer', { type: 'uniform', hasDynamicOffset: true })] });
      const mipBgl     = device.createBindGroupLayout({ entries: [B(0, FR, 'texture', { sampleType: 'float' }), B(1, FR, 'sampler', { type: 'filtering' })] });
      const combineBgl = device.createBindGroupLayout({ entries: [B(0, FR, 'texture', { sampleType: 'float' }), B(1, FR, 'sampler', { type: 'filtering' }), B(2, FR, 'texture', { sampleType: 'float' }), B(3, FR, 'buffer', { type: 'uniform' })] });
      const pl = ls => device.createPipelineLayout({ bindGroupLayouts: ls });
      const vLay = (st, sm, at) => ({ arrayStride: st, stepMode: sm, attributes: at.map(([l, o, f]) => ({ shaderLocation: l, offset: o, format: f })) });
      const cubeV = vLay(24, 'vertex', [[0,0,'float32x3'],[1,12,'float32x3']]);
      const instV = vLay(48, 'instance', [[2,0,'float32x4'],[3,16,'float32x4'],[4,32,'float32x4']]);
      const meshV = vLay(40, 'vertex', [[0,0,'float32x3'],[1,12,'float32x3'],[2,24,'float32x4']]);
      const wispV = vLay(32, 'instance', [[0,0,'float32x4'],[1,16,'float32x4']]);
      const alphaBl = { color: { srcFactor: 'src-alpha', dstFactor: 'one-minus-src-alpha', operation: 'add' }, alpha: { srcFactor: 'one', dstFactor: 'one-minus-src-alpha', operation: 'add' } };
      const addBl   = { color: { srcFactor: 'one', dstFactor: 'one', operation: 'add' }, alpha: { srcFactor: 'one', dstFactor: 'one', operation: 'add' } };
      const mkP = (layout, mod, vs, fs, o = {}) => device.createRenderPipeline({
        layout, vertex: { module: mod, entryPoint: vs, buffers: o.vb || [] },
        fragment: fs ? { module: mod, entryPoint: fs, targets: [{ format: o.fmt || 'rgba16float', blend: o.bl }] } : undefined,
        primitive: { topology: 'triangle-list', cullMode: o.cull || 'none' },
        depthStencil: o.df ? { format: o.df, depthWriteEnabled: o.dw !== false, depthCompare: o.dc || 'less', depthBias: o.db || 0, depthBiasSlopeScale: o.dbs || 0 } : undefined,
        multisample: o.ms ? { count: o.ms } : undefined,
      });
      const shLay = pl([shadowBgl]), mnLay = pl([mainBgl]), mShLay = pl([shadowBgl, meshBgl]), mMnLay = pl([mainBgl, meshBgl]), bLay = pl([mipBgl]);
      const pipes = {
        shadow: mkP(shLay, worldMod, 'vs_shadow', null, { vb: [cubeV, instV], cull: 'back', df: 'depth32float', db: 2, dbs: 2.0 }),
        meshShadow: mkP(mShLay, worldMod, 'vs_mesh_shadow', null, { vb: [meshV], cull: 'back', df: 'depth32float', db: 2, dbs: 2.0 }),
        sky: mkP(shLay, worldMod, 'vs_sky', 'fs_sky', { df: 'depth24plus', dw: false, dc: 'always', ms: MSAA }),
        world: mkP(mnLay, worldMod, 'vs_main', 'fs_main', { vb: [cubeV, instV], cull: 'back', df: 'depth24plus', ms: MSAA }),
        meshWorld: mkP(mMnLay, worldMod, 'vs_mesh', 'fs_main', { vb: [meshV], cull: 'back', df: 'depth24plus', ms: MSAA }),
        wisp: mkP(shLay, worldMod, 'vs_wisp', 'fs_wisp', { vb: [wispV], df: 'depth24plus', dw: false, bl: alphaBl, ms: MSAA }),
        vm: mkP(mnLay, worldMod, 'vs_main', 'fs_viewmodel', { vb: [cubeV, instV], cull: 'back', df: 'depth24plus', ms: MSAA }),
        meshVm: mkP(mMnLay, worldMod, 'vs_mesh', 'fs_viewmodel', { vb: [meshV], cull: 'back', df: 'depth24plus', ms: MSAA }),
        mip: mkP(bLay, mipMod, 'vs_mip', 'fs_mip', { fmt: 'rgba8unorm' }), bloomPre: mkP(bLay, postMod, 'vs_post', 'fs_bloom_prefilter'),
        bloomDown: mkP(bLay, postMod, 'vs_post', 'fs_bloom_down'), bloomUp: mkP(bLay, postMod, 'vs_post', 'fs_bloom_up', { bl: addBl }),
        combine: mkP(pl([combineBgl]), postMod, 'vs_post', 'fs_post_combine', { fmt: swapFmt }),
      };
      const mkBuf = (s, u) => device.createBuffer({ size: s, usage: u | GPUBufferUsage.COPY_DST });
      const vtxBuf = mkBuf(216 * 4, GPUBufferUsage.VERTEX), uniBuf = mkBuf(256, GPUBufferUsage.UNIFORM), postUniBuf = mkBuf(16, GPUBufferUsage.UNIFORM);
      const meshUniBuf = mkBuf(64 * 256, GPUBufferUsage.UNIFORM), instBuf = mkBuf(1024 * 48, GPUBufferUsage.VERTEX), wispBuf = mkBuf(64 * 32, GPUBufferUsage.VERTEX), vmInstBuf = mkBuf(160 * 48, GPUBufferUsage.VERTEX);
      const shadowTex = device.createTexture({ size: [SHADOW_SIZE, SHADOW_SIZE], format: 'depth32float', usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING });
      const mkArr = () => device.createTexture({ size: [PBR_SIZE, PBR_SIZE, PBR_LAYERS], mipLevelCount: PBR_MIPS, format: 'rgba8unorm', usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.RENDER_ATTACHMENT });
      const pbrAlbTex = mkArr(), pbrNrmTex = mkArr();
      const shadowSamp = device.createSampler({ compare: 'less-equal', magFilter: 'linear', minFilter: 'linear' });
      const pbrSamp = device.createSampler({ addressModeU: 'repeat', addressModeV: 'repeat', magFilter: 'linear', minFilter: 'linear', mipmapFilter: 'linear', maxAnisotropy: 16 });
      const linSamp = device.createSampler({ addressModeU: 'clamp-to-edge', addressModeV: 'clamp-to-edge', magFilter: 'linear', minFilter: 'linear' });
      const fAlb = new Uint8Array(PBR_SIZE * PBR_SIZE * 4), fNrm = new Uint8Array(PBR_SIZE * PBR_SIZE * 4);
      for (let i = 0; i < fAlb.length; i += 4){ fAlb[i]=fAlb[i+1]=fAlb[i+2]=178; fAlb[i+3]=255; fNrm[i]=fNrm[i+1]=128; fNrm[i+2]=190; fNrm[i+3]=12; }
      const genMips = (tex, ly) => {
        const enc = device.createCommandEncoder();
        for (let m = 1; m < PBR_MIPS; m++){
          const bg = mkBG(mipBgl, [tex.createView({ dimension: '2d', baseArrayLayer: ly, arrayLayerCount: 1, baseMipLevel: m - 1, mipLevelCount: 1 }), linSamp]);
          const p = enc.beginRenderPass({ colorAttachments: [{ view: tex.createView({ dimension: '2d', baseArrayLayer: ly, arrayLayerCount: 1, baseMipLevel: m, mipLevelCount: 1 }), loadOp: 'clear', storeOp: 'store', clearValue: { r: 0, g: 0, b: 0, a: 1 } }] });
          p.setPipeline(pipes.mip); p.setBindGroup(0, bg); p.draw(3); p.end();
        }
        device.queue.submit([enc.finish()]);
      };
      const loadPbr = async (tex, ly, url) => {
        try { const r = await fetch(url); if (!r.ok) return; const bmp = await createImageBitmap(await r.blob());
          device.queue.copyExternalImageToTexture({ source: bmp }, { texture: tex, mipLevel: 0, origin: [0, 0, ly] }, [PBR_SIZE, PBR_SIZE]);
          bmp.close(); genMips(tex, ly); window.__snapTexturesLoaded = (window.__snapTexturesLoaded || 0) + 1;
        } catch(e){ console.warn('[SnapPBR]', url, e); }
      };
      for (let ly = 0; ly < PBR_LAYERS; ly++){
        device.queue.writeTexture({ texture: pbrAlbTex, mipLevel: 0, origin: [0, 0, ly] }, fAlb, { bytesPerRow: PBR_SIZE * 4 }, [PBR_SIZE, PBR_SIZE, 1]);
        device.queue.writeTexture({ texture: pbrNrmTex, mipLevel: 0, origin: [0, 0, ly] }, fNrm, { bytesPerRow: PBR_SIZE * 4 }, [PBR_SIZE, PBR_SIZE, 1]);
        genMips(pbrAlbTex, ly); genMips(pbrNrmTex, ly);
        loadPbr(pbrAlbTex, ly, `/assets/textures/layer_${ly}_alb.png`); loadPbr(pbrNrmTex, ly, `/assets/textures/layer_${ly}_nrm.png`);
      }
      gpu = {
        device, ctx, pipes, vtxBuf, uniBuf, postUniBuf, meshUniBuf, instBuf, wispBuf, vmInstBuf, shadowTex, linSamp, mipBgl, combineBgl, mkBG,
        shadowBg: mkBG(shadowBgl, [{ buffer: uniBuf }]),
        mainBg: mkBG(mainBgl, [{ buffer: uniBuf }, shadowTex.createView(), shadowSamp, pbrAlbTex.createView({ dimension: '2d-array' }), pbrNrmTex.createView({ dimension: '2d-array' }), pbrSamp]),
        meshBg: mkBG(meshBgl, [{ buffer: meshUniBuf, offset: 0, size: 80 }]),
        w: 0, h: 0, hdrMsaa: null, depthMsaa: null, hdrTex: null, bloomTex: [], bloomDownBg: [], bloomUpBg: [], combineBg: null,
      };
      ['m4_carbine', 'interceptor_408', 'ump45_smg', 'deagle_sidearm'].forEach((n, i) => loadMesh(`/assets/meshes/${n}.snapmesh`, m => { meshes.weap[i] = m; }));
      loadMesh('/assets/meshes/operator_torso.snapmesh', m => { meshes.opTorso = m; }); loadMesh('/assets/meshes/operator_leg.snapmesh', m => { meshes.opLeg = m; });
      ensureMapMeshes(0);
    } catch(e){ window.__snapGpuErrors.push(String(e)); console.warn('[SnapWebGPU]', e); }
  }

  function ensureTargets(){
    const c = liveCanvas(); if (!c || !gpu) return false;
    const dpr = Math.min(window.devicePixelRatio || 1, 1.5), w = Math.max(320, Math.floor(c.clientWidth * dpr)), h = Math.max(200, Math.floor(c.clientHeight * dpr));
    if (c.width !== w || c.height !== h){ c.width = w; c.height = h; }
    if (gpu.w === w && gpu.h === h) return true;
    [gpu.hdrMsaa, gpu.depthMsaa, gpu.hdrTex, ...gpu.bloomTex].forEach(t => t && t.destroy());
    const mkT = (sw, sh, fmt, u, ms) => gpu.device.createTexture({ size: [sw, sh], sampleCount: ms || 1, format: fmt, usage: u });
    const RT = GPUTextureUsage.RENDER_ATTACHMENT, RTB = RT | GPUTextureUsage.TEXTURE_BINDING;
    gpu.hdrMsaa = mkT(w, h, 'rgba16float', RT, MSAA); gpu.depthMsaa = mkT(w, h, 'depth24plus', RT, MSAA); gpu.hdrTex = mkT(w, h, 'rgba16float', RTB);
    gpu.bloomTex = [0, 1, 2, 3].map(i => mkT(Math.max(1, w >> (i + 1)), Math.max(1, h >> (i + 1)), 'rgba16float', RTB));
    const mBg = t => gpu.mkBG(gpu.mipBgl, [t.createView(), gpu.linSamp]);
    gpu.bloomDownBg = [gpu.hdrTex, gpu.bloomTex[0], gpu.bloomTex[1], gpu.bloomTex[2]].map(mBg);
    gpu.bloomUpBg   = [gpu.bloomTex[3], gpu.bloomTex[2], gpu.bloomTex[1]].map(mBg);
    gpu.combineBg   = gpu.mkBG(gpu.combineBgl, [gpu.hdrTex.createView(), gpu.linSamp, gpu.bloomTex[0].createView(), { buffer: gpu.postUniBuf }]);
    gpu.w = w; gpu.h = h; return true;
  }

  function drawMeshes(pass, pipe, bg0, mdCount, mByK, i32, shOnly){
    if (mdCount <= 0) return;
    pass.setPipeline(pipe); pass.setBindGroup(0, bg0);
    for (let d = 0; d < mdCount; d++){
      const b = MEM_MESH_META + d * 3, m = (!shOnly || i32[b + 2]) ? mByK[i32[b + 1]] : null; if (!m) continue;
      pass.setBindGroup(1, gpu.meshBg, [i32[b] * 256]); pass.setVertexBuffer(0, m.vb); pass.setIndexBuffer(m.ib, 'uint32'); pass.drawIndexed(m.ic);
    }
  }
  function renderGPU(i32, f32){
    if (!ensureTargets()) return;
    const qW = gpu.device.queue;
    if (!vtxUploaded){ qW.writeBuffer(gpu.vtxBuf, 0, f32.subarray(MEM_CUBE_PN, MEM_CUBE_PN + 216)); vtxUploaded = true; }
    const mdCount = i32[MEM_HDR + 31], vmAct = i32[MEM_HDR + 32], vmW = i32[MEM_HDR + 33];
    const instC = i32[MEM_HDR + 34], shC = i32[MEM_HDR + 35], wispC = i32[MEM_HDR + 36], vmIC = i32[MEM_HDR + 37];
    qW.writeBuffer(gpu.uniBuf, 0, f32.subarray(MEM_UNI, MEM_UNI + 64)); qW.writeBuffer(gpu.postUniBuf, 0, f32.subarray(MEM_POST_UNI, MEM_POST_UNI + 4));
    const up = (b, o, s, n) => { if (n > 0) qW.writeBuffer(b, o, f32.subarray(s, s + n)); };
    up(gpu.meshUniBuf, 0, MEM_MESH_UNI, mdCount * 64); if (vmAct) up(gpu.meshUniBuf, VM_SLOT * 256, MEM_MESH_UNI + VM_SLOT * 64, 20);
    up(gpu.instBuf, 0, MEM_INST, instC * 12); up(gpu.wispBuf, 0, MEM_WISP, wispC * 8); up(gpu.vmInstBuf, 0, MEM_VM_INST, vmIC * 12);
    const curM = mapCache[i32[MEM_UI + 17]] || mapCache[0], mByK = [curM.props, curM.exterior, meshes.opTorso, meshes.opLeg, ...meshes.weap];
    const enc = gpu.device.createCommandEncoder(), msaaV = gpu.hdrMsaa.createView(), hdrV = gpu.hdrTex.createView(), depV = gpu.depthMsaa.createView();
    const sp = enc.beginRenderPass({ colorAttachments: [], depthStencilAttachment: { view: gpu.shadowTex.createView(), depthClearValue: 1, depthLoadOp: 'clear', depthStoreOp: 'store' } });
    if (shC > 0){ sp.setPipeline(gpu.pipes.shadow); sp.setBindGroup(0, gpu.shadowBg); sp.setVertexBuffer(0, gpu.vtxBuf); sp.setVertexBuffer(1, gpu.instBuf); sp.draw(36, shC); }
    drawMeshes(sp, gpu.pipes.meshShadow, gpu.shadowBg, mdCount, mByK, i32, true); sp.end();
    const wp = enc.beginRenderPass({ colorAttachments: [{ view: msaaV, resolveTarget: hdrV, loadOp: 'clear', storeOp: 'store', clearValue: { r: 0.78, g: 0.68, b: 0.53, a: 1 } }], depthStencilAttachment: { view: depV, depthClearValue: 1, depthLoadOp: 'clear', depthStoreOp: 'store' } });
    wp.setPipeline(gpu.pipes.sky); wp.setBindGroup(0, gpu.shadowBg); wp.draw(3);
    if (instC > 0){ wp.setPipeline(gpu.pipes.world); wp.setBindGroup(0, gpu.mainBg); wp.setVertexBuffer(0, gpu.vtxBuf); wp.setVertexBuffer(1, gpu.instBuf); wp.draw(36, instC); }
    drawMeshes(wp, gpu.pipes.meshWorld, gpu.mainBg, mdCount, mByK, i32, false);
    if (wispC > 0){ wp.setPipeline(gpu.pipes.wisp); wp.setBindGroup(0, gpu.shadowBg); wp.setVertexBuffer(0, gpu.wispBuf); wp.draw(6, wispC); }
    wp.end();
    const aW = vmAct ? meshes.weap[vmW] : null;
    if (aW || vmIC > 0){
      const vp = enc.beginRenderPass({ colorAttachments: [{ view: msaaV, resolveTarget: hdrV, loadOp: 'load', storeOp: 'store' }], depthStencilAttachment: { view: depV, depthClearValue: 1, depthLoadOp: 'clear', depthStoreOp: 'store' } });
      if (aW){ vp.setPipeline(gpu.pipes.meshVm); vp.setBindGroup(0, gpu.mainBg); vp.setBindGroup(1, gpu.meshBg, [VM_SLOT * 256]); vp.setVertexBuffer(0, aW.vb); vp.setIndexBuffer(aW.ib, 'uint32'); vp.drawIndexed(aW.ic); }
      if (vmIC > 0){ vp.setPipeline(gpu.pipes.vm); vp.setBindGroup(0, gpu.mainBg); vp.setVertexBuffer(0, gpu.vtxBuf); vp.setVertexBuffer(1, gpu.vmInstBuf); vp.draw(36, vmIC); }
      vp.end();
    }
    const fsPass = (v, loadOp, pipe, bg) => { const p = enc.beginRenderPass({ colorAttachments: [{ view: v, loadOp, storeOp: 'store', clearValue: { r: 0, g: 0, b: 0, a: 1 } }] }); p.setPipeline(pipe); p.setBindGroup(0, bg); p.draw(3); p.end(); };
    for (let i = 0; i < 4; i++) fsPass(gpu.bloomTex[i].createView(), 'clear', i === 0 ? gpu.pipes.bloomPre : gpu.pipes.bloomDown, gpu.bloomDownBg[i]);
    for (let i = 0; i < 3; i++) fsPass(gpu.bloomTex[2 - i].createView(), 'load', gpu.pipes.bloomUp, gpu.bloomUpBg[i]);
    fsPass(gpu.ctx.getCurrentTexture().createView(), 'clear', gpu.pipes.combine, gpu.combineBg);
    qW.submit([enc.finish()]);
  }

  function blitRadar(i32, f32){
    const rc = q('[data-snap-radar]'), ctx = rc && rc.getContext('2d'); if (!ctx) return;
    const W = rc.width, H = rc.height, cx = W * 0.5, cy = H * 0.5, sc = W * f32[MEM_HDR + 88], half = f32[MEM_HDR + 89];
    ctx.clearRect(0, 0, W, H); ctx.fillStyle = 'rgba(24,21,17,0.68)'; ctx.fillRect(0, 0, W, H);
    ctx.save(); ctx.translate(cx, cy); ctx.rotate(-f32[MEM_HDR + 80]); ctx.translate(-f32[MEM_HDR + 77] * sc, -f32[MEM_HDR + 79] * sc);
    ctx.strokeStyle = 'rgba(242,236,225,0.44)'; ctx.lineWidth = 1.1; ctx.strokeRect(-half * sc, -half * sc, half * 2 * sc, half * 2 * sc);
    ctx.fillStyle = 'rgba(242,236,225,0.22)'; ctx.strokeStyle = 'rgba(242,236,225,0.40)'; ctx.lineWidth = 0.85;
    for (let i = 0, bc = i32[MEM_UI + 57]; i < bc; i++){
      const o = MEM_BRUSH + i * 5, rx = (f32[o] - f32[o + 2]) * sc, ry = (f32[o + 1] - f32[o + 3]) * sc, rw = f32[o + 2] * 2 * sc, rh = f32[o + 3] * 2 * sc;
      ctx.fillRect(rx, ry, rw, rh); ctx.strokeRect(rx, ry, rw, rh);
    }
    ctx.restore();
    if (f32[MEM_HDR + 87] > 0.1){ ctx.save(); ctx.strokeStyle = 'rgba(207,159,86,0.62)'; ctx.lineWidth = 1.6; ctx.beginPath(); ctx.arc(cx, cy, f32[MEM_HDR + 87] * sc, 0, Math.PI * 2); ctx.stroke(); ctx.restore(); }
    for (let i = 0, nb = i32[MEM_HDR + 38]; i < nb; i++){
      const o = MEM_RADAR + i * 6, bx = cx + f32[o] * cx, by = cy + f32[o + 1] * cy, elev = f32[o + 3], kind = Math.round(f32[o + 4]);
      ctx.save(); ctx.globalAlpha = Math.max(0.15, Math.min(1, f32[o + 2]));
      if (kind >= 5){
        ctx.fillStyle = kind === 6 ? '#66ad7b' : (kind === 7 ? '#d57f7f' : '#f2ece1'); ctx.strokeStyle = '#141210'; ctx.lineWidth = 1.2;
        ctx.beginPath(); ctx.arc(bx, by, 6, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
        ctx.fillStyle = '#141210'; ctx.font = '700 8px "JetBrains Mono",monospace'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
        ctx.fillText(String.fromCharCode(64 + Math.round(elev)), bx, by + 0.5);
      } else {
        ctx.fillStyle = kind === 3 ? '#66ad7b' : (kind === 4 ? '#f3c969' : '#ff443a'); ctx.beginPath();
        if (elev > 0.5){ ctx.moveTo(bx, by - 4.2); ctx.lineTo(bx + 3.8, by + 3); ctx.lineTo(bx - 3.8, by + 3); }
        else if (elev < -0.5){ ctx.moveTo(bx, by + 4.2); ctx.lineTo(bx + 3.8, by - 3); ctx.lineTo(bx - 3.8, by - 3); }
        else ctx.arc(bx, by, 3.1, 0, Math.PI * 2);
        ctx.closePath(); ctx.fill();
      }
      ctx.restore();
    }
    ctx.fillStyle = 'rgba(207,159,86,0.92)'; ctx.font = '700 9px "JetBrains Mono",monospace'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.fillText('N', Math.max(8, Math.min(W - 8, cx + f32[MEM_HDR + 82] * cx)), Math.max(9, Math.min(H - 9, cy + f32[MEM_HDR + 83] * cy)));
    ctx.save(); ctx.translate(cx, cy); ctx.fillStyle = '#f6d365'; ctx.strokeStyle = '#141210'; ctx.lineWidth = 1.3; ctx.beginPath(); ctx.moveTo(0, -6.5); ctx.lineTo(5, 4.8); ctx.lineTo(0, 2); ctx.lineTo(-5, 4.8); ctx.closePath(); ctx.fill(); ctx.stroke(); ctx.restore();
  }

  const wsSend = data => { if (ws && ws.readyState === 1) ws.send(JSON.stringify({ type: 'channel_message', channel: 'mp', data })); };
  const wsJoin = (room, isPriv) => { mpRoom = room; wsSend({ type: 'join', room, callsign: 'OPERATOR', isPrivate: !!isPriv }); };
  function initWS(){
    try {
      ws = new WebSocket(`${location.protocol === 'https:' ? 'wss:' : 'ws:'}//${location.host}/ws`); ws.binaryType = 'arraybuffer';
      ws.onmessage = ev => {
        if (ev.data instanceof ArrayBuffer){
          if (!wasmEx) return;
          const dv = new DataView(ev.data), op = dv.getUint8(0);
          if (op === 0x10 && ev.data.byteLength >= 4){
            const cnt = dv.getUint8(1), seen = new Set();
            for (let i = 0; i < cnt; i++){
              const o = 4 + i * 32, slot = dv.getUint8(o); if (slot === mpSlot || slot < 1 || slot > 7) continue; seen.add(slot);
              wasmEx.snap_mp_set_remote(slot, 1, dv.getFloat32(o+4,true), dv.getFloat32(o+8,true), dv.getFloat32(o+12,true), dv.getFloat32(o+16,true), dv.getFloat32(o+20,true), dv.getFloat32(o+24,true), dv.getUint8(o+1), dv.getUint8(o+2), dv.getUint8(o+3), dv.getInt16(o+28,true), dv.getInt16(o+30,true));
            }
            for (let s = 1; s <= 7; s++) if (!seen.has(s)) wasmEx.snap_mp_set_remote(s, 0, 0,0,0,0,0,0, 1,0,0,0,0);
          } else if (op === 0x11 && ev.data.byteLength >= 12 && dv.getUint8(2) === mpSlot) wasmEx.snap_mp_apply_dmg(dv.getFloat32(4, true), (dv.getUint8(3) & 4) ? 1 : 0);
          return;
        }
        let raw; try { raw = JSON.parse(ev.data); } catch { return; }
        const msg = (raw.type === 'channel_message' && raw.data) ? raw.data : raw;
        if (msg.type === 'connected' && urlRoom) wsJoin(urlRoom, true);
        if (msg.type === 'joined' || msg.type === 'room_info'){
          if (msg.slot) mpSlot = msg.slot; if (msg.room) mpRoom = msg.room; if (Array.isArray(msg.players)) mpPlayers = msg.players;
          setTxt('[data-room-code]', mpRoom);
          if (wasmEx && typeof msg.mapId === 'number'){ wasmEx.snap_mp_sync_room(msg.mapId, msg.modeId || 0, typeof msg.countdown === 'number' ? msg.countdown : -1, mpPlayers.length || 1); ensureMapMeshes(msg.mapId); }
        } else if (msg.type === 'match_start' && wasmEx){
          wasmEx.snap_mp_sync_room(msg.mapId || 0, msg.modeId || 0, 0, mpPlayers.length || 1); ensureMapMeshes(msg.mapId || 0);
          if (lastScreen === 2) wasmEx.snap_ui_action(1, 5);
        }
      };
    } catch(e){ console.warn('[SnapWS]', e); }
  }

  const nameOf = id => { const r = COPY.roster || []; return (id >= 0 && id < r.length) ? r[id].name : `REMOTE-${id - 6}`; };
  const rumble = (ms, st) => { const gp = navigator.getGamepads ? Array.from(navigator.getGamepads()).find(Boolean) : null; if (gp && gp.vibrationActuator && gp.vibrationActuator.playEffect) gp.vibrationActuator.playEffect('dual-rumble', { duration: ms, strongMagnitude: st, weakMagnitude: st * 0.5 }).catch(()=>{}); };
  const renderSB = (sel, i32) => {
    const tb = q(sel); if (!tb) return;
    let h = '';
    for (let r = 0; r < 7; r++){
      const id = i32[MEM_UI + 35 + r], self = id === 0, k = self ? i32[MEM_HDR + 8] : i32[MEM_UI + 41 + id], d = self ? i32[MEM_HDR + 9] : i32[MEM_UI + 47 + id];
      h += `<tr class="${self ? 'sb-self is-self' : (r === 0 ? 'is-winner' : '')}"><td>${nameOf(id)}</td><td class="vb-num">${self ? i32[MEM_HDR + 10] : k * 50}</td><td class="vb-num">${k}</td><td class="vb-num">${d}</td></tr>`;
    }
    tb.innerHTML = h;
  };

  function syncUI(i32, f32){
    const scr = i32[MEM_UI], paused = i32[MEM_UI + 2], w = i32[MEM_UI + 5], p1 = i32[MEM_UI + 6], p2 = i32[MEM_UI + 7], p3 = i32[MEM_UI + 8];
    const sens = i32[MEM_UI + 9], lay = i32[MEM_UI + 10], inv = i32[MEM_UI + 11], vib = i32[MEM_UI + 12], vol = i32[MEM_UI + 13], perf = i32[MEM_UI + 14];
    const focOpt = i32[MEM_UI + 15], selR = i32[MEM_UI + 16], mapId = i32[MEM_UI + 17], modeId = i32[MEM_UI + 18], isPriv = i32[MEM_UI + 19];
    const scoreLim = i32[MEM_UI + 20], botCnt = i32[MEM_UI + 21], voteDone = i32[MEM_UI + 22], hoverCls = i32[MEM_UI + 24], cdSec = Math.max(0, Math.ceil(f32[MEM_UI + 54]));
    ensureMapMeshes(mapId); document.body.classList.toggle('show-perf-overlay', perf === 1);
    cls('.snap-perf-pill', 'is-visible', scr === 6 && paused === 0 && perf === 1);
    if (scr !== lastScreen || paused !== lastPaused){
      lastScreen = scr; lastPaused = paused;
      const scrName = (COPY.screens && COPY.screens[scr]) || 'TITLE', live = scr === 6 && paused === 0;
      qa('[data-screen]').forEach(s => s.classList.toggle('is-hidden', s.getAttribute('data-screen') !== scrName));
      cls('[data-snap-hud]', 'is-hidden', !live); cls('[data-snap-pause]', 'is-hidden', scr !== 6 || paused === 0); cls('[data-mw2-backdrop]', 'is-active', scr !== 0 && scr !== 6);
      [el, document.body].forEach(n => { n.classList.toggle('screen-play', live); n.classList.toggle('is-paused', paused !== 0); });
      if (scr === 6 && paused === 1){ setTxt('[data-pi-kd]', (i32[MEM_HDR + 44] / 100).toFixed(2)); setTxt('[data-pi-score]', String(i32[MEM_HDR + 10])); setTxt('[data-pi-streak]', String(i32[MEM_HDR + 11])); setTxt('[data-pi-k]', `${i32[MEM_HDR + 8]}/${i32[MEM_HDR + 9]}`); }
      if (scr === 7){ setTxt('[data-snap-victory-stats]', `${i32[MEM_HDR + 8]} KILLS • ${i32[MEM_HDR + 9]} DEATHS • SCORE ${i32[MEM_HDR + 10]}`); setTxt('[data-victory-sub]', `${COPY.modes[modeId]} • ${COPY.maps[mapId]}`); setTxt('[data-vb-meta]', `${COPY.maps[mapId]} • ${COPY.modes[modeId]}`); renderSB('[data-victory-sb-body]', i32); }
    }
    const uiKey = `${scr}|${w}|${p1}|${p2}|${p3}|${sens}|${lay}|${inv}|${vib}|${vol}|${perf}|${focOpt}|${selR}|${mapId}|${modeId}|${isPriv}|${scoreLim}|${botCnt}|${voteDone}|${hoverCls}|${cdSec}|${mpRoom}|${mpPlayers.length}`;
    if (uiKey === lastUiKey) return; lastUiKey = uiKey; audio.setVol(vol / 10);
    setTxt('[data-lobby-title]', isPriv ? 'PRIVATE MATCH' : COPY.modes[modeId]); setTxt('[data-lobby-countdown]', isPriv ? 'WAITING FOR HOST TO START' : `MATCH STARTING IN 0:${String(cdSec).padStart(2, '0')}`);
    setTxt('[data-lobby-map-name]', COPY.maps[mapId]); setTxt('[data-lobby-mode-name]', COPY.modes[modeId]); setTxt('[data-choose-sub]', `${COPY.maps[mapId]} • ${COPY.modes[modeId]}`);
    setTxt('[data-sb-title]', `${COPY.modes[modeId]}  //  ${COPY.maps[mapId]}  (LIMIT ${scoreLim})`); setTxt('[data-pr-map]', COPY.maps[mapId]); setTxt('[data-pr-mode]', COPY.modes[modeId]);
    setTxt('[data-pr-limit]', String(scoreLim)); setTxt('[data-pr-bots]', String(botCnt)); setTxt('[data-room-code]', mpRoom); setTxt('[data-roster-sub]', `${Math.max(1, mpPlayers.length)} human in room`);
    cls('[data-private-rules]', 'is-hidden', isPriv === 0); qa('[data-map-bp]').forEach(bp => bp.classList.toggle('is-hidden', Number(bp.dataset.mapBp) !== mapId));
    setTxt('[data-act="lobby-vote"] .mi-txt', voteDone ? 'MAP VOTED' : 'VOTE TO SKIP'); qa('.roster-row').forEach((r, i) => r.classList.toggle('is-selected', i === selR));
    const rc = COPY.roster[selR] || COPY.roster[0]; setTxt('[data-cc-title]', rc.title); setTxt('[data-cc-tag]', `[${rc.tag}] ${rc.name}`); setTxt('[data-cc-rank]', `LV ${rc.rank} • ${rc.motto}`);
    [['cac-weapon','cacWeapon',w],['cac-preset','cacPreset',w],['cac-p1','cacP1',p1],['cac-p2','cacP2',p2],['cac-p3','cacP3',p3]].forEach(([a,d,v]) => qa(`[data-${a}]`).forEach(b => b.classList.toggle('is-active', Number(b.dataset[d]) === v)));
    const wc = COPY.weapons[w] || COPY.weapons[0]; setTxt('[data-cac-weap-name]', wc.full); setTxt('[data-cac-weap-cls]', wc.cls); setTxt('[data-cac-weap-desc]', wc.desc);
    ['dmg','rng','acc','mob','rof'].forEach((k, i) => { const a = q(`[data-stat-${k}]`), b = q(`[data-stat-${k}-bonus]`); if (a) a.style.width = `${i32[MEM_UI + 25 + i]}%`; if (b) b.style.width = `${i32[MEM_UI + 30 + i]}%`; });
    [p1, p2, p3].forEach((pv, i) => { const pk = COPY.perks[i][pv]; setTxt(`[data-cac-p${i+1}-name]`, pk[0]); setTxt(`[data-cac-p${i+1}-desc]`, pk[1]); });
    const cp = COPY.classes[hoverCls] || COPY.classes[0], cwc = COPY.weapons[cp.w < 0 ? w : cp.w] || COPY.weapons[0];
    setTxt('[data-cp-title]', cp.title); setTxt('[data-cp-role]', cp.role); setTxt('[data-cp-primary]', cwc.full); setTxt('[data-cp-primary-cls]', cwc.cls);
    setTxt('[data-cp-p1]', COPY.perks[0][cp.p1 < 0 ? p1 : cp.p1][0]); setTxt('[data-cp-p2]', COPY.perks[1][cp.p2 < 0 ? p2 : cp.p2][0]); setTxt('[data-cp-p3]', COPY.perks[2][cp.p3 < 0 ? p3 : cp.p3][0]);
    setTxt('[data-opt-sens-val]', COPY.sens[sens] || String(sens)); setTxt('[data-opt-layout-val]', COPY.layouts[lay]); setTxt('[data-opt-invert-val]', COPY.enDis[inv]);
    setTxt('[data-opt-vib-val]', COPY.enDis[vib]); setTxt('[data-opt-vol-val]', `${vol * 10}%`); setTxt('[data-opt-perf-val]', COPY.onOff[perf]);
    qa('.opt-row').forEach((r, i) => { r.classList.toggle('is-active', i === focOpt); if (i === focOpt){ setTxt('#opt-desc-title', r.dataset.optTitle || ''); setTxt('#opt-desc-body', r.dataset.optDesc || ''); } });
  }

  function syncHUD(i32, f32){
    if (i32[MEM_UI] !== 6 || i32[MEM_UI + 2] !== 0) return;
    const vib = i32[MEM_UI + 12];
    const ev = (o, fn, ms, st) => { if (i32[MEM_HDR + o] > 0){ fn(i32[MEM_HDR + o]); if (vib && ms) rumble(ms, st); } };
    ev(16, () => audio.shot(i32[MEM_HDR + 1]), 55, 0.45); ev(17, v => audio.hit(v), 45, 0.35);
    ev(18, () => audio.kill(), 110, 0.72); ev(19, () => audio.hurt(), 130, 0.85); ev(20, () => audio.uav());
    ev(21, () => audio.boom(0), 240, 0.95); ev(22, () => audio.streak()); ev(26, () => audio.botShot(f32[MEM_HDR + 93], f32[MEM_HDR + 94]));
    ev(27, () => audio.knife()); ev(28, () => audio.boom(0), 160, 0.8); ev(29, () => audio.boom(1), 140, 0.6);
    const kfc = i32[MEM_HDR + 53];
    if (kfc > 0){
      for (let i = 0; i < kfc; i++){
        const kb = MEM_HDR + 96 + i * 4, kr = i32[kb], vc = i32[kb + 1], wp = COPY.kfWeap[i32[kb + 2]] || 'M4A1';
        killfeed.unshift(`<div class="kf-row"><span class="${kr === 0 ? 'kf-self' : 'kf-en'}">${nameOf(kr)}</span> <span class="kf-weap">[${wp}${i32[kb + 3] ? ' HS' : ''}]</span> <span class="${vc === 0 ? 'kf-self' : 'kf-en'}">${nameOf(vc)}</span></div>`);
      }
      if (killfeed.length > 4) killfeed.length = 4;
      const kf = q('[data-snap-killfeed]'); if (kf) kf.innerHTML = killfeed.join('');
    }
    const xh = q('[data-snap-xhair]');
    if (xh){
      const gap = f32[MEM_HDR + 64]; xh.style.opacity = f32[MEM_HDR + 65].toFixed(3);
      qa('[data-xh]').forEach(t => { const d = t.dataset.xh; t.style.transform = d === 't' ? `translate(-50%,${-gap}px)` : (d === 'b' ? `translate(-50%,${gap}px)` : (d === 'l' ? `translate(${-gap}px,-50%)` : `translate(${gap}px,-50%)`)); });
    }
    cls('[data-snap-hitmarker]', 'is-active', f32[MEM_HDR + 74] > 0.001); cls('[data-snap-hitmarker]', 'is-kill', i32[MEM_HDR + 24] === 2);
    cls('[data-snap-scope]', 'is-active', i32[MEM_HDR + 39] === 1); cls('[data-scope-breath]', 'is-active', i32[MEM_HDR + 39] === 1 && i32[MEM_HDR + 40] === 0);
    const vg = q('[data-snap-vignette]'); if (vg) vg.style.opacity = f32[MEM_HDR + 66].toFixed(3);
    const ha = q('[data-hurt-arc]'); if (ha){ ha.style.opacity = f32[MEM_HDR + 86].toFixed(3); ha.style.transform = `translate(-50%,-50%) rotate(${f32[MEM_HDR + 85].toFixed(1)}deg)`; }
    const popOn = f32[MEM_HDR + 70] > 0.01, medOn = f32[MEM_HDR + 71] > 0.01, rspT = f32[MEM_HDR + 75], kcOn = i32[MEM_HDR + 45] === 1;
    cls('[data-snap-popup]', 'is-active', popOn); if (popOn) setTxt('[data-snap-popup]', `+${i32[MEM_HDR + 48]}`);
    cls('[data-snap-medal]', 'is-active', medOn); if (medOn) setTxt('[data-snap-medal]', (COPY.medals && COPY.medals[i32[MEM_HDR + 49]]) || 'KILL');
    cls('[data-snap-respawn]', 'is-active', rspT > 0.05); if (rspT > 0.05) setTxt('[data-snap-respawn]', `KILLED IN ACTION • RESPAWN ${rspT.toFixed(1)}s`);
    cls('[data-killcam-bar]', 'is-active', kcOn); if (kcOn) setTxt('[data-kc-footer]', `${nameOf(i32[MEM_HDR + 56])} [${COPY.kfWeap[i32[MEM_HDR + 58]] || 'M4A1'}] ${nameOf(i32[MEM_HDR + 57])}`);
    const isDom = i32[MEM_UI + 18] === 2; cls('[data-dom-flags]', 'is-hidden', !isDom);
    if (isDom) qa('[data-dom-flag]').forEach((f, idx) => { const ow = i32[MEM_HDR + 50 + idx], prg = f32[MEM_HDR + 90 + idx], pt = i32[MEM_UI + 55]; f.classList.toggle('is-neutral', ow === 0); f.classList.toggle('is-friendly', ow === pt); f.classList.toggle('is-hostile', ow > 0 && ow !== pt); f.classList.toggle('is-contested', prg > 0.02 && prg < 0.98); });
    const mt = Math.max(0, Math.floor(f32[MEM_HDR + 72])); setTxt('[data-hud-timer]', `${Math.floor(mt / 60)}:${String(mt % 60).padStart(2, '0')}`);
    setTxt('[data-hud-my-k]', String(i32[MEM_HDR + 59])); setTxt('[data-hud-en-k]', String(i32[MEM_HDR + 60]));
    const mb = q('[data-hud-my-bar]'), eb = q('[data-hud-en-bar]'); if (mb) mb.style.width = `${f32[MEM_HDR + 68].toFixed(1)}%`; if (eb) eb.style.width = `${f32[MEM_HDR + 69].toFixed(1)}%`;
    const stEl = q('[data-hud-status]'); if (stEl){ const c = i32[MEM_HDR + 43]; stEl.textContent = COPY.status[c + 1]; stEl.classList.toggle('is-win', c > 0); stEl.classList.toggle('is-lose', c < 0); stEl.classList.toggle('is-tie', c === 0); }
    const stk = i32[MEM_HDR + 11];
    [['uav', 13, 3, 'UAV'], ['strike', 14, 5, 'STRIKE'], ['harrier', 15, 7, 'HARRIER']].forEach(([k, off, req, nm]) => {
      const s = i32[MEM_HDR + off]; cls(`[data-streak-row="${k}"]`, 'is-ready', s === 1); cls(`[data-streak-row="${k}"]`, 'is-active', s === 2);
      setTxt(`[data-${k}-lbl]`, s === 2 ? `${nm} ACTIVE` : (s === 1 ? `${nm} READY` : `${Math.min(stk, req)}/${req} ${nm}`));
    });
    cls('[data-reload-hint]', 'is-active', i32[MEM_HDR + 42] === 1); cls('[data-snap-reload-bar]', 'is-active', f32[MEM_HDR + 73] > 0.001);
    const rf = q('[data-snap-reload-fill]'); if (rf) rf.style.width = `${(f32[MEM_HDR + 73] * 100).toFixed(1)}%`;
    const fa = i32[MEM_HDR + 46], sa = i32[MEM_HDR + 47]; setTxt('[data-frag-cnt]', String(fa)); setTxt('[data-stun-cnt]', String(sa));
    cls('[data-equip-frag]', 'is-empty', fa <= 0); cls('[data-equip-stun]', 'is-empty', sa <= 0);
    const w = i32[MEM_HDR + 1], mag = i32[MEM_HDR + 4], mcap = i32[MEM_HDR + 5], res = i32[MEM_HDR + 6], low = i32[MEM_HDR + 41], ak = `${w}|${mag}|${mcap}|${res}|${i32[MEM_HDR + 2]}|${low}`;
    if (ak !== lastAmmoKey){
      lastAmmoKey = ak; setTxt('[data-snap-res]', String(res)); setTxt('[data-snap-weap-name]', (COPY.weapons[w] && COPY.weapons[w].short) || 'M4A1'); setTxt('[data-hud-stance]', COPY.stances[i32[MEM_HDR + 2]] || 'STAND');
      const tk = q('[data-ammo-ticks]'); if (tk){ const n = Math.min(30, mcap); let h = ''; for (let i = 0; i < n; i++) h += `<span class="ammo-tick ${i < mag ? (low ? 'is-low' : 'is-on') : 'is-off'}"></span>`; tk.innerHTML = h; }
    }
    const sbOpen = i32[MEM_UI + 4] === 1; cls('[data-snap-scoreboard]', 'is-active', sbOpen); if (sbOpen) renderSB('[data-snap-sb-body]', i32);
  }

  function frame(ts){
    if (destroyed) return; rafId = requestAnimationFrame(frame);
    const dt = lastTs ? Math.min(0.05, Math.max(0.001, (ts - lastTs) / 1000)) : 0.016; lastTs = ts;
    if (!wasmEx || !wasmEx.snap_frame_tick) return;
    const gp = navigator.getGamepads ? Array.from(navigator.getGamepads()).find(Boolean) : null;
    document.body.classList.toggle('has-gamepad', !!gp);
    let plx = 0, ply = 0, prx = 0, pry = 0, pbtns = gp ? (1 << 16) : 0;
    if (gp){ plx = gp.axes[0] || 0; ply = gp.axes[1] || 0; prx = gp.axes[2] || 0; pry = gp.axes[3] || 0; for (let b = 0; b < 16; b++) if (gp.buttons[b] && (gp.buttons[b].pressed || gp.buttons[b].value > 0.35)) pbtns |= (1 << b); }
    const k = keys;
    const kmask = (k.KeyW||k.ArrowUp?1:0)|(k.KeyS||k.ArrowDown?2:0)|(k.KeyA||k.ArrowLeft?4:0)|(k.KeyD||k.ArrowRight?8:0)|
      (k.Space?16:0)|(k.ShiftLeft||k.ShiftRight?32:0)|(k.KeyC?64:0)|(k.KeyZ||k.ControlLeft?128:0)|
      (mouseFire?256:0)|(mouseAds?512:0)|(k.KeyR?1024:0)|(k.Digit1?2048:0)|(k.Digit2?4096:0)|(k.Digit3?8192:0)|(k.Digit4?32768:0)|(k.Digit5?65536:0)|(k.Digit6?131072:0);
    const mdx = pendingDx, mdy = pendingDy, wd = pendingWheel, em = extraMask; pendingDx = pendingDy = pendingWheel = extraMask = 0;
    const c = liveCanvas(), aspect = c && c.clientHeight > 0 ? c.clientWidth / c.clientHeight : 16 / 9;
    const mem0 = new Int32Array(wasmEx.memory.buffer), curM = mapCache[mem0[MEM_UI + 17]] || mapCache[0];
    wasmEx.snap_set_meshes((curM.props?1:0)|(curM.exterior?2:0)|(meshes.opTorso&&meshes.opLeg?4:0)|(meshes.weap[mem0[MEM_HDR + 1]]?8:0));
    const t0 = performance.now(); wasmEx.snap_frame_tick(dt, aspect, mdx, mdy, plx, ply, prx, pry, pbtns, kmask, em, wd);
    simMsAvg = simMsAvg * 0.9 + (performance.now() - t0) * 0.1;
    const buf = wasmEx.memory.buffer, i32 = new Int32Array(buf), f32 = new Float32Array(buf);
    renderGPU(i32, f32); syncUI(i32, f32); syncHUD(i32, f32);
    if (i32[MEM_UI] === 6 && i32[MEM_UI + 2] === 0) blitRadar(i32, f32);
    if (ws && ws.readyState === 1 && mpSlot > 0 && i32[MEM_UI] === 6){
      if (ts - mpLastPoseTs >= 40){
        mpLastPoseTs = ts; const pkt = new ArrayBuffer(32), dv = new DataView(pkt);
        [0x01, mpSlot, i32[MEM_HDR + 1], i32[MEM_HDR + 61]].forEach((v, i) => dv.setUint8(i, v));
        [77, 78, 79, 80, 81, 76].forEach((o, i) => dv.setFloat32(4 + i * 4, f32[MEM_HDR + o], true));
        dv.setInt16(28, i32[MEM_HDR + 8], true); dv.setInt16(30, i32[MEM_HDR + 9], true); ws.send(pkt);
      }
      if (i32[MEM_HDR + 54] > 0){
        const hp = new ArrayBuffer(12), dv = new DataView(hp);
        [0x02, mpSlot, i32[MEM_HDR + 54], i32[MEM_HDR + 55] ? 1 : 0].forEach((v, i) => dv.setUint8(i, v));
        dv.setFloat32(4, f32[MEM_HDR + 95], true); dv.setUint8(8, i32[MEM_HDR + 1]); ws.send(hp);
      }
    }
    fpsAccum += dt; fpsFrames++;
    if (fpsAccum >= 0.45){ setTxt('[data-snap-perf]', `${Math.round(fpsFrames / fpsAccum)} FPS • ${simMsAvg.toFixed(1)} ms`); fpsAccum = 0; fpsFrames = 0; }
  }

  function bindExports(ex){
    wasmEx = ex; ex.snap_init_map(0, 0); initGPU(); initWS();
    const act = (id, arg = 0) => { ex.snap_ui_action(id, arg); syncUI(new Int32Array(ex.memory.buffer), new Float32Array(ex.memory.buffer)); };
    const exitPL = () => { if (document.pointerLockElement) document.exitPointerLock(); };
    const SIMPLE_ACT = { 'enter-main':[1,1], 'main-cac':[3,0], 'lobby-cac':[3,0], 'choose-cac':[3,0], 'main-options':[4,0], 'lobby-options':[4,0], 'back-title':[1,0], 'victory-main':[1,1], 'cac-back':[2,0], 'opt-back':[2,0], 'choose-back':[2,0] };
    el.addEventListener('click', ev => {
      const t = ev.target.closest('[data-act],[data-cac-weapon],[data-cac-preset],[data-cac-p1],[data-cac-p2],[data-cac-p3],[data-opt-step],[data-opt],[data-pr-step],[data-spawn-class],[data-roster-idx],[data-snap-resume],[data-snap-change-class],[data-snap-menu],[data-snap-redeploy]');
      if (!t) return; audio.ensure(); audio.select();
      const a = t.dataset.act;
      if (a && SIMPLE_ACT[a]) act(SIMPLE_ACT[a][0], SIMPLE_ACT[a][1]);
      else if (a === 'play-online' || a === 'private-match'){ act(a === 'play-online' ? 23 : 24, 0); wsJoin(urlRoom || (a === 'play-online' ? 'PUBLIC' : 'NEW'), a === 'private-match'); }
      else if (a === 'lobby-start' || a === 'lobby-vote' || a === 'lobby-leave'){ wsSend({ type: a === 'lobby-start' ? 'start_match' : (a === 'lobby-vote' ? 'vote_skip' : 'leave') }); act(a === 'lobby-vote' ? 27 : 1, a === 'lobby-start' ? 5 : (a === 'lobby-leave' ? 1 : 0)); }
      else if (a === 'pause-options'){ exitPL(); act(19, 0); }
      else if (a === 'copy-room-link'){ if (navigator.clipboard) navigator.clipboard.writeText(`${location.origin}${location.pathname}?room=${mpRoom}`).catch(()=>{}); t.classList.add('is-copied'); t.textContent = 'COPIED'; setTimeout(() => { t.classList.remove('is-copied'); t.textContent = 'COPY LINK'; }, 1400); }
      else if (t.dataset.cacWeapon != null || t.dataset.cacPreset != null) act(5, Number(t.dataset.cacWeapon ?? t.dataset.cacPreset));
      else if (t.dataset.cacP1 != null || t.dataset.cacP2 != null || t.dataset.cacP3 != null) act(t.dataset.cacP1 != null ? 6 : (t.dataset.cacP2 != null ? 7 : 8), Number(t.dataset.cacP1 ?? t.dataset.cacP2 ?? t.dataset.cacP3));
      else if (t.dataset.optStep || t.dataset.opt){ const idx = COPY.optKeys.indexOf(t.dataset.optTarget || t.dataset.opt); if (idx >= 0){ act(11, idx); act(t.dataset.optStep === 'prev' ? 10 : 9, idx); } }
      else if (t.dataset.prStep){
        const i32 = new Int32Array(ex.memory.buffer), d = t.dataset.prStep === 'next' ? 1 : -1, k = t.dataset.prKey;
        if (k === 'map') act(25, (i32[MEM_UI + 17] + d + 3) % 3); else if (k === 'mode') act(26, (i32[MEM_UI + 18] + d + 4) % 4);
        else if (k === 'limit') act(33, Math.max(5, Math.min(200, i32[MEM_UI + 20] + d * 5))); else if (k === 'bots') act(32, (i32[MEM_UI + 21] + d + 7) % 7);
        const ni = new Int32Array(ex.memory.buffer); wsSend({ type: 'set_rules', mapId: ni[MEM_UI + 17], modeId: ni[MEM_UI + 18], scoreLimit: ni[MEM_UI + 20] });
      } else if (t.dataset.spawnClass){ const sc = t.dataset.spawnClass; killfeed = []; const kf = q('[data-snap-killfeed]'); if (kf) kf.innerHTML = ''; act(sc === 'sniper' ? 13 : 12, sc === 'custom' ? -1 : (sc === 'assault' ? 0 : 2)); safeLock(); }
      else if (t.dataset.rosterIdx != null) act(20, Number(t.dataset.rosterIdx));
      else if (t.hasAttribute('data-snap-resume')){ act(15, 0); safeLock(); }
      else if (t.hasAttribute('data-snap-change-class') || t.hasAttribute('data-snap-menu')){ exitPL(); act(t.hasAttribute('data-snap-change-class') ? 17 : 18, 0); }
      else if (t.hasAttribute('data-snap-redeploy')) act(1, 2);
    });
    el.addEventListener('mouseover', ev => {
      const it = ev.target.closest('.mw2-item,.opt-row,.roster-row'); if (!it) return;
      if (it.classList.contains('mw2-item')){ const p = it.closest('.mw2-menu-list'); if (p) p.querySelectorAll('.mw2-item').forEach(x => x.classList.toggle('is-active', x === it)); if (it.dataset.hoverCls != null) act(30, Number(it.dataset.hoverCls)); }
      else if (it.classList.contains('opt-row')){ const idx = COPY.optKeys.indexOf(it.dataset.opt); if (idx >= 0) act(11, idx); }
    });
    window.addEventListener('keydown', ev => {
      keys[ev.code] = true;
      if (lastScreen === 0 && (ev.code === 'Enter' || ev.code === 'Space')){ ev.preventDefault(); audio.ensure(); audio.select(); act(1, 1); return; }
      if (ev.code === 'Escape' && (lastScreen === 3 || lastScreen === 4 || lastScreen === 5)){ audio.select(); act(2, 0); return; }
      if (lastScreen === 4 && ['ArrowLeft','ArrowRight','ArrowUp','ArrowDown'].includes(ev.code)){
        ev.preventDefault(); const foc = new Int32Array(ex.memory.buffer)[MEM_UI + 15];
        if (ev.code === 'ArrowLeft' || ev.code === 'ArrowRight'){ audio.select(); act(ev.code === 'ArrowLeft' ? 10 : 9, foc); } else { audio.hover(); act(11, (foc + (ev.code === 'ArrowDown' ? 1 : 5)) % 6); }
        return;
      }
      if ((lastScreen !== 6 || lastPaused === 1) && lastScreen !== 0 && ['ArrowUp','ArrowDown','Enter'].includes(ev.code)){
        const rootS = lastScreen === 6 ? q('[data-snap-pause]') : q(`[data-screen="${(COPY.screens && COPY.screens[lastScreen]) || ''}"]`);
        const items = rootS ? Array.from(rootS.querySelectorAll('.mw2-item,.cac-choice')) : [];
        if (items.length){ ev.preventDefault(); const ci = Math.max(0, items.findIndex(x => x.classList.contains('is-active'))); if (ev.code === 'Enter') items[ci].click(); else { const ni = (ci + (ev.code === 'ArrowDown' ? 1 : items.length - 1)) % items.length; items.forEach((x, k) => x.classList.toggle('is-active', k === ni)); audio.hover(); } return; }
      }
      if (ev.code === 'Tab'){ ev.preventDefault(); act(21, 1); }
      if (lastScreen === 6){
        if (ev.code === 'KeyP' || (ev.code === 'Escape' && !pointerLocked)){ ev.preventDefault(); act(14, 0); return; }
        if (lastPaused === 0){ if (ev.code === 'KeyV') extraMask |= 1; else if (ev.code === 'KeyG') extraMask |= 2; else if (ev.code === 'KeyE') extraMask |= 4; else if (ev.code === 'KeyQ') extraMask |= 8; }
      }
    });
    window.addEventListener('keyup', ev => { keys[ev.code] = false; if (ev.code === 'Tab') act(21, 0); });
    window.addEventListener('mousemove', ev => { if (pointerLocked){ pendingDx += ev.movementX || 0; pendingDy += ev.movementY || 0; } });
    window.addEventListener('mousedown', ev => { if (lastScreen !== 6 || lastPaused !== 0) return; if (!pointerLocked && ev.target === liveCanvas()){ audio.ensure(); safeLock(); } if (ev.button === 0) mouseFire = true; if (ev.button === 2) mouseAds = true; });
    window.addEventListener('mouseup', ev => { if (ev.button === 0) mouseFire = false; if (ev.button === 2) mouseAds = false; });
    window.addEventListener('wheel', ev => { if (lastScreen === 6 && lastPaused === 0) pendingWheel += ev.deltaY > 0 ? 1 : -1; }, { passive: true });
    window.addEventListener('contextmenu', ev => { if (lastScreen === 6) ev.preventDefault(); });
    document.addEventListener('pointerlockchange', () => { pointerLocked = (document.pointerLockElement === liveCanvas()); if (!pointerLocked){ mouseFire = false; mouseAds = false; } act(16, pointerLocked ? 1 : 0); });
    if (urlRoom) act(24, 0);
    rafId = requestAnimationFrame(frame);
  }
  return { bindExports };
};
})();
"""
end

function _snap_hydrate_js(_analysis, _sig_idx, _component_name)::Vector{String}
    return String[]
end

function register_snap_host_extension!()
    Therapy.register_host_extension!(Therapy.HostExtension(
        name = "snap_webgpu",
        host_modules = ["snap_host"],
        runtime_js = _snap_runtime_js,
        phase2_exprs = _snap_phase2_exprs,
        hydrate_js = _snap_hydrate_js,
        watch_files = [
            joinpath(@__DIR__, "SnapWebGPU.jl"),
            joinpath(@__DIR__, "..", "SnapSim", "SnapSim.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapEngine.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapMath.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapScene.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapRadar.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapUI.jl"),
            joinpath(@__DIR__, "..", "..", "static", "shaders", "world_pbr.wgsl"),
            joinpath(@__DIR__, "..", "..", "static", "shaders", "post_bloom.wgsl"),
            joinpath(@__DIR__, "..", "..", "static", "shaders", "mipmap.wgsl"),
        ],
    ))
end

# SnapWebGPU.jl - Pure-Julia WasmGC Zero-Copy Linear Memory Bridge + Thin WebGPU 4x MSAA / Multiplayer FFI
# ALL physics, gunplay, AI, 4x4 matrix math, camera springs, particles, killstreaks, HUD formulas,
# input processing, radar projection, killfeed ring, and menu/options/pause/scoreboard state run in compiled Julia Wasm.
# JavaScript in _snap_runtime_js() is strictly the cleanly formatted irreducible browser FFI shim.

function _snap_phase2_exprs(analysis, _sig_idx, _island_mod)
    if !occursin("data-snap-arena", analysis.html)
        return (Expr[], Expr[])
    end

    sig_sync_stmts = if length(analysis.signals) >= 22
        Expr[
            :(_batch_start()),
            :(_S0()(ui.screen)),
            :(_S1()(ui.paused)),
            :(_S2()(ui.weapon)),
            :(_S3()(ui.perk1)),
            :(_S4()(ui.perk2)),
            :(_S5()(ui.perk3)),
            :(_S6()(ui.map_id)),
            :(_S7()(ui.mode_id)),
            :(_S8()(ui.is_private)),
            :(_S9()(ui.sensitivity)),
            :(_S10()(ui.button_layout)),
            :(_S11()(ui.look_inversion)),
            :(_S12()(ui.vibration)),
            :(_S13()(ui.volume)),
            :(_S14()(ui.perf_overlay)),
            :(_S15()(ui.focused_opt)),
            :(_S16()(ui.selected_roster)),
            :(_S17()(ui.hover_class)),
            :(_S18()(ui.score_limit)),
            :(_S19()(ui.bot_count)),
            :(_S20()(ui.vote_skip_done)),
            :(_S21()(ui.cac_slot)),
            :(_batch_end()),
        ]
    else
        Expr[]
    end

    p2 = Expr[
        quote
            const _MEM_HEADER_OFF    = Int32(0)      # 512 B (128 x 32-bit, idx 0)
            const _MEM_UI_OFF        = Int32(512)    # 512 B (128 x 32-bit, idx 128)
            const _MEM_POST_UNI_OFF  = Int32(1024)   # 16 B  (4 f32, idx 256)
            const _MEM_UNI_OFF       = Int32(1280)   # 256 B (64 f32, idx 320)
            const _MEM_MESH_UNI_OFF  = Int32(1536)   # 16384 B (64 * 64 f32, idx 384)
            const _MEM_MESH_META_OFF = Int32(17920)  # 768 B (64 * 3 i32, idx 4480)
            const _MEM_INST_OFF      = Int32(18688)  # 49152 B (1024 * 12 f32, idx 4672)
            const _MEM_WISP_OFF      = Int32(67840)  # 2048 B (64 * 8 f32, idx 16960)
            const _MEM_VM_INST_OFF   = Int32(69888)  # 7680 B (160 * 12 f32, idx 17472)
            const _MEM_RADAR_OFF     = Int32(77568)  # 768 B (32 * 6 f32, idx 19392)
            const _MEM_BRUSH_OFF     = Int32(78336)  # 5120 B (256 * 5 f32, idx 19584)
            const _MEM_CUBE_PN_OFF   = Int32(83456)  # 864 B (216 f32, idx 20864)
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
                    @inbounds hx = st.b_hx[i]
                    @inbounds hz = st.b_hz[i]
                    # Include architectural brushes AND structural MAT_PROP cover (fuselages, turbines, jetbridge)
                    if cy <= 4.2 && mat != Int32(7) && (mat != Int32(9) || hx >= 0.45 || hz >= 0.45)
                        base = rc * Int32(5)
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base,            Float32(st.b_cx[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(1), Float32(st.b_cz[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(2), Float32(hx))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(3), Float32(hz))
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
                    @inbounds _lm_i32!(b, Int32(41) + i, ui.sb_scores[i])
                    @inbounds _lm_i32!(b, Int32(48) + i, ui.sb_kills[i])
                    @inbounds _lm_i32!(b, Int32(55) + i, ui.sb_deaths[i])
                    i += Int32(1)
                end
                _lm_f32!(b, Int32(63), ui.lobby_countdown)
                _lm_i32!(b, Int32(64), st.player_team)
                _lm_i32!(b, Int32(65), st.active_bot_count)
                @inbounds _lm_i32!(b, Int32(66), _SNAP_BRUSH_CNT[1])
                _lm_i32!(b, Int32(67), ui.cac_slot)
                @inbounds begin
                    _lm_i32!(b, Int32(68), ui.sb_order[8])
                    _lm_i32!(b, Int32(69), ui.sb_scores[8])
                    _lm_i32!(b, Int32(70), ui.sb_kills[8])
                    _lm_i32!(b, Int32(71), ui.sb_deaths[8])
                end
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
                slot::Int32, active::Int32,
                x::Float32, y::Float32, z::Float32,
                yaw::Float32, pitch::Float32, hp::Float32,
                team::Int32, weap::Int32, flags::Int32,
                kills::Int32, deaths::Int32,
            )::Int32
                @noinline
                st = _SNAP_STATE
                Main.snap_set_remote_player!(
                    st, slot, active,
                    Float64(x), Float64(y), Float64(z),
                    Float64(yaw), Float64(pitch), Float64(hp),
                    team, weap, flags, kills, deaths,
                )
                return st.active_bot_count
            end

            Base.@ccallable "snap_mp_apply_dmg" function _snap_mp_apply_dmg(
                dmg::Float32, killed::Int32, shooter_slot::Int32, weap::Int32,
            )::Int32
                @noinline
                st = _SNAP_STATE
                Main.snap_mp_apply_dmg!(st, dmg, killed, shooter_slot, weap)
                return unsafe_trunc(Int32, floor(st.hp + 0.5))
            end

            Base.@ccallable "snap_mp_credit_kill" function _snap_mp_credit_kill(
                target_slot::Int32, is_head::Int32, is_wallbang::Int32, weap::Int32,
            )::Int32
                @noinline
                st = _SNAP_STATE
                Main.snap_mp_credit_kill!(st, target_slot, is_head, is_wallbang, weap)
                return st.kills
            end

            Base.@ccallable "snap_mp_sync_room" function _snap_mp_sync_room(
                map_id::Int32, mode_id::Int32, countdown::Float32, humans::Int32,
                team::Int32, slot::Int32, score_lim::Int32, bots::Int32,
            )::Int32
                @noinline
                Main.WasmTarget.linear_mem_ensure!(_MEM_TOTAL_BYTES)
                st = _SNAP_STATE
                ui = _SNAP_UI
                Main.ensure_snap_buffers!(st)
                if team == Int32(1) || team == Int32(2)
                    st.player_team = team
                end
                if slot >= Int32(1) && slot <= Int32(8)
                    st.player_slot = slot
                end
                if map_id >= Main.MAP_OILYARD && map_id <= Main.MAP_BONEYARD
                    ui.map_id = map_id
                end
                if mode_id >= Main.MODE_FFA && mode_id <= Main.MODE_1V1
                    ui.mode_id = mode_id
                end
                if score_lim >= Int32(5) && score_lim <= Int32(500)
                    ui.score_limit = score_lim
                    st.score_limit = score_lim
                end
                if bots >= Int32(0) && bots <= Main.SNAP_NUM_BOTS
                    ui.bot_count = bots
                    st.desired_bot_cap = bots
                end
                if st.map_id != ui.map_id || st.mode_id != ui.mode_id
                    Main.snap_init_map!(st, ui.map_id, ui.mode_id)
                    if score_lim >= Int32(5) && score_lim <= Int32(500)
                        st.score_limit = score_lim
                    end
                    if bots >= Int32(0) && bots <= Main.SNAP_NUM_BOTS
                        st.desired_bot_cap = bots
                    end
                    _snap_pack_brushes!(st)
                end
                Main._recompute_active_bot_count!(st)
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

                # 1. Pure-Julia input processing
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
                        Main.snap_spawn_casing!(rs, Float32(st.px), Float32(st.py + st.eye_h), Float32(st.pz), Float32(st.yaw), Float32(st.pitch), st.weapon)
                        if st.ev_shot == Int32(2)
                            rs.sniper_bolt_t = 0.55f0
                        end
                        ti = Int32(1)
                        while ti <= Main.SNAP_MAX_TRACERS
                            @inbounds if st.tr_kind[ti] == Int32(1) && st.tr_ttl[ti] > 0.06
                                @inbounds Main.snap_spawn_impact!(rs, Float32(st.tr_x1[ti]), Float32(st.tr_y1[ti]), Float32(st.tr_z1[ti]), st.ev_hit > Int32(0) ? Int32(1) : Int32(0))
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
                        Main.snap_spawn_impact!(rs, Float32(st.harrier_tx), Float32(st.harrier_ty), Float32(st.harrier_tz), Int32(0))
                    end
                else
                    st.ev_shot = Int32(0); st.ev_hit = Int32(0); st.ev_kill = Int32(0); st.ev_reload = Int32(0)
                    st.ev_hurt = Int32(0); st.ev_streak = Int32(0); st.ev_kill_bot = Int32(-1)
                    st.ev_player_died = Int32(0); st.ev_footstep = Int32(0); st.ev_medal = Int32(0)
                    st.ev_bot_shot = Int32(0); st.ev_strike_launch = Int32(0); st.ev_strike_impact = Int32(0)
                    st.ev_frag_boom = Int32(0); st.ev_stun_boom = Int32(0); st.ev_melee = Int32(0)
                    st.ev_harrier_shot = Int32(0); st.ev_wallbang = Int32(0); st.ev_kf_count = Int32(0)
                    st.ev_hit_remote_idx = Int32(-1); st.ev_dry_fire = Int32(0)
                end

                # 3. Pure-Julia HUD / Menu / Persistent Killfeed / Scoreboard tick
                Main.snap_ui_tick!(ui, st, dt)
                @inbounds if st.map_id != _SNAP_LAST_MAP[1]
                    _snap_pack_brushes!(st)
                end

                # 4. Pure-Julia 3D Scene & Radar build
                @inbounds mflags = _SNAP_MESH_FLAGS[1]
                has_props    = (mflags & Int32(1)) != Int32(0) ? Int32(1) : Int32(0)
                has_exterior = (mflags & Int32(2)) != Int32(0) ? Int32(1) : Int32(0)
                has_op       = (mflags & Int32(4)) != Int32(0) ? Int32(1) : Int32(0)
                has_vm_mesh  = (mflags & Int32(8)) != Int32(0) ? Int32(1) : Int32(0)
                Main.snap_build_render_frame!(
                    rs, st, dt, st.sim_time, Float32(aspect),
                    ui.in_dyaw, ui.in_dpitch, ui.in_right,
                    has_props, has_exterior, has_op, has_vm_mesh,
                )
                Main.snap_compute_radar!(rs, st)

                # 5. Pack Header (MEM_HDR 0..111) into Wasm linear memory
                h = _MEM_HEADER_OFF
                w_idx = clamp(st.weapon, Int32(0), Int32(3)) + Int32(1)
                @inbounds mag = st.ammo_mag[w_idx]
                @inbounds res = st.ammo_res[w_idx]
                mcap = Main.weap_mag_cap(st.weapon)
                rfrac = 0.0f0
                if st.reload_timer > 0.0
                    rtot = st.reload_dur > 0.0 ? st.reload_dur : Main.weap_reload_time(st.weapon, st.perk1)
                    rfrac = Float32(clamp(1.0 - st.reload_timer / rtot, 0.0, 1.0))
                end

                bot_pan = 0.0f0
                bot_gain = 0.0f0
                if st.ev_bot_shot > Int32(0) && st.ev_bot_shot <= Main.SNAP_NUM_BOTS
                    @inbounds dx = st.bot_x[st.ev_bot_shot] - st.px
                    @inbounds dz = st.bot_z[st.ev_bot_shot] - st.pz
                    dist = sqrt(dx * dx + dz * dz) + 0.001
                    rx = cos(st.yaw)
                    rz = sin(st.yaw)
                    bot_pan = Float32(clamp((dx * rx + dz * rz) / dist, -1.0, 1.0))
                    bot_gain = Float32(clamp(1.0 - dist / 46.0, 0.15, 1.0))
                end

                my_disp = st.mode_id == Int32(1) || st.mode_id == Int32(2) ? (st.player_team == Int32(1) ? st.team_score_a : st.team_score_b) : st.kills
                en_disp = st.mode_id == Int32(1) || st.mode_id == Int32(2) ? (st.player_team == Int32(1) ? st.team_score_b : st.team_score_a) : st.bot_kills[1]
                if st.mode_id == Int32(0) || st.mode_id == Int32(3)
                    top_b = Int32(0)
                    bi = Int32(1)
                    while bi <= st.active_bot_count
                        @inbounds if st.bot_kills[bi] > top_b
                            top_b = st.bot_kills[bi]
                        end
                        bi += Int32(1)
                    end
                    ri = Int32(1)
                    while ri <= Main.MAX_REMOTES
                        @inbounds if st.rem_active[ri] == Int32(1) && st.rem_kills[ri] > top_b
                            top_b = st.rem_kills[ri]
                        end
                        ri += Int32(1)
                    end
                    en_disp = top_b
                end

                mp_flags = Int32(0)
                if st.ev_shot > Int32(0); mp_flags |= Int32(1); end
                if st.ads > 0.35; mp_flags |= Int32(2); end
                if st.stance == Int32(1); mp_flags |= Int32(4); end
                if st.stance == Int32(2); mp_flags |= Int32(8); end
                if st.respawn_timer > 0.0; mp_flags |= Int32(16); end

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
                _lm_i32!(h, Int32(18), st.ev_kill)
                _lm_i32!(h, Int32(19), st.ev_hurt)
                _lm_i32!(h, Int32(20), st.ev_streak)
                _lm_i32!(h, Int32(21), st.ev_footstep)
                _lm_i32!(h, Int32(22), st.ev_reload)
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
                _lm_i32!(h, Int32(53), ui.kf_count)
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

                # Julia-owned persistent 4-slot killfeed ring (MEM_HDR 96..111)
                kfc = ui.kf_count
                if kfc > Main.SNAP_UI_KF_SLOTS
                    kfc = Main.SNAP_UI_KF_SLOTS
                end
                ki = Int32(1)
                while ki <= kfc
                    kb = Int32(96) + (ki - Int32(1)) * Int32(4)
                    @inbounds begin
                        _lm_i32!(h, kb,            ui.kf_killer[ki])
                        _lm_i32!(h, kb + Int32(1), ui.kf_victim[ki])
                        _lm_i32!(h, kb + Int32(2), ui.kf_weap[ki])
                        _lm_i32!(h, kb + Int32(3), ui.kf_hs[ki])
                    end
                    ki += Int32(1)
                end

                # Extended Round 4 HDR slots 112..116: remote hit weapon, dry-fire, Domination capture bar
                dom_flag = Int32(0)
                dom_prog = 0.0f0
                if st.mode_id == Main.MODE_DOM && st.mode == Int32(1) && st.respawn_timer <= 0.0
                    fi = Int32(1)
                    while fi <= Main.SNAP_NUM_FLAGS
                        @inbounds begin
                            dfx = st.px - st.flag_x[fi]
                            dfz = st.pz - st.flag_z[fi]
                            if (dfx * dfx + dfz * dfz) <= 10.24 && st.flag_owner[fi] != st.player_team
                                dom_flag = fi
                                p_val = st.flag_prog[fi]
                                dom_prog = p_val < 0.0f0 ? -p_val : p_val
                                break
                            end
                        end
                        fi += Int32(1)
                    end
                end
                _lm_i32!(h, Int32(112), st.ev_hit_remote_weap)
                _lm_i32!(h, Int32(113), st.ev_dry_fire)
                _lm_i32!(h, Int32(115), dom_flag)
                _lm_f32!(h, Int32(116), dom_prog)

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
        :(_snap_mp_apply_dmg(0.0f0, Int32(0), Int32(0), Int32(0))),
        :(_snap_mp_credit_kill(Int32(1), Int32(0), Int32(0), Int32(0))),
        :(_snap_mp_sync_room(Int32(0), Int32(0), 10.0f0, Int32(1), Int32(1), Int32(1), Int32(30), Int32(6))),
    ]

    return (p2, keep)
end

function _snap_runtime_js()::String
    return raw"""
(function() {
  // Pure browser FFI shim: WebGPU 4x MSAA HDR, WebAudio, raw inputs, Canvas2D radar, WebSocket, static DOM patch.
  window.__tw_ext = window.__tw_ext || {};
  window.__snapGpuErrors = window.__snapGpuErrors || [];
  window.__snapPerfStats = { fps: 0, rafP50: 0, rafP95: 0, rafP99: 0, simMs: 0, gpuMs: null, hasTimestampQuery: false };

  const M = { HDR: 0, UI: 128, POST: 256, UNI: 320, MUNI: 384, MMETA: 4480, INST: 4672, WISP: 16960, VM: 17472, RAD: 19392, BRUSH: 19584, CUBE: 20864 };
  const SHADOW = 2048, LAYERS = 11, TSIZE = 512, MIPS = 5, VM_SLOT = 63, MSAA = 4;

  function createAudio(wsfx, cues) {
    let ctx = null, nBuf = null, vol = 0.8;
    const ensure = () => {
      if (!ctx) ctx = new (window.AudioContext || window.webkitAudioContext)();
      if (ctx.state === 'suspended') ctx.resume();
      if (!nBuf) {
        nBuf = ctx.createBuffer(1, Math.floor(ctx.sampleRate * 0.5), ctx.sampleRate);
        nBuf.getChannelData(0).forEach((_, i, a) => (a[i] = Math.random() * 2 - 1));
      }
    };
    const emit = (node, src, t, dur, gain, pan) => {
      const g = ctx.createGain();
      g.gain.setValueAtTime(gain * vol, t);
      g.gain.exponentialRampToValueAtTime(0.0008, t + dur);
      node.connect(g);
      if (pan && ctx.createStereoPanner) {
        const p = ctx.createStereoPanner();
        p.pan.value = Math.max(-1, Math.min(1, pan));
        g.connect(p).connect(ctx.destination);
      } else g.connect(ctx.destination);
      src.start(t);
      src.stop(t + dur);
    };
    const noise = (dur, freq, q, gain, pan = 0, type = 'bandpass') => {
      if (!ctx || vol <= 0.001) return;
      const t = ctx.currentTime, s = Object.assign(ctx.createBufferSource(), { buffer: nBuf }), f = Object.assign(ctx.createBiquadFilter(), { type });
      f.frequency.setValueAtTime(freq, t);
      f.Q.value = q;
      emit(s.connect(f), s, t, dur, gain, pan);
    };
    const tone = (f0, f1, dur, gain, type = 'triangle', dly = 0) => {
      if (!ctx || vol <= 0.001) return;
      const t = ctx.currentTime + dly, o = Object.assign(ctx.createOscillator(), { type });
      o.frequency.setValueAtTime(f0, t);
      o.frequency.exponentialRampToValueAtTime(Math.max(30, f1), t + dur);
      emit(o, o, t, dur, gain, 0);
    };
    return {
      ensure,
      setVol: v => (vol = Math.max(0, Math.min(1, v))),
      play: name => { ensure(); (cues[name] || []).forEach(c => (c[0] === 'n' ? noise : tone)(...c.slice(1))); },
      shot: w => {
        ensure();
        const a = (wsfx && (wsfx[w] || wsfx[0])) || [0.1, 1200, 0.8, 0.34, 155, 48, 0.08, 0.28];
        noise(...a.slice(0, 4));
        tone(a[4], a[5], a[6], a[7], 'sawtooth');
      },
      hit: m => { ensure(); tone(m >= 2 ? 1550 : 1200, 680, 0.045, m >= 2 ? 0.22 : 0.16, 'square'); },
      botShot: (p, g) => { ensure(); noise(0.08, 1050, 0.9, 0.22 * g, p); },
    };
  }

  window.__tw_ext.snap = function(el) {
    const q = s => el.querySelector(s), qa = s => Array.from(el.querySelectorAll(s));
    const COPY = JSON.parse((el.getAttribute('data-snap-copy') || q('[data-snap-copy]')?.getAttribute('data-snap-copy')) || '{}');
    const audio = createAudio(COPY.wsfx, COPY.sfx || {}), keys = Object.create(null);
    const urlP = new URLSearchParams(location.search), urlRoom = urlP.get('room') || '', mpSelfName = (urlP.get('name') || 'OPERATOR').slice(0, 16);
    const meshes = { weap: [null, null, null, null], opTorso: null, opLeg: null }, mapCache = [0, 1, 2].map(() => ({ props: null, exterior: null, req: false }));
    const rafSamples = [], dom = {};
    let wasmEx = null, memBuf = null, memI32 = null, memF32 = null, gpu = null, lastTs = 0, vtxUploaded = false, uavWasActive = false;
    let pointerLocked = false, mouseFire = false, mouseAds = false, pendingDx = 0, pendingDy = 0, pendingWheel = 0, extraMask = 0, shotLatch = 0;
    let lastScreen = -1, lastPaused = -1, lastUiKey = '', lastAmmoKey = '', lastKfKey = '';
    let ws = null, mpSlot = 0, mpTeam = 1, mpIsHost = true, mpRoom = 'PUBLIC', mpPlayers = [], mpLastPoseTs = 0;
    let texQueue = [], fpsAccum = 0, fpsFrames = 0, simMsAvg = 0, gpuMsAvg = null;

    const memViews = () => {
      const b = wasmEx.memory.buffer;
      if (b !== memBuf) [memBuf, memI32, memF32] = [b, new Int32Array(b), new Float32Array(b)];
      return [memI32, memF32];
    };
    const setTxt = (n, v) => { if (n && n.textContent !== v) n.textContent = v; };
    const tog = (n, c, on) => n && n.classList.toggle(c, !!on);
    const clearKeys = () => {
      Object.keys(keys).forEach(k => (keys[k] = false));
      mouseFire = mouseAds = false;
    };
    const safeLock = () => { if (dom.canvas?.requestPointerLock) try { Promise.resolve(dom.canvas.requestPointerLock()).catch(() => {}); } catch {} };

    function loadMesh(url, onLoad) {
      fetch(url).then(r => (r.ok ? r.arrayBuffer() : null)).then(ab => {
        if (!ab || !gpu || ab.byteLength < 16) return;
        const dv = new DataView(ab), vc = dv.getUint32(8, true), ic = dv.getUint32(12, true);
        if (dv.getUint32(0, true) !== 0x4D504E53 || !vc || !ic) return;
        const vb = gpu.device.createBuffer({ size: vc * 40, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
        const ib = gpu.device.createBuffer({ size: ic * 4, usage: GPUBufferUsage.INDEX | GPUBufferUsage.COPY_DST });
        gpu.device.queue.writeBuffer(vb, 0, ab, 16, vc * 40);
        gpu.device.queue.writeBuffer(ib, 0, ab, 16 + vc * 40, ic * 4);
        window.__snapMeshesLoaded = (window.__snapMeshesLoaded || 0) + 1;
        onLoad({ vb, ib, ic });
      }).catch(() => {});
    }

    const ensureMapMeshes = mid => {
      const e = mapCache[mid] || mapCache[0];
      if (!gpu || !e || e.req) return;
      e.req = true;
      const p = (COPY.mapFiles && COPY.mapFiles[mid]) || 'oilyard';
      ['props', 'exterior'].forEach(k => loadMesh(`/assets/meshes/${p}_${k}.snapmesh`, g => (e[k] = g)));
    };

    async function initGPU() {
      const c = dom.canvas;
      if (!c || !navigator.gpu) return;
      try {
        const adapter = await navigator.gpu.requestAdapter({ powerPreference: 'high-performance' });
        if (!adapter) return;
        const hasTS = !!adapter.features?.has('timestamp-query');
        const device = await adapter.requestDevice({ requiredFeatures: hasTS ? ['timestamp-query'] : [] });
        device.addEventListener('uncapturederror', e => window.__snapGpuErrors.push(e.error ? e.error.message : String(e)));
        const ctx = c.getContext('webgpu'), swapFmt = navigator.gpu.getPreferredCanvasFormat();
        ctx.configure({ device, format: swapFmt, alphaMode: 'opaque' });
        const [worldMod, postMod, mipMod] = await Promise.all(['world_pbr', 'post_bloom', 'mipmap'].map(n => fetch(`/shaders/${n}.wgsl`).then(r => r.text()).then(code => device.createShaderModule({ code }))));
        const VF = GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, F = GPUShaderStage.FRAGMENT, V = GPUShaderStage.VERTEX;
        const bgl = es => device.createBindGroupLayout({ entries: es.map((e, binding) => ({ binding, ...e })) });
        const mkBG = (layout, res) => device.createBindGroup({ layout, entries: res.map((resource, binding) => ({ binding, resource })) });
        const pl = bgls => device.createPipelineLayout({ bindGroupLayouts: bgls });
        const [shB, mnB, mshB, mipB, cmbB] = [
          [{ visibility: VF, buffer: { type: 'uniform' } }],
          [{ visibility: VF, buffer: { type: 'uniform' } }, { visibility: F, texture: { sampleType: 'depth' } }, { visibility: F, sampler: { type: 'comparison' } }, { visibility: F, texture: { viewDimension: '2d-array' } }, { visibility: F, texture: { viewDimension: '2d-array' } }, { visibility: F, sampler: { type: 'filtering' } }],
          [{ visibility: VF, buffer: { type: 'uniform', hasDynamicOffset: true } }],
          [{ visibility: F, texture: {} }, { visibility: F, sampler: {} }],
          [{ visibility: F, texture: {} }, { visibility: F, sampler: {} }, { visibility: F, texture: {} }, { visibility: F, buffer: { type: 'uniform' } }],
        ].map(bgl);
        const [shL, mnL, mShL, mMnL, bL] = [[shB], [mnB], [shB, mshB], [mnB, mshB], [mipB]].map(pl);
        const vbl = (stride, attrs, stepMode) => ({ arrayStride: stride, stepMode, attributes: attrs.map(([l, o, f]) => ({ shaderLocation: l, offset: o, format: f })) });
        const cubeV = vbl(24, [[0, 0, 'float32x3'], [1, 12, 'float32x3']]), instV = vbl(48, [[2, 0, 'float32x4'], [3, 16, 'float32x4'], [4, 32, 'float32x4']], 'instance');
        const meshV = vbl(40, [[0, 0, 'float32x3'], [1, 12, 'float32x3'], [2, 24, 'float32x4']]), wispV = vbl(32, [[0, 0, 'float32x4'], [1, 16, 'float32x4']], 'instance');
        const mkBl = (sf, df, af) => ({ color: { srcFactor: sf, dstFactor: df, operation: 'add' }, alpha: { srcFactor: af, dstFactor: df, operation: 'add' } });
        const pipes = Object.fromEntries([
          ['shadow', shL, worldMod, 'vs_shadow', null, { vb: [cubeV, instV], cull: 'back', df: 'depth32float', db: 2, dbs: 2 }],
          ['meshShadow', mShL, worldMod, 'vs_mesh_shadow', null, { vb: [meshV], cull: 'back', df: 'depth32float', db: 2, dbs: 2 }],
          ['sky', shL, worldMod, 'vs_sky', 'fs_sky', { df: 'depth24plus', dw: false, dc: 'always', ms: MSAA }],
          ['world', mnL, worldMod, 'vs_main', 'fs_main', { vb: [cubeV, instV], cull: 'back', df: 'depth24plus', ms: MSAA }],
          ['meshWorld', mMnL, worldMod, 'vs_mesh', 'fs_main', { vb: [meshV], cull: 'back', df: 'depth24plus', ms: MSAA }],
          ['wisp', shL, worldMod, 'vs_wisp', 'fs_wisp', { vb: [wispV], df: 'depth24plus', dw: false, dc: 'less-equal', ms: MSAA, bl: mkBl('src-alpha', 'one-minus-src-alpha', 'one') }],
          ['vm', mnL, worldMod, 'vs_main', 'fs_viewmodel', { vb: [cubeV, instV], cull: 'back', df: 'depth24plus', ms: MSAA }],
          ['meshVm', mMnL, worldMod, 'vs_mesh', 'fs_viewmodel', { vb: [meshV], cull: 'back', df: 'depth24plus', ms: MSAA }],
          ['mip', bL, mipMod, 'vs_mip', 'fs_mip', { fmt: 'rgba8unorm' }],
          ['bloomPre', bL, postMod, 'vs_post', 'fs_bloom_prefilter', {}],
          ['bloomDown', bL, postMod, 'vs_post', 'fs_bloom_down', {}],
          ['bloomUp', bL, postMod, 'vs_post', 'fs_bloom_up', { bl: mkBl('one', 'one', 'one') }],
          ['combine', pl([cmbB]), postMod, 'vs_post', 'fs_post_combine', { fmt: swapFmt }],
        ].map(([k, layout, mod, vs, fs, o]) => [k, device.createRenderPipeline({
          layout, vertex: { module: mod, entryPoint: vs, buffers: o.vb || [] },
          fragment: fs ? { module: mod, entryPoint: fs, targets: [{ format: o.fmt || 'rgba16float', blend: o.bl }] } : undefined,
          primitive: { topology: 'triangle-list', cullMode: o.cull || 'none' },
          depthStencil: o.df ? { format: o.df, depthWriteEnabled: o.dw !== false, depthCompare: o.dc || 'less', depthBias: o.db || 0, depthBiasSlopeScale: o.dbs || 0 } : undefined,
          multisample: o.ms ? { count: o.ms } : undefined,
        })]));
        const VB = GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST, UB = GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST, TU = GPUTextureUsage;
        const bufs = Object.fromEntries([['vtx', 864, VB], ['uni', 256, UB], ['post', 16, UB], ['mUni', 16384, UB], ['inst', 49152, VB], ['wisp', 2048, VB], ['vm', 7680, VB]].map(([k, size, usage]) => [k, device.createBuffer({ size, usage })]));
        const shadowTex = device.createTexture({ size: [SHADOW, SHADOW], format: 'depth32float', usage: TU.RENDER_ATTACHMENT | TU.TEXTURE_BINDING }), shadowV = shadowTex.createView();
        const mkArr = () => device.createTexture({ size: [TSIZE, TSIZE, LAYERS], mipLevelCount: MIPS, format: 'rgba8unorm', usage: TU.TEXTURE_BINDING | TU.COPY_DST | TU.RENDER_ATTACHMENT });
        const [pbrAlb, pbrNrm] = [mkArr(), mkArr()];
        const [shadowSamp, pbrSamp, linSamp] = [
          { compare: 'less-equal', magFilter: 'linear', minFilter: 'linear' },
          { addressModeU: 'repeat', addressModeV: 'repeat', magFilter: 'linear', minFilter: 'linear', mipmapFilter: 'linear', maxAnisotropy: 4 },
          { addressModeU: 'clamp-to-edge', addressModeV: 'clamp-to-edge', magFilter: 'linear', minFilter: 'linear' },
        ].map(d => device.createSampler(d));
        const fAlb = new Uint32Array(TSIZE * TSIZE).fill(0xFFB2B2B2), fNrm = new Uint32Array(TSIZE * TSIZE).fill(0x0CBE8080);
        const genMips = (tex, ly) => {
          const enc = device.createCommandEncoder();
          for (let lv = 1; lv < MIPS; lv++) {
            const vw = m => tex.createView({ dimension: '2d', baseArrayLayer: ly, arrayLayerCount: 1, baseMipLevel: m, mipLevelCount: 1 });
            const p = enc.beginRenderPass({ colorAttachments: [{ view: vw(lv), loadOp: 'clear', storeOp: 'store' }] });
            p.setPipeline(pipes.mip);
            p.setBindGroup(0, mkBG(mipB, [vw(lv - 1), linSamp]));
            p.draw(3);
            p.end();
          }
          device.queue.submit([enc.finish()]);
        };
        for (let ly = 0; ly < LAYERS; ly++) {
          [[pbrAlb, fAlb], [pbrNrm, fNrm]].forEach(([t, d]) => device.queue.writeTexture({ texture: t, origin: [0, 0, ly] }, d, { bytesPerRow: TSIZE * 4, rowsPerImage: TSIZE }, [TSIZE, TSIZE, 1]));
          ['alb', 'nrm'].forEach(k => fetch(`/assets/textures/layer_${ly}_${k}.png`).then(r => (r.ok ? r.blob() : null)).then(b => b && createImageBitmap(b)).then(bm => bm && texQueue.push({ bm, ly, tex: k === 'alb' ? pbrAlb : pbrNrm })).catch(() => {}));
        }
        gpu = {
          device, ctx, pipes, bufs, shadowTex, shadowV, mipB, cmbB, linSamp, mkBG, genMips,
          shadowBg: mkBG(shB, [{ buffer: bufs.uni }]),
          mainBg: mkBG(mnB, [{ buffer: bufs.uni }, shadowV, shadowSamp, pbrAlb.createView({ dimension: '2d-array' }), pbrNrm.createView({ dimension: '2d-array' }), pbrSamp]),
          meshBg: mkBG(mshB, [{ buffer: bufs.mUni, size: 256 }]),
          tsQuery: hasTS ? device.createQuerySet({ type: 'timestamp', count: 2 }) : null,
          tsResolve: hasTS ? device.createBuffer({ size: 16, usage: GPUBufferUsage.QUERY_RESOLVE | GPUBufferUsage.COPY_SRC }) : null,
          tsRead: hasTS ? device.createBuffer({ size: 16, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ }) : null,
          tsPending: false, w: 0, h: 0, hdrMsaa: null, hdrMsaaV: null, hdrTex: null, hdrV: null, depthMsaa: null, depthMsaaV: null, bloomTex: [], bloomV: [], bloomDownBg: [], bloomUpBg: [], combineBg: null,
        };
        ensureMapMeshes(0);
        [['operator_torso', 'opTorso'], ['operator_leg', 'opLeg']].forEach(([f, k]) => loadMesh(`/assets/meshes/${f}.snapmesh`, g => (meshes[k] = g)));
        (COPY.weapMeshes || []).forEach((n, i) => loadMesh(`/assets/meshes/${n}.snapmesh`, g => (meshes.weap[i] = g)));
      } catch (e) { console.error('[SnapWebGPU]', e); }
    }

    function ensureTargets(w, h) {
      if (!gpu || (gpu.w === w && gpu.h === h && gpu.hdrTex)) return;
      [gpu.hdrMsaa, gpu.hdrTex, gpu.depthMsaa, ...gpu.bloomTex].forEach(t => t?.destroy());
      const RU = GPUTextureUsage.RENDER_ATTACHMENT, TB = GPUTextureUsage.TEXTURE_BINDING;
      const mk = (sz, fmt, usg, ms = 1) => gpu.device.createTexture({ size: sz, format: fmt, sampleCount: ms, usage: usg });
      const hdrMsaa = mk([w, h], 'rgba16float', RU, MSAA), hdrTex = mk([w, h], 'rgba16float', RU | TB), depthMsaa = mk([w, h], 'depth24plus', RU, MSAA);
      const bloomTex = [1, 2, 3, 4].map(s => mk([Math.max(1, w >> s), Math.max(1, h >> s)], 'rgba16float', RU | TB));
      const hdrV = hdrTex.createView(), bloomV = bloomTex.map(t => t.createView());
      Object.assign(gpu, {
        w, h, hdrMsaa, hdrMsaaV: hdrMsaa.createView(), hdrTex, hdrV, depthMsaa, depthMsaaV: depthMsaa.createView(), bloomTex, bloomV,
        bloomDownBg: bloomV.map((_, i) => gpu.mkBG(gpu.mipB, [i === 0 ? hdrV : bloomV[i - 1], gpu.linSamp])),
        bloomUpBg: [3, 2, 1].map(i => gpu.mkBG(gpu.mipB, [bloomV[i], gpu.linSamp])),
        combineBg: gpu.mkBG(gpu.cmbB, [hdrV, gpu.linSamp, bloomV[0], { buffer: gpu.bufs.post }]),
      });
    }

    function renderGPU(i32, f32) {
      const c = dom.canvas;
      if (!gpu || !c) return;
      const dpr = Math.min(window.devicePixelRatio || 1, 1.5), w = Math.max(2, Math.floor(c.clientWidth * dpr)), h = Math.max(2, Math.floor(c.clientHeight * dpr));
      if (c.width !== w || c.height !== h) Object.assign(c, { width: w, height: h });
      ensureTargets(w, h);
      const qW = gpu.device.queue, buf = f32.buffer, B = gpu.bufs;
      if (!vtxUploaded) { qW.writeBuffer(B.vtx, 0, buf, M.CUBE * 4, 864); vtxUploaded = true; }
      const [mdC, vmA, vmW, instC, shC, wispC, vmIC] = i32.subarray(M.HDR + 31, M.HDR + 38);
      [[B.post, M.POST, 16], [B.uni, M.UNI, 256], [B.mUni, M.MUNI, mdC * 256], [B.inst, M.INST, instC * 48], [B.wisp, M.WISP, wispC * 32], [B.vm, M.VM, vmIC * 48]].forEach(([b, off, sz]) => sz > 0 && qW.writeBuffer(b, 0, buf, off * 4, sz));
      if (vmA === 1) qW.writeBuffer(B.mUni, VM_SLOT * 256, buf, (M.MUNI + VM_SLOT * 64) * 4, 256);

      const curM = mapCache[i32[M.UI + 17]] || mapCache[0], mByK = [curM.props, curM.exterior, meshes.opTorso, meshes.opLeg, ...meshes.weap];
      const enc = gpu.device.createCommandEncoder(), wantTS = !!(gpu.tsQuery && !gpu.tsPending);
      const dep = (v, st) => ({ view: v, depthClearValue: 1, depthLoadOp: 'clear', depthStoreOp: st ? 'store' : 'discard' });
      const drawInst = (p, pipe, bg, vb, n) => {
        p.setPipeline(pipe);
        p.setBindGroup(0, bg);
        p.setVertexBuffer(0, B.vtx);
        p.setVertexBuffer(1, vb);
        p.draw(36, n);
      };
      const drawMesh = (p, g, slot) => {
        p.setBindGroup(1, gpu.meshBg, [slot * 256]);
        p.setVertexBuffer(0, g.vb);
        p.setIndexBuffer(g.ib, 'uint32');
        p.drawIndexed(g.ic);
      };
      const drawMeshes = (p, pipe, bg, shOnly) => {
        if (mdC <= 0) return;
        p.setPipeline(pipe);
        p.setBindGroup(0, bg);
        for (let i = 0; i < mdC; i++) {
          const base = M.MMETA + i * 3, g = mByK[i32[base + 1]];
          if (g && (!shOnly || i32[base + 2] !== 0)) drawMesh(p, g, i32[base]);
        }
      };
      const fsPass = (v, loadOp, pipe, bg, endTS) => {
        const p = enc.beginRenderPass({ colorAttachments: [{ view: v, loadOp, storeOp: 'store', clearValue: { r: 0, g: 0, b: 0, a: 1 } }], timestampWrites: endTS ? { querySet: gpu.tsQuery, endOfPassWriteIndex: 1 } : undefined });
        p.setPipeline(pipe);
        p.setBindGroup(0, bg);
        p.draw(3);
        p.end();
      };
      const sp = enc.beginRenderPass({ colorAttachments: [], depthStencilAttachment: dep(gpu.shadowV, true), timestampWrites: wantTS ? { querySet: gpu.tsQuery, beginningOfPassWriteIndex: 0 } : undefined });
      if (shC > 0) drawInst(sp, gpu.pipes.shadow, gpu.shadowBg, B.inst, shC);
      drawMeshes(sp, gpu.pipes.meshShadow, gpu.shadowBg, true);
      sp.end();
      const aW = vmA ? meshes.weap[vmW] : null, hasVm = !!(aW || vmIC > 0);
      const wp = enc.beginRenderPass({ colorAttachments: [{ view: gpu.hdrMsaaV, resolveTarget: hasVm ? undefined : gpu.hdrV, loadOp: 'clear', storeOp: hasVm ? 'store' : 'discard', clearValue: { r: 0.78, g: 0.68, b: 0.53, a: 1 } }], depthStencilAttachment: dep(gpu.depthMsaaV, false) });
      wp.setPipeline(gpu.pipes.sky);
      wp.setBindGroup(0, gpu.shadowBg);
      wp.draw(3);
      if (instC > 0) drawInst(wp, gpu.pipes.world, gpu.mainBg, B.inst, instC);
      drawMeshes(wp, gpu.pipes.meshWorld, gpu.mainBg, false);
      if (wispC > 0) {
        wp.setPipeline(gpu.pipes.wisp);
        wp.setBindGroup(0, gpu.shadowBg);
        wp.setVertexBuffer(0, B.wisp);
        wp.draw(6, wispC);
      }
      wp.end();
      if (hasVm) {
        const vp = enc.beginRenderPass({ colorAttachments: [{ view: gpu.hdrMsaaV, resolveTarget: gpu.hdrV, loadOp: 'load', storeOp: 'discard' }], depthStencilAttachment: dep(gpu.depthMsaaV, false) });
        if (aW) {
          vp.setPipeline(gpu.pipes.meshVm);
          vp.setBindGroup(0, gpu.mainBg);
          drawMesh(vp, aW, VM_SLOT);
        }
        if (vmIC > 0) drawInst(vp, gpu.pipes.vm, gpu.mainBg, B.vm, vmIC);
        vp.end();
      }
      for (let i = 0; i < 4; i++) fsPass(gpu.bloomV[i], 'clear', i === 0 ? gpu.pipes.bloomPre : gpu.pipes.bloomDown, gpu.bloomDownBg[i], false);
      for (let i = 0; i < 3; i++) fsPass(gpu.bloomV[2 - i], 'load', gpu.pipes.bloomUp, gpu.bloomUpBg[i], false);
      fsPass(gpu.ctx.getCurrentTexture().createView(), 'clear', gpu.pipes.combine, gpu.combineBg, wantTS);

      if (wantTS) { enc.resolveQuerySet(gpu.tsQuery, 0, 2, gpu.tsResolve, 0); enc.copyBufferToBuffer(gpu.tsResolve, 0, gpu.tsRead, 0, 16); }
      qW.submit([enc.finish()]);
      if (wantTS) {
        gpu.tsPending = true;
        gpu.tsRead.mapAsync(GPUMapMode.READ).then(() => {
          const r = new BigUint64Array(gpu.tsRead.getMappedRange()), ms = Number(r[1] - r[0]) / 1e6;
          if (ms > 0 && ms < 200) gpuMsAvg = gpuMsAvg === null ? ms : gpuMsAvg * 0.85 + ms * 0.15;
          gpu.tsRead.unmap();
          gpu.tsPending = false;
        }).catch(() => (gpu.tsPending = false));
      }
    }

    function blitRadar(i32, f32) {
      const ctx = dom.radarCtx, rc = dom.radar;
      if (!ctx || !rc) return;
      const W = rc.width, H = rc.height, cx = W * 0.5, cy = H * 0.5, sc = W * f32[M.HDR + 88], half = f32[M.HDR + 89];
      const paint = (fill, stroke, lw = 1.2) => {
        if (fill) { ctx.fillStyle = fill; ctx.fill(); }
        if (stroke) { Object.assign(ctx, { strokeStyle: stroke, lineWidth: lw }); ctx.stroke(); }
      };
      const dot = (x, y, r, fill, stroke, lw) => {
        ctx.beginPath();
        ctx.arc(x, y, r, 0, Math.PI * 2);
        paint(fill, stroke, lw);
      };
      const poly = (pts, fill, stroke) => {
        ctx.beginPath();
        pts.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)));
        ctx.closePath();
        paint(fill, stroke, 1.3);
      };
      ctx.fillStyle = 'rgba(24,21,17,0.68)';
      ctx.fillRect(0, 0, W, H);
      ctx.save();
      ctx.translate(cx, cy);
      ctx.rotate(-f32[M.HDR + 80]);
      ctx.translate(-f32[M.HDR + 77] * sc, -f32[M.HDR + 79] * sc);
      Object.assign(ctx, { strokeStyle: 'rgba(242,236,225,0.44)', lineWidth: 1.1 });
      ctx.strokeRect(-half * sc, -half * sc, half * 2 * sc, half * 2 * sc);
      Object.assign(ctx, { fillStyle: 'rgba(242,236,225,0.22)', strokeStyle: 'rgba(242,236,225,0.40)', lineWidth: 0.85 });
      for (let i = 0, bc = i32[M.UI + 66]; i < bc; i++) {
        const o = M.BRUSH + i * 5, x = (f32[o] - f32[o + 2]) * sc, y = (f32[o + 1] - f32[o + 3]) * sc, bw = f32[o + 2] * 2 * sc, bh = f32[o + 3] * 2 * sc;
        ctx.fillRect(x, y, bw, bh);
        ctx.strokeRect(x, y, bw, bh);
      }
      ctx.restore();
      if (f32[M.HDR + 87] > 0.1) dot(cx, cy, f32[M.HDR + 87] * sc, null, 'rgba(207,159,86,0.62)', 1.6);
      Object.assign(ctx, { textAlign: 'center', textBaseline: 'middle' });
      for (let i = 0, nb = i32[M.HDR + 38]; i < nb; i++) {
        const o = M.RAD + i * 6, bx = cx + f32[o] * cx, by = cy + f32[o + 1] * cy, elev = f32[o + 3], kind = Math.round(f32[o + 4]);
        const col = kind === 3 ? '#66ad7b' : (kind === 4 ? '#f3c969' : '#ff443a');
        ctx.save();
        ctx.globalAlpha = Math.max(0.15, Math.min(1, f32[o + 2]));
        if (kind >= 5) {
          dot(bx, by, 6, kind === 6 ? '#66ad7b' : (kind === 7 ? '#d57f7f' : '#f2ece1'), '#141210');
          Object.assign(ctx, { fillStyle: '#141210', font: '700 8px "JetBrains Mono",monospace' });
          ctx.fillText(String.fromCharCode(64 + Math.round(elev)), bx, by + 0.5);
        } else if (Math.abs(elev) > 0.5) {
          const s = elev > 0 ? 1 : -1;
          poly([[bx, by - 4.2 * s], [bx + 3.8, by + 3 * s], [bx - 3.8, by + 3 * s]], col);
        } else dot(bx, by, 3.1, col);
        ctx.restore();
      }
      Object.assign(ctx, { fillStyle: 'rgba(207,159,86,0.92)', font: '700 9px "JetBrains Mono",monospace' });
      ctx.fillText('N', Math.max(8, Math.min(W - 8, cx + f32[M.HDR + 82] * cx)), Math.max(9, Math.min(H - 9, cy + f32[M.HDR + 83] * cy)));
      poly([[cx, cy - 6.5], [cx + 5, cy + 4.8], [cx, cy + 2], [cx - 5, cy + 4.8]], '#f6d365', '#141210');
    }

    const wsSend = data => ws?.readyState === 1 && ws.send(JSON.stringify({ type: 'channel_message', channel: 'mp', data }));
    const wsJoin = (room, isPriv) => wsSend({ type: 'join', room: (mpRoom = room), callsign: mpSelfName, isPrivate: !!isPriv });

    function initWS() {
      try {
        ws = new WebSocket(`${location.protocol === 'https:' ? 'wss:' : 'ws:'}//${location.host}/ws`);
        ws.binaryType = 'arraybuffer';
        ws.onmessage = ev => {
          if (ev.data instanceof ArrayBuffer) {
            if (!wasmEx) return;
            const dv = new DataView(ev.data), op = dv.getUint8(0);
            if (op === 0x10 && ev.data.byteLength >= 4) {
              const cnt = dv.getUint8(1), seen = new Set();
              for (let i = 0; i < cnt; i++) {
                const o = 4 + i * 32, slot = dv.getUint8(o);
                if (slot === mpSlot || slot < 1 || slot > 8) continue;
                seen.add(slot);
                wasmEx.snap_mp_set_remote(slot, 1, dv.getFloat32(o + 4, true), dv.getFloat32(o + 8, true), dv.getFloat32(o + 12, true), dv.getFloat32(o + 16, true), dv.getFloat32(o + 20, true), dv.getFloat32(o + 24, true), dv.getUint8(o + 1), dv.getUint8(o + 2), dv.getUint8(o + 3), dv.getInt16(o + 28, true), dv.getInt16(o + 30, true));
              }
              for (let s = 1; s <= 8; s++) if (s !== mpSlot && !seen.has(s)) wasmEx.snap_mp_set_remote(s, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0);
            } else if (op === 0x11 && ev.data.byteLength >= 12) {
              const sh = dv.getUint8(1), tg = dv.getUint8(2), fl = dv.getUint8(3), dm = dv.getFloat32(4, true), wp = dv.getUint8(9);
              if (tg === mpSlot) wasmEx.snap_mp_apply_dmg(dm, (fl & 4) ? 1 : 0, sh, wp);
              else if (sh === mpSlot && (fl & 4)) wasmEx.snap_mp_credit_kill(tg, (fl & 1) ? 1 : 0, (fl & 2) ? 1 : 0, wp);
            }
            return;
          }
          let raw;
          try { raw = JSON.parse(ev.data); } catch { return; }
          const msg = raw.type === 'channel_message' && raw.data ? raw.data : raw;
          if (msg.type === 'connected' && urlRoom) wsJoin(urlRoom, true);
          if (!['joined', 'room_info', 'match_start'].includes(msg.type)) return;
          if (msg.slot) mpSlot = msg.slot;
          if (msg.team) mpTeam = msg.team;
          if (typeof msg.isHost === 'boolean') mpIsHost = msg.isHost;
          else if (typeof msg.hostSlot === 'number' && mpSlot > 0) mpIsHost = (msg.hostSlot === mpSlot);
          if (msg.room) mpRoom = msg.room;
          if (Array.isArray(msg.players)) mpPlayers = msg.players;
          setTxt(dom.roomCode, mpRoom);
          if (wasmEx && typeof msg.mapId === 'number') {
            const cd = msg.type === 'match_start' ? 0 : (typeof msg.countdown === 'number' ? msg.countdown : -1);
            wasmEx.snap_mp_sync_room(msg.mapId, msg.modeId || 0, cd, mpPlayers.length || 1, mpTeam, mpSlot || 1, typeof msg.scoreLimit === 'number' ? msg.scoreLimit : -1, typeof msg.bots === 'number' ? msg.bots : -1);
            ensureMapMeshes(msg.mapId);
            if (msg.type === 'match_start' && lastScreen === 2) wasmEx.snap_ui_action(1, 5);
            syncUI(...memViews());
          }
        };
      } catch (e) { console.warn('[SnapWS]', e); }
    }

    const nameOf = id => (id === 0 ? mpSelfName : (id >= 100 ? (mpPlayers.find(x => x.slot === id - 100)?.callsign || `PLAYER-${id - 100}`) : (COPY.roster?.[id]?.name || `BOT-${id}`)));
    const rumble = (ms, st) => navigator.getGamepads && Array.from(navigator.getGamepads()).find(Boolean)?.vibrationActuator?.playEffect?.('dual-rumble', { duration: ms, strongMagnitude: st, weakMagnitude: st * 0.5 }).catch(() => {});
    const patchSB = (rows, i32) => (rows || []).forEach((tr, r) => {
      const id = r < 7 ? i32[M.UI + 35 + r] : (r === 7 ? i32[M.UI + 68] : -1);
      tog(tr, 'is-hidden-row', r >= 8 || id < 0);
      if (r >= 8 || id < 0) return;
      const c = tr.children, sc = r < 7 ? i32[M.UI + 42 + r] : i32[M.UI + 69], kl = r < 7 ? i32[M.UI + 49 + r] : i32[M.UI + 70], dt = r < 7 ? i32[M.UI + 56 + r] : i32[M.UI + 71];
      tr.className = id === 0 ? 'sb-self is-self' : (r === 0 ? 'is-winner' : '');
      [nameOf(id), String(sc), String(kl), String(dt)].forEach((v, i) => setTxt(c[i], v));
    });

    function syncUI(i32, f32) {
      const [scr, , paused, , , w, p1, p2, p3, , , , , vol, , , selR, mapId, modeId, isPriv, scoreLim, botLim, , mFocus] = i32.subarray(M.UI, M.UI + 24);
      const cdSec = Math.max(0, Math.ceil(f32[M.UI + 63]));
      ensureMapMeshes(mapId);
      if (scr !== lastScreen || paused !== lastPaused) {
        clearKeys();
        [lastScreen, lastPaused] = [scr, paused];
        tog(document.body, 'screen-play', scr === 6 && paused === 0);
        tog(document.body, 'is-paused', paused !== 0);
        if (scr === 6 && paused === 1) [[dom.piKd, (i32[M.HDR + 44] / 100).toFixed(2)], [dom.piScore, String(i32[M.HDR + 10])], [dom.piStreak, String(i32[M.HDR + 11])], [dom.piK, `${i32[M.HDR + 8]}/${i32[M.HDR + 9]}`]].forEach(([n, v]) => setTxt(n, v));
        if (scr === 7) { setTxt(dom.victoryStats, `${i32[M.HDR + 8]} KILLS • ${i32[M.HDR + 9]} DEATHS • SCORE ${i32[M.HDR + 10]}`); patchSB(dom.victorySbRows, i32); }
      }
      const uiKey = `${scr}|${w}|${p1}|${p2}|${p3}|${vol}|${selR}|${mapId}|${modeId}|${isPriv}|${scoreLim}|${botLim}|${mFocus}|${cdSec}|${mpRoom}|${mpIsHost}|${mpPlayers.map(p => p.callsign).join(',')}`;
      if (uiKey === lastUiKey) return;
      lastUiKey = uiKey;
      audio.setVol(vol / 10);
      const nh = Math.max(1, mpPlayers.length);
      [[dom.lobbyCd, isPriv ? 'WAITING FOR HOST TO START' : `MATCH STARTING IN 0:${String(cdSec).padStart(2, '0')}`], [dom.roomCode, mpRoom], [dom.rosterSub, `${nh} ${nh === 1 ? 'human' : 'humans'} in room`]].forEach(([n, v]) => setTxt(n, v));
      const roster = mpPlayers.map(p => ({ tag: p.isHost ? 'HOST' : 'LIVE', name: p.callsign, rank: '70', motto: p.slot === mpSlot ? 'SQUAD LEADER' : 'ONLINE PLAYER', self: p.slot === mpSlot }));
      const cap = Math.min(8, Math.max(roster.length, roster.length + botLim));
      (COPY.roster || []).forEach((r, idx) => roster.length < cap && (idx > 0 || !roster.length) && roster.push(idx === 0 ? { ...r, name: mpSelfName } : r));
      setTxt(dom.rosterCount, `${roster.length} PLAYERS (8 MAX)`);
      dom.rosterRows.forEach((row, i) => {
        const e = roster[i];
        [['is-hidden-row', !e], ['is-selected', i === selR], ['is-self', e?.self]].forEach(([c, on]) => tog(row, c, on));
        if (e) [`[${e.tag}]`, e.name, String(e.rank)].forEach((v, k) => setTxt(row.children[k], v));
      });
      const rc = roster[selR] || roster[0];
      if (rc) [[dom.ccTag, `[${rc.tag}] ${rc.name}`], [dom.ccRank, `LV ${rc.rank} • ${rc.motto}`]].forEach(([n, v]) => setTxt(n, v));
      dom.statBars.forEach(([a, b], i) => {
        if (a) a.style.width = `${i32[M.UI + 25 + i]}%`;
        if (b) b.style.width = `${i32[M.UI + 30 + i]}%`;
      });
      const rootS = scr === 6 ? dom.pause : q(`[data-screen="${COPY.screens?.[scr] || ''}"]`);
      if (rootS) (scr === 3 ? Array.from(rootS.querySelectorAll('.cac-choice')) : Array.from(rootS.querySelectorAll('.mw2-item')).filter(x => !x.classList.contains('is-hidden'))).forEach((b, i) => tog(b, scr === 3 ? 'is-kb-focus' : 'is-active', i === mFocus));
    }

    function syncHUD(i32, f32) {
      if (i32[M.UI] !== 6 || i32[M.UI + 2] !== 0) return;
      const vib = i32[M.UI + 12], uavAct = i32[M.HDR + 13] === 2;
      if (uavAct && !uavWasActive) audio.play('uav');
      uavWasActive = uavAct;
      if (i32[M.HDR + 16] > 0) { audio.shot(i32[M.HDR + 1]); if (vib) rumble(55, 0.45); }
      if (i32[M.HDR + 17] > 0) { audio.hit(i32[M.HDR + 17]); if (vib) rumble(45, 0.35); }
      if (i32[M.HDR + 23] > 0) audio.botShot(f32[M.HDR + 93], f32[M.HDR + 94]);
      if (i32[M.HDR + 29] > 0) audio.botShot(0, 0.55);
      (COPY.hudSfx || []).forEach(([o, cue, ms, st]) => {
        if (i32[M.HDR + o] <= 0) return;
        audio.play(cue);
        if (vib && ms) rumble(ms, st);
      });

      const kfc = i32[M.HDR + 53], kfk = Array.from({ length: kfc }, (_, i) => i32.subarray(M.HDR + 96 + i * 4, M.HDR + 100 + i * 4).join(',')).join('|');
      if (kfk !== lastKfKey) {
        lastKfKey = kfk;
        const modeId = i32[M.UI + 18], pt = i32[M.UI + 64];
        const clsFor = id => (id === 0 ? 'kf-self' : ((modeId === 1 || modeId === 2) && id >= 100 && mpPlayers.find(x => x.slot === id - 100)?.team === pt ? 'kf-ally' : 'kf-hostile'));
        dom.kfRows.forEach((row, i) => {
          tog(row, 'is-hidden-row', i >= kfc);
          if (i >= kfc) return;
          const kb = M.HDR + 96 + i * 4, kr = i32[kb], vc = i32[kb + 1], hs = i32[kb + 3] !== 0, sp = row.children;
          tog(row, 'kf-hs', hs);
          [sp[0].className, sp[2].className] = [clsFor(kr), clsFor(vc)];
          [nameOf(kr), `[${COPY.kfWeap[i32[kb + 2]] || 'M4A1'}${hs ? ' HS' : ''}]`, nameOf(vc)].forEach((v, j) => setTxt(sp[j], v));
        });
      }
      if (dom.xh) { dom.xh.style.opacity = f32[M.HDR + 65].toFixed(3); dom.xh.style.setProperty('--xh-gap', `${f32[M.HDR + 64].toFixed(1)}px`); }
      const scOn = i32[M.HDR + 39] === 1, breathOn = scOn && i32[M.HDR + 40] === 1, popOn = f32[M.HDR + 70] > 0.01, medOn = f32[M.HDR + 71] > 0.01, rspT = f32[M.HDR + 75], kcOn = i32[M.HDR + 45] === 1, fa = i32[M.HDR + 46], sa = i32[M.HDR + 47], sbOpen = i32[M.UI + 4] === 1, cf = i32[M.UI + 18] === 2 ? i32[M.HDR + 115] : 0;
      [
        [dom.hitm, 'is-active', f32[M.HDR + 74] > 0.001], [dom.hitm, 'is-kill', i32[M.HDR + 7] >= 3], [dom.scope, 'is-active', scOn], [dom.breath, 'is-active', scOn], [dom.breath, 'is-holding', breathOn],
        [dom.popup, 'is-active', popOn], [dom.medal, 'is-active', medOn], [dom.respawn, 'is-active', rspT > 0.05], [dom.kcBar, 'is-active', kcOn], [dom.domCapBar, 'is-active', cf > 0],
        [dom.relHint, 'is-active', i32[M.HDR + 42] === 1], [dom.relBar, 'is-active', f32[M.HDR + 73] > 0.001], [dom.eqFrag, 'is-empty', fa <= 0], [dom.eqStun, 'is-empty', sa <= 0], [dom.sb, 'is-active', sbOpen],
      ].forEach(([n, c, on]) => tog(n, c, on));
      [[dom.vig, 'opacity', f32[M.HDR + 66].toFixed(3)], [dom.myBar, 'width', `${f32[M.HDR + 68].toFixed(1)}%`], [dom.enBar, 'width', `${f32[M.HDR + 69].toFixed(1)}%`], [dom.relFill, 'width', `${(f32[M.HDR + 73] * 100).toFixed(1)}%`], cf > 0 && [dom.domCapFill, 'width', `${(f32[M.HDR + 116] * 100).toFixed(1)}%`]].forEach(it => it && it[0] && (it[0].style[it[1]] = it[2]));
      if (dom.hurtArc) Object.assign(dom.hurtArc.style, { opacity: f32[M.HDR + 86].toFixed(3), transform: `translate(-50%,-50%) rotate(${f32[M.HDR + 85].toFixed(1)}deg)` });
      if (i32[M.UI + 18] === 2) dom.domPills.forEach((f, idx) => {
        const ow = i32[M.HDR + 50 + idx], prg = Math.abs(f32[M.HDR + 90 + idx]);
        [['is-neutral', ow === 0], ['is-friendly', ow === i32[M.UI + 64]], ['is-hostile', ow > 0 && ow !== i32[M.UI + 64]], ['is-contested', prg > 0.02 && prg < 0.98]].forEach(([k, on]) => tog(f, k, on));
      });
      const mt = Math.max(0, Math.floor(f32[M.HDR + 72])), stk = i32[M.HDR + 11];
      [
        [dom.timer, `${Math.floor(mt / 60)}:${String(mt % 60).padStart(2, '0')}`], [dom.myK, String(i32[M.HDR + 59])], [dom.enK, String(i32[M.HDR + 60])], [dom.fragCnt, String(fa)], [dom.stunCnt, String(sa)],
        scOn && [dom.breathPre, breathOn ? 'STEADY' : 'HOLD'], scOn && [dom.breathPost, breathOn ? '' : 'TO STEADY'], cf > 0 && [dom.domCapLbl, `CAPTURING ${String.fromCharCode(64 + cf)}`],
        popOn && [dom.popup, `+${i32[M.HDR + 48]}`], medOn && [dom.medal, COPY.medals?.[i32[M.HDR + 49]] || 'KILL'],
        rspT > 0.05 && [dom.respawn, `KILLED IN ACTION • RESPAWN ${rspT.toFixed(1)}s`], kcOn && [dom.kcFooter, `${nameOf(i32[M.HDR + 56])} [${COPY.kfWeap[i32[M.HDR + 58]] || 'M4A1'}] ${nameOf(i32[M.HDR + 57])}`],
      ].forEach(it => it && setTxt(it[0], it[1]));
      if (dom.status) {
        const c = i32[M.HDR + 43];
        setTxt(dom.status, COPY.status[c + 1]);
        [['is-win', c > 0], ['is-lose', c < 0], ['is-tie', c === 0]].forEach(([k, on]) => tog(dom.status, k, on));
      }
      dom.streaks.forEach(([row, lbl, off, req, nm]) => {
        const s = i32[M.HDR + off];
        [['is-ready', s === 1], ['is-active', s === 2]].forEach(([k, on]) => tog(row, k, on));
        setTxt(lbl, s === 2 ? `${nm} ACTIVE` : (s === 1 ? `${nm} READY` : `${Math.min(stk, req)}/${req} ${nm}`));
      });
      const w = i32[M.HDR + 1], mag = i32[M.HDR + 4], mcap = i32[M.HDR + 5], res = i32[M.HDR + 6], low = i32[M.HDR + 41], ak = `${w}|${mag}|${mcap}|${res}|${i32[M.HDR + 2]}|${low}`;
      if (ak !== lastAmmoKey) {
        lastAmmoKey = ak;
        [[dom.res, String(res)], [dom.weapName, COPY.weapons?.[w]?.short || 'M4A1'], [dom.stance, COPY.stances[i32[M.HDR + 2]] || 'STAND']].forEach(([n, v]) => setTxt(n, v));
        const cap = Math.min(dom.ammoTicks.length, mcap);
        dom.ammoTicks.forEach((tk, i) => (tk.className = i >= cap ? 'ammo-tick is-hidden-row' : `ammo-tick ${i < mag ? (low ? 'is-low' : 'is-on') : 'is-off'}`));
      }
      if (sbOpen) patchSB(dom.sbRows, i32);
    }

    function frame(ts) {
      requestAnimationFrame(frame);
      const rawMs = lastTs ? (ts - lastTs) : 16.6;
      lastTs = ts;
      if (document.hidden || rawMs > 250) return;
      const dt = Math.min(0.05, Math.max(0.001, rawMs / 1000));
      for (let n = 0; gpu && n < 2 && texQueue.length > 0; n++) {
        const it = texQueue.shift();
        gpu.device.queue.copyExternalImageToTexture({ source: it.bm }, { texture: it.tex, origin: [0, 0, it.ly] }, [TSIZE, TSIZE]);
        it.bm.close();
        gpu.genMips(it.tex, it.ly);
        window.__snapTexturesLoaded = (window.__snapTexturesLoaded || 0) + 1;
      }
      if (!wasmEx?.snap_frame_tick) return;
      const gp = navigator.getGamepads ? Array.from(navigator.getGamepads()).find(Boolean) : null;
      tog(document.body, 'has-gamepad', !!gp);
      let [plx, ply, prx, pry] = gp ? [0, 1, 2, 3].map(i => gp.axes[i] || 0) : [0, 0, 0, 0], pbtns = gp ? (1 << 16) : 0;
      if (gp) for (let b = 0; b < 16; b++) if (gp.buttons[b] && (gp.buttons[b].pressed || gp.buttons[b].value > 0.35)) pbtns |= (1 << b);
      let kmask = (mouseFire ? 256 : 0) | (mouseAds ? 512 : 0);
      (COPY.keyBits || []).forEach(([code, bit]) => { if (keys[code]) kmask |= bit; });
      const [mdx, mdy, wd, em] = [pendingDx, pendingDy, pendingWheel, extraMask];
      pendingDx = pendingDy = pendingWheel = extraMask = 0;
      const c = dom.canvas, aspect = c?.clientHeight > 0 ? c.clientWidth / c.clientHeight : 16 / 9;
      const [m0] = memViews(), curM = mapCache[m0[M.UI + 17]] || mapCache[0];
      wasmEx.snap_set_meshes((curM.props ? 1 : 0) | (curM.exterior ? 2 : 0) | (meshes.opTorso && meshes.opLeg ? 4 : 0) | (meshes.weap[m0[M.HDR + 1]] ? 8 : 0));
      const t0 = performance.now();
      wasmEx.snap_frame_tick(dt, aspect, mdx, mdy, plx, ply, prx, pry, pbtns, kmask, em, wd);
      simMsAvg = simMsAvg * 0.9 + (performance.now() - t0) * 0.1;
      const [i32, f32] = memViews();
      if (i32[M.HDR + 16] > 0) shotLatch = 1;
      renderGPU(i32, f32);
      syncUI(i32, f32);
      syncHUD(i32, f32);
      if (i32[M.UI] === 6 && i32[M.UI + 2] === 0) blitRadar(i32, f32);
      if (ws?.readyState === 1 && mpSlot > 0 && i32[M.UI] === 6) {
        if (ts - mpLastPoseTs >= 40) {
          mpLastPoseTs = ts;
          const pkt = new ArrayBuffer(32), dv = new DataView(pkt);
          [0x01, mpSlot, i32[M.HDR + 1], i32[M.HDR + 61] | shotLatch].forEach((v, i) => dv.setUint8(i, v));
          shotLatch = 0;
          [77, 78, 79, 80, 81, 76].forEach((o, i) => dv.setFloat32(4 + i * 4, f32[M.HDR + o], true));
          dv.setInt16(28, i32[M.HDR + 8], true);
          dv.setInt16(30, i32[M.HDR + 9], true);
          ws.send(pkt);
        }
        if (i32[M.HDR + 54] > 0) {
          const hp = new ArrayBuffer(12), dv = new DataView(hp);
          [0x02, mpSlot, i32[M.HDR + 54], (i32[M.HDR + 55] ? 1 : 0) | (i32[M.HDR + 30] ? 2 : 0)].forEach((v, i) => dv.setUint8(i, v));
          dv.setFloat32(4, f32[M.HDR + 95], true);
          dv.setUint8(8, i32[M.HDR + 112]);
          ws.send(hp);
        }
      }
      rafSamples.push(rawMs);
      if (rafSamples.length > 120) rafSamples.shift();
      fpsAccum += dt;
      fpsFrames++;
      if (fpsAccum >= 0.45) {
        const fps = Math.round(fpsFrames / fpsAccum), srt = rafSamples.slice().sort((a, b) => a - b);
        const pct = p => Number((srt[Math.min(srt.length - 1, Math.floor(srt.length * p))] || 0).toFixed(2));
        window.__snapPerfStats = { fps, rafP50: pct(0.5), rafP95: pct(0.95), rafP99: pct(0.99), simMs: Number(simMsAvg.toFixed(2)), gpuMs: gpuMsAvg !== null ? Number(gpuMsAvg.toFixed(2)) : null, hasTimestampQuery: !!gpu?.tsQuery };
        setTxt(dom.perf, `${fps} FPS • ${simMsAvg.toFixed(1)} ms${gpuMsAvg !== null ? ` • GPU ${gpuMsAvg.toFixed(1)} ms` : ''}`);
        fpsAccum = fpsFrames = 0;
      }
    }

    function bindExports(ex) {
      wasmEx = ex;
      Object.entries(COPY.dom || {}).forEach(([k, s]) => (dom[k] = q(s)));
      Object.entries(COPY.domAll || {}).forEach(([k, s]) => (dom[k] = qa(s)));
      Object.assign(dom, {
        radarCtx: dom.radar?.getContext('2d'),
        statBars: ['dmg', 'rng', 'acc', 'mob', 'rof'].map(k => [q(`[data-stat-${k}]`), q(`[data-stat-${k}-bonus]`)]),
        streaks: (COPY.streaks || []).map(([k, off, req, nm]) => [q(`[data-streak-row="${k}"]`), q(`[data-${k}-lbl]`), off, req, nm]),
      });
      ex.snap_init_map(0, 0);
      initGPU();
      initWS();
      const act = (id, arg = 0) => {
        ex.snap_ui_action(id, arg);
        syncUI(...memViews());
      };
      const exitPL = () => document.pointerLockElement && document.exitPointerLock();
      const SIMPLE = COPY.simpleActs || {}, DS_ACT = COPY.dsActs || [];
      el.addEventListener('click', ev => {
        const t = ev.target.closest('[data-act],[data-cac-weapon],[data-cac-slot],[data-cac-p1],[data-cac-p2],[data-cac-p3],[data-opt-step],[data-opt],[data-pr-step],[data-spawn-class],[data-roster-idx]');
        if (!t) return;
        audio.play('select');
        const a = t.dataset.act, ds = t.dataset, dMatch = DS_ACT.find(([k]) => ds[k] != null);
        if (a && SIMPLE[a]) {
          if (SIMPLE[a][2] === -1) exitPL();
          act(SIMPLE[a][0], SIMPLE[a][1]);
          if (SIMPLE[a][2] === 1) safeLock();
        } else if (dMatch) act(dMatch[1], Number(ds[dMatch[0]]));
        else if (a === 'play-online' || a === 'private-match') { act(a === 'play-online' ? 23 : 24, 0); wsJoin(urlRoom || (a === 'play-online' ? 'PUBLIC' : 'NEW'), a === 'private-match'); }
        else if (a === 'lobby-start' || a === 'lobby-vote' || a === 'lobby-leave') {
          if (a === 'lobby-start' && mpPlayers.length > 1 && !mpIsHost) return;
          wsSend({ type: a === 'lobby-start' ? 'start_match' : (a === 'lobby-vote' ? 'vote_skip' : 'leave') });
          act(a === 'lobby-vote' ? 27 : 1, a === 'lobby-start' ? 5 : (a === 'lobby-leave' ? 1 : 0));
        } else if (a === 'copy-room-link') {
          navigator.clipboard?.writeText(`${location.origin}${location.pathname}?room=${mpRoom}`).catch(() => {});
          tog(t, 'is-copied', true);
          t.textContent = 'COPIED';
          setTimeout(() => {
            tog(t, 'is-copied', false);
            t.textContent = 'COPY LINK';
          }, 1400);
        } else if (ds.optStep || ds.opt) {
          const idx = COPY.optKeys.indexOf(ds.optTarget || ds.opt);
          if (idx >= 0) { act(11, idx); act(ds.optStep === 'prev' ? 10 : 9, idx); }
        } else if (ds.prStep) {
          const pk = COPY.privKeys?.[ds.prKey] || 0;
          if (pk > 0) {
            act(35, ds.prStep === 'next' ? pk : -pk);
            const [ni] = memViews();
            wsSend({ type: 'set_rules', mapId: ni[M.UI + 17], modeId: ni[M.UI + 18], scoreLimit: ni[M.UI + 20], bots: ni[M.UI + 21] });
          }
        } else if (ds.spawnClass) {
          act(ds.spawnClass === 'sniper' ? 13 : 12, ds.spawnClass === 'custom' ? -(memViews()[0][M.UI + 67] + 1) : (ds.spawnClass === 'assault' ? 0 : 2));
          safeLock();
        }
      });
      el.addEventListener('mouseover', ev => {
        const it = ev.target.closest('.mw2-item,.opt-row,.roster-row');
        if (!it) return;
        if (it.classList.contains('mw2-item')) {
          const p = it.closest('.mw2-menu-list'), idx = p ? Array.from(p.querySelectorAll('.mw2-item')).filter(x => !x.classList.contains('is-hidden')).indexOf(it) : -1;
          if (idx >= 0) act(29, idx);
          if (it.dataset.hoverCls != null) act(30, Number(it.dataset.hoverCls));
        } else if (it.classList.contains('opt-row')) {
          const idx = COPY.optKeys.indexOf(it.dataset.opt);
          if (idx >= 0) act(11, idx);
        }
      });
      const nav = (ev, sfx, id, arg) => {
        ev.preventDefault();
        if (sfx) audio.play(sfx);
        act(id, arg);
      };
      const onKey = ev => {
        keys[ev.code] = true;
        if (lastScreen === 0 && (ev.code === 'Enter' || ev.code === 'Space')) return nav(ev, 'select', 1, 1);
        if (ev.code === 'Escape' && (lastScreen === 3 || lastScreen === 4 || lastScreen === 5)) return nav(ev, 'select', 2, 0);
        if (lastScreen === 4 && (ev.code === 'ArrowLeft' || ev.code === 'ArrowRight')) return nav(ev, 'select', ev.code === 'ArrowLeft' ? 10 : 9, memViews()[0][M.UI + 15]);
        if ((lastScreen !== 6 || lastPaused === 1) && lastScreen !== 0 && ['ArrowUp', 'ArrowDown', 'Enter'].includes(ev.code)) return nav(ev, ev.code === 'Enter' ? 'select' : 'hover', 28, ev.code === 'Enter' ? 0 : (ev.code === 'ArrowDown' ? 1 : -1));
        if (ev.code === 'Tab') return nav(ev, null, 21, 1);
        if (lastScreen === 6 && (ev.code === 'KeyP' || (ev.code === 'Escape' && !pointerLocked))) return nav(ev, null, 14, 0);
        if (lastScreen === 6 && lastPaused === 0) extraMask |= ({ KeyV: 1, KeyG: 2, KeyE: 4, KeyQ: 8 }[ev.code] || 0);
      };
      [
        ['keydown', onKey], ['keyup', ev => { keys[ev.code] = false; if (ev.code === 'Tab') act(21, 0); }], ['blur', clearKeys],
        ['mousemove', ev => { if (pointerLocked) { pendingDx += ev.movementX || 0; pendingDy += ev.movementY || 0; } }],
        ['mousedown', ev => {
          if (lastScreen !== 6 || lastPaused !== 0) return;
          if (!pointerLocked && ev.target === dom.canvas) { audio.ensure(); safeLock(); }
          if (ev.button === 0) mouseFire = true;
          if (ev.button === 2) mouseAds = true;
        }],
        ['mouseup', ev => { if (ev.button === 0) mouseFire = false; if (ev.button === 2) mouseAds = false; }],
        ['wheel', ev => { if (lastScreen === 6 && lastPaused === 0) pendingWheel += ev.deltaY > 0 ? 1 : -1; }, { passive: true }],
        ['contextmenu', ev => { if (lastScreen === 6) ev.preventDefault(); }],
      ].forEach(([ev, fn, opt]) => window.addEventListener(ev, fn, opt));
      document.addEventListener('pointerlockchange', () => {
        pointerLocked = (document.pointerLockElement === dom.canvas);
        if (!pointerLocked) mouseFire = mouseAds = false;
        act(16, pointerLocked ? 1 : 0);
      });
      document.addEventListener('visibilitychange', () => { if (!document.hidden) lastTs = 0; });
      if (urlRoom) act(24, 0);
      requestAnimationFrame(frame);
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
            joinpath(@__DIR__, "..", "SnapMath", "SnapMath.jl"),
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

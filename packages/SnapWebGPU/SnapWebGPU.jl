# SnapWebGPU.jl - Pure-Julia WasmGC Zero-Copy Linear Memory Bridge + Thin WebGPU 4x MSAA / Multiplayer FFI
# ALL physics, gunplay, AI, 4x4 matrix math, camera springs, particles, killstreaks, HUD formulas,
# input processing, radar projection, killfeed ring, and menu/options/pause/scoreboard state run in compiled Julia Wasm.
# JavaScript in _snap_runtime_js() is strictly the cleanly formatted irreducible browser FFI shim.

function _snap_phase2_exprs(analysis, _sig_idx, _island_mod)
    if !occursin("data-snap-arena", analysis.html)
        return (Expr[], Expr[])
    end

    sig_sync_stmts = if length(analysis.signals) >= 52
        pairs = [
            (0,  :(ui.screen)),
            (1,  :(ui.paused)),
            (2,  :(ui.weapon)),
            (3,  :(ui.perk1)),
            (4,  :(ui.perk2)),
            (5,  :(ui.perk3)),
            (6,  :(ui.map_id)),
            (7,  :(ui.mode_id)),
            (8,  :(ui.is_private)),
            (9,  :(ui.sensitivity)),
            (10, :(ui.button_layout)),
            (11, :(ui.look_inversion)),
            (12, :(ui.vibration)),
            (13, :(ui.volume)),
            (14, :(ui.perf_overlay)),
            (15, :(ui.focused_opt)),
            (16, :(ui.selected_roster)),
            (17, :(ui.hover_class)),
            (18, :(ui.score_limit)),
            (19, :(ui.bot_count)),
            (20, :(ui.vote_skip_done)),
            (21, :(ui.cac_slot)),
            (22, :(ui.controls_open)),
            (45, :(ui.in_match_class_pick)),
            (46, :(ui.class_notice_timer > 0.01f0 ? Int32(1) : Int32(0))),
            (47, :(ui.match_outcome)),
        ]
        out = Expr[:(_batch_start())]
        for (idx, expr) in pairs
            g = Symbol("_G$(idx)")
            set = Symbol("_S$(idx)")
            push!(out, :(let _v = $expr; if $g()() != _v; $set()(_v); end; end))
        end
        push!(out, :(_batch_end()))
        out
    else
        Expr[]
    end

    hud_sig_sync_stmts = if length(analysis.signals) >= 52
        pairs = [
            (22, :(ui.controls_open)),
            (23, :(ui.ads_toggled)),
            (24, :(st.weapon)),
            (25, :(st.stance)),
            (26, :(ui.hud_status_code)),
            (27, :(ui.hud_scope_on)),
            (28, :(ui.hud_breath_on)),
            (29, :(ui.scoreboard_open)),
            (30, :(ui.hud_reload_prompt)),
            (31, :(ui.hud_killcam_on)),
            (32, :(ui.medal_timer > 0.01f0 ? ui.medal_id : Int32(0))),
            (33, :(dom_flag)),
            (34, :(st.frag_ammo)),
            (35, :(st.stun_ammo)),
            (36, :(my_disp)),
            (37, :(en_disp)),
            (38, :(res)),
            (39, :(ui.hud_streak_uav)),
            (40, :(ui.hud_streak_strike)),
            (41, :(ui.hud_streak_harrier)),
            (42, :(st.hit_timer > 0.001 ? st.hit_kind : Int32(0))),
            (43, :(st.streak)),
            (44, :(ui.popup_timer > 0.01f0 ? ui.popup_val : Int32(0))),
            (45, :(ui.in_match_class_pick)),
            (46, :(ui.class_notice_timer > 0.01f0 ? Int32(1) : Int32(0))),
            (47, :(ui.match_outcome)),
            (48, :(st.plr_dom_state)),
            (49, :(ui.cs_timer > 0.01f0 ? ui.cs_kind : Int32(0))),
            (50, :((st.kc_active == Int32(1) && st.kc_play_t >= 2.4) ? Int32(1) : Int32(0))),
            (51, :(ui.popup_timer > 0.01f0 ? ui.popup_acc_mask : Int32(0))),
        ]
        out = Expr[:(_batch_start())]
        for (idx, expr) in pairs
            g = Symbol("_G$(idx)")
            set = Symbol("_S$(idx)")
            push!(out, :(let _v = $expr; if $g()() != _v; $set()(_v); end; end))
        end
        push!(out, :(_batch_end()))
        out
    else
        Expr[]
    end

    p2 = Expr[
        quote
            const _MEM_HEADER_OFF    = Int32(0)      # 512 B (128 x 32-bit, idx 0)
            const _MEM_UI_OFF        = Int32(512)    # 512 B (128 x 32-bit, idx 128)
            const _MEM_POST_UNI_OFF  = Int32(1024)   # 32 B  (8 f32, idx 256)
            const _MEM_UNI_OFF       = Int32(1280)   # 256 B (64 f32, idx 320)
            const _MEM_MESH_UNI_OFF  = Int32(1536)   # 65536 B (256 * 64 f32, idx 384)
            const _MEM_MESH_META_OFF = Int32(67072)  # 3072 B (256 * 3 i32, idx 16768)
            const _MEM_INST_OFF      = Int32(70144)  # 73728 B (1536 * 12 f32, idx 17536)
            const _MEM_WISP_OFF      = Int32(143872) # 2048 B (64 * 8 f32, idx 35968)
            const _MEM_VM_INST_OFF   = Int32(145920) # 7680 B (160 * 12 f32, idx 36480)
            const _MEM_RADAR_OFF     = Int32(153600) # 768 B (32 * 6 f32, idx 38400)
            const _MEM_BRUSH_OFF     = Int32(154368) # 10240 B (512 * 5 f32, idx 38592)
            const _MEM_CUBE_PN_OFF   = Int32(164608) # 864 B (216 f32, idx 41152)
            const _MEM_SKIN_META_OFF = Int32(165632) # 256 B (i32[41408] = skin_op_count)
            const _MEM_SKIN_UNI_OFF  = Int32(165888) # 4096 B (16 * 64 f32, idx 41472)
            const _MEM_SKIN_BONES_OFF = Int32(170240) # 24576 B (16 * 24 * 16 f32, idx 42560)
            const _MEM_TOTAL_BYTES   = Int32(262144) # 4 Wasm pages (262144 B)

            const _SNAP_STATE      = Main.create_empty_snap_state()
            const _SNAP_RENDER     = Main.create_snap_render_state()
            const _SNAP_UI         = Main.create_snap_ui_state()
            const _SNAP_MESH_FLAGS = Int32[Int32(0)]
            const _SNAP_BRUSH_CNT  = Int32[Int32(0)]
            const _SNAP_LAST_MAP   = Int32[Int32(-1)]
            const _SNAP_STEP_ALT   = Int32[Int32(0)]
            const _SNAP_WAS_REL    = Int32[Int32(0)]

            @inline function _lm_i32!(base::Int32, idx::Int32, val::Int32)::Nothing
                Main.WasmTarget.linear_mem_store_i32!(base + idx * Int32(4), val)
                return nothing
            end

            @inline function _lm_f32!(base::Int32, idx::Int32, val::Float32)::Nothing
                Main.WasmTarget.linear_mem_store_f32!(base + idx * Int32(4), val)
                return nothing
            end

            # Typed WasmGC host-module imports ("snap_host"): thin raw WebAudio & Canvas2D hardware drivers
            @noinline _sh_a_vol(v::Float32)::Cvoid =
                ccall((:a_vol, "snap_host"), Cvoid, (Float32,), v)
            @noinline _sh_a_noise_ex(dur::Float32, freq::Float32, q::Float32, gain::Float32, pan::Float32, ft::Int32, dly::Float32, atk::Float32)::Cvoid =
                ccall((:a_noise, "snap_host"), Cvoid, (Float32, Float32, Float32, Float32, Float32, Int32, Float32, Float32), dur, freq, q, gain, pan, ft, dly, atk)
            @inline _sh_a_noise(dur::Float32, freq::Float32, q::Float32, gain::Float32, pan::Float32, ft::Int32)::Cvoid =
                _sh_a_noise_ex(dur, freq, q, gain, pan, ft, 0.0f0, 0.002f0)
            @noinline _sh_a_tone_ex(f0::Float32, f1::Float32, dur::Float32, gain::Float32, ot::Int32, dly::Float32, pan::Float32)::Cvoid =
                ccall((:a_tone, "snap_host"), Cvoid, (Float32, Float32, Float32, Float32, Int32, Float32, Float32), f0, f1, dur, gain, ot, dly, pan)
            @inline _sh_a_tone(f0::Float32, f1::Float32, dur::Float32, gain::Float32, ot::Int32, dly::Float32)::Cvoid =
                _sh_a_tone_ex(f0, f1, dur, gain, ot, dly, 0.0f0)
            @noinline _sh_a_stop_rel()::Cvoid =
                ccall((:a_stop_rel, "snap_host"), Cvoid, ())
            @noinline _sh_rumble(ms::Int32, st::Float32)::Cvoid =
                ccall((:rumble, "snap_host"), Cvoid, (Int32, Float32), ms, st)

            @noinline _sh_r_begin()::Int32 =
                ccall((:r_begin, "snap_host"), Int32, ())
            @noinline _sh_r_xf(cx::Float32, cy::Float32, rot::Float32, tx::Float32, ty::Float32)::Cvoid =
                ccall((:r_xf, "snap_host"), Cvoid, (Float32, Float32, Float32, Float32, Float32), cx, cy, rot, tx, ty)
            @noinline _sh_r_pop()::Cvoid =
                ccall((:r_pop, "snap_host"), Cvoid, ())
            @noinline _sh_r_rect(x::Float32, y::Float32, w::Float32, h::Float32, fc::Int32, sc::Int32, lw::Float32)::Cvoid =
                ccall((:r_rect, "snap_host"), Cvoid, (Float32, Float32, Float32, Float32, Int32, Int32, Float32), x, y, w, h, fc, sc, lw)
            @noinline _sh_r_dot(x::Float32, y::Float32, r::Float32, fc::Int32, sc::Int32, lw::Float32, a::Float32)::Cvoid =
                ccall((:r_dot, "snap_host"), Cvoid, (Float32, Float32, Float32, Int32, Int32, Float32, Float32), x, y, r, fc, sc, lw, a)
            @noinline _sh_r_tri(x1::Float32, y1::Float32, x2::Float32, y2::Float32, x3::Float32, y3::Float32, fc::Int32, a::Float32)::Cvoid =
                ccall((:r_tri, "snap_host"), Cvoid, (Float32, Float32, Float32, Float32, Float32, Float32, Int32, Float32), x1, y1, x2, y2, x3, y3, fc, a)
            @noinline _sh_r_quad(x1::Float32, y1::Float32, x2::Float32, y2::Float32, x3::Float32, y3::Float32, x4::Float32, y4::Float32, fc::Int32, sc::Int32)::Cvoid =
                ccall((:r_quad, "snap_host"), Cvoid, (Float32, Float32, Float32, Float32, Float32, Float32, Float32, Float32, Int32, Int32), x1, y1, x2, y2, x3, y3, x4, y4, fc, sc)
            @noinline _sh_r_ch(code::Int32, x::Float32, y::Float32, fc::Int32, sz::Int32)::Cvoid =
                ccall((:r_ch, "snap_host"), Cvoid, (Int32, Float32, Float32, Int32, Int32), code, x, y, fc, sz)

            # Pure-Julia Audio Synthesizer & Event Dispatcher (zero sound recipes in JS!)
            # ftype bits: 0..3 (0=bandpass,1=lowpass,2=highpass,3=peaking) | +8 = cleanBus | +16 = cancelable reload node
            # otype bits: 0..3 (0=sine,1=triangle,2=sawtooth,3=square)      | +8 = cleanBus | +16 = cancelable reload node
            # cue: 0=hover, 1=select, 2=kill, 3=reload, 4=dry, 5=step, 6=hurt, 7=knife, 8=streak, 9=uav, 10=strike, 11=boom0, 12=boom1
            function _snap_play_sfx!(cue::Int32)::Nothing
                if cue == Int32(0)
                    _sh_a_tone(620.0f0, 740.0f0, 0.028f0, 0.042f0, Int32(8), 0.0f0)
                elseif cue == Int32(1)
                    _sh_a_tone(520.0f0, 880.0f0, 0.048f0, 0.072f0, Int32(9), 0.0f0)
                elseif cue == Int32(2)
                    # Authentic MW2 dry tactical kill-confirm low thump + subtle metallic click (never arcade chime!)
                    _sh_a_tone_ex(138.0f0, 52.0f0, 0.075f0, 0.24f0, Int32(8), 0.014f0, 0.0f0)
                    _sh_a_noise_ex(0.026f0, 1750.0f0, 2.6f0, 0.16f0, 0.0f0, Int32(8), 0.014f0, 0.001f0)
                elseif cue == Int32(3)
                    _sh_a_noise(0.05f0, 1900.0f0, 2.2f0, 0.12f0, 0.0f0, Int32(8))
                    _sh_a_tone(460.0f0, 620.0f0, 0.045f0, 0.08f0, Int32(9), 0.03f0)
                elseif cue == Int32(4)
                    _sh_a_noise(0.024f0, 3100.0f0, 3.4f0, 0.13f0, 0.0f0, Int32(8))
                    _sh_a_tone(980.0f0, 480.0f0, 0.020f0, 0.075f0, Int32(9), 0.0f0)
                elseif cue == Int32(5)
                    _sh_a_noise(0.045f0, 360.0f0, 1.4f0, 0.085f0, 0.0f0, Int32(9))
                elseif cue == Int32(6)
                    _sh_a_tone(145.0f0, 62.0f0, 0.11f0, 0.22f0, Int32(1), 0.0f0)
                    _sh_a_noise(0.065f0, 520.0f0, 1.2f0, 0.18f0, 0.0f0, Int32(1))
                elseif cue == Int32(7)
                    _sh_a_noise(0.10f0, 2400.0f0, 1.8f0, 0.24f0, 0.0f0, Int32(8))
                    _sh_a_tone(360.0f0, 130.0f0, 0.075f0, 0.14f0, Int32(9), 0.0f0)
                elseif cue == Int32(8)
                    # Gritty military snare-thump & low brass chord for killstreak ready
                    _sh_a_tone_ex(185.0f0, 92.0f0, 0.14f0, 0.20f0, Int32(9), 0.0f0, 0.0f0)
                    _sh_a_tone_ex(277.0f0, 277.0f0, 0.22f0, 0.13f0, Int32(9), 0.05f0, 0.0f0)
                    _sh_a_noise_ex(0.045f0, 1600.0f0, 1.8f0, 0.11f0, 0.0f0, Int32(8), 0.0f0, 0.002f0)
                elseif cue == Int32(9)
                    _sh_a_tone(1180.0f0, 1420.0f0, 0.07f0, 0.06f0, Int32(8), 0.0f0)
                elseif cue == Int32(10)
                    _sh_a_noise(0.55f0, 420.0f0, 0.7f0, 0.32f0, 0.0f0, Int32(0))
                    _sh_a_tone(240.0f0, 95.0f0, 0.45f0, 0.24f0, Int32(1), 0.05f0)
                elseif cue == Int32(11)
                    _sh_a_noise(0.46f0, 230.0f0, 0.5f0, 0.54f0, 0.0f0, Int32(1))
                    _sh_a_tone(92.0f0, 26.0f0, 0.38f0, 0.46f0, Int32(0), 0.0f0)
                elseif cue == Int32(12)
                    _sh_a_tone(2650.0f0, 2400.0f0, 0.34f0, 0.16f0, Int32(8), 0.0f0)
                    _sh_a_noise(0.18f0, 2200.0f0, 1.4f0, 0.24f0, 0.0f0, Int32(0))
                elseif cue == Int32(13)
                    # Crisp multi-shard architectural glass shatter (impact crack + cascading high crystalline tinkles)
                    _sh_a_noise_ex(0.085f0, 5200.0f0, 1.2f0, 0.36f0, 0.0f0, Int32(8), 0.0f0, 0.001f0)
                    _sh_a_noise_ex(0.140f0, 7400.0f0, 2.0f0, 0.28f0, -0.25f0, Int32(8), 0.028f0, 0.002f0)
                    _sh_a_noise_ex(0.160f0, 6100.0f0, 2.4f0, 0.22f0,  0.28f0, Int32(8), 0.068f0, 0.003f0)
                    _sh_a_tone_ex(3420.0f0, 2180.0f0, 0.055f0, 0.12f0, Int32(8), 0.015f0, 0.0f0)
                    _sh_a_tone_ex(4680.0f0, 2940.0f0, 0.065f0, 0.10f0, Int32(8), 0.052f0, 0.0f0)
                end
                return nothing
            end

            function _snap_play_slapback!(map_id::Int32, base_gain::Float32)::Nothing
                # Map-specific 2-tap acoustic environment slapback reflections
                if map_id == Main.MAP_CONCOURSE
                    _sh_a_noise_ex(0.12f0, 1650.0f0, 0.75f0, base_gain * 0.48f0, -0.35f0, Int32(8), 0.028f0, 0.004f0)
                    _sh_a_noise_ex(0.24f0, 1120.0f0, 0.65f0, base_gain * 0.30f0,  0.38f0, Int32(8), 0.074f0, 0.010f0)
                elseif map_id == Main.MAP_BONEYARD
                    _sh_a_noise_ex(0.18f0, 980.0f0,  0.85f0, base_gain * 0.42f0,  0.32f0, Int32(8), 0.048f0, 0.006f0)
                    _sh_a_noise_ex(0.32f0, 620.0f0,  0.60f0, base_gain * 0.26f0, -0.30f0, Int32(9), 0.112f0, 0.014f0)
                else
                    _sh_a_noise_ex(0.16f0, 740.0f0,  0.65f0, base_gain * 0.38f0, -0.28f0, Int32(9), 0.062f0, 0.008f0)
                    _sh_a_noise_ex(0.30f0, 480.0f0,  0.55f0, base_gain * 0.22f0,  0.32f0, Int32(9), 0.135f0, 0.016f0)
                end
                return nothing
            end

            function _snap_play_shot!(w::Int32, rng_seed::Int32, map_id::Int32)::Nothing
                # Subtle +/-4% pitch variance per round so full-auto sounds organic, never sewing-machine flat
                jit = 0.96f0 + Float32(rng_seed & Int32(255)) * (0.08f0 / 255.0f0)
                if w == Int32(1)
                    # Intervention .408 CheyTac: supersonic cannon crack + clean lowpass chest boom + long desert echo (zero sawtooth buzz!)
                    _sh_a_noise_ex(0.026f0, 3050.0f0 * jit, 0.72f0, 0.64f0, 0.0f0, Int32(2), 0.0f0, 0.001f0)
                    _sh_a_noise_ex(0.24f0,  640.0f0  * jit, 0.65f0, 0.56f0, 0.0f0, Int32(0), 0.0f0, 0.002f0)
                    _sh_a_tone_ex(108.0f0 * jit, 26.0f0, 0.20f0, 0.54f0, Int32(0), 0.0f0, 0.0f0)
                    _sh_a_noise_ex(0.16f0,  220.0f0  * jit, 0.80f0, 0.42f0, 0.0f0, Int32(1), 0.0f0, 0.002f0)
                    _snap_play_slapback!(map_id, 0.48f0)
                elseif w == Int32(2)
                    # UMP-45: heavy subsonic .45 ACP thump + crisp polymer bolt cycle + multi-bounce brass
                    _sh_a_noise_ex(0.016f0, 2500.0f0 * jit, 0.90f0, 0.44f0, 0.0f0, Int32(2), 0.0f0, 0.001f0)
                    _sh_a_noise_ex(0.078f0, 1250.0f0 * jit, 0.95f0, 0.34f0, 0.0f0, Int32(0), 0.0f0, 0.0015f0)
                    _sh_a_tone_ex(168.0f0 * jit, 48.0f0, 0.068f0, 0.32f0, Int32(1), 0.0f0, 0.0f0)
                    _sh_a_noise_ex(0.022f0, 3600.0f0 * jit, 3.2f0, 0.16f0, 0.15f0, Int32(8), 0.020f0, 0.001f0)
                    _snap_play_slapback!(map_id, 0.26f0)
                    _sh_a_tone_ex(6300.0f0 * jit, 5600.0f0, 0.020f0, 0.028f0, Int32(8), 0.42f0, 0.36f0)
                    _sh_a_tone_ex(6550.0f0 * jit, 5900.0f0, 0.015f0, 0.016f0, Int32(8), 0.56f0, 0.42f0)
                elseif w == Int32(3)
                    # Desert Eagle .50 AE: sharp magnum blast + bright chrome slide clack + booming slapback
                    _sh_a_noise_ex(0.020f0, 3200.0f0 * jit, 0.80f0, 0.56f0, 0.0f0, Int32(2), 0.0f0, 0.001f0)
                    _sh_a_noise_ex(0.15f0,  940.0f0  * jit, 0.72f0, 0.46f0, 0.0f0, Int32(0), 0.0f0, 0.0015f0)
                    _sh_a_tone_ex(136.0f0 * jit, 34.0f0, 0.13f0, 0.44f0, Int32(0), 0.0f0, 0.0f0)
                    _sh_a_noise_ex(0.024f0, 4400.0f0 * jit, 3.6f0, 0.20f0, 0.12f0, Int32(8), 0.022f0, 0.001f0)
                    _snap_play_slapback!(map_id, 0.38f0)
                    _sh_a_tone_ex(5800.0f0 * jit, 5200.0f0, 0.022f0, 0.034f0, Int32(8), 0.45f0, 0.32f0)
                    _sh_a_tone_ex(6050.0f0 * jit, 5450.0f0, 0.016f0, 0.019f0, Int32(8), 0.60f0, 0.38f0)
                else
                    # M4A1 5.56mm: crisp supersonic crack + punchy mid body + BCG metallic clack + slapback
                    _sh_a_noise_ex(0.018f0, 3400.0f0 * jit, 0.85f0, 0.52f0, 0.0f0, Int32(2), 0.0f0, 0.001f0)
                    _sh_a_noise_ex(0.095f0, 1180.0f0 * jit, 0.80f0, 0.38f0, 0.0f0, Int32(0), 0.0f0, 0.0015f0)
                    _sh_a_tone_ex(148.0f0 * jit, 40.0f0, 0.082f0, 0.34f0, Int32(1), 0.0f0, 0.0f0)
                    _sh_a_noise_ex(0.020f0, 4100.0f0 * jit, 3.4f0, 0.17f0, 0.16f0, Int32(8), 0.018f0, 0.001f0)
                    _sh_a_tone_ex(1450.0f0 * jit, 720.0f0, 0.018f0, 0.09f0, Int32(9), 0.018f0, 0.16f0)
                    _snap_play_slapback!(map_id, 0.32f0)
                    _sh_a_tone_ex(6600.0f0 * jit, 5900.0f0, 0.018f0, 0.026f0, Int32(8), 0.44f0, 0.38f0)
                    _sh_a_tone_ex(6850.0f0 * jit, 6100.0f0, 0.014f0, 0.014f0, Int32(8), 0.58f0, 0.44f0)
                end
                return nothing
            end

            function _snap_play_reload_stage!(stage::Int32)::Nothing
                # All reload foley routes to cleanBus (+8) & reload-cancelable tracker (+16) => +24
                if stage == Int32(1)
                    _sh_a_noise_ex(0.016f0, 4200.0f0, 3.0f0, 0.18f0, -0.10f0, Int32(26), 0.0f0, 0.001f0)
                    _sh_a_tone_ex(1850.0f0, 920.0f0, 0.018f0, 0.14f0, Int32(25), 0.0f0, -0.10f0)
                elseif stage == Int32(2)
                    _sh_a_noise_ex(0.115f0, 1380.0f0, 2.8f0, 0.17f0, -0.14f0, Int32(24), 0.0f0, 0.022f0)
                    _sh_a_tone_ex(245.0f0, 165.0f0, 0.065f0, 0.09f0, Int32(25), 0.025f0, -0.14f0)
                elseif stage == Int32(3)
                    _sh_a_noise_ex(0.068f0, 1950.0f0, 2.6f0, 0.14f0, -0.08f0, Int32(24), 0.0f0, 0.012f0)
                elseif stage == Int32(4)
                    _sh_a_tone_ex(168.0f0, 56.0f0, 0.058f0, 0.30f0, Int32(24), 0.0f0, -0.06f0)
                    _sh_a_noise_ex(0.038f0, 540.0f0, 4.2f0, 0.26f0, -0.06f0, Int32(24), 0.0f0, 0.002f0)
                    _sh_a_noise_ex(0.018f0, 3450.0f0, 3.2f0, 0.22f0, -0.04f0, Int32(24), 0.018f0, 0.001f0)
                elseif stage == Int32(5)
                    _sh_a_tone_ex(195.0f0, 74.0f0, 0.024f0, 0.22f0, Int32(24), 0.0f0, -0.12f0)
                    _sh_a_noise_ex(0.030f0, 2650.0f0, 2.8f0, 0.26f0, 0.05f0, Int32(24), 0.014f0, 0.001f0)
                    _sh_a_tone_ex(1120.0f0, 410.0f0, 0.024f0, 0.16f0, Int32(25), 0.014f0, 0.05f0)
                elseif stage == Int32(6)
                    _sh_a_noise_ex(0.026f0, 960.0f0, 2.2f0, 0.26f0, -0.15f0, Int32(24), 0.0f0, 0.001f0)
                    _sh_a_noise_ex(0.034f0, 2250.0f0, 3.0f0, 0.28f0, 0.06f0, Int32(24), 0.016f0, 0.001f0)
                    _sh_a_tone_ex(265.0f0, 78.0f0, 0.046f0, 0.22f0, Int32(25), 0.016f0, 0.06f0)
                elseif stage == Int32(7)
                    _sh_a_tone_ex(3100.0f0, 1850.0f0, 0.026f0, 0.18f0, Int32(25), 0.0f0, 0.04f0)
                    _sh_a_noise_ex(0.020f0, 4200.0f0, 3.2f0, 0.24f0, 0.04f0, Int32(26), 0.0f0, 0.001f0)
                elseif stage == Int32(8)
                    _sh_a_noise_ex(0.075f0, 1750.0f0, 2.8f0, 0.22f0, 0.16f0, Int32(24), 0.0f0, 0.008f0)
                    _sh_a_noise_ex(0.065f0, 2150.0f0, 3.0f0, 0.22f0, 0.16f0, Int32(24), 0.12f0, 0.008f0)
                    _sh_a_tone_ex(340.0f0, 110.0f0, 0.038f0, 0.20f0, Int32(25), 0.20f0, 0.16f0)
                elseif stage == Int32(11)
                    _sh_a_noise_ex(0.018f0, 2850.0f0, 3.4f0, 0.18f0, 0.18f0, Int32(8), 0.0f0, 0.001f0)
                    _sh_a_tone_ex(1650.0f0, 980.0f0, 0.016f0, 0.11f0, Int32(9), 0.0f0, 0.18f0)
                elseif stage == Int32(12)
                    _sh_a_noise_ex(0.085f0, 1680.0f0, 2.8f0, 0.20f0, 0.18f0, Int32(8), 0.0f0, 0.010f0)
                    _sh_a_tone_ex(5400.0f0, 4800.0f0, 0.024f0, 0.042f0, Int32(8), 0.28f0, 0.42f0)
                    _sh_a_tone_ex(5650.0f0, 5050.0f0, 0.018f0, 0.022f0, Int32(8), 0.44f0, 0.48f0)
                elseif stage == Int32(13)
                    _sh_a_noise_ex(0.078f0, 2080.0f0, 2.9f0, 0.20f0, 0.16f0, Int32(8), 0.0f0, 0.008f0)
                elseif stage == Int32(14)
                    _sh_a_tone_ex(320.0f0, 108.0f0, 0.034f0, 0.22f0, Int32(9), 0.0f0, 0.14f0)
                    _sh_a_noise_ex(0.022f0, 3250.0f0, 3.2f0, 0.20f0, 0.14f0, Int32(8), 0.006f0, 0.001f0)
                end
                return nothing
            end

            function _snap_emit_audio!(ui::Main.SnapUIState, st::Main.SnapSimState, bot_pan::Float32, bot_gain::Float32)::Nothing
                if ui.screen != Int32(6) || ui.paused != Int32(0)
                    @inbounds if _SNAP_WAS_REL[1] == Int32(1)
                        _sh_a_stop_rel()
                        _SNAP_WAS_REL[1] = Int32(0)
                    end
                    return nothing
                end
                vib = ui.vibration != Int32(0)
                uav_act = ui.hud_streak_uav == Int32(2) ? Int32(1) : Int32(0)
                if uav_act == Int32(1) && ui.uav_was_active == Int32(0)
                    _snap_play_sfx!(Int32(9))
                end
                ui.uav_was_active = uav_act

                # Cancel any in-flight scheduled reload audio immediately if reload was aborted mid-way!
                is_rel = st.reload_timer > 0.0 ? Int32(1) : Int32(0)
                @inbounds begin
                    if _SNAP_WAS_REL[1] == Int32(1) && is_rel == Int32(0) && st.ev_reload == Int32(0)
                        _sh_a_stop_rel()
                    end
                    _SNAP_WAS_REL[1] = is_rel
                end

                if st.ev_shot > Int32(0)
                    _snap_play_shot!(st.weapon, st.rng, st.map_id)
                    if vib; _sh_rumble(Int32(55), 0.45f0); end
                end
                if st.ev_hit > Int32(0)
                    # Crisp MW2 hitmarker on cleanBus offset +12ms so gun transient never masks it!
                    _sh_a_noise_ex(0.022f0, 2320.0f0, 2.4f0, 0.36f0, 0.0f0, Int32(8), 0.012f0, 0.001f0)
                    _sh_a_tone_ex(445.0f0, 165.0f0, 0.020f0, 0.24f0, Int32(9), 0.012f0, 0.0f0)
                    if st.ev_hit == Int32(2) || st.ev_hit == Int32(4)
                        _sh_a_tone_ex(3380.0f0, 3140.0f0, 0.048f0, 0.20f0, Int32(8), 0.018f0, 0.0f0)
                        _sh_a_tone_ex(5120.0f0, 4880.0f0, 0.036f0, 0.12f0, Int32(8), 0.020f0, 0.0f0)
                    end
                    if st.ev_wallbang > Int32(0)
                        _sh_a_noise_ex(0.035f0, 1450.0f0, 1.8f0, 0.20f0, 0.0f0, Int32(8), 0.010f0, 0.001f0)
                    end
                    if vib; _sh_rumble(Int32(45), 0.35f0); end
                end
                if st.ev_bot_shot > Int32(0)
                    b_id = st.ev_bot_shot
                    @inbounds bw = (b_id >= Int32(1) && b_id <= length(st.bot_weap)) ? st.bot_weap[b_id] : Int32(0)
                    if bw == Main.WEAP_SNIPER
                        _sh_a_noise_ex(0.18f0, 720.0f0, 0.7f0, 0.34f0 * bot_gain, bot_pan, Int32(0), 0.0f0, 0.001f0)
                        _sh_a_tone_ex(115.0f0, 32.0f0, 0.14f0, 0.26f0 * bot_gain, Int32(0), 0.0f0, bot_pan)
                    elseif bw == Main.WEAP_SMG
                        _sh_a_noise_ex(0.07f0, 1320.0f0, 1.0f0, 0.22f0 * bot_gain, bot_pan, Int32(0), 0.0f0, 0.002f0)
                        _sh_a_tone_ex(165.0f0, 56.0f0, 0.048f0, 0.14f0 * bot_gain, Int32(1), 0.0f0, bot_pan)
                    else
                        _sh_a_noise_ex(0.09f0, 1080.0f0, 0.85f0, 0.25f0 * bot_gain, bot_pan, Int32(0), 0.0f0, 0.002f0)
                        _sh_a_tone_ex(140.0f0, 48.0f0, 0.060f0, 0.16f0 * bot_gain, Int32(1), 0.0f0, bot_pan)
                    end
                end
                if st.ev_harrier_shot > Int32(0)
                    _sh_a_noise(0.08f0, 1050.0f0, 0.9f0, 0.121f0, 0.0f0, Int32(0))
                end
                if st.ev_kill > Int32(0);          _snap_play_sfx!(Int32(2));  if vib; _sh_rumble(Int32(110), 0.72f0); end; end
                if st.ev_hurt > Int32(0);          _snap_play_sfx!(Int32(6));  if vib; _sh_rumble(Int32(130), 0.85f0); end; end
                if st.ev_player_died > Int32(0)
                    _sh_a_tone_ex(110.0f0, 34.0f0, 0.28f0, 0.32f0, Int32(8), 0.0f0, 0.0f0)
                    _sh_a_noise_ex(0.24f0, 260.0f0, 0.8f0, 0.22f0, 0.0f0, Int32(9), 0.0f0, 0.015f0)
                end
                if st.ev_streak > Int32(0);        _snap_play_sfx!(Int32(8));  end
                if st.ev_medal > Int32(0)
                    _sh_a_tone_ex(310.0f0, 465.0f0, 0.09f0, 0.10f0, Int32(9), 0.03f0, 0.0f0)
                end
                if st.ev_footstep > Int32(0)
                    @inbounds begin
                        _SNAP_STEP_ALT[1] = Int32(1) - _SNAP_STEP_ALT[1]
                        fpan = _SNAP_STEP_ALT[1] == Int32(0) ? -0.14f0 : 0.14f0
                        fpit = _SNAP_STEP_ALT[1] == Int32(0) ? 0.94f0 : 1.07f0
                    end
                    if st.ev_footstep == Int32(2)
                        # Crisp metallic ladder rung clank
                        _sh_a_tone_ex(920.0f0 * fpit, 440.0f0, 0.036f0, 0.10f0, Int32(9), 0.0f0, fpan)
                        _sh_a_noise_ex(0.028f0, 2800.0f0 * fpit, 3.2f0, 0.11f0, fpan, Int32(8), 0.0f0, 0.001f0)
                    elseif st.map_id == Main.MAP_CONCOURSE
                        # Hard indoor terrazzo boot heel tap
                        _sh_a_noise_ex(0.030f0, 920.0f0 * fpit, 1.8f0, 0.085f0, fpan, Int32(8), 0.0f0, 0.001f0)
                        _sh_a_tone_ex(195.0f0 * fpit, 88.0f0, 0.026f0, 0.060f0, Int32(8), 0.0f0, fpan)
                    else
                        # Gritty desert gravel/sand boot crunch
                        _sh_a_noise_ex(0.052f0, 480.0f0 * fpit, 1.2f0, 0.095f0, fpan, Int32(9), 0.0f0, 0.004f0)
                        _sh_a_noise_ex(0.038f0, 2100.0f0 * fpit, 1.6f0, 0.042f0, fpan, Int32(8), 0.005f0, 0.004f0)
                    end
                end
                if st.ev_land_vy > 0.6
                    lg = Float32(clamp((st.ev_land_vy - 0.6) * 0.055, 0.08, 0.34))
                    _sh_a_tone_ex(122.0f0, 38.0f0, 0.095f0, lg, Int32(8), 0.0f0, 0.0f0)
                    _sh_a_noise_ex(0.080f0, 420.0f0, 1.0f0, lg * 0.78f0, 0.0f0, Int32(9), 0.0f0, 0.002f0)
                end
                if st.ev_swap > Int32(0)
                    _sh_a_noise_ex(0.095f0, 1450.0f0, 1.8f0, 0.12f0, 0.10f0, Int32(8), 0.0f0, 0.015f0)
                    _sh_a_tone_ex(520.0f0, 310.0f0, 0.032f0, 0.065f0, Int32(9), 0.045f0, 0.10f0)
                end
                if st.ev_breath == Int32(1)
                    _sh_a_noise_ex(0.22f0, 920.0f0, 2.0f0, 0.075f0, 0.0f0, Int32(8), 0.0f0, 0.06f0)
                elseif st.ev_breath == Int32(2)
                    _sh_a_noise_ex(0.28f0, 1280.0f0, 1.6f0, 0.13f0, 0.0f0, Int32(8), 0.0f0, 0.02f0)
                end
                if st.ev_reload_sfx > Int32(0);    _snap_play_reload_stage!(st.ev_reload_sfx); end
                if st.ev_strike_launch > Int32(0); _snap_play_sfx!(Int32(10)); end
                if st.ev_strike_impact > Int32(0); _snap_play_sfx!(Int32(11)); if vib; _sh_rumble(Int32(240), 0.95f0); end; end
                if st.ev_frag_boom > Int32(0);     _snap_play_sfx!(Int32(11)); if vib; _sh_rumble(Int32(160), 0.80f0); end; end
                if st.ev_stun_boom > Int32(0);     _snap_play_sfx!(Int32(12)); if vib; _sh_rumble(Int32(140), 0.60f0); end; end
                if st.ev_melee > Int32(0);         _snap_play_sfx!(Int32(7));  if vib; _sh_rumble(Int32(65), 0.50f0); end; end
                if st.ev_dry_fire > Int32(0);      _snap_play_sfx!(Int32(4));  end
                if st.ev_glass_break > Int32(0);   _snap_play_sfx!(Int32(13)); if vib; _sh_rumble(Int32(55), 0.38f0); end; end
                return nothing
            end

            # Pure-Julia Canvas2D Tactical Minimap Renderer (zero radar drawing logic in JS!)
            function _snap_draw_radar!(ui::Main.SnapUIState, st::Main.SnapSimState, rs::Main.SnapRenderState)::Nothing
                if ui.screen != Int32(6) || ui.paused != Int32(0)
                    return nothing
                end
                w_i = _sh_r_begin()
                if w_i <= Int32(0)
                    return nothing
                end
                wf = Float32(w_i)
                cx = wf * 0.5f0
                cy = cx
                sc = wf * rs.radar_scale
                hx_r = rs.arena_hx
                hz_r = rs.arena_hz

                _sh_r_xf(cx, cy, -Float32(st.yaw), -Float32(st.px) * sc, -Float32(st.pz) * sc)
                _sh_r_rect(-hx_r * sc, -hz_r * sc, hx_r * 2.0f0 * sc, hz_r * 2.0f0 * sc, Int32(0), Int32(1), 1.1f0)
                n = st.brush_count
                bi = Int32(2)
                drawn = Int32(0)
                while bi <= n && drawn < Main.SNAP_MAX_BRUSHES
                    @inbounds begin
                        bcy = st.b_cy[bi]
                        bbot = bcy - st.b_hy[bi]
                        bmat = st.b_mat[bi]
                        bhx = st.b_hx[bi]
                        bhz = st.b_hz[bi]
                        if bbot <= 4.3 && bcy <= 7.8 && st.b_hy[bi] >= 0.36 && bmat != Int32(7) && bmat != Int32(11) && !(bmat == Int32(10) && bhx > 0.35 && bhz > 0.35) && (bmat != Int32(9) || bhx >= 0.45 || bhz >= 0.45)
                            rx = Float32(st.b_cx[bi] - bhx) * sc
                            ry = Float32(st.b_cz[bi] - bhz) * sc
                            rw = Float32(bhx * 2.0) * sc
                            rh = Float32(bhz * 2.0) * sc
                            _sh_r_rect(rx, ry, rw, rh, Int32(2), Int32(3), 0.85f0)
                            drawn += Int32(1)
                        end
                    end
                    bi += Int32(1)
                end
                _sh_r_pop()

                if rs.uav_sonar_r > 0.1f0
                    _sh_r_dot(cx, cy, rs.uav_sonar_r * sc, Int32(0), Int32(4), 1.6f0, 1.0f0)
                end

                nb = rs.radar_blip_count
                i = Int32(0)
                while i < nb
                    o = i * Int32(6) + Int32(1)
                    @inbounds begin
                        bx = cx + rs.radar_blip_buf[o] * cx
                        by = cy + rs.radar_blip_buf[o + Int32(1)] * cy
                        al = rs.radar_blip_buf[o + Int32(2)]
                        elev = rs.radar_blip_buf[o + Int32(3)]
                        kind = unsafe_trunc(Int32, floor(rs.radar_blip_buf[o + Int32(4)] + 0.5f0))
                    end
                    al_c = al < 0.15f0 ? 0.15f0 : (al > 1.0f0 ? 1.0f0 : al)
                    col = kind == Int32(3) ? Int32(5) : (kind == Int32(4) ? Int32(6) : Int32(7))
                    if kind >= Int32(5)
                        fcol = kind == Int32(6) ? Int32(5) : (kind == Int32(7) ? Int32(8) : Int32(9))
                        _sh_r_dot(bx, by, 6.0f0, fcol, Int32(10), 1.2f0, al_c)
                        ch = Int32(64) + unsafe_trunc(Int32, floor(elev + 0.5f0))
                        _sh_r_ch(ch, bx, by + 0.5f0, Int32(10), Int32(8))
                    elseif elev > 0.5f0 || elev < -0.5f0
                        sv = elev > 0.0f0 ? 1.0f0 : -1.0f0
                        _sh_r_tri(bx, by - 4.2f0 * sv, bx + 3.8f0, by + 3.0f0 * sv, bx - 3.8f0, by + 3.0f0 * sv, col, al_c)
                    else
                        _sh_r_dot(bx, by, 3.1f0, col, Int32(0), 0.0f0, al_c)
                    end
                    i += Int32(1)
                end

                nx = cx + rs.radar_north_x * cx
                ny = cy + rs.radar_north_y * cy
                nx = nx < 8.0f0 ? 8.0f0 : (nx > wf - 8.0f0 ? wf - 8.0f0 : nx)
                ny = ny < 9.0f0 ? 9.0f0 : (ny > wf - 9.0f0 ? wf - 9.0f0 : ny)
                _sh_r_ch(Int32(78), nx, ny, Int32(11), Int32(9))
                _sh_r_quad(cx, cy - 6.5f0, cx + 5.0f0, cy + 4.8f0, cx, cy + 2.0f0, cx - 5.0f0, cy + 4.8f0, Int32(12), Int32(10))
                return nothing
            end

            function _snap_pack_brushes!(st::Main.SnapSimState)::Int32
                n = st.brush_count
                rc = Int32(0)
                i = Int32(2)
                while i <= n && rc < Int32(512)
                    @inbounds cy = st.b_cy[i]
                    @inbounds bbot = cy - st.b_hy[i]
                    @inbounds mat = st.b_mat[i]
                    @inbounds hx = st.b_hx[i]
                    @inbounds hz = st.b_hz[i]
                    # Include architectural brushes AND structural MAT_PROP cover (fuselages, turbines, jetbridge)
                    if bbot <= 4.3 && cy <= 7.8 && st.b_hy[i] >= 0.36 && mat != Int32(7) && mat != Int32(11) && (mat != Int32(9) || hx >= 0.45 || hz >= 0.45)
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
                bt_mask = Int32(0)
                ba_mask = Int32(0)
                bi_p = Int32(1)
                while bi_p <= Main.SNAP_NUM_BOTS
                    @inbounds begin
                        if length(st.bot_team) >= bi_p && st.bot_team[bi_p] == st.player_team
                            bt_mask |= (Int32(1) << (bi_p - Int32(1)))
                        end
                        if length(st.bot_alive) >= bi_p && st.bot_alive[bi_p] == Int32(1)
                            ba_mask |= (Int32(1) << (bi_p - Int32(1)))
                        end
                    end
                    bi_p += Int32(1)
                end
                ri_p = Int32(1)
                while ri_p <= Main.MAX_REMOTES
                    @inbounds if st.rem_active[ri_p] == Int32(1)
                        rs_slot = st.rem_slot[ri_p]
                        if rs_slot >= Int32(1) && rs_slot <= Int32(8)
                            rem_alive = (st.rem_flags[ri_p] & Int32(16)) == Int32(0) && st.rem_hp[ri_p] > 0.0
                            if rem_alive
                                ba_mask |= (Int32(1) << (Int32(7) + rs_slot))
                            end
                        end
                    end
                    ri_p += Int32(1)
                end
                _lm_i32!(b, Int32(72), ui.in_match_class_pick)
                _lm_f32!(b, Int32(73), ui.class_notice_timer)
                _lm_i32!(b, Int32(74), ui.match_outcome)
                _lm_i32!(b, Int32(75), ui.cs_kind)
                _lm_i32!(b, Int32(76), ui.cs_caller_id)
                _lm_f32!(b, Int32(77), ui.cs_timer)
                _lm_i32!(b, Int32(78), bt_mask)
                _lm_i32!(b, Int32(79), ba_mask)
                kfa_i = Int32(1)
                while kfa_i <= Main.SNAP_UI_KF_SLOTS
                    @inbounds _lm_f32!(b, Int32(79) + kfa_i, ui.kf_age[kfa_i])
                    kfa_i += Int32(1)
                end
                _lm_i32!(b, Int32(84), st.pending_class)
                _sh_a_vol(Float32(ui.volume) * 0.1f0)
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

            Base.@ccallable "snap_play_sfx" function _snap_play_sfx_export(cue::Int32)::Nothing
                @noinline
                _snap_play_sfx!(cue)
                return nothing
            end

            Base.@ccallable "snap_set_pose" function _snap_set_pose(
                x::Float64, y::Float64, z::Float64, yaw::Float64, pitch::Float64
            )::Int32
                @noinline
                st = _SNAP_STATE
                ui = _SNAP_UI
                if ui.is_private != Int32(1) || ui.bot_count != Int32(0)
                    return Int32(0)
                end
                st.px = x; st.py = y; st.pz = z
                st.yaw = yaw; st.pitch = pitch
                st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
                st.grounded = Int32(1); st.on_ladder = Int32(0); st.mantle_t = 0.0; st.stance = Int32(0)
                return Int32(1)
            end

            Base.@ccallable "snap_brush_count" function _snap_brush_count()::Int32
                @noinline
                st = _SNAP_STATE
                cnt = Int32(0)
                i = Int32(1)
                n = st.brush_count
                while i <= n
                    cnt += Int32(1)
                    i += Int32(1)
                end
                return cnt
            end

            Base.@ccallable "snap_broken_glass_count" function _snap_broken_glass_count()::Int32
                @noinline
                st = _SNAP_STATE
                cnt = Int32(0)
                i = Int32(1)
                n = st.brush_count
                while i <= n
                    @inbounds if st.b_mat[i] == Int32(11)
                        cnt += Int32(1)
                    end
                    i += Int32(1)
                end
                return cnt
            end

            Base.@ccallable "snap_key_event" function _snap_key_event(kid::Int32, down::Int32, locked::Int32)::Int32
                @noinline
                Main.WasmTarget.linear_mem_ensure!(_MEM_TOTAL_BYTES)
                st = _SNAP_STATE
                ui = _SNAP_UI
                Main.ensure_snap_buffers!(st)
                res = Main.snap_ui_key_event!(ui, st, kid, down, locked)
                if (res & Int32(2)) != Int32(0)
                    _snap_play_sfx!(Int32(1))
                elseif (res & Int32(4)) != Int32(0)
                    _snap_play_sfx!(Int32(0))
                end
                @inbounds if st.map_id != _SNAP_LAST_MAP[1]
                    _snap_pack_brushes!(st)
                end
                Main.snap_ui_sort_scoreboard!(ui, st)
                _snap_pack_ui!(ui, st)
                return res & Int32(1)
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
                st.mp_human_count = humans > Int32(0) ? humans : Int32(1)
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

                # 2. Pure-Julia simulation tick (solo pauses cleanly; multi-human keeps ticking with zero local input!)
                if ui.paused == Int32(0) || (st.mode == Int32(1) && st.mp_human_count > Int32(1))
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
                    else
                        Main.snap_tick!(
                            st, dt, 0.0, 0.0, 0.0, 0.0,
                            Int32(0), st.stance, Int32(0), Int32(0), Int32(0), Int32(0),
                            Int32(-1), Int32(0), Int32(0),
                        )
                    end

                    # One-shot VFX spawns (casings, impacts, explosions, harrier hits) are handled once inside snap_build_render_frame!
                else
                    st.ev_shot = Int32(0); st.ev_hit = Int32(0); st.ev_kill = Int32(0); st.ev_reload = Int32(0)
                    st.ev_hurt = Int32(0); st.ev_streak = Int32(0); st.ev_kill_bot = Int32(-1)
                    st.ev_player_died = Int32(0); st.ev_footstep = Int32(0); st.ev_medal = Int32(0)
                    st.ev_bot_shot = Int32(0); st.ev_strike_launch = Int32(0); st.ev_strike_impact = Int32(0)
                    st.ev_frag_boom = Int32(0); st.ev_stun_boom = Int32(0); st.ev_melee = Int32(0)
                    st.ev_harrier_shot = Int32(0); st.ev_wallbang = Int32(0); st.ev_glass_break = Int32(0); st.ev_kf_count = Int32(0)
                    st.ev_hit_remote_idx = Int32(-1); st.ev_dry_fire = Int32(0); st.ev_reload_sfx = Int32(0); st.ev_land_vy = 0.0; st.ev_swap = Int32(0); st.ev_breath = Int32(0)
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
                has_op       = (mflags & Int32(32)) != Int32(0) ? Int32(3) : ((mflags & Int32(16)) != Int32(0) ? Int32(2) : ((mflags & Int32(4)) != Int32(0) ? Int32(1) : Int32(0)))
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
                    bot_gain = Float32(clamp(1.0 - dist / (max(st.arena_hx, st.arena_hz) * 2.0), 0.15, 1.0))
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

                # Extended Round 4 + Wave 9 HDR slots 112..127: Domination, Kill Screen, Killcam Slow-Mo & Accolades
                dom_flag = (st.mode_id == Main.MODE_DOM && st.mode == Int32(1) && st.plr_dom_state > Int32(0)) ? st.plr_dom_flag : Int32(0)
                dom_prog = dom_flag > Int32(0) ? st.plr_dom_prog : 0.0f0
                _lm_i32!(h, Int32(112), st.ev_hit_remote_weap)
                _lm_i32!(h, Int32(113), st.ev_dry_fire)
                _lm_i32!(h, Int32(114), rs.vm_prop_kind)
                _lm_i32!(h, Int32(115), dom_flag)
                _lm_f32!(h, Int32(116), dom_prog)
                _lm_i32!(h, Int32(117), rs.vm_part_mask)
                _lm_i32!(h, Int32(118), st.flag_contested)
                _lm_i32!(h, Int32(119), st.plr_dom_state)
                _lm_i32!(h, Int32(120), st.last_killer_id)
                _lm_i32!(h, Int32(121), st.last_killer_weap)
                _lm_i32!(h, Int32(122), st.last_killer_head)
                _lm_i32!(h, Int32(123), st.last_killer_hp)
                _lm_f32!(h, Int32(124), st.last_killer_dist)
                _lm_f32!(h, Int32(125), Float32(st.death_elapsed))
                _lm_f32!(h, Int32(126), Float32(st.kc_play_t))
                _lm_i32!(h, Int32(127), ui.popup_acc_mask)

                _snap_pack_ui!(ui, st)
                $(hud_sig_sync_stmts...)
                _snap_emit_audio!(ui, st, bot_pan, bot_gain)
                _snap_draw_radar!(ui, st, rs)

                # 6. Zero-copy GPU staging copies directly into Wasm linear memory
                Main.WasmTarget.linear_mem_copy_f32!(_MEM_POST_UNI_OFF, rs.post_uni_buf, Int32(8))
                Main.WasmTarget.linear_mem_copy_f32!(_MEM_UNI_OFF, rs.uni_buf, Int32(64))
                if rs.mesh_draw_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_MESH_UNI_OFF, rs.mesh_uni_buf, rs.mesh_draw_count * Int32(64))
                end
                if rs.vm_draw_active == Int32(1)
                    slot_i = Main.SNAP_VM_SLOT_START
                    while slot_i <= Main.SNAP_VM_MESH_SLOT
                        vm_src = slot_i * Main.SNAP_MESH_SLOT_FLOATS
                        vm_dst = _MEM_MESH_UNI_OFF + slot_i * Int32(256)
                        vi = Int32(0)
                        while vi < Int32(20)
                            @inbounds _lm_f32!(vm_dst, vi, rs.mesh_uni_buf[vm_src + vi + Int32(1)])
                            vi += Int32(1)
                        end
                        slot_i += Int32(1)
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
                _lm_i32!(_MEM_SKIN_META_OFF, Int32(0), rs.skin_op_count)
                if rs.skin_op_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_SKIN_UNI_OFF, rs.skin_uni_buf, rs.skin_op_count * Int32(64))
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_SKIN_BONES_OFF, rs.skin_bone_buf, rs.skin_op_count * Main.SNAP_SKIN_BONES_STRIDE * Int32(16))
                end

                return st.mode
            end
        end,
    ]

    keep = Expr[
        :(_snap_init_map(Int32(1), Int32(0))),
        :(_snap_ui_action(Int32(1), Int32(0))),
        :(_snap_set_meshes(Int32(0))),
        :(_snap_frame_tick(0.016, 1.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), Int32(0))),
        :(_snap_mp_set_remote(Int32(1), Int32(0), 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 100.0f0, Int32(1), Int32(0), Int32(0), Int32(0), Int32(0))),
        :(_snap_mp_apply_dmg(0.0f0, Int32(0), Int32(0), Int32(0))),
        :(_snap_mp_credit_kill(Int32(1), Int32(0), Int32(0), Int32(0))),
        :(_snap_mp_sync_room(Int32(0), Int32(0), 10.0f0, Int32(1), Int32(1), Int32(1), Int32(30), Int32(6))),
        :(_snap_key_event(Int32(1), Int32(0), Int32(0))),
        :(_snap_play_sfx_export(Int32(0))),
        :(_snap_set_pose(0.0, 0.0, 0.0, 0.0, 0.0)),
        :(_snap_broken_glass_count()),
        :(_snap_brush_count()),
    ]

    return (p2, keep)
end

function _snap_runtime_js()::String
    return raw"""
(function() {
  // Irreducible browser hardware FFI shim: WebGPU 4x MSAA HDR, raw WebAudio & Canvas2D snap_host primitives,
  // raw WebSocket transport, rAF loop, and 60Hz continuous CSS floats. All game, audio, radar, HUD & input logic runs in Julia WasmGC.
  window.__tw_ext = window.__tw_ext || {};
  window.__snapGpuErrors = window.__snapGpuErrors || [];
  window.__snapPerfStats = { fps: 0, rafP50: 0, rafP95: 0, rafP99: 0, simMs: 0, gpuMs: null, hasTimestampQuery: false };

  const M = { HDR: 0, UI: 128, POST: 256, UNI: 320, MUNI: 384, MMETA: 16768, INST: 17536, WISP: 35968, VM: 36480, CUBE: 41152, SKINM: 41408, SKINU: 41472, SKINB: 42560 };
  const SHADOW = 2048, LAYERS = 11, TSIZE = 1024, MIPS = 10, VM_BASE = 250, VM_SLOT = 255, MSAA = 4;
  const SK_NAMES = ['op_pelvis', 'op_chest', 'op_head', 'op_uarm_l', 'op_uarm_r', 'op_farm_l', 'op_farm_r', 'op_thigh', 'op_shin', 'op_boot', 'op_weap_m4', 'op_weap_ump45', 'op_weap_sniper', 'op_weap_deagle'];
  const VM_PROP_NAMES = ['vm_knife', 'vm_frag', 'vm_stun'];
  const RPAL = [
    '', 'rgba(242,236,225,0.44)', 'rgba(242,236,225,0.22)', 'rgba(242,236,225,0.40)',
    'rgba(207,159,86,0.62)', '#66ad7b', '#f3c969', '#ff443a',
    '#d57f7f', '#f2ece1', '#141210', 'rgba(207,159,86,0.92)', '#f6d365',
  ];
  const FTYPES = ['bandpass', 'lowpass', 'highpass', 'peaking'];
  const OTYPES = ['sine', 'triangle', 'sawtooth', 'square'];
  const KEY_IDS = {
    Enter: 1, Space: 2, Escape: 3, ArrowUp: 4, ArrowDown: 5, ArrowLeft: 6, ArrowRight: 7,
    Tab: 8, KeyP: 9, KeyH: 10, KeyV: 11, KeyG: 12, KeyE: 13, KeyQ: 14,
  };

  window.__tw_ext.snap = function(el) {
    const q = s => el.querySelector(s), qa = s => Array.from(el.querySelectorAll(s));
    const COPY = JSON.parse((el.getAttribute('data-snap-copy') || q('[data-snap-copy]')?.getAttribute('data-snap-copy')) || '{}');
    const keys = Object.create(null);
    const urlP = new URLSearchParams(location.search);
    const urlRoom = (urlP.get('room') || '').trim().toUpperCase();
    const isPrivUrl = !!urlRoom && !urlRoom.startsWith('PUBLIC');
    let savedName = '';
    try {
      savedName = localStorage.getItem('snap_callsign') || '';
    } catch {}
    let mpSelfName = (urlP.get('name') || savedName || 'OPERATOR').toUpperCase().replace(/[^A-Z0-9_ -]/g, '').slice(0, 16) || 'OPERATOR';
    let mpSelfClan = 'TF141';
    let mpSelfRank = '1';
    let mpSelfTitle = 'OPERATOR';
    let mpVotes = 0, mpVoteNeed = 1;
    const meshes = { weap: [null, null, null, null], weapParts: [0, 1, 2, 3].map(() => [null, null, null, null, null]), vmProps: [null, null, null], sk: SK_NAMES.map(() => null), opTorso: null, opLeg: null, opSkinned: null }, mapCache = [0, 1, 2].map(() => ({ props: null, exterior: null, req: false }));
    const rafSamples = [], dom = {};
    let wasmEx = null, memBuf = null, memI32 = null, memF32 = null, gpu = null, lastTs = 0, vtxUploaded = false;
    let aCtx = null, aGunBus = null, aCleanBus = null, nBuf = null, aVol = 0.8, relNodes = [];
    let pointerLocked = false, mouseFire = false, mouseAds = false, pendingDx = 0, pendingDy = 0, pendingWheel = 0, shotLatch = 0;
    let lastScreen = -1, lastPaused = -1, lastUiKey = '', lastAmmoKey = '', lastKfKey = '';
    let ws = null, mpSlot = 0, mpTeam = 1, mpIsHost = true, mpRoom = 'PUBLIC', mpPlayers = [], mpLastPoseTs = 0;
    let texQueue = [], fpsAccum = 0, fpsFrames = 0, simMsAvg = 0, gpuMsAvg = null;

    const ensureAudio = () => {
      if (!aCtx) aCtx = new (window.AudioContext || window.webkitAudioContext)();
      if (aCtx.state === 'suspended') aCtx.resume();
      if (!aGunBus) {
        const pre = aCtx.createGain();
        pre.gain.value = 0.48;
        const sh = aCtx.createWaveShaper();
        const curve = new Float32Array(256);
        for (let i = 0; i < 256; i++) curve[i] = Math.tanh(((i / 127.5) - 1) * 1.45);
        sh.curve = curve;
        sh.oversample = '2x';
        const comp = aCtx.createDynamicsCompressor();
        comp.threshold.value = -10;
        comp.ratio.value = 5;
        comp.attack.value = 0.002;
        comp.release.value = 0.08;
        const post = aCtx.createGain();
        post.gain.value = 1.42;
        pre.connect(sh).connect(comp).connect(post).connect(aCtx.destination);
        aGunBus = pre;
        const lim = aCtx.createDynamicsCompressor();
        lim.threshold.value = -3;
        lim.ratio.value = 4;
        lim.attack.value = 0.001;
        lim.release.value = 0.05;
        lim.connect(aCtx.destination);
        aCleanBus = lim;
      }
      if (!nBuf) {
        nBuf = aCtx.createBuffer(1, Math.floor(aCtx.sampleRate * 2.0), aCtx.sampleRate);
        nBuf.getChannelData(0).forEach((_, i, a) => (a[i] = Math.random() * 2 - 1));
      }
    };
    const emitNode = (node, src, t, dur, gain, pan, atk = 0.002, isClean = false, isRel = false, startOff = -1) => {
      const g = aCtx.createGain();
      const pk = Math.max(0.001, gain * aVol);
      const aT = Math.min(atk, dur * 0.35);
      if (aT >= 0.0005) {
        g.gain.setValueAtTime(0.0008, t);
        g.gain.linearRampToValueAtTime(pk, t + aT);
      } else g.gain.setValueAtTime(pk, t);
      g.gain.exponentialRampToValueAtTime(0.0008, t + dur);
      node.connect(g);
      const dst = (isClean ? aCleanBus : aGunBus) || aCtx.destination;
      if (pan && aCtx.createStereoPanner) {
        const p = aCtx.createStereoPanner();
        p.pan.value = Math.max(-1, Math.min(1, pan));
        g.connect(p).connect(dst);
      } else g.connect(dst);
      if (startOff >= 0) src.start(t, startOff);
      else src.start(t);
      src.stop(t + dur + 0.01);
      if (isRel) {
        const entry = { src, g, t };
        relNodes.push(entry);
        src.onended = () => { relNodes = relNodes.filter(x => x !== entry); };
      }
    };
    const paintC2D = (c, fc, sc, lw) => {
      if (fc > 0) {
        c.fillStyle = RPAL[fc];
        c.fill();
      }
      if (sc > 0) {
        c.strokeStyle = RPAL[sc];
        c.lineWidth = lw;
        c.stroke();
      }
    };
    const polyC2D = (pts, fc, sc, lw, a) => {
      const c = dom.radarCtx;
      c.save();
      c.globalAlpha = a;
      c.beginPath();
      pts.forEach(([x, y], i) => (i ? c.lineTo(x, y) : c.moveTo(x, y)));
      c.closePath();
      paintC2D(c, fc, sc, lw);
      c.restore();
    };

    // Thin browser-host WasmGC import module ("snap_host"): raw WebAudio & Canvas2D primitives invoked by Julia
    const snap_host = {
      a_vol: v => { aVol = Math.max(0, Math.min(1, v)); },
      a_stop_rel: () => {
        const now = aCtx ? aCtx.currentTime : 0;
        relNodes.forEach(e => {
          try {
            if (e.t > now) {
              e.g.gain.cancelScheduledValues(now);
              e.g.gain.setValueAtTime(0.0001, now);
              e.src.stop(now);
            } else {
              const cur = Math.max(0.0008, e.g.gain.value);
              if (e.g.gain.cancelAndHoldAtTime) {
                e.g.gain.cancelAndHoldAtTime(now);
              } else {
                e.g.gain.cancelScheduledValues(now);
                e.g.gain.setValueAtTime(cur, now);
              }
              e.g.gain.linearRampToValueAtTime(0.0001, now + 0.008);
              e.src.stop(now + 0.01);
            }
          } catch {}
        });
        relNodes = [];
      },
      a_noise: (dur, freq, qv, gain, pan, ft, dly = 0, atk = 0.002) => {
        ensureAudio();
        if (!aCtx || aVol <= 0.001) return;
        const t = aCtx.currentTime + (dly || 0), s = Object.assign(aCtx.createBufferSource(), { buffer: nBuf, loop: true });
        const f = Object.assign(aCtx.createBiquadFilter(), { type: FTYPES[ft & 3] || 'bandpass' });
        f.frequency.setValueAtTime(Math.max(20, freq), t);
        f.Q.value = qv;
        emitNode(s.connect(f), s, t, dur, gain, pan, atk || 0.002, (ft & 8) !== 0, (ft & 16) !== 0, Math.random() * 1.4);
      },
      a_tone: (f0, f1, dur, gain, ot, dly = 0, pan = 0) => {
        ensureAudio();
        if (!aCtx || aVol <= 0.001) return;
        const t = aCtx.currentTime + (dly || 0), o = Object.assign(aCtx.createOscillator(), { type: OTYPES[ot & 3] || 'triangle' });
        o.frequency.setValueAtTime(Math.max(20, f0), t);
        o.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + dur);
        emitNode(o, o, t, dur, gain, pan || 0, 0.0015, (ot & 8) !== 0, (ot & 16) !== 0, -1);
      },
      rumble: (ms, st) => navigator.getGamepads && Array.from(navigator.getGamepads()).find(Boolean)?.vibrationActuator?.playEffect?.('dual-rumble', { duration: ms, strongMagnitude: st, weakMagnitude: st * 0.5 }).catch(() => {}),
      r_begin: () => {
        const c = dom.radarCtx, rc = dom.radar;
        if (!c || !rc) return 0;
        c.fillStyle = 'rgba(24,21,17,0.68)';
        c.fillRect(0, 0, rc.width, rc.height);
        return rc.width | 0;
      },
      r_xf: (cx, cy, rot, tx, ty) => {
        const c = dom.radarCtx;
        c.save();
        c.translate(cx, cy);
        c.rotate(rot);
        c.translate(tx, ty);
      },
      r_pop: () => dom.radarCtx.restore(),
      r_rect: (x, y, w, h, fc, sc, lw) => {
        const c = dom.radarCtx;
        if (fc > 0) {
          c.fillStyle = RPAL[fc];
          c.fillRect(x, y, w, h);
        }
        if (sc > 0) {
          c.strokeStyle = RPAL[sc];
          c.lineWidth = lw;
          c.strokeRect(x, y, w, h);
        }
      },
      r_dot: (x, y, r, fc, sc, lw, a) => {
        const c = dom.radarCtx;
        c.save();
        c.globalAlpha = a;
        c.beginPath();
        c.arc(x, y, r, 0, Math.PI * 2);
        paintC2D(c, fc, sc, lw);
        c.restore();
      },
      r_tri: (x1, y1, x2, y2, x3, y3, fc, a) => polyC2D([[x1, y1], [x2, y2], [x3, y3]], fc, 0, 1, a),
      r_quad: (x1, y1, x2, y2, x3, y3, x4, y4, fc, sc) => polyC2D([[x1, y1], [x2, y2], [x3, y3], [x4, y4]], fc, sc, 1.3, 1),
      r_ch: (code, x, y, fc, sz) => {
        const c = dom.radarCtx;
        c.textAlign = 'center';
        c.textBaseline = 'middle';
        c.fillStyle = RPAL[fc];
        c.font = `700 ${sz}px "JetBrains Mono",monospace`;
        c.fillText(String.fromCharCode(code), x, y);
      },
    };

    const memViews = () => {
      const b = wasmEx.memory.buffer;
      if (b !== memBuf) [memBuf, memI32, memF32] = [b, new Int32Array(b), new Float32Array(b)];
      return [memI32, memF32];
    };
    const setTxt = (n, v) => n && n.textContent !== v && (n.textContent = v);
    const tog = (n, c, on) => n && n.classList.toggle(c, !!on);
    const clearKeys = () => {
      for (const k in keys) keys[k] = false;
      mouseFire = mouseAds = false;
    };
    const safeLock = () => {
      const c = dom.canvas;
      if (!c?.requestPointerLock) return;
      try { const r = c.requestPointerLock(); r?.catch?.(() => {}); } catch {}
    };

    async function loadMesh(url, onLoad) {
      if (!gpu) return;
      try {
        const res = await fetch(url);
        if (!res.ok) return;
        const buf = await res.arrayBuffer(), dv = new DataView(buf);
        if (buf.byteLength < 16 || dv.getUint32(0, true) !== 0x4D504E53) return;
        const ver = dv.getUint32(4, true), stride = ver === 2 ? 48 : 40;
        const vc = dv.getUint32(8, true), ic = dv.getUint32(12, true), vbSz = vc * stride, ibSz = ic * 4;
        if (16 + vbSz + ibSz > buf.byteLength) return;
        const mk = (sz, u, off) => {
          const b = gpu.device.createBuffer({ size: (sz + 3) & ~3, usage: u | GPUBufferUsage.COPY_DST });
          gpu.device.queue.writeBuffer(b, 0, new Uint8Array(buf, off, sz));
          return b;
        };
        onLoad({ vb: mk(vbSz, GPUBufferUsage.VERTEX, 16), ib: mk(ibSz, GPUBufferUsage.INDEX, 16 + vbSz), ic, ver });
        window.__snapMeshesLoaded = (window.__snapMeshesLoaded || 0) + 1;
      } catch {}
    }

    function ensureMapMeshes(mapId) {
      const mc = mapCache[mapId];
      if (!gpu || !mc || mc.req) return;
      mc.req = true;
      const base = (COPY.mapFiles && COPY.mapFiles[mapId]) || 'oilyard';
      loadMesh(`assets/meshes/${base}_props.snapmesh`, g => (mc.props = g));
      loadMesh(`assets/meshes/${base}_exterior.snapmesh`, g => (mc.exterior = g));
    }

    async function initGPU() {
      if (!navigator.gpu || !dom.canvas) return;
      try {
        const adapter = await navigator.gpu.requestAdapter({ powerPreference: 'high-performance' });
        if (!adapter) return;
        const hasTS = adapter.features.has('timestamp-query');
        const device = await adapter.requestDevice(hasTS ? { requiredFeatures: ['timestamp-query'] } : undefined);
        device.addEventListener('uncapturederror', ev => { window.__snapGpuErrors.push(ev.error?.message || String(ev.error)); });
        const ctx = dom.canvas.getContext('webgpu'), swapFmt = navigator.gpu.getPreferredCanvasFormat();
        ctx.configure({ device, format: swapFmt, alphaMode: 'opaque' });
        const [worldSrc, postSrc, mipSrc] = await Promise.all(['world_pbr', 'post_bloom', 'mipmap'].map(n => fetch(`shaders/${n}.wgsl`).then(r => r.text())));
        const [worldMod, postMod, mipMod] = [worldSrc, postSrc, mipSrc].map(code => device.createShaderModule({ code }));
        const VF = GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, V = GPUShaderStage.VERTEX, F = GPUShaderStage.FRAGMENT;
        const bgl = entries => device.createBindGroupLayout({ entries: entries.map((e, i) => ({ binding: i, ...e })) });
        const pl = ls => device.createPipelineLayout({ bindGroupLayouts: ls });
        const mkBG = (layout, res) => device.createBindGroup({ layout, entries: res.map((resource, i) => ({ binding: i, resource })) });
        const [shB, mnB, mshB, sknB, mipB, cmbB] = [
          [{ visibility: VF, buffer: { type: 'uniform' } }],
          [{ visibility: VF, buffer: { type: 'uniform' } }, { visibility: F, texture: { sampleType: 'depth' } }, { visibility: F, sampler: { type: 'comparison' } }, { visibility: F, texture: { viewDimension: '2d-array' } }, { visibility: F, texture: { viewDimension: '2d-array' } }, { visibility: F, sampler: { type: 'filtering' } }, { visibility: F, texture: {} }],
          [{ visibility: VF, buffer: { type: 'uniform', hasDynamicOffset: true } }],
          [{ visibility: VF, buffer: { type: 'uniform', hasDynamicOffset: true } }, { visibility: V, buffer: { type: 'read-only-storage' } }],
          [{ visibility: F, texture: {} }, { visibility: F, sampler: {} }],
          [{ visibility: F, texture: {} }, { visibility: F, sampler: {} }, { visibility: F, texture: {} }, { visibility: F, buffer: { type: 'uniform' } }],
        ].map(bgl);
        const [shL, mnL, mShL, mMnL, sShL, sMnL, bL] = [[shB], [mnB], [shB, mshB], [mnB, mshB], [shB, sknB], [mnB, sknB], [mipB]].map(pl);
        const vbl = (stride, attrs, stepMode) => ({ arrayStride: stride, stepMode, attributes: attrs.map(([l, o, f]) => ({ shaderLocation: l, offset: o, format: f })) });
        const cubeV = vbl(24, [[0, 0, 'float32x3'], [1, 12, 'float32x3']]), instV = vbl(48, [[2, 0, 'float32x4'], [3, 16, 'float32x4'], [4, 32, 'float32x4']], 'instance');
        const meshV = vbl(40, [[0, 0, 'float32x3'], [1, 12, 'float32x3'], [2, 24, 'float32x4']]), wispV = vbl(32, [[0, 0, 'float32x4'], [1, 16, 'float32x4']], 'instance');
        const skinV = vbl(48, [[0, 0, 'float32x3'], [1, 12, 'float32x3'], [2, 24, 'float32x4'], [3, 40, 'uint8x4'], [4, 44, 'unorm8x4']]);
        const mkBl = (sf, df, af) => ({ color: { srcFactor: sf, dstFactor: df, operation: 'add' }, alpha: { srcFactor: af, dstFactor: df, operation: 'add' } });
        const pipes = Object.fromEntries([
          ['shadow', shL, worldMod, 'vs_shadow', null, { vb: [cubeV, instV], cull: 'back', df: 'depth32float', db: 1, dbs: 1.5 }],
          ['meshShadow', mShL, worldMod, 'vs_mesh_shadow', null, { vb: [meshV], cull: 'back', df: 'depth32float', db: 1, dbs: 1.5 }],
          ['skinShadow', sShL, worldMod, 'vs_skinned_shadow', null, { vb: [skinV], cull: 'back', df: 'depth32float', db: 1, dbs: 1.5 }],
          ['sky', shL, worldMod, 'vs_sky', 'fs_sky', { df: 'depth24plus', dw: false, dc: 'always', ms: MSAA }],
          ['world', mnL, worldMod, 'vs_main', 'fs_main', { vb: [cubeV, instV], cull: 'back', df: 'depth24plus', ms: MSAA }],
          ['meshWorld', mMnL, worldMod, 'vs_mesh_world', 'fs_main', { vb: [meshV], cull: 'back', df: 'depth24plus', ms: MSAA }],
          ['meshGlass', mMnL, worldMod, 'vs_mesh_glass', 'fs_glass', { vb: [meshV], cull: 'back', df: 'depth24plus', dw: false, dc: 'less-equal', ms: MSAA, bl: mkBl('src-alpha', 'one-minus-src-alpha', 'one') }],
          ['instGlass', mnL, worldMod, 'vs_inst_glass', 'fs_glass', { vb: [cubeV, instV], cull: 'back', df: 'depth24plus', dw: false, dc: 'less-equal', ms: MSAA, bl: mkBl('src-alpha', 'one-minus-src-alpha', 'one') }],
          ['skinWorld', sMnL, worldMod, 'vs_skinned', 'fs_main', { vb: [skinV], cull: 'back', df: 'depth24plus', ms: MSAA }],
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
        const VB = GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST, UB = GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST, SB = GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST, TU = GPUTextureUsage;
        const bufs = Object.fromEntries([['vtx', 864, VB], ['uni', 256, UB], ['post', 32, UB], ['mUni', 65536, UB], ['inst', 73728, VB], ['wisp', 2048, VB], ['vm', 7680, VB], ['skinUni', 4096, UB], ['skinBones', 24576, SB]].map(([k, size, usage]) => [k, device.createBuffer({ size, usage })]));
        const shadowTex = device.createTexture({ size: [SHADOW, SHADOW], format: 'depth32float', usage: TU.RENDER_ATTACHMENT | TU.TEXTURE_BINDING }), shadowV = shadowTex.createView();
        const mkArr = () => device.createTexture({ size: [TSIZE, TSIZE, LAYERS], mipLevelCount: MIPS, format: 'rgba8unorm', usage: TU.TEXTURE_BINDING | TU.COPY_DST | TU.RENDER_ATTACHMENT });
        const [pbrAlb, pbrNrm] = [mkArr(), mkArr()];
        const ATLAS_SZ = 2048, ATLAS_MIPS = 11;
        const signAtlas = device.createTexture({ size: [ATLAS_SZ, ATLAS_SZ], mipLevelCount: ATLAS_MIPS, format: 'rgba8unorm', usage: TU.TEXTURE_BINDING | TU.COPY_DST | TU.RENDER_ATTACHMENT });
        const [shadowSamp, pbrSamp, linSamp] = [
          { compare: 'less-equal', magFilter: 'linear', minFilter: 'linear' },
          { addressModeU: 'repeat', addressModeV: 'repeat', magFilter: 'linear', minFilter: 'linear', mipmapFilter: 'linear', maxAnisotropy: 16 },
          { addressModeU: 'clamp-to-edge', addressModeV: 'clamp-to-edge', magFilter: 'linear', minFilter: 'linear' },
        ].map(d => device.createSampler(d));
        const fAlb = new Uint32Array(TSIZE * TSIZE).fill(0xFFB2B2B2), fNrm = new Uint32Array(TSIZE * TSIZE).fill(0x0CBE8080);
        const genMips = (tex, ly, mipsCount = MIPS, is2d = false) => {
          const enc = device.createCommandEncoder();
          for (let lv = 1; lv < mipsCount; lv++) {
            const vw = m => is2d
              ? tex.createView({ dimension: '2d', baseMipLevel: m, mipLevelCount: 1 })
              : tex.createView({ dimension: '2d', baseArrayLayer: ly, arrayLayerCount: 1, baseMipLevel: m, mipLevelCount: 1 });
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
          ['alb', 'nrm'].forEach(k => fetch(`assets/textures/layer_${ly}_${k}.png`).then(r => (r.ok ? r.blob() : null)).then(b => b && createImageBitmap(b)).then(bm => bm && texQueue.push({ bm, ly, tex: k === 'alb' ? pbrAlb : pbrNrm })).catch(() => {}));
        }
        fetch('assets/textures/terminal_signage_atlas.png').then(r => (r.ok ? r.blob() : null)).then(b => b && createImageBitmap(b)).then(bm => bm && texQueue.push({ bm, ly: 0, tex: signAtlas, sz: ATLAS_SZ, mips: ATLAS_MIPS, is2d: true })).catch(() => {});
        gpu = {
          device, ctx, pipes, bufs, shadowTex, shadowV, mipB, cmbB, linSamp, mkBG, genMips,
          shadowBg: mkBG(shB, [{ buffer: bufs.uni }]),
          mainBg: mkBG(mnB, [{ buffer: bufs.uni }, shadowV, shadowSamp, pbrAlb.createView({ dimension: '2d-array' }), pbrNrm.createView({ dimension: '2d-array' }), pbrSamp, signAtlas.createView()]),
          meshBg: mkBG(mshB, [{ buffer: bufs.mUni, size: 256 }]),
          skinBg: mkBG(sknB, [{ buffer: bufs.skinUni, size: 256 }, { buffer: bufs.skinBones }]),
          tsQuery: hasTS ? device.createQuerySet({ type: 'timestamp', count: 2 }) : null,
          tsResolve: hasTS ? device.createBuffer({ size: 16, usage: GPUBufferUsage.QUERY_RESOLVE | GPUBufferUsage.COPY_SRC }) : null,
          tsRead: hasTS ? device.createBuffer({ size: 16, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ }) : null,
          tsPending: false, w: 0, h: 0, hdrMsaa: null, hdrMsaaV: null, hdrTex: null, hdrV: null, depthMsaa: null, depthMsaaV: null, bloomTex: [], bloomV: [], bloomDownBg: [], bloomUpBg: [], combineBg: null,
        };
        ensureMapMeshes(0);
        loadMesh('assets/meshes/operator_skinned.snapmesh', g => (meshes.opSkinned = g));
        [['operator_torso', 'opTorso'], ['operator_leg', 'opLeg']].forEach(([f, k]) => loadMesh(`assets/meshes/${f}.snapmesh`, g => (meshes[k] = g)));
        SK_NAMES.forEach((n, i) => loadMesh(`assets/meshes/${n}.snapmesh`, g => (meshes.sk[i] = g)));
        VM_PROP_NAMES.forEach((n, i) => loadMesh(`assets/meshes/${n}.snapmesh`, g => (meshes.vmProps[i] = g)));
        (COPY.weapMeshes || []).forEach((n, i) => {
          loadMesh(`assets/meshes/${n}.snapmesh`, g => (meshes.weap[i] = g));
          ['lhand', 'rhand', 'bolt', 'mag', 'body'].forEach((part, pi) => {
            loadMesh(`assets/meshes/${n}_${part}.snapmesh`, g => (meshes.weapParts[i][pi] = g));
          });
        });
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
      const skinOpC = Math.min(16, Math.max(0, i32[M.SKINM] | 0));
      [[B.post, M.POST, 32], [B.uni, M.UNI, 256], [B.mUni, M.MUNI, mdC * 256], [B.inst, M.INST, instC * 48], [B.wisp, M.WISP, wispC * 32], [B.vm, M.VM, vmIC * 48], [B.skinUni, M.SKINU, skinOpC * 256], [B.skinBones, M.SKINB, skinOpC * 24 * 64]].forEach(([b, off, sz]) => sz > 0 && qW.writeBuffer(b, 0, buf, off * 4, sz));
      if (vmA === 1) qW.writeBuffer(B.mUni, VM_BASE * 256, buf, (M.MUNI + VM_BASE * 64) * 4, 1536);

      const curM = mapCache[i32[M.UI + 17]] || mapCache[0], mByK = [curM.props, curM.exterior, meshes.opTorso, meshes.opLeg, ...meshes.weap, ...meshes.sk];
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
      const drawSkinned = (p, pipe, bg) => {
        const g = meshes.opSkinned;
        if (!g || g.ver !== 2 || skinOpC <= 0) return;
        p.setPipeline(pipe);
        p.setBindGroup(0, bg);
        p.setVertexBuffer(0, g.vb);
        p.setIndexBuffer(g.ib, 'uint32');
        for (let i = 0; i < skinOpC; i++) {
          p.setBindGroup(1, gpu.skinBg, [i * 256]);
          p.drawIndexed(g.ic);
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
      drawSkinned(sp, gpu.pipes.skinShadow, gpu.shadowBg);
      sp.end();
      const pW = vmA ? meshes.weapParts[vmW] : null;
      const hasParts = !!(pW && pW[0] && pW[1] && pW[2] && pW[3] && pW[4]);
      const vmProp = i32[M.HDR + 114], vmMask = i32[M.HDR + 117];
      const aW = vmA ? meshes.weap[vmW] : null, hasVm = !!(hasParts || aW || vmIC > 0);
      const wp = enc.beginRenderPass({ colorAttachments: [{ view: gpu.hdrMsaaV, resolveTarget: hasVm ? undefined : gpu.hdrV, loadOp: 'clear', storeOp: hasVm ? 'store' : 'discard', clearValue: { r: 0.78, g: 0.68, b: 0.53, a: 1 } }], depthStencilAttachment: dep(gpu.depthMsaaV, false) });
      wp.setPipeline(gpu.pipes.sky);
      wp.setBindGroup(0, gpu.shadowBg);
      wp.draw(3);
      if (instC > 0) drawInst(wp, gpu.pipes.world, gpu.mainBg, B.inst, instC);
      drawMeshes(wp, gpu.pipes.meshWorld, gpu.mainBg, false);
      drawSkinned(wp, gpu.pipes.skinWorld, gpu.mainBg);
      drawMeshes(wp, gpu.pipes.meshGlass, gpu.mainBg, false);
      if (instC > 0) drawInst(wp, gpu.pipes.instGlass, gpu.mainBg, B.inst, instC);
      if (wispC > 0) {
        wp.setPipeline(gpu.pipes.wisp);
        wp.setBindGroup(0, gpu.shadowBg);
        wp.setVertexBuffer(0, B.wisp);
        wp.draw(6, wispC);
      }
      wp.end();
      if (hasVm) {
        const vp = enc.beginRenderPass({ colorAttachments: [{ view: gpu.hdrMsaaV, resolveTarget: gpu.hdrV, loadOp: 'load', storeOp: 'discard' }], depthStencilAttachment: dep(gpu.depthMsaaV, false) });
        if (hasParts) {
          vp.setPipeline(gpu.pipes.meshVm);
          vp.setBindGroup(0, gpu.mainBg);
          if (vmProp > 0 && (vmMask & 1) && meshes.vmProps[vmProp - 1]) drawMesh(vp, meshes.vmProps[vmProp - 1], VM_BASE);
          for (let pi = 0; pi < 5; pi++) {
            if ((vmMask & (1 << (pi + 1))) !== 0) drawMesh(vp, pW[pi], VM_BASE + 1 + pi);
          }
        } else if (aW) {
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

    let pendJoin = null, mpJoinSent = false, wsLeaveHandled = false;
    const wsSend = data => {
      if (ws?.readyState !== 1) return false;
      ws.send(JSON.stringify({ type: 'channel_message', channel: 'mp', data }));
      return true;
    };
    const wsJoin = (room, isPriv) => {
      mpJoinSent = true;
      const p = { type: 'join', room: (mpRoom = room), callsign: mpSelfName, isPrivate: !!isPriv };
      pendJoin = wsSend(p) ? null : p;
    };
    const clearRemotes = () => {
      mpPlayers = [];
      mpSlot = 0;
      mpIsHost = false;
      pendJoin = null;
      mpJoinSent = false;
      if (!wasmEx?.snap_mp_set_remote) return;
      for (let s = 1; s <= 8; s++) wasmEx.snap_mp_set_remote(s, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0);
      wasmEx.snap_mp_sync_room?.(-1, -1, -1, 1, -1, -1, -1, -1);
    };
    const applyPrefs = (opts, cac) => {
      try {
        if (Array.isArray(opts) && opts.length === 6) {
          opts.forEach((v, idx) => {
            for (let k = 0; k < 12; k++) {
              const cur = memViews()[0][M.UI + 9 + idx];
              if (cur === v) break;
              wasmEx.snap_ui_action(cur < v ? 9 : 10, idx);
            }
          });
        }
        if (Array.isArray(cac) && cac.length === 5) {
          wasmEx.snap_ui_action(36, cac[0]);
          wasmEx.snap_ui_action(5, cac[1]);
          wasmEx.snap_ui_action(6, cac[2]);
          wasmEx.snap_ui_action(7, cac[3]);
          wasmEx.snap_ui_action(8, cac[4]);
        }
      } catch {}
    };
    const savePrefs = i32 => {
      try {
        const opts = Array.from(i32.subarray(M.UI + 9, M.UI + 15));
        const cac = [i32[M.UI + 67], i32[M.UI + 5], i32[M.UI + 6], i32[M.UI + 7], i32[M.UI + 8]];
        localStorage.setItem('snap_opts', JSON.stringify(opts));
        localStorage.setItem('snap_cac', JSON.stringify(cac));
        window.SnapRecollect?.savePrefs(cac, opts);
      } catch {}
    };
    const loadPrefs = () => {
      try {
        const opts = JSON.parse(localStorage.getItem('snap_opts') || 'null');
        const cac = JSON.parse(localStorage.getItem('snap_cac') || 'null');
        applyPrefs(opts, cac);
      } catch {}
    };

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
              if (tg === mpSlot) wasmEx.snap_mp_apply_dmg(dm, ((fl & 4) ? 1 : 0) | ((fl & 1) ? 2 : 0), sh, wp);
              else if (sh === mpSlot && (fl & 4)) wasmEx.snap_mp_credit_kill(tg, (fl & 1) ? 1 : 0, (fl & 2) ? 1 : 0, wp);
            }
            return;
          }
          let raw;
          try { raw = JSON.parse(ev.data); } catch { return; }
          const msg = raw.type === 'channel_message' && raw.data ? raw.data : raw;
          if (msg.type === 'connected') {
            if (pendJoin) { wsSend(pendJoin); pendJoin = null; }
            else if (urlRoom) wsJoin(urlRoom, isPrivUrl);
          }
          if (!['joined', 'room_info', 'match_start'].includes(msg.type)) return;
          if (msg.slot) mpSlot = msg.slot;
          if (msg.team) mpTeam = msg.team;
          if (typeof msg.isHost === 'boolean') mpIsHost = msg.isHost;
          else if (typeof msg.hostSlot === 'number' && mpSlot > 0) mpIsHost = (msg.hostSlot === mpSlot);
          if (msg.room) mpRoom = msg.room;
          if (typeof msg.voteSkips === 'number') mpVotes = msg.voteSkips;
          if (typeof msg.voteNeeded === 'number') mpVoteNeed = Math.max(1, msg.voteNeeded);
          if (Array.isArray(msg.players)) mpPlayers = msg.players;
          setTxt(dom.roomCode, mpRoom);
          if (wasmEx && typeof msg.mapId === 'number') {
            const cd = msg.type === 'match_start' ? 0 : (typeof msg.countdown === 'number' ? msg.countdown : -1);
            wasmEx.snap_mp_sync_room(msg.mapId, msg.modeId || 0, cd, mpPlayers.length || 1, mpTeam, mpSlot || 1, typeof msg.scoreLimit === 'number' ? msg.scoreLimit : -1, typeof msg.bots === 'number' ? msg.bots : -1);
            ensureMapMeshes(msg.mapId);
            const inLobbyChild = (lastScreen === 2 || lastScreen === 3 || lastScreen === 4);
            if (msg.type === 'match_start' && inLobbyChild) wasmEx.snap_ui_action(1, 5);
            else if (msg.type === 'joined' && msg.state === 'playing' && lastScreen === 2) wasmEx.snap_ui_action(1, 5);
            syncUI(...memViews());
          }
        };
      } catch (e) { console.warn('[SnapWS]', e); }
    }

    const nameOf = id => (id === 0 ? mpSelfName : (id >= 100 ? (mpPlayers.find(x => x.slot === id - 100)?.callsign || `PLAYER-${id - 100}`) : (COPY.roster?.[id]?.name || `BOT-${id}`)));
    const tagOf = id => (id === 0 ? 'TF141' : (id >= 100 ? 'LIVE' : (COPY.roster?.[id]?.tag || 'BOT')));
    const isAlly = (id, modeId, pt, btMask) => {
      if (id === 0) return true;
      if (modeId !== 1 && modeId !== 2) return false;
      if (id >= 100) return mpPlayers.find(x => x.slot === id - 100)?.team === pt;
      return id >= 1 && id <= 6 && ((btMask & (1 << (id - 1))) !== 0);
    };
    const patchSB = (rows, i32) => {
      const modeId = i32[M.UI + 18], pt = i32[M.UI + 64], btMask = i32[M.UI + 78], baMask = i32[M.UI + 79];
      const teamMode = (modeId === 1 || modeId === 2);
      (rows || []).forEach((tr, r) => {
        const id = r < 7 ? i32[M.UI + 35 + r] : (r === 7 ? i32[M.UI + 68] : -1);
        tog(tr, 'is-hidden-row', r >= 8 || id < 0);
        if (r >= 8 || id < 0) return;
        const c = tr.children;
        const sc = r < 7 ? i32[M.UI + 42 + r] : i32[M.UI + 69];
        const kl = r < 7 ? i32[M.UI + 49 + r] : i32[M.UI + 70];
        const dt = r < 7 ? i32[M.UI + 56 + r] : i32[M.UI + 71];
        const kd = (kl / Math.max(1, dt)).toFixed(2);
        const ally = isAlly(id, modeId, pt, btMask);
        const alive = id === 0 ? (i32[M.HDR + 61] & 16) === 0 : (id >= 1 && id <= 6 ? (baMask & (1 << (id - 1))) !== 0 : (id >= 101 && id <= 108 ? (baMask & (1 << (7 + (id - 100)))) !== 0 : true));
        const isBot = (id >= 1 && id <= 6);
        const teamCls = teamMode ? (ally ? ' sb-ally' : ' sb-enemy') : '';
        tr.className = (id === 0 ? 'sb-self is-self' : (r === 0 ? 'is-winner' : '')) + teamCls + (alive ? '' : ' is-dead');
        const label = `${alive ? '● ' : '✕ '}${nameOf(id)}${isBot ? ' [BOT]' : ''}`;
        [label, String(sc), String(kl), String(dt), kd].forEach((v, i) => c[i] && setTxt(c[i], v));
      });
    };

    function syncUI(i32, f32) {
      const [scr, , paused, , , w, p1, p2, p3, , , , , , , , selR, mapId, modeId, isPriv, scoreLim, botLim, , mFocus] = i32.subarray(M.UI, M.UI + 24);
      const cdSec = Math.max(0, Math.ceil(f32[M.UI + 63]));
      ensureMapMeshes(mapId);
      if (scr !== lastScreen || paused !== lastPaused) {
        const prevScr = lastScreen;
        clearKeys();
        [lastScreen, lastPaused] = [scr, paused];
        tog(document.body, 'screen-play', scr === 6 && paused === 0);
        tog(document.body, 'is-paused', paused !== 0);
        if (scr === 7 || (scr === 6 && paused === 1) || scr < 6) {
          if (document.pointerLockElement) document.exitPointerLock();
        }
        if ((prevScr === 2 || prevScr === 7) && scr === 1 && !wsLeaveHandled) {
          wsSend({ type: 'leave' });
          clearRemotes();
        }
        if (prevScr === 6 && scr === 2 && !wsLeaveHandled) {
          if ((isPriv === 1 && mpIsHost) || mpPlayers.length <= 1) wsSend({ type: 'return_lobby' });
          else {
            wsSend({ type: 'leave' });
            clearRemotes();
            wasmEx?.snap_ui_action(1, 1);
            lastScreen = 1;
            wsLeaveHandled = false;
            return syncUI(...memViews());
          }
        }
        if (prevScr === 1 && scr === 2 && !mpPlayers.length && !pendJoin && !mpJoinSent) {
          wsJoin(isPriv ? (isPrivUrl ? urlRoom : 'NEW') : 'PUBLIC', !!isPriv);
        }
        wsLeaveHandled = false;
        if (scr === 6 && paused === 1) {
          [[dom.piKd, (i32[M.HDR + 44] / 100).toFixed(2)], [dom.piScore, String(i32[M.HDR + 10])], [dom.piStreak, String(i32[M.HDR + 11])], [dom.piK, `${i32[M.HDR + 8]}/${i32[M.HDR + 9]}`]].forEach(([n, v]) => setTxt(n, v));
        }
        if (scr === 7) {
          const kdTxt = (i32[M.HDR + 44] / 100).toFixed(2);
          setTxt(dom.victoryStats, `${i32[M.HDR + 8]} KILLS • ${i32[M.HDR + 9]} DEATHS • ${kdTxt} K/D • SCORE ${i32[M.HDR + 10]}`);
          patchSB(dom.victorySbRows, i32);
          wsSend({ type: 'match_end' });
          const mapNames = ['OIL YARD', 'CONCOURSE', 'BONEYARD'];
          const modeNames = ['FREE-FOR-ALL', 'TEAM DEATHMATCH', 'DOMINATION', '1V1 DUEL'];
          window.SnapRecollect?.recordMatch({
            mapName: mapNames[mapId] || 'CONCOURSE',
            modeName: modeNames[modeId] || 'FREE-FOR-ALL',
            kills: i32[M.HDR + 8],
            deaths: i32[M.HDR + 9],
            score: i32[M.HDR + 10],
            won: i32[M.UI + 74] > 0,
            bestStreak: i32[M.HDR + 11],
          });
        }
      }
      const uiKey = `${scr}|${w}|${p1}|${p2}|${p3}|${selR}|${mapId}|${modeId}|${isPriv}|${scoreLim}|${botLim}|${mFocus}|${cdSec}|${mpRoom}|${mpIsHost}|${mpVotes}|${mpVoteNeed}|${mpSelfName}|${mpSelfClan}|${mpSelfRank}|${mpPlayers.map(p => p.callsign).join(',')}`;
      if (uiKey === lastUiKey) return;
      lastUiKey = uiKey;
      const nh = Math.max(1, mpPlayers.length);
      const cdTxt = isPriv ? (botLim === 0 ? 'PRIVATE LOBBY • BOTS OFF' : `PRIVATE LOBBY • ${botLim} ${botLim === 1 ? 'BOT' : 'BOTS'}`) : `MATCH STARTING IN 0:${String(cdSec).padStart(2, '0')}`;
      [[dom.lobbyCd, cdTxt], [dom.roomCode, mpRoom], [dom.rosterSub, `${nh} ${nh === 1 ? 'human' : 'humans'} • ${botLim === 0 ? 'bots off' : `${botLim} bots`}`]].forEach(([n, v]) => setTxt(n, v));
      if (dom.prBotsVal) setTxt(dom.prBotsVal, botLim === 0 ? 'OFF (0)' : String(botLim));
      if (dom.voteTxt && !isPriv) setTxt(dom.voteTxt, i32[M.UI + 22] ? `MAP VOTED (${mpVotes}/${mpVoteNeed})` : (mpVotes > 0 ? `VOTE TO SKIP (${mpVotes}/${mpVoteNeed})` : 'VOTE TO SKIP'));
      const roster = mpPlayers.map(p => ({ tag: p.slot === mpSlot ? mpSelfClan : (p.isHost ? 'HOST' : 'LIVE'), name: p.callsign, rank: p.slot === mpSlot ? mpSelfRank : '70', motto: p.slot === mpSlot ? mpSelfTitle : 'ONLINE PLAYER', self: p.slot === mpSlot, isBot: false }));
      if (!roster.length) roster.push({ tag: mpSelfClan, name: mpSelfName, rank: mpSelfRank, motto: mpSelfTitle, self: true, isBot: false });
      const cap = Math.min(8, roster.length + botLim);
      (COPY.roster || []).slice(1).forEach(r => roster.length < cap && roster.push({ ...r, tag: 'BOT', isBot: true }));
      setTxt(dom.rosterCount, `${roster.length} PLAYERS (8 MAX)`);
      tog(q('[data-screen="LOBBY"]'), 'is-non-host', mpPlayers.length > 1 && !mpIsHost);
      dom.rosterRows.forEach((row, i) => {
        const e = roster[i];
        [['is-hidden-row', !e], ['is-selected', i === selR], ['is-self', e?.self], ['is-bot', e?.isBot]].forEach(([c, on]) => tog(row, c, on));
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
      const kfc = i32[M.HDR + 53], modeId = i32[M.UI + 18], pt = i32[M.UI + 64], btMask = i32[M.UI + 78];
      const kfk = Array.from({ length: kfc }, (_, i) => i32.subarray(M.HDR + 96 + i * 4, M.HDR + 100 + i * 4).join(',')).join('|');
      if (kfk !== lastKfKey) {
        lastKfKey = kfk;
        const clsFor = id => (id === 0 ? 'kf-self' : (isAlly(id, modeId, pt, btMask) ? 'kf-ally' : 'kf-hostile'));
        dom.kfRows.forEach((row, i) => {
          tog(row, 'is-hidden-row', i >= kfc);
          if (i >= kfc) return;
          const kb = M.HDR + 96 + i * 4, kr = i32[kb], vc = i32[kb + 1], wp = COPY.kfWeap[i32[kb + 2]] || 'M4A1', hs = i32[kb + 3] !== 0, sp = row.children;
          tog(row, 'kf-hs', hs);
          const selfDeath = (kr === vc);
          sp[0].className = clsFor(kr);
          sp[2].className = clsFor(vc);
          setTxt(sp[0], nameOf(kr));
          setTxt(sp[1], `[${wp}${hs ? ' HS' : ''}]`);
          setTxt(sp[2], selfDeath ? '' : nameOf(vc));
        });
      }
      dom.kfRows.forEach((row, i) => {
        if (i < kfc) row.style.opacity = Math.max(0, Math.min(1, 6.0 - f32[M.UI + 80 + i])).toFixed(2);
      });
      if (dom.xh) {
        dom.xh.style.opacity = f32[M.HDR + 65].toFixed(3);
        dom.xh.style.setProperty('--xh-gap', `${f32[M.HDR + 64].toFixed(1)}px`);
      }
      const kcOn = i32[M.HDR + 45] === 1, rspT = kcOn ? 0 : f32[M.HDR + 75], rfrac = f32[M.HDR + 73];
      const cf = modeId === 2 ? i32[M.HDR + 115] : 0;
      tog(dom.respawn, 'is-active', rspT > 0.05);
      tog(dom.relBar, 'is-active', rfrac > 0.001);
      [[dom.vig, 'opacity', f32[M.HDR + 66].toFixed(3)], [dom.myBar, 'width', `${f32[M.HDR + 68].toFixed(1)}%`], [dom.enBar, 'width', `${f32[M.HDR + 69].toFixed(1)}%`], [dom.relFill, 'width', `${(rfrac * 100).toFixed(1)}%`], cf > 0 && [dom.domCapFill, 'width', `${(f32[M.HDR + 116] * 100).toFixed(1)}%`]].forEach(it => it && it[0] && (it[0].style[it[1]] = it[2]));
      if (dom.hurtArc) Object.assign(dom.hurtArc.style, { opacity: f32[M.HDR + 86].toFixed(3), transform: `translate(-50%,-50%) rotate(${f32[M.HDR + 85].toFixed(1)}deg)` });
      if (modeId === 2) {
        const contMask = i32[M.HDR + 118];
        dom.domPills.forEach((f, idx) => {
          const ow = i32[M.HDR + 50 + idx];
          [['is-neutral', ow === 0], ['is-friendly', ow === pt], ['is-hostile', ow > 0 && ow !== pt], ['is-contested', (contMask & (1 << idx)) !== 0]].forEach(([k, on]) => tog(f, k, on));
        });
      }
      const mt = Math.max(0, Math.floor(f32[M.HDR + 72]));
      setTxt(dom.timer, `${Math.floor(mt / 60)}:${String(mt % 60).padStart(2, '0')}`);
      if (rspT > 0.05) {
        const kid = i32[M.HDR + 120], kw = COPY.kfWeap[i32[M.HDR + 121]] || 'M4A1', khs = i32[M.HDR + 122] !== 0;
        const khp = Math.max(0, Math.min(100, i32[M.HDR + 123])), kdist = Math.round(f32[M.HDR + 124]);
        const canSkip = f32[M.HDR + 125] >= 0.65;
        const isSelf = kid <= 0;
        setTxt(dom.kcEye, isSelf ? 'MISADVENTURE' : 'KILLED BY');
        setTxt(dom.kcName, isSelf ? `[${kw}] ${mpSelfName}` : `[${tagOf(kid)}] ${nameOf(kid)}`);
        setTxt(dom.kcMeta, isSelf ? `ELIMINATED BY ${kw}` : `${kw} • ${kdist}M${khs ? ' • HEADSHOT' : ''}`);
        setTxt(dom.kcHpTxt, isSelf ? '' : `KILLER HP ${khp}%`);
        if (dom.kcHpFill) dom.kcHpFill.style.width = isSelf ? '0%' : `${khp}%`;
        tog(dom.respawn, 'is-skip-ready', canSkip);
        setTxt(dom.kcPrompt, canSkip ? `PRESS [SPACE] TO RESPAWN • ${rspT.toFixed(1)}s` : `RESPAWN IN ${rspT.toFixed(1)}s`);
      }
      if (kcOn) {
        const kcr = i32[M.HDR + 56], kcv = i32[M.HDR + 57], kcw = COPY.kfWeap[i32[M.HDR + 58]] || 'M4A1';
        setTxt(dom.kcFooter, `${nameOf(kcr)} [${kcw}] ${nameOf(kcv)}`);
        setTxt(dom.kcCardName, `[${tagOf(kcr)}] ${nameOf(kcr)}`);
        setTxt(dom.kcCardWeap, `WEAPON: ${kcw}`);
      }
      if (i32[M.UI + 75] > 0) {
        const ck = i32[M.UI + 75], cid = i32[M.UI + 76];
        const flagN = cid === 1 ? 'ALPHA' : (cid === 2 ? 'BRAVO' : 'CHARLIE');
        const cTitle = ck === 1 ? 'UAV ONLINE' : (ck === 2 ? 'PRECISION AIRSTRIKE' : (ck === 3 ? 'HARRIER STRIKE' : (ck === 4 ? `SECURED ${flagN}` : `LOST ${flagN}`)));
        const cSub = ck <= 3 ? `[${tagOf(cid)}] ${nameOf(cid)}` : 'DOMINATION OBJECTIVE';
        setTxt(dom.csTitle, cTitle);
        setTxt(dom.csSub, cSub);
      }
      const mag = i32[M.HDR + 4], mcap = i32[M.HDR + 5], low = i32[M.HDR + 41], ak = `${mag}|${mcap}|${low}`;
      if (ak !== lastAmmoKey) {
        lastAmmoKey = ak;
        const cap = Math.min(dom.ammoTicks.length, mcap);
        dom.ammoTicks.forEach((tk, i) => (tk.className = i >= cap ? 'ammo-tick is-hidden-row' : `ammo-tick ${i < mag ? (low ? 'is-low' : 'is-on') : 'is-off'}`));
      }
      if (i32[M.UI + 4] === 1) patchSB(dom.sbRows, i32);
    }

    function frame(ts) {
      requestAnimationFrame(frame);
      const rawMs = lastTs ? (ts - lastTs) : 16.6;
      lastTs = ts;
      if (document.hidden || rawMs > 250) return;
      const dt = Math.min(0.05, Math.max(0.001, rawMs / 1000));
      for (let n = 0; gpu && n < 2 && texQueue.length > 0; n++) {
        const it = texQueue.shift();
        const tsz = it.sz || TSIZE;
        gpu.device.queue.copyExternalImageToTexture({ source: it.bm }, { texture: it.tex, origin: it.is2d ? [0, 0, 0] : [0, 0, it.ly] }, [tsz, tsz]);
        it.bm.close();
        gpu.genMips(it.tex, it.ly, it.mips || MIPS, !!it.is2d);
        window.__snapTexturesLoaded = (window.__snapTexturesLoaded || 0) + 1;
      }
      if (!wasmEx?.snap_frame_tick) return;
      const gp = navigator.getGamepads ? Array.from(navigator.getGamepads()).find(Boolean) : null;
      tog(document.body, 'has-gamepad', !!gp);
      let [plx, ply, prx, pry] = gp ? [0, 1, 2, 3].map(i => gp.axes[i] || 0) : [0, 0, 0, 0], pbtns = gp ? (1 << 16) : 0;
      if (gp) for (let b = 0; b < 16; b++) if (gp.buttons[b] && (gp.buttons[b].pressed || gp.buttons[b].value > 0.35)) pbtns |= (1 << b);
      let kmask = (mouseFire ? 256 : 0) | (mouseAds ? 512 : 0);
      (COPY.keyBits || []).forEach(([code, bit]) => { if (keys[code]) kmask |= bit; });
      const [mdx, mdy, wd] = [pendingDx, pendingDy, pendingWheel];
      pendingDx = pendingDy = pendingWheel = 0;
      const c = dom.canvas, aspect = c?.clientHeight > 0 ? c.clientWidth / c.clientHeight : 16 / 9;
      const [m0] = memViews(), curM = mapCache[m0[M.UI + 17]] || mapCache[0];
      const hasSk = meshes.sk.every(Boolean);
      const hasSkin = !!(meshes.opSkinned && meshes.opSkinned.ver === 2);
      wasmEx.snap_set_meshes((curM.props ? 1 : 0) | (curM.exterior ? 2 : 0) | (meshes.opTorso && meshes.opLeg ? 4 : 0) | (meshes.weap[m0[M.HDR + 1]] ? 8 : 0) | (hasSk ? 16 : 0) | (hasSkin ? 32 : 0));
      const t0 = performance.now();
      wasmEx.snap_frame_tick(dt, aspect, mdx, mdy, plx, ply, prx, pry, pbtns, kmask, 0, wd);
      simMsAvg = simMsAvg * 0.9 + (performance.now() - t0) * 0.1;
      const [i32, f32] = memViews();
      if (i32[M.HDR + 16] > 0) shotLatch = 1;
      renderGPU(i32, f32);
      syncUI(i32, f32);
      syncHUD(i32, f32);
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
      window.__snapSetPose = (x, y, z, yaw, pitch = 0) => ex.snap_set_pose ? ex.snap_set_pose(x, y, z, yaw, pitch) : 0;
      window.__snapBrokenGlassCount = () => ex.snap_broken_glass_count ? ex.snap_broken_glass_count() : 0;
      window.__snapBrushCount = () => ex.snap_brush_count ? ex.snap_brush_count() : 0;
      window.__snapGetPose = () => {
        const [, f32] = memViews();
        return { x: f32[77], y: f32[78], z: f32[79], yaw: f32[80], pitch: f32[81] };
      };
      Object.entries(COPY.dom || {}).forEach(([k, s]) => (dom[k] = q(s)));
      Object.entries(COPY.domAll || {}).forEach(([k, s]) => (dom[k] = qa(s)));
      dom.radarCtx = dom.radar?.getContext('2d');
      dom.statBars = ['dmg', 'rng', 'acc', 'mob', 'rof'].map(k => [q(`[data-stat-${k}]`), q(`[data-stat-${k}-bonus]`)]);
      ex.snap_init_map(1, 0);
      loadPrefs();
      initGPU();
      initWS();
      const act = (id, arg = 0) => {
        ex.snap_ui_action(id, arg);
        const views = memViews();
        if (id >= 5 && id <= 10 || id === 36) savePrefs(views[0]);
        syncUI(...views);
      };
      window.SnapRecollect?.init({
        onIdentity: info => {
          mpSelfName = info.callsign || 'OPERATOR';
          mpSelfClan = info.clanTag || 'TF141';
          mpSelfRank = String(info.rank?.level || 1);
          mpSelfTitle = String(info.rank?.title || 'OPERATOR');
          if (info.applySavedPrefs && info.profile) {
            try {
              const opts = JSON.parse(info.profile.options_json || 'null');
              const cac = JSON.parse(info.profile.loadout_json || 'null');
              applyPrefs(opts, cac);
            } catch {}
          }
          wsSend({ type: 'set_callsign', callsign: mpSelfName });
          syncUI(...memViews());
        },
        onEnterMain: () => act(1, 1),
        onShowTitle: () => act(1, 0),
      });
      const exitPL = () => document.pointerLockElement && document.exitPointerLock();
      const SIMPLE = COPY.simpleActs || {}, DS_ACT = COPY.dsActs || [];
      el.addEventListener('click', ev => {
        const t = ev.target.closest('[data-act],[data-cac-weapon],[data-cac-slot],[data-cac-p1],[data-cac-p2],[data-cac-p3],[data-opt-step],[data-opt],[data-pr-step],[data-spawn-class],[data-roster-idx]');
        if (!t) return;
        ex.snap_play_sfx(1);
        const a = t.dataset.act, ds = t.dataset, dMatch = DS_ACT.find(([k]) => ds[k] != null);
        if (a && SIMPLE[a]) {
          if (SIMPLE[a][2] === -1) exitPL();
          let leaveToMain = false;
          if (a === 'victory-main') {
            wsLeaveHandled = true;
            wsSend({ type: 'leave' });
            clearRemotes();
          } else if (a === 'pause-menu') {
            const [ci] = memViews();
            wsLeaveHandled = true;
            if ((ci[M.UI + 19] === 1 && mpIsHost) || mpPlayers.length <= 1) wsSend({ type: 'return_lobby' });
            else {
              wsSend({ type: 'leave' });
              clearRemotes();
              leaveToMain = true;
            }
          }
          if (leaveToMain) act(1, 1);
          else act(SIMPLE[a][0], SIMPLE[a][1]);
          wsLeaveHandled = false;
          if (SIMPLE[a][2] === 1) safeLock();
        } else if (dMatch) act(dMatch[1], Number(ds[dMatch[0]]));
        else if (a === 'play-online' || a === 'private-match') {
          const priv = a === 'private-match';
          wsJoin(priv ? (isPrivUrl ? urlRoom : 'NEW') : 'PUBLIC', priv);
          act(priv ? 24 : 23, 0);
        } else if (a === 'join-room-code') {
          const raw = (dom.joinCodeIn?.value || '').trim().toUpperCase().replace(/[^A-Z0-9-]/g, '').slice(0, 12);
          if (!raw) return;
          const priv = !raw.startsWith('PUBLIC');
          wsJoin(raw, priv);
          act(priv ? 24 : 23, 0);
        } else if (a === 'lobby-start' || a === 'lobby-vote' || a === 'lobby-leave') {
          if (a === 'lobby-start' && mpPlayers.length > 1 && !mpIsHost) return;
          if (a === 'lobby-leave') {
            wsLeaveHandled = true;
            wsSend({ type: 'leave' });
            clearRemotes();
            act(1, 1);
            wsLeaveHandled = false;
          } else {
            wsSend({ type: a === 'lobby-start' ? 'start_match' : 'vote_skip' });
            act(a === 'lobby-vote' ? 27 : 1, a === 'lobby-start' ? 5 : 0);
          }
        } else if (a === 'copy-room-link') {
          navigator.clipboard?.writeText(`${location.origin}${location.pathname}?room=${mpRoom}`).catch(() => {});
          tog(t, 'is-copied', true);
          t.textContent = 'COPIED';
          setTimeout(() => {
            tog(t, 'is-copied', false);
            t.textContent = 'COPY LINK';
          }, 1400);
        } else if (ds.optStep) {
          const idx = COPY.optKeys.indexOf(ds.optTarget || '');
          if (idx >= 0) {
            act(11, idx);
            act(ds.optStep === 'prev' ? 10 : 9, idx);
          }
        } else if (ds.opt) {
          const idx = COPY.optKeys.indexOf(ds.opt);
          if (idx >= 0) act(11, idx);
        } else if (ds.prStep) {
          if (mpPlayers.length > 1 && !mpIsHost) return;
          const pk = COPY.privKeys?.[ds.prKey] || 0;
          if (pk > 0) {
            act(35, ds.prStep === 'next' ? pk : -pk);
            const [ni] = memViews();
            wsSend({ type: 'set_rules', mapId: ni[M.UI + 17], modeId: ni[M.UI + 18], scoreLimit: ni[M.UI + 20], bots: ni[M.UI + 21] });
          }
        } else if (ds.spawnClass) {
          const sc = ds.spawnClass;
          act(12, sc === 'custom' ? -(memViews()[0][M.UI + 67] + 1) : (sc === 'assault' ? 0 : (sc === 'sniper' ? 1 : 2)));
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
      const fwdKey = (ev, down) => {
        if (ev.target && (ev.target.tagName === 'INPUT' || ev.target.tagName === 'TEXTAREA')) return;
        keys[ev.code] = !!down;
        const kid = KEY_IDS[ev.code];
        if (!kid) return;
        if (ex.snap_key_event(kid, down, pointerLocked ? 1 : 0)) ev.preventDefault();
        syncUI(...memViews());
      };
      [
        ['keydown', ev => fwdKey(ev, 1)], ['keyup', ev => fwdKey(ev, 0)], ['blur', clearKeys],
        ['mousemove', ev => { if (pointerLocked) { pendingDx += ev.movementX || 0; pendingDy += ev.movementY || 0; } }],
        ['mousedown', ev => {
          if (lastScreen !== 6 || lastPaused !== 0) return;
          if (!pointerLocked && ev.target === dom.canvas) {
            ensureAudio();
            safeLock();
            return;
          }
          if (ev.button === 0 || (ev.buttons & 1)) mouseFire = true;
          if (ev.button === 2 || (ev.buttons & 2)) mouseAds = true;
        }],
        ['mouseup', ev => {
          if (ev.button === 0) mouseFire = false;
          if (ev.button === 2) mouseAds = false;
        }],
        ['wheel', ev => { if (lastScreen === 6 && lastPaused === 0) pendingWheel += ev.deltaY > 0 ? 1 : -1; }, { passive: true }],
        ['contextmenu', ev => { if (lastScreen === 6) ev.preventDefault(); }],
      ].forEach(([ev, fn, opt]) => window.addEventListener(ev, fn, opt));
      document.addEventListener('pointerlockchange', () => {
        pointerLocked = (document.pointerLockElement === dom.canvas);
        if (!pointerLocked) mouseFire = mouseAds = false;
        act(16, pointerLocked ? 1 : 0);
      });
      document.addEventListener('visibilitychange', () => { if (!document.hidden) lastTs = 0; });
      if (urlRoom) act(isPrivUrl ? 24 : 23, 0);
      requestAnimationFrame(frame);
    }
    return { snap_host, bindExports };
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
            joinpath(@__DIR__, "..", "SnapEngine", "SnapMat4.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapScene.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapRadar.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapUI.jl"),
            joinpath(@__DIR__, "..", "..", "static", "shaders", "world_pbr.wgsl"),
            joinpath(@__DIR__, "..", "..", "static", "shaders", "post_bloom.wgsl"),
            joinpath(@__DIR__, "..", "..", "static", "shaders", "mipmap.wgsl"),
        ],
    ))
end

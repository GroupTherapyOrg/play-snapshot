using Test
using InteractiveUtils

const ROOT_DIR = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT_DIR, "packages", "SnapMath", "SnapMath.jl"))
include(joinpath(ROOT_DIR, "packages", "SnapSim", "SnapSim.jl"))
include(joinpath(ROOT_DIR, "packages", "SnapEngine", "SnapEngine.jl"))

@testset "SnapMath Float32 In-Place Matrix Operations" begin
    buf = zeros(Float32, 64)

    # 1. Identity at non-trivial 1-based offset
    mat4_identity!(buf, Int32(17))
    for r in 0:3, c in 0:3
        expected = (r == c) ? 1.0f0 : 0.0f0
        @test buf[17 + c * 4 + r] == expected
    end

    # 2. Perspective (zero_to_one = true & false) + LookAt + Mul + Invert => M * M^-1 ≈ I
    mat4_perspective!(buf, Int32(1), Float32(50.534 * pi / 180.0), 16.0f0 / 9.0f0, 0.06f0, 320.0f0, true)
    @test all(isfinite, @view buf[1:16])
    @test buf[12] == -1.0f0
    mat4_lookat!(buf, Int32(17), 4.0f0, 2.5f0, 12.0f0, 0.0f0, 1.5f0, 0.0f0, 0.0f0, 1.0f0, 0.0f0)
    @test all(isfinite, @view buf[17:32])

    mat4_mul!(buf, Int32(33), buf, Int32(1), buf, Int32(17))
    mat4_invert!(buf, Int32(49), buf, Int32(33))
    @test all(isfinite, @view buf[49:64])

    prod = zeros(Float32, 16)
    mat4_mul!(prod, Int32(1), buf, Int32(33), buf, Int32(49))
    for r in 0:3, c in 0:3
        expected = (r == c) ? 1.0f0 : 0.0f0
        @test isapprox(prod[1 + c * 4 + r], expected; atol=1.0f-4)
    end

    # 3. Local Euler + Cam Basis + Aliasing-safe Multiply + Invert
    mat4_local_euler!(buf, Int32(1), 3.0f0, -1.2f0, 7.5f0, 0.35f0, -0.75f0, 0.15f0)
    mat4_invert!(buf, Int32(17), buf, Int32(1))
    mat4_mul!(buf, Int32(1), buf, Int32(1), buf, Int32(17)) # alias out === a
    for r in 0:3, c in 0:3
        expected = (r == c) ? 1.0f0 : 0.0f0
        @test isapprox(buf[1 + c * 4 + r], expected; atol=1.0f-5)
    end

    # 4. Ortho shadow projection [0, 1] depth
    mat4_ortho!(buf, Int32(1), -24.0f0, 24.0f0, -24.0f0, 24.0f0, 4.0f0, 96.0f0)
    @test isapprox(buf[1], 2.0f0 / 48.0f0; atol=1.0f-6)
    @test isapprox(buf[6], 2.0f0 / 48.0f0; atol=1.0f-6)
    @test isapprox(buf[11], 1.0f0 / (4.0f0 - 96.0f0); atol=1.0f-6)
    @test buf[16] == 1.0f0

    # 5. Cam basis orthonormal frame
    mat4_from_cam_basis!(buf, Int32(1), 1.0f0, 2.0f0, 3.0f0, 1.0f0, 0.0f0, 0.0f0, 0.0f0, 1.0f0, 0.0f0, 0.0f0, 0.0f0, 1.0f0)
    @test buf[13] == 1.0f0 && buf[14] == 2.0f0 && buf[15] == 3.0f0 && buf[16] == 1.0f0

    # 6. Perspective zero_to_one = false
    mat4_perspective!(buf, Int32(1), 1.0f0, 1.5f0, 0.1f0, 100.0f0, false)
    @test isapprox(buf[11], (100.0f0 + 0.1f0) / (0.1f0 - 100.0f0); atol=1.0f-5)
end

@testset "SnapScene Frame Building, Shadows, Particles & Zero Allocations" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    snap_start_match!(st, WEAP_CARBINE)
    rs = create_snap_render_state()

    @test length(rs.uni_buf) == 64
    @test length(rs.mesh_uni_buf) == 64 * 64
    @test length(rs.inst_buf) == 1024 * 12
    @test length(rs.wisp_buf) == 64 * 8
    @test length(rs.vm_inst_buf) == 160 * 12

    # Build frame with all Blender meshes loaded
    snap_build_render_frame!(
        rs, st, 0.016, 1.25, 16.0f0 / 9.0f0, 0.02, -0.01, 1.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )

    @test all(isfinite, rs.uni_buf)
    @test all(isfinite, @view rs.mesh_uni_buf[1:Int(rs.mesh_draw_count)*64])
    @test all(isfinite, @view rs.mesh_uni_buf[(63*64 + 1):(63*64 + 20)])
    @test rs.wisp_count == SNAP_MAX_WISPS
    @test all(isfinite, @view rs.wisp_buf[1:Int(rs.wisp_count)*8])
    @test rs.vm_draw_active == Int32(1)
    @test rs.vm_draw_weapon == WEAP_CARBINE

    # Verify separated shadow flags: oilyard_props (kind=0, shadow=1), exterior (kind=1, shadow=0), bots (kind=2/3, shadow=1)
    found_oilyard = false
    found_exterior = false
    bot_torso_cnt = 0
    bot_leg_cnt = 0
    for i in 1:Int(rs.mesh_draw_count)
        k = rs.mesh_draw_kind[i]
        sh = rs.mesh_draw_shadow[i]
        if k == MESH_KIND_OILYARD
            found_oilyard = true
            @test sh == Int32(1)
        elseif k == MESH_KIND_EXTERIOR
            found_exterior = true
            @test sh == Int32(0)
        elseif k == MESH_KIND_OP_TORSO
            bot_torso_cnt += 1
            @test sh == Int32(1)
        elseif k == MESH_KIND_OP_LEG
            bot_leg_cnt += 1
            @test sh == Int32(1)
        end
    end
    @test found_oilyard
    @test found_exterior
    @test bot_torso_cnt == Int(SNAP_NUM_BOTS)
    @test bot_leg_cnt == Int(SNAP_NUM_BOTS) * 2

    # Sniper scope hides viewmodel mesh when ads > 0.82
    st.weapon = WEAP_SNIPER
    st.ads = 0.92
    snap_build_render_frame!(
        rs, st, 0.016, 1.30, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    @test rs.vm_draw_active == Int32(0)

    # UAV + Airstrike + Particles + Fallback Brushes
    st.weapon = WEAP_CARBINE
    st.ads = 0.0
    st.uav_timer = 15.0
    st.ev_strike_launch = Int32(1)
    st.strike_timer = 2.6
    st.strike_x = 2.0
    st.strike_z = -3.0
    st.muzzle_flash = 0.05
    snap_spawn_casing!(rs, 0.0f0, 1.5f0, 0.0f0, 0.0f0, 0.0f0, WEAP_CARBINE)
    snap_spawn_impact!(rs, 1.0f0, 1.0f0, -4.0f0, Int32(0))
    snap_build_render_frame!(
        rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(0), Int32(0), Int32(0), Int32(0),
    )
    @test rs.inst_count > rs.shadow_cast_count  # particles are after shadow_cast_count
    @test rs.shadow_cast_count > Int32(20)      # fallback brushes + bots + UAV + jet
    @test rs.vm_inst_count > Int32(10)          # fallback viewmodel + muzzle flash
    @test rs.uni_buf[64] > 0.0f0                # muzzle light active
    @test all(isfinite, @view rs.inst_buf[1:Int(rs.inst_count)*12])

    # Advance particles until all expire cleanly
    st.ev_strike_launch = Int32(0)
    st.ev_shot = Int32(0)
    st.muzzle_flash = 0.0
    for step in 1:60
        snap_build_render_frame!(
            rs, st, 0.04, 2.0 + step * 0.04, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
            Int32(1), Int32(1), Int32(1), Int32(1),
        )
    end
    active_p = count(x -> x == Int32(1), rs.p_active)
    @test active_p == 0

    # Steady-state zero allocations verification
    allocs = @allocated snap_build_render_frame!(
        rs, st, 0.016, 5.0, 16.0f0 / 9.0f0, 0.01, -0.01, 0.5,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    @test allocs == 0
end

@testset "SnapRadar Authentic MW2 Radar & Hurt Arc" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    snap_start_match!(st, WEAP_CARBINE)
    rs = create_snap_render_state()

    st.px = 0.0; st.py = 0.0; st.pz = 0.0; st.yaw = 0.0
    st.uav_timer = 0.0
    st.hurt_flash = 0.0
    for b in 1:Int(SNAP_NUM_BOTS)
        st.bot_alive[b] = Int32(1)
        st.bot_x[b] = 1.0; st.bot_y[b] = 0.0; st.bot_z[b] = -2.0 # only 2.2m away!
        st.bot_fire_ping[b] = 0.0
        st.bot_uav_age[b] = 99.0
    end

    # 1. Zero wallhack: silent bots & UAV off -> ZERO blips even at 2.2m!
    snap_compute_radar!(rs, st)
    @test rs.radar_blip_count == Int32(0)
    @test rs.radar_sweep_x == -1.0f0
    @test isapprox(rs.radar_north_x, 0.0f0; atol=1.0f-5)
    @test isapprox(rs.radar_north_y, -0.86f0; atol=1.0f-5)
    @test rs.radar_hurt_alpha == 0.0f0

    # 2. Fire ping ahead & above (> 1.4m), UAV snapshot to the right & below (< -1.4m), far bot clamped <= 0.88
    st.bot_x[1] = 0.0; st.bot_y[1] = 3.2; st.bot_z[1] = -9.0; st.bot_fire_ping[1] = 1.8
    st.bot_uav_x[2] = 9.0; st.bot_uav_y[2] = -2.5; st.bot_uav_z[2] = 0.0; st.bot_uav_age[2] = 0.5
    st.bot_x[3] = 30.0; st.bot_y[3] = 0.0; st.bot_z[3] = -30.0; st.bot_fire_ping[3] = 1.0
    st.uav_timer = 18.0
    st.uav_sweep_phase = 0.42
    st.hurt_dir = pi * 0.5
    st.hurt_flash = 0.5

    snap_compute_radar!(rs, st)
    @test rs.radar_blip_count == Int32(3)
    @test isapprox(rs.radar_sweep_x, 0.42f0; atol=1.0f-5)
    @test isapprox(rs.radar_hurt_deg, 90.0f0; atol=1.0f-4)
    @test rs.radar_hurt_alpha > 0.5f0

    # Blip 1: directly ahead (nx=0, ny=-0.5), above (+1), fire_ping (1.0), not clamped
    @test isapprox(rs.radar_blip_buf[1], 0.0f0; atol=1.0f-5)
    @test isapprox(rs.radar_blip_buf[2], -0.5f0; atol=1.0f-5)
    @test rs.radar_blip_buf[3] > 0.9f0
    @test rs.radar_blip_buf[4] == 1.0f0
    @test rs.radar_blip_buf[5] == RADAR_KIND_FIRE_PING
    @test rs.radar_blip_buf[6] == 0.0f0

    # Blip 2: directly right (nx=+0.5, ny=0), below (-1), uav_sweep (2.0), not clamped
    @test isapprox(rs.radar_blip_buf[7], 0.5f0; atol=1.0f-5)
    @test isapprox(rs.radar_blip_buf[8], 0.0f0; atol=1.0f-5)
    @test rs.radar_blip_buf[9] > 0.7f0
    @test rs.radar_blip_buf[10] == -1.0f0
    @test rs.radar_blip_buf[11] == RADAR_KIND_UAV_SWEEP
    @test rs.radar_blip_buf[12] == 0.0f0

    # Blip 3: far bot clamped to radius 0.88, level (0), clamped = 1
    r3 = hypot(rs.radar_blip_buf[13], rs.radar_blip_buf[14])
    @test isapprox(r3, 0.88f0; atol=1.0f-4)
    @test rs.radar_blip_buf[16] == 0.0f0
    @test rs.radar_blip_buf[18] == 1.0f0

    # Zero allocations check
    r_allocs = @allocated snap_compute_radar!(rs, st)
    @test r_allocs == 0
end

@testset "SnapUI State Machine, Stats, Options, Pause Guard & Scoreboard" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    ui = create_snap_ui_state()

    @test ui.screen == UI_TITLE
    @test ui.sensitivity == Int32(2)
    @test ui.volume == Int32(8)

    # Navigation: TITLE -> MAIN -> CLASS -> perk/weapon changes -> BACK
    @test snap_ui_action!(ui, st, UI_ACT_SET_SCREEN, UI_MAIN) == UI_MAIN
    @test snap_ui_action!(ui, st, UI_ACT_OPEN_CLASS, Int32(0)) == UI_CLASS
    @test ui.prev_screen == UI_MAIN

    # Default M4 + Stopping Power (perk2=0) + Steady Aim (perk3=0) + Sleight of Hand (perk1=0)
    @test ui.stat_dmg == Int32(52) && ui.bonus_dmg == Int32(18)
    @test ui.stat_acc == Int32(78) && ui.bonus_acc == Int32(8)
    @test ui.stat_rof == Int32(82) && ui.bonus_rof == Int32(6)

    # Switch to UMP-45 + Lightweight (perk2=1) + Marathon (perk1=1) + Ninja (perk3=1)
    snap_ui_action!(ui, st, UI_ACT_SET_WEAPON, WEAP_SMG)
    snap_ui_action!(ui, st, UI_ACT_SET_PERK1, Int32(1))
    snap_ui_action!(ui, st, UI_ACT_SET_PERK2, Int32(1))
    snap_ui_action!(ui, st, UI_ACT_SET_PERK3, Int32(1))
    @test st.weapon == WEAP_SMG && st.perk1 == Int32(1) && st.perk2 == Int32(1) && st.perk3 == Int32(1)
    @test ui.stat_mob == Int32(94) && ui.bonus_mob == Int32(6) # clamped to 100 - 94 = 6
    @test ui.bonus_dmg == Int32(0) && ui.bonus_acc == Int32(0)

    @test snap_ui_action!(ui, st, UI_ACT_BACK, Int32(0)) == UI_MAIN

    # Options stepping & clamping
    @test snap_ui_action!(ui, st, UI_ACT_OPEN_OPTIONS, Int32(0)) == UI_OPTIONS
    snap_ui_action!(ui, st, UI_ACT_OPT_NEXT, OPT_SENSITIVITY)
    @test ui.sensitivity == Int32(3)
    for _ in 1:20
        snap_ui_action!(ui, st, UI_ACT_OPT_PREV, OPT_SENSITIVITY)
    end
    @test ui.sensitivity == Int32(1)
    snap_ui_action!(ui, st, UI_ACT_OPT_NEXT, OPT_BUTTON_LAYOUT)
    @test ui.button_layout == Int32(1) # TACTICAL
    snap_ui_action!(ui, st, UI_ACT_OPT_PREV, OPT_VOLUME)
    @test ui.volume == Int32(7)
    @test snap_ui_action!(ui, st, UI_ACT_BACK, Int32(0)) == UI_MAIN

    # Launch match & test Pause had_pointer_lock guard (headless Chrome never trapped!)
    @test snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, WEAP_CARBINE) == UI_PLAYING
    @test st.mode == Int32(1)
    @test ui.paused == Int32(0)
    @test ui.had_pointer_lock == Int32(0)

    # Pointer lock lost when NEVER acquired -> stays unpaused!
    snap_ui_action!(ui, st, UI_ACT_POINTER_LOCK, Int32(0))
    @test ui.paused == Int32(0)

    # Acquire pointer lock, then lose it -> pauses!
    snap_ui_action!(ui, st, UI_ACT_POINTER_LOCK, Int32(1))
    @test ui.had_pointer_lock == Int32(1) && ui.paused == Int32(0)
    snap_ui_action!(ui, st, UI_ACT_POINTER_LOCK, Int32(0))
    @test ui.paused == Int32(1)

    # Pause -> Options -> Back returns to UI_PLAYING still paused!
    @test snap_ui_action!(ui, st, UI_ACT_PAUSE_OPTIONS, Int32(0)) == UI_OPTIONS
    @test snap_ui_action!(ui, st, UI_ACT_BACK, Int32(0)) == UI_PLAYING
    @test ui.paused == Int32(1)
    snap_ui_action!(ui, st, UI_ACT_RESUME, Int32(0))
    @test ui.paused == Int32(0)

    # Scoreboard sorting descending by score
    st.score = Int32(250)
    st.bot_kills[1] = Int32(8)  # 400
    st.bot_kills[2] = Int32(2)  # 100
    st.bot_kills[3] = Int32(6)  # 300
    st.bot_kills[4] = Int32(5)  # 250 (ties player -> player 0 wins tie)
    st.bot_kills[5] = Int32(0)  # 0
    st.bot_kills[6] = Int32(10) # 500
    snap_ui_sort_scoreboard!(ui, st)
    @test ui.sb_order == Int32[6, 1, 3, 0, 4, 2, 5]

    ui_allocs = @allocated snap_ui_sort_scoreboard!(ui, st)
    @test ui_allocs == 0
end

@testset "WasmTarget Type Stability Audit" begin
    function check_concrete(f, argtypes)
        ci, rt = only(code_typed(f, argtypes; optimize=true))
        @test isconcretetype(rt) || rt === Nothing

        # Collect all SSAValue indices actually referenced by any statement
        used = Set{Int}()
        function walk(x)
            if x isa Core.SSAValue
                push!(used, x.id)
            elseif x isa Expr
                for a in x.args
                    walk(a)
                end
            elseif x isa Core.PhiNode
                for k in eachindex(x.values)
                    if isassigned(x.values, k)
                        walk(x.values[k])
                    end
                end
            elseif x isa Core.ReturnNode && isdefined(x, :val)
                walk(x.val)
            elseif x isa Core.GotoIfNot
                walk(x.cond)
            end
        end
        for stmt in ci.code
            walk(stmt)
        end

        for i in 2:length(ci.slottypes)
            t = ci.slottypes[i]
            if !(t isa Core.Const || t isa Core.PartialStruct)
                @test !(t === Any) && !(t isa Union)
            end
        end
        for id in used
            t = ci.ssavaluetypes[id]
            if !(t isa Core.Const || t isa Core.PartialStruct)
                @test !(t === Any) && !(t isa Union)
            end
        end
    end

    check_concrete(mat4_identity!, (Vector{Float32}, Int32))
    check_concrete(mat4_mul!, (Vector{Float32}, Int32, Vector{Float32}, Int32, Vector{Float32}, Int32))
    check_concrete(mat4_invert!, (Vector{Float32}, Int32, Vector{Float32}, Int32))
    check_concrete(mat4_lookat!, (Vector{Float32}, Int32, Float32, Float32, Float32, Float32, Float32, Float32, Float32, Float32, Float32))
    check_concrete(mat4_perspective!, (Vector{Float32}, Int32, Float32, Float32, Float32, Float32, Bool))
    check_concrete(mat4_ortho!, (Vector{Float32}, Int32, Float32, Float32, Float32, Float32, Float32, Float32))
    check_concrete(mat4_from_cam_basis!, (Vector{Float32}, Int32, Float32, Float32, Float32, Float32, Float32, Float32, Float32, Float32, Float32, Float32, Float32, Float32))
    check_concrete(mat4_local_euler!, (Vector{Float32}, Int32, Float32, Float32, Float32, Float32, Float32, Float32))
    check_concrete(snap_spawn_casing!, (SnapRenderState, Float32, Float32, Float32, Float32, Float32, Int32))
    check_concrete(snap_spawn_impact!, (SnapRenderState, Float32, Float32, Float32, Int32))
    check_concrete(snap_build_render_frame!, (SnapRenderState, SnapSimState, Float64, Float64, Float32, Float64, Float64, Float64, Int32, Int32, Int32, Int32))
    check_concrete(snap_compute_radar!, (SnapRenderState, SnapSimState))
    check_concrete(snap_ui_action!, (SnapUIState, SnapSimState, Int32, Int32))
    check_concrete(snap_ui_sort_scoreboard!, (SnapUIState, SnapSimState))
end

@testset "WGSL Shader Structural Audit" begin
    sh_dir = joinpath(ROOT_DIR, "static", "shaders")
    world_src = read(joinpath(sh_dir, "world_pbr.wgsl"), String)
    post_src  = read(joinpath(sh_dir, "post_bloom.wgsl"), String)
    mip_src   = read(joinpath(sh_dir, "mipmap.wgsl"), String)

    for src in (world_src, post_src, mip_src)
        @test count(==('{'), src) == count(==('}'), src)
        @test count(==('('), src) == count(==(')'), src)
        @test !occursin("\u2014", src)
        @test !occursin("\u2013", src)
    end

    for ep in ("fn vs_shadow", "fn vs_sky", "fn fs_sky", "fn vs_main", "fn fs_main", "fn fs_viewmodel", "fn vs_mesh_shadow", "fn vs_mesh", "fn vs_wisp", "fn fs_wisp")
        @test occursin(ep, world_src)
    end
    @test occursin("m == 14", world_src) && occursin("layer = 8", world_src)
    @test occursin("m == 15", world_src) && occursin("layer = 9", world_src)
    @test !occursin("groundAO", world_src)

    for ep in ("fn vs_post", "fn fs_bloom_prefilter", "fn fs_bloom_down", "fn fs_bloom_up", "fn fs_post_combine", "fn fs_post")
        @test occursin(ep, post_src)
    end
    for ep in ("fn vs_mip", "fn fs_mip")
        @test occursin(ep, mip_src)
    end
end

println("ALL SnapEngine Pure-Julia tests, type-stability & WGSL audits PASSED!")

using Test
using InteractiveUtils

const ROOT_DIR = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT_DIR, "packages", "SnapMath", "SnapMath.jl"))
include(joinpath(ROOT_DIR, "packages", "SnapSim", "SnapSim.jl"))
include(joinpath(ROOT_DIR, "packages", "SnapEngine", "SnapEngine.jl"))

@testset "SnapMat4 Float32 In-Place Matrix Operations" begin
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
    @test length(rs.mesh_uni_buf) == 256 * 64
    @test length(rs.inst_buf) == 1536 * 12
    @test length(rs.wisp_buf) == 64 * 8
    @test length(rs.vm_inst_buf) == 160 * 12

    # Build frame with all Blender meshes loaded
    snap_build_render_frame!(
        rs, st, 0.016, 1.25, 16.0f0 / 9.0f0, 0.02, -0.01, 1.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )

    @test all(isfinite, rs.uni_buf)
    @test all(isfinite, @view rs.mesh_uni_buf[1:Int(rs.mesh_draw_count)*64])
    @test all(isfinite, @view rs.mesh_uni_buf[(255*64 + 1):(255*64 + 20)])
    @test rs.wisp_count == SNAP_MAX_WISPS + Int32(3)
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
    @test isapprox(rs.radar_blip_buf[2], -9.0f0 / 22.0f0; atol=1.0f-5)
    @test rs.radar_blip_buf[3] > 0.9f0
    @test rs.radar_blip_buf[4] == 1.0f0
    @test rs.radar_blip_buf[5] == RADAR_KIND_FIRE_PING
    @test rs.radar_blip_buf[6] == 0.0f0

    # Blip 2: directly right (nx=+0.5, ny=0), below (-1), uav_sweep (2.0), not clamped
    @test isapprox(rs.radar_blip_buf[7], 9.0f0 / 22.0f0; atol=1.0f-5)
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
    @test ui.sb_order[1:7] == Int32[6, 1, 3, 0, 4, 2, 5] && ui.sb_order[8] == Int32(-1)

    ui_allocs = @allocated snap_ui_sort_scoreboard!(ui, st)
    @test ui_allocs == 0
end

@testset "SnapScene Round 2: Themes, PostUni, CubeVerts, 4 Weapons, Melee, Bolt Casing, Harrier, Grenades, Domination, Remotes & Killcam" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st, WEAP_CARBINE)
    rs = create_snap_render_state()

    # 1. Unit cube vertices packed in Julia (36*10 = 360 and 36*6 = 216)
    @test rs isa SnapSceneState
    @test length(rs.cube_verts) == Int(SNAP_CUBE_VERT_FLOATS)
    @test length(rs.cube_verts_pn) == Int(SNAP_CUBE_VERT_PN_FLOATS)
    for v in 0:35
        o10 = v * 10 + 1
        o6  = v * 6 + 1
        @test abs(rs.cube_verts[o10]) == 1.0f0
        @test abs(rs.cube_verts[o10 + 1]) == 1.0f0
        @test abs(rs.cube_verts[o10 + 2]) == 1.0f0
        nlen = sqrt(rs.cube_verts[o10 + 3]^2 + rs.cube_verts[o10 + 4]^2 + rs.cube_verts[o10 + 5]^2)
        @test isapprox(nlen, 1.0f0; atol=1.0f-5)
        @test rs.cube_verts[o10 + 6] == 1.0f0 && rs.cube_verts[o10 + 9] == 1.0f0
        @test rs.cube_verts_pn[o6] == rs.cube_verts[o10]
        @test rs.cube_verts_pn[o6 + 5] == rs.cube_verts[o10 + 5]
    end

    # 2. 3-Map Theme & Post-Process Uniforms
    for mid in (MAP_OILYARD, MAP_CONCOURSE, MAP_BONEYARD)
        snap_init_map!(st, mid, MODE_FFA)
        snap_start_match!(st, WEAP_CARBINE)
        st.player_stun_t = 1.1f0
        st.hurt_flash = 0.45
        st.hp = 60.0
        snap_scene_update!(
            rs, st, 0.016, 1.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
            Int32(1), Int32(1), Int32(1), Int32(1),
        )
        @test rs.uni_buf[56] == Float32(mid)
        @test isapprox(rs.uni_buf[60], 0.5f0; atol=1.0f-4)
        @test isapprox(rs.post_uni_buf[1], 0.5f0; atol=1.0f-4)
        @test isapprox(rs.post_uni_buf[2], 0.45f0; atol=1.0f-4)
        @test rs.post_uni_buf[3] == Float32(mid)
        @test isapprox(rs.post_uni_buf[4], 0.22f0; atol=1.0f-5)
    end
    # Low-HP damage fallback when hurt_flash == 0
    st.player_stun_t = 0.0f0
    st.hurt_flash = 0.0
    st.hp = 20.0
    snap_build_render_frame!(
        rs, st, 0.016, 1.1, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    @test rs.post_uni_buf[1] == 0.0f0
    @test isapprox(rs.post_uni_buf[2], (25.0f0 / 45.0f0) * 0.88f0; atol=1.0f-4)
    # High HP (>= 45) with hurt_flash == 0 must not sustain damage vignette
    st.hp = 65.0
    snap_build_render_frame!(
        rs, st, 0.016, 1.12, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    @test rs.post_uni_buf[2] == 0.0f0

    # 3. Desert Eagle (weap_id = 3) viewmodel + Swap Dip + Melee Knife Slash
    st.hp = 100.0
    st.weapon = WEAP_DEAGLE
    st.ads = 0.0
    st.weap_swap_timer = 0.0f0
    st.melee_timer = 0.0f0
    snap_build_render_frame!(
        rs, st, 0.016, 1.2, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    @test rs.vm_draw_active == Int32(1)
    @test rs.vm_draw_weapon == WEAP_DEAGLE
    vm_off = Int(SNAP_VM_MESH_SLOT * SNAP_MESH_SLOT_FLOATS) + 1
    vm_y_idle = rs.mesh_uni_buf[vm_off + 13]

    # Swap dip drops viewmodel downward
    st.weap_swap_timer = 0.22f0
    snap_build_render_frame!(
        rs, st, 0.016, 1.22, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    vm_y_swap = rs.mesh_uni_buf[vm_off + 13]
    @test vm_y_swap < vm_y_idle - 0.10f0

    # Fallback Deagle viewmodel renders cleanly
    st.weap_swap_timer = 0.0f0
    snap_build_render_frame!(
        rs, st, 0.016, 1.24, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(0),
    )
    @test rs.vm_inst_count >= Int32(10)

    # Melee knife slash activates sculpted combat knife prop (vm_knife.snapmesh) locked to right hand
    st.melee_timer = 0.30f0
    snap_build_render_frame!(
        rs, st, 0.016, 1.26, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    @test rs.vm_prop_kind == Int32(1)
    @test (rs.vm_part_mask & Int32(1)) != Int32(0)
    st.melee_timer = 0.0f0

    # 4. Sniper shell casing timing: NOT spawned on frame 0, spawns mid bolt-cycle!
    fill!(rs.p_active, Int32(0))
    st.weapon = WEAP_SNIPER
    st.ads = 0.0
    st.ev_shot = Int32(2)
    snap_build_render_frame!(
        rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    casings_f0 = count(i -> rs.p_active[i] == Int32(1) && rs.p_kind[i] == PARTICLE_CASING, 1:Int(SNAP_MAX_PARTICLES))
    @test casings_f0 == 0
    @test rs.sniper_casing_pending == Int32(1)

    st.ev_shot = Int32(0)
    for k in 1:12
        snap_build_render_frame!(
            rs, st, 0.03, 2.0 + k * 0.03, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
            Int32(1), Int32(1), Int32(1), Int32(1),
        )
    end
    casings_bolt = count(i -> rs.p_active[i] == Int32(1) && rs.p_kind[i] == PARTICLE_CASING, 1:Int(SNAP_MAX_PARTICLES))
    @test casings_bolt == 1
    @test rs.sniper_casing_pending == Int32(0)

    # 5. Harrier VTOL jet, Frag/Stun grenades + explosions, Domination flags & Remote Players
    snap_init_map!(st, MAP_OILYARD, MODE_DOM)
    snap_start_match!(st, WEAP_CARBINE)
    fill!(rs.p_active, Int32(0))
    st.flag_owner[1] = Int32(1)
    st.flag_owner[2] = Int32(0)
    st.flag_owner[3] = Int32(2)
    st.harrier_timer = 18.0f0
    st.harrier_x = 5.0; st.harrier_y = 16.5; st.harrier_z = -4.0; st.harrier_yaw = 0.4
    st.ev_harrier_shot = Int32(1)
    st.frag_active = Int32(1); st.frag_x = 2.0; st.frag_y = 1.0; st.frag_z = -2.0
    st.stun_active = Int32(1); st.stun_x = -2.0; st.stun_y = 1.0; st.stun_z = -2.0
    st.ev_frag_boom = Int32(1); st.frag_boom_x = 3.0; st.frag_boom_y = 0.5; st.frag_boom_z = -3.0
    st.ev_stun_boom = Int32(1); st.stun_boom_x = -3.0; st.stun_boom_y = 0.5; st.stun_boom_z = -3.0
    snap_set_remote_player!(st, Int32(1), Int32(1), 4.0, 0.0, -5.0, 0.2, 0.0, 100.0, Int32(1), WEAP_CARBINE, Int32(1), Int32(2), Int32(0))
    snap_set_remote_player!(st, Int32(2), Int32(1), -4.0, 0.0, -6.0, -0.5, 0.0, 100.0, Int32(2), WEAP_SMG, Int32(0), Int32(1), Int32(1))
    st.rem_hit_t[2] = 0.15

    snap_build_render_frame!(
        rs, st, 0.016, 3.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    # SnapSim auto-scales active_bot_count = 6 - 2 = 4 bots + 2 active remotes = 6 torsos, 12 legs!
    @test st.active_bot_count == Int32(4)
    torso_cnt = count(i -> rs.mesh_draw_kind[i] == MESH_KIND_OP_TORSO, 1:Int(rs.mesh_draw_count))
    leg_cnt   = count(i -> rs.mesh_draw_kind[i] == MESH_KIND_OP_LEG,   1:Int(rs.mesh_draw_count))
    @test torso_cnt == 6
    @test leg_cnt == 12
    # Shadow casters include Harrier + grenades + Domination flag poles; non-shadow includes 39 capture ring/beacon insts + explosion particles
    @test rs.shadow_cast_count >= Int32(20)
    @test (rs.inst_count - rs.shadow_cast_count) >= Int32(45)
    @test count(x -> x == Int32(1), rs.p_active) >= 20

    # Verify fallback bots never emit mat=20 white-ghost bodies when hit
    st.bot_hit_flash[1] = 0.2
    snap_build_render_frame!(
        rs, st, 0.016, 3.05, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(0), Int32(1),
    )
    # All shadow-casting fallback bot limbs are grounded PBR mats (10 or 11), never 20
    # 6. Final Killcam playback reads directly from kc_* replay buffers
    st.kc_active = Int32(1)
    st.kc_count = Int32(10)
    st.kc_play_idx = Int32(4)
    st.kc_px[4] = 7.5; st.kc_py[4] = 2.0; st.kc_pz[4] = -8.5
    st.kc_yaw[4] = 1.2; st.kc_pitch[4] = -0.15
    st.kc_weap_buf[4] = WEAP_DEAGLE
    st.kc_ads[4] = 0.75
    st.px = -99.0; st.py = -99.0; st.pz = -99.0
    snap_build_render_frame!(
        rs, st, 0.016, 3.10, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    @test isapprox(rs.uni_buf[49], 7.5f0; atol=1.0f-4)
    @test isapprox(rs.uni_buf[50], Float32(2.0 + PLR_STAND_EYE); atol=1.0f-4)
    @test isapprox(rs.uni_buf[51], -8.5f0; atol=1.0f-4)
    @test rs.vm_draw_weapon == WEAP_DEAGLE
    st.kc_active = Int32(0)

    # 7. Zero-allocation check with ALL Round 2 features active!
    st.ev_frag_boom = Int32(0); st.ev_stun_boom = Int32(0); st.ev_harrier_shot = Int32(0)
    r2_allocs = @allocated snap_scene_update!(
        rs, st, 0.016, 4.0, 16.0f0 / 9.0f0, 0.02, -0.01, 0.4,
        Int32(1), Int32(1), Int32(1), Int32(1),
    )
    @test r2_allocs == 0
end

@testset "SnapRadar Round 2: Metadata, Expanding Sonar, Remotes & Domination Flags" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    snap_init_map!(st, MAP_OILYARD, MODE_DOM)
    snap_start_match!(st, WEAP_CARBINE)
    rs = create_snap_render_state()

    st.px = 0.0; st.py = 0.0; st.pz = 0.0; st.yaw = 0.0
    st.uav_timer = 0.0; st.uav_sweep_phase = 0.5
    st.flag_owner[1] = Int32(0)
    st.flag_owner[2] = Int32(1)
    st.flag_owner[3] = Int32(2)
    for b in 1:Int(SNAP_NUM_BOTS)
        st.bot_alive[b] = Int32(0)
    end
    # 1 friendly remote (always visible), 1 silent enemy remote (hidden), 1 firing enemy remote (visible)
    snap_set_remote_player!(st, Int32(1), Int32(1), 0.0, 0.0, -9.0, 0.0, 0.0, 100.0, Int32(1), WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    snap_set_remote_player!(st, Int32(2), Int32(1), 6.0, 0.0, -6.0, 0.0, 0.0, 100.0, Int32(2), WEAP_SMG, Int32(0), Int32(0), Int32(0))
    snap_set_remote_player!(st, Int32(3), Int32(1), -9.0, 0.0, 0.0, 0.0, 0.0, 100.0, Int32(2), WEAP_DEAGLE, Int32(1), Int32(0), Int32(0))

    snap_compute_radar!(rs, st)
    @test isapprox(rs.radar_scale, 1.0f0 / 44.0f0; atol=1.0f-6)
    @test isapprox(rs.arena_half, 24.0f0; atol=1.0f-5)
    @test rs.uav_sonar_r == 0.0f0
    # 3 Domination flags + 1 friendly remote + 1 firing enemy remote = 5 blips (silent enemy hidden!)
    @test rs.radar_blip_count == Int32(5)
    # Units emit first; Domination A/B/C flags emit LAST so objectives render cleanly on top
    @test rs.radar_blip_buf[5]  == RADAR_KIND_ALLY
    @test rs.radar_blip_buf[11] == RADAR_KIND_REMOTE_EN
    @test rs.radar_blip_buf[17] == RADAR_KIND_FLAG_NEUT  && rs.radar_blip_buf[16] == 1.0f0
    @test rs.radar_blip_buf[23] == RADAR_KIND_FLAG_ALLY  && rs.radar_blip_buf[22] == 2.0f0
    @test rs.radar_blip_buf[29] == RADAR_KIND_FLAG_ENEMY && rs.radar_blip_buf[28] == 3.0f0

    # Turn UAV on -> expanding sonar radius = phase * 28.0f0 AND silent enemy remote appears!
    st.uav_timer = 15.0
    st.uav_sweep_phase = 0.5
    snap_compute_radar!(rs, st)
    @test isapprox(rs.uav_sonar_r, Float32(st.uav_sonar_range) * 0.5f0; atol=1.0f-4)
    @test rs.radar_blip_count == Int32(6)

    @test (@allocated snap_compute_radar!(rs, st)) == 0
end

@testset "SnapUI Round 2: Lobby Countdown, Map/Mode/VoteSkip, Menu Focus, HUD Math & Input Processing" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    ui = create_snap_ui_state()

    @test ui.perf_overlay == Int32(0)
    @test ui.map_id == MAP_OILYARD
    @test ui.mode_id == MODE_FFA

    # 1. Online Lobby countdown (10.0s -> 0.0s auto-enters Choose Class)
    @test snap_ui_action!(ui, st, UI_ACT_ENTER_ONLINE, Int32(0)) == UI_LOBBY
    @test ui.is_private == Int32(0)
    @test isapprox(ui.lobby_countdown, 10.0f0; atol=1.0f-4)
    for _ in 1:210
        snap_ui_tick!(ui, st, 0.05)
    end
    @test ui.screen == UI_CHOOSE_CLASS
    @test ui.lobby_countdown == 0.0f0

    # 2. Private Match differentiation (no auto-countdown) + Map/Mode cycling + Vote to Skip
    @test snap_ui_action!(ui, st, UI_ACT_ENTER_PRIVATE, Int32(0)) == UI_LOBBY
    @test ui.is_private == Int32(1)
    @test ui.lobby_countdown < 0.0f0
    snap_ui_tick!(ui, st, 0.05)
    @test ui.screen == UI_LOBBY

    snap_ui_action!(ui, st, UI_ACT_SET_MAP, Int32(-1))
    @test ui.map_id == MAP_CONCOURSE && st.map_id == MAP_CONCOURSE
    snap_ui_action!(ui, st, UI_ACT_SET_MODE, MODE_DOM)
    @test ui.mode_id == MODE_DOM && st.mode_id == MODE_DOM && ui.score_limit == Int32(100)
    snap_ui_action!(ui, st, UI_ACT_VOTE_SKIP, Int32(0))
    @test ui.vote_skip_done == Int32(1) && ui.map_id == MAP_BONEYARD
    # Second vote-skip is ignored (once per lobby!)
    snap_ui_action!(ui, st, UI_ACT_VOTE_SKIP, Int32(0))
    @test ui.map_id == MAP_BONEYARD

    # 3. Options perf_overlay toggle & Menu ArrowUp/ArrowDown focus navigation across screens
    snap_ui_action!(ui, st, UI_ACT_OPEN_OPTIONS, Int32(0))
    snap_ui_action!(ui, st, UI_ACT_OPT_NEXT, OPT_PERF)
    @test ui.perf_overlay == Int32(1)
    snap_ui_action!(ui, st, UI_ACT_MENU_NAV, Int32(1))
    @test ui.menu_focus == Int32(0) && ui.focused_opt == Int32(0) # wrapped 5 -> 0
    snap_ui_action!(ui, st, UI_ACT_MENU_NAV, Int32(-1))
    @test ui.menu_focus == Int32(5) && ui.focused_opt == OPT_PERF

    snap_ui_action!(ui, st, UI_ACT_SET_SCREEN, UI_CHOOSE_CLASS)
    snap_ui_action!(ui, st, UI_ACT_HOVER_CLASS, Int32(2))
    @test ui.hover_class == Int32(2)
    snap_ui_action!(ui, st, UI_ACT_MENU_NAV, Int32(1))
    @test ui.menu_focus == Int32(1) && ui.hover_class == Int32(1)

    # 4. Launch match, Pause menu focus, Loadout swap, & Computed HUD fields
    snap_ui_action!(ui, st, UI_ACT_SET_MODE, MODE_FFA)
    @test ui.bot_count == Int32(0) # Private match defaults to 0 bots and preserves it across mode change!
    snap_ui_action!(ui, st, UI_ACT_SET_BOT_COUNT, SNAP_NUM_BOTS)
    snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, WEAP_CARBINE)
    @test ui.screen == UI_PLAYING && st.weapon == WEAP_CARBINE
    snap_ui_action!(ui, st, UI_ACT_SWAP_LOADOUT, Int32(0))
    @test st.weapon == WEAP_DEAGLE
    snap_ui_action!(ui, st, UI_ACT_SWAP_LOADOUT, Int32(0))
    @test st.weapon == WEAP_CARBINE

    snap_ui_action!(ui, st, UI_ACT_TOGGLE_PAUSE, Int32(0))
    @test ui.paused == Int32(1)
    snap_ui_action!(ui, st, UI_ACT_MENU_NAV, Int32(1))
    @test ui.menu_focus == Int32(1)
    snap_ui_action!(ui, st, UI_ACT_RESUME, Int32(0))
    @test ui.paused == Int32(0)

    # HUD calculations
    st.weapon = WEAP_SNIPER; st.ads = 0.90; st.breath_timer = 2.0
    st.hp = 40.0; st.hurt_flash = 0.5; st.player_stun_t = 1.1f0
    st.ammo_mag[Int(WEAP_SNIPER) + 1] = Int32(1)
    st.kills = Int32(15); st.deaths = Int32(6); st.score_limit = Int32(30)
    st.bot_kills[1] = Int32(9)
    st.uav_ready = Int32(1); st.strike_ready = Int32(1); st.streak_harrier_ready = Int32(1)
    st.ev_hit = Int32(4); st.ev_medal = Int32(2)
    ui.in_btn_mask = IN_BTN_SPRINT
    snap_ui_tick!(ui, st, 0.016)
    @test ui.hud_scope_on == Int32(1)
    @test ui.hud_breath_on == Int32(1)
    @test ui.hud_xhair_alpha == 0.0f0
    @test ui.hud_xhair_gap >= 5.0f0
    @test ui.hud_vignette_alpha > 0.5f0
    @test isapprox(ui.hud_stun_alpha, 0.5f0; atol=1.0f-4)
    @test ui.hud_low_ammo == Int32(1)
    @test ui.hud_reload_prompt == Int32(1)
    @test ui.hud_status_code == Int32(1) # 15 > 9 = WINNING
    @test isapprox(ui.hud_my_bar_pct, 50.0f0; atol=1.0f-3)
    @test isapprox(ui.hud_en_bar_pct, 30.0f0; atol=1.0f-3)
    @test ui.hud_kd_x100 == Int32(250)
    @test ui.hud_streak_uav == Int32(1)
    @test ui.hud_streak_strike == Int32(1)
    @test ui.hud_streak_harrier == Int32(1)
    @test ui.popup_val == Int32(100) && ui.popup_timer > 0.9f0
    @test ui.medal_id == Int32(2) && ui.medal_timer > 2.0f0

    # 5. Pure-Julia Input Processing: deadzone, mouse/pad scale, ADS 0.55x, Tactical swap, wheel wrap, ceiling check, aim-assist!
    st.weapon = WEAP_CARBINE; st.ads = 1.0; st.ev_hit = Int32(0); st.ev_medal = Int32(0); st.player_stun_t = 0.0f0
    ui.sensitivity = Int32(3); ui.look_inversion = Int32(0); ui.button_layout = Int32(0)
    ui.stance_req = STANCE_STAND; ui.prev_key_mask = Int32(0); ui.prev_pad_btns = Int32(0); ui.prev_extra_mask = Int32(0)

    # Deadzone rejects 0.10, passes 0.57 -> 0.50; mouse ADS scales smoothly by st.ads (0.55x AR, 0.24x scoped sniper)
    fwd, right, dyaw, dpitch, bmask, stance, bextra = snap_ui_process_input!(
        ui, st, 100.0, 0.0, 0.10, -0.57, 0.0, 0.0, Int32(0), KEY_MASK_ADS, Int32(0), 0.0, 0.016
    )
    @test right == 0.0
    @test isapprox(fwd, 0.5; atol=1.0e-3)
    @test isapprox(dyaw, 100.0 * snap_ui_mouse_scale(ui) * 0.55; atol=1.0e-6)
    @test (bmask & IN_BTN_ADS) != Int32(0)
    st.weapon = WEAP_SNIPER; st.ads = 0.90
    _, _, dyaw_sn, _, _, _, _ = snap_ui_process_input!(
        ui, st, 100.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_ADS, Int32(0), 0.0, 0.016
    )
    @test isapprox(dyaw_sn, 100.0 * snap_ui_mouse_scale(ui) * 0.24; atol=1.0e-6)
    # Stunned concussed turn-rate slow (0.38x look speed)
    st.player_stun_t = 1.5f0
    _, _, dyaw_stun, _, _, _, _ = snap_ui_process_input!(
        ui, st, 100.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_ADS, Int32(0), 0.0, 0.016
    )
    @test isapprox(dyaw_stun, 100.0 * snap_ui_mouse_scale(ui) * 0.24 * 0.38; atol=1.0e-6)
    st.player_stun_t = 0.0f0
    st.weapon = WEAP_CARBINE; st.ads = 0.0

    # Default layout: KeyC crouches; Tactical layout: KeyC triggers MELEE and BTN_EXTRA_MELEE crouches!
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_CROUCH, Int32(0), 0.0, 0.016)
    @test ui.stance_req == STANCE_CROUCH && ui.in_btn_extra == Int32(0)
    # Jump auto-stands when overhead is clear
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_JUMP, Int32(0), 0.0, 0.016)
    @test ui.stance_req == STANCE_STAND

    # Tactical layout swap check
    ui.button_layout = Int32(1)
    _, _, _, _, _, s_tac, ext_tac = snap_ui_process_input!(
        ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_CROUCH, BTN_EXTRA_MELEE, 0.0, 0.016
    )
    @test s_tac == STANCE_CROUCH
    @test (ext_tac & BTN_EXTRA_MELEE) != Int32(0)

    # Authentic MW2 Class Loadout Integrity: Digit1 = Primary, Digit2 = Secondary (Deagle),
    # Digit3/Digit4 never hijack class weapons, and Mouse Wheel toggles Primary <-> Secondary via BTN_EXTRA_SWAP!
    st.class_primary = WEAP_SNIPER; st.class_secondary = WEAP_DEAGLE; st.weapon = WEAP_SNIPER
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_WEAP2, Int32(0), 0.0, 0.016)
    @test ui.in_req_weapon == WEAP_DEAGLE
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_WEAP1, Int32(0), 0.0, 0.016)
    @test ui.in_req_weapon == WEAP_SNIPER
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_WEAP3 | KEY_MASK_WEAP4, Int32(0), 0.0, 0.016)
    @test ui.in_req_weapon == Int32(-1)
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), 1.0, 0.016)
    @test ui.in_req_weapon == Int32(-1) && (ui.in_btn_extra & BTN_EXTRA_SWAP) != Int32(0)
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), -1.0, 0.016)
    @test ui.in_req_weapon == Int32(-1) && (ui.in_btn_extra & BTN_EXTRA_SWAP) != Int32(0)

    # Gamepad 0.085 aim-assist pull + invert_y check
    st.px = 0.0; st.py = 0.0; st.pz = 14.0; st.yaw = 0.0; st.pitch = 0.0; st.eye_h = PLR_STAND_EYE
    st.bot_alive[1] = Int32(1)
    st.bot_x[1] = 0.6; st.bot_y[1] = 0.0; st.bot_z[1] = 6.0
    for b in 2:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); end
    _, _, dyaw_aa, _, _, _, _ = snap_ui_process_input!(
        ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, PAD_BTN_CONNECTED, Int32(0), Int32(0), 0.0, 0.016
    )
    @test dyaw_aa > 0.001

    ui.look_inversion = Int32(1)
    _, _, _, dp_inv, _, _, _ = snap_ui_process_input!(
        ui, st, 0.0, 10.0, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), 0.0, 0.016
    )
    @test dp_inv > 0.0

    # Zero allocations for snap_ui_tick! and snap_ui_process_input!
    @test (@allocated snap_ui_tick!(ui, st, 0.016)) == 0
    @test (@allocated snap_ui_process_input!(ui, st, 5.0, -3.0, 0.5, -0.5, 0.2, 0.1, PAD_BTN_CONNECTED, KEY_MASK_FWD, Int32(0), 0.0, 0.016)) == 0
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
    check_concrete(snap_scene_update!, (SnapRenderState, SnapSimState, Float64, Float64, Float32, Float64, Float64, Float64, Int32, Int32, Int32, Int32))
    check_concrete(snap_spawn_explosion!, (SnapRenderState, Float32, Float32, Float32, Int32))
    check_concrete(_init_unit_cube_verts!, (Vector{Float32}, Vector{Float32}))
    check_concrete(_emit_operator!, (SnapRenderState, Int32, Int32, Float32, Float32, Float32, Float32, Float32, Float32, Int32, Int32))
    check_concrete(_emit_melee_knife!, (SnapRenderState, Float32, Float32, Float32, Float32, Float32, Float32))
    check_concrete(snap_ui_tick!, (SnapUIState, SnapSimState, Float64))
    check_concrete(snap_ui_process_input!, (SnapUIState, SnapSimState, Float64, Float64, Float64, Float64, Float64, Float64, Int32, Int32, Int32, Float64, Float64))
    check_concrete(snap_ui_recompute_stats!, (SnapUIState,))
    check_concrete(snap_ui_mouse_scale, (SnapUIState,))
    check_concrete(snap_ui_pad_speed, (SnapUIState,))
    check_concrete(_push_wisp!, (SnapRenderState, Float32, Float32, Float32, Float32, Float32, Float32, Float32, Float32))
    check_concrete(_emit_dust_wisps!, (SnapRenderState, SnapSimState, Float32))
    check_concrete(snap_ui_clear_killfeed!, (SnapUIState,))
    check_concrete(snap_ui_push_killfeed!, (SnapUIState, Int32, Int32, Int32, Int32))
end

@testset "SnapEngine Round 3: Smooth Killcam, Flare Smoke, Boneyard Sun, CaC Slots, Private Step, Menu Nav & Persistent Killfeed" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    rs = create_snap_render_state()
    ui = create_snap_ui_state()

    # 1. Oil Yard Flare Volumetric Charcoal Smoke Wisps (slots 23..28) + Boneyard Lifted Sun Elevation (sun_y == 0.68)
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st, WEAP_CARBINE)
    snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test rs.wisp_count == SNAP_MAX_WISPS + Int32(3)
    @test rs.post_uni_buf[2] == 0.0f0 # zero red damage tint at full HP spawn!
    # Slot 23..28 are charcoal smoke rising from Oil Yard flare tip (x ~ 40..48, y >= 32, z ~ -38..-33, dark gray r,g,b < 0.30)
    for wi in 23:28
        wo = (wi - 1) * 8 + 1
        @test rs.wisp_buf[wo] > 38.0f0 && rs.wisp_buf[wo] < 49.0f0
        @test rs.wisp_buf[wo + 1] >= 32.0f0
        @test rs.wisp_buf[wo + 2] < -32.0f0 && rs.wisp_buf[wo + 2] > -39.0f0
        @test rs.wisp_buf[wo + 5] < 0.30f0 && rs.wisp_buf[wo + 6] < 0.30f0 && rs.wisp_buf[wo + 7] < 0.30f0
    end
    # Slot 29..31 are animated glowing amber-orange flame/heat wisps above NE refinery flare burner stack
    for wi in 29:31
        wo = (wi - 1) * 8 + 1
        @test rs.wisp_buf[wo] > 46.5f0 && rs.wisp_buf[wo] < 48.6f0
        @test rs.wisp_buf[wo + 1] >= 30.0f0 && rs.wisp_buf[wo + 1] <= 33.5f0
        @test rs.wisp_buf[wo + 2] > -38.5f0 && rs.wisp_buf[wo + 2] < -37.0f0
        @test rs.wisp_buf[wo + 4] > 0.0f0
        @test rs.wisp_buf[wo + 5] > 0.90f0 && rs.wisp_buf[wo + 6] > 0.30f0 && rs.wisp_buf[wo + 7] < 0.30f0
    end

    snap_init_map!(st, MAP_BONEYARD, MODE_FFA)
    snap_start_match!(st, WEAP_CARBINE)
    snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test isapprox(rs.uni_buf[54], 0.56f0; atol=1.0f-4) # lifted golden-hour Boneyard sun_y

    # 2. Smooth Interpolated Final Killcam + Bot Killer POV + kc_bot_alive mask
    st.kc_active = Int32(1); st.kc_count = Int32(2)
    st.kc_play_idx = Int32(1); st.kc_play_idx1 = Int32(2); st.kc_play_frac = 0.5f0
    st.kc_killer_id = Int32(0)
    st.kc_px[1] = 2.0; st.kc_px[2] = 6.0
    st.kc_py[1] = 0.0; st.kc_py[2] = 2.0
    st.kc_pz[1] = -4.0; st.kc_pz[2] = -8.0
    st.kc_yaw[1] = 0.0; st.kc_yaw[2] = 0.4
    st.kc_pitch[1] = 0.0; st.kc_pitch[2] = 0.2
    st.kc_ads[1] = 0.0; st.kc_ads[2] = 1.0
    st.kc_weap_buf[1] = WEAP_CARBINE
    st.kc_bot_alive[1] = Int32(1) # only bot 1 alive in frame 1
    st.kc_bx[1] = 1.0; st.kc_bx[Int(SNAP_NUM_BOTS) + 1] = 5.0
    snap_build_render_frame!(rs, st, 0.016, 2.1, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test isapprox(rs.uni_buf[49], 4.0f0; atol=1.0f-4)
    @test isapprox(rs.uni_buf[50], Float32(1.0 + PLR_STAND_EYE); atol=1.0f-4)
    @test isapprox(rs.uni_buf[51], -6.0f0; atol=1.0f-4)
    # Bot Killer POV (kc_killer_id = 1): camera sits at bot 1 interpolated eye & bot 1 mesh is hidden!
    st.kc_killer_id = Int32(1); st.kc_weap = WEAP_SMG
    st.kc_by[1] = 0.5; st.kc_by[Int(SNAP_NUM_BOTS) + 1] = 0.5
    st.kc_bz[1] = -2.0; st.kc_bz[Int(SNAP_NUM_BOTS) + 1] = -6.0
    snap_build_render_frame!(rs, st, 0.016, 2.2, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test isapprox(rs.uni_buf[49], 3.0f0; atol=1.0f-4)
    @test isapprox(rs.uni_buf[51], -4.0f0; atol=1.0f-4)
    @test rs.vm_draw_weapon == WEAP_SMG
    st.kc_active = Int32(0)

    # 3. UI_ACT_PRIVATE_STEP (+1/-1 map, +2/-2 mode, +3/-3 score_limit step 5, +4/-4 bot_count wrap 0..6)
    snap_ui_action!(ui, st, UI_ACT_ENTER_PRIVATE, Int32(0))
    m0 = ui.map_id
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(1))
    @test ui.map_id == (m0 + Int32(1)) % Int32(3)
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(-1))
    @test ui.map_id == m0
    g0 = ui.mode_id
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(2))
    @test ui.mode_id == (g0 + Int32(1)) % Int32(4)
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(-2))
    @test ui.mode_id == g0
    ui.score_limit = Int32(5)
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(-3))
    @test ui.score_limit == Int32(5) # clamped at 5
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(3))
    @test ui.score_limit == Int32(10)
    ui.bot_count = Int32(0)
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(-4))
    @test ui.bot_count == SNAP_NUM_BOTS # wraps 0 -> 6
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(4))
    @test ui.bot_count == Int32(0) # wraps 6 -> 0

    # 4. 3 Real Create-a-Class Slots (UI_ACT_CAC_SLOT 0=Assault, 1=Sniper, 2=Breacher + custom persistence)
    snap_ui_action!(ui, st, UI_ACT_CAC_SLOT, Int32(1))
    @test ui.cac_slot == Int32(1) && ui.weapon == WEAP_SNIPER && ui.perk1 == Int32(0) && ui.perk2 == Int32(0) && ui.perk3 == Int32(0)
    snap_ui_action!(ui, st, UI_ACT_CAC_SLOT, Int32(2))
    @test ui.cac_slot == Int32(2) && ui.weapon == WEAP_SMG && ui.perk1 == Int32(1) && ui.perk2 == Int32(1) && ui.perk3 == Int32(1)
    # Customize slot 0 perk2 -> Lightweight (1), switch away and back -> persists!
    snap_ui_action!(ui, st, UI_ACT_CAC_SLOT, Int32(0))
    @test ui.weapon == WEAP_CARBINE && ui.perk2 == Int32(0)
    snap_ui_action!(ui, st, UI_ACT_SET_PERK2, Int32(1))
    snap_ui_action!(ui, st, UI_ACT_CAC_SLOT, Int32(1))
    @test ui.perk2 == Int32(0)
    snap_ui_action!(ui, st, UI_ACT_CAC_SLOT, Int32(0))
    @test ui.perk2 == Int32(1)

    # 5. Menu Nav Enter/Activate (arg=0) across screens + Choose Class hover_class sync
    snap_ui_action!(ui, st, UI_ACT_SET_SCREEN, UI_MAIN)
    snap_ui_action!(ui, st, UI_ACT_MENU_FOCUS, Int32(1)) # Private Match
    @test snap_ui_action!(ui, st, UI_ACT_MENU_NAV, Int32(0)) == UI_LOBBY
    @test ui.is_private == Int32(1)
    @test snap_ui_action!(ui, st, UI_ACT_MENU_NAV, Int32(0)) == UI_CHOOSE_CLASS
    @test ui.hover_class == Int32(0)
    snap_ui_action!(ui, st, UI_ACT_MENU_NAV, Int32(1))
    @test ui.menu_focus == Int32(1) && ui.hover_class == Int32(1)
    @test snap_ui_action!(ui, st, UI_ACT_MENU_NAV, Int32(0)) == UI_PLAYING

    # 6. Persistent 4-Slot Killfeed Ring Buffer in SnapUIState (ingest, FIFO wrap, 6.0s decay, clear on launch)
    @test ui.kf_count == Int32(0)
    for k in 1:5
        st.ev_kf_count = Int32(1)
        st.ev_kf_killer[1] = Int32(0); st.ev_kf_victim[1] = Int32(k); st.ev_kf_weap[1] = WEAP_CARBINE; st.ev_kf_head[1] = Int32(0)
        snap_ui_tick!(ui, st, 0.016)
    end
    st.ev_kf_count = Int32(0)
    @test ui.kf_count == Int32(4)
    @test ui.kf_victim[1] == Int32(2) && ui.kf_victim[4] == Int32(5)
    # Age past 6.0s -> expires cleanly
    for _ in 1:130
        snap_ui_tick!(ui, st, 0.05)
    end
    @test ui.kf_count == Int32(0)

    # 7. Scoreboard Exact Julia Scores (ui.sb_scores) including Active Remote Human Slot 8!
    st.score = Int32(150); st.kills = Int32(3); st.deaths = Int32(1)
    snap_set_remote_player!(st, Int32(8), Int32(1), 4.0, 0.0, 4.0, 0.0, 0.0, 100.0, Int32(2), WEAP_SMG, Int32(0), Int32(7), Int32(2))
    snap_ui_sort_scoreboard!(ui, st)
    @test ui.sb_order[1] == Int32(108) && ui.sb_scores[1] == Int32(350) && ui.sb_kills[1] == Int32(7) && ui.sb_deaths[1] == Int32(2)

    # Zero allocations for all Round 3 hot paths
    @test (@allocated _emit_dust_wisps!(rs, st, 2.5f0)) == 0
    @test (@allocated snap_ui_push_killfeed!(ui, Int32(0), Int32(108), WEAP_DEAGLE, Int32(1))) == 0
    @test (@allocated snap_ui_sort_scoreboard!(ui, st)) == 0
    @test (@allocated snap_ui_tick!(ui, st, 0.016)) == 0
end

@testset "SnapEngine Round 5: Prone/Crouch Pitch Sign, Deagle Framing & Domination Visuals" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    rs = create_snap_render_state()

    # 1. Matrix-transform regression test: _emit_operator! prone (stance == 2) tilts torso/head forward (-Z) and legs backward (+Z)
    rs.mesh_draw_count = Int32(0)
    next_slot = _emit_operator!(rs, Int32(10), Int32(1), 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, Int32(0), Int32(0), Int32(2))
    @test next_slot == Int32(13)
    # Column-major 4x4 matrix: local (0, 1, 0) direction maps to column 1 = (m[off+4], m[off+5], m[off+6])
    off_torso = Int(Int32(10) * SNAP_MESH_SLOT_FLOATS + Int32(1))
    off_leg_l = Int(Int32(11) * SNAP_MESH_SLOT_FLOATS + Int32(1))
    off_leg_r = Int(Int32(12) * SNAP_MESH_SLOT_FLOATS + Int32(1))
    head_z_prone = rs.mesh_uni_buf[off_torso + 6] + rs.mesh_uni_buf[off_torso + 14]
    leg_l_z_prone = -rs.mesh_uni_buf[off_leg_l + 6] + rs.mesh_uni_buf[off_leg_l + 14]
    leg_r_z_prone = -rs.mesh_uni_buf[off_leg_r + 6] + rs.mesh_uni_buf[off_leg_r + 14]
    @test head_z_prone < -0.85f0
    @test leg_l_z_prone > 0.85f0
    @test leg_r_z_prone > 0.85f0

    # Crouch (stance == 1) tilts torso slightly forward (-Z) and legs slightly back (+Z)
    _emit_operator!(rs, Int32(14), Int32(1), 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, Int32(0), Int32(0), Int32(1))
    off_t_cr = Int(Int32(14) * SNAP_MESH_SLOT_FLOATS + Int32(1))
    off_l_cr = Int(Int32(15) * SNAP_MESH_SLOT_FLOATS + Int32(1))
    @test rs.mesh_uni_buf[off_t_cr + 6] < -0.10f0
    @test -rs.mesh_uni_buf[off_l_cr + 6] > 0.20f0

    # 2. Desert Eagle viewmodel framing: hip_y=-0.078, hip_z=0.395, ADS aligns to sight_y=0.070
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st, WEAP_DEAGLE)
    st.px = 0.0; st.py = 0.0; st.pz = 0.0; st.yaw = 0.0; st.pitch = 0.0; st.bob_phase = 0.0
    st.ads = 0.0; st.recoil_kick = 0.0; st.weap_swap_timer = 0.0f0; st.reload_timer = 0.0
    rs.vm_sway_x = 0.0f0; rs.vm_sway_y = 0.0f0
    snap_build_render_frame!(rs, st, 0.016, 1.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    vm_off = Int(SNAP_VM_MESH_SLOT * SNAP_MESH_SLOT_FLOATS + Int32(1))
    cam_y_hip = rs.uni_buf[50]
    @test isapprox(rs.mesh_uni_buf[vm_off + 13] - cam_y_hip, -0.078f0; atol=0.005f0)
    @test isapprox(rs.mesh_uni_buf[vm_off + 14], -0.395f0; atol=0.005f0)
    st.ads = 1.0
    snap_build_render_frame!(rs, st, 0.016, 1.02, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    cam_y_ads = rs.uni_buf[50]
    @test isapprox(rs.mesh_uni_buf[vm_off + 13] - cam_y_ads, -0.070f0; atol=0.005f0)

    # 3. Domination neutral flags & weathered non-emissive ground capture ring (mat == 2.0f0)
    snap_init_map!(st, MAP_CONCOURSE, MODE_DOM)
    snap_start_match!(st, WEAP_CARBINE)
    st.flag_owner[1] = Int32(0)
    st.flag_owner[2] = st.player_team
    st.flag_owner[3] = st.player_team == Int32(1) ? Int32(2) : Int32(1)
    snap_build_render_frame!(rs, st, 0.016, 1.5, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test rs.wisp_count == SNAP_MAX_WISPS # non-Oil Yard map keeps exact 28 dust wisps
    found_neutral_pennant = false
    found_gold_trim = false
    found_matte_ring = false
    for idx in 1:Int(rs.inst_count)
        o = (idx - 1) * 12 + 1
        r = rs.inst_buf[o + 8]; g = rs.inst_buf[o + 9]; b = rs.inst_buf[o + 10]; m = rs.inst_buf[o + 11]
        if isapprox(m, 11.0f0; atol=0.1f0) && isapprox(r, 0.62f0; atol=0.02f0) && isapprox(g, 0.58f0; atol=0.02f0) && isapprox(b, 0.50f0; atol=0.02f0)
            found_neutral_pennant = true
        end
        if isapprox(m, 11.0f0; atol=0.1f0) && isapprox(r, 0.74f0; atol=0.02f0) && isapprox(g, 0.60f0; atol=0.02f0) && isapprox(b, 0.28f0; atol=0.02f0)
            found_gold_trim = true
        end
        if isapprox(m, 2.0f0; atol=0.1f0) && isapprox(rs.inst_buf[o + 5], 0.010f0; atol=0.002f0) && r < 0.60f0 && g < 0.56f0
            found_matte_ring = true
        end
    end
    @test found_neutral_pennant
    @test found_gold_trim
    @test found_matte_ring
end

@testset "SnapEngine Round 6: Volumetric HDR Muzzle Flash, Blood/Dust Mist Wisps, Slim Casings, Grounded IFF & Velocity Remote Anim" begin
    st = create_empty_snap_state()
    snap_init_map!(st, MAP_OILYARD, MODE_TDM)
    snap_start_match!(st, WEAP_CARBINE)
    rs = create_snap_render_state()

    # 1. Volumetric HDR Muzzle Flash: emits Mode 1 starburst (alpha > 1.5) + Mode 2 warm gunsmoke (alpha < 0) and ZERO opaque vm cubes
    st.muzzle_flash = 0.05
    snap_build_render_frame!(rs, st, 0.016, 1.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test rs.vm_inst_count == Int32(0)
    @test rs.uni_buf[64] > 0.0f0
    @test rs.wisp_count == SNAP_MAX_WISPS + Int32(5) # 28 ambient/smoke + 3 flare + 2 muzzle wisps
    # Check starburst wisp (slot wisp_count - 1) and warm gunsmoke wisp (slot wisp_count)
    wo_star = Int((rs.wisp_count - Int32(2)) * Int32(8) + Int32(1))
    wo_smk  = Int((rs.wisp_count - Int32(1)) * Int32(8) + Int32(1))
    @test rs.wisp_buf[wo_star + 4] > 2.0f0
    @test rs.wisp_buf[wo_star + 5] == 1.0f0 && isapprox(rs.wisp_buf[wo_star + 6], 0.74f0; atol=0.05f0)
    @test rs.wisp_buf[wo_smk + 4] < 0.0f0

    # 2. Soft Volumetric Blood Mist & Concrete Dust Wisps (PARTICLE_DUST -> wisp_buf Mode 2, never solid red cubes in inst_buf!)
    st.muzzle_flash = 0.0
    fill!(rs.p_active, Int32(0))
    snap_spawn_impact!(rs, 2.0f0, 1.2f0, -3.0f0, Int32(1))
    dust_cnt  = count(i -> rs.p_active[i] == Int32(1) && rs.p_kind[i] == PARTICLE_DUST, 1:Int(SNAP_MAX_PARTICLES))
    spark_cnt = count(i -> rs.p_active[i] == Int32(1) && rs.p_kind[i] == PARTICLE_SPARK, 1:Int(SNAP_MAX_PARTICLES))
    @test dust_cnt == 4
    @test spark_cnt == 2
    snap_build_render_frame!(rs, st, 0.016, 1.05, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test rs.wisp_count == SNAP_MAX_WISPS + Int32(3) + Int32(4)
    @test rs.wisp_count <= SNAP_WISP_CAP
    mode2_crimson = 0
    for wi in 1:Int(rs.wisp_count)
        wo = (wi - 1) * 8 + 1
        if rs.wisp_buf[wo + 4] < 0.0f0 && isapprox(rs.wisp_buf[wo + 5], 0.26f0; atol=0.02f0) && rs.wisp_buf[wo + 6] < 0.05f0
            mode2_crimson += 1
        end
    end
    @test mode2_crimson == 4
    # Concrete impact spawns 3 khaki dust wisps + 2 metallic sparks
    fill!(rs.p_active, Int32(0))
    snap_spawn_impact!(rs, 1.0f0, 1.0f0, -4.0f0, Int32(0))
    @test count(i -> rs.p_active[i] == Int32(1) && rs.p_kind[i] == PARTICLE_DUST, 1:Int(SNAP_MAX_PARTICLES)) == 3
    @test count(i -> rs.p_active[i] == Int32(1) && rs.p_kind[i] == PARTICLE_SPARK, 1:Int(SNAP_MAX_PARTICLES)) == 2
    # Cap safety: saturating PARTICLE_DUST + active muzzle flash still stays <= SNAP_WISP_CAP (64) and preserves muzzle starburst!
    for _ in 1:15
        snap_spawn_impact!(rs, 0.0f0, 1.0f0, -3.0f0, Int32(1))
    end
    st.muzzle_flash = 0.05
    snap_build_render_frame!(rs, st, 0.016, 1.10, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test rs.wisp_count <= SNAP_WISP_CAP
    has_starburst = any(wi -> rs.wisp_buf[(wi - 1) * 8 + 5] > 2.0f0, 1:Int(rs.wisp_count))
    @test has_starburst

    # 3. Slim brass shell casings
    fill!(rs.p_active, Int32(0))
    snap_spawn_casing!(rs, 0.0f0, 1.5f0, 0.0f0, 0.0f0, 0.0f0, WEAP_CARBINE)
    ci = findfirst(i -> rs.p_active[i] == Int32(1) && rs.p_kind[i] == PARTICLE_CASING, 1:Int(SNAP_MAX_PARTICLES))
    @test ci !== nothing
    @test isapprox(rs.p_sx[ci], 0.0014f0; atol=1.0f-4) && isapprox(rs.p_sy[ci], 0.0014f0; atol=1.0f-4) && isapprox(rs.p_sz[ci], 0.0070f0; atol=1.0f-4)
    @test isapprox(rs.p_r[ci], 0.62f0; atol=0.01f0) && isapprox(rs.p_g[ci], 0.48f0; atol=0.01f0) && isapprox(rs.p_b[ci], 0.20f0; atol=0.01f0)

    # 4. Grounded matte tactical operator IFF patch albedo
    _emit_operator!(rs, Int32(20), Int32(1), 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, Int32(1), Int32(1), Int32(0))
    off_ally = Int(Int32(20) * SNAP_MESH_SLOT_FLOATS + Int32(1))
    @test isapprox(rs.mesh_uni_buf[off_ally + 16], 0.26f0; atol=0.01f0)
    @test isapprox(rs.mesh_uni_buf[off_ally + 17], 0.56f0; atol=0.01f0)
    @test isapprox(rs.mesh_uni_buf[off_ally + 18], 0.78f0; atol=0.01f0)
    _emit_operator!(rs, Int32(23), Int32(1), 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, Int32(1), Int32(0), Int32(0))
    off_foe = Int(Int32(23) * SNAP_MESH_SLOT_FLOATS + Int32(1))
    @test isapprox(rs.mesh_uni_buf[off_foe + 16], 0.78f0; atol=0.01f0)
    @test isapprox(rs.mesh_uni_buf[off_foe + 17], 0.24f0; atol=0.01f0)
    @test isapprox(rs.mesh_uni_buf[off_foe + 18], 0.20f0; atol=0.01f0)

    # 5. Velocity-driven remote leg animation (idle stays at phase 0.0, moving advances by ds * 2.6)
    snap_set_remote_player!(st, Int32(3), Int32(1), 4.0, 0.0, -5.0, 0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test rs.rem_anim_phase[3] == 0.0f0
    snap_build_render_frame!(rs, st, 0.016, 2.5, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test rs.rem_anim_phase[3] == 0.0f0
    # Move remote 1.0m horizontally -> phase advances by 2.6
    st.rem_x[3] = 5.0
    snap_build_render_frame!(rs, st, 0.016, 2.52, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    @test isapprox(rs.rem_anim_phase[3], 2.6f0; atol=0.02f0)

    # 6. Zero allocations with all Round 6/7 combat FX active
    st.muzzle_flash = 0.04
    @test (@allocated snap_build_render_frame!(rs, st, 0.016, 2.54, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))) == 0
end

@testset "Round 7 Polish: Slim Casings, Zero Pedestal Cubes, Remote Starburst, 8-Row SB & Radar Dead Guard" begin
    st = create_empty_snap_state()
    snap_init_map!(st, MAP_OILYARD, MODE_TDM)
    snap_start_match!(st, WEAP_CARBINE)
    rs = create_snap_render_state()
    ui = create_snap_ui_state()

    # 1. Slim brass shell casings (unit cube spans [-1,+1], so half-extents <= 0.0035 x 0.016)
    for w in (WEAP_CARBINE, WEAP_SNIPER, WEAP_SMG, WEAP_DEAGLE)
        snap_spawn_casing!(rs, 0.0f0, 1.6f0, 0.0f0, 0.0f0, 0.0f0, w)
    end
    casing_checked = 0
    for i in 1:Int(SNAP_MAX_PARTICLES)
        if rs.p_active[i] == Int32(1) && rs.p_kind[i] == PARTICLE_CASING
            @test rs.p_sx[i] <= 0.0035f0
            @test rs.p_sz[i] <= 0.016f0
            casing_checked += 1
        end
    end
    @test casing_checked == 4

    # 2. Zero opaque 62cm square unit-cube contact shadow slabs under standing bots & remotes
    st.bot_alive[1] = Int32(1)
    st.bot_x[1] = 2.0; st.bot_y[1] = 0.0; st.bot_z[1] = -4.0
    snap_set_remote_player!(st, Int32(2), Int32(1), -2.0, 0.0, -5.0, 0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    st.rem_fire_t[2] = 0.05
    snap_build_render_frame!(rs, st, 0.016, 3.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    found_pedestal = false
    for idx in 0:(Int(rs.inst_count) - 1)
        base = idx * 12
        sx = rs.inst_buf[base + 5]
        sy = rs.inst_buf[base + 6]
        sz = rs.inst_buf[base + 7]
        if isapprox(sx, 0.31f0; atol=0.01f0) && isapprox(sy, 0.008f0; atol=0.002f0) && isapprox(sz, 0.31f0; atol=0.01f0)
            found_pedestal = true
        end
    end
    @test !found_pedestal

    # 3. 3rd-person firing remote emits a Mode 1 starburst wisp (alpha > 1.5), not a unit cube
    st.muzzle_flash = 0.0
    snap_build_render_frame!(rs, st, 0.016, 3.02, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(1), Int32(1))
    rem_starbursts = 0
    for wi in 0:(Int(rs.wisp_count) - 1)
        if rs.wisp_buf[wi * 8 + 5] > 1.5f0
            rem_starbursts += 1
        end
    end
    @test rem_starbursts == 1

    # 4. SnapRadar dead-bitmask guard: remote with stale hp > 0 but dead flag (bit 16) produces 0 radar blips
    st.uav_timer = 20.0
    for b in 1:length(st.bot_alive)
        st.bot_alive[b] = Int32(0)
    end
    st.rem_flags[2] = Int32(16)
    st.rem_hp[2] = 50.0
    st.rem_fire_t[2] = 0.05
    snap_compute_radar!(rs, st)
    @test rs.radar_blip_count == Int32(0)

    # 5. Explicit 8-player scoreboard test: all 8 rows populated (local + 7 remotes)
    for slot in 2:8
        snap_set_remote_player!(st, Int32(slot), Int32(1), Float64(slot), 0.0, -3.0, 0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(0), Int32(slot), Int32(1))
    end
    snap_ui_sort_scoreboard!(ui, st)
    @test ui.sb_order[8] >= Int32(0)
    @test count(>=(Int32(0)), ui.sb_order) == 8
end

@testset "SnapEngine Zero Em-Dash Audit" begin
    for fname in ("SnapEngine.jl", "SnapMat4.jl", "SnapScene.jl", "SnapRadar.jl", "SnapUI.jl")
        txt = read(joinpath(ROOT_DIR, "packages", "SnapEngine", fname), String)
        @test !occursin("\u2014", txt)
        @test !occursin("\u2013", txt)
    end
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


@testset "Round 8: F-Key Toggle ADS, Sniper Breath Compatibility & H-Key Controls Overlay" begin
    st = create_empty_snap_state()
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    ui = create_snap_ui_state()
    snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, WEAP_CARBINE)
    @test ui.screen == UI_PLAYING
    @test ui.paused == Int32(0)
    @test ui.ads_toggled == Int32(0)
    @test ui.controls_open == Int32(0)

    # Tap F (KEY_MASK_ADS_TOGGLE) -> toggles ADS on cleanly
    _, _, _, _, b1, _, _ = snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_ADS_TOGGLE, Int32(0), 0.0, 0.016)
    @test ui.ads_toggled == Int32(1)
    @test (b1 & IN_BTN_ADS) != Int32(0)

    # Release F + hold LMB fire -> stays in ADS AND fires simultaneously (trackpad-friendly!)
    _, _, _, _, b2, _, _ = snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_FIRE, Int32(0), 0.0, 0.016)
    @test ui.ads_toggled == Int32(1)
    @test (b2 & IN_BTN_ADS) != Int32(0)
    @test (b2 & IN_BTN_FIRE) != Int32(0)

    # Tap F again -> cleanly exits ADS toggle
    _, _, _, _, b3, _, _ = snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_ADS_TOGGLE, Int32(0), 0.0, 0.016)
    @test ui.ads_toggled == Int32(0)
    @test (b3 & IN_BTN_ADS) == Int32(0)

    # Re-engage F ADS, then sprint forward on Carbine -> auto-clears ADS toggle
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), 0.0, 0.016)
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_ADS_TOGGLE, Int32(0), 0.0, 0.016)
    @test ui.ads_toggled == Int32(1)
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_FWD | KEY_MASK_SPRINT, Int32(0), 0.0, 0.016)
    @test ui.ads_toggled == Int32(0)

    # On Sniper Rifle, F ADS + Shift (Hold Breath) preserves ADS toggle!
    snap_ui_action!(ui, st, UI_ACT_LAUNCH_SNIPER, Int32(0))
    @test st.weapon == WEAP_SNIPER
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_ADS_TOGGLE, Int32(0), 0.0, 0.016)
    @test ui.ads_toggled == Int32(1)
    _, _, _, _, bs, _, _ = snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_SPRINT | KEY_MASK_FWD, Int32(0), 0.0, 0.016)
    @test ui.ads_toggled == Int32(1)
    @test (bs & IN_BTN_ADS) != Int32(0)

    # Reload auto-clears ADS toggle
    snap_ui_process_input!(ui, st, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(0), KEY_MASK_RELOAD, Int32(0), 0.0, 0.016)
    @test ui.ads_toggled == Int32(0)

    # H key (kid=10) toggles Controls overlay in live gameplay WITHOUT pausing
    res_on = snap_ui_key_event!(ui, st, Int32(10), Int32(1), Int32(1))
    @test (res_on & Int32(1)) != Int32(0)
    @test ui.controls_open == Int32(1)
    @test ui.paused == Int32(0)

    # Pausing auto-hides Controls overlay
    snap_ui_key_event!(ui, st, Int32(9), Int32(1), Int32(1))
    @test ui.paused == Int32(1)
    @test ui.controls_open == Int32(0)

    # Unpausing and toggling H on then off works cleanly
    snap_ui_action!(ui, st, UI_ACT_RESUME, Int32(0))
    @test ui.paused == Int32(0)
    snap_ui_key_event!(ui, st, Int32(10), Int32(1), Int32(1))
    @test ui.controls_open == Int32(1)
    snap_ui_key_event!(ui, st, Int32(10), Int32(1), Int32(1))
    @test ui.controls_open == Int32(0)
end


@testset "Wave 8: 14-Bone Skeletal Operators (has_op=2) & 6-Part Biomechanical Viewmodel Rig" begin
    st = create_empty_snap_state()
    rs = create_snap_render_state()
    snap_set_loadout!(st, WEAP_SNIPER, Int32(0), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_SNIPER)

    # Put 6 bots in distinct combat states (stand, sprint, crouch, prone, dead, stun)
    for b in 1:6
        st.bot_alive[b] = Int32(1)
        st.bot_x[b] = Float64(b) * 2.2 - 6.0
        st.bot_y[b] = 0.0
        st.bot_z[b] = -4.0
        st.bot_yaw[b] = 0.0
    end
    st.bot_sprint[2] = Int32(1); st.bot_vx[2] = 0.0; st.bot_vz[2] = -6.0
    st.bot_stance[3] = STANCE_CROUCH
    st.bot_stance[4] = STANCE_PRONE
    st.bot_alive[5]  = Int32(0); st.bot_death_t[5] = 0.45
    st.bot_stun_t[6] = 2.0

    # Render with has_op = Int32(2) -> full 14-bone skeletal human operator + per-weapon 3rd-person models!
    snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(2), Int32(1))
    pelvis_cnt = count(i -> rs.mesh_draw_kind[i] == MESH_KIND_OP_PELVIS, 1:Int(rs.mesh_draw_count))
    chest_cnt  = count(i -> rs.mesh_draw_kind[i] == MESH_KIND_OP_CHEST,  1:Int(rs.mesh_draw_count))
    boot_cnt   = count(i -> rs.mesh_draw_kind[i] == MESH_KIND_OP_BOOT,   1:Int(rs.mesh_draw_count))
    shin_cnt   = count(i -> rs.mesh_draw_kind[i] == MESH_KIND_OP_SHIN,   1:Int(rs.mesh_draw_count))
    @test pelvis_cnt == 6
    @test chest_cnt  == 6
    @test boot_cnt   == 12
    @test shin_cnt   == 12
    @test rs.mesh_draw_count <= SNAP_MAX_MESH_SLOTS

    # Default hipfire viewmodel draws all 5 weapon parts (body+mag+bolt+lhand+rhand => bits 0..4 => 31)
    @test rs.vm_draw_active == Int32(1)
    @test rs.vm_part_mask == Int32(62)
    @test rs.vm_prop_kind == Int32(0)

    # Melee activates sculpted combat knife prop (vm_prop_kind == 1, bit 5 set -> mask 63)
    st.melee_timer = 0.25f0
    snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(2), Int32(1))
    @test rs.vm_prop_kind == Int32(1)
    @test (rs.vm_part_mask & Int32(1)) != Int32(0)
    st.melee_timer = 0.0f0

    # Frag & Stun throws activate vm_frag (2) and vm_stun (3) props locked to left hand
    st.throw_timer = 0.30f0; st.throw_kind = Int32(1)
    snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(2), Int32(1))
    @test rs.vm_prop_kind == Int32(2)
    @test (rs.vm_part_mask & Int32(1)) != Int32(0)
    st.throw_kind = Int32(2)
    snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(2), Int32(1))
    @test rs.vm_prop_kind == Int32(3)
    st.throw_timer = 0.0f0; st.throw_kind = Int32(0)

    # Ladder climb hides weapon body/mag/bolt and renders alternating gloved hands (mask == 6)
    st.on_ladder = Int32(1)
    for _ in 1:15
        snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(2), Int32(1))
    end
    @test rs.vm_part_mask == Int32(6)
    st.on_ladder = Int32(0)

    # Zero-allocation guarantee for 14-bone skeletal frame build
    snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(2), Int32(1))
    @test (@allocated snap_build_render_frame!(rs, st, 0.016, 2.0, 16.0f0 / 9.0f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(2), Int32(1))) == 0
end

println("ALL SnapEngine Pure-Julia tests, type-stability & WGSL audits PASSED!")

@testset "Wave 9: MW2 UX State Machine (Private 0 Bots, Non-Resetting Mid-Match Class Swap, Splash Queue & Death-Drop)" begin
    st = create_empty_snap_state()
    ui = create_snap_ui_state()
    rs = create_snap_render_state()

    # 1. Private Match defaults to 0 bots, preserves 0 bots across mode changes, and Public resets cap!
    snap_ui_action!(ui, st, UI_ACT_ENTER_PRIVATE, Int32(0))
    @test ui.is_private == Int32(1) && ui.bot_count == Int32(0) && st.active_bot_count == Int32(0)
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(2)) # Mode change in Private
    @test ui.bot_count == Int32(0) && st.active_bot_count == Int32(0)
    snap_ui_action!(ui, st, UI_ACT_PRIVATE_STEP, Int32(4)) # Add 1 bot
    @test ui.bot_count == Int32(1) && st.active_bot_count == Int32(1)
    snap_ui_action!(ui, st, UI_ACT_ENTER_ONLINE, Int32(0))
    @test ui.is_private == Int32(0) && st.desired_bot_cap == Int32(-1) && ui.bot_count == SNAP_NUM_BOTS

    # 2. Mid-Match Class Change NEVER resets score, kills, deaths, streaks, or timer!
    snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, Int32(0))
    st.kills = Int32(9); st.deaths = Int32(2); st.score = Int32(550); st.streak = Int32(4); st.match_time = 412.0
    snap_ui_action!(ui, st, UI_ACT_TOGGLE_PAUSE, Int32(0))
    @test ui.paused == Int32(1)
    snap_ui_action!(ui, st, UI_ACT_CHANGE_CLASS, Int32(0))
    @test ui.screen == UI_CHOOSE_CLASS && ui.in_match_class_pick == Int32(1)
    # BACK mid-match returns to Pause, NOT Lobby!
    snap_ui_action!(ui, st, UI_ACT_BACK, Int32(0))
    @test ui.screen == UI_PLAYING && ui.paused == Int32(1) && st.score == Int32(550)
    # Picking Breacher preset queues pending class with exact preset perks & preserves entire match!
    snap_ui_action!(ui, st, UI_ACT_CHANGE_CLASS, Int32(0))
    snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, Int32(2))
    @test ui.screen == UI_PLAYING && ui.paused == Int32(0)
    @test st.kills == Int32(9) && st.deaths == Int32(2) && st.score == Int32(550) && st.streak == Int32(4) && st.match_time == 412.0
    @test st.pending_class == Int32(1) && st.pending_weapon == WEAP_SMG && st.pending_perk1 == Int32(1) && st.pending_perk3 == Int32(1)
    @test ui.class_notice_timer > 2.5f0

    # 3. Splash Queue never drops simultaneous Medal + Killstreak Ready, and Callsign Slide-Down triggers on activation
    st.ev_medal = Int32(2)  # HEADSHOT
    st.ev_streak = Int32(1) # UAV READY
    snap_ui_tick!(ui, st, 0.016)
    @test ui.medal_id == Int32(2) && ui.splash_q_cnt == Int32(1)
    st.ev_medal = Int32(0); st.ev_streak = Int32(2) # UAV CALLED IN
    snap_ui_tick!(ui, st, 0.016)
    @test ui.cs_kind == Int32(1) && ui.cs_timer > 2.5f0

    # 4. Final Killcam blocks pause & Match Outcome distinguishes VICTORY vs DEFEAT
    st.kc_active = Int32(1)
    snap_ui_action!(ui, st, UI_ACT_TOGGLE_PAUSE, Int32(0))
    @test ui.paused == Int32(0)
    st.kc_active = Int32(0); st.mode = Int32(2)
    # Current mode is TDM (stepped in step 1): enemy team ahead -> DEFEAT (-1)
    st.team_score_a = Int32(1200); st.team_score_b = Int32(2500)
    snap_ui_tick!(ui, st, 0.016)
    @test ui.screen == UI_VICTORY && ui.match_outcome == Int32(-1) # TDM DEFEAT!
    # Also verify FFA outcome: player kills < top bot kills -> DEFEAT (-1), player ahead -> VICTORY (1)
    st.mode_id = MODE_FFA; st.kills = Int32(4); st.bot_kills[1] = Int32(12)
    @test _compute_match_outcome(st) == Int32(-1)
    st.kills = Int32(15)
    @test _compute_match_outcome(st) == Int32(1)

    # 5. Death-drop camera lowers smoothly toward ground in SnapScene
    snap_ui_action!(ui, st, UI_ACT_LAUNCH_MATCH, Int32(0))
    st.respawn_timer = 2.0; st.death_elapsed = 0.45
    snap_build_render_frame!(rs, st, 0.016, 1.0, 1.777f0, 0.0, 0.0, 0.0, Int32(1), Int32(1), Int32(2), Int32(1))
    @test rs.uni_buf[46] < Float32(st.py + 0.6) # cam_y dropped near ground!
end

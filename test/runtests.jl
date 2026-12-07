using Test

include(joinpath(@__DIR__, "..", "packages", "SnapMath", "SnapMath.jl"))
include(joinpath(@__DIR__, "..", "packages", "SnapSim", "SnapSim.jl"))

@testset "SnapMath ray-AABB & collision" begin
    t = ray_aabb_t(0.0, 1.0, 5.0, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 20.0)
    @test isapprox(t, 4.0; atol=1e-6)
    @test ray_aabb_t(0.0, 1.0, 5.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 20.0) < 0.0
    @test aabb_overlap(0.0, 0.0, 1.78, 0.0, 0.38, 0.0, 0.5, 0.0, 1.0, 0.5, 1.0)
end

@testset "Exact IW4 MW2 physics, stances, perks & Marvel4 weapon breakpoints" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    @test isapprox(IW4_G_SPEED, 4.826; atol=1e-3)
    @test isapprox(IW4_GRAVITY, 20.32; atol=1e-3)
    @test isapprox(PLR_STAND_EYE, 1.524; atol=1e-3)
    @test isapprox(PLR_CROUCH_EYE, 1.016; atol=1e-3)
    @test isapprox(PLR_PRONE_EYE, 0.2794; atol=1e-4)

    # Exact Marvel4 / Den Kirson MW2 weapon stats
    @test isapprox(weap_ads_time(WEAP_CARBINE, Int32(1)), 0.25; atol=1e-6)
    @test isapprox(weap_ads_time(WEAP_CARBINE, Int32(0)), 0.25 / 1.5; atol=1e-6) # SoH Pro = +50% ADS speed (167ms)
    @test isapprox(weap_ads_time(WEAP_SNIPER, Int32(1)), 0.40; atol=1e-6)       # Base Intervention ADS = 400ms
    @test isapprox(weap_ads_time(WEAP_SNIPER, Int32(0)), 0.40 / 1.5; atol=1e-6) # SoH Pro = 267ms
    @test isapprox(weap_ads_time(WEAP_SMG, Int32(0)), 0.20 / 1.5; atol=1e-6)    # UMP45 SoH Pro = 133ms
    @test isapprox(weap_mobility(WEAP_CARBINE), 0.95; atol=1e-6)
    @test isapprox(weap_mobility(WEAP_SNIPER), 1.00; atol=1e-6)
    @test isapprox(weap_mobility(WEAP_SMG), 1.00; atol=1e-6)
    @test isapprox(weap_ads_move_scale(WEAP_CARBINE), 0.38; atol=1e-6)
    @test isapprox(weap_ads_move_scale(WEAP_SNIPER), 0.40; atol=1e-6)
    @test isapprox(weap_ads_move_scale(WEAP_SMG), 0.80; atol=1e-6)
    @test isapprox(weap_sprint_out_time(Int32(0)), 0.30; atol=1e-6)
    @test isapprox(weap_sprint_out_time(Int32(1)), 0.18; atol=1e-6)

    # Exact 3-zone hitbox multipliers (Intervention: 1.5x chest/head, 1.1x stomach, 1.0x limbs)
    @test isapprox(weap_damage_zone(WEAP_SNIPER, 30.0, Int32(2), Int32(1)), 105.0; atol=1e-6) # 1-shot chest no SP
    @test isapprox(weap_damage_zone(WEAP_SNIPER, 30.0, Int32(1), Int32(1)), 77.0; atol=1e-6)  # Stomach survives no SP
    @test weap_damage_zone(WEAP_SNIPER, 30.0, Int32(1), Int32(0)) > 100.0                     # Stomach 1-shots WITH SP (107.8)
    @test isapprox(weap_damage_zone(WEAP_SNIPER, 30.0, Int32(0), Int32(1)), 70.0; atol=1e-6)  # Limbs 70
    @test isapprox(weap_damage_at(WEAP_SMG, 50.0, false, Int32(1)), 35.0; atol=1e-6)          # UMP45 3-shot any range!

    # Sprint + 300ms sprintOutTime test
    snap_set_loadout!(st, WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_CARBINE)
    st.px = -9.5; st.py = 0.0; st.pz = 14.0; st.yaw = 0.0; st.pitch = 0.0
    z0 = st.pz
    for _ in 1:25
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.pz < z0 - 1.5
    @test st.sprint_rem < IW4_SPRINT_TIME
    # Immediately try firing on frame 1 out of sprint -> blocked by 300ms sprintOutTime!
    mag_before = st.ammo_mag[1]
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.sprint_out > 0.20
    @test st.ammo_mag[1] == mag_before

    # Prone dropshot test
    for _ in 1:30
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_PRONE, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.stance == STANCE_PRONE
    @test st.eye_h < 0.40

    # Quickscope Intervention kill test
    snap_set_loadout!(st, WEAP_SNIPER, Int32(0), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_SNIPER)
    st.px = 9.5; st.py = 0.0; st.pz = 9.0; st.yaw = 0.0; st.pitch = 0.0; st.ads = 1.0; st.sprint_out = 0.0
    st.bot_x[1] = 9.5; st.bot_y[1] = 0.0; st.bot_z[1] = 3.0; st.bot_alive[1] = Int32(1); st.bot_hp[1] = 100.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(1), Int32(0), Int32(-1), Int32(0))
    @test st.kills == Int32(1)
    @test st.ev_medal == Int32(1) # First Blood!
    @test st.ammo_mag[2] == Int32(4)
end

@testset "12-Zone Desert Oil-Yard: Ladders, Crawlspace & Hollow Blue Container" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    @test st.brush_count > Int32(40)
    @test st.brush_count <= SNAP_MAX_BRUSHES

    # 1. Climb Main Central Tower Ladder (x=0.0, z=3.35) up to the top sniper nest (y >= 5.35m)
    snap_start_match!(st, WEAP_CARBINE)
    st.px = 0.0; st.py = 0.0; st.pz = 3.50; st.yaw = 0.0; st.pitch = 0.4
    st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
    climbed_ladder = false
    for _ in 1:130
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.on_ladder == Int32(1)
            climbed_ladder = true
        end
    end
    @test climbed_ladder
    @test st.py >= 5.2

    # 2. Crouch clearance inside the 1.32m under-tower crawlspace (x=0, z=2.0 -> z=-1.5)
    snap_start_match!(st, WEAP_CARBINE)
    st.px = 0.0; st.py = 0.0; st.pz = 2.6; st.yaw = 0.0; st.pitch = 0.0
    for _ in 1:85
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_CROUCH, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.pz < 0.0

    # 3. Walk cleanly through the hollow West Blue Container (x=-14.2, z=6.6 -> z=2.4)
    snap_start_match!(st, WEAP_CARBINE)
    st.px = -14.2; st.py = 0.0; st.pz = 6.8; st.yaw = 0.0; st.pitch = 0.0
    for _ in 1:65
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.pz < 3.0
end

println("ALL Milestones 4 & 5 exact IW4 physics, combat & 12-zone Oil-Yard tests PASSED!")

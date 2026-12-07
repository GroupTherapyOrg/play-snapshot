using Test

include(joinpath(@__DIR__, "..", "packages", "SnapMath", "SnapMath.jl"))
include(joinpath(@__DIR__, "..", "packages", "SnapSim", "SnapSim.jl"))

@testset "SnapMath ray-AABB & collision" begin
    t = ray_aabb_t(0.0, 1.0, 5.0, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 20.0)
    @test isapprox(t, 4.0; atol=1e-6)
    @test ray_aabb_t(0.0, 1.0, 5.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 20.0) < 0.0
    @test aabb_overlap(0.0, 0.0, 1.78, 0.0, 0.38, 0.0, 0.5, 0.0, 1.0, 0.5, 1.0)
end

@testset "Exact IW4 MW2 physics, stances, perks & weapon breakpoints" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    @test isapprox(IW4_G_SPEED, 4.826; atol=1e-3)
    @test isapprox(IW4_GRAVITY, 20.32; atol=1e-3)
    @test isapprox(PLR_STAND_EYE, 1.524; atol=1e-3)
    @test isapprox(PLR_CROUCH_EYE, 1.016; atol=1e-3)
    @test isapprox(PLR_PRONE_EYE, 0.2794; atol=1e-4)

    # Exact MW2 weapon breakpoints (Marvel4 / Den Kirson)
    @test isapprox(weap_ads_time(WEAP_SNIPER, Int32(1)), 0.40; atol=1e-6) # Base Intervention ADS = 400ms
    @test isapprox(weap_ads_time(WEAP_SNIPER, Int32(0)), 0.20; atol=1e-6) # Sleight of Hand Pro = 200ms!
    @test weap_damage_at(WEAP_SNIPER, 30.0, false, Int32(1)) >= 100.0    # 1-shot upper chest without SP
    @test isapprox(weap_damage_at(WEAP_SMG, 50.0, false, Int32(1)), 35.0; atol=1e-6) # UMP45 3-shot at ANY range!

    snap_start_match!(st, WEAP_CARBINE)
    z0 = st.pz
    for _ in 1:25
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.pz < z0 - 1.5
    @test st.sprint_rem < IW4_SPRINT_TIME

    # Prone dropshot test
    for _ in 1:30
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_PRONE, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.stance == STANCE_PRONE
    @test st.eye_h < 0.40

    # Quickscope Intervention kill test
    snap_set_loadout!(st, WEAP_SNIPER, Int32(0), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_SNIPER)
    st.px = 0.0; st.py = 0.0; st.pz = 10.0; st.yaw = 0.0; st.pitch = 0.0; st.ads = 1.0
    st.bot_x[1] = 0.0; st.bot_y[1] = 0.0; st.bot_z[1] = 4.0; st.bot_alive[1] = Int32(1); st.bot_hp[1] = 100.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(1), Int32(0), Int32(-1), Int32(0))
    @test st.kills == Int32(1)
    @test st.ev_medal == Int32(1) # First Blood!
    @test st.ammo_mag[2] == Int32(4)
end

println("ALL exact IW4 MW2 physics & weapon tests PASSED!")

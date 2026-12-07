using Test

include(joinpath(@__DIR__, "..", "packages", "SnapMath", "SnapMath.jl"))
include(joinpath(@__DIR__, "..", "packages", "SnapSim", "SnapSim.jl"))

@testset "SnapMath ray-AABB & collision" begin
    t = ray_aabb_t(0.0, 1.0, 5.0, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 20.0)
    @test isapprox(t, 4.0; atol=1e-6)
    @test ray_aabb_t(0.0, 1.0, 5.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 20.0) < 0.0
    @test aabb_overlap(0.0, 0.0, 1.8, 0.0, 0.4, 0.0, 0.5, 0.0, 1.0, 0.5, 1.0)
end

@testset "SnapSim YARD-09 arena, movement, weapons & bots" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    @test st.brush_count >= Int32(40)
    @test length(st.bot_x) == Int(SNAP_NUM_BOTS)
    @test all(==(Int32(1)), st.bot_alive)

    # Lobby showcase orbit
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.mode == Int32(0)

    # Start match with M4-09 Carbine
    snap_start_match!(st, WEAP_CARBINE)
    @test st.mode == Int32(1)
    z0 = st.pz
    # Sprint forward for 20 ticks
    for _ in 1:20
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.pz < z0 - 1.5

    # ADS & Jump test
    snap_tick!(st, 0.05, 0.0, 0.0, 0.0, 0.0, Int32(1), Int32(0), Int32(0), Int32(0), Int32(1), Int32(0), Int32(-1), Int32(0))
    @test st.vy > 4.0
    @test st.ads > 0.2

    # Direct sniper headshot test on bot 1 placed right in front of player
    snap_start_match!(st, WEAP_SNIPER)
    st.px = 0.0; st.py = 0.0; st.pz = 10.0; st.yaw = 0.0; st.pitch = 0.0; st.ads = 1.0
    st.bot_x[1] = 0.0; st.bot_y[1] = 0.0; st.bot_z[1] = 4.0; st.bot_alive[1] = Int32(1); st.bot_hp[1] = 100.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), Int32(1), Int32(1), Int32(0), Int32(-1), Int32(0))
    @test st.kills == Int32(1)
    @test st.ev_hit == Int32(4)  # Headshot kill!
    @test st.bot_alive[1] == Int32(0)
    @test st.ammo_mag[2] == Int32(4)

    # Switch to SMG & run 120 ticks of bot AI + patrol without errors
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), WEAP_SMG, Int32(0))
    @test st.weapon == WEAP_SMG
    for _ in 1:120
        snap_tick!(st, 0.016, 0.0, 0.0, 0.01, 0.0, Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test isfinite(st.px) && isfinite(st.py) && isfinite(st.pz)
end

println("ALL play.snapshot.show SnapMath + SnapSim tests PASSED!")

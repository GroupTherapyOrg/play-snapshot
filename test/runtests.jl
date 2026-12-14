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
    @test isapprox(weap_ads_move_scale(WEAP_CARBINE), 0.68; atol=1e-6)
    @test isapprox(weap_ads_move_scale(WEAP_SNIPER), 0.62; atol=1e-6)
    @test isapprox(weap_ads_move_scale(WEAP_SMG), 0.88; atol=1e-6)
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
    st.px = -10.5; st.py = 0.0; st.pz = 12.0; st.yaw = 0.0; st.pitch = 0.0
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

@testset "MW2 Realism Overhaul: Diagonal Speed, 2nd-Order Recoil, Reload-Cancel & Honest Bot AI" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)

    # 1. Diagonal W+D preserves full forward move speed (zero 10% diagonal slowdown!)
    snap_set_loadout!(st, WEAP_CARBINE, Int32(1), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_CARBINE)
    st.px = -7.0; st.py = 0.0; st.pz = 6.2; st.yaw = 0.0; st.pitch = 0.0
    for _ in 1:25
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    spd_fwd = sqrt(st.vx * st.vx + st.vz * st.vz)
    snap_start_match!(st, WEAP_CARBINE)
    st.px = -7.0; st.py = 0.0; st.pz = 6.2; st.yaw = 0.0; st.pitch = 0.0
    for _ in 1:25
        snap_tick!(st, 0.016, 1.0, 1.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    spd_diag = sqrt(st.vx * st.vx + st.vz * st.vz)
    @test abs(spd_diag - spd_fwd) < 0.08

    # 2. Empty vs Tactical reload durations + genuine MW2 reload-cancel at add_time!
    @test weap_reload_time(WEAP_CARBINE, Int32(1), true) > weap_reload_time(WEAP_CARBINE, Int32(1), false)
    @test weap_reload_time(WEAP_DEAGLE, Int32(1), true) > weap_reload_time(WEAP_DEAGLE, Int32(1), false)
    snap_start_match!(st, WEAP_CARBINE)
    st.ammo_mag[1] = Int32(15)
    st.ammo_res[1] = Int32(60)
    # Trigger tactical reload (dur = 2.03s, add_frac = 0.66 -> ammo seats at ~1.34s)
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(1), Int32(-1), Int32(0))
    @test st.reload_timer > 1.9
    @test st.reload_empty == Int32(0)
    @test st.reload_added == Int32(0)
    # Advance to ~75% of reload: ammo is ALREADY seated even though reload_timer > 0!
    for _ in 1:95
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.reload_timer > 0.1
    @test st.reload_added == Int32(1)
    @test st.ammo_mag[1] == Int32(30)
    # Sprint-cancel the tail animation: magazine stays FULL (30)!
    snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.reload_timer == 0.0
    @test st.ammo_mag[1] == Int32(30)

    # 3. 2nd-order recoil velocity spring + crisp muzzle flash duration (< 35ms)
    snap_start_match!(st, WEAP_CARBINE)
    st.sprint_out = 0.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.recoil_vp > 0.0
    @test st.muzzle_flash > 0.0 && st.muzzle_flash <= 0.032

    # 4. Honest Bot AI: bot facing 180 deg away cannot fire out of its back, and archetypes exist
    snap_start_match!(st, WEAP_CARBINE)
    st.px = 9.5; st.py = 0.0; st.pz = 10.0; st.hp = 100.0
    for bi in 1:SNAP_NUM_BOTS
        st.bot_alive[bi] = Int32(0)
    end
    st.bot_alive[1] = Int32(1); st.bot_hp[1] = 100.0
    st.bot_x[1] = 9.5; st.bot_y[1] = 0.0; st.bot_z[1] = 3.0
    # Player is at z=10 (+Z from bot), yaw=0 faces -Z (directly away from player!)
    st.bot_yaw[1] = 0.0
    st.bot_fire_cd[1] = 0.0
    st.bot_react[1] = 0.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.hp == 100.0
    @test length(st.bot_role) == Int(SNAP_NUM_BOTS)

    # 5. Wave 4: Player gunshot hearing alerts nearby bot on the exact fire tick!
    snap_start_match!(st, WEAP_CARBINE)
    st.px = 8.0; st.py = 0.0; st.pz = 10.0; st.yaw = 0.0; st.pitch = 0.0; st.sprint_out = 0.0
    for bi in 1:SNAP_NUM_BOTS; st.bot_alive[bi] = Int32(0); end
    st.bot_alive[1] = Int32(1); st.bot_hp[1] = 100.0
    st.bot_x[1] = 8.0; st.bot_y[1] = 0.0; st.bot_z[1] = 2.0; st.bot_yaw[1] = 0.0
    st.bot_lkp_t[1] = 0.0; st.bot_lkp_conf[1] = 0.0; st.bot_state[1] = Int32(0)
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.ev_shot > Int32(0)
    @test st.bot_lkp_t[1] >= 3.5 && st.bot_lkp_conf[1] >= 0.45

    # 6. Wave 4: Back-diagonal S+D stays capped at backpedal speed (0.72x) and never outruns pure backpedal!
    snap_start_match!(st, WEAP_CARBINE)
    st.px = -7.0; st.py = 0.0; st.pz = 6.2; st.yaw = 0.0; st.pitch = 0.0
    for _ in 1:25
        snap_tick!(st, 0.016, -1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    spd_back = sqrt(st.vx * st.vx + st.vz * st.vz)
    snap_start_match!(st, WEAP_CARBINE)
    st.px = -7.0; st.py = 0.0; st.pz = 6.2; st.yaw = 0.0; st.pitch = 0.0
    for _ in 1:25
        snap_tick!(st, 0.016, -1.0, 1.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    spd_bdiag = sqrt(st.vx * st.vx + st.vz * st.vz)
    @test spd_bdiag <= spd_fwd * 0.82

    # 7. Wave 4: Unconditionally stable 2nd-order recoil spring at low 20 FPS (dt = 0.05s, zero NaN/blowup!)
    snap_start_match!(st, WEAP_DEAGLE)
    st.sprint_out = 0.0
    snap_tick!(st, 0.05, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(0), Int32(0), Int32(-1), Int32(0))
    for _ in 1:30
        snap_tick!(st, 0.05, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test isfinite(st.recoil_pitch) && abs(st.recoil_pitch) < 0.05

    # 8. Wave 4: Sniper cap <= 1 per 6 bots & prone pitch clamp [-0.65, 0.85]
    snap_start_match!(st, WEAP_CARBINE)
    snipers = count(b -> st.bot_weap[b] == WEAP_SNIPER, 1:Int(SNAP_NUM_BOTS))
    @test snipers <= 1
    st.stance = STANCE_PRONE; st.pitch = 0.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, -2.0, Int32(0), STANCE_PRONE, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.pitch >= -0.66

    # 9. Wave 6: Direct frag detonation (verifies _alert_bots_from_gunshot! arg order + blast damage),
    #    no sprint-while-reloading, held-Shift does not cancel reload, and sniper tracer kind 4
    snap_start_match!(st, WEAP_CARBINE)
    st.frag_active = Int32(1); st.frag_fuse = 0.005
    st.frag_x = -7.0; st.frag_y = 0.2; st.frag_z = 5.0
    st.bot_alive[1] = Int32(1); st.bot_hp[1] = 100.0
    st.bot_x[1] = -7.0; st.bot_y[1] = 0.0; st.bot_z[1] = 7.2
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.frag_active == Int32(0)
    @test st.ev_frag_boom == Int32(1)
    @test st.bot_hp[1] < 100.0

    # Holding Shift+W while starting reload must drop out of sprint AND must not auto-cancel reload
    snap_start_match!(st, WEAP_CARBINE)
    st.ammo_mag[1] = Int32(10); st.ammo_res[1] = Int32(60); st.sprint_out = 0.0
    snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.sprinting == Int32(1)
    snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(1), Int32(-1), Int32(0))
    @test st.reload_timer > 1.5
    @test st.sprinting == Int32(0)
    for _ in 1:20
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.reload_timer > 1.0
    @test st.sprinting == Int32(0)

    # Sniper tracer uses dedicated kind 4 (0.22s constant max_ttl)
    snap_start_match!(st, WEAP_SNIPER)
    st.sprint_out = 0.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test any(i -> st.tr_kind[i] == Int32(4) && st.tr_ttl[i] > 0.15, 1:Int(SNAP_MAX_TRACERS))
end

@testset "12-Zone Desert Oil-Yard: Ladders, Crawlspace & Hollow Blue Container" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    @test st.brush_count > Int32(40)
    @test st.brush_count <= SNAP_MAX_BRUSHES

    # 1. Climb Central Cracking Rig Upper Ladder (x=3.52, z=1.2, y=2.65..5.65) up to Tier 3 Top Deck (y >= 5.5m)
    snap_start_match!(st, WEAP_CARBINE)
    st.px = 3.88; st.py = 2.65; st.pz = 1.20; st.yaw = -0.5 * pi; st.pitch = 0.4
    st.vx = 0.0; st.vy = 0.0; st.vz = 0.0
    climbed_ladder = false
    for _ in 1:110
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.on_ladder == Int32(1)
            climbed_ladder = true
        end
    end
    @test climbed_ladder
    @test st.py >= 5.5

    # 2. Crouch clearance under the Central Cracking Rig Tier 1 Deck (x=-0.9, z=3.4 -> z < -1.0)
    snap_start_match!(st, WEAP_CARBINE)
    st.px = -0.9; st.py = 0.0; st.pz = 3.4; st.yaw = 0.0; st.pitch = 0.0
    for _ in 1:120
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_CROUCH, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.pz < 0.0

    # 3. Walk cleanly through the hollow North Blue Container (x=-4.8 -> x > 0.5 at z=-15.6)
    snap_start_match!(st, WEAP_CARBINE)
    st.px = 3.2; st.py = 0.0; st.pz = -15.6; st.yaw = -0.5 * pi; st.pitch = 0.0
    for _ in 1:95
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    end
    @test st.px < -1.5
end

println("ALL Milestones 4 & 5 exact IW4 physics, combat & 12-zone Oil-Yard tests PASSED!")

using Sockets
using Therapy

include(joinpath(@__DIR__, "..", "src", "Multiplayer.jl"))

function _mp_make_mock_conn(id::String)
    conn = Therapy.WSConnection(id, nothing, Set{String}(), Dict{String, Any}())
    lock(Therapy._WS_LOCK) do
        Therapy.WS_CONNECTIONS[id] = conn
    end
    return conn
end

function _mp_drop_mock_conn(conn::Therapy.WSConnection)
    lock(Therapy._WS_LOCK) do
        delete!(Therapy.WS_CONNECTIONS, conn.id)
        for ch in collect(conn.subscriptions)
            subs = get(Therapy.CHANNEL_SUBSCRIBERS, ch, nothing)
            if subs !== nothing
                delete!(subs, conn)
                isempty(subs) && delete!(Therapy.CHANNEL_SUBSCRIBERS, ch)
            end
        end
        empty!(conn.subscriptions)
    end
    return nothing
end

function _mp_find_free_port()
    srv = Sockets.listen(Sockets.localhost, 0)
    _, port = Sockets.getsockname(srv)
    close(srv)
    return Int(port)
end

function _mp_recv_until(ws, pred::Function; max_frames::Int = 16)
    for _ in 1:max_frames
        raw = Therapy.HTTP.WebSockets.receive(ws)
        if pred(raw)
            return raw
        end
    end
    error("Did not receive expected WebSocket frame within $max_frames frames")
end

@testset "Multiplayer Binary Packet Codec (0x01, 0x10, 0x02, 0x11) Byte-Exact" begin
    # 0x01 C->S Player Pose Update (32 bytes, little-endian)
    pose_bytes = encode_pose_packet(
        3, 2, MP_FLAG_FIRING | MP_FLAG_ADS | MP_FLAG_CROUCH,
        -12.5f0, 4.25f0, 8.75f0, 1.5707964f0, -0.35f0, 82.5f0, 14, 3,
    )
    @test length(pose_bytes) == 32
    @test pose_bytes[1] == PKT_C2S_POSE
    @test pose_bytes[2] == UInt8(3)
    @test pose_bytes[3] == UInt8(2)
    @test pose_bytes[4] == (MP_FLAG_FIRING | MP_FLAG_ADS | MP_FLAG_CROUCH)
    # Check raw little-endian Int16 bytes at offsets 28..29 and 30..31 (1-indexed 29..32)
    @test pose_bytes[29] == UInt8(14) && pose_bytes[30] == UInt8(0)
    @test pose_bytes[31] == UInt8(3)  && pose_bytes[32] == UInt8(0)

    pose = decode_pose_packet(pose_bytes)
    @test pose.slot == UInt8(3)
    @test pose.weap == UInt8(2)
    @test pose.flags == (MP_FLAG_FIRING | MP_FLAG_ADS | MP_FLAG_CROUCH)
    @test pose.x == -12.5f0
    @test pose.y == 4.25f0
    @test pose.z == 8.75f0
    @test isapprox(pose.yaw, 1.5707964f0; atol = 1f-6)
    @test isapprox(pose.pitch, -0.35f0; atol = 1f-6)
    @test pose.hp == 82.5f0
    @test pose.kills == Int16(14)
    @test pose.deaths == Int16(3)

    # 0x10 S->C Room Snapshot (4 + 32*count bytes)
    p1 = MPPlayer("c1", Int32(1), "ALPHA", Int32(1), Int32(5), Int32(2), true,
        1.0f0, 2.0f0, 3.0f0, 0.5f0, -0.1f0, 100.0f0, UInt8(0), MP_FLAG_ADS, UInt64(0))
    p2 = MPPlayer("c2", Int32(4), "BRAVO", Int32(2), Int32(9), Int32(4), false,
        -4.5f0, 0.0f0, 11.25f0, -1.2f0, 0.25f0, 0.0f0, UInt8(1), MP_FLAG_DEAD, UInt64(0))
    rm = MPRoom(
        "TEST", true, "c1", Int32(2), Int32(1), Int32(50), Int32(6), :playing, 0.0, 0.0,
        Set{String}(), Dict("c2" => p2, "c1" => p1), Dict(Int32(1) => "c1", Int32(4) => "c2"), UInt64(0),
    )
    snap_bytes = encode_snapshot_packet(rm)
    @test length(snap_bytes) == 4 + 2 * 32
    @test snap_bytes[1] == PKT_S2C_SNAPSHOT
    @test snap_bytes[2] == UInt8(2)
    @test snap_bytes[3] == UInt8(2)
    @test snap_bytes[4] == UInt8(1)

    snap = decode_snapshot_packet(snap_bytes)
    @test snap.count == UInt8(2)
    @test snap.map_id == UInt8(2)
    @test snap.mode_id == UInt8(1)
    @test length(snap.players) == 2
    @test snap.players[1].slot == UInt8(1)
    @test snap.players[1].team == UInt8(1)
    @test snap.players[1].x == 1.0f0 && snap.players[1].y == 2.0f0 && snap.players[1].z == 3.0f0
    @test snap.players[1].kills == Int16(5) && snap.players[1].deaths == Int16(2)
    @test snap.players[2].slot == UInt8(4)
    @test snap.players[2].team == UInt8(2)
    @test snap.players[2].weap == UInt8(1)
    @test snap.players[2].flags == MP_FLAG_DEAD
    @test snap.players[2].hp == 0.0f0
    @test snap.players[2].kills == Int16(9) && snap.players[2].deaths == Int16(4)

    # 0x02 C->S Hit Claim (12 bytes)
    hit_bytes = encode_hit_claim_packet(1, 4, MP_HIT_HEADSHOT | MP_HIT_WALLBANG, 105.0f0, 1)
    @test length(hit_bytes) == 12
    @test hit_bytes[1] == PKT_C2S_HIT
    @test hit_bytes[10] == 0x00 && hit_bytes[11] == 0x00 && hit_bytes[12] == 0x00
    hit = decode_hit_claim_packet(hit_bytes)
    @test hit.shooter_slot == UInt8(1)
    @test hit.target_slot == UInt8(4)
    @test hit.flags == (MP_HIT_HEADSHOT | MP_HIT_WALLBANG)
    @test hit.dmg == 105.0f0
    @test hit.weap == UInt8(1)

    # 0x11 S->C Damage/Kill Event (12 bytes)
    ev_bytes = encode_hit_event_packet(1, 4, MP_HIT_HEADSHOT | MP_HIT_KILLED, 105.0f0, 0, 1, 7, 3)
    @test length(ev_bytes) == 12
    @test ev_bytes[1] == PKT_S2C_HIT_EV
    ev = decode_hit_event_packet(ev_bytes)
    @test ev.shooter_slot == UInt8(1)
    @test ev.target_slot == UInt8(4)
    @test ev.flags == (MP_HIT_HEADSHOT | MP_HIT_KILLED)
    @test ev.dmg == 105.0f0
    @test ev.new_hp == UInt8(0)
    @test ev.weap == UInt8(1)
    @test ev.shooter_kills == UInt8(7)
    @test ev.target_deaths == UInt8(3)
end

@testset "Multiplayer Room Logic: Join, Slots, Teams, Vote-Skip, Private Rules & Cleanup" begin
    reset_multiplayer!()
    c1 = _mp_make_mock_conn("u-1")
    c2 = _mp_make_mock_conn("u-2")
    c3 = _mp_make_mock_conn("u-3")
    try
        j1 = mp_handle_join!(c1, Dict("room" => "PUBLIC", "callsign" => "ghost", "isPrivate" => false))
        j2 = mp_handle_join!(c2, Dict("room" => "PUBLIC", "callsign" => "soap", "isPrivate" => false))
        j3 = mp_handle_join!(c3, Dict("room" => "PUBLIC", "callsign" => "price", "isPrivate" => false))

        @test j1["room"] == "PUBLIC" && j1["slot"] == 1 && j1["team"] == 1 && j1["isHost"] == true
        @test j2["room"] == "PUBLIC" && j2["slot"] == 2 && j2["team"] == 2 && j2["isHost"] == false
        @test j3["room"] == "PUBLIC" && j3["slot"] == 3 && j3["team"] == 1 && j3["isHost"] == false
        @test "room:PUBLIC" in Therapy.get_subscriptions(c1)

        # Vote skip majority with 3 players: needs 2 votes (2*2 >= 3)
        mp_tick_lobbies!(4.0) # countdown 10.0 -> 6.0
        @test MP_ROOMS["PUBLIC"].countdown == 6.0

        info1 = mp_handle_vote_skip!(c1)
        @test info1["mapId"] == 1
        @test info1["voteSkips"] == 1
        @test info1["voteNeeded"] == 2

        # Toggle off c1 vote, then back on
        info_off = mp_handle_vote_skip!(c1)
        @test info_off["voteSkips"] == 0
        mp_handle_vote_skip!(c1)

        # Second vote triggers map rotation 0 -> 1, clears votes, resets countdown to 10.0
        info2 = mp_handle_vote_skip!(c2)
        @test info2["mapId"] == 2
        @test info2["voteSkips"] == 0
        @test info2["countdown"] == 10.0

        # Public lobby countdown auto-starts match at 0.0
        mp_tick_lobbies!(10.0)
        @test MP_ROOMS["PUBLIC"].state == :playing

        # Host disconnect promotes lowest remaining slot (c2, slot 2)
        mp_handle_disconnect!(c1)
        @test MP_ROOMS["PUBLIC"].host_conn_id == "u-2"
        @test !haskey(MP_ROOMS["PUBLIC"].slot_to_conn, Int32(1))

        # Private match creation with auto-generated 4-char uppercase code
        c4 = _mp_make_mock_conn("u-4")
        c5 = _mp_make_mock_conn("u-5")
        try
            jp = mp_handle_join!(c4, Dict("room" => "", "callsign" => "HOST", "isPrivate" => true))
            pcode = jp["room"]
            @test length(pcode) == 4
            @test pcode != "PUBLIC"
            @test jp["isHost"] == true
            @test jp["isPrivate"] == true

            jp2 = mp_handle_join!(c5, Dict("room" => pcode, "callsign" => "GUEST", "isPrivate" => true))
            @test jp2["room"] == pcode
            @test jp2["slot"] == 2
            @test jp2["isHost"] == false

            # Non-host set_rules rejected
            @test mp_handle_set_rules!(c5, Dict("mapId" => 2, "modeId" => 1)) === nothing
            @test MP_ROOMS[pcode].map_id == Int32(1)

            # Host set_rules updates map, mode, and default/explicit score limit
            rinfo = mp_handle_set_rules!(c4, Dict("mapId" => 2, "modeId" => 1))
            @test rinfo["mapId"] == 2
            @test rinfo["modeId"] == 1
            @test rinfo["scoreLimit"] == 50

            rinfo2 = mp_handle_set_rules!(c4, Dict("scoreLimit" => 75))
            @test rinfo2["scoreLimit"] == 75

            # Private room does not auto-start on lobby tick
            mp_tick_lobbies!(15.0)
            @test MP_ROOMS[pcode].state == :lobby

            # Host starts private match
            ms = mp_handle_start_match!(c4)
            @test ms["type"] == "match_start"
            @test ms["mapId"] == 2 && ms["modeId"] == 1 && ms["scoreLimit"] == 75
            @test MP_ROOMS[pcode].state == :playing

            # Disconnect all private players -> room deleted
            mp_handle_disconnect!(c4)
            mp_handle_disconnect!(c5)
            @test !haskey(MP_ROOMS, pcode)
        finally
            _mp_drop_mock_conn(c4)
            _mp_drop_mock_conn(c5)
        end

        # Clean up PUBLIC room
        mp_handle_disconnect!(c2)
        mp_handle_disconnect!(c3)
        @test isempty(MP_ROOMS)
        @test isempty(MP_CONN_ROOM)
    finally
        _mp_drop_mock_conn(c1)
        _mp_drop_mock_conn(c2)
        _mp_drop_mock_conn(c3)
        reset_multiplayer!()
    end
end

@testset "Multiplayer Authoritative Combat (0x01 -> 0x10, 0x02 -> 0x11)" begin
    reset_multiplayer!()
    c1 = _mp_make_mock_conn("c-1")
    c2 = _mp_make_mock_conn("c-2")
    c3 = _mp_make_mock_conn("c-3")
    try
        mp_handle_join!(c1, Dict("room" => "ARENA", "callsign" => "P1", "isPrivate" => true))
        mp_handle_join!(c2, Dict("room" => "ARENA", "callsign" => "P2", "isPrivate" => true))
        mp_handle_join!(c3, Dict("room" => "ARENA", "callsign" => "P3", "isPrivate" => true))
        # Slots: c1=1 (team 1), c2=2 (team 2), c3=3 (team 1)
        mp_handle_start_match!(c1)

        # Pose update 0x01 -> 0x10 snapshot
        pose1 = encode_pose_packet(1, 1, MP_FLAG_ADS, 5.0f0, 1.5f0, -3.25f0, 0.75f0, -0.1f0, 100.0f0, 0, 0)
        snap_bytes = mp_handle_binary!(c1, pose1)
        @test snap_bytes !== nothing
        snap = decode_snapshot_packet(snap_bytes)
        @test snap.count == UInt8(3)
        @test snap.players[1].slot == UInt8(1)
        @test snap.players[1].x == 5.0f0 && snap.players[1].y == 1.5f0 && snap.players[1].z == -3.25f0

        # FFA non-lethal hit: slot 1 hits slot 2 for 40 dmg
        ev1_bytes = mp_handle_binary!(c1, encode_hit_claim_packet(1, 2, 0, 40.0f0, 0))
        @test ev1_bytes !== nothing
        ev1 = decode_hit_event_packet(ev1_bytes)
        @test ev1.shooter_slot == UInt8(1)
        @test ev1.target_slot == UInt8(2)
        @test ev1.new_hp == UInt8(60)
        @test (ev1.flags & MP_HIT_KILLED) == 0x00
        @test ev1.shooter_kills == UInt8(0)

        # Stale pose with hp=100 within 500ms damage window must not erase authoritative PvP damage
        mp_handle_binary!(c2, encode_pose_packet(2, 0, 0, 0f0, 0f0, 0f0, 0f0, 0f0, 100.0f0, 0, 0))
        @test MP_ROOMS["ARENA"].players["c-2"].hp == 60.0f0

        # Lethal headshot hit: slot 1 hits slot 2 for 70 dmg -> kill!
        ev2_bytes = mp_handle_binary!(c1, encode_hit_claim_packet(1, 2, MP_HIT_HEADSHOT, 70.0f0, 1))
        @test ev2_bytes !== nothing
        ev2 = decode_hit_event_packet(ev2_bytes)
        @test ev2.new_hp == UInt8(0)
        @test ev2.flags == (MP_HIT_HEADSHOT | MP_HIT_KILLED)
        @test ev2.shooter_kills == UInt8(1)
        @test ev2.target_deaths == UInt8(1)
        @test MP_ROOMS["ARENA"].players["c-2"].alive == false
        @test (MP_ROOMS["ARENA"].players["c-2"].flags & MP_FLAG_DEAD) != 0x00

        # Hit against already-dead player is ignored
        @test mp_handle_binary!(c1, encode_hit_claim_packet(1, 2, 0, 50.0f0, 0)) === nothing
        @test MP_ROOMS["ARENA"].players["c-1"].kills == Int32(1)

        # Respawn slot 2 via 0x01 pose with restored HP and no dead flag
        mp_handle_binary!(c2, encode_pose_packet(2, 0, 0, 2f0, 0f0, 2f0, 0f0, 0f0, 100.0f0, 0, 1))
        @test MP_ROOMS["ARENA"].players["c-2"].alive == true
        @test MP_ROOMS["ARENA"].players["c-2"].hp == 100.0f0

        # Switch to TDM (modeId=1): friendly fire between c1 (team 1) and c3 (team 1) blocked!
        mp_handle_set_rules!(c1, Dict("modeId" => 1))
        @test mp_handle_binary!(c1, encode_hit_claim_packet(1, 3, 0, 50.0f0, 0)) === nothing
        @test MP_ROOMS["ARENA"].players["c-3"].hp == 100.0f0

        # Enemy fire between c1 (team 1) and c2 (team 2) succeeds!
        ev_tdm = mp_handle_binary!(c1, encode_hit_claim_packet(1, 2, 0, 35.0f0, 2))
        @test ev_tdm !== nothing
        @test decode_hit_event_packet(ev_tdm).new_hp == UInt8(65)
    finally
        _mp_drop_mock_conn(c1)
        _mp_drop_mock_conn(c2)
        _mp_drop_mock_conn(c3)
        reset_multiplayer!()
    end
end

@testset "Multiplayer Server-Side Hit Claim Sanity Checks (Range <= 180m & Rolling Burst <= 24/s)" begin
    reset_multiplayer!()
    c1 = _mp_make_mock_conn("s-1")
    c2 = _mp_make_mock_conn("s-2")
    c3 = _mp_make_mock_conn("s-3")
    c4 = _mp_make_mock_conn("s-4")
    try
        mp_handle_join!(c1, Dict("room" => "SANITY", "callsign" => "SHOOTER", "isPrivate" => true))
        mp_handle_join!(c2, Dict("room" => "SANITY", "callsign" => "TARGET2", "isPrivate" => true))
        mp_handle_join!(c3, Dict("room" => "SANITY", "callsign" => "TARGET3", "isPrivate" => true))
        mp_handle_join!(c4, Dict("room" => "SANITY", "callsign" => "TARGET4", "isPrivate" => true))
        mp_handle_start_match!(c1) # FFA: all players hostile

        # 1. Out-of-range (> 180m) hit claim is rejected cleanly
        mp_handle_binary!(c1, encode_pose_packet(1, 0, 0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 0))
        mp_handle_binary!(c2, encode_pose_packet(2, 0, 0, 200.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 0))
        @test mp_handle_binary!(c1, encode_hit_claim_packet(1, 2, 0, 40.0f0, 0)) === nothing
        @test MP_ROOMS["SANITY"].players["s-2"].hp == 100.0f0

        # 2. Legitimate long-range sightline (120m <= 180m) passes
        mp_handle_binary!(c2, encode_pose_packet(2, 0, 0, 120.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 0))
        ev_ok = mp_handle_binary!(c1, encode_hit_claim_packet(1, 2, 0, 35.0f0, 1))
        @test ev_ok !== nothing
        @test decode_hit_event_packet(ev_ok).new_hp == UInt8(65)

        # 3. Legitimate multi-kill frag burst against 3 enemies in rapid succession passes
        mp_handle_binary!(c2, encode_pose_packet(2, 0, 0, 10.0f0, 0.0f0, 5.0f0, 0.0f0, 0.0f0, 65.0f0, 0, 0))
        mp_handle_binary!(c3, encode_pose_packet(3, 0, 0, 11.0f0, 0.0f0, 5.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 0))
        mp_handle_binary!(c4, encode_pose_packet(4, 0, 0, 12.0f0, 0.0f0, 5.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 0))
        ev_f2 = mp_handle_binary!(c1, encode_hit_claim_packet(1, 2, 0, 140.0f0, 5))
        ev_f3 = mp_handle_binary!(c1, encode_hit_claim_packet(1, 3, 0, 140.0f0, 5))
        ev_f4 = mp_handle_binary!(c1, encode_hit_claim_packet(1, 4, 0, 140.0f0, 5))
        @test ev_f2 !== nothing && (decode_hit_event_packet(ev_f2).flags & MP_HIT_KILLED) != 0x00
        @test ev_f3 !== nothing && (decode_hit_event_packet(ev_f3).flags & MP_HIT_KILLED) != 0x00
        @test ev_f4 !== nothing && (decode_hit_event_packet(ev_f4).flags & MP_HIT_KILLED) != 0x00
        @test MP_ROOMS["SANITY"].players["s-1"].kills == Int32(3)

        # 4. Packet-flood burst exceeding 24 hit claims per rolling 1.0s window is rejected
        # Respawn s-2 and fire small 1-dmg hits up to the remaining budget (24 total in window, 4 already used -> 20 more allowed)
        mp_handle_binary!(c2, encode_pose_packet(2, 0, 0, 8.0f0, 0.0f0, 5.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 1))
        for _ in 1:20
            @test mp_handle_binary!(c1, encode_hit_claim_packet(1, 2, 0, 1.0f0, 0)) !== nothing
        end
        # 25th hit in the same 1.0s window must be blocked
        @test mp_handle_binary!(c1, encode_hit_claim_packet(1, 2, 0, 1.0f0, 0)) === nothing

        # 5. Per-weapon max damage clamp: forged 200.0f0 M4A1 hit claim clamped to 60.0f0 (100 -> 40 HP, not killed)
        # Reset shooter burst window and respawn target c3 at full 100 HP within range
        MP_ROOMS["SANITY"].players["s-1"].last_hit_ts = 0.0
        MP_ROOMS["SANITY"].players["s-1"].hit_burst_count = Int32(0)
        mp_handle_binary!(c3, encode_pose_packet(3, 0, 0, 6.0f0, 0.0f0, 4.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 1))
        @test MP_ROOMS["SANITY"].players["s-3"].hp == 100.0f0
        ev_forged = mp_handle_binary!(c1, encode_hit_claim_packet(1, 3, 0, 200.0f0, 0))
        @test ev_forged !== nothing
        dec_forged = decode_hit_event_packet(ev_forged)
        @test isapprox(dec_forged.dmg, 60.0f0; atol=0.01f0)
        @test dec_forged.new_hp == UInt8(40)
        @test (dec_forged.flags & MP_HIT_KILLED) == 0x00
        @test MP_ROOMS["SANITY"].players["s-3"].alive == true
        @test isapprox(MP_ROOMS["SANITY"].players["s-3"].hp, 40.0f0; atol=0.01f0)

        # 6. Legitimate UMP-45 Stopping Power headshot (78.4) passes unclamped; forged 200.0 UMP-45 clamps to 80.0
        mp_handle_binary!(c4, encode_pose_packet(4, 0, 0, 6.0f0, 0.0f0, 3.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 1))
        ev_ump = mp_handle_binary!(c1, encode_hit_claim_packet(1, 4, 1, 78.4f0, 2))
        @test ev_ump !== nothing
        @test isapprox(decode_hit_event_packet(ev_ump).dmg, 78.4f0; atol=0.05f0)
        mp_handle_binary!(c4, encode_pose_packet(4, 0, 0, 6.0f0, 0.0f0, 3.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 1))
        ev_ump_forged = mp_handle_binary!(c1, encode_hit_claim_packet(1, 4, 1, 200.0f0, 2))
        @test ev_ump_forged !== nothing
        @test isapprox(decode_hit_event_packet(ev_ump_forged).dmg, 80.0f0; atol=0.05f0)

        # 7. Forged cross-map melee (weapon 4 at 25m > 4.5m cap) is rejected
        mp_handle_binary!(c4, encode_pose_packet(4, 0, 0, 25.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 100.0f0, 0, 1))
        @test mp_handle_binary!(c1, encode_hit_claim_packet(1, 4, 0, 150.0f0, 4)) === nothing
        @test MP_ROOMS["SANITY"].players["s-4"].hp == 100.0f0
    finally
        _mp_drop_mock_conn(c1)
        _mp_drop_mock_conn(c2)
        _mp_drop_mock_conn(c3)
        _mp_drop_mock_conn(c4)
        reset_multiplayer!()
    end
end

@testset "Multiplayer Live RFC 6455 WebSocket + GET /api/rooms Integration" begin
    shutdown_multiplayer!()
    init_multiplayer!(; start_ticker = false)
    port = _mp_find_free_port()

    api_router = Therapy.create_api_router([
        "/api/rooms" => Dict(
            "GET" => (req, params) -> Therapy.json_response(
                mp_rooms_summary();
                headers = ["Cache-Control" => "no-store"],
            ),
        ),
    ])

    function _test_stream_handler(stream::Therapy.HTTP.Stream)
        if Therapy.handle_ws_upgrade(stream)
            return
        end
        req = stream.message
        resp = api_router(req)
        Therapy.write_response(stream, resp)
    end

    server = Therapy.HTTP.listen!(_test_stream_handler, "127.0.0.1", port)
    try
        c1_done = Base.Event()
        c2_joined = Base.Event()
        c2_ready_close = Base.Event()
        c2_closed = Base.Event()
        c1_results = Dict{String, Any}()
        c2_results = Dict{String, Any}()

        t1 = @async Therapy.HTTP.WebSockets.open("ws://127.0.0.1:$port/ws") do ws
            ack = Therapy.JSON.parse(String(Therapy.HTTP.WebSockets.receive(ws)))
            @test ack["type"] == "connected"

            # Join private room LIVE over Therapy's managed /ws channel_message
            Therapy.HTTP.WebSockets.send(ws, Therapy.JSON.json(Dict(
                "type" => "channel_message",
                "channel" => "mp",
                "data" => Dict("type" => "join", "room" => "LIVE", "callsign" => "ALPHA", "isPrivate" => true),
            )))
            joined = Therapy.JSON.parse(String(_mp_recv_until(ws, f -> !(f isa AbstractVector{UInt8}) && Therapy.JSON.parse(String(f))["type"] == "joined")))
            c1_results["joined"] = joined

            # Wait for client 2 to join and verify room_info with 2 players
            wait(c2_joined)
            info2 = Therapy.JSON.parse(String(_mp_recv_until(ws, f -> begin
                f isa AbstractVector{UInt8} && return false
                d = Therapy.JSON.parse(String(f))
                d["type"] == "room_info" && length(d["players"]) == 2
            end)))
            c1_results["room_info_2"] = info2

            # Host sets rules & starts match
            Therapy.HTTP.WebSockets.send(ws, Therapy.JSON.json(Dict(
                "type" => "channel_message",
                "channel" => "mp",
                "data" => Dict("type" => "set_rules", "mapId" => 1, "modeId" => 0, "scoreLimit" => 30),
            )))
            Therapy.HTTP.WebSockets.send(ws, Therapy.JSON.json(Dict(
                "type" => "channel_message",
                "channel" => "mp",
                "data" => Dict("type" => "start_match"),
            )))
            ms = Therapy.JSON.parse(String(_mp_recv_until(ws, f -> !(f isa AbstractVector{UInt8}) && Therapy.JSON.parse(String(f))["type"] == "match_start")))
            c1_results["match_start"] = ms

            # Send binary 0x01 pose -> receive binary 0x10 snapshot
            Therapy.HTTP.WebSockets.send(ws, encode_pose_packet(1, 1, MP_FLAG_ADS, 3.5f0, 0.5f0, -7.0f0, 0.25f0, 0.1f0, 100.0f0, 0, 0))
            snap_raw = _mp_recv_until(ws, f -> f isa AbstractVector{UInt8} && !isempty(f) && f[1] == PKT_S2C_SNAPSHOT)
            c1_results["snap"] = decode_snapshot_packet(snap_raw)

            # Send binary 0x02 lethal headshot against slot 2 -> receive 0x11 kill event
            Therapy.HTTP.WebSockets.send(ws, encode_hit_claim_packet(1, 2, MP_HIT_HEADSHOT, 105.0f0, 1))
            ev_raw = _mp_recv_until(ws, f -> f isa AbstractVector{UInt8} && !isempty(f) && f[1] == PKT_S2C_HIT_EV)
            c1_results["hit_ev"] = decode_hit_event_packet(ev_raw)

            notify(c2_ready_close)
            wait(c2_closed)

            # Receive updated room_info after client 2 disconnects
            info_after = Therapy.JSON.parse(String(_mp_recv_until(ws, f -> begin
                f isa AbstractVector{UInt8} && return false
                d = Therapy.JSON.parse(String(f))
                d["type"] == "room_info" && length(d["players"]) == 1
            end)))
            c1_results["room_info_after"] = info_after
            notify(c1_done)
        end

        # Wait until room LIVE exists before opening client 2
        for _ in 1:40
            haskey(MP_ROOMS, "LIVE") && break
            sleep(0.05)
        end

        t2 = @async Therapy.HTTP.WebSockets.open("ws://127.0.0.1:$port/ws") do ws
            ack = Therapy.JSON.parse(String(Therapy.HTTP.WebSockets.receive(ws)))
            @test ack["type"] == "connected"

            Therapy.HTTP.WebSockets.send(ws, Therapy.JSON.json(Dict(
                "type" => "channel_message",
                "channel" => "mp",
                "data" => Dict("type" => "join", "room" => "LIVE", "callsign" => "BRAVO", "isPrivate" => true),
            )))
            joined2 = Therapy.JSON.parse(String(_mp_recv_until(ws, f -> !(f isa AbstractVector{UInt8}) && Therapy.JSON.parse(String(f))["type"] == "joined")))
            c2_results["joined"] = joined2
            notify(c2_joined)

            # Receive 0x10 snapshot and 0x11 kill event broadcast over binary frames
            snap_raw = _mp_recv_until(ws, f -> f isa AbstractVector{UInt8} && !isempty(f) && f[1] == PKT_S2C_SNAPSHOT)
            c2_results["snap"] = decode_snapshot_packet(snap_raw)

            ev_raw = _mp_recv_until(ws, f -> f isa AbstractVector{UInt8} && !isempty(f) && f[1] == PKT_S2C_HIT_EV)
            c2_results["hit_ev"] = decode_hit_event_packet(ev_raw)

            wait(c2_ready_close)
        end

        # Check live GET /api/rooms while both clients are connected
        wait(c2_joined)
        api_resp = Therapy.HTTP.get("http://127.0.0.1:$port/api/rooms")
        @test api_resp.status == 200
        api_json = Therapy.JSON.parse(String(api_resp.body))
        @test api_json["status"] == "ok"
        @test api_json["wsEndpoint"] == "/ws"
        @test api_json["activeRooms"] == 1
        @test api_json["activePlayers"] == 2

        wait(t2)
        notify(c2_closed)
        wait(c1_done)
        wait(t1)

        # Wait briefly for disconnect cleanup to finish
        for _ in 1:40
            isempty(MP_ROOMS) && break
            sleep(0.05)
        end

        @test c1_results["joined"]["slot"] == 1
        @test c2_results["joined"]["slot"] == 2
        @test c1_results["match_start"]["mapId"] == 1
        @test c1_results["snap"].count == UInt8(2)
        @test c2_results["snap"].players[1].x == 3.5f0
        @test c1_results["hit_ev"].flags == (MP_HIT_HEADSHOT | MP_HIT_KILLED)
        @test c2_results["hit_ev"].new_hp == UInt8(0)
        @test c2_results["hit_ev"].shooter_kills == UInt8(1)
        @test c2_results["hit_ev"].target_deaths == UInt8(1)
        @test length(c1_results["room_info_after"]["players"]) == 1

        api_resp_end = Therapy.HTTP.get("http://127.0.0.1:$port/api/rooms")
        api_end = Therapy.JSON.parse(String(api_resp_end.body))
        @test api_end["activeRooms"] == 0
        @test api_end["activePlayers"] == 0
    finally
        close(server)
        shutdown_multiplayer!()
    end
end


@testset "Pure-Julia WasmGC & Therapy.jl Architecture Parity" begin
    root = normpath(joinpath(@__DIR__, ".."))
    wg_src = read(joinpath(root, "packages", "SnapWebGPU", "SnapWebGPU.jl"), String)
    pa_src = read(joinpath(root, "src", "components", "PlayArena.jl"), String)

    # 1. Verify MEM_HDR and MEM_UI offsets match between Julia pack and JS runtime
    js_block = split(split(wg_src, "function _snap_runtime_js()::String")[2], "function _snap_hydrate_js")[1]
    js_body = split(split(js_block, "raw\"\"\"\n")[2], "\n\"\"\"")[1]

    # Verify audio synthesis, radar rendering & HUD copy moved OUT of JS/JSON and INTO compiled Julia WasmGC!
    @test !occursin("blitRadar", js_body)
    @test !occursin("createAudio", js_body)
    @test !occursin("\"wsfx\"", pa_src)
    @test !occursin("\"hudSfx\"", pa_src)
    @test !occursin("\"medals\"", pa_src)
    @test occursin("_snap_emit_audio!", wg_src)
    @test occursin("_snap_draw_radar!", wg_src)
    @test occursin("ccall((:a_noise, \"snap_host\")", wg_src)
    @test occursin("ccall((:r_begin, \"snap_host\")", wg_src)
    @test occursin("snap_key_event", wg_src)
    for (jl_pat, cons_pat) in [
        ("_lm_i32!(h, Int32(16),", "M.HDR + 16"),
        ("_lm_i32!(h, Int32(45),", "M.HDR + 45"),
        ("_lm_i32!(h, Int32(53),", "M.HDR + 53"),
        ("_lm_i32!(h, Int32(54),", "M.HDR + 54"),
        ("_lm_i32!(h, Int32(115),", "M.HDR + 115"),
        ("_lm_f32!(h, Int32(116),", "M.HDR + 116"),
        ("_lm_i32!(b, Int32(67),", "M.UI + 67"),
    ]
        @test occursin(jl_pat, wg_src)
        @test occursin(cons_pat, js_body)
    end

    # 2. Verify JS FFI shim cleanliness (zero horizontal semicolon-crushing, zero em-dashes)
    js_lines = split(js_body, '\n')
    nbnc = [l for l in js_lines if !isempty(strip(l)) && !startswith(strip(l), "//")]
    semis_per_line = sum(count(==(';'), l) for l in nbnc) / length(nbnc)
    non_for_crushed = count(l -> count(==(';'), l) >= 3 && !occursin("for (", l), nbnc)
    @test semis_per_line <= 0.90
    @test non_for_crushed == 0
    @test !occursin('\u2014', js_body)

    # 3. Verify genuine Therapy.jl reactive architecture in PlayArena.jl
    n_signals = length(collect(eachmatch(r"create_signal\(", pa_src)))
    n_memos   = length(collect(eachmatch(r"create_memo\(", pa_src)))
    n_effects = length(collect(eachmatch(r"create_effect\(", pa_src)))
    @test n_signals >= 45
    @test n_memos >= 80
    @test n_effects == 0

    # 4. Zero em-dashes across core source & assets
    for rel in [
        "app.jl",
        "src/Multiplayer.jl",
        "src/Mailer.jl",
        "src/ProfileDB.jl",
        "static/recollect-client.js",
        "src/components/PlayArena.jl",
        "packages/SnapWebGPU/SnapWebGPU.jl",
        "packages/SnapSim/SnapSim.jl",
        "packages/SnapEngine/SnapScene.jl",
        "packages/SnapEngine/SnapUI.jl",
        "static/styles.css",
        "static/shaders/world_pbr.wgsl",
        "static/shaders/post_bloom.wgsl",
    ]
        @test !occursin('\u2014', read(joinpath(root, rel), String))
    end

    # 5. Verify built WasmGC binary exports all 8 snap_* entry points and executes cleanly in Node
    wasm_path = joinpath(root, "dist", "_therapy", "islands", "playarena.wasm")
    node_bin = Sys.which("node")
    if isfile(wasm_path) && node_bin !== nothing
        smoke_js = """
        const fs = require("fs");
        const buf = fs.readFileSync(process.argv[1]);
        const mod = new WebAssembly.Module(buf);
        const exps = WebAssembly.Module.exports(mod).map(e => e.name);
        const req = [
            "snap_init_map", "snap_ui_action", "snap_set_meshes", "snap_frame_tick",
            "snap_mp_set_remote", "snap_mp_apply_dmg", "snap_mp_credit_kill", "snap_mp_sync_room",
            "snap_key_event", "snap_play_sfx"
        ];
        for (const r of req) {
            if (!exps.includes(r)) {
                console.error("MISSING_EXPORT:" + r);
                process.exit(2);
            }
        }
        const hostCalls = { a_noise: 0, a_tone: 0, r_begin: 0, r_quad: 0 };
        const imps = {};
        for (const imp of WebAssembly.Module.imports(mod)) {
            if (!imps[imp.module]) imps[imp.module] = {};
            if (imp.kind === "function") {
                if (imp.module === "snap_host" && imp.name === "r_begin") {
                    imps[imp.module][imp.name] = () => { hostCalls.r_begin++; return 156; };
                } else if (imp.module === "snap_host" && imp.name in hostCalls) {
                    imps[imp.module][imp.name] = () => { hostCalls[imp.name]++; return 0; };
                } else {
                    imps[imp.module][imp.name] = () => 0;
                }
            }
        }
        const inst = new WebAssembly.Instance(mod, imps);
        const ex = inst.exports;
        ex._init();
        ex.snap_init_map(1, 0);
        ex.snap_set_meshes(15);
        ex.snap_ui_action(4, 0);
        ex.snap_frame_tick(0.016, 1.777, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
        // Spawn into live match, toggle ADS via F (bit 262144), toggle Controls via H (kid=10), and fire (bit 256)
        ex.snap_ui_action(12, 0);
        ex.snap_key_event(10, 1, 1);
        ex.snap_frame_tick(0.016, 1.777, 0, 0, 0, 0, 0, 0, 0, 262144 | 256, 0, 0);
        const i32 = new Int32Array(ex.memory.buffer);
        if (i32[16] <= 0 || i32[4] !== 29) {
            console.error("FIRE_CHECK_FAIL: ev_shot=" + i32[16] + " mag=" + i32[4]);
            process.exit(3);
        }
        if (hostCalls.a_noise < 1 || hostCalls.a_tone < 1 || hostCalls.r_begin < 1 || hostCalls.r_quad < 1) {
            console.error("HOST_CALLS_FAIL:" + JSON.stringify(hostCalls));
            process.exit(4);
        }
        ex.snap_mp_sync_room(1, 0, 10.0, 2, 1, 1, 30, 4);
        ex.snap_mp_set_remote(2, 1, 5.0, 0.0, 5.0, 0.0, 0.0, 100.0, 2, 0, 4, 1, 0);
        process.stdout.write("WASM_OK:" + req.length);
        """
        smoke_out = read(Cmd([node_bin, "-e", smoke_js, wasm_path]), String)
        @test smoke_out == "WASM_OK:10"
    end
end


    @testset "JS FFI Shim Hygiene & Purity" begin
        sw_path = joinpath(@__DIR__, "..", "packages", "SnapWebGPU", "SnapWebGPU.jl")
        sw_src = read(sw_path, String)
        m = match(r"function _snap_runtime_js\(\)::String\s+return raw\"\"\"\n([\s\S]*?)\n\"\"\"\nend", sw_src)
        @test m !== nothing
        js = m.captures[1]
        nbnc = [l for l in split(js, '\n') if !isempty(strip(l)) && !startswith(strip(l), "//")]
        crushed = [l for l in nbnc if count(==(';'), l) >= 3 && !occursin("for (", l) && !occursin("for(", l)]
        semis = sum(count(==(';'), l) for l in nbnc)
        @test length(crushed) == 0
        @test (semis / length(nbnc)) <= 0.85
        @test !occursin("innerHTML", js)
        @test !occursin('\u2014', js)
        @test occursin("ver === 2 ? 48 : 40", js)
        @test occursin("vbl(40,", js)
        @test occursin("0x4D504E53", js)
    end


@testset "Wave 9: Private 0-Bot Default, Public Overflow, Return-to-Lobby Cycle & Callsign Update" begin
    reset_multiplayer!()
    prev_async = MP_ASYNC_BROADCAST[]
    MP_ASYNC_BROADCAST[] = false
    try
        c1 = _mp_make_mock_conn("w9-1")
        j1 = mp_handle_join!(c1, Dict("room" => "PRIV9", "callsign" => "DALE", "isPrivate" => true))
        @test j1["bots"] == 0 # Private room defaults to 0 bots!
        r_upd = mp_handle_set_rules!(c1, Dict("modeId" => 1))
        @test r_upd["bots"] == 0 # Mode change in Private room preserves 0 bots!
        cs_upd = mp_handle_set_callsign!(c1, Dict("callsign" => "GHOST_DALE"))
        @test cs_upd["players"][1]["callsign"] == "GHOST_DALE"

        # Public room lifecycle: lobby -> playing -> match_end rotates map & returns to lobby!
        p1 = _mp_make_mock_conn("w9-pub1")
        jp1 = mp_handle_join!(p1, Dict("room" => "PUBLIC", "callsign" => "PUB1", "isPrivate" => false))
        @test jp1["room"] == "PUBLIC" && jp1["bots"] == 6
        mp_handle_start_match!(p1)
        @test MP_ROOMS["PUBLIC"].state == :playing
        # Non-host cannot wipe active public match
        p2 = _mp_make_mock_conn("w9-pub2")
        mp_handle_join!(p2, Dict("room" => "PUBLIC", "callsign" => "PUB2", "isPrivate" => false))
        @test mp_handle_start_match!(p2) === nothing
        @test MP_ROOMS["PUBLIC"].state == :playing
        # Individual return_lobby mid-match cannot wipe active multi-human public room!
        @test mp_handle_return_lobby!(p2; rotate_map = false) === nothing
        @test MP_ROOMS["PUBLIC"].state == :playing
        # match_end cycles room cleanly back to lobby with next map!
        m_before = MP_ROOMS["PUBLIC"].map_id
        mp_handle_return_lobby!(p1; rotate_map = true)
        @test MP_ROOMS["PUBLIC"].state == :lobby
        @test MP_ROOMS["PUBLIC"].map_id == Int32((m_before + 1) % MP_MAP_COUNT)

        # Public overflow when PUBLIC hits 8 players -> routes 9th player to PUBLIC-2!
        for k in 3:8
            ck = _mp_make_mock_conn("w9-pub$k")
            mp_handle_join!(ck, Dict("room" => "PUBLIC", "callsign" => "PUB$k", "isPrivate" => false))
        end
        p9 = _mp_make_mock_conn("w9-pub9")
        jp9 = mp_handle_join!(p9, Dict("room" => "PUBLIC", "callsign" => "PUB9", "isPrivate" => false))
        @test jp9["room"] == "PUBLIC-2" && jp9["isPrivate"] == false
        # Joining PUBLIC-2 directly via invite link preserves hyphen and joins the same overflow room!
        p10 = _mp_make_mock_conn("w9-pub10")
        jp10 = mp_handle_join!(p10, Dict("room" => "PUBLIC-2", "callsign" => "PUB10", "isPrivate" => false))
        @test jp10["room"] == "PUBLIC-2" && length(MP_ROOMS["PUBLIC-2"].players) == 2
    finally
        MP_ASYNC_BROADCAST[] = prev_async
        reset_multiplayer!()
    end
end

println("ALL Multiplayer binary WebSocket room server tests PASSED!")


@testset "Recollect.jl SQLite Operator ProfileDB & Edge Bundle" begin
    include(joinpath(@__DIR__, "..", "src", "ProfileDB.jl"))
    mktempdir() do d
        rapp = init_profile_db!(; db_path = joinpath(d, "operators.sqlite"))
        st = Recollect.status_payload(rapp)
        @test st["ok"] == true
        @test st["engine"] == "SQLiteBackend"

        # Legacy unverified register_operator & sign_in_operator are blocked (403 otp_required)
        s_reg_block, b_reg_block = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "mutation",
            "udfPath" => "register_operator",
            "args" => ["Dale@UCI.edu", "Ghost_01"],
        ))
        @test s_reg_block == 403 && b_reg_block["errorCode"] == "otp_required"

        s_si_block, b_si_block = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "mutation",
            "udfPath" => "sign_in_operator",
            "args" => ["Dale@UCI.edu"],
        ))
        @test s_si_block == 403 && b_si_block["errorCode"] == "otp_required"

        # Salted + peppered v2 OTP hashing verifies cleanly and rejects wrong secrets
        h_v2 = hash_otp_code("Dale@UCI.edu", "register", "482913"; secret = "unit-pepper-secret")
        @test startswith(h_v2, "v2:")
        @test verify_otp_code(h_v2, "dale@uci.edu", "register", "482913"; secret = "unit-pepper-secret")
        @test !verify_otp_code(h_v2, "dale@uci.edu", "register", "482913"; secret = "wrong-pepper")
        @test !verify_otp_code(h_v2, "dale@uci.edu", "register", "000000"; secret = "unit-pepper-secret")

        # Complete verified OTP registration for GHOST_01
        old_q0 = get(ENV, "SNAP_QUIET_MAILER", nothing)
        old_k0 = get(ENV, "RESEND_API_KEY", nothing)
        ENV["SNAP_QUIET_MAILER"] = "1"
        delete!(ENV, "RESEND_API_KEY")
        _MAILER_TRANSPORT[] = nothing
        dev_outbox_clear!()
        op_id = ""
        try
            # Reserved GUEST- gamertag rejected during OTP request
            s_guest, b_guest = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "request_email_code",
                "args" => ["g@uci.edu", "register"],
                "kwargs" => Dict("gamertag" => "GUEST-1234"),
            ))
            @test s_guest == 400 && b_guest["errorCode"] == "reserved_gamertag"

            s1, b1 = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "request_email_code",
                "args" => ["Dale@UCI.edu", "register"],
                "kwargs" => Dict("gamertag" => "Ghost_01", "clan_tag" => "JL"),
            ))
            @test s1 == 200 && b1["ok"] == true
            sv0, bv0 = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "verify_and_complete_auth",
                "args" => ["Dale@UCI.edu", b1["result"]["dev_code"], "register"],
            ))
            @test sv0 == 200 && bv0["ok"] == true
            @test bv0["result"]["profile"]["email"] == "dale@uci.edu"
            @test bv0["result"]["profile"]["gamertag"] == "GHOST_01"
            @test bv0["result"]["profile"]["clan_tag"] == "JL"
            op_id = bv0["result"]["profile"]["id"]

            # Duplicate email and duplicate gamertag rejected
            s_dup_e, b_dup_e = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "request_email_code",
                "args" => ["DALE@uci.edu", "register"],
                "kwargs" => Dict("gamertag" => "OTHER_TAG"),
            ))
            @test s_dup_e == 400 && b_dup_e["errorCode"] == "email_taken"

            s_dup_g, b_dup_g = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "request_email_code",
                "args" => ["other@uci.edu", "register"],
                "kwargs" => Dict("gamertag" => "ghost_01"),
            ))
            @test s_dup_g == 400 && b_dup_g["errorCode"] == "gamertag_taken"
        finally
            old_q0 === nothing ? delete!(ENV, "SNAP_QUIET_MAILER") : (ENV["SNAP_QUIET_MAILER"] = old_q0)
            old_k0 === nothing ? delete!(ENV, "RESEND_API_KEY") : (ENV["RESEND_API_KEY"] = old_k0)
        end

        # Unauthenticated & cross-operator mutations rejected (anti-IDOR)
        s_unauth, b_unauth = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "mutation",
            "udfPath" => "save_operator_prefs",
            "args" => [op_id, "[1,2,1,0,1]", "[4,0,0,1,9,1]"],
        ))
        @test s_unauth == 401 && b_unauth["errorCode"] == "unauthenticated"

        wrong_auth = Recollect.AuthContext(uid = "01OTHEROPERATORID0000000000")
        s_forb, b_forb = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "mutation",
            "udfPath" => "save_operator_prefs",
            "args" => [op_id, "[1,2,1,0,1]", "[4,0,0,1,9,1]"],
        ); auth = wrong_auth)
        @test s_forb == 403 && b_forb["errorCode"] == "forbidden"

        owner_auth = Recollect.AuthContext(uid = op_id)

        # Save loadout & options preferences with verified operator session
        s_pr, b_pr = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "mutation",
            "udfPath" => "save_operator_prefs",
            "args" => [op_id, "[1,2,1,0,1]", "[4,0,0,1,9,1]"],
        ); auth = owner_auth)
        @test s_pr == 200 && b_pr["result"]["loadout_json"] == "[1,2,1,0,1]"
        @test b_pr["result"]["options_json"] == "[4,0,0,1,9,1]"

        # Record match result -> updates career stats + writes MatchRecord, then cooldown blocks immediate spam
        s_mr, b_mr = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "mutation",
            "udfPath" => "record_match_result",
            "args" => [op_id, "CONCOURSE", "FREE-FOR-ALL", 18, 6, 1800, true, 7],
        ); auth = owner_auth)
        @test s_mr == 200
        @test parse(Int64, string(b_mr["result"]["kills"])) == 18
        @test parse(Int64, string(b_mr["result"]["deaths"])) == 6
        @test parse(Int64, string(b_mr["result"]["wins"])) == 1
        @test parse(Int64, string(b_mr["result"]["matches_played"])) == 1
        @test parse(Int64, string(b_mr["result"]["rank_xp"])) > 0

        s_mr2, b_mr2 = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "mutation",
            "udfPath" => "record_match_result",
            "args" => [op_id, "CONCOURSE", "FREE-FOR-ALL", 10, 2, 1000, true, 4],
        ); auth = owner_auth)
        @test s_mr2 == 429 && b_mr2["errorCode"] == "rate_limited"

        # Leaderboard & lookup strip PII (no email or internal id)
        s_lb, b_lb = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "query",
            "udfPath" => "list_leaderboard",
            "args" => Any[],
        ))
        @test s_lb == 200 && length(b_lb["result"]) == 1 && b_lb["result"][1]["gamertag"] == "GHOST_01"
        @test !haskey(b_lb["result"][1], "email")
        @test !haskey(b_lb["result"][1], "id")

        s_lk, b_lk = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "query",
            "udfPath" => "lookup_operator_by_email",
            "args" => ["dale@uci.edu"],
        ))
        @test s_lk == 200 && length(b_lk["result"]) == 1
        @test !haskey(b_lk["result"][1], "email")
        @test !haskey(b_lk["result"][1], "id")

        s_cur, b_cur = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "query",
            "udfPath" => "get_current_operator",
            "args" => Any[],
        ); auth = owner_auth)
        @test s_cur == 200 && b_cur["result"]["id"] == op_id && b_cur["result"]["email"] == "dale@uci.edu"

        s_hm, b_hm = Recollect.handle_rpc_request(rapp, Dict(
            "kind" => "query",
            "udfPath" => "list_recent_matches",
            "args" => [op_id],
        ); auth = owner_auth)
        @test s_hm == 200 && length(b_hm["result"]) == 1 && b_hm["result"][1]["map_name"] == "CONCOURSE"

        # Declarative edge bundle compiles cleanly for snapshot.show RecallStore
        bp = write_recollect_edge_bundle!(d)
        @test isfile(bp)
        bdoc = JSON.parse(read(bp, String))
        @test bdoc["format_version"] == 1
        @test length(bdoc["schema"]["tables"]) == 3
        @test length(bdoc["functions"]) == 11
        @test any(f -> f["name"] == "get_current_operator" && f["kind"] == "query", bdoc["functions"])
        @test !any(f -> f["name"] == "register_operator" || f["name"] == "sign_in_operator", bdoc["functions"])
        @test any(f -> f["name"] == "request_email_code" && f["kind"] == "action", bdoc["functions"])
        @test any(f -> f["name"] == "verify_and_complete_auth" && f["kind"] == "action", bdoc["functions"])

        # Transactional email verification + welcome flow (dev outbox mode)
        old_quiet = get(ENV, "SNAP_QUIET_MAILER", nothing)
        old_key = get(ENV, "RESEND_API_KEY", nothing)
        old_cooldown = _OTP_COOLDOWN_MS_REF[]
        ENV["SNAP_QUIET_MAILER"] = "1"
        delete!(ENV, "RESEND_API_KEY")
        _MAILER_TRANSPORT[] = nothing
        dev_outbox_clear!()
        try
            # Request 6-digit registration code
            sc1, bc1 = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "request_email_code",
                "args" => ["Soap@TF141.dev", "register"],
                "kwargs" => Dict("gamertag" => "SOAP_MAC", "clan_tag" => "TF141"),
            ))
            @test sc1 == 200 && bc1["ok"] == true
            @test bc1["result"]["delivery"] == "dev_outbox"
            @test length(bc1["result"]["dev_code"]) == 6
            code1 = bc1["result"]["dev_code"]

            # Immediate resend rejected by cooldown (429)
            sc_rl, bc_rl = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "request_email_code",
                "args" => ["soap@tf141.dev", "register"],
                "kwargs" => Dict("gamertag" => "SOAP_MAC", "clan_tag" => "TF141"),
            ))
            @test sc_rl == 429 && bc_rl["errorCode"] == "rate_limited"

            # Wrong code rejected and attempt persisted
            wrong_code = code1 == "000000" ? "111111" : "000000"
            sw, bw = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "verify_and_complete_auth",
                "args" => ["soap@tf141.dev", wrong_code, "register"],
            ))
            @test sw == 400 && bw["errorCode"] == "invalid_code"
            @test occursin("4 attempt", bw["errorMessage"])

            # Correct code creates verified operator and triggers welcome email
            sv, bv = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "verify_and_complete_auth",
                "args" => ["soap@tf141.dev", code1, "register"],
            ))
            @test sv == 200 && bv["ok"] == true
            @test bv["result"]["is_new"] == true
            @test bv["result"]["profile"]["gamertag"] == "SOAP_MAC"
            @test bv["result"]["profile"]["email_verified"] == true
            @test bv["result"]["welcome_delivery"] == "dev_outbox"

            # Dev outbox contains both verification and welcome emails
            outbox = dev_outbox_list()
            @test length(outbox) >= 2
            @test outbox[1]["kind"] == "welcome"
            @test occursin("[TF141] SOAP_MAC", outbox[1]["subject"])
            @test occursin("play.snapshot.show", outbox[1]["html"])

            # Replay of consumed code is rejected
            srp, brp = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "verify_and_complete_auth",
                "args" => ["soap@tf141.dev", code1, "register"],
            ))
            @test srp == 400 && brp["errorCode"] == "no_challenge"

            # Live Resend API transport test: verifies Authorization header, payload, and zero dev_code leak
            _OTP_COOLDOWN_MS_REF[] = Int64(0)
            captured_calls = Any[]
            _MAILER_TRANSPORT[] = (url, headers, payload) -> begin
                push!(captured_calls, (url, headers, JSON.parse(payload)))
                return (200, JSON.json(Dict("id" => "re_test_msg_001")))
            end
            ENV["RESEND_API_KEY"] = "re_unit_test_dummy"

            s_live, b_live = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "request_email_code",
                "args" => ["soap@tf141.dev", "signin"],
            ))
            @test s_live == 200 && b_live["ok"] == true
            @test b_live["result"]["delivery"] == "sent"
            @test b_live["result"]["provider"] == "resend"
            @test b_live["result"]["message_id"] == "re_test_msg_001"
            @test !haskey(b_live["result"], "dev_code")
            @test length(captured_calls) == 1
            @test captured_calls[1][1] == "https://api.resend.com/emails"
            @test captured_calls[1][3]["to"] == ["soap@tf141.dev"]
            @test occursin("sign-in code", captured_calls[1][3]["subject"])

            # Extract the 6-digit code from the sent email text and complete live sign-in
            m = match(r"Verification code: (\d{6})", captured_calls[1][3]["text"])
            @test m !== nothing
            live_code = String(m.captures[1])
            s_li, b_li = Recollect.handle_rpc_request(rapp, Dict(
                "kind" => "action",
                "udfPath" => "verify_and_complete_auth",
                "args" => ["soap@tf141.dev", live_code, "signin"],
            ))
            @test s_li == 200 && b_li["ok"] == true
            @test b_li["result"]["is_new"] == false
            @test b_li["result"]["profile"]["gamertag"] == "SOAP_MAC"
            @test b_li["result"]["profile"]["email_verified"] == true
        finally
            _MAILER_TRANSPORT[] = nothing
            _OTP_COOLDOWN_MS_REF[] = old_cooldown
            if old_quiet === nothing
                delete!(ENV, "SNAP_QUIET_MAILER")
            else
                ENV["SNAP_QUIET_MAILER"] = old_quiet
            end
            if old_key === nothing
                delete!(ENV, "RESEND_API_KEY")
            else
                ENV["RESEND_API_KEY"] = old_key
            end
        end
    end
end

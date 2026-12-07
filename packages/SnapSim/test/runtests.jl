using Test

include(joinpath(@__DIR__, "..", "..", "SnapMath", "SnapMath.jl"))
include(joinpath(@__DIR__, "..", "SnapSim.jl"))

function _step!(st::SnapSimState, n::Int;
    dt::Float64=0.016, mf::Float64=0.0, mr::Float64=0.0,
    dyaw::Float64=0.0, dpitch::Float64=0.0,
    jump::Int32=Int32(0), stance::Int32=STANCE_STAND, sprint::Int32=Int32(0),
    fire::Int32=Int32(0), ads::Int32=Int32(0), reload::Int32=Int32(0),
    weap::Int32=Int32(-1), streak::Int32=Int32(0))
    for _ in 1:n
        snap_tick!(st, dt, mf, mr, dyaw, dpitch, jump, stance, sprint, fire, ads, reload, weap, streak)
    end
end

@testset "1. Unified Recoil (Pitch + Yaw), Sniper Sway, Hold Breath & Quickscope" begin
    st = create_empty_snap_state()
    snap_set_loadout!(st, WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_CARBINE)
    st.px = -9.5; st.py = 0.0; st.pz = 14.0; st.yaw = 0.0; st.pitch = 0.0

    # Fire 6 shots with M4A1 and verify both recoil_pitch and recoil_yaw kick & recover smoothly
    saw_yaw_recoil = false
    saw_pitch_recoil = false
    for _ in 1:35
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(1), Int32(0), Int32(-1), Int32(0))
        if abs(st.recoil_yaw) > 1e-4; saw_yaw_recoil = true; end
        if abs(st.recoil_pitch) > 1e-4; saw_pitch_recoil = true; end
    end
    @test saw_yaw_recoil
    @test saw_pitch_recoil
    rp_before = abs(st.recoil_pitch)
    ry_before = abs(st.recoil_yaw)
    _step!(st, 30) # Stop firing -> recover smoothly
    @test abs(st.recoil_pitch) < rp_before * 0.1
    @test abs(st.recoil_yaw) < ry_before * 0.1

    # Sniper sway + hold breath + gasp cooldown
    snap_set_loadout!(st, WEAP_SNIPER, Int32(0), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_SNIPER)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = -9.5; st.py = 0.0; st.pz = 14.0; st.yaw = 0.0; st.pitch = 0.0
    st.sim_time = 0.7 # Non-zero sin phase
    st.ads = 1.0
    _step!(st, 25; ads=Int32(1))
    sway_idle = sqrt(st.sway_yaw^2 + st.sway_pitch^2)
    @test sway_idle > 0.001

    # Hold breath (btn_sprint=1 while ADS > 0.5) damps sway & drains breath_timer
    b0 = st.breath_timer
    _step!(st, 40; ads=Int32(1), sprint=Int32(1))
    sway_held = sqrt(st.sway_yaw^2 + st.sway_pitch^2)
    @test st.breath_timer < b0 - 0.5
    @test sway_held < sway_idle * 0.25

    # Drain breath completely -> triggers breath_cooldown gasp penalty
    _step!(st, 200; ads=Int32(1), sprint=Int32(1))
    @test st.breath_cooldown > 0.5
    # Release breath -> breath_timer regenerates
    _step!(st, 100; ads=Int32(1), sprint=Int32(0))
    @test st.breath_timer > 0.5

    # Unified 1.0x recoil + 1.0x sway hitscan parity & exact quickscope (spread=0 at ads >= 0.82)
    snap_start_match!(st, WEAP_SNIPER)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = -17.5; st.py = 0.0; st.pz = 17.5; st.yaw = Float64(pi)/2; st.pitch = 0.0; st.ads = 0.84
    # Apply explicit authoritative yaw offset via recoil_yaw + sway_yaw (total +0.08 rad -> right of -Z)
    # Place bot strictly along the shifted ray at distance 12.0m!
    # Keep recoil_yaw large enough after 1 tick of decay (exp(-5*0.016)=0.9231)
    st.recoil_yaw = 0.08 / exp(-5.0 * 0.016)
    st.recoil_pitch = 0.0
    st.sway_yaw = 0.0; st.sway_pitch = 0.0
    st.sim_time = 0.0 # sway near 0
    # Wait: after 1 tick at dt=0.016, eff_yaw ~ 0.08 + tiny sway (~0.00001)
    eff_y = Float64(pi)/2 + 0.08
    tx = -17.5 + sin(eff_y) * 10.0
    tz = 17.5 - cos(eff_y) * 10.0
    st.bot_x[1] = tx; st.bot_y[1] = 0.0; st.bot_z[1] = tz; st.bot_alive[1] = Int32(1); st.bot_hp[1] = 100.0
    # Hold breath so sway is damped near zero
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(1), Int32(1), Int32(0), Int32(-1), Int32(0))
    @test st.kills == Int32(1)
    @test st.bot_alive[1] == Int32(0)
end

@testset "2. Movement Fluidity: Timed Mantle, Ladder Dismount/Climb-Down, Step-Down & Fall Damage" begin
    st = create_empty_snap_state()
    snap_set_loadout!(st, WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end

    # 2A. Discrete Timed Mantle onto North Blue Container Climb Crate (cx=-12.05, top=1.32m, east face x=-11.35)
    st.px = -10.85; st.py = 0.0; st.pz = -3.60; st.yaw = -pi / 2; st.pitch = 0.0
    st.vx = 0.0; st.vy = 0.0; st.vz = 0.0; st.grounded = Int32(1)
    snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(1), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.mantle_t > 0.0
    @test isapprox(st.mantle_dur, 0.24; atol=1e-6)
    @test isapprox(st.mantle_y1, 1.32; atol=0.02)
    _step!(st, 20; mf=0.0) # Complete 0.24s mantle
    @test st.mantle_t == 0.0
    @test isapprox(st.py, 1.32; atol=0.02)
    @test st.grounded == Int32(1)

    # Second mantle from climb crate (y=1.32m) onto North Blue Container roof (y=2.64m)!
    st.px = -12.25; st.py = 1.32; st.pz = -3.60; st.yaw = -pi / 2; st.grounded = Int32(1)
    snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(1), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    @test st.mantle_t > 0.0
    @test isapprox(st.mantle_y1, 2.64; atol=0.02)
    _step!(st, 20)
    @test isapprox(st.py, 2.64; atol=0.02)

    # 2B. Ladder Top Dismount Validation (East side ladder) & Top-Entry Climb-Down (Main South ladder)
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = 3.60; st.py = 0.0; st.pz = 1.60; st.yaw = -pi / 2; st.pitch = 0.3
    _step!(st, 55; mf=1.0)
    @test st.py >= 2.45
    @test !_collides_world(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)

    # Top-Entry Climb-Down on Main South Tower Ladder: stand on top deck (0.0, 5.35, 2.75), face South (yaw=pi), press forward
    st.px = 0.0; st.py = 5.35; st.pz = 2.75; st.yaw = Float64(pi); st.pitch = 0.0
    st.vx = 0.0; st.vy = 0.0; st.vz = 0.0; st.grounded = Int32(1); st.hp = 100.0; st.air_peak_y = 5.35
    latched_down = false
    for _ in 1:115
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.on_ladder == Int32(1); latched_down = true; end
    end
    @test latched_down
    @test st.py < 0.25
    @test st.hp == 100.0 # Climbed down safely with zero fall damage!

    # 2C. Downhill 0.4572m (18u) step-down tolerance on West Exhaust Pipe (x=-3.6 -> -8.8, z=0.0)
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = -3.6; st.py = 2.48; st.pz = 0.0; st.yaw = -pi / 2; st.pitch = 0.0; st.grounded = Int32(1)
    airborne_frames = 0
    for _ in 1:55
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.px > -8.6 && st.py > 0.3 && st.grounded == Int32(0)
            airborne_frames += 1
        end
    end
    @test st.px < -8.0
    @test airborne_frames == 0

    # 2D. IW4 Fall Damage (3.25m..7.62m) & Lightweight perk mitigation
    snap_set_loadout!(st, WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    # 5.35m tower drop -> ~48 dmg, fall_punch > 0, ev_hurt == 1
    st.px = 8.0; st.py = 5.35; st.pz = 0.0; st.grounded = Int32(0); st.air_peak_y = 5.35; st.hp = 100.0
    saw_hurt = false
    for _ in 1:60
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.ev_hurt == Int32(1); saw_hurt = true; end
    end
    @test saw_hurt
    @test st.hp > 40.0 && st.hp < 60.0
    @test st.fall_punch > 0.0

    # Lethal drop > 7.62m -> death
    st.px = 8.0; st.py = 8.2; st.pz = 0.0; st.grounded = Int32(0); st.air_peak_y = 8.2; st.hp = 100.0; st.vy = 0.0
    died = false
    for _ in 1:80
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.ev_player_died == Int32(1); died = true; end
    end
    @test died

    # Lightweight perk mitigation (perk2=1)
    snap_set_loadout!(st, WEAP_CARBINE, Int32(0), Int32(1), Int32(0))
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = 8.0; st.py = 5.35; st.pz = 0.0; st.grounded = Int32(0); st.air_peak_y = 5.35; st.hp = 100.0
    _step!(st, 60)
    @test st.hp > 70.0 && st.hp < 85.0

    # 2E. Consecutive Jump Height Decay & 0.8s Recovery
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = 8.0; st.py = 0.0; st.pz = 0.0; st.grounded = Int32(1)
    # Jump 1
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(1), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    peak1 = 0.0
    for _ in 1:45
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.py > peak1; peak1 = st.py; end
        if st.grounded == Int32(1); break; end
    end
    # Immediate Jump 2
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(1), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
    peak2 = 0.0
    for _ in 1:45
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.py > peak2; peak2 = st.py; end
        if st.grounded == Int32(1); break; end
    end
    @test peak2 < peak1 * 0.85
    _step!(st, 60) # > 0.8s grounded recovery
    @test st.jump_fatigue == 0.0
end

@testset "3. Oil-Yard 1:1 Collider Parity (Smokestacks, Sandbags, Drums, Spools, Hollow Rooms)" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)
    @test st.brush_count > Int32(90)
    @test st.brush_count <= SNAP_MAX_BRUSHES

    # Both smokestacks solid
    @test _collides_world(st, -1.05, 0.0, -1.05, PLR_RADIUS, PLR_STAND_H)
    @test _collides_world(st, -1.05, 5.35, -1.05, PLR_RADIUS, PLR_STAND_H)
    @test _collides_world(st, 1.25, 3.0, -1.25, PLR_RADIUS, PLR_STAND_H) # Secondary stack solid on mid-deck
    @test _collides_world(st, 1.25, 5.35, -1.25, PLR_RADIUS, PLR_STAND_H)

    # All 4 sandbag barricades solid
    for (x, z) in ((15.2, -14.3), (-9.6, 1.2), (6.8, -7.3), (-2.2, 4.1))
        @test _collides_world(st, x, 0.0, z, 0.15, 0.50)
    end

    # All 7 oil drums solid
    for (x, z) in ((-8.6, 5.4), (-7.8, 5.9), (7.6, -4.4), (8.4, -4.8), (9.5, 8.6), (10.3, 8.2), (-11.2, -10.2))
        @test _collides_world(st, x, 0.0, z, 0.15, 0.80)
    end

    # All 3 cable spools solid
    for (x, z) in ((-11.2, 8.2), (10.6, -2.5), (-3.8, -15.4))
        @test _collides_world(st, x, 0.0, z, 0.15, 0.80)
    end

    # North Blue Container climb crate
    @test isapprox(_floor_height_under(st, -12.05, 1.35, -3.60, 0.2, 0.1), 1.32; atol=0.02)

    # Hollow Control Room: walkable N doorway, walkable interior, walkable E doorway, open W firing window, solid S wall
    @test !_collides_world(st, -0.20, 0.0,  9.87, PLR_RADIUS, PLR_STAND_H) # N doorway open
    @test !_collides_world(st,  0.20, 0.0, 11.40, PLR_RADIUS, PLR_STAND_H) # Interior open
    @test !_collides_world(st,  2.18, 0.0, 11.40, PLR_RADIUS, PLR_STAND_H) # E doorway open
    @test  _collides_world(st,  0.20, 0.0, 12.93, PLR_RADIUS, PLR_STAND_H) # S wall solid
    # Firing ray through West window (y=1.50, z=11.40) passes cleanly!
    @test world_raycast(st, 0.20, 1.50, 11.40, -1.0, 0.0, 0.0, 4.0) > 3.5

    # Hollow Comms Shack: walkable W doorway, walkable interior, walkable N doorway, open S firing window, solid E wall
    @test !_collides_world(st, 10.92, 0.0, -7.70, PLR_RADIUS, PLR_STAND_H) # W doorway open
    @test !_collides_world(st, 13.00, 0.0, -7.80, PLR_RADIUS, PLR_STAND_H) # Interior open
    @test !_collides_world(st, 13.00, 0.0, -9.33, PLR_RADIUS, PLR_STAND_H) # N doorway open
    @test  _collides_world(st, 15.08, 0.0, -7.80, PLR_RADIUS, PLR_STAND_H) # E wall solid
    # Firing ray through South window (y=1.50, x=13.00) passes cleanly!
    @test world_raycast(st, 13.00, 1.50, -7.80, 0.0, 0.0, 1.0, 4.0) > 3.5
end

@testset "4. Authentic MW2 Radar Sweep & Delayed Sky-Occluded Precision Airstrike" begin
    st = create_empty_snap_state()
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    # Place Bot 1 at x = -10.0 (radar norm = 0.25 -> swept at ~0.875s)
    st.bot_alive[1] = Int32(1); st.bot_x[1] = -10.0; st.bot_y[1] = 0.0; st.bot_z[1] = 16.0; st.bot_hp[1] = 100.0
    st.uav_ready = Int32(1)
    # Activate UAV
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(1))
    @test st.uav_timer > 25.0
    @test st.bot_uav_age[1] > 50.0 # Not yet swept!

    # Run until sweep passes bot 1 (within 1.5s)
    swept = false
    for _ in 1:100
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.bot_uav_age[1] < 0.05
            swept = true
            break
        end
    end
    @test swept
    snap_x = st.bot_uav_x[1]
    # Move bot away right after sweep: UAV snapshot must NOT live-track until next 3.5s sweep!
    st.bot_x[1] = 15.0; st.bot_z[1] = 16.0
    _step!(st, 15)
    @test isapprox(st.bot_uav_x[1], snap_x; atol=1e-6)
    @test st.bot_uav_age[1] > 0.2

    # Delayed Sky-Occluded Precision Airstrike
    snap_start_match!(st, WEAP_CARBINE)
    st.px = -16.0; st.py = 0.0; st.pz = 17.5
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    # Bot 1: EXPOSED right outside Control Room at (0.20, 0.0, 7.20)
    st.bot_alive[1] = Int32(1); st.bot_x[1] = 0.20; st.bot_y[1] = 0.0; st.bot_z[1] = 7.20; st.bot_hp[1] = 100.0
    # Bot 2: SHELTERED inside Hollow Control Room at (0.20, 0.0, 11.40) (within 4.2m of blast, under roof!)
    st.bot_alive[2] = Int32(1); st.bot_x[2] = 0.20; st.bot_y[2] = 0.0; st.bot_z[2] = 11.40; st.bot_hp[2] = 100.0
    st.bot_fire_cd[1] = 99.0; st.bot_fire_cd[2] = 99.0
    st.strike_ready = Int32(1)
    # Launch strike -> NO instant kill!
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(2))
    @test st.ev_strike_launch == Int32(1)
    @test st.strike_timer > 2.4
    @test st.bot_alive[1] == Int32(1)
    @test st.bot_alive[2] == Int32(1)
    # Override strike center right between them so both are within 7.8m blast radius
    st.strike_x = 0.20; st.strike_z = 9.0
    impacts = 0
    for _ in 1:230 # ~3.68s -> passes 2.6s warning + 3 staggered blasts
        # Pin both bots in place during strike test
        if st.bot_alive[1] == Int32(1); st.bot_x[1] = 0.20; st.bot_y[1] = 0.0; st.bot_z[1] = 7.20; end
        if st.bot_alive[2] == Int32(1); st.bot_x[2] = 0.20; st.bot_y[2] = 0.0; st.bot_z[2] = 11.40; end
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.ev_strike_impact > Int32(0); impacts += 1; end
    end
    @test impacts == 3
    @test st.bot_alive[1] == Int32(0) # Sky-exposed bot KILLED!
    @test st.bot_alive[2] == Int32(1) # Sheltered Control Room bot SURVIVED!
end

@testset "5. Vertical FFA Bots: Navgraph, Ladder Climb, Bot-vs-Bot Kills, Separation & LOS Spawns" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)

    # Every single one of the 30 navgraph waypoints must be collision-free and connected!
    has_elevated = false
    has_top_nest = false
    for w in 1:Int(SNAP_NUM_WPS)
        @test !_collides_world(st, st.wp_x[w], st.wp_y[w], st.wp_z[w], PLR_RADIUS, PLR_STAND_H)
        @test st.wp_deg[w] >= Int32(1)
        if st.wp_y[w] >= 2.4; has_elevated = true; end
        if st.wp_y[w] >= 5.2; has_top_nest = true; end
    end
    @test has_elevated
    @test has_top_nest

    # Bot climbing the central tower ladder up to Top Sniper Nest (WP 23, y=5.35)
    snap_start_match!(st, WEAP_CARBINE)
    st.mode = Int32(0) # Showcase orbit so bots don't shoot player
    for b in 2:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.bot_alive[1] = Int32(1); st.bot_x[1] = 0.0; st.bot_y[1] = 0.0; st.bot_z[1] = 4.2
    st.bot_wp[1] = Int32(23); st.bot_on_ladder[1] = Int32(0)
    max_by = 0.0
    for _ in 1:120
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.bot_y[1] > max_by; max_by = st.bot_y[1]; end
    end
    @test max_by >= 5.2

    # Bot-to-bot separation steering prevents clumping
    snap_start_match!(st, WEAP_CARBINE)
    st.mode = Int32(0)
    for b in 3:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.bot_alive[1] = Int32(1); st.bot_x[1] = 8.0; st.bot_y[1] = 0.0; st.bot_z[1] = 17.0; st.bot_wp[1] = Int32(6)
    st.bot_alive[2] = Int32(1); st.bot_x[2] = 8.0; st.bot_y[2] = 0.0; st.bot_z[2] = 17.0; st.bot_wp[2] = Int32(6)
    st.bot_fire_cd[1] = 99.0; st.bot_fire_cd[2] = 99.0
    _step!(st, 30)
    sep = hypot(st.bot_x[1] - st.bot_x[2], st.bot_z[1] - st.bot_z[2])
    @test sep > 0.5

    # True FFA Bot-vs-Bot Combat: real raycast shots, fire pings, ev_bot_shot, kills/deaths & killfeed!
    snap_start_match!(st, WEAP_CARBINE)
    st.mode = Int32(0) # Bots fight each other freely across Oil-Yard
    saw_bot_shot = false
    saw_fire_ping = false
    saw_bot_killfeed = false
    for _ in 1:900 # ~14.4s of live 6-bot FFA
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0))
        if st.ev_bot_shot > Int32(0); saw_bot_shot = true; end
        if st.bot_kill_killer > Int32(0) && st.bot_kill_victim > Int32(0); saw_bot_killfeed = true; end
        for b in 1:Int(SNAP_NUM_BOTS)
            if st.bot_fire_ping[b] > 0.5; saw_fire_ping = true; end
        end
    end
    @test saw_bot_shot
    @test saw_fire_ping
    @test saw_bot_killfeed
    @test sum(st.bot_kills) >= Int32(2)
    @test sum(st.bot_deaths) >= Int32(2)

    # LOS-aware spawn selection: place bots on South/East side, respawn player -> must NOT have LOS to close bots!
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.bot_alive[1] = Int32(1); st.bot_x[1] = 0.2; st.bot_y[1] = 0.0; st.bot_z[1] = 16.8
    st.bot_alive[2] = Int32(1); st.bot_x[2] = 8.2; st.bot_y[2] = 0.0; st.bot_z[2] = 17.4
    _respawn_player!(st)
    @test !_has_los(st, st.px, st.py + 1.45, st.pz, st.bot_x[1], 1.45, st.bot_z[1])
    @test !_has_los(st, st.px, st.py + 1.45, st.pz, st.bot_x[2], 1.45, st.bot_z[2])
end

@testset "6. WasmTarget Type Stability Verification (Zero Any / Union / Dynamic Dispatch)" begin
    function _check_wasm_typed(f, sig, expect_ret)
        ct = code_typed(f, sig)
        @test length(ct) == 1
        ir, ret_t = ct[1]
        @test ret_t === expect_ret
        bad = 0
        for (stmt, t) in zip(ir.code, ir.ssavaluetypes)
            stmt isa Core.GotoNode && continue
            stmt isa Core.GotoIfNot && continue
            stmt isa Core.ReturnNode && continue
            if stmt isa Expr && stmt.head === :invoke
                continue
            end
            if t === Any || (t isa Union)
                bad += 1
            end
        end
        @test bad == 0
    end
    _check_wasm_typed(snap_tick!, (SnapSimState, Float64, Float64, Float64, Float64, Float64, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32), Nothing)
    _check_wasm_typed(_tick_bots!, (SnapSimState, Float64), Nothing)
    _check_wasm_typed(_tick_uav_radar!, (SnapSimState, Float64), Nothing)
    _check_wasm_typed(_fire_player_weapon!, (SnapSimState,), Nothing)
    _check_wasm_typed(_call_precision_strike!, (SnapSimState,), Nothing)
    _check_wasm_typed(_detonate_strike_blast!, (SnapSimState, Int32), Nothing)
    _check_wasm_typed(_pick_safe_spawn_wp, (SnapSimState, Int32, Bool), Int32)
    _check_wasm_typed(_move_horizontal_step, (SnapSimState, Float64, Float64, Float64, Float64, Float64, Float64, Float64), Tuple{Float64, Float64, Float64})
    _check_wasm_typed(_find_top_entry_ladder, (SnapSimState, Float64, Float64, Float64, Float64, Float64, Float64), Int32)
    _check_wasm_typed(_ladder_exit_normal, (SnapSimState, Int32), Tuple{Float64, Float64})
end

@testset "7. Oil Yard Round 2 Colliders, 2-Box Tanker, Unobstructed Spawn LOS & Bot Pushout" begin
    st = create_empty_snap_state()
    reset_sim!(st)
    @test st.map_id == MAP_OILYARD
    @test st.brush_count > Int32(105)
    @test st.brush_count <= SNAP_MAX_BRUSHES

    # 5 North Pipeline steel A-frame support piers solid
    for px in (-10.0, -4.0, 2.0, 8.0, 12.6)
        @test _collides_world(st, px, 0.0, -12.8, 0.15, 1.50)
    end
    # 2 NW pipe support piers & 4 Derrick steel legs solid
    @test _collides_world(st, -15.0, 0.0, -8.6, 0.15, 0.40)
    @test _collides_world(st, -15.0, 0.0, -10.6, 0.15, 0.90)
    for (dx, dz) in ((-16.8, -16.6), (-13.2, -16.6), (-16.8, -13.4), (-13.2, -13.4))
        @test _collides_world(st, dx, 2.50, dz, 0.12, 1.60)
    end
    # 2 Wooden pallet stacks, Generator exhaust stacks & Control Room console desk solid
    @test _collides_world(st, -17.5, 0.0, 13.0, 0.20, 0.30)
    @test _collides_world(st,   4.8, 0.0, 14.2, 0.20, 0.30)
    @test _collides_world(st,  -6.8, 1.85, 10.6, 0.10, 0.50)
    @test _collides_world(st,  -6.4, 1.85, 10.6, 0.10, 0.50)
    @test _collides_world(st,   0.15, 0.0, 12.52, 0.20, 0.80)

    # 2-Box Fuel Tanker Truck hull: solid hood up to 1.27m, clear air above hood at y=1.45m, solid cab/tank at y=1.45m!
    @test _collides_world(st, 7.95, 0.0, 14.0, 0.20, 1.20)
    @test world_raycast(st, 7.95, 1.45, 11.5, 0.0, 0.0, 1.0, 5.0) > 4.8 # Cleanly shoots over hood!
    @test world_raycast(st, 10.65, 1.45, 11.5, 0.0, 0.0, 1.0, 5.0) < 2.0 # Blocked by cab/tank!

    # Initial Oil Yard spawn must be collision-free AND have clear LOS >= 14m straight toward central tower!
    @test !_collides_world(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
    cp = cos(st.pitch)
    fx = sin(st.yaw) * cp; fy = sin(st.pitch); fz = -cos(st.yaw) * cp
    spawn_los = world_raycast(st, st.px, st.py + st.eye_h, st.pz, fx, fy, fz, 40.0)
    @test spawn_los >= 14.0

    # Player-vs-Bot cylinder collision pushout (r = 0.62m)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = -9.0; st.py = 0.0; st.pz = 15.5; st.yaw = 0.0; st.pitch = 0.0
    st.bot_alive[1] = Int32(1); st.bot_x[1] = -9.0; st.bot_y[1] = 0.0; st.bot_z[1] = 14.5
    st.bot_fire_cd[1] = 99.0; st.bot_wp[1] = Int32(4)
    for _ in 1:35
        st.bot_x[1] = -9.0; st.bot_y[1] = 0.0; st.bot_z[1] = 14.5
        snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    end
    dist_pb = hypot(st.px - st.bot_x[1], st.pz - st.bot_z[1])
    @test dist_pb >= 0.60
end

@testset "8. Concourse & Boneyard Maps: Geometry, Navgraphs (60 WPs) & Floyd-Warshall Paths" begin
    # 8A. Concourse (map_id == 1, 1:1 Blender map_specs.json parity)
    st = create_empty_snap_state()
    snap_init_map!(st, MAP_CONCOURSE, MODE_DOM)
    snap_start_match!(st, WEAP_CARBINE)
    @test st.map_id == MAP_CONCOURSE
    @test st.brush_count == Int32(88) && st.brush_count <= SNAP_MAX_BRUSHES
    @test !_collides_world(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
    # Initial spawn sightline unobstructed >= 20m down main terminal concourse
    @test world_raycast(st, st.px, st.py + PLR_STAND_EYE, st.pz, sin(st.yaw), 0.0, -cos(st.yaw), 30.0) >= 20.0
    # Mezzanine (y=3.2), Jetbridge (y=1.6), Hollow Airliner Fuselage (y=1.6) walkable & sheltered
    @test isapprox(_floor_height_under(st, -9.0, 3.3, -13.5, PLR_RADIUS, 0.2), 3.20; atol=0.05)
    @test isapprox(_floor_height_under(st,  6.2, 1.7,   0.0, PLR_RADIUS, 0.2), 1.60; atol=0.05)
    @test isapprox(_floor_height_under(st, 13.6, 1.7,   0.0, PLR_RADIUS, 0.2), 1.60; atol=0.05)
    @test !_collides_world(st,  6.2, 1.60, 0.0, PLR_RADIUS, PLR_STAND_H)
    @test !_collides_world(st, 13.6, 1.60, 0.0, PLR_RADIUS, PLR_STAND_H)
    @test world_raycast(st, 13.6, 2.5, 0.0, 0.0, 1.0, 0.0, 26.0) < 5.0 # Fuselage roof shelter!
    @test isapprox(st.flag_x[1], -13.5; atol=0.01) && isapprox(st.flag_x[2], -3.5; atol=0.01) && isapprox(st.flag_x[3], 13.6; atol=0.01)
    # All 30 Concourse waypoints collision-free, connected & Floyd-Warshall reachable from WP 1
    for w in 1:Int(SNAP_NUM_WPS)
        @test !_collides_world(st, st.wp_x[w], st.wp_y[w], st.wp_z[w], PLR_RADIUS, PLR_STAND_H)
        @test st.wp_deg[w] >= Int32(1)
        @test st.nav_next[w] >= Int32(1) # Reachable from WP 1!
    end
    # Verify multi-hop Floyd-Warshall path from SW Terminal (WP 25) to Fuselage Cockpit (WP 17)
    cur = Int32(25); hops = 0
    while cur != Int32(17) && hops < 20
        cur = nav_next_hop(st, cur, Int32(17))
        hops += 1
    end
    @test cur == Int32(17)
    @test hops >= 5 && hops <= 12

    # 8B. Boneyard (map_id == 2, 1:1 Blender map_specs.json parity)
    snap_init_map!(st, MAP_BONEYARD, MODE_DOM)
    snap_start_match!(st, WEAP_CARBINE)
    @test st.map_id == MAP_BONEYARD
    @test st.brush_count == Int32(77) && st.brush_count <= SNAP_MAX_BRUSHES
    @test !_collides_world(st, st.px, st.py, st.pz, PLR_RADIUS, PLR_STAND_H)
    # Initial spawn sightline unobstructed >= 18m across desert scrapyard
    @test world_raycast(st, st.px, st.py + PLR_STAND_EYE, st.pz, sin(st.yaw), 0.0, -cos(st.yaw), 30.0) >= 18.0
    # West Hangar, East Hangar, Catwalks (y=3.2), Central Hollow Walk-Through Fuselage
    @test !_collides_world(st, -14.8, 0.0, 0.0, PLR_RADIUS, PLR_STAND_H)
    @test !_collides_world(st,  14.8, 0.0, 0.0, PLR_RADIUS, PLR_STAND_H)
    @test !_collides_world(st,   0.0, 0.0, 0.0, PLR_RADIUS, PLR_STAND_H)
    @test isapprox(_floor_height_under(st, -14.2, 3.3, -6.0, PLR_RADIUS, 0.2), 3.20; atol=0.05)
    @test isapprox(_floor_height_under(st,  14.2, 3.3,  6.0, PLR_RADIUS, 0.2), 3.20; atol=0.05)
    @test world_raycast(st, -14.8, 1.5, 0.0, 0.0, 1.0, 0.0, 26.0) < 6.0 # West Hangar roof shelter!
    @test world_raycast(st,   0.0, 1.5, 0.0, 0.0, 1.0, 0.0, 26.0) < 3.0 # Central Fuselage roof shelter!
    @test isapprox(st.flag_x[1], -14.8; atol=0.01) && isapprox(st.flag_x[2], 0.0; atol=0.01) && isapprox(st.flag_x[3], 14.8; atol=0.01)
    # All 30 Boneyard waypoints collision-free, connected & Floyd-Warshall reachable
    for w in 1:Int(SNAP_NUM_WPS)
        @test !_collides_world(st, st.wp_x[w], st.wp_y[w], st.wp_z[w], PLR_RADIUS, PLR_STAND_H)
        @test st.wp_deg[w] >= Int32(1)
        @test st.nav_next[w] >= Int32(1)
    end
    # Verify multi-hop Floyd-Warshall path from West Catwalk (WP 5) to East Catwalk (WP 13)
    cur = Int32(5); hops = 0
    while cur != Int32(13) && hops < 20
        cur = nav_next_hop(st, cur, Int32(13))
        hops += 1
    end
    @test cur == Int32(13)
    @test hops >= 5 && hops <= 12
end

@testset "9. Multi-Mode (FFA/TDM/Dom/1v1), Domination Flags & Remote Multiplayer Slots" begin
    st = create_empty_snap_state()
    # Score limits & bot counts per mode
    snap_init_map!(st, MAP_OILYARD, MODE_FFA); snap_start_match!(st, WEAP_CARBINE)
    @test st.score_limit == Int32(30) && st.active_bot_count == Int32(6)
    snap_init_map!(st, MAP_OILYARD, MODE_TDM); snap_start_match!(st, WEAP_CARBINE)
    @test st.score_limit == Int32(50) && st.active_bot_count == Int32(6)
    @test st.bot_team[1] == Int32(1) && st.bot_team[3] == Int32(2)
    snap_init_map!(st, MAP_OILYARD, MODE_1V1); snap_start_match!(st, WEAP_CARBINE)
    @test st.score_limit == Int32(15) && st.active_bot_count == Int32(1)
    @test st.bot_alive[1] == Int32(1) && st.bot_alive[2] == Int32(0)

    # TDM Friendly-Fire Immunity: shooting Team A bot 1 deals 0 damage; shooting Team B bot 3 kills & increments team_score_a
    snap_init_map!(st, MAP_OILYARD, MODE_TDM)
    snap_set_loadout!(st, WEAP_SNIPER, Int32(0), Int32(0), Int32(0))
    snap_start_match!(st, WEAP_SNIPER)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = -9.5; st.py = 0.0; st.pz = 14.0; st.yaw = 0.0; st.pitch = 0.0; st.ads = 1.0
    st.bot_alive[1] = Int32(1); st.bot_x[1] = -9.5; st.bot_y[1] = 0.0; st.bot_z[1] = 8.0; st.bot_hp[1] = 100.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(1), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.bot_hp[1] == 100.0 # Friendly fire blocked!
    st.bot_alive[1] = Int32(0); st.fire_cd = 0.0; st.prev_fire = Int32(0); st.recoil_pitch = 0.0; st.recoil_yaw = 0.0
    st.bot_alive[3] = Int32(1); st.bot_x[3] = -9.5; st.bot_y[3] = 0.0; st.bot_z[3] = 8.0; st.bot_hp[3] = 100.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(1), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.bot_alive[3] == Int32(0)
    @test st.team_score_a == Int32(1)

    # Domination flag capture & 2.5s periodic scoring tick
    snap_init_map!(st, MAP_BONEYARD, MODE_DOM)
    snap_start_match!(st, WEAP_CARBINE)
    @test st.score_limit == Int32(100)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    # Stand player on Flag B (0, 0, 0) for 4.2s -> captures for Team A (owner == 1, prog == 1.0f0)
    st.px = 0.0; st.py = 0.0; st.pz = 0.0
    _step!(st, 270; dt=0.016)
    @test st.flag_owner[2] == Int32(1)
    @test st.flag_prog[2] == 1.0f0
    score_before = st.team_score_a
    _step!(st, 170; dt=0.016) # > 2.5s -> team_score_a ticks up!
    @test st.team_score_a > score_before

    # Remote Multiplayer Slots (MAX_REMOTES = 7): bot scaling + direct raycast hit detection
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st, WEAP_DEAGLE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    snap_set_remote_player!(st, Int32(1), Int32(1), -9.5, 0.0, 8.0, 0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(1), Int32(2), Int32(1))
    snap_set_remote_player!(st, Int32(2), Int32(1), 15.0, 0.0, 15.0, 0.0, 0.0, 100.0, Int32(2), WEAP_SMG, Int32(0), Int32(0), Int32(0))
    @test st.active_bot_count == Int32(4) # 6 - 2 remotes = 4 bots!
    @test st.rem_fire_t[1] > 0.1
    st.px = -9.5; st.py = 0.0; st.pz = 14.0; st.yaw = 0.0; st.pitch = 0.0; st.ads = 1.0; st.prev_fire = Int32(0)
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(1), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.ev_hit_remote_idx == Int32(1)
    @test st.ev_hit_remote_dmg > 65.0 # Deagle headshot (50 * 1.4 * 1.4 = 98 w/ SP) or chest (50 * 1.4 = 70)
    @test st.ev_hit_remote_head == Int32(1)
    @test st.rem_hit_t[1] > 0.1
end

@testset "10. Desert Eagle .50 AE, Class Swap Integrity, Sprint-Cancels-Reload & 4-Slot Killfeed" begin
    st = create_empty_snap_state()
    snap_set_loadout!(st, WEAP_SMG, Int32(1), Int32(1), Int32(0)) # No SP, Marathon, Steady Aim
    snap_start_match!(st, WEAP_SMG)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end

    # Exact Desert Eagle .50 AE stats
    @test weap_mag_cap(WEAP_DEAGLE) == Int32(7)
    @test weap_reserve_cap(WEAP_DEAGLE) == Int32(35)
    @test isapprox(weap_damage_zone(WEAP_DEAGLE, 5.0, Int32(2), Int32(1)), 50.0; atol=1e-6)
    @test isapprox(weap_damage_zone(WEAP_DEAGLE, 30.0, Int32(2), Int32(1)), 35.0; atol=1e-6)
    @test isapprox(weap_fire_interval(WEAP_DEAGLE), 60.0 / 320.0; atol=1e-6)
    @test isapprox(weap_ads_time(WEAP_DEAGLE, Int32(1)), 0.14; atol=1e-6)
    @test isapprox(weap_reload_time(WEAP_DEAGLE, Int32(1)), 1.55; atol=1e-6)
    @test isapprox(weap_mobility(WEAP_DEAGLE), 1.0; atol=1e-6)
    @test !weap_is_auto(WEAP_DEAGLE)

    # Class loadout integrity: primary=UMP45, secondary=Deagle, swap toggles primary <-> secondary with 0.22s timer
    @test st.class_primary == WEAP_SMG
    @test st.class_secondary == WEAP_DEAGLE
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), BTN_EXTRA_SWAP)
    @test st.weapon == WEAP_DEAGLE
    @test st.weap_swap_timer > 0.18f0
    # Release swap button, then press again -> returns to class_primary (UMP-45)!
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), BTN_EXTRA_SWAP)
    @test st.weapon == WEAP_SMG
    # Direct slot selection & equip_weapon!
    snap_swap_weapon!(st, Int32(2))
    @test st.weapon == WEAP_DEAGLE
    equip_weapon!(st, WEAP_CARBINE)
    @test st.weapon == WEAP_CARBINE && st.class_primary == WEAP_CARBINE

    # Sprint cancels reload immediately!
    st.weap_swap_timer = 0.0f0; st.switch_timer = 0.0; st.ammo_mag[1] = Int32(10)
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(1), Int32(-1), Int32(0), Int32(0))
    @test st.reload_timer > 1.0
    # Press forward + sprint -> reload cancelled immediately!
    snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.sprinting == Int32(1)
    @test st.reload_timer == 0.0
    @test st.ammo_mag[1] == Int32(10)

    # 4-slot per-tick killfeed ring captures multiple simultaneous kills cleanly
    st.ev_kf_count = Int32(0)
    _push_killfeed!(st, Int32(0), Int32(1), WEAP_DEAGLE, Int32(1))
    _push_killfeed!(st, Int32(2), Int32(3), WEAP_SNIPER, Int32(0))
    _push_killfeed!(st, Int32(4), Int32(0), WEAP_SMG, Int32(0))
    @test st.ev_kf_count == Int32(3)
    @test st.ev_kf_killer[1] == Int32(0) && st.ev_kf_victim[1] == Int32(1) && st.ev_kf_weap[1] == WEAP_DEAGLE && st.ev_kf_head[1] == Int32(1)
    @test st.ev_kf_killer[2] == Int32(2) && st.ev_kf_victim[2] == Int32(3) && st.ev_kf_weap[2] == WEAP_SNIPER
    @test st.ev_kf_killer[3] == Int32(4) && st.ev_kf_victim[3] == Int32(0) && st.ev_kf_weap[3] == WEAP_SMG
end

@testset "11. Melee Tactical Knife Lunge, Frag Grenade Bounce/Blast & Stun Disorient" begin
    st = create_empty_snap_state()
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end

    # 11A. Melee Knife Lunge: enemy within 2.3m & 45 deg cone -> 150 dmg instant kill + lunge velocity boost
    st.px = -9.5; st.py = 0.0; st.pz = 14.0; st.yaw = 0.0; st.pitch = 0.0
    st.bot_alive[1] = Int32(1); st.bot_x[1] = -9.5; st.bot_y[1] = 0.0; st.bot_z[1] = 12.1; st.bot_hp[1] = 100.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), BTN_EXTRA_MELEE)
    @test st.ev_melee == Int32(1)
    @test st.melee_timer > 0.35f0
    @test st.melee_lunge_t > 0.14f0
    @test st.bot_alive[1] == Int32(0)
    @test st.kills == Int32(1)
    @test st.ev_kf_count == Int32(1) && st.ev_kf_weap[1] == WEAP_MELEE

    # 11B. Frag Grenade: bounce off wall + 2.6s fuse + wall-occluded blast (exposed bot dies, sheltered bot behind concrete lives!)
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = -17.0; st.py = 0.0; st.pz = 17.5; st.yaw = -pi / 2; st.pitch = 0.0 # Face West wall (-20m) to test bounce!
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), BTN_EXTRA_FRAG)
    @test st.frag_active == Int32(1)
    @test st.frag_ammo == Int32(0)
    @test st.frag_vx < -10.0
    bounced = false
    for _ in 1:30
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
        if st.frag_vx > 0.5; bounced = true; break; end
    end
    @test bounced # Rebounded off West concrete wall with 0.42 restitution!

    # Position grenade near Control Room south wall: Bot 1 exposed at (0.2, 0, 14.5), Bot 2 behind solid S wall inside at (0.2, 0, 11.4)
    st.frag_x = 0.2; st.frag_y = 0.2; st.frag_z = 14.2; st.frag_vx = 0.0; st.frag_vy = 0.0; st.frag_vz = 0.0; st.frag_fuse = 0.05
    st.bot_alive[1] = Int32(1); st.bot_x[1] = 0.2; st.bot_y[1] = 0.0; st.bot_z[1] = 15.2; st.bot_hp[1] = 100.0; st.bot_fire_cd[1] = 99.0
    st.bot_alive[2] = Int32(1); st.bot_x[2] = 0.2; st.bot_y[2] = 0.0; st.bot_z[2] = 11.4; st.bot_hp[2] = 100.0; st.bot_fire_cd[2] = 99.0
    saw_boom = false
    for _ in 1:10
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
        if st.ev_frag_boom == Int32(1); saw_boom = true; end
    end
    @test saw_boom
    @test st.frag_active == Int32(0)
    @test st.bot_alive[1] == Int32(0) # Exposed bot killed!
    @test st.bot_alive[2] == Int32(1) # Wall-occluded bot survived!

    # 11C. Stun Grenade: 1.1s fuse -> stuns bot for 3.5s & slows player if caught close!
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.px = -9.0; st.py = 0.0; st.pz = 15.0; st.yaw = 0.0; st.pitch = -0.35
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), BTN_EXTRA_STUN)
    @test st.stun_active == Int32(1) && st.stun_ammo == Int32(1)
    st.stun_x = -9.0; st.stun_y = 0.2; st.stun_z = 12.0; st.stun_vx = 0.0; st.stun_vy = 0.0; st.stun_vz = 0.0; st.stun_fuse = 0.04
    st.bot_alive[1] = Int32(1); st.bot_x[1] = -9.0; st.bot_y[1] = 0.0; st.bot_z[1] = 10.0; st.bot_hp[1] = 100.0; st.bot_fire_cd[1] = 99.0
    saw_stun = false
    for _ in 1:10
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
        if st.ev_stun_boom == Int32(1); saw_stun = true; end
    end
    @test saw_stun
    @test st.bot_stun_t[1] > 3.0
    @test st.player_stun_t > 0.5f0
end

@testset "12. Material Wallbang Penetration (0.58x) & Incoming Hit Flinch" begin
    st = create_empty_snap_state()
    snap_set_loadout!(st, WEAP_SNIPER, Int32(0), Int32(1), Int32(0)) # No SP: chest = 105, wallbang = 105 * 0.58 = 60.9
    snap_start_match!(st, WEAP_SNIPER)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end

    # Shoot through South Hollow Blue Container East wall (x=-12.85, hx=0.16 -> 0.32m thick MAT_BLUE_CORR <= 0.45m)
    # Player outside at (-11.0, 0.0, 4.4) looking West (-pi/2) at Bot 1 inside at (-14.2, 0.0, 4.4)
    st.px = -11.0; st.py = 0.0; st.pz = 4.4; st.yaw = -pi / 2; st.pitch = -0.05; st.ads = 1.0
    st.bot_alive[1] = Int32(1); st.bot_x[1] = -14.2; st.bot_y[1] = 0.0; st.bot_z[1] = 4.4; st.bot_hp[1] = 100.0; st.bot_fire_cd[1] = 99.0
    t1, t2, pen = world_raycast_pen(st, st.px, st.py + st.eye_h, st.pz, -1.0, 0.0, 0.0, 20.0)
    @test pen == Int32(1)
    @test t1 < 2.0 && t2 > 4.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(1), Int32(1), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.ev_wallbang == Int32(1)
    @test st.bot_alive[1] == Int32(1) # 60.9 dmg -> survives 1 wallbang shot!
    @test isapprox(st.bot_hp[1], 100.0 - 105.0 * 0.58; atol=1.5)

    # Thick concrete (Control Room South wall MAT_CONC) must NOT penetrate
    tc1, tc2, cpen = world_raycast_pen(st, 0.2, 1.2, 15.0, 0.0, 0.0, -1.0, 20.0)
    @test cpen == Int32(0) && tc1 == tc2

    # Incoming Hit Flinch: hip = 0.032 rad, Sniper ADS = 0.052 rad, decays rapidly
    st.weapon = WEAP_CARBINE; st.ads = 0.0; st.flinch_pitch = 0.0; st.flinch_yaw = 0.0; st.hp = 100.0
    _damage_player!(st, 15.0, 0.0, 0.0, Int32(1), WEAP_CARBINE, true)
    @test isapprox(st.flinch_pitch, 0.032; atol=1e-6)
    st.weapon = WEAP_SNIPER; st.ads = 1.0; st.flinch_pitch = 0.0
    _damage_player!(st, 15.0, 0.0, 0.0, Int32(1), WEAP_CARBINE, true)
    @test isapprox(st.flinch_pitch, 0.052; atol=1e-6)
    _step!(st, 20)
    @test st.flinch_pitch < 0.005
end

@testset "13. 7-Kill Harrier Streak, Rotation-Invariant Sonar UAV & Final Killcam Buffer" begin
    st = create_empty_snap_state()
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end

    # 13A. 7-Kill Harrier Unlock & Sky-LOS Kills
    st.streak = Int32(6); st.kills = Int32(6)
    st.bot_alive[1] = Int32(1); st.bot_hp[1] = 10.0
    _award_player_kill!(st, Int32(1), false, WEAP_CARBINE)
    @test st.streak == Int32(7)
    @test st.streak_harrier_ready == Int32(1)
    @test st.ev_streak == Int32(5)
    # Call Harrier via BTN_EXTRA_HARRIER; place exposed Bot 2 outside in open yard
    st.bot_alive[2] = Int32(1); st.bot_x[2] = 6.5; st.bot_y[2] = 0.0; st.bot_z[2] = -16.8; st.bot_hp[2] = 100.0; st.bot_fire_cd[2] = 99.0
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), BTN_EXTRA_HARRIER)
    @test st.harrier_timer > 21.0f0
    @test isapprox(st.harrier_y, 16.5; atol=0.1)
    kills_before = st.kills
    saw_hshot = false
    for _ in 1:90
        if st.bot_alive[2] == Int32(1); st.bot_x[2] = 6.5; st.bot_y[2] = 0.0; st.bot_z[2] = -16.8; end
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
        if st.ev_harrier_shot == Int32(1); saw_hshot = true; end
    end
    @test saw_hshot
    @test st.kills == kills_before + Int32(1)
    @test st.bot_alive[2] == Int32(0)

    # 13B. Rotation-Invariant Radial Sonar UAV: identical sweep timing at yaw = 0 and yaw = 2.1 rad!
    sweep_times = Float64[]
    for test_yaw in (0.0, 2.1)
        snap_start_match!(st, WEAP_CARBINE)
        for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
        st.px = 0.0; st.py = 0.0; st.pz = 15.0; st.yaw = test_yaw
        st.bot_alive[1] = Int32(1); st.bot_x[1] = 14.0; st.bot_y[1] = 0.0; st.bot_z[1] = 15.0 # exactly 14.0m away -> r_norm = 0.5
        st.uav_ready = Int32(1)
        snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(1), Int32(0))
        t_el = 0.0
        for _ in 1:150
            st.bot_x[1] = 14.0; st.bot_z[1] = 15.0
            snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
            t_el += 0.016
            if st.bot_uav_age[1] < 0.05; break; end
        end
        push!(sweep_times, t_el)
    end
    @test isapprox(sweep_times[1], sweep_times[2]; atol=0.02)
    @test isapprox(sweep_times[1], IW4_UAV_SWEEP_PERIOD * 0.5; atol=0.1)

    # 13C. Final Killcam Circular Replay Buffer (KC_LEN = 240, 3.6s playback -> Victory mode == 2)
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    _step!(st, 40) # Record 40 frames into killcam circular buffer
    @test st.kc_count == Int32(40)
    st.kills = st.score_limit - Int32(1)
    st.bot_alive[1] = Int32(1); st.bot_hp[1] = 10.0
    _award_player_kill!(st, Int32(1), true, WEAP_CARBINE)
    @test st.kc_active == Int32(1)
    @test st.mode == Int32(1) # Still in killcam before transitioning to Victory!
    @test st.kc_killer == Int32(0) && st.kc_victim == Int32(1)
    # Play 2.0s -> still in killcam
    _step!(st, 125; dt=0.016)
    @test st.kc_active == Int32(1)
    # Finish remaining 1.8s -> transitions cleanly to Victory (mode == 2)
    _step!(st, 120; dt=0.016)
    @test st.kc_active == Int32(0)
    @test st.mode == Int32(2)
end

@testset "14. Smart Bot AI (FOV, Ninja Stealth, Loadouts, Shelter) & Round 2 WasmTarget Audit" begin
    st = create_empty_snap_state()
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)

    # 14A. Distinct bot loadouts (M4, UMP-45, Intervention)
    snap_start_match!(st, WEAP_CARBINE)
    @test st.bot_weap[1] == WEAP_CARBINE
    @test st.bot_weap[2] == WEAP_SMG
    @test st.bot_weap[3] == WEAP_SNIPER
    @test st.bot_ammo[3] == Int32(5)

    # 14B. 125-deg Forward FOV Cone & Footstep Hearing vs Ninja Stealth (perk3 == 1)
    # Place player BEHIND Bot 1 (at 6.5m distance) while Bot 1 faces North (yaw = 0)
    # With Ninja (perk3 == 1): sprinting behind bot does NOT alert bot or let bot see player!
    snap_set_loadout!(st, WEAP_CARBINE, Int32(1), Int32(0), Int32(1)) # Ninja!
    snap_start_match!(st, WEAP_CARBINE)
    for b in 2:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.bot_alive[1] = Int32(1); st.bot_x[1] = -9.5; st.bot_y[1] = 0.0; st.bot_z[1] = 8.0; st.bot_yaw[1] = 0.0 # Facing North (-Z)
    st.bot_wp[1] = Int32(12); st.bot_goal_wp[1] = Int32(12); st.bot_alert_t[1] = 0.0; st.bot_target[1] = Int32(-1)
    st.px = -9.5; st.py = 0.0; st.pz = 14.5; st.yaw = 0.0 # Behind bot (+Z), 6.5m away
    snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.bot_alert_t[1] == 0.0
    @test st.bot_target[1] == Int32(-1) # Outside 125-deg FOV AND silent Ninja footsteps!

    # Without Ninja (perk3 == 0): sprinting within 9.5m immediately alerts bot via footsteps!
    st.perk3 = Int32(0)
    st.vx = 0.0; st.vz = -6.0; st.sprinting = Int32(1)
    snap_tick!(st, 0.016, 1.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(1), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.bot_alert_t[1] > 1.0

    # 14C. Airstrike Shelter Seeking: exposed bot re-paths to nearest sheltered indoor waypoint via Floyd-Warshall!
    snap_start_match!(st, WEAP_CARBINE)
    for b in 2:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end
    st.bot_alive[1] = Int32(1); st.bot_x[1] = 0.0; st.bot_y[1] = 0.0; st.bot_z[1] = 4.3; st.bot_wp[1] = Int32(17); st.bot_goal_wp[1] = Int32(17)
    st.strike_timer = 2.5
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.wp_sheltered[st.bot_goal_wp[1]] == Int32(1) # Chose sheltered indoor waypoint (e.g. Control Room)!

    # 14D. Round 2 Full WasmTarget Type Stability & Zero-Allocation Tick Check
    function _check_wasm_typed2(f, sig, expect_ret)
        ct = code_typed(f, sig)
        @test length(ct) == 1
        ir, ret_t = ct[1]
        @test ret_t === expect_ret
        bad = 0
        for (stmt, t) in zip(ir.code, ir.ssavaluetypes)
            stmt isa Core.GotoNode && continue
            stmt isa Core.GotoIfNot && continue
            stmt isa Core.ReturnNode && continue
            if stmt isa Expr && stmt.head === :invoke
                continue
            end
            if t === Any || (t isa Union)
                bad += 1
            end
        end
        @test bad == 0
    end
    _check_wasm_typed2(snap_tick!, (SnapSimState, Float64, Float64, Float64, Float64, Float64, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32), Nothing)
    _check_wasm_typed2(world_raycast_pen, (SnapSimState, Float64, Float64, Float64, Float64, Float64, Float64, Float64), Tuple{Float64, Float64, Int32})
    _check_wasm_typed2(_compute_nav_paths!, (SnapSimState,), Nothing)
    _check_wasm_typed2(_do_player_melee!, (SnapSimState,), Nothing)
    _check_wasm_typed2(_tick_grenades!, (SnapSimState, Float64), Nothing)
    _check_wasm_typed2(_tick_harrier!, (SnapSimState, Float64), Nothing)
    _check_wasm_typed2(_tick_domination!, (SnapSimState, Float64), Nothing)
    _check_wasm_typed2(_tick_killcam!, (SnapSimState, Float64), Nothing)
    _check_wasm_typed2(_record_killcam_frame!, (SnapSimState,), Nothing)
    _check_wasm_typed2(_damage_player!, (SnapSimState, Float64, Float64, Float64, Int32, Int32, Bool), Nothing)
    _check_wasm_typed2(snap_set_remote_player!, (SnapSimState, Int32, Int32, Float64, Float64, Float64, Float64, Float64, Float64, Int32, Int32, Int32, Int32, Int32), Nothing)
    _check_wasm_typed2(snap_init_map!, (SnapSimState, Int32, Int32), Nothing)
    _check_wasm_typed2(equip_weapon!, (SnapSimState, Int32), Nothing)
    _check_wasm_typed2(snap_swap_weapon!, (SnapSimState, Int32), Nothing)

    # Runtime zero-allocation verification inside hot tick function!
    snap_init_map!(st, MAP_OILYARD, MODE_DOM)
    snap_start_match!(st, WEAP_CARBINE)
    snap_tick!(st, 0.016, 1.0, 0.0, 0.01, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    tick_allocs = @allocated snap_tick!(st, 0.016, 1.0, 0.0, 0.01, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test tick_allocs == 0
end

@testset "15. Round 3: Loadout Integrity, Clean Spawn, 8-Slot Smooth MP, Kill Credit, Smooth Killcam & Audit" begin
    st = create_empty_snap_state()
    ensure_snap_buffers!(st)

    # 1. Clean spawn reset: zero red damage tint, flinch, or stun bleeding into spawn
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st, WEAP_SNIPER)
    st.hp = 35.0; st.hurt_flash = 0.72; st.hurt_dir = 1.2
    st.flinch_pitch = 0.08; st.flinch_yaw = -0.05; st.player_stun_t = 1.4f0
    reset_sim!(st)
    @test st.hp == 100.0
    @test st.hurt_flash == 0.0
    @test st.hurt_dir == 0.0
    @test st.flinch_pitch == 0.0
    @test st.flinch_yaw == 0.0
    @test st.player_stun_t == 0.0f0

    # Strict class loadout integrity in snap_tick!: Sniper class cannot swap to unequipped SMG/Carbine via req_weapon
    @test st.class_primary == WEAP_SNIPER && st.class_secondary == WEAP_DEAGLE
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), WEAP_SMG, Int32(0), Int32(0))
    @test st.weapon == WEAP_SNIPER
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), WEAP_DEAGLE, Int32(0), Int32(0))
    @test st.weapon == WEAP_DEAGLE
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), WEAP_SNIPER, Int32(0), Int32(0))
    @test st.weapon == WEAP_SNIPER

    # 2. Compact 1..7 Remote Mapping supporting Server Slot 8 + Smooth 100ms Interpolation (incl. shortest-arc yaw)
    snap_set_remote_player!(st, Int32(8), Int32(1), 2.0, 0.0, -4.0, 3.05, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(0), Int32(1), Int32(0))
    r8 = snap_find_remote_slot(st, Int32(8))
    @test r8 >= Int32(1) && r8 <= MAX_REMOTES
    @test st.rem_slot[r8] == Int32(8)
    @test isapprox(st.rem_x[r8], 2.0; atol=1e-6)

    # Pose update for already-active remote slot 8 (crossing +-pi yaw boundary!)
    snap_set_remote_player!(st, Int32(8), Int32(1), 4.0, 0.0, -4.0, -3.05, 0.1, 100.0, Int32(2), WEAP_CARBINE, Int32(0), Int32(1), Int32(0))
    @test st.rem_interp_t[r8] == 0.0f0
    @test isapprox(st.rem_prev_x[r8], 2.0; atol=1e-6)
    @test isapprox(st.rem_tgt_x[r8], 4.0; atol=1e-6)
    snap_tick!(st, 0.0275, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    # Halfway through 0.055s window: x ~ 3.0, yaw crossed pi (abs(yaw) > 3.0, never jumped through 0!)
    @test isapprox(st.rem_x[r8], 3.0; atol=0.05)
    @test abs(st.rem_yaw[r8]) > 3.0
    snap_tick!(st, 0.030, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test isapprox(st.rem_x[r8], 4.0; atol=1e-4)

    # 3. Authoritative Remote Kill Credit (snap_mp_credit_kill!) in TDM + Streak + Killfeed + Between-Frame Flush
    snap_init_map!(st, MAP_OILYARD, MODE_TDM)
    snap_start_match!(st, WEAP_CARBINE)
    snap_mp_credit_kill!(st, Int32(8), Int32(1), Int32(1), WEAP_CARBINE)
    @test st.kills == Int32(1)
    @test st.score == Int32(100) # headshot kill
    @test st.streak == Int32(1)
    @test st.team_score_a == Int32(1)
    @test st.ev_kill == Int32(1)
    @test st.hit_kind == Int32(4)
    @test isapprox(st.hit_timer, 0.24; atol=1e-6)
    @test st.ev_wallbang == Int32(1)
    @test st.ev_medal == Int32(1) # First Blood
    @test st.ev_kf_count == Int32(1)
    @test st.ev_kf_killer[1] == Int32(0) && st.ev_kf_victim[1] == Int32(108) && st.ev_kf_weap[1] == WEAP_CARBINE && st.ev_kf_head[1] == Int32(1)
    # Between-frame latch flushes cleanly into next tick (then clears on following tick!)
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.ev_kill == Int32(1) && st.ev_kf_count >= Int32(1) && st.ev_kf_victim[1] == Int32(108)
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.ev_kill == Int32(0)

    # 3-kill streak awards UAV
    snap_mp_credit_kill!(st, Int32(8), Int32(0), Int32(0), WEAP_DEAGLE)
    snap_mp_credit_kill!(st, Int32(8), Int32(0), Int32(0), WEAP_DEAGLE)
    @test st.kills == Int32(3) && st.streak == Int32(3) && st.uav_ready == Int32(1) && st.ev_streak == Int32(1)

    # 4. Authoritative Incoming MP Damage, Directional Hurt Arc, Flinch & Death (snap_mp_apply_dmg!)
    snap_set_remote_player!(st, Int32(8), Int32(1), st.px + 6.0, st.py, st.pz, 0.0, 0.0, 100.0, Int32(2), WEAP_SMG, Int32(1), Int32(0), Int32(0))
    st.yaw = 0.0; st.hp = 100.0; st.flinch_pitch = 0.0
    snap_mp_apply_dmg!(st, 42.0f0, Int32(0), Int32(8), WEAP_SMG)
    @test isapprox(st.hp, 58.0; atol=1e-4)
    @test isapprox(st.hurt_flash, 0.72; atol=1e-6)
    @test isapprox(st.hurt_dir, pi * 0.5; atol=0.05) # shooter directly to +X (right)
    @test st.flinch_pitch > 0.02
    snap_mp_apply_dmg!(st, 60.0f0, Int32(1), Int32(8), WEAP_SMG)
    @test st.hp == 0.0 && st.deaths == Int32(1) && st.ev_player_died == Int32(1)
    @test st.ev_kf_killer[st.ev_kf_count] == Int32(108) && st.ev_kf_victim[st.ev_kf_count] == Int32(0) && st.ev_kf_weap[st.ev_kf_count] == WEAP_SMG
    # Clear remote slot 8
    snap_set_remote_player!(st, Int32(8), Int32(0), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Int32(2), WEAP_SMG, Int32(0), Int32(0), Int32(0))
    @test snap_find_remote_slot(st, Int32(8)) == Int32(0)

    # 5. Smooth 0.45x Slow-Mo Interpolated Final Killcam + kc_bot_alive bitmask + kc_killer_id
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st, WEAP_CARBINE)
    st.bot_alive[1] = Int32(1); st.bot_alive[2] = Int32(0); st.bot_alive[3] = Int32(1)
    for k in 1:10
        st.px = Float64(k) * 0.5
        st.bot_x[1] = Float64(k) * 0.4
        _record_killcam_frame!(st)
    end
    @test (st.kc_bot_alive[1] & Int32(1)) != Int32(0)
    @test (st.kc_bot_alive[1] & Int32(2)) == Int32(0)
    @test (st.kc_bot_alive[1] & Int32(4)) != Int32(0)
    _trigger_final_killcam!(st, Int32(1), Int32(0), WEAP_SMG)
    @test st.kc_active == Int32(1) && st.kc_killer_id == Int32(1)
    _tick_killcam!(st, 2.55) # inside 0.45x slow-mo window [2.4, 3.6s]
    @test st.kc_play_idx >= Int32(1) && st.kc_play_idx1 >= Int32(1)
    @test st.kc_play_frac >= 0.0f0 && st.kc_play_frac <= 1.0f0

    # 6. Round 3 WasmTarget Type Stability & Zero Allocations + Zero Em-Dash Audit
    function _check_wasm_typed3(f, sig, expect_ret)
        ct = code_typed(f, sig)
        @test length(ct) == 1
        ir, ret_t = ct[1]
        @test ret_t === expect_ret
        bad = 0
        for (stmt, t) in zip(ir.code, ir.ssavaluetypes)
            stmt isa Core.GotoNode && continue
            stmt isa Core.GotoIfNot && continue
            stmt isa Core.ReturnNode && continue
            if stmt isa Expr && stmt.head === :invoke
                continue
            end
            if t === Any || (t isa Union)
                bad += 1
            end
        end
        @test bad == 0
    end
    _check_wasm_typed3(snap_find_remote_slot, (SnapSimState, Int32), Int32)
    _check_wasm_typed3(snap_mp_credit_kill!, (SnapSimState, Int32, Int32, Int32, Int32), Nothing)
    _check_wasm_typed3(snap_mp_apply_dmg!, (SnapSimState, Float32, Int32, Int32, Int32), Nothing)
    snap_start_match!(st, WEAP_CARBINE)
    snap_set_remote_player!(st, Int32(8), Int32(1), 1.0, 0.0, 2.0, 0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    @test (@allocated snap_set_remote_player!(st, Int32(8), Int32(1), 1.5, 0.0, 2.0, 0.1, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(0), Int32(0), Int32(0))) == 0
    @test (@allocated snap_mp_credit_kill!(st, Int32(8), Int32(0), Int32(0), WEAP_CARBINE)) == 0
    @test (@allocated snap_mp_apply_dmg!(st, 10.0f0, Int32(0), Int32(8), WEAP_CARBINE)) == 0
    sim_src = read(joinpath(@__DIR__, "..", "SnapSim.jl"), String)
    @test !occursin("\u2014", sim_src)
    @test !occursin("\u2013", sim_src)
end

println("ALL Round 1 + Round 2 + Round 3 SnapSim Physics, 3 Maps, 4 Modes, Smooth MP, Smooth Killcam & WasmTarget tests PASSED!")


@testset "16. Round 4: Concourse Roof Shelter, Empty-Mag Auto-Reload, Stance Hitboxes & Slot Spawns" begin
    st = create_empty_snap_state()
    snap_init_map!(st, MAP_CONCOURSE, MODE_TDM)
    # Indoor terminal floor under vaulted roof must be sky-occluded against airstrikes
    @test world_raycast(st, -8.0, 1.5, 4.0, 0.0, 1.0, 0.0, 26.0) < 6.0
    # Tarmac outside x > 2.4 remains open sky
    @test world_raycast(st, 10.0, 1.5, 4.0, 0.0, 1.0, 0.0, 26.0) >= 25.5

    # Differentiated spawns for Slot 1 vs Slot 2
    st.player_slot = Int32(1); st.player_team = Int32(1)
    _set_initial_map_spawn!(st)
    p1x, p1z = st.px, st.pz
    st.player_slot = Int32(2); st.player_team = Int32(2)
    _set_initial_map_spawn!(st)
    @test hypot(st.px - p1x, st.pz - p1z) > 12.0

    # Empty-mag click initiates auto-reload when reserve > 0, else dry-fire
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st, WEAP_CARBINE)
    st.ammo_mag[1] = Int32(0); st.ammo_res[1] = Int32(30); st.reload_timer = 0.0
    _fire_player_weapon!(st)
    @test st.reload_timer > 0.0 && st.ev_reload == Int32(1)
    st.ammo_mag[1] = Int32(0); st.ammo_res[1] = Int32(0); st.reload_timer = 0.0
    _fire_player_weapon!(st)
    @test st.ev_dry_fire == Int32(1)

    # Remote prone hitbox shrinks vertically (standing head ray misses prone remote)
    snap_set_remote_player!(st, Int32(2), Int32(1), -10.0, 0.0, 4.0, 0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(8), Int32(0), Int32(0))
    hk, _, _, _ = _raycast_enemies(st, -10.0, 1.55, 10.0, 0.0, 0.0, -1.0, 0.0, 20.0)
    @test hk != Int32(2)
    # Low ray hits prone remote cleanly
    hk2, _, _, _ = _raycast_enemies(st, -10.0, 0.45, 10.0, 0.0, 0.0, -1.0, 0.0, 20.0)
    @test hk2 == Int32(2)
end


@testset "17. Round 5: Dry-Fire Reset, Remote Tracer Stance Bitmask & Multi-Target Blast Hit Queue" begin
    st = create_empty_snap_state()
    snap_init_map!(st, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st.bot_alive[b] = Int32(0); st.bot_respawn[b] = 99.0; end

    # 1. Dry-fire fires once on empty-ammo click and clears to 0 on next tick with fire released
    st.ammo_mag[1] = Int32(0); st.ammo_res[1] = Int32(0)
    st.fire_cd = 0.0; st.reload_timer = 0.0; st.prev_fire = Int32(0)
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(1), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.ev_dry_fire == Int32(1)
    snap_tick!(st, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st.ev_dry_fire == Int32(0)

    # 2. Remote firing tracer stance bitmask (1=stand -> 1.28, 3=ADS stand -> 1.28, 5=crouch -> 0.92, 9=prone -> 0.42)
    for (slot_i, flag_bits, expect_y) in (
        (Int32(2), Int32(1), 1.28),
        (Int32(3), Int32(3), 1.28),
        (Int32(4), Int32(5), 0.92),
        (Int32(5), Int32(9), 0.42),
    )
        ti = st.tr_next
        snap_set_remote_player!(st, slot_i, Int32(1), -8.0, 0.0, 8.0, 0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, flag_bits, Int32(0), Int32(0))
        @test isapprox(st.tr_y0[ti], expect_y; atol=1e-6)
    end

    # 3. Multi-target frag blast delivers authoritative remote hit claims for BOTH human slots across consecutive ticks
    st2 = create_empty_snap_state()
    snap_init_map!(st2, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st2, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st2.bot_alive[b] = Int32(0); st2.bot_respawn[b] = 99.0; end
    snap_set_remote_player!(st2, Int32(2), Int32(1), -9.5, 0.0, 8.0,  0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    snap_set_remote_player!(st2, Int32(3), Int32(1), -9.5, 0.0, 10.0, 0.0, 0.0, 100.0, Int32(2), WEAP_SMG,     Int32(0), Int32(0), Int32(0))
    # Stage an active frag right between both remotes in open lane with 0.01s fuse remaining
    st2.frag_active = Int32(1)
    st2.frag_x = -9.5; st2.frag_y = 0.2; st2.frag_z = 9.0
    st2.frag_vx = 0.0; st2.frag_vy = 0.0; st2.frag_vz = 0.0
    st2.frag_fuse = 0.01
    # Tick 1: frag detonates -> emits first remote hit claim and queues second
    snap_tick!(st2, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    hit1_slot = st2.ev_hit_remote_idx
    hit1_dmg  = st2.ev_hit_remote_dmg
    hit1_weap = st2.ev_hit_remote_weap
    @test hit1_slot in (Int32(2), Int32(3))
    @test hit1_dmg > 100.0
    @test hit1_weap == WEAP_FRAG
    @test st2.rem_hit_q_cnt == Int32(1)
    # Tick 2: pops queued second remote hit claim cleanly
    snap_tick!(st2, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    hit2_slot = st2.ev_hit_remote_idx
    hit2_dmg  = st2.ev_hit_remote_dmg
    hit2_weap = st2.ev_hit_remote_weap
    @test hit2_slot in (Int32(2), Int32(3))
    @test hit2_slot != hit1_slot
    @test hit2_dmg > 100.0
    @test hit2_weap == WEAP_FRAG
    @test st2.rem_hit_q_cnt == Int32(0)
    # Tick 3: queue drained -> no phantom hit
    snap_tick!(st2, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
    @test st2.ev_hit_remote_idx == Int32(-1)

    # WasmTarget type stability & zero allocations for _enqueue_remote_hit! and snap_tick!
    ct_enq = code_typed(_enqueue_remote_hit!, (SnapSimState, Int32, Float64, Int32, Int32))
    @test length(ct_enq) == 1 && ct_enq[1][2] === Nothing
    @test (@allocated _enqueue_remote_hit!(st2, Int32(2), 45.0, Int32(0), WEAP_FRAG)) == 0
    @test (@allocated snap_tick!(st2, 0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))) == 0
end


@testset "18. Round 6: 3-Map Domination Flag Clearance, 8-Slot Unobstructed Spawns & Melee Dead Bitmask" begin
    # 1. All 3 maps x all 3 Domination flags must be completely clear of world colliders
    for map_id in (MAP_OILYARD, MAP_CONCOURSE, MAP_BONEYARD)
        st_f = create_empty_snap_state()
        snap_init_map!(st_f, map_id, MODE_DOM)
        for f in 1:3
            @test !_collides_world(st_f, st_f.flag_x[f], st_f.flag_y[f], st_f.flag_z[f], 0.50, 2.0)
        end
        if map_id == MAP_OILYARD
            @test isapprox(st_f.flag_x[1], -9.4; atol=0.01) && isapprox(st_f.flag_z[1], 11.2; atol=0.01)
            @test !_collides_world(st_f, st_f.flag_x[1], 0.0, st_f.flag_z[1], 0.65, 2.2)
        end
    end

    # 2. All 3 maps x all 8 MP slots in BOTH FFA and TDM: unobstructed, distinct, team-separated, freely walkable
    for map_id in (MAP_OILYARD, MAP_CONCOURSE, MAP_BONEYARD)
        # 2a. FFA: all 8 slots distinct (>= 1.0m apart), unobstructed, and > 1.5m free forward + right-strafe walk
        ffa_pts = Tuple{Float64, Float64}[]
        st_m = create_empty_snap_state()
        snap_init_map!(st_m, map_id, MODE_FFA)
        for slot in Int32(1):Int32(8)
            st_m.player_slot = slot
            st_m.player_team = Int32(1)
            _set_initial_map_spawn!(st_m)
            px0, py0, pz0, yaw0 = st_m.px, st_m.py, st_m.pz, st_m.yaw
            push!(ffa_pts, (px0, pz0))
            if map_id == MAP_OILYARD && slot == Int32(1)
                @test isapprox(px0, -13.8; atol=0.01) && isapprox(pz0, 12.2; atol=0.01)
            end
            @test !_collides_world(st_m, px0, py0, pz0, PLR_RADIUS, PLR_STAND_H)
            @test !_collides_world(st_m, px0, py0, pz0, 0.80, PLR_STAND_H)

            for (mf, mr) in ((1.0, 0.0), (0.0, 1.0))
                st_w = create_empty_snap_state()
                snap_init_map!(st_w, map_id, MODE_FFA)
                snap_start_match!(st_w, WEAP_CARBINE)
                for b in 1:Int(SNAP_NUM_BOTS); st_w.bot_alive[b] = Int32(0); st_w.bot_respawn[b] = 99.0; end
                st_w.player_slot = slot
                st_w.player_team = Int32(1)
                _set_initial_map_spawn!(st_w)
                st_w.vx = 0.0; st_w.vy = 0.0; st_w.vz = 0.0
                sx, sz = st_w.px, st_w.pz
                for _ in 1:38
                    snap_tick!(st_w, 0.016, mf, mr, 0.0, 0.0, Int32(0), STANCE_STAND, Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), Int32(0))
                end
                @test hypot(st_w.px - sx, st_w.pz - sz) > 1.5
            end
        end
        for i in 1:8, j in (i + 1):8
            @test hypot(ffa_pts[i][1] - ffa_pts[j][1], ffa_pts[i][2] - ffa_pts[j][2]) >= 1.0
        end

        # 2b. TDM: Team 1 (slots 1,3,5,7) and Team 2 (slots 2,4,6,8) cleanly separated on opposite sides and distinct
        t1_pts = Tuple{Float64, Float64}[]
        t2_pts = Tuple{Float64, Float64}[]
        st_t = create_empty_snap_state()
        snap_init_map!(st_t, map_id, MODE_TDM)
        for slot in Int32(1):Int32(8)
            team = (slot & Int32(1)) == Int32(1) ? Int32(1) : Int32(2)
            st_t.player_slot = slot
            st_t.player_team = team
            _set_initial_map_spawn!(st_t)
            @test !_collides_world(st_t, st_t.px, st_t.py, st_t.pz, PLR_RADIUS, PLR_STAND_H)
            if team == Int32(1)
                @test st_t.px < 0.0 && st_t.pz > 0.0
                push!(t1_pts, (st_t.px, st_t.pz))
            else
                @test st_t.px > 0.0 && st_t.pz < 0.0
                push!(t2_pts, (st_t.px, st_t.pz))
            end
        end
        for pts in (t1_pts, t2_pts)
            for i in 1:length(pts), j in (i + 1):length(pts)
                @test hypot(pts[i][1] - pts[j][1], pts[i][2] - pts[j][2]) >= 1.0
            end
        end
        # Even consecutive slots on Team 1 (slots 1..4) never spill onto Team 2 side and stay distinct
        t1_seq = Tuple{Float64, Float64}[]
        for slot in Int32(1):Int32(4)
            st_t.player_slot = slot
            st_t.player_team = Int32(1)
            _set_initial_map_spawn!(st_t)
            @test st_t.px < 0.0 && st_t.pz > 0.0
            push!(t1_seq, (st_t.px, st_t.pz))
        end
        for i in 1:4, j in (i + 1):4
            @test hypot(t1_seq[i][1] - t1_seq[j][1], t1_seq[i][2] - t1_seq[j][2]) >= 1.0
        end
    end

    # 3. Melee remote alive bitmask guard: dead-flagged remote (rem_flags & 16 != 0) cannot be lunged/hit
    st_melee = create_empty_snap_state()
    snap_init_map!(st_melee, MAP_OILYARD, MODE_FFA)
    snap_start_match!(st_melee, WEAP_CARBINE)
    for b in 1:Int(SNAP_NUM_BOTS); st_melee.bot_alive[b] = Int32(0); st_melee.bot_respawn[b] = 99.0; end
    st_melee.px = -13.8; st_melee.py = 0.0; st_melee.pz = 12.2; st_melee.yaw = 0.0; st_melee.pitch = 0.0
    # Dead-flagged remote directly in front at 1.2m
    snap_set_remote_player!(st_melee, Int32(2), Int32(1), -13.8, 0.0, 11.0, 0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(16), Int32(0), Int32(0))
    st_melee.ev_hit_remote_idx = Int32(-1)
    _do_player_melee!(st_melee)
    @test st_melee.ev_hit_remote_idx == Int32(-1)
    # Alive remote (flags == 0) at same spot IS hit by melee
    st_melee.melee_timer = 0.0f0
    snap_set_remote_player!(st_melee, Int32(2), Int32(1), -13.8, 0.0, 11.0, 0.0, 0.0, 100.0, Int32(2), WEAP_CARBINE, Int32(0), Int32(0), Int32(0))
    _do_player_melee!(st_melee)
    @test st_melee.ev_hit_remote_idx == Int32(2)
    @test st_melee.ev_hit_remote_weap == WEAP_MELEE

    # 4. WasmTarget type stability & zero allocations
    ct_sp = code_typed(_set_initial_map_spawn!, (SnapSimState,))
    @test length(ct_sp) == 1 && ct_sp[1][2] === Nothing
    @test (@allocated _set_initial_map_spawn!(st_melee)) == 0
    @test (@allocated _do_player_melee!(st_melee)) == 0
end

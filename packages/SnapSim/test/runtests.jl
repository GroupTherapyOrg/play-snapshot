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

println("ALL Round 1 SnapSim Physics, Gunplay, Colliders, Radar, Airstrike & Vertical FFA AI tests PASSED!")

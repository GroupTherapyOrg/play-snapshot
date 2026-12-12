# SnapRadar.jl (SnapEngine) - Pure-Julia Authentic MW2 Radar Projection & Hurt Arc
# Zero wallhack: shows ONLY unsuppressed gunfire pings, periodic radial UAV sonar snapshots,
# friendly teammates in team modes, active remote players, and Domination A/B/C flags.
# Zero allocations, statically typed, WasmTarget-safe.

const SNAP_RADAR_RANGE_M     = 18.0f0
const SNAP_RADAR_CLAMP_R     = 0.88f0
const SNAP_RADAR_ELEV_THRESH = 1.4f0
const SNAP_RADAR_SCALE       = 1.0f0 / 36.0f0
const SNAP_RADAR_ARENA_HALF  = 20.2f0

const RADAR_KIND_FIRE_PING   = 1.0f0
const RADAR_KIND_UAV_SWEEP   = 2.0f0
const RADAR_KIND_ALLY        = 3.0f0
const RADAR_KIND_REMOTE_EN   = 4.0f0
const RADAR_KIND_FLAG_NEUT   = 5.0f0
const RADAR_KIND_FLAG_ALLY   = 6.0f0
const RADAR_KIND_FLAG_ENEMY  = 7.0f0

@inline function _push_radar_blip!(
    rs::SnapRenderState,
    blip_cnt::Int32,
    wx::Float64, wy::Float64, wz::Float64,
    px::Float64, py::Float64, pz::Float64,
    cy::Float32, sy::Float32,
    alpha::Float32, kind::Float32, elev_override::Float32, use_override::Bool,
    clamp_r::Float32 = SNAP_RADAR_CLAMP_R,
    radar_range::Float32 = SNAP_RADAR_RANGE_M,
)::Int32
    if blip_cnt >= SNAP_MAX_RADAR_BLIPS
        return blip_cnt
    end
    dx = Float32(wx - px)
    dz = Float32(wz - pz)
    # Rotate into player-centric frame (forward = -Y UP, right = +X RIGHT)
    rel_right = dx * cy + dz * sy
    rel_fwd   = dx * sy - dz * cy
    nx = rel_right / radar_range
    ny = -rel_fwd / radar_range

    rad = sqrt(nx * nx + ny * ny)
    clamped = 0.0f0
    if rad > clamp_r
        sc = clamp_r / rad
        nx *= sc
        ny *= sc
        clamped = 1.0f0
    end

    elev_sign = if use_override
        elev_override
    else
        dy = Float32(wy - py)
        dy > SNAP_RADAR_ELEV_THRESH ? 1.0f0 : (dy < -SNAP_RADAR_ELEV_THRESH ? -1.0f0 : 0.0f0)
    end

    o = blip_cnt * Int32(6) + Int32(1)
    @inbounds begin
        rs.radar_blip_buf[o]             = nx
        rs.radar_blip_buf[o + Int32(1)]  = ny
        rs.radar_blip_buf[o + Int32(2)]  = alpha
        rs.radar_blip_buf[o + Int32(3)]  = elev_sign
        rs.radar_blip_buf[o + Int32(4)]  = kind
        rs.radar_blip_buf[o + Int32(5)]  = clamped
    end
    return blip_cnt + Int32(1)
end

function snap_compute_radar!(rs::SnapRenderState, st::SnapSimState)::Nothing
    yaw32 = Float32(st.yaw)
    cy = cos(yaw32)
    sy = sin(yaw32)
    px = st.px
    py = st.py
    pz = st.pz

    # Per-map rectangular bounds & adaptive radar range (zero hardcoded arena constants!)
    ahx = Float32(st.arena_hx > 1.0 ? st.arena_hx : 20.2)
    ahz = Float32(st.arena_hz > 1.0 ? st.arena_hz : 20.2)
    max_h = ahx > ahz ? ahx : ahz
    radar_range = max_h <= 21.0f0 ? SNAP_RADAR_RANGE_M : (max_h <= 25.0f0 ? 22.0f0 : (max_h >= 40.0f0 ? 30.0f0 : 26.0f0))
    rs.radar_scale = 1.0f0 / (2.0f0 * radar_range)
    rs.arena_half  = max_h
    rs.arena_hx    = ahx
    rs.arena_hz    = ahz
    uav_rng = Float32(st.uav_sonar_range > 1.0 ? st.uav_sonar_range : 28.0)
    rs.uav_sonar_r = st.uav_timer > 0.0 ? Float32(st.uav_sweep_phase) * uav_rng : 0.0f0

    blip_cnt = Int32(0)

    # 1. Bot Blips (allies always visible in team modes; hostiles ONLY on fire ping or UAV sonar!)
    bot_lim = st.active_bot_count < Int32(0) ? Int32(0) : (st.active_bot_count > SNAP_NUM_BOTS ? SNAP_NUM_BOTS : st.active_bot_count)
    b = Int32(1)
    while b <= bot_lim
        @inbounds alive = st.bot_alive[b]
        if alive == Int32(1) && blip_cnt < SNAP_MAX_RADAR_BLIPS
            @inbounds bteam = st.bot_team[b]
            hostile = _is_hostile_teams(st.mode_id, st.player_team, bteam)
            if !hostile
                @inbounds begin
                    bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
                end
                blip_cnt = _push_radar_blip!(
                    rs, blip_cnt, bx, by, bz, px, py, pz, cy, sy,
                    0.95f0, RADAR_KIND_ALLY, 0.0f0, false, SNAP_RADAR_CLAMP_R, radar_range,
                )
            else
                @inbounds begin
                    fire_ping = st.bot_fire_ping[b]
                    uav_age   = st.bot_uav_age[b]
                end
                if fire_ping > 0.0
                    @inbounds begin
                        bx = st.bot_x[b]; by = st.bot_y[b]; bz = st.bot_z[b]
                    end
                    alpha = snap_clamp32(Float32(fire_ping / 1.8), 0.25f0, 1.0f0)
                    blip_cnt = _push_radar_blip!(
                        rs, blip_cnt, bx, by, bz, px, py, pz, cy, sy,
                        alpha, RADAR_KIND_FIRE_PING, 0.0f0, false, SNAP_RADAR_CLAMP_R, radar_range,
                    )
                elseif uav_age >= 0.0 && uav_age < IW4_UAV_SWEEP_PERIOD
                    @inbounds begin
                        bx = st.bot_uav_x[b]; by = st.bot_uav_y[b]; bz = st.bot_uav_z[b]
                    end
                    alpha = snap_clamp32(1.0f0 - Float32(uav_age / IW4_UAV_SWEEP_PERIOD), 0.15f0, 1.0f0)
                    blip_cnt = _push_radar_blip!(
                        rs, blip_cnt, bx, by, bz, px, py, pz, cy, sy,
                        alpha, RADAR_KIND_UAV_SWEEP, 0.0f0, false, SNAP_RADAR_CLAMP_R, radar_range,
                    )
                end
            end
        end
        b += Int32(1)
    end

    # 3. Active Remote Multiplayer Players (allies always shown; hostiles on gunfire or active UAV)
    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds r_act = st.rem_active[r]
        @inbounds r_hp  = st.rem_hp[r]
        @inbounds r_flg = st.rem_flags[r]
        if r_act == Int32(1) && r_hp > 0.0 && (r_flg & Int32(16)) == Int32(0) && blip_cnt < SNAP_MAX_RADAR_BLIPS
            @inbounds begin
                rx_p = st.rem_x[r]; ry_p = st.rem_y[r]; rz_p = st.rem_z[r]
                rteam = st.rem_team[r]
                rfire = st.rem_fire_t[r]
            end
            hostile = _is_hostile_teams(st.mode_id, st.player_team, rteam)
            if !hostile
                blip_cnt = _push_radar_blip!(
                    rs, blip_cnt, rx_p, ry_p, rz_p, px, py, pz, cy, sy,
                    0.95f0, RADAR_KIND_ALLY, 0.0f0, false, SNAP_RADAR_CLAMP_R, radar_range,
                )
            elseif rfire > 0.0
                alpha = snap_clamp32(Float32(rfire / 1.5), 0.35f0, 1.0f0)
                blip_cnt = _push_radar_blip!(
                    rs, blip_cnt, rx_p, ry_p, rz_p, px, py, pz, cy, sy,
                    alpha, RADAR_KIND_REMOTE_EN, 0.0f0, false, SNAP_RADAR_CLAMP_R, radar_range,
                )
            elseif st.uav_timer > 0.0
                blip_cnt = _push_radar_blip!(
                    rs, blip_cnt, rx_p, ry_p, rz_p, px, py, pz, cy, sy,
                    0.85f0, RADAR_KIND_REMOTE_EN, 0.0f0, false, SNAP_RADAR_CLAMP_R, radar_range,
                )
            end
        end
        r += Int32(1)
    end

    # 3. Domination A/B/C Flag Blips emitted LAST so objectives render cleanly on top of unit dots
    # Clamped at 0.80f0 (inside circular rim) so A/B/C glyphs never clip against the outer radar bezel
    if st.mode_id == MODE_DOM
        f = Int32(1)
        while f <= SNAP_NUM_FLAGS
            @inbounds begin
                fx = st.flag_x[f]
                fy = st.flag_y[f]
                fz = st.flag_z[f]
                ow = st.flag_owner[f]
            end
            fkind = ow == Int32(0) ? RADAR_KIND_FLAG_NEUT : (ow == st.player_team ? RADAR_KIND_FLAG_ALLY : RADAR_KIND_FLAG_ENEMY)
            blip_cnt = _push_radar_blip!(
                rs, blip_cnt, fx, fy, fz, px, py, pz, cy, sy,
                1.0f0, fkind, Float32(f), true, 0.80f0, radar_range,
            )
            f += Int32(1)
        end
    end

    rs.radar_blip_count = blip_cnt

    # Rotating North compass pip on rim (World -Z = North, aligned to top when yaw = 0)
    n_ang = -yaw32 - 1.5707964f0
    rs.radar_north_x = cos(n_ang) * 0.86f0
    rs.radar_north_y = sin(n_ang) * 0.86f0

    # Active UAV sweep normalized phase in [0, 1], or -1 when UAV inactive
    if st.uav_timer > 0.0
        rs.radar_sweep_x = snap_clamp32(Float32(st.uav_sweep_phase), 0.0f0, 1.0f0)
    else
        rs.radar_sweep_x = -1.0f0
    end

    # Authentic MW2 directional hurt arc angle (degrees relative to look forward) & alpha
    rs.radar_hurt_deg = Float32(st.hurt_dir * 57.29577951308232)
    rs.radar_hurt_alpha = st.hurt_flash > 0.0 ? snap_clamp32(Float32(st.hurt_flash * 1.6), 0.0f0, 1.0f0) : 0.0f0

    return nothing
end

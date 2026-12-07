# SnapRadar.jl (SnapEngine) - Pure-Julia Authentic MW2 Radar Projection & Hurt Arc
# Zero wallhack: shows ONLY unsuppressed gunfire pings or periodic UAV sweep snapshots.
# Zero allocations, statically typed, WasmTarget-safe.

const SNAP_RADAR_RANGE_M     = 18.0f0
const SNAP_RADAR_CLAMP_R     = 0.88f0
const SNAP_RADAR_ELEV_THRESH = 1.4f0

const RADAR_KIND_FIRE_PING   = 1.0f0
const RADAR_KIND_UAV_SWEEP   = 2.0f0

function snap_compute_radar!(rs::SnapRenderState, st::SnapSimState)::Nothing
    yaw32 = Float32(st.yaw)
    cy = cos(yaw32)
    sy = sin(yaw32)
    px = st.px
    py = st.py
    pz = st.pz

    blip_cnt = Int32(0)
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds alive = st.bot_alive[b]
        if alive == Int32(1) && blip_cnt < SNAP_MAX_RADAR_BLIPS
            @inbounds begin
                fire_ping = st.bot_fire_ping[b]
                uav_age   = st.bot_uav_age[b]
            end
            show_blip = false
            bx = 0.0
            by = 0.0
            bz = 0.0
            alpha = 0.0f0
            kind = 0.0f0

            if fire_ping > 0.0
                show_blip = true
                @inbounds begin
                    bx = st.bot_x[b]
                    by = st.bot_y[b]
                    bz = st.bot_z[b]
                end
                alpha = snap_clamp32(Float32(fire_ping / 1.8), 0.25f0, 1.0f0)
                kind = RADAR_KIND_FIRE_PING
            elseif uav_age >= 0.0 && uav_age < IW4_UAV_SWEEP_PERIOD
                show_blip = true
                @inbounds begin
                    bx = st.bot_uav_x[b]
                    by = st.bot_uav_y[b]
                    bz = st.bot_uav_z[b]
                end
                alpha = snap_clamp32(1.0f0 - Float32(uav_age / IW4_UAV_SWEEP_PERIOD), 0.15f0, 1.0f0)
                kind = RADAR_KIND_UAV_SWEEP
            end

            if show_blip
                dx = Float32(bx - px)
                dz = Float32(bz - pz)
                # Rotate into player-centric frame (forward = -Y UP, right = +X RIGHT)
                rel_right = dx * cy + dz * sy
                rel_fwd   = dx * sy - dz * cy
                nx = rel_right / SNAP_RADAR_RANGE_M
                ny = -rel_fwd / SNAP_RADAR_RANGE_M

                rad = sqrt(nx * nx + ny * ny)
                clamped = 0.0f0
                if rad > SNAP_RADAR_CLAMP_R
                    sc = SNAP_RADAR_CLAMP_R / rad
                    nx *= sc
                    ny *= sc
                    clamped = 1.0f0
                end

                dy = Float32(by - py)
                elev_sign = dy > SNAP_RADAR_ELEV_THRESH ? 1.0f0 : (dy < -SNAP_RADAR_ELEV_THRESH ? -1.0f0 : 0.0f0)

                o = blip_cnt * Int32(6) + Int32(1)
                @inbounds begin
                    rs.radar_blip_buf[o]             = nx
                    rs.radar_blip_buf[o + Int32(1)]  = ny
                    rs.radar_blip_buf[o + Int32(2)]  = alpha
                    rs.radar_blip_buf[o + Int32(3)]  = elev_sign
                    rs.radar_blip_buf[o + Int32(4)]  = kind
                    rs.radar_blip_buf[o + Int32(5)]  = clamped
                end
                blip_cnt += Int32(1)
            end
        end
        b += Int32(1)
    end
    rs.radar_blip_count = blip_cnt

    # Rotating North compass pip on rim (World -Z = North, aligned to top when yaw = 0)
    n_ang = -yaw32 - 1.5707964f0
    rs.radar_north_x = cos(n_ang) * 0.86f0
    rs.radar_north_y = sin(n_ang) * 0.86f0

    # Active UAV sweep bar normalized x in [0, 1], or -1 when UAV inactive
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

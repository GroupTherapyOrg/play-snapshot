# SnapScene.jl (SnapEngine) - Pure-Julia 3D Scene, Camera Dynamics, Particles,
# Killstreaks, Bot/Viewmodel Animation, and WebGPU Flat Buffer Packing.
# Zero per-frame allocations, statically typed, WasmTarget-safe.

const SNAP_MAX_PARTICLES     = Int32(96)
const SNAP_MAX_WISPS         = Int32(28)
const SNAP_WISP_CAP          = Int32(64)
const SNAP_MAX_MESH_SLOTS    = Int32(64)
const SNAP_MESH_SLOT_FLOATS  = Int32(64)   # 256 bytes = WebGPU minUniformBufferOffsetAlignment
const SNAP_VM_MESH_SLOT      = Int32(63)   # Reserved dynamic uniform slot for first-person viewmodel
const SNAP_MAX_INSTANCES     = Int32(1024)
const SNAP_MAX_VM_INSTANCES  = Int32(160)
const SNAP_MAX_RADAR_BLIPS   = Int32(32)

const MESH_KIND_OILYARD      = Int32(0)
const MESH_KIND_EXTERIOR     = Int32(1)
const MESH_KIND_OP_TORSO     = Int32(2)
const MESH_KIND_OP_LEG       = Int32(3)

const PARTICLE_CASING        = Int32(1)
const PARTICLE_DUST          = Int32(2)
const PARTICLE_SPARK         = Int32(3)

# Exact IW4 cg_fov = 65 (4:3 Hor+ -> 50.534 deg vertical FOV)
const IW4_VFOV_DEFAULT_F32   = Float32(2.0 * atan(tan(65.0 * pi / 360.0) * 0.75) * 180.0 / pi)
const IW4_VFOV_ADS_AR_F32    = 39.5f0
const IW4_VFOV_ADS_SMG_F32   = 42.5f0
const IW4_VFOV_SCOPE_F32     = Float32(2.0 * atan(tan(15.0 * pi / 360.0) * 0.75) * 180.0 / pi)

# Scratch matrix offsets inside SnapRenderState.mat_scratch (1-based)
const _MS_VIEW       = Int32(1)
const _MS_PROJ       = Int32(17)
const _MS_LIGHT_VIEW = Int32(33)
const _MS_LIGHT_PROJ = Int32(49)
const _MS_CAM_BASIS  = Int32(65)
const _MS_LOCAL_M    = Int32(81)
const _MS_TMP        = Int32(97)

mutable struct SnapRenderState
    rng::Int32

    # Camera dynamics state
    smooth_cam_y::Float32
    cam_y_snapped::Int32
    prev_cam_mode::Int32
    prev_feet_y::Float32
    prev_feet_vy::Float32
    was_airborne::Int32
    land_dip::Float32
    land_dip_vel::Float32
    strafe_roll::Float32
    sprint_fov_kick::Float32
    vm_sway_x::Float32
    vm_sway_y::Float32
    sniper_bolt_t::Float32
    strike_jet_t::Float32
    strike_blast_done::Int32
    muzzle_light::Vector{Float32}

    # Scratch 4x4 matrices (7 * 16 = 112 floats)
    mat_scratch::Vector{Float32}

    # Particle pool (capacity 96)
    p_active::Vector{Int32}
    p_kind::Vector{Int32}
    p_x::Vector{Float32}
    p_y::Vector{Float32}
    p_z::Vector{Float32}
    p_vx::Vector{Float32}
    p_vy::Vector{Float32}
    p_vz::Vector{Float32}
    p_yaw::Vector{Float32}
    p_pitch::Vector{Float32}
    p_vyaw::Vector{Float32}
    p_vpitch::Vector{Float32}
    p_sx::Vector{Float32}
    p_sy::Vector{Float32}
    p_sz::Vector{Float32}
    p_r::Vector{Float32}
    p_g::Vector{Float32}
    p_b::Vector{Float32}
    p_mat::Vector{Float32}
    p_ttl::Vector{Float32}
    p_max_ttl::Vector{Float32}
    p_cursor::Int32

    # Soft airborne desert wisp pool (capacity 28)
    w_x::Vector{Float32}
    w_y::Vector{Float32}
    w_z::Vector{Float32}
    w_vx::Vector{Float32}
    w_phase::Vector{Float32}
    w_scale::Vector{Float32}

    # Output flat GPU staging buffers
    uni_buf::Vector{Float32}
    mesh_uni_buf::Vector{Float32}
    mesh_draw_slot::Vector{Int32}
    mesh_draw_kind::Vector{Int32}
    mesh_draw_shadow::Vector{Int32}
    mesh_draw_count::Int32
    vm_draw_active::Int32
    vm_draw_weapon::Int32

    inst_buf::Vector{Float32}
    inst_count::Int32
    shadow_cast_count::Int32

    wisp_buf::Vector{Float32}
    wisp_count::Int32

    vm_inst_buf::Vector{Float32}
    vm_inst_count::Int32

    # Radar projection outputs (populated by SnapRadar.jl)
    radar_blip_buf::Vector{Float32}
    radar_blip_count::Int32
    radar_north_x::Float32
    radar_north_y::Float32
    radar_sweep_x::Float32
    radar_hurt_deg::Float32
    radar_hurt_alpha::Float32
end

function create_snap_render_state()::SnapRenderState
    np = Int(SNAP_MAX_PARTICLES)
    nw = Int(SNAP_MAX_WISPS)

    wx = zeros(Float32, nw)
    wy = zeros(Float32, nw)
    wz = zeros(Float32, nw)
    wvx = zeros(Float32, nw)
    wph = zeros(Float32, nw)
    wsc = zeros(Float32, nw)

    # Deterministic spread of 28 soft ground-hugging desert haze ribbons across the yard
    i = Int32(1)
    while i <= SNAP_MAX_WISPS
        fi = Float32(i - Int32(1))
        @inbounds begin
            wx[i]  = mod(fi * 17.3f0, 44.0f0) - 22.0f0
            wy[i]  = 0.55f0 + mod(fi * 1.17f0, 3.2f0)
            wz[i]  = mod(fi * 29.7f0, 44.0f0) - 22.0f0
            wvx[i] = 0.42f0 + Float32(mod(i, Int32(5))) * 0.11f0
            wph[i] = fi * 1.37f0
            wsc[i] = 1.65f0 + Float32(mod(i, Int32(4))) * 0.48f0
        end
        i += Int32(1)
    end

    return SnapRenderState(
        Int32(417931),
        1.524f0, Int32(0), Int32(-1), 0.0f0, 0.0f0, Int32(0),
        0.0f0, 0.0f0, 0.0f0, 0.0f0,
        0.0f0, 0.0f0, 0.0f0, 0.0f0, Int32(0),
        zeros(Float32, 4),
        zeros(Float32, 112),
        zeros(Int32, np), zeros(Int32, np),
        zeros(Float32, np), zeros(Float32, np), zeros(Float32, np),
        zeros(Float32, np), zeros(Float32, np), zeros(Float32, np),
        zeros(Float32, np), zeros(Float32, np),
        zeros(Float32, np), zeros(Float32, np),
        zeros(Float32, np), zeros(Float32, np), zeros(Float32, np),
        zeros(Float32, np), zeros(Float32, np), zeros(Float32, np),
        zeros(Float32, np), zeros(Float32, np), zeros(Float32, np),
        Int32(1),
        wx, wy, wz, wvx, wph, wsc,
        zeros(Float32, 64),
        zeros(Float32, Int(SNAP_MAX_MESH_SLOTS) * Int(SNAP_MESH_SLOT_FLOATS)),
        zeros(Int32, Int(SNAP_MAX_MESH_SLOTS)),
        zeros(Int32, Int(SNAP_MAX_MESH_SLOTS)),
        zeros(Int32, Int(SNAP_MAX_MESH_SLOTS)),
        Int32(0),
        Int32(0),
        Int32(0),
        zeros(Float32, Int(SNAP_MAX_INSTANCES) * 12),
        Int32(0),
        Int32(0),
        zeros(Float32, Int(SNAP_WISP_CAP) * 8),
        Int32(0),
        zeros(Float32, Int(SNAP_MAX_VM_INSTANCES) * 12),
        Int32(0),
        zeros(Float32, Int(SNAP_MAX_RADAR_BLIPS) * 6),
        Int32(0),
        0.0f0, -0.86f0,
        -1.0f0,
        0.0f0, 0.0f0,
    )
end

@inline function _rs_rand01!(rs::SnapRenderState)::Float32
    s64 = (Int64(rs.rng) * Int64(1664525) + Int64(1013904223)) & Int64(0x7fffffff)
    if s64 == Int64(0)
        s64 = Int64(1234567)
    end
    rs.rng = Int32(s64)
    return Float32(s64) / 2147483647.0f0
end

@inline function _alloc_particle_slot!(rs::SnapRenderState)::Int32
    i = Int32(1)
    while i <= SNAP_MAX_PARTICLES
        @inbounds if rs.p_active[i] == Int32(0)
            return i
        end
        i += Int32(1)
    end
    slot = rs.p_cursor
    rs.p_cursor = slot >= SNAP_MAX_PARTICLES ? Int32(1) : (slot + Int32(1))
    return slot
end

function snap_spawn_casing!(
    rs::SnapRenderState,
    px::Float32, py::Float32, pz::Float32,
    yaw::Float32, pitch::Float32,
    weapon::Int32,
)::Nothing
    cp = cos(pitch); sp = sin(pitch)
    cy = cos(yaw);   syw = sin(yaw)
    fx = syw * cp; fy = sp; fz = -cy * cp
    rx = cy;       ry = 0.0f0; rz = syw
    ux = ry * fz - rz * fy
    uy = rz * fx - rx * fz
    uz = rx * fy - ry * fx

    ox = px + rx * 0.24f0 + ux * (-0.10f0) + fx * 0.42f0
    oy = py + ry * 0.24f0 + uy * (-0.10f0) + fy * 0.42f0
    oz = pz + rz * 0.24f0 + uz * (-0.10f0) + fz * 0.42f0

    r1 = _rs_rand01!(rs)
    r2 = _rs_rand01!(rs)
    r3 = _rs_rand01!(rs)
    r4 = _rs_rand01!(rs)

    sz = weapon == WEAP_SNIPER ? 0.032f0 : (weapon == WEAP_SMG ? 0.018f0 : 0.024f0)
    idx = _alloc_particle_slot!(rs)
    @inbounds begin
        rs.p_active[idx]  = Int32(1)
        rs.p_kind[idx]    = PARTICLE_CASING
        rs.p_x[idx]       = ox
        rs.p_y[idx]       = oy
        rs.p_z[idx]       = oz
        rs.p_vx[idx]      = rx * (1.8f0 + r1 * 0.8f0) + fx * 0.3f0
        rs.p_vy[idx]      = 1.5f0 + r2 * 0.7f0
        rs.p_vz[idx]      = rz * (1.8f0 + r1 * 0.8f0) + fz * 0.3f0
        rs.p_yaw[idx]     = r3 * 6.2831855f0
        rs.p_pitch[idx]   = r4 * 6.2831855f0
        rs.p_vyaw[idx]    = 14.0f0
        rs.p_vpitch[idx]  = 11.0f0
        rs.p_sx[idx]      = 0.008f0
        rs.p_sy[idx]      = 0.008f0
        rs.p_sz[idx]      = sz
        rs.p_r[idx]       = 0.92f0
        rs.p_g[idx]       = 0.74f0
        rs.p_b[idx]       = 0.30f0
        rs.p_mat[idx]     = 12.0f0
        rs.p_ttl[idx]     = 1.15f0
        rs.p_max_ttl[idx] = 1.15f0
    end
    return nothing
end

function snap_spawn_impact!(
    rs::SnapRenderState,
    ix::Float32, iy::Float32, iz::Float32,
    is_bot::Int32,
)::Nothing
    hit_bot = is_bot != Int32(0)
    count = hit_bot ? Int32(6) : Int32(8)
    k = Int32(0)
    while k < count
        ang = _rs_rand01!(rs) * 6.2831855f0
        spd = (hit_bot ? 1.8f0 : 2.8f0) * (0.4f0 + _rs_rand01!(rs) * 0.8f0)
        r_vy = _rs_rand01!(rs)
        r_pit = _rs_rand01!(rs)
        r_sz = _rs_rand01!(rs)
        is_spark = (!hit_bot) && (k < Int32(4))

        idx = _alloc_particle_slot!(rs)
        @inbounds begin
            rs.p_active[idx]  = Int32(1)
            rs.p_kind[idx]    = is_spark ? PARTICLE_SPARK : PARTICLE_DUST
            rs.p_x[idx]       = ix
            rs.p_y[idx]       = iy
            rs.p_z[idx]       = iz
            rs.p_vx[idx]      = cos(ang) * spd
            rs.p_vy[idx]      = is_spark ? (1.2f0 + r_vy * 2.4f0) : (0.5f0 + r_vy * 1.4f0)
            rs.p_vz[idx]      = sin(ang) * spd
            rs.p_yaw[idx]     = ang
            rs.p_pitch[idx]   = r_pit * 3.1415927f0
            rs.p_vyaw[idx]    = 0.0f0
            rs.p_vpitch[idx]  = 0.0f0
            if is_spark
                rs.p_sx[idx] = 0.018f0
                rs.p_sy[idx] = 0.018f0
                rs.p_sz[idx] = 0.065f0
                rs.p_ttl[idx] = 0.24f0
                rs.p_max_ttl[idx] = 0.24f0
                rs.p_r[idx] = 1.0f0
                rs.p_g[idx] = 0.76f0
                rs.p_b[idx] = 0.25f0
                rs.p_mat[idx] = 20.0f0
            else
                ds = 0.07f0 + r_sz * 0.07f0
                rs.p_sx[idx] = ds
                rs.p_sy[idx] = ds
                rs.p_sz[idx] = ds
                rs.p_ttl[idx] = 0.55f0
                rs.p_max_ttl[idx] = 0.55f0
                if hit_bot
                    rs.p_r[idx] = 0.58f0
                    rs.p_g[idx] = 0.10f0
                    rs.p_b[idx] = 0.08f0
                else
                    rs.p_r[idx] = 0.76f0
                    rs.p_g[idx] = 0.67f0
                    rs.p_b[idx] = 0.52f0
                end
                rs.p_mat[idx] = 1.0f0
            end
        end
        k += Int32(1)
    end
    return nothing
end

function _update_particles!(rs::SnapRenderState, fdt::Float32)::Nothing
    drag = snap_max32(0.0f0, 1.0f0 - 2.6f0 * fdt)
    i = Int32(1)
    while i <= SNAP_MAX_PARTICLES
        @inbounds if rs.p_active[i] == Int32(1)
            nttl = rs.p_ttl[i] - fdt
            if nttl <= 0.0f0
                rs.p_active[i] = Int32(0)
                rs.p_ttl[i] = 0.0f0
            else
                rs.p_ttl[i] = nttl
                kind = rs.p_kind[i]
                if kind == PARTICLE_CASING
                    vy = rs.p_vy[i] - 14.0f0 * fdt
                    vx = rs.p_vx[i]
                    vz = rs.p_vz[i]
                    nx = rs.p_x[i] + vx * fdt
                    ny = rs.p_y[i] + vy * fdt
                    nz = rs.p_z[i] + vz * fdt
                    if ny < 0.02f0
                        ny = 0.02f0
                        vy = snap_abs32(vy) * 0.35f0
                        vx *= 0.65f0
                        vz *= 0.65f0
                    end
                    rs.p_x[i] = nx; rs.p_y[i] = ny; rs.p_z[i] = nz
                    rs.p_vx[i] = vx; rs.p_vy[i] = vy; rs.p_vz[i] = vz
                    rs.p_yaw[i]   += rs.p_vyaw[i] * fdt
                    rs.p_pitch[i] += rs.p_vpitch[i] * fdt
                elseif kind == PARTICLE_SPARK
                    vy = rs.p_vy[i] - 11.0f0 * fdt
                    rs.p_vy[i] = vy
                    rs.p_x[i] += rs.p_vx[i] * fdt
                    rs.p_y[i] += vy * fdt
                    rs.p_z[i] += rs.p_vz[i] * fdt
                else
                    vy = rs.p_vy[i] + 0.35f0 * fdt
                    vx = rs.p_vx[i] * drag
                    vz = rs.p_vz[i] * drag
                    rs.p_vx[i] = vx; rs.p_vy[i] = vy; rs.p_vz[i] = vz
                    rs.p_x[i] += vx * fdt
                    rs.p_y[i] += vy * fdt
                    rs.p_z[i] += vz * fdt
                    grow = 0.16f0 * fdt
                    rs.p_sx[i] += grow
                    rs.p_sy[i] += grow
                    rs.p_sz[i] += grow
                end
            end
        end
        i += Int32(1)
    end
    return nothing
end

@inline function _push_inst!(
    rs::SnapRenderState,
    x::Float32, y::Float32, z::Float32, yaw::Float32,
    sx::Float32, sy::Float32, sz::Float32, pitch::Float32,
    r::Float32, g::Float32, b::Float32, mat::Float32,
)::Nothing
    cnt = rs.inst_count
    if cnt >= SNAP_MAX_INSTANCES
        return nothing
    end
    o = cnt * Int32(12) + Int32(1)
    @inbounds begin
        rs.inst_buf[o]              = x
        rs.inst_buf[o + Int32(1)]   = y
        rs.inst_buf[o + Int32(2)]   = z
        rs.inst_buf[o + Int32(3)]   = yaw
        rs.inst_buf[o + Int32(4)]   = sx
        rs.inst_buf[o + Int32(5)]   = sy
        rs.inst_buf[o + Int32(6)]   = sz
        rs.inst_buf[o + Int32(7)]   = pitch
        rs.inst_buf[o + Int32(8)]   = r
        rs.inst_buf[o + Int32(9)]   = g
        rs.inst_buf[o + Int32(10)]  = b
        rs.inst_buf[o + Int32(11)]  = mat
    end
    rs.inst_count = cnt + Int32(1)
    return nothing
end

@inline function _push_vm_inst!(
    rs::SnapRenderState,
    x::Float32, y::Float32, z::Float32, yaw::Float32,
    sx::Float32, sy::Float32, sz::Float32, pitch::Float32,
    r::Float32, g::Float32, b::Float32, mat::Float32,
)::Nothing
    cnt = rs.vm_inst_count
    if cnt >= SNAP_MAX_VM_INSTANCES
        return nothing
    end
    o = cnt * Int32(12) + Int32(1)
    @inbounds begin
        rs.vm_inst_buf[o]              = x
        rs.vm_inst_buf[o + Int32(1)]   = y
        rs.vm_inst_buf[o + Int32(2)]   = z
        rs.vm_inst_buf[o + Int32(3)]   = yaw
        rs.vm_inst_buf[o + Int32(4)]   = sx
        rs.vm_inst_buf[o + Int32(5)]   = sy
        rs.vm_inst_buf[o + Int32(6)]   = sz
        rs.vm_inst_buf[o + Int32(7)]   = pitch
        rs.vm_inst_buf[o + Int32(8)]   = r
        rs.vm_inst_buf[o + Int32(9)]   = g
        rs.vm_inst_buf[o + Int32(10)]  = b
        rs.vm_inst_buf[o + Int32(11)]  = mat
    end
    rs.vm_inst_count = cnt + Int32(1)
    return nothing
end

@inline function _push_segment!(
    rs::SnapRenderState,
    x0::Float32, y0::Float32, z0::Float32,
    x1::Float32, y1::Float32, z1::Float32,
    thick::Float32, r::Float32, g::Float32, b::Float32,
)::Nothing
    dx = x1 - x0
    dy = y1 - y0
    dz = z1 - z0
    len = sqrt(dx * dx + dy * dy + dz * dz)
    if len < 0.02f0
        return nothing
    end
    horiz = sqrt(dx * dx + dz * dz)
    _push_inst!(
        rs,
        (x0 + x1) * 0.5f0, (y0 + y1) * 0.5f0, (z0 + z1) * 0.5f0,
        atan(dx, dz),
        thick, thick, len * 0.5f0,
        -atan(dy, horiz),
        r, g, b, 20.0f0,
    )
    return nothing
end

@inline function _push_weapon_part!(
    rs::SnapRenderState,
    cam_x::Float32, cam_y::Float32, cam_z::Float32,
    yaw::Float32, pitch::Float32,
    lx::Float32, ly::Float32, lz::Float32,
    sx::Float32, sy::Float32, sz::Float32,
    r::Float32, g::Float32, b::Float32, mat::Float32,
    add_pitch::Float32,
)::Nothing
    cp = cos(pitch); sp = sin(pitch)
    cy = cos(yaw);   syw = sin(yaw)
    fx = syw * cp; fy = sp; fz = -cy * cp
    rx = cy; ry = 0.0f0; rz = syw
    ux = ry * fz - rz * fy
    uy = rz * fx - rx * fz
    uz = rx * fy - ry * fx
    _push_vm_inst!(
        rs,
        cam_x + rx * lx + ux * ly + fx * lz,
        cam_y + ry * lx + uy * ly + fy * lz,
        cam_z + rz * lx + uz * ly + fz * lz,
        -yaw, sx, sy, sz, pitch + add_pitch, r, g, b, mat,
    )
    return nothing
end

@inline function _write_mesh_slot_tint!(rs::SnapRenderState, slot::Int32, flash_amt::Float32)::Nothing
    base = slot * SNAP_MESH_SLOT_FLOATS + Int32(1)
    @inbounds begin
        rs.mesh_uni_buf[base + Int32(16)] = 0.0f0
        rs.mesh_uni_buf[base + Int32(17)] = 0.0f0
        rs.mesh_uni_buf[base + Int32(18)] = 0.0f0
        rs.mesh_uni_buf[base + Int32(19)] = flash_amt
    end
    return nothing
end

@inline function _push_mesh_draw!(rs::SnapRenderState, slot::Int32, kind::Int32, shadow::Int32)::Nothing
    cnt = rs.mesh_draw_count
    if cnt >= SNAP_MAX_MESH_SLOTS
        return nothing
    end
    idx = cnt + Int32(1)
    @inbounds begin
        rs.mesh_draw_slot[idx]   = slot
        rs.mesh_draw_kind[idx]   = kind
        rs.mesh_draw_shadow[idx] = shadow
    end
    rs.mesh_draw_count = idx
    return nothing
end

@inline function _mat_color_rgb(m::Int32)::Tuple{Float32, Float32, Float32}
    if m == Int32(1)
        return (0.58f0, 0.52f0, 0.42f0)
    elseif m == Int32(2)
        return (0.66f0, 0.64f0, 0.60f0)
    elseif m == Int32(3)
        return (0.65f0, 0.29f0, 0.17f0)
    elseif m == Int32(4)
        return (0.85f0, 0.66f0, 0.16f0)
    elseif m == Int32(5)
        return (0.22f0, 0.26f0, 0.30f0)
    elseif m == Int32(6)
        return (0.31f0, 0.38f0, 0.28f0)
    elseif m == Int32(8)
        return (0.22f0, 0.38f0, 0.52f0)
    elseif m == Int32(14)
        return (0.56f0, 0.44f0, 0.29f0)
    elseif m == Int32(15)
        return (0.52f0, 0.26f0, 0.18f0)
    end
    return (0.55f0, 0.55f0, 0.55f0)
end

function _emit_fallback_bot!(
    rs::SnapRenderState,
    bx::Float32, by::Float32, bz::Float32,
    byaw::Float32, anim::Float32, hit_f::Float32,
)::Nothing
    swing = sin(anim) * 0.24f0
    cy = cos(byaw); sy = sin(byaw)
    rx = cy; rz = sy
    fx = sy; fz = -cy
    is_hit = hit_f > 0.5f0
    mat_cloth = is_hit ? 20.0f0 : 11.0f0
    mat_gear  = is_hit ? 20.0f0 : 10.0f0
    tan_r = is_hit ? 1.0f0 : 0.48f0
    tan_g = is_hit ? 0.90f0 : 0.43f0
    tan_b = is_hit ? 0.78f0 : 0.34f0
    dark_r = is_hit ? 1.0f0 : 0.20f0
    dark_g = is_hit ? 0.85f0 : 0.21f0
    dark_b = is_hit ? 0.75f0 : 0.20f0

    # Boots + tactical legs
    _push_inst!(rs, bx - rx * 0.14f0 + fx * swing, by + 0.36f0, bz - rz * 0.14f0 + fz * swing, -byaw, 0.11f0, 0.36f0, 0.12f0, 0.0f0, tan_r, tan_g, tan_b, mat_cloth)
    _push_inst!(rs, bx + rx * 0.14f0 - fx * swing, by + 0.36f0, bz + rz * 0.14f0 - fz * swing, -byaw, 0.11f0, 0.36f0, 0.12f0, 0.0f0, tan_r, tan_g, tan_b, mat_cloth)
    # Torso + plate carrier + mag pouches
    _push_inst!(rs, bx, by + 1.02f0, bz, -byaw, 0.24f0, 0.32f0, 0.16f0, 0.0f0, tan_r, tan_g, tan_b, mat_cloth)
    _push_inst!(rs, bx, by + 1.04f0, bz, -byaw, 0.26f0, 0.25f0, 0.19f0, 0.0f0, dark_r, dark_g, dark_b, mat_gear)
    _push_inst!(rs, bx + fx * 0.19f0, by + 0.94f0, bz + fz * 0.19f0, -byaw, 0.18f0, 0.07f0, 0.04f0, 0.0f0, dark_r, dark_g, dark_b, mat_gear)
    # Shoulders + arms gripping rifle
    _push_inst!(rs, bx - rx * 0.33f0, by + 1.14f0, bz - rz * 0.33f0, -byaw, 0.10f0, 0.14f0, 0.11f0, 0.0f0, tan_r, tan_g, tan_b, mat_cloth)
    _push_inst!(rs, bx + rx * 0.33f0, by + 1.14f0, bz + rz * 0.33f0, -byaw, 0.10f0, 0.14f0, 0.11f0, 0.0f0, tan_r, tan_g, tan_b, mat_cloth)
    _push_inst!(rs, bx + rx * 0.24f0 + fx * 0.20f0, by + 1.02f0, bz + rz * 0.24f0 + fz * 0.20f0, -byaw, 0.07f0, 0.07f0, 0.22f0, 0.0f0, dark_r, dark_g, dark_b, mat_cloth)
    # MICH helmet + balaclava + amber-red ballistic goggles
    _push_inst!(rs, bx, by + 1.50f0, bz, -byaw, 0.14f0, 0.14f0, 0.15f0, 0.0f0, dark_r, dark_g, dark_b, mat_cloth)
    _push_inst!(rs, bx, by + 1.60f0, bz, -byaw, 0.18f0, 0.11f0, 0.19f0, 0.0f0, 0.25f0, 0.24f0, 0.21f0, mat_gear)
    _push_inst!(rs, bx + fx * 0.16f0, by + 1.54f0, bz + fz * 0.16f0, -byaw, 0.12f0, 0.042f0, 0.035f0, 0.0f0, 1.0f0, 0.34f0, 0.14f0, 20.0f0)
    # 3rd-person assault rifle
    _push_inst!(rs, bx + rx * 0.24f0 + fx * 0.34f0, by + 1.06f0, bz + rz * 0.24f0 + fz * 0.34f0, -byaw, 0.035f0, 0.048f0, 0.24f0, 0.0f0, 0.14f0, 0.15f0, 0.17f0, 10.0f0)
    _push_inst!(rs, bx + rx * 0.24f0 + fx * 0.64f0, by + 1.07f0, bz + rz * 0.24f0 + fz * 0.64f0, -byaw, 0.018f0, 0.018f0, 0.14f0, 0.0f0, 0.10f0, 0.11f0, 0.12f0, 10.0f0)
    _push_inst!(rs, bx + rx * 0.24f0 + fx * 0.38f0, by + 0.96f0, bz + rz * 0.24f0 + fz * 0.38f0, -byaw, 0.022f0, 0.075f0, 0.032f0, 0.0f0, 0.18f0, 0.18f0, 0.17f0, 10.0f0)
    return nothing
end

function _emit_fallback_viewmodel!(
    rs::SnapRenderState,
    cam_x::Float32, cam_y::Float32, cam_z::Float32,
    eff_yaw::Float32, eff_pitch::Float32,
    ox::Float32, oy::Float32, oz::Float32,
    weapon::Int32, add_p::Float32,
)::Nothing
    # Gloved hands + sleeves
    _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.012f0, oy - 0.095f0, oz - 0.08f0, 0.036f0, 0.044f0, 0.055f0, 0.19f0, 0.18f0, 0.16f0, 11.0f0, add_p)
    _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.040f0, oy - 0.165f0, oz - 0.20f0, 0.044f0, 0.046f0, 0.115f0, 0.44f0, 0.39f0, 0.30f0, 11.0f0, add_p)
    _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox - 0.020f0, oy - 0.042f0, oz + 0.17f0, 0.038f0, 0.032f0, 0.052f0, 0.19f0, 0.18f0, 0.16f0, 11.0f0, add_p)
    _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox - 0.095f0, oy - 0.135f0, oz + 0.04f0, 0.044f0, 0.044f0, 0.135f0, 0.44f0, 0.39f0, 0.30f0, 11.0f0, add_p)

    if weapon == WEAP_CARBINE
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.004f0, oz + 0.00f0, 0.028f0, 0.036f0, 0.145f0, 0.17f0, 0.18f0, 0.20f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy - 0.022f0, oz - 0.01f0, 0.025f0, 0.022f0, 0.115f0, 0.15f0, 0.16f0, 0.18f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.006f0, oz + 0.22f0, 0.029f0, 0.030f0, 0.125f0, 0.24f0, 0.22f0, 0.19f0, 11.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.038f0, oz + 0.08f0, 0.016f0, 0.006f0, 0.220f0, 0.22f0, 0.23f0, 0.25f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.008f0, oz + 0.40f0, 0.012f0, 0.012f0, 0.135f0, 0.12f0, 0.13f0, 0.15f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.008f0, oz + 0.54f0, 0.016f0, 0.016f0, 0.026f0, 0.10f0, 0.11f0, 0.12f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.042f0, oz + 0.34f0, 0.005f0, 0.024f0, 0.008f0, 0.13f0, 0.14f0, 0.15f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy - 0.088f0, oz + 0.04f0, 0.019f0, 0.068f0, 0.030f0, 0.21f0, 0.20f0, 0.18f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy - 0.072f0, oz - 0.08f0, 0.018f0, 0.052f0, 0.024f0, 0.14f0, 0.14f0, 0.14f0, 11.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy - 0.002f0, oz - 0.22f0, 0.022f0, 0.040f0, 0.100f0, 0.18f0, 0.18f0, 0.17f0, 11.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.028f0, oy + 0.008f0, oz + 0.02f0, 0.005f0, 0.012f0, 0.038f0, 0.28f0, 0.29f0, 0.31f0, 12.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.054f0, oz - 0.02f0, 0.026f0, 0.010f0, 0.042f0, 0.13f0, 0.14f0, 0.15f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox - 0.024f0, oy + 0.082f0, oz - 0.02f0, 0.005f0, 0.024f0, 0.034f0, 0.13f0, 0.14f0, 0.15f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.024f0, oy + 0.082f0, oz - 0.02f0, 0.005f0, 0.024f0, 0.034f0, 0.13f0, 0.14f0, 0.15f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.105f0, oz - 0.02f0, 0.026f0, 0.005f0, 0.034f0, 0.13f0, 0.14f0, 0.15f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.084f0, oz - 0.02f0, 0.0032f0, 0.0032f0, 0.0032f0, 1.0f0, 0.16f0, 0.10f0, 20.0f0, add_p)
    elseif weapon == WEAP_SNIPER
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.004f0, oz + 0.03f0, 0.032f0, 0.038f0, 0.200f0, 0.54f0, 0.47f0, 0.35f0, 11.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.040f0, oz + 0.08f0, 0.018f0, 0.007f0, 0.180f0, 0.16f0, 0.17f0, 0.19f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.012f0, oz + 0.42f0, 0.015f0, 0.015f0, 0.250f0, 0.13f0, 0.14f0, 0.16f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.012f0, oz + 0.69f0, 0.024f0, 0.020f0, 0.045f0, 0.10f0, 0.11f0, 0.12f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.036f0, oy + 0.014f0, oz - 0.04f0, 0.024f0, 0.008f0, 0.008f0, 0.34f0, 0.35f0, 0.37f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.056f0, oy + 0.010f0, oz - 0.04f0, 0.011f0, 0.011f0, 0.011f0, 0.14f0, 0.15f0, 0.16f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy - 0.068f0, oz + 0.05f0, 0.022f0, 0.052f0, 0.042f0, 0.16f0, 0.17f0, 0.18f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.078f0, oz + 0.04f0, 0.024f0, 0.024f0, 0.175f0, 0.11f0, 0.12f0, 0.13f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.078f0, oz + 0.22f0, 0.032f0, 0.032f0, 0.042f0, 0.10f0, 0.11f0, 0.12f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.108f0, oz + 0.04f0, 0.011f0, 0.012f0, 0.011f0, 0.22f0, 0.23f0, 0.25f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.030f0, oy + 0.078f0, oz + 0.04f0, 0.010f0, 0.010f0, 0.010f0, 0.22f0, 0.23f0, 0.25f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox - 0.024f0, oy - 0.032f0, oz + 0.24f0, 0.008f0, 0.008f0, 0.110f0, 0.15f0, 0.16f0, 0.17f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.024f0, oy - 0.032f0, oz + 0.24f0, 0.008f0, 0.008f0, 0.110f0, 0.15f0, 0.16f0, 0.17f0, 10.0f0, add_p)
    else
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.006f0, oz - 0.01f0, 0.030f0, 0.044f0, 0.155f0, 0.16f0, 0.17f0, 0.19f0, 11.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.002f0, oz + 0.18f0, 0.018f0, 0.018f0, 0.075f0, 0.10f0, 0.11f0, 0.12f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy - 0.098f0, oz + 0.04f0, 0.016f0, 0.088f0, 0.022f0, 0.13f0, 0.14f0, 0.15f0, 11.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.056f0, oz - 0.04f0, 0.022f0, 0.012f0, 0.115f0, 0.18f0, 0.19f0, 0.21f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox - 0.016f0, oy + 0.074f0, oz - 0.07f0, 0.004f0, 0.014f0, 0.012f0, 0.14f0, 0.15f0, 0.16f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.016f0, oy + 0.074f0, oz - 0.07f0, 0.004f0, 0.014f0, 0.012f0, 0.14f0, 0.15f0, 0.16f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.074f0, oz + 0.14f0, 0.0035f0, 0.015f0, 0.006f0, 0.25f0, 0.96f0, 0.52f0, 20.0f0, add_p)
    end
    return nothing
end

function snap_build_render_frame!(
    rs::SnapRenderState,
    st::SnapSimState,
    dt::Float64,
    time_sec::Float64,
    aspect::Float32,
    look_dyaw::Float64,
    look_dpitch::Float64,
    strafe_in::Float64,
    has_oilyard::Int32,
    has_exterior::Int32,
    has_op::Int32,
    has_vm_mesh::Int32,
)::Nothing
    fdt = snap_clamp32(Float32(dt), 0.001f0, 0.05f0)
    t32 = Float32(time_sec)
    safe_aspect = aspect > 0.1f0 ? aspect : 1.0f0

    # 1. Camera dynamics: smooth step-up/down, landing spring dip, strafe roll, sprint FOV
    ads = Float32(st.ads)
    target_cam_y = Float32(st.py + st.eye_h)

    if st.mode != rs.prev_cam_mode || rs.cam_y_snapped == Int32(0) || snap_abs32(target_cam_y - rs.smooth_cam_y) > 2.2f0
        rs.smooth_cam_y    = target_cam_y
        rs.cam_y_snapped   = Int32(1)
        rs.prev_cam_mode   = st.mode
        rs.prev_feet_y     = Float32(st.py)
        rs.prev_feet_vy    = 0.0f0
        rs.was_airborne    = Int32(0)
        rs.land_dip        = 0.0f0
        rs.land_dip_vel    = 0.0f0
        rs.strafe_roll     = 0.0f0
        rs.sprint_fov_kick = 0.0f0
    elseif st.mode == Int32(1)
        feet_y = Float32(st.py)
        feet_vy = (feet_y - rs.prev_feet_y) / fdt
        if feet_vy < -1.8f0
            rs.was_airborne = Int32(1)
        end
        if rs.was_airborne == Int32(1) && snap_abs32(feet_vy) < 0.35f0 && rs.prev_feet_vy < -1.2f0
            rs.land_dip_vel -= snap_min32(0.85f0, snap_abs32(rs.prev_feet_vy) * 0.13f0)
            rs.was_airborne = Int32(0)
        end
        rs.prev_feet_y  = feet_y
        rs.prev_feet_vy = feet_vy

        rs.land_dip_vel += (-155.0f0 * rs.land_dip - 21.0f0 * rs.land_dip_vel) * fdt
        rs.land_dip = snap_clamp32(rs.land_dip + rs.land_dip_vel * fdt, -0.10f0, 0.03f0)

        step_rate = snap_abs32(target_cam_y - rs.smooth_cam_y) < 0.55f0 ? 24.0f0 : 42.0f0
        rs.smooth_cam_y += (target_cam_y - rs.smooth_cam_y) * (1.0f0 - exp(-step_rate * fdt))

        s_in = snap_clamp32(Float32(strafe_in), -1.0f0, 1.0f0)
        target_roll = -s_in * 0.013f0 * (1.0f0 - ads * 0.78f0)
        rs.strafe_roll += (target_roll - rs.strafe_roll) * (1.0f0 - exp(-12.0f0 * fdt))

        target_sfov = (st.sprinting == Int32(1) && ads < 0.12f0) ? 2.2f0 : 0.0f0
        rs.sprint_fov_kick += (target_sfov - rs.sprint_fov_kick) * (1.0f0 - exp(-10.0f0 * fdt))
    else
        rs.smooth_cam_y    = target_cam_y
        rs.land_dip        = 0.0f0
        rs.land_dip_vel    = 0.0f0
        rs.strafe_roll     = 0.0f0
        rs.sprint_fov_kick = 0.0f0
    end

    # Authoritative IW4 camera orientation synced 1:1 with SnapSim raycasts + fall punch
    eff_yaw = Float32(st.yaw + st.recoil_yaw + st.sway_yaw)
    eff_pitch = snap_clamp32(
        Float32(st.pitch + st.recoil_pitch + st.sway_pitch - st.fall_punch * 0.45),
        -1.483f0,
        1.483f0,
    )
    cam_x = Float32(st.px)
    cam_y = if st.mode == Int32(1)
        rs.smooth_cam_y + rs.land_dip - Float32(st.fall_punch) * 0.22f0 +
            sin(Float32(st.bob_phase) * 2.0f0) * 0.022f0 * (1.0f0 - ads * 0.8f0)
    else
        target_cam_y
    end
    cam_z = Float32(st.pz)

    # 2. Consume one-shot VFX events + update sway, bolt timer, airstrike jet, particles
    if st.ev_shot > Int32(0)
        snap_spawn_casing!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, st.weapon)
        if st.ev_shot == Int32(2)
            rs.sniper_bolt_t = 0.55f0
        end
        ti = Int32(1)
        while ti <= SNAP_MAX_TRACERS
            @inbounds if st.tr_kind[ti] == Int32(1) && st.tr_ttl[ti] > 0.06
                snap_spawn_impact!(
                    rs,
                    Float32(st.tr_x1[ti]), Float32(st.tr_y1[ti]), Float32(st.tr_z1[ti]),
                    st.ev_hit > Int32(0) ? Int32(1) : Int32(0),
                )
                break
            end
            ti += Int32(1)
        end
    end

    if st.ev_strike_launch > Int32(0) || st.ev_streak == Int32(4)
        rs.strike_jet_t = 3.6f0
        rs.strike_blast_done = Int32(0)
    elseif st.strike_timer > 0.0 && rs.strike_jet_t <= 0.0f0
        rs.strike_jet_t = Float32(st.strike_timer) + 1.0f0
    end

    if st.ev_strike_impact > Int32(0)
        rs.strike_blast_done += Int32(1)
        b_idx = rs.strike_blast_done
        boff = (Float32(b_idx) - 2.0f0) * 5.2f0
        bx = snap_clamp32(Float32(st.strike_x) + boff * 0.82f0, -18.0f0, 18.0f0)
        bz = snap_clamp32(Float32(st.strike_z) - boff * 0.57f0, -18.0f0, 18.0f0)
        snap_spawn_impact!(rs, bx, 0.35f0, bz, Int32(0))
        snap_spawn_impact!(rs, bx + 1.4f0, 0.55f0, bz - 1.1f0, Int32(0))
    end

    sway_a = snap_min32(1.0f0, fdt * 11.0f0)
    tgt_sx = snap_clamp32(Float32(-look_dyaw * 0.36), -0.028f0, 0.028f0)
    tgt_sy = snap_clamp32(Float32(-look_dpitch * 0.32), -0.022f0, 0.022f0)
    rs.vm_sway_x += (tgt_sx - rs.vm_sway_x) * sway_a
    rs.vm_sway_y += (tgt_sy - rs.vm_sway_y) * sway_a

    if rs.sniper_bolt_t > 0.0f0
        rs.sniper_bolt_t = snap_max32(0.0f0, rs.sniper_bolt_t - fdt)
    end
    if rs.strike_jet_t > 0.0f0
        rs.strike_jet_t = snap_max32(0.0f0, rs.strike_jet_t - fdt)
    end

    _update_particles!(rs, fdt)

    # 3. Build Camera View, Projection, VP, invVP, and tight Inner-Arena LightVP
    target_vfov = st.weapon == WEAP_SNIPER ? IW4_VFOV_SCOPE_F32 : (st.weapon == WEAP_SMG ? IW4_VFOV_ADS_SMG_F32 : IW4_VFOV_ADS_AR_F32)
    vfov_deg = IW4_VFOV_DEFAULT_F32 + (target_vfov - IW4_VFOV_DEFAULT_F32) * ads + rs.sprint_fov_kick * (1.0f0 - ads)
    vfov_rad = vfov_deg * 0.017453292f0

    cp = cos(eff_pitch); sp = sin(eff_pitch)
    dx = sin(eff_yaw) * cp; dy = sp; dz = -cos(eff_yaw) * cp
    sin_r = sin(rs.strafe_roll); cos_r = cos(rs.strafe_roll)
    cam_right_x = cos(eff_yaw); cam_right_z = sin(eff_yaw)
    up_x = cam_right_x * sin_r
    up_y = cos_r
    up_z = cam_right_z * sin_r

    ms = rs.mat_scratch
    mat4_lookat!(ms, _MS_VIEW, cam_x, cam_y, cam_z, cam_x + dx, cam_y + dy, cam_z + dz, up_x, up_y, up_z)
    mat4_perspective!(ms, _MS_PROJ, vfov_rad, safe_aspect, 0.06f0, 320.0f0, true)
    mat4_mul!(rs.uni_buf, Int32(1), ms, _MS_PROJ, ms, _MS_VIEW)
    mat4_invert!(rs.uni_buf, Int32(17), rs.uni_buf, Int32(1))

    # Warm golden-ochre desert sun + tight inner-arena shadow ortho (-24..24) for razor-sharp shadows
    sun_x = 0.54f0; sun_y = 0.77f0; sun_z = 0.34f0
    fog_r = 0.84f0; fog_g = 0.71f0; fog_b = 0.50f0
    mat4_lookat!(ms, _MS_LIGHT_VIEW, sun_x * 48.0f0, sun_y * 48.0f0, sun_z * 48.0f0, 0.0f0, 2.5f0, 0.0f0, 0.0f0, 1.0f0, 0.0f0)
    mat4_ortho!(ms, _MS_LIGHT_PROJ, -24.0f0, 24.0f0, -24.0f0, 24.0f0, 4.0f0, 96.0f0)
    mat4_mul!(rs.uni_buf, Int32(33), ms, _MS_LIGHT_PROJ, ms, _MS_LIGHT_VIEW)

    @inbounds begin
        rs.uni_buf[49] = cam_x; rs.uni_buf[50] = cam_y; rs.uni_buf[51] = cam_z; rs.uni_buf[52] = t32
        rs.uni_buf[53] = sun_x; rs.uni_buf[54] = sun_y; rs.uni_buf[55] = sun_z; rs.uni_buf[56] = 0.0005f0
        rs.uni_buf[57] = fog_r; rs.uni_buf[58] = fog_g; rs.uni_buf[59] = fog_b; rs.uni_buf[60] = 1.0f0
        rs.muzzle_light[4] = 0.0f0
    end

    # 4. Pack World Meshes, Fallback Brushes, Bots, Killstreaks, Tracers, Particles, Wisps
    rs.inst_count = Int32(0)
    rs.vm_inst_count = Int32(0)
    rs.mesh_draw_count = Int32(0)

    next_slot = Int32(0)
    if has_oilyard == Int32(1)
        off0 = next_slot * SNAP_MESH_SLOT_FLOATS + Int32(1)
        mat4_identity!(rs.mesh_uni_buf, off0)
        _write_mesh_slot_tint!(rs, next_slot, 0.0f0)
        _push_mesh_draw!(rs, next_slot, MESH_KIND_OILYARD, Int32(1))
        next_slot += Int32(1)
    else
        bi = Int32(1)
        bcnt = st.brush_count
        while bi <= bcnt
            @inbounds bm = st.b_mat[bi]
            if bm != Int32(7) && bm != Int32(9)
                cr, cg, cb = _mat_color_rgb(bm)
                @inbounds _push_inst!(
                    rs,
                    Float32(st.b_cx[bi]), Float32(st.b_cy[bi]), Float32(st.b_cz[bi]), 0.0f0,
                    Float32(st.b_hx[bi]), Float32(st.b_hy[bi]), Float32(st.b_hz[bi]), 0.0f0,
                    cr, cg, cb, Float32(bm),
                )
            end
            bi += Int32(1)
        end
    end

    if has_exterior == Int32(1) && next_slot < SNAP_VM_MESH_SLOT
        off_ext = next_slot * SNAP_MESH_SLOT_FLOATS + Int32(1)
        mat4_identity!(rs.mesh_uni_buf, off_ext)
        _write_mesh_slot_tint!(rs, next_slot, 0.0f0)
        # Exterior 230m sculpted desert dunes never cast into inner arena shadow map (shadow = 0)
        _push_mesh_draw!(rs, next_slot, MESH_KIND_EXTERIOR, Int32(0))
        next_slot += Int32(1)
    end

    # Articulated Operators (Blender meshes or cube fallback)
    b = Int32(1)
    while b <= SNAP_NUM_BOTS
        @inbounds alive = st.bot_alive[b]
        if alive == Int32(1)
            @inbounds begin
                bx   = Float32(st.bot_x[b])
                by   = Float32(st.bot_y[b])
                bz   = Float32(st.bot_z[b])
                byaw = Float32(st.bot_yaw[b])
                anim = Float32(st.bot_anim[b])
                hit_f = st.bot_hit_flash[b] > 0.0 ? 1.0f0 : 0.0f0
            end
            if has_op == Int32(1) && (next_slot + Int32(2)) < SNAP_VM_MESH_SLOT
                cy = cos(byaw); sy = sin(byaw)
                rx = cy; rz = sy
                bob_y = snap_abs32(sin(anim)) * 0.028f0
                leg_ang = sin(anim) * 0.52f0

                s_torso = next_slot
                s_leg_l = next_slot + Int32(1)
                s_leg_r = next_slot + Int32(2)
                next_slot += Int32(3)

                mat4_local_euler!(rs.mesh_uni_buf, s_torso * SNAP_MESH_SLOT_FLOATS + Int32(1), bx, by + 0.72f0 + bob_y, bz, 0.0f0, -byaw, 0.0f0)
                _write_mesh_slot_tint!(rs, s_torso, hit_f)
                _push_mesh_draw!(rs, s_torso, MESH_KIND_OP_TORSO, Int32(1))

                mat4_local_euler!(rs.mesh_uni_buf, s_leg_l * SNAP_MESH_SLOT_FLOATS + Int32(1), bx - rx * 0.125f0, by + 0.72f0, bz - rz * 0.125f0, leg_ang, -byaw, 0.0f0)
                _write_mesh_slot_tint!(rs, s_leg_l, hit_f)
                _push_mesh_draw!(rs, s_leg_l, MESH_KIND_OP_LEG, Int32(1))

                mat4_local_euler!(rs.mesh_uni_buf, s_leg_r * SNAP_MESH_SLOT_FLOATS + Int32(1), bx + rx * 0.125f0, by + 0.72f0, bz + rz * 0.125f0, -leg_ang, -byaw, 0.0f0)
                _write_mesh_slot_tint!(rs, s_leg_r, hit_f)
                _push_mesh_draw!(rs, s_leg_r, MESH_KIND_OP_LEG, Int32(1))
            else
                _emit_fallback_bot!(rs, bx, by, bz, byaw, anim, hit_f)
            end
        end
        b += Int32(1)
    end

    # Visual Killstreak 1: Orbiting UAV Recon Drone
    if st.uav_timer > 0.0
        ang = t32 * 0.42f0
        ux = cos(ang) * 19.5f0
        uy = 21.5f0
        uz = sin(ang) * 19.5f0
        uyaw = -ang
        cf = cos(uyaw); sf = sin(uyaw)
        _push_inst!(rs, ux, uy, uz, uyaw, 0.28f0, 0.22f0, 1.45f0, 0.0f0, 0.76f0, 0.78f0, 0.80f0, 5.0f0)
        _push_inst!(rs, ux, uy + 0.04f0, uz, uyaw, 3.25f0, 0.06f0, 0.36f0, 0.0f0, 0.72f0, 0.74f0, 0.76f0, 5.0f0)
        _push_inst!(rs, ux - sf * 1.15f0, uy + 0.32f0, uz - cf * 1.15f0, uyaw, 0.85f0, 0.24f0, 0.16f0, 0.0f0, 0.58f0, 0.60f0, 0.64f0, 5.0f0)
        strobe_idx = unsafe_trunc(Int32, floor(t32 * 5.0f0))
        if (strobe_idx & Int32(1)) == Int32(0)
            _push_inst!(rs, ux + cf * 3.1f0, uy + 0.06f0, uz - sf * 3.1f0, uyaw, 0.14f0, 0.14f0, 0.14f0, 0.0f0, 0.20f0, 1.0f0, 0.35f0, 20.0f0)
            _push_inst!(rs, ux - cf * 3.1f0, uy + 0.06f0, uz + sf * 3.1f0, uyaw, 0.14f0, 0.14f0, 0.14f0, 0.0f0, 1.0f0, 0.22f0, 0.15f0, 20.0f0)
        end
    end

    # Visual Killstreak 2: Precision Airstrike Fighter Jet synced to st.strike_x, st.strike_z & st.strike_timer
    if rs.strike_jet_t > 0.0f0
        prog = snap_clamp32(1.0f0 - rs.strike_jet_t / 3.6f0, 0.0f0, 1.0f0)
        fwd_x = 0.8211f0
        fwd_z = -0.5708f0
        along = (prog - 0.7222f0) * 112.0f0
        jx = Float32(st.strike_x) + fwd_x * along
        jz = Float32(st.strike_z) + fwd_z * along
        jy = 14.5f0 - sin(prog * 3.1415927f0) * 2.4f0
        jyaw = atan(fwd_x, fwd_z)
        _push_inst!(rs, jx, jy, jz, jyaw, 0.52f0, 0.38f0, 3.10f0, 0.0f0, 0.36f0, 0.38f0, 0.42f0, 5.0f0)
        _push_inst!(rs, jx, jy - 0.04f0, jz, jyaw, 3.60f0, 0.09f0, 1.05f0, 0.0f0, 0.32f0, 0.34f0, 0.38f0, 5.0f0)
        _push_inst!(rs, jx - fwd_x * 2.4f0, jy + 0.75f0, jz - fwd_z * 2.4f0, jyaw, 0.95f0, 0.72f0, 0.45f0, 0.0f0, 0.28f0, 0.30f0, 0.34f0, 5.0f0)
        _push_inst!(rs, jx - fwd_x * 3.4f0, jy - 0.04f0, jz - fwd_z * 3.4f0, jyaw, 0.36f0, 0.36f0, 1.25f0, 0.0f0, 1.0f0, 0.65f0, 0.18f0, 20.0f0)
    end

    # Cutoff: everything pushed before here casts shadows; tracers & particles do not
    rs.shadow_cast_count = rs.inst_count

    # Tracers
    ti = Int32(1)
    while ti <= SNAP_MAX_TRACERS
        @inbounds begin
            ttl = st.tr_ttl[ti]
            kind = st.tr_kind[ti]
            if ttl > 0.0 && kind > Int32(0)
                x0 = Float32(st.tr_x0[ti]); y0 = Float32(st.tr_y0[ti]); z0 = Float32(st.tr_z0[ti])
                x1 = Float32(st.tr_x1[ti]); y1 = Float32(st.tr_y1[ti]); z1 = Float32(st.tr_z1[ti])
                if kind == Int32(1)
                    _push_segment!(rs, x0, y0, z0, x1, y1, z1, 0.016f0, 1.0f0, 0.90f0, 0.48f0)
                elseif kind == Int32(2)
                    _push_segment!(rs, x0, y0, z0, x1, y1, z1, 0.020f0, 1.0f0, 0.28f0, 0.18f0)
                elseif kind == Int32(3)
                    _push_segment!(rs, x0, y0, z0, x1, y1, z1, 0.22f0, 0.35f0, 0.85f0, 1.0f0)
                end
            end
        end
        ti += Int32(1)
    end

    # Combat Particles (brass casings, dust puffs, sparks; NO solid cube desert motes)
    pi_idx = Int32(1)
    while pi_idx <= SNAP_MAX_PARTICLES
        @inbounds if rs.p_active[pi_idx] == Int32(1)
            fade = snap_max32(0.1f0, rs.p_ttl[pi_idx] / snap_max32(0.001f0, rs.p_max_ttl[pi_idx]))
            s_fac = rs.p_kind[pi_idx] == PARTICLE_DUST ? 1.0f0 : fade
            _push_inst!(
                rs,
                rs.p_x[pi_idx], rs.p_y[pi_idx], rs.p_z[pi_idx], rs.p_yaw[pi_idx],
                rs.p_sx[pi_idx] * s_fac, rs.p_sy[pi_idx] * s_fac, rs.p_sz[pi_idx], rs.p_pitch[pi_idx],
                rs.p_r[pi_idx], rs.p_g[pi_idx], rs.p_b[pi_idx], rs.p_mat[pi_idx],
            )
        end
        pi_idx += Int32(1)
    end

    # Soft ground-hugging airborne desert dust wisps (packed into wisp_buf: x, y, z, scale, alpha, r, g, b)
    wi = Int32(1)
    w_out = Int32(0)
    while wi <= SNAP_MAX_WISPS
        @inbounds begin
            raw_x = rs.w_x[wi] + t32 * rs.w_vx[wi] + 24.0f0
            wx = mod(raw_x, 48.0f0) - 24.0f0
            ph = rs.w_phase[wi]
            wy = rs.w_y[wi] + sin(t32 * 0.65f0 + ph) * 0.22f0
            wz = rs.w_z[wi] + cos(t32 * 0.35f0 + ph) * 0.35f0
            sc = rs.w_scale[wi]
            alpha = 0.075f0 + 0.045f0 * (0.5f0 + 0.5f0 * sin(t32 * 0.45f0 + ph * 1.7f0))
            wo = w_out * Int32(8) + Int32(1)
            rs.wisp_buf[wo]             = wx
            rs.wisp_buf[wo + Int32(1)]  = wy
            rs.wisp_buf[wo + Int32(2)]  = wz
            rs.wisp_buf[wo + Int32(3)]  = sc
            rs.wisp_buf[wo + Int32(4)]  = alpha
            rs.wisp_buf[wo + Int32(5)]  = 0.86f0
            rs.wisp_buf[wo + Int32(6)]  = 0.72f0
            rs.wisp_buf[wo + Int32(7)]  = 0.52f0
        end
        w_out += Int32(1)
        wi += Int32(1)
    end
    rs.wisp_count = w_out

    # 5. First-Person Viewmodel (slot 63) + Muzzle Flash Point Light
    w_id = st.weapon
    rs.vm_draw_weapon = w_id
    hide_for_scope = (w_id == WEAP_SNIPER && ads > 0.82f0)
    vm_visible = (st.mode == Int32(1) && st.respawn_timer <= 0.0 && !hide_for_scope)

    reload_frac = (st.reload_timer > 0.0 && st.reload_dur > 0.0) ? Float32(1.0 - st.reload_timer / st.reload_dur) : 0.0f0
    rel_sin = reload_frac > 0.0f0 ? sin(reload_frac * 3.1415927f0) : 0.0f0
    recoil_k = Float32(st.recoil_kick)

    if vm_visible && has_vm_mesh == Int32(1)
        rs.vm_draw_active = Int32(1)
        f_x = dx; f_y = dy; f_z = dz
        r_x = cos(eff_yaw); r_y = 0.0f0; r_z = sin(eff_yaw)
        u_x = r_y * f_z - r_z * f_y
        u_y = r_z * f_x - r_x * f_z
        u_z = r_x * f_y - r_y * f_x
        mat4_from_cam_basis!(ms, _MS_CAM_BASIS, cam_x, cam_y, cam_z, r_x, r_y, r_z, u_x, u_y, u_z, -f_x, -f_y, -f_z)

        sight_y = w_id == WEAP_CARBINE ? 0.086f0 : (w_id == WEAP_SNIPER ? 0.084f0 : 0.070f0)
        hip_x = w_id == WEAP_SNIPER ? 0.19f0 : 0.175f0
        hip_y = w_id == WEAP_SNIPER ? -0.175f0 : -0.165f0
        hip_z = w_id == WEAP_SNIPER ? 0.34f0 : 0.33f0
        ads_z = w_id == WEAP_CARBINE ? 0.24f0 : (w_id == WEAP_SNIPER ? 0.28f0 : 0.24f0)

        ads_e = ads * ads * (3.0f0 - 2.0f0 * ads)
        bob_amt = 1.0f0 - ads_e * 0.88f0
        bob_x = cos(Float32(st.bob_phase)) * 0.012f0 * bob_amt
        bob_y = snap_abs32(sin(Float32(st.bob_phase))) * (-0.010f0) * bob_amt
        spr_t = st.sprinting == Int32(1) ? (1.0f0 - ads_e) : 0.0f0
        bolt_sin = (w_id == WEAP_SNIPER && rs.sniper_bolt_t > 0.0f0) ? sin(snap_min32(1.0f0, rs.sniper_bolt_t / 0.55f0) * 3.1415927f0) : 0.0f0
        kick_z = recoil_k * 0.048f0

        lx = hip_x * (1.0f0 - ads_e) + bob_x + rs.vm_sway_x * (1.0f0 - ads_e * 0.75f0) - spr_t * 0.095f0
        ly = hip_y * (1.0f0 - ads_e) + (-sight_y) * ads_e + bob_y + rs.vm_sway_y * (1.0f0 - ads_e * 0.75f0) - spr_t * 0.068f0 - rel_sin * 0.13f0
        lz = -(hip_z * (1.0f0 - ads_e) + ads_z * ads_e - kick_z)

        rot_x = recoil_k * 0.075f0 - spr_t * 0.18f0 - rel_sin * 0.38f0 + bolt_sin * 0.16f0
        rot_y = spr_t * 0.48f0 - rs.vm_sway_x * 1.4f0 - rel_sin * 0.22f0
        rot_z = -spr_t * 0.24f0 + rel_sin * 0.42f0 + bolt_sin * 0.34f0

        mat4_local_euler!(ms, _MS_LOCAL_M, lx, ly, lz, rot_x, rot_y, rot_z)
        vm_off = SNAP_VM_MESH_SLOT * SNAP_MESH_SLOT_FLOATS + Int32(1)
        mat4_mul!(rs.mesh_uni_buf, vm_off, ms, _MS_CAM_BASIS, ms, _MS_LOCAL_M)
        _write_mesh_slot_tint!(rs, SNAP_VM_MESH_SLOT, 0.0f0)
    else
        rs.vm_draw_active = Int32(0)
        if vm_visible
            bob_x = cos(Float32(st.bob_phase)) * 0.015f0 * (1.0f0 - ads * 0.85f0)
            bob_y = snap_abs32(sin(Float32(st.bob_phase))) * (-0.012f0) * (1.0f0 - ads * 0.85f0)
            spr_drop = st.sprinting == Int32(1) ? -0.075f0 : 0.0f0
            spr_yaw  = st.sprinting == Int32(1) ? 0.08f0 : 0.0f0
            rel_drop = rel_sin * (-0.14f0)
            ox = (0.20f0 * (1.0f0 - ads)) + bob_x - spr_yaw
            oy = (-0.175f0 * (1.0f0 - ads) + (-0.088f0) * ads) + bob_y + spr_drop + rel_drop
            oz = (0.42f0 * (1.0f0 - ads) + 0.31f0 * ads) - recoil_k * 0.055f0
            add_p = (st.sprinting == Int32(1) ? -0.16f0 : 0.0f0) - 0.25f0 * rel_sin
            _emit_fallback_viewmodel!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox, oy, oz, w_id, add_p)
        end
    end

    # Muzzle flash quads & dynamic world point light
    if vm_visible && st.muzzle_flash > 0.0
        ox_m = 0.175f0 * (1.0f0 - ads)
        oy_m = -0.155f0 * (1.0f0 - ads) - 0.080f0 * ads
        oz_m = 0.34f0 * (1.0f0 - ads) + 0.25f0 * ads
        mz = w_id == WEAP_SNIPER ? 0.74f0 : (w_id == WEAP_SMG ? 0.27f0 : 0.58f0)
        m_scale = 0.045f0 + _rs_rand01!(rs) * 0.035f0
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox_m, oy_m + 0.01f0, oz_m + mz, m_scale, m_scale * 0.55f0, m_scale * 1.4f0, 1.0f0, 0.88f0, 0.42f0, 20.0f0, 0.0f0)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox_m, oy_m + 0.01f0, oz_m + mz, m_scale * 0.55f0, m_scale, m_scale * 1.1f0, 1.0f0, 0.72f0, 0.22f0, 20.0f0, 0.0f0)
        cy = cos(eff_yaw); syw = sin(eff_yaw)
        ml_x = cam_x + syw * cp * (oz_m + mz) + cy * ox_m
        ml_y = cam_y + sp * (oz_m + mz) + oy_m
        ml_z = cam_z - cy * cp * (oz_m + mz) + syw * ox_m
        ml_i = snap_min32(4.5f0, 3.2f0 * Float32(st.muzzle_flash) * 16.0f0)
        @inbounds begin
            rs.muzzle_light[1] = ml_x; rs.muzzle_light[2] = ml_y; rs.muzzle_light[3] = ml_z; rs.muzzle_light[4] = ml_i
            rs.uni_buf[61] = ml_x; rs.uni_buf[62] = ml_y; rs.uni_buf[63] = ml_z; rs.uni_buf[64] = ml_i
        end
    else
        @inbounds begin
            rs.uni_buf[61] = 0.0f0; rs.uni_buf[62] = 0.0f0; rs.uni_buf[63] = 0.0f0; rs.uni_buf[64] = 0.0f0
        end
    end

    return nothing
end

# SnapScene.jl (SnapEngine) - Pure-Julia 3D Scene, Camera Dynamics, Particles,
# Killstreaks, Domination Flags, Remote Players, Final Killcam, Bot/Viewmodel Animation,
# and WebGPU Flat Buffer Packing.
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

const SNAP_CUBE_VERT_COUNT     = Int32(36)
const SNAP_CUBE_VERT_FLOATS    = Int32(360) # 36 verts * 10 floats (pos3, norm3, col3, matId1)
const SNAP_CUBE_VERT_PN_FLOATS = Int32(216) # 36 verts * 6 floats (pos3, norm3)

const MESH_KIND_OILYARD      = Int32(0)
const MESH_KIND_EXTERIOR     = Int32(1)
const MESH_KIND_OP_TORSO     = Int32(2)
const MESH_KIND_OP_LEG       = Int32(3)

const PARTICLE_CASING        = Int32(1)
const PARTICLE_DUST          = Int32(2)
const PARTICLE_SPARK         = Int32(3)

# Exact IW4 cg_fov = 65 (4:3 Hor+ -> 50.534 deg vertical FOV)
const IW4_VFOV_DEFAULT_F32    = Float32(2.0 * atan(tan(65.0 * pi / 360.0) * 0.75) * 180.0 / pi)
const IW4_VFOV_ADS_AR_F32     = 39.5f0
const IW4_VFOV_ADS_SMG_F32    = 42.5f0
const IW4_VFOV_ADS_PISTOL_F32 = 44.0f0
const IW4_VFOV_SCOPE_F32      = Float32(2.0 * atan(tan(15.0 * pi / 360.0) * 0.75) * 180.0 / pi)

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
    sniper_casing_pending::Int32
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

    # Soft airborne dust wisp pool (capacity 28)
    w_x::Vector{Float32}
    w_y::Vector{Float32}
    w_z::Vector{Float32}
    w_vx::Vector{Float32}
    w_phase::Vector{Float32}
    w_scale::Vector{Float32}

    # Output flat GPU staging buffers
    uni_buf::Vector{Float32}
    post_uni_buf::Vector{Float32}   # 4 floats: [stunFlash, damage, mapTheme, bloomAmt]
    cube_verts::Vector{Float32}     # 360 floats: 36 verts * 10 (pos3, norm3, col3, matId1)
    cube_verts_pn::Vector{Float32}  # 216 floats: 36 verts * 6 (pos3, norm3) for instanced pipeline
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

    # Radar projection outputs & metadata (populated by SnapRadar.jl)
    radar_blip_buf::Vector{Float32}
    radar_blip_count::Int32
    radar_north_x::Float32
    radar_north_y::Float32
    radar_sweep_x::Float32
    radar_hurt_deg::Float32
    radar_hurt_alpha::Float32
    radar_scale::Float32
    arena_half::Float32
    uav_sonar_r::Float32

    # Remote player velocity-driven leg animation phase (capacity MAX_REMOTES = 8)
    rem_prev_x::Vector{Float32}
    rem_prev_z::Vector{Float32}
    rem_anim_phase::Vector{Float32}
    rem_prev_init::Vector{Int32}
end

const SnapSceneState = SnapRenderState

@inline function _write_cube_vert!(
    v10::Vector{Float32}, v6::Vector{Float32}, idx::Int32,
    px::Float32, py::Float32, pz::Float32,
    nx::Float32, ny::Float32, nz::Float32,
)::Nothing
    o10 = idx * Int32(10) + Int32(1)
    o6  = idx * Int32(6) + Int32(1)
    @inbounds begin
        v10[o10]              = px
        v10[o10 + Int32(1)]   = py
        v10[o10 + Int32(2)]   = pz
        v10[o10 + Int32(3)]   = nx
        v10[o10 + Int32(4)]   = ny
        v10[o10 + Int32(5)]   = nz
        v10[o10 + Int32(6)]   = 1.0f0
        v10[o10 + Int32(7)]   = 1.0f0
        v10[o10 + Int32(8)]   = 1.0f0
        v10[o10 + Int32(9)]   = 1.0f0

        v6[o6]                = px
        v6[o6 + Int32(1)]     = py
        v6[o6 + Int32(2)]     = pz
        v6[o6 + Int32(3)]     = nx
        v6[o6 + Int32(4)]     = ny
        v6[o6 + Int32(5)]     = nz
    end
    return nothing
end

function _init_unit_cube_verts!(v10::Vector{Float32}, v6::Vector{Float32})::Nothing
    # +Z front face (CCW outward)
    _write_cube_vert!(v10, v6, Int32(0),  -1.0f0, -1.0f0,  1.0f0,  0.0f0,  0.0f0,  1.0f0)
    _write_cube_vert!(v10, v6, Int32(1),   1.0f0, -1.0f0,  1.0f0,  0.0f0,  0.0f0,  1.0f0)
    _write_cube_vert!(v10, v6, Int32(2),   1.0f0,  1.0f0,  1.0f0,  0.0f0,  0.0f0,  1.0f0)
    _write_cube_vert!(v10, v6, Int32(3),  -1.0f0, -1.0f0,  1.0f0,  0.0f0,  0.0f0,  1.0f0)
    _write_cube_vert!(v10, v6, Int32(4),   1.0f0,  1.0f0,  1.0f0,  0.0f0,  0.0f0,  1.0f0)
    _write_cube_vert!(v10, v6, Int32(5),  -1.0f0,  1.0f0,  1.0f0,  0.0f0,  0.0f0,  1.0f0)
    # -Z back face
    _write_cube_vert!(v10, v6, Int32(6),   1.0f0, -1.0f0, -1.0f0,  0.0f0,  0.0f0, -1.0f0)
    _write_cube_vert!(v10, v6, Int32(7),  -1.0f0, -1.0f0, -1.0f0,  0.0f0,  0.0f0, -1.0f0)
    _write_cube_vert!(v10, v6, Int32(8),  -1.0f0,  1.0f0, -1.0f0,  0.0f0,  0.0f0, -1.0f0)
    _write_cube_vert!(v10, v6, Int32(9),   1.0f0, -1.0f0, -1.0f0,  0.0f0,  0.0f0, -1.0f0)
    _write_cube_vert!(v10, v6, Int32(10), -1.0f0,  1.0f0, -1.0f0,  0.0f0,  0.0f0, -1.0f0)
    _write_cube_vert!(v10, v6, Int32(11),  1.0f0,  1.0f0, -1.0f0,  0.0f0,  0.0f0, -1.0f0)
    # +Y top face
    _write_cube_vert!(v10, v6, Int32(12), -1.0f0,  1.0f0,  1.0f0,  0.0f0,  1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(13),  1.0f0,  1.0f0,  1.0f0,  0.0f0,  1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(14),  1.0f0,  1.0f0, -1.0f0,  0.0f0,  1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(15), -1.0f0,  1.0f0,  1.0f0,  0.0f0,  1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(16),  1.0f0,  1.0f0, -1.0f0,  0.0f0,  1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(17), -1.0f0,  1.0f0, -1.0f0,  0.0f0,  1.0f0,  0.0f0)
    # -Y bottom face
    _write_cube_vert!(v10, v6, Int32(18), -1.0f0, -1.0f0, -1.0f0,  0.0f0, -1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(19),  1.0f0, -1.0f0, -1.0f0,  0.0f0, -1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(20),  1.0f0, -1.0f0,  1.0f0,  0.0f0, -1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(21), -1.0f0, -1.0f0, -1.0f0,  0.0f0, -1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(22),  1.0f0, -1.0f0,  1.0f0,  0.0f0, -1.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(23), -1.0f0, -1.0f0,  1.0f0,  0.0f0, -1.0f0,  0.0f0)
    # +X right face
    _write_cube_vert!(v10, v6, Int32(24),  1.0f0, -1.0f0,  1.0f0,  1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(25),  1.0f0, -1.0f0, -1.0f0,  1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(26),  1.0f0,  1.0f0, -1.0f0,  1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(27),  1.0f0, -1.0f0,  1.0f0,  1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(28),  1.0f0,  1.0f0, -1.0f0,  1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(29),  1.0f0,  1.0f0,  1.0f0,  1.0f0,  0.0f0,  0.0f0)
    # -X left face
    _write_cube_vert!(v10, v6, Int32(30), -1.0f0, -1.0f0, -1.0f0, -1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(31), -1.0f0, -1.0f0,  1.0f0, -1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(32), -1.0f0,  1.0f0,  1.0f0, -1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(33), -1.0f0, -1.0f0, -1.0f0, -1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(34), -1.0f0,  1.0f0,  1.0f0, -1.0f0,  0.0f0,  0.0f0)
    _write_cube_vert!(v10, v6, Int32(35), -1.0f0,  1.0f0, -1.0f0, -1.0f0,  0.0f0,  0.0f0)
    return nothing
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

    # Deterministic spread of 28 soft ground-hugging haze ribbons across the arena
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

    post_u = Float32[0.0f0, 0.0f0, 0.0f0, 0.22f0]
    c_verts = zeros(Float32, Int(SNAP_CUBE_VERT_FLOATS))
    c_verts_pn = zeros(Float32, Int(SNAP_CUBE_VERT_PN_FLOATS))
    _init_unit_cube_verts!(c_verts, c_verts_pn)

    return SnapRenderState(
        Int32(417931),
        1.524f0, Int32(0), Int32(-1), 0.0f0, 0.0f0, Int32(0),
        0.0f0, 0.0f0, 0.0f0, 0.0f0,
        0.0f0, 0.0f0, 0.0f0, Int32(0), 0.0f0, Int32(0),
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
        post_u,
        c_verts,
        c_verts_pn,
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
        1.0f0 / 36.0f0,
        20.2f0,
        0.0f0,
        zeros(Float32, Int(MAX_REMOTES)),
        zeros(Float32, Int(MAX_REMOTES)),
        zeros(Float32, Int(MAX_REMOTES)),
        zeros(Int32, Int(MAX_REMOTES)),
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

    ox = px + rx * 0.30f0 + ux * (-0.13f0) + fx * 0.62f0
    oy = py + ry * 0.30f0 + uy * (-0.13f0) + fy * 0.62f0
    oz = pz + rz * 0.30f0 + uz * (-0.13f0) + fz * 0.62f0

    r1 = _rs_rand01!(rs)
    r2 = _rs_rand01!(rs)
    r3 = _rs_rand01!(rs)
    r4 = _rs_rand01!(rs)

    # Unit cube spans [-1, +1], so half-extents 0.0014..0.0018 x 0.0055..0.0095 produce realistic 3mm x 14mm spent brass
    sz = weapon == WEAP_SNIPER ? 0.0095f0 : (weapon == WEAP_DEAGLE ? 0.0065f0 : (weapon == WEAP_SMG ? 0.0055f0 : 0.0070f0))
    rad_xy = weapon == WEAP_DEAGLE ? 0.0018f0 : 0.0014f0
    idx = _alloc_particle_slot!(rs)
    @inbounds begin
        rs.p_active[idx]  = Int32(1)
        rs.p_kind[idx]    = PARTICLE_CASING
        rs.p_x[idx]       = ox
        rs.p_y[idx]       = oy
        rs.p_z[idx]       = oz
        rs.p_vx[idx]      = rx * (2.6f0 + r1 * 0.9f0) + fx * 0.85f0
        rs.p_vy[idx]      = 1.4f0 + r2 * 0.6f0
        rs.p_vz[idx]      = rz * (2.6f0 + r1 * 0.9f0) + fz * 0.85f0
        rs.p_yaw[idx]     = r3 * 6.2831855f0
        rs.p_pitch[idx]   = r4 * 6.2831855f0
        rs.p_vyaw[idx]    = 16.0f0
        rs.p_vpitch[idx]  = 13.0f0
        rs.p_sx[idx]      = rad_xy
        rs.p_sy[idx]      = rad_xy
        rs.p_sz[idx]      = sz
        rs.p_r[idx]       = 0.62f0
        rs.p_g[idx]       = 0.48f0
        rs.p_b[idx]       = 0.20f0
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
    count = hit_bot ? Int32(6) : Int32(5)
    k = Int32(0)
    while k < count
        ang = _rs_rand01!(rs) * 6.2831855f0
        is_spark = hit_bot ? (k >= Int32(4)) : (k >= Int32(3))
        spd = (hit_bot ? (is_spark ? 2.4f0 : 1.1f0) : (is_spark ? 3.0f0 : 1.6f0)) * (0.4f0 + _rs_rand01!(rs) * 0.8f0)
        r_vy = _rs_rand01!(rs)
        r_pit = _rs_rand01!(rs)
        r_sz = _rs_rand01!(rs)

        idx = _alloc_particle_slot!(rs)
        @inbounds begin
            rs.p_active[idx]  = Int32(1)
            rs.p_kind[idx]    = is_spark ? PARTICLE_SPARK : PARTICLE_DUST
            sc_off = (hit_bot && !is_spark) ? 0.07f0 : 0.0f0
            rs.p_x[idx]       = ix + cos(ang) * sc_off
            rs.p_y[idx]       = iy + (hit_bot && !is_spark ? (r_vy - 0.5f0) * 0.14f0 : 0.0f0)
            rs.p_z[idx]       = iz + sin(ang) * sc_off
            rs.p_vx[idx]      = cos(ang) * spd
            rs.p_vy[idx]      = is_spark ? (1.1f0 + r_vy * 2.2f0) : (0.35f0 + r_vy * 0.95f0)
            rs.p_vz[idx]      = sin(ang) * spd
            rs.p_yaw[idx]     = ang
            rs.p_pitch[idx]   = r_pit * 3.1415927f0
            rs.p_vyaw[idx]    = 0.0f0
            rs.p_vpitch[idx]  = 0.0f0
            if is_spark
                if hit_bot
                    # Fine dark-crimson droplet sparks (non-emissive)
                    rs.p_sx[idx] = 0.012f0
                    rs.p_sy[idx] = 0.012f0
                    rs.p_sz[idx] = 0.020f0
                    rs.p_ttl[idx] = 0.22f0
                    rs.p_max_ttl[idx] = 0.22f0
                    rs.p_r[idx] = 0.45f0
                    rs.p_g[idx] = 0.02f0
                    rs.p_b[idx] = 0.02f0
                    rs.p_mat[idx] = 11.0f0
                else
                    # Crisp metallic ricochet sparks
                    rs.p_sx[idx] = 0.008f0
                    rs.p_sy[idx] = 0.008f0
                    rs.p_sz[idx] = 0.048f0
                    rs.p_ttl[idx] = 0.20f0
                    rs.p_max_ttl[idx] = 0.20f0
                    rs.p_r[idx] = 1.0f0
                    rs.p_g[idx] = 0.88f0
                    rs.p_b[idx] = 0.52f0
                    rs.p_mat[idx] = 20.0f0
                end
            else
                if hit_bot
                    # Compact dark arterial mist puffs (packed as Mode 2 volumetric wisps)
                    ds = 0.08f0 + r_sz * 0.045f0
                    rs.p_sx[idx] = ds
                    rs.p_sy[idx] = ds
                    rs.p_sz[idx] = ds
                    rs.p_ttl[idx] = 0.24f0
                    rs.p_max_ttl[idx] = 0.24f0
                    rs.p_r[idx] = 0.26f0
                    rs.p_g[idx] = 0.022f0
                    rs.p_b[idx] = 0.020f0
                else
                    # Soft khaki concrete/sand dust mist puffs (packed as Mode 2 volumetric wisps)
                    ds = 0.14f0 + r_sz * 0.06f0
                    rs.p_sx[idx] = ds
                    rs.p_sy[idx] = ds
                    rs.p_sz[idx] = ds
                    rs.p_ttl[idx] = 0.46f0
                    rs.p_max_ttl[idx] = 0.46f0
                    rs.p_r[idx] = 0.68f0
                    rs.p_g[idx] = 0.60f0
                    rs.p_b[idx] = 0.48f0
                end
                rs.p_mat[idx] = 1.0f0
            end
        end
        k += Int32(1)
    end
    return nothing
end

function snap_spawn_explosion!(
    rs::SnapRenderState,
    ex::Float32, ey::Float32, ez::Float32,
    is_stun::Int32,
)::Nothing
    stun_fx = is_stun != Int32(0)
    k = Int32(0)
    while k < Int32(14)
        ang = _rs_rand01!(rs) * 6.2831855f0
        spd = (stun_fx ? 4.2f0 : 5.6f0) * (0.35f0 + _rs_rand01!(rs) * 0.85f0)
        r_vy = _rs_rand01!(rs)
        r_sz = _rs_rand01!(rs)
        is_spark = k < Int32(7)

        idx = _alloc_particle_slot!(rs)
        @inbounds begin
            rs.p_active[idx] = Int32(1)
            rs.p_kind[idx]   = is_spark ? PARTICLE_SPARK : PARTICLE_DUST
            rs.p_x[idx]      = ex + cos(ang) * 0.18f0
            rs.p_y[idx]      = ey + 0.16f0
            rs.p_z[idx]      = ez + sin(ang) * 0.18f0
            rs.p_vx[idx]     = cos(ang) * spd
            rs.p_vy[idx]     = is_spark ? (2.2f0 + r_vy * 4.4f0) : (1.0f0 + r_vy * 2.2f0)
            rs.p_vz[idx]     = sin(ang) * spd
            rs.p_yaw[idx]    = ang
            rs.p_pitch[idx]  = r_vy * 3.1415927f0
            rs.p_vyaw[idx]   = 0.0f0
            rs.p_vpitch[idx] = 0.0f0
            if is_spark
                rs.p_sx[idx] = 0.036f0
                rs.p_sy[idx] = 0.036f0
                rs.p_sz[idx] = 0.16f0
                rs.p_ttl[idx] = stun_fx ? 0.28f0 : 0.36f0
                rs.p_max_ttl[idx] = rs.p_ttl[idx]
                if stun_fx
                    rs.p_r[idx] = 0.90f0; rs.p_g[idx] = 0.96f0; rs.p_b[idx] = 1.0f0
                else
                    rs.p_r[idx] = 1.0f0;  rs.p_g[idx] = 0.56f0; rs.p_b[idx] = 0.14f0
                end
                rs.p_mat[idx] = 20.0f0
            else
                ds = 0.18f0 + r_sz * 0.18f0
                rs.p_sx[idx] = ds; rs.p_sy[idx] = ds; rs.p_sz[idx] = ds
                rs.p_ttl[idx] = stun_fx ? 0.65f0 : 0.85f0
                rs.p_max_ttl[idx] = rs.p_ttl[idx]
                if stun_fx
                    rs.p_r[idx] = 0.84f0; rs.p_g[idx] = 0.88f0; rs.p_b[idx] = 0.92f0
                else
                    rs.p_r[idx] = 0.34f0; rs.p_g[idx] = 0.30f0; rs.p_b[idx] = 0.25f0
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

@inline function _push_tracer_streak!(
    rs::SnapRenderState,
    x0::Float32, y0::Float32, z0::Float32,
    x1::Float32, y1::Float32, z1::Float32,
    cam_x::Float32, cam_y::Float32, cam_z::Float32,
    ttl::Float32, max_ttl::Float32,
    max_len::Float32, thick::Float32,
    r::Float32, g::Float32, b::Float32,
)::Nothing
    dx = x1 - x0; dy = y1 - y0; dz = z1 - z0
    total_len = sqrt(dx * dx + dy * dy + dz * dz)
    if total_len < 0.35f0
        return nothing
    end
    inv_l = 1.0f0 / total_len
    ux = dx * inv_l; uy = dy * inv_l; uz = dz * inv_l

    prog = snap_clamp32(1.0f0 - ttl / snap_max32(0.01f0, max_ttl), 0.0f0, 1.0f0)
    streak_len = snap_min32(max_len, total_len * 0.45f0)
    # Fast ballistic travel along ray (head advances to impact point, tail follows by streak_len)
    start_lead = snap_min32(total_len, snap_max32(1.4f0, streak_len))
    head_d = start_lead + (total_len - start_lead) * prog
    tail_d = snap_max32(0.0f0, head_d - streak_len)

    # Clip near-camera portion within 1.25m of camPos so streaks never cut across the viewer face
    cx_t = x0 + ux * tail_d - cam_x
    cy_t = y0 + uy * tail_d - cam_y
    cz_t = z0 + uz * tail_d - cam_z
    if (cx_t * cx_t + cy_t * cy_t + cz_t * cz_t) < 1.5625f0
        tail_d = snap_max32(tail_d, 1.35f0)
    end
    if head_d <= tail_d + 0.12f0
        return nothing
    end

    sx0 = x0 + ux * tail_d; sy0 = y0 + uy * tail_d; sz0 = z0 + uz * tail_d
    sx1 = x0 + ux * head_d; sy1 = y0 + uy * head_d; sz1 = z0 + uz * head_d
    # Smooth intensity taper over lifetime
    fade = snap_clamp32(ttl / snap_max32(0.01f0, max_ttl), 0.18f0, 1.0f0)
    _push_segment!(rs, sx0, sy0, sz0, sx1, sy1, sz1, thick * (0.72f0 + 0.28f0 * fade), r * fade, g * fade, b * fade)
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

@inline function _write_mesh_slot_tint!(
    rs::SnapRenderState, slot::Int32,
    tr::Float32, tg::Float32, tb::Float32, flash_amt::Float32,
)::Nothing
    base = slot * SNAP_MESH_SLOT_FLOATS + Int32(1)
    @inbounds begin
        rs.mesh_uni_buf[base + Int32(16)] = tr
        rs.mesh_uni_buf[base + Int32(17)] = tg
        rs.mesh_uni_buf[base + Int32(18)] = tb
        rs.mesh_uni_buf[base + Int32(19)] = flash_amt
    end
    return nothing
end

@inline function _write_mesh_slot_tint!(rs::SnapRenderState, slot::Int32, flash_amt::Float32)::Nothing
    return _write_mesh_slot_tint!(rs, slot, 0.0f0, 0.0f0, 0.0f0, flash_amt)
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
    team_mode::Int32, is_ally::Int32,
)::Nothing
    swing = sin(anim) * 0.24f0
    cy = cos(byaw); sy = sin(byaw)
    rx = cy; rz = sy
    fx = sy; fz = -cy
    hf = snap_clamp32(hit_f, 0.0f0, 1.0f0) * 0.28f0
    # Grounded non-emissive materials (never white emissive ghost!)
    mat_cloth = 11.0f0
    mat_gear  = 10.0f0

    base_tan_r = (team_mode == Int32(1) && is_ally == Int32(1)) ? 0.28f0 : 0.48f0
    base_tan_g = (team_mode == Int32(1) && is_ally == Int32(1)) ? 0.38f0 : 0.43f0
    base_tan_b = (team_mode == Int32(1) && is_ally == Int32(1)) ? 0.44f0 : 0.34f0

    tan_r = base_tan_r * (1.0f0 - hf) + 0.45f0 * hf
    tan_g = base_tan_g * (1.0f0 - hf) + 0.08f0 * hf
    tan_b = base_tan_b * (1.0f0 - hf) + 0.06f0 * hf

    dark_r = 0.20f0 * (1.0f0 - hf) + 0.45f0 * hf
    dark_g = 0.21f0 * (1.0f0 - hf) + 0.08f0 * hf
    dark_b = 0.20f0 * (1.0f0 - hf) + 0.06f0 * hf

    vis_r = (team_mode == Int32(1) && is_ally == Int32(1)) ? 0.26f0 : 0.78f0
    vis_g = (team_mode == Int32(1) && is_ally == Int32(1)) ? 0.56f0 : 0.24f0
    vis_b = (team_mode == Int32(1) && is_ally == Int32(1)) ? 0.78f0 : 0.20f0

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
    # MICH helmet + balaclava + team-colored goggles
    _push_inst!(rs, bx, by + 1.50f0, bz, -byaw, 0.14f0, 0.14f0, 0.15f0, 0.0f0, dark_r, dark_g, dark_b, mat_cloth)
    _push_inst!(rs, bx, by + 1.60f0, bz, -byaw, 0.18f0, 0.11f0, 0.19f0, 0.0f0, 0.25f0, 0.24f0, 0.21f0, mat_gear)
    _push_inst!(rs, bx + fx * 0.16f0, by + 1.54f0, bz + fz * 0.16f0, -byaw, 0.12f0, 0.042f0, 0.035f0, 0.0f0, vis_r, vis_g, vis_b, 10.0f0)
    # 3rd-person assault rifle
    _push_inst!(rs, bx + rx * 0.24f0 + fx * 0.34f0, by + 1.06f0, bz + rz * 0.24f0 + fz * 0.34f0, -byaw, 0.035f0, 0.048f0, 0.24f0, 0.0f0, 0.14f0, 0.15f0, 0.17f0, 10.0f0)
    _push_inst!(rs, bx + rx * 0.24f0 + fx * 0.64f0, by + 1.07f0, bz + rz * 0.24f0 + fz * 0.64f0, -byaw, 0.018f0, 0.018f0, 0.14f0, 0.0f0, 0.10f0, 0.11f0, 0.12f0, 10.0f0)
    _push_inst!(rs, bx + rx * 0.24f0 + fx * 0.38f0, by + 0.96f0, bz + rz * 0.24f0 + fz * 0.38f0, -byaw, 0.022f0, 0.075f0, 0.032f0, 0.0f0, 0.18f0, 0.18f0, 0.17f0, 10.0f0)
    return nothing
end

function _emit_operator!(
    rs::SnapRenderState,
    next_slot::Int32,
    has_op::Int32,
    bx::Float32, by::Float32, bz::Float32,
    byaw::Float32, anim::Float32, hit_f::Float32,
    team_mode::Int32, is_ally::Int32,
    stance::Int32 = Int32(0),
)::Int32
    if has_op == Int32(1) && (next_slot + Int32(2)) < SNAP_VM_MESH_SLOT
        cy = cos(byaw); sy = sin(byaw)
        rx = cy; rz = sy
        bob_y = stance == Int32(2) ? 0.0f0 : snap_abs32(sin(anim)) * 0.026f0
        leg_ang = stance == Int32(2) ? 0.0f0 : (stance == Int32(1) ? sin(anim) * 0.34f0 : sin(anim) * 0.50f0)
        hip_y = stance == Int32(2) ? 0.22f0 : (stance == Int32(1) ? 0.52f0 : 0.72f0)
        torso_pitch = stance == Int32(2) ? -1.32f0 : (stance == Int32(1) ? -0.16f0 : 0.0f0)
        leg_pitch = stance == Int32(2) ? -1.48f0 : (stance == Int32(1) ? -0.32f0 : 0.0f0)

        s_torso = next_slot
        s_leg_l = next_slot + Int32(1)
        s_leg_r = next_slot + Int32(2)
        next_slot += Int32(3)

        tr = 0.0f0; tg = 0.0f0; tb = 0.0f0
        if team_mode == Int32(1)
            if is_ally == Int32(1)
                tr = 0.26f0; tg = 0.56f0; tb = 0.78f0
            else
                tr = 0.78f0; tg = 0.24f0; tb = 0.20f0
            end
        end

        mat4_local_euler!(rs.mesh_uni_buf, s_torso * SNAP_MESH_SLOT_FLOATS + Int32(1), bx, by + hip_y + bob_y, bz, torso_pitch, -byaw, 0.0f0)
        _write_mesh_slot_tint!(rs, s_torso, tr, tg, tb, hit_f)
        _push_mesh_draw!(rs, s_torso, MESH_KIND_OP_TORSO, Int32(1))

        mat4_local_euler!(rs.mesh_uni_buf, s_leg_l * SNAP_MESH_SLOT_FLOATS + Int32(1), bx - rx * 0.125f0, by + hip_y, bz - rz * 0.125f0, leg_pitch + leg_ang, -byaw, 0.0f0)
        _write_mesh_slot_tint!(rs, s_leg_l, tr, tg, tb, hit_f)
        _push_mesh_draw!(rs, s_leg_l, MESH_KIND_OP_LEG, Int32(1))

        mat4_local_euler!(rs.mesh_uni_buf, s_leg_r * SNAP_MESH_SLOT_FLOATS + Int32(1), bx + rx * 0.125f0, by + hip_y, bz + rz * 0.125f0, leg_pitch - leg_ang, -byaw, 0.0f0)
        _write_mesh_slot_tint!(rs, s_leg_r, tr, tg, tb, hit_f)
        _push_mesh_draw!(rs, s_leg_r, MESH_KIND_OP_LEG, Int32(1))
    else
        _emit_fallback_bot!(rs, bx, by, bz, byaw, anim, hit_f, team_mode, is_ally)
    end
    return next_slot
end

function _emit_melee_knife!(
    rs::SnapRenderState,
    cam_x::Float32, cam_y::Float32, cam_z::Float32,
    eff_yaw::Float32, eff_pitch::Float32,
    m_prog::Float32,
)::Nothing
    # Crisp fast diagonal combat-knife slash from upper-right to lower-left
    slash_t = m_prog < 0.45f0 ? (m_prog / 0.45f0) : snap_max32(0.0f0, 1.0f0 - (m_prog - 0.45f0) / 0.55f0)
    sweep = m_prog < 0.45f0 ? (m_prog / 0.45f0) : 1.0f0
    kx = 0.28f0 - sweep * 0.54f0
    ky = 0.04f0 - sweep * 0.24f0 - (1.0f0 - slash_t) * 0.14f0
    kz = 0.28f0 + sin(slash_t * 3.1415927f0) * 0.22f0
    kp = -0.35f0 + sweep * 0.65f0
    # Gloved right hand + forearm
    _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, kx + 0.06f0, ky - 0.04f0, kz - 0.10f0, 0.036f0, 0.038f0, 0.090f0, 0.19f0, 0.18f0, 0.16f0, 11.0f0, kp)
    # Matte grip + crossguard
    _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, kx + 0.02f0, ky - 0.01f0, kz - 0.02f0, 0.016f0, 0.022f0, 0.065f0, 0.14f0, 0.14f0, 0.15f0, 16.0f0, kp)
    _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, kx, ky + 0.005f0, kz + 0.04f0, 0.024f0, 0.032f0, 0.010f0, 0.22f0, 0.23f0, 0.25f0, 10.0f0, kp)
    # Brushed steel combat blade + honed edge highlight
    _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, kx - 0.025f0, ky + 0.018f0, kz + 0.14f0, 0.005f0, 0.019f0, 0.105f0, 0.68f0, 0.72f0, 0.76f0, 10.0f0, kp)
    _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, kx - 0.035f0, ky + 0.024f0, kz + 0.22f0, 0.004f0, 0.011f0, 0.038f0, 0.80f0, 0.84f0, 0.88f0, 10.0f0, kp)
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
    if weapon != WEAP_DEAGLE
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox - 0.020f0, oy - 0.042f0, oz + 0.17f0, 0.038f0, 0.032f0, 0.052f0, 0.19f0, 0.18f0, 0.16f0, 11.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox - 0.095f0, oy - 0.135f0, oz + 0.04f0, 0.044f0, 0.044f0, 0.135f0, 0.44f0, 0.39f0, 0.30f0, 11.0f0, add_p)
    else
        # Two-handed pistol support grip
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox - 0.024f0, oy - 0.092f0, oz - 0.07f0, 0.034f0, 0.040f0, 0.052f0, 0.19f0, 0.18f0, 0.16f0, 11.0f0, add_p)
    end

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
    elseif weapon == WEAP_DEAGLE
        # Desert Eagle .50 AE: brushed nickel-steel slide, triangular barrel shroud, matte grip, 3-dot tritium irons
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.036f0, oz + 0.04f0, 0.020f0, 0.024f0, 0.120f0, 0.68f0, 0.70f0, 0.73f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.016f0, oz + 0.02f0, 0.019f0, 0.016f0, 0.105f0, 0.56f0, 0.58f0, 0.62f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.038f0, oz + 0.15f0, 0.015f0, 0.020f0, 0.055f0, 0.52f0, 0.54f0, 0.58f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy - 0.052f0, oz - 0.04f0, 0.018f0, 0.062f0, 0.030f0, 0.14f0, 0.14f0, 0.15f0, 16.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox - 0.011f0, oy + 0.064f0, oz - 0.06f0, 0.004f0, 0.008f0, 0.008f0, 0.16f0, 0.17f0, 0.19f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.011f0, oy + 0.064f0, oz - 0.06f0, 0.004f0, 0.008f0, 0.008f0, 0.16f0, 0.17f0, 0.19f0, 10.0f0, add_p)
        _push_weapon_part!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox + 0.000f0, oy + 0.066f0, oz + 0.16f0, 0.0035f0, 0.010f0, 0.006f0, 0.25f0, 0.96f0, 0.52f0, 20.0f0, add_p)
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

@inline function _push_wisp!(
    rs::SnapRenderState,
    wx::Float32, wy::Float32, wz::Float32,
    sc::Float32, alpha::Float32,
    r::Float32, g::Float32, b::Float32,
)::Nothing
    cnt = rs.wisp_count
    if cnt >= Int32(64)
        return nothing
    end
    wo = cnt * Int32(8) + Int32(1)
    @inbounds begin
        rs.wisp_buf[wo]            = wx
        rs.wisp_buf[wo + Int32(1)] = wy
        rs.wisp_buf[wo + Int32(2)] = wz
        rs.wisp_buf[wo + Int32(3)] = sc
        rs.wisp_buf[wo + Int32(4)] = alpha
        rs.wisp_buf[wo + Int32(5)] = r
        rs.wisp_buf[wo + Int32(6)] = g
        rs.wisp_buf[wo + Int32(7)] = b
    end
    rs.wisp_count = cnt + Int32(1)
    return nothing
end

# Ground-hugging desert dust wisps + Oil Yard refinery flare charcoal smoke (slots 23..28) & flame wisps (29..31)
function _emit_dust_wisps!(rs::SnapRenderState, st::SnapSimState, t32::Float32)::Nothing
    map_id = st.map_id
    w_r = map_id == MAP_CONCOURSE ? 0.84f0 : (map_id == MAP_BONEYARD ? 0.90f0 : 0.86f0)
    w_g = map_id == MAP_CONCOURSE ? 0.88f0 : (map_id == MAP_BONEYARD ? 0.66f0 : 0.72f0)
    w_b = map_id == MAP_CONCOURSE ? 0.94f0 : (map_id == MAP_BONEYARD ? 0.42f0 : 0.52f0)
    w_a_mul = map_id == MAP_CONCOURSE ? 0.35f0 : 1.0f0
    flare_on = (map_id == MAP_OILYARD)

    rs.wisp_count = Int32(0)
    wi = Int32(1)
    while wi <= SNAP_MAX_WISPS
        if flare_on && wi >= Int32(23)
            # 6 soft rising dark charcoal-gray volumetric smoke puffs drifting upward & downwind (-X, +Z)
            # from the Oil Yard refinery flare tip (exact snapmesh coords: x=47.6, y=32.2, z=-37.7)
            si = wi - Int32(23)
            sf = Float32(si)
            u = mod(t32 * 0.14f0 + sf * 0.16666667f0, 1.0f0)
            wx = 47.6f0 - u * 7.8f0 + sin(t32 * 0.70f0 + sf * 1.15f0) * 0.45f0
            wy = 32.2f0 + u * 9.2f0
            wz = -37.7f0 + u * 4.2f0 + cos(t32 * 0.55f0 + sf * 1.35f0) * 0.40f0
            sc = 1.60f0 + u * 3.60f0
            fade_in  = snap_clamp32(u / 0.15f0, 0.0f0, 1.0f0)
            fade_out = snap_clamp32((1.0f0 - u) / 0.45f0, 0.0f0, 1.0f0)
            alpha = 0.28f0 * fade_in * fade_out
            sr = 0.17f0 + u * 0.09f0
            sg = 0.16f0 + u * 0.08f0
            sb = 0.16f0 + u * 0.08f0
            _push_wisp!(rs, wx, wy, wz, sc, alpha, sr, sg, sb)
        else
            @inbounds begin
                raw_x = rs.w_x[wi] + t32 * rs.w_vx[wi] + 24.0f0
                wx = mod(raw_x, 48.0f0) - 24.0f0
                ph = rs.w_phase[wi]
                wy = rs.w_y[wi] + sin(t32 * 0.65f0 + ph) * 0.22f0
                wz = rs.w_z[wi] + cos(t32 * 0.35f0 + ph) * 0.35f0
                sc = rs.w_scale[wi]
                alpha = (0.075f0 + 0.045f0 * (0.5f0 + 0.5f0 * sin(t32 * 0.45f0 + ph * 1.7f0))) * w_a_mul
            end
            _push_wisp!(rs, wx, wy, wz, sc, alpha, w_r, w_g, w_b)
        end
        wi += Int32(1)
    end
    if flare_on
        # 3 soft animated glowing amber-orange flame/heat wisps rising organically from NE refinery flare stack
        fi_idx = Int32(0)
        while fi_idx < Int32(3)
            ff = Float32(fi_idx)
            fu = mod(t32 * 0.85f0 + ff * 0.33333334f0, 1.0f0)
            flick = sin(t32 * 5.8f0 + ff * 2.15f0)
            sway  = cos(t32 * 4.4f0 + ff * 1.75f0)
            fx_w  = 47.92f0 - fu * 0.56f0 + flick * (0.14f0 + fu * 0.16f0)
            fy_w  = 30.15f0 + fu * 2.75f0
            fz_w  = -37.88f0 + fu * 0.34f0 + sway * (0.12f0 + fu * 0.14f0)
            fsc   = 1.15f0 + fu * 0.95f0 + 0.12f0 * flick
            fin   = snap_clamp32(fu / 0.18f0, 0.0f0, 1.0f0)
            fout  = snap_clamp32((1.0f0 - fu) / 0.42f0, 0.0f0, 1.0f0)
            fa    = (0.28f0 + 0.08f0 * (0.5f0 + 0.5f0 * flick)) * fin * fout
            fr_w  = 1.00f0 - fu * 0.06f0
            fg_w  = 0.72f0 - fu * 0.38f0
            fb_w  = 0.22f0 - fu * 0.16f0
            _push_wisp!(rs, fx_w, fy_w, fz_w, fsc, fa, fr_w, fg_w, fb_w)
            fi_idx += Int32(1)
        end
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
    in_killcam = (st.kc_active != Int32(0) && st.kc_count > Int32(0))
    kc_idx  = Int32(1)
    kc_idx1 = Int32(1)
    kc_frac = 0.0f0
    kc_bot_pov = false
    if in_killcam
        kci0 = st.kc_play_idx
        kc_idx = (kci0 >= Int32(1) && kci0 <= KC_LEN) ? kci0 : Int32(1)
        kci1 = st.kc_play_idx1
        kc_idx1 = (kci1 >= Int32(1) && kci1 <= KC_LEN) ? kci1 : kc_idx
        kc_frac = snap_clamp32(st.kc_play_frac, 0.0f0, 1.0f0)
        kc_bot_pov = (st.kc_killer_id >= Int32(1) && st.kc_killer_id <= SNAP_NUM_BOTS)
    end
    kc_frac64 = Float64(kc_frac)

    # 1. Camera dynamics: Smooth interpolated Final Killcam (+ Bot Killer POV) OR smooth step-up/down, spring dip, roll, FOV
    ads = Float32(st.ads)
    w_id = st.weapon
    target_cam_y = Float32(st.py + st.eye_h)
    if in_killcam
        if kc_bot_pov
            kb = st.kc_killer_id
            kb0 = (kc_idx - Int32(1)) * SNAP_NUM_BOTS + kb
            kb1 = (kc_idx1 - Int32(1)) * SNAP_NUM_BOTS + kb
            @inbounds y_lerp = st.kc_by[kb0] + (st.kc_by[kb1] - st.kc_by[kb0]) * kc_frac64
            target_cam_y = Float32(y_lerp + PLR_STAND_EYE)
            ads = 0.0f0
            w_id = (st.kc_weap >= WEAP_CARBINE && st.kc_weap <= WEAP_DEAGLE) ? st.kc_weap : WEAP_CARBINE
        else
            @inbounds begin
                a0 = st.kc_ads[kc_idx]
                a1 = st.kc_ads[kc_idx1]
                py0 = st.kc_py[kc_idx]
                py1 = st.kc_py[kc_idx1]
                w_id = st.kc_weap_buf[kc_idx]
            end
            ads = Float32(a0 + (a1 - a0) * kc_frac64)
            target_cam_y = Float32(py0 + (py1 - py0) * kc_frac64 + PLR_STAND_EYE)
        end
    end

    if in_killcam || st.mode != rs.prev_cam_mode || rs.cam_y_snapped == Int32(0) || snap_abs32(target_cam_y - rs.smooth_cam_y) > 2.2f0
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

    # Authoritative IW4 camera orientation synced 1:1 with SnapSim raycasts + flinch + fall punch (or Final Killcam)
    eff_yaw = 0.0f0
    eff_pitch = 0.0f0
    cam_x = 0.0f0
    cam_y = 0.0f0
    cam_z = 0.0f0
    if in_killcam
        if kc_bot_pov
            kb = st.kc_killer_id
            kb0 = (kc_idx - Int32(1)) * SNAP_NUM_BOTS + kb
            kb1 = (kc_idx1 - Int32(1)) * SNAP_NUM_BOTS + kb
            @inbounds begin
                bx0 = st.kc_bx[kb0]; bx1 = st.kc_bx[kb1]
                bz0 = st.kc_bz[kb0]; bz1 = st.kc_bz[kb1]
                yw0 = st.kc_byaw[kb0]; yw1 = st.kc_byaw[kb1]
            end
            cam_x     = Float32(bx0 + (bx1 - bx0) * kc_frac64)
            cam_y     = target_cam_y
            cam_z     = Float32(bz0 + (bz1 - bz0) * kc_frac64)
            eff_yaw   = Float32(snap_wrap_angle(yw0 + snap_wrap_angle(yw1 - yw0) * kc_frac64))
            eff_pitch = 0.0f0
        else
            @inbounds begin
                px0 = st.kc_px[kc_idx]; px1 = st.kc_px[kc_idx1]
                pz0 = st.kc_pz[kc_idx]; pz1 = st.kc_pz[kc_idx1]
                yw0 = st.kc_yaw[kc_idx]; yw1 = st.kc_yaw[kc_idx1]
                pt0 = st.kc_pitch[kc_idx]; pt1 = st.kc_pitch[kc_idx1]
            end
            cam_x     = Float32(px0 + (px1 - px0) * kc_frac64)
            cam_y     = target_cam_y
            cam_z     = Float32(pz0 + (pz1 - pz0) * kc_frac64)
            eff_yaw   = Float32(snap_wrap_angle(yw0 + snap_wrap_angle(yw1 - yw0) * kc_frac64))
            eff_pitch = snap_clamp32(Float32(pt0 + (pt1 - pt0) * kc_frac64), -1.483f0, 1.483f0)
        end
    else
        eff_yaw = Float32(st.yaw + st.recoil_yaw + st.sway_yaw + st.flinch_yaw)
        eff_pitch = snap_clamp32(
            Float32(st.pitch + st.recoil_pitch + st.sway_pitch + st.flinch_pitch - st.fall_punch * 0.45),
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
    end

    # 2. Consume one-shot VFX events + update sway, bolt timer + delayed sniper casing, airstrike jet, explosions, particles
    if !in_killcam && st.ev_shot > Int32(0)
        if st.ev_shot == Int32(2)
            # Sniper brass casing ejects mid bolt-cycle (not frame 0 of the shot!)
            rs.sniper_bolt_t = 0.55f0
            rs.sniper_casing_pending = Int32(1)
        else
            snap_spawn_casing!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, st.weapon)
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

    if st.ev_frag_boom > Int32(0)
        snap_spawn_explosion!(rs, Float32(st.frag_boom_x), Float32(st.frag_boom_y), Float32(st.frag_boom_z), Int32(0))
    end
    if st.ev_stun_boom > Int32(0)
        snap_spawn_explosion!(rs, Float32(st.stun_boom_x), Float32(st.stun_boom_y), Float32(st.stun_boom_z), Int32(1))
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
        snap_spawn_explosion!(rs, bx, 0.35f0, bz, Int32(0))
    end
    if st.ev_harrier_shot > Int32(0)
        snap_spawn_impact!(rs, Float32(st.harrier_tx), Float32(st.harrier_ty), Float32(st.harrier_tz), Int32(0))
    end

    sway_a = snap_min32(1.0f0, fdt * 11.0f0)
    tgt_sx = snap_clamp32(Float32(-look_dyaw * 0.36), -0.028f0, 0.028f0)
    tgt_sy = snap_clamp32(Float32(-look_dpitch * 0.32), -0.022f0, 0.022f0)
    rs.vm_sway_x += (tgt_sx - rs.vm_sway_x) * sway_a
    rs.vm_sway_y += (tgt_sy - rs.vm_sway_y) * sway_a

    if st.weapon != WEAP_SNIPER || st.respawn_timer > 0.0
        rs.sniper_bolt_t = 0.0f0
        rs.sniper_casing_pending = Int32(0)
    elseif rs.sniper_bolt_t > 0.0f0
        rs.sniper_bolt_t = snap_max32(0.0f0, rs.sniper_bolt_t - fdt)
        if rs.sniper_casing_pending == Int32(1) && rs.sniper_bolt_t <= 0.30f0
            snap_spawn_casing!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, WEAP_SNIPER)
            rs.sniper_casing_pending = Int32(0)
        end
    end
    if rs.strike_jet_t > 0.0f0
        rs.strike_jet_t = snap_max32(0.0f0, rs.strike_jet_t - fdt)
    end

    _update_particles!(rs, fdt)

    # 3. Build Camera View, Projection, VP, invVP, tight Inner-Arena LightVP, 3-Map Theme & Post Uniforms
    target_vfov = w_id == WEAP_SNIPER ? IW4_VFOV_SCOPE_F32 : (w_id == WEAP_DEAGLE ? IW4_VFOV_ADS_PISTOL_F32 : (w_id == WEAP_SMG ? IW4_VFOV_ADS_SMG_F32 : IW4_VFOV_ADS_AR_F32))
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

    # 3-Map Theme Sun & Atmospheric Fog Palette (sunDir.w = mapTheme matches world_pbr.wgsl!)
    map_id = st.map_id
    map_theme = Float32(map_id)
    sun_x = 0.54f0; sun_y = 0.77f0; sun_z = 0.34f0
    fog_r = 0.84f0; fog_g = 0.71f0; fog_b = 0.50f0
    if map_id == MAP_CONCOURSE
        sun_x = 0.48f0; sun_y = 0.82f0; sun_z = 0.31f0
        fog_r = 0.76f0; fog_g = 0.82f0; fog_b = 0.90f0
    elseif map_id == MAP_BONEYARD
        sun_x = 0.60f0; sun_y = 0.68f0; sun_z = 0.42f0
        fog_r = 0.88f0; fog_g = 0.62f0; fog_b = 0.38f0
    end
    mat4_lookat!(ms, _MS_LIGHT_VIEW, sun_x * 48.0f0, sun_y * 48.0f0, sun_z * 48.0f0, 0.0f0, 2.5f0, 0.0f0, 0.0f0, 1.0f0, 0.0f0)
    mat4_ortho!(ms, _MS_LIGHT_PROJ, -24.0f0, 24.0f0, -24.0f0, 24.0f0, 4.0f0, 96.0f0)
    mat4_mul!(rs.uni_buf, Int32(33), ms, _MS_LIGHT_PROJ, ms, _MS_LIGHT_VIEW)

    live_fx    = (st.mode == Int32(1) && !in_killcam)
    stun_flash = live_fx ? snap_clamp32(st.player_stun_t / 2.2f0, 0.0f0, 1.0f0) : 0.0f0
    low_hp     = st.hp < 45.0 ? snap_clamp32((45.0f0 - Float32(st.hp)) / 45.0f0, 0.0f0, 1.0f0) : 0.0f0
    dmg_pulse  = live_fx ? snap_clamp32(snap_max32(Float32(st.hurt_flash), low_hp * 0.88f0), 0.0f0, 1.0f0) : 0.0f0

    @inbounds begin
        rs.uni_buf[49] = cam_x; rs.uni_buf[50] = cam_y; rs.uni_buf[51] = cam_z; rs.uni_buf[52] = t32
        rs.uni_buf[53] = sun_x; rs.uni_buf[54] = sun_y; rs.uni_buf[55] = sun_z; rs.uni_buf[56] = map_theme
        rs.uni_buf[57] = fog_r; rs.uni_buf[58] = fog_g; rs.uni_buf[59] = fog_b; rs.uni_buf[60] = stun_flash
        rs.muzzle_light[4] = 0.0f0

        rs.post_uni_buf[1] = stun_flash
        rs.post_uni_buf[2] = dmg_pulse
        rs.post_uni_buf[3] = map_theme
        rs.post_uni_buf[4] = 0.22f0
    end

    # 4. Pack World Meshes, Fallback Brushes, Bots, Remote Players, Killstreaks, Grenades, Domination Flags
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
        # Exterior 230m sculpted horizon never casts into inner arena shadow map (shadow = 0)
        _push_mesh_draw!(rs, next_slot, MESH_KIND_EXTERIOR, Int32(0))
        next_slot += Int32(1)
    end

    team_mode = (st.mode_id == MODE_TDM || st.mode_id == MODE_DOM) ? Int32(1) : Int32(0)

    # Articulated Bot Operators (smoothly lerped kc_bx/by/bz/byaw + kc_bot_alive mask during Final Killcam!)
    bot_lim = st.active_bot_count < Int32(0) ? Int32(0) : (st.active_bot_count > SNAP_NUM_BOTS ? SNAP_NUM_BOTS : st.active_bot_count)
    kc_base0 = (kc_idx - Int32(1)) * SNAP_NUM_BOTS
    kc_base1 = (kc_idx1 - Int32(1)) * SNAP_NUM_BOTS
    kc_amask = in_killcam ? (@inbounds st.kc_bot_alive[kc_idx]) : Int32(0)
    b = Int32(1)
    while b <= bot_lim
        @inbounds alive = st.bot_alive[b]
        show_bot = false
        if in_killcam
            if !(kc_bot_pov && b == st.kc_killer_id)
                if kc_amask != Int32(0)
                    show_bot = (kc_amask & (Int32(1) << (b - Int32(1)))) != Int32(0)
                else
                    show_bot = (alive == Int32(1))
                end
            end
        else
            show_bot = (alive == Int32(1))
        end
        if show_bot
            @inbounds begin
                if in_killcam
                    bx = Float32(st.kc_bx[kc_base0 + b] + (st.kc_bx[kc_base1 + b] - st.kc_bx[kc_base0 + b]) * kc_frac64)
                    by = Float32(st.kc_by[kc_base0 + b] + (st.kc_by[kc_base1 + b] - st.kc_by[kc_base0 + b]) * kc_frac64)
                    bz = Float32(st.kc_bz[kc_base0 + b] + (st.kc_bz[kc_base1 + b] - st.kc_bz[kc_base0 + b]) * kc_frac64)
                    yw0 = st.kc_byaw[kc_base0 + b]
                    yw1 = st.kc_byaw[kc_base1 + b]
                    byaw = Float32(snap_wrap_angle(yw0 + snap_wrap_angle(yw1 - yw0) * kc_frac64))
                else
                    bx   = Float32(st.bot_x[b])
                    by   = Float32(st.bot_y[b])
                    bz   = Float32(st.bot_z[b])
                    byaw = Float32(st.bot_yaw[b])
                end
                anim = Float32(st.bot_anim[b])
                hit_f = st.bot_hit_flash[b] > 0.0 ? 1.0f0 : 0.0f0
                is_ally = (team_mode == Int32(1) && st.bot_team[b] == st.player_team) ? Int32(1) : Int32(0)
            end
            next_slot = _emit_operator!(rs, next_slot, has_op, bx, by, bz, byaw, anim, hit_f, team_mode, is_ally)
        end
        b += Int32(1)
    end

    # Active Remote Multiplayer Operators (organic operator_torso / operator_leg mesh slots, team-tinted, full stance parity)
    r = Int32(1)
    while r <= MAX_REMOTES
        @inbounds r_act   = st.rem_active[r]
        @inbounds r_hp    = st.rem_hp[r]
        @inbounds r_flags = st.rem_flags[r]
        if r_act == Int32(1) && r_hp > 0.0 && (r_flags & Int32(16)) == Int32(0)
            @inbounds begin
                rx_p   = Float32(st.rem_x[r])
                ry_p   = Float32(st.rem_y[r])
                rz_p   = Float32(st.rem_z[r])
                ryaw   = Float32(st.rem_yaw[r])
                rhit_f = st.rem_hit_t[r] > 0.0 ? 1.0f0 : 0.0f0
                r_ally = (team_mode == Int32(1) && st.rem_team[r] == st.player_team) ? Int32(1) : Int32(0)
                if rs.rem_prev_init[r] == Int32(0)
                    rs.rem_prev_x[r] = rx_p
                    rs.rem_prev_z[r] = rz_p
                    rs.rem_prev_init[r] = Int32(1)
                else
                    rdx = rx_p - rs.rem_prev_x[r]
                    rdz = rz_p - rs.rem_prev_z[r]
                    ds  = sqrt(rdx * rdx + rdz * rdz)
                    if ds > 0.001f0 && ds < 4.0f0
                        rs.rem_anim_phase[r] += ds * 2.6f0
                    end
                    rs.rem_prev_x[r] = rx_p
                    rs.rem_prev_z[r] = rz_p
                end
                r_anim = rs.rem_anim_phase[r]
                r_fire = st.rem_fire_t[r]
            end
            r_stance = (r_flags & Int32(8)) != Int32(0) ? Int32(2) : ((r_flags & Int32(4)) != Int32(0) ? Int32(1) : Int32(0))
            next_slot = _emit_operator!(rs, next_slot, has_op, rx_p, ry_p, rz_p, ryaw, r_anim, rhit_f, team_mode, r_ally, r_stance)
            # 3rd-person remote muzzle flash emitted as Mode 1 starburst wisp after _emit_dust_wisps!
        else
            @inbounds begin
                rs.rem_prev_init[r] = Int32(0)
                rs.rem_anim_phase[r] = 0.0f0
            end
        end
        r += Int32(1)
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

    # Visual Killstreak 2: Precision Airstrike Fighter Jet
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

    # Visual Killstreak 3: 7-Kill Harrier VTOL Hover Jet
    if st.harrier_timer > 0.0f0
        hx = Float32(st.harrier_x)
        hy = Float32(st.harrier_y) + sin(t32 * 3.2f0) * 0.18f0
        hz = Float32(st.harrier_z)
        hyaw = Float32(st.harrier_yaw)
        cf_h = cos(hyaw); sf_h = sin(hyaw)
        hf_x = sf_h; hf_z = -cf_h
        hr_x = cf_h; hr_z = sf_h
        # Dark gunmetal VTOL fuselage, nose radome, cockpit canopy, swept wings, intakes & tailfin
        _push_inst!(rs, hx, hy, hz, -hyaw, 0.58f0, 0.44f0, 2.85f0, 0.05f0, 0.24f0, 0.26f0, 0.30f0, 5.0f0)
        _push_inst!(rs, hx + hf_x * 2.55f0, hy - 0.06f0, hz + hf_z * 2.55f0, -hyaw, 0.34f0, 0.28f0, 0.82f0, 0.08f0, 0.18f0, 0.20f0, 0.23f0, 5.0f0)
        _push_inst!(rs, hx + hf_x * 1.15f0, hy + 0.44f0, hz + hf_z * 1.15f0, -hyaw, 0.32f0, 0.22f0, 0.78f0, 0.0f0, 0.12f0, 0.24f0, 0.32f0, 13.0f0)
        _push_inst!(rs, hx - hf_x * 0.25f0, hy + 0.14f0, hz - hf_z * 0.25f0, -hyaw, 3.45f0, 0.09f0, 0.92f0, 0.0f0, 0.22f0, 0.24f0, 0.28f0, 5.0f0)
        _push_inst!(rs, hx - hr_x * 0.78f0 + hf_x * 0.35f0, hy - 0.02f0, hz - hr_z * 0.78f0 + hf_z * 0.35f0, -hyaw, 0.28f0, 0.34f0, 0.95f0, 0.0f0, 0.20f0, 0.22f0, 0.26f0, 5.0f0)
        _push_inst!(rs, hx + hr_x * 0.78f0 + hf_x * 0.35f0, hy - 0.02f0, hz + hr_z * 0.78f0 + hf_z * 0.35f0, -hyaw, 0.28f0, 0.34f0, 0.95f0, 0.0f0, 0.20f0, 0.22f0, 0.26f0, 5.0f0)
        _push_inst!(rs, hx - hf_x * 2.45f0, hy + 0.85f0, hz - hf_z * 2.45f0, -hyaw, 0.10f0, 0.82f0, 0.62f0, 0.0f0, 0.20f0, 0.22f0, 0.26f0, 5.0f0)
        _push_inst!(rs, hx - hf_x * 2.55f0, hy + 0.08f0, hz - hf_z * 2.55f0, -hyaw, 1.45f0, 0.07f0, 0.42f0, 0.0f0, 0.22f0, 0.24f0, 0.28f0, 5.0f0)
        # Dual downward-vectored glowing VTOL thruster exhaust cones
        thr_pulse = 0.75f0 + 0.25f0 * sin(t32 * 28.0f0)
        _push_inst!(rs, hx - hr_x * 0.68f0, hy - 0.68f0, hz - hr_z * 0.68f0, -hyaw, 0.22f0, 0.55f0 * thr_pulse, 0.22f0, 0.0f0, 1.0f0, 0.62f0, 0.18f0, 20.0f0)
        _push_inst!(rs, hx + hr_x * 0.68f0, hy - 0.68f0, hz + hr_z * 0.68f0, -hyaw, 0.22f0, 0.55f0 * thr_pulse, 0.22f0, 0.0f0, 1.0f0, 0.62f0, 0.18f0, 20.0f0)
        # Autocannon muzzle flash when firing
        if st.ev_harrier_shot > Int32(0) || st.harrier_fire_t > 0.30f0
            _push_inst!(rs, hx + hf_x * 0.55f0, hy - 0.56f0, hz + hf_z * 0.55f0, -hyaw, 0.20f0, 0.20f0, 0.55f0, 0.35f0, 1.0f0, 0.86f0, 0.42f0, 20.0f0)
        end
    end

    # Active Frag Grenade
    if st.frag_active != Int32(0)
        gx = Float32(st.frag_x); gy = Float32(st.frag_y); gz = Float32(st.frag_z)
        g_spin = t32 * 9.0f0
        _push_inst!(rs, gx, gy, gz, g_spin, 0.065f0, 0.085f0, 0.065f0, g_spin * 0.7f0, 0.24f0, 0.31f0, 0.20f0, 10.0f0)
        _push_inst!(rs, gx, gy + 0.075f0, gz, g_spin, 0.032f0, 0.032f0, 0.032f0, 0.0f0, 0.45f0, 0.47f0, 0.49f0, 10.0f0)
    end

    # Active Stun Grenade
    if st.stun_active != Int32(0)
        sx_g = Float32(st.stun_x); sy_g = Float32(st.stun_y); sz_g = Float32(st.stun_z)
        s_spin = t32 * 10.5f0
        _push_inst!(rs, sx_g, sy_g, sz_g, s_spin, 0.055f0, 0.095f0, 0.055f0, s_spin * 0.8f0, 0.34f0, 0.42f0, 0.52f0, 10.0f0)
        _push_inst!(rs, sx_g, sy_g + 0.080f0, sz_g, s_spin, 0.036f0, 0.025f0, 0.036f0, 0.0f0, 0.72f0, 0.88f0, 1.0f0, 20.0f0)
    end

    # Domination A/B/C Flag Poles (grounded flanged collar + galvanized mast + multi-segment undulating cloth pennant)
    if st.mode_id == MODE_DOM
        f = Int32(1)
        while f <= SNAP_NUM_FLAGS
            @inbounds begin
                fx_f = Float32(st.flag_x[f])
                fy_f = Float32(st.flag_y[f])
                fz_f = Float32(st.flag_z[f])
                ow   = st.flag_owner[f]
            end
            fr = 0.62f0; fg = 0.58f0; fb = 0.50f0
            br = 0.74f0; bg = 0.60f0; bb = 0.28f0
            if ow == st.player_team && ow != Int32(0)
                fr = 0.20f0; fg = 0.54f0; fb = 0.90f0
                br = 0.12f0; bg = 0.18f0; bb = 0.28f0
            elseif ow != Int32(0)
                fr = 0.84f0; fg = 0.24f0; fb = 0.20f0
                br = 0.24f0; bg = 0.10f0; bb = 0.10f0
            end
            # Weighted steel collar base + bolted flange ring + galvanized mast + finial cap
            _push_inst!(rs, fx_f, fy_f + 0.030f0, fz_f, 0.0f0, 0.34f0, 0.030f0, 0.34f0, 0.0f0, 0.22f0, 0.24f0, 0.27f0, 12.0f0)
            _push_inst!(rs, fx_f, fy_f + 0.085f0, fz_f, 0.785f0, 0.17f0, 0.055f0, 0.17f0, 0.0f0, 0.32f0, 0.34f0, 0.38f0, 12.0f0)
            _push_inst!(rs, fx_f, fy_f + 1.88f0, fz_f, 0.0f0, 0.034f0, 1.84f0, 0.034f0, 0.0f0, 0.54f0, 0.56f0, 0.60f0, 12.0f0)
            _push_inst!(rs, fx_f, fy_f + 3.68f0, fz_f, 0.0f0, 0.056f0, 0.042f0, 0.056f0, 0.0f0, 0.28f0, 0.30f0, 0.34f0, 12.0f0)
            # 3-segment undulating tactical cloth pennant + contrast border trim
            seg_c = Int32(0)
            while seg_c < Int32(3)
                sf_i = Float32(seg_c)
                phase = t32 * 4.2f0 + Float32(f) * 1.7f0 - sf_i * 0.95f0
                yaw_w = sin(phase) * (0.12f0 + sf_i * 0.09f0)
                dist_x = 0.22f0 + sf_i * 0.38f0
                sway_z = sin(phase) * (0.04f0 + sf_i * 0.065f0)
                drape_y = 3.24f0 - sf_i * 0.035f0 + cos(phase) * 0.018f0
                h_seg = 0.37f0 - sf_i * 0.035f0
                _push_inst!(rs, fx_f + dist_x, fy_f + drape_y, fz_f + sway_z, yaw_w, 0.20f0, h_seg, 0.016f0, 0.0f0, fr, fg, fb, 11.0f0)
                # Subtle gold (neutral) or dark tactical contrast border stripe along top edge
                _push_inst!(rs, fx_f + dist_x, fy_f + drape_y + h_seg - 0.045f0, fz_f + sway_z, yaw_w, 0.20f0, 0.045f0, 0.019f0, 0.0f0, br, bg, bb, 11.0f0)
                seg_c += Int32(1)
            end
            # 4 grounded cardinal perimeter anchor stakes
            st_i = Int32(0)
            while st_i < Int32(4)
                sa = Float32(st_i) * 1.5707964f0
                _push_inst!(rs, fx_f + cos(sa) * 3.15f0, fy_f + 0.10f0, fz_f + sin(sa) * 3.15f0, -sa, 0.032f0, 0.10f0, 0.032f0, 0.0f0, 0.24f0, 0.26f0, 0.28f0, 12.0f0)
                st_i += Int32(1)
            end
            f += Int32(1)
        end
    end

    # Cutoff: everything pushed before here casts directional PCF shadows; soft rings, tracers & particles do not
    rs.shadow_cast_count = rs.inst_count

    # Subtle Tactical Domination Ground Capture Rings + Low-Glare Top Strobe Cap (non-shadow-casting)
    if st.mode_id == MODE_DOM
        f = Int32(1)
        while f <= SNAP_NUM_FLAGS
            @inbounds begin
                fx_f = Float32(st.flag_x[f])
                fy_f = Float32(st.flag_y[f])
                fz_f = Float32(st.flag_z[f])
                ow   = st.flag_owner[f]
                pr   = st.flag_prog[f]
            end
            fr = 0.58f0; fg = 0.54f0; fb = 0.46f0
            if ow == st.player_team && ow != Int32(0)
                fr = 0.20f0; fg = 0.54f0; fb = 0.90f0
            elseif ow != Int32(0)
                fr = 0.84f0; fg = 0.24f0; fb = 0.20f0
            end
            contested = (snap_abs32(pr) > 0.02f0 && snap_abs32(pr) < 0.99f0)
            strobe_mul = contested ? (0.36f0 + 0.28f0 * sin(t32 * 9.0f0)) : 0.46f0
            ring_mul   = contested ? (0.82f0 + 0.18f0 * sin(t32 * 8.0f0)) : 0.90f0
            rr = fr * ring_mul; rg = fg * ring_mul; rb = fb * ring_mul
            # Compact low-glare top strobe lens
            _push_inst!(rs, fx_f, fy_f + 3.74f0, fz_f, 0.0f0, 0.052f0, 0.042f0, 0.052f0, 0.0f0, fr * strobe_mul, fg * strobe_mul, fb * strobe_mul, 20.0f0)
            # 24-segment grounded weathered tactical paint capture ring (radius 3.15m matching SnapSim d2 <= 10.24)
            seg = Int32(0)
            ring_r = 3.15f0
            while seg < Int32(24)
                am = (Float32(seg) + 0.5f0) * 0.2617994f0
                rx_s = fx_f + cos(am) * ring_r
                rz_s = fz_f + sin(am) * ring_r
                _push_inst!(rs, rx_s, fy_f + 0.016f0, rz_s, -am, 0.032f0, 0.010f0, 0.41f0, 0.0f0, rr, rg, rb, 2.0f0)
                seg += Int32(1)
            end
            f += Int32(1)
        end
    end

    # Active Frag blinking danger indicator (emissive, non-shadow)
    if st.frag_active != Int32(0)
        blink = unsafe_trunc(Int32, floor(t32 * 8.0f0))
        if (blink & Int32(1)) == Int32(0)
            _push_inst!(rs, Float32(st.frag_x), Float32(st.frag_y) + 0.11f0, Float32(st.frag_z), 0.0f0, 0.04f0, 0.04f0, 0.04f0, 0.0f0, 1.0f0, 0.18f0, 0.12f0, 20.0f0)
        end
    end

    # Fast-Traveling Tapered Ballistic Tracers (kind 1 = player, 2 = bot/remote, 3 = airstrike / Harrier autocannon)
    ti = Int32(1)
    while ti <= SNAP_MAX_TRACERS
        @inbounds begin
            ttl = Float32(st.tr_ttl[ti])
            kind = st.tr_kind[ti]
            if ttl > 0.0f0 && kind > Int32(0)
                x0 = Float32(st.tr_x0[ti]); y0 = Float32(st.tr_y0[ti]); z0 = Float32(st.tr_z0[ti])
                x1 = Float32(st.tr_x1[ti]); y1 = Float32(st.tr_y1[ti]); z1 = Float32(st.tr_z1[ti])
                if kind == Int32(1)
                    _push_tracer_streak!(rs, x0, y0, z0, x1, y1, z1, cam_x, cam_y, cam_z, ttl, 0.14f0, 2.2f0, 0.0045f0, 1.0f0, 0.90f0, 0.58f0)
                elseif kind == Int32(2)
                    _push_tracer_streak!(rs, x0, y0, z0, x1, y1, z1, cam_x, cam_y, cam_z, ttl, 0.18f0, 2.6f0, 0.0055f0, 1.0f0, 0.52f0, 0.24f0)
                elseif kind == Int32(3)
                    _push_tracer_streak!(rs, x0, y0, z0, x1, y1, z1, cam_x, cam_y, cam_z, ttl, 0.32f0, 6.2f0, 0.062f0, 1.0f0, 0.80f0, 0.34f0)
                end
            end
        end
        ti += Int32(1)
    end

    # Soft ground-hugging airborne wisps + Oil Yard flare volumetric smoke puffs (resets rs.wisp_count = 0)
    _emit_dust_wisps!(rs, st, t32)

    # Combat Particles: PARTICLE_DUST -> Mode 2 volumetric mist wisps (wisp_buf); casings & sparks -> inst_buf
    pi_idx = Int32(1)
    while pi_idx <= SNAP_MAX_PARTICLES
        @inbounds if rs.p_active[pi_idx] == Int32(1)
            pkind = rs.p_kind[pi_idx]
            frac  = snap_clamp32(rs.p_ttl[pi_idx] / snap_max32(0.001f0, rs.p_max_ttl[pi_idx]), 0.0f0, 1.0f0)
            if pkind == PARTICLE_DUST
                # Reserve wisp slots (63..64) for first-person HDR muzzle flash + gunsmoke
                if rs.wisp_count < Int32(62)
                    w_sc = rs.p_sx[pi_idx] * (1.05f0 + (1.0f0 - frac) * 1.15f0)
                    _push_wisp!(
                        rs,
                        rs.p_x[pi_idx], rs.p_y[pi_idx], rs.p_z[pi_idx],
                        w_sc, -(frac * 0.58f0),
                        rs.p_r[pi_idx], rs.p_g[pi_idx], rs.p_b[pi_idx],
                    )
                end
            else
                fade  = snap_max32(0.1f0, frac)
                s_fac = pkind == PARTICLE_CASING ? 1.0f0 : fade
                _push_inst!(
                    rs,
                    rs.p_x[pi_idx], rs.p_y[pi_idx], rs.p_z[pi_idx], rs.p_yaw[pi_idx],
                    rs.p_sx[pi_idx] * s_fac, rs.p_sy[pi_idx] * s_fac, rs.p_sz[pi_idx], rs.p_pitch[pi_idx],
                    rs.p_r[pi_idx], rs.p_g[pi_idx], rs.p_b[pi_idx], rs.p_mat[pi_idx],
                )
            end
        end
        pi_idx += Int32(1)
    end

    # 5. First-Person Viewmodel (slot 63) + Swap Dip + Melee Knife Slash + Muzzle Flash Point Light
    rs.vm_draw_weapon = w_id
    hide_for_scope = (w_id == WEAP_SNIPER && ads > 0.82f0)
    vm_visible = ((st.mode == Int32(1) || in_killcam) && st.respawn_timer <= 0.0 && !hide_for_scope)

    reload_frac = (st.reload_timer > 0.0 && st.reload_dur > 0.0 && !in_killcam) ? Float32(1.0 - st.reload_timer / st.reload_dur) : 0.0f0
    rel_sin = reload_frac > 0.0f0 ? sin(reload_frac * 3.1415927f0) : 0.0f0
    recoil_k = in_killcam ? 0.0f0 : Float32(st.recoil_kick)

    # Smooth weapon swap drop/raise dip from st.weap_swap_timer (0.22s -> 0.0s)
    swap_frac = (!in_killcam && st.weap_swap_timer > 0.0f0) ? snap_clamp32(st.weap_swap_timer / 0.22f0, 0.0f0, 1.0f0) : 0.0f0
    swap_dip  = swap_frac * swap_frac

    # Crisp diagonal melee knife slash sweep from st.melee_timer (0.42s -> 0.0s)
    melee_on = (!in_killcam && st.melee_timer > 0.0f0)
    melee_prog = melee_on ? snap_clamp32(1.0f0 - st.melee_timer / 0.42f0, 0.0f0, 1.0f0) : 0.0f0
    melee_tuck = melee_on ? sin(melee_prog * 3.1415927f0) : 0.0f0

    if vm_visible && has_vm_mesh == Int32(1)
        rs.vm_draw_active = Int32(1)
        f_x = dx; f_y = dy; f_z = dz
        r_x = cos(eff_yaw); r_y = 0.0f0; r_z = sin(eff_yaw)
        u_x = r_y * f_z - r_z * f_y
        u_y = r_z * f_x - r_x * f_z
        u_z = r_x * f_y - r_y * f_x
        mat4_from_cam_basis!(ms, _MS_CAM_BASIS, cam_x, cam_y, cam_z, r_x, r_y, r_z, u_x, u_y, u_z, -f_x, -f_y, -f_z)

        sight_y = w_id == WEAP_CARBINE ? 0.086f0 : (w_id == WEAP_SNIPER ? 0.084f0 : (w_id == WEAP_DEAGLE ? 0.070f0 : 0.072f0))
        hip_x = w_id == WEAP_DEAGLE ? 0.132f0 : (w_id == WEAP_SNIPER ? 0.185f0 : (w_id == WEAP_SMG ? 0.160f0 : 0.175f0))
        hip_y = w_id == WEAP_DEAGLE ? -0.078f0 : (w_id == WEAP_SNIPER ? -0.168f0 : (w_id == WEAP_SMG ? -0.142f0 : -0.160f0))
        hip_z = w_id == WEAP_DEAGLE ? 0.395f0 : (w_id == WEAP_SNIPER ? 0.34f0 : 0.33f0)
        ads_z = w_id == WEAP_DEAGLE ? 0.225f0 : (w_id == WEAP_SNIPER ? 0.28f0 : 0.24f0)

        ads_e = ads * ads * (3.0f0 - 2.0f0 * ads)
        bob_amt = 1.0f0 - ads_e * 0.88f0
        bob_x = cos(Float32(st.bob_phase)) * 0.012f0 * bob_amt
        bob_y = snap_abs32(sin(Float32(st.bob_phase))) * (-0.010f0) * bob_amt
        spr_t = (!in_killcam && st.sprinting == Int32(1)) ? (1.0f0 - ads_e) : 0.0f0
        bolt_sin = (w_id == WEAP_SNIPER && rs.sniper_bolt_t > 0.0f0) ? sin(snap_min32(1.0f0, rs.sniper_bolt_t / 0.55f0) * 3.1415927f0) : 0.0f0
        kick_z = recoil_k * (w_id == WEAP_DEAGLE ? 0.058f0 : 0.048f0)
        kick_pitch = recoil_k * (w_id == WEAP_DEAGLE ? 0.19f0 : 0.075f0)

        lx = hip_x * (1.0f0 - ads_e) + bob_x + rs.vm_sway_x * (1.0f0 - ads_e * 0.75f0) - spr_t * 0.095f0
        ly = hip_y * (1.0f0 - ads_e) + (-sight_y) * ads_e + bob_y + rs.vm_sway_y * (1.0f0 - ads_e * 0.75f0) - spr_t * 0.068f0 - rel_sin * 0.13f0 - swap_dip * 0.24f0 - melee_tuck * 0.22f0
        lz = -(hip_z * (1.0f0 - ads_e) + ads_z * ads_e - kick_z)

        rot_x = kick_pitch - spr_t * 0.18f0 - rel_sin * 0.38f0 + bolt_sin * 0.16f0 - swap_dip * 0.65f0 - melee_tuck * 0.45f0
        rot_y = spr_t * 0.48f0 - rs.vm_sway_x * 1.4f0 - rel_sin * 0.22f0
        rot_z = -spr_t * 0.24f0 + rel_sin * 0.42f0 + bolt_sin * 0.34f0 + swap_dip * 0.22f0

        mat4_local_euler!(ms, _MS_LOCAL_M, lx, ly, lz, rot_x, rot_y, rot_z)
        vm_off = SNAP_VM_MESH_SLOT * SNAP_MESH_SLOT_FLOATS + Int32(1)
        mat4_mul!(rs.mesh_uni_buf, vm_off, ms, _MS_CAM_BASIS, ms, _MS_LOCAL_M)
        _write_mesh_slot_tint!(rs, SNAP_VM_MESH_SLOT, 0.0f0)
    else
        rs.vm_draw_active = Int32(0)
        if vm_visible
            bob_x = cos(Float32(st.bob_phase)) * 0.015f0 * (1.0f0 - ads * 0.85f0)
            bob_y = snap_abs32(sin(Float32(st.bob_phase))) * (-0.012f0) * (1.0f0 - ads * 0.85f0)
            spr_drop = (!in_killcam && st.sprinting == Int32(1)) ? -0.075f0 : 0.0f0
            spr_yaw  = (!in_killcam && st.sprinting == Int32(1)) ? 0.08f0 : 0.0f0
            rel_drop = rel_sin * (-0.14f0) - swap_dip * 0.22f0 - melee_tuck * 0.20f0
            hip_fx = w_id == WEAP_DEAGLE ? 0.15f0 : 0.20f0
            hip_fy = w_id == WEAP_DEAGLE ? -0.15f0 : -0.175f0
            hip_fz = w_id == WEAP_DEAGLE ? 0.34f0 : 0.42f0
            ads_fy = w_id == WEAP_DEAGLE ? -0.070f0 : -0.088f0
            ads_fz = w_id == WEAP_DEAGLE ? 0.25f0 : 0.31f0
            ox = (hip_fx * (1.0f0 - ads)) + bob_x - spr_yaw
            oy = (hip_fy * (1.0f0 - ads) + ads_fy * ads) + bob_y + spr_drop + rel_drop
            oz = (hip_fz * (1.0f0 - ads) + ads_fz * ads) - recoil_k * 0.055f0
            add_p = ((!in_killcam && st.sprinting == Int32(1)) ? -0.16f0 : 0.0f0) - 0.25f0 * rel_sin - swap_dip * 0.55f0 + (w_id == WEAP_DEAGLE ? recoil_k * 0.16f0 : 0.0f0)
            _emit_fallback_viewmodel!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox, oy, oz, w_id, add_p)
        end
    end

    # Diagonal combat knife sweep overlay when melee_timer > 0
    if vm_visible && melee_on
        _emit_melee_knife!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, melee_prog)
    end

    # Compact 3rd-person Mode 1 HDR starburst muzzle flashes for firing remote operators
    rf_i = Int32(1)
    while rf_i <= MAX_REMOTES
        @inbounds begin
            rf_act = st.rem_active[rf_i]
            rf_hp  = st.rem_hp[rf_i]
            rf_flg = st.rem_flags[rf_i]
            rf_ft  = st.rem_fire_t[rf_i]
        end
        if rf_act == Int32(1) && rf_hp > 0.0 && (rf_flg & Int32(16)) == Int32(0) && rf_ft > 0.0 && rs.wisp_count < Int32(62)
            @inbounds begin
                rx_p = Float32(st.rem_x[rf_i]); ry_p = Float32(st.rem_y[rf_i]); rz_p = Float32(st.rem_z[rf_i])
                ryaw = Float32(st.rem_yaw[rf_i])
            end
            r_st = (rf_flg & Int32(8)) != Int32(0) ? Int32(2) : ((rf_flg & Int32(4)) != Int32(0) ? Int32(1) : Int32(0))
            f_x = sin(ryaw); f_z = -cos(ryaw); rt_x = cos(ryaw); rt_z = sin(ryaw)
            mz_y = r_st == Int32(2) ? 0.36f0 : (r_st == Int32(1) ? 0.84f0 : 1.12f0)
            _push_wisp!(rs, rx_p + rt_x * 0.24f0 + f_x * 0.78f0, ry_p + mz_y, rz_p + rt_z * 0.24f0 + f_z * 0.78f0, 0.14f0, 2.85f0, 1.0f0, 0.80f0, 0.34f0)
        end
        rf_i += Int32(1)
    end

    # Volumetric HDR muzzle flash starburst + warm gunsmoke wisps & dynamic world point light
    if vm_visible && st.muzzle_flash > 0.0
        ox_m = (w_id == WEAP_DEAGLE ? 0.145f0 : 0.175f0) * (1.0f0 - ads)
        oy_m = (w_id == WEAP_DEAGLE ? -0.115f0 : -0.155f0) * (1.0f0 - ads) - (w_id == WEAP_DEAGLE ? 0.068f0 : 0.080f0) * ads
        oz_m = (w_id == WEAP_DEAGLE ? 0.28f0 : 0.34f0) * (1.0f0 - ads) + (w_id == WEAP_DEAGLE ? 0.21f0 : 0.25f0) * ads
        mz = w_id == WEAP_SNIPER ? 0.74f0 : (w_id == WEAP_DEAGLE ? 0.24f0 : (w_id == WEAP_SMG ? 0.27f0 : 0.58f0))
        cy = cos(eff_yaw); syw = sin(eff_yaw)
        cf_x = syw * cp
        cf_y = sp
        cf_z = -cy * cp
        ml_x = cam_x + cf_x * (oz_m + mz) + cy * ox_m
        ml_y = cam_y + cf_y * (oz_m + mz) + oy_m
        ml_z = cam_z + cf_z * (oz_m + mz) + syw * ox_m
        mf_x = ml_x + cf_x * 0.07f0
        mf_y = ml_y + cf_y * 0.07f0 + 0.012f0
        mf_z = ml_z + cf_z * 0.07f0
        mf_base = w_id == WEAP_SNIPER ? 0.22f0 : (w_id == WEAP_DEAGLE ? 0.18f0 : 0.15f0)
        mf_sc   = mf_base * (0.86f0 + 0.26f0 * _rs_rand01!(rs))
        mf_int  = snap_clamp32(Float32(st.muzzle_flash) * 18.0f0, 0.35f0, 1.0f0)
        # Mode 1 (alpha = 2.0 + intensity): 6-prong HDR starburst muzzle flash
        _push_wisp!(rs, mf_x, mf_y, mf_z, mf_sc, 2.0f0 + mf_int, 1.0f0, 0.78f0, 0.32f0)
        # Mode 2 (alpha < 0.0): faint warm gunsmoke puff just behind/above flash hider
        _push_wisp!(rs, mf_x - cf_x * 0.05f0, mf_y + 0.03f0, mf_z - cf_z * 0.05f0, 0.16f0, -0.18f0, 0.62f0, 0.58f0, 0.52f0)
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

# Zero-cost alias matching Round 2 naming convention
@inline function snap_scene_update!(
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
    return snap_build_render_frame!(
        rs, st, dt, time_sec, aspect, look_dyaw, look_dpitch, strafe_in,
        has_oilyard, has_exterior, has_op, has_vm_mesh,
    )
end

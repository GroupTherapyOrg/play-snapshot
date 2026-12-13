# SnapScene.jl (SnapEngine) - Pure-Julia 3D Scene, Camera Dynamics, Particles,
# Killstreaks, Domination Flags, Remote Players, Final Killcam, Bot/Viewmodel Animation,
# and WebGPU Flat Buffer Packing.
# Zero per-frame allocations, statically typed, WasmTarget-safe.

const SNAP_MAX_PARTICLES     = Int32(96)
const SNAP_MAX_DECALS        = Int32(64)
const SNAP_MAX_WISPS         = Int32(28)
const SNAP_WISP_CAP          = Int32(64)
const SNAP_MAX_MESH_SLOTS    = Int32(256)
const SNAP_MESH_SLOT_FLOATS  = Int32(64)   # 256 bytes = WebGPU minUniformBufferOffsetAlignment
const SNAP_VM_SLOT_START     = Int32(250)  # Reserved VM slots: 250=prop, 251=lhand, 252=rhand, 253=bolt, 254=mag, 255=body
const SNAP_VM_MESH_SLOT      = Int32(255)
const SNAP_MAX_INSTANCES     = Int32(1536)
const SNAP_MAX_VM_INSTANCES  = Int32(160)
const SNAP_MAX_RADAR_BLIPS   = Int32(32)

const SNAP_CUBE_VERT_COUNT     = Int32(36)
const SNAP_CUBE_VERT_FLOATS    = Int32(360) # 36 verts * 10 floats (pos3, norm3, col3, matId1)
const SNAP_CUBE_VERT_PN_FLOATS = Int32(216) # 36 verts * 6 floats (pos3, norm3)

const MESH_KIND_OILYARD      = Int32(0)
const MESH_KIND_EXTERIOR     = Int32(1)
const MESH_KIND_OP_TORSO     = Int32(2)
const MESH_KIND_OP_LEG       = Int32(3)
const MESH_KIND_OP_PELVIS      = Int32(8)
const MESH_KIND_OP_CHEST       = Int32(9)
const MESH_KIND_OP_HEAD        = Int32(10)
const MESH_KIND_OP_UARM_L      = Int32(11)
const MESH_KIND_OP_UARM_R      = Int32(12)
const MESH_KIND_OP_FARM_L      = Int32(13)
const MESH_KIND_OP_FARM_R      = Int32(14)
const MESH_KIND_OP_THIGH       = Int32(15)
const MESH_KIND_OP_SHIN        = Int32(16)
const MESH_KIND_OP_BOOT        = Int32(17)
const MESH_KIND_OP_WEAP_M4     = Int32(18)
const MESH_KIND_OP_WEAP_UMP45  = Int32(19)
const MESH_KIND_OP_WEAP_SNIPER = Int32(20)
const MESH_KIND_OP_WEAP_DEAGLE = Int32(21)

const PARTICLE_CASING        = Int32(1)
const PARTICLE_DUST          = Int32(2)
const PARTICLE_SPARK         = Int32(3)

# Exact IW4 cg_fov = 65 (4:3 Hor+ -> 50.534 deg vertical FOV)
const IW4_VFOV_DEFAULT_F32    = Float32(2.0 * atan(tan(65.0 * pi / 360.0) * 0.75) * 180.0 / pi)
const IW4_VFOV_ADS_AR_F32     = Float32(2.0 * atan(tan(50.0 * pi / 360.0) * 0.75) * 180.0 / pi)
const IW4_VFOV_ADS_SMG_F32    = Float32(2.0 * atan(tan(55.0 * pi / 360.0) * 0.75) * 180.0 / pi)
const IW4_VFOV_ADS_PISTOL_F32 = Float32(2.0 * atan(tan(55.0 * pi / 360.0) * 0.75) * 180.0 / pi)
const IW4_VFOV_SCOPE_F32      = Float32(2.0 * atan(tan(15.0 * pi / 360.0) * 0.75) * 180.0 / pi)

# Scratch matrix offsets inside SnapRenderState.mat_scratch (1-based)
const _MS_VIEW       = Int32(1)
const _MS_PROJ       = Int32(17)
const _MS_LIGHT_VIEW = Int32(33)
const _MS_LIGHT_PROJ = Int32(49)
const _MS_CAM_BASIS  = Int32(65)
const _MS_LOCAL_M    = Int32(81)
const _MS_TMP        = Int32(97)
const _MS_SK0        = Int32(113)
const _MS_SK1        = Int32(129)
const _MS_SK2        = Int32(145)
const _MS_SK3        = Int32(161)
const _MS_SK4        = Int32(177)

# Wave 12: 21-Bone GPU Linear Blend Skinning Constants (exact match to build_operator_skinned.py)
const SNAP_MAX_SKIN_OPS      = Int32(16)
const SNAP_SKIN_BONES_STRIDE = Int32(24) # 24 mat4x4 per operator in storage buffer (21 active + 3 pad)
const SNAP_SKIN_BONE_COUNT   = Int32(21)

const B21_PELVIS  = Int32(0)
const B21_LUMBAR  = Int32(1)
const B21_CHEST   = Int32(2)
const B21_NECK    = Int32(3)
const B21_HEAD    = Int32(4)
const B21_CLAV_L  = Int32(5)
const B21_UARM_L  = Int32(6)
const B21_FARM_L  = Int32(7)
const B21_HAND_L  = Int32(8)
const B21_CLAV_R  = Int32(9)
const B21_UARM_R  = Int32(10)
const B21_FARM_R  = Int32(11)
const B21_HAND_R  = Int32(12)
const B21_THIGH_L = Int32(13)
const B21_SHIN_L  = Int32(14)
const B21_FOOT_L  = Int32(15)
const B21_TOE_L   = Int32(16)
const B21_THIGH_R = Int32(17)
const B21_SHIN_R  = Int32(18)
const B21_FOOT_R  = Int32(19)
const B21_TOE_R   = Int32(20)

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
    post_uni_buf::Vector{Float32}   # 8 floats: [stunFlash, damage, mapTheme, bloomAmt, sunU, sunV, sunVis, timeSec]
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
    arena_hx::Float32
    arena_hz::Float32
    uav_sonar_r::Float32

    # Remote player velocity-driven leg animation phase (capacity MAX_REMOTES = 8)
    rem_prev_x::Vector{Float32}
    rem_prev_z::Vector{Float32}
    rem_anim_phase::Vector{Float32}
    rem_prev_init::Vector{Int32}

    # Wave 2B: Smooth inertia, stride envelope, stair smoothing, 2nd-order springs & articulated parts
    sprint_blend::Float32
    bob_amp::Float32
    step_offset::Float32
    vm_sway_vx::Float32
    vm_sway_vy::Float32
    vm_strafe_bank::Float32
    vm_air_y::Float32
    vm_stance_cant::Float32
    gk_z::Float32
    gk_vz::Float32
    gk_p::Float32
    gk_vp::Float32
    gk_r::Float32
    gk_vr::Float32
    bolt_slide::Float32
    prev_weapon::Int32
    muzzle_wx::Float32
    muzzle_wy::Float32
    muzzle_wz::Float32
    # Wave 4: Ladder weapon tuck + 64-slot surface-aligned bullet-hole & scorch decal ring
    ladder_blend::Float32
    d_active::Vector{Int32}
    d_x::Vector{Float32}
    d_y::Vector{Float32}
    d_z::Vector{Float32}
    d_sx::Vector{Float32}
    d_sy::Vector{Float32}
    d_sz::Vector{Float32}
    d_r::Vector{Float32}
    d_g::Vector{Float32}
    d_b::Vector{Float32}
    d_ttl::Vector{Float32}
    d_cursor::Int32
    # Wave 8: 6-part viewmodel action prop/mask + 2nd-order delayed weapon landing/takeoff spring
    vm_prop_kind::Int32
    vm_part_mask::Int32
    vm_land_y::Float32
    vm_land_vy::Float32
    vm_air_pitch::Float32
    # Wave 12: 21-Bone GPU Skinning Staging Buffers & Per-Operator Continuous Biomechanics Bank (16 slots)
    skin_op_count::Int32
    skin_uni_buf::Vector{Float32}     # 16 * 64 f32 (256 B dynamic uniform slot per operator)
    skin_bone_buf::Vector{Float32}    # 16 * 24 * 16 f32 (skinMat = worldMat * invBind)
    skin_world_buf::Vector{Float32}   # 24 * 16 f32 scratch for current operator's world bone matrices
    op_init::Vector{Int32}
    op_prev_x::Vector{Float32}
    op_prev_y::Vector{Float32}
    op_prev_z::Vector{Float32}
    op_prev_yaw::Vector{Float32}
    op_vx::Vector{Float32}
    op_vz::Vector{Float32}
    op_gait_u::Vector{Float32}        # normalized continuous gait cycle [0, 1)
    op_move_b::Vector{Float32}        # smooth locomotion envelope [0, 1]
    op_sprint_b::Vector{Float32}      # smooth sprint blend [0, 1]
    op_crouch_b::Vector{Float32}      # smooth crouch blend [0, 1]
    op_prone_b::Vector{Float32}       # smooth prone blend [0, 1]
    op_ads_b::Vector{Float32}         # smooth ADS cheek-weld blend [0, 1]
    op_air_b::Vector{Float32}         # smooth airborne blend [0, 1]
    op_was_air::Vector{Int32}
    op_land_dip::Vector{Float32}
    op_land_vel::Vector{Float32}
    op_yaw_vel::Vector{Float32}       # angular yaw velocity for turn-in-place step & shoulder lead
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

    post_u = Float32[0.0f0, 0.0f0, 0.0f0, 0.22f0, 0.58f0, 0.22f0, 0.0f0, 0.0f0]
    nd = Int(SNAP_MAX_DECALS)
    c_verts = zeros(Float32, Int(SNAP_CUBE_VERT_FLOATS))
    c_verts_pn = zeros(Float32, Int(SNAP_CUBE_VERT_PN_FLOATS))
    _init_unit_cube_verts!(c_verts, c_verts_pn)

    return SnapRenderState(
        Int32(417931),
        1.524f0, Int32(0), Int32(-1), 0.0f0, 0.0f0, Int32(0),
        0.0f0, 0.0f0, 0.0f0, 0.0f0,
        0.0f0, 0.0f0, 0.0f0, Int32(0), 0.0f0, Int32(0),
        zeros(Float32, 4),
        zeros(Float32, 192),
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
        20.2f0,
        20.2f0,
        0.0f0,
        zeros(Float32, Int(MAX_REMOTES)),
        zeros(Float32, Int(MAX_REMOTES)),
        zeros(Float32, Int(MAX_REMOTES)),
        zeros(Int32, Int(MAX_REMOTES)),
        # Wave 2B initializers
        0.0f0, 0.0f0, 0.0f0,
        0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0,
        0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 0.0f0,
        0.0f0, Int32(-1),
        0.0f0, 0.0f0, 0.0f0,
        0.0f0,
        zeros(Int32, nd),
        zeros(Float32, nd), zeros(Float32, nd), zeros(Float32, nd),
        zeros(Float32, nd), zeros(Float32, nd), zeros(Float32, nd),
        zeros(Float32, nd), zeros(Float32, nd), zeros(Float32, nd),
        zeros(Float32, nd), Int32(1),
        Int32(0), Int32(62), 0.0f0, 0.0f0, 0.0f0,
        # Wave 12: 21-bone GPU skinning & per-operator biomechanics bank (16 slots)
        Int32(0),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS) * Int(SNAP_MESH_SLOT_FLOATS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS) * Int(SNAP_SKIN_BONES_STRIDE) * 16),
        zeros(Float32, Int(SNAP_SKIN_BONES_STRIDE) * 16),
        zeros(Int32, Int(SNAP_MAX_SKIN_OPS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS)), zeros(Float32, Int(SNAP_MAX_SKIN_OPS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS)), zeros(Float32, Int(SNAP_MAX_SKIN_OPS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS)), zeros(Float32, Int(SNAP_MAX_SKIN_OPS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS)), zeros(Float32, Int(SNAP_MAX_SKIN_OPS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS)), zeros(Float32, Int(SNAP_MAX_SKIN_OPS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS)), zeros(Float32, Int(SNAP_MAX_SKIN_OPS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS)), zeros(Int32, Int(SNAP_MAX_SKIN_OPS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS)), zeros(Float32, Int(SNAP_MAX_SKIN_OPS)),
        zeros(Float32, Int(SNAP_MAX_SKIN_OPS)),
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

    if rs.vm_draw_active == Int32(1)
        vm_off = SNAP_VM_MESH_SLOT * SNAP_MESH_SLOT_FLOATS + Int32(1)
        ej_x = weapon == WEAP_DEAGLE ? 0.022f0 : 0.028f0
        ej_y = weapon == WEAP_DEAGLE ? 0.036f0 : 0.016f0
        ej_z = weapon == WEAP_SNIPER ? 0.055f0 : (weapon == WEAP_DEAGLE ? -0.020f0 : -0.025f0)
        @inbounds begin
            ox = rs.mesh_uni_buf[vm_off] * ej_x + rs.mesh_uni_buf[vm_off + Int32(4)] * ej_y + rs.mesh_uni_buf[vm_off + Int32(8)] * ej_z + rs.mesh_uni_buf[vm_off + Int32(12)]
            oy = rs.mesh_uni_buf[vm_off + Int32(1)] * ej_x + rs.mesh_uni_buf[vm_off + Int32(5)] * ej_y + rs.mesh_uni_buf[vm_off + Int32(9)] * ej_z + rs.mesh_uni_buf[vm_off + Int32(13)]
            oz = rs.mesh_uni_buf[vm_off + Int32(2)] * ej_x + rs.mesh_uni_buf[vm_off + Int32(6)] * ej_y + rs.mesh_uni_buf[vm_off + Int32(10)] * ej_z + rs.mesh_uni_buf[vm_off + Int32(14)]
        end
    else
        ox = px + rx * 0.30f0 + ux * (-0.13f0) + fx * 0.62f0
        oy = py + ry * 0.30f0 + uy * (-0.13f0) + fy * 0.62f0
        oz = pz + rz * 0.30f0 + uz * (-0.13f0) + fz * 0.62f0
    end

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

function snap_spawn_glass_shatter!(
    rs::SnapRenderState,
    gx::Float32, gy::Float32, gz::Float32,
)::Nothing
    k = Int32(0)
    while k < Int32(28)
        ang = _rs_rand01!(rs) * 6.2831855f0
        spd = 1.9f0 + _rs_rand01!(rs) * 4.2f0
        r_vy = _rs_rand01!(rs)
        r_pit = _rs_rand01!(rs)
        r_sz = _rs_rand01!(rs)
        idx = _alloc_particle_slot!(rs)
        @inbounds begin
            rs.p_active[idx]  = Int32(1)
            rs.p_kind[idx]    = PARTICLE_SPARK
            rs.p_x[idx]       = gx + cos(ang) * (0.05f0 + r_sz * 0.32f0)
            rs.p_y[idx]       = gy + (r_vy - 0.5f0) * 0.85f0
            rs.p_z[idx]       = gz + sin(ang) * (0.05f0 + r_sz * 0.32f0)
            rs.p_vx[idx]      = cos(ang) * spd
            rs.p_vy[idx]      = 0.9f0 + r_vy * 3.1f0
            rs.p_vz[idx]      = sin(ang) * spd
            rs.p_yaw[idx]     = ang
            rs.p_pitch[idx]   = r_pit * 3.1415927f0
            rs.p_vyaw[idx]    = (r_sz - 0.5f0) * 18.0f0
            rs.p_vpitch[idx]  = (r_vy - 0.5f0) * 22.0f0
            # Narrow razor-thin sparkling crystalline shards (not blocky square tiles!)
            rs.p_sx[idx]      = 0.006f0 + r_sz * 0.011f0
            rs.p_sy[idx]      = 0.002f0
            rs.p_sz[idx]      = 0.024f0 + r_vy * 0.044f0
            rs.p_r[idx]       = 0.86f0
            rs.p_g[idx]       = 0.94f0
            rs.p_b[idx]       = 0.99f0
            rs.p_mat[idx]     = 12.0f0
            rs.p_ttl[idx]     = 0.48f0 + r_sz * 0.38f0
            rs.p_max_ttl[idx] = 0.86f0
        end
        k += Int32(1)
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

function snap_spawn_decal!(
    rs::SnapRenderState,
    st::SnapSimState,
    ix::Float32, iy::Float32, iz::Float32,
    ox::Float32, oy::Float32, oz::Float32,
    is_scorch::Int32,
)::Nothing
    slot = rs.d_cursor
    rs.d_cursor = slot >= SNAP_MAX_DECALS ? Int32(1) : (slot + Int32(1))
    # Estimate dominant surface normal from nearest world brush face or fallback ray axis
    nx = 0.0f0; ny = 1.0f0; nz = 0.0f0
    if is_scorch == Int32(0)
        best_d = 0.14f0
        bi = Int32(1)
        bcnt = st.brush_count
        while bi <= bcnt
            @inbounds begin
                bm = st.b_mat[bi]
                if bm != Int32(7) && bm != MAT_GLASS && bm != MAT_GLASS_BROKEN
                    cx = Float32(st.b_cx[bi]); cy = Float32(st.b_cy[bi]); cz = Float32(st.b_cz[bi])
                    hx = Float32(st.b_hx[bi]); hy = Float32(st.b_hy[bi]); hz = Float32(st.b_hz[bi])
                    if ix >= cx - hx - 0.12f0 && ix <= cx + hx + 0.12f0 &&
                       iy >= cy - hy - 0.12f0 && iy <= cy + hy + 0.12f0 &&
                       iz >= cz - hz - 0.12f0 && iz <= cz + hz + 0.12f0
                        dx_f = snap_abs32(snap_abs32(ix - cx) - hx)
                        dy_f = snap_abs32(snap_abs32(iy - cy) - hy)
                        dz_f = snap_abs32(snap_abs32(iz - cz) - hz)
                        if dx_f < best_d && dx_f <= dy_f && dx_f <= dz_f
                            best_d = dx_f; nx = ix >= cx ? 1.0f0 : -1.0f0; ny = 0.0f0; nz = 0.0f0
                        elseif dy_f < best_d && dy_f <= dx_f && dy_f <= dz_f
                            best_d = dy_f; nx = 0.0f0; ny = iy >= cy ? 1.0f0 : -1.0f0; nz = 0.0f0
                        elseif dz_f < best_d
                            best_d = dz_f; nx = 0.0f0; ny = 0.0f0; nz = iz >= cz ? 1.0f0 : -1.0f0
                        end
                    end
                end
            end
            bi += Int32(1)
        end
        if best_d >= 0.139f0
            rx = ox - ix; ry = oy - iy; rz = oz - iz
            ax = snap_abs32(rx); ay = snap_abs32(ry); az = snap_abs32(rz)
            if ax >= ay && ax >= az
                nx = rx >= 0.0f0 ? 1.0f0 : -1.0f0; ny = 0.0f0; nz = 0.0f0
            elseif az >= ax && az >= ay
                nx = 0.0f0; ny = 0.0f0; nz = rz >= 0.0f0 ? 1.0f0 : -1.0f0
            else
                nx = 0.0f0; ny = ry >= 0.0f0 ? 1.0f0 : -1.0f0; nz = 0.0f0
            end
        end
    end
    rad = is_scorch == Int32(1) ? 0.68f0 : (0.040f0 + _rs_rand01!(rs) * 0.016f0)
    thk = is_scorch == Int32(1) ? 0.012f0 : 0.008f0
    @inbounds begin
        rs.d_active[slot] = Int32(1)
        rs.d_x[slot] = ix + nx * (thk + 0.005f0)
        rs.d_y[slot] = iy + ny * (thk + 0.005f0)
        rs.d_z[slot] = iz + nz * (thk + 0.005f0)
        rs.d_sx[slot] = snap_abs32(nx) > 0.5f0 ? thk : rad
        rs.d_sy[slot] = snap_abs32(ny) > 0.5f0 ? thk : rad
        rs.d_sz[slot] = snap_abs32(nz) > 0.5f0 ? thk : rad
        rs.d_r[slot]  = is_scorch == Int32(1) ? 0.08f0 : 0.10f0
        rs.d_g[slot]  = is_scorch == Int32(1) ? 0.07f0 : 0.09f0
        rs.d_b[slot]  = is_scorch == Int32(1) ? 0.06f0 : 0.08f0
        rs.d_ttl[slot] = is_scorch == Int32(1) ? 18.0f0 : 12.0f0
    end
    return nothing
end

function _update_particles!(rs::SnapRenderState, st::SnapSimState, fdt::Float32)::Nothing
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
                    fl_y = Float32(_floor_height_under(st, Float64(nx), Float64(ny + 0.15f0), Float64(nz), 0.05, 0.25)) + 0.02f0
                    if ny < fl_y
                        ny = fl_y
                        vy = snap_abs32(vy) * 0.36f0
                        vx *= 0.64f0
                        vz *= 0.64f0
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
    di = Int32(1)
    while di <= SNAP_MAX_DECALS
        @inbounds if rs.d_active[di] == Int32(1)
            nt = rs.d_ttl[di] - fdt
            if nt <= 0.0f0
                rs.d_active[di] = Int32(0)
                rs.d_ttl[di] = 0.0f0
            else
                rs.d_ttl[di] = nt
            end
        end
        di += Int32(1)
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

@inline function _write_pivoted_part!(
    out::Vector{Float32}, out_off::Int32,
    body::Vector{Float32}, body_off::Int32,
    ms::Vector{Float32}, tmp_off::Int32,
    px::Float32, py::Float32, pz::Float32,
    dx::Float32, dy::Float32, dz::Float32,
    rx::Float32, ry::Float32, rz::Float32,
)::Nothing
    mat4_local_euler!(ms, tmp_off, 0.0f0, 0.0f0, 0.0f0, rx, ry, rz)
    @inbounds begin
        rpx = ms[tmp_off] * px + ms[tmp_off + Int32(4)] * py + ms[tmp_off + Int32(8)] * pz
        rpy = ms[tmp_off + Int32(1)] * px + ms[tmp_off + Int32(5)] * py + ms[tmp_off + Int32(9)] * pz
        rpz = ms[tmp_off + Int32(2)] * px + ms[tmp_off + Int32(6)] * py + ms[tmp_off + Int32(10)] * pz
        ms[tmp_off + Int32(12)] = px + dx - rpx
        ms[tmp_off + Int32(13)] = py + dy - rpy
        ms[tmp_off + Int32(14)] = pz + dz - rpz
    end
    mat4_mul!(out, out_off, body, body_off, ms, tmp_off)
    return nothing
end

@inline function _solve_leg_ik(hip_y::Float32, foot_y::Float32, foot_z::Float32)::Tuple{Float32, Float32}
    # Analytical 2-bone human leg IK (thigh L1=0.425m, shin L2=0.390m, ankle height=0.075m).
    # foot_z > 0 = forward (-Z exported). Returns (hip_flex > 0 forward, knee_flex > 0 backward).
    l1 = 0.425f0
    l2 = 0.390f0
    dy = (hip_y - 0.020f0) - (foot_y + 0.075f0)
    d2 = dy * dy + foot_z * foot_z
    d = sqrt(snap_max32(d2, 0.0324f0))
    max_d = l1 + l2 - 0.004f0
    if d > max_d
        d = max_d
    elseif d < 0.18f0
        d = 0.18f0
    end
    cos_k = snap_clamp32((l1 * l1 + l2 * l2 - d * d) / (2.0f0 * l1 * l2), -0.995f0, 0.995f0)
    knee_flex = snap_clamp32(3.1415927f0 - acos(cos_k), 0.06f0, 2.35f0)
    cos_h = snap_clamp32((l1 * l1 + d * d - l2 * l2) / (2.0f0 * l1 * d), -0.995f0, 0.995f0)
    hip_flex = atan(foot_z, dy) + acos(cos_h)
    return (hip_flex, knee_flex)
end

@inline function _emit_sk_bone!(
    rs::SnapRenderState,
    slot::Int32,
    parent_off::Int32,
    tx::Float32, ty::Float32, tz::Float32,
    rx::Float32, ry::Float32, rz::Float32,
    kind::Int32,
    tr::Float32, tg::Float32, tb::Float32, hit_f::Float32,
)::Int32
    ms = rs.mat_scratch
    mat4_local_euler!(ms, _MS_TMP, tx, ty, tz, rx, ry, rz)
    dst_off = slot * SNAP_MESH_SLOT_FLOATS + Int32(1)
    mat4_mul!(rs.mesh_uni_buf, dst_off, rs.mesh_uni_buf, parent_off, ms, _MS_TMP)
    _write_mesh_slot_tint!(rs, slot, tr, tg, tb, hit_f)
    _push_mesh_draw!(rs, slot, kind, Int32(1))
    return dst_off
end

# ---- WAVE 12: 21-BONE GPU SKINNING CLINICAL BIOMECHANICS ENGINE ----

@inline function _b21_bind_xyz(b::Int32)::Tuple{Float32, Float32, Float32}
    # Exact bind-pose joint coordinates in Engine space (+X right, +Y up, -Z forward)
    # Matches build_operator_skinned.py BONE_POS with ex_z = -z
    if b == B21_PELVIS;  return ( 0.000f0, 0.905f0,  0.000f0); end
    if b == B21_LUMBAR;  return ( 0.000f0, 1.015f0,  0.000f0); end
    if b == B21_CHEST;   return ( 0.000f0, 1.175f0,  0.000f0); end
    if b == B21_NECK;    return ( 0.000f0, 1.440f0,  0.000f0); end
    if b == B21_HEAD;    return ( 0.000f0, 1.535f0,  0.000f0); end
    if b == B21_CLAV_L;  return (-0.052f0, 1.385f0,  0.000f0); end
    if b == B21_UARM_L;  return (-0.212f0, 1.375f0,  0.000f0); end
    if b == B21_FARM_L;  return (-0.212f0, 1.080f0,  0.000f0); end
    if b == B21_HAND_L;  return (-0.212f0, 0.815f0,  0.000f0); end
    if b == B21_CLAV_R;  return ( 0.052f0, 1.385f0,  0.000f0); end
    if b == B21_UARM_R;  return ( 0.212f0, 1.375f0,  0.000f0); end
    if b == B21_FARM_R;  return ( 0.212f0, 1.080f0,  0.000f0); end
    if b == B21_HAND_R;  return ( 0.212f0, 0.815f0,  0.000f0); end
    if b == B21_THIGH_L; return (-0.104f0, 0.885f0,  0.000f0); end
    if b == B21_SHIN_L;  return (-0.104f0, 0.460f0,  0.000f0); end
    if b == B21_FOOT_L;  return (-0.104f0, 0.075f0,  0.000f0); end
    if b == B21_TOE_L;   return (-0.104f0, 0.025f0, -0.115f0); end
    if b == B21_THIGH_R; return ( 0.104f0, 0.885f0,  0.000f0); end
    if b == B21_SHIN_R;  return ( 0.104f0, 0.460f0,  0.000f0); end
    if b == B21_FOOT_R;  return ( 0.104f0, 0.075f0,  0.000f0); end
    return ( 0.104f0, 0.025f0, -0.115f0) # B21_TOE_R
end

@inline function _w21_child!(
    rs::SnapRenderState,
    dst_b::Int32, parent_b::Int32,
    tx::Float32, ty::Float32, tz::Float32,
    rx::Float32, ry::Float32, rz::Float32,
)::Nothing
    ms = rs.mat_scratch
    wb = rs.skin_world_buf
    mat4_local_euler!(ms, _MS_TMP, tx, ty, tz, rx, ry, rz)
    mat4_mul!(wb, dst_b * Int32(16) + Int32(1), wb, parent_b * Int32(16) + Int32(1), ms, _MS_TMP)
    return nothing
end

@inline function _w21_xform_pt(wb::Vector{Float32}, off::Int32, lx::Float32, ly::Float32, lz::Float32)::Tuple{Float32, Float32, Float32}
    @inbounds begin
        wx = wb[off] * lx + wb[off + Int32(4)] * ly + wb[off + Int32(8)]  * lz + wb[off + Int32(12)]
        wy = wb[off + Int32(1)] * lx + wb[off + Int32(5)] * ly + wb[off + Int32(9)]  * lz + wb[off + Int32(13)]
        wz = wb[off + Int32(2)] * lx + wb[off + Int32(6)] * ly + wb[off + Int32(10)] * lz + wb[off + Int32(14)]
    end
    return (wx, wy, wz)
end

@inline function _w21_xform_dir(wb::Vector{Float32}, off::Int32, lx::Float32, ly::Float32, lz::Float32)::Tuple{Float32, Float32, Float32}
    @inbounds begin
        wx = wb[off] * lx + wb[off + Int32(4)] * ly + wb[off + Int32(8)]  * lz
        wy = wb[off + Int32(1)] * lx + wb[off + Int32(5)] * ly + wb[off + Int32(9)]  * lz
        wz = wb[off + Int32(2)] * lx + wb[off + Int32(6)] * ly + wb[off + Int32(10)] * lz
    end
    return (wx, wy, wz)
end

@inline function _gait_foot_phase(
    u_raw::Float32,
    stride_f::Float32,
    stride_s::Float32,
    lift_h::Float32,
    stance_frac::Float32,
)::Tuple{Float32, Float32, Float32, Float32, Float32}
    # Asymmetric 60/40 clinical human gait cycle (u in [0, 1)):
    # Returns (fz_fwd, fx_lat, fy_lift, ankle_pitch_add, toe_flex)
    u = u_raw - floor(u_raw)
    pi32 = 3.1415927f0
    if u < stance_frac
        # Stance phase: heel-strike -> loading response -> mid-stance -> terminal push-off!
        st = u / stance_frac
        # Smooth cubic-blended stance sweep from +0.5*stride to -0.5*stride
        prog = 0.5f0 - st
        fz = prog * stride_f
        fx = prog * stride_s
        fy = 0.0f0
        ank_add = 0.0f0
        toe_fl = 0.0f0
        if st < 0.16f0
            # Heel-strike rocker: heel lands first, forefoot lowers smoothly to flat
            hs = 1.0f0 - st / 0.16f0
            ank_add = 0.24f0 * hs * hs
            fy = 0.012f0 * hs * hs
        elseif st > 0.68f0
            # Terminal stance / Pre-swing push-off: heel lifts while metatarsal toe-box stays planted flat!
            po = (st - 0.68f0) / 0.32f0
            po_e = po * po * (3.0f0 - 2.0f0 * po)
            push_ang = 0.52f0 * po_e
            ank_add = -push_ang
            toe_fl  =  push_ang
            fy = 0.048f0 * po_e
        end
        return (fz, fx, fy, ank_add, toe_fl)
    else
        # Swing phase (40% of cycle): rapid smooth forward arc + toe clearance + terminal dorsiflexion
        sw = (u - stance_frac) / (1.0f0 - stance_frac)
        sw_e = sw * sw * (3.0f0 - 2.0f0 * sw)
        prog = -0.5f0 + sw_e
        fz = prog * stride_f
        fx = prog * stride_s
        arc = sin(pi32 * sw)
        fy = lift_h * arc * sqrt(snap_max32(arc, 0.0001f0))
        # Plantarflex trailing toe at toe-off, then dorsiflex crisply before heel-strike
        ank_add = sw < 0.35f0 ? (-0.38f0 * (1.0f0 - sw / 0.35f0)) : (0.24f0 * ((sw - 0.35f0) / 0.65f0))
        toe_fl  = sw < 0.28f0 ? (0.32f0 * (1.0f0 - sw / 0.28f0)) : 0.0f0
        return (fz, fx, fy, ank_add, toe_fl)
    end
end

function _solve_arm_ik_world!(
    rs::SnapRenderState,
    b_uarm::Int32, b_farm::Int32, b_hand::Int32,
    sx::Float32, sy::Float32, sz::Float32,
    tx::Float32, ty::Float32, tz::Float32,
    px::Float32, py::Float32, pz::Float32,
    wrist_roll::Float32,
)::Nothing
    # Exact analytical 3D 2-bone human arm IK (L1=0.295m humerus, L2=0.265m radius/ulna).
    # Zero gimbal lock, exact elbow hinge continuity (u_x == f_x -> zero candy-wrapper twist!).
    l1 = 0.295f0
    l2 = 0.265f0
    vx = tx - sx; vy = ty - sy; vz = tz - sz
    d_raw = sqrt(vx * vx + vy * vy + vz * vz)
    if d_raw < 0.001f0
        vx = 0.0f0; vy = -1.0f0; vz = 0.0f0; d_raw = 1.0f0
    end
    inv_d = 1.0f0 / d_raw
    dx = vx * inv_d; dy = vy * inv_d; dz = vz * inv_d

    d = snap_clamp32(d_raw, 0.14f0, l1 + l2 - 0.004f0)
    a = snap_clamp32((l1 * l1 + d * d - l2 * l2) / (2.0f0 * d), -l1 + 0.002f0, l1 - 0.002f0)
    h = sqrt(snap_max32(0.0f0, l1 * l1 - a * a))

    # Orthogonalize elbow pole hint P against shoulder->wrist axis D
    pdot = px * dx + py * dy + pz * dz
    bx_p = px - dx * pdot; by_p = py - dy * pdot; bz_p = pz - dz * pdot
    bl = sqrt(bx_p * bx_p + by_p * by_p + bz_p * bz_p)
    if bl < 0.001f0
        bx_p = 0.0f0; by_p = -1.0f0; bz_p = 0.0f0; bl = 1.0f0
    end
    inv_b = 1.0f0 / bl
    bx_p *= inv_b; by_p *= inv_b; bz_p *= inv_b

    # Exact world elbow position E
    ex = sx + dx * a + bx_p * h
    ey = sy + dy * a + by_p * h
    ez = sz + dz * a + bz_p * h

    # Upper arm orthonormal basis: +Y = normalize(S - E), +Z = posterior elbow bend, +X = Y x Z
    uyx = sx - ex; uyy = sy - ey; uyz = sz - ez
    uyl = sqrt(uyx * uyx + uyy * uyy + uyz * uyz)
    inv_uy = uyl > 1.0f-5 ? (1.0f0 / uyl) : 1.0f0
    uyx *= inv_uy; uyy *= inv_uy; uyz *= inv_uy

    udot = bx_p * uyx + by_p * uyy + bz_p * uyz
    uzx = bx_p - uyx * udot; uzy = by_p - uyy * udot; uzz = bz_p - uyz * udot
    uzl = sqrt(uzx * uzx + uzy * uzy + uzz * uzz)
    inv_uz = uzl > 1.0f-5 ? (1.0f0 / uzl) : 1.0f0
    uzx *= inv_uz; uzy *= inv_uz; uzz *= inv_uz

    # Right-handed X = Y x Z
    uxx = uyy * uzz - uyz * uzy
    uxy = uyz * uzx - uyx * uzz
    uxz = uyx * uzy - uyy * uzx

    wb = rs.skin_world_buf
    ou = b_uarm * Int32(16) + Int32(1)
    @inbounds begin
        wb[ou]             = uxx; wb[ou + Int32(1)]  = uxy; wb[ou + Int32(2)]  = uxz; wb[ou + Int32(3)]  = 0.0f0
        wb[ou + Int32(4)]  = uyx; wb[ou + Int32(5)]  = uyy; wb[ou + Int32(6)]  = uyz; wb[ou + Int32(7)]  = 0.0f0
        wb[ou + Int32(8)]  = uzx; wb[ou + Int32(9)]  = uzy; wb[ou + Int32(10)] = uzz; wb[ou + Int32(11)] = 0.0f0
        wb[ou + Int32(12)] = sx;  wb[ou + Int32(13)] = sy;  wb[ou + Int32(14)] = sz;  wb[ou + Int32(15)] = 1.0f0
    end

    # Forearm orthonormal basis: +Y = normalize(E - T), +X = u_x (exact elbow hinge axis!), +Z = X x Y
    fyx = ex - tx; fyy = ey - ty; fyz = ez - tz
    fyl = sqrt(fyx * fyx + fyy * fyy + fyz * fyz)
    inv_fy = fyl > 1.0f-5 ? (1.0f0 / fyl) : 1.0f0
    fyx *= inv_fy; fyy *= inv_fy; fyz *= inv_fy

    fxx = uxx; fxy = uxy; fxz = uxz
    fzx = fxy * fyz - fxz * fyy
    fzy = fxz * fyx - fxx * fyz
    fzz = fxx * fyy - fxy * fyx
    fzl = sqrt(fzx * fzx + fzy * fzy + fzz * fzz)
    if fzl > 1.0f-5
        inv_fz = 1.0f0 / fzl
        fzx *= inv_fz; fzy *= inv_fz; fzz *= inv_fz
    end

    of = b_farm * Int32(16) + Int32(1)
    @inbounds begin
        wb[of]             = fxx; wb[of + Int32(1)]  = fxy; wb[of + Int32(2)]  = fxz; wb[of + Int32(3)]  = 0.0f0
        wb[of + Int32(4)]  = fyx; wb[of + Int32(5)]  = fyy; wb[of + Int32(6)]  = fyz; wb[of + Int32(7)]  = 0.0f0
        wb[of + Int32(8)]  = fzx; wb[of + Int32(9)]  = fzy; wb[of + Int32(10)] = fzz; wb[of + Int32(11)] = 0.0f0
        wb[of + Int32(12)] = ex;  wb[of + Int32(13)] = ey;  wb[of + Int32(14)] = ez;  wb[of + Int32(15)] = 1.0f0
    end

    # Wrist/Hand at E - f_y * L2 with anatomical pronation/supination roll around forearm axis f_y
    wx = ex - fyx * l2
    wy = ey - fyy * l2
    wz = ez - fyz * l2
    cr = cos(wrist_roll); sr = sin(wrist_roll)
    hxx = fxx * cr - fzx * sr; hxy = fxy * cr - fzy * sr; hxz = fxz * cr - fzz * sr
    hzx = fxx * sr + fzx * cr; hzy = fxy * sr + fzy * cr; hzz = fxz * sr + fzz * cr

    oh = b_hand * Int32(16) + Int32(1)
    @inbounds begin
        wb[oh]             = hxx; wb[oh + Int32(1)]  = hxy; wb[oh + Int32(2)]  = hxz; wb[oh + Int32(3)]  = 0.0f0
        wb[oh + Int32(4)]  = fyx; wb[oh + Int32(5)]  = fyy; wb[oh + Int32(6)]  = fyz; wb[oh + Int32(7)]  = 0.0f0
        wb[oh + Int32(8)]  = hzx; wb[oh + Int32(9)]  = hzy; wb[oh + Int32(10)] = hzz; wb[oh + Int32(11)] = 0.0f0
        wb[oh + Int32(12)] = wx;  wb[oh + Int32(13)] = wy;  wb[oh + Int32(14)] = wz;  wb[oh + Int32(15)] = 1.0f0
    end
    return nothing
end

function _emit_operator_skinned!(
    rs::SnapRenderState,
    next_slot::Int32,
    op_sid::Int32,
    fdt::Float32,
    bx::Float32, by::Float32, bz::Float32,
    byaw::Float32, anim::Float32, hit_f::Float32,
    team_mode::Int32, is_ally::Int32,
    stance::Int32,
    is_sprinting::Int32,
    bot_ads::Float32,
    is_reloading::Int32,
    aim_pitch::Float32,
    death_t::Float32,
    weap_id::Int32,
    stun_t::Float32,
    on_ladder::Int32,
    is_airborne::Int32,
    is_moving::Int32,
)::Int32
    op_idx = rs.skin_op_count
    if op_idx >= SNAP_MAX_SKIN_OPS
        return next_slot
    end

    # 1. Per-Operator Continuous Biomechanical Kinematics State Update (smooth velocity, gait, springs!)
    sid = (op_sid >= Int32(1) && op_sid <= SNAP_MAX_SKIN_OPS) ? op_sid : (op_idx + Int32(1))
    dt_s = snap_clamp32(fdt, 0.002f0, 0.05f0)
    @inbounds begin
        if rs.op_init[sid] == Int32(0) || snap_abs32(bx - rs.op_prev_x[sid]) > 2.5f0 || snap_abs32(bz - rs.op_prev_z[sid]) > 2.5f0
            rs.op_init[sid]     = Int32(1)
            rs.op_prev_x[sid]   = bx
            rs.op_prev_y[sid]   = by
            rs.op_prev_z[sid]   = bz
            rs.op_prev_yaw[sid] = byaw
            rs.op_vx[sid]       = 0.0f0
            rs.op_vz[sid]       = 0.0f0
            rs.op_gait_u[sid]   = Float32(sid) * 0.17f0
            rs.op_move_b[sid]   = 0.0f0
            rs.op_sprint_b[sid] = is_sprinting == Int32(1) ? 1.0f0 : 0.0f0
            rs.op_crouch_b[sid] = stance == Int32(1) ? 1.0f0 : 0.0f0
            rs.op_prone_b[sid]  = stance == Int32(2) ? 1.0f0 : 0.0f0
            rs.op_ads_b[sid]    = bot_ads
            rs.op_air_b[sid]    = is_airborne == Int32(1) ? 1.0f0 : 0.0f0
            rs.op_was_air[sid]  = is_airborne
            rs.op_land_dip[sid] = 0.0f0
            rs.op_land_vel[sid] = 0.0f0
            rs.op_yaw_vel[sid]  = 0.0f0
        end

        raw_vx = (bx - rs.op_prev_x[sid]) / dt_s
        raw_vz = (bz - rs.op_prev_z[sid]) / dt_s
        dyaw = byaw - rs.op_prev_yaw[sid]
        if dyaw > 3.1415927f0;  dyaw -= 6.2831855f0; end
        if dyaw < -3.1415927f0; dyaw += 6.2831855f0; end
        raw_yv = snap_clamp32(dyaw / dt_s, -9.0f0, 9.0f0)

        v_lerp = 1.0f0 - exp(-14.0f0 * dt_s)
        rs.op_vx[sid]      += (raw_vx - rs.op_vx[sid]) * v_lerp
        rs.op_vz[sid]      += (raw_vz - rs.op_vz[sid]) * v_lerp
        rs.op_yaw_vel[sid] += (raw_yv - rs.op_yaw_vel[sid]) * (1.0f0 - exp(-12.0f0 * dt_s))

        # Detect landing impulse -> 2nd-order damped knee-absorption compression spring!
        if rs.op_was_air[sid] == Int32(1) && is_airborne == Int32(0) && death_t <= 0.001f0
            rs.op_land_vel[sid] -= 1.45f0
        end
        rs.op_was_air[sid] = is_airborne
        ld_d = 1.0f0 + 18.0f0 * dt_s + 160.0f0 * dt_s * dt_s
        rs.op_land_vel[sid] = (rs.op_land_vel[sid] - 160.0f0 * rs.op_land_dip[sid] * dt_s) / ld_d
        rs.op_land_dip[sid] = snap_clamp32(rs.op_land_dip[sid] + rs.op_land_vel[sid] * dt_s, -0.14f0, 0.025f0)

        rs.op_prev_x[sid]   = bx
        rs.op_prev_y[sid]   = by
        rs.op_prev_z[sid]   = bz
        rs.op_prev_yaw[sid] = byaw

        vx = rs.op_vx[sid]
        vz = rs.op_vz[sid]
        yv = rs.op_yaw_vel[sid]
        land_dip = rs.op_land_dip[sid]

        # 8-Directional Velocity Decomposition in Body Frame (forward = (sin yaw, -cos yaw), right = (cos yaw, sin yaw))
        cy = cos(byaw); sy = sin(byaw)
        v_fwd = vx * sy - vz * cy
        v_lat = vx * cy + vz * sy
        h_spd = sqrt(vx * vx + vz * vz)

        # Fallback speed hint for static preview / single-frame killcam ticks
        if h_spd < 0.08f0 && is_moving == Int32(1) && death_t <= 0.001f0
            v_fwd = is_sprinting == Int32(1) ? 5.6f0 : 3.2f0
            h_spd = v_fwd
        end

        # Smooth exponential blends for all stances & movement (ZERO snapping!)
        b_rate = 1.0f0 - exp(-11.5f0 * dt_s)
        tgt_mov = (h_spd > 0.22f0 || snap_abs32(yv) > 0.9f0) ? snap_clamp32(h_spd / 2.2f0, 0.25f0, 1.0f0) : 0.0f0
        tgt_spr = (is_sprinting == Int32(1) && stance == Int32(0) && h_spd > 2.4f0) ? 1.0f0 : 0.0f0
        tgt_cr  = stance == Int32(1) ? 1.0f0 : 0.0f0
        tgt_pr  = stance == Int32(2) ? 1.0f0 : 0.0f0
        tgt_air = is_airborne == Int32(1) ? 1.0f0 : 0.0f0

        rs.op_move_b[sid]   += (tgt_mov - rs.op_move_b[sid]) * b_rate
        rs.op_sprint_b[sid] += (tgt_spr - rs.op_sprint_b[sid]) * b_rate
        rs.op_crouch_b[sid] += (tgt_cr  - rs.op_crouch_b[sid]) * b_rate
        rs.op_prone_b[sid]  += (tgt_pr  - rs.op_prone_b[sid]) * (1.0f0 - exp(-8.5f0 * dt_s))
        rs.op_ads_b[sid]    += (bot_ads - rs.op_ads_b[sid]) * (1.0f0 - exp(-14.0f0 * dt_s))
        rs.op_air_b[sid]    += (tgt_air - rs.op_air_b[sid]) * (1.0f0 - exp(-14.0f0 * dt_s))

        mov_b = rs.op_move_b[sid]
        spr_b = rs.op_sprint_b[sid]
        cr_b  = rs.op_crouch_b[sid]
        pr_b  = rs.op_prone_b[sid]
        ads_b = rs.op_ads_b[sid]
        air_b = rs.op_air_b[sid]

        # Advance continuous gait cycle proportionally to actual ground distance traveled
        stride_len = 1.48f0 + spr_b * 0.68f0 - cr_b * 0.42f0
        eff_spd = snap_max32(h_spd, snap_abs32(yv) * 0.45f0)
        if eff_spd > 0.12f0 && on_ladder == Int32(0) && death_t <= 0.001f0
            rs.op_gait_u[sid] += (eff_spd / stride_len) * dt_s
            rs.op_gait_u[sid] -= floor(rs.op_gait_u[sid])
        end
        gait_u = rs.op_gait_u[sid]
    end

    # Team patch tint (IR Velcro patches on chest & shoulders only!)
    tr = 0.0f0; tg = 0.0f0; tb = 0.0f0
    if team_mode == Int32(1)
        if is_ally == Int32(1)
            tr = 0.26f0; tg = 0.56f0; tb = 0.78f0
        else
            tr = 0.78f0; tg = 0.24f0; tb = 0.20f0
        end
    end

    ap = snap_clamp32(aim_pitch, -0.78f0, 0.78f0)
    pi2 = 6.2831855f0
    g_rad = gait_u * pi2
    # Subtle continuous physiological breathing wave (always alive!)
    breath = sin(anim * 0.75f0 + Float32(sid) * 1.3f0)

    # 2. Compute 21-Bone Anatomical Joint Angles & 6 Determinants of Gait
    # Pelvis root & Multi-Segment Spine (PELVIS -> LUMBAR -> CHEST -> NECK -> HEAD)
    hip_y   = 0.905f0 + land_dip
    pel_lat = 0.0f0
    pel_rx  = 0.0f0; pel_ry = -byaw; pel_rz = 0.0f0
    lum_rx  = -0.04f0 + ap * 0.16f0; lum_ry = -0.15f0; lum_rz = 0.0f0
    ch_rx   = -0.05f0 + ap * 0.28f0 + breath * 0.012f0; ch_ry = -0.21f0; ch_rz = 0.0f0
    nk_rx   =  0.04f0 + ap * 0.24f0; nk_ry =  0.16f0; nk_rz = 0.0f0
    hd_rx   =  0.05f0 + ap * 0.32f0; hd_ry =  0.20f0; hd_rz = 0.0f0

    # Scapulohumeral Clavicles (L/R pitch/yaw/roll for authentic shoulder elevation & protraction!)
    cl_l_rx = 0.06f0; cl_l_ry = -0.10f0; cl_l_rz = -0.04f0
    cl_r_rx = 0.04f0; cl_r_ry =  0.08f0; cl_r_rz =  0.06f0

    # Lower body targets (Left & Right Leg IK + Metatarsal Toe-Box!)
    hl_p = 0.18f0; hl_y = 0.0f0; hl_r = 0.0f0; kl = 0.26f0; al = 0.08f0; tl_b = 0.0f0
    hr_p = -0.14f0; hr_y = 0.0f0; hr_r = 0.0f0; kr = 0.22f0; ar = 0.36f0; tr_b = 0.0f0

    use_arm_ik   = Int32(1)
    weap_on_back = Int32(0)

    if death_t > 0.001f0
        # Multi-Segment 21-Bone Crumpled Ragdoll Collapse
        use_arm_ik = Int32(0)
        dp = snap_clamp32((1.65f0 - death_t) / 0.48f0, 0.0f0, 1.0f0)
        pA = snap_clamp32(dp / 0.42f0, 0.0f0, 1.0f0); pA = pA * pA * (3.0f0 - 2.0f0 * pA)
        pB = snap_clamp32((dp - 0.42f0) / 0.58f0, 0.0f0, 1.0f0); pB = pB * pB * (3.0f0 - 2.0f0 * pB)
        hip_y   = 0.905f0 - 0.42f0 * pA - 0.345f0 * pB
        pel_rx  = -0.26f0 * pA + 1.72f0 * pB
        pel_rz  =  0.38f0 * pB
        lum_rx  = -0.22f0 * pA + 0.30f0 * pB; lum_ry = 0.14f0 * pB; lum_rz = 0.12f0 * pB
        ch_rx   = -0.18f0 * pA + 0.28f0 * pB; ch_ry  = 0.16f0 * pB; ch_rz  = 0.10f0 * pB
        nk_rx   = -0.20f0 * pB; nk_ry = 0.15f0 * pB; nk_rz = 0.22f0 * pB
        hd_rx   = -0.24f0 * pB; hd_ry = 0.18f0 * pB; hd_rz = 0.24f0 * pB
        cl_l_rz = -0.24f0 * pB; cl_r_rz = 0.28f0 * pB
        hl_p = 0.92f0 * pA + 0.22f0 * pB; kl = 2.02f0 * pA; al = 0.32f0 * pB; tl_b = 0.18f0 * pB
        hr_p = 0.28f0 * pB; hr_y = 0.30f0 * pB; kr = 0.76f0 * pB; ar = -0.26f0 * pB; tr_b = 0.10f0 * pB
    elseif on_ladder == Int32(1)
        # Hand-Over-Hand Ladder Climb with rifle slung across back!
        weap_on_back = Int32(1)
        hip_y  = 0.895f0
        lum_rx = -0.08f0; lum_ry = 0.0f0; lum_rz = sin(anim) * 0.05f0
        ch_rx  = -0.10f0; ch_ry  = 0.0f0; ch_rz  = sin(anim) * 0.06f0
        nk_rx  =  0.22f0; nk_ry  = 0.0f0
        hd_rx  =  0.26f0; hd_ry  = 0.0f0
        l_st = 0.5f0 + 0.5f0 * sin(anim)
        r_st = 0.5f0 - 0.5f0 * sin(anim)
        hl_p = 0.24f0 + 0.92f0 * l_st; kl = 0.34f0 + 1.24f0 * l_st; al = -(hl_p - kl); tl_b = 0.16f0 * l_st
        hr_p = 0.24f0 + 0.92f0 * r_st; kr = 0.34f0 + 1.24f0 * r_st; ar = -(hr_p - kr); tr_b = 0.16f0 * r_st
        cl_l_rz =  0.26f0 * r_st; cl_r_rz = -0.26f0 * l_st
    elseif pr_b > 0.5f0
        # Belly-Flat Tactical Prone + Smooth Lizard Crawl (strictly above dirt, elbows propped cleanly!)
        hip_y  = 0.175f0
        pel_rx = -1.42f0
        pel_rz = mov_b * sin(g_rad) * 0.11f0
        lum_rx =  0.24f0 + ap * 0.14f0; lum_ry = -0.14f0
        ch_rx  =  0.26f0 + ap * 0.18f0; ch_ry  = -0.20f0
        nk_rx  =  0.44f0 + ap * 0.20f0; nk_ry  =  0.14f0
        hd_rx  =  0.48f0 + ap * 0.24f0; hd_ry  =  0.20f0
        cl_l_rx = 0.22f0; cl_r_rx = 0.20f0
        cl_l = mov_b * snap_max32(0.0f0,  sin(g_rad))
        cl_r = mov_b * snap_max32(0.0f0, -sin(g_rad))
        hl_p = -0.14f0; hl_y = -0.18f0 - cl_l * 0.40f0; hl_r = -0.12f0 - cl_l * 0.26f0; kl = 0.14f0 + cl_l * 0.82f0; al = -0.34f0; tl_b = 0.28f0
        hr_p = -0.14f0; hr_y =  0.18f0 + cl_r * 0.40f0; hr_r =  0.12f0 + cl_r * 0.26f0; kr = 0.14f0 + cl_r * 0.82f0; ar = -0.34f0; tr_b = 0.28f0
    elseif air_b > 0.5f0
        # Asymmetric Combat Jump Tuck
        hip_y  = 0.855f0
        lum_rx = -0.08f0 + ap * 0.16f0
        ch_rx  = -0.10f0 + ap * 0.28f0
        nk_rx  =  0.08f0 + ap * 0.24f0
        hd_rx  =  0.10f0 + ap * 0.32f0
        hl_p = 0.82f0; kl = 1.34f0; al = -0.34f0; tl_b = 0.15f0
        hr_p = -0.18f0; kr = 0.88f0; ar = -0.40f0; tr_b = 0.12f0
    else
        # Continuous Blended Stand / Crouch / 8-Directional Walk / Full Sprint Biomechanics!
        blade_f = 1.0f0 - spr_b * 0.85f0
        v_norm = h_spd > 0.15f0 ? (1.0f0 / h_spd) : 0.0f0
        dir_f = h_spd > 0.15f0 ? (v_fwd * v_norm) : 1.0f0
        dir_s = h_spd > 0.15f0 ? (v_lat * v_norm) : 0.0f0

        # Base hip height smoothly blends Stand (0.905) <-> Crouch (0.535) <-> Sprint Drop (0.835)
        base_hip_y = 0.905f0 * (1.0f0 - cr_b) + 0.545f0 * cr_b - 0.055f0 * spr_b * (1.0f0 - cr_b) + land_dip
        # 6 Determinants of Gait: double-frequency vertical CoM rise at mid-stance + dip at double-support/loading!
        com_bob = (0.018f0 + 0.026f0 * spr_b) * (1.0f0 - 0.45f0 * cr_b) * (-cos(g_rad * 2.0f0) - 0.25f0 * sin(g_rad * 2.0f0)) * mov_b
        hip_y = base_hip_y + com_bob + breath * 0.004f0 * (1.0f0 - mov_b)

        # Pelvic lateral CoM shift toward stance leg + Trendelenburg obliquity + transverse yaw!
        pel_lat = sin(g_rad) * (0.022f0 + 0.012f0 * spr_b) * mov_b
        pel_rx  = (-0.12f0 * spr_b - 0.05f0 * cr_b) + snap_clamp32(-v_fwd * 0.012f0, -0.06f0, 0.05f0) * mov_b
        pel_tw  = sin(g_rad) * (0.11f0 + 0.09f0 * spr_b) * mov_b * (dir_f >= -0.25f0 ? 1.0f0 : -0.8f0)
        pel_ry  = -byaw + pel_tw - 0.18f0 * cr_b * (1.0f0 - mov_b)
        pel_rz  = (cos(g_rad) * (0.052f0 + 0.028f0 * spr_b) * mov_b) + snap_clamp32(-v_lat * 0.025f0, -0.10f0, 0.10f0)

        # Multi-Segment Spine: Lumbar + Chest counter-rotate against pelvis & lean into sprint/crouch/turn!
        lean_fwd = -0.10f0 * mov_b - 0.22f0 * spr_b - 0.24f0 * cr_b
        lum_rx = lean_fwd * 0.45f0 + ap * 0.16f0
        ch_rx  = lean_fwd * 0.55f0 + ap * 0.28f0 + breath * 0.012f0
        spine_blade = -0.36f0 * blade_f
        lum_ry = spine_blade * 0.40f0 - pel_tw * 0.45f0 + snap_clamp32(yv * 0.035f0, -0.14f0, 0.14f0)
        ch_ry  = spine_blade * 0.60f0 - pel_tw * 0.55f0 + snap_clamp32(yv * 0.055f0, -0.20f0, 0.20f0)
        lum_rz = -pel_rz * 0.45f0
        ch_rz  = -pel_rz * 0.55f0

        # Cervical Neck + Head Vestibular Stabilization: keeps goggles/helmet rock-steady on sightline!
        nk_rx = -(pel_rx + lum_rx + ch_rx) * 0.42f0 + ap * 0.24f0
        hd_rx = -(pel_rx + lum_rx + ch_rx) * 0.58f0 + ap * 0.32f0
        nk_ry = -(pel_tw + lum_ry + ch_ry) * 0.42f0
        hd_ry = -(pel_tw + lum_ry + ch_ry) * 0.58f0
        nk_rz = 0.0f0
        hd_rz = ads_b * 0.12f0 * (1.0f0 - spr_b)

        # Scapulohumeral Clavicles: elevate & protract on ADS, pump rhythmically in sprint!
        sp_pump = sin(g_rad) * 0.14f0 * spr_b
        cl_l_rx = 0.06f0 + 0.08f0 * ads_b - sp_pump
        cl_l_ry = -0.12f0 - 0.08f0 * ads_b
        cl_l_rz = -0.04f0 + 0.08f0 * ads_b + 0.08f0 * spr_b
        cl_r_rx = 0.05f0 + 0.10f0 * ads_b + sp_pump
        cl_r_ry =  0.10f0 + 0.06f0 * ads_b
        cl_r_rz =  0.06f0 - 0.10f0 * ads_b - 0.06f0 * spr_b

        # Asymmetric 60/40 Foot Trajectories + Smooth Idle Athletic Stance + 8-Directional Stride!
        stride_f = (0.64f0 + 0.34f0 * spr_b - 0.24f0 * cr_b) * dir_f
        stride_s = (0.48f0 + 0.12f0 * spr_b - 0.16f0 * cr_b) * dir_s
        lift_h   = 0.115f0 + 0.135f0 * spr_b - 0.035f0 * cr_b
        st_frac  = 0.60f0 - 0.14f0 * spr_b # 60% stance walking -> 46% stance sprinting!

        (gz_l, gx_l, gy_l, gank_l, gtoe_l) = _gait_foot_phase(gait_u,         stride_f, stride_s, lift_h, st_frac)
        (gz_r, gx_r, gy_r, gank_r, gtoe_r) = _gait_foot_phase(gait_u + 0.50f0, stride_f, stride_s, lift_h, st_frac)

        # Idle staggered combat feet (left foot forward +0.16m, right foot planted back -0.14m; deeper in crouch!)
        idle_zl = 0.15f0 * (1.0f0 - cr_b) + 0.32f0 * cr_b
        idle_zr = -0.13f0 * (1.0f0 - cr_b) - 0.18f0 * cr_b
        fz_l = idle_zl * (1.0f0 - mov_b) + gz_l * mov_b
        fz_r = idle_zr * (1.0f0 - mov_b) + gz_r * mov_b
        fx_l = -0.025f0 * (1.0f0 - mov_b) + gx_l * mov_b
        fx_r =  0.035f0 * (1.0f0 - mov_b) + gx_r * mov_b
        fy_l = gy_l * mov_b
        fy_r = gy_r * mov_b

        # Analytical 2-Bone Leg IK (L1=0.425m, L2=0.385m) + Coronal Hip Abduction + Metatarsal Toe-Box!
        (hl_p_w, kl) = _solve_leg_ik(hip_y, fy_l, fz_l)
        (hr_p_w, kr) = _solve_leg_ik(hip_y, fy_r, fz_r)
        hl_p = hl_p_w - pel_rx
        hr_p = hr_p_w - pel_rx
        dy_l = snap_max32(0.25f0, hip_y - 0.095f0 - fy_l)
        dy_r = snap_max32(0.25f0, hip_y - 0.095f0 - fy_r)
        hl_r = snap_clamp32(atan(fx_l, dy_l), -0.38f0, 0.38f0) - pel_rz * 0.5f0
        hr_r = snap_clamp32(atan(fx_r, dy_r), -0.38f0, 0.38f0) - pel_rz * 0.5f0
        hl_y = -0.08f0 * (1.0f0 - mov_b) - pel_tw * 0.4f0
        hr_y =  0.14f0 * (1.0f0 - mov_b) - pel_tw * 0.4f0

        al   = -(pel_rx + hl_p - kl) + gank_l * mov_b
        ar   = -(pel_rx + hr_p - kr) + gank_r * mov_b
        tl_b = gtoe_l * mov_b
        tr_b = gtoe_r * mov_b

        # Stationary tactical crouch: right knee drops low, right boot pushes off toe-box cleanly!
        if cr_b > 0.65f0 && mov_b < 0.18f0
            cr_stat = snap_clamp32((cr_b - 0.65f0) / 0.35f0, 0.0f0, 1.0f0) * (1.0f0 - mov_b / 0.18f0)
            hr_p = snap_lerp32(hr_p, -0.32f0 - pel_rx, cr_stat)
            kr   = snap_lerp32(kr,    1.28f0, cr_stat)
            ar   = snap_lerp32(ar,    1.15f0, cr_stat)
            tr_b = snap_lerp32(tr_b,  0.48f0, cr_stat)
        end
    end

    # Upper-body combat overlays (Stun stagger, Reload lean, Hit flinch!)
    if death_t <= 0.001f0 && on_ladder == Int32(0)
        if is_reloading == Int32(1)
            ch_rz += 0.18f0; ch_rx -= 0.10f0; hd_rx -= 0.16f0
        end
        if stun_t > 0.05f0
            st_f = snap_clamp32(stun_t / 1.5f0, 0.0f0, 1.0f0)
            lum_rx += 0.10f0 * st_f; ch_rx += 0.14f0 * st_f
            ch_rz  += sin(stun_t * 6.5f0) * 0.22f0 * st_f
            hd_ry  += sin(stun_t * 4.2f0) * 0.36f0 * st_f
        end
        if hit_f > 0.01f0
            lum_rx += 0.09f0 * hit_f; ch_rx += 0.16f0 * hit_f
            ch_rz  -= 0.16f0 * hit_f; hd_rx += 0.28f0 * hit_f
            hip_y  -= 0.022f0 * hit_f
        end
    end

    # 3. Forward Kinematics for Trunk (Pelvis -> Lumbar -> Chest -> Neck -> Head), Clavicles, and Legs!
    wb = rs.skin_world_buf
    # Shift pelvis laterally in operator local X (world right = (cos byaw, sin byaw))
    px_w = bx + cos(byaw) * pel_lat
    pz_w = bz + sin(byaw) * pel_lat
    mat4_local_euler!(wb, B21_PELVIS * Int32(16) + Int32(1), px_w, by + hip_y, pz_w, pel_rx, pel_ry, pel_rz)

    _w21_child!(rs, B21_LUMBAR, B21_PELVIS, 0.0f0, 0.110f0, 0.0f0, lum_rx, lum_ry, lum_rz)
    _w21_child!(rs, B21_CHEST,  B21_LUMBAR, 0.0f0, 0.160f0, 0.0f0, ch_rx,  ch_ry,  ch_rz)
    _w21_child!(rs, B21_NECK,   B21_CHEST,  0.0f0, 0.265f0, 0.0f0, nk_rx,  nk_ry,  nk_rz)
    _w21_child!(rs, B21_HEAD,   B21_NECK,   0.0f0, 0.095f0, 0.0f0, hd_rx,  hd_ry,  hd_rz)

    _w21_child!(rs, B21_CLAV_L, B21_CHEST, -0.052f0, 0.210f0, 0.0f0, cl_l_rx, cl_l_ry, cl_l_rz)
    _w21_child!(rs, B21_CLAV_R, B21_CHEST,  0.052f0, 0.210f0, 0.0f0, cl_r_rx, cl_r_ry, cl_r_rz)

    # Legs (Pelvis -> Thigh -> Shin -> Foot -> Hinged Metatarsal Toe-Box!)
    _w21_child!(rs, B21_THIGH_L, B21_PELVIS,  -0.104f0, -0.020f0,  0.000f0, hl_p, hl_y, hl_r)
    _w21_child!(rs, B21_SHIN_L,  B21_THIGH_L,  0.000f0, -0.425f0,  0.000f0, -kl,  0.0f0, 0.0f0)
    _w21_child!(rs, B21_FOOT_L,  B21_SHIN_L,   0.000f0, -0.385f0,  0.000f0,  al,  0.0f0, 0.0f0)
    _w21_child!(rs, B21_TOE_L,   B21_FOOT_L,   0.000f0, -0.050f0, -0.115f0, tl_b, 0.0f0, 0.0f0)

    _w21_child!(rs, B21_THIGH_R, B21_PELVIS,   0.104f0, -0.020f0,  0.000f0, hr_p, hr_y, hr_r)
    _w21_child!(rs, B21_SHIN_R,  B21_THIGH_R,  0.000f0, -0.425f0,  0.000f0, -kr,  0.0f0, 0.0f0)
    _w21_child!(rs, B21_FOOT_R,  B21_SHIN_R,   0.000f0, -0.385f0,  0.000f0,  ar,  0.0f0, 0.0f0)
    _w21_child!(rs, B21_TOE_R,   B21_FOOT_R,   0.000f0, -0.050f0, -0.115f0, tr_b, 0.0f0, 0.0f0)

    # 4. Exact Weapon Placement + Dual-Arm Analytical 3D 2-Bone IK (both gloved palms welded to weapon/rungs!)
    weap_kind = weap_id == WEAP_SNIPER ? MESH_KIND_OP_WEAP_SNIPER : (weap_id == WEAP_SMG ? MESH_KIND_OP_WEAP_UMP45 : (weap_id == WEAP_DEAGLE ? MESH_KIND_OP_WEAP_DEAGLE : MESH_KIND_OP_WEAP_M4))
    ch_off = B21_CHEST * Int32(16) + Int32(1)
    cl_l_off = B21_CLAV_L * Int32(16) + Int32(1)
    cl_r_off = B21_CLAV_R * Int32(16) + Int32(1)
    (sh_lx, sh_ly, sh_lz) = _w21_xform_pt(wb, cl_l_off, -0.160f0, -0.010f0, 0.0f0)
    (sh_rx, sh_ry, sh_rz) = _w21_xform_pt(wb, cl_r_off,  0.160f0, -0.010f0, 0.0f0)

    if use_arm_ik == Int32(1)
        # Compute exact weapon world matrix in _MS_SK0 (slot for 3rd-person weapon mesh)
        ms = rs.mat_scratch
        if weap_on_back == Int32(1)
            # Slung diagonally across rear hydration pack while climbing ladder!
            mat4_local_euler!(ms, _MS_TMP, 0.04f0, 0.06f0, 0.23f0, -0.68f0, 0.0f0, 0.48f0)
            mat4_mul!(ms, _MS_SK0, wb, ch_off, ms, _MS_TMP)
            # Alternating hand targets grabbing overhead steel ladder rungs!
            l_st = 0.5f0 + 0.5f0 * sin(anim)
            r_st = 0.5f0 - 0.5f0 * sin(anim)
            (tlx, tly, tlz) = _w21_xform_pt(wb, ch_off, -0.18f0, 0.14f0 + 0.34f0 * r_st, -0.26f0)
            (trx, try_p, trz) = _w21_xform_pt(wb, ch_off,  0.18f0, 0.14f0 + 0.34f0 * l_st, -0.26f0)
            (plx, ply, plz) = _w21_xform_dir(wb, ch_off, -0.65f0, -0.55f0, 0.52f0)
            (prx, pry, prz) = _w21_xform_dir(wb, ch_off,  0.65f0, -0.55f0, 0.52f0)
            _solve_arm_ik_world!(rs, B21_UARM_L, B21_FARM_L, B21_HAND_L, sh_lx, sh_ly, sh_lz, tlx, tly, tlz, plx, ply, plz,  0.35f0)
            _solve_arm_ik_world!(rs, B21_UARM_R, B21_FARM_R, B21_HAND_R, sh_rx, sh_ry, sh_rz, trx, try_p, trz, prx, pry, prz, -0.35f0)
        else
            # Combat weapon hold in Chest-local space (smoothly blends Hip -> ADS -> Sprint -> Reload -> Stun -> Prone!)
            is_pistol = (weap_id == WEAP_DEAGLE)
            wx_l = (is_pistol ? 0.06f0 : 0.125f0) - 0.032f0 * ads_b * (1.0f0 - spr_b) - 0.045f0 * spr_b
            wy_l = (is_pistol ? 0.15f0 : 0.145f0) + 0.048f0 * ads_b * (1.0f0 - spr_b) - 0.065f0 * spr_b + breath * 0.006f0
            wz_l = (is_pistol ? -0.34f0 : -0.235f0) + 0.032f0 * ads_b * (1.0f0 - spr_b) - 0.025f0 * spr_b
            if pr_b > 0.5f0
                wy_l += 0.04f0; wz_l -= 0.05f0
            end
            # Counter-rotate chest pitch/yaw so barrel aims accurately along soldier sightline
            aim_rx = -(pel_rx + lum_rx + ch_rx) + ap
            aim_ry = -(lum_ry + ch_ry)
            w_rx = snap_lerp32(aim_rx, -0.28f0 + sin(g_rad) * 0.08f0, spr_b)
            w_ry = snap_lerp32(aim_ry,  0.78f0 + sin(g_rad) * 0.12f0, spr_b)
            w_rz = 0.24f0 * spr_b + 0.08f0 * ads_b * (1.0f0 - spr_b)
            if is_reloading == Int32(1)
                w_rx += 0.22f0; w_ry += 0.34f0; w_rz += 0.46f0
            elseif stun_t > 0.05f0
                st_f = snap_clamp32(stun_t / 1.5f0, 0.0f0, 1.0f0)
                w_rx -= 0.45f0 * st_f; wy_l -= 0.10f0 * st_f
            end
            mat4_local_euler!(ms, _MS_TMP, wx_l, wy_l, wz_l, w_rx, w_ry, w_rz)
            mat4_mul!(ms, _MS_SK0, wb, ch_off, ms, _MS_TMP)

            # Right wrist locked directly onto weapon pistol grip!
            (trx, try_p, trz) = _w21_xform_pt(ms, _MS_SK0, 0.014f0, -0.022f0, 0.032f0)
            # Left wrist locked to forend (or chest PMAG pouch during reload, or goggles during flashbang stun!)
            if stun_t > 0.15f0
                (tlx, tly, tlz) = _w21_xform_pt(wb, B21_HEAD * Int32(16) + Int32(1), -0.04f0, 0.06f0, -0.17f0)
            elseif is_reloading == Int32(1)
                rl_c = 0.5f0 + 0.5f0 * sin(anim * 3.8f0)
                (px_m, py_m, pz_m) = _w21_xform_pt(wb, ch_off, -0.02f0, -0.02f0, -0.21f0)
                (wx_m, wy_m, wz_m) = _w21_xform_pt(ms, _MS_SK0, -0.01f0, -0.075f0, -0.145f0)
                tlx = snap_lerp32(px_m, wx_m, rl_c)
                tly = snap_lerp32(py_m, wy_m, rl_c)
                tlz = snap_lerp32(pz_m, wz_m, rl_c)
            else
                fg_z = is_pistol ? 0.010f0 : (weap_id == WEAP_SMG ? -0.215f0 : (weap_id == WEAP_SNIPER ? -0.310f0 : -0.265f0))
                fg_y = is_pistol ? -0.030f0 : 0.008f0
                (tlx, tly, tlz) = _w21_xform_pt(ms, _MS_SK0, -0.018f0, fg_y, fg_z)
            end

            # Natural anatomical elbow pole directions (elbows flare down-outward, never tucked through ribs!)
            (plx, ply, plz) = _w21_xform_dir(wb, ch_off, -0.58f0, -0.78f0, 0.24f0)
            (prx, pry, prz) = _w21_xform_dir(wb, ch_off,  0.70f0, -0.66f0, 0.26f0)
            _solve_arm_ik_world!(rs, B21_UARM_L, B21_FARM_L, B21_HAND_L, sh_lx, sh_ly, sh_lz, tlx, tly, tlz, plx, ply, plz,  0.45f0)
            _solve_arm_ik_world!(rs, B21_UARM_R, B21_FARM_R, B21_HAND_R, sh_rx, sh_ry, sh_rz, trx, try_p, trz, prx, pry, prz, -0.15f0)
        end
    else
        # Ragdoll limp outward arms via FK
        dp = snap_clamp32((1.65f0 - death_t) / 0.48f0, 0.0f0, 1.0f0)
        pB = snap_clamp32((dp - 0.42f0) / 0.58f0, 0.0f0, 1.0f0); pB = pB * pB * (3.0f0 - 2.0f0 * pB)
        _w21_child!(rs, B21_UARM_L, B21_CLAV_L, -0.160f0, -0.010f0, 0.0f0, 0.62f0 * pB, 0.0f0, -1.18f0 * pB)
        _w21_child!(rs, B21_FARM_L, B21_UARM_L,  0.000f0, -0.295f0, 0.0f0, 0.52f0 * pB, 0.0f0,  0.0f0)
        _w21_child!(rs, B21_HAND_L, B21_FARM_L,  0.000f0, -0.265f0, 0.0f0, 0.15f0 * pB, 0.0f0,  0.0f0)
        _w21_child!(rs, B21_UARM_R, B21_CLAV_R,  0.160f0, -0.010f0, 0.0f0, 0.38f0 * pB, 0.0f0,  1.05f0 * pB)
        _w21_child!(rs, B21_FARM_R, B21_UARM_R,  0.000f0, -0.295f0, 0.0f0, 0.60f0 * pB, 0.0f0,  0.0f0)
        _w21_child!(rs, B21_HAND_R, B21_FARM_R,  0.000f0, -0.265f0, 0.0f0, 0.15f0 * pB, 0.0f0,  0.0f0)
    end

    # 5. Compute Skinning Palette: skinMat[b] = worldMat[b] * Translate(-bx, -by, -bz_eng)
    sb = rs.skin_bone_buf
    op_bone_base = op_idx * SNAP_SKIN_BONES_STRIDE * Int32(16)
    bi = Int32(0)
    while bi < SNAP_SKIN_BONE_COUNT
        (jbx, jby, jbz) = _b21_bind_xyz(bi)
        wo = bi * Int32(16) + Int32(1)
        so = op_bone_base + bi * Int32(16) + Int32(1)
        @inbounds begin
            m0 = wb[wo];            m1 = wb[wo + Int32(1)];  m2 = wb[wo + Int32(2)]
            m4 = wb[wo + Int32(4)]; m5 = wb[wo + Int32(5)];  m6 = wb[wo + Int32(6)]
            m8 = wb[wo + Int32(8)]; m9 = wb[wo + Int32(9)]; m10 = wb[wo + Int32(10)]
            sb[so]             = m0;  sb[so + Int32(1)]  = m1;  sb[so + Int32(2)]  = m2;  sb[so + Int32(3)]  = 0.0f0
            sb[so + Int32(4)]  = m4;  sb[so + Int32(5)]  = m5;  sb[so + Int32(6)]  = m6;  sb[so + Int32(7)]  = 0.0f0
            sb[so + Int32(8)]  = m8;  sb[so + Int32(9)]  = m9;  sb[so + Int32(10)] = m10; sb[so + Int32(11)] = 0.0f0
            sb[so + Int32(12)] = wb[wo + Int32(12)] - (m0 * jbx + m4 * jby + m8  * jbz)
            sb[so + Int32(13)] = wb[wo + Int32(13)] - (m1 * jbx + m5 * jby + m9  * jbz)
            sb[so + Int32(14)] = wb[wo + Int32(14)] - (m2 * jbx + m6 * jby + m10 * jbz)
            sb[so + Int32(15)] = 1.0f0
        end
        bi += Int32(1)
    end

    # Pack per-operator skinning uniform slot (modelMat[0].x = boneBase, tintFlash = team patch + hit flash)
    su_off = op_idx * SNAP_MESH_SLOT_FLOATS + Int32(1)
    @inbounds begin
        rs.skin_uni_buf[su_off]             = Float32(op_idx * SNAP_SKIN_BONES_STRIDE)
        rs.skin_uni_buf[su_off + Int32(16)] = tr
        rs.skin_uni_buf[su_off + Int32(17)] = tg
        rs.skin_uni_buf[su_off + Int32(18)] = tb
        rs.skin_uni_buf[su_off + Int32(19)] = hit_f
    end
    rs.skin_op_count = op_idx + Int32(1)

    # 6. Emit 1 rigid draw call for the soldier's 3rd-person weapon (total = 2 draw calls per 35.6k-tri operator!)
    if use_arm_ik == Int32(1) && next_slot < SNAP_VM_SLOT_START
        w_dst = next_slot * SNAP_MESH_SLOT_FLOATS + Int32(1)
        ms = rs.mat_scratch
        k = Int32(0)
        while k < Int32(16)
            @inbounds rs.mesh_uni_buf[w_dst + k] = ms[_MS_SK0 + k]
            k += Int32(1)
        end
        _write_mesh_slot_tint!(rs, next_slot, tr, tg, tb, hit_f)
        _push_mesh_draw!(rs, next_slot, weap_kind, Int32(1))
        next_slot += Int32(1)
    end
    return next_slot
end

function _emit_operator!(
    rs::SnapRenderState,
    next_slot::Int32,
    has_op::Int32,
    bx::Float32, by::Float32, bz::Float32,
    byaw::Float32, anim::Float32, hit_f::Float32,
    team_mode::Int32, is_ally::Int32,
    stance::Int32=Int32(0),
    is_sprinting::Int32=Int32(0),
    bot_ads::Float32=0.0f0,
    is_reloading::Int32=Int32(0),
    aim_pitch::Float32=0.0f0,
    death_t::Float32=0.0f0,
    weap_id::Int32=Int32(0),
    stun_t::Float32=0.0f0,
    on_ladder::Int32=Int32(0),
    is_airborne::Int32=Int32(0),
    is_moving::Int32=Int32(0),
    op_sid::Int32=Int32(0),
    fdt::Float32=0.016f0,
)::Int32
    if has_op == Int32(3)
        return _emit_operator_skinned!(
            rs, next_slot, op_sid, fdt,
            bx, by, bz, byaw, anim, hit_f,
            team_mode, is_ally, stance, is_sprinting, bot_ads,
            is_reloading, aim_pitch, death_t, weap_id, stun_t,
            on_ladder, is_airborne, is_moving,
        )
    end
    if has_op == Int32(2) && next_slot + Int32(14) <= SNAP_VM_SLOT_START
        tr = 0.0f0; tg = 0.0f0; tb = 0.0f0
        if team_mode == Int32(1)
            if is_ally == Int32(1)
                tr = 0.26f0; tg = 0.56f0; tb = 0.78f0
            else
                tr = 0.78f0; tg = 0.24f0; tb = 0.20f0
            end
        end

        ap = snap_clamp32(aim_pitch, -0.78f0, 0.78f0)
        mov_f = is_moving == Int32(1) ? 1.0f0 : 0.0f0
        spr_f = (is_sprinting == Int32(1) && stance == Int32(0)) ? 1.0f0 : 0.0f0

        # Joint angles & pelvis root (exported mesh: forward = -Z, right = +X, up = +Y)
        hip_y     = 0.875f0
        pel_rx    = 0.0f0; pel_ry = -byaw; pel_rz = 0.0f0
        ch_rx     = -0.08f0 + ap * 0.45f0
        ch_ry     = -0.38f0 * (1.0f0 - spr_f) # true bladed MW2 combat stance
        ch_rz     = 0.0f0
        hd_rx     =  0.08f0 + ap * 0.55f0
        hd_ry     =  0.38f0 * (1.0f0 - spr_f) # head counter-yaws to face target
        hd_rz     = 0.0f0

        # Leg angles: hip_flex > 0 forward, knee_flex > 0 backward (-knee_flex on shin), ankle keeps boot flat
        hl_p = 0.24f0; hl_y = 0.0f0; hl_r = 0.0f0; kl = 0.34f0; al = 0.10f0
        hr_p = -0.18f0; hr_y = 0.0f0; hr_r = 0.0f0; kr = 0.28f0; ar = 0.46f0

        # Exact FK shoulder-weld rifle grip (left gloved palm locked within 1.3mm of rifle forend!)
        ual_p = 0.95f0; ual_y = -0.10f0; ual_r =  0.24f0; el_p = 0.70f0; el_r = 0.0f0
        uar_p = 0.05f0; uar_y =  0.28f0; uar_r = -0.22f0; er_p = 1.72f0; er_r = 0.0f0
        weap_on_back = Int32(0)

        if death_t > 0.001f0
            # 2-Phase Multi-Joint Crumpled Ragdoll Death Collapse (ZERO stiff cardboard tilt!)
            dp = snap_clamp32((1.65f0 - death_t) / 0.45f0, 0.0f0, 1.0f0)
            pA = snap_clamp32(dp / 0.45f0, 0.0f0, 1.0f0)
            pA = pA * pA * (3.0f0 - 2.0f0 * pA)
            pB = snap_clamp32((dp - 0.45f0) / 0.55f0, 0.0f0, 1.0f0)
            pB = pB * pB * (3.0f0 - 2.0f0 * pB)
            hip_y  = 0.875f0 - 0.40f0 * pA - 0.335f0 * pB
            pel_rx = -0.25f0 * pA + 1.72f0 * pB   # knees buckle first, then slams backward/side onto sand
            pel_rz =  0.38f0 * pB
            ch_rx  = -0.35f0 * pA + 0.55f0 * pB   # spine curls
            ch_ry  =  0.28f0 * pB
            hd_rx  = -0.38f0 * pB
            hd_rz  =  0.42f0 * pB
            # Left knee buckles deeply under, right leg sprawls out naturally!
            hl_p = 0.95f0 * pA + 0.20f0 * pB; kl = 2.05f0 * pA; al = 0.35f0 * pB
            hr_p = 0.30f0 * pB; hr_y = 0.32f0 * pB; kr = 0.72f0 * pB; ar = -0.28f0 * pB
            # Arms fling outward limp onto sand
            ual_p = 0.65f0 * pB; ual_r = -1.25f0 * pB; el_p = 0.55f0 * pB
            uar_p = 0.40f0 * pB; uar_r =  1.10f0 * pB; er_p = 0.65f0 * pB
        elseif on_ladder == Int32(1)
            # Hand-over-hand ladder climb with rifle slung across back!
            weap_on_back = Int32(1)
            hip_y = 0.880f0
            ch_rx = -0.16f0; ch_ry = 0.0f0; ch_rz = sin(anim) * 0.08f0
            hd_rx =  0.46f0; hd_ry = 0.0f0
            # Alternating legs stepping up steel rungs
            l_st = 0.5f0 + 0.5f0 * sin(anim)
            r_st = 0.5f0 - 0.5f0 * sin(anim)
            hl_p = 0.22f0 + 0.95f0 * l_st; kl = 0.32f0 + 1.28f0 * l_st; al = -(hl_p - kl)
            hr_p = 0.22f0 + 0.95f0 * r_st; kr = 0.32f0 + 1.28f0 * r_st; ar = -(hr_p - kr)
            # Alternating arms reaching up overhead grabbing rungs!
            ual_p = 1.90f0 + 0.72f0 * r_st; ual_y = 0.0f0; ual_r =  0.08f0; el_p = 1.25f0 - 0.85f0 * r_st
            uar_p = 1.90f0 + 0.72f0 * l_st; uar_y = 0.0f0; uar_r = -0.08f0; er_p = 1.25f0 - 0.85f0 * l_st
        elseif stance == Int32(2)
            # Belly-Flat Tactical Prone + Lizard Crawl (knees abduct laterally along sand, y >= 0.07m, ZERO underground clip!)
            hip_y  = 0.165f0
            pel_rx = -1.44f0 # belly down facing -Z, legs extend back +Z onto sand!
            pel_rz = mov_f * sin(anim) * 0.12f0
            ch_rx  = 0.48f0 + ap * 0.30f0  # chest arches UP propping on elbows!
            ch_ry  = -0.38f0
            hd_rx  = 0.92f0 + ap * 0.45f0  # head looks forward along sightline!
            hd_ry  = 0.38f0
            # Legs splayed flat on sand; alternating lateral hip-abduction lizard crawl stays strictly above y = 0.07m!
            cl = mov_f * snap_max32(0.0f0,  sin(anim))
            cr = mov_f * snap_max32(0.0f0, -sin(anim))
            hl_p = -0.16f0; hl_y = -0.18f0 - cl * 0.42f0; hl_r = -0.12f0 - cl * 0.28f0; kl = 0.12f0 + cl * 0.85f0; al = -0.35f0
            hr_p = -0.16f0; hr_y =  0.18f0 + cr * 0.42f0; hr_r =  0.12f0 + cr * 0.28f0; kr = 0.12f0 + cr * 0.85f0; ar = -0.35f0
            # Elbows propped cleanly on sand (ell_y=0.226m, elr_y=0.175m) with left palm welded 0.4mm onto rifle forend!
            ual_p = 1.92f0 + cl * 0.14f0; ual_y =  0.00f0; ual_r =  0.40f0; el_p = 0.55f0
            uar_p = 0.94f0 + cr * 0.14f0; uar_y =  0.28f0; uar_r = -0.12f0; er_p = 1.72f0
        elseif is_airborne == Int32(1)
            # Asymmetric Combat Jump Tuck
            hip_y = 0.83f0
            ch_rx = -0.18f0 + ap * 0.45f0
            hd_rx =  0.18f0 + ap * 0.55f0
            hl_p = 0.84f0; kl = 1.36f0; al = -0.35f0
            hr_p = -0.20f0; kr = 0.90f0; ar = -0.42f0
        elseif stance == Int32(1)
            # Authentic MW2 One-Knee-Down Tactical Crouch + Crouch-Walk (ZERO floor clipping!)
            ch_rx = -0.28f0 + ap * 0.45f0
            ch_ry = -0.38f0
            hd_rx =  0.28f0 + ap * 0.55f0
            hd_ry =  0.38f0
            if mov_f > 0.5f0
                # Compressed deep-knee crouch walk via 2-bone IK
                hip_y = 0.555f0 - 0.025f0 * snap_abs32(sin(anim))
                zl =  sin(anim) * 0.24f0; yl = snap_max32(0.0f0,  cos(anim)) * 0.09f0
                zr = -sin(anim) * 0.24f0; yr = snap_max32(0.0f0, -cos(anim)) * 0.09f0
                (hl_p, kl) = _solve_leg_ik(hip_y, yl, zl)
                (hr_p, kr) = _solve_leg_ik(hip_y, yr, zr)
                al = -(hl_p - kl) + (yl > 0.005f0 ? cos(anim) * 0.16f0 : 0.0f0)
                ar = -(hr_p - kr) + (yr > 0.005f0 ? -cos(anim) * 0.16f0 : 0.0f0)
            else
                # Stationary / ADS: Left foot flat forward (+0.34m), Right knee resting on sand (0.084m) & boot planted flat (+0.011m)!
                hip_y = 0.505f0
                (hl_p, kl) = _solve_leg_ik(hip_y, 0.0f0, 0.34f0)
                al = -(hl_p - kl) # 100% flat left boot on ground!
                hr_p = -0.34f0; kr = 1.25f0; ar = 1.56f0 # cumulative pitch -0.03 rad -> toe y=+0.011m, heel y=+0.019m (ZERO underground plunge!)
            end
            # Exact FK bladed shoulder-weld: left palm sits 6.2mm on rifle forend, rifle pitch +0.47 deg!
            ual_p = 1.16f0; ual_y = -0.10f0; ual_r =  0.24f0; el_p = 0.70f0
            uar_p = 0.26f0; uar_y =  0.28f0; uar_r = -0.12f0; er_p = 1.72f0
        elseif spr_f > 0.5f0
            # Aggressive Full Sprint: 2-bone IK high-knee stride + MW2 cross-chest rifle pump!
            hip_y  = 0.815f0 - 0.055f0 * snap_abs32(sin(anim))
            pel_rx = -0.16f0
            pel_ry = -byaw + sin(anim) * 0.22f0
            ch_rx  = -0.34f0
            ch_ry  = -sin(anim) * 0.18f0
            hd_rx  =  0.42f0
            hd_ry  =  sin(anim) * 0.04f0
            zl =  sin(anim) * 0.45f0; yl = snap_max32(0.0f0,  cos(anim)) * 0.24f0
            zr = -sin(anim) * 0.45f0; yr = snap_max32(0.0f0, -cos(anim)) * 0.24f0
            (hl_p, kl) = _solve_leg_ik(hip_y, yl, zl)
            (hr_p, kr) = _solve_leg_ik(hip_y, yr, zr)
            hl_p -= pel_rx
            hr_p -= pel_rx
            al = -(hl_p + pel_rx - kl) + (yl > 0.005f0 ? (cos(anim) * 0.28f0 - 0.04f0) : 0.0f0)
            ar = -(hr_p + pel_rx - kr) + (yr > 0.005f0 ? (-cos(anim) * 0.28f0 - 0.04f0) : 0.0f0)
            # MW2 Cross-Chest Tactical Sprint Rifle Carry Pump
            sp_pump = sin(anim) * 0.16f0
            ual_p = 0.45f0 - sp_pump; ual_y = -0.68f0; ual_r =  0.22f0; el_p = 1.65f0
            uar_p = 0.38f0 + sp_pump; uar_y =  0.48f0; uar_r = -0.24f0; er_p = 1.72f0
        elseif mov_f > 0.5f0
            # Tactical Walk: 2-bone IK stride with swing foot clearance & flat stance boots!
            hip_y  = 0.860f0 - 0.030f0 * snap_abs32(sin(anim))
            pel_ry = -byaw + sin(anim) * 0.11f0
            pel_rz = cos(anim) * 0.055f0
            ch_rx  = -0.14f0 + ap * 0.45f0
            ch_ry  = -0.24f0 - sin(anim) * 0.09f0
            hd_rx  =  0.14f0 + ap * 0.55f0
            hd_ry  =  0.24f0
            zl =  sin(anim) * 0.34f0; yl = snap_max32(0.0f0,  cos(anim)) * 0.11f0
            zr = -sin(anim) * 0.34f0; yr = snap_max32(0.0f0, -cos(anim)) * 0.11f0
            (hl_p, kl) = _solve_leg_ik(hip_y, yl, zl)
            (hr_p, kr) = _solve_leg_ik(hip_y, yr, zr)
            al = -(hl_p - kl) + (yl > 0.005f0 ? (cos(anim) * 0.18f0 - 0.03f0) : 0.0f0)
            ar = -(hr_p - kr) + (yr > 0.005f0 ? (-cos(anim) * 0.18f0 - 0.03f0) : 0.0f0)
        else
            # Athletic Idle Bladed Combat Stance with subtle breathing + flat staggered boots via IK
            hip_y = 0.875f0 + sin(anim * 0.45f0) * 0.005f0
            (hl_p, kl) = _solve_leg_ik(hip_y, 0.0f0,  0.14f0)
            (hr_p, kr) = _solve_leg_ik(hip_y, 0.0f0, -0.12f0)
            al = -(hl_p - kl)
            ar = -(hr_p - kr)
        end

        # Upper-body combat overlays (ADS cheek-weld, Reload reach, Stunned eye-shield, Hit flinch!)
        if death_t <= 0.001f0 && on_ladder == Int32(0)
            if bot_ads > 0.05f0 && spr_f < 0.5f0
                # Tighter ADS shouldered cheek-weld
                ual_p += bot_ads * 0.16f0
                uar_p += bot_ads * 0.18f0
                hd_rx -= bot_ads * 0.08f0
                hd_rz += bot_ads * 0.10f0
            end
            if is_reloading == Int32(1)
                # Left arm cycles down to chest STANAG pouch & up to magwell!
                rl_c = 0.5f0 + 0.5f0 * sin(anim * 3.8f0)
                ch_rz += 0.24f0
                ch_rx -= 0.14f0
                hd_rx -= 0.18f0
                ual_p = 0.24f0 + rl_c * 0.52f0
                ual_y = -0.35f0 - rl_c * 0.25f0
                el_p  = 1.85f0 - rl_c * 0.35f0
            end
            if stun_t > 0.05f0
                # Left arm raises across goggles shielding eyes; torso staggers back!
                st_f = snap_clamp32(stun_t / 1.5f0, 0.0f0, 1.0f0)
                ch_rx += 0.20f0 * st_f
                ch_rz += sin(stun_t * 6.5f0) * 0.24f0 * st_f
                hd_ry += sin(stun_t * 4.2f0) * 0.38f0 * st_f
                ual_p = 1.82f0 * st_f + ual_p * (1.0f0 - st_f)
                ual_y = -0.78f0 * st_f
                el_p  = 2.18f0 * st_f + el_p * (1.0f0 - st_f)
                uar_p -= 0.52f0 * st_f
            end
            if hit_f > 0.01f0
                # Sharp upper-spine hit flinch whip
                ch_rx += 0.22f0 * hit_f
                ch_rz -= 0.18f0 * hit_f
                hd_rx += 0.32f0 * hit_f
                hip_y -= 0.022f0 * hit_f
            end
        end

        # Emit 14-bone hierarchical skeleton (zero allocations, exact joint pivots!)
        s0 = next_slot
        pel_off = s0 * SNAP_MESH_SLOT_FLOATS + Int32(1)
        mat4_local_euler!(rs.mesh_uni_buf, pel_off, bx, by + hip_y, bz, pel_rx, pel_ry, pel_rz)
        _write_mesh_slot_tint!(rs, s0, tr, tg, tb, hit_f)
        _push_mesh_draw!(rs, s0, MESH_KIND_OP_PELVIS, Int32(1))

        # Spine/Chest + Head/Helmet
        chest_off = _emit_sk_bone!(rs, s0 + Int32(1), pel_off, 0.0f0, 0.090f0, 0.0f0, ch_rx, ch_ry, ch_rz, MESH_KIND_OP_CHEST, tr, tg, tb, hit_f)
        _emit_sk_bone!(rs, s0 + Int32(2), chest_off, 0.0f0, 0.495f0, -0.010f0, hd_rx, hd_ry, hd_rz, MESH_KIND_OP_HEAD, tr, tg, tb, hit_f)

        # Left Arm (Shoulder tucked to -0.195m -> Elbow + Sculpted 5-Finger Hand)
        ual_off = _emit_sk_bone!(rs, s0 + Int32(3), chest_off, -0.195f0, 0.415f0, -0.005f0, ual_p, ual_y, ual_r, MESH_KIND_OP_UARM_L, tr, tg, tb, hit_f)
        _emit_sk_bone!(rs, s0 + Int32(4), ual_off, 0.0f0, -0.295f0, 0.0f0, el_p, 0.0f0, el_r, MESH_KIND_OP_FARM_L, tr, tg, tb, hit_f)

        # Right Arm (Shoulder tucked to +0.195m -> Elbow + Sculpted 5-Finger Hand -> Per-Weapon 3rd-Person Rifle)
        uar_off = _emit_sk_bone!(rs, s0 + Int32(5), chest_off,  0.195f0, 0.415f0, -0.005f0, uar_p, uar_y, uar_r, MESH_KIND_OP_UARM_R, tr, tg, tb, hit_f)
        far_off = _emit_sk_bone!(rs, s0 + Int32(6), uar_off, 0.0f0, -0.295f0, 0.0f0, er_p, 0.0f0, er_r, MESH_KIND_OP_FARM_R, tr, tg, tb, hit_f)

        weap_kind = weap_id == WEAP_SNIPER ? MESH_KIND_OP_WEAP_SNIPER : (weap_id == WEAP_SMG ? MESH_KIND_OP_WEAP_UMP45 : (weap_id == WEAP_DEAGLE ? MESH_KIND_OP_WEAP_DEAGLE : MESH_KIND_OP_WEAP_M4))
        if weap_on_back == Int32(1)
            _emit_sk_bone!(rs, s0 + Int32(7), chest_off, 0.04f0, 0.24f0, 0.21f0, -0.68f0, 0.0f0, 0.48f0, weap_kind, tr, tg, tb, hit_f)
        else
            # Counter-rotate FULL parent pitch (pel_rx + ch_rx + uar_p + er_p) so rifle aims dead-level in Stand, Crouch & Prone!
            w_rx = -(pel_rx + ch_rx + uar_p + er_p) + (spr_f > 0.5f0 ? -0.35f0 : (is_reloading == Int32(1) ? 0.25f0 : ap))
            w_ry = spr_f > 0.5f0 ? 0.55f0 : (is_reloading == Int32(1) ? 0.35f0 : -uar_y - ch_ry)
            w_rz = spr_f > 0.5f0 ? 0.25f0 : (is_reloading == Int32(1) ? 0.42f0 : 0.0f0)
            _emit_sk_bone!(rs, s0 + Int32(7), far_off, -0.02f0, -0.320f0, -0.020f0, w_rx, w_ry, w_rz, weap_kind, tr, tg, tb, hit_f)
        end

        # Left Leg (Hip -> Knee -> Ankle Boot)
        thl_off = _emit_sk_bone!(rs, s0 + Int32(8),  pel_off, -0.105f0, -0.020f0, 0.0f0, hl_p, hl_y, hl_r, MESH_KIND_OP_THIGH, tr, tg, tb, hit_f)
        shl_off = _emit_sk_bone!(rs, s0 + Int32(9),  thl_off,  0.0f0,   -0.425f0, 0.0f0, -kl,  0.0f0, 0.0f0, MESH_KIND_OP_SHIN, tr, tg, tb, hit_f)
        _emit_sk_bone!(rs,           s0 + Int32(10), shl_off,  0.0f0,   -0.390f0, 0.0f0,  al,  0.0f0, 0.0f0, MESH_KIND_OP_BOOT, tr, tg, tb, hit_f)

        # Right Leg (Hip -> Knee -> Ankle Boot)
        thr_off = _emit_sk_bone!(rs, s0 + Int32(11), pel_off,  0.105f0, -0.020f0, 0.0f0, hr_p, hr_y, hr_r, MESH_KIND_OP_THIGH, tr, tg, tb, hit_f)
        shr_off = _emit_sk_bone!(rs, s0 + Int32(12), thr_off,  0.0f0,   -0.425f0, 0.0f0, -kr,  0.0f0, 0.0f0, MESH_KIND_OP_SHIN, tr, tg, tb, hit_f)
        _emit_sk_bone!(rs,           s0 + Int32(13), shr_off,  0.0f0,   -0.390f0, 0.0f0,  ar,  0.0f0, 0.0f0, MESH_KIND_OP_BOOT, tr, tg, tb, hit_f)

        return s0 + Int32(14)
    elseif has_op == Int32(1) && next_slot + Int32(3) <= SNAP_VM_SLOT_START
        # Legacy 3-piece streaming fallback during first ~30ms before 14 bone meshes finish downloading
        s_torso = next_slot
        s_leg_l = next_slot + Int32(1)
        s_leg_r = next_slot + Int32(2)
        next_slot += Int32(3)
        leg_ang = sin(anim) * 0.42f0
        hip_y = stance == Int32(2) ? 0.22f0 : (stance == Int32(1) ? 0.54f0 : 0.724f0)
        t_rx = stance == Int32(2) ? -1.42f0 : (stance == Int32(1) ? -0.22f0 : 0.0f0)
        l_base = stance == Int32(2) ? -1.48f0 : (stance == Int32(1) ? -0.35f0 : 0.0f0)
        tr = 0.0f0; tg = 0.0f0; tb = 0.0f0
        if team_mode == Int32(1)
            if is_ally == Int32(1); tr = 0.26f0; tg = 0.56f0; tb = 0.78f0
            else; tr = 0.78f0; tg = 0.24f0; tb = 0.20f0; end
        end
        rx_v = cos(byaw); rz_v = sin(byaw)
        mat4_local_euler!(rs.mesh_uni_buf, s_torso * SNAP_MESH_SLOT_FLOATS + Int32(1), bx, by + hip_y, bz, t_rx, -byaw, 0.0f0)
        _write_mesh_slot_tint!(rs, s_torso, tr, tg, tb, hit_f)
        _push_mesh_draw!(rs, s_torso, MESH_KIND_OP_TORSO, Int32(1))
        mat4_local_euler!(rs.mesh_uni_buf, s_leg_l * SNAP_MESH_SLOT_FLOATS + Int32(1), bx - rx_v * 0.125f0, by + hip_y, bz - rz_v * 0.125f0, l_base + leg_ang, -byaw, 0.0f0)
        _write_mesh_slot_tint!(rs, s_leg_l, tr, tg, tb, hit_f)
        _push_mesh_draw!(rs, s_leg_l, MESH_KIND_OP_LEG, Int32(1))
        mat4_local_euler!(rs.mesh_uni_buf, s_leg_r * SNAP_MESH_SLOT_FLOATS + Int32(1), bx + rx_v * 0.125f0, by + hip_y, bz + rz_v * 0.125f0, l_base - leg_ang, -byaw, 0.0f0)
        _write_mesh_slot_tint!(rs, s_leg_r, tr, tg, tb, hit_f)
        _push_mesh_draw!(rs, s_leg_r, MESH_KIND_OP_LEG, Int32(1))
        return next_slot
    else
        _emit_fallback_bot!(rs, bx, by, bz, byaw, anim, hit_f, team_mode, is_ally)
        return next_slot
    end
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
        elseif map_id != MAP_CONCOURSE && wi >= Int32(13) && wi <= Int32(22)
            # 10 sunlit foreground desert dust motes (Mode 3: alpha in 1.15..1.40 -> circular, no nearFade)
            mf = Float32(wi - Int32(13))
            ang = mf * 0.6283185f0 + t32 * (0.08f0 + mod(mf * 0.023f0, 0.06f0))
            rad = 1.9f0 + mod(mf * 1.87f0, 7.2f0)
            mx = Float32(st.px) + cos(ang) * rad
            my = Float32(st.py) + 0.55f0 + mod(mf * 0.67f0, 2.05f0) + sin(t32 * 0.90f0 + mf * 1.6f0) * 0.24f0
            mz = Float32(st.pz) + sin(ang) * rad
            m_sc = 0.018f0 + mod(mf * 0.007f0, 0.016f0)
            m_al = 1.24f0 + 0.08f0 * (0.5f0 + 0.5f0 * sin(t32 * 1.4f0 + mf * 2.1f0))
            _push_wisp!(rs, mx, my, mz, m_sc, m_al, 1.0f0, 0.91f0, 0.74f0)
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
            @inbounds begin
                y_lerp = st.kc_by[kb0] + (st.kc_by[kb1] - st.kc_by[kb0]) * kc_frac64
                ba0 = length(st.kc_bads) >= kb0 ? st.kc_bads[kb0] : 0.0
                ba1 = length(st.kc_bads) >= kb1 ? st.kc_bads[kb1] : 0.0
                bst0 = length(st.kc_bstance) >= kb0 ? st.kc_bstance[kb0] : Int32(0)
            end
            eye_kc = bst0 == STANCE_PRONE ? PLR_PRONE_EYE : (bst0 == STANCE_CROUCH ? PLR_CROUCH_EYE : PLR_STAND_EYE)
            target_cam_y = Float32(y_lerp + eye_kc)
            ads = Float32(ba0 + (ba1 - ba0) * kc_frac64)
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

    if st.mode != rs.prev_cam_mode
        di_clr = Int32(1)
        while di_clr <= SNAP_MAX_DECALS
            @inbounds rs.d_active[di_clr] = Int32(0)
            di_clr += Int32(1)
        end
    end
    if in_killcam || st.respawn_timer > 0.0 || st.mode != rs.prev_cam_mode || rs.cam_y_snapped == Int32(0) || snap_abs32(target_cam_y - rs.smooth_cam_y) > 2.2f0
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
        rs.sprint_blend    = 0.0f0
        rs.bob_amp         = 0.0f0
        rs.step_offset     = 0.0f0
        rs.vm_sway_x       = 0.0f0
        rs.vm_sway_y       = 0.0f0
        rs.vm_sway_vx      = 0.0f0
        rs.vm_sway_vy      = 0.0f0
        rs.vm_strafe_bank  = 0.0f0
        rs.vm_air_y        = 0.0f0
        rs.vm_stance_cant  = 0.0f0
        rs.gk_z            = 0.0f0
        rs.gk_vz           = 0.0f0
        rs.gk_p            = 0.0f0
        rs.gk_vp           = 0.0f0
        rs.gk_r            = 0.0f0
        rs.gk_vr           = 0.0f0
        rs.bolt_slide      = 0.0f0
        rs.ladder_blend    = 0.0f0
    elseif st.mode == Int32(1)
        # Stair/curb step smoothing gated off on airborne landings & ladders (zero upward landing pop!)
        feet_y = Float32(st.py)
        dy_feet = feet_y - rs.prev_feet_y
        if st.grounded == Int32(1) && rs.was_airborne == Int32(0) && st.ev_land_vy <= 0.0 && st.on_ladder == Int32(0) &&
           snap_abs32(dy_feet) > 0.02f0 && snap_abs32(dy_feet) < 0.62f0 && st.mantle_t <= 0.0
            rs.step_offset = snap_clamp32(rs.step_offset - dy_feet, -0.52f0, 0.52f0)
        end
        rs.prev_feet_y = feet_y
        rs.was_airborne = st.grounded == Int32(0) ? Int32(1) : Int32(0)
        rs.step_offset *= exp(-20.0f0 * fdt)
        rs.smooth_cam_y = target_cam_y + rs.step_offset

        # Authoritative landing impulse + unconditionally stable semi-implicit 2nd-order knee-dip spring
        if st.ev_land_vy > 0.5
            imp_vy = Float32(st.ev_land_vy)
            rs.land_dip_vel -= snap_clamp32((imp_vy - 1.2f0) * 0.28f0, 0.35f0, 1.85f0)
        end
        ld_denom = 1.0f0 + 22.0f0 * fdt + 175.0f0 * fdt * fdt
        rs.land_dip_vel = (rs.land_dip_vel - 175.0f0 * rs.land_dip * fdt) / ld_denom
        rs.land_dip = snap_clamp32(rs.land_dip + rs.land_dip_vel * fdt, -0.16f0, 0.035f0)

        # Stride-locked bob envelope (drops smoothly to 0 when stationary or airborne!)
        h_spd = sqrt(Float32(st.vx * st.vx + st.vz * st.vz))
        lw_bob_s = st.perk2 == Int32(1) ? 0.75f0 : 1.0f0
        tgt_bob = (st.grounded == Int32(1) && st.mantle_t <= 0.0 && st.on_ladder == Int32(0)) ? (snap_clamp32(h_spd / Float32(IW4_G_SPEED), 0.0f0, 1.55f0) * lw_bob_s) : 0.0f0
        rs.bob_amp += (tgt_bob - rs.bob_amp) * (1.0f0 - exp(-11.0f0 * fdt))

        # Smooth sprint blend synced directly to st.sprinting AND st.sprint_out
        so_max = Float32(weap_sprint_out_time(w_id, st.perk2))
        tgt_spr = if st.sprinting == Int32(1) && ads < 0.12f0 && st.reload_timer <= 0.0
            1.0f0
        elseif st.sprint_out > 0.001 && so_max > 0.01f0
            snap_clamp32(Float32(st.sprint_out) / so_max, 0.0f0, 1.0f0)
        else
            0.0f0
        end
        spr_rate = tgt_spr > rs.sprint_blend ? 10.5f0 : 18.0f0
        rs.sprint_blend += (tgt_spr - rs.sprint_blend) * (1.0f0 - exp(-spr_rate * fdt))

        tgt_lad = st.on_ladder == Int32(1) ? 1.0f0 : 0.0f0
        rs.ladder_blend += (tgt_lad - rs.ladder_blend) * (1.0f0 - exp(-14.0f0 * fdt))

        # Velocity-driven lateral strafe roll (zero tilt when pushed into a wall!)
        lat_v = Float32(st.vx) * cos(Float32(st.yaw)) + Float32(st.vz) * sin(Float32(st.yaw))
        lat_frac = snap_clamp32(lat_v / Float32(IW4_G_SPEED), -1.0f0, 1.0f0)
        target_roll = lat_frac * 0.016f0 * (1.0f0 - ads * 0.80f0)
        rs.strafe_roll += (target_roll - rs.strafe_roll) * (1.0f0 - exp(-12.0f0 * fdt))

        # Authentic MW2 +4.8 deg sprint FOV expansion (persists smoothly through sprint-jumps!)
        air_fast = (st.grounded == Int32(0) && h_spd > Float32(IW4_G_SPEED) * 1.12f0 && ads < 0.15f0)
        target_sfov = air_fast ? snap_max32(rs.sprint_blend * 4.8f0, 3.6f0) : (rs.sprint_blend * 4.8f0)
        sfov_rate = air_fast ? 3.5f0 : 10.0f0
        rs.sprint_fov_kick += (target_sfov - rs.sprint_fov_kick) * (1.0f0 - exp(-sfov_rate * fdt))
    else
        rs.smooth_cam_y    = target_cam_y
        rs.land_dip        = 0.0f0
        rs.land_dip_vel    = 0.0f0
        rs.strafe_roll     = 0.0f0
        rs.sprint_fov_kick = 0.0f0
        rs.sprint_blend    = 0.0f0
        rs.bob_amp         = 0.0f0
        rs.step_offset     = 0.0f0
    end

    # Authoritative IW4 camera orientation synced 1:1 with SnapSim raycasts + 2nd-order recoil/flinch/fall_punch
    eff_yaw = 0.0f0
    eff_pitch = 0.0f0
    cam_roll = 0.0f0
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
                bp0 = length(st.kc_bpitch) >= kb0 ? st.kc_bpitch[kb0] : 0.0
                bp1 = length(st.kc_bpitch) >= kb1 ? st.kc_bpitch[kb1] : 0.0
            end
            cam_x     = Float32(bx0 + (bx1 - bx0) * kc_frac64)
            cam_y     = target_cam_y
            cam_z     = Float32(bz0 + (bz1 - bz0) * kc_frac64)
            eff_yaw   = Float32(snap_wrap_angle(yw0 + snap_wrap_angle(yw1 - yw0) * kc_frac64))
            eff_pitch = snap_clamp32(Float32(bp0 + (bp1 - bp0) * kc_frac64), -1.483f0, 1.483f0)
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
        mantle_u = st.mantle_t > 0.0 ? snap_clamp32(Float32(1.0 - st.mantle_t / (st.mantle_dur > 0.01 ? st.mantle_dur : 0.24)), 0.0f0, 1.0f0) : 0.0f0
        # Asymmetric mantle heave-up: pitch dips -0.14 rad looking at ledge (0..0.45), surges +0.06 rad cresting (0.45..0.85)
        mantle_cam_p = st.mantle_t > 0.0 ? (-0.14f0 * sin(snap_clamp32(mantle_u / 0.55f0, 0.0f0, 1.0f0) * 3.1415927f0) + 0.06f0 * sin(snap_clamp32((mantle_u - 0.45f0) / 0.55f0, 0.0f0, 1.0f0) * 3.1415927f0)) : 0.0f0
        mantle_cam_r = st.mantle_t > 0.0 ? (0.075f0 * sin(mantle_u * 3.1415927f0) * (1.0f0 - 1.5f0 * mantle_u)) : 0.0f0
        # Rhythmic ladder climb pull-up camera surge + alternating shoulder roll
        phi_c = Float32(st.bob_phase)
        lad_c = rs.ladder_blend
        climb_cam_y = sin(phi_c * 2.0f0) * 0.022f0 * lad_c
        climb_cam_r = sin(phi_c) * 0.056f0 * lad_c
        climb_cam_p = (0.035f0 + 0.022f0 * snap_abs32(sin(phi_c))) * lad_c
        # Melee diagonal whip camera punch roll
        melee_cam_r = st.melee_timer > 0.0 ? (-0.11f0 * sin(snap_clamp32(Float32(1.0 - st.melee_timer / 0.42), 0.0f0, 1.0f0) * 3.1415927f0)) : 0.0f0
        eff_pitch = snap_clamp32(
            Float32(st.pitch + st.recoil_pitch + st.sway_pitch + st.flinch_pitch - st.fall_punch * 0.45) + mantle_cam_p + climb_cam_p + rs.land_dip * 0.26f0,
            -1.483f0,
            1.483f0,
        )
        ads_e_cam = 1.0f0 - (1.0f0 - ads) * (1.0f0 - ads)
        # Asymmetric heel-strike pelvic figure-8 camera bob + roll
        bob_roll = cos(phi_c) * 0.0105f0 * rs.bob_amp * (1.0f0 - ads_e_cam * 0.85f0) * (1.0f0 - lad_c)
        prone_cam_f = snap_clamp32(rs.bob_amp / 0.15f0, 0.0f0, 1.0f0)
        prone_roll = (st.stance == STANCE_PRONE && prone_cam_f > 0.05f0) ? sin(phi_c) * 0.026f0 * prone_cam_f * (1.0f0 - ads_e_cam * 0.80f0) : 0.0f0
        cam_roll = rs.strafe_roll + Float32(st.recoil_roll + st.flinch_roll) + bob_roll + prone_roll + mantle_cam_r + climb_cam_r + melee_cam_r
        cam_x = Float32(st.px)
        cam_y = if st.mode == Int32(1)
            gait_cam_y = (-0.5f0 * (1.0f0 - cos(phi_c * 2.0f0)) - 0.18f0 * sin(phi_c * 2.0f0)) * 0.024f0 * rs.bob_amp * (1.0f0 - ads_e_cam * 0.85f0) * (1.0f0 - lad_c)
            rs.smooth_cam_y + rs.land_dip + gait_cam_y + climb_cam_y
        else
            target_cam_y
        end
        cam_z = Float32(st.pz)
        # Authentic MW2 death-drop camera: smoothly collapses to ground height (0.34m) with 22 deg roll & killer track
        if st.mode == Int32(1) && st.respawn_timer > 0.0
            du = snap_clamp32(Float32(st.death_elapsed / 0.42), 0.0f0, 1.0f0)
            dease = 1.0f0 - (1.0f0 - du) * (1.0f0 - du) * (1.0f0 - du)
            cam_y = Float32(st.py + st.eye_h) * (1.0f0 - dease) + Float32(st.py + 0.34) * dease
            cam_roll = st.death_roll_sign * 0.38f0 * dease
            if st.last_killer_id > Int32(0)
                kx = st.last_killer_x
                ky = st.last_killer_y
                kz = st.last_killer_z
                if st.last_killer_id <= SNAP_NUM_BOTS
                    @inbounds if st.bot_alive[st.last_killer_id] == Int32(1)
                        kx = st.bot_x[st.last_killer_id]
                        ky = st.bot_y[st.last_killer_id] + 1.4
                        kz = st.bot_z[st.last_killer_id]
                    end
                elseif st.last_killer_id > Int32(100)
                    rk = snap_find_remote_slot(st, st.last_killer_id - Int32(100))
                    if rk > Int32(0)
                        @inbounds if st.rem_active[rk] == Int32(1)
                            kx = st.rem_x[rk]
                            ky = st.rem_y[rk] + 1.4
                            kz = st.rem_z[rk]
                        end
                    end
                end
                ddx = kx - st.px
                ddz = kz - st.pz
                hd = sqrt(ddx * ddx + ddz * ddz)
                if hd > 0.4
                    kyaw = atan(ddx, -ddz)
                    kpitch = snap_clamp(atan(ky - Float64(cam_y), hd), -0.65, 0.75)
                    tu = snap_clamp32(Float32(st.death_elapsed / 0.65), 0.0f0, 1.0f0)
                    tease = tu * tu * (3.0f0 - 2.0f0 * tu)
                    eff_yaw = Float32(snap_wrap_angle(st.yaw + snap_wrap_angle(kyaw - st.yaw) * Float64(tease)))
                    eff_pitch = snap_clamp32(Float32(st.pitch + (kpitch - st.pitch) * Float64(tease)), -1.2f0, 1.2f0)
                end
            end
        end
    end

    # 2. Consume one-shot VFX events + update sway, bolt timer + delayed sniper casing, airstrike jet, explosions, particles
    if st.ev_glass_break > Int32(0)
        snap_spawn_glass_shatter!(rs, Float32(st.ev_glass_x), Float32(st.ev_glass_y), Float32(st.ev_glass_z))
    end
    if !in_killcam && st.ev_shot > Int32(0)
        if st.ev_shot == Int32(2)
            # Sniper brass casing ejects mid bolt-cycle (only when mag still has rounds so 5th shot never drops phantom casing!)
            @inbounds s_mag = length(st.ammo_mag) >= (Int(WEAP_SNIPER) + 1) ? st.ammo_mag[Int(WEAP_SNIPER) + 1] : Int32(1)
            if s_mag > Int32(0)
                rs.sniper_bolt_t = 0.65f0
                rs.sniper_casing_pending = Int32(1)
            else
                rs.sniper_bolt_t = 0.0f0
                rs.sniper_casing_pending = Int32(0)
            end
        else
            snap_spawn_casing!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, st.weapon)
        end
        # Pick newest player tracer slot (maximum tr_ttl) so fast full-auto hits always spawn at latest impact
        best_ti = Int32(0)
        best_ttl = 0.06
        ti = Int32(1)
        while ti <= SNAP_MAX_TRACERS
            @inbounds if (st.tr_kind[ti] == Int32(1) || st.tr_kind[ti] == Int32(4)) && st.tr_ttl[ti] > best_ttl
                best_ttl = st.tr_ttl[ti]
                best_ti = ti
            end
            ti += Int32(1)
        end
        if best_ti > Int32(0)
            @inbounds begin
                ix_t = Float32(st.tr_x1[best_ti]); iy_t = Float32(st.tr_y1[best_ti]); iz_t = Float32(st.tr_z1[best_ti])
                ox_t = Float32(st.tr_x0[best_ti]); oy_t = Float32(st.tr_y0[best_ti]); oz_t = Float32(st.tr_z0[best_ti])
            end
            hit_b = st.ev_hit > Int32(0) ? Int32(1) : Int32(0)
            tlen2 = (ix_t - ox_t) * (ix_t - ox_t) + (iy_t - oy_t) * (iy_t - oy_t) + (iz_t - oz_t) * (iz_t - oz_t)
            if hit_b == Int32(1) || tlen2 < 21025.0f0
                snap_spawn_impact!(rs, ix_t, iy_t, iz_t, hit_b)
                if hit_b == Int32(0)
                    snap_spawn_decal!(rs, st, ix_t, iy_t, iz_t, ox_t, oy_t, oz_t, Int32(0))
                end
            end
        end
    end

    if st.ev_frag_boom > Int32(0)
        fbx = Float32(st.frag_boom_x); fby = Float32(st.frag_boom_y); fbz = Float32(st.frag_boom_z)
        snap_spawn_explosion!(rs, fbx, fby, fbz, Int32(0))
        fl_scorch = Float32(_floor_height_under(st, Float64(fbx), Float64(fby + 0.5f0), Float64(fbz), 0.20, 0.50))
        snap_spawn_decal!(rs, st, fbx, fl_scorch, fbz, fbx, fl_scorch + 1.0f0, fbz, Int32(1))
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

    # Unconditionally stable semi-implicit 2nd-order mouse sway spring (zeroed in Final Killcam!)
    eff_ldy = in_killcam ? 0.0f0 : Float32(look_dyaw)
    eff_ldp = in_killcam ? 0.0f0 : Float32(look_dpitch)
    yaw_vel   = snap_clamp32(eff_ldy / snap_max32(fdt, 0.004f0), -10.0f0, 10.0f0)
    pitch_vel = snap_clamp32(eff_ldp / snap_max32(fdt, 0.004f0), -8.0f0, 8.0f0)
    tgt_sx = snap_clamp32(-yaw_vel * 0.0058f0, -0.036f0, 0.036f0)
    tgt_sy = snap_clamp32(-pitch_vel * 0.0048f0, -0.026f0, 0.026f0)
    sw_denom = 1.0f0 + 22.0f0 * fdt + 196.0f0 * fdt * fdt
    rs.vm_sway_vx = (rs.vm_sway_vx + (tgt_sx - rs.vm_sway_x) * 196.0f0 * fdt) / sw_denom
    rs.vm_sway_vy = (rs.vm_sway_vy + (tgt_sy - rs.vm_sway_y) * 196.0f0 * fdt) / sw_denom
    rs.vm_sway_x = snap_clamp32(rs.vm_sway_x + rs.vm_sway_vx * fdt, -0.042f0, 0.042f0)
    rs.vm_sway_y = snap_clamp32(rs.vm_sway_y + rs.vm_sway_vy * fdt, -0.032f0, 0.032f0)

    # Velocity-driven viewmodel strafe bank (aligned with cam_roll, zero wall-push tilt!)
    lat_v_vm = in_killcam ? 0.0f0 : (Float32(st.vx) * cos(Float32(st.yaw)) + Float32(st.vz) * sin(Float32(st.yaw)))
    tgt_bank = snap_clamp32(-(lat_v_vm / Float32(IW4_G_SPEED)) * 0.055f0, -0.055f0, 0.055f0)
    rs.vm_strafe_bank += (tgt_bank - rs.vm_strafe_bank) * (1.0f0 - exp(-10.0f0 * fdt))
    # Jump takeoff inertia pulse + airborne weightless float + 2nd-order delayed weapon landing squash!
    if !in_killcam && st.ev_land_vy > 0.5
        rs.vm_land_vy -= snap_clamp32((Float32(st.ev_land_vy) - 0.8f0) * 0.36f0, 0.38f0, 2.05f0)
    elseif !in_killcam && st.grounded == Int32(0) && st.vy > 3.2 && rs.vm_air_y > -0.004f0 && rs.vm_land_vy > -0.2f0
        rs.vm_land_vy -= 0.52f0
    end
    vml_d = 1.0f0 + 14.2f0 * fdt + 132.0f0 * fdt * fdt
    rs.vm_land_vy = (rs.vm_land_vy - 132.0f0 * rs.vm_land_y * fdt) / vml_d
    rs.vm_land_y  = snap_clamp32(rs.vm_land_y + rs.vm_land_vy * fdt, -0.068f0, 0.032f0)
    tgt_air = st.grounded == Int32(0) ? snap_clamp32(Float32(-st.vy) * 0.0082f0, -0.044f0, 0.052f0) : 0.0f0
    tgt_air_p = st.grounded == Int32(0) ? snap_clamp32(Float32(-st.vy) * 0.017f0, -0.095f0, 0.115f0) : 0.0f0
    rs.vm_air_y += (tgt_air - rs.vm_air_y) * (1.0f0 - exp(-11.0f0 * fdt))
    rs.vm_air_pitch += (tgt_air_p - rs.vm_air_pitch) * (1.0f0 - exp(-11.0f0 * fdt))
    tgt_cant = st.stance == STANCE_PRONE ? -0.11f0 : (st.stance == STANCE_CROUCH ? -0.055f0 : 0.0f0)
    rs.vm_stance_cant += (tgt_cant - rs.vm_stance_cant) * (1.0f0 - exp(-10.0f0 * fdt))

    # Independent 2nd-order additive gun-kick spring + reciprocating bolt/slide
    if !in_killcam && st.ev_shot > Int32(0)
        if w_id == WEAP_DEAGLE
            rs.gk_vz += 0.92f0; rs.gk_vp += 4.6f0; rs.gk_vr += (_rs_rand01!(rs) - 0.5f0) * 1.4f0
            rs.bolt_slide = 1.0f0
        elseif w_id == WEAP_SNIPER
            rs.gk_vz += 1.10f0; rs.gk_vp += 3.4f0; rs.gk_vr += 0.85f0
        elseif w_id == WEAP_SMG
            rs.gk_vz += 0.54f0; rs.gk_vp += 1.65f0; rs.gk_vr += (_rs_rand01!(rs) - 0.5f0) * 0.72f0
            rs.bolt_slide = 1.0f0
        else
            rs.gk_vz += 0.48f0; rs.gk_vp += 1.25f0; rs.gk_vr += (_rs_rand01!(rs) - 0.5f0) * 0.55f0
            rs.bolt_slide = 1.0f0
        end
    end
    # Unconditionally stable semi-implicit 2nd-order gun-kick springs (zero 20-30 FPS blowup!)
    gkz_d = 1.0f0 + 34.0f0 * fdt + 520.0f0 * fdt * fdt
    rs.gk_vz = (rs.gk_vz - 520.0f0 * rs.gk_z * fdt) / gkz_d
    rs.gk_z  = snap_clamp32(rs.gk_z + rs.gk_vz * fdt, -0.014f0, 0.072f0)
    gkp_d = 1.0f0 + 27.0f0 * fdt + 380.0f0 * fdt * fdt
    rs.gk_vp = (rs.gk_vp - 380.0f0 * rs.gk_p * fdt) / gkp_d
    rs.gk_p  = snap_clamp32(rs.gk_p + rs.gk_vp * fdt, -0.04f0, 0.28f0)
    gkr_d = 1.0f0 + 24.0f0 * fdt + 310.0f0 * fdt * fdt
    rs.gk_vr = (rs.gk_vr - 310.0f0 * rs.gk_r * fdt) / gkr_d
    rs.gk_r  = snap_clamp32(rs.gk_r + rs.gk_vr * fdt, -0.14f0, 0.14f0)
    rs.bolt_slide = snap_max32(0.0f0, rs.bolt_slide - fdt * (w_id == WEAP_DEAGLE ? 11.5f0 : 18.0f0))

    if st.weapon != WEAP_SNIPER || st.respawn_timer > 0.0 || st.reload_timer > 0.0 || st.melee_timer > 0.0f0 || st.on_ladder != Int32(0) || st.mantle_t > 0.0
        rs.sniper_bolt_t = 0.0f0
        rs.sniper_casing_pending = Int32(0)
    elseif rs.sniper_bolt_t > 0.0f0
        rs.sniper_bolt_t = snap_max32(0.0f0, rs.sniper_bolt_t - fdt)
        # Eject .408 brass casing right on bolt pull-back beat (0.34s after shot, synced with audio beat 2!)
        if rs.sniper_casing_pending == Int32(1) && ((st.sniper_bolt_elapsed >= 0.34 && st.sniper_bolt_elapsed < 1.5) || rs.sniper_bolt_t <= 0.31f0)
            snap_spawn_casing!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, WEAP_SNIPER)
            rs.sniper_casing_pending = Int32(0)
        end
    end
    if rs.strike_jet_t > 0.0f0
        rs.strike_jet_t = snap_max32(0.0f0, rs.strike_jet_t - fdt)
    end

    _update_particles!(rs, st, fdt)

    # 3. Build Camera View, Projection, VP, invVP, tight Inner-Arena LightVP, 3-Map Theme & Post Uniforms
    # Front-loaded MW2 cheek-weld ADS curve (snappy pull to eye, crisp settle!)
    inv_ads = snap_clamp32(1.0f0 - ads, 0.0f0, 1.0f0)
    ads_e = 1.0f0 - inv_ads * inv_ads * sqrt(inv_ads)
    # Authentic Intervention quickscope FOV pop (50.53 -> 38.0 during raise, snaps to 11.29 at ads > 0.82!)
    vfov_deg = if w_id == WEAP_SNIPER
        if ads > 0.82f0
            IW4_VFOV_SCOPE_F32
        else
            su = ads / 0.82f0
            su_e = su * su * (3.0f0 - 2.0f0 * su)
            IW4_VFOV_DEFAULT_F32 + (38.0f0 - IW4_VFOV_DEFAULT_F32) * su_e + rs.sprint_fov_kick * (1.0f0 - su_e)
        end
    else
        target_vfov = w_id == WEAP_DEAGLE ? IW4_VFOV_ADS_PISTOL_F32 : (w_id == WEAP_SMG ? IW4_VFOV_ADS_SMG_F32 : IW4_VFOV_ADS_AR_F32)
        IW4_VFOV_DEFAULT_F32 + (target_vfov - IW4_VFOV_DEFAULT_F32) * ads_e + rs.sprint_fov_kick * (1.0f0 - ads_e)
    end
    vfov_rad = vfov_deg * 0.017453292f0

    # True orthonormal rolled camera basis (shared 1:1 by mat4_lookat! and viewmodel -> ZERO basis shearing!)
    cp = cos(eff_pitch); sp = sin(eff_pitch)
    dx = sin(eff_yaw) * cp; dy = sp; dz = -cos(eff_yaw) * cp
    r0x = cos(eff_yaw); r0y = 0.0f0; r0z = sin(eff_yaw)
    u0x = r0y * dz - r0z * dy
    u0y = r0z * dx - r0x * dz
    u0z = r0x * dy - r0y * dx
    sin_r = sin(cam_roll); cos_r = cos(cam_roll)
    cam_rx = r0x * cos_r - u0x * sin_r
    cam_ry = r0y * cos_r - u0y * sin_r
    cam_rz = r0z * cos_r - u0z * sin_r
    up_x   = r0x * sin_r + u0x * cos_r
    up_y   = r0y * sin_r + u0y * cos_r
    up_z   = r0z * sin_r + u0z * cos_r

    ms = rs.mat_scratch
    mat4_lookat!(ms, _MS_VIEW, cam_x, cam_y, cam_z, cam_x + dx, cam_y + dy, cam_z + dz, up_x, up_y, up_z)
    mat4_perspective!(ms, _MS_PROJ, vfov_rad, safe_aspect, 0.035f0, 420.0f0, true)
    mat4_mul!(rs.uni_buf, Int32(1), ms, _MS_PROJ, ms, _MS_VIEW)
    mat4_invert!(rs.uni_buf, Int32(17), rs.uni_buf, Int32(1))

    # 3-Map Theme Sun & Gritty MW2 Atmospheric Fog Palette (sunDir.w = mapTheme matches world_pbr.wgsl!)
    map_id = st.map_id
    map_theme = Float32(map_id)
    sun_x = 0.62f0; sun_y = 0.58f0; sun_z = 0.52f0
    fog_r = 0.68f0; fog_g = 0.59f0; fog_b = 0.45f0
    if map_id == MAP_CONCOURSE
        sun_x = 0.48f0; sun_y = 0.80f0; sun_z = 0.35f0
        fog_r = 0.68f0; fog_g = 0.74f0; fog_b = 0.82f0
    elseif map_id == MAP_BONEYARD
        sun_x = 0.64f0; sun_y = 0.56f0; sun_z = 0.52f0
        fog_r = 0.68f0; fog_g = 0.49f0; fog_b = 0.35f0
    end
    # Player-centered texel-snapped 2048x2048 shadow frustum (zero shimmer, zero cutoff on 84x64m maps!)
    sun_inv = 1.0f0 / sqrt(sun_x * sun_x + sun_y * sun_y + sun_z * sun_z)
    slx = sun_x * sun_inv; sly = sun_y * sun_inv; slz = sun_z * sun_inv
    in_play = (st.mode == Int32(1))
    ah_max = Float32(st.arena_hx > st.arena_hz ? st.arena_hx : st.arena_hz)
    if ah_max < 20.0f0; ah_max = 20.2f0; end
    shadow_half = in_play ? 28.0f0 : (ah_max * 1.15f0)
    sh_dist = 68.0f0
    mat4_lookat!(ms, _MS_LIGHT_VIEW, slx * sh_dist, sly * sh_dist, slz * sh_dist, 0.0f0, 0.0f0, 0.0f0, 0.0f0, 1.0f0, 0.0f0)
    if in_play
        f_len = sqrt(dx * dx + dz * dz)
        fwd_bias = (st.weapon == WEAP_SNIPER && st.ads > 0.5) ? 16.0f0 : 8.0f0
        fx = f_len > 0.05f0 ? (cam_x + (dx / f_len) * fwd_bias) : cam_x
        fy = 2.5f0
        fz = f_len > 0.05f0 ? (cam_z + (dz / f_len) * fwd_bias) : cam_z
        o_lv = _MS_LIGHT_VIEW
        @inbounds begin
            lrx = ms[o_lv];            lry = ms[o_lv + Int32(4)]; lrz = ms[o_lv + Int32(8)]
            lux = ms[o_lv + Int32(1)]; luy = ms[o_lv + Int32(5)]; luz = ms[o_lv + Int32(9)]
        end
        lx_p = lrx * fx + lry * fy + lrz * fz
        ly_p = lux * fx + luy * fy + luz * fz
        texel = (2.0f0 * shadow_half) / 2048.0f0
        @inbounds begin
            ms[o_lv + Int32(12)] = -floor(lx_p / texel + 0.5f0) * texel
            ms[o_lv + Int32(13)] = -floor(ly_p / texel + 0.5f0) * texel
        end
    end
    mat4_ortho!(ms, _MS_LIGHT_PROJ, -shadow_half, shadow_half, -shadow_half, shadow_half, 4.0f0, 136.0f0)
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

        # Project actual 3D sun direction into screen UV so sun shafts lock accurately to the sun!
        sun_inv = 1.0f0 / sqrt(sun_x * sun_x + sun_y * sun_y + sun_z * sun_z)
        slx = sun_x * sun_inv; sly = sun_y * sun_inv; slz = sun_z * sun_inv
        sun_dot = dx * slx + dy * sly + dz * slz
        sx_w = cam_x + slx * 160.0f0; sy_w = cam_y + sly * 160.0f0; sz_w = cam_z + slz * 160.0f0
        clip_x = rs.uni_buf[1] * sx_w + rs.uni_buf[5] * sy_w + rs.uni_buf[9]  * sz_w + rs.uni_buf[13]
        clip_y = rs.uni_buf[2] * sx_w + rs.uni_buf[6] * sy_w + rs.uni_buf[10] * sz_w + rs.uni_buf[14]
        clip_w = rs.uni_buf[4] * sx_w + rs.uni_buf[8] * sy_w + rs.uni_buf[12] * sz_w + rs.uni_buf[16]
        sun_u = clip_w > 0.05f0 ? snap_clamp32(clip_x / clip_w * 0.5f0 + 0.5f0, -0.35f0, 1.35f0) : 0.5f0
        sun_v = clip_w > 0.05f0 ? snap_clamp32(0.5f0 - clip_y / clip_w * 0.5f0, -0.35f0, 1.35f0) : 0.2f0
        sun_vis = snap_clamp32((sun_dot - 0.15f0) / 0.70f0, 0.0f0, 1.0f0)

        rs.post_uni_buf[1] = stun_flash
        rs.post_uni_buf[2] = dmg_pulse
        rs.post_uni_buf[3] = map_theme
        rs.post_uni_buf[4] = 0.22f0
        rs.post_uni_buf[5] = sun_u
        rs.post_uni_buf[6] = sun_v
        rs.post_uni_buf[7] = sun_vis
        rs.post_uni_buf[8] = t32
    end

    # 4. Pack World Meshes, Fallback Brushes, Bots, Remote Players, Killstreaks, Grenades, Domination Flags
    rs.inst_count = Int32(0)
    rs.vm_inst_count = Int32(0)
    rs.mesh_draw_count = Int32(0)
    rs.skin_op_count = Int32(0)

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

    if has_exterior == Int32(1) && next_slot < SNAP_VM_SLOT_START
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
            @inbounds b_dt_chk = length(st.bot_death_t) >= b ? st.bot_death_t[b] : 0.0
            show_bot = (alive == Int32(1) || b_dt_chk > 0.001)
        end
        if show_bot
            @inbounds begin
                b_dt = (!in_killcam && alive == Int32(0) && length(st.bot_death_t) >= b) ? Float32(st.bot_death_t[b]) : 0.0f0
                if in_killcam
                    bx = Float32(st.kc_bx[kc_base0 + b] + (st.kc_bx[kc_base1 + b] - st.kc_bx[kc_base0 + b]) * kc_frac64)
                    by = Float32(st.kc_by[kc_base0 + b] + (st.kc_by[kc_base1 + b] - st.kc_by[kc_base0 + b]) * kc_frac64)
                    bz = Float32(st.kc_bz[kc_base0 + b] + (st.kc_bz[kc_base1 + b] - st.kc_bz[kc_base0 + b]) * kc_frac64)
                    yw0 = st.kc_byaw[kc_base0 + b]
                    yw1 = st.kc_byaw[kc_base1 + b]
                    byaw = Float32(snap_wrap_angle(yw0 + snap_wrap_angle(yw1 - yw0) * kc_frac64))
                    bp0_k = length(st.kc_bpitch) >= (kc_base0 + b) ? st.kc_bpitch[kc_base0 + b] : 0.0
                    bp1_k = length(st.kc_bpitch) >= (kc_base1 + b) ? st.kc_bpitch[kc_base1 + b] : 0.0
                    b_pit = Float32(bp0_k + (bp1_k - bp0_k) * kc_frac64)
                    b_st = length(st.kc_bstance) >= (kc_base0 + b) ? st.kc_bstance[kc_base0 + b] : Int32(0)
                    b_ad = length(st.kc_bads) >= (kc_base0 + b) ? Float32(st.kc_bads[kc_base0 + b]) : 0.0f0
                elseif b_dt > 0.001f0
                    bx   = Float32(st.bot_x[b])
                    by   = Float32(st.bot_y[b])
                    bz   = Float32(st.bot_z[b])
                    byaw = Float32(st.bot_death_yaw[b])
                    b_pit = 0.0f0
                    b_st = Int32(0)
                    b_ad = 0.0f0
                else
                    bx   = Float32(st.bot_x[b])
                    by   = Float32(st.bot_y[b])
                    bz   = Float32(st.bot_z[b])
                    byaw = Float32(st.bot_yaw[b])
                    b_pit = length(st.bot_aim_pitch) >= b ? Float32(st.bot_aim_pitch[b]) : 0.0f0
                    b_st = length(st.bot_stance) >= b ? st.bot_stance[b] : Int32(0)
                    b_ad = length(st.bot_ads) >= b ? Float32(st.bot_ads[b]) : 0.0f0
                end
                anim = Float32(st.bot_anim[b])
                hit_f = (!in_killcam && st.bot_hit_flash[b] > 0.0) ? 1.0f0 : 0.0f0
                is_ally = (team_mode == Int32(1) && st.bot_team[b] == st.player_team) ? Int32(1) : Int32(0)
                b_sp = (!in_killcam && length(st.bot_sprint) >= b) ? st.bot_sprint[b] : Int32(0)
                b_rl = (!in_killcam && length(st.bot_reload_t) >= b && st.bot_reload_t[b] > 0.0) ? Int32(1) : Int32(0)
                b_wp = length(st.bot_weap) >= b ? st.bot_weap[b] : Int32(0)
                b_sn = (!in_killcam && length(st.bot_stun_t) >= b) ? Float32(st.bot_stun_t[b]) : 0.0f0
                b_lad = (!in_killcam && length(st.bot_on_ladder) >= b) ? st.bot_on_ladder[b] : Int32(0)
                b_air = (!in_killcam && b_lad == Int32(0) && length(st.bot_vy) >= b && snap_abs32(Float32(st.bot_vy[b])) > 0.85f0) ? Int32(1) : Int32(0)
                b_mov = (b_sp == Int32(1) || (b_ad < 0.55f0 && b_dt <= 0.001f0 && b_sn <= 0.05f0)) ? Int32(1) : Int32(0)
            end
            next_slot = _emit_operator!(rs, next_slot, has_op, bx, by, bz, byaw, anim, hit_f, team_mode, is_ally, b_st, b_sp, b_ad, b_rl, b_pit, b_dt, b_wp, b_sn, b_lad, b_air, b_mov, b, fdt)
        end
        b += Int32(1)
    end
    # During bot-POV killcam, render the recorded local player so the bot shoots a visible target instead of empty air!
    if in_killcam && kc_bot_pov
        @inbounds begin
            lpx = Float32(st.kc_px[kc_idx] + (st.kc_px[kc_idx1] - st.kc_px[kc_idx]) * kc_frac64)
            lpy = Float32(st.kc_py[kc_idx] + (st.kc_py[kc_idx1] - st.kc_py[kc_idx]) * kc_frac64)
            lpz = Float32(st.kc_pz[kc_idx] + (st.kc_pz[kc_idx1] - st.kc_pz[kc_idx]) * kc_frac64)
            lpy0 = st.kc_yaw[kc_idx]; lpy1 = st.kc_yaw[kc_idx1]
            lpyaw = Float32(snap_wrap_angle(lpy0 + snap_wrap_angle(lpy1 - lpy0) * kc_frac64))
            lppit = Float32(st.kc_pitch[kc_idx] + (st.kc_pitch[kc_idx1] - st.kc_pitch[kc_idx]) * kc_frac64)
            lpads = Float32(st.kc_ads[kc_idx])
            lpwp  = st.kc_weap_buf[kc_idx]
        end
        next_slot = _emit_operator!(rs, next_slot, has_op, lpx, lpy, lpz, lpyaw, 0.0f0, 0.0f0, team_mode, Int32(1), Int32(0), Int32(0), lpads, Int32(0), lppit, 0.0f0, lpwp, 0.0f0, Int32(0), Int32(0), Int32(0), Int32(7), fdt)
    end

    # Active Remote Multiplayer Operators (21-bone GPU-skinned, team-tinted, full stance & aim parity)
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
                rpit   = Float32(st.rem_pitch[r])
                rwp    = st.rem_weap[r]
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
            r_ads    = (r_flags & Int32(2)) != Int32(0) ? 1.0f0 : 0.0f0
            next_slot = _emit_operator!(rs, next_slot, has_op, rx_p, ry_p, rz_p, ryaw, r_anim, rhit_f, team_mode, r_ally, r_stance, Int32(0), r_ads, Int32(0), rpit, 0.0f0, rwp, 0.0f0, Int32(0), Int32(0), Int32(0), Int32(7) + r, fdt)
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
        along = (prog - 0.7222f0) * 168.0f0
        jx = Float32(st.strike_x) + fwd_x * along
        jz = Float32(st.strike_z) + fwd_z * along
        jy = 18.5f0 - sin(prog * 3.1415927f0) * 2.4f0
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

    # Active Frag Grenade (hidden until throw release beat throw_timer <= 0.23f0 so zero duplicate grenade on screen!)
    if st.frag_active != Int32(0) && !(st.throw_timer > 0.23f0 && st.throw_kind == Int32(1))
        gx = Float32(st.frag_x); gy = Float32(st.frag_y); gz = Float32(st.frag_z)
        g_spin = t32 * 9.0f0
        _push_inst!(rs, gx, gy, gz, g_spin, 0.065f0, 0.085f0, 0.065f0, g_spin * 0.7f0, 0.24f0, 0.31f0, 0.20f0, 10.0f0)
        _push_inst!(rs, gx, gy + 0.075f0, gz, g_spin, 0.032f0, 0.032f0, 0.032f0, 0.0f0, 0.45f0, 0.47f0, 0.49f0, 10.0f0)
    end

    # Active Stun Grenade (hidden until throw release beat throw_timer <= 0.23f0 so zero duplicate grenade on screen!)
    if st.stun_active != Int32(0) && !(st.throw_timer > 0.23f0 && st.throw_kind == Int32(2))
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

    # Cutoff: everything pushed before here casts directional PCF shadows; decals, soft rings, tracers & particles do not
    rs.shadow_cast_count = rs.inst_count

    # Dynamic Breakable Architectural Glass Panes (rendered via instGlass Fresnel shader; vanish on shatter!)
    gi_b = Int32(1)
    nb_g = st.brush_count
    while gi_b <= nb_g
        @inbounds begin
            bm_g = st.b_mat[gi_b]
            if bm_g == MAT_GLASS || bm_g == MAT_GLASS_BROKEN
                gcx = Float32(st.b_cx[gi_b]); gcy = Float32(st.b_cy[gi_b]); gcz = Float32(st.b_cz[gi_b])
                ghx = Float32(st.b_hx[gi_b]); ghy = Float32(st.b_hy[gi_b]); ghz = Float32(st.b_hz[gi_b])
                is_diag = (ghx > 0.35f0) && (ghz > 0.35f0)
                if bm_g == MAT_GLASS
                    if is_diag
                        yaw_d = gcz < 0.0f0 ? 0.785398f0 : -0.772500f0
                        hl_d = sqrt(ghx * ghx + ghz * ghz)
                        _push_inst!(rs, gcx, gcy, gcz, yaw_d, hl_d, ghy, 0.045f0, 0.0f0, 0.42f0, 0.58f0, 0.70f0, 13.0f0)
                    else
                        _push_inst!(rs, gcx, gcy, gcz, 0.0f0, ghx, ghy, ghz, 0.0f0, 0.42f0, 0.58f0, 0.70f0, 13.0f0)
                    end
                else
                    # MAT_GLASS_BROKEN: Razor-sharp 45-deg pitched diagonal crystal glass splinters tucked into frame corners!
                    # (Local Y-Z rotated in-plane via pitch = +/-0.72 rad -> jagged diagonal edge teeth, ZERO boxy squares!)
                    sl = min(0.058f0, ghy * 0.16f0)
                    sw = min(0.018f0, sl * 0.34f0)
                    th = 0.008f0
                    off_y = ghy - sl * 0.65f0
                    if is_diag
                        yaw_d = gcz < 0.0f0 ? 0.785398f0 : -0.772500f0
                        yaw_p = yaw_d + 1.5707963f0
                        hl_d = sqrt(ghx * ghx + ghz * ghz)
                        cy_d = cos(yaw_d); sy_d = sin(yaw_d)
                        off_h = hl_d - sl * 0.65f0
                        _push_inst!(rs, gcx - off_h * cy_d, gcy + off_y, gcz + off_h * sy_d, yaw_p, th, sl, sw,  0.72f0, 0.62f0, 0.78f0, 0.88f0, 13.0f0)
                        _push_inst!(rs, gcx + off_h * cy_d, gcy + off_y, gcz - off_h * sy_d, yaw_p, th, sl * 0.88f0, sw, -0.68f0, 0.62f0, 0.78f0, 0.88f0, 13.0f0)
                        _push_inst!(rs, gcx - off_h * cy_d, gcy - off_y, gcz + off_h * sy_d, yaw_p, th, sl * 0.92f0, sw, -0.76f0, 0.64f0, 0.80f0, 0.90f0, 13.0f0)
                        _push_inst!(rs, gcx + off_h * cy_d, gcy - off_y, gcz - off_h * sy_d, yaw_p, th, sl * 0.82f0, sw,  0.65f0, 0.64f0, 0.80f0, 0.90f0, 13.0f0)
                    elseif ghx < ghz
                        off_z = ghz - sl * 0.65f0
                        _push_inst!(rs, gcx, gcy + off_y, gcz - off_z, 0.0f0, th, sl, sw,  0.72f0, 0.62f0, 0.78f0, 0.88f0, 13.0f0)
                        _push_inst!(rs, gcx, gcy + off_y, gcz + off_z, 0.0f0, th, sl * 0.88f0, sw, -0.68f0, 0.62f0, 0.78f0, 0.88f0, 13.0f0)
                        _push_inst!(rs, gcx, gcy - off_y, gcz - off_z, 0.0f0, th, sl * 0.92f0, sw, -0.76f0, 0.64f0, 0.80f0, 0.90f0, 13.0f0)
                        _push_inst!(rs, gcx, gcy - off_y, gcz + off_z, 0.0f0, th, sl * 0.82f0, sw,  0.65f0, 0.64f0, 0.80f0, 0.90f0, 13.0f0)
                    else
                        off_x = ghx - sl * 0.65f0
                        _push_inst!(rs, gcx - off_x, gcy + off_y, gcz, 1.5707963f0, th, sl, sw,  0.72f0, 0.62f0, 0.78f0, 0.88f0, 13.0f0)
                        _push_inst!(rs, gcx + off_x, gcy + off_y, gcz, 1.5707963f0, th, sl * 0.88f0, sw, -0.68f0, 0.62f0, 0.78f0, 0.88f0, 13.0f0)
                        _push_inst!(rs, gcx - off_x, gcy - off_y, gcz, 1.5707963f0, th, sl * 0.92f0, sw, -0.76f0, 0.64f0, 0.80f0, 0.90f0, 13.0f0)
                        _push_inst!(rs, gcx + off_x, gcy - off_y, gcz, 1.5707963f0, th, sl * 0.82f0, sw,  0.65f0, 0.64f0, 0.80f0, 0.90f0, 13.0f0)
                    end
                end
            end
        end
        gi_b += Int32(1)
    end

    # Surface-aligned bullet holes & grenade scorch decals (64-slot ring buffer, matte non-shadow)
    di_r = Int32(1)
    while di_r <= SNAP_MAX_DECALS
        @inbounds if rs.d_active[di_r] == Int32(1)
            df = snap_clamp32(rs.d_ttl[di_r] / 2.0f0, 0.25f0, 1.0f0)
            _push_inst!(
                rs,
                rs.d_x[di_r], rs.d_y[di_r], rs.d_z[di_r], 0.0f0,
                rs.d_sx[di_r] * df, rs.d_sy[di_r] * df, rs.d_sz[di_r] * df, 0.0f0,
                rs.d_r[di_r], rs.d_g[di_r], rs.d_b[di_r], 16.0f0,
            )
        end
        di_r += Int32(1)
    end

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

    # Active Frag blinking danger indicator (emissive, non-shadow; suppressed until release frame)
    if st.frag_active != Int32(0) && !(st.throw_timer > 0.23f0 && st.throw_kind == Int32(1))
        blink = unsafe_trunc(Int32, floor(t32 * 8.0f0))
        if (blink & Int32(1)) == Int32(0)
            _push_inst!(rs, Float32(st.frag_x), Float32(st.frag_y) + 0.11f0, Float32(st.frag_z), 0.0f0, 0.04f0, 0.04f0, 0.04f0, 0.0f0, 1.0f0, 0.18f0, 0.12f0, 20.0f0)
        end
    end

    # Fast-Traveling Tapered Ballistic Tracers (kind 1 = player, 2 = bot/remote, 3 = airstrike / Harrier, 4 = player sniper)
    ti = Int32(1)
    while ti <= SNAP_MAX_TRACERS
        @inbounds begin
            ttl = Float32(st.tr_ttl[ti])
            kind = st.tr_kind[ti]
            if ttl > 0.0f0 && kind > Int32(0)
                x0 = Float32(st.tr_x0[ti]); y0 = Float32(st.tr_y0[ti]); z0 = Float32(st.tr_z0[ti])
                x1 = Float32(st.tr_x1[ti]); y1 = Float32(st.tr_y1[ti]); z1 = Float32(st.tr_z1[ti])
                if kind == Int32(1)
                    _push_tracer_streak!(rs, x0, y0, z0, x1, y1, z1, cam_x, cam_y, cam_z, ttl, 0.09f0, 2.2f0, 0.0045f0, 1.0f0, 0.90f0, 0.58f0)
                elseif kind == Int32(4)
                    _push_tracer_streak!(rs, x0, y0, z0, x1, y1, z1, cam_x, cam_y, cam_z, ttl, 0.22f0, 3.0f0, 0.0062f0, 1.0f0, 0.94f0, 0.68f0)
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
    vm_visible = (in_killcam || (st.mode == Int32(1) && st.respawn_timer <= 0.0)) && !hide_for_scope

    reload_frac = (st.reload_timer > 0.0 && st.reload_dur > 0.0 && !in_killcam) ? Float32(1.0 - st.reload_timer / st.reload_dur) : 0.0f0
    rel_sin = reload_frac > 0.0f0 ? sin(reload_frac * 3.1415927f0) : 0.0f0
    recoil_k = in_killcam ? 0.0f0 : Float32(st.recoil_kick)

    # Smooth weapon swap drop/raise dip normalized by exact st.swap_dur (0.50s handgun quick-swap, etc.)
    swap_den = st.swap_dur > 0.05f0 ? st.swap_dur : 0.22f0
    swap_frac = (!in_killcam && st.weap_swap_timer > 0.0f0) ? snap_clamp32(st.weap_swap_timer / swap_den, 0.0f0, 1.0f0) : 0.0f0
    swap_dip  = swap_frac * swap_frac

    # Crisp diagonal melee knife slash sweep from st.melee_timer (0.42s -> 0.0s)
    melee_on = (!in_killcam && st.melee_timer > 0.0f0)
    melee_prog = melee_on ? snap_clamp32(1.0f0 - st.melee_timer / 0.42f0, 0.0f0, 1.0f0) : 0.0f0
    melee_tuck = melee_on ? sin(melee_prog * 3.1415927f0) : 0.0f0

    if vm_visible && has_vm_mesh == Int32(1)
        rs.vm_draw_active = Int32(1)
        # Exact same orthonormal rolled basis as mat4_lookat! (zero viewmodel shear!)
        mat4_from_cam_basis!(ms, _MS_CAM_BASIS, cam_x, cam_y, cam_z, cam_rx, cam_ry, cam_rz, up_x, up_y, up_z, -dx, -dy, -dz)

        sight_y = w_id == WEAP_CARBINE ? 0.086f0 : (w_id == WEAP_SNIPER ? 0.084f0 : (w_id == WEAP_DEAGLE ? 0.070f0 : 0.070f0))
        hip_x = w_id == WEAP_DEAGLE ? 0.132f0 : (w_id == WEAP_SNIPER ? 0.185f0 : (w_id == WEAP_SMG ? 0.160f0 : 0.175f0))
        hip_y = w_id == WEAP_DEAGLE ? -0.078f0 : (w_id == WEAP_SNIPER ? -0.168f0 : (w_id == WEAP_SMG ? -0.142f0 : -0.160f0))
        hip_z = w_id == WEAP_DEAGLE ? 0.395f0 : (w_id == WEAP_SNIPER ? 0.34f0 : 0.33f0)
        ads_z = w_id == WEAP_DEAGLE ? 0.225f0 : (w_id == WEAP_SNIPER ? 0.28f0 : 0.24f0)

        # Smooth MW2 sprint blend & asymmetric heel-strike gait with delayed wrist/elbow lag!
        phi_vm = Float32(st.bob_phase)
        phi_lag = phi_vm - 0.42f0
        spr_t = in_killcam ? 0.0f0 : (rs.sprint_blend * (1.0f0 - ads_e))
        lad_t = in_killcam ? 0.0f0 : rs.ladder_blend
        bob_amt = (1.0f0 - ads_e * 0.90f0) * rs.bob_amp * (1.0f0 - spr_t) * (1.0f0 - lad_t)
        bob_x = sin(phi_vm) * 0.0150f0 * bob_amt
        bob_y = (-0.5f0 * (1.0f0 - cos(phi_vm * 2.0f0)) - 0.22f0 * sin(phi_vm * 2.0f0) + 0.10f0 * cos(phi_vm * 4.0f0)) * 0.0120f0 * bob_amt
        bob_z = -0.5f0 * (1.0f0 - cos(phi_vm * 2.0f0)) * 0.0080f0 * bob_amt
        bob_rx = -sin(phi_lag * 2.0f0) * 0.018f0 * bob_amt
        bob_ry = -sin(phi_lag) * 0.016f0 * bob_amt
        bob_rz =  cos(phi_lag) * 0.032f0 * bob_amt

        prone_vm_f = snap_clamp32(rs.bob_amp / 0.15f0, 0.0f0, 1.0f0)
        prone_vm_r = (!in_killcam && st.stance == STANCE_PRONE && prone_vm_f > 0.05f0) ? sin(phi_vm) * 0.072f0 * prone_vm_f * (1.0f0 - ads_e * 0.85f0) : 0.0f0
        breath_amt = (1.0f0 - ads_e * 0.72f0) * (1.0f0 - rs.sprint_blend)
        breath_x = sin(t32 * 1.35f0) * 0.0018f0 * breath_amt
        breath_y = sin(t32 * 2.70f0) * 0.0014f0 * breath_amt

        # Aggressive MW2 two-handed shoulder-driven cross-chest sprint pump!
        spr_amp = spr_t * snap_clamp32(rs.bob_amp, 0.35f0, 1.55f0)
        spr_fig_x  = sin(phi_vm) * 0.040f0 * spr_amp
        spr_fig_y  = (-snap_abs32(sin(phi_vm)) * 0.026f0 + 0.012f0) * spr_amp
        spr_fig_z  = cos(phi_vm * 2.0f0) * 0.015f0 * spr_amp
        spr_fig_rx = sin(phi_vm * 2.0f0 - 0.45f0) * 0.072f0 * spr_amp
        spr_fig_ry = -sin(phi_vm - 0.25f0) * 0.082f0 * spr_amp
        spr_fig_r  = cos(phi_vm - 0.35f0) * 0.140f0 * spr_amp

        # Smooth ADS shoulder-cant transition arc + mantle & grenade throw envelopes
        ads_arc = sin(ads_e * 3.1415927f0)
        mantle_on = (!in_killcam && st.mantle_t > 0.0)
        mantle_u_vm = mantle_on ? snap_clamp32(Float32(1.0 - st.mantle_t / (st.mantle_dur > 0.01 ? st.mantle_dur : 0.24)), 0.0f0, 1.0f0) : 0.0f0
        mantle_arc_vm = mantle_on ? sin(mantle_u_vm * 3.1415927f0) : 0.0f0

        throw_on = (!in_killcam && st.throw_timer > 0.0f0 && st.throw_kind > Int32(0))
        throw_u  = throw_on ? snap_clamp32(1.0f0 - st.throw_timer / 0.52f0, 0.0f0, 1.0f0) : 0.0f0
        throw_tuck = throw_on ? sin(throw_u * 3.1415927f0) : 0.0f0

        # 5-stage articulated reload choreography (body cant, mag drop/insert, bolt/slide/HK slap, 3-axis wrist left & right hands!)
        rel_active = (!in_killcam && reload_frac > 0.001f0)
        rel_is_empty = (!in_killcam && st.reload_empty == Int32(1))
        rel_bx = 0.0f0; rel_by = 0.0f0; rel_bz = 0.0f0
        rel_rx = 0.0f0; rel_ry = 0.0f0; rel_rz = 0.0f0
        mag_dx = 0.0f0; mag_dy = 0.0f0; mag_dz = 0.0f0; mag_rx = 0.0f0; mag_rz = 0.0f0
        bolt_dx = 0.0f0; bolt_dy = 0.0f0; bolt_dz = 0.0f0; bolt_rz = 0.0f0
        lh_dx = 0.0f0; lh_dy = 0.0f0; lh_dz = 0.0f0; lh_rx = 0.0f0; lh_ry = 0.0f0; lh_rz = 0.0f0
        rh_dx = 0.0f0; rh_dy = 0.0f0; rh_dz = 0.0f0; rh_rx = 0.0f0; rh_ry = 0.0f0; rh_rz = 0.0f0

        # Per-weapon handguard-to-magwell vector in exported local coords (+Z = back toward player, -Z = forward)
        l2m_y = w_id == WEAP_DEAGLE ? -0.042f0 : (w_id == WEAP_SNIPER ? -0.048f0 : (w_id == WEAP_SMG ? -0.070f0 : -0.056f0))
        l2m_z = w_id == WEAP_DEAGLE ?  0.012f0 : (w_id == WEAP_SNIPER ?  0.185f0 : (w_id == WEAP_SMG ?  0.072f0 :  0.168f0))

        add_f = Float32(weap_reload_add_frac(w_id, rel_is_empty))
        if rel_active
            p = reload_frac
            tilt_in  = snap_clamp32(p / 0.15f0, 0.0f0, 1.0f0)
            tilt_out = snap_clamp32((1.0f0 - p) / 0.13f0, 0.0f0, 1.0f0)
            tilt_env = (tilt_in * tilt_in * (3.0f0 - 2.0f0 * tilt_in)) * (tilt_out * tilt_out * (3.0f0 - 2.0f0 * tilt_out))

            rel_bx = -0.094f0 * tilt_env
            rel_by = (w_id == WEAP_DEAGLE ? 0.088f0 : 0.126f0) * tilt_env
            rel_bz = -0.048f0 * tilt_env
            rel_rx =  0.16f0 * tilt_env
            rel_ry =  0.36f0 * tilt_env
            rel_rz =  0.60f0 * tilt_env

            s0 = 0.16f0
            s1 = 0.42f0
            s2 = snap_clamp32(add_f, 0.50f0, 0.82f0)
            s3 = snap_min32(0.92f0, s2 + 0.17f0)

            # Full 3-axis wrist orientation so sculpted fingers physically cradle the magazine baseplate!
            mag_grip_rx = w_id == WEAP_DEAGLE ? 0.18f0 : 0.38f0
            mag_grip_ry = w_id == WEAP_DEAGLE ? -0.14f0 : -0.32f0
            mag_grip_rz = w_id == WEAP_DEAGLE ? -0.22f0 : -0.58f0

            if p < s0
                t0 = p / s0
                e0 = t0 * t0 * (3.0f0 - 2.0f0 * t0)
                lh_dx = 0.012f0 * e0; lh_dy = l2m_y * e0; lh_dz = l2m_z * e0
                lh_rx = mag_grip_rx * e0; lh_ry = mag_grip_ry * e0; lh_rz = mag_grip_rz * e0
            elseif p < s1
                t1 = (p - s0) / (s1 - s0)
                e1 = t1 * t1 * (3.0f0 - 2.0f0 * t1)
                pull_d = (w_id == WEAP_DEAGLE ? 0.128f0 : 0.104f0) * e1
                mag_dx = -0.036f0 * e1
                if w_id == WEAP_DEAGLE
                    mag_dy = -pull_d * 0.99f0
                    mag_dz =  pull_d * 0.11f0
                else
                    mag_dy = -pull_d
                    mag_dz =  0.024f0 * e1
                end
                mag_rx = 0.20f0 * e1; mag_rz = -0.16f0 * e1
                lh_dx = 0.012f0 + mag_dx; lh_dy = l2m_y + mag_dy; lh_dz = l2m_z + mag_dz
                lh_rx = mag_grip_rx + 0.14f0 * e1; lh_ry = mag_grip_ry; lh_rz = mag_grip_rz - 0.16f0 * e1
                rel_by -= sin(t1 * 3.1415927f0) * 0.010f0
            elseif p < s2
                t2 = (p - s1) / (s2 - s1)
                e2 = 1.0f0 - (1.0f0 - t2) * (1.0f0 - t2) * (1.0f0 - t2)
                rem_d = (w_id == WEAP_DEAGLE ? 0.128f0 : 0.104f0) * (1.0f0 - e2)
                mag_dx = -0.036f0 * (1.0f0 - e2)
                if w_id == WEAP_DEAGLE
                    mag_dy = -rem_d * 0.99f0
                    mag_dz =  rem_d * 0.11f0
                else
                    mag_dy = -rem_d
                    mag_dz =  0.024f0 * (1.0f0 - e2)
                end
                mag_rx = 0.20f0 * (1.0f0 - e2); mag_rz = -0.16f0 * (1.0f0 - e2)
                lh_dx = 0.012f0 + mag_dx; lh_dy = l2m_y + mag_dy; lh_dz = l2m_z + mag_dz
                lh_rx = mag_grip_rx + 0.14f0 * (1.0f0 - e2); lh_ry = mag_grip_ry; lh_rz = mag_grip_rz - 0.16f0 * (1.0f0 - e2)
                if t2 > 0.78f0
                    shove = sin(((t2 - 0.78f0) / 0.22f0) * 3.1415927f0)
                    rel_by += shove * 0.015f0; rel_rx += shove * 0.060f0
                end
            elseif p < s3
                t3 = (p - s2) / snap_max32(0.05f0, s3 - s2)
                s3_sin = sin(t3 * 3.1415927f0)
                e3 = t3 * t3 * (3.0f0 - 2.0f0 * t3)
                if rel_is_empty
                    bolt_snap = 1.0f0 - snap_clamp32((t3 - 0.28f0) / 0.22f0, 0.0f0, 1.0f0)
                    e3_fast = snap_clamp32(t3 / 0.36f0, 0.0f0, 1.0f0)
                    e3_fast = e3_fast * e3_fast * (3.0f0 - 2.0f0 * e3_fast)
                    if w_id == WEAP_SMG
                        bolt_dz = 0.048f0 * bolt_snap
                        lh_dx = -0.028f0 * s3_sin + 0.012f0 * (1.0f0 - e3_fast)
                        lh_dy =  0.032f0 * s3_sin + l2m_y * (1.0f0 - e3_fast)
                        lh_dz = -0.005f0 * s3_sin + l2m_z * (1.0f0 - e3_fast)
                        lh_rx =  0.34f0 * s3_sin + mag_grip_rx * (1.0f0 - e3_fast)
                        lh_ry =  mag_grip_ry * (1.0f0 - e3_fast)
                        lh_rz =  0.55f0 * s3_sin + mag_grip_rz * (1.0f0 - e3_fast)
                        rel_rz -= s3_sin * 0.14f0; rel_by -= s3_sin * 0.012f0
                    elseif w_id == WEAP_CARBINE
                        bolt_dz = 0.052f0 * bolt_snap
                        lh_dx = -0.022f0 * s3_sin + 0.012f0 * (1.0f0 - e3_fast)
                        lh_dy =  0.022f0 * s3_sin + l2m_y * (1.0f0 - e3_fast)
                        lh_dz =  0.060f0 * s3_sin + l2m_z * (1.0f0 - e3_fast)
                        lh_rx =  0.28f0 * s3_sin + mag_grip_rx * (1.0f0 - e3_fast)
                        lh_ry =  mag_grip_ry * (1.0f0 - e3_fast)
                        lh_rz =  0.48f0 * s3_sin + mag_grip_rz * (1.0f0 - e3_fast)
                        rel_rx -= s3_sin * 0.05f0; rel_rz += s3_sin * 0.09f0
                    elseif w_id == WEAP_SNIPER
                        # Right hand reaches up & cycles Intervention bolt after empty reload (exact trigonometric knob tracking!)
                        bolt_rz = 1.04f0 * s3_sin
                        bolt_dz = 0.074f0 * s3_sin
                        kn_x_e = 0.044f0 * cos(bolt_rz) - 0.014f0 * sin(bolt_rz)
                        kn_y_e = 0.044f0 * sin(bolt_rz) + 0.014f0 * cos(bolt_rz)
                        rh_dx = (kn_x_e + 0.006f0) * s3_sin
                        rh_dy = (kn_y_e + 0.112f0) * s3_sin
                        rh_dz = 0.014f0 * s3_sin + bolt_dz
                        rh_rx = 0.16f0 * s3_sin; rh_rz = 0.42f0 * s3_sin
                        rel_rz += s3_sin * 0.14f0
                        lh_dx = 0.012f0 * (1.0f0 - e3); lh_dy = l2m_y * (1.0f0 - e3); lh_dz = l2m_z * (1.0f0 - e3)
                        lh_rx = mag_grip_rx * (1.0f0 - e3); lh_ry = mag_grip_ry * (1.0f0 - e3); lh_rz = mag_grip_rz * (1.0f0 - e3)
                    else
                        bolt_dz = 0.046f0 * bolt_snap
                        rel_bz -= s3_sin * 0.015f0; rel_rx -= s3_sin * 0.07f0
                        lh_dx = 0.012f0 * (1.0f0 - e3); lh_dy = l2m_y * (1.0f0 - e3); lh_dz = l2m_z * (1.0f0 - e3)
                        lh_rx = mag_grip_rx * (1.0f0 - e3); lh_ry = mag_grip_ry * (1.0f0 - e3); lh_rz = mag_grip_rz * (1.0f0 - e3)
                    end
                else
                    lh_dx = 0.012f0 * (1.0f0 - e3); lh_dy = l2m_y * (1.0f0 - e3); lh_dz = l2m_z * (1.0f0 - e3)
                    lh_rx = mag_grip_rx * (1.0f0 - e3); lh_ry = mag_grip_ry * (1.0f0 - e3); lh_rz = mag_grip_rz * (1.0f0 - e3)
                end
            else
                lh_dx = 0.0f0; lh_dy = 0.0f0; lh_dz = 0.0f0; lh_rx = 0.0f0; lh_ry = 0.0f0; lh_rz = 0.0f0
            end
        end

        # Non-reload bolt / slide dynamics + TRUE RIGHT-HAND INTERVENTION BOLT CYCLING!
        widx_vm = Int(w_id) + 1
        @inbounds vm_mag = (widx_vm >= 1 && widx_vm <= length(st.ammo_mag)) ? st.ammo_mag[widx_vm] : Int32(1)
        if !rel_active
            if w_id == WEAP_DEAGLE
                lock_back = (!in_killcam && vm_mag == Int32(0)) ? 1.0f0 : 0.0f0
                bolt_dz = snap_max32(rs.bolt_slide, lock_back) * 0.046f0
            elseif w_id == WEAP_CARBINE || w_id == WEAP_SMG
                lock_back = (!in_killcam && vm_mag == Int32(0)) ? 1.0f0 : 0.0f0
                bolt_dz = snap_max32(rs.bolt_slide, lock_back) * 0.050f0
            elseif w_id == WEAP_SNIPER && !in_killcam && st.sniper_bolt_elapsed >= 0.14 && st.sniper_bolt_elapsed < 0.90
                # Exact 6-phase right-hand bolt cycle: Reach -> Lift 62 deg -> Pull 7.8cm -> Push -> Lock 62 deg -> Return!
                bt = Float32(st.sniper_bolt_elapsed)
                rh_grip_w = 1.0f0
                if bt < 0.22f0
                    u = (bt - 0.14f0) / 0.08f0
                    rh_grip_w = u * u * (3.0f0 - 2.0f0 * u)
                elseif bt < 0.32f0
                    u = (bt - 0.22f0) / 0.10f0
                    bolt_rz = 1.08f0 * (u * u * (3.0f0 - 2.0f0 * u))
                elseif bt < 0.50f0
                    u = (bt - 0.32f0) / 0.18f0
                    bolt_rz = 1.08f0
                    bolt_dz = 0.078f0 * (u * u * (3.0f0 - 2.0f0 * u))
                elseif bt < 0.68f0
                    u = (bt - 0.50f0) / 0.18f0
                    bolt_rz = 1.08f0
                    bolt_dz = 0.078f0 * (1.0f0 - u * u * (3.0f0 - 2.0f0 * u))
                elseif bt < 0.80f0
                    u = (bt - 0.68f0) / 0.12f0
                    bolt_rz = 1.08f0 * (1.0f0 - u * u * (3.0f0 - 2.0f0 * u))
                else
                    u = (bt - 0.80f0) / 0.10f0
                    rh_grip_w = 1.0f0 - (u * u * (3.0f0 - 2.0f0 * u))
                end
                # Right hand tracks exact bolt knob arc around bolt pivot (0, 0.018, 0.072) in exported coords!
                kn_x0 = 0.062f0; kn_y0 = -0.015f0
                kn_x  = kn_x0 * cos(bolt_rz) - kn_y0 * sin(bolt_rz)
                kn_y  = kn_x0 * sin(bolt_rz) + kn_y0 * cos(bolt_rz)
                # Align palm/finger center (+0.028m below wrist pivot) onto bolt knob with clean pinch-grip roll!
                rh_dx = (kn_x + 0.006f0) * rh_grip_w
                rh_dy = (kn_y + 0.112f0) * rh_grip_w
                rh_dz = (0.014f0 + bolt_dz) * rh_grip_w
                rh_rx = (-0.10f0 + 0.16f0 * (bolt_dz / 0.078f0)) * rh_grip_w
                rh_ry = -0.14f0 * rh_grip_w
                rh_rz = (0.16f0 + 0.34f0 * (bolt_rz / 1.08f0)) * rh_grip_w
            end
        elseif rel_is_empty && reload_frac < snap_clamp32(add_f, 0.50f0, 0.82f0)
            if w_id == WEAP_DEAGLE; bolt_dz = 0.046f0
            elseif w_id == WEAP_SMG; bolt_dz = 0.048f0
            elseif w_id == WEAP_CARBINE; bolt_dz = 0.052f0; end
        end

        bolt_body_env = (w_id == WEAP_SNIPER && !in_killcam && st.sniper_bolt_elapsed >= 0.14 && st.sniper_bolt_elapsed < 0.90) ? sin(snap_clamp32((Float32(st.sniper_bolt_elapsed) - 0.14f0) / 0.76f0, 0.0f0, 1.0f0) * 3.1415927f0) : 0.0f0

        ads_kick_mul = 1.0f0 - 0.42f0 * ads_e
        kick_z = rs.gk_z * ads_kick_mul
        kick_pitch = rs.gk_p * ads_kick_mul
        kick_roll = rs.gk_r * ads_kick_mul

        # Aggressive MW2 per-weapon tactical sprint carry pose
        sp_lx = w_id == WEAP_DEAGLE ? -0.042f0 : (w_id == WEAP_SNIPER ? -0.095f0 : -0.088f0)
        sp_ly = w_id == WEAP_DEAGLE ? -0.068f0 : (w_id == WEAP_SNIPER ? -0.048f0 : -0.042f0)
        sp_rx = w_id == WEAP_DEAGLE ? -0.35f0  : (w_id == WEAP_SNIPER ? -0.19f0  : -0.18f0)
        sp_ry = w_id == WEAP_DEAGLE ?  0.22f0  : (w_id == WEAP_SNIPER ?  0.72f0  :  0.68f0)
        sp_rz = w_id == WEAP_DEAGLE ?  0.28f0  : (w_id == WEAP_SNIPER ?  0.22f0  :  0.25f0)

        sway_pos_s = 1.0f0 - ads_e * 0.94f0
        sway_rot_s = 1.0f0 - ads_e * 0.88f0
        vml_y = rs.vm_land_y * sway_pos_s
        lx = hip_x * (1.0f0 - ads_e) + bob_x + breath_x + rs.vm_sway_x * sway_pos_s + spr_t * sp_lx + spr_fig_x + rel_bx - bolt_body_env * 0.056f0 - ads_arc * 0.012f0 + mantle_arc_vm * 0.14f0 + throw_tuck * 0.13f0
        ly = hip_y * (1.0f0 - ads_e) + (-sight_y) * ads_e + bob_y + breath_y + rs.vm_sway_y * sway_pos_s + rs.vm_air_y * sway_pos_s + vml_y + spr_t * sp_ly + spr_fig_y + rel_by + bolt_body_env * 0.042f0 - swap_dip * 0.24f0 - melee_tuck * 0.34f0 - mantle_arc_vm * 0.22f0 - throw_tuck * 0.20f0 - lad_t * 0.42f0
        lz = -(hip_z * (1.0f0 - ads_e) + ads_z * ads_e - kick_z + bob_z + spr_fig_z - rel_bz + bolt_body_env * 0.082f0)

        rot_x = kick_pitch + bob_rx + spr_t * sp_rx + spr_fig_rx + rel_rx + bolt_body_env * 0.12f0 - swap_dip * 0.65f0 - melee_tuck * 0.72f0 + (rs.vm_sway_y * 1.4f0 + rs.vm_air_pitch + rs.vm_land_y * 2.3f0) * sway_rot_s - mantle_arc_vm * 0.52f0 - throw_tuck * 0.46f0 - lad_t * 0.85f0
        rot_y = bob_ry + spr_t * sp_ry + spr_fig_ry - rs.vm_sway_x * 1.85f0 * sway_rot_s + rel_ry + bolt_body_env * 0.22f0 - ads_arc * 0.04f0 - throw_tuck * 0.28f0
        rot_z = kick_roll + bob_rz + rs.vm_strafe_bank * sway_rot_s + rs.vm_stance_cant * (1.0f0 - ads_e) - rs.vm_land_y * 1.5f0 * sway_rot_s + spr_t * sp_rz + spr_fig_r + prone_vm_r + rel_rz + bolt_body_env * 0.24f0 + ads_arc * 0.085f0 + swap_dip * 0.22f0 - mantle_arc_vm * 0.44f0 - throw_tuck * 0.34f0 + lad_t * 0.18f0

        # Default: draw all 5 weapon parts (slots 251..255), no action prop
        rs.vm_prop_kind = Int32(0)
        rs.vm_part_mask = Int32(62)

        # Slot 255: Weapon Body (receiver, barrel, rail, optic, stock)
        mat4_local_euler!(ms, _MS_LOCAL_M, lx, ly, lz, rot_x, rot_y, rot_z)
        vm_off = SNAP_VM_MESH_SLOT * SNAP_MESH_SLOT_FLOATS + Int32(1)
        mat4_mul!(rs.mesh_uni_buf, vm_off, ms, _MS_CAM_BASIS, ms, _MS_LOCAL_M)
        _write_mesh_slot_tint!(rs, SNAP_VM_MESH_SLOT, 0.0f0)

        # Slot 254: Articulated Magazine
        s_mag = SNAP_VM_SLOT_START + Int32(4)
        mag_off = s_mag * SNAP_MESH_SLOT_FLOATS + Int32(1)
        mag_pz = w_id == WEAP_DEAGLE ? 0.044f0 : -0.046f0
        _write_pivoted_part!(rs.mesh_uni_buf, mag_off, rs.mesh_uni_buf, vm_off, ms, _MS_TMP, 0.0f0, -0.055f0, mag_pz, mag_dx, mag_dy, mag_dz, mag_rx, 0.0f0, mag_rz)
        _write_mesh_slot_tint!(rs, s_mag, 0.0f0)

        # Slot 253: Articulated Bolt Carrier / Sniper Bolt / Deagle Slide
        s_bolt = SNAP_VM_SLOT_START + Int32(3)
        bolt_off = s_bolt * SNAP_MESH_SLOT_FLOATS + Int32(1)
        bolt_py = w_id == WEAP_SNIPER ? 0.018f0 : 0.016f0
        bolt_pz = w_id == WEAP_SNIPER ? 0.072f0 : 0.0f0
        _write_pivoted_part!(rs.mesh_uni_buf, bolt_off, rs.mesh_uni_buf, vm_off, ms, _MS_TMP, 0.0f0, bolt_py, bolt_pz, bolt_dx, bolt_dy, bolt_dz, 0.0f0, 0.0f0, bolt_rz)
        _write_mesh_slot_tint!(rs, s_bolt, 0.0f0)

        # Slot 252: Independent Articulated Right Firing Hand + Forearm + Sleeve
        s_rhand = SNAP_VM_SLOT_START + Int32(2)
        rhand_off = s_rhand * SNAP_MESH_SLOT_FLOATS + Int32(1)
        rh_py = w_id == WEAP_DEAGLE ? -0.058f0 : -0.068f0
        rh_pz = w_id == WEAP_DEAGLE ? 0.042f0 : (w_id == WEAP_SNIPER ? 0.092f0 : 0.078f0)
        _write_pivoted_part!(rs.mesh_uni_buf, rhand_off, rs.mesh_uni_buf, vm_off, ms, _MS_TMP, 0.022f0, rh_py, rh_pz, rh_dx, rh_dy, rh_dz, rh_rx, rh_ry, rh_rz)
        _write_mesh_slot_tint!(rs, s_rhand, 0.0f0)

        # Slot 251: Independent Articulated Left Support Hand + Watch + Forearm + Sleeve
        s_lhand = SNAP_VM_SLOT_START + Int32(1)
        lhand_off = s_lhand * SNAP_MESH_SLOT_FLOATS + Int32(1)
        lh_py = w_id == WEAP_DEAGLE ? -0.058f0 : -0.012f0
        lh_pz = w_id == WEAP_DEAGLE ? 0.042f0 : (w_id == WEAP_SMG ? -0.118f0 : (w_id == WEAP_SNIPER ? -0.235f0 : -0.215f0))
        _write_pivoted_part!(rs.mesh_uni_buf, lhand_off, rs.mesh_uni_buf, vm_off, ms, _MS_TMP, -0.010f0, lh_py, lh_pz, lh_dx, lh_dy, lh_dz, lh_rx, lh_ry, lh_rz)
        _write_mesh_slot_tint!(rs, s_lhand, 0.0f0)

        # Slot 250: Action Prop (Sculpted Combat Knife / M67 Frag / M84 Stun) + Exact Palm-Pivoted Hand Overrides!
        s_prop = SNAP_VM_SLOT_START
        prop_off = s_prop * SNAP_MESH_SLOT_FLOATS + Int32(1)
        # Per-weapon palm center offsets: translating by (-px, -py, -pz) FIRST eliminates lever-arm swing!
        lh_px_o = w_id == WEAP_DEAGLE ? -0.022f0 : -0.016f0
        lh_py_o = w_id == WEAP_DEAGLE ? -0.082f0 : -0.042f0
        lh_pz_o = w_id == WEAP_DEAGLE ?  0.044f0 : (w_id == WEAP_SNIPER ? -0.210f0 : (w_id == WEAP_SMG ? -0.105f0 : -0.195f0))
        rh_px_o = w_id == WEAP_DEAGLE ?  0.018f0 :  0.008f0
        rh_py_o = w_id == WEAP_DEAGLE ? -0.082f0 : -0.095f0
        rh_pz_o = w_id == WEAP_DEAGLE ?  0.044f0 : (w_id == WEAP_SNIPER ?  0.092f0 :  0.078f0)

        if lad_t > 0.25f0
            # VISIBLE HAND-OVER-HAND LADDER CLIMBING (exact palm-pivoted rung grabs!)
            rs.vm_part_mask = Int32(6) # bits 1 + 2 = _lhand + _rhand ONLY
            two_pi = 6.2831853f0
            pL = (phi_vm - floor(phi_vm / two_pi) * two_pi) / two_pi
            pR = pL + 0.5f0
            if pR >= 1.0f0; pR -= 1.0f0; end
            ly_cl = pL < 0.45f0 ? (-0.22f0 + 0.26f0 * (pL / 0.45f0)) : (0.04f0 - 0.26f0 * ((pL - 0.45f0) / 0.55f0))
            lz_cl = pL < 0.45f0 ? (-0.38f0 - 0.08f0 * sin((pL / 0.45f0) * 3.1415927f0)) : -0.42f0
            ry_cl = pR < 0.45f0 ? (-0.22f0 + 0.26f0 * (pR / 0.45f0)) : (0.04f0 - 0.26f0 * ((pR - 0.45f0) / 0.55f0))
            rz_cl = pR < 0.45f0 ? (-0.38f0 - 0.08f0 * sin((pR / 0.45f0) * 3.1415927f0)) : -0.42f0
            mat4_local_euler!(ms, _MS_TMP, -lh_px_o, -lh_py_o, -lh_pz_o, 0.0f0, 0.0f0, 0.0f0)
            mat4_local_euler!(ms, _MS_LOCAL_M, -0.17f0, ly_cl, lz_cl, 0.30f0, -0.14f0, -0.40f0)
            mat4_mul!(ms, _MS_SK0, ms, _MS_LOCAL_M, ms, _MS_TMP)
            mat4_mul!(rs.mesh_uni_buf, lhand_off, ms, _MS_CAM_BASIS, ms, _MS_SK0)
            mat4_local_euler!(ms, _MS_TMP, -rh_px_o, -rh_py_o, -rh_pz_o, 0.0f0, 0.0f0, 0.0f0)
            mat4_local_euler!(ms, _MS_LOCAL_M,  0.17f0, ry_cl, rz_cl, 0.30f0,  0.14f0,  0.22f0)
            mat4_mul!(ms, _MS_SK0, ms, _MS_LOCAL_M, ms, _MS_TMP)
            mat4_mul!(rs.mesh_uni_buf, rhand_off, ms, _MS_CAM_BASIS, ms, _MS_SK0)
        elseif melee_on
            # SCULPTED MW2 COMBAT KNIFE SLASH: dedicated clenched fist + smooth tapered clip-point blade in vm_knife!
            rs.vm_prop_kind = Int32(1)
            rs.vm_part_mask = Int32(1) # bit 0 = vm_knife (includes dedicated clenched knife-grip fist & forearm!)
            mp = melee_prog
            # Sweeps diagonally from right-shoulder wind-up across center-left while forearm exits cleanly off bottom-right!
            if mp < 0.24f0
                u = mp / 0.24f0; e = u * u * (3.0f0 - 2.0f0 * u)
                kx = 0.26f0 + 0.12f0 * e; ky = -0.22f0 + 0.14f0 * e; kz = -0.44f0 + 0.04f0 * e
                krx = 0.14f0 + 0.12f0 * e; kry = 0.38f0 * e; krz = -0.22f0 - 0.14f0 * e
            elseif mp < 0.58f0
                u = (mp - 0.24f0) / 0.34f0; e = u * u * (3.0f0 - 2.0f0 * u)
                kx = 0.38f0 - 0.56f0 * e; ky = -0.08f0 - 0.10f0 * e; kz = -0.40f0 - 0.16f0 * sin(u * 3.1415927f0)
                krx = 0.26f0 + 0.24f0 * e; kry = 0.38f0 - 1.05f0 * e; krz = -0.36f0 + 0.78f0 * e
            else
                u = (mp - 0.58f0) / 0.42f0; e = u * u * (3.0f0 - 2.0f0 * u)
                kx = -0.18f0 + 0.18f0 * e; ky = -0.18f0 - 0.20f0 * e; kz = -0.40f0 + 0.08f0 * e
                krx = 0.50f0; kry = -0.67f0 + 0.38f0 * e; krz = 0.42f0 * (1.0f0 - e)
            end
            mat4_local_euler!(ms, _MS_LOCAL_M, kx, ky, kz, krx, kry, krz)
            mat4_mul!(rs.mesh_uni_buf, prop_off, ms, _MS_CAM_BASIS, ms, _MS_LOCAL_M)
            _write_mesh_slot_tint!(rs, s_prop, 0.0f0)
        elseif throw_on
            # VISIBLE M67 FRAG / M84 STUN THROW: palm-pivoted _lhand cleanly cradling grenade at -0.44m!
            rs.vm_prop_kind = st.throw_kind == Int32(2) ? Int32(3) : Int32(2)
            # Hide grenade from hand after release at u > 0.56 (physical grenade is now flying!)
            rs.vm_part_mask = throw_u < 0.56f0 ? Int32(63) : Int32(62)
            if throw_u < 0.34f0
                u = throw_u / 0.34f0; e = u * u * (3.0f0 - 2.0f0 * u)
                gx = -0.20f0 + 0.08f0 * e; gy = -0.22f0 + 0.14f0 * e; gz = -0.44f0
                grx = 0.12f0 * e; grz = -0.18f0 * e
            elseif throw_u < 0.56f0
                u = (throw_u - 0.34f0) / 0.22f0; e = u * u
                gx = -0.12f0 - 0.08f0 * sin(u * 3.1415927f0) + 0.12f0 * e
                gy = -0.08f0 + 0.10f0 * sin(u * 3.1415927f0)
                gz = -0.44f0 + 0.06f0 * sin(u * 3.1415927f0) - 0.22f0 * e
                grx = 0.12f0 - 0.45f0 * e; grz = -0.18f0 + 0.36f0 * e
            else
                u = (throw_u - 0.56f0) / 0.44f0; e = u * u * (3.0f0 - 2.0f0 * u)
                gx = 0.00f0 - 0.18f0 * e; gy = -0.08f0 - 0.16f0 * e; gz = -0.66f0 + 0.22f0 * e
                grx = -0.33f0 * (1.0f0 - e); grz = 0.18f0 * (1.0f0 - e)
            end
            mat4_local_euler!(ms, _MS_LOCAL_M, gx, gy, gz, grx, 0.0f0, grz)
            mat4_mul!(rs.mesh_uni_buf, prop_off, ms, _MS_CAM_BASIS, ms, _MS_LOCAL_M)
            _write_mesh_slot_tint!(rs, s_prop, 0.0f0)
            # Pivot _lhand cleanly around palm (-lh_p) FIRST, then rotate & tuck right behind grenade!
            mat4_local_euler!(ms, _MS_TMP, -lh_px_o, -lh_py_o, -lh_pz_o, 0.0f0, 0.0f0, 0.0f0)
            mat4_local_euler!(ms, _MS_LOCAL_M, -0.010f0, -0.024f0, 0.018f0, 0.12f0, -0.18f0, -0.32f0)
            mat4_mul!(ms, _MS_SK0, ms, _MS_LOCAL_M, ms, _MS_TMP)
            mat4_mul!(rs.mesh_uni_buf, lhand_off, rs.mesh_uni_buf, prop_off, ms, _MS_SK0)
        elseif mantle_on
            # VISIBLE LEFT-HAND LEDGE-PLANT MANTLING (exact palm-pivoted ledge grab!)
            if mantle_u_vm < 0.35f0
                u = mantle_u_vm / 0.35f0; e = u * u * (3.0f0 - 2.0f0 * u)
                mx = -0.18f0; my = -0.24f0 + 0.18f0 * e; mz = -0.38f0 - 0.10f0 * e
                mrx = -0.42f0 * e; mrz = -0.48f0 * e
            elseif mantle_u_vm < 0.78f0
                u = (mantle_u_vm - 0.35f0) / 0.43f0; e = u * u * (3.0f0 - 2.0f0 * u)
                mx = -0.18f0; my = -0.06f0 - 0.20f0 * e; mz = -0.48f0 + 0.14f0 * e
                mrx = -0.42f0 + 0.18f0 * e; mrz = -0.48f0 + 0.18f0 * e
            else
                u = (mantle_u_vm - 0.78f0) / 0.22f0; e = u * u * (3.0f0 - 2.0f0 * u)
                mx = -0.18f0 + 0.10f0 * e; my = -0.26f0 + 0.10f0 * e; mz = -0.34f0 - 0.10f0 * e
                mrx = -0.24f0 * (1.0f0 - e); mrz = -0.30f0 * (1.0f0 - e)
            end
            mat4_local_euler!(ms, _MS_TMP, -lh_px_o, -lh_py_o, -lh_pz_o, 0.0f0, 0.0f0, 0.0f0)
            mat4_local_euler!(ms, _MS_LOCAL_M, mx, my, mz, mrx, 0.0f0, mrz)
            mat4_mul!(ms, _MS_SK0, ms, _MS_LOCAL_M, ms, _MS_TMP)
            mat4_mul!(rs.mesh_uni_buf, lhand_off, ms, _MS_CAM_BASIS, ms, _MS_SK0)
        end

        # Exact matrix-locked world muzzle coordinates from slot 63 model matrix!
        mz_loc_y = w_id == WEAP_DEAGLE ? 0.039f0 : (w_id == WEAP_SMG ? 0.004f0 : (w_id == WEAP_SNIPER ? 0.016f0 : 0.011f0))
        mz_loc_z = w_id == WEAP_SNIPER ? -0.775f0 : (w_id == WEAP_DEAGLE ? -0.232f0 : (w_id == WEAP_SMG ? -0.275f0 : -0.575f0))
        @inbounds begin
            rs.muzzle_wx = rs.mesh_uni_buf[vm_off + Int32(4)] * mz_loc_y + rs.mesh_uni_buf[vm_off + Int32(8)] * mz_loc_z + rs.mesh_uni_buf[vm_off + Int32(12)]
            rs.muzzle_wy = rs.mesh_uni_buf[vm_off + Int32(5)] * mz_loc_y + rs.mesh_uni_buf[vm_off + Int32(9)] * mz_loc_z + rs.mesh_uni_buf[vm_off + Int32(13)]
            rs.muzzle_wz = rs.mesh_uni_buf[vm_off + Int32(6)] * mz_loc_y + rs.mesh_uni_buf[vm_off + Int32(10)] * mz_loc_z + rs.mesh_uni_buf[vm_off + Int32(14)]
        end
    else
        rs.vm_draw_active = Int32(0)
        if vm_visible
            bob_x = cos(Float32(st.bob_phase)) * 0.015f0 * rs.bob_amp * (1.0f0 - ads * 0.85f0)
            bob_y = snap_abs32(sin(Float32(st.bob_phase))) * (-0.012f0) * rs.bob_amp * (1.0f0 - ads * 0.85f0)
            spr_drop = (!in_killcam && rs.sprint_blend > 0.01f0) ? (-0.045f0 * rs.sprint_blend) : 0.0f0
            spr_yaw  = (!in_killcam && rs.sprint_blend > 0.01f0) ? (0.075f0 * rs.sprint_blend) : 0.0f0
            lad_fb = in_killcam ? 0.0f0 : rs.ladder_blend
            rel_drop = rel_sin * (-0.14f0) - swap_dip * 0.22f0 - melee_tuck * 0.20f0 - lad_fb * 0.22f0
            hip_fx = w_id == WEAP_DEAGLE ? 0.15f0 : 0.20f0
            hip_fy = w_id == WEAP_DEAGLE ? -0.15f0 : -0.175f0
            hip_fz = w_id == WEAP_DEAGLE ? 0.34f0 : 0.42f0
            ads_fy = w_id == WEAP_DEAGLE ? -0.070f0 : -0.088f0
            ads_fz = w_id == WEAP_DEAGLE ? 0.25f0 : 0.31f0
            ox = (hip_fx * (1.0f0 - ads)) + bob_x - spr_yaw
            oy = (hip_fy * (1.0f0 - ads) + ads_fy * ads) + bob_y + spr_drop + rel_drop
            oz = (hip_fz * (1.0f0 - ads) + ads_fz * ads) - rs.gk_z
            add_p = (-0.14f0 * rs.sprint_blend) - 0.25f0 * rel_sin - swap_dip * 0.55f0 + rs.gk_p
            _emit_fallback_viewmodel!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, ox, oy, oz, w_id, add_p)
            rs.muzzle_wx = cam_x + dx * (oz + 0.45f0) + cam_rx * ox
            rs.muzzle_wy = cam_y + dy * (oz + 0.45f0) + oy
            rs.muzzle_wz = cam_z + dz * (oz + 0.45f0) + cam_rz * ox
        end
    end

    # Fallback cube combat knife sweep ONLY when Blender vm_knife.snapmesh is not loaded
    if vm_visible && melee_on && has_vm_mesh == Int32(0)
        _emit_melee_knife!(rs, cam_x, cam_y, cam_z, eff_yaw, eff_pitch, melee_prog)
    end

    # 3rd-person Bot HDR muzzle flashes + Intervention Marksman sniper scope glint!
    if !in_killcam
        bf_i = Int32(1)
        while bf_i <= bot_lim
            @inbounds if st.bot_alive[bf_i] == Int32(1) && rs.wisp_count < Int32(60)
                bx_f = Float32(st.bot_x[bf_i]); by_f = Float32(st.bot_y[bf_i]); bz_f = Float32(st.bot_z[bf_i])
                byw_f = Float32(st.bot_yaw[bf_i])
                b_st_f = length(st.bot_stance) >= bf_i ? st.bot_stance[bf_i] : Int32(0)
                f_x = sin(byw_f); f_z = -cos(byw_f); rt_x = cos(byw_f); rt_z = sin(byw_f)
                mz_y = b_st_f == Int32(2) ? 0.36f0 : (b_st_f == Int32(1) ? 0.84f0 : 1.16f0)
                if length(st.bot_muzzle_t) >= bf_i && st.bot_muzzle_t[bf_i] > 0.0
                    _push_wisp!(rs, bx_f + rt_x * 0.22f0 + f_x * 0.78f0, by_f + mz_y, bz_f + rt_z * 0.22f0 + f_z * 0.78f0, 0.16f0, 2.88f0, 1.0f0, 0.80f0, 0.32f0)
                elseif length(st.bot_weap) >= bf_i && st.bot_weap[bf_i] == WEAP_SNIPER && length(st.bot_ads) >= bf_i && st.bot_ads[bf_i] > 0.35 && rs.wisp_count < Int32(60)
                    # Early directional sniper scope glint (~580ms counterplay window) aligned to true aim_yaw & aim_pitch!
                    ayw_f = length(st.bot_aim_yaw) >= bf_i ? Float32(st.bot_aim_yaw[bf_i]) : byw_f
                    apt_f = length(st.bot_aim_pitch) >= bf_i ? Float32(st.bot_aim_pitch[bf_i]) : 0.0f0
                    af_x = sin(ayw_f) * cos(apt_f); af_y = sin(apt_f); af_z = -cos(ayw_f) * cos(apt_f)
                    glint_y = b_st_f == Int32(2) ? 0.42f0 : (b_st_f == Int32(1) ? 0.98f0 : 1.38f0)
                    tpx = cam_x - bx_f; tpy = cam_y - (by_f + glint_y); tpz = cam_z - bz_f
                    td = sqrt(tpx * tpx + tpy * tpy + tpz * tpz)
                    if td > 4.0f0 && ((tpx * af_x + tpy * af_y + tpz * af_z) / td) > 0.65f0
                        glint_int = snap_clamp32(Float32(st.bot_ads[bf_i]) * 0.95f0, 0.40f0, 0.92f0)
                        _push_wisp!(rs, bx_f + rt_x * 0.14f0 + af_x * 0.38f0, by_f + glint_y + af_y * 0.38f0, bz_f + rt_z * 0.14f0 + af_z * 0.38f0, 0.22f0, 2.0f0 + glint_int, 0.88f0, 0.94f0, 1.0f0)
                    end
                end
            end
            bf_i += Int32(1)
        end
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

    # Matrix-locked, ADS-safe asymmetric A2 birdcage muzzle flash + wispy cordite smoke + dynamic light
    kc_fl = 0.0
    if in_killcam
        if kc_bot_pov
            @inbounds if length(st.kc_bfire) >= kc_idx && (st.kc_bfire[kc_idx] & (Int32(1) << (st.kc_killer_id - Int32(1)))) != Int32(0)
                kc_fl = 0.055
            end
        else
            @inbounds if length(st.kc_fire) >= kc_idx && st.kc_fire[kc_idx] != Int32(0)
                kc_fl = 0.045
            end
        end
    end
    eff_mflash = in_killcam ? kc_fl : st.muzzle_flash
    if vm_visible && eff_mflash > 0.0
        ml_x = rs.muzzle_wx; ml_y = rs.muzzle_wy; ml_z = rs.muzzle_wz
        mf_x = ml_x + dx * 0.03f0
        mf_y = ml_y + dy * 0.03f0
        mf_z = ml_z + dz * 0.03f0
        mf_base = w_id == WEAP_SNIPER ? 0.19f0 : (w_id == WEAP_DEAGLE ? 0.16f0 : 0.125f0)
        # Shrink & soften slightly in ADS so the EOTech reticle stays crystal clear!
        mf_ads_scale = 1.0f0 - 0.34f0 * ads_e
        mf_sc  = mf_base * mf_ads_scale * (0.88f0 + 0.24f0 * _rs_rand01!(rs))
        mf_int = snap_clamp32(Float32(eff_mflash) * 32.0f0, 0.35f0, 1.0f0) * (1.0f0 - 0.28f0 * ads_e)
        # Mode 1 (alpha = 2.0 + intensity): open-center 3-prong gas-jet muzzle flash
        _push_wisp!(rs, mf_x, mf_y, mf_z, mf_sc, 2.0f0 + mf_int, 1.0f0, 0.74f0, 0.30f0)
        # Mode 2 (alpha < 0.0): faint cordite gunsmoke puff drifting upward from barrel crown
        _push_wisp!(rs, mf_x - dx * 0.03f0, mf_y + 0.035f0, mf_z - dz * 0.03f0, 0.14f0, -0.15f0 * (1.0f0 - 0.45f0 * ads_e), 0.58f0, 0.56f0, 0.52f0)
        ml_i = snap_min32(4.2f0, 3.0f0 * Float32(eff_mflash) * 34.0f0)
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

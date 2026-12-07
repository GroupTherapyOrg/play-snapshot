# SnapMath.jl (SnapEngine) - Pure-Julia Float32 4x4 Column-Major Matrix Math
# Zero heap allocations, explicit 1-based Vector{Float32} offsets, WasmTarget-safe.

@inline function snap_clamp32(x::Float32, lo::Float32, hi::Float32)::Float32
    return x < lo ? lo : (x > hi ? hi : x)
end

@inline function snap_lerp32(a::Float32, b::Float32, t::Float32)::Float32
    return a + (b - a) * t
end

@inline function snap_abs32(x::Float32)::Float32
    return x < 0.0f0 ? -x : x
end

@inline function snap_min32(a::Float32, b::Float32)::Float32
    return a < b ? a : b
end

@inline function snap_max32(a::Float32, b::Float32)::Float32
    return a > b ? a : b
end

function mat4_identity!(out::Vector{Float32}, off::Int32)::Nothing
    @inbounds begin
        out[off]             = 1.0f0
        out[off + Int32(1)]  = 0.0f0
        out[off + Int32(2)]  = 0.0f0
        out[off + Int32(3)]  = 0.0f0
        out[off + Int32(4)]  = 0.0f0
        out[off + Int32(5)]  = 1.0f0
        out[off + Int32(6)]  = 0.0f0
        out[off + Int32(7)]  = 0.0f0
        out[off + Int32(8)]  = 0.0f0
        out[off + Int32(9)]  = 0.0f0
        out[off + Int32(10)] = 1.0f0
        out[off + Int32(11)] = 0.0f0
        out[off + Int32(12)] = 0.0f0
        out[off + Int32(13)] = 0.0f0
        out[off + Int32(14)] = 0.0f0
        out[off + Int32(15)] = 1.0f0
    end
    return nothing
end

function mat4_perspective!(
    out::Vector{Float32},
    off::Int32,
    vfov_rad::Float32,
    aspect::Float32,
    near::Float32,
    far::Float32,
    zero_to_one::Bool,
)::Nothing
    f = 1.0f0 / tan(vfov_rad * 0.5f0)
    nf = near - far
    @inbounds begin
        out[off]             = f / aspect
        out[off + Int32(1)]  = 0.0f0
        out[off + Int32(2)]  = 0.0f0
        out[off + Int32(3)]  = 0.0f0
        out[off + Int32(4)]  = 0.0f0
        out[off + Int32(5)]  = f
        out[off + Int32(6)]  = 0.0f0
        out[off + Int32(7)]  = 0.0f0
        out[off + Int32(8)]  = 0.0f0
        out[off + Int32(9)]  = 0.0f0
        out[off + Int32(11)] = -1.0f0
        out[off + Int32(12)] = 0.0f0
        out[off + Int32(13)] = 0.0f0
        out[off + Int32(15)] = 0.0f0
        if zero_to_one
            out[off + Int32(10)] = far / nf
            out[off + Int32(14)] = (far * near) / nf
        else
            out[off + Int32(10)] = (far + near) / nf
            out[off + Int32(14)] = (2.0f0 * far * near) / nf
        end
    end
    return nothing
end

function mat4_lookat!(
    out::Vector{Float32},
    off::Int32,
    ex::Float32, ey::Float32, ez::Float32,
    tx::Float32, ty::Float32, tz::Float32,
    ux::Float32, uy::Float32, uz::Float32,
)::Nothing
    zx = ex - tx
    zy = ey - ty
    zz = ez - tz
    zl = sqrt(zx * zx + zy * zy + zz * zz)
    if zl < 1.0f-12
        zl = 1.0f0
    end
    inv_z = 1.0f0 / zl
    zx *= inv_z
    zy *= inv_z
    zz *= inv_z

    xx = uy * zz - uz * zy
    xy = uz * zx - ux * zz
    xz = ux * zy - uy * zx
    xl = sqrt(xx * xx + xy * xy + xz * xz)
    if xl < 1.0f-12
        xl = 1.0f0
    end
    inv_x = 1.0f0 / xl
    xx *= inv_x
    xy *= inv_x
    xz *= inv_x

    yx = zy * xz - zz * xy
    yy = zz * xx - zx * xz
    yz = zx * xy - zy * xx

    @inbounds begin
        out[off]             = xx
        out[off + Int32(1)]  = yx
        out[off + Int32(2)]  = zx
        out[off + Int32(3)]  = 0.0f0
        out[off + Int32(4)]  = xy
        out[off + Int32(5)]  = yy
        out[off + Int32(6)]  = zy
        out[off + Int32(7)]  = 0.0f0
        out[off + Int32(8)]  = xz
        out[off + Int32(9)]  = yz
        out[off + Int32(10)] = zz
        out[off + Int32(11)] = 0.0f0
        out[off + Int32(12)] = -(xx * ex + xy * ey + xz * ez)
        out[off + Int32(13)] = -(yx * ex + yy * ey + yz * ez)
        out[off + Int32(14)] = -(zx * ex + zy * ey + zz * ez)
        out[off + Int32(15)] = 1.0f0
    end
    return nothing
end

function mat4_mul!(
    out::Vector{Float32},
    off::Int32,
    a::Vector{Float32},
    aoff::Int32,
    b::Vector{Float32},
    boff::Int32,
)::Nothing
    @inbounds begin
        a0  = a[aoff];             a1  = a[aoff + Int32(1)]
        a2  = a[aoff + Int32(2)];  a3  = a[aoff + Int32(3)]
        a4  = a[aoff + Int32(4)];  a5  = a[aoff + Int32(5)]
        a6  = a[aoff + Int32(6)];  a7  = a[aoff + Int32(7)]
        a8  = a[aoff + Int32(8)];  a9  = a[aoff + Int32(9)]
        a10 = a[aoff + Int32(10)]; a11 = a[aoff + Int32(11)]
        a12 = a[aoff + Int32(12)]; a13 = a[aoff + Int32(13)]
        a14 = a[aoff + Int32(14)]; a15 = a[aoff + Int32(15)]

        b0  = b[boff];             b1  = b[boff + Int32(1)]
        b2  = b[boff + Int32(2)];  b3  = b[boff + Int32(3)]
        b4  = b[boff + Int32(4)];  b5  = b[boff + Int32(5)]
        b6  = b[boff + Int32(6)];  b7  = b[boff + Int32(7)]
        b8  = b[boff + Int32(8)];  b9  = b[boff + Int32(9)]
        b10 = b[boff + Int32(10)]; b11 = b[boff + Int32(11)]
        b12 = b[boff + Int32(12)]; b13 = b[boff + Int32(13)]
        b14 = b[boff + Int32(14)]; b15 = b[boff + Int32(15)]

        out[off]             = a0 * b0  + a4 * b1  + a8  * b2  + a12 * b3
        out[off + Int32(1)]  = a1 * b0  + a5 * b1  + a9  * b2  + a13 * b3
        out[off + Int32(2)]  = a2 * b0  + a6 * b1  + a10 * b2  + a14 * b3
        out[off + Int32(3)]  = a3 * b0  + a7 * b1  + a11 * b2  + a15 * b3

        out[off + Int32(4)]  = a0 * b4  + a4 * b5  + a8  * b6  + a12 * b7
        out[off + Int32(5)]  = a1 * b4  + a5 * b5  + a9  * b6  + a13 * b7
        out[off + Int32(6)]  = a2 * b4  + a6 * b5  + a10 * b6  + a14 * b7
        out[off + Int32(7)]  = a3 * b4  + a7 * b5  + a11 * b6  + a15 * b7

        out[off + Int32(8)]  = a0 * b8  + a4 * b9  + a8  * b10 + a12 * b11
        out[off + Int32(9)]  = a1 * b8  + a5 * b9  + a9  * b10 + a13 * b11
        out[off + Int32(10)] = a2 * b8  + a6 * b9  + a10 * b10 + a14 * b11
        out[off + Int32(11)] = a3 * b8  + a7 * b9  + a11 * b10 + a15 * b11

        out[off + Int32(12)] = a0 * b12 + a4 * b13 + a8  * b14 + a12 * b15
        out[off + Int32(13)] = a1 * b12 + a5 * b13 + a9  * b14 + a13 * b15
        out[off + Int32(14)] = a2 * b12 + a6 * b13 + a10 * b14 + a14 * b15
        out[off + Int32(15)] = a3 * b12 + a7 * b13 + a11 * b14 + a15 * b15
    end
    return nothing
end

function mat4_ortho!(
    out::Vector{Float32},
    off::Int32,
    l::Float32, r::Float32,
    b::Float32, t::Float32,
    n::Float32, f::Float32,
)::Nothing
    @inbounds begin
        out[off]             = 2.0f0 / (r - l)
        out[off + Int32(1)]  = 0.0f0
        out[off + Int32(2)]  = 0.0f0
        out[off + Int32(3)]  = 0.0f0
        out[off + Int32(4)]  = 0.0f0
        out[off + Int32(5)]  = 2.0f0 / (t - b)
        out[off + Int32(6)]  = 0.0f0
        out[off + Int32(7)]  = 0.0f0
        out[off + Int32(8)]  = 0.0f0
        out[off + Int32(9)]  = 0.0f0
        out[off + Int32(10)] = 1.0f0 / (n - f)
        out[off + Int32(11)] = 0.0f0
        out[off + Int32(12)] = (l + r) / (l - r)
        out[off + Int32(13)] = (b + t) / (b - t)
        out[off + Int32(14)] = n / (n - f)
        out[off + Int32(15)] = 1.0f0
    end
    return nothing
end

function mat4_invert!(
    out::Vector{Float32},
    off::Int32,
    a::Vector{Float32},
    aoff::Int32,
)::Nothing
    @inbounds begin
        a00 = a[aoff];             a01 = a[aoff + Int32(1)]
        a02 = a[aoff + Int32(2)];  a03 = a[aoff + Int32(3)]
        a10 = a[aoff + Int32(4)];  a11 = a[aoff + Int32(5)]
        a12 = a[aoff + Int32(6)];  a13 = a[aoff + Int32(7)]
        a20 = a[aoff + Int32(8)];  a21 = a[aoff + Int32(9)]
        a22 = a[aoff + Int32(10)]; a23 = a[aoff + Int32(11)]
        a30 = a[aoff + Int32(12)]; a31 = a[aoff + Int32(13)]
        a32 = a[aoff + Int32(14)]; a33 = a[aoff + Int32(15)]
    end

    b00 = a00 * a11 - a01 * a10
    b01 = a00 * a12 - a02 * a10
    b02 = a00 * a13 - a03 * a10
    b03 = a01 * a12 - a02 * a11
    b04 = a01 * a13 - a03 * a11
    b05 = a02 * a13 - a03 * a12
    b06 = a20 * a31 - a21 * a30
    b07 = a20 * a32 - a22 * a30
    b08 = a20 * a33 - a23 * a30
    b09 = a21 * a32 - a22 * a31
    b10 = a21 * a33 - a23 * a31
    b11 = a22 * a33 - a23 * a32

    det = b00 * b11 - b01 * b10 + b02 * b09 + b03 * b08 - b04 * b07 + b05 * b06
    if snap_abs32(det) < 1.0f-24
        i = Int32(0)
        while i < Int32(16)
            @inbounds out[off + i] = 0.0f0
            i += Int32(1)
        end
        return nothing
    end
    inv_det = 1.0f0 / det

    @inbounds begin
        out[off]             = (a11 * b11 - a12 * b10 + a13 * b09) * inv_det
        out[off + Int32(1)]  = (a02 * b10 - a01 * b11 - a03 * b09) * inv_det
        out[off + Int32(2)]  = (a31 * b05 - a32 * b04 + a33 * b03) * inv_det
        out[off + Int32(3)]  = (a22 * b04 - a21 * b05 - a23 * b03) * inv_det
        out[off + Int32(4)]  = (a12 * b08 - a10 * b11 - a13 * b07) * inv_det
        out[off + Int32(5)]  = (a00 * b11 - a02 * b08 + a03 * b07) * inv_det
        out[off + Int32(6)]  = (a32 * b02 - a30 * b05 - a33 * b01) * inv_det
        out[off + Int32(7)]  = (a20 * b05 - a22 * b02 + a23 * b01) * inv_det
        out[off + Int32(8)]  = (a10 * b10 - a11 * b08 + a13 * b06) * inv_det
        out[off + Int32(9)]  = (a01 * b08 - a00 * b10 - a03 * b06) * inv_det
        out[off + Int32(10)] = (a30 * b04 - a31 * b02 + a33 * b00) * inv_det
        out[off + Int32(11)] = (a21 * b02 - a20 * b04 - a23 * b00) * inv_det
        out[off + Int32(12)] = (a11 * b07 - a10 * b09 - a12 * b06) * inv_det
        out[off + Int32(13)] = (a00 * b09 - a01 * b07 + a02 * b06) * inv_det
        out[off + Int32(14)] = (a31 * b01 - a30 * b03 - a32 * b00) * inv_det
        out[off + Int32(15)] = (a20 * b03 - a21 * b01 + a22 * b00) * inv_det
    end
    return nothing
end

function mat4_from_cam_basis!(
    out::Vector{Float32},
    off::Int32,
    cx::Float32, cy::Float32, cz::Float32,
    rx::Float32, ry::Float32, rz::Float32,
    ux::Float32, uy::Float32, uz::Float32,
    bx::Float32, by::Float32, bz::Float32,
)::Nothing
    @inbounds begin
        out[off]             = rx
        out[off + Int32(1)]  = ry
        out[off + Int32(2)]  = rz
        out[off + Int32(3)]  = 0.0f0
        out[off + Int32(4)]  = ux
        out[off + Int32(5)]  = uy
        out[off + Int32(6)]  = uz
        out[off + Int32(7)]  = 0.0f0
        out[off + Int32(8)]  = bx
        out[off + Int32(9)]  = by
        out[off + Int32(10)] = bz
        out[off + Int32(11)] = 0.0f0
        out[off + Int32(12)] = cx
        out[off + Int32(13)] = cy
        out[off + Int32(14)] = cz
        out[off + Int32(15)] = 1.0f0
    end
    return nothing
end

function mat4_local_euler!(
    out::Vector{Float32},
    off::Int32,
    tx::Float32, ty::Float32, tz::Float32,
    rx::Float32, ry::Float32, rz::Float32,
)::Nothing
    cx = cos(rx); sx = sin(rx)
    cy = cos(ry); sy = sin(ry)
    cz = cos(rz); sz = sin(rz)
    # R = Ry * Rx * Rz (column-major)
    @inbounds begin
        out[off]             = cy * cz + sy * sx * sz
        out[off + Int32(1)]  = cx * sz
        out[off + Int32(2)]  = -sy * cz + cy * sx * sz
        out[off + Int32(3)]  = 0.0f0
        out[off + Int32(4)]  = -cy * sz + sy * sx * cz
        out[off + Int32(5)]  = cx * cz
        out[off + Int32(6)]  = sy * sz + cy * sx * cz
        out[off + Int32(7)]  = 0.0f0
        out[off + Int32(8)]  = sy * cx
        out[off + Int32(9)]  = -sx
        out[off + Int32(10)] = cy * cx
        out[off + Int32(11)] = 0.0f0
        out[off + Int32(12)] = tx
        out[off + Int32(13)] = ty
        out[off + Int32(14)] = tz
        out[off + Int32(15)] = 1.0f0
    end
    return nothing
end

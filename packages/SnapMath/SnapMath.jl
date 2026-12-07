# SnapMath.jl - Pure-Julia WasmGC-safe 3D math, raycasting, and AABB collision primitives
# Zero allocations, strictly Float64/Int32 typed for WasmTarget.jl codegen.

@inline function snap_clamp(x::Float64, lo::Float64, hi::Float64)::Float64
    return x < lo ? lo : (x > hi ? hi : x)
end

@inline function snap_lerp(a::Float64, b::Float64, t::Float64)::Float64
    return a + (b - a) * t
end

@inline function snap_abs(x::Float64)::Float64
    return x < 0.0 ? -x : x
end

@inline function snap_wrap_angle(a::Float64)::Float64
    twopi = 6.283185307179586
    pi_v = 3.141592653589793
    while a > pi_v
        a -= twopi
    end
    while a < -pi_v
        a += twopi
    end
    return a
end

# Deterministic fast LCG PRNG (WasmGC-safe, zero allocations)
@inline function snap_rand01(seed::Int32)::Tuple{Float64, Int32}
    # 32-bit Park-Miller / LCG in Int64 to avoid overflow UB
    s64 = (Int64(seed) * Int64(1664525) + Int64(1013904223)) & Int64(0x7fffffff)
    if s64 == Int64(0)
        s64 = Int64(1234567)
    end
    u = Float64(s64) / 2147483647.0
    return (u, Int32(s64))
end

# Ray-AABB slab intersection returning hit distance t >= 0.0, or -1.0 if no hit within [0, max_t]
@inline function ray_aabb_t(
    ox::Float64, oy::Float64, oz::Float64,
    dx::Float64, dy::Float64, dz::Float64,
    cx::Float64, cy::Float64, cz::Float64,
    hx::Float64, hy::Float64, hz::Float64,
    max_t::Float64,
)::Float64
    tmin = 0.0
    tmax = max_t

    # X slab
    minx = cx - hx
    maxx = cx + hx
    if snap_abs(dx) < 1.0e-9
        if ox < minx || ox > maxx
            return -1.0
        end
    else
        inv = 1.0 / dx
        t1 = (minx - ox) * inv
        t2 = (maxx - ox) * inv
        if t1 > t2
            tmp = t1; t1 = t2; t2 = tmp
        end
        if t1 > tmin; tmin = t1; end
        if t2 < tmax; tmax = t2; end
        if tmin > tmax; return -1.0; end
    end

    # Y slab
    miny = cy - hy
    maxy = cy + hy
    if snap_abs(dy) < 1.0e-9
        if oy < miny || oy > maxy
            return -1.0
        end
    else
        inv = 1.0 / dy
        t1 = (miny - oy) * inv
        t2 = (maxy - oy) * inv
        if t1 > t2
            tmp = t1; t1 = t2; t2 = tmp
        end
        if t1 > tmin; tmin = t1; end
        if t2 < tmax; tmax = t2; end
        if tmin > tmax; return -1.0; end
    end

    # Z slab
    minz = cz - hz
    maxz = cz + hz
    if snap_abs(dz) < 1.0e-9
        if oz < minz || oz > maxz
            return -1.0
        end
    else
        inv = 1.0 / dz
        t1 = (minz - oz) * inv
        t2 = (maxz - oz) * inv
        if t1 > t2
            tmp = t1; t1 = t2; t2 = tmp
        end
        if t1 > tmin; tmin = t1; end
        if t2 < tmax; tmax = t2; end
        if tmin > tmax; return -1.0; end
    end

    return tmin >= 0.0 ? tmin : -1.0
end

# Capsule-like vertical box vs AABB overlap test
@inline function aabb_overlap(
    ax::Float64, ay_min::Float64, ay_max::Float64, az::Float64, ar::Float64,
    cx::Float64, cy::Float64, cz::Float64, hx::Float64, hy::Float64, hz::Float64,
)::Bool
    if (ax + ar) <= (cx - hx) || (ax - ar) >= (cx + hx)
        return false
    end
    if ay_max <= (cy - hy) || ay_min >= (cy + hy)
        return false
    end
    if (az + ar) <= (cz - hz) || (az - ar) >= (cz + hz)
        return false
    end
    return true
end

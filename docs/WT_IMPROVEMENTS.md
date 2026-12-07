# WasmTarget.jl & Therapy.jl Co-Design Improvement Tracker

Every time `play-snapshot` hits a compiler, ABI, or runtime limit in `WasmTarget.jl` or `Therapy.jl`, we document it here with a concrete reproducer and upstream fix plan.

## Active Improvement Queue

### 1. Bulk TypedArray / Linear-Memory Staging Buffer Bridge (High Priority)
- **Current Milestone 0 workaround**: `SnapSim` pushes per-frame camera, bot transforms, and tracer segments across scalar `ccall` imports (`snap_host.set_bot`, `snap_host.add_tracer`, etc.). For 6 bots + 16 tracers this is ~25 scalar host calls/frame (<0.05 ms), which is super fast for Milestone 0.
- **Next-stage bottleneck (Milestone 1–2)**: When streaming 500+ rigged skeletal bone matrices, 2,000+ particle instances, or dynamic vertex buffers from Julia WasmGC to WebGPU `queue.writeBuffer`, scalar `ccall` crossings will become a bottleneck.
- **Upstream `WasmTarget.jl` upgrade**: Add a zero-copy `WasmMemory` linear staging buffer view (`Ptr{Float32}` / `UnsafeWasmBuffer`) alongside WasmGC structs so Julia can fill a contiguous `Float32` frame buffer in WASM linear memory and pass `(byteOffset, byteLength)` straight to `device.queue.writeBuffer(gpuBuf, 0, wasmMemory.buffer, offset, len)` in a single host call.

### 2. Native `Float32` Math Intrinsics & `f32` Codegen Audit (High Priority)
- **Current Milestone 0 workaround**: Using `Float64` throughout `SnapMath`/`SnapSim` guarantees rock-solid `WasmTarget.jl` lowering.
- **Upstream `WasmTarget.jl` upgrade**: Verify and expand `Float32` trig/sqrt/abs/min/max lowering so GPU-bound transform matrices and quaternion skinning can stay 32-bit end-to-end (cutting staging bandwidth in half).

### 3. Binary Asset / `.glb` Preload & Streaming Hook in `Therapy.jl` (Medium Priority)
- **Need (Milestone 1)**: Clean integration for serving/caching `.glb` meshes and PBR textures from `assets/` with integrity hashing and automatic `base_path` rewriting in both `dev` and `build` modes.

### 4. `SIMD` (`v128`) Vectorized Raycast / Frustum Culling in `WasmTarget.jl` (Medium Priority)
- **Need (Milestone 2)**: 4-wide `f32x4` BVH ray-AABB slab intersection for complex Forma-generated map geometry and 18-bot Ground War matches.

### 5. WebSockets / WebTransport Typed Binary Codec in `WasmTarget.jl` (Milestone 3)
- **Need**: Snapshot delta compression and client-side prediction / server reconciliation in pure Julia for hosted multiplayer rooms on `play.snapshot.show`.

## Milestone 0 Live Measurements (2026-12-06)
- **Compiled Island (`PlayArena`)**: `319.5 KB` uncompressed WasmGC (`58.1s` cold compile, cached on disk afterward).
- **Live Browser Perf**: **`120 FPS`** WebGPU + **`0.00–0.20 ms`** Julia WasmGC tick (full 3D collision + 46-brush raycast + 6 bots + weapon physics + streaks).
- **Finding #0 (Immediate `WasmTarget.jl` Optimization Opportunity)**: `SnapMath` uses `sin`, `cos`, `atan(y, x)`, `asin`, and `exp` from `Base.Math`. Because `WasmTarget.jl` lowers Julia's pure-Julia IEEE-754 libm implementations into the WasmGC module, those transcendental functions account for most of the `319.5 KB` binary and `58s` cold compile time. Adding an optional WasmTarget fast-math / host-import math pass (or lightweight minimax trig intrinsics) can shrink game modules from ~320 KB down to <40 KB and cut cold compile time by >5x!

### 6. `Therapy.jl` Island Cache Key Should Hash `HostExtension` / Watched `packages/` Sources (High Priority — Caught in Milestone 1!)
- **Observed bug (2026-12-06)**: When modifying `packages/SnapSim/SnapSim.jl` or `packages/SnapWebGPU/SnapWebGPU.jl` (included by `app.jl` and injected via `HostExtension.phase2_exprs`), `Therapy.jl`'s `.therapy-cache/` `tier1` cache hash only checked `src/components/PlayArena.jl` + `Therapy` version, causing stale WasmGC binaries to load until `.therapy-cache/` was manually removed.
- **Upstream `Therapy.jl` fix**: Include a content hash of every `HostExtension`'s `phase2_exprs` (or declared `watch_files` / `packages/` tree) in the island cache key so ABI changes in pure-Julia engine packages always trigger fresh `WasmTarget.jl` compilation automatically.

### 7. `Therapy.jl` SSR World-Age Closure Safety in `@island` (Medium Priority — Caught in Milestone 1!)
- **Observed bug (2026-12-06)**: Returning an anonymous closure `() -> string(ready())` inside an `@island` while hot-reloading or adding top-level helpers in the same file triggered `MethodError (... method too new to be called from this world context)` during SSR `render_html!`. Passing the `SignalGetter` directly (`Span(:class => "sr-only", ready)`) avoids world-age mismatch cleanly.

## Milestone 1 Live Measurements (2026-12-06)
- **Compiled Island (`PlayArena`)**: `333.9 KB` uncompressed WasmGC (`67.5s` cold compile, `tier1` cached afterward).
- **Live Browser Perf**: **`120 FPS`** WebGPU + **`0.00–0.10 ms`** Julia WasmGC tick (full IW4 movement, 3 stances, Perks 1/2/3, 6 bots, match timer, medals).

## Milestones 4 & 5 (+ Tactical Bots & Visual Killstreaks) Live Measurements (2026-12-06)
- **Compiled Island (`PlayArena`)**: `367.4 KB` uncompressed WasmGC (`62.8s` cold compile with full 96-brush 12-zone Oil-Yard, real IW4 ladder physics, 3-zone hitboxes, Marvel4 gunplay, gunfire-aware IW4x tactical bots).
- **WebGPU Asset Pipeline**: 6 headless-Blender 5.3.0 `.snapmesh` binary assets (`m4_carbine`, `interceptor_408`, `ump45_smg`, `operator_torso`, `operator_leg`, `oilyard_props`, total ~23,800 triangles) rendered across 3 GPU passes (2048×2048 PCF shadow map + PBR world + depth-cleared viewmodel) via a single 6 KB dynamic-offset uniform buffer upload per frame — **`gpuErrors: []`**.
- **Finding #8 (`Therapy.jl` Tier-1 Cache vs `HostExtension` Sources)**: `Therapy.jl`'s island cache key hashes only the WasmGC-relevant AST of `@island` (signal/effect bodies), NOT external `packages/` files included by `app.jl` or pure HTML attributes. Hashing `HostExtension` source files (or declaring `watch_files` in `register_host_extension!`) plus making HMR re-include watched packages will make pure-Julia engine iteration completely seamless without manual restarts.

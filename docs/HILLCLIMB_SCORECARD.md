# play.snapshot Overnight Adversarial Hillclimb Scorecard (PURE-JULIA MANDATE)

Persistent round-by-round evaluation ledger across `play-snapshot`, `Therapy.jl`, and `WasmTarget.jl`.

## Non-Negotiable Core Mandate: ZERO JS-Game Disguise
`play.snapshot.show` MUST be a **genuine Pure-Julia WasmGC + Therapy.jl + WebGPU engine**, NEVER a JavaScript game disguised as Julia:
- **100% Pure Julia (compiled via `WasmTarget.jl` + reactive `Therapy.jl`)** owns simulation, physics, AI, 4x4 matrix math, camera springs, particles, viewmodel/bot/killstreak kinematics, zero-copy GPU staging buffer packing, radar projection, HUD math/timers, raw input scaling, and UI/menu/loadout/options/multiplayer state.
- **External GPU Shaders (`.wgsl` files)**: WGSL shaders live in `static/shaders/*.wgsl`, not inline JS strings.
- **Thin Irreducible Browser FFI Shim ONLY (`<= 600` LOC JS, target `<= 550`)**: WebGPU setup/submit from `wasmEx.memory.buffer`, raw input forwarding, thin WebAudio synth primitive, thin Canvas2D radar blitter, and WebSocket binary transport bridge.

## Non-Negotiable Exit Targets (All Must Pass in the Same Final Round)
- **WasmTarget.jl**: `>= 8.0 / 10`
- **Therapy.jl**: `>= 8.0 / 10`
- **play.snapshot.show** (`>= 9.0 / 10` in EVERY sub-category):
  1. Graphics, Blender Organic Realism, Lighting & Shadows (`>= 9.0`)
  2. Classic MW2 Physics, Movement Fluidity, Gunplay & Game Feel (`>= 9.0`)
  3. Maps, Verticality, Sightlines, Smart Bots & Real Multiplayer (`>= 9.0`)
  4. UI/UX, Minimalist snapshot.show x Classic MW2 Cohesion & Zero AI Slop (`>= 9.0`)
  5. Performance & Stability (120 FPS target, fast load, zero gpuErrors, zero console errors) (`>= 9.0`)
  6. Pure-Julia WasmGC & Therapy.jl Architecture Authenticity (Zero JS-Game Disguise) (`>= 9.0`)

## Score History

| Round | WasmTarget.jl | Therapy.jl | Graphics | Physics & Gunplay | Maps, Bots & MP | UI/UX & Brand | Perf & Stability | Pure-Julia Authenticity | JS Shim LOC | Status |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **Round 0 (Baseline)** | 6.5 | 5.8 | 4.4 | 4.6 | 3.4 | 5.4 | 6.2 | 2.5 | ~2,920 (incl. WGSL) | Baseline audited; Pure-Julia Gate #6 locked |
| **Round 1 (Verified)** | **8.1** (PASS) | 7.7 | 5.2 | 6.4 | 4.8 | 7.2 | 6.8 | 6.7 | 1,020 (933 nbnc) | Major leap; 1/8 gates cleared; Round 2 hillclimb launched |

---

## Round 1 Adversarial Audit Summary (5 Independent Reviewers)
- **WasmTarget.jl (8.1 / 10, PASS, Soundness PASS)**: All Charter C0..C11 CLOSED. P1 polish for R2: `linear_mem_ensure!` signed `Int32` overflow + grow-failure handling + native lock; add `f64`/`i64`/`u16`/bulk `memory.fill`+`memory.copy`; tighten `layout_insert_*`/`get_appendix_block`/`pq_pop!`; docs/CHANGELOG.
- **Therapy.jl (7.7 / 10, Soundness PASS)**: 0.3 shy of 8.0. P1 fixes for R2: `find_static_mount` unlocked rebuild race on duplicate mountpaths; `WSConnection.send_lock` for concurrent writes; `subscribe` vs disconnect race; RFC 9110 strong `If-Range` + `length(body)` Content-Length; non-blocking broadcast + max binary frame cap; `_io.bindExports?.(ex)` ergonomic hook for linear-memory islands; Julia 1.12 world-age warning + `MethodError`-only catch.
- **Graphics & Perf (5.2 / 6.8)**: P0 shadow self-shadowing regression (cut `normalOff`/`depthBias`/`bias` too far, darkening inner arena 42% and erasing cast shadows); P0 glowing white ghost hit-flash (`matId=20` on hit); P0 missing 4x MSAA (wire/fence aliasing); P1 flare stack "yellow egg on a stick", cloth texture on weapon polymer/chassis, faceted clay dunes & flat gray sky, tower base tiling & hazard ceiling leak; P1 GPU-bound 55 FPS (20+ ACES/bloom fetches inside FXAA loop, 4-octave `fbm2`, 16.7 MB uncompressed assets).
- **Physics/Gunplay & Maps/Bots/MP (6.4 / 4.8)**: P0 zero real WebSocket multiplayer (fake offline lobby, frozen `0:10`, dead `VOTE TO SKIP`); P0 single map & single mode; P0 missing MW2 combat toolkit (secondary weapon slot + class integrity, melee knife, frag/stun grenades, bullet penetration, hit flinch, 7-kill Harrier, Final Killcam); P0 bugs (`4 · STRIKE` vs `5 · STRIKE`, sprint-while-reloading, dead `button_layout`/vibration, UAV sweep world-X vs rotated-radar-X desync, obstructed initial spawn sightline, missing pier/leg/pallet/exhaust colliders & coarse tanker hull, no player-vs-bot collision); P1 Floyd-Warshall next-hop bot pathfinding + FOV cone + footstep hearing (Ninja) + bot weapon diversity + airstrike cover seeking.
- **UI/UX & Anti-Slop (7.2)**: P0 always-on `.mw2-backdrop` darkening live gameplay (missing `opacity: 0` default); P0 dead `VOTE TO SKIP` / duplicate `PRIVATE MATCH` / frozen `0:10` / dead Options toggles; P0 always-on dev FPS pill in gameplay (move to Options toggle, default OFF); P0 dead keyboard nav on Pause & Create-a-Class; P1 authentic tapered Mil-Dot sniper scope, Choose Class loadout preview card, Pause controls/scoreboard card, Victory scoreboard, `has-gamepad` wiring, team/self tinted killfeed, `< 820px` responsive polish. (All 37 repo doc/tool em-dashes scrubbed to strict 0.)
- **Pure-Julia Authenticity (6.7)**: 735.87 KiB compiled WasmGC running at 0.09ms/frame, zero JS physics/matrix math/WGSL. Still 1,020 LOC JS (933 nbnc) because `PlayArena.jl` uses dummy signal while JS runs `syncUI`, `syncHUD` math/timers, hardcoded copy tables, divergent input scaling, and 13 verbose WebGPU pipeline blocks. R2 target: genuine `Therapy.jl` reactive signals + Julia-packed HUD/input/cube/audio params -> **JS shim <= 550 LOC**.

# play.snapshot Overnight Adversarial Hillclimb Scorecard (PURE-JULIA MANDATE)

Persistent round-by-round evaluation ledger across `play-snapshot`, `Therapy.jl`, and `WasmTarget.jl`.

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
| **Round 1 (Verified)** | **8.1** | 7.7 | 5.2 | 6.4 | 4.8 | 7.2 | 6.8 | 6.7 | 1,020 (933 nbnc) | 1/8 gates cleared; pure-Julia SnapEngine landed |
| **Round 2 (Verified)** | **9.0** (PASS) | 7.8 | 6.3 | 7.1 | 6.7 | 7.9 | 7.4 | 7.6 | 505 raw / ~925 fmt | WasmTarget 9.0 PASS; 3 maps + 4x MSAA + real WS MP live; Round 3 precision pass launched |

---

## Round 2 Adversarial Audit Findings (Exact Round 3 Action Plan)
1. **Therapy.jl (7.8 -> 8.8+ PASS)**: Fix 1-line `var` closure recursion bug in `src/Compiler/WasmRuntime.jl:48` (`bindExports` composition with >= 3 extensions -> use array `_bxs=[]`) + Node 3-extension execution test + `_mount!` synced-len guard in `StaticFiles.jl:722`.
2. **Graphics & Realism (6.3 -> 9.0+)**:
   - Restore crisp sunlit-to-shadow contrast on Oil Yard & Boneyard (brighten sand/concrete base albedo + `sunCol`, soften baked open-ground BVH AO, tighten shadow bias/PCF so barrels/crates/operators/nacelles/forklift cast crisp shadows matching Concourse `6.33x` contrast!).
   - Fix opaque black `MAT_GLASS` walls inside M4A1 & UMP-45 reflex optics (open optic window with crisp floating holographic reticle, zero opaque glass slab!).
   - Fix Concourse architectural materials (clean painted/brushed laminate `MAT_ARCH = 17`: NO rusted corrugated shipping-container `MAT_BLUE` on airport beams or pockmarked concrete on check-in desks; smooth 24-segment skylight arches!).
   - Upgrade Boneyard props (detailed industrial forklift with cab/mast/forks/tires, turbine nacelles with spinner cones & fan blades, curved ribbed central fuselage, hangar doorway lintels/frames) and break `layer_0` sand-ripple tiling via dual-scale rotated stochastic blending in `world_pbr.wgsl`!
   - Replace solid sphere smoke stack on Oil Yard flare with soft alpha-blended volumetric smoke wisps, thin crisp bullet tracers, fix spawn red-sky damage vignette bleed!
3. **Physics, Gunplay, Maps, Bots & Real Multiplayer (7.1 / 6.7 -> 9.0+)**:
   - Fix class loadout integrity: `Digit1` = Primary, `Digit2` = Secondary (Desert Eagle .50 AE), `KeyQ`/wheel = Primary<->Secondary toggle, `Digit4/5/6` = UAV/Strike/Harrier (zero collision!), clear `keys` on `blur` & screen transitions!
   - Fix ALL 9 scrambled `MEM_HDR` audio/hitmarker offsets (`ev_reload`, `ev_footstep`, `ev_bot_shot`, `ev_frag_boom`, `ev_stun_boom`, `ev_melee`, `ev_harrier_shot`, `ev_wallbang`, kill hitmarker `HDR[7] >= 3`) + add automated Julia-vs-JS offset parity test!
   - Real MP polish: 100ms smooth linear interpolation + yaw shortest-arc lerp for remote players, compact 1..7 remote mapping supporting all 8 human slots, remote kill credit/callsigns/killfeed/scoreboard/hurt-dir/flinch on `0x11`, and live 2-client combat verification + screenshot!
   - Restore structural `MAT_PROP` landmarks (fuselage, nacelles, stairs, jetbridge) to Concourse & Boneyard minimaps!
   - Upgrade Final Killcam to smoothly interpolate slow-mo poses + track killer POV & `bot_alive`!
4. **UI/UX & Anti-Slop (7.9 -> 9.2+)**:
   - Fix dead HUD selectors (`data-snap-hurt-arc`, `data-snap-crosshair`/`data-xh`, `.scope-breath` visibility + `.is-holding`).
   - Fix clipped Lobby map blueprint wrapper (`.map-thumb > [data-map-bp] { width: 100%; height: 100%; }`), Choose Class ArrowUp/Down preview sync, Create-a-Class real preset tabs & non-destructive keyboard focus, live human roster/calling card + plural grammar (`"2 humans in room"`), remove duplicate `LEAVE LOBBY`/`BACK` & hide `VOTE TO SKIP` in Private Match, add `36px` left padding on `.mw2-opt-right`, and update Pause Controls legend dynamically for `TACTICAL` layout!
5. **Performance & Stability (7.4 -> 9.0+)**:
   - Delete static `"120 FPS"` HTML placeholder (`"-- FPS"` until measured!), add real WebGPU `timestamp-query` GPU pass timing (`gpuMs`) + CPU/RAF p50/p95/p99 telemetry (`window.__snapPerfStats`) proving true `> 120 FPS` GPU headroom (`gpuMs < 4.0ms` at 1440p 4x MSAA!), stagger runtime mipmap generation across frames to eliminate the 52 FPS startup dip, and respect native DPR cleanly.
6. **Pure-Julia Authenticity (7.6 -> 9.2+)**:
   - Wire `PlayArena.jl` Therapy.jl signals to **real reactive DOM bindings** (reactive text/visibility/attributes!) so `syncUI()` is genuinely replaced/minimal, pack `ui.sb_scores[1..7]` (kill JS `k * 50`), wire Julia `UI_ACT_MENU_NAV (28)` / `UI_ACT_MENU_FOCUS (29)` (kill DOM `items.findIndex`), move private-room step math + killstreak table + killfeed ring + `WSFX` + mesh tables + screen-key routing into Julia, and format `_snap_runtime_js()` cleanly (NO horizontal semicolon-crushing; genuinely `<= 550` formatted NBNC LOC / `<= 28 KB`!).

---

## Round 3 (2026-12-07)

| Gate | Exit Target | R1 | R2 | R3 | Status |
|---|---|---|---|---|---|
| `WasmTarget.jl` | >= 8.0 | 6.0 | 9.0 | **9.2** | **PASS** |
| `Therapy.jl` | >= 8.0 | 7.5 | 7.8 | **6.8** | FAIL |
| 1. Graphics, Lighting, Shadows & Blender Fidelity | >= 9.0 | 3.0 | 6.3 | **5.4** | FAIL |
| 2. Classic MW2 Physics, Movement, Gunplay & Game Feel | >= 9.0 | 4.0 | 7.1 | **8.3** | FAIL |
| 3. Maps, Verticality, Sightlines, Smart Bots & Multiplayer | >= 9.0 | 3.5 | 6.7 | **6.8** | FAIL |
| 4. UI/UX, `snapshot.show` x MW2 Cohesion & Zero AI Slop | >= 9.0 | 5.0 | 7.9 | **7.8** | FAIL |
| 5. Performance & Stability (120 FPS, 0 errors) | >= 9.0 | 5.5 | 7.4 | **8.3** | FAIL |
| 6. Pure-Julia WasmGC & Therapy.jl Architecture Authenticity | >= 9.0 | 6.0 | 7.6 | **7.6** | FAIL |

### Round 3 Verified Telemetry & Key Findings
- **Runtime**: `0` console errors, `0` GPU errors, `0` p2 console errors, `0` em-dashes, `<title>play.snapshot</title>`, `497 KB` `:Os` Wasm with all 8 `snap_*` exports, `0.06-0.12 ms` Julia WasmGC sim, `3.80-5.27 ms` WebGPU GPU time (`hasTimestampQuery: true`).
- **Round 4 Priority Targets**:
  - `Therapy.jl`: Fix 4 P1s (`_resolve_host_extension_reload_module` skipping default `Therapy` closures, `compiler_lock` TOCTOU around `stale_host_ext_files`, `WasmRuntime.jl` attached+returned `bindExports`, `StaticFiles.jl` first-mount-wins precedence).
  - Graphics: Ground Oil Yard hazard pier, valve stems, tower brace gussets; connect Concourse roof columns + add skylight glass/signage/terrazzo; fix Deagle chrome blowout (`MAT_STEEL` + 4-band IBL) and wrist watch slab; remove floating blue shoulder cubes + athletic operator silhouette; short muzzle-origin tracers; subtle low-HP crimson vignette; organic wind-rippled Domination flags.
  - Physics/Maps/MP: Sync `player_team`, immediate `ws.onmessage` UI refresh, differentiated spawns, Concourse roof collider, 30-wp safe spawns, stance/shot-latch/remote combat sync, UMP 32-round mag & real `reload_dur`, empty-mag auto-reload, hipfire movement bloom.
  - UI/UX/Perf/Pure-Julia: Single `--xh-gap` crosshair, `.kf-hostile` killfeed, Domination `.dom-cap-bar`, dark self roster contrast, 8-slot roster, Custom Class 1-3 in Choose Class, single MSAA resolve, cached GPU views & DOM refs, dominant-axis triplanar fast path, `visibilitychange` rAF guard, trim `_snap_runtime_js()` to `<= 550 NBNC LOC` with zero `innerHTML` builders.

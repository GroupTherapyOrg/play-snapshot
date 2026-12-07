# play.snapshot.show

![play.snapshot.show title screen over Oil Yard](docs/screenshots/title_oilyard.jpg)

A browser first-person shooter written in Julia, compiled ahead of time to WebAssembly with garbage collection (WasmGC), and rendered on the browser graphics card through WebGPU. Built with [Therapy.jl](https://github.com/GroupTherapyOrg/Therapy.jl) and [WasmTarget.jl](https://github.com/GroupTherapyOrg/WasmTarget.jl).

## The Short Version (and the Asterisk)

**What this project is.** `play.snapshot.show` is an arcade arena shooter modeled after classic 2009 console shooters, running directly in a browser tab with no download installer and no third-party game engine. Movement physics, four weapons, three arenas, waypoint bots, killstreaks, custom loadouts, camera math, instanced scene packing, radar projection, keybind routing, and procedural audio command planning are written in Julia and compiled into a single WebAssembly module (`playarena.wasm`, 563 KB raw and 92 KB compressed with gzip). A Julia WebSocket server handles room codes, 20 Hz binary state snapshots, and server-side hit validation for live multiplayer matches.

**The asterisk up front.** WebAssembly modules inside a browser cannot yet call WebGPU, Web Audio, Pointer Lock, the Gamepad API, or WebSockets directly without a JavaScript layer. A dedicated browser bridge in [`packages/SnapWebGPU/SnapWebGPU.jl`](packages/SnapWebGPU/SnapWebGPU.jl) still runs in JavaScript to upload linear-memory instance buffers to the graphics card, play synthesized Web Audio sounds, forward mouse, keyboard, and controller inputs, and relay binary socket frames. Gameplay rules, physics, rendering math, and HUD state stay in compiled Julia rather than JavaScript.

## Why Build a Browser Shooter in Julia

Synthetic table benchmarks and counter widgets only test a small corner of a compiler. In [Therapy.jl](https://github.com/GroupTherapyOrg/Therapy.jl) and [WasmTarget.jl](https://github.com/GroupTherapyOrg/WasmTarget.jl), we wanted a real workload that exercises flat numeric loops, shared linear memory, struct layouts, fine-grained reactive DOM updates, and binary WebSocket traffic under a strict 120-frame-per-second budget.

A fast arcade shooter puts every piece of that stack under pressure at once. Raycast hit detection, swept sliding collision across stairs and ramps, articulated character transforms, and a 45-signal heads-up display (HUD) expose compiler edge cases immediately. Every compiler fix and framework improvement discovered while building this game landed directly back in `WasmTarget.jl` and `Therapy.jl` (tracked in [`docs/WT_IMPROVEMENTS.md`](docs/WT_IMPROVEMENTS.md)).

## Visual Showcase

Every screenshot below comes directly from headless Chrome running the live WebGPU renderer (`4x` multisample anti-aliasing, high-dynamic-range tone mapping with bloom, directional sun shadows, and physically based material arrays) with no edits after capture.

| Aim Down Sights & Muzzle Flash (`M4A1`) | Oil Yard Combat & `[H]` Controls Overlay |
| :---: | :---: |
| ![M4A1 red-dot ADS with muzzle flash and controls](docs/screenshots/ads_fire_controls.jpg) | ![Oil Yard hip-fire HUD with minimap and controls](docs/screenshots/oilyard_controls_hud.jpg) |
| Right-click (hold) or `F` (toggle) snaps into red-dot sights with high-dynamic-range muzzle flash, ejected brass casings, and recoil recovery. | Classic compact desert oil yard with central tower verticality, rotating Julia-projected minimap, and a toggleable `[H]` controls card. |

| Live Two-Client WebSocket Multiplayer | Sniper Scope (`Interceptor .408`) |
| :---: | :---: |
| ![Live two-client multiplayer killfeed and hitmarker](docs/screenshots/mp_first_blood.jpg) | ![Interceptor .408 4x Mil-Dot sniper scope](docs/screenshots/sniper_scope_steady.jpg) |
| Server-authoritative Julia rooms broadcast 20 Hz binary snapshots, confirm hits with red kill hitmarkers, and drive the live killfeed and score popups. | 4x Mil-Dot optic with dynamic scope sway, `SHIFT` breath hold (`STEADY [SHIFT]`), and fast bolt-action quickscoping. |

| Concourse (Indoor Terminal) | Boneyard (Golden-Hour Hangar) |
| :---: | :---: |
| ![Concourse indoor airport terminal arena](docs/screenshots/concourse_terminal.jpg) | ![Boneyard fuselage and hangar arena](docs/screenshots/boneyard_hangar.jpg) |
| Indoor airport concourse with angled skylights, backlit departure boards, check-in counters, and multi-lane mezzanine sightlines. | Sunlit aircraft graveyard built around a gutted fuselage, jet turbines, industrial forklift, and rusted hangar flanks. |

### Create a Class & Loadouts

![Create a Class loadout builder](docs/screenshots/create_a_class.jpg)

Three editable class slots pair a primary weapon (`M4A1` carbine, `Interceptor .408` sniper, or `UMP-45` submachine gun), a `Desert Eagle .50` sidearm, lethal and tactical grenades, and three perk tiers (`Sleight of Hand`, `Stopping Power`, `Marathon`, and alternates) wired straight into the compiled simulation state.

## How the Pieces Fit Together

**Pure-Julia simulation (`SnapMath` and `SnapSim`).** `packages/SnapMath/SnapMath.jl` (125 lines) handles 3D vector math, ray-box slab intersection, and swept bounding-box collision. `packages/SnapSim/` (6,448 lines) runs the fixed-timestep movement physics (walking, sprinting, crouching, going prone, mantling, and ladder climbing), weapon handling and ballistic hit registration, three full arenas (`Oil Yard`, `Concourse`, and `Boneyard`), tactical bots with waypoint patrol graphs and line-of-sight checks, killstreaks (3-kill UAV radar, 5-kill Predator precision strike, and 7-kill Overwatch chopper), and match rules for Free-For-All, Team Deathmatch, and Domination.

**Pure-Julia rendering math and binary wire layer (`SnapEngine`).** `packages/SnapEngine/` (5,024 lines) computes camera projection matrices, builds instanced world and articulated operator transforms, packs WebGPU uniform buffers straight into shared WebAssembly linear memory, projects minimap blips, plans procedural audio events, routes keybind actions, and encodes binary multiplayer packets. Because everything runs inside the same compiled WasmGC module, frame updates pass raw float buffers to the graphics card without per-frame JavaScript object allocations.

**Reactive HUD and menus (`Therapy.jl`).** `src/components/PlayArena.jl` (1,293 lines) defines the title screen, arena lobby, Create a Class editor, tactical HUD, scoreboard, killfeed, final killcam banner, and toggleable `[H]` controls overlay as a single `Therapy.jl` `@island`. Forty-five fine-grained signals update only the exact text nodes and CSS classes that change, keeping DOM work minimal during firefights.

**Server-authoritative multiplayer (`src/Multiplayer.jl`).** `src/Multiplayer.jl` (1,409 lines) runs WebSocket rooms directly inside the Julia server. Clients join by room code, stream compact binary input packets, and receive 20 Hz world snapshots with lag-compensated hit checks so remote duels stay consistent across browsers.

**Clean-room Blender 5.3 assets (`tools/blender/`).** Headless Blender scripts generate 12 custom `.snapmesh` 3D assets (weapons, articulated operator limbs, and arena geometry) along with 22 physically based (PBR) albedo and normal textures across 11 material layers. No copyrighted models, textures, maps, or audio files live in this repository.

**The browser hardware boundary (`SnapWebGPU`).** `packages/SnapWebGPU/SnapWebGPU.jl` (1,604 lines) registers a `Therapy.HostExtension` that bridges compiled linear memory to browser hardware APIs. The bridge compiles three WGSL shaders (`static/shaders/world_pbr.wgsl`, `static/shaders/post_bloom.wgsl`, and `static/shaders/mipmap.wgsl`), plays planned sound events through Web Audio oscillators and filtered noise buffers, polls Pointer Lock mouse deltas and standard Xbox or PlayStation controllers, and forwards binary WebSocket messages.

## Controls

Press **`H`** at any time during a match to toggle the in-game controls card. Standard Xbox and PlayStation controllers work automatically with stick deadzones, exponential look curves, and aim-assist slowdown.

| Action | Key / Mouse |
| :--- | :--- |
| Aim Down Sights (ADS) | `Right-Click` (hold) or `F` (toggle) |
| Fire Weapon | `Left-Click` |
| Move | `W` `A` `S` `D` |
| Sprint / Steady Sniper Scope | `SHIFT` |
| Jump / Mantle | `SPACE` |
| Crouch / Prone | `C` / `CTRL` |
| Melee / Reload | `V` / `R` |
| Swap Weapon | `1` / `2` / `Q` |
| Frag / Stun Grenade | `G` / `E` |
| Call Killstreaks | `4` / `5` / `6` |
| Scoreboard / Pause | `TAB` / `P` |
| Toggle Controls Overlay | `H` |

## Honest Limits

**Browser requirements.** Rendering uses WebGPU and WasmGC, which work in current Chrome, Edge, and Safari releases with WebGPU support. Older browsers without WebGPU cannot run the 3D shader pipeline.

**JavaScript host bridge.** Roughly 1,600 lines of host glue remain inside `SnapWebGPU` to talk to WebGPU, Web Audio, Pointer Lock, Gamepad, and WebSockets. Until browsers expose direct WebAssembly bindings for those APIs, that thin hardware bridge stays in JavaScript.

**Active testbed.** This repository is an open engineering testbed built to push `WasmTarget.jl` and `Therapy.jl` hard under real-time workloads. Expect map geometry, shader passes, and netcode to keep evolving alongside the compiler.

## Repository Layout

```text
play-snapshot/
├── app.jl                         # Therapy.jl server and static build entry point
├── packages/
│   ├── SnapMath/SnapMath.jl       # Pure-Julia 3D math, raycasting, and swept collision
│   ├── SnapSim/                   # Pure-Julia FPS physics, weapons, maps, bots, streaks
│   ├── SnapEngine/                # Pure-Julia camera, matrices, audio planner, radar, netcode
│   └── SnapWebGPU/SnapWebGPU.jl   # Browser WebGPU, Web Audio, input, and socket bridge
├── src/
│   ├── components/PlayArena.jl    # 45-signal Therapy.jl HUD, lobby, and Create a Class island
│   ├── Multiplayer.jl             # Server-authoritative Julia WebSocket rooms (20 Hz binary)
│   └── routes/index.jl            # Entry route
├── static/
│   ├── shaders/                   # WGSL PBR world, bloom post-process, and mipmap shaders
│   └── assets/                    # 12 Blender .snapmesh files and 22 PBR albedo/normal maps
├── tools/blender/                 # Headless Blender 5.3 clean-room asset generation scripts
├── docs/
│   ├── screenshots/               # Unedited Chrome WebGPU showcase screenshots
│   └── WT_IMPROVEMENTS.md         # Compiler and framework co-design log
└── test/                          # Native Julia unit tests and Node WasmGC FFI verification
```

## Quick Start

Install dependencies, run the native and compiled WebAssembly test suite, and start the local server on port `8080`:

```bash
julia --project=. -e 'using Pkg' -e 'Pkg.instantiate()'
julia --project=. test/runtests.jl
julia --project=. app.jl dev --port 8080
```

Open `http://127.0.0.1:8080/` in a WebGPU-capable browser, click anywhere on the title screen to enter the lobby, and press **START MATCH** (or join a shared room code in **PRIVATE MATCH**).

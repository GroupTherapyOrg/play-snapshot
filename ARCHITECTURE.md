# Architecture — play.snapshot.show

## Full-Ownership Stack
`play-snapshot` owns the entire runtime inside one monorepo so simulation, rendering, input, audio, and procedural 3D assets evolve in lockstep without external engine lock-in:

1. **`SnapMath` (Pure Julia → WasmGC)**
   - Type-stable `Float64`/`Int32` 3D math, ray-AABB slab intersection (`ray_aabb_t`), ray-box hitboxes, and swept AABB sliding collision.
2. **`SnapSim` (Pure Julia → WasmGC)**
   - Fixed-timestep-clamped FPS movement tuned to classic 2009 arcade pacing (walk/sprint/crouch/ADS speed curves, jump arc, eye-height smoothing, recoil kick/recovery).
   - Clean-room 3-lane compact arena (`YARD-09`) encoded as typed AABB brushes with material tags.
   - Weapon state machine (`M4-09 Carbine`, `INT-338 Bolt`, `UMP-45 Compact`) with ADS snap interpolation, hipfire vs ADS spread, fire rate, reload, and instant hitreg.
   - 6 IW4x-style bots running natively inside WasmGC with 16-node waypoint patrol graphs, raycast LOS visibility checks, reaction timers, strafe-shooting, burst fire, health, and spawn selection.
   - Killstreaks (3-kill UAV radar, 5-kill Orbital Precision Strike), damage regeneration, killfeed events, and match scoreboards.
3. **`SnapWebGPU` (`Therapy.HostExtension` — Owned Browser GPU/Input/Audio Host)**
   - **WebGPU WGSL Renderer**: directional sun + hemisphere sky/ground lighting, procedural surface shaders (concrete, rusted steel, hazard trim, tactical steel, desert sand, brushed gunmetal), depth testing, atmospheric distance fog, dynamic instanced arena + articulated 3D bots + ADS-animated 3D weapon viewmodels + glowing tracers.
   - **Automatic WebGL2 Fallback**: identical 3D geometry & lighting pipeline when `navigator.gpu` is unavailable.
   - **KBM + Gamepad**: Pointer Lock mouse look + full Gamepad API (Xbox 360/Series/PS5 DualSense sticks, deadzones, exponential look curve, aim-assist slowdown, triggers, rumble).
   - **Procedural Web Audio**: real-time synthesized gunshots, hitmarker ticks, headshot dinks, reloads, footsteps, and killstreak audio — zero copyrighted audio assets.
4. **`tools/forma` (Milestone 1 — Headless Clean-Room 3D Assets)**
   - Programmatic generation of high-detail weapons, props, and 3-lane maps via `wrong-nebula/forma` + `Hullyeah` collision hulls + `BoneDry` rigged viewmodel/character animations exported to `.glb`.

## Clean-Room Legal Posture
- No Activision assets, FastFiles, BSPs, audio files, or decompiled proprietary source code are ever committed to this repository.
- Gameplay constants (movement feel, ADS timing, TTK curves, 3-lane sightline pacing) are original mathematical parameters.

# play.snapshot.show

**Pure-Julia WasmGC + WebGPU clean-room arcade arena FPS built with [Therapy.jl](https://github.com/GroupTherapyOrg/Therapy.jl) and [WasmTarget.jl](https://github.com/GroupTherapyOrg/WasmTarget.jl).**

## Vision
- **Zero-install browser FPS** running at `play.snapshot.show` at 60–120+ FPS via WebGPU and compiled Julia WasmGC.
- **Classic 2009 arcade FPS feel**: snappy ADS transitions, crisp hitmarkers, 3-lane compact sightline pacing, quickscoping, killstreaks, KBM + Xbox/PS5 controller aim assist, and tactical bots running 100% in Julia.
- **100% Clean-Room & Full Stack Ownership**: every simulation primitive, WebGPU renderer, audio synth, input handler, and Forma procedural 3D asset pipeline lives in this monorepo. Zero copyrighted assets, ripped maps, ripped audio, or third-party game engines.
- **Compiler Co-Design**: every engine milestone feeds directly back into `WasmTarget.jl` and `Therapy.jl` (tracked in [`docs/WT_IMPROVEMENTS.md`](docs/WT_IMPROVEMENTS.md)).

## Monorepo Layout
```
play-snapshot/
├── app.jl                       # Therapy.jl application entrypoint (dev / build / preview)
├── packages/
│   ├── SnapMath/SnapMath.jl     # Pure-Julia WasmGC 3D math, AABB collision & raycasting
│   ├── SnapSim/SnapSim.jl       # Pure-Julia FPS sim: movement, weapons, map, IW4x-style bots, streaks
│   └── SnapWebGPU/SnapWebGPU.jl # Owned WebGPU (WGSL) + WebGL2 fallback + Gamepad + WebAudio HostExtension
├── tools/forma/                 # Headless 3D weapon/map synthesis pipeline (Forma + Hullyeah + BoneDry)
├── assets/                      # Clean-room generated GLB meshes & PBR textures
├── src/                         # Therapy.jl routes & UI island components
├── static/                      # Styles, PWA manifest, icons
├── test/                        # Native Julia headless simulation tests
└── docs/WT_IMPROVEMENTS.md      # WasmTarget.jl & Therapy.jl compiler co-design tracker
```

## Quick Start
```bash
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. test/runtests.jl
julia --project=. app.jl dev --port 8080
```
Open `http://127.0.0.1:8080/` and click **DEPLOY** (or press **A / Start** on an Xbox or PlayStation controller).

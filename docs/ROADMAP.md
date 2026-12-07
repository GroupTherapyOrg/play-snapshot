# SNAPSHOT (`play.snapshot.show`) — Step-by-Step Master Roadmap

Clean-room, full-ownership, pure-Julia WasmGC + WebGPU browser arena FPS built to match 2009 IW4 / Xbox 360 feel, physics, sightlines, and flow — with 100% original **SNAPSHOT** branding, geometry, audio, and assets, feeding compiler and engine improvements directly back into `WasmTarget.jl` and `Therapy.jl`.

---

## Completed Foundation

### Milestone 0 — Live Monorepo + WebGPU + Julia WasmGC Skeleton (DONE)
- Full-ownership monorepo (`SnapMath`, `SnapSim`, `SnapWebGPU`, `Therapy.jl` HMR dev server).
- Live 120 FPS WebGPU viewport driven by `0.00–0.20 ms` pure-Julia WasmGC simulation.

### Milestone 1 — Authentic 2009 Xbox 360 UI/UX + Core IW4 Physics (DONE)
- Complete screen flow: `TITLE` -> `MAIN` -> `LOBBY` (10s countdown + beeps, 7-player roster, 4-bar ping, hoverable Calling Cards, Map Card) -> `CREATE A CLASS` (frosted inspection band, 5 mint stat bars, Perks 1/2/3) -> `OPTIONS` (strictly MW2 Xbox 360 defaults, zero FOV sliders) -> `CHOOSE CLASS` -> `PLAYING` -> `PAUSED` -> `VICTORY`.
- Authentic Xbox 360 HUD: frosted top-left square minimap, bottom-left `WINNING/TIED/LOSING` + star crest + match timer + slanted green/red score bars, bottom-right individual bullet ticks + reserve count + D-Pad circle, thin 4-tick crosshair, blood-splatter vignette, killstreak popups, medals.
- Core IW4 constants in `SnapSim.jl` (19/19 unit tests passing): `g_speed = 190 u/s`, `sprint = 1.5x`, `friction = 5.5`, `g_gravity = 800 u/s²`, `jump_height = 39 u`, 3 stances (Stand `60u` / Crouch `40u` / Prone `11u`), locked `cg_fov = 65` Hor+, Perks 1/2/3 functional in WasmGC.
- Pure **SNAPSHOT** branding across all screens.

---

## The Step-by-Step March Forward

Every milestone below is **self-contained, playable live on `http://127.0.0.1:8080/`, and visually verified** before moving to the next. No giant risky rewrites.

---

### Milestone 2 — WebGPU PBR Lighting, Real-Time 2048×2048 Shadow Maps & Desert Atmosphere (DONE)
**Goal:** Huge immediate leap in visual fidelity — transform flat-shaded boxes into sunlit, shadow-cast 2009 desert industrial rendering before we even swap in Blender meshes.

1. **Directional Sun 2048×2048 Depth Shadow Map (PCF 3×3 Soft Shadows)** in `packages/SnapWebGPU/SnapWebGPU.jl`:
   - Pass 1: Depth-only shadow pass from warm desert sun (`dir = normalize(0.55, 0.78, 0.32)`).
   - Pass 2: Main PBR forward pass sampling `textureSampleCompare` with slope-scaled bias so the tower, pipes, containers, bots, and walls cast crisp grounded shadows across the sand.
2. **Procedural High-Res PBR Texture Atlas (`albedo` + `normal` + `roughness/metallic` generated at boot on GPU/Canvas into `GPUTexture` 2D array)**:
   - Sun-baked desert sand ripples, weathered poured concrete slabs, corrugated rusted shipping-container steel, galvanized refinery girders, diamond-plate metal catwalks, yellow/black worn hazard trim, matte parkerized gunmetal, polymer grip stippling, desert MARPAT/tan tactical fabric.
3. **2009 Desert Skybox + Atmospheric Scattering & Color Grading**:
   - Procedural horizon-to-zenith warm ochre/pale-blue desert sky dome, blazing sun disk + subtle lens flare/glare, exponential dusty horizon fog, warm bounce hemisphere lighting (`sky` + `sand` bounce), ACES filmic tone mapping + subtle contrast/vignette matching 2009 desert maps.
4. **Dynamic Combat VFX**:
   - Real dynamic point light on muzzle flash (illuminates your gun & nearby walls for 45 ms!), volumetric tracer streaks, ejecting spinning brass shell casings, bullet impact dust puffs (sand/concrete) & metal sparks (steel/containers).

**Verification:** Live browser screenshot shows real PCF shadows cast by every structure, crisp normal-mapped industrial materials, warm desert sky/haze, muzzle lighting, and >=60–120 FPS WebGPU.

---

### Milestone 3 — Headless Blender 3D Pipeline + High-Detail First-Person Weapons & Gloved Hands (DONE)
**Goal:** Replace blocky box guns with real multi-part beveled 3D weapons modeled in headless Blender (`bpy`), exported to our compact binary `.snapmesh` format, and rendered in WebGPU with true IW4 ADS sight alignment.

1. **Headless Blender Asset Pipeline (`tools/blender/`)**:
   - Install headless Blender locally (`brew install --cask blender`).
   - Write clean, deterministic, 100% original `bpy` procedural modeling scripts + binary `.snapmesh` exporter (`pos[3]`, `norm[3]`, `uv[2]`, `color/ao[4]`, `matId`, `submeshId`, uint16/32 indices) with baked ambient occlusion & clean UV seams.
   - Serve compiled binaries cleanly from `static/assets/meshes/*.snapmesh`.
2. **Three High-Detail Clean-Room Viewmodels (`tools/blender/build_weapons.py`)**:
   - **M4 Carbine**: Fluted barrel + flash hider, Quad-rail RIS handguard with rail covers, A2 front sight post, upper/lower receiver with ejection port & dust cover, curved 30-round STANAG magazine, tactical pistol grip, collapsible stock, top Picatinny rail + **Red-Dot Reflex Optic** (beveled aluminum hood, subtle tinted glass lens, glowing crisp red dot aligned to screen center during ADS!).
   - **Interceptor .408 Bolt-Action Sniper**: Long free-floating fluted barrel + oversized slotted muzzle brake, angular monolithic receiver, detachable box magazine, folding bipod tucked under forend, skeletonized cheek-rest stock, **animated bolt handle**, and high-magnification **variable sniper scope** with lens turrets!
   - **UMP-45 SMG**: Compact shrouded barrel, polymer receiver with cooling slots, long straight vertical .45 magazine, iron sights + top rail, side-folding skeletal stock.
   - **First-Person Tactical Gloved Hands & Sleeves** gripping the pistol grip and forend/handguard cleanly in viewmodel space!
3. **WebGPU Skinned/Hierarchical Viewmodel Renderer + True IW4 Animations**:
   - Dedicated depth-cleared viewmodel pass (prevents gun clipping through walls, matches IW4 viewmodel FOV!).
   - True IW4 ADS alignment: M4 brings the reflex red-dot dead-center on screen (`50°` FOV); UMP brings iron sights dead-center (`55°` FOV); Interceptor smoothly transitions into a crisp **full-screen mil-dot sniper scope overlay (`15°` FOV)** with breathing sway & `Shift` Hold-Breath steady!
   - Procedural IW4 animations: recoil kickback + muzzle rise, **bolt-action cycle animation** after every sniper shot (`0.915 s`), magazine drop/insert reload motion, sprint cant/bob, weapon-swap drop/raise.

**Verification:** Visual inspection of all 3 weapons in Hipfire, ADS (Red Dot / Iron Sights / 15° Sniper Scope), Firing, and Reloading live at `http://127.0.0.1:8080/`.

---

### Milestone 4 — Exact Marvel4 / Den Kirson Combat Precision + Articulated 3D Tactical Operators (DONE)
**Goal:** Dial gunplay and enemy silhouettes to 1-to-1 IW4 precision.

1. **Exact Marvel4 / Den Kirson Mechanics in `SnapSim.jl`** (from datamined 2009 IW4 tables):
   - **Fixed ADS FOV Zoom**: Hipfire `65°` -> M4 `50°`, UMP `55°`, Sniper `15°`.
   - **Exact Sleight of Hand Pro ADS**: `+50%` ADS speed (`÷ 1.5`: M4 `250 -> 167 ms`, UMP `200 -> 133 ms`, Sniper `400 -> 267 ms`).
   - **Exact `sprintOutTime`**: `300 ms` across all 3 weapons (cannot fire mid-sprint until sprint-out finishes; shortened by Lightweight Pro).
   - **Exact Viewkick + `centerspeed` Spring Recovery**:
     - M4: `centerspeed 1500`, pitch `-30/+50`, yaw `±40`, idle sway `2 / 0.8`, move `95%`, ADS strafe `38%`.
     - Sniper: `centerspeed 500`, pitch `+30/+85` (always kicks up), yaw `70L/75R`, idle sway `60 / 3.0` (eliminated while holding breath), move `100%`, ADS strafe `40%`, `0.915 s` bolt cycle.
     - UMP: `centerspeed 1600`, pitch `-40/+75`, yaw `±60`, idle sway `2 / 0.9`, move `100%`, ADS strafe `80%`, `40–35` dmg (`600–850 u`).
   - **Exact Hitbox Multipliers**: Head (`1.4×` AR/SMG, `1.5×` Sniper), Neck/Upper Chest (`1.5×` Sniper = 1-shot kill `105 dmg` even without Stopping Power; `1.1×` Stomach = `77 dmg` -> `107.8` 1-shot with Stopping Power!), Limbs `1.0×`.
   - **Exact Health Regen**: `5.0 s` no-damage delay -> smooth regen back to `100 HP`.
   - **Controller Aim-Assist (Xbox 360 / PS5)**: Subtle sticky slowdown inside target bubble + rotational strafe assist when using Gamepad (disabled on mouse!).
2. **Articulated 3D Tactical Operators (`tools/blender/build_operator.py`)**:
   - Multi-part Blender character meshes (Mich-style tactical helmet + goggles/visor, chest plate carrier + pouches, articulated upper/lower arms holding a 3rd-person rifle, articulated legs with kneepads & combat boots).
   - Smooth walk/sprint leg cycle, crouch/aim upper-body pose, hit-flinch reaction, and collapse death animation.

**Verification:** Unit tests in `test/runtests.jl` verify exact ADS FOV, Sleight of Hand Pro `÷ 1.5`, `300 ms` sprint-out, sniper chest vs limb multipliers, and `5.0 s` health regen; live preview verifies articulated operators + scope sway/hold-breath.

---

### Milestone 5 — Clean-Room Desert Oil-Yard Arena Map (Exact 12-Zone Rust Scale, Verticality & Sightlines) (DONE)
**Goal:** Build the complete, iconic `~38–40 m` (`1500×1500 u`) square desert oil-rig yard in headless Blender + matching `SnapSim.jl` collision brushes & **real ladder-climbing physics**!

1. **Exact 12-Zone Compass Architecture (`tools/blender/build_oilyard.py` + `SnapSim.jl`)**:
   - **Center — 3-Tier Refinery Tower**: Steel I-beam legs, ground foundation with **two dark under-tower crawlspaces** (prone/crouch stealth routes + air cover), mid wrap-around grated platform (side ladder from Maintenance + sloped exhaust pipe ramps), and exposed **top sniper nest** via **main vertical climbable ladder** + towering smokestack silhouette!
   - **North Edge — Elevated Pipeline**: Walkable industrial pipeline linking Front Gate <-> Tower <-> Oil Derrick with ground-level pipe supports & cover underneath.
   - **NW Corner — Oil Derrick**: Multi-level steel corner platform + curved ascent pipe + sheltered ground tunnel underneath.
   - **West Lane — Blue Containers**: Two corrugated blue shipping containers (one **hollow walk-through container**, both climbable on top).
   - **SW Corner — Loading Dock**: Protected spawn behind long container + sandbag/crate barriers.
   - **South-Center — Generators + Control Room + Maintenance**: Climbable generator housing + crouch tunnel under Tower; compact Control Room roof jumpable to Generators; Maintenance crate cover + side ladder to mid-tower.
   - **SE Corner — Fuel Depot**: Cylindrical oil storage silos + wrecked desert tanker truck breaking up Tower sightlines & creating tight headglitch angles.
   - **East Lane — Red Containers + Comms Station**: Climbable red containers with peek angle + compact L-shack building covering Pipeline sightlines.
   - **NE Corner — Front Gate**: Open perimeter gate + distant desert sand dunes, perimeter chain-link fence, and arid mountain mesas outside the boundary!
2. **Real IW4 Ladder Physics in `SnapSim.jl`**:
   - Touching a ladder brush switches into IW4 ladder mode (`W/S` climbs up/down vertically along ladder normal, `Jump` dismounts smoothly onto the top deck!).
3. **Matching Accurate Minimap**:
   - Auto-rendered top-down tactical map backdrop matching every building, container, pipe, and tower deck!

**Verification:** Climb main ladder to top sniper nest, crawl under tower crawlspace, walk through hollow blue container, run along northern pipeline, verify exact `~38m` perimeter longshot sightlines & zero collision snags!

---

### Milestone 6 — Smart IW4x-Style Bots, Killstreaks, Multiplayer & `WasmTarget.jl` Feedback Loop
1. **Waypoint Navmesh & Tactical Bot AI** in `SnapSim.jl`: Bots climb ramps/pipes, patrol lanes, take cover behind Fuel Depot/Containers, strafe/crouch-peek, and react to gunfire on radar.
2. **Visual Killstreaks**: Real orbiting UAV spy plane overhead + sweeping radar pulse; real roaring **Precision Airstrike** fighter jet flyover + ground explosions!
3. **Upstream `WasmTarget.jl` & `Therapy.jl` Upgrades**:
   - Fast-math / host-import trig lowering (shrinking `PlayArena` from `334 KB` -> `<50 KB` and cutting cold compile from `67s` -> `<10s`).
   - Linear-memory staging buffer (`Ptr{Float32}`) for zero-copy Julia -> WebGPU `queue.writeBuffer`.
   - `Therapy.jl` `HostExtension` cache key hashing external `packages/` & `phase2_exprs`.
4. **Multiplayer Rooms & Accounts (`play.snapshot.show`)**: Authoritative Julia WebSocket/WebTransport match servers, custom lobbies, user accounts, and Cloudflare/edge deployment.

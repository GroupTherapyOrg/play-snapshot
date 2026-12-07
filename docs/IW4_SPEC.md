# Exact 2009 IW4 / Xbox 360 Physics & Default Configuration Spec

All gameplay simulation constants in [`packages/SnapSim/SnapSim.jl`](../packages/SnapSim/SnapSim.jl) and camera projection in [`packages/SnapWebGPU/SnapWebGPU.jl`](../packages/SnapWebGPU/SnapWebGPU.jl) strictly match the 2009 Xbox 360 defaults (`1 unit = 1 inch = 0.0254 m`).

## Camera & FOV (Locked to Xbox 360 Default — No Non-MW2 Sliders)
- `cg_fov = 65` (4:3 horizontal → `50.534°` vertical FOV, Hor+ `80.17°` on 16:9)
- `player_view_pitch_up / down = 85°`
- ADS vertical FOV zoom: `39.5°` (Carbine), `42.5°` (SMG), `13.5°` (Sniper Scope)

## Movement, Stances & Gravity
- `g_speed = 190 u/s` (`4.826 m/s`)
- `player_sprintSpeedScale = 1.5` (`285 u/s = 7.239 m/s`), `player_sprintTime = 4.0 s`, `player_sprintMinTime = 1.0 s`
- `player_strafeSpeedScale = 0.8`, `player_backSpeedScale = 0.7`, `player_sprintStrafeSpeedScale = 0.667`
- `friction = 5.5`, `stopspeed = 100 u/s` (`PM_Friction` + `PM_Accelerate`)
- `g_gravity = 800 u/s²` (`20.32 m/s²`), `jump_height = 39 u` (`0.9906 m`), `jump_stepSize = 18 u` (`0.4572 m`), `jump_slowdownEnable = true`
- **Standing**: speed `1.0×`, eye `60 u` (`1.524 m`), bbox `70 u` (`1.778 m`), footprint `30×30 u`
- **Crouching**: speed `0.65×`, eye `40 u` (`1.016 m`), bbox `50 u` (`1.270 m`)
- **Prone**: speed `0.15×`, eye `11 u` (`0.2794 m`), bbox `30 u` (`0.762 m`)

## Weapon Specs & Functional Perks
| Clean-Room Weapon | Mobility | RPM (`fireTime`) | Damage (Max–Min) | Dropoff (u) | Base ADS | Sleight of Hand Pro ADS | Mag / Reserve |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `M4-09` | 95% | 857 (`0.070s`) | `30–20` (`1.4×` head) | `1500–2000` | `0.25s` | `0.125s` | `30 / 60` |
| `INT-338` | 95% | 65 (`0.915s`) | `70–70` (`1.5×` head/chest = `105`) | None | `0.40s` | **`0.200s`** | `5 / 15` |
| `UMP-45` | 100% | 666 (`0.090s`) | `40–35` (`1.4×` head, 3-shot max) | `600–850` | `0.20s` | `0.100s` | `32 / 64` |

- **Perk 1**: `Sleight of Hand Pro` (`0.5×` reload & `0.5×` ADS) | `Marathon` (unlimited sprint)
- **Perk 2**: `Stopping Power` (`1.4×` bullet damage) | `Lightweight` (`1.07×` movement speed)
- **Perk 3**: `Steady Aim` (`0.65×` hipfire spread) | `Ninja` (silent footsteps)

## Options (Strictly Xbox 360 MW2 Defaults)
- Look Sensitivity: `1 (Low)` – `10 (Insane)`, default **`2 (Medium)`**
- Button Layout: `DEFAULT` (default) | `TACTICAL`
- Look Inversion: `DISABLED` (default) | `ENABLED`
- Controller Vibration: `ENABLED` (default) | `DISABLED`
- Sound Volume: `100%` (default)

## Researched Precision Additions (Marvel4 / Den Kirson — Milestone 4 Target)

| Weapon | Base ADS Time | Sleight of Hand Pro ADS (+50% spd) | ADS FOV (`adsZoomFov`) | Sprintout | Centerspeed | Viewkick Pitch (Down/Up) | Viewkick Yaw (L/R) | Idle Sway (Amt/Spd) | Move / ADS Strafe |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **M4 Carbine** (M4A1 spec) | `250 ms` | `167 ms` (`÷ 1.5`) | `50°` (~1.35×) | `300 ms` | `1500` | `-30` / `+50` | `40` / `40` | `2` / `0.8` | `95%` / `38%` |
| **Interceptor .408** (Intervention spec) | `400 ms` | `267 ms` (`÷ 1.5`) | `15°` (~4.8×) | `300 ms` | `500` | `+30` / `+85` | `70` / `75` | `60` / `3.0` | `100%` / `40%` |
| **UMP-45** (UMP45 spec) | `200 ms` | `133 ms` (`÷ 1.5`) | `55°` (~1.2×) | `300 ms` | `1600` | `-40` / `+75` | `60` / `60` | `2` / `0.9` | `100%` / `80%` |

- **Health Regeneration**: `5.0 s` delay after last damage -> smooth regen to `100 HP`.
- **Sniper Multipliers**: `1.5×` Head / Neck / Upper Chest (`105 dmg`, 1-shot even without Stopping Power); `1.1×` Stomach (`77 dmg`, `107.8` 1-shot with Stopping Power); `1.0×` Limbs (`70 dmg`, `98` w/ Stopping Power).

## 12-Zone Desert Oil-Yard Layout Spec (Milestone 5 Target — `~38–40 m` / `1500×1500 u` Square)
- **NW**: Oil Derrick (multi-level steel deck + curved corner pipe + sheltered ground tunnel)
- **North**: Elevated Pipeline (walkable top linking Front Gate <-> Tower <-> Oil Derrick + ground cover below)
- **NE**: Front Gate (open spawn)
- **West**: Blue Containers (two containers, one hollow walk-through tunnel, climbable tops)
- **Center**: 3-Tier Central Refinery Tower (two dark under-tower crawlspaces + mid wrap-around platform w/ side ladder & exhaust pipe ramps + main vertical ladder to exposed top sniper nest)
- **East**: Comms Station (compact L-shack) + Red Containers (climbable + peek door into Maintenance)
- **SW**: Loading Dock (protected spawn behind long container + crates/barriers)
- **South-Center**: Generators (climbable + crouch tunnel under Tower), Control Room (jumpable roof to Generators), Maintenance (crate cover + side ladder to mid-tower)
- **SE**: Fuel Depot (cylindrical oil storage silos + desert tanker truck breaking up Tower sightlines)

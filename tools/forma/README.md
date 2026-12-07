# tools/forma — Headless Clean-Room 3D Asset Pipeline

Milestone 1 pipeline for synthesizing high-detail, 100% legally clean-room weapons, props, character meshes, and 3-lane arenas using [`wrong-nebula/forma`](https://github.com/wrong-nebula/forma) and its companion crates:

- **Forma** (`forma-3d`): Headless B-rep / polyhedral 3D modeling engine exported directly to `.glb`
- **Hullyeah**: Automated convex collision hulls & clean UV unwrapping
- **BoneDry**: Procedural rigging & viewmodel/character animations (ADS, reload, sprint, bolt-cycle, run)

## Planned Clean-Room Asset Catalog
1. `assets/weapons/m4_09_carbine.glb` — Modern tactical 5.56 carbine with quad rail & holographic optic
2. `assets/weapons/int_338_bolt.glb` — Long-barrel `.338` bolt-action sniper rifle with variable optic & bipod
3. `assets/weapons/ump_45_compact.glb` — Compact `.45` polymer SMG with stick magazine & reflex sight
4. `assets/maps/yard09_props.glb` — Shipping containers, central steel command tower, Jersey barriers, fuel silos, crates
5. `assets/characters/operator_rigged.glb` — Rigged tactical operator mesh for bots and multiplayer players

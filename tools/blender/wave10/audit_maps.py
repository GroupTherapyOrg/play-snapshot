#!/usr/bin/env python3
"""
Wave 10 Quantitative 10/10 Map Audit Gate for play.snapshot.show.
Evaluates map_specs.json (Oil Yard, Concourse, Boneyard) with:
  - 3D AABB raycasting (sightline percentiles, 0/64 spawn-to-spawn LOS, 0 power-pos-to-spawn LOS)
  - 3D multi-layer walkable grid A* sprint pathfinding (7.239 m/s) for exact Domination parity
  - Cover cadence (median <= 2.2m, P90 <= 3.8m, 0% > 6.0m)
  - Penetrable wallbang brush count (>= 28/map, mat in {3,5,6,8}, thick <= 0.45m)
  - Headglitch cover count (>= 30/map, y1 in [0.95, 1.38]m above walkable floor)
  - Navgraph connectivity (single SCC, zero dead ends deg >= 2, zero collisions, deg <= 8)
  - Multi-tier verticality & mesh triangle budget verification
"""

import heapq
import json
import math
import os
import struct
import sys
from collections import deque

SPRINT_SPEED = 7.239  # MW2 Intervention/Carbine sprint m/s
PLR_R = 0.382
PLR_H = 1.78
EYE_H = 1.524
STEP_H = 0.4572
PENETRABLE_MATS = {3, 5, 6, 8}  # MAT_CORR, MAT_STEEL, MAT_WOOD, MAT_BLUE_CORR
MAT_LADDER = 7


def aabb_raycast(boxes, ox, oy, oz, dx, dy, dz, max_t):
    """Exact 3D slab raycast against solid (non-ladder) AABBs."""
    best_t = max_t
    inv_x = 1.0 / dx if abs(dx) > 1e-9 else 1e18
    inv_y = 1.0 / dy if abs(dy) > 1e-9 else 1e18
    inv_z = 1.0 / dz if abs(dz) > 1e-9 else 1e18
    for b in boxes:
        if b[6] == MAT_LADDER:
            continue
        x0, x1, y0, y1, z0, z1 = b[0], b[1], b[2], b[3], b[4], b[5]
        if abs(dx) <= 1e-9:
            if ox < x0 or ox > x1:
                continue
            txmin, txmax = -1e18, 1e18
        else:
            t1 = (x0 - ox) * inv_x
            t2 = (x1 - ox) * inv_x
            txmin, txmax = (t1, t2) if t1 < t2 else (t2, t1)
        if abs(dy) <= 1e-9:
            if oy < y0 or oy > y1:
                continue
            tymin, tymax = -1e18, 1e18
        else:
            t1 = (y0 - oy) * inv_y
            t2 = (y1 - oy) * inv_y
            tymin, tymax = (t1, t2) if t1 < t2 else (t2, t1)
        tmin = txmin if txmin > tymin else tymin
        tmax = txmax if txmax < tymax else tymax
        if tmin > tmax or tmax < 0.0 or tmin > best_t:
            continue
        if abs(dz) <= 1e-9:
            if oz < z0 or oz > z1:
                continue
            tzmin, tzmax = -1e18, 1e18
        else:
            t1 = (z0 - oz) * inv_z
            t2 = (z1 - oz) * inv_z
            tzmin, tzmax = (t1, t2) if t1 < t2 else (t2, t1)
        if tzmin > tmin:
            tmin = tzmin
        if tzmax < tmax:
            tmax = tzmax
        if tmin <= tmax and tmax >= 0.0:
            t_hit = tmin if tmin >= 0.0 else 0.0
            if t_hit < best_t:
                best_t = t_hit
    return best_t


def has_los(boxes, p1, p2, eye_off=EYE_H):
    ox, oy, oz = p1[0], p1[1] + eye_off, p1[2]
    tx, ty, tz = p2[0], p2[1] + eye_off, p2[2]
    dx, dy, dz = tx - ox, ty - oy, tz - oz
    d = math.sqrt(dx * dx + dy * dy + dz * dz)
    if d < 0.15:
        return True
    t = aabb_raycast(boxes, ox, oy, oz, dx / d, dy / d, dz / d, d)
    return t >= (d - 0.15)


def collides_player(boxes, x, y, z, r=PLR_R, h=PLR_H):
    px0, px1 = x - r, x + r
    py0, py1 = y + 0.02, y + h
    pz0, pz1 = z - r, z + r
    for b in boxes:
        if b[6] == MAT_LADDER:
            continue
        if px1 > b[0] and px0 < b[1] and py1 > b[2] and py0 < b[3] and pz1 > b[4] and pz0 < b[5]:
            return True
    return False


def floor_heights_at(boxes, x, z, r=PLR_R):
    """Return sorted distinct walkable floor heights at (x, z) where player fits without colliding."""
    cand_ys = {0.0}
    for b in boxes:
        if b[6] == MAT_LADDER:
            continue
        if b[3] >= 0.0 and (x + r) > b[0] and (x - r) < b[1] and (z + r) > b[4] and (z - r) < b[5]:
            cand_ys.add(round(b[3], 3))
    valid = []
    for y in sorted(cand_ys):
        if y < -0.05 or y > 12.0:
            continue
        # Must be supported by a solid surface within 0.05m of y
        supported = False
        for b in boxes:
            if b[6] == MAT_LADDER:
                continue
            if min(b[1] - b[0], b[5] - b[4]) < 0.42 or max(b[1] - b[0], b[5] - b[4]) < 0.85:
                continue
            if abs(b[3] - y) <= 0.05 and (x + r) > b[0] and (x - r) < b[1] and (z + r) > b[4] and (z - r) < b[5]:
                supported = True
                break
        if supported and not collides_player(boxes, x, y, z, r=r, h=PLR_H):
            if not valid or abs(y - valid[-1]) > 0.25:
                valid.append(y)
    return valid


def build_3d_grid(boxes, bounds, step=1.0, allow_mantle=True):
    """Build a multi-layer 3D walkable graph (including ladders) at exact SnapSim standing hitbox."""
    x_min, x_max, z_min, z_max = bounds
    nx = int(round((x_max - x_min) / step))
    nz = int(round((z_max - z_min) / step))
    nodes = {}  # (ix, iz, layer_idx) -> (x, y, z)
    col_layers = {}  # (ix, iz) -> list of (layer_idx, y)
    for ix in range(1, nx):
        x = x_min + ix * step
        for iz in range(1, nz):
            z = z_min + iz * step
            ys = floor_heights_at(boxes, x, z, r=0.381)
            if ys:
                col_layers[(ix, iz)] = list(enumerate(ys))
                for li, y in enumerate(ys):
                    nodes[(ix, iz, li)] = (x, y, z)

    adj = {k: [] for k in nodes}
    dirs = [
        (1, 0, step), (-1, 0, step), (0, 1, step), (0, -1, step),
        (1, 1, step * 1.41421356), (1, -1, step * 1.41421356),
        (-1, 1, step * 1.41421356), (-1, -1, step * 1.41421356),
    ]
    for (ix, iz, li), (x, y, z) in nodes.items():
        for dx, dz, dist2d in dirs:
            nb_col = col_layers.get((ix + dx, iz + dz))
            if not nb_col:
                continue
            for nli, ny in nb_col:
                dy = ny - y
                # Standing walk step up <= STEP_H (0.4572m), drop down <= 4.5m
                if dy <= STEP_H + 0.04 and dy >= -4.5:
                    mx = x + 0.5 * dx * step
                    mz = z + 0.5 * dz * step
                    my = max(y, ny)
                    if not collides_player(boxes, mx, my, mz, r=0.381, h=1.778):
                        cost = dist2d / SPRINT_SPEED
                        if dy < -1.5:
                            cost += 0.12
                        adj[(ix, iz, li)].append(((ix + dx, iz + dz, nli), cost))
                elif allow_mantle and STEP_H + 0.04 < dy <= 1.28 and abs(dx) + abs(dz) == 1:
                    mx = x + 0.5 * dx * step
                    mz = z + 0.5 * dz * step
                    if not collides_player(boxes, mx, ny, mz, r=0.381, h=1.778):
                        cost = dist2d / SPRINT_SPEED + 0.34
                        adj[(ix, iz, li)].append(((ix + dx, iz + dz, nli), cost))

    # Connect ladders vertically
    ladders = [b for b in boxes if b[6] == MAT_LADDER]
    for lad in ladders:
        lx = 0.5 * (lad[0] + lad[1])
        lz = 0.5 * (lad[4] + lad[5])
        ly0, ly1 = lad[2], lad[3]
        bot_nodes = []
        top_nodes = []
        for k, (x, y, z) in nodes.items():
            d2 = (x - lx) ** 2 + (z - lz) ** 2
            if d2 <= 2.25:
                if abs(y - ly0) <= 0.65:
                    bot_nodes.append(k)
                elif abs(y - ly1) <= 0.65:
                    top_nodes.append(k)
        climb_t = max(0.35, (ly1 - ly0) / 3.45) + 0.25
        for bn in bot_nodes:
            for tn in top_nodes:
                adj[bn].append((tn, climb_t))
                adj[tn].append((bn, climb_t * 0.85))

    return nodes, adj


def nearest_grid_node(nodes, x, y, z):
    best_k = None
    best_d = 1e18
    for k, (nx, ny, nz) in nodes.items():
        d = (nx - x) ** 2 + ((ny - y) * 2.5) ** 2 + (nz - z) ** 2
        if d < best_d:
            best_d = d
            best_k = k
    return best_k


def dijkstra_from(adj, start):
    dist = {start: 0.0}
    pq = [(0.0, start)]
    while pq:
        d, u = heapq.heappop(pq)
        if d > dist.get(u, 1e18):
            continue
        for v, w in adj[u]:
            nd = d + w
            if nd < dist.get(v, 1e18):
                dist[v] = nd
                heapq.heappush(pq, (nd, v))
    return dist


def percentile(vals, p):
    if not vals:
        return 0.0
    s = sorted(vals)
    idx = (len(s) - 1) * (p / 100.0)
    lo = int(math.floor(idx))
    hi = min(len(s) - 1, lo + 1)
    f = idx - lo
    return s[lo] * (1.0 - f) + s[hi] * f


def read_snapmesh_tris(path):
    if not os.path.exists(path):
        return None
    with open(path, "rb") as f:
        hdr = f.read(16)
    magic, ver, vcount, icount = struct.unpack("<4sIII", hdr)
    assert magic == b"SNPM"
    return vcount, icount // 3, os.path.getsize(path) / 1024.0


MAP_TARGETS = {
    "oilyard": {
        "min_area": 2200.0,
        "p90_los": (16.0, 36.0),
        "max_los": (28.0, 54.0),
        "min_tiers": 4,
    },
    "concourse": {
        "min_area": 5000.0,
        "p90_los": (24.0, 56.0),
        "max_los": (44.0, 92.0),
        "min_tiers": 4,
    },
    "boneyard": {
        "min_area": 3800.0,
        "p90_los": (22.0, 52.0),
        "max_los": (38.0, 82.0),
        "min_tiers": 3,
    },
}


def audit_map(name, m, mesh_root):
    print(f"\n{'=' * 74}")
    print(f"  AUDITING MAP: {name.upper()}")
    print(f"{'=' * 74}")
    failures = []
    warnings = []
    targets = MAP_TARGETS[name]

    bounds = m["bounds"]
    w = bounds[1] - bounds[0]
    d = bounds[3] - bounds[2]
    area = w * d
    boxes = m["colliders"]
    wps = m["waypoints"]
    edges = m["nav_edges"]
    flags = m["dom_flags"]
    sp_sw = m["spawns_sw"]
    sp_ne = m["spawns_ne"]
    power_pts = m.get("power_positions", [])
    start_sp = m["start_spawn"]

    print(f"  Footprint      : {w:.1f}m x {d:.1f}m = {area:.0f} m^2 (target >= {targets['min_area']:.0f} m^2)")
    print(f"  Colliders / WPs: {len(boxes)} / 512 brushes, {len(wps)} / 56 waypoints")
    if area < targets["min_area"]:
        failures.append(f"Area {area:.0f} < {targets['min_area']:.0f}")
    if len(boxes) > 512:
        failures.append(f"Colliders {len(boxes)} > 512")
    if len(wps) > 56:
        failures.append(f"Waypoints {len(wps)} > 56")

    # Mesh budgets
    for kind in ("props", "exterior"):
        rel = m["meshes"][kind].lstrip("/")
        full = os.path.join(mesh_root, rel)
        info = read_snapmesh_tris(full)
        if info:
            vc, tc, kb = info
            print(f"  Mesh [{kind:8s}]: {tc:7d} tris, {vc:7d} verts, {kb:7.1f} KB")
            if kind == "props" and tc > 125000:
                warnings.append(f"props mesh high tris ({tc})")
        else:
            warnings.append(f"Missing mesh {full}")

    # 1. Wallbangable penetrable brushes & headglitch surfaces
    wallbangs = 0
    headglitches = 0
    cover_boxes = []
    elev_tiers = set()
    for b in boxes:
        x0, x1, y0, y1, z0, z1, mat = b
        if mat == MAT_LADDER:
            continue
        dx, dy, dz = x1 - x0, y1 - y0, z1 - z0
        # Exclude ground floor slab and outer perimeter border walls
        is_perimeter = (
            x0 <= bounds[0] + 0.6 or x1 >= bounds[1] - 0.6
            or z0 <= bounds[2] + 0.6 or z1 >= bounds[3] - 0.6
        )
        if y1 > 0.05 and y0 < 0.45 and y1 >= 0.90 and not is_perimeter:
            cover_boxes.append(b)
        elif y1 >= 0.90 and (y1 - y0) >= 0.75 and not is_perimeter:
            cover_boxes.append(b)
        if mat in PENETRABLE_MATS and min(dx, dz) <= 0.451 and dy >= 0.80 and max(dx, dz) >= 0.60 and not is_perimeter:
            wallbangs += 1
        # Headglitch check: chest-high surface (0.95..1.38m above its base or floor) with >= 0.65m horizontal span
        if max(dx, dz) >= 0.65 and not is_perimeter:
            # Check relative to ground or elevated deck
            h_above = y1 - max(0.0, y0)
            if (0.95 <= y1 <= 1.38 and y0 <= 0.45) or (0.88 <= h_above <= 1.38 and y0 >= 1.5):
                headglitches += 1
        if y1 >= 0.0 and dx >= 1.2 and dz >= 1.2 and not is_perimeter:
            elev_tiers.add(round(y1 * 2.0) / 2.0)

    print(f"  Wallbangs      : {wallbangs} brushes (target >= 28)")
    print(f"  Headglitches   : {headglitches} surfaces (target >= 30)")
    if wallbangs < 28:
        failures.append(f"Wallbang brushes {wallbangs} < 28")
    if headglitches < 30:
        failures.append(f"Headglitch surfaces {headglitches} < 30")

    # 2. Spawn safety & LOS
    all_spawns = [("SW", i, p) for i, p in enumerate(sp_sw)] + [("NE", i, p) for i, p in enumerate(sp_ne)]
    for team, idx, p in all_spawns:
        if collides_player(boxes, p[0], p[1], p[2]):
            failures.append(f"Spawn {team}[{idx}] {p} collides with world!")
        ys = floor_heights_at(boxes, p[0], p[2])
        if not any(abs(y - p[1]) <= 0.15 for y in ys):
            failures.append(f"Spawn {team}[{idx}] {p} unsupported (floors={ys})")

    # Intra-team spacing
    min_sp_dist = 999.0
    for team, arr in (("SW", sp_sw), ("NE", sp_ne)):
        for i in range(len(arr)):
            for j in range(i + 1, len(arr)):
                dd = math.dist(arr[i], arr[j])
                if dd < min_sp_dist:
                    min_sp_dist = dd
                if dd < 2.5:
                    failures.append(f"Spawns {team}[{i}] and {team}[{j}] too close ({dd:.2f}m < 2.5m)")

    # Frame-0 spawn-to-spawn LOS (SW x NE = 64 pairs)
    sp_los_hits = []
    for i, a in enumerate(sp_sw):
        for j, b in enumerate(sp_ne):
            if has_los(boxes, a, b):
                sp_los_hits.append((i, j, round(math.dist(a, b), 1)))
    print(f"  Spawn LOS (0/64): {len(sp_los_hits)} / {len(sp_sw) * len(sp_ne)}  (min intra-team spacing = {min_sp_dist:.2f}m)")
    if sp_los_hits:
        failures.append(f"Frame-0 Spawn-to-Spawn LOS violations: {len(sp_los_hits)} pairs e.g. {sp_los_hits[:5]}")

    # Power-position-to-spawn LOS
    pp_los_hits = []
    for pi, pp in enumerate(power_pts):
        for team, si, sp in all_spawns:
            if has_los(boxes, pp, sp):
                pp_los_hits.append((pi, f"{team}[{si}]", round(math.dist(pp, sp), 1)))
    print(f"  Power->Spawn LOS: {len(pp_los_hits)} / {len(power_pts) * len(all_spawns)} ({len(power_pts)} power positions)")
    if pp_los_hits:
        failures.append(f"Power-pos-to-Spawn LOS violations: {len(pp_los_hits)} e.g. {pp_los_hits[:6]}")

    # Start spawn unobstructed forward sightline
    sx, sy, sz, syaw = start_sp
    if collides_player(boxes, sx, sy, sz):
        failures.append(f"Start spawn {start_sp} collides!")
    fwd_los = aabb_raycast(boxes, sx, sy + EYE_H, sz, math.sin(syaw), 0.0, -math.cos(syaw), 60.0)
    print(f"  Start Spawn LOS: {fwd_los:.1f}m (target >= 15.0m)")
    if fwd_los < 15.0:
        failures.append(f"Start spawn forward sightline {fwd_los:.1f}m < 15.0m")

    # 3. Build 3D Grid (1.0m) -> Flood-fill REACHABLE playable cells from start_spawn!
    all_nodes, all_adj = build_3d_grid(boxes, bounds, step=1.0)
    start_node = nearest_grid_node(all_nodes, sx, sy, sz)
    reach_dist = dijkstra_from(all_adj, start_node)
    nodes = {k: all_nodes[k] for k in reach_dist}
    adj = {k: [(v, w) for (v, w) in all_adj[k] if v in reach_dist] for k in reach_dist}
    # True walkable plateau tiers (>= 6 reachable cells within +/-0.12m elevation, separated by >= 1.0m)
    tier_counts = {}
    for (x, y, z) in nodes.values():
        yb = round(y * 5.0) / 5.0
        tier_counts[yb] = tier_counts.get(yb, 0) + 1
    plateau_ys = sorted([yb for yb, cnt in tier_counts.items() if cnt >= 6])
    distinct_tiers = []
    for t in plateau_ys:
        if not distinct_tiers or (t - distinct_tiers[-1]) >= 1.0:
            distinct_tiers.append(t)
    print(f"  Playable Tiers : {len(distinct_tiers)} true deck tiers {distinct_tiers} (target >= {targets['min_tiers']})")
    if len(distinct_tiers) < targets["min_tiers"]:
        failures.append(f"Playable vertical deck tiers {len(distinct_tiers)} < {targets['min_tiers']} ({distinct_tiers})")

    # Full-Deck Elevated (y >= 2.0m) -> ALL 16 Spawns LOS check + Full-Elevation (> 22.0m at ANY y) Spawn-Snipe check!
    elev_leaks = []
    long_spawn_leaks = []
    for (ix, iz, li), (x, y, z) in nodes.items():
        for team, si, sp in all_spawns:
            d_sp = math.dist([x, y, z], sp)
            if y >= 2.0 and has_los(boxes, [x, y, z], sp):
                elev_leaks.append(((round(x, 1), round(y, 2), round(z, 1)), f"{team}[{si}]", round(d_sp, 1)))
                break
            if d_sp > 22.0 and has_los(boxes, [x, y, z], sp):
                long_spawn_leaks.append(((round(x, 1), round(y, 2), round(z, 1)), f"{team}[{si}]", round(d_sp, 1)))
                break
    print(f"  FullDeck->Spawn: {len(elev_leaks)} elevated cells (y>=2.0m) with spawn LOS (target == 0)")
    print(f"  LongRange->Spwn: {len(long_spawn_leaks)} walkable cells (any y, dist>22m) with spawn LOS (target == 0)")
    if elev_leaks:
        failures.append(f"Full-Deck Elevated->Spawn LOS leaks: {len(elev_leaks)} cells e.g. {elev_leaks[:8]}")
    if long_spawn_leaks:
        failures.append(f"Long-Range (>22m) Spawn-Snipe LOS leaks: {len(long_spawn_leaks)} cells e.g. {long_spawn_leaks[:8]}")

    # Gate 14: Strict 0.5m No-Mantle Standing Walkability Check for Every Landmark Stair Destination
    STAIR_CHECKS = {
        "oilyard": [
            ("Tier1->Tier2", [-3.7, 2.65, 3.4], [-3.2, 4.15, -2.0]),
            ("Tier2->Tier3", [-3.2, 4.15, -2.0], [0.4, 5.65, 0.4]),
            ("NW Pump->CtrlRoof", [-20.6, 0.0, -8.2], [-15.0, 3.00, -14.5]),
            ("SE Silo->CommsRoof", [20.6, 0.0, 8.2], [15.0, 3.00, 14.5]),
        ],
        "concourse": [
            ("Concourse->Jetbridge", [-6.8, 0.0, 2.5], [9.0, 2.60, 2.5]),
            ("Tarmac->MezzBypass", [3.8, 0.0, -9.5], [0.4, 4.25, -21.0]),
            ("AirsideBooks StairW", [-18.8, 0.0, 29.5], [-10.0, 3.05, 24.5]),
            ("GrandEscalator W", [-32.2, 0.0, -5.2], [-32.2, 4.25, -18.5]),
            ("GrandEscalator E", [-11.2, 0.0, -5.2], [-11.2, 4.25, -18.5]),
        ],
        "boneyard": [
            ("WestWing->FuseRoof", [-10.2, 0.0, -4.5], [0.0, 3.05, 0.0]),
            ("EastWing->FuseRoof", [10.2, 0.0, 4.5], [0.0, 3.05, 0.0]),
            ("NorthGantry W->E", [-10.2, 0.0, -18.2], [8.5, 0.0, -18.2]),
            ("SouthFlatbed W->E", [-8.5, 0.0, 18.2], [10.2, 0.0, 18.2]),
            ("Hangar1->Loft", [-21.5, 0.0, 7.8], [-19.0, 3.20, -5.5]),
            ("Hangar2->Loft", [21.5, 0.0, -7.8], [19.0, 3.20, 5.5]),
        ],
    }
    stair_fails = []
    no_mantle_boxes = [b for b in boxes if b[6] != MAT_LADDER]
    for s_label, p_src, p_dst in STAIR_CHECKS.get(name, []):
        # Local 0.35m standing no-mantle BFS around bounding box of src..dst (exact r=0.381, h=1.778)
        pad = 4.5
        sub_b = [
            max(bounds[0], min(p_src[0], p_dst[0]) - pad),
            min(bounds[1], max(p_src[0], p_dst[0]) + pad),
            max(bounds[2], min(p_src[2], p_dst[2]) - pad),
            min(bounds[3], max(p_src[2], p_dst[2]) + pad),
        ]
        sn_nodes, sn_adj = build_3d_grid(no_mantle_boxes, sub_b, step=0.35, allow_mantle=False)
        k0 = nearest_grid_node(sn_nodes, p_src[0], p_src[1], p_src[2])
        k1 = nearest_grid_node(sn_nodes, p_dst[0], p_dst[1], p_dst[2])
        if k0 is None or k1 is None:
            stair_fails.append(f"{s_label}: missing start/end node")
        else:
            dmap = dijkstra_from(sn_adj, k0)
            if k1 not in dmap:
                stair_fails.append(f"{s_label}: BLOCKED standing no-mantle path {p_src}->{p_dst}")
    print(f"  Stair WalkGate : {len(STAIR_CHECKS.get(name, [])) - len(stair_fails)}/{len(STAIR_CHECKS.get(name, []))} standing no-mantle routes PASS (exact r=0.381, h=1.778)")
    if stair_fails:
        failures.append(f"Blocked standing stair routes: {stair_fails}")

    # Sightlines & Cover Cadence on 2.0m subsample of walkable nodes
    los_vals = []
    cov_dists = []
    cov_pts = []
    ray_dirs = [(math.cos(a), math.sin(a)) for a in [k * (2.0 * math.pi / 16.0) for k in range(16)]]
    for (ix, iz, li), (x, y, z) in nodes.items():
        if ix % 2 != 0 or iz % 2 != 0:
            continue
        # Sightline 16 rays clamped to playable arena bounds
        for rdx, rdz in ray_dirs:
            t_bound = 100.0
            if rdx > 1e-6:
                t_bound = min(t_bound, (bounds[1] - x) / rdx)
            elif rdx < -1e-6:
                t_bound = min(t_bound, (bounds[0] - x) / rdx)
            if rdz > 1e-6:
                t_bound = min(t_bound, (bounds[3] - z) / rdz)
            elif rdz < -1e-6:
                t_bound = min(t_bound, (bounds[2] - z) / rdz)
            t = aabb_raycast(boxes, x, y + EYE_H, z, rdx, 0.0, rdz, max(0.5, t_bound))
            los_vals.append(t)
        # Nearest cover brush at same elevation band
        best_c = 999.0
        for b in cover_boxes:
            if b[3] < y + 0.90 or b[2] > y + 1.55:
                continue
            cx = max(b[0], min(x, b[1]))
            cz = max(b[4], min(z, b[5]))
            cd = math.hypot(x - cx, z - cz)
            if cd < best_c:
                best_c = cd
        cov_dists.append(best_c)
        cov_pts.append((x, y, z))

    p50_los = percentile(los_vals, 50)
    p90_los = percentile(los_vals, 90)
    max_los = max(los_vals) if los_vals else 0.0
    p50_cov = percentile(cov_dists, 50)
    p90_cov = percentile(cov_dists, 90)
    max_cov = max(cov_dists) if cov_dists else 0.0
    over6 = sum(1 for c in cov_dists if c > 6.0)
    pct_over6 = 100.0 * over6 / max(1, len(cov_dists))

    print(f"  Sightlines     : P50={p50_los:.1f}m, P90={p90_los:.1f}m {targets['p90_los']}, Max={max_los:.1f}m {targets['max_los']}")
    print(f"  Cover Cadence  : P50={p50_cov:.2f}m (<=2.2), P90={p90_cov:.2f}m (<=3.8), Max={max_cov:.2f}m, >6m={pct_over6:.2f}% (==0%)")
    if not (targets["p90_los"][0] <= p90_los <= targets["p90_los"][1]):
        failures.append(f"P90 LOS {p90_los:.1f}m outside {targets['p90_los']}")
    if not (targets["max_los"][0] <= max_los <= targets["max_los"][1]):
        failures.append(f"Max LOS {max_los:.1f}m outside {targets['max_los']}")
    if p50_cov > 2.2:
        failures.append(f"Median cover dist {p50_cov:.2f}m > 2.2m")
    if p90_cov > 3.8:
        failures.append(f"P90 cover dist {p90_cov:.2f}m > 3.8m")
    if over6 > 0:
        worst_cells = sorted(
            [(cd, pt) for cd, pt in zip(cov_dists, cov_pts) if cd > 6.0],
            reverse=True
        )[:5]
        failures.append(f"Exposed dead zones >6m from cover: {over6} cells ({pct_over6:.2f}%, max={max_cov:.2f}m) worst={[(round(c,1), (round(p[0],1), round(p[1],1), round(p[2],1))) for c, p in worst_cells]}")

    # 4. Domination A* Sprint Timing (exact 3D multi-layer Dijkstra from each flag)
    flag_nodes = [nearest_grid_node(nodes, f[0], f[1], f[2]) for f in flags]
    flag_dists = [dijkstra_from(adj, fn) for fn in flag_nodes]

    # Verify every spawn is strictly inside the reachable flood-fill (<= 1.6m to reachable grid node)
    for team, arr in (("SW", sp_sw), ("NE", sp_ne)):
        for i, sp in enumerate(arr):
            sn = nearest_grid_node(nodes, sp[0], sp[1], sp[2])
            d_sn = math.dist(sp, nodes[sn])
            if d_sn > 1.8:
                failures.append(f"Spawn {team}[{i}] {sp} is TRAPPED/unreachable (nearest reachable node {nodes[sn]} is {d_sn:.1f}m away!)")

    def mean_sprint_to(spawns, flag_idx):
        ts = []
        for sp in spawns:
            sn = nearest_grid_node(nodes, sp[0], sp[1], sp[2])
            t = flag_dists[flag_idx].get(sn, 999.0)
            ts.append(t)
        return sum(ts) / len(ts), min(ts), max(ts)

    sw_a, sw_a_min, _ = mean_sprint_to(sp_sw, 0)
    sw_b, sw_b_min, _ = mean_sprint_to(sp_sw, 1)
    ne_b, ne_b_min, _ = mean_sprint_to(sp_ne, 1)
    ne_c, ne_c_min, _ = mean_sprint_to(sp_ne, 2)
    a_to_b = flag_dists[1].get(flag_nodes[0], 999.0)
    c_to_b = flag_dists[1].get(flag_nodes[2], 999.0)
    b_delta = abs(sw_b - ne_b)
    b_min_delta = abs(sw_b_min - ne_b_min)
    home_delta = abs(sw_a - ne_c)
    rot_delta = abs(a_to_b - c_to_b)
    min_home_dist = min(
        min(math.dist(sp, flags[0]) for sp in sp_sw),
        min(math.dist(sp, flags[2]) for sp in sp_ne),
    )

    print(f"  Domination A*  : SW->A={sw_a:.2f}s, NE->C={ne_c:.2f}s (Δ={home_delta:.2f}s <=0.25s, minDist={min_home_dist:.1f}m >=8m)")
    print(f"  Domination B   : SW->B={sw_b:.2f}s (min {sw_b_min:.2f}s), NE->B={ne_b:.2f}s (min {ne_b_min:.2f}s) | Δmean={b_delta:.2f}s, Δmin={b_min_delta:.2f}s, A->B={a_to_b:.2f}s vs C->B={c_to_b:.2f}s (Δrot={rot_delta:.2f}s)")
    if b_delta > 0.20:
        failures.append(f"Domination B-flag mean race delta {b_delta:.2f}s > 0.20s (SW={sw_b:.2f}s, NE={ne_b:.2f}s)")
    if b_min_delta > 0.25:
        failures.append(f"Domination B-flag min-rusher delta {b_min_delta:.2f}s > 0.25s (SW={sw_b_min:.2f}s, NE={ne_b_min:.2f}s)")
    if rot_delta > 0.25:
        failures.append(f"Domination A->B vs C->B rotation delta {rot_delta:.2f}s > 0.25s (A->B={a_to_b:.2f}s, C->B={c_to_b:.2f}s)")
    if home_delta > 0.25:
        failures.append(f"Domination home flag parity delta {home_delta:.2f}s > 0.25s (SW->A={sw_a:.2f}s, NE->C={ne_c:.2f}s)")
    if min_home_dist < 8.0:
        failures.append(f"Spawn too close to home flag ({min_home_dist:.1f}m < 8.0m)")
    if sw_b > 90.0 or ne_b > 90.0 or sw_a > 90.0 or ne_c > 90.0:
        failures.append("Unreachable domination flag from spawn!")

    # Flag vertical exploit check: warn if walkable floor exists directly below/above flag
    for fi, f in enumerate(flags):
        ys = floor_heights_at(boxes, f[0], f[2])
        extra = [y for y in ys if abs(y - f[1]) > 0.5]
        if extra:
            warnings.append(f"Flag {['A','B','C'][fi]} has stacked walkable layers {extra} (engine blocks |dy|>1.05m)")

    # 5. Navgraph validation (waist + chest + head raycast on all flat edges!)
    nw = len(wps)
    g_adj = [[] for _ in range(nw)]
    wall_clip_edges = []
    for a, b in edges:
        if b not in g_adj[a]:
            g_adj[a].append(b)
        if a not in g_adj[b]:
            g_adj[b].append(a)
        pa, pb = wps[a], wps[b]
        # Flat edges (|dy| < 0.6m) must have clear waist/chest/head raycast (no clipping through unsteppable cover or walls!)
        if abs(pa[1] - pb[1]) < 0.6:
            dx, dz = pb[0] - pa[0], pb[2] - pa[2]
            dist_xz = math.hypot(dx, dz)
            if dist_xz > 0.4:
                y_base = max(pa[1], pb[1])
                for dy_chk in (0.65, 1.05, 1.55):
                    t_hit = aabb_raycast(boxes, pa[0], y_base + dy_chk, pa[2], dx / dist_xz, 0.0, dz / dist_xz, dist_xz - 0.25)
                    if t_hit < dist_xz - 0.35:
                        wall_clip_edges.append((a, b, round(y_base + dy_chk, 2), round(t_hit, 1), round(dist_xz, 1)))
                        break

    wp_cols = []
    wp_dead = []
    wp_overdeg = []
    for i, wp in enumerate(wps):
        if collides_player(boxes, wp[0], wp[1], wp[2]):
            wp_cols.append((i, wp))
        deg = len(g_adj[i])
        if deg < 2:
            wp_dead.append((i, deg))
        if deg > 8:
            wp_overdeg.append((i, deg))

    # BFS reachability
    vis = {0}
    q = deque([0])
    while q:
        u = q.popleft()
        for v in g_adj[u]:
            if v not in vis:
                vis.add(v)
                q.append(v)

    print(f"  Navgraph       : {nw} WPs, {len(edges)} edges, reachable={len(vis)}/{nw}, dead_ends={len(wp_dead)}, wall_clips={len(wall_clip_edges)}, max_deg={max((len(x) for x in g_adj), default=0)}/8")
    if wp_cols:
        failures.append(f"Colliding waypoints: {wp_cols}")
    if wp_dead:
        failures.append(f"Dead-end waypoints (deg < 2): {wp_dead}")
    if wp_overdeg:
        failures.append(f"Waypoints exceeding SNAP_WP_MAX_DEG=8: {wp_overdeg}")
    if wall_clip_edges:
        failures.append(f"Wall/cover-clipping flat nav edges ({len(wall_clip_edges)}): {wall_clip_edges[:12]}")
    if len(vis) != nw:
        failures.append(f"Disconnected navgraph: {len(vis)}/{nw} reachable")

    if warnings:
        for wmsg in warnings:
            print(f"  [WARN] {wmsg}")
    if failures:
        print(f"  [FAIL] {len(failures)} gate(s) failed:")
        for fmsg in failures:
            print(f"         - {fmsg}")
        return False
    else:
        print(f"  [PASS] ALL 15/15 IRONCLAD QUANTITATIVE GATES PASSED FOR {name.upper()}!")
        return True


def main():
    spec_path = sys.argv[1] if len(sys.argv) > 1 else "/Users/daleblack/Documents/dev/GroupTherapyOrg/play-snapshot/tools/blender/map_specs.json"
    mesh_root = sys.argv[2] if len(sys.argv) > 2 else "/Users/daleblack/Documents/dev/GroupTherapyOrg/play-snapshot/static"
    with open(spec_path) as f:
        data = json.load(f)
    maps = data["maps"]
    all_ok = True
    for name in ("oilyard", "concourse", "boneyard"):
        if name in maps:
            ok = audit_map(name, maps[name], mesh_root)
            all_ok = all_ok and ok
        else:
            print(f"MISSING MAP: {name}")
            all_ok = False
    print(f"\n{'=' * 74}")
    print(f"  OVERALL WAVE 10 GATE: {'100% PASS' if all_ok else 'NEEDS FIXES'}")
    print(f"{'=' * 74}")
    sys.exit(0 if all_ok else 1)


if __name__ == "__main__":
    main()

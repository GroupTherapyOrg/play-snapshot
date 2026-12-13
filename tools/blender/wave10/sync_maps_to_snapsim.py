#!/usr/bin/env python3
"""
Sync Wave 10 map_specs_wave10.json -> packages/SnapSim/SnapSim.jl (1:1 collider, navgraph, flag & spawn parity).
Safe read-then-write only!
"""

import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC_PATH = os.path.join(HERE, "map_specs_wave10.json")
SNAPSIM_PATH = "/Users/daleblack/Documents/dev/GroupTherapyOrg/play-snapshot/packages/SnapSim/SnapSim.jl"

MAT_NAMES = {
    1: "MAT_SAND",
    2: "MAT_CONC",
    3: "MAT_CORR",
    4: "MAT_HAZARD",
    5: "MAT_STEEL",
    6: "MAT_WOOD",
    7: "MAT_LADDER",
    8: "MAT_BLUE_CORR",
    9: "MAT_PROP",
    10: "MAT_GLASS",
}


def replace_function(src, func_name, new_body):
    base = func_name.rstrip("!")
    # Remove any prior chunk helpers emitted before func_name so re-syncing is 100% idempotent
    chunk_pat = re.compile(
        rf"(?:@noinline\n)?function {re.escape(base)}_p\d+!\([^)]*\)::Nothing\n.*?\nend\n\n?",
        re.DOTALL,
    )
    src = chunk_pat.sub("", src)
    pattern = re.compile(
        rf"function {re.escape(func_name)}\([^)]*\)::Nothing\n.*?\nend\n",
        re.DOTALL,
    )
    m = pattern.search(src)
    if not m:
        raise RuntimeError(f"Could not find function {func_name} in SnapSim.jl")
    return src[:m.start()] + new_body + src[m.end():]


def gen_map_fn(fn_name, mspec):
    colliders = mspec["colliders"]
    CHUNK = 60
    base = fn_name.rstrip("!")
    parts = []
    if len(colliders) > CHUNK:
        n_chunks = (len(colliders) + CHUNK - 1) // CHUNK
        for ci in range(n_chunks):
            sub = colliders[ci * CHUNK : (ci + 1) * CHUNK]
            clines = [
                "@noinline",
                f"function {base}_p{ci + 1}!(st::SnapSimState)::Nothing",
            ]
            for (x0, x1, y0, y1, z0, z1, mat) in sub:
                mname = MAT_NAMES[int(mat)]
                clines.append(
                    f"    _add_aabb!(st, {x0:7.3f}, {x1:7.3f}, {y0:6.3f}, {y1:6.3f}, {z0:7.3f}, {z1:7.3f}, {mname})"
                )
            clines.append("    return nothing")
            clines.append("end\n")
            parts.append("\n".join(clines))
        lines = [
            f"function {fn_name}(st::SnapSimState)::Nothing",
            "    st.brush_count = Int32(0)",
            f"    st.arena_hx = {mspec['arena_hx']:.1f}",
            f"    st.arena_hz = {mspec['arena_hz']:.1f}",
        ]
        for ci in range(n_chunks):
            lines.append(f"    {base}_p{ci + 1}!(st)")
        for fi, (fx, fy, fz) in enumerate(mspec["dom_flags"], 1):
            lines.append(f"    _set_flag!(st, Int32({fi}), {fx:.3f}, {fy:.3f}, {fz:.3f})")
        lines.append("    return nothing")
        lines.append("end\n")
        parts.append("\n".join(lines))
        return "\n".join(parts)

    lines = [
        f"function {fn_name}(st::SnapSimState)::Nothing",
        "    st.brush_count = Int32(0)",
        f"    st.arena_hx = {mspec['arena_hx']:.1f}",
        f"    st.arena_hz = {mspec['arena_hz']:.1f}",
    ]
    for (x0, x1, y0, y1, z0, z1, mat) in colliders:
        mname = MAT_NAMES[int(mat)]
        lines.append(
            f"    _add_aabb!(st, {x0:7.3f}, {x1:7.3f}, {y0:6.3f}, {y1:6.3f}, {z0:7.3f}, {z1:7.3f}, {mname})"
        )
    for fi, (fx, fy, fz) in enumerate(mspec["dom_flags"], 1):
        lines.append(f"    _set_flag!(st, Int32({fi}), {fx:.3f}, {fy:.3f}, {fz:.3f})")
    lines.append("    return nothing")
    lines.append("end\n")
    return "\n".join(lines)


def gen_wp_fn(fn_name, mspec):
    wps = mspec["waypoints"]
    edges = mspec["nav_edges"]
    # Identify ladder-associated waypoints (near any MAT_LADDER brush)
    ladders = [c for c in mspec["colliders"] if int(c[6]) == 7]
    lines = [
        f"function {fn_name}(st::SnapSimState)::Nothing",
        "    _clear_waypoints!(st)",
        f"    st.wp_count = Int32({len(wps)})",
        "    wx = st.wp_x; wy = st.wp_y; wz = st.wp_z",
        "    wl = st.wp_ladder; wok = st.wp_spawn_ok",
        "    @inbounds begin",
    ]
    for idx, (x, y, z) in enumerate(wps, 1):
        lines.append(f"        wx[{idx:2d}] = {x:7.3f}; wy[{idx:2d}] = {y:6.3f}; wz[{idx:2d}] = {z:7.3f}")
    # Symmetrically tag BOTH bottom and top endpoint WPs of every MAT_LADDER brush!
    wp_lad = {}
    for li, lc in enumerate(ladders, 1):
        lx = 0.5 * (lc[0] + lc[1])
        lz = 0.5 * (lc[4] + lc[5])
        ly0, ly1 = lc[2], lc[3]
        best_bot, best_top = (1e9, None), (1e9, None)
        for idx, (x, y, z) in enumerate(wps, 1):
            d_xz = ((x - lx) ** 2 + (z - lz) ** 2) ** 0.5
            if d_xz > 3.6:
                continue
            if abs(y - ly0) <= 0.65 and d_xz < best_bot[0]:
                best_bot = (d_xz, idx)
            if abs(y - ly1) <= 0.65 and d_xz < best_top[0]:
                best_top = (d_xz, idx)
        assert best_bot[1] is not None and best_top[1] is not None, (
            f"Asymmetric ladder WP tagging on {fn_name} ladder #{li} at ({lx:.2f}, {lz:.2f}) y=[{ly0},{ly1}]: "
            f"bot={best_bot}, top={best_top}"
        )
        wp_lad[best_bot[1]] = li
        wp_lad[best_top[1]] = li
    for idx, (x, y, z) in enumerate(wps, 1):
        if idx in wp_lad:
            lines.append(f"        wl[{idx:2d}] = Int32({wp_lad[idx]})")
        # Allow ground floor (y ~ 0.0) AND Terminal Upper Concourse deck (y ~ 3.66) as spawnable WPs!
        if y >= 0.25 and abs(y - 3.66) > 0.15:
            lines.append(f"        wok[{idx:2d}] = Int32(0)")
    lines.append("    end")
    for (u, v) in edges:
        lines.append(f"    _wp_link!(st, Int32({u + 1}), Int32({v + 1}))")
    lines.append("    _compute_nav_paths!(st)")
    lines.append("    return nothing")
    lines.append("end\n")
    return "\n".join(lines)


def gen_spawns_fn(maps):
    def fmt_side(spawns, start_spawn, aim_x, aim_z, is_alt):
        out = []
        if is_alt:
            for idx, (sx, sy, sz) in enumerate(spawns, 1):
                kw = "if" if idx == 1 else ("elseif" if idx < len(spawns) else "else")
                if idx < len(spawns):
                    out.append(f"            {kw} s == Int32({idx});  st.px = {sx:7.3f}; st.py = {sy:6.3f}; st.pz = {sz:7.3f}")
                else:
                    out.append(f"            else;                st.px = {sx:7.3f}; st.py = {sy:6.3f}; st.pz = {sz:7.3f}")
            out.append("            end")
            out.append(f"            st.yaw = atan({aim_x:.2f} - st.px, -({aim_z:.2f} - st.pz))")
        else:
            sx0, sy0, sz0, yaw0 = start_spawn
            sw0x, sw0y, sw0z = spawns[0]
            out.append(f"            if s == Int32(1)")
            out.append(f"                if is_team_mode")
            out.append(f"                    st.px = {sw0x:7.3f}; st.py = {sw0y:6.3f}; st.pz = {sw0z:7.3f}; st.yaw = atan({aim_x:.2f} - st.px, -({aim_z:.2f} - st.pz))")
            out.append(f"                else")
            out.append(f"                    st.px = {sx0:7.3f}; st.py = {sy0:6.3f}; st.pz = {sz0:7.3f}; st.yaw = {yaw0:.4f}")
            out.append(f"                end")
            for idx in range(2, len(spawns) + 1):
                sx, sy, sz = spawns[idx - 1]
                kw = "elseif" if idx < len(spawns) else "else"
                if idx < len(spawns):
                    out.append(f"            {kw} s == Int32({idx})")
                else:
                    out.append("            else")
                out.append(f"                st.px = {sx:7.3f}; st.py = {sy:6.3f}; st.pz = {sz:7.3f}; st.yaw = atan({aim_x:.2f} - st.px, -({aim_z:.2f} - st.pz))")
            out.append("            end")
        return "\n".join(out)

    mc = maps["concourse"]
    mb = maps["boneyard"]
    mo = maps["oilyard"]
    return f"""function _set_initial_map_spawn!(st::SnapSimState)::Nothing
    slot_idx = st.player_slot >= Int32(1) ? st.player_slot : Int32(1)
    is_team_mode = (st.mode_id == MODE_TDM || st.mode_id == MODE_DOM)
    alt_side = is_team_mode ? (st.player_team == Int32(2)) : ((slot_idx & Int32(1)) == Int32(0))
    s = ((slot_idx - Int32(1)) & Int32(7)) + Int32(1)
    st.py = 0.0
    if st.map_id == MAP_CONCOURSE
        if alt_side
{fmt_side(mc['spawns_ne'], mc['start_spawn'], 28.0, -5.0, True)}
        else
{fmt_side(mc['spawns_sw'], mc['start_spawn'], -25.0, 2.8, False)}
        end
        st.pitch = 0.02
    elseif st.map_id == MAP_BONEYARD
        if alt_side
{fmt_side(mb['spawns_ne'], mb['start_spawn'], 0.0, 0.0, True)}
        else
{fmt_side(mb['spawns_sw'], mb['start_spawn'], 0.0, 0.0, False)}
        end
        st.pitch = 0.02
    else
        if alt_side
{fmt_side(mo['spawns_ne'], mo['start_spawn'], 0.0, 0.0, True)}
        else
{fmt_side(mo['spawns_sw'], mo['start_spawn'], 0.0, 0.0, False)}
        end
        st.pitch = 0.02
    end
    return nothing
end
"""


def main():
    spec = json.load(open(SPEC_PATH))
    maps = spec["maps"]
    src = open(SNAPSIM_PATH).read()

    src = replace_function(src, "_build_yard09_map!", gen_map_fn("_build_yard09_map!", maps["oilyard"]))
    src = replace_function(src, "_build_concourse_map!", gen_map_fn("_build_concourse_map!", maps["concourse"]))
    src = replace_function(src, "_build_boneyard_map!", gen_map_fn("_build_boneyard_map!", maps["boneyard"]))
    src = replace_function(src, "_build_waypoints!", gen_wp_fn("_build_waypoints!", maps["oilyard"]))
    src = replace_function(src, "_build_concourse_waypoints!", gen_wp_fn("_build_concourse_waypoints!", maps["concourse"]))
    src = replace_function(src, "_build_boneyard_waypoints!", gen_wp_fn("_build_boneyard_waypoints!", maps["boneyard"]))
    src = replace_function(src, "_set_initial_map_spawn!", gen_spawns_fn(maps))

    # Upgrade lobby orbit camera to showcase full-scale 88x128 Terminal cleanly!
    orbit_pat = re.compile(
        r"    if st\.mode != Int32\(1\)\n        ang = st\.sim_time \* 0\.18\n.*?        st\.pitch = [^\n]+",
        re.DOTALL,
    )
    new_orbit = """    if st.mode != Int32(1)
        ang = st.sim_time * 0.18
        orbit_s = st.map_id == MAP_CONCOURSE ? 0.96 : (st.map_id == MAP_BONEYARD ? 0.92 : 0.86)
        st.px = sin(ang) * (st.arena_hx * orbit_s)
        st.py = st.map_id == MAP_CONCOURSE ? 24.5 : (st.map_id == MAP_BONEYARD ? 15.5 : 11.5)
        st.pz = cos(ang) * (st.arena_hz * orbit_s)
        st.eye_h = 0.0
        st.yaw = atan(0.0 - st.px, -(0.0 - st.pz))
        st.pitch = st.map_id == MAP_CONCOURSE ? -0.36 : -0.30"""
    if orbit_pat.search(src):
        src = orbit_pat.sub(new_orbit, src, count=1)
        print("[Sync] Upgraded lobby orbit camera for full-scale 88x128 Terminal!")

    with open(SNAPSIM_PATH, "w") as f:
        f.write(src)
    print(f"[Sync] Successfully synced all 3 maps, navgraphs, flags & spawns into {SNAPSIM_PATH}")


if __name__ == "__main__":
    main()

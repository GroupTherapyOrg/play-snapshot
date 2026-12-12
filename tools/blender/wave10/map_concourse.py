"""
Wave 10 / V5 Certified 1:1 Verbatim MW2 Terminal (mp_terminal) — "Concourse" (map_id = 1)
Playable footprint: 128m (X: -64..+64 West-to-East) x 88m (Z: -44..+44 North-to-South)

Certified V5 Architecture:
  - True quarter-circle curved Atrium skylight dome (radial steel ribs, inner hub collar, outer curved curb, solid roof surround)
  - Single continuous lofted aerodynamic 38m rear-engined widebody airliner + sealed 6-pane transparent cockpit windshield + open rear tail exit + sculpted 2-part cabin seats & interior oval windows
  - Unmistakable open Broken Window bay (jagged glass shards, 3.5m clear approach lane) vs crystal-clear Fresnel glass curtain walls
  - 1:1 MW2 room footprints: twin single-arch Security Metal Detectors + outer X-ray alcoves, South Atrium Inverted-T kiosk, Bookstore L-shelf + sealed lintel, 45-deg SW diagonal facade, South Lobby north wall, Burger Town NW kitchen notch + diner booths, lowered Upper Lounge T-Desk exposing all 3 parallel escalators, Lower Lounge 45-deg NE glass corner + solid wedge, low-profile Red Top skylight, solid West AC Awning block, unblocked smooth orange emergency slide, closed 45-deg SE perimeter fence & swept-wing 2nd Airliner.
"""

import math
from common import (
    IN_BLENDER, W, MapBuilder, weather_fn, alum_fn, smoothstep,
    MAT_SAND, MAT_CONC, MAT_RUST, MAT_HAZARD, MAT_STEEL, MAT_OLIVE,
    MAT_BLUE, MAT_GUNMET, MAT_CLOTH, MAT_GLASS, MAT_WOOD_M, MAT_DRUM,
    MAT_POLYMER, MAT_ARCH, MAT_STRUCT, MAT_EMISS,
    COL_CONC, COL_CORR, COL_STEEL, COL_WOOD, COL_BLUE_CORR, COL_PROP, COL_LADDER,
)

if IN_BLENDER:
    import bmesh
    from mathutils import Vector, noise


def _add_dpe_crate(m, x0, x1, y0, y1, z0, z1, label="dpe_crate", col_mat=COL_STEEL):
    """Iconic MW2 Terminal blue steel DPE-0009 air-freight container with silver aluminum corner frames & stencil band."""
    m.col(x0, x1, y0, y1, z0, z1, col_mat, label=label)
    if m.spec_only:
        return
    cx, cy, cz = 0.5 * (x0 + x1), 0.5 * (y0 + y1), 0.5 * (z0 + z1)
    hx, hy, hz = 0.5 * (x1 - x0), 0.5 * (y1 - y0), 0.5 * (z1 - z0)
    c_frame = (0.78, 0.81, 0.85)
    c_band = (0.86, 0.87, 0.89)
    m.b.add_box(W(cx, cy, cz), (hx - 0.04, hy - 0.04, hz - 0.04), (0.28, 0.43, 0.58), MAT_STRUCT, bevel=0.015)
    fw = 0.055
    for sx in (x0 + fw, x1 - fw):
        for sz in (z0 + fw, z1 - fw):
            m.b.add_box(W(sx, cy, sz), (fw, hy, fw), c_frame, MAT_STRUCT)
    for sy in (y0 + fw, y1 - fw):
        for sx in (x0 + fw, x1 - fw):
            m.b.add_box(W(sx, sy, cz), (fw, fw, hz), c_frame, MAT_STRUCT)
        for sz in (z0 + fw, z1 - fw):
            m.b.add_box(W(cx, sy, sz), (hx, fw, fw), c_frame, MAT_STRUCT)
    if hy > 0.55:
        by = y1 - 0.34
        m.b.add_box(W(cx, by, z0 + 0.025), (hx * 0.52, 0.14, 0.018), c_band, MAT_ARCH)
        m.b.add_box(W(cx, by, z1 - 0.025), (hx * 0.52, 0.14, 0.018), c_band, MAT_ARCH)
        m.b.add_box(W(x0 + 0.025, by, cz), (0.018, 0.14, hz * 0.52), c_band, MAT_ARCH)
        m.b.add_box(W(x1 - 0.025, by, cz), (0.018, 0.14, hz * 0.52), c_band, MAT_ARCH)


def _add_police_cruiser(m, cx, cz, axis='X', y0=0.0, label="police_car"):
    """Authentic 4.8m Airport Security Police Cruiser with raked windshield, wheel wells, bumper trim & lightbar."""
    L, Wd, H = 4.80, 1.92, 1.48
    if axis == 'X':
        m.col(cx - 0.5 * L, cx + 0.5 * L, y0, y0 + H, cz - 0.5 * Wd, cz + 0.5 * Wd, COL_STEEL, label=label)
    else:
        m.col(cx - 0.5 * Wd, cx + 0.5 * Wd, y0, y0 + H, cz - 0.5 * L, cz + 0.5 * L, COL_STEEL, label=label)
    if m.spec_only:
        return
    c_blk  = (0.11, 0.12, 0.14)
    c_wht  = (0.91, 0.92, 0.94)
    c_chr  = (0.72, 0.75, 0.79)
    c_gl   = (0.16, 0.24, 0.32)
    c_red  = (2.10, 0.22, 0.18)
    c_blu  = (0.20, 0.65, 2.25)
    c_head = (1.85, 1.78, 1.50)
    c_tail = (1.65, 0.14, 0.12)

    def bx(dx, dy, dz, hx, hy, hz, col, mat, bev=0.02, rot=(0.0, 0.0, 0.0)):
        if axis == 'X':
            m.b.add_box(W(cx + dx, y0 + dy, cz + dz), (hx, hy, hz), col, mat, bevel=bev, rot_xyz=rot)
        else:
            m.b.add_box(W(cx + dz, y0 + dy, cz + dx), (hz, hy, hx), col, mat, bevel=bev, rot_xyz=rot)

    def wheel(dx, dz):
        if axis == 'X':
            m.b.add_cyl(W(cx + dx, y0 + 0.36, cz + dz - 0.13), W(cx + dx, y0 + 0.36, cz + dz + 0.13), 0.36, 0.36, segs=14, color=c_blk, mat_id=MAT_POLYMER)
            m.b.add_cyl(W(cx + dx, y0 + 0.36, cz + dz - 0.14), W(cx + dx, y0 + 0.36, cz + dz + 0.14), 0.21, 0.21, segs=10, color=c_chr, mat_id=MAT_STEEL)
        else:
            m.b.add_cyl(W(cx + dz - 0.13, y0 + 0.36, cz + dx), W(cx + dz + 0.13, y0 + 0.36, cz + dx), 0.36, 0.36, segs=14, color=c_blk, mat_id=MAT_POLYMER)
            m.b.add_cyl(W(cx + dz - 0.14, y0 + 0.36, cz + dx), W(cx + dz + 0.14, y0 + 0.36, cz + dx), 0.21, 0.21, segs=10, color=c_chr, mat_id=MAT_STEEL)

    bx(0.0, 0.42, 0.0, 2.34, 0.18, 0.90, c_blk, MAT_STRUCT, 0.02)
    bx(-1.58, 0.66, 0.0, 0.78, 0.23, 0.90, c_blk, MAT_ARCH, 0.03)
    bx(-2.12, 0.58, 0.0, 0.28, 0.17, 0.88, c_blk, MAT_ARCH, 0.03)
    bx( 0.02, 0.72, 0.0, 0.92, 0.26, 0.92, c_wht, MAT_ARCH, 0.02)
    bx( 1.62, 0.68, 0.0, 0.74, 0.23, 0.90, c_blk, MAT_ARCH, 0.03)
    bx( 0.05, 1.36, 0.0, 0.84, 0.08, 0.75, c_wht, MAT_ARCH, 0.03)
    for px_p in (-0.82, 0.05, 0.90):
        for pz_p in (-0.77, 0.77):
            bx(px_p, 1.14, pz_p, 0.06, 0.24, 0.05, c_blk, MAT_STRUCT, 0.01)
    # Raked front & rear windshields
    rake = (0.0, 0.0, -0.34) if axis == 'X' else (0.34, 0.0, 0.0)
    rake_r = (0.0, 0.0, 0.30) if axis == 'X' else (-0.30, 0.0, 0.0)
    bx(-0.92, 1.14, 0.0, 0.04, 0.26, 0.74, c_gl, MAT_GLASS, 0.0, rot=rake)
    bx( 0.98, 1.14, 0.0, 0.04, 0.25, 0.74, c_gl, MAT_GLASS, 0.0, rot=rake_r)
    bx( 0.04, 1.14, -0.79, 0.80, 0.21, 0.04, c_gl, MAT_GLASS, 0.0)
    bx( 0.04, 1.14,  0.79, 0.80, 0.21, 0.04, c_gl, MAT_GLASS, 0.0)
    bx(-2.38, 0.44, 0.0, 0.08, 0.12, 0.92, c_chr, MAT_STEEL, 0.01)
    bx( 2.38, 0.46, 0.0, 0.08, 0.12, 0.92, c_chr, MAT_STEEL, 0.01)
    bx(-2.46, 0.66, -0.34, 0.06, 0.22, 0.05, c_blk, MAT_STEEL, 0.01)
    bx(-2.46, 0.66,  0.34, 0.06, 0.22, 0.05, c_blk, MAT_STEEL, 0.01)
    bx(-2.46, 0.68,  0.00, 0.04, 0.04, 0.36, c_blk, MAT_STEEL, 0.01)
    for sz_l in (-0.64, 0.64):
        bx(-2.37, 0.68, sz_l, 0.03, 0.09, 0.18, c_head, MAT_EMISS, 0.0)
        bx( 2.37, 0.70, sz_l, 0.03, 0.09, 0.20, c_tail, MAT_EMISS, 0.0)
    bx(0.05, 1.48, -0.34, 0.15, 0.07, 0.28, c_red, MAT_EMISS, 0.01)
    bx(0.05, 1.48,  0.00, 0.15, 0.07, 0.10, c_wht, MAT_STRUCT, 0.01)
    bx(0.05, 1.48,  0.34, 0.15, 0.07, 0.28, c_blu, MAT_EMISS, 0.01)
    for wx_p in (-1.45, 1.48):
        for wz_p in (-0.86, 0.86):
            wheel(wx_p, wz_p)


def _add_tri_prism(bm_builder, pts_xz, y0, y1, color, mat_id):
    """Extrude a convex/simple 2D polygon in (x, z) vertically from y0 to y1."""
    if not IN_BLENDER or len(pts_xz) < 3:
        return
    bm = bmesh.new()
    bot = [bm.verts.new(W(px, y0, pz)) for (px, pz) in pts_xz]
    top = [bm.verts.new(W(px, y1, pz)) for (px, pz) in pts_xz]
    bm.faces.new(tuple(reversed(bot)))
    bm.faces.new(tuple(top))
    n = len(pts_xz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm_builder._finalize_bm(bm, color, mat_id, smooth_deg=25.0)


def _add_angled_fence(m, x0, z0, x1, z1, curb_h=0.45, total_h=4.6, post_step=3.5, label="fence_diag"):
    """Closed diagonal chainlink perimeter fence with stepped colliders + crisp posts, rails & cross-braces."""
    dx, dz = x1 - x0, z1 - z0
    length = math.hypot(dx, dz)
    rot_y = math.atan2(dz, dx)
    n_col = max(8, int(round(length / 1.35)))
    for i in range(n_col):
        t0, t1 = i / float(n_col), (i + 1) / float(n_col)
        xa, za = x0 + dx * t0, z0 + dz * t0
        xb, zb = x0 + dx * t1, z0 + dz * t1
        m.col(min(xa, xb) - 0.25, max(xa, xb) + 0.25, 0.0, total_h,
              min(za, zb) - 0.25, max(za, zb) + 0.25, COL_CONC, label=f"{label}_{i}")
    if m.spec_only:
        return
    mx, mz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
    m.b.add_box(W(mx, 0.5 * curb_h, mz), (0.5 * length, 0.5 * curb_h, 0.22), (0.58, 0.54, 0.46), MAT_CONC, bevel=0.02, rot_xyz=(0.0, rot_y, 0.0))
    n = max(2, int(round(length / post_step)))
    c_post = (0.36, 0.38, 0.40)
    for i in range(n + 1):
        t = i / float(n)
        px, pz = x0 + dx * t, z0 + dz * t
        m.b.add_cyl(W(px, curb_h, pz), W(px, total_h, pz), 0.055, 0.055, segs=6, color=c_post, mat_id=MAT_STEEL)
    for ry in (curb_h + 0.08, 0.5 * (curb_h + total_h), total_h - 0.08):
        m.b.add_cyl(W(x0, ry, z0), W(x1, ry, z1), 0.036, 0.036, segs=6, color=c_post, mat_id=MAT_STEEL)
    for i in range(n):
        t0, t1 = i / float(n), (i + 1) / float(n)
        xa, za = x0 + dx * t0, z0 + dz * t0
        xb, zb = x0 + dx * t1, z0 + dz * t1
        m.b.add_cyl(W(xa, curb_h + 0.1, za), W(xb, total_h - 0.1, zb), 0.018, 0.018, segs=4, color=(0.48, 0.50, 0.53), mat_id=MAT_STEEL)
        m.b.add_cyl(W(xb, curb_h + 0.1, zb), W(xa, total_h - 0.1, za), 0.018, 0.018, segs=4, color=(0.48, 0.50, 0.53), mat_id=MAT_STEEL)


def _add_glass_wall_x(m, x, y0, y1, z0, z1, mullion_step=3.2, col_mat=COL_STEEL, label="glass_x",
                      sill_h=0.22, head_h=0.22, gap_zs=None, tint=(0.42, 0.62, 0.74), broken_shards=False):
    """Floor-to-ceiling transparent architectural glass curtain wall running along Z at fixed X."""
    gap_zs = gap_zs or []
    pts = [z0, z1]
    for ga, gb in gap_zs:
        if z0 < ga < z1:
            pts.append(ga)
        if z0 < gb < z1:
            pts.append(gb)
    pts = sorted(set(pts))

    c_mull = (0.20, 0.23, 0.27)
    for seg_i, (za, zb) in enumerate(zip(pts[:-1], pts[1:])):
        zm = 0.5 * (za + zb)
        in_gap = any(ga - 0.01 <= zm <= gb + 0.01 for ga, gb in gap_zs)
        if in_gap:
            if not m.spec_only:
                m.b.add_box(W(x, 0.5 * (y0 + y1), za), (0.11, 0.5 * (y1 - y0), 0.09), c_mull, MAT_STRUCT)
                m.b.add_box(W(x, 0.5 * (y0 + y1), zb), (0.11, 0.5 * (y1 - y0), 0.09), c_mull, MAT_STRUCT)
                m.b.add_box(W(x, y1 - 0.5 * head_h, zm), (0.12, 0.5 * head_h, 0.5 * (zb - za)), c_mull, MAT_STRUCT)
                m.b.add_box(W(x, y0 + 0.07, zm), (0.11, 0.07, 0.5 * (zb - za)), c_mull, MAT_STRUCT)
                yt = y0 + 3.25
                if yt < y1 - head_h - 0.3:
                    m.b.add_box(W(x, yt, zm), (0.09, 0.06, 0.5 * (zb - za)), c_mull, MAT_STRUCT)
                    m.b.add_box(W(x, 0.5 * (yt + y1 - head_h), zm), (0.032, 0.5 * (y1 - head_h - yt), 0.5 * (zb - za) - 0.04), tint, MAT_GLASS)
                if broken_shards and IN_BLENDER:
                    # Crisp triangular jagged broken-glass shards clinging to the empty broken-window perimeter!
                    c_shard = (0.72, 0.88, 0.96)
                    for tri_pts in [
                        [(x, y0 + 0.14, za + 0.08), (x, y0 + 0.68, za + 0.08), (x, y0 + 0.14, za + 0.52)],
                        [(x, y0 + 0.14, zb - 0.08), (x, y0 + 0.55, zb - 0.08), (x, y0 + 0.14, zb - 0.44)],
                        [(x, yt - 0.06, za + 0.08), (x, yt - 0.58, za + 0.08), (x, yt - 0.06, za + 0.48)],
                        [(x, yt - 0.06, zb - 0.08), (x, yt - 0.62, zb - 0.08), (x, yt - 0.06, zb - 0.46)],
                        [(x, yt - 0.06, zm - 0.35), (x, yt - 0.32, zm - 0.08), (x, yt - 0.06, zm + 0.18)],
                    ]:
                        bm = bmesh.new()
                        v_a = [bm.verts.new(W(p[0] - 0.018, p[1], p[2])) for p in tri_pts]
                        v_b = [bm.verts.new(W(p[0] + 0.018, p[1], p[2])) for p in tri_pts]
                        bm.faces.new(tuple(v_a))
                        bm.faces.new(tuple(reversed(v_b)))
                        for ki in range(3):
                            kj = (ki + 1) % 3
                            bm.faces.new((v_a[ki], v_a[kj], v_b[kj], v_b[ki]))
                        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
                        m.b._finalize_bm(bm, c_shard, MAT_GLASS, smooth_deg=15.0)
                    # Scattered broken glass chips along the floor sill
                    for gx_s, gz_s in [(x - 0.42, za + 0.6), (x - 0.65, zm), (x - 0.32, zb - 0.5), (x + 0.35, zm + 0.25)]:
                        m.b.add_box(W(gx_s, y0 + 0.015, gz_s), (0.09, 0.012, 0.07), c_shard, MAT_GLASS, rot_xyz=(0.0, 0.6, 0.0))
            continue
        if col_mat is not None:
            m.col(x - 0.08, x + 0.08, y0, y1, za, zb, col_mat, label=f"{label}_{seg_i}")
        if not m.spec_only:
            m.b.add_box(W(x, y0 + 0.5 * sill_h, zm), (0.12, 0.5 * sill_h, 0.5 * (zb - za)), c_mull, MAT_STRUCT)
            m.b.add_box(W(x, y1 - 0.5 * head_h, zm), (0.12, 0.5 * head_h, 0.5 * (zb - za)), c_mull, MAT_STRUCT)
            ym = y0 + 0.62 * (y1 - y0)
            m.b.add_box(W(x, ym, zm), (0.09, 0.06, 0.5 * (zb - za)), c_mull, MAT_STRUCT)
            n_m = max(1, int(round((zb - za) / mullion_step)))
            for k in range(n_m + 1):
                zk = za + (zb - za) * (k / float(n_m))
                m.b.add_box(W(x, 0.5 * (y0 + y1), zk), (0.10, 0.5 * (y1 - y0), 0.065), c_mull, MAT_STRUCT)
            m.b.add_box(W(x, 0.5 * (y0 + sill_h + y1 - head_h), zm),
                        (0.032, 0.5 * (y1 - y0 - sill_h - head_h), 0.5 * (zb - za) - 0.04),
                        tint, MAT_GLASS)


def _add_glass_wall_z(m, z, y0, y1, x0, x1, mullion_step=3.4, col_mat=COL_STEEL, label="glass_z",
                      sill_h=0.22, head_h=0.22, gap_xs=None, tint=(0.42, 0.62, 0.74), transom_y=None):
    """Floor-to-ceiling transparent architectural glass curtain wall running along X at fixed Z."""
    gap_xs = gap_xs or []
    pts = [x0, x1]
    for ga, gb in gap_xs:
        if x0 < ga < x1:
            pts.append(ga)
        if x0 < gb < x1:
            pts.append(gb)
    pts = sorted(set(pts))

    c_mull = (0.20, 0.23, 0.27)
    for seg_i, (xa, xb) in enumerate(zip(pts[:-1], pts[1:])):
        xm = 0.5 * (xa + xb)
        in_gap = any(ga - 0.01 <= xm <= gb + 0.01 for ga, gb in gap_xs)
        if in_gap:
            if not m.spec_only:
                m.b.add_box(W(xa, 0.5 * (y0 + y1), z), (0.09, 0.5 * (y1 - y0), 0.11), c_mull, MAT_STRUCT)
                m.b.add_box(W(xb, 0.5 * (y0 + y1), z), (0.09, 0.5 * (y1 - y0), 0.11), c_mull, MAT_STRUCT)
                m.b.add_box(W(xm, y1 - 0.5 * head_h, z), (0.5 * (xb - xa), 0.5 * head_h, 0.12), c_mull, MAT_STRUCT)
                if transom_y is not None and transom_y < y1 - head_h - 0.2:
                    m.b.add_box(W(xm, transom_y, z), (0.5 * (xb - xa), 0.07, 0.11), c_mull, MAT_STRUCT)
                    m.b.add_box(W(xm, 0.5 * (transom_y + y1 - head_h), z),
                                (0.5 * (xb - xa) - 0.05, 0.5 * (y1 - head_h - transom_y) - 0.04, 0.032),
                                tint, MAT_GLASS)
            continue
        if col_mat is not None:
            m.col(xa, xb, y0, y1, z - 0.08, z + 0.08, col_mat, label=f"{label}_{seg_i}")
        if not m.spec_only:
            m.b.add_box(W(xm, y0 + 0.5 * sill_h, z), (0.5 * (xb - xa), 0.5 * sill_h, 0.12), c_mull, MAT_STRUCT)
            m.b.add_box(W(xm, y1 - 0.5 * head_h, z), (0.5 * (xb - xa), 0.5 * head_h, 0.12), c_mull, MAT_STRUCT)
            ym = y0 + 0.62 * (y1 - y0)
            m.b.add_box(W(xm, ym, z), (0.5 * (xb - xa), 0.06, 0.09), c_mull, MAT_STRUCT)
            n_m = max(1, int(round((xb - xa) / mullion_step)))
            for k in range(n_m + 1):
                xk = xa + (xb - xa) * (k / float(n_m))
                m.b.add_box(W(xk, 0.5 * (y0 + y1), z), (0.065, 0.5 * (y1 - y0), 0.10), c_mull, MAT_STRUCT)
            m.b.add_box(W(xm, 0.5 * (y0 + sill_h + y1 - head_h), z),
                        (0.5 * (xb - xa) - 0.04, 0.5 * (y1 - y0 - sill_h - head_h), 0.032),
                        tint, MAT_GLASS)


def _add_lofted_airliner_nose(m, x_join, x_tip, pz_c, pcy, prx, pry, PL, c_alum, c_crimson, c_dark, c_cockpit_gl):
    """Single continuous aerodynamic bmesh lofted nose cone with seamless fuselage fairing,
    carved panoramic 6-pane translucent cockpit windshield, and 100% sealed interior ceiling deck."""
    if not IN_BLENDER:
        return
    segs = 24
    # Profile stations from fuselage join (x_join = 20.5) forward to radome tip (x_tip = 16.0)
    stations = [
        # (x, rx, ry, cy_offset) — realistic Boeing/MD-80 nose droop sitting cleanly BELOW ws_y0 (4.88m) forward of windshield!
        (x_join,        prx,        pry,        0.00),
        (x_join - 0.90, prx * 0.95, pry * 0.95, -0.06),
        (x_join - 1.85, prx * 0.84, pry * 0.84, -0.18),
        (x_join - 2.75, prx * 0.62, 1.06,       -1.18),
        (x_join - 3.55, prx * 0.42, 0.74,       -1.26),
        (x_join - 4.15, prx * 0.24, 0.42,       -1.28),
        (x_tip,         0.20,       0.20,       -1.28),
    ]
    thick = 0.16
    ws_y0, ws_y1 = PL + 0.96, PL + 2.04  # Open panoramic windshield band (4.88..5.96m)

    for st_i in range(len(stations) - 1):
        xa, rxa, rya, dya = stations[st_i]
        xb, rxb, ryb, dyb = stations[st_i + 1]
        xm = 0.5 * (xa + xb)
        for s in range(segs):
            a0 = (s / float(segs)) * 2.0 * math.pi
            a1 = ((s + 1) / float(segs)) * 2.0 * math.pi
            am = 0.5 * (a0 + a1)
            ym_a = (pcy + dya) + rya * math.sin(am)
            ym_b = (pcy + dyb) + ryb * math.sin(am)
            ym = 0.5 * (ym_a + ym_b)
            # Keep panoramic cockpit windshield 100% unobstructed across stations 0..2 (ZERO nose shell clipping across glass!)
            if st_i <= 2 and (max(ym_a, ym_b) > ws_y0 - 0.06) and (min(ym_a, ym_b) < ws_y1 + 0.08):
                continue
            bm = bmesh.new()
            def ring_pt(xv, rxv, ryv, dyv, ang, inset=0.0):
                rx_e = max(0.05, rxv - inset)
                ry_e = max(0.05, ryv - inset)
                return W(xv, (pcy + dyv) + ry_e * math.sin(ang), pz_c + rx_e * math.cos(ang))
            vs = [
                bm.verts.new(ring_pt(xa, rxa, rya, dya, a0, 0.0)),
                bm.verts.new(ring_pt(xa, rxa, rya, dya, a1, 0.0)),
                bm.verts.new(ring_pt(xb, rxb, ryb, dyb, a1, 0.0)),
                bm.verts.new(ring_pt(xb, rxb, ryb, dyb, a0, 0.0)),
                bm.verts.new(ring_pt(xa, rxa, rya, dya, a0, thick)),
                bm.verts.new(ring_pt(xa, rxa, rya, dya, a1, thick)),
                bm.verts.new(ring_pt(xb, rxb, ryb, dyb, a1, thick)),
                bm.verts.new(ring_pt(xb, rxb, ryb, dyb, a0, thick)),
            ]
            bm.faces.new((vs[0], vs[1], vs[2], vs[3]))
            bm.faces.new((vs[7], vs[6], vs[5], vs[4]))
            bm.faces.new((vs[0], vs[4], vs[5], vs[1]))
            bm.faces.new((vs[2], vs[6], vs[7], vs[3]))
            bm.faces.new((vs[0], vs[3], vs[7], vs[4]))
            bm.faces.new((vs[1], vs[5], vs[6], vs[2]))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            col_use = (0.91, 0.92, 0.94) if st_i >= 3 else (0.89, 0.90, 0.92)
            m.b._finalize_bm(bm, col_use, MAT_ARCH, smooth_deg=48.0)

    # Smooth rounded radome tip cap at x_tip
    m.b.add_sphere(W(x_tip + 0.06, pcy - 1.28, pz_c), (0.34, 0.22, 0.22), (0.20, 0.22, 0.26), mat_id=MAT_POLYMER, segs=12, rings=8)

    # 100% SEALED interior cockpit ceiling deck & upper brow slab (ZERO blue sky triangle gap!)
    seal_pts = [
        (x_join + 0.15, pz_c - 2.35),
        (x_join - 0.90, pz_c - 2.22),
        (x_join - 1.90, pz_c - 1.75),
        (x_join - 2.70, pz_c - 0.90),
        (x_join - 2.70, pz_c + 0.90),
        (x_join - 1.90, pz_c + 1.75),
        (x_join - 0.90, pz_c + 2.22),
        (x_join + 0.15, pz_c + 2.35),
    ]
    _add_tri_prism(m.b, seal_pts, ws_y1 - 0.04, ws_y1 + 0.36, (0.86, 0.88, 0.90), MAT_ARCH)
    # Sealed lower cockpit subfloor shelf right beneath windshield sill
    _add_tri_prism(m.b, seal_pts, PL - 0.28, ws_y0 + 0.04, (0.20, 0.22, 0.26), MAT_STRUCT)

    # 6-PANE WRAPAROUND DARK-TINTED TRANSPARENT MAT_GLASS COCKPIT WINDSHIELD (flush into lofted nose!)
    cockpit_pts = [
        (x_join + 0.02, pz_c - 2.42),
        (x_join - 0.90, pz_c - 2.22),
        (x_join - 1.85, pz_c - 1.68),
        (x_join - 2.55, pz_c - 0.72),
        (x_join - 2.55, pz_c + 0.72),
        (x_join - 1.85, pz_c + 1.68),
        (x_join - 0.90, pz_c + 2.22),
        (x_join + 0.02, pz_c + 2.42),
    ]
    wy_mid = 0.5 * (ws_y0 + ws_y1)
    wy_h = 0.5 * (ws_y1 - ws_y0) + 0.02
    for (pxa, pza), (pxb, pzb) in zip(cockpit_pts[:-1], cockpit_pts[1:]):
        mx_p, mz_p = 0.5 * (pxa + pxb), 0.5 * (pza + pzb)
        dx_p, dz_p = pxb - pxa, pzb - pza
        seg_len = math.hypot(dx_p, dz_p)
        rot_p = math.atan2(dz_p, dx_p)
        m.b.add_box(W(mx_p, wy_mid, mz_p), (0.5 * seg_len - 0.02, wy_h, 0.036), c_cockpit_gl, MAT_GLASS, rot_xyz=(0.0, rot_p, 0.0))
        m.b.add_box(W(mx_p, ws_y0 - 0.02, mz_p), (0.5 * seg_len + 0.03, 0.06, 0.11), c_dark, MAT_STRUCT, rot_xyz=(0.0, rot_p, 0.0))
        m.b.add_box(W(mx_p, ws_y1 + 0.02, mz_p), (0.5 * seg_len + 0.03, 0.06, 0.11), c_dark, MAT_STRUCT, rot_xyz=(0.0, rot_p, 0.0))
        m.b.add_box(W(pxa, wy_mid, pza), (0.06, wy_h + 0.06, 0.06), c_dark, MAT_STRUCT)
    m.b.add_box(W(cockpit_pts[-1][0], wy_mid, cockpit_pts[-1][1]), (0.06, wy_h + 0.06, 0.06), c_dark, MAT_STRUCT)

    # Detailed Cockpit Avionics Glare-Shield (low profile PL + 0.88m so downward Apron/Red Top sightlines are WIDE OPEN!)
    m.b.add_box(W(x_join - 1.55, PL + 0.84, pz_c), (0.48, 0.06, 1.55), (0.14, 0.16, 0.19), MAT_POLYMER)
    m.b.add_box(W(x_join - 1.38, PL + 0.58, pz_c), (0.28, 0.24, 1.48), (0.18, 0.20, 0.24), MAT_STRUCT)
    # Glowing Flight Instrument MFD Screens + Center Throttle Quadrant + Dual Control Yokes
    for dz_mfd in (-0.95, -0.48, 0.48, 0.95):
        col_scr = (0.28, 1.45, 1.90) if abs(dz_mfd) > 0.7 else (1.80, 1.25, 0.28)
        m.b.add_box(W(x_join - 1.10, PL + 0.72, pz_c + dz_mfd), (0.03, 0.11, 0.18), col_scr, MAT_EMISS)
    # Center pedestal & twin thrust levers
    m.b.add_box(W(x_join - 0.95, PL + 0.44, pz_c), (0.52, 0.34, 0.24), (0.16, 0.18, 0.21), MAT_STRUCT)
    for dt_z in (-0.06, 0.06):
        m.b.add_cyl(W(x_join - 1.02, PL + 0.76, pz_c + dt_z), W(x_join - 1.12, PL + 0.96, pz_c + dt_z), 0.018, 0.018, segs=6, color=(0.74, 0.76, 0.80), mat_id=MAT_STEEL)
        m.b.add_box(W(x_join - 1.12, PL + 0.97, pz_c + dt_z), (0.04, 0.03, 0.045), c_dark, MAT_POLYMER)
    # Dual control yokes & compact low-back pilot seats pushed neatly out of sniper walk-up lane
    for sgn_p in (-0.82, 0.82):
        m.b.add_cyl(W(x_join - 0.95, PL + 0.05, pz_c + sgn_p), W(x_join - 0.95, PL + 0.72, pz_c + sgn_p), 0.03, 0.03, segs=8, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_box(W(x_join - 0.95, PL + 0.76, pz_c + sgn_p), (0.03, 0.04, 0.22), c_dark, MAT_POLYMER)
        m.b.add_box(W(x_join - 0.18, PL + 0.36, pz_c + sgn_p), (0.24, 0.08, 0.24), (0.20, 0.22, 0.27), MAT_CLOTH)
        m.b.add_box(W(x_join + 0.02, PL + 0.62, pz_c + sgn_p), (0.07, 0.26, 0.24), (0.20, 0.22, 0.27), MAT_CLOTH)


def build_concourse(spec_only=False):
    hx, hz = 64.0, 44.0
    U  = 3.66   # Upper Terminal Concourse elevation (12 ft above Apron/Lower Lounge)
    MW = 3.05   # Maintenance West Awning / AC Jump Deck
    JB = 3.82   # Boarding Jetbridge deck elevation
    PL = 3.92   # FLUGRUGER Airliner cabin floor elevation
    MR = 6.50   # Maintenance Shed Walkable Roof ("Red Top") + High Ladder Catwalk
    RF = 9.40   # Terminal Roof Deck & Recessed Skylight Vault elevation

    m = MapBuilder("concourse", hx, hz, spec_only=spec_only)

    # Authentic Zakhaev International Airport Palette
    c_arch     = (0.86, 0.87, 0.88)   # Architectural exterior travertine/concrete
    c_wall_in  = (0.83, 0.81, 0.77)   # Warm cream airport interior plaster
    c_roof_top = (0.52, 0.55, 0.59)   # Titanium-grey flat airport roof membrane
    c_roof_fas = (0.24, 0.27, 0.32)   # Crisp dark charcoal roof fascia & trusses
    c_slate    = (0.22, 0.26, 0.32)
    c_navy     = (0.14, 0.21, 0.35)
    c_steel    = (0.46, 0.50, 0.55)
    c_dark     = (0.16, 0.18, 0.22)
    c_conc     = (0.61, 0.62, 0.64)
    c_wood     = (0.48, 0.31, 0.19)
    c_mahog    = (0.33, 0.18, 0.11)
    c_burger_r = (0.78, 0.15, 0.14)   # Iconic Burger Town crimson
    c_burger_y = (0.94, 0.73, 0.14)   # Iconic Burger Town gold
    c_redtop   = (0.62, 0.20, 0.18)   # Maintenance "Red Top" fascia trim
    c_cosmet   = (0.78, 0.70, 0.65)   # Cosmetics / Duty-Free warm champagne marble
    c_orange   = (0.94, 0.44, 0.08)   # Safety orange inflatable emergency slide & fuel tanker
    c_yellow   = (0.88, 0.68, 0.15)
    c_alum     = alum_fn((0.90, 0.91, 0.93), oil=0.04)
    c_crimson  = (0.68, 0.13, 0.14)   # FLUGRUGER airliner red livery stripe
    c_led      = (1.68, 1.84, 2.00)
    c_warm     = (1.95, 1.56, 0.90)
    c_cyan     = (0.38, 1.50, 2.00)
    c_amber    = (1.98, 1.30, 0.30)
    c_green    = (0.26, 1.65, 0.48)
    c_glass    = (0.44, 0.64, 0.76)

    # =========================================================================
    # 1. PLAYABLE GROUND FLOOR (y = 0.0: Tarmac Apron & Lower Lounge Tiles)
    # =========================================================================
    def ground_col(co, n):
        x, z = co.x, -co.z
        if 13.5 <= x <= 61.5 and -43.0 <= z <= -16.5:
            chk = (int(math.floor(x / 1.8)) + int(math.floor(z / 1.8))) & 1
            return (0.74, 0.76, 0.79) if chk == 0 else (0.66, 0.69, 0.73)
        n = 0.0
        if IN_BLENDER:
            n = noise.noise(Vector((x * 0.09, z * 0.09, 1.4)))
        s = 0.56 + 0.045 * n
        return (s, s + 0.01, s + 0.02)

    def ground_mat(x, z):
        if 13.5 <= x <= 61.5 and -43.0 <= z <= -16.5:
            return MAT_ARCH
        return MAT_CONC

    m.add_playable_floor_grid(hx, hz, ground_col, ground_mat, nx=48, nz=36)

    # Crisp Sharp Apron Diagonal White Safety Hatching & Yellow Taxiway Lead-In Lines (ZERO blurry vertex-color smears!)
    if not spec_only:
        c_hatch = (0.86, 0.85, 0.81)
        c_yel_p = (0.90, 0.71, 0.16)
        for i in range(13):
            hx_s = 12.0 + i * 2.8
            m.b.add_box(W(hx_s, 0.011, 28.6), (0.48, 0.010, 1.9), c_hatch, MAT_ARCH, rot_xyz=(0.0, 0.65, 0.0))
        for i in range(11):
            hz_s = -21.5 + i * 2.3
            m.b.add_box(W(51.5, 0.011, hz_s), (2.0, 0.010, 0.44), c_hatch, MAT_ARCH, rot_xyz=(0.0, 0.65, 0.0))
        for i in range(7):
            hx_s = 15.0 + i * 2.6
            m.b.add_box(W(hx_s, 0.011, 10.6), (0.44, 0.010, 1.55), c_hatch, MAT_ARCH, rot_xyz=(0.0, 0.65, 0.0))
        # Crisp painted taxi lead-in lines
        m.b.add_box(W(36.0, 0.012, 16.0), (22.0, 0.010, 0.18), c_yel_p, MAT_ARCH)
        m.b.add_box(W(19.2, 0.012, 16.0), (0.20, 0.010, 1.85), c_yel_p, MAT_ARCH)
        m.b.add_box(W(31.2, 0.012,  2.5), (0.16, 0.010, 17.5), c_yel_p, MAT_ARCH)
        m.b.add_box(W(11.5, 0.012,  4.0), (2.2,  0.010, 0.16), c_yel_p, MAT_ARCH)
        m.b.add_box(W(54.5, 0.012, -29.5), (2.6, 0.010, 0.16), c_yel_p, MAT_ARCH)

    # =========================================================================
    # 2. UPPER TERMINAL CONCOURSE STRUCTURAL DECK (y = 3.66m) + GROUNDING WALLS
    # =========================================================================
    # Exact 1:1 silhouette matching official minimap (trimmed cleanly at Security Office & 45-deg SW chamfer!)
    m.box(-64.0, -37.0, U - 0.38, U, -10.0,  16.8, (0.79, 0.81, 0.84), MAT_CONC, col_mat=COL_CONC, label="up_deck_sec")
    m.box(-47.4, -37.0, U - 0.38, U,  16.8,  28.0, (0.79, 0.81, 0.84), MAT_CONC, col_mat=COL_CONC, label="up_deck_secoff")
    m.box(-37.0,   5.3, U - 0.38, U, -10.0,  29.0, (0.79, 0.81, 0.84), MAT_CONC, col_mat=COL_CONC, label="up_deck_atr")
    # Chamfered SW Gift Shop + South Lobby deck (8 tight clipped strips strictly inside 45-deg SW facade — ZERO protruding teeth!)
    for d_i in range(8):
        z_a = 28.8 + (42.4 - 28.8) * (d_i / 8.0)
        z_b = 28.8 + (42.4 - 28.8) * ((d_i + 1) / 8.0)
        x_l = -36.2 + (-23.0 - (-36.2)) * ((z_a - 28.5) / (42.2 - 28.5))
        m.col(min(-23.2, x_l), -23.0, U - 0.38, U, z_a, z_b, COL_CONC, label=f"up_deck_sw_c{d_i}")
    m.box(-23.0, -11.5, U - 0.38, U,  29.0,  42.4, (0.79, 0.81, 0.84), MAT_CONC, col_mat=COL_CONC, label="up_deck_sw_e")
    m.box(-12.2,   5.3, U - 0.38, U,  29.0,  39.2, (0.79, 0.81, 0.84), MAT_CONC, col_mat=COL_CONC, label="up_deck_slob")
    if not spec_only:
        _add_tri_prism(m.b, [(-36.2, 28.8), (-23.0, 28.8), (-23.0, 42.4)], U - 0.38, U, (0.79, 0.81, 0.84), MAT_CONC)
    # Burger Town & Upper Lounge decks
    m.box(-35.2,  -4.0, U - 0.38, U, -33.2, -10.0, (0.79, 0.81, 0.84), MAT_CONC, col_mat=COL_CONC, label="up_deck_bt_s")
    m.box(-27.0,  -4.0, U - 0.38, U, -41.0, -33.0, (0.79, 0.81, 0.84), MAT_CONC, col_mat=COL_CONC, label="up_deck_bt_n")
    m.box( -4.0,  13.9, U - 0.38, U, -43.5, -16.5, (0.79, 0.81, 0.84), MAT_CONC, col_mat=COL_CONC, label="up_deck_ul")
    m.box( -4.0,   5.3, U - 0.38, U, -16.5, -10.0, (0.79, 0.81, 0.84), MAT_CONC, col_mat=COL_CONC, label="up_deck_hall_n")
    # Solid ground-to-deck foundation retaining walls along Apron & Lower Lounge drop-off
    m.box(  4.8,   5.3, 0.0, U - 0.34, -16.5,  39.2, c_conc, MAT_CONC, col_mat=COL_CONC, label="ret_wall_apron")
    m.box(  5.0,  13.9, 0.0, U - 0.34, -16.8, -16.3, c_conc, MAT_CONC, col_mat=COL_CONC, label="ret_wall_ul_s")
    m.box( 13.4,  13.9, 0.0, U - 0.34, -26.2, -16.5, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="ret_wall_esc_s")
    m.box( 13.4,  13.9, 0.0, U - 0.34, -43.5, -34.8, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="ret_wall_esc_n")

    # Zone-distinctive Upper Concourse flooring (Checkered Burger Town, Bookstore carpet, Cosmetics travertine, Hallway terrazzo)
    if not spec_only:
        tile_s = 0.85
        for ix in range(36):
            for iz in range(36):
                tx = -34.4 + ix * tile_s
                tz = -39.8 + iz * tile_s
                in_cafe = (-34.4 <= tx <= -18.2 and -22.8 <= tz <= -10.4)
                in_bt   = (-34.4 <= tx <= -5.0  and -39.8 <= tz <= -22.6)
                in_notch = (tx < -26.8 and tz < -33.0)
                if (in_cafe or in_bt) and not in_notch:
                    tc = (0.13, 0.14, 0.16) if ((ix + iz) & 1) == 0 else (0.92, 0.91, 0.88)
                    m.b.add_box(W(tx, U + 0.010, tz), (0.5 * tile_s - 0.008, 0.009, 0.5 * tile_s - 0.008), tc, MAT_ARCH)
        m.b.add_box(W(-27.5, U + 0.008, 3.5), (9.5, 0.008, 12.5), (0.86, 0.82, 0.76), MAT_ARCH)
        m.b.add_box(W(-9.8, U + 0.009, -0.2), (7.8, 0.009, 6.1), (0.22, 0.28, 0.38), MAT_CLOTH)
        m.b.add_box(W(1.8, U + 0.008, 4.0), (1.8, 0.008, 20.5), (0.34, 0.38, 0.44), MAT_CONC)
        m.b.add_box(W(4.8, U + 0.008, -30.5), (6.5, 0.008, 10.5), (0.76, 0.78, 0.82), MAT_ARCH)

    # =========================================================================
    # 3. OUTER PERIMETER ENCLOSURE WALLS (EXACT 1:1 OFFICIAL MINIMAP SILHOUETTE!)
    # =========================================================================
    # --- WEST: Security Spawn with exact stepped NW facade (-63.5 -> -60.0 -> -50.0)! ---
    m.box(-64.0, -63.3, U, RF,  -7.2,  16.8, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_w_wall")
    m.box(-63.8, -60.0, U, RF,  -7.6,  -7.0, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_nw_s1")
    m.box(-60.4, -59.8, U, RF, -10.2,  -7.2, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_nw_w2")
    _add_glass_wall_x(m, -63.2, U + 1.0, RF - 0.6, -6.5, 15.2, mullion_step=3.4, col_mat=None, label="sec_w_gl")
    m.box(-60.2, -35.0, U, RF, -10.2,  -9.5, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_n_wall")
    m.box(-64.0, -47.0, U, RF,  16.2,  16.9, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_s_wall")
    # Recessed South Security Side Office (-47.4..-37, +16.5..+28.0)
    m.box(-47.4, -46.8, U, RF,  16.5,  28.2, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_off_w")
    m.box(-47.4, -36.0, U, RF,  27.6,  28.3, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sec_off_s")
    m.box(-37.8, -37.2, U, RF,  16.5,  21.5, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="sec_off_e_p")

    # --- SOUTHWEST: TRUE 45-DEGREE DIAGONAL EXTERIOR FACADE (-36.2, +28.5) -> (-23.0, +42.2)! ---
    sw_dx, sw_dz = (-23.0 - (-36.2)), (42.2 - 28.5)
    sw_len = math.hypot(sw_dx, sw_dz)
    sw_rot = math.atan2(sw_dz, sw_dx)
    # 10 razor-clean tight stepped colliders strictly along the 45-deg exterior facade + seamless continuous 45-deg architectural wall + glass!
    for si in range(10):
        tm = (si + 0.5) / 10.0
        xm = -36.2 + sw_dx * tm
        zm =  28.5 + sw_dz * tm
        m.col(xm - 0.82, xm + 0.82, U, RF, zm - 0.82, zm + 0.82, COL_CONC, label=f"sw_diag_c{si}")
    if not spec_only:
        sw_mx, sw_mz = 0.5 * (-36.2 + -23.0), 0.5 * (28.5 + 42.2)
        m.b.add_box(W(sw_mx, U + 0.52, sw_mz), (0.5 * sw_len + 0.3, 0.52, 0.32), c_arch, MAT_ARCH, rot_xyz=(0.0, sw_rot, 0.0))
        m.b.add_box(W(sw_mx, RF - 0.32, sw_mz), (0.5 * sw_len + 0.3, 0.32, 0.32), c_arch, MAT_ARCH, rot_xyz=(0.0, sw_rot, 0.0))
        m.b.add_box(W(sw_mx, 0.5 * (U + 1.04 + RF - 0.64), sw_mz), (0.5 * sw_len, 0.5 * (RF - 0.64 - U - 1.04), 0.04), c_glass, MAT_GLASS, rot_xyz=(0.0, sw_rot, 0.0))
        for km in range(6):
            tm = km / 5.0
            m.b.add_box(W(-36.2 + sw_dx * tm, 0.5 * (U + RF), 28.5 + sw_dz * tm), (0.10, 0.5 * (RF - U), 0.14), c_roof_fas, MAT_STRUCT, rot_xyz=(0.0, sw_rot, 0.0))
    m.box(-23.2, -11.5, U, RF,  41.8,  42.5, c_arch, MAT_ARCH, col_mat=COL_CONC, label="sw_wall_s")
    # South Lobby exterior wall (-13.5..+5.3, +29.5..+39.2) + FULL West divider & North partition wall (centered doorway -6.5..-1.5)!
    m.box(-12.2, -11.6, U, RF,  38.5,  42.5, c_arch, MAT_ARCH, col_mat=COL_CONC, label="slob_w_step")
    m.box(-13.8, -13.2, U, RF,  29.5,  39.0, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="slob_w_part")
    m.box(-13.8,  -6.5, U, RF,  29.2,  29.8, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="slob_n_wall_w")
    m.box( -1.5,   5.2, U, RF,  29.2,  29.8, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="slob_n_wall_e")
    m.box( -6.5,  -1.5, U + 3.1, RF, 29.2, 29.8, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="slob_n_hdr")
    m.box(-13.5,   5.4, U, RF,  38.5,  39.2, c_arch, MAT_ARCH, col_mat=COL_CONC, label="slob_s_wall")
    # East wall of South Lobby (solid south of Jetbridge Z=+23.8..+39.2 -> ZERO hollow gap next to Jetbridge!)
    m.box(  4.8,   5.4, U, RF,  23.8,  39.2, c_arch, MAT_ARCH, col_mat=COL_CONC, label="slob_e_wall")
    _add_glass_wall_z(m, 38.4, U + 0.9, RF - 0.6, -12.2, 4.2, mullion_step=3.2, col_mat=None, label="slob_s_gl")

    # --- NORTHWEST: Burger Town & Checkered Dining with exact MW2 NW kitchen notch (-34.6 -> -26.6 -> -23.0)! ---
    m.box(-35.2, -34.5, U, RF, -33.2,  -9.5, c_arch, MAT_ARCH, col_mat=COL_CONC, label="bt_w_wall")
    m.box(-35.0, -26.4, U, RF, -33.5, -32.8, c_arch, MAT_ARCH, col_mat=COL_CONC, label="bt_nw_notch_s")
    m.box(-27.0, -26.4, U, RF, -38.0, -32.8, c_arch, MAT_ARCH, col_mat=COL_CONC, label="bt_nw_notch_e")
    m.box(-26.8, -22.6, U, RF, -38.2, -37.5, c_arch, MAT_ARCH, col_mat=COL_CONC, label="bt_nw_step1")
    m.box(-23.2, -22.5, U, RF, -41.0, -37.5, c_arch, MAT_ARCH, col_mat=COL_CONC, label="bt_nw_step2")
    m.box(-23.0,  -4.0, U, RF, -41.0, -40.3, c_arch, MAT_ARCH, col_mat=COL_CONC, label="bt_n_wall")
    _add_glass_wall_z(m, -40.2, U + 1.0, RF - 0.6, -22.0, -5.0, mullion_step=3.4, col_mat=None, label="bt_n_gl")

    # --- NORTH-CENTER & NORTHEAST: Upper Lounge & Lower Lounge North Wall (-4..+61.5, -43.5) ---
    m.box( -4.6,  -4.0, U, RF, -43.5, -40.5, c_arch, MAT_ARCH, col_mat=COL_CONC, label="ul_nw_step")
    m.box( -4.4,  15.0, U, U + 1.05, -43.6, -42.9, c_arch, MAT_ARCH, col_mat=COL_CONC, label="ul_n_sill")
    _add_glass_wall_z(m, -43.2, U + 1.05, RF - 0.3, -4.0, 14.8, mullion_step=3.4, col_mat=COL_STEEL, label="ul_n_gl")
    m.box( 14.8,  22.5, 0.0, RF, -43.6, -42.9, c_arch, MAT_ARCH, col_mat=COL_CONC, label="ll_n_w")
    m.box( 22.0,  31.5, 0.0, RF, -40.5, -39.8, c_arch, MAT_ARCH, col_mat=COL_CONC, label="ll_n_in")
    m.box( 22.0,  22.6, 0.0, RF, -43.5, -39.8, c_arch, MAT_ARCH, col_mat=COL_CONC, label="ll_n_j1")
    m.box( 31.0,  31.6, 0.0, RF, -43.5, -39.8, c_arch, MAT_ARCH, col_mat=COL_CONC, label="ll_n_j2")
    m.box( 31.2,  46.8, 0.0, RF, -43.6, -42.9, c_arch, MAT_ARCH, col_mat=COL_CONC, label="ll_n_e")
    _add_glass_wall_z(m, -42.8, 1.0, RF - 0.4, 32.0, 45.8, mullion_step=3.4, col_mat=None, label="ll_n_gl")
    # Far-East Gate 7 / Cargo Alcove matching official minimap: East wall at X = +57.2 + 45-deg NE chamfer (57.2,-24.2)->(61.5,-19.8)!
    m.box( 46.2,  46.8, 0.0, RF, -43.5, -41.0, c_arch, MAT_ARCH, col_mat=COL_CONC, label="g7_nw_step")
    m.box( 46.4,  57.5, 0.0, RF, -41.6, -40.9, c_arch, MAT_ARCH, col_mat=COL_CONC, label="g7_n_wall")
    m.box( 56.8,  57.5, 0.0, RF, -41.4, -24.0, c_arch, MAT_ARCH, col_mat=COL_CONC, label="g7_e_wall")
    ne_dx, ne_dz = (61.5 - 57.2), (-19.8 - (-24.2))
    ne_len = math.hypot(ne_dx, ne_dz)
    ne_rot = math.atan2(ne_dz, ne_dx)
    for ni in range(4):
        tn = (ni + 0.5) / 4.0
        nxm, nzm = 57.2 + ne_dx * tn, -24.2 + ne_dz * tn
        m.col(nxm - 0.68, nxm + 0.68, 0.0, 4.6, nzm - 0.68, nzm + 0.68, COL_CONC, label=f"g7_ne_chamfer_{ni}")
    if not spec_only:
        m.b.add_box(W(0.5 * (57.2 + 61.5), 2.3, 0.5 * (-24.2 + -19.8)), (0.5 * ne_len + 0.25, 2.3, 0.34), c_arch, MAT_ARCH, rot_xyz=(0.0, ne_rot, 0.0))

    # --- LOWER LOUNGE SOUTH CURTAIN WALL (Z = -16.5, X = +24.2..+38.6) + 45-DEG ANGLED SE CORNER! ---
    # Sleek glass transoms above the two wide open Apron doorways (ZERO floating concrete hanging slab!)
    _add_glass_wall_z(m, -16.5, 0.0, RF - 0.3, 24.2, 38.6, mullion_step=3.2, col_mat=COL_STEEL,
                      label="ll_s_glass", gap_xs=[(25.0, 29.4), (33.8, 38.2)], transom_y=3.20)
    # 45-deg Angled SE Glass Curtain Wall from (38.5, -16.5) to (46.5, -24.5) + Solid Exterior Triangular Corner Wedge!
    c45_x0, c45_z0, c45_x1, c45_z1 = 38.5, -16.5, 46.5, -24.5
    c45_dx, c45_dz = c45_x1 - c45_x0, c45_z1 - c45_z0
    c45_len = math.hypot(c45_dx, c45_dz)
    c45_rot = math.atan2(c45_dz, c45_dx)
    m.col(41.5, 46.6, 0.0, 1.45, -21.5, -16.5, COL_CONC, label="ll_se_wedge_col")
    if not spec_only:
        # Solid grounded low exterior triangular planter wedge outside the 45-deg glass corner
        _add_tri_prism(m.b, [(39.2, -16.5), (46.6, -16.5), (46.6, -23.9)], 0.0, 0.92, (0.56, 0.58, 0.61), MAT_ARCH)
        _add_tri_prism(m.b, [(40.2, -16.8), (46.2, -16.8), (46.2, -22.8)], 0.92, 1.12, (0.16, 0.34, 0.16), MAT_OLIVE)
        # Continuous 45-deg floor-to-ceiling transparent glass curtain wall with steel mullions!
        c45_mx, c45_mz = 0.5 * (c45_x0 + c45_x1), 0.5 * (c45_z0 + c45_z1)
        m.b.add_box(W(c45_mx, 0.14, c45_mz), (0.5 * c45_len, 0.14, 0.12), c_roof_fas, MAT_STRUCT, rot_xyz=(0.0, c45_rot, 0.0))
        m.b.add_box(W(c45_mx, RF - 0.42, c45_mz), (0.5 * c45_len, 0.14, 0.12), c_roof_fas, MAT_STRUCT, rot_xyz=(0.0, c45_rot, 0.0))
        m.b.add_box(W(c45_mx, 3.25, c45_mz), (0.5 * c45_len, 0.06, 0.09), c_roof_fas, MAT_STRUCT, rot_xyz=(0.0, c45_rot, 0.0))
        m.b.add_box(W(c45_mx, 0.5 * (0.28 + RF - 0.56), c45_mz), (0.5 * c45_len - 0.06, 0.5 * (RF - 0.84), 0.035), c_glass, MAT_GLASS, rot_xyz=(0.0, c45_rot, 0.0))
        for km in range(5):
            tm = km / 4.0
            m.b.add_box(W(c45_x0 + c45_dx * tm, 0.5 * (RF - 0.3), c45_z0 + c45_dz * tm), (0.07, 0.5 * (RF - 0.3), 0.11), c_roof_fas, MAT_STRUCT, rot_xyz=(0.0, c45_rot, 0.0))

    # =========================================================================
    # 4. CENTRAL UNWALKABLE CORE (-18.0..-3.5, -19.5..-8.5) — EXACT 1:1 FIGURE-8!
    # =========================================================================
    m.box(-18.0,  -3.5, U, RF, -19.5,  -8.5, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="central_core")
    if not spec_only:
        m.b.add_box(W(-10.75, U + 0.14,  -8.46), (7.25, 0.14, 0.04), c_dark, MAT_STRUCT)
        m.b.add_box(W(-10.75, U + 0.14, -19.54), (7.25, 0.14, 0.04), c_dark, MAT_STRUCT)
        m.b.add_box(W(-3.46, U + 1.85, -14.0), (0.06, 1.85, 2.2), (0.58, 0.61, 0.65), MAT_STEEL)
        m.b.add_box(W(-3.44, U + 1.85, -14.0), (0.04, 1.85, 0.04), c_dark, MAT_STRUCT)
        m.add_fids_board(-18.65, U + 3.45, -14.0, width=3.8, height=1.2, axis='Z', double_sided=True, hang_top=RF)

    # =========================================================================
    # 5. SECURITY CHECKPOINT (-63.5..-38.0, -9.5..+16.5, y = U) — TWIN SINGLE-ARCH LANES!
    # =========================================================================
    m.box(-51.2, -39.2, U, U + 1.06,  0.2,  5.0, (0.52, 0.55, 0.59), MAT_STRUCT, col_mat=COL_STEEL, label="sec_center_desk")
    _add_glass_wall_z(m, 2.6, U + 1.06, U + 2.35, -50.6, -39.8, mullion_step=2.6, col_mat=COL_STEEL, label="sec_center_gl")
    # Inner X-ray conveyor tunnels flanking the center desk + Authentic Outer X-ray Alcoves along N & S walls!
    for tag, zc in (("n", -0.6), ("s", 5.8)):
        m.box(-49.6, -41.4, U, U + 0.90, zc - 0.56, zc + 0.56, (0.48, 0.51, 0.55), MAT_STRUCT, col_mat=COL_STEEL, label=f"sec_belt_{tag}")
        m.box(-47.3, -44.1, U + 0.90, U + 1.84, zc - 0.60, zc + 0.60, (0.76, 0.78, 0.81), MAT_ARCH, col_mat=COL_STEEL, label=f"sec_xray_{tag}")
        if not spec_only:
            m.b.add_box(W(-45.5, U + 0.915, zc), (4.05, 0.02, 0.44), c_dark, MAT_POLYMER)
            for rx_b in (-49.2, -48.6, -48.0, -43.2, -42.6, -42.0):
                m.b.add_cyl(W(rx_b, U + 0.92, zc - 0.42), W(rx_b, U + 0.92, zc + 0.42), 0.035, 0.035, segs=8, color=(0.72, 0.75, 0.78), mat_id=MAT_STEEL)
            m.b.add_box(W(-47.32, U + 1.32, zc), (0.03, 0.38, 0.46), c_dark, MAT_POLYMER)
            m.b.add_box(W(-44.08, U + 1.32, zc), (0.03, 0.38, 0.46), c_dark, MAT_POLYMER)
            m.b.add_box(W(-45.7,  U + 1.90, zc), (0.12, 0.07, 0.12), c_amber, MAT_EMISS)
            m.b.add_box(W(-45.7, U + 1.48, zc + (0.95 if tag == "n" else -0.95)), (0.34, 0.24, 0.05), c_dark, MAT_POLYMER)
            m.b.add_box(W(-45.7, U + 1.48, zc + (0.92 if tag == "n" else -0.92)), (0.30, 0.20, 0.02), c_cyan, MAT_EMISS)
            m.b.add_box(W(-48.7, U + 0.98, zc), (0.34, 0.06, 0.26), (0.28, 0.34, 0.44), MAT_POLYMER)
            m.b.add_box(W(-42.5, U + 0.98, zc), (0.34, 0.06, 0.26), (0.28, 0.34, 0.44), MAT_POLYMER)
    # Outer X-ray conveyor divider alcoves along North (-9.2..-7.4) & South (+11.2..+13.0)
    m.box(-49.0, -39.5, U, U + 0.96, -9.2, -7.4, (0.50, 0.53, 0.57), MAT_STRUCT, col_mat=COL_STEEL, label="sec_outer_n")
    m.box(-49.0, -39.5, U, U + 0.96, 11.4, 13.2, (0.50, 0.53, 0.57), MAT_STRUCT, col_mat=COL_STEEL, label="sec_outer_s")
    # Authentic MW2 TWIN SINGLE-ARCH METAL DETECTOR LANES (North Z = -4.6, South Z = +8.6)!
    for tag, zc in (("n1", -4.6), ("s1", 8.6)):
        m.box(-46.1, -45.3, U, U + 2.48, zc - 1.15, zc - 0.88, (0.72, 0.74, 0.78), MAT_ARCH, col_mat=COL_STEEL, label=f"md_{tag}_l")
        m.box(-46.1, -45.3, U, U + 2.48, zc + 0.88, zc + 1.15, (0.72, 0.74, 0.78), MAT_ARCH, col_mat=COL_STEEL, label=f"md_{tag}_r")
        if not spec_only:
            m.b.add_box(W(-45.7, U + 2.48, zc), (0.44, 0.16, 1.18), (0.64, 0.67, 0.72), MAT_STRUCT, bevel=0.02)
            m.b.add_box(W(-45.24, U + 2.49, zc), (0.04, 0.06, 0.52), c_green, MAT_EMISS)
            m.b.add_box(W(-46.16, U + 2.49, zc), (0.04, 0.06, 0.52), c_green, MAT_EMISS)
            m.b.add_box(W(-45.7, U + 1.22, zc - 0.87), (0.28, 0.98, 0.02), c_dark, MAT_POLYMER)
            m.b.add_box(W(-45.7, U + 1.22, zc + 0.87), (0.28, 0.98, 0.02), c_dark, MAT_POLYMER)
    if not spec_only:
        m.add_fids_board(-45.7, U + 4.35, 2.6, width=4.8, height=1.05, axis='Z', double_sided=True, hang_top=RF)
        # Connected retractable-belt queue stanchions tucked neatly beside conveyor ends (non-colliding!)
        for (sz_a, sz_b) in [(-7.2, -5.8), (10.0, 11.4)]:
            for st_z in (sz_a, sz_b):
                m.b.add_cyl(W(-50.6, U, st_z), W(-50.6, U + 0.92, st_z), 0.036, 0.036, segs=8, color=(0.74, 0.76, 0.80), mat_id=MAT_STEEL)
                m.b.add_cyl(W(-50.6, U, st_z), W(-50.6, U + 0.04, st_z), 0.15, 0.15, segs=10, color=c_dark, mat_id=MAT_POLYMER)
            m.b.add_box(W(-50.6, U + 0.84, 0.5 * (sz_a + sz_b)), (0.015, 0.035, 0.5 * abs(sz_b - sz_a)), c_dark, MAT_POLYMER)
    m.crate(-58.2, -55.8, U, U + 1.08, -6.4, -3.4, (0.34, 0.37, 0.42), MAT_STRUCT, COL_STEEL, label="sec_lug_n1")
    m.crate(-59.4, -57.2, U, U + 0.92, -8.6, -6.8, (0.48, 0.34, 0.24), MAT_WOOD_M, COL_WOOD,  label="sec_lug_n2")
    m.crate(-57.8, -55.4, U, U + 1.08,  8.8, 11.8, (0.34, 0.37, 0.42), MAT_STRUCT, COL_STEEL, label="sec_lug_s1")
    m.crate(-59.4, -57.2, U, U + 0.92, 12.4, 14.6, (0.48, 0.34, 0.24), MAT_WOOD_M, COL_WOOD,  label="sec_lug_s2")
    m.box(-45.0, -40.5, U, U + 1.05, 22.0, 24.5, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="sec_off_desk")

    # =========================================================================
    # 6. CURVED SKYLIGHT ATRIUM, COSMETICS ISLAND & SOUTH ATRIUM INVERTED-T KIOSK
    # =========================================================================
    # Cosmetics / Duty-Free Island centered at (-25.5, +2.5) with sleek slimmer central pillar
    m.box(-26.3, -24.7, U, RF, 1.7, 3.3, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="cosmet_core_col")
    m.box(-29.0, -22.0, U, U + 1.05, -0.6,  0.8, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="cosmet_cnt_n")
    m.box(-29.0, -22.0, U, U + 1.05,  4.2,  5.6, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="cosmet_cnt_s")
    m.box(-29.0, -27.6, U, U + 1.05,  0.8,  4.2, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="cosmet_cnt_w")
    m.box(-23.4, -22.0, U, U + 1.05,  0.8,  4.2, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="cosmet_cnt_e")
    if not spec_only:
        m.b.add_box(W(-25.5, U + 1.24,  0.1), (3.4, 0.18, 0.62), c_glass, MAT_GLASS)
        m.b.add_box(W(-25.5, U + 1.24,  4.9), (3.4, 0.18, 0.62), c_glass, MAT_GLASS)
        m.b.add_box(W(-28.3, U + 1.24,  2.5), (0.62, 0.18, 1.8), c_glass, MAT_GLASS)
        m.b.add_box(W(-22.7, U + 1.24,  2.5), (0.62, 0.18, 1.8), c_glass, MAT_GLASS)
        m.b.add_box(W(-25.5, U + 3.70,  2.5), (0.90, 0.24, 0.90), c_warm, MAT_EMISS)
        for vx, pcol in [(-27.2, (0.82, 0.25, 0.36)), (-25.5, (0.88, 0.72, 0.26)), (-23.8, (0.28, 0.68, 0.76))]:
            m.b.add_cyl(W(vx, U + 1.06,  0.1), W(vx, U + 1.26,  0.1), 0.10, 0.08, segs=8, color=pcol, mat_id=MAT_ARCH)
            m.b.add_cyl(W(vx, U + 1.06,  4.9), W(vx, U + 1.26,  4.9), 0.10, 0.08, segs=8, color=pcol, mat_id=MAT_ARCH)

    # Authentic MW2 South Atrium Inverted-T Kiosk Cluster (-28.0..-23.0, +12.5..+16.8)!
    m.box(-28.0, -23.0, U, U + 1.05, 14.8, 16.6, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="atr_invt_bar")
    m.box(-26.2, -24.8, U, U + 1.05, 12.4, 14.8, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="atr_invt_stem")
    m.box(-26.1, -24.9, U, RF,       14.9, 16.1, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="atr_invt_col")

    # Gift Shop / Southwest Baggage Hall cover & columns (-35..-13, +18..+41)
    m.box(-25.4, -23.6, U, RF, 29.8, 31.6, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="sw_pillar")
    m.box(-22.5, -18.5, U, U + 1.10, 22.0, 25.2, c_mahog, MAT_WOOD_M, col_mat=COL_WOOD, label="gift_rack_2")
    m.crate(-32.2, -29.2, U, U + 1.05, 24.5, 27.0, (0.40, 0.36, 0.32), MAT_WOOD_M, COL_WOOD, label="sw_luggage")
    # Iconic U-Shaped Magazine / Gift Kiosk tucked neatly at Z = +19.5..+22.8 with ceiling suspension rods (ZERO floating canopy!)
    m.box(-11.8,  -3.2, U, U + 1.05, 21.4, 22.8, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="ukiosk_s")
    m.box(-11.8, -10.5, U, U + 1.05, 19.2, 21.4, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="ukiosk_w")
    m.box( -4.5,  -3.2, U, U + 1.05, 19.2, 21.4, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="ukiosk_e")
    if not spec_only:
        m.b.add_box(W(-7.5, U + 3.35, 21.0), (4.5, 0.24, 2.2), c_dark, MAT_STRUCT)
        m.b.add_box(W(-7.5, U + 3.22, 23.22), (4.0, 0.14, 0.04), c_warm, MAT_EMISS)
        # 4 taut brushed-steel suspension rods anchoring the U-kiosk canopy cleanly up to the ceiling slab RF!
        for rx_k in (-11.4, -3.6):
            for rz_k in (19.2, 22.8):
                m.b.add_cyl(W(rx_k, U + 3.55, rz_k), W(rx_k, RF + 0.05, rz_k), 0.045, 0.045, segs=8, color=(0.70, 0.73, 0.77), mat_id=MAT_STEEL)
    m.box(-8.5, -3.0, U, U + 1.05, 32.8, 34.8, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="slob_desk")

    # =========================================================================
    # 7. BOOKSTORE ("LIBRARY") (-18.0..-1.5, -6.5..+6.2) + SOUTH UNWALKABLE CORE!
    # =========================================================================
    # Watertight, zero-seam overlapping wall & lintel joins (eliminates upper-left sky leak & vertical Z-fighting lines!)
    m.box(-18.2,  -1.3, U, RF, -6.8, -6.2, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="book_n_wall")
    m.box(-13.8,  -1.3, U, RF,  6.2, 16.8, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="book_s_core")
    m.box( -1.9,  -1.3, U, RF, -2.6,  1.8, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="book_e_mid")
    m.box( -1.9,  -1.3, U + 3.0, RF, -6.3, -2.55, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="book_e_hdr_n")
    m.box( -1.9,  -1.3, U + 3.0, RF,  1.75,  6.3, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="book_e_hdr_s")
    m.box(-18.2, -17.6, U, RF, -6.3, -0.4, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="book_w_wall_n")
    m.box(-18.2, -17.6, U + 3.0, RF, -0.45, 6.3, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="book_w_hdr")
    # Iconic MW2 Bookstore Walnut Bookshelves: North shelf + L-shaped South divider anchored to South Core!
    m.box(-12.6,  -7.2, U, U + 2.08, -3.4, -2.5, c_mahog, MAT_WOOD_M, col_mat=COL_WOOD, label="book_shelf_n")
    m.box(-11.8,  -8.0, U, U + 2.08,  1.2,  2.1, c_mahog, MAT_WOOD_M, col_mat=COL_WOOD, label="book_shelf_s")
    m.box(-11.8, -10.8, U, U + 2.08,  2.1,  6.2, c_mahog, MAT_WOOD_M, col_mat=COL_WOOD, label="book_shelf_l")
    m.box( -6.8,  -3.6, U, U + 1.05,  3.2,  5.0, c_wood,  MAT_WOOD_M, col_mat=COL_WOOD, label="book_counter")
    if not spec_only:
        # Varied-height, varied-width muted-palette hardcover book spine clusters (ZERO giant primary plastic blocks!)
        book_pal = [
            (0.48, 0.18, 0.16), (0.18, 0.28, 0.42), (0.58, 0.46, 0.24),
            (0.22, 0.36, 0.26), (0.56, 0.52, 0.46), (0.34, 0.22, 0.32),
        ]
        for (xa, xb, sz_f, sz_b) in [(-12.3, -7.5, -3.42, -2.48), (-11.5, -8.3, 1.18, 2.12)]:
            for sz_sh in (sz_f, sz_b):
                for row_y in (U + 0.72, U + 1.18, U + 1.64):
                    m.b.add_box(W(0.5 * (xa + xb), row_y - 0.14, sz_sh), (0.5 * (xb - xa), 0.025, 0.06), (0.24, 0.14, 0.09), MAT_WOOD_M)
                    bx_cur = xa + 0.12
                    bi = 0
                    while bx_cur < xb - 0.16:
                        bw = 0.07 + 0.04 * ((bi * 7) % 3)
                        bh = 0.11 + 0.045 * ((bi * 5 + int(row_y * 10)) % 3)
                        bc = book_pal[(bi + int(row_y * 7)) % len(book_pal)]
                        m.b.add_box(W(bx_cur + bw, row_y + bh - 0.12, sz_sh), (bw - 0.008, bh, 0.045), bc, MAT_ARCH)
                        bx_cur += bw * 2.0 + 0.015
                        bi += 1
        m.b.add_box(W(-1.24, U + 3.25, -4.1), (0.08, 0.32, 2.2), c_warm, MAT_EMISS)
        m.b.add_box(W(-18.26, U + 3.25, 2.4), (0.08, 0.32, 2.6), c_warm, MAT_EMISS)

    # =========================================================================
    # 8. BURGER TOWN & CHECKERED DINING (-35.0..-4.0, -40.5..-10.0, y = U)
    # =========================================================================
    m.box(-35.0, -31.5, U, RF, -10.3, -9.7, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="bt_s_jamb_w")
    m.box(-20.0, -17.5, U, RF, -10.3, -9.7, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="bt_s_jamb_e")
    m.box(-22.4, -21.8, U, RF, -36.5, -31.5, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="bt_mid_n")
    m.box(-22.4, -21.8, U, RF, -25.2, -22.2, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="bt_mid_s")
    # Iconic BURGER TOWN Wraparound Order Counter + Registers, Menu Boards & Diner Booths!
    m.box(-30.5, -24.0, U, U + 1.02, -29.2, -27.8, c_burger_r, MAT_ARCH, col_mat=COL_CONC, label="bt_counter_main")
    m.box(-30.5, -29.2, U, U + 1.02, -33.2, -29.2, c_burger_r, MAT_ARCH, col_mat=COL_CONC, label="bt_counter_side")
    if not spec_only:
        m.b.add_box(W(-27.25, U + 1.05, -28.5), (3.35, 0.05, 0.78), c_burger_y, MAT_ARCH)
        m.b.add_box(W(-27.25, U + 3.45, -28.5), (3.6, 0.45, 0.82), c_burger_r, MAT_ARCH)
        m.b.add_box(W(-27.25, U + 3.45, -27.65), (3.2, 0.20, 0.06), c_amber, MAT_EMISS)
        # Overhead backlit Burger Town menu boards & stainless counter registers
        for mx_m in (-29.2, -27.25, -25.3):
            m.b.add_box(W(mx_m, U + 2.65, -29.6), (0.85, 0.42, 0.06), c_dark, MAT_STRUCT)
            m.b.add_box(W(mx_m, U + 2.65, -29.55), (0.76, 0.34, 0.02), c_warm, MAT_EMISS)
        for rx_c in (-28.6, -26.0):
            m.b.add_box(W(rx_c, U + 1.24, -28.4), (0.26, 0.16, 0.24), c_dark, MAT_POLYMER)
        m.b.add_box(W(-33.6, U + 1.4, -28.5), (0.85, 1.4, 2.8), c_steel, MAT_STEEL)
        # Authentic Checkered Dining red-and-cream diner table & booth clusters!
        for tx_d, tz_d in [(-15.5, -36.5), (-9.0, -36.5), (-15.5, -24.5), (-8.5, -24.5)]:
            m.b.add_box(W(tx_d, U + 0.76, tz_d), (0.72, 0.05, 0.54), (0.90, 0.88, 0.84), MAT_ARCH)
            m.b.add_cyl(W(tx_d, U, tz_d), W(tx_d, U + 0.74, tz_d), 0.06, 0.06, segs=8, color=c_steel, mat_id=MAT_STEEL)
            m.b.add_box(W(tx_d, U + 0.45, tz_d - 0.76), (0.72, 0.42, 0.22), c_burger_r, MAT_CLOTH)
            m.b.add_box(W(tx_d, U + 0.45, tz_d + 0.76), (0.72, 0.42, 0.22), c_burger_r, MAT_CLOTH)
    m.box(-33.8, -30.5, U, U + 1.02, -18.5, -15.5, c_burger_r, MAT_CLOTH, col_mat=COL_WOOD, label="bt_booth_1")
    m.box(-26.5, -23.5, U, U + 1.02, -17.5, -14.8, c_burger_r, MAT_CLOTH, col_mat=COL_WOOD, label="bt_booth_2")

    # THE ICONIC CHECKERED DINING HALL WHITE CROSS (+) PLANTER ISLAND (X=-12.0, Z=-30.5)!
    m.box(-14.6,  -9.4, U, U + 1.02, -31.2, -29.8, (0.90, 0.90, 0.88), MAT_ARCH, col_mat=COL_CONC, label="dining_cross_x")
    m.box(-12.7, -11.3, U, U + 1.02, -33.1, -27.9, (0.90, 0.90, 0.88), MAT_ARCH, col_mat=COL_CONC, label="dining_cross_z")
    if not spec_only:
        m.b.add_box(W(-12.0, U + 1.12, -30.5), (2.25, 0.14, 0.42), (0.16, 0.34, 0.16), MAT_OLIVE)
        m.b.add_box(W(-12.0, U + 1.12, -30.5), (0.42, 0.14, 2.25), (0.16, 0.34, 0.16), MAT_OLIVE)
    m.box(-19.2, -17.8, U, RF, -31.2, -29.8, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="dining_col_w")
    m.box( -6.8,  -5.4, U, RF, -31.2, -29.8, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="dining_col_e")

    # =========================================================================
    # 9. UPPER LOUNGE, WAIST-HIGH T-DESK, 3 PARALLEL ESCALATORS & LOWER LOUNGE
    # =========================================================================
    # Lowered 0.94m T-Desk + trimmed crossbar (-34.2..-27.2) + raised FIDS -> FULL view of all 3 Escalators!
    m.box( 6.6,  8.4, U, U + 0.94, -34.2, -27.2, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="ul_tdesk_bar")
    m.box( 3.0,  6.6, U, U + 0.94, -31.6, -29.8, c_slate, MAT_STRUCT, col_mat=COL_STEEL, label="ul_tdesk_stem")
    if not spec_only:
        m.b.add_box(W(7.5, U + 0.96, -30.7), (0.96, 0.035, 3.6), (0.86, 0.84, 0.80), MAT_ARCH)
        m.add_fids_board(7.5, U + 4.35, -30.7, width=4.4, height=1.15, axis='Z', double_sided=True, hang_top=RF)
    _add_glass_wall_x(m, 13.85, U, U + 1.06, -26.0, -17.2, mullion_step=2.8, col_mat=COL_STEEL, label="ul_balc_s", sill_h=0.14, head_h=0.08)
    _add_glass_wall_x(m, 13.85, U, U + 1.06, -42.5, -35.0, mullion_step=2.8, col_mat=COL_STEEL, label="ul_balc_n", sill_h=0.14, head_h=0.08)

    # 3 PARALLEL WEST-TO-EAST ESCALATORS (X=+13.8 @ y=3.66 descending EAST to X=+21.4 @ y=0.0!)
    m.stair(21.4, 13.8, -34.6, -32.2, 0.0, U, 12, (0.34, 0.37, 0.41), MAT_STEEL,
            axis='X', label="esc_n", escalator=True, support_to_y=0.0)
    m.stair(21.4, 13.8, -31.7, -29.3, 0.0, U, 12, (0.34, 0.37, 0.41), MAT_STEEL,
            axis='X', label="esc_c", escalator=True, support_to_y=0.0)
    m.stair(21.4, 13.8, -28.8, -26.4, 0.0, U, 12, (0.34, 0.37, 0.41), MAT_STEEL,
            axis='X', label="esc_s", escalator=True, support_to_y=0.0)

    # Lower Lounge interior props (shifted completely clear of both Apron doorway thresholds!)
    m.airport_seating(29.8, 31.8, 0.0, 0.92, -25.4, -20.6, col_mat=COL_STEEL, kind="bench", label="ll_bench_1")
    m.airport_seating(39.0, 41.0, 0.0, 0.92, -35.2, -30.2, col_mat=COL_STEEL, kind="bench", label="ll_bench_2")
    m.box(26.6, 28.0, 0.0, RF, -34.6, -33.2, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="ll_col_1")
    m.box(35.0, 36.4, 0.0, RF, -34.6, -33.2, c_wall_in, MAT_ARCH, col_mat=COL_CONC, label="ll_col_2")
    # SE Snack Bar counter tucked cleanly inside the 45-deg angled glass corner
    m.box(41.2, 44.4, 0.0, 1.06, -24.8, -22.2, c_wood, MAT_WOOD_M, col_mat=COL_WOOD, label="ll_snackbar")
    if not spec_only:
        m.b.add_box(W(42.2, 1.32, -23.5), (1.1, 0.24, 1.1), c_glass, MAT_GLASS)
    m.box(53.2, 56.8, 0.0, 3.8, -31.8, -25.2, c_arch, MAT_ARCH, col_mat=COL_CONC, label="g7_office")
    if not spec_only:
        m.b.add_box(W(53.14, 1.85, -28.5), (0.04, 0.72, 2.2), c_glass, MAT_GLASS)
        m.add_fids_board(48.5, 4.4, -36.8, width=3.6, height=1.15, axis='X', double_sided=True, hang_top=RF)
        m.add_fids_board(31.5, 4.8, -22.5, width=4.0, height=1.15, axis='X', double_sided=True, hang_top=RF)

    # =========================================================================
    # 10. MAIN GLASS HALLWAY (-1.5..+5.2, -17.0..+24.0, y = U) — UNMISTAKABLE BROKEN WINDOW!
    # =========================================================================
    _add_glass_wall_x(m, 5.10, U, RF - 0.3, -16.8, 20.2, mullion_step=3.2, col_mat=COL_STEEL,
                      label="hall_glass", gap_zs=[(-8.5, -5.5)], broken_shards=True)
    m.box(-0.9, 0.4, U, U + 0.96, -13.5, -9.5, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="hall_planter_n")
    m.box(-0.9, 0.4, U, U + 0.96,  13.5, 17.5, c_cosmet, MAT_ARCH, col_mat=COL_CONC, label="hall_planter_s")
    # Benches positioned strictly clear of the Broken Window (-8.5..-5.5) -> 3.5m clear jump-out approach!
    m.airport_seating( 2.0,  3.3, U, U + 0.92, -15.6, -12.2, col_mat=COL_STEEL, kind="bench", label="hall_bench_n")
    m.airport_seating( 2.8,  4.0, U, U + 0.92,   0.5,   4.8, col_mat=COL_STEEL, kind="bench", label="hall_bench_c")
    m.airport_seating( 2.8,  4.0, U, U + 0.92,  10.5,  14.8, col_mat=COL_STEEL, kind="bench", label="hall_bench_s")
    if not spec_only:
        m.b.add_box(W(-0.25, U + 1.06, -11.5), (0.48, 0.12, 1.8), (0.16, 0.36, 0.18), MAT_OLIVE)
        m.b.add_box(W(-0.25, U + 1.06,  15.5), (0.48, 0.12, 1.8), (0.16, 0.36, 0.18), MAT_OLIVE)
        m.add_fids_board(2.0, U + 3.85, -12.0, width=3.4, height=1.05, axis='X', double_sided=True, hang_top=RF)
        m.add_fids_board(2.0, U + 3.85,   8.0, width=3.4, height=1.05, axis='X', double_sided=True, hang_top=RF)

    # =========================================================================
    # 11. MAINTENANCE SHED, SOLID WEST AC AWNING, "RED TOP" ROOF & HIGH LADDER!
    # =========================================================================
    # Solid Grounded Masonry West Utility Block under Awning (y = 0.0..MW, ZERO hollow spindly stilts!)
    m.box(5.3, 14.0, 0.0, MW, -16.5, -5.8, c_arch, MAT_ARCH, col_mat=COL_CONC, label="maint_awning_block")
    # Authentic MW2 West AC Unit Hop Route (<= 0.87m hops: MW=3.05 -> 3.92 -> 4.78 -> 5.64 -> MR=6.50, NO non-canonical west ladder!)
    m.box( 7.2,  9.4, MW, 3.92, -8.4, -5.9, (0.52, 0.55, 0.58), MAT_ARCH, col_mat=COL_STEEL, label="ac_unit_1")
    m.box( 9.4, 11.5, MW, 4.78, -8.4, -5.9, (0.50, 0.53, 0.57), MAT_ARCH, col_mat=COL_STEEL, label="ac_unit_2")
    m.box(11.5, 13.6, MW, 5.64, -8.4, -5.9, (0.48, 0.51, 0.55), MAT_ARCH, col_mat=COL_STEEL, label="ac_unit_3")
    if not spec_only:
        for ax0, ax1, ay1 in ((7.2, 9.4, 3.92), (9.4, 11.5, 4.78), (11.5, 13.6, 5.64)):
            axm = 0.5 * (ax0 + ax1)
            m.b.add_cyl(W(axm, ay1 - 0.01, -7.15), W(axm, ay1 + 0.05, -7.15), 0.60, 0.60, segs=14, color=c_dark, mat_id=MAT_POLYMER)
            m.b.add_cyl(W(axm, ay1 + 0.04, -7.15), W(axm, ay1 + 0.07, -7.15), 0.14, 0.14, segs=10, color=c_steel, mat_id=MAT_STEEL)
            m.b.add_box(W(axm, ay1 + 0.05, -7.15), (0.54, 0.02, 0.06), (0.64, 0.67, 0.70), MAT_STEEL)
            m.b.add_box(W(axm, ay1 + 0.05, -7.15), (0.06, 0.02, 0.54), (0.64, 0.67, 0.70), MAT_STEEL)
            for lv_i in range(3):
                ly = MW + 0.28 + lv_i * 0.22
                if ly < ay1 - 0.16:
                    m.b.add_box(W(ax0 - 0.025, ly, -7.15), (0.03, 0.05, 0.85), c_dark, MAT_STRUCT)
                    m.b.add_box(W(axm, ly, -5.87), (0.72, 0.05, 0.03), c_dark, MAT_STRUCT)

    # Maintenance Shed Ground Floor (aligned to Z = -16.6..-5.5; South doorway X = 15.6..19.2 100% clear of SE stairs!)
    m.box(14.0, 14.6, 0.0, MR - 0.36, -16.5, -13.0, c_arch, MAT_ARCH, col_mat=COL_CONC, label="maint_w_n")
    m.box(14.0, 14.6, 0.0, MR - 0.36,  -9.5,  -5.6, c_arch, MAT_ARCH, col_mat=COL_CONC, label="maint_w_s")
    m.box(23.9, 24.5, 0.0, MR - 0.36, -16.5, -13.0, c_arch, MAT_ARCH, col_mat=COL_CONC, label="maint_e_n")
    m.box(23.9, 24.5, 0.0, MR - 0.36,  -9.5,  -5.6, c_arch, MAT_ARCH, col_mat=COL_CONC, label="maint_e_s")
    m.box(14.0, 24.5, 0.0, MR - 0.36, -16.6, -16.0, c_arch, MAT_ARCH, col_mat=COL_CONC, label="maint_n_wall")
    m.box(14.0, 15.6, 0.0, MR - 0.36,  -6.1,  -5.5, c_arch, MAT_ARCH, col_mat=COL_CONC, label="maint_s_w")
    m.box(19.2, 24.5, 0.0, MR - 0.36,  -6.1,  -5.5, c_arch, MAT_ARCH, col_mat=COL_CONC, label="maint_s_e")
    if not spec_only:
        m.b.add_box(W(16.8, 0.82, -14.8), (1.35, 0.82, 0.72), (0.28, 0.38, 0.30), MAT_STRUCT)
        m.b.add_box(W(22.2, 1.15, -14.8), (1.20, 1.15, 0.45), (0.42, 0.44, 0.48), MAT_STEEL)
        m.b.add_box(W(19.2, MR - 0.55, -11.0), (1.4, 0.06, 0.24), c_warm, MAT_EMISS)

    # WALKABLE "RED TOP" ROOF SLAB + SLEEK NORTH HIGH-LADDER CATWALK (OPEN at ladder top Z=-24.0!)
    m.box(13.6, 24.5, MR - 0.36, MR, -16.6, -5.5, (0.48, 0.50, 0.54), MAT_CONC, col_mat=COL_CONC, label="redtop_deck")
    m.box(16.0, 18.4, MR - 0.28, MR, -24.0, -16.5, (0.44, 0.47, 0.51), MAT_STEEL, col_mat=COL_STEEL, label="redtop_catwalk")
    _add_glass_wall_x(m, 16.05, MR, MR + 1.05, -23.6, -16.6, mullion_step=2.4, col_mat=COL_STEEL, label="rt_cat_gl_w", sill_h=0.12, head_h=0.06)
    _add_glass_wall_x(m, 18.35, MR, MR + 1.05, -23.6, -16.6, mullion_step=2.4, col_mat=COL_STEEL, label="rt_cat_gl_e", sill_h=0.12, head_h=0.06)
    m.ladder(17.2, -24.05, 0.0, MR, face='N', width=0.82, label="high_ladder")

    # Continuous Iconic Crimson "Red Top" Headglitch Parapet (0.80m waist-high above MR=6.50m -> commanding Apron/Flag B standing sightlines!)
    m.box(13.6, 24.5, MR, MR + 0.80, -5.86, -5.48, c_redtop, MAT_ARCH, col_mat=COL_CONC, label="redtop_para_s")
    m.box(24.16, 24.54, MR, MR + 0.80, -11.4, -5.88, c_redtop, MAT_ARCH, col_mat=COL_CONC, label="redtop_para_e1")
    m.box(24.16, 24.54, MR, MR + 0.80, -16.58, -14.2, c_redtop, MAT_ARCH, col_mat=COL_CONC, label="redtop_para_e2")
    m.box(13.56, 13.94, MR, MR + 0.80, -16.58, -10.8, c_redtop, MAT_ARCH, col_mat=COL_CONC, label="redtop_para_w")
    m.box(18.42, 24.14, MR, MR + 0.80, -16.62, -16.24, c_redtop, MAT_ARCH, col_mat=COL_CONC, label="redtop_para_n")
    # Low-Profile Red Top Skylight / Utility Curb (0.48m tall -> 100% UNOBSTRUCTED 360-deg standing POV across parapet!)
    m.box(17.6, 20.6, MR, MR + 0.48, -14.6, -10.4, (0.50, 0.54, 0.58), MAT_ARCH, col_mat=COL_STEEL, label="redtop_hvac")
    if not spec_only:
        m.b.add_box(W(19.1, MR + 0.51, -12.5), (1.35, 0.04, 1.95), c_glass, MAT_GLASS)
        # Bold crimson exterior fascia hanging BELOW roof deck (preserves iconic tall Red Top silhouette from Apron while keeping top waist-high!)
        m.b.add_box(W(19.05, MR - 0.28, -5.42), (5.54, 0.30, 0.06), c_redtop, MAT_ARCH)
        m.b.add_box(W(24.60, MR - 0.28, -11.05), (0.06, 0.30, 5.65), c_redtop, MAT_ARCH)
        m.b.add_box(W(13.50, MR - 0.28, -11.05), (0.06, 0.30, 5.60), c_redtop, MAT_ARCH)
        m.b.add_box(W(21.30, MR - 0.28, -16.68), (3.26, 0.30, 0.06), c_redtop, MAT_ARCH)

    # Exterior Steel Stairs climbing South-East face (100% CLEAR of Maintenance Shed South doorway X=15.6..19.2!)
    m.box(24.6, 26.8, 3.00, 3.30, -6.2, -3.5, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="maint_st_land")
    m.stair(20.0, 24.6, -5.3, -3.5, 0.0, 3.30, 11, (0.36, 0.39, 0.43), MAT_STEEL,
            axis='X', label="maint_st_lo", support_to_y=0.0)
    m.stair(24.6, 26.6, -6.2, -13.2, 3.30, MR, 11, (0.36, 0.39, 0.43), MAT_STEEL,
            axis='Z', label="maint_st_hi", support_to_y=0.0)
    if not spec_only:
        m.b.add_cyl(W(20.0, 0.95, -3.55), W(24.6, 4.25, -3.55), 0.045, 0.045, segs=8, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_cyl(W(26.55, 4.25, -6.2), W(26.55, MR + 0.95, -13.2), 0.045, 0.045, segs=8, color=c_dark, mat_id=MAT_STEEL)

    # =========================================================================
    # 12. FULLY ENCLOSED L-JETBRIDGE & 38m REAR-ENGINED WIDEBODY AIRLINER (PL = 3.92m)
    # =========================================================================
    # Exact 1:1 MW2 Jetbridge L-elbow at X = 19.6..23.2 + Exterior Stairs at X = 9.5..14.5, Z = 24.0..26.0!
    m.box( 5.0, 23.2, JB - 0.34, JB, 20.2, 23.8, (0.44, 0.47, 0.52), MAT_STRUCT, col_mat=COL_STEEL, label="jb_deck_e")
    m.box(19.6, 23.2, JB - 0.34, JB, 18.2, 20.2, (0.44, 0.47, 0.52), MAT_STRUCT, col_mat=COL_STEEL, label="jb_deck_n")
    m.box( 5.0, 23.2, JB + 2.65, JB + 2.95, 20.1, 23.9, (0.76, 0.78, 0.81), MAT_STRUCT, col_mat=COL_STEEL, label="jb_roof_e")
    m.box(19.6, 23.2, JB + 2.65, JB + 2.95, 18.2, 20.2, (0.76, 0.78, 0.81), MAT_STRUCT, col_mat=COL_STEEL, label="jb_roof_n")
    _add_glass_wall_z(m, 20.25, JB, JB + 2.65, 5.4, 19.6, mullion_step=2.6, col_mat=COL_STEEL, label="jb_gl_n", sill_h=0.95)
    _add_glass_wall_z(m, 23.75, JB, JB + 2.65, 5.4, 23.1, mullion_step=2.6, col_mat=COL_STEEL, label="jb_gl_s", sill_h=0.95, gap_xs=[(13.5, 16.2)])
    _add_glass_wall_x(m, 19.68, JB, JB + 2.65, 18.4, 20.2, mullion_step=2.0, col_mat=COL_STEEL, label="jb_elb_w", sill_h=0.95)
    _add_glass_wall_x(m, 23.12, JB, JB + 2.65, 18.4, 23.7, mullion_step=2.2, col_mat=COL_STEEL, label="jb_elb_e", sill_h=0.95)
    if not spec_only:
        # 4 Curved Pleated Black Rubber Accordion Canopy Rings hugging the airliner fuselage seamlessly!
        for k_acc, az in enumerate((18.08, 18.26, 18.44, 18.62)):
            r_bulge = 0.08 if (k_acc % 2 == 0) else 0.0
            m.b.add_box(W(21.4, JB + 2.74 + r_bulge * 0.5, az), (1.88 + r_bulge, 0.16, 0.075), c_dark, MAT_POLYMER)
            m.b.add_box(W(19.56 - r_bulge * 0.5, JB + 1.35, az), (0.14, 1.44, 0.075), c_dark, MAT_POLYMER)
            m.b.add_box(W(23.24 + r_bulge * 0.5, JB + 1.35, az), (0.14, 1.44, 0.075), c_dark, MAT_POLYMER)
        # Grounded steel bogie carriages + dual tires bolted cleanly under Jetbridge support piers (ZERO stray tarmac cylinders!)
        for bx_jb, bz_jb in [(9.9, 22.0), (21.8, 22.0)]:
            m.b.add_box(W(bx_jb, 0.44, bz_jb), (0.52, 0.20, 1.25), c_steel, MAT_STEEL)
            m.b.add_cyl(W(bx_jb, 0.42, bz_jb - 1.15), W(bx_jb, 0.42, bz_jb - 0.72), 0.42, 0.42, segs=12, color=c_dark, mat_id=MAT_POLYMER)
            m.b.add_cyl(W(bx_jb, 0.42, bz_jb + 0.72), W(bx_jb, 0.42, bz_jb + 1.15), 0.42, 0.42, segs=12, color=c_dark, mat_id=MAT_POLYMER)
            m.b.add_cyl(W(bx_jb, 0.42, bz_jb - 1.16), W(bx_jb, 0.42, bz_jb - 0.71), 0.22, 0.22, segs=10, color=(0.76, 0.78, 0.82), mat_id=MAT_STEEL)
            m.b.add_cyl(W(bx_jb, 0.42, bz_jb + 0.71), W(bx_jb, 0.42, bz_jb + 1.16), 0.22, 0.22, segs=10, color=(0.76, 0.78, 0.82), mat_id=MAT_STEEL)
        for lx_jb in (8.0, 13.0, 18.0):
            m.b.add_box(W(lx_jb, JB + 2.58, 22.0), (1.3, 0.04, 0.22), c_led, MAT_EMISS)
    m.box( 9.5, 10.3, 0.44, JB - 0.34, 21.6, 22.4, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="jb_pier_1")
    m.box(21.4, 22.2, 0.44, JB - 0.34, 21.6, 22.4, c_steel, MAT_STEEL, col_mat=COL_STEEL, label="jb_pier_2")
    # Exact MW2 Jetbridge Exterior Stairs (X = 9.5..14.8, Z = 23.8..25.8 climbing East onto Jetbridge + top steel landing!)
    m.stair(9.5, 14.8, 23.8, 25.8, 0.0, JB, 12, (0.38, 0.40, 0.44), MAT_STEEL,
            axis='X', label="jb_ext_stair", support_to_y=0.0)
    m.box(14.6, 16.3, JB - 0.22, JB, 23.75, 25.85, (0.38, 0.40, 0.44), MAT_STEEL, col_mat=COL_STEEL, label="jb_ext_landing")
    if not spec_only:
        m.b.add_box(W(16.22, 0.5 * JB, 25.72), (0.09, 0.5 * JB, 0.09), c_steel, MAT_STEEL)
        m.b.add_box(W(14.72, 0.5 * JB, 25.72), (0.09, 0.5 * JB, 0.09), c_steel, MAT_STEEL)
        m.b.add_box(W(15.45, JB + 0.96, 25.80), (0.85, 0.04, 0.04), c_dark, MAT_STEEL)
        m.b.add_box(W(16.24, JB + 0.96, 24.80), (0.04, 0.04, 1.02), c_dark, MAT_STEEL)

    # --- PARKED 38m REAR-ENGINED WIDEBODY AIRLINER (Exact 1:1 MW2 Position: Nose X=16.0, Fuselage 20.5..53.5, Z=16.0!) ---
    pz_c = 16.0
    prx, pry = 2.65, 2.48
    pcy = PL + 1.05
    c_cockpit_gl = (0.14, 0.22, 0.30)

    m.box(18.0, 54.0, PL - 0.28, PL, pz_c - 2.25, pz_c + 2.25, (0.26, 0.29, 0.36), MAT_CLOTH, col_mat=COL_STEEL, label="plane_floor")
    m.col(18.5, 53.5, pcy + pry - 0.35, pcy + pry + 0.10, pz_c - 1.90, pz_c + 1.90, COL_STEEL, label="plane_roof")
    m.col(20.5, 31.2, PL, pcy + pry - 0.2, pz_c - 2.55, pz_c - 2.22, COL_STEEL, label="plane_wall_nw")
    m.col(33.8, 53.5, PL, pcy + pry - 0.2, pz_c - 2.55, pz_c - 2.22, COL_STEEL, label="plane_wall_ne")
    m.col(22.8, 32.6, PL, pcy + pry - 0.2, pz_c + 2.22, pz_c + 2.55, COL_STEEL, label="plane_wall_sc")
    m.col(35.1, 53.5, PL, pcy + pry - 0.2, pz_c + 2.22, pz_c + 2.55, COL_STEEL, label="plane_wall_se")
    # Low-profile Cockpit Instrument Console collider (Y = PL..PL+0.88 -> OPEN panoramic downward & west sniper sightline!)
    m.box(18.2, 19.6, PL, PL + 0.88, pz_c - 1.72, pz_c + 1.72, (0.18, 0.20, 0.24), MAT_STRUCT, col_mat=COL_STEEL, label="cockpit_dash")

    # Realistic Framed Aircraft Doorways (2.2m wide, leaving continuous curved fuselage crown & belly intact!)
    m.curved_fuselage_shell(
        cx=pz_c, cy_center=pcy, z0=20.5, z1=53.5, rx=prx, ry=pry, thickness=0.22,
        color=c_alum, mat_id=MAT_STRUCT,
        door_gaps=[
            ('S', 20.5, 22.8),
            ('N', 31.2, 33.8),
            ('S', 32.6, 35.0),
        ],
        segs=24, axis='X',
    )
    if not spec_only:
        # Dark metallic aircraft door frames & upper headers around all 3 side cabin doorways
        for (dside, dxa, dxb) in [('S', 20.5, 22.8), ('N', 31.2, 33.8), ('S', 32.6, 35.0)]:
            dsgn = -1.0 if dside == 'N' else 1.0
            dz_f = pz_c + dsgn * (prx - 0.08)
            m.b.add_box(W(dxa, PL + 1.15, dz_f), (0.09, 1.22, 0.16), c_dark, MAT_STRUCT)
            m.b.add_box(W(dxb, PL + 1.15, dz_f), (0.09, 1.22, 0.16), c_dark, MAT_STRUCT)
            m.b.add_box(W(0.5 * (dxa + dxb), PL + 2.34, dz_f), (0.5 * (dxb - dxa) + 0.09, 0.10, 0.16), c_dark, MAT_STRUCT)
            m.b.add_box(W(0.5 * (dxa + dxb), PL + 0.04, dz_f), (0.5 * (dxb - dxa) + 0.09, 0.07, 0.16), c_steel, MAT_STEEL)

        # Airline red/blue cheatline + matching EXTERIOR & INTERIOR oval cabin windows!
        for sgn in (-1.0, 1.0):
            sz_l = pz_c + sgn * (prx + 0.015)
            sz_in = pz_c + sgn * (prx - 0.24)
            segs_x = [(20.6, 31.1), (33.9, 53.3)] if sgn < 0 else [(22.9, 32.5), (35.1, 53.3)]
            for xa, xb in segs_x:
                m.b.add_box(W(0.5 * (xa + xb), PL + 1.18, sz_l), (0.5 * (xb - xa), 0.34, 0.03), c_crimson, MAT_ARCH)
                m.b.add_box(W(0.5 * (xa + xb), PL + 1.60, sz_l), (0.5 * (xb - xa), 0.09, 0.03), (0.16, 0.34, 0.64), MAT_ARCH)
                wx_pos = xa + 0.8
                while wx_pos < xb - 0.5:
                    m.b.add_box(W(wx_pos, PL + 1.18, sz_l + sgn * 0.022), (0.19, 0.23, 0.025), c_cockpit_gl, MAT_GLASS)
                    # Matching recessed interior illuminated oval window bezel inside passenger cabin!
                    m.b.add_box(W(wx_pos, PL + 1.18, sz_in), (0.23, 0.27, 0.03), (0.78, 0.80, 0.84), MAT_ARCH, bevel=0.02)
                    m.b.add_box(W(wx_pos, PL + 1.18, sz_in - sgn * 0.018), (0.17, 0.21, 0.02), (0.68, 0.84, 0.96), MAT_GLASS)
                    wx_pos += 1.05

        # Seamless Lofted Aerodynamic Nose Cone & 6-Pane Panoramic Transparent Cockpit Windshield!
        _add_lofted_airliner_nose(m, 20.5, 16.0, pz_c, pcy, prx, pry, PL, c_alum, c_crimson, c_dark, c_cockpit_gl)

        # OPEN Rear Cabin Exit Bulkhead (1.6m x 2.15m open doorway to bright daylight & rear tail stairs!)
        m.b.add_box(W(53.45, PL + 1.15, pz_c - 1.55), (0.12, 1.35, 0.80), (0.82, 0.84, 0.87), MAT_ARCH)
        m.b.add_box(W(53.45, PL + 1.15, pz_c + 1.55), (0.12, 1.35, 0.80), (0.82, 0.84, 0.87), MAT_ARCH)
        m.b.add_box(W(53.45, PL + 2.48, pz_c), (0.12, 0.42, 2.35), (0.82, 0.84, 0.87), MAT_ARCH)
        m.b.add_box(W(53.45, PL + 2.12, pz_c), (0.14, 0.07, 0.84), c_dark, MAT_STRUCT)
        # Rear exterior boarding deck platform (53.5..55.4) + Elevated Tapered Tail Cone starting cleanly at X=55.2 (open rear doorway below!)
        m.b.add_box(W(54.45, PL - 0.14, pz_c), (1.05, 0.14, 1.45), (0.42, 0.45, 0.49), MAT_STEEL)
        m.b.add_cyl(W(55.1, pcy + 1.35, pz_c), W(60.2, pcy + 1.85, pz_c), 1.35, 0.42, segs=16, color=c_alum, mat_id=MAT_STRUCT)
        m.add_swept_fin(54.8, pz_c, pcy + 1.6, pcy + 9.5, chord0=5.6, chord1=2.3, sweep=3.8,
                        thick0=0.44, thick1=0.16, axis='X', color_base=(0.88, 0.90, 0.92), color_stripe=c_crimson, mat_id=MAT_ARCH)
        m.add_swept_wing(55.4, pz_c - 0.8, 58.6, pz_c - 6.8, pcy + 1.2, pcy + 1.8, chord_root=2.6, chord_tip=1.1, chord_axis='X', color=c_alum, mat_id=MAT_STRUCT)
        m.add_swept_wing(55.4, pz_c + 0.8, 58.6, pz_c + 6.8, pcy + 1.2, pcy + 1.8, chord_root=2.6, chord_tip=1.1, chord_axis='X', color=c_alum, mat_id=MAT_STRUCT)

        # HUGE CLEAN SWEPT MAIN WINGS (elevated y=3.15..4.25m, ZERO under-wing engines -> wide-open sprint lanes!)
        m.add_swept_wing(36.2, pz_c - 2.3, 50.8, pz_c - 20.2, 3.15, 4.25, chord_root=6.8, chord_tip=2.2, thick_root=0.60, thick_tip=0.22, chord_axis='X', color=c_alum, mat_id=MAT_STRUCT, winglet_h=1.25)
        m.add_swept_wing(36.2, pz_c + 2.3, 50.8, pz_c + 20.2, 3.15, 4.25, chord_root=6.8, chord_tip=2.2, thick_root=0.60, thick_tip=0.22, chord_axis='X', color=c_alum, mat_id=MAT_STRUCT, winglet_h=1.25)

        # AUTHENTIC REAR TAIL-MOUNTED TWIN TURBOFAN ENGINES (with recessed dark fan intake, spinner & blades!)
        for sgn in (-1.0, 1.0):
            ez = pz_c + sgn * 3.10
            ey = pcy + 0.55
            m.b.add_box(W(51.0, ey, pz_c + sgn * 2.35), (1.85, 0.24, 0.72), c_steel, MAT_STRUCT)
            m.b.add_cyl(W(48.0, ey, ez), W(53.8, ey, ez), 0.96, 0.82, segs=18, color=(0.82, 0.84, 0.87), mat_id=MAT_STRUCT)
            m.b.add_cyl(W(47.75, ey, ez), W(48.10, ey, ez), 0.98, 0.96, segs=18, color=(0.90, 0.92, 0.95), mat_id=MAT_STEEL)
            m.b.add_cyl(W(48.05, ey, ez), W(48.28, ey, ez), 0.82, 0.80, segs=16, color=(0.08, 0.09, 0.11), mat_id=MAT_GUNMET)
            m.b.add_cyl(W(47.92, ey, ez), W(48.30, ey, ez), 0.08, 0.26, segs=12, color=(0.76, 0.78, 0.82), mat_id=MAT_STEEL)
            for fb_a in (0.0, 0.785, 1.57, 2.355):
                m.b.add_box(W(48.12, ey, ez), (0.03, 0.76, 0.08), (0.56, 0.59, 0.64), MAT_STEEL, rot_xyz=(fb_a, 0.0, 0.0))
            m.b.add_cyl(W(53.7, ey, ez), W(54.5, ey, ez), 0.72, 0.52, segs=14, color=(0.24, 0.26, 0.29), mat_id=MAT_GUNMET)

            # SLEEK CYLINDRICAL BRUSHED-STEEL MAIN LANDING GEAR (oleo strut + diagonal brace + grounded alloy-hub tires!)
            gx_m = 39.0
            gz_m = pz_c + sgn * 3.4
            m.b.add_cyl(W(gx_m, 0.56, gz_m), W(gx_m, 3.18, gz_m), 0.16, 0.19, segs=12, color=(0.74, 0.77, 0.81), mat_id=MAT_STEEL)
            m.b.add_cyl(W(gx_m, 1.45, gz_m), W(gx_m - 0.85, 2.95, gz_m - sgn * 0.45), 0.075, 0.075, segs=8, color=(0.62, 0.65, 0.70), mat_id=MAT_STEEL)
            m.b.add_cyl(W(gx_m, 0.56, gz_m - 0.62), W(gx_m, 0.56, gz_m + 0.62), 0.09, 0.09, segs=10, color=c_steel, mat_id=MAT_STEEL)
            for tz_w in (-0.42, 0.42):
                m.b.add_cyl(W(gx_m, 0.54, gz_m + tz_w - 0.16), W(gx_m, 0.54, gz_m + tz_w + 0.16), 0.58, 0.58, segs=16, color=c_dark, mat_id=MAT_POLYMER)
                m.b.add_cyl(W(gx_m, 0.54, gz_m + tz_w - 0.17), W(gx_m, 0.54, gz_m + tz_w + 0.17), 0.29, 0.29, segs=12, color=(0.78, 0.80, 0.84), mat_id=MAT_STEEL)

        # Dual-Wheel Nose Landing Gear grounded cleanly at y = 0.0
        nx_g = 19.6
        m.b.add_cyl(W(nx_g, 0.44, pz_c), W(nx_g, 2.95, pz_c), 0.14, 0.17, segs=12, color=(0.74, 0.77, 0.81), mat_id=MAT_STEEL)
        m.b.add_cyl(W(nx_g, 1.25, pz_c), W(nx_g + 0.65, 2.65, pz_c), 0.065, 0.065, segs=8, color=c_steel, mat_id=MAT_STEEL)
        for tz_n in (-0.28, 0.28):
            m.b.add_cyl(W(nx_g, 0.44, pz_c + tz_n - 0.11), W(nx_g, 0.44, pz_c + tz_n + 0.11), 0.46, 0.46, segs=14, color=c_dark, mat_id=MAT_POLYMER)
            m.b.add_cyl(W(nx_g, 0.44, pz_c + tz_n - 0.12), W(nx_g, 0.44, pz_c + tz_n + 0.12), 0.22, 0.22, segs=10, color=(0.78, 0.80, 0.84), mat_id=MAT_STEEL)

        # SCULPTED 2-PART AIRLINE PASSENGER SEATS (twin metal legs + raised cushion + contoured seatback + headrest + armrest!)
        for sx_p in (25.6, 27.6, 29.6, 37.2, 39.2, 41.2, 43.2, 45.2, 47.2, 49.2):
            for sgn in (-1.0, 1.0):
                sz_s = pz_c + sgn * 1.48
                # Twin steel support legs with clear under-seat legroom!
                for lz_leg in (-0.42, 0.42):
                    m.b.add_cyl(W(sx_p - 0.12, PL, sz_s + lz_leg), W(sx_p - 0.12, PL + 0.40, sz_s + lz_leg), 0.032, 0.032, segs=6, color=c_steel, mat_id=MAT_STEEL)
                    m.b.add_cyl(W(sx_p + 0.20, PL, sz_s + lz_leg), W(sx_p + 0.20, PL + 0.40, sz_s + lz_leg), 0.032, 0.032, segs=6, color=c_steel, mat_id=MAT_STEEL)
                # Raised seat cushion, angled contoured seatback, crisp white antimacassar headrest & aisle armrest!
                m.b.add_box(W(sx_p, PL + 0.44, sz_s), (0.30, 0.08, 0.56), c_navy, MAT_CLOTH, bevel=0.015)
                m.b.add_box(W(sx_p + 0.24, PL + 0.84, sz_s), (0.08, 0.40, 0.55), c_navy, MAT_CLOTH, bevel=0.015, rot_xyz=(0.0, 0.0, -0.14))
                m.b.add_box(W(sx_p + 0.28, PL + 1.22, sz_s), (0.06, 0.10, 0.50), (0.88, 0.87, 0.84), MAT_CLOTH, rot_xyz=(0.0, 0.0, -0.14))
                m.b.add_box(W(sx_p + 0.02, PL + 0.62, sz_s - sgn * 0.58), (0.24, 0.04, 0.05), c_dark, MAT_POLYMER)
        for sgn in (-1.0, 1.0):
            m.b.add_box(W(37.2, pcy + 1.55, pz_c + sgn * 1.68), (13.2, 0.26, 0.42), (0.84, 0.85, 0.87), MAT_ARCH)
        for lx_p in range(23, 52, 4):
            m.b.add_box(W(lx_p, pcy + pry - 0.38, pz_c), (1.4, 0.04, 0.28), c_led, MAT_EMISS)

    m.col(25.0, 30.2, PL, PL + 1.08, pz_c - 2.15, pz_c - 0.92, COL_PROP, label="plane_seats_nw")
    m.col(25.0, 30.2, PL, PL + 1.08, pz_c + 0.92, pz_c + 2.15, COL_PROP, label="plane_seats_sw")
    m.col(36.6, 49.8, PL, PL + 1.08, pz_c - 2.15, pz_c - 0.92, COL_PROP, label="plane_seats_ne")
    m.col(36.6, 49.8, PL, PL + 1.08, pz_c + 0.92, pz_c + 2.15, COL_PROP, label="plane_seats_se")

    # 1) Mid-Cabin NORTH Mobile Airstair Truck Ramp right next to Flag B (X = 31.3..33.7, Z = 6.2..13.5)
    m.stair(31.3, 33.7, 6.2, 13.5, 0.0, PL, 12, (0.42, 0.45, 0.48), MAT_STEEL,
            axis='Z', label="plane_n_ramp", support_to_y=0.0)
    if not spec_only:
        # Flush top boarding landing platform mating to fuselage doorway
        m.b.add_box(W(32.5, PL - 0.12, 13.65), (1.35, 0.14, 0.55), (0.42, 0.45, 0.48), MAT_STEEL)
        for rx_r in (31.2, 33.8):
            m.b.add_cyl(W(rx_r, 0.92, 6.2), W(rx_r, PL + 0.92, 13.5), 0.065, 0.065, segs=8, color=c_orange, mat_id=MAT_ARCH)
            m.b.add_cyl(W(rx_r, 0.48, 6.2), W(rx_r, PL + 0.48, 13.5), 0.045, 0.045, segs=8, color=c_orange, mat_id=MAT_ARCH)
        m.b.add_box(W(32.5, PL + 2.38, 13.2), (1.55, 0.14, 0.48), (0.86, 0.87, 0.89), MAT_STRUCT)
        m.b.add_box(W(32.5, 0.56, 10.6), (1.35, 0.24, 2.35), (0.24, 0.27, 0.31), MAT_STRUCT)
        m.b.add_box(W(32.5, 0.56,  8.2), (1.38, 0.16, 0.12), c_yellow, MAT_ARCH)
        for tz_st in (9.0, 12.2):
            for sx_st in (31.15, 33.85):
                m.b.add_cyl(W(sx_st - 0.12, 0.36, tz_st), W(sx_st + 0.12, 0.36, tz_st), 0.36, 0.36, segs=12, color=c_dark, mat_id=MAT_POLYMER)

    # 2) Mid-Cabin SOUTH CONTINUOUS UNBLOCKED SAFETY-ORANGE INFLATABLE EMERGENCY SLIDE (~35-deg gentle slope!)
    n_sl = 12
    sl_x0, sl_z0 = 33.8, 18.4
    sl_x1, sl_z1 = 27.6, 26.2
    for i in range(n_sl):
        t0, t1 = i / float(n_sl), (i + 1) / float(n_sl)
        sx_a, sx_b = sl_x0 + (sl_x1 - sl_x0) * t0, sl_x0 + (sl_x1 - sl_x0) * t1
        sz_a, sz_b = sl_z0 + (sl_z1 - sl_z0) * t0, sl_z0 + (sl_z1 - sl_z0) * t1
        sy_top = PL * (1.0 - t0)
        sy_bot = max(0.0, sy_top - 0.36)
        m.col(min(sx_a, sx_b) - 0.72, max(sx_a, sx_b) + 0.72, sy_bot, sy_top, min(sz_a, sz_b), max(sz_a, sz_b), COL_PROP, label=f"slide_s{i}")
    if not spec_only:
        sl_dx, sl_dz = sl_x1 - sl_x0, sl_z1 - sl_z0
        sl_len = math.hypot(sl_dx, sl_dz)
        px_n, pz_n = -sl_dz / sl_len, sl_dx / sl_len
        # Top apron seated flush on south exit threshold
        m.b.add_box(W(sl_x0, PL - 0.04, sl_z0 - 0.10), (1.05, 0.12, 0.42), c_orange, MAT_ARCH)
        for side_s in (-0.82, 0.82):
            p0 = W(sl_x0 + side_s * px_n, PL + 0.18, sl_z0 + side_s * pz_n)
            p1 = W(sl_x1 + side_s * px_n, 0.28,      sl_z1 + side_s * pz_n)
            m.b.add_cyl(p0, p1, 0.28, 0.30, segs=12, color=c_orange, mat_id=MAT_ARCH)
        for k_s in range(7):
            u_s = -0.60 + k_s * 0.20
            m.b.add_cyl(W(sl_x0 + u_s * px_n, PL - 0.06, sl_z0 + u_s * pz_n),
                        W(sl_x1 + u_s * px_n, 0.14,      sl_z1 + u_s * pz_n), 0.15, 0.15, segs=8, color=(0.76, 0.78, 0.81), mat_id=MAT_ARCH)
        # Smooth inflated bottom deceleration pad touching tarmac cleanly (100% UNBLOCKED!)
        m.b.add_cyl(W(sl_x1 - 0.84 * px_n, 0.22, sl_z1 - 0.84 * pz_n),
                    W(sl_x1 + 0.84 * px_n, 0.22, sl_z1 + 0.84 * pz_n), 0.24, 0.24, segs=12, color=c_orange, mat_id=MAT_ARCH)

    # 3) Rear Tail Exit Ladder & Stairs (X = 53.6..59.8, Z = 16.0 -> wide-open East Apron inside X=61.5 fence!)
    m.ladder(53.65, pz_c, 0.0, PL, face='E', width=0.86, label="plane_rear_lad")
    m.stair(59.2, 53.6, pz_c - 1.25, pz_c + 1.25, 0.0, PL, 12, (0.40, 0.43, 0.47), MAT_STEEL,
            axis='X', label="plane_rear_stair", support_to_y=0.0)

    # =========================================================================
    # 13. ICONIC MW2 APRON / TARMAC PROPS & COVER (y = 0.0)
    # =========================================================================
    # --- BLUE STEEL DPE-0009 AIR-FREIGHT CARGO CRATES (exact clusters from official overhead map!) ---
    # Mid-Apron Flag B Cluster (+34.0..+40.0, -3.5..+2.8)
    _add_dpe_crate(m, 34.4, 37.2, 0.0, 1.95, -2.2,  1.2, label="dpe_mid_1")
    _add_dpe_crate(m, 37.2, 40.0, 0.0, 1.95, -3.5, -0.4, label="dpe_mid_2")
    _add_dpe_crate(m, 34.8, 36.8, 0.0, 1.05,  1.2,  2.8, label="dpe_mid_step")
    # North-East Apron Cluster (+45..+51, -14..-7)
    _add_dpe_crate(m, 45.2, 48.2, 0.0, 2.05, -13.2, -9.8, label="dpe_ne_1")
    _add_dpe_crate(m, 48.2, 51.0, 0.0, 1.95, -11.4, -8.2, label="dpe_ne_2")
    _add_dpe_crate(m, 45.5, 47.6, 0.0, 1.05,  -9.8, -8.0, label="dpe_ne_step")
    # West Apron / Cockpit-Side Cluster (+14.5..+20.5, +6..+10.5)
    _add_dpe_crate(m, 14.5, 17.5, 0.0, 2.00,  6.2,  9.4, label="dpe_w_1")
    _add_dpe_crate(m, 17.5, 20.5, 0.0, 1.95,  7.4, 10.6, label="dpe_w_2")
    # Complete Rear-Fuselage ULD Cargo Cluster 3 (+37.5..+51.0, +8.2..+11.6 — closes 7m sightline hole!)
    _add_dpe_crate(m, 37.2, 39.4, 0.0, 1.85,  6.0,  8.4, label="dpe_se_stub")
    _add_dpe_crate(m, 37.8, 41.0, 0.0, 1.95,  8.4, 11.4, label="dpe_se_0")
    _add_dpe_crate(m, 41.0, 44.2, 0.0, 1.95,  8.6, 11.6, label="dpe_se_0b")
    _add_dpe_crate(m, 44.5, 47.5, 0.0, 1.95,  8.2, 11.2, label="dpe_se_1")
    _add_dpe_crate(m, 47.5, 50.2, 0.0, 1.10,  9.2, 11.4, label="dpe_se_2")

    # --- EXACT AXIS-ALIGNED MID-APRON FLAG B T-BARRIER (X=32.0..37.8, Z=-3.2..+3.8) ---
    m.jersey(34.8, -3.0, length=5.2, axis='X', y0=0.0, color=(0.86, 0.85, 0.82), label="jb_flagB_bar")
    m.jersey(32.4,  0.4, length=5.6, axis='Z', y0=0.0, color=(0.86, 0.85, 0.82), label="jb_flagB_stem")

    # --- 3 REALISTIC 4.8m AIRPORT POLICE CRUISERS AT EXACT MW2 POSITIONS! ---
    _add_police_cruiser(m, 33.8,  -9.6, axis='X', y0=0.0, label="police_mid")
    _add_police_cruiser(m, 56.2, -18.2, axis='X', y0=0.0, label="police_g7_n")
    _add_police_cruiser(m, 55.2, -21.2, axis='X', y0=0.0, label="police_g7_s")

    # --- CLIMBABLE ORANGE-AND-WHITE AIRPORT FUEL TANKER TRUCK (Exact 1:1 MW2 Position: X=57.4, Z=-4.2..+5.2!) ---
    tx, tz = 57.4, 0.0
    m.col(tx - 1.55, tx + 1.55, 0.0, 3.05, tz - 4.2, tz + 3.0, COL_STEEL, label="tanker_body")
    m.col(tx - 1.45, tx + 1.45, 0.0, 2.55, tz + 3.0, tz + 5.2, COL_STEEL, label="tanker_cab")
    m.ladder(tx - 1.62, tz + 0.8, 0.0, 3.05, face='W', width=0.72, label="tanker_lad")
    if not spec_only:
        m.b.add_cyl(W(tx, 1.92, tz - 4.0), W(tx, 1.92, tz + 2.7), 1.18, 1.18, segs=16, color=(0.90, 0.90, 0.88), mat_id=MAT_STRUCT)
        m.b.add_cyl(W(tx, 1.92, tz - 1.8), W(tx, 1.92, tz + 0.6), 1.20, 1.20, segs=16, color=c_orange, mat_id=MAT_ARCH)
        m.b.add_box(W(tx, 0.72, tz - 0.5), (1.35, 0.28, 3.6), c_dark, MAT_STEEL)
        m.b.add_box(W(tx, 1.65, tz + 4.0), (1.32, 0.92, 1.10), c_orange, MAT_ARCH, bevel=0.04)
        m.b.add_box(W(tx, 2.02, tz + 5.12), (1.12, 0.36, 0.05), c_cockpit_gl, MAT_GLASS)
        m.b.add_box(W(tx, 3.05, tz - 0.5), (0.85, 0.06, 3.2), c_steel, MAT_STEEL)
        for wz_t in (-3.0, -1.5, 1.3, 4.0):
            for sx_t in (-1.35, 1.35):
                m.b.add_cyl(W(tx + sx_t - 0.14, 0.52, tz + wz_t), W(tx + sx_t + 0.14, 0.52, tz + wz_t), 0.52, 0.52, segs=12, color=c_dark, mat_id=MAT_POLYMER)

    # --- COMPLETE, GROUNDED 2ND PARKED AIRLINER WITH SWEPT TAPERED WINGS (X=+58.8..+98, Z=-12.5)! ---
    m.col(58.8, 64.0, 0.0, 4.8, -15.3, -9.7, COL_STEEL, label="plane2_nose")
    if not spec_only:
        p2z, p2y = -12.5, 4.65
        m.b.add_cyl(W(64.2, p2y, p2z), W(61.2, p2y - 0.16, p2z), 2.45, 1.82, segs=20, color=(0.88, 0.89, 0.91), mat_id=MAT_ARCH)
        m.b.add_cyl(W(61.25, p2y - 0.16, p2z), W(58.8, p2y - 0.42, p2z), 1.82, 0.38, segs=18, color=(0.91, 0.92, 0.94), mat_id=MAT_ARCH)
        for w2_a in (-0.48, -0.16, 0.16, 0.48):
            w2x = 60.8 + 0.52 * abs(w2_a)
            w2z = p2z + math.sin(w2_a) * 1.60
            m.b.add_box(W(w2x, p2y + 0.48, w2z), (0.08, 0.34, 0.42), c_cockpit_gl, MAT_GLASS, rot_xyz=(0.0, w2_a, 0.0))
        m.b.add_cyl(W(61.8, 0.46, p2z), W(61.8, 2.75, p2z), 0.15, 0.17, segs=10, color=c_steel, mat_id=MAT_STEEL)
        for t2z in (-0.28, 0.28):
            m.b.add_cyl(W(61.8, 0.46, p2z + t2z - 0.11), W(61.8, 0.46, p2z + t2z + 0.11), 0.46, 0.46, segs=12, color=c_dark, mat_id=MAT_POLYMER)
        # Exterior fuselage, swept tapered wings (ZERO rectangular wing planks!), rear engines & swept vertical tail!
        m.ext.add_cyl(W(64.0, p2y, p2z), W(93.0, p2y, p2z), 2.45, 2.42, segs=20, color=(0.88, 0.89, 0.91), mat_id=MAT_STRUCT)
        m.ext.add_cyl(W(92.9, p2y, p2z), W(98.5, p2y + 0.55, p2z), 2.42, 0.45, segs=16, color=(0.88, 0.89, 0.91), mat_id=MAT_STRUCT)
        for sgn2 in (-1.0, 1.0):
            m.ext.add_box(W(78.5, p2y + 0.15, p2z + sgn2 * 2.46), (14.2, 0.32, 0.04), c_crimson, MAT_ARCH)
            m.ext.add_cyl(W(80.0, 0.56, p2z + sgn2 * 3.3), W(80.0, 3.1, p2z + sgn2 * 3.3), 0.16, 0.18, segs=8, color=c_steel, mat_id=MAT_STEEL)
            m.ext.add_cyl(W(80.0, 0.56, p2z + sgn2 * 3.3 - 0.28), W(80.0, 0.56, p2z + sgn2 * 3.3 + 0.28), 0.56, 0.56, segs=10, color=c_dark, mat_id=MAT_POLYMER)
            m.ext.add_cyl(W(88.5, p2y + 0.45, p2z + sgn2 * 3.0), W(93.2, p2y + 0.45, p2z + sgn2 * 3.0), 0.88, 0.76, segs=14, color=(0.80, 0.82, 0.85), mat_id=MAT_STRUCT)
            # Swept tapered wings on m.ext
            if IN_BLENDER:
                bm_w = bmesh.new()
                def sec2(t):
                    xx = 78.0 + 13.5 * t
                    zz = p2z + sgn2 * (2.3 + 17.0 * t)
                    yy = 3.25 + 1.0 * t
                    ch = 6.2 - 4.0 * t
                    th = 0.26 - 0.14 * t
                    pts2 = [(-0.5*ch, -0.15*th), (-0.2*ch, th), (0.28*ch, th*0.9), (0.5*ch, 0.05*th), (0.2*ch, -th*0.7), (-0.2*ch, -th*0.9)]
                    return [bm_w.verts.new(W(xx + u, yy + dy, zz)) for (u, dy) in pts2]
                r0, r1 = sec2(0.0), sec2(1.0)
                for ki in range(6):
                    kj = (ki + 1) % 6
                    bm_w.faces.new((r0[ki], r0[kj], r1[kj], r1[ki]))
                bm_w.faces.new(tuple(r0)); bm_w.faces.new(tuple(reversed(r1)))
                bmesh.ops.recalc_face_normals(bm_w, faces=bm_w.faces)
                m.ext._finalize_bm(bm_w, (0.86, 0.88, 0.90), MAT_STRUCT, smooth_deg=35.0)
        m.ext.add_box(W(95.2, p2y + 4.8, p2z), (2.4, 3.8, 0.28), c_crimson, MAT_ARCH)

    # --- ORANGE-AND-WHITE JERSEY BARRIERS (100% CLEAR OF EMERGENCY SLIDE!) & BAGGAGE TRACTOR ---
    m.jersey(23.5,   0.5, length=3.2, axis='X', y0=0.0, color=(0.86, 0.85, 0.83), label="jb_apron_1")
    m.jersey(17.2,  27.8, length=3.4, axis='X', y0=0.0, color=(0.88, 0.42, 0.10), label="jb_apron_2")  # Shifted 9m clear of slide foot!
    m.jersey(40.5,  27.2, length=3.4, axis='X', y0=0.0, color=(0.86, 0.85, 0.83), label="jb_apron_3")
    m.jersey(51.0, -19.5, length=3.0, axis='Z', y0=0.0, color=(0.88, 0.42, 0.10), label="jb_apron_4")
    # Detailed Wheeled Yellow Airport Baggage Tractor (West Apron)
    m.col(8.8, 12.2, 0.0, 1.55, 13.6, 15.8, COL_STEEL, label="lug_tug_w")
    if not spec_only:
        tx_b, tz_b = 10.5, 14.7
        m.b.add_box(W(tx_b, 0.56, tz_b), (1.58, 0.28, 0.94), c_yellow, MAT_ARCH, bevel=0.03)
        m.b.add_box(W(tx_b - 0.65, 0.94, tz_b), (0.85, 0.24, 0.86), c_yellow, MAT_ARCH, bevel=0.03)
        m.b.add_box(W(tx_b + 0.55, 1.26, tz_b), (0.72, 0.44, 0.84), c_dark, MAT_STRUCT)
        m.b.add_box(W(tx_b + 0.55, 1.32, tz_b), (0.66, 0.30, 0.86), c_cockpit_gl, MAT_GLASS)
        m.b.add_box(W(tx_b + 0.55, 1.72, tz_b), (0.76, 0.06, 0.88), c_yellow, MAT_ARCH)
        m.b.add_cyl(W(tx_b + 0.55, 1.78, tz_b), W(tx_b + 0.55, 1.94, tz_b), 0.09, 0.07, segs=8, color=c_amber, mat_id=MAT_EMISS)
        for wx_b in (-1.05, 1.05):
            for wz_b in (-0.88, 0.88):
                m.b.add_cyl(W(tx_b + wx_b, 0.36, tz_b + wz_b - 0.12), W(tx_b + wx_b, 0.36, tz_b + wz_b + 0.12), 0.36, 0.36, segs=12, color=c_dark, mat_id=MAT_POLYMER)
    m.col(38.0, 41.2, 0.0, 1.25, -12.4, -10.2, COL_STEEL, label="lug_cart_ne")
    if not spec_only:
        m.b.add_box(W(39.6, 0.44, -11.3), (1.55, 0.08, 1.02), (0.38, 0.42, 0.46), MAT_STEEL)
        for sx_l, sy_l, sz_l, col_l in [
            (38.8, 0.78, -11.6, (0.58, 0.20, 0.18)), (39.7, 0.82, -11.4, (0.18, 0.28, 0.44)),
            (40.5, 0.74, -11.2, (0.24, 0.26, 0.28)), (39.3, 1.12, -11.0, (0.56, 0.46, 0.28)),
        ]:
            m.b.add_box(W(sx_l, sy_l, sz_l), (0.42, 0.26, 0.34), col_l, MAT_POLYMER, bevel=0.03)
        for wx_c in (38.5, 40.7):
            for wz_c in (-12.1, -10.5):
                m.b.add_cyl(W(wx_c, 0.20, wz_c - 0.08), W(wx_c, 0.20, wz_c + 0.08), 0.20, 0.20, segs=10, color=c_dark, mat_id=MAT_POLYMER)

    # --- EXACT 1:1 EAST PERIMETER FENCE (X=+61.5) + CLOSED 45-DEG SE DIAGONAL CHAINLINK FENCE! ---
    m.chainlink_perimeter(61.4, 61.8, -19.8,  20.0, curb_h=0.45, total_h=4.6, post_step=3.5, label="apron_fence_e")
    m.chainlink_perimeter( 5.2, 46.2,  30.8,  31.2, curb_h=0.45, total_h=4.6, post_step=3.5, label="apron_fence_s")
    _add_angled_fence(m, 46.2, 31.0, 61.6, 20.0, curb_h=0.45, total_h=4.6, post_step=3.5, label="apron_fence_se")

    # 2 clean roof-shelter colliders
    m.col(-64.0,  5.4, RF, RF + 0.55, -43.5,  42.5, COL_CONC, label="term_roof_shelter_w")
    m.col(  5.4, 57.5, RF, RF + 0.55, -43.5, -16.5, COL_CONC, label="term_roof_shelter_e")

    # =========================================================================
    # 14. WATERTIGHT ARCHITECTURAL ROOF DECK + TRUE QUARTER-CIRCLE ATRIUM DOME!
    # =========================================================================
    if not spec_only:
        solid_roof_bays = [
            (-64.2, -36.6, -10.4,  17.0),
            (-47.6, -36.4,  16.5,  28.4),
            (-23.2, -11.5,  16.6,  42.6),
            (-36.6, -23.0,  16.6,  29.0),
            (-12.2,   5.6,  24.2,  39.4),
            (-18.4,  -1.6, -23.6,  24.6),
            (-35.4, -18.0, -33.4,  -9.2),
            (-27.2, -18.0, -41.2, -33.0),
            (-18.4,  14.2, -43.8, -35.0),
            (-18.4,  -6.5, -26.0, -23.2),
            ( -6.8,  14.2, -35.2, -16.2),
            ( 13.8,  47.2, -43.8, -38.4),
            ( 13.8,  20.6, -38.8, -16.2),
            ( 43.4,  57.6, -41.8, -16.2),
        ]
        for (rx0, rx1, rz0, rz1) in solid_roof_bays:
            m.b.add_box(W(0.5 * (rx0 + rx1), RF + 0.34, 0.5 * (rz0 + rz1)),
                        (0.5 * (rx1 - rx0), 0.32, 0.5 * (rz1 - rz0)), c_roof_top, MAT_CONC)
            m.b.add_box(W(0.5 * (rx0 + rx1), RF - 0.02, 0.5 * (rz0 + rz1)),
                        (0.5 * (rx1 - rx0) - 0.06, 0.06, 0.5 * (rz1 - rz0) - 0.06), c_arch, MAT_ARCH)
        # Matching 45-deg SW chamfer roof triangle above Gift Shop
        _add_tri_prism(m.b, [(-36.4, 28.6), (-23.0, 28.6), (-23.0, 42.6)], RF + 0.02, RF + 0.66, c_roof_top, MAT_CONC)
        _add_tri_prism(m.b, [(-36.0, 28.9), (-23.2, 28.9), (-23.2, 42.2)], RF - 0.06, RF + 0.02, c_arch, MAT_ARCH)

        # FLUSH charcoal roof eaves & parapet flashing trim (ZERO protruding stubs!)
        m.b.add_box(W( 5.4, RF + 0.26,  11.85), (0.36, 0.46, 28.15), c_roof_fas, MAT_STRUCT)
        m.b.add_box(W(31.5, RF + 0.26, -16.30), (26.2, 0.46,  0.36), c_roof_fas, MAT_STRUCT)

        # === 1) TRUE QUARTER-CIRCLE CURVED ATRIUM SKYLIGHT DOME (ZERO rectangular skylight box!) ===
        # Center (-36.6, +16.6), quarter-circle sweeping East (-18.4, +16.6) to North (-36.6, -9.2)!
        qx0, qz0 = -36.6, 16.6
        qrx, qrz = 18.2, 25.8
        n_qsec = 10
        # Curved wedge glazing panes STRICTLY INSIDE the quarter-circle + SOLID ROOF SURROUND outside the arc!
        for qi in range(n_qsec):
            a0 = (0.5 * math.pi) * (qi / float(n_qsec))
            a1 = (0.5 * math.pi) * ((qi + 1) / float(n_qsec))
            p_in0  = (qx0 + 0.14 * qrx * math.cos(a0), qz0 - 0.14 * qrz * math.sin(a0))
            p_in1  = (qx0 + 0.14 * qrx * math.cos(a1), qz0 - 0.14 * qrz * math.sin(a1))
            p_out0 = (qx0 + 0.99 * qrx * math.cos(a0), qz0 - 0.99 * qrz * math.sin(a0))
            p_out1 = (qx0 + 0.99 * qrx * math.cos(a1), qz0 - 0.99 * qrz * math.sin(a1))
            # Translucent curved wedge skylight pane
            _add_tri_prism(m.b, [p_in0, p_out0, p_out1, p_in1], RF + 0.56, RF + 0.62, c_glass, MAT_GLASS)
            # Solid watertight roof wedge filling NE exterior corner (-18.4, -9.2) outside the quarter-circle arc!
            _add_tri_prism(m.b, [p_out0, (-18.4, -9.2), p_out1], RF + 0.02, RF + 0.66, c_roof_top, MAT_CONC)
            _add_tri_prism(m.b, [p_out0, (-18.4, -9.2), p_out1], RF - 0.06, RF + 0.02, c_arch, MAT_ARCH)
            # Raised curved outer curb beam + 2 concentric steel purlin arcs + inner hub collar ring!
            m.b.add_cyl(W(p_out0[0], RF + 0.62, p_out0[1]), W(p_out1[0], RF + 0.62, p_out1[1]), 0.22, 0.22, segs=8, color=c_roof_fas, mat_id=MAT_STRUCT)
            m.b.add_cyl(W(p_in0[0],  RF + 0.50, p_in0[1]),  W(p_in1[0],  RF + 0.50, p_in1[1]),  0.16, 0.16, segs=8, color=c_roof_fas, mat_id=MAT_STRUCT)
            for r_frac in (0.44, 0.72):
                pa_r = (qx0 + r_frac * qrx * math.cos(a0), qz0 - r_frac * qrz * math.sin(a0))
                pb_r = (qx0 + r_frac * qrx * math.cos(a1), qz0 - r_frac * qrz * math.sin(a1))
                m.b.add_cyl(W(pa_r[0], RF + 0.48, pa_r[1]), W(pb_r[0], RF + 0.48, pb_r[1]), 0.11, 0.11, segs=8, color=c_roof_fas, mat_id=MAT_STRUCT)
        # Solid inner hub cap at SW corner of quarter-circle + straight West/South curbs + radial steel ribs!
        _add_tri_prism(m.b, [(qx0, qz0), (qx0 + 0.15 * qrx, qz0), (qx0 + 0.11 * qrx, qz0 - 0.11 * qrz), (qx0, qz0 - 0.15 * qrz)], RF + 0.02, RF + 0.66, c_roof_top, MAT_CONC)
        m.b.add_box(W(qx0, RF + 0.52, qz0 - 0.5 * qrz), (0.22, 0.28, 0.5 * qrz), c_roof_fas, MAT_STRUCT)
        m.b.add_box(W(qx0 + 0.5 * qrx, RF + 0.52, qz0), (0.5 * qrx, 0.28, 0.22), c_roof_fas, MAT_STRUCT)
        for qi in range(1, n_qsec):
            ang = (0.5 * math.pi) * (qi / float(n_qsec))
            x_in, z_in = qx0 + 0.14 * qrx * math.cos(ang), qz0 - 0.14 * qrz * math.sin(ang)
            x_out, z_out = qx0 + 0.99 * qrx * math.cos(ang), qz0 - 0.99 * qrz * math.sin(ang)
            m.b.add_cyl(W(x_in, RF + 0.46, z_in), W(x_out, RF + 0.46, z_out), 0.13, 0.13, segs=8, color=c_roof_fas, mat_id=MAT_STRUCT)

        # === 2-4) RECESSED TRANSLUCENT MAT_GLASS SKYLIGHT BAYS WITH RAISED FLASHING CURBS! ===
        skylights = [
            (-18.0,  -6.8, -35.0, -26.0, 3.8),
            ( -1.6,   5.3, -16.3,  24.2, 4.0),
            ( 20.6,  43.4, -38.4, -17.0, 4.4),
        ]
        for (sx0, sx1, sz0, sz1, step) in skylights:
            cx_s, cz_s = 0.5 * (sx0 + sx1), 0.5 * (sz0 + sz1)
            hx_s, hz_s = 0.5 * (sx1 - sx0), 0.5 * (sz1 - sz0)
            m.b.add_box(W(cx_s, RF + 0.56, sz0), (hx_s + 0.16, 0.24, 0.16), c_roof_fas, MAT_STRUCT)
            m.b.add_box(W(cx_s, RF + 0.56, sz1), (hx_s + 0.16, 0.24, 0.16), c_roof_fas, MAT_STRUCT)
            m.b.add_box(W(sx0,  RF + 0.56, cz_s), (0.16, 0.24, hz_s + 0.16), c_roof_fas, MAT_STRUCT)
            m.b.add_box(W(sx1,  RF + 0.56, cz_s), (0.16, 0.24, hz_s + 0.16), c_roof_fas, MAT_STRUCT)
            m.b.add_box(W(cx_s, RF + 0.66, cz_s), (hx_s, 0.04, hz_s), c_glass, MAT_GLASS)
            nx_t = max(2, int(round((sx1 - sx0) / step)))
            for k in range(1, nx_t):
                xk = sx0 + (sx1 - sx0) * (k / float(nx_t))
                m.b.add_box(W(xk, RF + 0.34, cz_s), (0.13, 0.22, hz_s), c_roof_fas, MAT_STRUCT)
            nz_t = max(2, int(round((sz1 - sz0) / step)))
            for k in range(1, nz_t):
                zk = sz0 + (sz1 - sz0) * (k / float(nz_t))
                m.b.add_box(W(cx_s, RF + 0.34, zk), (hx_s, 0.22, 0.13), c_roof_fas, MAT_STRUCT)

        for rux, ruz, ruhx, ruhz in [
            (-52.0,  2.0, 2.4, 3.2), (-26.0, -24.0, 2.2, 2.8), (-10.0, 12.0, 2.0, 2.6),
            (  4.0, -38.5, 2.6, 1.8), ( 52.0, -28.0, 2.4, 2.8), (-20.0, 32.0, 2.2, 2.6),
        ]:
            m.b.add_box(W(rux, RF + 1.15, ruz), (ruhx, 0.52, ruhz), (0.58, 0.60, 0.63), MAT_ARCH)
            m.b.add_cyl(W(rux, RF + 1.66, ruz), W(rux, RF + 1.76, ruz), 0.72, 0.72, segs=12, color=c_dark, mat_id=MAT_POLYMER)
            m.b.add_box(W(rux + ruhx + 1.2, RF + 0.92, ruz), (1.2, 0.24, 0.45), (0.64, 0.67, 0.70), MAT_STEEL)

        for lx_i, lz_i in [
            (-56.0, 3.0), (-42.0, -3.0), (-42.0, 9.0), (-28.0, 26.0), (-18.0, 34.0),
            (-5.0, 33.0), (-10.0, 0.0), (-28.0, -16.0), (-28.0, -28.0), (4.0, -30.5), (54.0, -30.0),
        ]:
            m.b.add_box(W(lx_i, RF - 0.10, lz_i), (1.8, 0.05, 0.24), c_led, MAT_EMISS)

    # =========================================================================
    # 15. EXPANSIVE 260m ZAKHAEV INTERNATIONAL AIRPORT EXTERIOR WORLD
    # =========================================================================
    if not spec_only:
        m.add_exterior_terrain_skirt(hx, hz, outer_r=280.0, ridge_amp=2.6,
                                     color_fn=(0.44, 0.46, 0.49), mat_id=MAT_CONC)
        m.add_ext_runway(122.0, 0.0, length=340.0, width=28.0, axis='Z', markings=True)
        m.add_ext_runway(178.0, 10.0, length=340.0, width=26.0, axis='Z', markings=True)
        m.add_ext_taxiway(64.0, -30.0, 122.0, -30.0, width=11.0)
        m.add_ext_taxiway(64.0,  26.0, 122.0,  26.0, width=11.0)
        m.ext.add_box(W(150.0, 0.02, 0.0), (14.0, 0.04, 155.0), (0.36, 0.40, 0.34), MAT_CONC)
        m.ext.add_box(W( 92.0, 0.02, 52.0), (18.0, 0.04,  34.0), (0.36, 0.40, 0.34), MAT_CONC)
        m.add_ext_terminal_wing(-95.0, -52.0, length=74.0, depth=24.0, height=12.0, axis='X', glass_dir=1)
        m.add_ext_terminal_wing(-95.0,  48.0, length=68.0, depth=22.0, height=11.0, axis='X', glass_dir=1)
        m.add_ext_terminal_wing(  5.0, -78.0, length=76.0, depth=22.0, height=12.0, axis='X', glass_dir=1)
        m.add_ext_hangar( 92.0, -86.0, length=42.0, width=28.0, height=13.0, axis='X')
        m.add_ext_hangar( 84.0,  86.0, length=38.0, width=26.0, height=12.0, axis='X')
        m.add_ext_radar_dome(-86.0, -94.0, height=22.0)
        m.add_ext_floodlight_tower( 72.0, -48.0, height=24.0, aim_x=28.0, aim_z=0.0)
        m.add_ext_floodlight_tower( 72.0,  46.0, height=24.0, aim_x=28.0, aim_z=12.0)
        m.add_ext_floodlight_tower(-76.0, -30.0, height=22.0, aim_x=-30.0, aim_z=0.0)
        tcx, tcz = -82.0, 84.0
        m.ext.add_cyl(W(tcx, 0.0, tcz), W(tcx, 28.5, tcz), 4.6, 3.6, segs=12, color=c_arch, mat_id=MAT_ARCH)
        m.ext.add_cyl(W(tcx, 28.5, tcz), W(tcx, 30.2, tcz), 5.6, 5.8, segs=12, color=c_roof_fas, mat_id=MAT_STRUCT)
        m.ext.add_cyl(W(tcx, 30.2, tcz), W(tcx, 35.0, tcz), 5.0, 6.6, segs=12, color=c_cockpit_gl, mat_id=MAT_GLASS)
        m.ext.add_cyl(W(tcx, 35.0, tcz), W(tcx, 36.8, tcz), 6.9, 6.0, segs=12, color=c_roof_fas, mat_id=MAT_STRUCT)
        m.ext.add_cyl(W(tcx, 36.8, tcz), W(tcx, 42.5, tcz), 0.25, 0.12, segs=8, color=c_steel, mat_id=MAT_STEEL)
        m.ext.add_box(W(tcx, 42.6, tcz), (0.35, 0.35, 0.35), (2.2, 0.2, 0.15), MAT_EMISS)
        m.add_distant_plane( 96.0, -56.0, base_y=0.0, yaw= 0.35, scale=1.05, tail_col=c_crimson)
        m.add_distant_plane(102.0,  58.0, base_y=0.0, yaw=-0.45, scale=1.05, tail_col=c_navy)
        m.add_distant_plane(145.0, -18.0, base_y=0.0, yaw= 1.57, scale=1.00, tail_col=c_crimson)

    # =========================================================================
    # 16. 56-NODE CONNECTED 3D NAVGRAPH, EXACT MW2 DOMINATION FLAGS & SPAWNS
    # =========================================================================
    dom_flags = [
        (-33.5, U,    2.8),   # Flag A: Curved Skylight Atrium (outside Metal Detectors)
        ( 30.0, 0.0,  3.8),   # Flag B: Mid-Apron next to Plane Boarding Ramp & Blue Crates
        ( 30.0, 0.0, -29.0),  # Flag C: Lower Lounge below 3 Escalators
    ]

    spawns_sw = [
        (-60.5, U,  -1.2), (-60.5, U,   3.0), (-60.5, U,   6.8), (-53.6, U,  -4.6),
        (-53.6, U,  12.5), (-55.5, U,   2.8), (-43.0, U,  19.0), (-53.5, U,  -2.2),
    ]
    spawns_ne = [
        ( 51.5, 0.0, -34.5), ( 51.5, 0.0, -28.0), ( 53.5, 0.0, -16.0), ( 53.5, 0.0,  -4.5),
        ( 53.5, 0.0,   6.5), ( 49.5, 0.0,  22.5), ( 43.5, 0.0, -35.0), ( 44.5, 0.0,  25.5),
    ]
    # Iconic Security Spawn looking dead-center East straight through the North Metal Detector Arch into the Atrium!
    start_spawn = (-52.2, U, -4.6, 1.5708)

    wps = [
        # 0..5: Security Spawn & Metal Detector Lanes (y = U)
        (-59.5, U,  -3.5),  # 0  Security NW
        (-59.5, U,   9.0),  # 1  Security SW
        (-52.5, U,  -4.6),  # 2  Pre-MD North
        (-52.5, U,   8.6),  # 3  Pre-MD South
        (-42.0, U,  -4.6),  # 4  Post-MD North
        (-42.0, U,   8.6),  # 5  Post-MD South
        # 6..11: Security Office, Curved Atrium & SW Gift Shop (y = U)
        (-41.5, U,  19.5),  # 6  Security Side Office
        (-33.5, U,   3.0),  # 7  Atrium West (facing Cosmetics)
        (-25.5, U,  -5.5),  # 8  Atrium North (to Burger Cafe)
        (-25.5, U,   9.5),  # 9  Atrium South (clear of Inverted-T kiosk)
        (-29.0, U,  23.0),  # 10 Gift Shop West
        (-19.5, U,  34.5),  # 11 Gift Shop South
        # 12..16: South Lobby, U-Kiosk & Bookstore (y = U)
        ( -7.5, U,  36.2),  # 12 South Lobby West
        (  1.5, U,  32.5),  # 13 South Lobby East
        (-15.5, U,  15.5),  # 14 Bookstore-Gift Corridor
        (-15.5, U,   2.2),  # 15 Bookstore West Entry
        ( -5.5, U,  -0.2),  # 16 Bookstore Interior (to Glass Hallway)
        # 17..23: Burger Town, Checkered Dining & Upper Lounge (y = U)
        (-28.5, U, -15.5),  # 17 SW Checkered Cafe
        (-26.0, U, -24.5),  # 18 Burger Town Front
        (-25.2, U, -32.0),  # 19 Burger Town North
        (-16.0, U, -26.0),  # 20 Checkered Dining SW
        (-16.0, U, -36.0),  # 21 Checkered Dining NW
        ( -2.0, U, -31.0),  # 22 Upper Lounge West (near T-desk)
        ( 11.5, U, -30.5),  # 23 Top of 3 Escalators (Upper Lounge East)
        # 24..28: Main Glass Hallway (y = U)
        (  2.0, U, -19.5),  # 24 Upper Lounge -> Glass Hallway North
        (  2.0, U,  -7.0),  # 25 Glass Hallway Broken Window (AC Jump!)
        (  1.4, U,   3.5),  # 26 Glass Hallway Center
        (  2.0, U,  16.0),  # 27 Glass Hallway South
        (  2.0, U,  22.0),  # 28 Jetbridge Entrance
        # 29..34: Lower Lounge & Gate 7 (y = 0.0)
        ( 22.8, 0.0, -30.5),  # 29 Bottom of 3 Escalators
        ( 30.0, 0.0, -29.0),  # 30 Lower Lounge Center (Flag C)
        ( 39.5, 0.0, -36.5),  # 31 Lower Lounge NE
        ( 27.2, 0.0, -17.5),  # 32 Lower Lounge Apron Door 1
        ( 36.0, 0.0, -17.5),  # 33 Lower Lounge Apron Door 2
        ( 52.0, 0.0, -30.5),  # 34 Gate 7 Cargo Alcove
        # 35..41: Maintenance Awning, AC Hop Route, Red Top Roof & High Ladder
        (  6.2, MW,   -7.2),  # 35 Maintenance West Awning (outside broken glass)
        ( 12.6, 5.64, -7.2),  # 36 AC Unit 3 Top (y = 5.64m)
        ( 14.8, MR,   -8.2),  # 37 Red Top West Entry (y = MR)
        ( 21.5, MR,  -12.5),  # 38 Red Top Center-East (y = MR)
        ( 17.2, MR,  -23.2),  # 39 High Ladder Top on Catwalk (y = MR)
        ( 17.2, 0.0, -25.0),  # 40 High Ladder Bottom in Lower Lounge (y = 0.0)
        ( 18.5, 0.0, -11.0),  # 41 Maintenance Ground Interior (y = 0.0)
        # 42..48: Jetbridge & FLUGRUGER Airliner Interior + Exits
        ( 14.0, JB,   22.0),  # 42 Jetbridge Mid (top of ext stairs)
        ( 21.6, PL,   16.0),  # 43 Plane Front Cabin / Cockpit Entrance
        ( 32.5, PL,   16.0),  # 44 Plane Mid-Cabin (North Ramp & South Slide!)
        ( 46.5, PL,   16.0),  # 45 Plane Rear Cabin
        ( 52.8, PL,   16.0),  # 46 Plane Rear Exit Top (y = PL)
        ( 55.2, 0.0,  16.0),  # 47 Plane Rear Exit Bottom (y = 0.0)
        (  8.8, 0.0,  26.8),  # 48 Bottom of Jetbridge Exterior Stairs
        # 49..55: Exterior Tarmac / Apron & Fuel Tanker (y = 0.0)
        ( 11.5, 0.0,  -2.5),  # 49 West Apron (south of Awning)
        ( 26.5, 0.0,  -4.0),  # 50 Maintenance SE Stairs Bottom
        ( 30.0, 0.0,   3.8),  # 51 Mid-Apron Flag B (bottom of Plane North Ramp)
        ( 42.0, 0.0,  -6.5),  # 52 East-Central Apron (near Police Car & Crates)
        ( 52.0, 0.0, -14.0),  # 53 East Apron North (Gate 7 exit)
        ( 54.8, 0.0,   0.0),  # 54 Fuel Tanker Ladder Bottom (y = 0.0)
        ( 57.4, 3.05,  0.0),  # 55 Fuel Tanker Top (y = 3.05m)
        # 56..58: South-East Tarmac & Emergency Evacuation Slide Lane (100% connected bot coverage!)
        ( 25.5, 0.0,  27.5),  # 56 Emergency Slide Bottom (South Tarmac West-Center)
        ( 45.0, 0.0,  27.5),  # 57 SE Tarmac South (near SE orange spawn)
        ( 52.5, 0.0,  22.5),  # 58 SE Tarmac East (links SE spawns to Rear Plane & East Apron)
    ]
    assert len(wps) == 59, f"Expected 59 WPs, got {len(wps)}"

    nav_edges = [
        (0, 1), (0, 2), (1, 3), (2, 4), (3, 5), (4, 5),
        (4, 7), (5, 7), (5, 6), (6, 10), (7, 8), (7, 9),
        (8, 17), (8, 15), (9, 10), (9, 14), (10, 11), (11, 12),
        (12, 13), (13, 28), (14, 15), (14, 27), (15, 16), (16, 26),
        (17, 18), (18, 19), (18, 20), (19, 21), (20, 21), (20, 22), (21, 22),
        (22, 23), (22, 24), (23, 24),
        (24, 25), (25, 26), (26, 27), (27, 28),
        (23, 29), (29, 30), (29, 40), (30, 31), (30, 32), (30, 33), (31, 34), (33, 34),
        (25, 35), (35, 36), (36, 37), (37, 38), (38, 39), (39, 40), (38, 50),
        (32, 41), (41, 49), (41, 50),
        (28, 42), (42, 43), (42, 48), (43, 44), (44, 45), (45, 46), (46, 47),
        (44, 51), (44, 56),
        (48, 49), (48, 56), (49, 50), (49, 51), (50, 51), (50, 52),
        (32, 50), (33, 52), (34, 53), (51, 52), (52, 53),
        (52, 54), (53, 54), (54, 55), (55, 53), (47, 54), (47, 51),
        (56, 49), (56, 57), (57, 58), (58, 47), (58, 54),
    ]

    power_positions = [
        [21.5, MR, -12.5, "Red Top Maintenance Roof"],
        [20.2, PL,  16.0, "FLUGRUGER Cockpit Sniper Perch"],
        [ 2.0,  U,  -7.0, "Main Glass Hallway Broken Window"],
        [-27.0, U, -28.0, "Burger Town Order Counter"],
        [11.5,  U, -30.5, "Upper Lounge Escalator Balcony"],
        [57.4, 3.05, 0.0, "East Apron Fuel Tanker"],
    ]

    spec = {
        "name": "concourse",
        "bounds": [-hx, hx, -hz, hz],
        "arena_hx": hx,
        "arena_hz": hz,
        "floor_y": 0.0,
        "uav_sonar_range": 58.0,
        "radar_range": 48.0,
        "meshes": {
            "props": "/assets/meshes/concourse_props.snapmesh",
            "exterior": "/assets/meshes/concourse_exterior.snapmesh",
        },
        "colliders": m.colliders,
        "spawns_sw": [list(s) for s in spawns_sw],
        "spawns_ne": [list(s) for s in spawns_ne],
        "dom_flags": [list(f) for f in dom_flags],
        "power_positions": power_positions,
        "start_spawn": list(start_spawn),
        "waypoints": [list(w) for w in wps],
        "nav_edges": [list(e) for e in nav_edges],
    }
    return m, spec


if __name__ == "__main__":
    _, spec = build_concourse(spec_only=True)
    print(f"[concourse] EXACT 1:1 MW2 Terminal V5 spec: {len(spec['colliders'])} colliders, {len(spec['waypoints'])} WPs, {len(spec['nav_edges'])} edges, hx={spec['arena_hx']}, hz={spec['arena_hz']}")

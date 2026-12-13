"""
Shared Wave 10 Blender + Spec-Only geometry helpers for Oil Yard, Concourse, and Boneyard.
Guarantees 1:1 collider-to-visual parity and runs in < 0.2s in --spec-only mode outside Blender.
"""

import math
import os
import sys

try:
    import bmesh
    from mathutils import Matrix, Vector, noise
    IN_BLENDER = True
except ImportError:
    IN_BLENDER = False

# Blender shader material IDs (world_pbr.wgsl)
MAT_SAND    = 1
MAT_CONC    = 2
MAT_RUST    = 3
MAT_HAZARD  = 4
MAT_STEEL   = 5
MAT_OLIVE   = 6
MAT_LADDER  = 7
MAT_BLUE    = 8
MAT_INVIS   = 9
MAT_GUNMET  = 10
MAT_CLOTH   = 11
MAT_BRASS   = 12
MAT_GLASS   = 13
MAT_WOOD_M  = 14  # Blender shader wood
MAT_DRUM    = 15
MAT_POLYMER = 16
MAT_ARCH    = 17
MAT_STRUCT  = 18
MAT_EMISS   = 20
MAT_SIGN    = 22  # Lit textured wall art / signage / livery (terminal_signage_atlas.png)
MAT_SCREEN  = 23  # Backlit emissive FIDS / menu / X-ray / cockpit display (terminal_signage_atlas.png)

# SnapSim collider material IDs (penetrable when <= 0.45m thick: 3, 5, 6, 8)
COL_SAND      = 1
COL_CONC      = 2
COL_CORR      = 3   # Penetrable
COL_HAZARD    = 4
COL_STEEL     = 5   # Penetrable
COL_WOOD      = 6   # Penetrable
COL_LADDER    = 7   # Climbable
COL_BLUE_CORR = 8   # Penetrable
COL_PROP      = 9   # Solid non-penetrable
COL_GLASS     = 10  # Breakable shoot-through architectural glass

# World (x, y, z) -> SnapMeshBuilder Z-mirrored coordinate
W = lambda x, y, z: (x, y, -z)

def atlas_uv(col, row, sx0=0.0, sy0=0.0, sx1=1.0, sy1=1.0, pad_px=8.0):
    """Return (u0, v0, u1, v1) inside 4x4 2048x2048 terminal_signage_atlas.png with safe mip bleed margin."""
    tile_x0 = col * 512.0 + pad_px
    tile_y0 = row * 512.0 + pad_px
    span = 512.0 - 2.0 * pad_px
    u0 = (tile_x0 + sx0 * span) / 2048.0
    v0 = (tile_y0 + sy0 * span) / 2048.0
    u1 = (tile_x0 + sx1 * span) / 2048.0
    v1 = (tile_y0 + sy1 * span) / 2048.0
    return (u0, v0, u1, v1)



def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / max(1e-6, e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


class DummyBuilder:
    """Zero-cost no-op builder for fast pure-Python --spec-only iteration & audit."""
    def __init__(self, world_ao_mode=True):
        self.world_ao_mode = world_ao_mode
        self.parts = []

    def __getattr__(self, name):
        def _noop(*args, **kwargs):
            return None
        return _noop


def make_builder(spec_only=False, world_ao_mode=True):
    if spec_only or not IN_BLENDER:
        return DummyBuilder(world_ao_mode=world_ao_mode)
    blender_dir = "/Users/daleblack/Documents/dev/GroupTherapyOrg/play-snapshot/tools/blender"
    if blender_dir not in sys.path:
        sys.path.insert(0, blender_dir)
    from snapmesh_export import SnapMeshBuilder
    return SnapMeshBuilder(world_ao_mode=world_ao_mode)


def weather_fn(base_rgb, top_y=4.5, dust=0.14):
    if not IN_BLENDER:
        return base_rgb
    br, bg, bb = base_rgb
    def fn(co, n):
        n1 = noise.noise(co * 0.38 + Vector((1.3, 0.7, 2.9)))
        h_t = min(1.0, max(0.0, co.y / max(0.25, top_y)))
        d = (1.0 - smoothstep(0.0, 0.32, h_t)) * dust
        v = 1.0 + 0.08 * n1
        return (
            min(1.0, max(0.02, br * v * (1.0 - d) + 0.56 * d)),
            min(1.0, max(0.02, bg * v * (1.0 - d) + 0.48 * d)),
            min(1.0, max(0.02, bb * v * (1.0 - d) + 0.36 * d)),
        )
    return fn


def alum_fn(base_rgb, oil=0.12):
    if not IN_BLENDER:
        return base_rgb
    br, bg, bb = base_rgb
    def fn(co, n):
        n1 = noise.noise(co * 0.55 + Vector((3.1, 1.4, 5.7)))
        v = 0.94 + 0.12 * n1
        s = oil * max(0.0, -n.y)
        return (
            min(1.0, max(0.04, br * v * (1.0 - s) + 0.20 * s)),
            min(1.0, max(0.04, bg * v * (1.0 - s) + 0.19 * s)),
            min(1.0, max(0.04, bb * v * (1.0 - s) + 0.18 * s)),
        )
    return fn


class MapBuilder:
    """Unified 1:1 visual + SnapSim collider recorder."""
    def __init__(self, name, hx, hz, spec_only=False):
        self.name = name
        self.hx = float(hx)
        self.hz = float(hz)
        self.spec_only = spec_only
        self.b = make_builder(spec_only=spec_only, world_ao_mode=True)
        self.ext = make_builder(spec_only=spec_only, world_ao_mode=True)
        self.colliders = []
        self.labels = []

    def col(self, x0, x1, y0, y1, z0, z1, mat, label=""):
        x0, x1 = round(min(x0, x1), 3), round(max(x0, x1), 3)
        y0, y1 = round(min(y0, y1), 3), round(max(y0, y1), 3)
        z0, z1 = round(min(z0, z1), 3), round(max(z0, z1), 3)
        assert (x1 - x0) > 1e-4 and (y1 - y0) > 1e-4 and (z1 - z0) > 1e-4, f"Degenerate AABB {label}"
        self.colliders.append([x0, x1, y0, y1, z0, z1, int(mat)])
        self.labels.append(label)

    def box(self, x0, x1, y0, y1, z0, z1, color, mesh_mat, col_mat=None,
            bevel=0.018, segments=1, sink_y=0.0, label="", collide=True):
        """Add visual beveled box and (optionally) its exact 1:1 AABB collider."""
        x0, x1 = min(x0, x1), max(x0, x1)
        y0, y1 = min(y0, y1), max(y0, y1)
        z0, z1 = min(z0, z1), max(z0, z1)
        if not self.spec_only:
            cx = 0.5 * (x0 + x1)
            cy = 0.5 * ((y0 - sink_y) + y1)
            cz = 0.5 * (z0 + z1)
            hx = 0.5 * (x1 - x0)
            hy = 0.5 * (y1 - (y0 - sink_y))
            hz = 0.5 * (z1 - z0)
            b_off = min(bevel, hx * 0.25, hy * 0.25, hz * 0.25)
            self.b.add_box(W(cx, cy, cz), (hx, hy, hz), color, mesh_mat, bevel=b_off, segments=segments)
        if collide:
            cm = mesh_mat if col_mat is None else col_mat
            if cm == MAT_WOOD_M:
                cm = COL_WOOD
            elif cm in (MAT_ARCH, MAT_STRUCT, MAT_DRUM, MAT_POLYMER, MAT_GUNMET, MAT_CLOTH, MAT_BRASS, MAT_GLASS, MAT_EMISS):
                cm = COL_PROP
            self.col(x0, x1, y0, y1, z0, z1, cm, label=label)

    def stair(self, x0, x1, z_start, z_end, y0, y1, steps, tread_col, tread_mat,
              rail_col=(0.24, 0.26, 0.29), axis='Z', label="stair", glass_rail=False,
              rails=True, rail_sides=('L', 'R'), escalator=False, support_to_y=None):
        """Walkable stepped ramp/stair/escalator (rise <= 0.34m < IW4_STEP_SIZE=0.4572m) + grounded supports."""
        for i in range(steps):
            t0 = i / float(steps)
            t1 = (i + 1) / float(steps)
            top_y = y0 + (y1 - y0) * t1
            bot_col = max(y0, top_y - 0.38) if i > 0 else y0
            bot_vis = max(y0 - 0.04, y0 + (y1 - y0) * t0 - 0.14) if i > 0 else (y0 - 0.04)
            if axis == 'Z':
                za = z_start + (z_end - z_start) * t0
                zb = z_start + (z_end - z_start) * t1
                zmin, zmax = min(za, zb), max(za, zb)
                self.col(x0, x1, bot_col, top_y, zmin, zmax, COL_PROP, label=f"{label}_s{i}")
                if not self.spec_only:
                    self.b.add_box(
                        W(0.5 * (x0 + x1), 0.5 * (bot_vis + top_y), 0.5 * (zmin + zmax)),
                        (0.5 * (x1 - x0), 0.5 * (top_y - bot_vis), 0.5 * (zmax - zmin) + 0.015),
                        tread_col, tread_mat, bevel=0.01, segments=1,
                    )
                    if escalator:
                        # Yellow escalator step comb edge stripe
                        edge_z = zb if (z_end > z_start) else za
                        self.b.add_box(
                            W(0.5 * (x0 + x1), top_y + 0.005, edge_z),
                            (0.5 * (x1 - x0) - 0.14, 0.008, 0.025),
                            (0.84, 0.66, 0.16), MAT_ARCH,
                        )
            else:
                xa = x0 + (x1 - x0) * t0
                xb = x0 + (x1 - x0) * t1
                xmin, xmax = min(xa, xb), max(xa, xb)
                self.col(xmin, xmax, bot_col, top_y, z_start, z_end, COL_PROP, label=f"{label}_s{i}")
                if not self.spec_only:
                    self.b.add_box(
                        W(0.5 * (xmin + xmax), 0.5 * (bot_vis + top_y), 0.5 * (z_start + z_end)),
                        (0.5 * (xmax - xmin) + 0.015, 0.5 * (top_y - bot_vis), 0.5 * abs(z_end - z_start)),
                        tread_col, tread_mat, bevel=0.01, segments=1,
                    )
                    if escalator:
                        edge_x = xb if (x1 > x0) else xa
                        self.b.add_box(
                            W(edge_x, top_y + 0.005, 0.5 * (z_start + z_end)),
                            (0.025, 0.008, 0.5 * abs(z_end - z_start) - 0.14),
                            (0.84, 0.66, 0.16), MAT_ARCH,
                        )
        if not self.spec_only:
            str_c = (0.20, 0.22, 0.25)
            rise_tot = y1 - y0
            base_supp = support_to_y if support_to_y is not None else (0.0 if y0 < 0.20 else None)
            add_stanchions = (base_supp is not None) and (rise_tot >= 1.0)
            if axis == 'Z':
                if escalator:
                    # Brushed aluminum/slate airport escalator enclosed truss & solid brushed balustrades + rubber handrails
                    deck_c = (0.34, 0.37, 0.41)
                    trim_c = (0.64, 0.67, 0.71)
                    rub_c = (0.10, 0.11, 0.13)
                    # Sloped structural underside belly slab
                    n_truss = 6
                    for k in range(n_truss):
                        ta, tb = k / float(n_truss), (k + 1) / float(n_truss)
                        tm = 0.5 * (ta + tb)
                        zm = z_start + (z_end - z_start) * tm
                        ym = y0 + rise_tot * tm
                        dz_h = 0.5 * abs(z_end - z_start) / n_truss + 0.08
                        self.b.add_box(W(0.5 * (x0 + x1), ym - 0.38, zm), (0.5 * (x1 - x0) + 0.12, 0.24, dz_h), deck_c, MAT_STRUCT, bevel=0.01)
                    for sx in (x0 - 0.08, x1 + 0.08):
                        # Sloped solid balustrade wall panels (brushed steel base + dark slate glass panel + chrome rail + black rubber belt)
                        for k in range(n_truss):
                            ta, tb = k / float(n_truss), (k + 1) / float(n_truss)
                            tm = 0.5 * (ta + tb)
                            zm = z_start + (z_end - z_start) * tm
                            ym = y0 + rise_tot * tm
                            dz_h = 0.5 * abs(z_end - z_start) / n_truss + 0.04
                            self.b.add_box(W(sx, ym + 0.18, zm), (0.11, 0.32, dz_h), trim_c, MAT_STRUCT, bevel=0.01)
                            self.b.add_box(W(sx, ym + 0.68, zm), (0.045, 0.26, dz_h), (0.16, 0.24, 0.32), MAT_GLASS)
                        self.b.add_cyl(W(sx, y0 + 0.98, z_start), W(sx, y1 + 0.98, z_end), 0.062, 0.062, segs=8, color=rub_c, mat_id=MAT_POLYMER)
                        # Grounded escalator entry/exit newel returns
                        self.b.add_box(W(sx, y0 + 0.48, z_start), (0.12, 0.48, 0.28), trim_c, MAT_STRUCT, bevel=0.02)
                        self.b.add_box(W(sx, y1 + 0.48, z_end), (0.12, 0.48, 0.28), trim_c, MAT_STRUCT, bevel=0.02)
                    # Grounded steel portal pier beneath escalator mid-span
                    if add_stanchions:
                        zm_s = z_start + (z_end - z_start) * 0.68
                        ym_s = y0 + rise_tot * 0.68 - 0.48
                        if ym_s > base_supp + 0.35:
                            for sx in (x0 + 0.25, x1 - 0.25):
                                self.b.add_box(W(sx, 0.5 * (base_supp + ym_s), zm_s), (0.16, 0.5 * (ym_s - base_supp), 0.16), (0.28, 0.30, 0.34), MAT_STEEL, bevel=0.01)
                else:
                    for sx in (x0 - 0.035, x1 + 0.035):
                        self.b.add_cyl(W(sx, y0 + 0.02, z_start), W(sx, y1 - 0.14, z_end), 0.082, 0.082, segs=8, color=str_c, mat_id=MAT_STEEL)
                        self.b.add_cyl(W(sx, y0 - 0.04, z_start), W(sx, y1 - 0.26, z_end), 0.055, 0.055, segs=8, color=str_c, mat_id=MAT_STEEL)
                        if add_stanchions:
                            for tk in (0.50, 0.92):
                                zk = z_start + (z_end - z_start) * tk
                                yk = y0 + rise_tot * tk - 0.14
                                if yk > base_supp + 0.25:
                                    self.b.add_cyl(W(sx, base_supp, zk), W(sx, yk, zk), 0.068, 0.068, segs=8, color=str_c, mat_id=MAT_STEEL)
            else:
                zmin_s, zmax_s = min(z_start, z_end), max(z_start, z_end)
                if escalator:
                    deck_c = (0.34, 0.37, 0.41)
                    trim_c = (0.64, 0.67, 0.71)
                    rub_c = (0.10, 0.11, 0.13)
                    n_truss = 6
                    for k in range(n_truss):
                        ta, tb = k / float(n_truss), (k + 1) / float(n_truss)
                        tm = 0.5 * (ta + tb)
                        xm = x0 + (x1 - x0) * tm
                        ym = y0 + rise_tot * tm
                        dx_h = 0.5 * abs(x1 - x0) / n_truss + 0.08
                        self.b.add_box(W(xm, ym - 0.38, 0.5 * (zmin_s + zmax_s)), (dx_h, 0.24, 0.5 * (zmax_s - zmin_s) + 0.12), deck_c, MAT_STRUCT, bevel=0.01)
                    for sz in (zmin_s - 0.08, zmax_s + 0.08):
                        for k in range(n_truss):
                            ta, tb = k / float(n_truss), (k + 1) / float(n_truss)
                            tm = 0.5 * (ta + tb)
                            xm = x0 + (x1 - x0) * tm
                            ym = y0 + rise_tot * tm
                            dx_h = 0.5 * abs(x1 - x0) / n_truss + 0.04
                            self.b.add_box(W(xm, ym + 0.18, sz), (dx_h, 0.32, 0.11), trim_c, MAT_STRUCT, bevel=0.01)
                            self.b.add_box(W(xm, ym + 0.68, sz), (dx_h, 0.26, 0.045), (0.28, 0.42, 0.52), MAT_GLASS)
                        self.b.add_cyl(W(x0, y0 + 0.98, sz), W(x1, y1 + 0.98, sz), 0.062, 0.062, segs=8, color=rub_c, mat_id=MAT_POLYMER)
                        self.b.add_box(W(x0, y0 + 0.48, sz), (0.28, 0.48, 0.12), trim_c, MAT_STRUCT, bevel=0.02)
                        self.b.add_box(W(x1, y1 + 0.48, sz), (0.28, 0.48, 0.12), trim_c, MAT_STRUCT, bevel=0.02)
                    if add_stanchions:
                        xm_s = x0 + (x1 - x0) * 0.32 if y0 > y1 else x0 + (x1 - x0) * 0.68
                        ym_s = (y0 + rise_tot * 0.32 if y0 > y1 else y0 + rise_tot * 0.68) - 0.48
                        if ym_s > base_supp + 0.35:
                            for sz in (zmin_s + 0.25, zmax_s - 0.25):
                                self.b.add_box(W(xm_s, 0.5 * (base_supp + ym_s), sz), (0.16, 0.5 * (ym_s - base_supp), 0.16), (0.28, 0.30, 0.34), MAT_STEEL, bevel=0.01)
                else:
                    for sz in (zmin_s - 0.035, zmax_s + 0.035):
                        self.b.add_cyl(W(x0, y0 + 0.02, sz), W(x1, y1 - 0.14, sz), 0.082, 0.082, segs=8, color=str_c, mat_id=MAT_STEEL)
                        self.b.add_cyl(W(x0, y0 - 0.04, sz), W(x1, y1 - 0.26, sz), 0.055, 0.055, segs=8, color=str_c, mat_id=MAT_STEEL)
                        if add_stanchions:
                            for tk in (0.50, 0.92):
                                xk = x0 + (x1 - x0) * tk
                                yk = y0 + rise_tot * tk - 0.14
                                if yk > base_supp + 0.25:
                                    self.b.add_cyl(W(xk, base_supp, sz), W(xk, yk, sz), 0.068, 0.068, segs=8, color=str_c, mat_id=MAT_STEEL)
        if not self.spec_only and rails and not escalator:
            rmat = MAT_GLASS if glass_rail else MAT_STEEL
            if axis == 'Z':
                sides = []
                if any(s in rail_sides for s in ('L', 'W')):
                    sides.append(x0 + 0.05)
                if any(s in rail_sides for s in ('R', 'E')):
                    sides.append(x1 - 0.05)
                for rx in sides:
                    self.b.add_cyl(W(rx, y0 + 0.94, z_start), W(rx, y1 + 0.94, z_end), 0.038, 0.038, segs=6, color=rail_col, mat_id=MAT_STEEL)
                    self.b.add_cyl(W(rx, y0 + 0.48, z_start), W(rx, y1 + 0.48, z_end), 0.026, 0.026, segs=6, color=rail_col, mat_id=rmat)
                    for k in range(4):
                        tk = k / 3.0
                        zk = z_start + (z_end - z_start) * tk
                        yk = y0 + (y1 - y0) * tk
                        self.b.add_cyl(W(rx, yk, zk), W(rx, yk + 0.94, zk), 0.024, 0.024, segs=6, color=rail_col, mat_id=MAT_STEEL)
            else:
                zmin_s, zmax_s = min(z_start, z_end), max(z_start, z_end)
                sides = []
                if any(s in rail_sides for s in ('L', 'N')):
                    sides.append(zmin_s + 0.05)
                if any(s in rail_sides for s in ('R', 'S')):
                    sides.append(zmax_s - 0.05)
                for rz in sides:
                    self.b.add_cyl(W(x0, y0 + 0.94, rz), W(x1, y1 + 0.94, rz), 0.038, 0.038, segs=6, color=rail_col, mat_id=MAT_STEEL)
                    self.b.add_cyl(W(x0, y0 + 0.48, rz), W(x1, y1 + 0.48, rz), 0.026, 0.026, segs=6, color=rail_col, mat_id=rmat)
                    for k in range(4):
                        tk = k / 3.0
                        xk = x0 + (x1 - x0) * tk
                        yk = y0 + (y1 - y0) * tk
                        self.b.add_cyl(W(xk, yk, rz), W(xk, yk + 0.94, rz), 0.024, 0.024, segs=6, color=rail_col, mat_id=MAT_STEEL)

    def ladder(self, x, z, y0, y1, face='S', width=0.72, label="ladder"):
        """Climbable vertical steel ladder with SnapSim MAT_LADDER trigger AABB + rung geometry."""
        hw = 0.5 * width
        if face in ('S', 'N'):
            self.col(x - hw, x + hw, y0, y1, z - 0.24, z + 0.24, COL_LADDER, label=label)
        else:
            self.col(x - 0.24, x + 0.24, y0, y1, z - hw, z + hw, COL_LADDER, label=label)
        if self.spec_only:
            return
        rail_c = (0.28, 0.26, 0.24)
        rung_c = (0.58, 0.44, 0.16)
        n_rungs = max(3, int(round((y1 - y0) / 0.34)))
        if face in ('S', 'N'):
            for sx in (-hw + 0.06, hw - 0.06):
                self.b.add_cyl(W(x + sx, y0, z), W(x + sx, y1 + 0.35, z), 0.032, 0.032, segs=6, color=rail_c, mat_id=MAT_STEEL)
            for i in range(n_rungs):
                ry = y0 + 0.22 + i * ((y1 - y0 - 0.25) / max(1, n_rungs - 1))
                self.b.add_cyl(W(x - hw + 0.06, ry, z), W(x + hw - 0.06, ry, z), 0.018, 0.018, segs=6, color=rung_c, mat_id=MAT_HAZARD)
        else:
            for sz in (-hw + 0.06, hw - 0.06):
                self.b.add_cyl(W(x, y0, z + sz), W(x, y1 + 0.35, z + sz), 0.032, 0.032, segs=6, color=rail_c, mat_id=MAT_STEEL)
            for i in range(n_rungs):
                ry = y0 + 0.22 + i * ((y1 - y0 - 0.25) / max(1, n_rungs - 1))
                self.b.add_cyl(W(x, ry, z - hw + 0.06), W(x, ry, z + hw - 0.06), 0.018, 0.018, segs=6, color=rung_c, mat_id=MAT_HAZARD)

    def hollow_container(self, cx, cz, length, width, height, axis='X',
                         color=(0.24, 0.34, 0.44), mesh_mat=MAT_BLUE, col_mat=COL_BLUE_CORR,
                         wall_t=0.26, roof_t=0.22, y0=0.0, open_ends=True, label="cont"):
        """Hollow walk-through corrugated shipping container with penetrable <= 0.45m walls, corner castings & swung-back open doors."""
        hl = 0.5 * length
        hw = 0.5 * width
        if axis == 'X':
            self.box(cx - hl, cx + hl, y0, y0 + height - roof_t, cz - hw, cz - hw + wall_t,
                     color, mesh_mat, col_mat=col_mat, label=f"{label}_n")
            self.box(cx - hl, cx + hl, y0, y0 + height - roof_t, cz + hw - wall_t, cz + hw,
                     color, mesh_mat, col_mat=col_mat, label=f"{label}_s")
            self.box(cx - hl, cx + hl, y0 + height - roof_t, y0 + height, cz - hw, cz + hw,
                     color, mesh_mat, col_mat=col_mat, label=f"{label}_roof")
            if not open_ends:
                self.box(cx - hl, cx - hl + wall_t, y0, y0 + height - roof_t, cz - hw + wall_t, cz + hw - wall_t,
                         color, mesh_mat, col_mat=col_mat, label=f"{label}_w")
            if not self.spec_only:
                trim = (0.18, 0.20, 0.22)
                for ex in (cx - hl + 0.08, cx + hl - 0.08):
                    for ez in (cz - hw + 0.08, cz + hw - 0.08):
                        self.b.add_box(W(ex, y0 + 0.5 * height, ez), (0.09, 0.5 * height, 0.09), trim, MAT_STEEL, bevel=0.01)
                n_ribs = max(4, int(length / 0.85))
                for k in range(1, n_ribs):
                    rx = cx - hl + k * (length / n_ribs)
                    self.b.add_box(W(rx, y0 + 0.5 * height, cz - hw - 0.02), (0.04, 0.46 * height, 0.03), color, mesh_mat, bevel=0.006)
                    self.b.add_box(W(rx, y0 + 0.5 * height, cz + hw + 0.02), (0.04, 0.46 * height, 0.03), color, mesh_mat, bevel=0.006)
                # Swung-back open steel cargo doors latched flat against exterior side walls + locking bars
                if open_ends:
                    for end_s in (-1.0, 1.0):
                        dx_d = cx + end_s * (hl - 0.62)
                        for side_s in (-1.0, 1.0):
                            dz_d = cz + side_s * (hw + 0.06)
                            self.b.add_box(W(dx_d, y0 + 0.48 * height, dz_d), (0.58, 0.45 * height, 0.035), color, mesh_mat, bevel=0.008)
                            self.b.add_cyl(W(dx_d - 0.22, y0 + 0.08, dz_d + side_s * 0.04), W(dx_d - 0.22, y0 + 0.90 * height, dz_d + side_s * 0.04), 0.018, 0.018, segs=6, color=trim, mat_id=MAT_STEEL)
        else:
            self.box(cx - hw, cx - hw + wall_t, y0, y0 + height - roof_t, cz - hl, cz + hl,
                     color, mesh_mat, col_mat=col_mat, label=f"{label}_w")
            self.box(cx + hw - wall_t, cx + hw, y0, y0 + height - roof_t, cz - hl, cz + hl,
                     color, mesh_mat, col_mat=col_mat, label=f"{label}_e")
            self.box(cx - hw, cx + hw, y0 + height - roof_t, y0 + height, cz - hl, cz + hl,
                     color, mesh_mat, col_mat=col_mat, label=f"{label}_roof")
            if not open_ends:
                self.box(cx - hw + wall_t, cx + hw - wall_t, y0, y0 + height - roof_t, cz - hl, cz - hl + wall_t,
                         color, mesh_mat, col_mat=col_mat, label=f"{label}_n")
            if not self.spec_only:
                trim = (0.18, 0.20, 0.22)
                for ex in (cx - hw + 0.08, cx + hw - 0.08):
                    for ez in (cz - hl + 0.08, cz + hl - 0.08):
                        self.b.add_box(W(ex, y0 + 0.5 * height, ez), (0.09, 0.5 * height, 0.09), trim, MAT_STEEL, bevel=0.01)
                n_ribs = max(4, int(length / 0.85))
                for k in range(1, n_ribs):
                    rz = cz - hl + k * (length / n_ribs)
                    self.b.add_box(W(cx - hw - 0.02, y0 + 0.5 * height, rz), (0.03, 0.46 * height, 0.04), color, mesh_mat, bevel=0.006)
                    self.b.add_box(W(cx + hw + 0.02, y0 + 0.5 * height, rz), (0.03, 0.46 * height, 0.04), color, mesh_mat, bevel=0.006)
                if open_ends:
                    for end_s in (-1.0, 1.0):
                        dz_d = cz + end_s * (hl - 0.62)
                        for side_s in (-1.0, 1.0):
                            dx_d = cx + side_s * (hw + 0.06)
                            self.b.add_box(W(dx_d, y0 + 0.48 * height, dz_d), (0.035, 0.45 * height, 0.58), color, mesh_mat, bevel=0.008)
                            self.b.add_cyl(W(dx_d + side_s * 0.04, y0 + 0.08, dz_d - 0.22), W(dx_d + side_s * 0.04, y0 + 0.90 * height, dz_d - 0.22), 0.018, 0.018, segs=6, color=trim, mat_id=MAT_STEEL)

    def jersey(self, cx, cz, length=2.4, axis='X', y0=0.0, height=1.12, color=(0.64, 0.59, 0.52), label="jersey"):
        """Classic chest-high Jersey concrete barrier (1.12m headglitch!) with tapered profile & lifting pockets."""
        hl = 0.5 * length
        if axis == 'X':
            self.col(cx - hl, cx + hl, y0, y0 + height, cz - 0.30, cz + 0.30, COL_CONC, label=label)
            if not self.spec_only:
                self.b.add_box(W(cx, y0 + 0.16, cz), (hl, 0.16, 0.30), color, MAT_CONC, bevel=0.02)
                self.b.add_box(W(cx, y0 + 0.40, cz), (hl - 0.015, 0.12, 0.23), color, MAT_CONC, bevel=0.02)
                self.b.add_box(W(cx, y0 + 0.80, cz), (hl - 0.03, 0.32, 0.15), color, MAT_CONC, bevel=0.025)
                # Reflective amber highway delineator tab on top center
                self.b.add_box(W(cx, y0 + height + 0.02, cz), (0.14, 0.02, 0.06), (0.86, 0.60, 0.14), MAT_ARCH)
        else:
            self.col(cx - 0.30, cx + 0.30, y0, y0 + height, cz - hl, cz + hl, COL_CONC, label=label)
            if not self.spec_only:
                self.b.add_box(W(cx, y0 + 0.16, cz), (0.30, 0.16, hl), color, MAT_CONC, bevel=0.02)
                self.b.add_box(W(cx, y0 + 0.40, cz), (0.23, 0.12, hl - 0.015), color, MAT_CONC, bevel=0.02)
                self.b.add_box(W(cx, y0 + 0.80, cz), (0.15, 0.32, hl - 0.03), color, MAT_CONC, bevel=0.025)
                self.b.add_box(W(cx, y0 + height + 0.02, cz), (0.06, 0.02, 0.14), (0.86, 0.60, 0.14), MAT_ARCH)

    def crate(self, x0, x1, y0, y1, z0, z1, color=(0.56, 0.43, 0.27), mesh_mat=MAT_WOOD_M, col_mat=COL_WOOD, label="crate"):
        """Wooden military/freight supply crate with pallet runners, corner battens & dark iron corner brackets."""
        self.col(x0, x1, y0, y1, z0, z1, col_mat, label=label)
        if self.spec_only:
            return
        cx, cz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
        hx, hz = 0.5 * (x1 - x0), 0.5 * (z1 - z0)
        h = y1 - y0
        trim = (color[0] * 0.76, color[1] * 0.76, color[2] * 0.76)
        iron = (0.18, 0.19, 0.21)
        # Grounded pallet skid base (y0..y0+0.11) + main planked crate body (y0+0.11..y1)
        skid_h = min(0.11, h * 0.14)
        body_y0 = y0 + skid_h
        body_cy = 0.5 * (body_y0 + y1)
        body_hy = 0.5 * (y1 - body_y0)
        self.b.add_box(W(cx, body_cy, cz), (hx, body_hy, hz), color, mesh_mat, bevel=0.015)
        # Pallet deck & 3 support runner blocks underneath
        self.b.add_box(W(cx, y0 + skid_h - 0.02, cz), (hx + 0.02, 0.02, hz + 0.02), trim, mesh_mat, bevel=0.005)
        if hx >= hz:
            for rx in (-hx + 0.10, 0.0, hx - 0.10):
                self.b.add_box(W(cx + rx, y0 + 0.5 * (skid_h - 0.02), cz), (0.08, 0.5 * (skid_h - 0.02), hz), trim, mesh_mat)
        else:
            for rz in (-hz + 0.10, 0.0, hz - 0.10):
                self.b.add_box(W(cx, y0 + 0.5 * (skid_h - 0.02), cz + rz), (hx, 0.5 * (skid_h - 0.02), 0.08), trim, mesh_mat)
        # Top/bottom perimeter battens + vertical corner posts + dark steel strapping bands
        self.b.add_box(W(cx, y1 - 0.045, cz), (hx + 0.022, 0.045, hz + 0.022), trim, mesh_mat, bevel=0.008)
        self.b.add_box(W(cx, body_y0 + 0.045, cz), (hx + 0.022, 0.045, hz + 0.022), trim, mesh_mat, bevel=0.008)
        for sx in (-1.0, 1.0):
            for sz in (-1.0, 1.0):
                self.b.add_box(W(cx + sx * (hx - 0.04), body_cy, cz + sz * (hz - 0.04)), (0.055, body_hy, 0.055), trim, mesh_mat, bevel=0.006)
        # Dual steel banding straps wrapping crate
        if hx >= hz and hx > 0.45:
            for sx in (-0.45 * hx, 0.45 * hx):
                self.b.add_box(W(cx + sx, body_cy, cz), (0.025, body_hy + 0.008, hz + 0.015), iron, MAT_STEEL)
        elif hz > 0.45:
            for sz in (-0.45 * hz, 0.45 * hz):
                self.b.add_box(W(cx, body_cy, cz + sz), (hx + 0.015, body_hy + 0.008, 0.025), iron, MAT_STEEL)

    def salvage_panel(self, x0, x1, y0, y1, z0, z1, color=(0.36, 0.39, 0.43), mesh_mat=MAT_STEEL,
                      col_mat=COL_STEEL, label="panel"):
        """Grounded industrial corrugated salvage/baffle panel bolted to steel H-posts with base plates (preserves thin penetrable collider!)."""
        self.col(x0, x1, y0, y1, z0, z1, col_mat, label=label)
        if self.spec_only:
            return
        cx, cy, cz = 0.5 * (x0 + x1), 0.5 * (y0 + y1), 0.5 * (z0 + z1)
        hx, hy, hz = 0.5 * (x1 - x0), 0.5 * (y1 - y0), 0.5 * (z1 - z0)
        frame_c = (0.20, 0.22, 0.25)
        is_x = hx >= hz
        # Inner steel panel sheet
        self.b.add_box(W(cx, cy, cz), (hx, hy - 0.03, hz), color, mesh_mat, bevel=0.01)
        # Top & bottom steel C-channel rails
        self.b.add_box(W(cx, y1 - 0.04, cz), (hx + 0.015, 0.045, hz + 0.015), frame_c, MAT_STEEL, bevel=0.008)
        self.b.add_box(W(cx, y0 + 0.04, cz), (hx + 0.015, 0.045, hz + 0.015), frame_c, MAT_STEEL, bevel=0.008)
        if is_x:
            n_posts = max(2, int(round((x1 - x0) / 1.15)) + 1)
            for i in range(n_posts):
                px = x0 + 0.08 + i * ((x1 - x0 - 0.16) / max(1, n_posts - 1))
                self.b.add_box(W(px, cy, cz), (0.055, hy + 0.02, hz + 0.035), frame_c, MAT_STEEL, bevel=0.008)
                self.b.add_box(W(px, y0 + 0.025, cz), (0.12, 0.025, hz + 0.14), frame_c, MAT_STEEL, bevel=0.005)
        else:
            n_posts = max(2, int(round((z1 - z0) / 1.15)) + 1)
            for i in range(n_posts):
                pz = z0 + 0.08 + i * ((z1 - z0 - 0.16) / max(1, n_posts - 1))
                self.b.add_box(W(cx, cy, pz), (hx + 0.035, hy + 0.02, 0.055), frame_c, MAT_STEEL, bevel=0.008)
                self.b.add_box(W(cx, y0 + 0.025, pz), (hx + 0.14, 0.025, 0.12), frame_c, MAT_STEEL, bevel=0.005)

    def airport_seating(self, x0, x1, y0, y1, z0, z1, col_mat=COL_STEEL, kind="bench", label="seat"):
        """Authentic airport terminal gate tandem seating row OR architectural departure desk/planter (preserves exact penetrable collider!)."""
        self.col(x0, x1, y0, y1, z0, z1, col_mat, label=label)
        if self.spec_only:
            return
        cx, cz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
        hx, hz = 0.5 * (x1 - x0), 0.5 * (z1 - z0)
        is_x = hx >= hz
        span = (x1 - x0) if is_x else (z1 - z0)
        c_navy = (0.16, 0.23, 0.36)
        c_chrome = (0.72, 0.75, 0.79)
        c_dark = (0.18, 0.20, 0.24)
        c_wood = (0.50, 0.34, 0.21)
        c_arch = (0.84, 0.86, 0.88)
        if kind == "desk":
            # Modern airport gate check-in desk / architectural wood-and-stone podium with recessed toe-kick & backlit strip
            self.b.add_box(W(cx, y0 + 0.07, cz), (hx - 0.04, 0.07, hz - 0.04), c_dark, MAT_STEEL)
            self.b.add_box(W(cx, y0 + 0.58, cz), (hx, 0.44, hz), c_wood if col_mat == COL_WOOD else c_arch, MAT_WOOD_M if col_mat == COL_WOOD else MAT_ARCH, bevel=0.015)
            self.b.add_box(W(cx, y1 - 0.04, cz), (hx + 0.04, 0.045, hz + 0.04), (0.28, 0.31, 0.36), MAT_STRUCT, bevel=0.01)
            # Subtle brushed steel vertical dividers
            if is_x:
                for ox in (-hx + 0.06, 0.0, hx - 0.06):
                    self.b.add_box(W(cx + ox, y0 + 0.58, cz), (0.03, 0.44, hz + 0.012), c_chrome, MAT_STEEL)
            else:
                for oz in (-hz + 0.06, 0.0, hz - 0.06):
                    self.b.add_box(W(cx, y0 + 0.58, cz + oz), (hx + 0.012, 0.44, 0.03), c_chrome, MAT_STEEL)
            return
        # Airport Tandem Gate Seating Row (chrome beam + twin legs + individual sculpted cushions & backrests + armrests!)
        n_seats = max(2, int(round(span / 0.68)))
        # Horizontal chrome under-beam + grounded steel legs
        if is_x:
            self.b.add_box(W(cx, y0 + 0.34, cz), (hx - 0.14, 0.045, 0.055), c_chrome, MAT_STRUCT)
            for lx in (-hx + 0.24, hx - 0.24):
                self.b.add_box(W(cx + lx, y0 + 0.18, cz), (0.04, 0.18, hz + 0.06), c_dark, MAT_STEEL, bevel=0.008)
                self.b.add_box(W(cx + lx, y0 + 0.02, cz), (0.08, 0.02, hz + 0.14), c_chrome, MAT_STEEL)
            seat_w = (span - 0.16) / n_seats
            for i in range(n_seats):
                sx = x0 + 0.08 + (i + 0.5) * seat_w
                # Seat pan + tall curved backrest + low partition backing (keeps silhouette consistent with 1.12m cover)
                self.b.add_box(W(sx, y0 + 0.44, cz), (0.44 * seat_w, 0.05, hz + 0.08), c_navy, MAT_CLOTH, bevel=0.02)
                self.b.add_box(W(sx, y0 + 0.78, cz), (0.44 * seat_w, 0.32, max(0.08, hz * 0.55)), c_navy, MAT_CLOTH, bevel=0.025)
                # Chrome armrests between seats
                self.b.add_box(W(sx - 0.48 * seat_w, y0 + 0.62, cz), (0.022, 0.03, hz + 0.08), c_chrome, MAT_STEEL)
            self.b.add_box(W(x1 - 0.08, y0 + 0.62, cz), (0.022, 0.03, hz + 0.08), c_chrome, MAT_STEEL)
            # Top chrome grab rail along backrest crest
            self.b.add_cyl(W(x0 + 0.08, y1 - 0.02, cz), W(x1 - 0.08, y1 - 0.02, cz), 0.022, 0.022, segs=6, color=c_chrome, mat_id=MAT_STEEL)
        else:
            self.b.add_box(W(cx, y0 + 0.34, cz), (0.055, 0.045, hz - 0.14), c_chrome, MAT_STRUCT)
            for lz in (-hz + 0.24, hz - 0.24):
                self.b.add_box(W(cx, y0 + 0.18, cz + lz), (hx + 0.06, 0.18, 0.04), c_dark, MAT_STEEL, bevel=0.008)
                self.b.add_box(W(cx, y0 + 0.02, cz + lz), (hx + 0.14, 0.02, 0.08), c_chrome, MAT_STEEL)
            seat_w = (span - 0.16) / n_seats
            for i in range(n_seats):
                sz = z0 + 0.08 + (i + 0.5) * seat_w
                self.b.add_box(W(cx, y0 + 0.44, sz), (hx + 0.08, 0.05, 0.44 * seat_w), c_navy, MAT_CLOTH, bevel=0.02)
                self.b.add_box(W(cx, y0 + 0.78, sz), (max(0.08, hx * 0.55), 0.32, 0.44 * seat_w), c_navy, MAT_CLOTH, bevel=0.025)
                self.b.add_box(W(cx, y0 + 0.62, sz - 0.48 * seat_w), (hx + 0.08, 0.03, 0.022), c_chrome, MAT_STEEL)
            self.b.add_box(W(cx, y0 + 0.62, z1 - 0.08), (hx + 0.08, 0.03, 0.022), c_chrome, MAT_STEEL)
            self.b.add_cyl(W(cx, y1 - 0.02, z0 + 0.08), W(cx, y1 - 0.02, z1 - 0.08), 0.022, 0.022, segs=6, color=c_chrome, mat_id=MAT_STEEL)

    def drum_cluster(self, cx, cz, y0=0.0, color=(0.24, 0.36, 0.46), count=3, label="drums"):
        """Cluster of 2-3 steel 55-gallon oil drums (~1.06m headglitch cover!) with bungs & rolling hoops."""
        offs = [(-0.34, -0.26), (0.34, -0.22), (0.0, 0.32)][:count]
        self.col(cx - 0.68, cx + 0.68, y0, y0 + 1.06, cz - 0.62, cz + 0.62, COL_STEEL, label=label)
        if self.spec_only:
            return
        for ox, oz in offs:
            self.b.add_cyl(W(cx + ox, y0, cz + oz), W(cx + ox, y0 + 1.06, cz + oz), 0.30, 0.30, segs=12, color=color, mat_id=MAT_DRUM)
            for ry in (0.35, 0.71):
                self.b.add_cyl(W(cx + ox, y0 + ry - 0.02, cz + oz), W(cx + ox, y0 + ry + 0.02, cz + oz), 0.315, 0.315, segs=12, color=(0.20, 0.22, 0.24), mat_id=MAT_STEEL)
            # Top lip rim + bung cap
            self.b.add_cyl(W(cx + ox, y0 + 1.04, cz + oz), W(cx + ox, y0 + 1.08, cz + oz), 0.305, 0.305, segs=12, color=(0.22, 0.24, 0.26), mat_id=MAT_STEEL)
            self.b.add_cyl(W(cx + ox + 0.14, y0 + 1.05, cz + oz), W(cx + ox + 0.14, y0 + 1.10, cz + oz), 0.035, 0.035, segs=6, color=(0.16, 0.17, 0.18), mat_id=MAT_STEEL)

    def sandbag_wall(self, cx, cz, length=2.8, axis='X', y0=0.0, height=1.10, label="sandbags"):
        """Chest-high sandbag fortification wall (1.10m headglitch!) with tight overlapping staggered burlap courses (zero daylight gaps!)."""
        hl = 0.5 * length
        if axis == 'X':
            self.col(cx - hl, cx + hl, y0, y0 + height, cz - 0.36, cz + 0.36, COL_CONC, label=label)
        else:
            self.col(cx - 0.36, cx + 0.36, y0, y0 + height, cz - hl, cz + hl, COL_CONC, label=label)
        if self.spec_only:
            return
        rows = 4
        n_bags = max(4, int(math.ceil(length / 0.54)))
        step = (length - 0.56) / max(1, n_bags - 1)
        half_bag = max(0.32, 0.56 * step)
        for r in range(rows):
            ry = y0 + 0.135 + r * 0.265
            depth = 0.34 - r * 0.022
            for i in range(n_bags):
                shade = 0.96 + 0.06 * ((i + r * 2) % 3 - 1)
                c_bag = (0.62 * shade, 0.55 * shade, 0.41 * shade)
                base_p = -hl + 0.28 + i * step
                if r % 2 == 1:
                    base_p += 0.10 if (i < n_bags - 1) else -0.06
                base_p = max(-hl + half_bag * 0.82, min(hl - half_bag * 0.82, base_p))
                if axis == 'X':
                    self.b.add_box(W(cx + base_p, ry, cz), (half_bag, 0.145, depth), c_bag, MAT_CLOTH, bevel=0.065, segments=1)
                else:
                    self.b.add_box(W(cx, ry, cz + base_p), (depth, 0.145, half_bag), c_bag, MAT_CLOTH, bevel=0.065, segments=1)

    def chainlink_perimeter(self, x0, x1, z0, z1, curb_h=0.45, total_h=4.4, post_step=4.0, label="fence"):
        """
        Open see-through chainlink perimeter revealing exterior vistas!
        Low concrete curb + spaced steel posts + top/mid rails + diagonal wire bars visually,
        with clean arena boundary collider.
        """
        is_x = abs(x1 - x0) > abs(z1 - z0)
        if is_x:
            cz = 0.5 * (z0 + z1)
            self.col(x0, x1, 0.0, total_h, cz - 0.22, cz + 0.22, COL_CONC, label=label)
            if self.spec_only:
                return
            self.b.add_box(W(0.5 * (x0 + x1), 0.5 * curb_h, cz), (0.5 * abs(x1 - x0), 0.5 * curb_h, 0.22), (0.58, 0.54, 0.46), MAT_CONC, bevel=0.02)
            length = abs(x1 - x0)
            n = max(2, int(round(length / post_step)))
            c_post = (0.36, 0.38, 0.40)
            for i in range(n + 1):
                px = min(x0, x1) + i * (length / n)
                self.b.add_cyl(W(px, curb_h, cz), W(px, total_h, cz), 0.055, 0.055, segs=6, color=c_post, mat_id=MAT_STEEL)
                self.b.add_cyl(W(px, total_h, cz), W(px, total_h + 0.45, cz + (0.35 if cz < 0 else -0.35)), 0.032, 0.032, segs=6, color=c_post, mat_id=MAT_STEEL)
            for ry in (curb_h + 0.08, 0.5 * (curb_h + total_h), total_h - 0.08):
                self.b.add_cyl(W(x0, ry, cz), W(x1, ry, cz), 0.036, 0.036, segs=6, color=c_post, mat_id=MAT_STEEL)
            for i in range(n):
                xa = min(x0, x1) + i * (length / n)
                xb = min(x0, x1) + (i + 1) * (length / n)
                self.b.add_cyl(W(xa, curb_h + 0.1, cz), W(xb, total_h - 0.1, cz), 0.014, 0.014, segs=4, color=(0.45, 0.47, 0.49), mat_id=MAT_STEEL)
                self.b.add_cyl(W(xb, curb_h + 0.1, cz), W(xa, total_h - 0.1, cz), 0.014, 0.014, segs=4, color=(0.45, 0.47, 0.49), mat_id=MAT_STEEL)
        else:
            cx = 0.5 * (x0 + x1)
            self.col(cx - 0.22, cx + 0.22, 0.0, total_h, z0, z1, COL_CONC, label=label)
            if self.spec_only:
                return
            self.b.add_box(W(cx, 0.5 * curb_h, 0.5 * (z0 + z1)), (0.22, 0.5 * curb_h, 0.5 * abs(z1 - z0)), (0.58, 0.54, 0.46), MAT_CONC, bevel=0.02)
            length = abs(z1 - z0)
            n = max(2, int(round(length / post_step)))
            c_post = (0.36, 0.38, 0.40)
            for i in range(n + 1):
                pz = min(z0, z1) + i * (length / n)
                self.b.add_cyl(W(cx, curb_h, pz), W(cx, total_h, pz), 0.055, 0.055, segs=6, color=c_post, mat_id=MAT_STEEL)
                self.b.add_cyl(W(cx, total_h, pz), W(cx + (0.35 if cx < 0 else -0.35), total_h + 0.45, pz), 0.032, 0.032, segs=6, color=c_post, mat_id=MAT_STEEL)
            for ry in (curb_h + 0.08, 0.5 * (curb_h + total_h), total_h - 0.08):
                self.b.add_cyl(W(cx, ry, z0), W(cx, ry, z1), 0.036, 0.036, segs=6, color=c_post, mat_id=MAT_STEEL)
            for i in range(n):
                za = min(z0, z1) + i * (length / n)
                zb = min(z0, z1) + (i + 1) * (length / n)
                self.b.add_cyl(W(cx, curb_h + 0.1, za), W(cx, total_h - 0.1, zb), 0.014, 0.014, segs=4, color=(0.45, 0.47, 0.49), mat_id=MAT_STEEL)
                self.b.add_cyl(W(cx, curb_h + 0.1, zb), W(cx, total_h - 0.1, za), 0.014, 0.014, segs=4, color=(0.45, 0.47, 0.49), mat_id=MAT_STEEL)

    def curved_fuselage_shell(self, cx, cy_center, z0, z1, rx, ry, thickness=0.22,
                              color=(0.82, 0.84, 0.86), mat_id=MAT_STRUCT,
                              window_zs=None, door_gaps=None, open_windows=None,
                              segs=24, open_bottom_angle=None, ground_y=None,
                              interior_ribs=True, axis='Z'):
        """
        True curved elliptical aluminum aircraft fuselage shell with:
          - Grounded lower belly (clamped flush into dirt at ground_y when specified -> ZERO floating open-bottom hulls!)
          - Exact longitudinal splitting at door_gaps & open_windows edges (razor-sharp portals, zero coarse ring overhangs!)
          - Real OPEN framed eye-height cabin viewports via open_windows=[(side, za, zb, y_sill, y_head), ...]
            so players inside have waist-high leg cover AND clear vision/shooting out cabin windows!
          - Interior aluminum structural ring frames & overhead stringer conduit.
        axis='Z': fuselage runs along Z in [z0, z1] centered at X=cx (doors/windows 'W'/'E').
        axis='X': fuselage runs along X in [z0, z1] centered at Z=cx (doors/windows 'N'/'S').
        """
        if self.spec_only or not IN_BLENDER:
            return
        door_gaps = door_gaps or []        # list of (side, za, zb)
        open_windows = open_windows or []  # list of (side, za, zb, y_sill, y_head)

        # Build exact sorted longitudinal ring breakpoints including every door & open-window edge!
        pts = {round(float(z0), 4), round(float(z1), 4)}
        for (_, dza, dzb) in door_gaps:
            if z0 < dza < z1:
                pts.add(round(float(dza), 4))
            if z0 < dzb < z1:
                pts.add(round(float(dzb), 4))
        for (_, wza, wzb, _, _) in open_windows:
            if z0 < wza < z1:
                pts.add(round(float(wza), 4))
            if z0 < wzb < z1:
                pts.add(round(float(wzb), 4))
        sorted_pts = sorted(pts)
        rings = []
        for a, b in zip(sorted_pts[:-1], sorted_pts[1:]):
            span = b - a
            if span < 0.04:
                continue
            n_sub = max(1, int(math.ceil(span / 1.8)))
            for k in range(n_sub):
                rings.append((a + k * span / n_sub, a + (k + 1) * span / n_sub))

        def to_world(trans, yv, longi):
            return W(trans, yv, longi) if axis == 'Z' else W(longi, yv, trans)

        # If grounded on dirt (e.g. Boneyard), extend belly smoothly down to ground_y - 0.06m (zero floating air gap!)
        floor_clip = (ground_y - 0.06) if ground_y is not None else None
        door_y_bot = (ground_y - 0.02) if ground_y is not None else (cy_center - 0.46 * ry)
        door_y_top = (ground_y + 2.38) if ground_y is not None else (cy_center + 0.62 * ry)

        for (za, zb) in rings:
            zm = 0.5 * (za + zb)
            for s in range(segs):
                a0 = (s / float(segs)) * 2.0 * math.pi
                a1 = ((s + 1) / float(segs)) * 2.0 * math.pi
                am = 0.5 * (a0 + a1)
                ca, sa = math.cos(am), math.sin(am)
                ym = cy_center + ry * sa
                if floor_clip is not None:
                    # Skip the buried bottom-most floor arc beneath ground_y - 0.14m so interior floor stays clean flat dirt/deck!
                    y0_e = cy_center + ry * math.sin(a0)
                    y1_e = cy_center + ry * math.sin(a1)
                    if y0_e < floor_clip - 0.04 and y1_e < floor_clip - 0.04:
                        continue
                elif open_bottom_angle is not None:
                    if sa < open_bottom_angle:
                        continue
                side_tag = ('W' if ca < 0 else 'E') if axis == 'Z' else ('N' if ca < 0 else 'S')
                skip = False
                for (side, dza, dzb) in door_gaps:
                    if side == side_tag and (dza <= zm <= dzb) and abs(ca) > 0.42:
                        if door_y_bot <= ym <= door_y_top:
                            skip = True
                            break
                if not skip:
                    for (side, wza, wzb, wy0, wy1) in open_windows:
                        if side == side_tag and (wza <= zm <= wzb) and abs(ca) > 0.45:
                            if wy0 <= ym <= wy1:
                                skip = True
                                break
                if skip:
                    continue
                bm = bmesh.new()
                xo0, yo0 = cx + rx * math.cos(a0), cy_center + ry * math.sin(a0)
                xo1, yo1 = cx + rx * math.cos(a1), cy_center + ry * math.sin(a1)
                xi0, yi0 = cx + (rx - thickness) * math.cos(a0), cy_center + (ry - thickness) * math.sin(a0)
                xi1, yi1 = cx + (rx - thickness) * math.cos(a1), cy_center + (ry - thickness) * math.sin(a1)
                if floor_clip is not None:
                    # Anchor lower edge cleanly into the ground (vertical grounded skirt, zero gap under fuselage!)
                    yo0 = max(floor_clip, yo0)
                    yo1 = max(floor_clip, yo1)
                    yi0 = max(floor_clip, yi0)
                    yi1 = max(floor_clip, yi1)
                vs = [
                    bm.verts.new(to_world(xo0, yo0, za)),
                    bm.verts.new(to_world(xo1, yo1, za)),
                    bm.verts.new(to_world(xo1, yo1, zb)),
                    bm.verts.new(to_world(xo0, yo0, zb)),
                    bm.verts.new(to_world(xi0, yi0, za)),
                    bm.verts.new(to_world(xi1, yi1, za)),
                    bm.verts.new(to_world(xi1, yi1, zb)),
                    bm.verts.new(to_world(xi0, yi0, zb)),
                ]
                bm.faces.new((vs[0], vs[1], vs[2], vs[3]))
                bm.faces.new((vs[7], vs[6], vs[5], vs[4]))
                bm.faces.new((vs[0], vs[4], vs[5], vs[1]))
                bm.faces.new((vs[2], vs[6], vs[7], vs[3]))
                bm.faces.new((vs[0], vs[3], vs[7], vs[4]))
                bm.faces.new((vs[1], vs[5], vs[6], vs[2]))
                bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
                self.b._finalize_bm(bm, color, mat_id, smooth_deg=42.0)

        # Riveted steel window frames + vertical mullions on REAL OPEN cabin viewports!
        frame_c = (0.20, 0.22, 0.25)
        for (side, wza, wzb, wy0, wy1) in open_windows:
            sgn = -1.0 if side in ('W', 'N') else 1.0
            ym = 0.5 * (wy0 + wy1)
            sa_m = max(-0.85, min(0.85, (ym - cy_center) / ry))
            ca_m = math.sqrt(max(0.05, 1.0 - sa_m * sa_m))
            t_mid = cx + sgn * (rx - 0.5 * thickness) * ca_m
            # Sill & header aluminum frame rails
            for wy_f in (wy0, wy1):
                sa_f = max(-0.85, min(0.85, (wy_f - cy_center) / ry))
                ca_f = math.sqrt(max(0.05, 1.0 - sa_f * sa_f))
                tf = cx + sgn * (rx - 0.5 * thickness) * ca_f
                if axis == 'Z':
                    self.b.add_box(W(tf, wy_f, 0.5 * (wza + wzb)), (0.12, 0.045, 0.5 * (wzb - wza)), frame_c, MAT_STEEL, bevel=0.008)
                else:
                    self.b.add_box(W(0.5 * (wza + wzb), wy_f, tf), (0.5 * (wzb - wza), 0.045, 0.12), frame_c, MAT_STEEL, bevel=0.008)
            # Vertical window jamb posts & spaced aircraft mullions (leave wide clear sightlines!)
            n_mull = max(2, int(round((wzb - wza) / 1.35)) + 1)
            for mi in range(n_mull):
                mz = wza + mi * ((wzb - wza) / max(1, n_mull - 1))
                if axis == 'Z':
                    self.b.add_box(W(t_mid, ym, mz), (0.11, 0.5 * (wy1 - wy0), 0.055), frame_c, MAT_STEEL, bevel=0.006)
                else:
                    self.b.add_box(W(mz, ym, t_mid), (0.055, 0.5 * (wy1 - wy0), 0.11), frame_c, MAT_STEEL, bevel=0.006)

        # Interior curved structural aluminum C-channel ring ribs & overhead conduit (eliminates smooth plastic interior!)
        if interior_ribs:
            rib_c = (0.36, 0.39, 0.42)
            n_ribs = max(2, int((z1 - z0) / 2.4))
            for ri in range(1, n_ribs):
                rz = z0 + ri * ((z1 - z0) / n_ribs)
                # Overhead crown rib arch (above doorway height so zero interference!)
                for ai in range(7):
                    a0 = 0.22 * math.pi + (ai / 7.0) * (0.56 * math.pi)
                    a1 = 0.22 * math.pi + ((ai + 1) / 7.0) * (0.56 * math.pi)
                    p0 = to_world(cx + (rx - thickness - 0.03) * math.cos(a0), cy_center + (ry - thickness - 0.03) * math.sin(a0), rz)
                    p1 = to_world(cx + (rx - thickness - 0.03) * math.cos(a1), cy_center + (ry - thickness - 0.03) * math.sin(a1), rz)
                    self.b.add_cyl(p0, p1, 0.045, 0.045, segs=6, color=rib_c, mat_id=MAT_STEEL)

        # Optional decorative flush dark panes for non-open window slots
        if window_zs:
            win_sin = 0.24
            win_cos = math.sqrt(max(0.0, 1.0 - win_sin * win_sin))
            for wz in window_zs:
                for side_s in (-1.0, 1.0):
                    side_tag = ('W' if side_s < 0 else 'E') if axis == 'Z' else ('N' if side_s < 0 else 'S')
                    in_gap = any((s_d == side_tag and dza <= wz <= dzb) for (s_d, dza, dzb) in door_gaps)
                    in_open = any((s_w == side_tag and wza <= wz <= wzb) for (s_w, wza, wzb, _, _) in open_windows)
                    if in_gap or in_open:
                        continue
                    wt = cx + side_s * (rx * win_cos - 0.008)
                    wy = cy_center + win_sin * ry
                    if axis == 'Z':
                        self.b.add_box(W(wt, wy, wz), (0.032, 0.21, 0.16), (0.10, 0.16, 0.22), MAT_GLASS, bevel=0.012)
                    else:
                        self.b.add_box(W(wz, wy, wt), (0.16, 0.21, 0.032), (0.10, 0.16, 0.22), MAT_GLASS, bevel=0.012)

    def add_distant_plane(self, cx, cz, base_y=0.0, yaw=0.0, scale=1.0,
                          body_col=(0.82, 0.84, 0.86), tail_col=(0.20, 0.34, 0.56), target_ext=True):
        """Detailed exterior widebody aircraft for airport apron, runway & desert boneyard vistas."""
        if self.spec_only:
            return
        tb = self.ext if target_ext else self.b
        cy_f = base_y + 2.05 * scale
        ca, sa = math.cos(yaw), math.sin(yaw)
        def pt(lx, ly, lz):
            return W(cx + lx * ca - lz * sa, cy_f + ly, cz + lx * sa + lz * ca)
        # Main fuselage, nose cone, tail cone
        tb.add_cyl(pt(0, 0, -11.5 * scale), pt(0, 0, 11.2 * scale), 1.72 * scale, 1.54 * scale, segs=12, color=body_col, mat_id=MAT_STRUCT)
        tb.add_cyl(pt(0, 0, -11.5 * scale), pt(0, -0.32 * scale, -15.4 * scale), 1.72 * scale, 0.34 * scale, segs=10, color=body_col, mat_id=MAT_STRUCT)
        tb.add_cyl(pt(0, 0, 11.2 * scale), pt(0, 0.65 * scale, 15.8 * scale), 1.54 * scale, 0.28 * scale, segs=8, color=body_col, mat_id=MAT_STRUCT)
        # Dark cabin window cheatline & airline livery stripe along both fuselage flanks
        for sgn_x in (-1.62, 1.62):
            tb.add_cyl(pt(sgn_x * scale, 0.36 * scale, -10.4 * scale), pt(sgn_x * scale, 0.36 * scale, 9.8 * scale), 0.14 * scale, 0.14 * scale, segs=6, color=(0.08, 0.12, 0.17), mat_id=MAT_GLASS)
            tb.add_cyl(pt(sgn_x * scale, 0.08 * scale, -10.8 * scale), pt(sgn_x * scale, 0.08 * scale, 10.6 * scale), 0.13 * scale, 0.12 * scale, segs=6, color=tail_col, mat_id=MAT_ARCH)
        # Swept tapered port & starboard wings + vertical winglets
        for sgn_x in (-1.0, 1.0):
            tb.add_cyl(pt(sgn_x * 1.4 * scale, -0.35 * scale, -0.6 * scale), pt(sgn_x * 14.8 * scale, 0.35 * scale, 5.4 * scale), 0.72 * scale, 0.24 * scale, segs=6, color=body_col, mat_id=MAT_STRUCT)
            tb.add_cyl(pt(sgn_x * 14.8 * scale, 0.35 * scale, 5.4 * scale), pt(sgn_x * 15.2 * scale, 2.05 * scale, 6.2 * scale), 0.22 * scale, 0.10 * scale, segs=6, color=tail_col, mat_id=MAT_ARCH)
        # Twin underwing turbofan engine pods with dark fan intakes
        for sx in (-5.2 * scale, 5.2 * scale):
            tb.add_cyl(pt(sx, -1.02 * scale, -1.6 * scale), pt(sx, -1.02 * scale, 2.2 * scale), 0.80 * scale, 0.68 * scale, segs=10, color=body_col, mat_id=MAT_STRUCT)
            tb.add_cyl(pt(sx, -1.02 * scale, -1.68 * scale), pt(sx, -1.02 * scale, -1.25 * scale), 0.74 * scale, 0.74 * scale, segs=10, color=(0.14, 0.16, 0.20), mat_id=MAT_STEEL)
        # Grounded heavy nose + main landing gear struts, wide bogie wheels & salvage chock plinths
        gear_c = (0.14, 0.15, 0.17)
        chock_c = (0.38, 0.36, 0.32)
        tb.add_cyl(pt(0, -1.1 * scale, -10.2 * scale), pt(0, -2.35 * scale, -10.2 * scale), 0.22 * scale, 0.26 * scale, segs=6, color=gear_c, mat_id=MAT_STEEL)
        tb.add_cyl(pt(-0.48 * scale, -1.78 * scale, -10.2 * scale), pt(0.48 * scale, -1.78 * scale, -10.2 * scale), 0.40 * scale, 0.40 * scale, segs=8, color=(0.10, 0.10, 0.11), mat_id=MAT_STEEL)
        for sx in (-2.8 * scale, 2.8 * scale):
            tb.add_cyl(pt(sx, -0.8 * scale, 2.0 * scale), pt(sx, -2.35 * scale, 2.0 * scale), 0.28 * scale, 0.34 * scale, segs=6, color=gear_c, mat_id=MAT_STEEL)
            tb.add_cyl(pt(sx - 0.68 * scale, -1.72 * scale, 2.0 * scale), pt(sx + 0.68 * scale, -1.72 * scale, 2.0 * scale), 0.50 * scale, 0.50 * scale, segs=8, color=(0.10, 0.10, 0.11), mat_id=MAT_STEEL)
        tb.add_cyl(pt(0, -1.2 * scale, -2.2 * scale), pt(0, -2.35 * scale, -2.2 * scale), 1.05 * scale, 1.35 * scale, segs=8, color=chock_c, mat_id=MAT_CONC)
        # Cockpit windshield band
        tb.add_cyl(pt(0, 0.58 * scale, -11.8 * scale), pt(0, 0.36 * scale, -13.1 * scale), 1.32 * scale, 0.96 * scale, segs=10, color=(0.07, 0.11, 0.17), mat_id=MAT_GLASS)
        # Solid swept airfoil vertical tail fin (zero twin-cylinder gap!)
        if IN_BLENDER:
            bm_f = bmesh.new()
            def fin_ring(t):
                ly = (1.1 + 6.7 * t) * scale
                ch = (4.8 - 2.9 * t) * scale
                th = (0.34 - 0.21 * t) * scale
                sw = (11.6 + 4.0 * t) * scale
                pts2 = [
                    (0.0,        sw - 0.50 * ch),
                    (th,         sw - 0.20 * ch),
                    (th * 0.72,  sw + 0.24 * ch),
                    (0.0,        sw + 0.50 * ch),
                    (-th * 0.72, sw + 0.24 * ch),
                    (-th,        sw - 0.20 * ch),
                ]
                return [bm_f.verts.new(pt(u, ly, v)) for (u, v) in pts2]
            r0, r1 = fin_ring(0.0), fin_ring(1.0)
            for i in range(6):
                j = (i + 1) % 6
                bm_f.faces.new((r0[i], r0[j], r1[j], r1[i]))
            bm_f.faces.new(list(reversed(r0)))
            bm_f.faces.new(r1)
            bmesh.ops.recalc_face_normals(bm_f, faces=bm_f.faces)
            tb._finalize_bm(bm_f, tail_col, MAT_ARCH, smooth_deg=35.0)
        # Swept horizontal stabilizers
        for sgn_x in (-1.0, 1.0):
            tb.add_cyl(pt(sgn_x * 0.6 * scale, 0.55 * scale, 13.0 * scale), pt(sgn_x * 5.8 * scale, 0.72 * scale, 15.2 * scale), 0.42 * scale, 0.18 * scale, segs=6, color=body_col, mat_id=MAT_STRUCT)


    def add_pumpjack(self, cx, cz, base_y=0.0, yaw=0.0, scale=1.0, target_ext=True):
        """Nodding desert oil pumpjack for Oil Yard exterior vista."""
        if self.spec_only:
            return
        tb = self.ext if target_ext else self.b
        ca, sa = math.cos(yaw), math.sin(yaw)
        def pt(lx, ly, lz):
            return W(cx + lx * ca - lz * sa, base_y + ly * scale, cz + lx * sa + lz * ca)
        c_iron = (0.34, 0.28, 0.23)
        c_head = (0.56, 0.28, 0.14)
        # Concrete wellhead pad sunk into desert sand
        tb.add_cyl(pt(0.0, -1.2, 0.8), pt(0.0, 0.25, 0.8), 2.4 * scale, 2.2 * scale, segs=8, color=(0.46, 0.44, 0.40), mat_id=MAT_CONC)
        # A-frame samson post
        tb.add_cyl(pt(-1.0, -0.4, -0.6), pt(0.0, 5.2, 0.0), 0.16 * scale, 0.12 * scale, segs=6, color=c_iron, mat_id=MAT_STEEL)
        tb.add_cyl(pt(1.0, -0.4, -0.6), pt(0.0, 5.2, 0.0), 0.16 * scale, 0.12 * scale, segs=6, color=c_iron, mat_id=MAT_STEEL)
        tb.add_cyl(pt(0.0, -0.4, 1.4), pt(0.0, 5.2, 0.0), 0.18 * scale, 0.12 * scale, segs=6, color=c_iron, mat_id=MAT_STEEL)
        # Walking beam
        tb.add_cyl(pt(0.0, 4.4, -3.8), pt(0.0, 6.2, 3.6), 0.24 * scale, 0.24 * scale, segs=6, color=c_head, mat_id=MAT_RUST)
        # Horsehead & rod
        tb.add_cyl(pt(0.0, 5.0, 3.6), pt(0.0, 7.2, 3.8), 0.45 * scale, 0.35 * scale, segs=6, color=c_head, mat_id=MAT_HAZARD)
        tb.add_cyl(pt(0.0, -0.4, 3.7), pt(0.0, 6.0, 3.7), 0.07 * scale, 0.07 * scale, segs=6, color=(0.22, 0.22, 0.24), mat_id=MAT_STEEL)

    def add_playable_floor_grid(self, hx, hz, color_fn, mat_fn, nx=32, nz=32):
        """Build clean upward-normal playable floor grid (guaranteed ny=1.0 everywhere inside arena)."""
        if self.spec_only or not IN_BLENDER:
            return
        bm = bmesh.new()
        dx = (2.0 * hx) / nx
        dz = (2.0 * hz) / nz
        # Group quads by material ID so floor can mix sand, asphalt, concrete, and terrazzo cleanly!
        by_mat = {}
        for ix in range(nx):
            x0 = -hx + ix * dx
            x1 = x0 + dx
            xm = 0.5 * (x0 + x1)
            for iz in range(nz):
                z0 = -hz + iz * dz
                z1 = z0 + dz
                zm = 0.5 * (z0 + z1)
                m = mat_fn(xm, zm)
                by_mat.setdefault(m, []).append((x0, x1, z0, z1))
        bm.free()
        for m_id, quads in by_mat.items():
            bm_m = bmesh.new()
            vmap = {}
            def get_v(x, z):
                k = (round(x, 3), round(z, 3))
                v = vmap.get(k)
                if v is None:
                    v = bm_m.verts.new(W(x, 0.0, z))
                    vmap[k] = v
                return v
            for (x0, x1, z0, z1) in quads:
                v0 = get_v(x0, z0)
                v1 = get_v(x1, z0)
                v2 = get_v(x1, z1)
                v3 = get_v(x0, z1)
                try:
                    bm_m.faces.new((v0, v1, v2, v3))
                except ValueError:
                    pass
            bmesh.ops.recalc_face_normals(bm_m, faces=bm_m.faces)
            self.b._finalize_bm(bm_m, color_fn, m_id, smooth_deg=85.0, is_terrain=True)

    def add_exterior_terrain_skirt(self, inner_hx, inner_hz, outer_r=220.0, ridge_amp=14.0,
                                   color_fn=None, mat_id=MAT_SAND, n_ring=56, n_rad=18):
        """Seamless undulating desert/airfield exterior terrain skirt outside the playable rectangle."""
        if self.spec_only or not IN_BLENDER:
            return
        bm = bmesh.new()
        rings = []
        for ir in range(n_rad + 1):
            t = ir / float(n_rad)
            # Smooth exponential expansion from arena edge to horizon
            t_exp = t ** 1.65
            rx = inner_hx + (outer_r - inner_hx) * t_exp
            rz = inner_hz + (outer_r - inner_hz) * t_exp
            ring = []
            for ia in range(n_ring):
                ang = (ia / float(n_ring)) * 2.0 * math.pi
                ca, sa = math.cos(ang), math.sin(ang)
                # Superellipse blend: tight rectangle at ir=0, smooth circle at horizon
                p = 8.0 * (1.0 - t) + 2.0 * t
                denom = (abs(ca) ** p + abs(sa) ** p) ** (1.0 / p)
                x = (ca / denom) * rx
                z = (sa / denom) * rz
                if ir == 0:
                    y = -0.04
                else:
                    n_h = noise.noise(Vector((x * 0.015, 0.0, z * 0.015)))
                    n_d = noise.noise(Vector((x * 0.045 + 3.1, 0.0, z * 0.045 - 2.4)))
                    # Keep outer apron flat out to ~65m so exterior props/planes sit solidly on level sand before mesas rise
                    rise = smoothstep(0.36, 0.88, t) * ridge_amp * (0.45 + 0.55 * max(0.0, n_h + 0.35))
                    y = -0.04 + rise + smoothstep(0.30, 0.62, t) * n_d * 1.3
                ring.append(bm.verts.new(W(x, y, z)))
            rings.append(ring)
        for ir in range(n_rad):
            for ia in range(n_ring):
                ib = (ia + 1) % n_ring
                bm.faces.new((rings[ir][ia], rings[ir][ib], rings[ir + 1][ib], rings[ir + 1][ia]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            if f.normal.y < 0.0:
                f.normal_flip()
        col = color_fn if color_fn is not None else (0.68, 0.55, 0.39)
        self.ext._finalize_bm(bm, col, mat_id, smooth_deg=80.0, is_terrain=True)

    def add_swept_fin(self, cx, cz, y0, y1, chord0, chord1, sweep, thick0=0.44, thick1=0.18,
                      axis='Z', color_base=(0.14, 0.22, 0.36), color_stripe=(0.68, 0.16, 0.14), mat_id=MAT_ARCH):
        """Smooth tapered, swept-back aircraft vertical stabilizer airfoil with integrated mid-band livery stripe."""
        if self.spec_only or not IN_BLENDER:
            return
        bands = [
            (0.00, 0.42, color_base),
            (0.42, 0.66, color_stripe),
            (0.66, 1.00, color_base),
        ]
        for (ta, tb, col) in bands:
            bm = bmesh.new()
            def section_ring(t):
                yy = y0 + (y1 - y0) * t
                ch = chord0 + (chord1 - chord0) * t
                th = 0.5 * (thick0 + (thick1 - thick0) * t)
                sw = sweep * t
                # 6-point symmetric airfoil profile along chord (leading edge -> mid-front -> mid-back -> trailing edge)
                pts_2d = [
                    (-0.50 * ch + sw,  0.0),
                    (-0.22 * ch + sw,  th),
                    ( 0.22 * ch + sw,  th * 0.78),
                    ( 0.50 * ch + sw,  0.0),
                    ( 0.22 * ch + sw, -th * 0.78),
                    (-0.22 * ch + sw, -th),
                ]
                ring = []
                for (u, v) in pts_2d:
                    if axis == 'Z':
                        ring.append(bm.verts.new(W(cx + v, yy, cz + u)))
                    else:
                        ring.append(bm.verts.new(W(cx + u, yy, cz + v)))
                return ring
            r0 = section_ring(ta)
            r1 = section_ring(tb)
            n = len(r0)
            for i in range(n):
                j = (i + 1) % n
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            if ta <= 0.001:
                bm.faces.new(list(reversed(r0)))
            if tb >= 0.999:
                bm.faces.new(r1)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            self.b._finalize_bm(bm, col, mat_id, smooth_deg=35.0)

    def add_swept_wing(self, root_x, root_z, tip_x, tip_z, y_root, y_tip,
                       chord_root, chord_tip, thick_root=0.30, thick_tip=0.14,
                       chord_axis='Z', color=(0.74, 0.76, 0.79), mat_id=MAT_STRUCT, winglet_h=0.0):
        """Smooth swept tapered horizontal aircraft wing or elevator stabilizer with optional blended winglet."""
        if self.spec_only or not IN_BLENDER:
            return
        bm = bmesh.new()
        def section(t):
            xx = root_x + (tip_x - root_x) * t
            zz = root_z + (tip_z - root_z) * t
            yy = y_root + (y_tip - y_root) * t
            ch = chord_root + (chord_tip - chord_root) * t
            th = 0.5 * (thick_root + (thick_tip - thick_root) * t)
            # 6-point flat-top / cambered airfoil cross-section (walkable flat top for playable wings!)
            pts = [
                (-0.50 * ch, -0.15 * th),
                (-0.22 * ch,  th),
                ( 0.28 * ch,  th * 0.92),
                ( 0.50 * ch,  0.05 * th),
                ( 0.24 * ch, -th * 0.72),
                (-0.24 * ch, -th * 0.95),
            ]
            ring = []
            for (u, dy) in pts:
                if chord_axis == 'Z':
                    ring.append(bm.verts.new(W(xx, yy + dy, zz + u)))
                else:
                    ring.append(bm.verts.new(W(xx + u, yy + dy, zz)))
            return ring
        r0 = section(0.0)
        r1 = section(1.0)
        n = len(r0)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
        bm.faces.new(list(reversed(r0)))
        bm.faces.new(r1)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.b._finalize_bm(bm, color, mat_id, smooth_deg=35.0)
        if winglet_h > 0.1:
            sx = 1.0 if tip_x >= root_x else -1.0
            self.add_swept_fin(tip_x + sx * 0.05, tip_z + 0.15 * chord_tip, y_tip, y_tip + winglet_h,
                               chord0=chord_tip * 0.88, chord1=chord_tip * 0.36, sweep=0.35 * chord_tip,
                               thick0=thick_tip * 0.9, thick1=thick_tip * 0.45,
                               axis=chord_axis, color_base=(0.14, 0.22, 0.36), color_stripe=(0.68, 0.16, 0.14), mat_id=MAT_ARCH)

    # ==================================================================
    # WAVE 11 REUSABLE OUTER-WORLD & ARCHITECTURAL STORYTELLING HELPERS
    # (100% visual-only: zero colliders -> preserves 45/45 gameplay gates!)
    # ==================================================================

    def add_ext_runway(self, cx, cz, length=240.0, width=26.0, axis='Z', markings=True):
        """Dark weathered asphalt airport runway with white piano-key thresholds, center dashes & edge lines."""
        if self.spec_only:
            return
        hl = 0.5 * length
        hw = 0.5 * width
        c_asph = (0.17, 0.18, 0.20)
        c_shld = (0.28, 0.29, 0.31)
        c_mark = (0.86, 0.87, 0.88)
        c_yel  = (0.84, 0.65, 0.15)
        if axis == 'Z':
            self.ext.add_box(W(cx, 0.03, cz), (hw + 2.8, 0.04, hl), c_shld, MAT_CONC)
            self.ext.add_box(W(cx, 0.07, cz), (hw, 0.04, hl), c_asph, MAT_CONC)
            if markings:
                for sx in (-hw + 0.7, hw - 0.7):
                    self.ext.add_box(W(cx + sx, 0.11, cz), (0.28, 0.02, hl - 2.0), c_mark, MAT_ARCH)
                n_dash = max(4, int(length / 22.0))
                for i in range(n_dash):
                    dz = -hl + 18.0 + i * ((length - 36.0) / max(1, n_dash - 1))
                    self.ext.add_box(W(cx, 0.11, cz + dz), (0.38, 0.02, 5.2), c_mark, MAT_ARCH)
                for end_z in (cz - hl + 9.0, cz + hl - 9.0):
                    for pk in (-8.5, -5.5, -2.5, 2.5, 5.5, 8.5):
                        if abs(pk) < hw - 1.5:
                            self.ext.add_box(W(cx + pk, 0.11, end_z), (0.65, 0.02, 4.8), c_mark, MAT_ARCH)
        else:
            self.ext.add_box(W(cx, 0.03, cz), (hl, 0.04, hw + 2.8), c_shld, MAT_CONC)
            self.ext.add_box(W(cx, 0.07, cz), (hl, 0.04, hw), c_asph, MAT_CONC)
            if markings:
                for sz in (-hw + 0.7, hw - 0.7):
                    self.ext.add_box(W(cx, 0.11, cz + sz), (hl - 2.0, 0.02, 0.28), c_mark, MAT_ARCH)
                n_dash = max(4, int(length / 22.0))
                for i in range(n_dash):
                    dx = -hl + 18.0 + i * ((length - 36.0) / max(1, n_dash - 1))
                    self.ext.add_box(W(cx + dx, 0.11, cz), (5.2, 0.02, 0.38), c_mark, MAT_ARCH)
                for end_x in (cx - hl + 9.0, cx + hl - 9.0):
                    for pk in (-8.5, -5.5, -2.5, 2.5, 5.5, 8.5):
                        if abs(pk) < hw - 1.5:
                            self.ext.add_box(W(end_x, 0.11, cz + pk), (4.8, 0.02, 0.65), c_mark, MAT_ARCH)

    def add_ext_taxiway(self, x0, z0, x1, z1, width=10.5):
        """Airport taxiway concrete/asphalt connector strip with painted yellow centerline."""
        if self.spec_only:
            return
        cx, cz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
        dx, dz = abs(x1 - x0), abs(z1 - z0)
        if dx >= dz:
            self.ext.add_box(W(cx, 0.06, cz), (0.5 * dx, 0.04, 0.5 * width), (0.24, 0.25, 0.27), MAT_CONC)
            self.ext.add_box(W(cx, 0.10, cz), (0.5 * dx, 0.02, 0.22), (0.85, 0.66, 0.14), MAT_ARCH)
        else:
            self.ext.add_box(W(cx, 0.06, cz), (0.5 * width, 0.04, 0.5 * dz), (0.24, 0.25, 0.27), MAT_CONC)
            self.ext.add_box(W(cx, 0.10, cz), (0.22, 0.02, 0.5 * dz), (0.85, 0.66, 0.14), MAT_ARCH)

    def add_ext_terminal_wing(self, cx, cz, length=62.0, depth=22.0, height=11.0, axis='Z',
                              glass_dir=1.0, jetbridges=3, accent_col=(0.16, 0.28, 0.48)):
        """Adjacent international airport concourse wing with glass curtain wall, roof HVAC & docked jetbridges."""
        if self.spec_only:
            return
        hl, hd, hh = 0.5 * length, 0.5 * depth, 0.5 * height
        c_wall = (0.82, 0.84, 0.87)
        c_fasc = (0.22, 0.27, 0.34)
        c_gl   = (0.14, 0.22, 0.32)
        c_roof = (0.52, 0.54, 0.57)
        if axis == 'Z':
            self.ext.add_box(W(cx, hh, cz), (hd, hh, hl), c_wall, MAT_ARCH)
            self.ext.add_box(W(cx, height + 0.55, cz), (hd + 0.6, 0.55, hl + 0.6), c_fasc, MAT_STRUCT)
            # Full-length mullioned glass curtain wall on apron side
            gx = cx + glass_dir * (hd + 0.06)
            self.ext.add_box(W(gx, 0.58 * height, cz), (0.08, 0.32 * height, hl - 1.5), c_gl, MAT_GLASS)
            self.ext.add_box(W(gx + glass_dir * 0.08, 0.22 * height, cz), (0.08, 0.22 * height, hl), c_fasc, MAT_STRUCT)
            self.ext.add_box(W(gx + glass_dir * 0.10, height - 0.45, cz), (0.12, 0.32, hl - 1.0), accent_col, MAT_ARCH)
            # Roof HVAC units
            for kz in range(3):
                rz = cz - hl * 0.58 + kz * (length * 0.29)
                self.ext.add_box(W(cx, height + 1.65, rz), (3.4, 0.95, 4.2), c_roof, MAT_STRUCT)
            # Exterior jetbridges extending onto apron
            for j in range(jetbridges):
                jz = cz - hl * 0.62 + j * (length * 0.62 / max(1, jetbridges - 1)) if jetbridges > 1 else cz
                self.ext.add_box(W(cx + glass_dir * (hd + 6.5), 4.2, jz), (6.8, 1.35, 1.65), c_wall, MAT_ARCH)
                self.ext.add_box(W(cx + glass_dir * (hd + 6.5), 4.4, jz + 1.68), (6.0, 0.55, 0.05), c_gl, MAT_GLASS)
                self.ext.add_box(W(cx + glass_dir * (hd + 6.5), 4.4, jz - 1.68), (6.0, 0.55, 0.05), c_gl, MAT_GLASS)
                self.ext.add_cyl(W(cx + glass_dir * (hd + 10.5), 0.0, jz), W(cx + glass_dir * (hd + 10.5), 3.0, jz), 0.55, 0.55, segs=6, color=c_fasc, mat_id=MAT_STEEL)
        else:
            self.ext.add_box(W(cx, hh, cz), (hl, hh, hd), c_wall, MAT_ARCH)
            self.ext.add_box(W(cx, height + 0.55, cz), (hl + 0.6, 0.55, hd + 0.6), c_fasc, MAT_STRUCT)
            gz = cz + glass_dir * (hd + 0.06)
            self.ext.add_box(W(cx, 0.58 * height, gz), (hl - 1.5, 0.32 * height, 0.08), c_gl, MAT_GLASS)
            self.ext.add_box(W(cx, 0.22 * height, gz + glass_dir * 0.08), (hl, 0.22 * height, 0.08), c_fasc, MAT_STRUCT)
            self.ext.add_box(W(cx, height - 0.45, gz + glass_dir * 0.10), (hl - 1.0, 0.32, 0.12), accent_col, MAT_ARCH)
            for kx in range(3):
                rx = cx - hl * 0.58 + kx * (length * 0.29)
                self.ext.add_box(W(rx, height + 1.65, cz), (4.2, 0.95, 3.4), c_roof, MAT_STRUCT)
            for j in range(jetbridges):
                jx = cx - hl * 0.62 + j * (length * 0.62 / max(1, jetbridges - 1)) if jetbridges > 1 else cx
                self.ext.add_box(W(jx, 4.2, cz + glass_dir * (hd + 6.5)), (1.65, 1.35, 6.8), c_wall, MAT_ARCH)
                self.ext.add_cyl(W(jx, 0.0, cz + glass_dir * (hd + 10.5)), W(jx, 3.0, cz + glass_dir * (hd + 10.5)), 0.55, 0.55, segs=6, color=c_fasc, mat_id=MAT_STEEL)

    def add_ext_hangar(self, cx, cz, length=38.0, width=26.0, height=12.0, axis='Z',
                       body_col=(0.56, 0.58, 0.60), accent_col=(0.24, 0.34, 0.46), arched=True):
        """Exterior aviation maintenance / cargo hangar with arched roof & open sliding bay doors."""
        if self.spec_only:
            return
        hl, hw, hh = 0.5 * length, 0.5 * width, 0.5 * height
        c_door = (0.20, 0.23, 0.27)
        if axis == 'Z':
            self.ext.add_box(W(cx, hh, cz), (hw, hh, hl), body_col, MAT_STRUCT)
            if arched:
                self.ext.add_cyl(W(cx, height - 0.5, cz - hl), W(cx, height - 0.5, cz + hl), hw * 0.94, hw * 0.94, segs=14, color=body_col, mat_id=MAT_ARCH)
            self.ext.add_box(W(cx, height * 0.42, cz - hl - 0.08), (hw * 0.72, height * 0.42, 0.12), c_door, MAT_STEEL)
            self.ext.add_box(W(cx, height * 0.88, cz - hl - 0.12), (hw * 0.96, 0.45, 0.14), accent_col, MAT_ARCH)
            self.ext.add_box(W(cx, height * 0.88, cz + hl + 0.12), (hw * 0.96, 0.45, 0.14), accent_col, MAT_ARCH)
        else:
            self.ext.add_box(W(cx, hh, cz), (hl, hh, hw), body_col, MAT_STRUCT)
            if arched:
                self.ext.add_cyl(W(cx - hl, height - 0.5, cz), W(cx + hl, height - 0.5, cz), hw * 0.94, hw * 0.94, segs=14, color=body_col, mat_id=MAT_ARCH)
            self.ext.add_box(W(cx - hl - 0.08, height * 0.42, cz), (0.12, height * 0.42, hw * 0.72), c_door, MAT_STEEL)
            self.ext.add_box(W(cx - hl - 0.12, height * 0.88, cz), (0.14, 0.45, hw * 0.96), accent_col, MAT_ARCH)
            self.ext.add_box(W(cx + hl + 0.12, height * 0.88, cz), (0.14, 0.45, hw * 0.96), accent_col, MAT_ARCH)

    def add_ext_floodlight_tower(self, cx, cz, height=22.0, aim_x=0.0, aim_z=0.0):
        """Tall airport/refinery apron high-mast steel floodlight tower with glowing LED luminaire bar."""
        if self.spec_only:
            return
        self.ext.add_cyl(W(cx, -1.5, cz), W(cx, 0.85, cz), 0.75, 0.62, segs=8, color=(0.48, 0.48, 0.46), mat_id=MAT_CONC)
        self.ext.add_cyl(W(cx, 0.5, cz), W(cx, height, cz), 0.34, 0.14, segs=8, color=(0.36, 0.38, 0.42), mat_id=MAT_STEEL)
        self.ext.add_box(W(cx, height + 0.15, cz), (1.9, 0.35, 0.45), (0.24, 0.26, 0.29), MAT_STEEL)
        self.ext.add_box(W(cx, height + 0.15, cz), (1.6, 0.22, 0.52), (1.75, 1.85, 2.00), MAT_EMISS)

    def add_ext_radar_dome(self, cx, cz, height=16.0):
        """Airport primary surveillance radar tower with geodesic white radome & red warning light."""
        if self.spec_only:
            return
        self.ext.add_cyl(W(cx, -1.5, cz), W(cx, height, cz), 2.4, 1.8, segs=10, color=(0.76, 0.77, 0.79), mat_id=MAT_CONC)
        self.ext.add_cyl(W(cx, height, cz), W(cx, height + 1.2, cz), 3.1, 3.1, segs=12, color=(0.32, 0.35, 0.40), mat_id=MAT_STEEL)
        self.ext.add_sphere(W(cx, height + 4.0, cz), (3.2, 3.2, 3.2), (0.90, 0.91, 0.92), mat_id=MAT_ARCH, segs=12, rings=8)
        self.ext.add_box(W(cx, height + 7.4, cz), (0.26, 0.26, 0.26), (1.9, 0.22, 0.15), MAT_EMISS)

    def add_ext_refinery_tower(self, cx, cz, height=24.0, radius=2.4, body_col=(0.64, 0.62, 0.57)):
        """Multi-tier industrial distillation column with catwalk rings, riser pipes & aviation beacon."""
        if self.spec_only:
            return
        self.ext.add_cyl(W(cx, -2.0, cz), W(cx, 1.1, cz), radius + 0.8, radius + 0.6, segs=10, color=(0.44, 0.42, 0.38), mat_id=MAT_CONC)
        self.ext.add_cyl(W(cx, 0.5, cz), W(cx, height, cz), radius, radius * 0.88, segs=12, color=body_col, mat_id=MAT_STRUCT)
        self.ext.add_cyl(W(cx, height, cz), W(cx, height + 2.2, cz), radius * 0.88, radius * 0.28, segs=10, color=body_col, mat_id=MAT_STRUCT)
        # 3 steel catwalk platforms around tower
        for frac in (0.36, 0.64, 0.88):
            ry = height * frac
            self.ext.add_cyl(W(cx, ry - 0.16, cz), W(cx, ry + 0.16, cz), radius + 0.95, radius + 0.95, segs=12, color=(0.24, 0.25, 0.27), mat_id=MAT_STEEL)
        # External vapor riser pipe
        self.ext.add_cyl(W(cx + radius + 0.45, 0.5, cz), W(cx + radius + 0.45, height * 0.92, cz), 0.38, 0.38, segs=8, color=(0.52, 0.31, 0.20), mat_id=MAT_RUST)
        self.ext.add_box(W(cx, height + 2.5, cz), (0.32, 0.32, 0.32), (1.9, 0.22, 0.16), MAT_EMISS)

    def add_ext_lpg_sphere(self, cx, cz, radius=4.8, col=(0.82, 0.80, 0.75)):
        """Pressurized spherical refinery LPG Horton sphere on 6 braced steel legs."""
        if self.spec_only:
            return
        cy = radius + 2.4
        self.ext.add_cyl(W(cx, -1.8, cz), W(cx, 0.4, cz), radius + 1.2, radius + 1.0, segs=12, color=(0.46, 0.44, 0.40), mat_id=MAT_CONC)
        self.ext.add_sphere(W(cx, cy, cz), (radius, radius, radius), col, mat_id=MAT_STRUCT, segs=14, rings=10)
        for i in range(6):
            ang = (i / 6.0) * 2.0 * math.pi
            lx = cx + math.cos(ang) * (radius * 0.88)
            lz = cz + math.sin(ang) * (radius * 0.88)
            self.ext.add_cyl(W(lx, -0.5, lz), W(lx, cy + 0.3, lz), 0.32, 0.28, segs=6, color=(0.30, 0.31, 0.33), mat_id=MAT_STEEL)

    def add_ext_power_pylon(self, cx, cz, height=22.0, yaw=0.0):
        """High-voltage steel desert electrical transmission pylon."""
        if self.spec_only:
            return
        ca, sa = math.cos(yaw), math.sin(yaw)
        def pt(lx, ly, lz):
            return W(cx + lx * ca - lz * sa, ly, cz + lx * sa + lz * ca)
        c_p = (0.34, 0.35, 0.37)
        for sx in (-1.8, 1.8):
            for sz in (-1.8, 1.8):
                self.ext.add_cyl(pt(sx, -1.5, sz), pt(sx * 0.22, height, sz * 0.22), 0.22, 0.12, segs=5, color=c_p, mat_id=MAT_STEEL)
        for cy_arm, span in ((height * 0.68, 5.4), (height * 0.88, 4.2)):
            self.ext.add_cyl(pt(-span, cy_arm, 0.0), pt(span, cy_arm, 0.0), 0.18, 0.18, segs=5, color=c_p, mat_id=MAT_STEEL)

    def add_ext_rock_mesa(self, cx, cz, rx=28.0, rz=20.0, height=26.0, col_rock=(0.60, 0.41, 0.28)):
        """Organic sculpted Southwest craggy sandstone ridge & eroded rock massif (zero geometric cones!)."""
        if self.spec_only or not IN_BLENDER:
            return
        seed = (cx * 0.17 + cz * 0.23)
        c_hi = (col_rock[0] * 1.07, col_rock[1] * 1.06, col_rock[2] * 1.05)
        c_lo = (col_rock[0] * 0.90, col_rock[1] * 0.89, col_rock[2] * 0.88)
        # Main eroded sandstone ridge (wide low organic rock massif!)
        self.ext.add_sculpted_rock(
            W(cx, height * 0.24, cz),
            (rx * 0.95, height * 0.56, rz * 0.88),
            col_rock, mat_id=MAT_SAND, seed=seed, subdiv=3, crag=0.38, smooth_deg=62.0,
        )
        # Flanking craggy buttress outcrops breaking up the horizon silhouette naturally
        self.ext.add_sculpted_rock(
            W(cx + rx * 0.52, height * 0.16, cz - rz * 0.22),
            (rx * 0.62, height * 0.42, rz * 0.58),
            c_hi, mat_id=MAT_SAND, seed=seed + 3.7, subdiv=2, crag=0.42, smooth_deg=60.0,
        )
        self.ext.add_sculpted_rock(
            W(cx - rx * 0.48, height * 0.14, cz + rz * 0.26),
            (rx * 0.55, height * 0.36, rz * 0.52),
            c_lo, mat_id=MAT_SAND, seed=seed + 7.3, subdiv=2, crag=0.40, smooth_deg=60.0,
        )

    def add_ext_tail_graveyard(self, cx, cz, count=6, spacing=8.5, yaw=0.0):
        """Iconic desert aircraft boneyard row of upright severed solid-airfoil vertical stabilizer tail fins."""
        if self.spec_only or not IN_BLENDER:
            return
        ca, sa = math.cos(yaw), math.sin(yaw)
        cols = [(0.56, 0.20, 0.16), (0.18, 0.28, 0.44), (0.64, 0.46, 0.16), (0.30, 0.38, 0.30)]
        for i in range(count):
            off = (i - 0.5 * (count - 1)) * spacing
            tx = cx + off * ca
            tz = cz + off * sa
            c_fin = cols[i % len(cols)]
            self.ext.add_box(W(tx, 0.35, tz), (1.3, 0.55, 2.2), (0.44, 0.42, 0.38), MAT_CONC)
            bm_f = bmesh.new()
            def fin_ring(t):
                ly = 0.55 + 6.6 * t
                ch = 4.2 - 2.4 * t
                th = 0.30 - 0.18 * t
                sw = 2.6 * t
                pts2 = [
                    (0.0,        sw - 0.50 * ch),
                    (th,         sw - 0.20 * ch),
                    (th * 0.72,  sw + 0.24 * ch),
                    (0.0,        sw + 0.50 * ch),
                    (-th * 0.72, sw + 0.24 * ch),
                    (-th,        sw - 0.20 * ch),
                ]
                return [bm_f.verts.new(W(tx + u, ly, tz + v)) for (u, v) in pts2]
            r0, r1 = fin_ring(0.0), fin_ring(1.0)
            for k in range(6):
                j = (k + 1) % 6
                bm_f.faces.new((r0[k], r0[j], r1[j], r1[k]))
            bm_f.faces.new(list(reversed(r0)))
            bm_f.faces.new(r1)
            bmesh.ops.recalc_face_normals(bm_f, faces=bm_f.faces)
            self.ext._finalize_bm(bm_f, c_fin, MAT_ARCH, smooth_deg=35.0)

    def add_ext_ground_vehicle(self, cx, cz, yaw=0.0, kind='tanker', target_ext=True):
        """Detailed airport ground-support vehicle (fuel tanker, baggage tug, or air-stair truck)."""
        if self.spec_only:
            return
        tb = self.ext if target_ext else self.b
        ca, sa = math.cos(yaw), math.sin(yaw)
        def pt(lx, ly, lz):
            return W(cx + lx * ca - lz * sa, ly, cz + lx * sa + lz * ca)
        c_tire = (0.10, 0.10, 0.11)
        c_cab  = (0.84, 0.66, 0.15) if kind != 'tanker' else (0.76, 0.20, 0.16)
        if kind == 'tanker':
            tb.add_cyl(pt(0, 1.65, -3.2), pt(0, 1.65, 2.6), 1.05, 1.05, segs=12, color=(0.86, 0.87, 0.89), mat_id=MAT_STRUCT)
            tb.add_cyl(pt(0, 1.15, 2.8), pt(0, 1.15, 4.6), 0.95, 0.88, segs=8, color=c_cab, mat_id=MAT_ARCH)
            for wz in (-2.2, 0.8, 3.6):
                tb.add_cyl(pt(-1.15, 0.45, wz), pt(1.15, 0.45, wz), 0.45, 0.45, segs=8, color=c_tire, mat_id=MAT_CLOTH)
        else:
            tb.add_cyl(pt(0, 0.85, -1.6), pt(0, 0.85, 1.8), 0.92, 0.86, segs=8, color=c_cab, mat_id=MAT_HAZARD)
            for wz in (-1.0, 1.1):
                tb.add_cyl(pt(-0.95, 0.36, wz), pt(0.95, 0.36, wz), 0.36, 0.36, segs=8, color=c_tire, mat_id=MAT_CLOTH)

    def add_fids_board(self, cx, cy, cz, width=3.6, height=1.18, axis='X', double_sided=True, hang_top=8.05):
        """Multi-row backlit airport Flight Information Display board with realistic staggered data rows & ceiling rods."""
        if self.spec_only:
            return
        hw, hh = 0.5 * width, 0.5 * height
        c_frame = (0.14, 0.16, 0.20)
        c_steel = (0.46, 0.50, 0.55)
        c_hdr   = (0.28, 1.45, 1.95)
        c_amb   = (1.92, 1.26, 0.26)
        c_grn   = (0.30, 1.55, 0.55)
        c_wht   = (1.55, 1.68, 1.82)
        rows = [
            ( 0.36, 0.90, c_hdr),
            ( 0.14, 0.78, c_amb),
            (-0.04, 0.66, c_wht),
            (-0.22, 0.82, c_grn),
            (-0.40, 0.58, c_wht),
        ]
        if axis == 'X':
            if hang_top > cy + hh + 0.1:
                for ox in (-hw * 0.68, hw * 0.68):
                    self.b.add_cyl(W(cx + ox, cy + hh, cz), W(cx + ox, hang_top, cz), 0.036, 0.036, segs=6, color=c_steel, mat_id=MAT_STEEL)
            self.b.add_box(W(cx, cy, cz), (hw, hh, 0.11), c_frame, MAT_GUNMET, bevel=0.02)
            sides = (-0.12, 0.12) if double_sided else (0.12,)
            for sgn in sides:
                for (ry_f, rw_f, rcol) in rows:
                    r_hw = hw * 0.90 * rw_f
                    off_x = -(hw * 0.90 - r_hw) * 0.85
                    self.b.add_box(W(cx + off_x, cy + ry_f * height, cz + sgn), (r_hw, 0.055 if ry_f > 0.25 else 0.036, 0.018), rcol, MAT_EMISS)
                    if ry_f < 0.25:
                        # Right-side gate/status pill (ON TIME / BOARDING)
                        self.b.add_box(W(cx + hw * 0.72, cy + ry_f * height, cz + sgn), (hw * 0.14, 0.036, 0.018), c_grn if ry_f > -0.1 else c_amb, MAT_EMISS)
        else:
            if hang_top > cy + hh + 0.1:
                for oz in (-hw * 0.68, hw * 0.68):
                    self.b.add_cyl(W(cx, cy + hh, cz + oz), W(cx, hang_top, cz + oz), 0.036, 0.036, segs=6, color=c_steel, mat_id=MAT_STEEL)
            self.b.add_box(W(cx, cy, cz), (0.11, hh, hw), c_frame, MAT_GUNMET, bevel=0.02)
            sides = (-0.12, 0.12) if double_sided else (0.12,)
            for sgn in sides:
                for (ry_f, rw_f, rcol) in rows:
                    r_hw = hw * 0.90 * rw_f
                    off_z = -(hw * 0.90 - r_hw) * 0.85
                    self.b.add_box(W(cx + sgn, cy + ry_f * height, cz + off_z), (0.018, 0.055 if ry_f > 0.25 else 0.036, r_hw), rcol, MAT_EMISS)
                    if ry_f < 0.25:
                        self.b.add_box(W(cx + sgn, cy + ry_f * height, cz + hw * 0.72), (0.018, 0.036, hw * 0.14), c_grn if ry_f > -0.1 else c_amb, MAT_EMISS)




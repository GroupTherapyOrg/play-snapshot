"""
snapmesh_export.py - Shared headless Blender 5.3+ bmesh/modifier sculpting & binary .snapmesh v1 exporter.
Supports Catmull-Clark Subdivision Surfaces (SUBSURF), 3D fractal/cloth displacement, organic multi-ring
anatomical lofts, sculpted terrain/rocks, true BVHTree hemisphere ray-cast contact AO, and hard export-time
terrain normal/height assertions.
100% clean-room procedural asset pipeline for PLAY.SNAPSHOT (play.snapshot.show).

Binary format (.snapmesh v1):
  Header (16 bytes):
    4B magic   : b"SNPM"
    u32 version: 1
    u32 vcount : vertex count
    u32 icount : index count (triangles * 3)
  Vertices (vcount * 40 bytes, 10 x float32):
    pos[3]  : x (right), y (up), z (forward)
    norm[3] : smooth/beveled unit normal
    col[3]  : RGB albedo * baked BVH contact ambient occlusion & weathering
    matId   : material ID (1=sand, 2=concrete, 3=rust/red, 4=hazard, 5=steel, 6=olive, 8=blue,
                           10=gunmetal, 11=cloth/ripstop, 12=brass/chrome, 13=optic glass,
                           14=wood/timber, 15=painted drum/pipe steel, 16=matte tactical polymer,
                           20=emissive)
  Indices (icount * 4 bytes, uint32, welded indexed triangles)
"""

import math
import struct
import time
import bpy
import bmesh
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree


def _apply_blender_subsurf(bm, levels=2):
    """Run true Blender Catmull-Clark SUBSURF modifier via evaluated depsgraph."""
    if levels <= 0:
        return bm
    mesh = bpy.data.meshes.new("_snap_tmp_subsurf")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("_snap_tmp_obj", mesh)
    bpy.context.collection.objects.link(obj)
    mod = obj.modifiers.new(name="Subsurf", type='SUBSURF')
    mod.levels = levels
    mod.render_levels = levels
    mod.subdivision_type = 'CATMULL_CLARK'

    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    eval_mesh = eval_obj.to_mesh()

    bm_out = bmesh.new()
    bm_out.from_mesh(eval_mesh)
    eval_obj.to_mesh_clear()

    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh, do_unlink=True)
    return bm_out


def _make_hemisphere_dirs(n_rays):
    """Cosine-weighted Fibonacci hemisphere directions in tangent space (z along surface normal)."""
    dirs = []
    golden = math.pi * (3.0 - math.sqrt(5.0))
    for i in range(n_rays):
        # Keep elevation away from coplanar grazing angles (z >= 0.18)
        u = (i + 0.5) / float(n_rays)
        z = math.sqrt(0.035 + 0.965 * u)
        r = math.sqrt(max(0.0, 1.0 - z * z))
        theta = golden * i
        dirs.append((r * math.cos(theta), r * math.sin(theta), z))
    return dirs


class SnapMeshBuilder:
    def __init__(self, world_ao_mode=False):
        # list of (bm, color_or_fn, mat_id, smooth_angle_deg, is_terrain)
        self.parts = []
        self.world_ao_mode = world_ao_mode

    def copy_from(self, other):
        """Append deep-copied BMesh parts from another builder (for combined fallback export)."""
        for bm, col, mat_id, smooth_deg, is_terrain in other.parts:
            self.parts.append((bm.copy(), col, mat_id, smooth_deg, is_terrain))

    def _finalize_bm(self, bm, color, mat_id, smooth_deg=35.0, skip_recalc=False, is_terrain=False):
        if not skip_recalc:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        col = color if callable(color) else tuple(color)
        self.parts.append((bm, col, float(mat_id), float(smooth_deg), bool(is_terrain)))

    def add_uv_quad(self, p00, p10, p11, p01, uv_rect, mat_id=22, boost=0.85, double_sided=False):
        """Add a crisp UV-mapped quad sampling terminal_signage_atlas.png (u, v, boost encoded in vertex RGB).
        Pass p00=W(bl), p10=W(br), p11=W(tr), p01=W(tl) where (bl, br, tr, tl) is CCW when viewed from the front
        in WebGPU world space. Accounts for Z-mirroring in export_snapmesh so front normals point outward and text reads L->R."""
        u0, v0, u1, v1 = uv_rect
        b00, b10, b11, b01 = Vector(p00), Vector(p10), Vector(p11), Vector(p01)
        # Reversed winding in Blender space becomes CCW front-facing with outward +N_w after Z-mirror export
        sides = [([b00, b01, b11, b10], [(u0, v1), (u0, v0), (u1, v0), (u1, v1)])]
        if double_sided:
            # Back face faces -N_w with text also reading L->R when viewed from behind
            sides.append(([b10, b11, b01, b00], [(u0, v1), (u0, v0), (u1, v0), (u1, v1)]))
        for s_pts, s_uvs in sides:
            bm = bmesh.new()
            vs = [bm.verts.new(pt) for pt in s_pts]
            f = bm.faces.new(vs)
            # Match explicit winding normal (do not flip with recalc_face_normals)
            f.normal_update()
            bmesh.ops.triangulate(bm, faces=bm.faces)
            bm.normal_update()
            # Map each vertex co -> exact (u, v, boost)
            lut = [(pt.copy(), uv[0], uv[1]) for pt, uv in zip(s_pts, s_uvs)]
            def _uv_fn(co, n, _lut=lut, _b=boost):
                best = _lut[0]
                bd = (co - best[0]).length_squared
                for item in _lut[1:]:
                    d2 = (co - item[0]).length_squared
                    if d2 < bd:
                        bd = d2
                        best = item
                return (best[1], best[2], _b)
            self._finalize_bm(bm, _uv_fn, mat_id, smooth_deg=1.0, skip_recalc=True)

    def add_box(self, center, half_size, color, mat_id=10, bevel=0.0, segments=2, rot_xyz=(0.0, 0.0, 0.0), smooth_deg=35.0):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=2.0)
        sx, sy, sz = half_size
        bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
        if bevel > 0.0:
            max_b = min(sx, sy, sz) * 0.45
            bmesh.ops.bevel(
                bm,
                geom=list(bm.edges),
                offset=min(bevel, max_b),
                segments=segments,
                profile=0.5,
                affect='EDGES',
                clamp_overlap=True,
            )
        rx, ry, rz = rot_xyz
        if rx or ry or rz:
            mat = Matrix.Rotation(rz, 4, 'Z') @ Matrix.Rotation(ry, 4, 'Y') @ Matrix.Rotation(rx, 4, 'X')
            bmesh.ops.transform(bm, matrix=mat, verts=bm.verts)
        bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
        eff_smooth = max(smooth_deg, 52.0) if bevel > 0.0 else smooth_deg
        self._finalize_bm(bm, color, mat_id, eff_smooth)

    def add_subsurf_box(self, center, half_size, color, mat_id=11, levels=2, rot_xyz=(0.0, 0.0, 0.0),
                        crease_amp=0.0, crease_freq=10.0, smooth_deg=85.0):
        """True Catmull-Clark subdivided organic pillow/plate/sandbag with optional cloth/dent displacement."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=2.0)
        sx, sy, sz = half_size
        bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=1, use_grid_fill=True)
        bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
        bm = _apply_blender_subsurf(bm, levels=levels)
        bm.normal_update()
        if crease_amp > 0.0:
            for v in bm.verts:
                p = v.co * crease_freq
                n_val = noise.noise(p) + 0.45 * noise.noise(p * 2.3 + Vector((3.1, 1.7, 5.4)))
                v.co += v.normal * (n_val * crease_amp)
        rx, ry, rz = rot_xyz
        if rx or ry or rz:
            mat = Matrix.Rotation(rz, 4, 'Z') @ Matrix.Rotation(ry, 4, 'Y') @ Matrix.Rotation(rx, 4, 'X')
            bmesh.ops.transform(bm, matrix=mat, verts=bm.verts)
        bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
        self._finalize_bm(bm, color, mat_id, smooth_deg)

    def add_organic_loft(self, rings, segs=18, color=(0.5, 0.45, 0.36), mat_id=11,
                         cap_start=True, cap_end=True, subsurf_levels=1,
                         cloth_amp=0.0, cloth_freq=14.0, fold_axis=1, smooth_deg=88.0):
        """
        True organic sculpted anatomical/garment loft through 3D cross-section rings.
        Each ring: (center_xyz, rx, rz, rot_xyz[, profile_fn])
        """
        bm = bmesh.new()
        ring_verts = []
        for r_spec in rings:
            c = Vector(r_spec[0])
            rx = float(r_spec[1])
            rz = float(r_spec[2])
            rot = r_spec[3] if len(r_spec) > 3 and r_spec[3] is not None else (0.0, 0.0, 0.0)
            prof = r_spec[4] if len(r_spec) > 4 else None
            rmat = Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
            rv = []
            for i in range(segs):
                th = 2.0 * math.pi * i / segs
                sr = 1.0
                dx = 0.0
                dz = 0.0
                if prof is not None:
                    res = prof(th)
                    if isinstance(res, tuple):
                        sr, dx, dz = res
                    else:
                        sr = float(res)
                local = Vector((math.cos(th) * rx * sr + dx, 0.0, math.sin(th) * rz * sr + dz))
                world_p = c + (rmat @ local)
                rv.append(bm.verts.new(world_p))
            ring_verts.append(rv)

        for ri in range(len(ring_verts) - 1):
            r0 = ring_verts[ri]
            r1 = ring_verts[ri + 1]
            for i in range(segs):
                j = (i + 1) % segs
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

        if cap_start and len(ring_verts) >= 2:
            c0 = sum((v.co for v in ring_verts[0]), Vector((0, 0, 0))) / segs
            vc0 = bm.verts.new(c0)
            for i in range(segs):
                j = (i + 1) % segs
                bm.faces.new((ring_verts[0][j], ring_verts[0][i], vc0))
        if cap_end and len(ring_verts) >= 2:
            c1 = sum((v.co for v in ring_verts[-1]), Vector((0, 0, 0))) / segs
            vc1 = bm.verts.new(c1)
            for i in range(segs):
                j = (i + 1) % segs
                bm.faces.new((ring_verts[-1][i], ring_verts[-1][j], vc1))

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if subsurf_levels > 0:
            bm = _apply_blender_subsurf(bm, levels=subsurf_levels)
        bm.normal_update()

        if cloth_amp > 0.0:
            for v in bm.verts:
                p = v.co * cloth_freq
                p_fold = Vector((p.x * 0.55, p.y * 1.85, p.z * 0.55)) if fold_axis == 1 else p
                wrinkle = noise.noise(p_fold) * 0.72 + noise.noise(p * 1.9 + Vector((4.2, 2.1, 7.3))) * 0.28
                v.co += v.normal * (wrinkle * cloth_amp)
            bm.normal_update()

        self._finalize_bm(bm, color, mat_id, smooth_deg)

    def add_sculpted_rock(self, center, radii, color, mat_id=1, seed=0.0, subdiv=3, crag=0.32, smooth_deg=72.0):
        """Eroded desert sandstone boulder / outcrop via subdivided icosphere + multi-octave ridged fracture noise."""
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
        sx, sy, sz = radii
        off = Vector((seed * 13.7, seed * 7.3, seed * 19.1))
        for v in bm.verts:
            d = v.co.normalized()
            n1 = noise.noise(d * 1.65 + off)
            n2 = 1.0 - abs(noise.noise(d * 3.8 + off * 1.7))
            n3 = noise.noise(d * 7.5 - off)
            disp = 1.0 + crag * (0.55 * n1 + 0.35 * (n2 - 0.5) + 0.18 * n3)
            y_val = v.co.y * sy * disp
            if y_val < -sy * 0.35:
                y_val = -sy * 0.35 + (y_val + sy * 0.35) * 0.25
            v.co = Vector((v.co.x * sx * disp, y_val, v.co.z * sz * disp)) + Vector(center)
        self._finalize_bm(bm, color, mat_id, smooth_deg)

    def add_terrain_grid(self, nx, nz, x0, x1, z0, z1, height_fn, color_fn, mat_id=1, smooth_deg=85.0, skip_cell_fn=None):
        """
        Subdivided sculpted desert terrain / dunes / distant mesas with guaranteed upward +Y normals.
        NEVER calls recalc_face_normals (which flips open concave bowls upside-down!).
        """
        bm = bmesh.new()
        grid = []
        for iz in range(nz + 1):
            tz = iz / nz
            z = z0 + (z1 - z0) * tz
            row = []
            for ix in range(nx + 1):
                tx = ix / nx
                x = x0 + (x1 - x0) * tx
                y = float(height_fn(x, z))
                row.append(bm.verts.new((x, y, z)))
            grid.append(row)

        dx_cell = (x1 - x0) / nx
        dz_cell = (z1 - z0) / nz
        for iz in range(nz):
            cz = z0 + (iz + 0.5) * dz_cell
            for ix in range(nx):
                cx = x0 + (ix + 0.5) * dx_cell
                if skip_cell_fn is not None and skip_cell_fn(cx, cz):
                    continue
                v00 = grid[iz][ix]
                v10 = grid[iz][ix + 1]
                v11 = grid[iz + 1][ix + 1]
                v01 = grid[iz + 1][ix]
                bm.faces.new((v00, v01, v11, v10))

        # Remove unused vertices if skip_cell_fn cut an interior hole
        orphan_verts = [v for v in bm.verts if not v.link_faces]
        if orphan_verts:
            bmesh.ops.delete(bm, geom=orphan_verts, context='VERTS')

        # Explicitly enforce upward +Y normal on every single terrain face (NEVER run recalc_face_normals!)
        bm.normal_update()
        flipped = 0
        for f in bm.faces:
            if f.normal.y < 0.0:
                f.normal_flip()
                flipped += 1
        if flipped > 0:
            bm.normal_update()
        self._finalize_bm(bm, color_fn, mat_id, smooth_deg, skip_recalc=True, is_terrain=True)

    def add_cyl(self, p0, p1, r0, r1=None, segs=16, color=(0.15, 0.16, 0.18), mat_id=10, cap_ends=True, smooth_deg=65.0):
        if r1 is None:
            r1 = r0
        v0 = Vector(p0)
        v1 = Vector(p1)
        axis = v1 - v0
        length = axis.length
        if length < 1e-6:
            return
        bm = bmesh.new()
        bmesh.ops.create_cone(
            bm,
            cap_ends=cap_ends,
            cap_tris=False,
            segments=segs,
            radius1=r0,
            radius2=r1,
            depth=length,
        )
        z_dir = axis.normalized()
        rot_q = Vector((0.0, 0.0, 1.0)).rotation_difference(z_dir)
        mat = Matrix.Translation((v0 + v1) * 0.5) @ rot_q.to_matrix().to_4x4()
        bmesh.ops.transform(bm, matrix=mat, verts=bm.verts)
        self._finalize_bm(bm, color, mat_id, smooth_deg)

    def add_tube(self, p0, p1, r_outer, r_inner, segs=20, color=(0.14, 0.15, 0.17), mat_id=10, smooth_deg=65.0):
        """Hollow cylindrical ring/hood (e.g. scope bell, muzzle brake shroud, optic tube)."""
        v0 = Vector(p0)
        v1 = Vector(p1)
        axis = v1 - v0
        length = axis.length
        if length < 1e-6:
            return
        bm = bmesh.new()
        half = length * 0.5
        out_b, out_t, in_b, in_t = [], [], [], []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            ca, sa = math.cos(a), math.sin(a)
            out_b.append(bm.verts.new((r_outer * ca, r_outer * sa, -half)))
            out_t.append(bm.verts.new((r_outer * ca, r_outer * sa,  half)))
            in_b.append(bm.verts.new((r_inner * ca, r_inner * sa, -half)))
            in_t.append(bm.verts.new((r_inner * ca, r_inner * sa,  half)))
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((out_b[i], out_b[j], out_t[j], out_t[i]))
            bm.faces.new((in_b[j], in_b[i], in_t[i], in_t[j]))
            bm.faces.new((out_t[i], out_t[j], in_t[j], in_t[i]))
            bm.faces.new((in_b[i], in_b[j], out_b[j], out_b[i]))
        z_dir = axis.normalized()
        rot_q = Vector((0.0, 0.0, 1.0)).rotation_difference(z_dir)
        mat = Matrix.Translation((v0 + v1) * 0.5) @ rot_q.to_matrix().to_4x4()
        bmesh.ops.transform(bm, matrix=mat, verts=bm.verts)
        self._finalize_bm(bm, color, mat_id, smooth_deg)

    def add_sphere(self, center, radius_xyz, color, mat_id=11, segs=12, rings=8, smooth_deg=80.0):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
        if isinstance(radius_xyz, (int, float)):
            sx = sy = sz = float(radius_xyz)
        else:
            sx, sy, sz = radius_xyz
        bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
        bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
        self._finalize_bm(bm, color, mat_id, smooth_deg)

    def add_prism_strip(self, pts_yz, half_width_x, color, mat_id=10, bevel=0.0, smooth_deg=30.0):
        """Extrude a 2D polygon in the Y-Z plane symmetrically along X (-half_width_x .. +half_width_x)."""
        bm = bmesh.new()
        front = [bm.verts.new((half_width_x, y, z)) for (y, z) in pts_yz]
        back = [bm.verts.new((-half_width_x, y, z)) for (y, z) in pts_yz]
        bm.faces.new(front)
        bm.faces.new(list(reversed(back)))
        n = len(pts_yz)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((front[i], back[i], back[j], front[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0.0:
            bmesh.ops.bevel(
                bm,
                geom=list(bm.edges),
                offset=bevel,
                segments=2,
                profile=0.5,
                affect='EDGES',
                clamp_overlap=True,
            )
        self._finalize_bm(bm, color, mat_id, smooth_deg)

    def add_catenary(self, p0, p1, sag=0.45, radius=0.018, steps=12, segs=6, color=(0.12, 0.12, 0.13), mat_id=5):
        """Natural hanging industrial power / guy cable following a true parabolic catenary curve."""
        v0 = Vector(p0)
        v1 = Vector(p1)
        pts = []
        for i in range(steps + 1):
            t = i / steps
            p = v0.lerp(v1, t)
            p.y -= 4.0 * sag * t * (1.0 - t)
            pts.append(p)
        for i in range(steps):
            self.add_cyl(pts[i], pts[i + 1], radius, radius, segs=segs, color=color, mat_id=mat_id, cap_ends=False, smooth_deg=70.0)

    def export(
        self,
        out_path,
        bvh_ao=True,
        ao_rays=18,
        ao_max_dist=None,
        ao_strength=None,
        verify_inner_terrain=False,
        verify_exterior_terrain=False,
        inner_hx=19.6,
        inner_hz=19.6,
        inner_y_range=(-0.25, 0.45),
    ):
        t0 = time.perf_counter()
        if not self.parts:
            raise RuntimeError("Empty SnapMeshBuilder")

        # 1. Prepare all parts (split sharp edges, triangulate, enforce upward terrain normals)
        prepared = []
        bvh_verts = []
        bvh_polys = []
        min_y = 1e9
        max_y = -1e9

        for (bm, color_or_fn, mat_id, smooth_deg, is_terrain) in self.parts:
            rad = math.radians(smooth_deg)
            sharp_edges = [
                e for e in bm.edges
                if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > rad
            ]
            if sharp_edges:
                bmesh.ops.split_edges(bm, edges=sharp_edges)
            bmesh.ops.triangulate(bm, faces=bm.faces, quad_method='BEAUTY', ngon_method='BEAUTY')
            bm.verts.ensure_lookup_table()
            bm.faces.ensure_lookup_table()
            bm.normal_update()

            if is_terrain:
                flipped = 0
                for f in bm.faces:
                    if f.normal.y < 0.0:
                        f.normal_flip()
                        flipped += 1
                if flipped > 0:
                    bm.normal_update()

            for v in bm.verts:
                if v.co.y < min_y:
                    min_y = v.co.y
                if v.co.y > max_y:
                    max_y = v.co.y

            # Add non-emissive geometry into unified BVH for real ray-cast contact AO
            if bvh_ao and mat_id < 19.5:
                v_off = len(bvh_verts)
                for v in bm.verts:
                    bvh_verts.append(v.co.copy())
                for f in bm.faces:
                    if len(f.verts) == 3:
                        bvh_polys.append((v_off + f.verts[0].index, v_off + f.verts[1].index, v_off + f.verts[2].index))

            prepared.append((bm, color_or_fn, mat_id, is_terrain))

        span_y = max(max_y - min_y, 1e-4)

        # 2. Build unified BVHTree for true geometric proximity & crevice ray-cast AO
        bvh = None
        hemi_dirs = None
        if bvh_ao and bvh_polys:
            bvh = BVHTree.FromPolygons(bvh_verts, bvh_polys)
            hemi_dirs = _make_hemisphere_dirs(ao_rays)

        if ao_max_dist is None:
            ao_max_dist = 2.0 if self.world_ao_mode else 0.42
        if ao_strength is None:
            ao_strength = 0.42 if self.world_ao_mode else 0.68
        ray_offset = 0.024 if self.world_ao_mode else 0.004
        min_hit = 0.008 if self.world_ao_mode else 0.0015
        pos_quant = 40.0 if self.world_ao_mode else 250.0  # 2.5cm bin for world, 4mm bin for operator/weapon
        ao_cache = {}
        ray_evals = 0

        verts_out = []
        indices_out = []
        weld_map = {}
        raw_vcount = 0
        terrain_tri_ranges = []
        terrain_vert_indices = set()

        # Position quantization: 0.5mm for weapons/operators, 2mm for world geometry
        w_pos_q = 500.0 if self.world_ao_mode else 2000.0

        for (bm, color_or_fn, mat_id, is_terrain) in prepared:
            is_fn = callable(color_or_fn)
            is_emissive = mat_id >= 19.5
            local_to_welded = [0] * len(bm.verts)
            mat_key = int(round(mat_id * 10.0))

            for vi, v in enumerate(bm.verts):
                raw_vcount += 1
                # Face-area-weighted vertex normal: keeps flat faces planar on welded beveled boxes
                # while preserving smooth shading on curved organic lofts, cylinders, and terrain
                if v.link_faces:
                    wn = Vector((0.0, 0.0, 0.0))
                    for lf in v.link_faces:
                        wn += lf.normal * max(1e-8, lf.calc_area())
                    n = wn.normalized() if wn.length > 1e-8 else v.normal
                else:
                    n = v.normal
                if n.length < 1e-6:
                    n = Vector((0.0, 1.0, 0.0))
                else:
                    n = n.normalized()
                if is_fn:
                    r0, g0, b0 = color_or_fn(v.co, n)
                else:
                    r0, g0, b0 = color_or_fn

                if is_emissive:
                    ao = 1.0
                else:
                    ray_ao = 1.0
                    if bvh is not None:
                        ckey = (
                            int(round(v.co.x * pos_quant)),
                            int(round(v.co.y * pos_quant)),
                            int(round(v.co.z * pos_quant)),
                            int(round(n.x * 10.0)),
                            int(round(n.y * 10.0)),
                            int(round(n.z * 10.0)),
                        )
                        cached = ao_cache.get(ckey)
                        if cached is not None:
                            ray_ao = cached
                        else:
                            # Build per-vertex rotated tangent frame (spatial hash eliminates banding)
                            up = Vector((0.0, 0.0, 1.0)) if abs(n.y) > 0.92 else Vector((0.0, 1.0, 0.0))
                            t0_v = up.cross(n).normalized()
                            b0_v = n.cross(t0_v).normalized()
                            h_ang = (
                                (v.co.x * 12.9898 + v.co.y * 78.233 + v.co.z * 37.719) * 43758.5453
                            ) % (2.0 * math.pi)
                            ca = math.cos(h_ang)
                            sa = math.sin(h_ang)
                            tx = t0_v.x * ca + b0_v.x * sa
                            ty = t0_v.y * ca + b0_v.y * sa
                            tz = t0_v.z * ca + b0_v.z * sa
                            bx = -t0_v.x * sa + b0_v.x * ca
                            by = -t0_v.y * sa + b0_v.y * ca
                            bz = -t0_v.z * sa + b0_v.z * ca
                            nx_v, ny_v, nz_v = n.x, n.y, n.z
                            origin = Vector((
                                v.co.x + nx_v * ray_offset,
                                v.co.y + ny_v * ray_offset,
                                v.co.z + nz_v * ray_offset,
                            ))
                            occ = 0.0
                            inv_md = 1.0 / ao_max_dist
                            for (lx, ly, lz) in hemi_dirs:
                                dx = tx * lx + bx * ly + nx_v * lz
                                dy = ty * lx + by * ly + ny_v * lz
                                dz = tz * lx + bz * ly + nz_v * lz
                                hit_loc, _hn, _hi, hit_dist = bvh.ray_cast(origin, (dx, dy, dz), ao_max_dist)
                                if hit_loc is not None and hit_dist > min_hit:
                                    # Stronger contact falloff near intersections & crevices
                                    fall = 1.0 - hit_dist * inv_md
                                    occ += fall * math.sqrt(fall)
                            ray_floor = 0.45 if self.world_ao_mode else 0.30
                            ray_ao = max(ray_floor, 1.0 - (occ / float(ao_rays)) * ao_strength)
                            ao_cache[ckey] = ray_ao
                            ray_evals += 1

                    if self.world_ao_mode:
                        # Combine tight BVH contact AO with bright open-sky wrap and subtle weathering
                        up_ao = 0.92 + 0.10 * (n.y * 0.5 + 0.5)
                        w_n = noise.noise(v.co * 0.36 + Vector((1.7, 0.9, 3.3)))
                        w_var = 0.97 + 0.06 * w_n
                        ao = min(1.06, max(0.42, ray_ao * up_ao * w_var))
                    else:
                        h_t = (v.co.y - min_y) / span_y
                        up_ao = 0.84 + 0.18 * (n.y * 0.5 + 0.5)
                        w_n = noise.noise(v.co * 8.5 + Vector((2.3, 1.1, 4.7)))
                        ao = min(1.08, max(0.32, ray_ao * (0.88 + 0.14 * h_t) * up_ao * (0.96 + 0.06 * w_n)))
                        # Baked convex metallic edge-wear highlights on exposed gunmetal/steel bevels
                        if (int(round(mat_id)) in (10, 12)) and ray_ao > 0.72 and len(v.link_edges) >= 2:
                            max_conv = 0.0
                            for ed in v.link_edges:
                                if len(ed.link_faces) == 2:
                                    f0, f1 = ed.link_faces[0], ed.link_faces[1]
                                    ang_dot = f0.normal.dot(f1.normal)
                                    if ang_dot < 0.94:
                                        # Confirm convex ridge (face centroids sit behind vertex plane)
                                        c_mid = (f0.calc_center_median() + f1.calc_center_median()) * 0.5
                                        if (v.co - c_mid).dot(n) > 0.0001:
                                            conv = min(1.0, (0.94 - ang_dot) * 1.8)
                                            if conv > max_conv:
                                                max_conv = conv
                            if max_conv > 0.05:
                                wear_n = 0.55 + 0.45 * noise.noise(v.co * 28.0 + Vector((4.1, 1.9, 7.3)))
                                wear = max_conv * max(0.0, min(1.0, wear_n)) * ((ray_ao - 0.72) / 0.28) * 0.34
                                r0 = r0 * (1.0 - wear) + 0.62 * wear
                                g0 = g0 * (1.0 - wear) + 0.63 * wear
                                b0 = b0 * (1.0 - wear) + 0.66 * wear

                ex_x = v.co.x
                ex_y = v.co.y
                ex_z = -v.co.z
                ex_nx = n.x
                ex_ny = n.y
                ex_nz = -n.z
                if mat_id >= 21.5:
                    ex_r = min(1.0, max(0.0, r0))
                    ex_g = min(1.0, max(0.0, g0))
                    ex_b = min(1.0, max(0.0, b0))
                    c_q = 4096.0
                else:
                    ex_r = min(1.0, max(0.0, r0 * ao))
                    ex_g = min(1.0, max(0.0, g0 * ao))
                    ex_b = min(1.0, max(0.0, b0 * ao))
                    c_q = 255.0

                wkey = (
                    int(round(ex_x * w_pos_q)),
                    int(round(ex_y * w_pos_q)),
                    int(round(ex_z * w_pos_q)),
                    int(round(ex_nx * 200.0)),
                    int(round(ex_ny * 200.0)),
                    int(round(ex_nz * 200.0)),
                    int(round(ex_r * c_q)),
                    int(round(ex_g * c_q)),
                    int(round(ex_b * c_q)),
                    mat_key,
                )
                widx = weld_map.get(wkey)
                if widx is None:
                    widx = len(verts_out)
                    weld_map[wkey] = widx
                    verts_out.append((
                        ex_x, ex_y, ex_z,
                        ex_nx, ex_ny, ex_nz,
                        ex_r, ex_g, ex_b,
                        mat_id,
                    ))
                local_to_welded[vi] = widx
                if is_terrain:
                    terrain_vert_indices.add(widx)

            tri_start = len(indices_out)
            for f in bm.faces:
                if len(f.verts) != 3:
                    continue
                i0, i1, i2 = f.verts[0].index, f.verts[1].index, f.verts[2].index
                v0, v1, v2 = f.verts[0].co, f.verts[1].co, f.verts[2].co
                cross = (v1 - v0).cross(v2 - v0)
                if cross.dot(f.normal) < 0.0:
                    w0, w1, w2 = local_to_welded[i0], local_to_welded[i1], local_to_welded[i2]
                else:
                    w0, w1, w2 = local_to_welded[i0], local_to_welded[i2], local_to_welded[i1]
                if w0 != w1 and w1 != w2 and w2 != w0:
                    indices_out.extend((w0, w1, w2))
            tri_end = len(indices_out)
            if is_terrain:
                terrain_tri_ranges.append((tri_start, tri_end))

            bm.free()

        # 3. Hard export-time terrain normal & height assertions (100% of inner playable floor tris ny > 0.9!)
        if verify_inner_terrain:
            in_verts = [
                verts_out[vi] for vi in terrain_vert_indices
                if abs(verts_out[vi][0]) < inner_hx and abs(verts_out[vi][2]) < inner_hz
            ]
            if len(in_verts) < 100:
                raise AssertionError(f"Inner terrain vertex count too small: {len(in_verts)}")
            v_up = sum(1 for vt in in_verts if vt[4] > 0.9)
            v_up_ratio = v_up / float(len(in_verts))
            y_min_in = min(vt[1] for vt in in_verts)
            y_max_in = max(vt[1] for vt in in_verts)

            t_total = 0
            t_up = 0
            min_ny = 1.0
            for (ts, te) in terrain_tri_ranges:
                for k in range(ts, te, 3):
                    a = verts_out[indices_out[k]]
                    b_v = verts_out[indices_out[k + 1]]
                    c_v = verts_out[indices_out[k + 2]]
                    cx = (a[0] + b_v[0] + c_v[0]) / 3.0
                    cz = (a[2] + b_v[2] + c_v[2]) / 3.0
                    if abs(cx) < inner_hx and abs(cz) < inner_hz:
                        t_total += 1
                        e1x, e1y, e1z = b_v[0] - a[0], b_v[1] - a[1], b_v[2] - a[2]
                        e2x, e2y, e2z = c_v[0] - a[0], c_v[1] - a[1], c_v[2] - a[2]
                        gx = e1y * e2z - e1z * e2y
                        gy = e1z * e2x - e1x * e2z
                        gz = e1x * e2y - e1y * e2x
                        gl = math.sqrt(gx * gx + gy * gy + gz * gz)
                        ny_g = (gy / gl) if gl > 1e-9 else 0.0
                        if ny_g < min_ny:
                            min_ny = ny_g
                        if ny_g > 0.9:
                            t_up += 1
            t_up_ratio = t_up / float(max(1, t_total))
            print(
                f"[SnapMesh Verify] Inner floor (|x|<{inner_hx:.1f},|z|<{inner_hz:.1f}): {len(in_verts)} verts "
                f"({v_up_ratio * 100.0:.2f}% ny>0.9), {t_total} tris ({t_up_ratio * 100.0:.2f}% geom ny>0.9, "
                f"min_ny={min_ny:.4f}), Y in [{y_min_in:.4f}, {y_max_in:.4f}]"
            )
            assert v_up_ratio == 1.0, f"FAILED inner floor vertex normal check: {v_up_ratio:.4f} < 1.0"
            assert t_up_ratio == 1.0, f"FAILED inner floor triangle ny>0.9 check: {t_up_ratio:.4f} < 1.0 (min_ny={min_ny:.4f})"
            assert y_min_in >= inner_y_range[0] and y_max_in <= inner_y_range[1], (
                f"FAILED inner floor height range: [{y_min_in:.4f}, {y_max_in:.4f}] outside [{inner_y_range[0]}, {inner_y_range[1]}]"
            )

        if verify_exterior_terrain:
            t_total = 0
            t_up = 0
            for (ts, te) in terrain_tri_ranges:
                for k in range(ts, te, 3):
                    a = verts_out[indices_out[k]]
                    b_v = verts_out[indices_out[k + 1]]
                    c_v = verts_out[indices_out[k + 2]]
                    t_total += 1
                    e1x, e1y, e1z = b_v[0] - a[0], b_v[1] - a[1], b_v[2] - a[2]
                    e2x, e2y, e2z = c_v[0] - a[0], c_v[1] - a[1], c_v[2] - a[2]
                    gx = e1y * e2z - e1z * e2y
                    gy = e1z * e2x - e1x * e2z
                    gz = e1x * e2y - e1y * e2x
                    gl = math.sqrt(gx * gx + gy * gy + gz * gz)
                    if gl > 1e-9 and (gy / gl) > 0.0:
                        t_up += 1
            t_up_ratio = t_up / float(max(1, t_total))
            print(
                f"[SnapMesh Verify] Exterior terrain: {t_total} tris ({t_up_ratio * 100.0:.2f}% geom ny>0.0)"
            )
            assert t_up_ratio >= 0.99, f"FAILED exterior terrain normal check: {t_up_ratio:.4f} < 0.99"

        vcount = len(verts_out)
        icount = len(indices_out)
        with open(out_path, "wb") as fp:
            fp.write(struct.pack("<4sIII", b"SNPM", 1, vcount, icount))
            for vt in verts_out:
                fp.write(struct.pack("<10f", *vt))
            fp.write(struct.pack(f"<{icount}I", *indices_out))

        dt = time.perf_counter() - t0
        size_kb = (16 + vcount * 40 + icount * 4) / 1024.0
        weld_pct = (1.0 - vcount / float(max(1, raw_vcount))) * 100.0
        print(
            f"[SnapMesh] Exported {out_path}: {vcount} verts (welded -{weld_pct:.1f}% from {raw_vcount}), "
            f"{icount // 3} tris ({size_kb:.1f} KB, BVH AO evals={ray_evals}, {dt:.2f}s)"
        )
        return vcount, icount // 3

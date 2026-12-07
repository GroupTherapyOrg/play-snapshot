"""
snapmesh_export.py — Shared headless Blender 5.3+ bmesh builder & binary .snapmesh v1 exporter.
100% clean-room procedural asset pipeline for SNAPSHOT (play.snapshot.show).

Binary format (.snapmesh v1):
  Header (16 bytes):
    4B magic   : b"SNPM"
    u32 version: 1
    u32 vcount : vertex count
    u32 icount : index count (triangles * 3)
  Vertices (vcount * 40 bytes, 10 x float32):
    pos[3]  : x (right), y (up), z (forward)
    norm[3] : smooth/beveled unit normal
    col[3]  : RGB albedo * baked ambient occlusion
    matId   : material ID (10=gunmetal, 11=polymer/fabric, 12=brass/steel, 13=optic glass, 20=emissive, 1..6=world)
  Indices (icount * 4 bytes, uint32)
"""

import math
import struct
import bmesh
from mathutils import Matrix, Vector


class SnapMeshBuilder:
    def __init__(self):
        self.parts = []  # list of (bm, color_rgb, mat_id, smooth_angle_deg)

    def _finalize_bm(self, bm, color, mat_id, smooth_deg=35.0):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.parts.append((bm, tuple(color), float(mat_id), float(smooth_deg)))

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
        self._finalize_bm(bm, color, mat_id, smooth_deg)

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
        # create_cone is centered at origin along local Z (-length/2 .. +length/2)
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

    def export(self, out_path):
        verts_out = []  # flat list of (px,py,pz, nx,ny,nz, r,g,b, matId)
        indices_out = []

        # Compute overall bounding box for subtle baked vertical/crevice AO
        all_pts = []
        for (bm, _, _, _) in self.parts:
            for v in bm.verts:
                all_pts.append(v.co.copy())
        if not all_pts:
            raise RuntimeError("Empty SnapMeshBuilder")
        min_y = min(p.y for p in all_pts)
        max_y = max(p.y for p in all_pts)
        span_y = max(max_y - min_y, 1e-4)

        for (bm, color, mat_id, smooth_deg) in self.parts:
            # Split hard edges based on smooth_deg so beveled flat faces stay razor crisp
            # while cylindrical barrels & organic gloves shade silky smooth!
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

            base_idx = len(verts_out)
            r0, g0, b0 = color
            is_emissive = mat_id >= 19.5

            for v in bm.verts:
                n = v.normal
                if n.length < 1e-6:
                    n = Vector((0.0, 1.0, 0.0))
                else:
                    n = n.normalized()
                if is_emissive:
                    ao = 1.0
                else:
                    # Subtle directional crevice & underside AO baked into vertex color
                    h_t = (v.co.y - min_y) / span_y
                    up_ao = 0.80 + 0.22 * (n.y * 0.5 + 0.5)
                    ao = min(1.08, max(0.62, (0.82 + 0.20 * h_t) * up_ao))
                verts_out.append((
                    v.co.x, v.co.y, -v.co.z,
                    n.x, n.y, -n.z,
                    r0 * ao, g0 * ao, b0 * ao, mat_id,
                ))

            for f in bm.faces:
                if len(f.verts) != 3:
                    continue
                i0, i1, i2 = f.verts[0].index, f.verts[1].index, f.verts[2].index
                # Verify CCW winding matches face normal
                v0, v1, v2 = f.verts[0].co, f.verts[1].co, f.verts[2].co
                cross = (v1 - v0).cross(v2 - v0)
                # Because we mirrored Z -> -Z, swap winding once more so outward faces stay strict CCW!
                if cross.dot(f.normal) < 0.0:
                    indices_out.extend((base_idx + i0, base_idx + i1, base_idx + i2))
                else:
                    indices_out.extend((base_idx + i0, base_idx + i2, base_idx + i1))

            bm.free()

        vcount = len(verts_out)
        icount = len(indices_out)
        with open(out_path, "wb") as fp:
            fp.write(struct.pack("<4sIII", b"SNPM", 1, vcount, icount))
            for vt in verts_out:
                fp.write(struct.pack("<10f", *vt))
            fp.write(struct.pack(f"<{icount}I", *indices_out))

        size_kb = (16 + vcount * 40 + icount * 4) / 1024.0
        print(f"[SnapMesh] Exported {out_path}: {vcount} verts, {icount // 3} tris ({size_kb:.1f} KB)")
        return vcount, icount // 3

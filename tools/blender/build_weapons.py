"""
build_weapons.py - Headless Blender 5.3+ generator for 4 articulated clean-room
MW2-era tactical weapon viewmodels (each exported as 4 rigid sub-meshes:
  {name}_body.snapmesh   (receiver, barrel, optic, stock, right hand & forearm)
  {name}_mag.snapmesh    (detachable magazine with exposed brass top cartridges)
  {name}_bolt.snapmesh   (reciprocating bolt carrier / Deagle slide / sniper bolt)
  {name}_lhand.snapmesh  (left support gloved hand, sleek tactical watch, left sleeve)
plus a combined {name}.snapmesh fallback!).

Run: /opt/homebrew/bin/blender --background --python tools/blender/build_weapons.py
"""
import math
import os
import sys
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)
from snapmesh_export import SnapMeshBuilder

OUT_DIR = "/Users/daleblack/Documents/dev/GroupTherapyOrg/play-snapshot/static/assets/meshes"
os.makedirs(OUT_DIR, exist_ok=True)

# Material Palette (matches SnapWebGPU WGSL PBR shader & 11-layer texture array)
MAT_METAL    = 10  # layer_5: Parkerized gunmetal / machined weapon aluminum
MAT_CLOTH    = 11  # layer_6: Tactical ripstop sleeves & Nomex gloves ONLY
MAT_STEEL    = 12  # layer_7: Brushed stainless steel / chrome slide / bolt / brass
MAT_GLASS    = 13  # layer_7: Recessed dark coated optic lens glass
MAT_POLYMER  = 16  # layer_10: Matte micro-stippled tactical polymer & anodized aluminum
MAT_EMISSIVE = 20  # Crisp glowing holographic reticle / tritium sight dots

COL_GUNMETAL = (0.36, 0.38, 0.41)
COL_DARKMET  = (0.24, 0.26, 0.29)
COL_POLY     = (0.14, 0.145, 0.155)
COL_TAN      = (0.52, 0.45, 0.33)
COL_TAN_DARK = (0.37, 0.32, 0.24)
COL_STEEL    = (0.62, 0.64, 0.68)
COL_CHROME   = (0.84, 0.86, 0.88)
COL_BRASS    = (0.76, 0.62, 0.26)
COL_COPPER   = (0.68, 0.38, 0.20)
COL_GLOVE    = (0.19, 0.18, 0.165)
COL_KNUCKLE  = (0.12, 0.12, 0.13)
COL_SLEEVE   = (0.42, 0.38, 0.30)
COL_CUFF     = (0.24, 0.22, 0.19)
COL_LENS     = (0.04, 0.08, 0.11)


import bmesh
from mathutils import Matrix

def _export_articulated(base_name, b_body, b_mag, b_bolt, b_lhand, b_rhand):
    """Export 5 articulated sub-meshes (body, mag, bolt, lhand, rhand) plus combined fallback .snapmesh."""
    b_all = SnapMeshBuilder()
    b_all.copy_from(b_body)
    b_all.copy_from(b_mag)
    b_all.copy_from(b_bolt)
    b_all.copy_from(b_lhand)
    b_all.copy_from(b_rhand)
    b_body.export(os.path.join(OUT_DIR, f"{base_name}_body.snapmesh"))
    b_mag.export(os.path.join(OUT_DIR, f"{base_name}_mag.snapmesh"))
    b_bolt.export(os.path.join(OUT_DIR, f"{base_name}_bolt.snapmesh"))
    b_lhand.export(os.path.join(OUT_DIR, f"{base_name}_lhand.snapmesh"))
    b_rhand.export(os.path.join(OUT_DIR, f"{base_name}_rhand.snapmesh"))
    return b_all.export(os.path.join(OUT_DIR, f"{base_name}.snapmesh"))


def add_picatinny_rail(b, x, y, z0, z1, width=0.015, step=0.014, color=COL_GUNMETAL):
    """Segmented beveled Picatinny rail spine with machined cross-slots."""
    length = z1 - z0
    b.add_box((x, y, (z0 + z1) * 0.5), (width * 0.85, 0.0035, length * 0.5), color, MAT_METAL, bevel=0.001, segments=1)
    n = max(1, int(length / step))
    for i in range(n):
        zc = z0 + (i + 0.5) * (length / n)
        b.add_box((x, y + 0.0042, zc), (width, 0.0022, step * 0.28), color, MAT_METAL, bevel=0.0006, segments=1)


def _add_frame_loft(b, frames, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH,
                    cap_start=True, cap_end=True, subsurf_levels=1,
                    cloth_amp=0.0, cloth_freq=18.0, smooth_deg=88.0):
    """
    Twist-free Bishop-frame organic loft.
    Each frame: (center_vec, axis_w_vec, axis_t_vec, rw, rt[, prof_fn])
    where prof_fn(th) -> (scale_w, scale_t, off_w, off_t) or scale.
    """
    from mathutils import noise as _noise
    bm = bmesh.new()
    ring_verts = []
    for fspec in frames:
        c = Vector(fspec[0])
        aw = Vector(fspec[1]).normalized()
        at = Vector(fspec[2]).normalized()
        rw = float(fspec[3])
        rt = float(fspec[4])
        prof = fspec[5] if len(fspec) > 5 else None
        rv = []
        for i in range(segs):
            th = 2.0 * math.pi * i / segs
            sw, st_s, ow, ot = 1.0, 1.0, 0.0, 0.0
            if prof is not None:
                res = prof(th)
                if isinstance(res, tuple):
                    if len(res) == 4:
                        sw, st_s, ow, ot = res
                    elif len(res) == 2:
                        sw, st_s = res
                else:
                    sw = st_s = float(res)
            pt = c + aw * (math.cos(th) * rw * sw + ow) + at * (math.sin(th) * rt * st_s + ot)
            rv.append(bm.verts.new(pt))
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
        from snapmesh_export import _apply_blender_subsurf
        bm = _apply_blender_subsurf(bm, levels=subsurf_levels)
    bm.normal_update()
    if cloth_amp > 0.0:
        for v in bm.verts:
            p = v.co * cloth_freq
            wr = _noise.noise(p) * 0.72 + _noise.noise(p * 1.9 + Vector((4.2, 2.1, 7.3))) * 0.28
            v.co += v.normal * (wr * cloth_amp)
        bm.normal_update()
    b._finalize_bm(bm, color, mat_id, smooth_deg)


def _add_finger_3phalanx(
    b,
    mcp_pos,
    fwd_dir,
    palm_n,
    side_dir,
    L1, L2, L3,
    r_w, r_t,
    mcp_curl, pip_curl, dip_curl,
    splay_ang=0.0,
    is_thumb=False,
    color=COL_GLOVE,
    guard_color=COL_KNUCKLE,
):
    """
    Continuous 9-ring 3-phalanx articulated finger (or 2-phalanx + metacarpal thumb)
    with anatomically accurate joint flares, slight palmar crease pinches, rounded fingertip
    pad, dorsal polymer PIP guard, and zero detached cylinder/sphere artifacts!
    palm_n points toward the PALM (flexion curls toward palm_n).
    """
    fwd0 = Vector(fwd_dir).normalized()
    pn0 = Vector(palm_n).normalized()
    sd0 = Vector(side_dir).normalized()
    # Apply slight lateral splay around dorsal/palmar normal
    if abs(splay_ang) > 1e-4:
        rot_sp = Matrix.Rotation(splay_ang, 3, pn0)
        fwd0 = (rot_sp @ fwd0).normalized()
        sd0 = (rot_sp @ sd0).normalized()

    def _curl_dir(f_vec, p_vec, ang):
        c_a = math.cos(ang)
        s_a = math.sin(ang)
        nf = (f_vec * c_a + p_vec * s_a).normalized()
        np = (p_vec * c_a - f_vec * s_a).normalized()
        return nf, np

    # Segment 1 (Proximal phalanx P1)
    f1, p1_n = _curl_dir(fwd0, pn0, mcp_curl)
    # Segment 2 (Intermediate phalanx P2)
    f2, p2_n = _curl_dir(f1, p1_n, pip_curl)
    # Segment 3 (Distal phalanx P3)
    f3, p3_n = _curl_dir(f2, p2_n, dip_curl)

    P_root = Vector(mcp_pos) - fwd0 * 0.0085
    P_mcp  = Vector(mcp_pos)
    P_p1m  = P_mcp + f1 * (L1 * 0.52)
    P_pip  = P_mcp + f1 * L1
    P_p2m  = P_pip + f2 * (L2 * 0.52)
    P_dip  = P_pip + f2 * L2
    P_p3m  = P_dip + f3 * (L3 * 0.58)
    P_tip0 = P_dip + f3 * (L3 * 0.88)
    P_tip1 = P_dip + f3 * L3

    # Average palmar normals at joints to avoid self-intersection on tight bends
    n_mcp = (pn0 + p1_n).normalized()
    n_pip = (p1_n + p2_n).normalized()
    n_dip = (p2_n + p3_n).normalized()

    # Padded gloved fingertip (realistic rounded Mechanix leather cap, never pointy!)
    tip_w = r_w * 0.76
    tip_t = r_t * 0.68 if not is_thumb else r_t * 0.62

    frames = [
        (P_root, sd0, pn0,  r_w * 1.12, r_t * 1.08),
        (P_mcp,  sd0, n_mcp, r_w * 1.08, r_t * 1.04),
        (P_p1m,  sd0, p1_n, r_w * 1.04, r_t * 0.98),
        (P_pip,  sd0, n_pip, r_w * 1.02, r_t * 0.98),
        (P_p2m,  sd0, p2_n, r_w * 0.98, r_t * 0.92),
        (P_dip,  sd0, n_dip, r_w * 0.94, r_t * 0.88),
        (P_p3m,  sd0, p3_n, r_w * 0.88, r_t * 0.82),
        (P_tip0, sd0, p3_n, tip_w * 1.08, tip_t * 1.05),
        (P_tip1, sd0, p3_n, tip_w * 0.48, tip_t * 0.44),
    ]
    _add_frame_loft(
        b, frames, segs=12, color=color, mat_id=MAT_CLOTH,
        cap_start=True, cap_end=True, subsurf_levels=1,
        cloth_amp=0.00035, cloth_freq=34.0, smooth_deg=88.0,
    )

    # Flush molded dark-polymer Mechanix PIP knuckle rib on dorsal side (NO floating marbles!)
    if not is_thumb:
        dorsal_pip = P_pip - n_pip * (r_t * 0.72)
        g_frames = [
            (dorsal_pip - f1 * 0.0055, sd0, n_pip, r_w * 0.68, r_t * 0.24),
            (dorsal_pip,               sd0, n_pip, r_w * 0.78, r_t * 0.30),
            (dorsal_pip + f2 * 0.0050, sd0, n_pip, r_w * 0.64, r_t * 0.22),
        ]
        _add_frame_loft(b, g_frames, segs=8, color=guard_color, mat_id=MAT_POLYMER, cap_start=True, cap_end=True, subsurf_levels=0, smooth_deg=72.0)

        # Reinforced Clarino suede fingertip pad on palmar contact face
        pad_c = P_p3m + p3_n * (r_t * 0.44)
        p_frames = [
            (pad_c - f3 * (L3 * 0.22), sd0, p3_n, r_w * 0.56, r_t * 0.22),
            (pad_c + f3 * (L3 * 0.14), sd0, p3_n, r_w * 0.50, r_t * 0.20),
        ]
        _add_frame_loft(b, p_frames, segs=8, color=guard_color, mat_id=MAT_POLYMER, cap_start=True, cap_end=True, subsurf_levels=0, smooth_deg=70.0)


def _add_anatomical_forearm_and_cuff(
    b,
    wrist_pos,
    forearm_pts,
    wrist_w_axis,
    wrist_t_axis,
    has_watch=False,
    thumb_sign=1.0,
    scale=1.0,
    palm_fwd=None,
):
    """
    Continuous, pinch-free anatomical forearm + flat elliptical 1.51:1 wrist + flared sleeve cuff.
    NO double-capped tubes kissing at the wrist!
    Glove gauntlet runs seamlessly from palm into the open flared sleeve cuff;
    sleeve overlaps cleanly OVER the gauntlet with a visible fabric hem and dark recessed shadow ring.
    """
    pts = [Vector(wrist_pos)] + [Vector(p) for p in forearm_pts]
    n = len(pts)

    # Build twist-free parallel-transport frames along the forearm axis
    aw = Vector(wrist_w_axis).normalized()
    at = Vector(wrist_t_axis).normalized()
    tang0 = (pts[1] - pts[0]).normalized()
    # Orthogonalize aw, at to tang0
    aw = (aw - tang0 * aw.dot(tang0)).normalized()
    at = tang0.cross(aw).normalized()
    if at.dot(Vector(wrist_t_axis)) < 0.0:
        at = -at

    frame_axes = [(aw, at)]
    prev_t = tang0
    for i in range(1, n):
        cur_t = (pts[i] - pts[i - 1]).normalized() if i == n - 1 else (pts[i + 1] - pts[i - 1]).normalized()
        q = prev_t.rotation_difference(cur_t)
        aw = (q @ aw).normalized()
        at = (q @ at).normalized()
        frame_axes.append((aw, at))
        prev_t = cur_t

    def _interp_pt_axes(s_dist):
        acc = 0.0
        for i in range(n - 1):
            seg = (pts[i + 1] - pts[i]).length
            if acc + seg >= s_dist or i == n - 2:
                u = max(0.0, min(1.0, (s_dist - acc) / max(seg, 1e-5)))
                p = pts[i].lerp(pts[i + 1], u)
                w_v = frame_axes[i][0].lerp(frame_axes[i + 1][0], u).normalized()
                t_v = frame_axes[i][1].lerp(frame_axes[i + 1][1], u).normalized()
                t_dir = (pts[i + 1] - pts[i]).normalized()
                return p, w_v, t_v, t_dir
            acc += seg
        return pts[-1], frame_axes[-1][0], frame_axes[-1][1], (pts[-1] - pts[-2]).normalized()

    total_len = sum((pts[i + 1] - pts[i]).length for i in range(n - 1))

    # 1. Glove Gauntlet: extends 22mm FORWARD inside palm base with cap_start=True & matched scale -> ZERO see-through wrist seam!
    g_s = [0.000, 0.016, 0.034, 0.056, 0.074]
    g_r = [
        (0.0320 * scale, 0.0212 * scale),
        (0.0312 * scale, 0.0208 * scale),
        (0.0322 * scale, 0.0222 * scale),
        (0.0332 * scale, 0.0242 * scale),
        (0.0312 * scale, 0.0226 * scale),  # tucked cleanly INSIDE sleeve cuff (never pinches outside!)
    ]
    g_frames = []
    # Deeply overlapped inner bridge ring inside the metacarpal palm so subsurf retraction can NEVER expose a slit!
    if palm_fwd is not None:
        pf_n = Vector(palm_fwd).normalized()
        p0, w0, t0, _ = _interp_pt_axes(0.0)
        g_frames.append((p0 + pf_n * (0.024 * scale), w0, t0, 0.0330 * scale, 0.0206 * scale, None))
        g_frames.append((p0 + pf_n * (0.010 * scale), w0, t0, 0.0328 * scale, 0.0212 * scale, None))
    for s_val, (rw, rt) in zip(g_s, g_r):
        p, w_v, t_v, _ = _interp_pt_axes(min(s_val, total_len))
        # Subtle dorsal-ulnar styloid bump at s=0.016
        prof = None
        if abs(s_val - 0.016) < 0.005:
            u_sign = -thumb_sign
            prof = lambda th, us=u_sign: (1.0 + 0.04 * max(0.0, us * math.cos(th)), 1.0, 0.0, 0.0)
        g_frames.append((p, w_v, t_v, rw, rt, prof))
    _add_frame_loft(
        b, g_frames, segs=12, color=COL_GLOVE, mat_id=MAT_CLOTH,
        cap_start=True, cap_end=True, subsurf_levels=1,
        cloth_amp=0.0005, cloth_freq=22.0, smooth_deg=88.0,
    )

    # 2. Conformal Velcro Glove Wrist Strap (scaled to match flat wrist at s=0.014..0.032)
    v_frames = []
    for s_val, pad in [(0.014, 0.0016), (0.023, 0.0022), (0.032, 0.0016)]:
        p, w_v, t_v, _ = _interp_pt_axes(s_val)
        v_frames.append((p, w_v, t_v, 0.0315 * scale + pad, 0.0210 * scale + pad))
    _add_frame_loft(b, v_frames, segs=14, color=COL_POLY, mat_id=MAT_POLYMER, cap_start=False, cap_end=False, subsurf_levels=0, smooth_deg=75.0)

    # 3. Flush Low-Profile Tactical Watch (left wrist only, seated flat on dorsal plane at s=0.036)
    if has_watch:
        pw, ww, tw, td = _interp_pt_axes(0.037)
        # Dorsal normal points opposite to palmar side (-tw if tw is palmar, or +tw depending on handedness)
        # Convention: wrist_t_axis points DORSAL (back of hand / upward on left wrist)
        d_norm = tw
        # Conformal thin cordura nylon strap
        st_frames = []
        for ds in (-0.0072, 0.0, 0.0072):
            ps, ws, ts, _ = _interp_pt_axes(0.037 + ds)
            st_frames.append((ps, ws, ts, 0.0330, 0.0228))
        _add_frame_loft(b, st_frames, segs=14, color=COL_KNUCKLE, mat_id=MAT_POLYMER, cap_start=False, cap_end=False, subsurf_levels=0, smooth_deg=72.0)

        # Ultra-low-profile chamfered octagonal Suunto/G-Shock case (4.2mm total height above flat dorsal wrist!)
        c_base = pw + d_norm * 0.0202
        c_mid  = pw + d_norm * 0.0238
        c_top  = pw + d_norm * 0.0250
        b.add_cyl(tuple(c_base), tuple(c_mid), 0.0128, 0.0122, segs=8, color=COL_GUNMETAL, mat_id=MAT_POLYMER)
        b.add_tube(tuple(c_mid - d_norm * 0.0004), tuple(c_top), 0.0118, 0.0094, segs=12, color=COL_DARKMET, mat_id=MAT_METAL)
        b.add_cyl(tuple(c_mid - d_norm * 0.0005), tuple(c_top - d_norm * 0.0005), 0.0092, 0.0092, segs=14, color=COL_LENS, mat_id=MAT_GLASS)
        # 2 crisp side pushers
        for p_off in (-0.0045, 0.0045):
            cr0 = pw + d_norm * 0.0226 + ww * 0.0112 + td * p_off
            cr1 = pw + d_norm * 0.0226 + ww * 0.0138 + td * p_off
            b.add_cyl(tuple(cr0), tuple(cr1), 0.0014, 0.0014, segs=8, color=COL_STEEL, mat_id=MAT_STEEL)

    # 4. Flared Rolled Ripstop Sleeve Cuff + Continuous Muscular Forearm (starts at s=0.052, overlaps OVER glove!)
    # Double-walled open hem lip at s=0.052 (tucks slightly inward to s=0.056) -> ZERO balloon seam!
    sl_start = 0.052
    sl_specs = [
        (sl_start + 0.005, 0.0330, 0.0242, True),   # inner cuff hem shadow fold
        (sl_start,         0.0365, 0.0272, False),  # crisp flared outer cuff edge
        (sl_start + 0.014, 0.0382, 0.0295, False),  # rolled cuff thickness
        (sl_start + 0.032, 0.0372, 0.0298, False),  # cuff-to-forearm crease
        (sl_start + (total_len - sl_start) * 0.42, 0.0415, 0.0345, False),  # mid brachioradialis
        (sl_start + (total_len - sl_start) * 0.74, 0.0455, 0.0388, False),  # upper forearm muscle
        (total_len,        0.0475, 0.0410, False),  # proximal elbow sleeve
    ]
    sl_frames = []
    for s_val, rw, rt, _ in sl_specs:
        p, w_v, t_v, _ = _interp_pt_axes(min(s_val, total_len))
        sl_frames.append((p, w_v, t_v, rw, rt))
    _add_frame_loft(
        b, sl_frames, segs=18, color=COL_SLEEVE, mat_id=MAT_CLOTH,
        cap_start=False, cap_end=True, subsurf_levels=1,
        cloth_amp=0.0016, cloth_freq=17.0, smooth_deg=88.0,
    )
    # Dark stitched cuff seam band right above cuff lip
    cb_frames = []
    for ds in (0.002, 0.012):
        p, w_v, t_v, _ = _interp_pt_axes(sl_start + ds)
        cb_frames.append((p, w_v, t_v, 0.0384, 0.0298))
    _add_frame_loft(b, cb_frames, segs=14, color=COL_CUFF, mat_id=MAT_CLOTH, cap_start=False, cap_end=False, subsurf_levels=0, smooth_deg=78.0)


def _add_anatomical_hand(
    b,
    wrist_pos,
    fwd_dir,
    dorsal_dir,
    thumb_dir,
    forearm_pts,
    finger_curls,
    thumb_spec,
    has_watch=False,
    scale=1.0,
):
    """
    Full anatomical human gloved hand:
    - 5-ring sculpted metacarpal palm with palmar cup, thenar eminence, hypothenar pad, and 10 deg ulnar MCP slope
    - 4 individual beveled Mechanix M-Pact MCP carbon knuckle domes + dorsal reinforcement plate
    - Interdigital finger webbing fillets
    - 4 distinct cascade-length 3-phalanx fingers (Index 82mm, Middle 91mm, Ring 84mm, Little 67mm)
    - Opposable 3-segment thumb from CMC saddle + purlicue thumb-to-index web
    - Continuous 1.51:1 flat-oval wrist, Velcro strap, flush watch, and flared overlapping ripstop sleeve
    """
    wp = Vector(wrist_pos)
    fwd = Vector(fwd_dir).normalized()
    dors = Vector(dorsal_dir).normalized()
    # Orthogonalize basis: fwd (toward knuckles), dors (back of hand), thb (radial / thumb side)
    dors = (dors - fwd * dors.dot(fwd)).normalized()
    thb = Vector(thumb_dir).normalized()
    thb = (thb - fwd * thb.dot(fwd) - dors * thb.dot(dors)).normalized()
    palm = -dors  # palmar direction (fingers flex toward palm)

    # 1. Sculpted 5-Ring Metacarpal Palm (0 -> 0.084m * scale)
    def _palm_prof_base(th):
        # Bulge palmar-radial for thenar eminence + subtle hypothenar heel
        c_t = math.cos(th)
        s_t = math.sin(th)  # +s_t is dorsal, -s_t is palmar
        palmar = max(0.0, -s_t)
        thenar = palmar * max(0.0, c_t) * 0.34
        hypo   = palmar * max(0.0, -c_t) * 0.16
        return (1.0 + thenar * 0.45, 1.0 + thenar + hypo, 0.0, 0.0)

    def _palm_prof_mid(th):
        # Slight concave palmar cup + dorsal metacarpal fullness
        s_t = math.sin(th)
        cup = -0.14 * max(0.0, -s_t)
        return (1.0, 1.0 + cup, 0.0, 0.0)

    p_frames = [
        (wp - fwd * (0.014 * scale), thb, dors, 0.0318 * scale, 0.0208 * scale),
        (wp + fwd * (0.020 * scale), thb, dors, 0.0375 * scale, 0.0205 * scale, _palm_prof_base),
        (wp + fwd * (0.048 * scale), thb, dors, 0.0430 * scale, 0.0172 * scale, _palm_prof_mid),
        (wp + fwd * (0.074 * scale), thb, dors, 0.0425 * scale, 0.0155 * scale),
        (wp + fwd * (0.084 * scale), thb, dors, 0.0385 * scale, 0.0132 * scale),
    ]
    _add_frame_loft(
        b, p_frames, segs=18, color=COL_GLOVE, mat_id=MAT_CLOTH,
        cap_start=True, cap_end=True, subsurf_levels=1,
        cloth_amp=0.0005, cloth_freq=26.0, smooth_deg=88.0,
    )

    # Subtle dark Clarino suede palm grip reinforcement patch (flush on palmar face, zero bloated egg lump!)
    palm_patch = wp + fwd * (0.044 * scale) + palm * (0.0145 * scale)
    pp_frames = [
        (palm_patch - fwd * (0.024 * scale), thb, dors, 0.028 * scale, 0.0032 * scale),
        (palm_patch,                         thb, dors, 0.034 * scale, 0.0036 * scale),
        (palm_patch + fwd * (0.026 * scale), thb, dors, 0.032 * scale, 0.0032 * scale),
    ]
    _add_frame_loft(b, pp_frames, segs=8, color=COL_KNUCKLE, mat_id=MAT_POLYMER, cap_start=True, cap_end=True, subsurf_levels=0, smooth_deg=72.0)

    # 2. 4 Distinct Cascade-Length 3-Phalanx Fingers + Molded Carbon MCP Knuckle Domes + Webbing
    # (lat_off, fwd_off, L1, L2, L3, r_w, r_t, knuckle_r)
    f_specs = [
        (+0.0255, 0.078, 0.032, 0.020, 0.017, 0.0104, 0.0096, 0.0078),  # Index (sleek anatomical Mechanix glove)
        (+0.0086, 0.082, 0.036, 0.022, 0.018, 0.0108, 0.0098, 0.0082),  # Middle
        (-0.0086, 0.078, 0.033, 0.020, 0.017, 0.0102, 0.0094, 0.0076),  # Ring
        (-0.0245, 0.071, 0.027, 0.017, 0.015, 0.0090, 0.0084, 0.0068),  # Little
    ]
    mcp_pts = []
    for fi, (lat_o, fwd_o, l1, l2, l3, rw, rt, kr) in enumerate(f_specs):
        # Subtle palmar arch across the 4 knuckles
        arch_d = (0.0025 if fi in (1, 2) else -0.0018) * scale
        mp = wp + fwd * (fwd_o * scale) + thb * (lat_o * scale) + dors * arch_d
        mcp_pts.append(mp)
        c_mcp, c_pip, c_dip, splay = finger_curls[fi]
        _add_finger_3phalanx(
            b, mp, fwd, palm, thb,
            l1 * scale, l2 * scale, l3 * scale,
            rw * scale, rt * scale,
            c_mcp, c_pip, c_dip, splay_ang=splay,
            is_thumb=False,
        )
        # Individual sculpted carbon-fiber MCP knuckle guard dome seated directly on dorsal MCP
        kn_c = mp + dors * (0.0095 * scale)
        kn_frames = [
            (kn_c - fwd * (0.007 * scale), thb, dors, kr * 0.85 * scale, kr * 0.42 * scale),
            (kn_c,                         thb, dors, kr * 1.05 * scale, kr * 0.56 * scale),
            (kn_c + fwd * (0.007 * scale), thb, dors, kr * 0.78 * scale, kr * 0.36 * scale),
        ]
        _add_frame_loft(b, kn_frames, segs=8, color=COL_KNUCKLE, mat_id=MAT_POLYMER, cap_start=True, cap_end=True, subsurf_levels=0, smooth_deg=78.0)

    # Dorsal Mechanix knuckle bridge strip connecting the 4 MCP domes
    br_frames = [
        (mcp_pts[0] + dors * (0.0115 * scale) - fwd * (0.008 * scale), fwd, dors, 0.010 * scale, 0.0028 * scale),
        (mcp_pts[1] + dors * (0.0128 * scale) - fwd * (0.007 * scale), fwd, dors, 0.011 * scale, 0.0030 * scale),
        (mcp_pts[2] + dors * (0.0125 * scale) - fwd * (0.007 * scale), fwd, dors, 0.010 * scale, 0.0028 * scale),
        (mcp_pts[3] + dors * (0.0110 * scale) - fwd * (0.008 * scale), fwd, dors, 0.009 * scale, 0.0025 * scale),
    ]
    _add_frame_loft(b, br_frames, segs=8, color=COL_KNUCKLE, mat_id=MAT_POLYMER, cap_start=True, cap_end=True, subsurf_levels=0, smooth_deg=70.0)

    # Interdigital webbing bridges between adjacent MCP bases
    for fi in range(3):
        w_mid = mcp_pts[fi].lerp(mcp_pts[fi + 1], 0.5) + fwd * (0.004 * scale)
        w_frames = [
            (mcp_pts[fi],     fwd, dors, 0.007 * scale, 0.0055 * scale),
            (w_mid,           fwd, dors, 0.006 * scale, 0.0048 * scale),
            (mcp_pts[fi + 1], fwd, dors, 0.007 * scale, 0.0055 * scale),
        ]
        _add_frame_loft(b, w_frames, segs=6, color=COL_GLOVE, mat_id=MAT_CLOTH, cap_start=True, cap_end=True, subsurf_levels=0, smooth_deg=80.0)

    # 3. True Opposable 3-Segment Thumb (CMC -> 1st Metacarpal -> P1 -> P2, cleanly rooted in thenar eminence)
    # thumb_spec = (th_fwd_dir, th_flex_dir, L_meta, L_p1, L_p2, c1, c2, c3)
    t_fwd, t_flex, lm, lp1, lp2, tc1, tc2, tc3 = thumb_spec
    t_fwd_v = Vector(t_fwd).normalized()
    t_flex_v = Vector(t_flex).normalized()
    t_flex_v = (t_flex_v - t_fwd_v * t_flex_v.dot(t_fwd_v)).normalized()
    t_side_v = t_fwd_v.cross(t_flex_v).normalized()
    cmc_pos = wp + fwd * (0.018 * scale) + thb * (0.024 * scale) + palm * (0.005 * scale)
    _add_finger_3phalanx(
        b, cmc_pos, t_fwd_v, t_flex_v, t_side_v,
        lm * scale, lp1 * scale, lp2 * scale,
        0.0108 * scale, 0.0094 * scale,
        tc1, tc2, tc3, splay_ang=0.0,
        is_thumb=True,
    )

    # 4. Continuous Pinch-Free Forearm, Flat Wrist, Optional Flush Watch & Overlapping Flared Sleeve
    _add_anatomical_forearm_and_cuff(
        b, wp, forearm_pts,
        wrist_w_axis=thb, wrist_t_axis=dors,
        has_watch=has_watch,
        thumb_sign=1.0 if thb.x > 0.0 else -1.0,
        scale=scale,
        palm_fwd=fwd,
    )


def add_tactical_hands_split(
    b_rhand,
    b_lhand,
    r_grip=(0.0, -0.068, -0.078),
    l_grip=(-0.004, -0.010, 0.215),
    right_arm_off=(0.065, -0.195, -0.265),
    left_arm_off=(-0.125, -0.165, -0.010),
):
    """
    Sculpted 3-phalanx anatomical hands split cleanly into independent b_rhand & b_lhand!
    - Right firing hand: high tang pistol grip with curled 3-phalanx fingers & index on trigger
    - Left support hand: ergonomic rail cradle with wrapped 4-finger cascade & flush forward-indexed thumb
    """
    rx, ry, rz = r_grip
    lx, ly, lz = l_grip

    # --- RIGHT FIRING HAND (b_rhand) ---
    r_wrist = Vector((rx + 0.022, ry - 0.024, rz - 0.034))
    r_fwd   = Vector((-0.14, 0.22, 0.96)).normalized()
    r_dors  = Vector(( 0.96, 0.24, 0.10)).normalized()
    r_thb   = Vector((-0.18, 0.95, -0.24)).normalized()
    r_arm   = [
        Vector((rx + 0.036, ry - 0.068, rz - 0.095)),
        Vector((rx + 0.052, ry - 0.128, rz - 0.175)),
        Vector(right_arm_off),
    ]
    r_curls = [
        (0.24, 0.64, 0.46,  0.01),
        (0.88, 1.04, 0.66,  0.00),
        (0.92, 1.06, 0.68, -0.01),
        (0.96, 1.08, 0.70, -0.02),
    ]
    r_thumb = (
        Vector((-0.52, 0.48, 0.70)),
        Vector((-0.72, -0.58, 0.36)),
        0.034, 0.026, 0.022,
        0.22, 0.38, 0.25,
    )
    _add_anatomical_hand(
        b_rhand, r_wrist, r_fwd, r_dors, r_thb, r_arm,
        r_curls, r_thumb, has_watch=False, scale=0.88,
    )

    # --- LEFT SUPPORT HAND (b_lhand) ---
    # Authentic MW2/Tier-1 tactical rail cradle: palm cupped squarely under bottom rail,
    # 4 fingers curl smoothly up right side of handguard, thumb extends straight & FLUSH along left tan rail panel!
    l_wrist = Vector((lx - 0.028, ly - 0.040, lz - 0.044))
    l_fwd   = Vector(( 0.90, 0.22, 0.38)).normalized()   # spans cleanly across bottom rail toward right side
    l_dors  = Vector((-0.34, -0.92, 0.20)).normalized()  # back of hand faces cleanly down-left (palm UP into rail!)
    l_thb   = Vector((-0.16, 0.28, 0.95)).normalized()   # radial thumb edge runs straight forward along left rail
    l_arm   = [
        Vector((lx - 0.056, ly - 0.076, lz - 0.106)),
        Vector(((lx - 0.056 + left_arm_off[0]) * 0.5, (ly - 0.076 + left_arm_off[1]) * 0.5, (lz - 0.106 + left_arm_off[2]) * 0.5)),
        Vector(left_arm_off),
    ]
    l_curls = [
        (0.68, 0.95, 0.55,  0.01),  # Index curls smoothly up right handguard wall
        (0.74, 1.00, 0.58,  0.00),  # Middle
        (0.78, 1.02, 0.60, -0.01),  # Ring
        (0.84, 1.05, 0.62, -0.02),  # Little
    ]
    # Forward-indexed thumb pressed FLUSH along left tan rail panel (ZERO sticking-up claw!)
    l_thumb = (
        Vector(( 0.06, 0.30, 0.95)),  # tracks forward & up onto left rail cover
        Vector(( 0.96, -0.22, -0.10)), # gentle inward press onto rail surface
        0.030, 0.024, 0.020,
        0.04, 0.06, 0.05,
    )
    _add_anatomical_hand(
        b_lhand, l_wrist, l_fwd, l_dors, l_thb, l_arm,
        l_curls, l_thumb, has_watch=True, scale=0.88,
    )


def add_pistol_two_hand_grip_split(b_rhand, b_lhand, grip_center=(0.0, -0.058, -0.042)):
    """
    Modern thumbs-forward two-handed Desert Eagle grip split cleanly into b_rhand & b_lhand!
    Right hand high into beavertail; left hand canted forward 25 deg wrapping cleanly OVER right fingers.
    """
    gx, gy, gz = grip_center

    # --- RIGHT FIRING HAND (b_rhand) ---
    r_wrist = Vector((gx + 0.028, gy - 0.022, gz - 0.048))
    r_fwd   = Vector((-0.18, 0.20, 0.96)).normalized()
    r_dors  = Vector(( 0.95, 0.22, 0.16)).normalized()
    r_thb   = Vector((-0.16, 0.96, -0.22)).normalized()
    r_arm   = [
        Vector((gx + 0.058, gy - 0.056, gz - 0.115)),
        Vector((gx + 0.102, gy - 0.116, gz - 0.190)),
        Vector((0.145, -0.175, -0.265)),
    ]
    r_curls = [
        (0.24, 0.62, 0.45,  0.01),  # Index tucked on trigger face
        (0.88, 1.04, 0.64,  0.00),  # Middle tightly wrapped on frontstrap
        (0.92, 1.06, 0.66, -0.01),  # Ring
        (0.96, 1.08, 0.68, -0.02),  # Little
    ]
    r_thumb = (
        Vector((-0.34, 0.36, 0.87)),
        Vector((-0.78, -0.50, 0.36)),
        0.033, 0.025, 0.021,
        0.16, 0.24, 0.18,
    )
    _add_anatomical_hand(
        b_rhand, r_wrist, r_fwd, r_dors, r_thb, r_arm,
        r_curls, r_thumb, has_watch=False, scale=0.84,
    )

    # --- LEFT SUPPORT HAND (b_lhand) ---
    # Canted 25 deg forward, palm filling exposed left grip panel, 4 fingers wrapping cleanly OVER right fingers!
    l_wrist = Vector((gx - 0.038, gy - 0.030, gz - 0.040))
    l_fwd   = Vector(( 0.24, 0.14, 0.96)).normalized()
    l_dors  = Vector((-0.95, 0.16, 0.24)).normalized()
    l_thb   = Vector(( 0.12, 0.97, -0.18)).normalized()
    l_arm   = [
        Vector((gx - 0.072, gy - 0.068, gz - 0.108)),
        Vector((gx - 0.112, gy - 0.122, gz - 0.182)),
        Vector((-0.150, -0.175, -0.255)),
    ]
    l_curls = [
        (0.84, 0.96, 0.58,  0.01),  # Index beneath trigger guard
        (0.88, 1.00, 0.60,  0.00),  # Middle tightly stacked over right middle
        (0.92, 1.02, 0.62, -0.01),  # Ring
        (0.96, 1.04, 0.64, -0.02),  # Little
    ]
    # Thumbs-forward left thumb pointing straight along left frame below slide lock!
    l_thumb = (
        Vector(( 0.06, 0.16, 0.98)),
        Vector(( 0.94, -0.30, 0.04)),
        0.034, 0.027, 0.022,
        0.08, 0.12, 0.10,
    )
    _add_anatomical_hand(
        b_lhand, l_wrist, l_fwd, l_dors, l_thb, l_arm,
        l_curls, l_thumb, has_watch=True, scale=0.84,
    )


def build_vm_knife():
    """Sculpted MW2 KA-BAR / SOG tactical combat knife + DEDICATED clenched 5-finger gloved fist & forearm!
    - Zero trigger-finger sticking out: all 4 fingers clenched tightly around grooved rubber handle!
    - Smooth, continuous tapered clip-point steel blade loft (zero blocky staircase tip!).
    - Forearm trails naturally down-right (+X, -Y, -Z Blender -> +X, -Y, +Z camera space) off viewport edge!
    """
    b = SnapMeshBuilder()
    # 1. Contoured grooved rubber grip handle along Y (-0.068 -> +0.050)
    grip_rings = [
        ((0.0, -0.068, 0.0), 0.014, 0.017, (0.0, 0.0, 0.0)),
        ((0.0, -0.036, 0.0), 0.016, 0.020, (0.0, 0.0, 0.0)),
        ((0.0,  0.000, 0.0), 0.017, 0.021, (0.0, 0.0, 0.0)),
        ((0.0,  0.046, 0.0), 0.015, 0.018, (0.0, 0.0, 0.0)),
    ]
    b.add_organic_loft(grip_rings, segs=12, color=COL_POLY, mat_id=MAT_POLYMER, subsurf_levels=1, smooth_deg=78.0)
    for gy in (-0.046, -0.028, -0.010, 0.008, 0.026):
        # Smooth rounded elliptical polymer grip rings (zero sharp box corners protruding past hilt!)
        b.add_cyl((0.0, gy - 0.0020, 0.0), (0.0, gy + 0.0020, 0.0), 0.0168, 0.0168, segs=12, color=COL_KNUCKLE, mat_id=MAT_POLYMER)
    # Heavy steel pommel cap below pinky
    b.add_box((0.0, -0.073, 0.0), (0.0155, 0.006, 0.0185), COL_DARKMET, MAT_METAL, bevel=0.0015, segments=1)
    # Matte tactical crossguard cleanly above index/thumb (+0.054m)
    b.add_box((0.0, 0.054, 0.002), (0.013, 0.0055, 0.038), COL_DARKMET, MAT_METAL, bevel=0.0018, segments=1)

    # 2. Smooth Continuous Tapered Clip-Point Combat Blade (single diamond-section loft, ZERO blocky staircase!)
    # Blade spine along -Z, honed cutting edge sweeping gracefully up +Z to a needle clip-point tip at Y=+0.268!
    ax_x = Vector((1.0, 0.0, 0.0))
    ax_z = Vector((0.0, 0.0, 1.0))
    blade_frames = [
        (Vector((0.0, 0.056,  0.000)), ax_x, ax_z, 0.0042, 0.0200),  # ricasso at crossguard
        (Vector((0.0, 0.110,  0.000)), ax_x, ax_z, 0.0040, 0.0205),  # wide belly
        (Vector((0.0, 0.172,  0.001)), ax_x, ax_z, 0.0036, 0.0200),  # clip-point shoulder
        (Vector((0.0, 0.208,  0.005)), ax_x, ax_z, 0.0028, 0.0148),  # smooth concave clip sweep
        (Vector((0.0, 0.240,  0.009)), ax_x, ax_z, 0.0018, 0.0080),  # razor taper
        (Vector((0.0, 0.268,  0.011)), ax_x, ax_z, 0.0005, 0.0012),  # sharp needle point
    ]
    _add_frame_loft(b, blade_frames, segs=6, color=COL_DARKMET, mat_id=MAT_STEEL, cap_start=True, cap_end=True, subsurf_levels=0, smooth_deg=35.0)
    # Gleaming honed chrome cutting edge bevel along +Z following exact curved belly
    edge_frames = [
        (Vector((0.0, 0.060,  0.0175)), ax_x, ax_z, 0.0014, 0.0045),
        (Vector((0.0, 0.115,  0.0185)), ax_x, ax_z, 0.0014, 0.0045),
        (Vector((0.0, 0.175,  0.0185)), ax_x, ax_z, 0.0013, 0.0042),
        (Vector((0.0, 0.212,  0.0172)), ax_x, ax_z, 0.0010, 0.0034),
        (Vector((0.0, 0.244,  0.0150)), ax_x, ax_z, 0.0007, 0.0022),
        (Vector((0.0, 0.268,  0.0115)), ax_x, ax_z, 0.0003, 0.0008),
    ]
    _add_frame_loft(b, edge_frames, segs=4, color=COL_CHROME, mat_id=MAT_STEEL, cap_start=True, cap_end=True, subsurf_levels=0, smooth_deg=30.0)
    # Blood fuller groove on both flats
    for sx in (-1.0, 1.0):
        b.add_box((sx * 0.0034, 0.126, -0.005), (0.0009, 0.056, 0.0035), COL_GUNMETAL, MAT_METAL)

    # 3. Dedicated Clenched Right Combat Fist + Forearm (ALL 4 fingers tightly curled around rubber handle!)
    k_wrist = Vector((0.021, -0.024, -0.022))
    k_fwd   = Vector((-0.14, 0.22, 0.96)).normalized()
    k_dors  = Vector(( 0.96, 0.24, 0.10)).normalized()
    k_thb   = Vector((-0.18, 0.95, -0.24)).normalized()
    # Forearm extends back-down-right (+X, -Y, -Z Blender -> exits off bottom-right in camera space!)
    k_arm   = [
        Vector((0.044, -0.088, -0.105)),
        Vector((0.072, -0.165, -0.195)),
        Vector((0.110, -0.265, -0.310)),
    ]
    k_curls = [
        (0.88, 1.06, 0.68,  0.01),  # Index CLENCHED tightly under crossguard (ZERO trigger finger!)
        (0.92, 1.08, 0.70,  0.00),  # Middle clenched tight around rubber handle
        (0.95, 1.10, 0.72, -0.01),  # Ring
        (0.98, 1.12, 0.74, -0.02),  # Little
    ]
    k_thumb = (
        Vector((-0.50, 0.45, 0.74)),  # Thumb wraps tightly over index knuckle below crossguard!
        Vector((-0.78, -0.52, 0.34)),
        0.034, 0.026, 0.022,
        0.26, 0.48, 0.32,
    )
    _add_anatomical_hand(
        b, k_wrist, k_fwd, k_dors, k_thb, k_arm,
        k_curls, k_thumb, has_watch=False, scale=0.88,
    )
    return b.export(os.path.join(OUT_DIR, "vm_knife.snapmesh"))


def build_vm_frag():
    """Sculpted M67 fragmentation grenade centered at body origin."""
    b = SnapMeshBuilder()
    c_od = (0.24, 0.29, 0.19)
    # Olive drab steel sphere + equatorial weld seam
    b.add_sphere((0.0, 0.0, 0.0), 0.033, c_od, MAT_METAL, segs=18, rings=12)
    b.add_tube((0.0, -0.003, 0.0), (0.0, 0.003, 0.0), 0.0338, 0.0315, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    # Yellow HE stencil ring
    b.add_tube((0.0, 0.016, 0.0), (0.0, 0.021, 0.0), 0.0285, 0.0265, segs=18, color=COL_BRASS, mat_id=MAT_METAL)
    # Fuse neck + striker housing
    b.add_cyl((0.0, 0.029, 0.0), (0.0, 0.044, 0.0), 0.0115, 0.0105, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_box((0.0, 0.049, 0.003), (0.012, 0.007, 0.014), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)
    # Curved safety spoon lever along +Z side
    b.add_box((0.0, 0.034, 0.024), (0.0065, 0.016, 0.0035), c_od, MAT_METAL, bevel=0.001, segments=1, rot_xyz=(-0.42, 0, 0))
    b.add_box((0.0, 0.002, 0.037), (0.0065, 0.022, 0.0030), c_od, MAT_METAL, bevel=0.001, segments=1, rot_xyz=(0.14, 0, 0))
    # Steel pull-pin ring on left side
    b.add_tube((-0.014, 0.048, -0.004), (-0.018, 0.048, -0.004), 0.0115, 0.0092, segs=14, color=COL_STEEL, mat_id=MAT_STEEL)
    return b.export(os.path.join(OUT_DIR, "vm_frag.snapmesh"))


def build_vm_stun():
    """Sculpted M84 flashbang / stun grenade canister centered at body origin."""
    b = SnapMeshBuilder()
    c_body = (0.28, 0.30, 0.27)
    # Hexagonal steel canister body
    b.add_cyl((0.0, -0.048, 0.0), (0.0, 0.048, 0.0), 0.0225, 0.0225, segs=6, color=c_body, mat_id=MAT_METAL)
    # Recessed dark blast-port bands top & bottom
    for py in (-0.032, 0.032):
        b.add_cyl((0.0, py - 0.007, 0.0), (0.0, py + 0.007, 0.0), 0.0205, 0.0205, segs=12, color=COL_POLY, mat_id=MAT_METAL)
    # Blue tactical identification band + brass/steel endcaps
    b.add_cyl((0.0, -0.006, 0.0), (0.0, 0.006, 0.0), 0.0230, 0.0230, segs=12, color=(0.24, 0.44, 0.72), mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.048, 0.0), (0.0, 0.056, 0.0), 0.019, 0.015, segs=12, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.0, -0.055, 0.0), (0.0, -0.048, 0.0), 0.018, 0.020, segs=12, color=COL_DARKMET, mat_id=MAT_METAL)
    # Fuse head, safety spoon & steel pull-ring
    b.add_box((0.0, 0.062, 0.002), (0.011, 0.007, 0.013), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1)
    b.add_box((0.0, 0.024, 0.027), (0.006, 0.036, 0.0028), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1)
    b.add_tube((-0.014, 0.060, -0.003), (-0.018, 0.060, -0.003), 0.011, 0.0088, segs=14, color=COL_STEEL, mat_id=MAT_STEEL)
    return b.export(os.path.join(OUT_DIR, "vm_stun.snapmesh"))


def _add_eotech_reticle(b, cx, cy, cz, color=(1.0, 0.14, 0.08)):
    """Authentic EOTech EXPS3 65-MOA holographic reticle: razor-tiny 1-MOA center dot + 4 cardinal ticks + thin segmented ring."""
    # Tiny crisp 1-MOA center dot (0.00055m radius instead of giant 0.0014m ball!)
    b.add_sphere((cx, cy, cz), 0.00058, color, MAT_EMISSIVE, segs=10, rings=6)
    # 4 delicate cardinal reticle ticks at N/S/E/W
    ring_r = 0.0080
    tick_t = 0.00034
    tick_l = 0.0017
    b.add_box((cx, cy + ring_r + tick_l * 0.35, cz), (tick_t, tick_l, 0.00035), color, MAT_EMISSIVE)
    b.add_box((cx, cy - ring_r - tick_l * 0.35, cz), (tick_t, tick_l, 0.00035), color, MAT_EMISSIVE)
    b.add_box((cx + ring_r + tick_l * 0.35, cy, cz), (tick_l, tick_t, 0.00035), color, MAT_EMISSIVE)
    b.add_box((cx - ring_r - tick_l * 0.35, cy, cz), (tick_l, tick_t, 0.00035), color, MAT_EMISSIVE)
    # Continuous glowing 65-MOA outer holographic ring (overlapping smooth arc segments, zero dashed gaps!)
    segs = 28
    for i in range(segs):
        a0 = (i - 0.08) * (2.0 * math.pi / segs)
        a1 = (i + 1.08) * (2.0 * math.pi / segs)
        p0 = (cx + math.cos(a0) * ring_r, cy + math.sin(a0) * ring_r, cz)
        p1 = (cx + math.cos(a1) * ring_r, cy + math.sin(a1) * ring_r, cz)
        b.add_cyl(p0, p1, 0.00034, 0.00034, segs=6, color=color, mat_id=MAT_EMISSIVE)



def build_m4_carbine():
    b = SnapMeshBuilder()
    b_mag = SnapMeshBuilder()
    b_bolt = SnapMeshBuilder()
    b_lhand = SnapMeshBuilder()
    b_rhand = SnapMeshBuilder()

    # Upper & Lower receiver + flared magwell
    b.add_box((0.0, 0.014, 0.005), (0.022, 0.023, 0.118), COL_GUNMETAL, MAT_METAL, bevel=0.0048, segments=2)
    b.add_box((0.0, -0.016, -0.006), (0.020, 0.019, 0.098), COL_DARKMET, MAT_METAL, bevel=0.0038, segments=2)
    b.add_box((0.0, -0.034, 0.044), (0.0215, 0.016, 0.035), COL_DARKMET, MAT_METAL, bevel=0.0032, segments=2)
    b.add_box((0.0, -0.048, 0.044), (0.0228, 0.0032, 0.037), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1)
    for zp in (-0.088, 0.084):
        b.add_cyl((-0.0215, -0.006, zp), (0.0215, -0.006, zp), 0.0038, 0.0038, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    for zp in (-0.024, -0.046):
        b.add_cyl((-0.0212, -0.022, zp), (0.0212, -0.022, zp), 0.0022, 0.0022, segs=8, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_cyl((-0.022, -0.016, -0.072), (0.022, -0.016, -0.072), 0.0046, 0.0046, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((-0.0235, -0.016, -0.062), (0.0026, 0.0032, 0.011), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
    b.add_box((-0.0220, -0.006,  0.024), (0.0026, 0.0110, 0.0075), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
    b.add_box(( 0.0220, -0.016,  0.026), (0.0028, 0.0055, 0.0085), COL_STEEL, MAT_METAL, bevel=0.0008, segments=1)

    # Recessed dark ejection port cavity + hinged open dust cover + brass deflector + forward assist (body)
    b.add_box((0.0205, 0.014, 0.028), (0.0022, 0.0095, 0.034), (0.03, 0.032, 0.04), MAT_METAL, bevel=0.0006, segments=1)
    b.add_box((0.0245, 0.000, 0.028), (0.0024, 0.0062, 0.035), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1, rot_xyz=(0.0, 0.0, -0.22))
    b.add_cyl((0.0232, 0.0055, -0.008), (0.0232, 0.0055, 0.064), 0.0016, 0.0016, segs=6, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_box((0.0268, -0.001, 0.028), (0.0020, 0.0025, 0.0040), COL_STEEL, MAT_METAL)
    b.add_box((0.0255, 0.015, -0.016), (0.0075, 0.0085, 0.0095), COL_GUNMETAL, MAT_METAL, bevel=0.0022, segments=1)
    b.add_cyl((0.021, 0.007, -0.036), (0.031, 0.004, -0.066), 0.0068, 0.0076, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.031, 0.004, -0.064), (0.036, 0.003, -0.078), 0.0086, 0.0092, segs=12, color=COL_DARKMET, mat_id=MAT_METAL)

    # ARTICULATED BOLT CARRIER GROUP (b_bolt) + FIXED NON-RECIPROCATING T-CHARGING HANDLE (b)
    b_bolt.add_box((0.0218, 0.014, 0.028), (0.0020, 0.0074, 0.029), COL_STEEL, MAT_STEEL, bevel=0.0008, segments=1)
    b.add_box((0.0, 0.028, -0.115), (0.022, 0.0045, 0.008), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)
    b.add_box((-0.018, 0.028, -0.119), (0.006, 0.0045, 0.004), COL_STEEL, MAT_METAL, bevel=0.001, segments=1)

    # Delta ring + Quad-rail RIS Handguard with grooved tan rail covers
    b.add_cyl((0.0, 0.011, 0.118), (0.0, 0.011, 0.144), 0.026, 0.024, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.011, 0.142), (0.0, 0.011, 0.345), 0.0195, 0.0195, segs=16, color=(0.06, 0.065, 0.07), mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.026, 0.142), (0.0, 0.026, 0.352), 0.0030, 0.0030, segs=8, color=COL_STEEL, mat_id=MAT_STEEL)
    for sx in (-1.0, 1.0):
        b.add_box((sx * 0.0215, 0.011, 0.244), (0.0040, 0.0085, 0.098), COL_DARKMET, MAT_METAL, bevel=0.0012, segments=1)
        for ri in range(12):
            rz_rib = 0.156 + ri * 0.0155
            col_r = COL_TAN if (ri % 2 == 0) else (0.54, 0.46, 0.34)
            b.add_box((sx * 0.0262, 0.011, rz_rib), (0.0042, 0.0115, 0.0056), col_r, MAT_POLYMER, bevel=0.0014, segments=1)
        b.add_box((sx * 0.0175, 0.0255, 0.244), (0.0032, 0.0035, 0.096), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
        b.add_box((sx * 0.0175, -0.0035, 0.244), (0.0032, 0.0035, 0.096), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
        for vi in range(7):
            vz = 0.166 + vi * 0.0255
            b.add_box((sx * 0.0195, 0.024, vz), (0.0018, 0.0038, 0.0075), (0.04, 0.045, 0.05), MAT_METAL)
            b.add_box((sx * 0.0195, -0.002, vz), (0.0018, 0.0038, 0.0075), (0.04, 0.045, 0.05), MAT_METAL)
    b.add_box((0.0, -0.0105, 0.244), (0.0085, 0.0040, 0.098), COL_DARKMET, MAT_METAL, bevel=0.0012, segments=1)
    for ri in range(12):
        rz_rib = 0.156 + ri * 0.0155
        b.add_box((0.0, -0.0152, rz_rib), (0.0115, 0.0040, 0.0056), COL_TAN_DARK, MAT_POLYMER, bevel=0.0014, segments=1)
    b.add_cyl((0.0, 0.011, 0.340), (0.0, 0.011, 0.350), 0.0245, 0.0235, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    add_picatinny_rail(b, 0.0, 0.039, -0.105, 0.340, width=0.014, step=0.013, color=COL_GUNMETAL)

    # Free-floating barrel + low-profile railed gas block + folded BUIS (clear EOTech window like MW2!) + A2 flash hider
    b.add_cyl((0.0, 0.011, 0.340), (0.0, 0.011, 0.515), 0.011, 0.0095, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((0.0, 0.022, 0.374), (0.0095, 0.0155, 0.022), COL_DARKMET, MAT_METAL, bevel=0.0016, segments=1)
    b.add_box((0.0, 0.042, 0.366), (0.0082, 0.0052, 0.016), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1)
    b.add_box((0.0, 0.047, 0.378), (0.0068, 0.0026, 0.006), COL_STEEL, MAT_METAL, bevel=0.0006, segments=1)
    b.add_tube((0.0, 0.011, 0.512), (0.0, 0.011, 0.562), 0.0135, 0.0075, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)

    # ARTICULATED CURVED STANAG 30-RD MAGAZINE + VISIBLE TOP 5.56 BRASS ROUNDS (b_mag)
    b_mag.add_box((0.0, -0.064, 0.044), (0.013, 0.026, 0.029), COL_TAN_DARK, MAT_METAL, bevel=0.0025, segments=2, rot_xyz=(0.06, 0.0, 0.0))
    b_mag.add_box((0.0, -0.108, 0.052), (0.013, 0.026, 0.029), COL_TAN_DARK, MAT_METAL, bevel=0.0025, segments=2, rot_xyz=(0.18, 0.0, 0.0))
    b_mag.add_box((0.0, -0.146, 0.064), (0.014, 0.014, 0.031), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1, rot_xyz=(0.24, 0.0, 0.0))
    # Feed lip + brass 5.56 cartridge visible during tactical reload pull!
    b_mag.add_cyl((-0.003, -0.036, 0.022), (-0.003, -0.036, 0.060), 0.0044, 0.0040, segs=8, color=COL_BRASS, mat_id=MAT_STEEL)
    b_mag.add_cyl((-0.003, -0.036, 0.058), (-0.003, -0.036, 0.071), 0.0034, 0.0008, segs=8, color=COL_COPPER, mat_id=MAT_STEEL)

    # Pistol grip + trigger + buffer tube + SOPMOD Crane stock
    b.add_box((0.0, -0.066, -0.076), (0.015, 0.046, 0.021), COL_POLY, MAT_POLYMER, bevel=0.005, segments=2, rot_xyz=(-0.32, 0.0, 0.0))
    b.add_box((0.0, -0.046, -0.024), (0.006, 0.003, 0.032), COL_DARKMET, MAT_METAL, bevel=0.001, segments=1)
    b.add_box((0.0, -0.031, -0.032), (0.003, 0.012, 0.004), COL_STEEL, MAT_STEEL, rot_xyz=(0.25, 0.0, 0.0))
    b.add_cyl((0.0, 0.010, -0.112), (0.0, 0.010, -0.295), 0.016, 0.016, segs=16, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((0.0, 0.004, -0.235), (0.024, 0.024, 0.072), COL_TAN, MAT_POLYMER, bevel=0.006, segments=2)
    b.add_prism_strip([(0.026, -0.172), (-0.010, -0.172), (-0.065, -0.298), (0.026, -0.298)], 0.015, COL_POLY, MAT_POLYMER, bevel=0.004)
    b.add_box((0.0, -0.020, -0.304), (0.018, 0.046, 0.010), COL_DARKMET, MAT_POLYMER, bevel=0.003, segments=1)

    # --- SLEEK PRECISION EOTECH EXPS3 REFLEX OPTIC (exact optical center y=0.086, z=-0.015) ---
    b.add_box((0.0, 0.049, -0.008), (0.0175, 0.0062, 0.042), COL_DARKMET, MAT_METAL, bevel=0.0020, segments=2)
    b.add_cyl((-0.0155, 0.056, 0.022), (0.0155, 0.056, 0.022), 0.0092, 0.0092, segs=14, color=COL_POLY, mat_id=MAT_POLYMER)
    b.add_cyl((0.0145, 0.056, 0.022), (0.0195, 0.056, 0.022), 0.0082, 0.0082, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_box((-0.0200, 0.049, -0.016), (0.0028, 0.0040, 0.016), COL_STEEL, MAT_METAL, bevel=0.0010, segments=1)
    # Watertight continuous precision U-arch aluminum protective hood + solid corner seals (ZERO corner sky slits!)
    hood_pts = [
        (-0.0204, 0.0585), (-0.0204, 0.0955), (-0.0188, 0.1008),
        (-0.0142, 0.1044), (-0.0095, 0.1054), ( 0.0095, 0.1054),
        ( 0.0142, 0.1044), ( 0.0188, 0.1008), ( 0.0204, 0.0955),
        ( 0.0204, 0.0585),
    ]
    for hi in range(len(hood_pts) - 1):
        x0, y0 = hood_pts[hi]
        x1, y1 = hood_pts[hi + 1]
        mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
        dx, dy = x1 - x0, y1 - y0
        seg_l = math.hypot(dx, dy) * 0.5 + 0.0016
        ang = math.atan2(dy, dx)
        b.add_box((mx, my, -0.015), (seg_l, 0.0019, 0.024), COL_GUNMETAL, MAT_METAL, bevel=0.0005, segments=1, rot_xyz=(0.0, 0.0, ang))
    b.add_box((0.0, 0.0585, -0.015), (0.0214, 0.0028, 0.025), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1)
    # Watertight recessed dark inner optical window bezel following exact same U-arch curve
    bez_pts = [
        (-0.0182, 0.0605), (-0.0182, 0.0945), (-0.0166, 0.0992),
        (-0.0124, 0.1022), (-0.0085, 0.1032), ( 0.0085, 0.1032),
        ( 0.0124, 0.1022), ( 0.0166, 0.0992), ( 0.0182, 0.0945),
        ( 0.0182, 0.0605),
    ]
    for hi in range(len(bez_pts) - 1):
        x0, y0 = bez_pts[hi]
        x1, y1 = bez_pts[hi + 1]
        mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
        dx, dy = x1 - x0, y1 - y0
        seg_l = math.hypot(dx, dy) * 0.5 + 0.0016
        ang = math.atan2(dy, dx)
        b.add_box((mx, my, -0.015), (seg_l, 0.0016, 0.016), COL_DARKMET, MAT_POLYMER, bevel=0.0003, segments=1, rot_xyz=(0.0, 0.0, ang))
    b.add_box((0.0, 0.0612, -0.015), (0.0190, 0.0014, 0.016), COL_DARKMET, MAT_POLYMER, bevel=0.0003, segments=1)
    # Rear brightness buttons + right turrets
    b.add_box((-0.006, 0.056, -0.039), (0.0038, 0.0032, 0.0018), COL_POLY, MAT_POLYMER)
    b.add_box(( 0.006, 0.056, -0.039), (0.0038, 0.0032, 0.0018), COL_POLY, MAT_POLYMER)
    b.add_cyl((0.020, 0.072, -0.011), (0.0245, 0.072, -0.011), 0.0036, 0.0036, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.020, 0.064, -0.021), (0.0245, 0.064, -0.021), 0.0036, 0.0036, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
    # Authentic EOTech 65-MOA holographic reticle
    _add_eotech_reticle(b, 0.0, 0.086, -0.015)

    add_tactical_hands_split(b_rhand, b_lhand, r_grip=(0.0, -0.068, -0.078), l_grip=(-0.004, -0.010, 0.215))
    return _export_articulated("m4_carbine", b, b_mag, b_bolt, b_lhand, b_rhand)


def build_interceptor_408():
    b = SnapMeshBuilder()
    b_mag = SnapMeshBuilder()
    b_bolt = SnapMeshBuilder()
    b_lhand = SnapMeshBuilder()
    b_rhand = SnapMeshBuilder()

    # Desert-tan angular monolithic sniper chassis & tubular forend
    b.add_box((0.0, 0.006, 0.020), (0.026, 0.030, 0.175), COL_TAN, MAT_POLYMER, bevel=0.005, segments=2)
    b.add_box((0.0, -0.012, 0.035), (0.024, 0.018, 0.155), COL_TAN_DARK, MAT_POLYMER, bevel=0.004, segments=2)
    b.add_cyl((0.0, 0.014, 0.190), (0.0, 0.014, 0.340), 0.024, 0.020, segs=14, color=COL_TAN, mat_id=MAT_POLYMER)
    add_picatinny_rail(b, 0.0, 0.039, -0.130, 0.220, width=0.015, step=0.014, color=COL_DARKMET)
    # Recessed dark bolt raceway cavity inside receiver
    b.add_box((0.012, 0.018, -0.025), (0.014, 0.013, 0.072), (0.03, 0.032, 0.038), MAT_METAL)

    # ARTICULATED STAINLESS BOLT BODY + SWEPT BOLT HANDLE + TACTICAL KNOB (b_bolt)
    b_bolt.add_cyl((0.0, 0.018, -0.095), (0.0, 0.018, 0.045), 0.013, 0.013, segs=14, color=COL_STEEL, mat_id=MAT_STEEL)
    b_bolt.add_cyl((0.018, 0.016, -0.072), (0.056, 0.006, -0.084), 0.0055, 0.005, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b_bolt.add_sphere((0.062, 0.003, -0.086), 0.011, COL_DARKMET, MAT_METAL, segs=12, rings=8)

    # Heavy Fluted Barrel + Oversized Slotted Muzzle Brake
    b.add_cyl((0.0, 0.016, 0.320), (0.0, 0.016, 0.680), 0.016, 0.0135, segs=20, color=COL_DARKMET, mat_id=MAT_METAL)
    for fi in range(6):
        ang = fi * math.pi / 3.0
        fx, fy = math.cos(ang) * 0.0145, 0.016 + math.sin(ang) * 0.0145
        b.add_cyl((fx, fy, 0.350), (fx * 0.88, 0.016 + math.sin(ang) * 0.0128, 0.640), 0.0024, 0.0020, segs=6, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_box((0.0, 0.016, 0.718), (0.022, 0.017, 0.044), COL_DARKMET, MAT_METAL, bevel=0.0035, segments=2)
    b.add_tube((0.0, 0.016, 0.752), (0.0, 0.016, 0.768), 0.013, 0.008, segs=14, color=COL_DARKMET, mat_id=MAT_METAL)

    # ARTICULATED HEAVY .408 BOX MAGAZINE + TOP .408 BRASS CARTRIDGE (b_mag)
    b_mag.add_box((0.0, -0.056, 0.048), (0.017, 0.044, 0.044), COL_DARKMET, MAT_METAL, bevel=0.003, segments=2)
    b_mag.add_box((0.0, -0.098, 0.048), (0.019, 0.006, 0.047), COL_GUNMETAL, MAT_METAL, bevel=0.0018, segments=1)
    b_mag.add_cyl((0.0, -0.011, 0.010), (0.0, -0.011, 0.068), 0.0064, 0.0056, segs=10, color=COL_BRASS, mat_id=MAT_STEEL)
    b_mag.add_cyl((0.0, -0.011, 0.066), (0.0, -0.011, 0.090), 0.0052, 0.0010, segs=10, color=COL_COPPER, mat_id=MAT_STEEL)

    # Pistol grip + sliding stock rails + bipod + variable sniper scope (body)
    b.add_box((0.0, -0.068, -0.092), (0.016, 0.046, 0.022), COL_POLY, MAT_POLYMER, bevel=0.005, segments=2, rot_xyz=(-0.30, 0.0, 0.0))
    b.add_box((0.0, -0.046, -0.042), (0.006, 0.003, 0.036), COL_DARKMET, MAT_METAL, bevel=0.001, segments=1)
    b.add_cyl((-0.018, 0.014, -0.150), (-0.018, 0.014, -0.340), 0.0065, 0.0065, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_cyl(( 0.018, 0.014, -0.150), ( 0.018, 0.014, -0.340), 0.0065, 0.0065, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_box((0.0, 0.032, -0.245), (0.022, 0.012, 0.055), COL_POLY, MAT_POLYMER, bevel=0.004, segments=2)
    b.add_box((0.0, -0.012, -0.345), (0.022, 0.054, 0.014), COL_DARKMET, MAT_POLYMER, bevel=0.004, segments=2)
    # Integrated under-handguard bipod mounting block & swivel hinge collar at z=0.300
    b.add_box((0.0, -0.018, 0.302), (0.024, 0.014, 0.018), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1)
    b.add_cyl((-0.030, -0.026, 0.302), (0.030, -0.026, 0.302), 0.0075, 0.0075, segs=10, color=COL_GUNMETAL, mat_id=MAT_METAL)
    for side in (-1.0, 1.0):
        # Mounted forward of left support hand (z=0.300..0.525, y=-0.026) so left thumb NEVER clips bipod!
        b.add_cyl((side * 0.027, -0.026, 0.300), (side * 0.027, -0.028, 0.520), 0.0065, 0.006, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
        b.add_cyl((side * 0.027, -0.028, 0.515), (side * 0.027, -0.028, 0.538), 0.010, 0.009, segs=10, color=COL_POLY, mat_id=MAT_POLYMER)
    for zr in (-0.025, 0.095):
        b.add_box((0.0, 0.056, zr), (0.017, 0.016, 0.012), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1)
        b.add_tube((0.0, 0.084, zr - 0.011), (0.0, 0.084, zr + 0.011), 0.021, 0.0155, segs=18, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.084, -0.095), (0.0, 0.084, 0.165), 0.016, 0.016, segs=22, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.084, -0.155), (0.0, 0.084, -0.092), 0.023, 0.018, segs=22, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.084, -0.092), (0.0, 0.084, -0.072), 0.022, 0.017, segs=20, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.084, 0.160), (0.0, 0.084, 0.215), 0.016, 0.028, segs=22, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.084, 0.212), (0.0, 0.084, 0.278), 0.0285, 0.0245, segs=22, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.098, 0.035), (0.0, 0.118, 0.035), 0.0105, 0.0105, segs=14, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.014, 0.084, 0.035), (0.034, 0.084, 0.035), 0.0095, 0.0095, segs=14, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((-0.014, 0.084, 0.035), (-0.032, 0.084, 0.035), 0.009, 0.009, segs=14, color=COL_GUNMETAL, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.084, -0.140), (0.0, 0.084, -0.136), 0.0175, 0.0175, segs=18, color=COL_LENS, mat_id=MAT_GLASS)

    add_tactical_hands_split(b_rhand, b_lhand, r_grip=(0.0, -0.068, -0.092), l_grip=(-0.004, -0.016, 0.235))
    return _export_articulated("interceptor_408", b, b_mag, b_bolt, b_lhand, b_rhand)


def build_ump45_smg():
    b = SnapMeshBuilder()
    b_mag = SnapMeshBuilder()
    b_bolt = SnapMeshBuilder()
    b_lhand = SnapMeshBuilder()
    b_rhand = SnapMeshBuilder()

    # Monolithic UMP-45 upper/lower receiver & ventilated forend
    b.add_box((0.0, 0.014, -0.042), (0.0225, 0.027, 0.108), COL_POLY, MAT_POLYMER, bevel=0.0050, segments=2)
    for sx in (-1.0, 1.0):
        b.add_box((sx * 0.0185, 0.034, 0.010), (0.0055, 0.0075, 0.158), COL_POLY, MAT_POLYMER, bevel=0.0022, segments=1, rot_xyz=(0.0, 0.0, -sx * 0.42))
    b.add_box((0.0, -0.017, -0.028), (0.0195, 0.016, 0.096), COL_DARKMET, MAT_POLYMER, bevel=0.0038, segments=2)
    b.add_box((0.0, -0.028,  0.046), (0.0205, 0.016, 0.026), COL_POLY, MAT_POLYMER, bevel=0.0032, segments=2)
    b.add_cyl((-0.022, -0.004, -0.105), (0.022, -0.004, -0.105), 0.0036, 0.0036, segs=10, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_cyl((-0.022, -0.004,  0.022), (0.022, -0.004,  0.022), 0.0036, 0.0036, segs=10, color=COL_STEEL, mat_id=MAT_METAL)

    b.add_box((0.0, 0.012, 0.118), (0.0165, 0.022, 0.054), (0.04, 0.045, 0.05), MAT_METAL, bevel=0.0020, segments=1)
    b.add_box((0.0, 0.032, 0.118), (0.0222, 0.0085, 0.055), COL_POLY, MAT_POLYMER, bevel=0.0030, segments=2)
    b.add_box((0.0, -0.007, 0.118), (0.0220, 0.0080, 0.055), COL_POLY, MAT_POLYMER, bevel=0.0030, segments=2)
    for ri in range(6):
        zr = 0.068 + ri * 0.020
        b.add_box((-0.0205, 0.0125, zr), (0.0035, 0.0165, 0.0046), COL_POLY, MAT_POLYMER, bevel=0.0012, segments=1)
        b.add_box(( 0.0205, 0.0125, zr), (0.0035, 0.0165, 0.0046), COL_POLY, MAT_POLYMER, bevel=0.0012, segments=1)
    for sx in (-1.0, 1.0):
        b.add_box((sx * 0.0238, -0.004, 0.118), (0.0028, 0.0055, 0.046), COL_DARKMET, MAT_METAL, bevel=0.0010, segments=1)

    # Ejection port recess (body) + ARTICULATED BOLT & LEFT HK CHARGING HANDLE (b_bolt)
    b.add_box((0.0212, 0.016, 0.015), (0.0022, 0.010, 0.028), (0.03, 0.035, 0.04), MAT_METAL)
    b_bolt.add_box((0.0224, 0.016, 0.015), (0.0020, 0.0082, 0.024), COL_STEEL, MAT_STEEL, bevel=0.001, segments=1)
    b_bolt.add_cyl((-0.022, 0.026, 0.125), (-0.046, 0.026, 0.116), 0.0050, 0.0058, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)

    # Heavy shrouded .45 ACP barrel
    b.add_cyl((0.0, 0.004, 0.162), (0.0, 0.004, 0.258), 0.0125, 0.012, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_tube((0.0, 0.004, 0.246), (0.0, 0.004, 0.268), 0.0145, 0.008, segs=16, color=COL_GUNMETAL, mat_id=MAT_METAL)

    # ARTICULATED LONG STRAIGHT .45 ACP STICK MAGAZINE + TOP BRASS ROUND (b_mag)
    b_mag.add_box((0.0, -0.096, 0.046), (0.014, 0.088, 0.019), COL_POLY, MAT_POLYMER, bevel=0.0032, segments=2)
    for my in (-0.058, -0.086, -0.114, -0.142):
        b_mag.add_box((0.0, my, 0.046), (0.0148, 0.004, 0.016), COL_DARKMET, MAT_POLYMER)
    b_mag.add_box((0.0, -0.184, 0.046), (0.0165, 0.0085, 0.0225), COL_DARKMET, MAT_METAL, bevel=0.002, segments=1)
    b_mag.add_cyl((0.0, -0.007, 0.032), (0.0, -0.007, 0.055), 0.0056, 0.0056, segs=8, color=COL_BRASS, mat_id=MAT_STEEL)
    b_mag.add_sphere((0.0, -0.007, 0.057), 0.0052, COL_COPPER, MAT_STEEL, segs=8, rings=6)

    # Grip + selector + trigger + folding stock
    b.add_box((0.0, -0.066, -0.072), (0.0155, 0.046, 0.021), COL_POLY, MAT_POLYMER, bevel=0.0055, segments=2, rot_xyz=(-0.28, 0.0, 0.0))
    b.add_box((0.0, -0.068, -0.073), (0.0170, 0.036, 0.015), COL_DARKMET, MAT_POLYMER, bevel=0.0030, segments=1, rot_xyz=(-0.28, 0.0, 0.0))
    for fi in range(3):
        b.add_cyl((-0.011, -0.048 - fi * 0.017, -0.048 - fi * 0.005), (0.011, -0.048 - fi * 0.017, -0.048 - fi * 0.005), 0.0052, 0.0052, segs=8, color=COL_POLY, mat_id=MAT_POLYMER)
    b.add_box((-0.021, -0.016, -0.064), (0.003, 0.0036, 0.012), COL_GUNMETAL, MAT_METAL, bevel=0.0008, segments=1)
    b.add_box((0.0, -0.048, -0.020), (0.006, 0.0032, 0.032), COL_POLY, MAT_POLYMER, bevel=0.0012, segments=1)
    b.add_box((0.0, -0.032, -0.026), (0.003, 0.012, 0.0038), COL_STEEL, MAT_METAL, rot_xyz=(0.24, 0.0, 0.0))
    b.add_cyl((-0.022, 0.002, -0.150), (-0.022, 0.028, -0.150), 0.0065, 0.0065, segs=10, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_box((0.0, 0.022, -0.228), (0.010, 0.008, 0.082), COL_POLY, MAT_POLYMER, bevel=0.002, segments=1)
    b.add_box((0.0, -0.022, -0.228), (0.010, 0.008, 0.082), COL_POLY, MAT_POLYMER, bevel=0.002, segments=1, rot_xyz=(0.14, 0.0, 0.0))
    b.add_box((0.0, -0.008, -0.312), (0.016, 0.048, 0.012), COL_DARKMET, MAT_POLYMER, bevel=0.003, segments=2)

    # Top rail + sleek open-aperture reflex optic with razor-sharp emerald dot (exact optical center y=0.070!)
    add_picatinny_rail(b, 0.0, 0.044, -0.125, 0.140, width=0.014, step=0.013, color=COL_DARKMET)
    b.add_box((0.0, 0.0515, -0.018), (0.0165, 0.0052, 0.030), COL_DARKMET, MAT_METAL, bevel=0.0018, segments=2)
    b.add_cyl((-0.0175, 0.0515, -0.022), (-0.0225, 0.0515, -0.022), 0.0038, 0.0038, segs=8, color=COL_STEEL, mat_id=MAT_METAL)
    b.add_box((-0.0166, 0.0680, -0.018), (0.0015, 0.0115, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0007, segments=2)
    b.add_box(( 0.0166, 0.0680, -0.018), (0.0015, 0.0115, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0007, segments=2)
    b.add_box((-0.0138, 0.0812, -0.018), (0.0015, 0.0050, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0007, segments=2, rot_xyz=(0.0, 0.0, -0.785))
    b.add_box(( 0.0138, 0.0812, -0.018), (0.0015, 0.0050, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0007, segments=2, rot_xyz=(0.0, 0.0,  0.785))
    b.add_box(( 0.0000, 0.0846, -0.018), (0.0110, 0.0015, 0.018), COL_GUNMETAL, MAT_METAL, bevel=0.0007, segments=2)
    b.add_box(( 0.0000, 0.0575, -0.018), (0.0160, 0.0018, 0.018), COL_DARKMET,  MAT_POLYMER, bevel=0.0006, segments=1)
    # Razor-sharp tiny emerald dot + 2 subtle horizontal lead stadia ticks
    b.add_sphere((0.0, 0.070, -0.018), 0.00056, (0.18, 1.0, 0.44), MAT_EMISSIVE, segs=10, rings=6)
    b.add_box((-0.0058, 0.070, -0.018), (0.0015, 0.00028, 0.0003), (0.16, 0.92, 0.40), MAT_EMISSIVE)
    b.add_box(( 0.0058, 0.070, -0.018), (0.0015, 0.00028, 0.0003), (0.16, 0.92, 0.40), MAT_EMISSIVE)
    b.add_box((0.0, 0.050, -0.118), (0.013, 0.005, 0.012), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)
    b.add_box((0.0, 0.050,  0.132), (0.011, 0.005, 0.010), COL_GUNMETAL, MAT_METAL, bevel=0.0015, segments=1)

    add_tactical_hands_split(b_rhand, b_lhand, r_grip=(0.0, -0.068, -0.074), l_grip=(-0.004, -0.006, 0.118), left_arm_off=(-0.12, -0.16, -0.06))
    return _export_articulated("ump45_smg", b, b_mag, b_bolt, b_lhand, b_rhand)


def build_deagle_sidearm():
    """Desert Eagle .50 AE with full reciprocating stainless slide (b_bolt) & angled .50 AE magazine (b_mag)."""
    b = SnapMeshBuilder()
    b_mag = SnapMeshBuilder()
    b_bolt = SnapMeshBuilder()
    b_lhand = SnapMeshBuilder()
    b_rhand = SnapMeshBuilder()

    # 1. ARTICULATED RECIPROCATING BRUSHED STAINLESS SLIDE + REAR NOVAK SIGHTS (b_bolt!)
    b_bolt.add_box((0.0, 0.036, -0.0005), (0.0186, 0.016, 0.0275), COL_CHROME, MAT_STEEL, bevel=0.0024, segments=2)
    b_bolt.add_box((0.0, 0.036, -0.0860), (0.0186, 0.016, 0.0032), COL_CHROME, MAT_STEEL, bevel=0.0016, segments=1)
    b_bolt.add_box((0.0, 0.036, -0.0555), (0.0173, 0.0156, 0.0295), COL_CHROME, MAT_STEEL, bevel=0.0020, segments=1)
    b_bolt.add_box((0.0, 0.055, -0.031), (0.0132, 0.0065, 0.057), COL_CHROME, MAT_STEEL, bevel=0.0022, segments=2)
    for sx in (-1.0, 1.0):
        b_bolt.add_box((sx * 0.0156, 0.0535, -0.031), (0.0036, 0.0068, 0.056), COL_CHROME, MAT_STEEL, bevel=0.0014, segments=1, rot_xyz=(0.0, 0.0, -sx * 0.68))
    b_bolt.add_box((0.0, 0.041, -0.089), (0.0068, 0.012, 0.0018), COL_DARKMET, MAT_METAL, bevel=0.0005, segments=1)
    b_bolt.add_box((0.0182, 0.044, 0.010), (0.0006, 0.0036, 0.015), COL_GUNMETAL, MAT_METAL)
    b_bolt.add_box((-0.0152, 0.034, 0.068), (0.0044, 0.014, 0.046), COL_CHROME, MAT_STEEL, bevel=0.0018, segments=1)
    b_bolt.add_box(( 0.0152, 0.034, 0.068), (0.0044, 0.014, 0.046), COL_CHROME, MAT_STEEL, bevel=0.0018, segments=1)
    for si in range(9):
        zs = -0.079 + si * 0.0056
        for sx in (-1.0, 1.0):
            b_bolt.add_box((sx * 0.0179, 0.0365, zs + 0.0028), (0.0007, 0.0130, 0.0016), COL_CHROME, MAT_STEEL, rot_xyz=(0.18, 0.0, 0.0))
            b_bolt.add_box((sx * 0.0176, 0.0365, zs), (0.00045, 0.0128, 0.0011), COL_DARKMET, MAT_METAL, rot_xyz=(0.18, 0.0, 0.0))
    for side in (-1.0, 1.0):
        b_bolt.add_box(
            (side * 0.0196, 0.0355, -0.0685),
            (0.0020, 0.0046, 0.0135),
            COL_DARKMET, MAT_METAL,
            bevel=0.0009, segments=1,
            rot_xyz=(0.10, -side * 0.08, 0.0),
        )
    # Rear Novak combat sights ride on reciprocating slide
    b_bolt.add_box((0.0, 0.0625, -0.070), (0.0108, 0.0022, 0.0092), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1)
    b_bolt.add_box((-0.0064, 0.0672, -0.073), (0.0029, 0.0036, 0.0056), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1, rot_xyz=(-0.20, 0.0, 0.0))
    b_bolt.add_box(( 0.0064, 0.0672, -0.073), (0.0029, 0.0036, 0.0056), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1, rot_xyz=(-0.20, 0.0, 0.0))
    b_bolt.add_sphere((-0.0062, 0.0692, -0.0780), 0.0009, (0.16, 1.0, 0.36), MAT_EMISSIVE, segs=6, rings=4)
    b_bolt.add_sphere(( 0.0062, 0.0692, -0.0780), 0.0009, (0.16, 1.0, 0.36), MAT_EMISSIVE, segs=6, rings=4)

    # 2. FIXED TRIANGULAR BARREL SHROUD + CHAMBER BREECH BLOCK (b_body)
    b.add_box((0.002, 0.036, 0.044), (0.011, 0.011, 0.025), COL_DARKMET, MAT_METAL, bevel=0.0015, segments=1)
    b.add_box((0.0, 0.034, 0.130), (0.0156, 0.0135, 0.088), COL_CHROME, MAT_STEEL, bevel=0.0032, segments=2)
    b.add_box((0.0, 0.0535, 0.128), (0.0098, 0.0068, 0.087), COL_CHROME, MAT_STEEL, bevel=0.0020, segments=2)
    for sx in (-1.0, 1.0):
        b.add_box((sx * 0.0128, 0.0455, 0.130), (0.0042, 0.0095, 0.086), COL_CHROME, MAT_STEEL, bevel=0.0018, segments=2, rot_xyz=(0.0, 0.0, -sx * 0.56))
        b.add_box((sx * 0.0142, 0.0462, 0.140), (0.0018, 0.0032, 0.062), COL_GUNMETAL, MAT_METAL, bevel=0.0006, segments=1, rot_xyz=(0.0, 0.0, -sx * 0.56))
    for zv in (0.082, 0.124, 0.166):
        b.add_box((0.0, 0.0598, zv), (0.0104, 0.0022, 0.0068), COL_DARKMET, MAT_METAL, bevel=0.0005, segments=1)
    b.add_tube((0.0, 0.039, 0.205), (0.0, 0.039, 0.224), 0.0120, 0.0064, segs=18, color=COL_DARKMET, mat_id=MAT_METAL)
    b.add_cyl((0.0, 0.019, 0.195), (0.0, 0.019, 0.219), 0.0072, 0.0068, segs=12, color=COL_GUNMETAL, mat_id=MAT_METAL)
    # Fixed front tritium sight blade
    b.add_prism_strip([(0.058, 0.194), (0.058, 0.214), (0.073, 0.200), (0.073, 0.194)], 0.0024, COL_DARKMET, MAT_METAL, bevel=0.0006)
    b.add_sphere((0.0, 0.070, 0.1932), 0.0010, (0.18, 1.0, 0.38), MAT_EMISSIVE, segs=6, rings=4)

    # 3. LOWER FRAME, TRIGGER GUARD, BEAVER-TAIL, HAMMER & WRAPAROUND GRIP (b_body)
    b.add_box((0.0, 0.014, 0.068), (0.0162, 0.011, 0.144), COL_GUNMETAL, MAT_METAL, bevel=0.0028, segments=2)
    b.add_prism_strip([(0.022, -0.072), (0.022, -0.104), (0.011, -0.098), (0.008, -0.068)], 0.013, COL_GUNMETAL, MAT_METAL, bevel=0.0022)
    b.add_prism_strip([(0.022, -0.083), (0.035, -0.088), (0.040, -0.095), (0.035, -0.101), (0.023, -0.097), (0.017, -0.090)], 0.0034, COL_DARKMET, MAT_METAL, bevel=0.0011, smooth_deg=55.0)
    b.add_tube((-0.0034, 0.0365, -0.0975), (0.0034, 0.0365, -0.0975), 0.0066, 0.0035, segs=8, color=COL_DARKMET, mat_id=MAT_METAL, smooth_deg=65.0)
    b.add_box((0.0, -0.025, 0.016), (0.0065, 0.0032, 0.032), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1)
    b.add_box((0.0, -0.006, 0.046), (0.0065, 0.021, 0.0038), COL_GUNMETAL, MAT_METAL, bevel=0.0012, segments=1, rot_xyz=(-0.16, 0.0, 0.0))
    b.add_box((0.0, -0.005, 0.012), (0.0032, 0.014, 0.0036), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1, rot_xyz=(0.28, 0.0, 0.0))
    b.add_box((-0.0175, 0.019, 0.010), (0.0022, 0.0040, 0.024), COL_DARKMET, MAT_METAL, bevel=0.0008, segments=1)
    b.add_box((0.0, -0.056, -0.042), (0.0155, 0.056, 0.026), COL_GUNMETAL, MAT_METAL, bevel=0.0035, segments=2, rot_xyz=(-0.26, 0.0, 0.0))
    b.add_box((0.0, -0.058, -0.045), (0.0188, 0.050, 0.025), COL_POLY, MAT_POLYMER, bevel=0.0055, segments=2, rot_xyz=(-0.26, 0.0, 0.0))

    # 4. ARTICULATED .50 AE MAGAZINE + CHROME FLOORPLATE + BRASS TOP CARTRIDGE (b_mag)
    b_mag.add_box((0.0, -0.062, -0.044), (0.0112, 0.050, 0.020), COL_DARKMET, MAT_METAL, bevel=0.0020, segments=1, rot_xyz=(-0.26, 0.0, 0.0))
    b_mag.add_box((0.0, -0.114, -0.057), (0.0175, 0.0085, 0.030), COL_CHROME, MAT_STEEL, bevel=0.0022, segments=1, rot_xyz=(-0.26, 0.0, 0.0))
    b_mag.add_cyl((0.0, -0.010, -0.048), (0.0, -0.010, -0.020), 0.0062, 0.0062, segs=8, color=COL_BRASS, mat_id=MAT_STEEL)
    b_mag.add_sphere((0.0, -0.010, -0.018), 0.0058, COL_COPPER, MAT_STEEL, segs=8, rings=6)

    add_pistol_two_hand_grip_split(b_rhand, b_lhand, grip_center=(0.0, -0.058, -0.042))
    return _export_articulated("deagle_sidearm", b, b_mag, b_bolt, b_lhand, b_rhand)


if __name__ == "__main__":
    build_m4_carbine()
    build_interceptor_408()
    build_ump45_smg()
    build_deagle_sidearm()
    build_vm_knife()
    build_vm_frag()
    build_vm_stun()
    print("[SnapMesh] All 4 articulated 5-part weapon viewmodels + 3 action props built successfully!")

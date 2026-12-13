"""
Wave 12 / V7 Ground-Up Inch-by-Inch 1:1 MW2 Terminal (mp_terminal) — "Concourse" (map_id = 1)
Rebuilt from scratch directly against verified 1:1 CAD slices (3dw_terminal_planes.glb),
18 official MW2/MW3/CoDO room photographs, official MW2 overhead layout, and 289 mp_terminal waypoints.

Exact Metric Coordinate System:
  - Playable Footprint: X = [-59.0 .. +61.5] (120.5m W->E), Z = [-44.5 .. +45.0] (89.5m N->S)
  - Vertical Elevations (true MW2 scale):
      Y_TARMAC       =  0.00m  (Apron, Lower Lounge, Gate 7, Red Top 1F)
      Y_UPPER        =  3.66m  (Security, Atrium, Gift Shop, Bookstore, Burger Town, Upper Lounge, Glass Hallway, Jetbridge, Red Top 2F)
      Y_PLANE        =  4.00m  (Boeing 727 hollow cabin floor)
      Y_REDTOP_ROOF  =  6.70m  (Red Top roof deck + giant white storage tank 8.05..11.0m)
      Y_CONC_CEIL    =  9.90m  (6.24m tall airy Concourse/Security/Burger Town/Glass Hallway halls)
      Y_LOUNGE_CEIL  = 10.70m  (10.7m towering double-height Lower Lounge skylight hall)
      Y_ATRIUM_DOME  = 15.80m  (12.14m curved glass Atrium clerestory drum over giant indoor pine tree)
"""

import math
from common import (
    IN_BLENDER, W, MapBuilder, weather_fn, alum_fn, smoothstep,
    MAT_SAND, MAT_CONC, MAT_RUST, MAT_HAZARD, MAT_STEEL, MAT_OLIVE,
    MAT_BLUE, MAT_GUNMET, MAT_CLOTH, MAT_GLASS, MAT_WOOD_M, MAT_DRUM,
    MAT_POLYMER, MAT_ARCH, MAT_STRUCT, MAT_EMISS, MAT_SIGN, MAT_SCREEN, atlas_uv,
    COL_CONC, COL_CORR, COL_STEEL, COL_WOOD, COL_BLUE_CORR, COL_PROP, COL_LADDER, COL_GLASS,
)
from terminal_placements import PLACEMENTS

if IN_BLENDER:
    import bmesh
    from mathutils import Vector

# ==============================================================================
#  PALETTE CONSTANTS (Authentic Zakhaev International Airport — Overcast Moscow)
# ==============================================================================
C_CREAM_WALL   = (0.82, 0.80, 0.75)   # Grooved warm-cream terminal wall panels
C_CLAD_DARK    = (0.28, 0.30, 0.33)   # Dark charcoal structural steel / ceiling beams
C_MULLION      = (0.16, 0.18, 0.21)   # Window curtain-wall mullions
C_CONC_EXT     = (0.58, 0.57, 0.54)   # Weathered precast exterior concrete
C_CONC_DARK    = (0.40, 0.40, 0.38)   # Dark tarmac / concrete base curb
C_MARBLE_LT    = (0.84, 0.80, 0.72)   # Lower Lounge warm cream marble tile
C_MARBLE_GRY   = (0.64, 0.66, 0.67)   # Lower Lounge cool grey marble tile
C_MARBLE_PLINTH= (0.76, 0.67, 0.55)   # Lower Lounge beige veined marble column plinth
C_TERRAZZO     = (0.74, 0.74, 0.72)   # Upper Concourse satin terrazzo floor
C_CARPET_DARK  = (0.20, 0.22, 0.24)   # Bookstore charcoal ribbed carpet
C_OAK_LIGHT    = (0.68, 0.55, 0.38)   # Bookstore light oak millwork & shelves
C_REDTOP_BRICK = (0.44, 0.17, 0.16)   # Red Top 2F iconic maroon/brick-red facade
C_REDTOP_TRIM  = (0.62, 0.59, 0.54)   # Red Top weathered concrete band
C_GLASS_TINT   = (0.42, 0.56, 0.62)   # Clear architectural sky-tinted Fresnel glass
C_SKY_GLOW     = (0.88, 0.92, 0.96)   # Skylight daylight wash
C_LED_COOL     = (1.45, 1.55, 1.65)   # Recessed airport fluorescent ceiling strip
C_LED_WARM     = (1.65, 1.40, 0.98)   # Retail / Burger Town warm accent lighting
C_LED_BLUE     = (0.35, 1.10, 1.95)   # Security monitors / payphone canopy / vending
C_LED_RED      = (1.95, 0.28, 0.20)   # Burger Town / warning beacons
C_LED_AMBER    = (1.90, 1.25, 0.25)   # Apron / Departures / caution accents
C_SLIDE_ORANGE = (0.90, 0.42, 0.10)   # Iconic Boeing 727 rescue-orange inflatable slide
C_SLIDE_CHUTE  = (0.48, 0.50, 0.52)   # Grey non-slip evacuation slide track
C_PLANE_WHITE  = (0.86, 0.87, 0.86)   # Boeing 727/747 weathered aluminum fuselage
C_PLANE_MAROON = (0.46, 0.12, 0.14)   # FLUGRUGER deep burgundy window cheatline
C_PLANE_BLUE   = (0.18, 0.36, 0.62)   # Boeing 747 / FLUGRUGER livery blue
C_PLANE_BELLY  = (0.58, 0.60, 0.63)   # Bare aluminum aircraft belly
C_TARMAC_WHITE = (0.88, 0.88, 0.86)   # Painted white hatched cargo bays
C_TARMAC_YEL   = (0.86, 0.72, 0.20)   # Painted yellow Gate 5/6/7 boxes & safety lines
C_FOLIAGE_DARK = (0.14, 0.28, 0.15)   # Deep conifer pine / planter greenery
C_FOLIAGE_MID  = (0.20, 0.36, 0.18)   # Sunlit foliage tips
C_BARK         = (0.26, 0.18, 0.12)   # Pine tree bark
C_YELLOW_RAIL  = (0.84, 0.66, 0.16)   # Safety yellow handrails & bollard paint


# ==============================================================================
#  LOW-LEVEL GEOMETRY HELPERS
# ==============================================================================
def _add_poly_prism(bm_builder, pts_xz, y0, y1, color, mat_id):
    """Extrude a 2D polygon in (x, z) vertically from y0 to y1."""
    if not IN_BLENDER or len(pts_xz) < 3:
        return
    bm = bmesh.new()
    bot = [bm.verts.new(W(x, y0, z)) for (x, z) in pts_xz]
    top = [bm.verts.new(W(x, y1, z)) for (x, z) in pts_xz]
    n = len(pts_xz)
    try:
        bm.faces.new(tuple(reversed(bot)))
        bm.faces.new(tuple(top))
    except ValueError:
        pass
    for i in range(n):
        j = (i + 1) % n
        try:
            bm.faces.new((bot[i], bot[j], top[j], top[i]))
        except ValueError:
            pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm_builder._finalize_bm(bm, color, mat_id, smooth_deg=25.0)


def _add_diag_wall(m, x0, z0, x1, z1, y0, y1, thick, color, mesh_mat, col_mat=None, col_segs=5, label="diag"):
    """Build an angled wall between (x0,z0) and (x1,z1) with stepped AABB colliders if col_mat given."""
    dx, dz = x1 - x0, z1 - z0
    L = math.hypot(dx, dz)
    if L < 0.05:
        return
    yaw = math.atan2(dz, dx)  # W(x,y,z)=(x,y,-z): Y-rot by yaw maps +X -> (cos(yaw), 0, +sin(yaw)) in game coords
    cx, cz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
    cy = 0.5 * (y0 + y1)
    if not m.spec_only:
        m.b.add_box(W(cx, cy, cz), (0.5 * L, 0.5 * (y1 - y0), 0.5 * thick), color, mesh_mat, rot_xyz=(0.0, yaw, 0.0))
    if col_mat is not None and col_segs > 0:
        for i in range(col_segs):
            t0 = i / float(col_segs)
            t1 = (i + 1) / float(col_segs)
            mx = x0 + dx * 0.5 * (t0 + t1)
            mz = z0 + dz * 0.5 * (t0 + t1)
            hx = max(0.5 * abs(dx) / col_segs + 0.03, 0.5 * thick * abs(dz) / L)
            hz = max(0.5 * abs(dz) / col_segs + 0.03, 0.5 * thick * abs(dx) / L)
            m.col(mx - hx, mx + hx, y0, y1, mz - hz, mz + hz, col_mat, label=f"{label}_{i}")


def _rot_z_game(yaw):
    """Convert game-XZ yaw (atan2(dz, dx)) to Blender Z rotation because W(x,y,z)=(x,-z,y)."""
    return (0.0, 0.0, -yaw)


def _col_rbox(m, cx, y0, cz, L, Wd, H, yaw, mat, label):
    """Emit tight axis-aligned collider for a yaw-rotated physical prop (chairs, sofas, golf carts, booths)."""
    c, s = abs(math.cos(yaw)), abs(math.sin(yaw))
    hx = max(0.18, 0.5 * (L * c + Wd * s) * 0.94)
    hz = max(0.18, 0.5 * (L * s + Wd * c) * 0.94)
    m.col(cx - hx, cx + hx, y0, y0 + H, cz - hz, cz + hz, mat, label=label)


def _add_rbox(b, cx, cy, cz, hx, hy, hz, color, mat_id, yaw=0.0, bevel=0.0):
    """Add a game-space box centered at (cx, cy, cz) with half-extents (hx, hy, hz) rotated by game yaw around Y."""
    b.add_box(W(cx, cy, cz), (hx, hy, hz), color, mat_id, bevel=bevel, rot_xyz=(0.0, yaw, 0.0))


def _lpt(cx, y0, cz, yaw, lx, ly, lz):
    """Transform local (lx along length, ly up, lz across width) by game yaw around Y into W() Blender coords."""
    c, s = math.cos(yaw), math.sin(yaw)
    return W(cx + lx * c - lz * s, y0 + ly, cz + lx * s + lz * c)


# Precomputed UV rectangles inside 2048x2048 terminal_signage_atlas.png (4x4 512px tiles)
UV_FIDS_WALL    = atlas_uv(0, 0, 0.00, 0.00, 1.00, 1.00, pad_px=4.0)
UV_FIDS_COL     = atlas_uv(1, 0, 0.00, 0.00, 1.00, 1.00, pad_px=4.0)
UV_BT_SIGN      = atlas_uv(2, 0, 0.00, 0.00, 1.00, 0.485, pad_px=4.0)
UV_BT_MENU      = atlas_uv(2, 0, 0.00, 0.505, 1.00, 1.00, pad_px=4.0)
UV_TRAUBE_SIGN  = atlas_uv(3, 0, 0.00, 0.00, 1.00, 0.34, pad_px=4.0)
UV_TRAUBE_P0    = atlas_uv(3, 0, 0.02, 0.36, 0.33, 0.99, pad_px=3.0)
UV_TRAUBE_P1    = atlas_uv(3, 0, 0.345, 0.36, 0.655, 0.99, pad_px=3.0)
UV_TRAUBE_P2    = atlas_uv(3, 0, 0.67, 0.36, 0.98, 0.99, pad_px=3.0)
UV_SEC_BANNER   = atlas_uv(0, 1, 0.00, 0.00, 1.00, 0.49, pad_px=4.0)
UV_GATES_DIR    = atlas_uv(0, 1, 0.00, 0.51, 1.00, 0.77, pad_px=4.0)
UV_INFO_SIGN    = atlas_uv(0, 1, 0.00, 0.78, 1.00, 1.00, pad_px=4.0)
UV_KASIMIRA_HDR = atlas_uv(1, 1, 0.00, 0.00, 1.00, 0.29, pad_px=4.0)
UV_KASIMIRA_AD  = atlas_uv(1, 1, 0.00, 0.31, 1.00, 1.00, pad_px=4.0)
UV_LENIN_BAR    = atlas_uv(2, 1, 0.00, 0.00, 1.00, 0.31, pad_px=4.0)
UV_MOSCOW_ART   = atlas_uv(2, 1, 0.00, 0.33, 1.00, 1.00, pad_px=4.0)
UV_XRAY_SCAN    = atlas_uv(3, 1, 0.00, 0.00, 1.00, 0.49, pad_px=4.0)
UV_CHECKIN_SCR  = atlas_uv(3, 1, 0.00, 0.51, 1.00, 1.00, pad_px=4.0)
UV_FLUGRUGER    = atlas_uv(0, 2, 0.00, 0.00, 1.00, 0.48, pad_px=4.0)
UV_POLICE_DOOR  = atlas_uv(0, 2, 0.00, 0.51, 1.00, 1.00, pad_px=4.0)
UV_LD3_STENCIL  = atlas_uv(1, 2, 0.00, 0.00, 1.00, 1.00, pad_px=4.0)
UV_COCKPIT_MFD  = atlas_uv(2, 2, 0.00, 0.00, 1.00, 0.49, pad_px=4.0)
UV_COCKPIT_EICAS = atlas_uv(2, 2, 0.00, 0.51, 1.00, 1.00, pad_px=4.0)
UV_BT_MENU_L    = atlas_uv(2, 0, 0.01, 0.50, 0.58, 0.99, pad_px=3.0)
UV_BT_MENU_R    = atlas_uv(2, 0, 0.56, 0.50, 0.99, 0.99, pad_px=3.0)
UV_FLY_MOSCOW   = atlas_uv(3, 2, 0.00, 0.00, 0.485, 1.00, pad_px=4.0)
UV_OREL_WATCH   = atlas_uv(3, 2, 0.51, 0.00, 1.00, 1.00, pad_px=4.0)
UV_PIC_ALPS     = atlas_uv(0, 3, 0.01, 0.01, 0.485, 0.485, pad_px=3.0)
UV_PIC_JET      = atlas_uv(0, 3, 0.515, 0.01, 0.99, 0.485, pad_px=3.0)
UV_PIC_WORLD    = atlas_uv(0, 3, 0.01, 0.515, 0.485, 0.99, pad_px=3.0)
UV_PIC_BASIL    = atlas_uv(0, 3, 0.515, 0.515, 0.99, 0.99, pad_px=3.0)
UV_MAG_WALL     = atlas_uv(1, 3, 0.00, 0.00, 1.00, 1.00, pad_px=4.0)
UV_TERM_MAP     = atlas_uv(2, 3, 0.00, 0.00, 1.00, 0.65, pad_px=4.0)
UV_EMERG_EXIT   = atlas_uv(2, 3, 0.00, 0.67, 1.00, 1.00, pad_px=4.0)
UV_DANGER_FUEL  = atlas_uv(3, 3, 0.00, 0.00, 1.00, 0.49, pad_px=4.0)
UV_GATE6_SIGN   = atlas_uv(3, 3, 0.00, 0.51, 1.00, 1.00, pad_px=4.0)


def _add_sign_panel(b, cx, cy, cz, w, h, normal_xz, uv_rect, mat_id=MAT_SIGN, boost=0.82,
                    frame_col=None, frame_pad=0.055, double_sided=False):
    """Mount a crisp UV-mapped signage/art/FIDS quad facing outward normal_xz=(nx, nz) with optional 3D bezel."""
    nx, nz = normal_xz
    ln = math.hypot(nx, nz)
    if ln < 1e-6:
        return
    nx, nz = nx / ln, nz / ln
    # Viewer looking along -N sees right vector R = up x N = (nz, 0, -nx) in WebGPU right-handed world space
    rx, rz = nz, -nx
    hw, hh = 0.5 * w, 0.5 * h
    bl = (cx - hw * rx, cy - hh, cz - hw * rz)
    br = (cx + hw * rx, cy - hh, cz + hw * rz)
    tr = (cx + hw * rx, cy + hh, cz + hw * rz)
    tl = (cx - hw * rx, cy + hh, cz - hw * rz)
    b.add_uv_quad(W(*bl), W(*br), W(*tr), W(*tl), uv_rect, mat_id=mat_id, boost=boost, double_sided=double_sided)
    if frame_col is not None:
        yaw_f = math.atan2(-nx, nz)  # local X aligns with R=(nz,0,-nx), local Z aligns with N=(nx,0,nz)
        bx = cx - nx * 0.028
        bz = cz - nz * 0.028
        _add_rbox(b, bx, cy, bz, hw + frame_pad, hh + frame_pad, 0.024, frame_col, MAT_STRUCT, yaw=yaw_f, bevel=0.008)


# ==============================================================================
#  HERO ARCHITECTURAL & PROP BUILDERS (AAA PBR Detail — Zero Greybox!)
# ==============================================================================
def _add_grooved_column(m, cx, cz, y0, y1, w=1.78, marble_base=False, fids=False, label="col"):
    """Iconic MW2 Terminal grooved composite column with reveal bands, optional marble plinth & flight status boards."""
    hw = 0.5 * w
    m.col(cx - hw, cx + hw, y0, y1, cz - hw, cz + hw, COL_CONC, label=label)
    if m.spec_only:
        return
    h = y1 - y0
    if marble_base and h > 3.2:
        # Warm veined beige marble plinth (Y = y0 .. y0 + 2.85) matching Flight_Status_Room_Terminal_MW3.jpg
        pl_h = 2.85
        m.b.add_box(W(cx, y0 + 0.09, cz), (hw + 0.04, 0.09, hw + 0.04), C_MULLION, MAT_STEEL)
        m.b.add_box(W(cx, y0 + 0.5 * pl_h, cz), (hw, 0.5 * pl_h, hw), C_MARBLE_PLINTH, MAT_CONC, bevel=0.02)
        m.b.add_box(W(cx, y0 + pl_h + 0.08, cz), (hw + 0.03, 0.08, hw + 0.03), C_MULLION, MAT_STEEL)
        y_shaft = y0 + pl_h + 0.16
    else:
        m.b.add_box(W(cx, y0 + 0.12, cz), (hw + 0.04, 0.12, hw + 0.04), C_MULLION, MAT_STEEL)
        y_shaft = y0 + 0.24
    # Segmented grooved cream cladding blocks separated by crisp dark shadow reveal seams
    seg_h = 1.15
    y = y_shaft
    idx = 0
    while y < y1 - 0.15:
        yn = min(y + seg_h, y1)
        sh = yn - y
        # Dark steel collar band every 3rd segment (just like MW2 Lower Lounge & Burger Town!)
        if idx % 3 == 2 and sh > 0.35:
            m.b.add_box(W(cx, y + 0.22, cz), (hw - 0.02, 0.22, hw - 0.02), C_CLAD_DARK, MAT_STRUCT)
            if yn - (y + 0.44) > 0.12:
                m.b.add_box(W(cx, 0.5 * (y + 0.44 + yn), cz), (hw, 0.5 * (yn - y - 0.44), hw), C_CREAM_WALL, MAT_ARCH, bevel=0.025)
        else:
            m.b.add_box(W(cx, y + 0.5 * sh, cz), (hw, 0.5 * sh - 0.02, hw), C_CREAM_WALL, MAT_ARCH, bevel=0.025)
            # Dark horizontal reveal joint
            m.b.add_box(W(cx, yn - 0.015, cz), (hw - 0.03, 0.018, hw - 0.03), C_MULLION, MAT_STEEL)
        y = yn
        idx += 1
    if fids:
        # Dual crisp backlit "myxa AIR" 16-row Flight Status FIDS monitors (2048x2048 atlas MAT_SCREEN!)
        fy = y0 + (4.55 if marble_base else 3.20)
        for sx in (-1.0, 1.0):
            fx = cx + sx * (hw + 0.10)
            m.b.add_box(W(fx, fy, cz), (0.08, 1.26, 0.78), (0.08, 0.09, 0.11), MAT_POLYMER, bevel=0.015)
            _add_sign_panel(m.b, fx + sx * 0.088, fy, cz, 1.42, 2.34, (sx, 0.0), UV_FIDS_COL, mat_id=MAT_SCREEN, boost=0.72)

def _add_uld_crate(b, cx, y0, cz, L, Wd, H, yaw, variant=0):
    """Authentic MW2 45-degree chamfered LD3 air-freight ULD container (riveted aluminum rails, stencil placard)."""
    c_body = (0.28, 0.41, 0.54) if (variant % 3 != 0) else (0.76, 0.78, 0.80)
    c_side = (0.73, 0.76, 0.79) if (variant % 3 != 0) else (0.30, 0.42, 0.55)
    c_rail = (0.82, 0.84, 0.86)
    c_dark = (0.16, 0.18, 0.20)
    hx, hz = 0.5 * L, 0.5 * Wd
    ch = min(0.46, 0.28 * L, 0.34 * H)  # Signature LD3 45-degree lower-right fuselage-contour chamfer!

    # Sculpted chamfered 5-sided LD3 hull via bmesh (profile in local X-Y extruded along Z)
    bm = bmesh.new()
    prof = [
        (-hx,      0.04),
        ( hx - ch, 0.04),
        ( hx,      0.04 + ch),
        ( hx,      H - 0.04),
        (-hx,      H - 0.04),
    ]
    z_a, z_b = -hz + 0.044, hz - 0.044
    ring_a = [bm.verts.new(_lpt(cx, y0, cz, yaw, px, py, z_a)) for (px, py) in prof]
    ring_b = [bm.verts.new(_lpt(cx, y0, cz, yaw, px, py, z_b)) for (px, py) in prof]
    n = len(prof)
    bm.faces.new(tuple(reversed(ring_a)))
    bm.faces.new(tuple(ring_b))
    for k in range(n):
        kn = (k + 1) % n
        bm.faces.new((ring_a[k], ring_a[kn], ring_b[kn], ring_b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    b._finalize_bm(bm, c_body, MAT_STRUCT, smooth_deg=18.0)

    # Contrasting recessed 5-sided chamfered door panels strictly BETWEEN hull (hz-0.03) and rails (hz) — ZERO Z-fighting!
    ins = 0.155
    ch_in = max(0.10, ch + 0.02)
    prof_p = [
        (-hx + ins,         0.14),
        ( hx - ins - ch_in, 0.14),
        ( hx - ins,         0.14 + ch_in),
        ( hx - ins,         H - 0.15),
        (-hx + ins,         H - 0.15),
    ]
    c_yaw, s_yaw = math.cos(yaw), math.sin(yaw)
    for sz in (-1.0, 1.0):
        bmp = bmesh.new()
        za_p = sz * (hz - 0.038)
        zb_p = sz * (hz - 0.012)
        if za_p > zb_p:
            za_p, zb_p = zb_p, za_p
        ra_p = [bmp.verts.new(_lpt(cx, y0, cz, yaw, px, py, za_p)) for (px, py) in prof_p]
        rb_p = [bmp.verts.new(_lpt(cx, y0, cz, yaw, px, py, zb_p)) for (px, py) in prof_p]
        bmp.faces.new(tuple(reversed(ra_p)))
        bmp.faces.new(tuple(rb_p))
        for k in range(len(prof_p)):
            kn = (k + 1) % len(prof_p)
            bmp.faces.new((ra_p[k], ra_p[kn], rb_p[kn], rb_p[k]))
        bmesh.ops.recalc_face_normals(bmp, faces=bmp.faces)
        b._finalize_bm(bmp, c_side, MAT_STRUCT, smooth_deg=12.0)
        # Crisp textured EPN 2009 LN air cargo shipping stencil placard (proud by 0.008m, ZERO overlap with rails!)
        lx_s = -0.10
        ly_s = H - 0.42
        lz_s = sz * (hz - 0.002)
        wx_s = cx + lx_s * c_yaw - lz_s * s_yaw
        wz_s = cz + lx_s * s_yaw + lz_s * c_yaw
        nx_s, nz_s = -sz * s_yaw, sz * c_yaw
        _add_sign_panel(b, wx_s, y0 + ly_s, wz_s, min(0.95, hx * 0.92), min(0.44, H * 0.30),
                        (nx_s, nz_s), UV_LD3_STENCIL, mat_id=MAT_SIGN, boost=0.88)
    # Riveted silver aluminum perimeter rails & base forklift skid plate
    fw = 0.052
    _add_rbox(b, cx, y0 + 0.03, cz, hx - 0.45 * ch, 0.03, hz, c_rail, MAT_STEEL, yaw=yaw)
    for sz in (-1.0, 1.0):
        # Top rail & left vertical corner post
        b.add_box(_lpt(cx, y0, cz, yaw, 0.0, H - fw, sz * (hz - fw)), (hx, fw, fw), c_rail, MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
        b.add_box(_lpt(cx, y0, cz, yaw, -hx + fw, 0.5 * H, sz * (hz - fw)), (fw, 0.5 * H, fw), c_rail, MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
        # Upper-right vertical post above chamfer + angled 45-deg chamfer rail
        h_up = max(0.25, H - ch - 0.04)
        b.add_box(_lpt(cx, y0, cz, yaw, hx - fw, 0.04 + ch + 0.5 * h_up, sz * (hz - fw)), (fw, 0.5 * h_up, fw), c_rail, MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
        b.add_cyl(_lpt(cx, y0, cz, yaw, hx - ch, 0.06, sz * (hz - fw)),
                  _lpt(cx, y0, cz, yaw, hx - 0.02, 0.06 + ch, sz * (hz - fw)), 0.055, 0.055, segs=6, color=c_rail, mat_id=MAT_STEEL)
    # Cross end top rails
    for sx in (-hx + fw, hx - fw):
        b.add_box(_lpt(cx, y0, cz, yaw, sx, H - fw, 0.0), (fw, fw, hz), c_rail, MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))


def _add_police_cruiser(m, cx, cz, yaw=0.0, y0=0.0, label="police_car"):
    """Detailed 5.3m Zakhaev Airport Russian Militsiya Police Cruiser with sloped hood, raked glass, mirrors & lightbar."""
    L, Wd, H = 5.30, 1.88, 1.48
    m.col(cx - 2.65, cx + 2.65, y0, y0 + H, cz - 0.94, cz + 0.94, COL_STEEL, label=label)
    if m.spec_only:
        return
    c_blk  = (0.11, 0.12, 0.14)
    c_wht  = (0.88, 0.89, 0.91)
    c_blu  = (0.14, 0.34, 0.64)
    c_chr  = (0.74, 0.77, 0.81)
    c_gl   = (0.14, 0.22, 0.30)

    def bx(lx, ly, lz, hx, hy, hz, col, mat, bev=0.02, pitch=0.0):
        p = _lpt(cx, y0, cz, yaw, lx, ly, lz)
        m.b.add_box(p, (hx, hy, hz), col, mat, bevel=bev, rot_xyz=(0.0, yaw, pitch))

    # Lower rocker chassis + main body beltline + Russian Militsiya blue stripe + door crest badge
    bx( 0.00, 0.38, 0.0, 2.54, 0.16, 0.90, c_blk, MAT_STRUCT, 0.02)
    bx( 0.00, 0.66, 0.0, 2.48, 0.24, 0.91, c_wht, MAT_ARCH, 0.035)
    bx( 0.00, 0.68, 0.0, 2.42, 0.085, 0.925, c_blu, MAT_ARCH, 0.01)
    # Crisp textured МИЛИЦИЯ • 02 AIRPORT POLICE door decals & door handles on both sides
    c_yp, s_yp = math.cos(yaw), math.sin(yaw)
    for sz in (-0.935, 0.935):
        sgn_p = 1.0 if sz > 0 else -1.0
        lz_d = sgn_p * 0.942
        wx_d = cx - 0.12 * c_yp - lz_d * s_yp
        wz_d = cz - 0.12 * s_yp + lz_d * c_yp
        _add_sign_panel(m.b, wx_d, y0 + 0.66, wz_d, 1.56, 0.34, (-sgn_p * s_yp, sgn_p * c_yp),
                        UV_POLICE_DOOR, mat_id=MAT_SIGN, boost=0.90)
        bx( 0.30, 0.84, sz, 0.09, 0.022, 0.020, c_blk, MAT_POLYMER, 0.0)
        bx(-0.55, 0.84, sz, 0.09, 0.022, 0.020, c_blk, MAT_POLYMER, 0.0)
    # Gently sloped aerodynamic hood & slightly tapered trunk deck
    bx(-1.68, 0.72, 0.0, 0.82, 0.16, 0.87, c_wht, MAT_ARCH, 0.03, pitch=-0.06)
    bx( 1.72, 0.74, 0.0, 0.76, 0.17, 0.87, c_wht, MAT_ARCH, 0.03, pitch=0.04)
    # Front radiator grille slats + chrome surround
    bx(-2.51, 0.62, 0.0, 0.04, 0.15, 0.50, c_blk, MAT_STEEL, 0.01)
    bx(-2.53, 0.62, 0.0, 0.02, 0.03, 0.46, c_chr, MAT_STEEL, 0.0)
    # Cabin greenhouse roof + raked A/C pillars + angled front/rear windshields
    bx( 0.06, 1.35, 0.0, 0.86, 0.065, 0.74, c_wht, MAT_ARCH, 0.03)
    bx( 0.06, 1.12, 0.0, 0.78, 0.21, 0.74, (0.14, 0.15, 0.17), MAT_STRUCT, 0.01)  # Dark interior cab core
    bx(-0.90, 1.12, 0.0, 0.04, 0.28, 0.73, c_gl, MAT_GLASS, 0.0, pitch=-0.52)
    bx( 1.00, 1.12, 0.0, 0.04, 0.28, 0.73, c_gl, MAT_GLASS, 0.0, pitch=0.48)
    for sz in (-0.75, 0.75):
        bx(0.06, 1.13, sz, 0.82, 0.20, 0.025, c_gl, MAT_GLASS, 0.0)
        bx(0.06, 1.13, sz, 0.05, 0.22, 0.04, c_blk, MAT_STRUCT, 0.0)  # B-pillar
        # Wing side mirrors
        bx(-0.78, 0.96, sz + (0.14 if sz > 0 else -0.14), 0.07, 0.06, 0.10, c_blk, MAT_POLYMER, 0.01)
    # Chrome bumpers & front interceptor push-bar
    bx(-2.58, 0.44, 0.0, 0.08, 0.11, 0.92, c_chr, MAT_STEEL, 0.01)
    bx( 2.58, 0.46, 0.0, 0.08, 0.11, 0.92, c_chr, MAT_STEEL, 0.01)
    for sz in (-0.34, 0.34):
        bx(-2.68, 0.66, sz, 0.05, 0.22, 0.04, c_blk, MAT_STEEL, 0.01)
    bx(-2.68, 0.72, 0.0, 0.04, 0.04, 0.36, c_blk, MAT_STEEL, 0.01)
    # Headlights & taillights (restrained realistic glow)
    for sz in (-0.64, 0.64):
        bx(-2.52, 0.66, sz, 0.03, 0.09, 0.18, (1.10, 1.05, 0.90), MAT_EMISS, 0.0)
        bx( 2.52, 0.70, sz, 0.03, 0.09, 0.20, (1.15, 0.16, 0.12), MAT_EMISS, 0.0)
    # Sleek roof police lightbar on dual mounting feet
    bx(0.05, 1.43,  0.00, 0.10, 0.03, 0.66, c_blk, MAT_STEEL, 0.0)
    bx(0.05, 1.49, -0.34, 0.13, 0.055, 0.26, (1.35, 0.18, 0.16), MAT_EMISS, 0.01)
    bx(0.05, 1.49,  0.00, 0.13, 0.055, 0.10, c_wht, MAT_STRUCT, 0.01)
    bx(0.05, 1.49,  0.34, 0.13, 0.055, 0.26, (0.18, 0.48, 1.45), MAT_EMISS, 0.01)
    # 4 Wheels with wheel-well contrast & hubcaps
    for wx in (-1.56, 1.56):
        for wz in (-0.88, 0.88):
            p0 = _lpt(cx, y0, cz, yaw, wx, 0.36, wz - 0.13)
            p1 = _lpt(cx, y0, cz, yaw, wx, 0.36, wz + 0.13)
            m.b.add_cyl(p0, p1, 0.36, 0.36, segs=14, color=c_blk, mat_id=MAT_POLYMER)
            m.b.add_cyl(p0, p1, 0.20, 0.20, segs=10, color=c_chr, mat_id=MAT_STEEL)


def _add_fuel_truck(m, cx=58.25, cz_cab=-0.81, cz_tank=3.38, y0=0.0):
    """Detailed MW2 Terminal Orange-Tanked Airport AvGas Fuel Truck (Plane_Terminal_MW3.jpg) — zero blank white cube!"""
    m.col(cx - 1.15, cx + 1.15, y0, y0 + 2.75, cz_cab - 1.20, cz_cab + 1.20, COL_STEEL, label="fuel_cab")
    m.col(cx - 1.12, cx + 1.12, y0, y0 + 3.05, cz_tank - 2.95, cz_tank + 2.95, COL_STEEL, label="fuel_tank")
    m.ladder(cx - 1.18, cz_tank - 1.10, y0, y0 + 3.05, face='W', width=0.62, label="fuel_ladder")
    if m.spec_only:
        return
    c_cab  = (0.84, 0.85, 0.83)
    c_org  = (0.72, 0.32, 0.14)
    c_blk  = (0.14, 0.15, 0.17)
    c_stl  = (0.34, 0.36, 0.39)
    c_chr  = (0.74, 0.76, 0.79)
    c_gl   = (0.14, 0.22, 0.28)
    # Heavy chassis frame + under-tank steel pump/hose equipment cabinets + rear bumper w/ taillights!
    m.b.add_box(W(cx, y0 + 0.68, 0.5 * (cz_cab + cz_tank) + 0.4), (0.95, 0.20, 4.15), c_blk, MAT_STEEL)
    m.b.add_box(W(cx, y0 + 0.88, cz_tank - 0.10), (1.06, 0.36, 1.35), (0.42, 0.44, 0.47), MAT_STRUCT, bevel=0.02)
    for sx in (-1.08, 1.08):
        m.b.add_box(W(cx + sx, y0 + 0.88, cz_tank - 0.10), (0.02, 0.26, 0.52), c_blk, MAT_STEEL)  # Hose reel bay doors
    m.b.add_box(W(cx, y0 + 0.64, cz_tank + 3.10), (1.12, 0.14, 0.10), c_stl, MAT_STEEL)
    for sx in (-0.75, 0.75):
        m.b.add_box(W(cx + sx, y0 + 0.66, cz_tank + 3.16), (0.18, 0.08, 0.03), (1.20, 0.16, 0.12), MAT_EMISS)
    # Detailed Cabover Truck Cab (facing north -Z): side doors, tinted side/rear windows, mirrors, steps, exhaust & beacon!
    m.b.add_box(W(cx, y0 + 1.66, cz_cab), (1.04, 0.92, 1.12), c_cab, MAT_STRUCT, bevel=0.05)
    # Orange airport fleet stripe wrapping cab waist
    m.b.add_box(W(cx, y0 + 1.34, cz_cab), (1.06, 0.12, 1.14), c_org, MAT_ARCH)
    # Front windshield, radiator grille, steel bumper, headlights & wiper blades
    m.b.add_box(W(cx, y0 + 2.04, cz_cab - 1.13), (0.94, 0.40, 0.03), c_gl, MAT_GLASS)
    m.b.add_box(W(cx, y0 + 2.04, cz_cab - 1.14), (0.03, 0.42, 0.04), c_blk, MAT_STEEL)  # Split windshield mullion
    m.b.add_box(W(cx, y0 + 1.20, cz_cab - 1.14), (0.84, 0.26, 0.04), c_blk, MAT_STEEL)
    m.b.add_box(W(cx, y0 + 0.72, cz_cab - 1.22), (1.12, 0.14, 0.12), c_stl, MAT_STEEL)
    for sx in (-0.72, 0.72):
        m.b.add_box(W(cx + sx, y0 + 1.04, cz_cab - 1.15), (0.16, 0.09, 0.03), (1.15, 1.10, 0.90), MAT_EMISS)
    # Cab side door recessed dark windows, door seam panels, entry steps & heavy truck wing mirrors (eliminates blank white cube!)
    for sx in (-1.0, 1.0):
        m.b.add_box(W(cx + sx * 1.05, y0 + 2.02, cz_cab - 0.12), (0.03, 0.38, 0.68), c_gl, MAT_GLASS)
        m.b.add_box(W(cx + sx * 1.06, y0 + 2.02, cz_cab - 0.12), (0.02, 0.40, 0.03), c_blk, MAT_STEEL)
        # Door panel outline + handle + lower recessed steel foot step
        m.b.add_box(W(cx + sx * 1.05, y0 + 1.48, cz_cab + 0.25), (0.025, 0.035, 0.12), c_blk, MAT_STEEL)
        m.b.add_box(W(cx + sx * 1.02, y0 + 0.88, cz_cab - 0.22), (0.12, 0.04, 0.34), c_stl, MAT_STEEL)
        # Tall vertical wing mirror bracket + mirror head
        m.b.add_box(W(cx + sx * 1.24, y0 + 1.98, cz_cab - 0.82), (0.06, 0.24, 0.10), c_blk, MAT_STEEL)
        m.b.add_cyl(W(cx + sx * 1.05, y0 + 2.22, cz_cab - 0.82), W(cx + sx * 1.24, y0 + 2.22, cz_cab - 0.82), 0.025, 0.025, segs=6, color=c_chr, mat_id=MAT_STEEL)
        m.b.add_cyl(W(cx + sx * 1.05, y0 + 1.72, cz_cab - 0.82), W(cx + sx * 1.24, y0 + 1.72, cz_cab - 0.82), 0.025, 0.025, segs=6, color=c_chr, mat_id=MAT_STEEL)
    # Cab rear window + vertical chrome exhaust stack + amber roof safety beacon
    m.b.add_box(W(cx, y0 + 2.02, cz_cab + 1.13), (0.72, 0.32, 0.03), c_gl, MAT_GLASS)
    m.b.add_cyl(W(cx - 1.10, y0 + 0.90, cz_cab + 0.95), W(cx - 1.10, y0 + 3.15, cz_cab + 0.95), 0.075, 0.075, segs=10, color=c_chr, mat_id=MAT_STEEL)
    m.b.add_cyl(W(cx, y0 + 2.58, cz_cab - 0.20), W(cx, y0 + 2.82, cz_cab - 0.20), 0.11, 0.09, segs=10, color=(1.15, 0.72, 0.14), mat_id=MAT_EMISS)
    # Cylindrical weathered orange fuel tank barrel along Z + rounded dome caps + saddle hoops + FLAMMABLE hazard placards
    m.b.add_cyl(W(cx, y0 + 1.98, cz_tank - 2.65), W(cx, y0 + 1.98, cz_tank + 2.65), 1.04, 1.04, segs=22, color=c_org, mat_id=MAT_DRUM)
    for ez in (cz_tank - 2.65, cz_tank + 2.65):
        m.b.add_cyl(W(cx, y0 + 1.98, ez), W(cx, y0 + 1.98, ez + (0.28 if ez > cz_tank else -0.28)), 1.04, 0.72, segs=18, color=c_org, mat_id=MAT_DRUM)
    for hz in (-2.0, -0.7, 0.7, 2.0):
        m.b.add_cyl(W(cx, y0 + 1.98, cz_tank + hz - 0.06), W(cx, y0 + 1.98, cz_tank + hz + 0.06), 1.08, 1.08, segs=22, color=c_stl, mat_id=MAT_STEEL)
    # White/red AvGas diamond hazard placards on tank flanks
    for sx in (-1.06, 1.06):
        m.b.add_box(W(cx + sx, y0 + 2.02, cz_tank), (0.02, 0.28, 0.28), (0.86, 0.22, 0.16), MAT_ARCH, rot_xyz=(0.785, 0.0, 0.0))
    # Walkable grated top catwalk, side safety rails & 3 fuel fill hatches
    m.b.add_box(W(cx, y0 + 3.04, cz_tank), (0.68, 0.05, 2.55), c_stl, MAT_STEEL)
    for hz in (-1.3, 0.0, 1.3):
        m.b.add_cyl(W(cx, y0 + 3.06, cz_tank + hz), W(cx, y0 + 3.22, cz_tank + hz), 0.24, 0.24, segs=12, color=c_blk, mat_id=MAT_STEEL)
    # 6 Heavy truck tires with wheel fenders
    for wz in (cz_cab - 0.35, cz_tank - 1.45, cz_tank + 1.75):
        for sx in (-1.05, 1.05):
            m.b.add_cyl(W(cx + sx - 0.18, y0 + 0.50, wz), W(cx + sx + 0.18, y0 + 0.50, wz), 0.50, 0.50, segs=16, color=c_blk, mat_id=MAT_POLYMER)
            m.b.add_cyl(W(cx + sx - 0.19, y0 + 0.50, wz), W(cx + sx + 0.19, y0 + 0.50, wz), 0.26, 0.26, segs=12, color=c_stl, mat_id=MAT_STEEL)
    # Orange traffic cones beside cab
    for (tx, tz) in [(cx - 1.8, cz_cab - 1.6), (cx - 0.9, cz_cab - 2.1), (cx + 0.4, cz_cab - 2.0)]:
        m.b.add_cyl(W(tx, y0, tz), W(tx, y0 + 0.65, tz), 0.18, 0.04, segs=10, color=(0.92, 0.36, 0.08), mat_id=MAT_POLYMER)
        m.b.add_box(W(tx, y0 + 0.025, tz), (0.20, 0.025, 0.20), (0.14, 0.14, 0.14), MAT_POLYMER)

def _add_star_bough_whorl(b, cx, y0, cz, r_outer, r_inner, h_whorl, droop, n_pts, twist, seed, color):
    """Scalloped star-shaped drooping conifer/fern whorl via bmesh (ZERO cubes AND ZERO smooth cones!)."""
    bm = bmesh.new()
    v_top = bm.verts.new(W(cx, y0 + h_whorl, cz))
    v_bot = bm.verts.new(W(cx, y0 - droop * 0.35, cz))
    ring = []
    n_tot = n_pts * 2
    for k in range(n_tot):
        ang = twist + (k / float(n_tot)) * 2.0 * math.pi
        is_tip = (k % 2 == 0)
        # Deterministic natural irregularity per branch tip
        jitter = 0.84 + 0.32 * (((k * 7 + seed * 13) % 11) / 10.0)
        r = (r_outer * jitter) if is_tip else (r_inner * (0.85 + 0.25 * ((k + seed) % 3) / 2.0))
        dy = (-droop * jitter) if is_tip else (h_whorl * 0.16)
        ring.append(bm.verts.new(W(cx + r * math.cos(ang), y0 + dy, cz + r * math.sin(ang))))
    for k in range(n_tot):
        kn = (k + 1) % n_tot
        bm.faces.new((v_top, ring[k], ring[kn]))
        bm.faces.new((v_bot, ring[kn], ring[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    b._finalize_bm(bm, color, MAT_CLOTH, smooth_deg=22.0)


def _add_organic_bush(b, cx, y0, cz, radius=0.45, height=0.60, seed=0):
    """Lush botanical broad-leaf fern/palm planter foliage with curved radiating leaf blades (ZERO pine cones!)."""
    cols = [(0.14, 0.29, 0.15), (0.19, 0.36, 0.18), (0.24, 0.41, 0.20), (0.12, 0.24, 0.13)]
    # Two rings of individually sculpted arching broad-leaf fern fronds (inner upright + outer gracefully arched)
    for ring_idx, (n_fronds, r_mul, h_mul, droop_mul, w_leaf) in enumerate([
        (9, 1.12, 0.72, 0.28, 0.15),
        (7, 0.78, 1.05, 0.10, 0.13),
    ]):
        for fi in range(n_fronds):
            ang = seed * 0.73 + ring_idx * 0.42 + (fi / float(n_fronds)) * 2.0 * math.pi
            jitter = 0.86 + 0.28 * (((fi * 7 + seed * 11 + ring_idx * 5) % 9) / 8.0)
            L_f = radius * r_mul * jitter
            H_f = height * h_mul * jitter
            ca, sa = math.cos(ang), math.sin(ang)
            tx, tz = -sa, ca  # Perpendicular leaf width vector
            hw = max(0.06, radius * w_leaf * jitter)
            bm = bmesh.new()
            # 4-station arched broad-leaf blade: stem base -> rising mid-blade -> peak arch -> tapered drooping tip
            p0 = (cx + ca * 0.03,       y0 + 0.02,                       cz + sa * 0.03)
            p1 = (cx + ca * (0.36*L_f), y0 + 0.62*H_f,                   cz + sa * (0.36*L_f))
            p2 = (cx + ca * (0.74*L_f), y0 + 0.96*H_f - 0.10*droop_mul,  cz + sa * (0.74*L_f))
            p3 = (cx + ca * (1.06*L_f), y0 + (0.68 - droop_mul)*H_f,     cz + sa * (1.06*L_f))
            v0  = bm.verts.new(W(*p0))
            v1l = bm.verts.new(W(p1[0] - tx*hw*0.85, p1[1] - 0.02, p1[2] - tz*hw*0.85))
            v1r = bm.verts.new(W(p1[0] + tx*hw*0.85, p1[1] - 0.02, p1[2] + tz*hw*0.85))
            v2l = bm.verts.new(W(p2[0] - tx*hw,      p2[1] - 0.03, p2[2] - tz*hw))
            v2r = bm.verts.new(W(p2[0] + tx*hw,      p2[1] - 0.03, p2[2] + tz*hw))
            v3  = bm.verts.new(W(*p3))
            # Thin 3D leaf underside vertices (offset -0.015m in Y) so fronds read lush from both above and eye level!
            u0  = bm.verts.new(W(p0[0], p0[1] - 0.015, p0[2]))
            u1l = bm.verts.new(W(p1[0] - tx*hw*0.85, p1[1] - 0.035, p1[2] - tz*hw*0.85))
            u1r = bm.verts.new(W(p1[0] + tx*hw*0.85, p1[1] - 0.035, p1[2] + tz*hw*0.85))
            u2l = bm.verts.new(W(p2[0] - tx*hw,      p2[1] - 0.045, p2[2] - tz*hw))
            u2r = bm.verts.new(W(p2[0] + tx*hw,      p2[1] - 0.045, p2[2] + tz*hw))
            u3  = bm.verts.new(W(p3[0], p3[1] - 0.015, p3[2]))
            for tri in [(v0, v1l, v1r), (v1l, v2l, v2r), (v1l, v2r, v1r), (v2l, v3, v2r)]:
                bm.faces.new(tri)
            for tri in [(u0, u1r, u1l), (u1l, u2r, u2l), (u1l, u1r, u2r), (u2l, u2r, u3)]:
                bm.faces.new(tri)
            b._finalize_bm(bm, cols[(fi + ring_idx + seed) % len(cols)], MAT_CLOTH, smooth_deg=25.0)

def _add_organic_conifer(b, cx, y0, cz, height=16.0, radius=3.4, seed=0, tiers=6, branches_per_tier=7):
    """Photo-natural Russian spruce/pine with drooping jagged star-bough whorls (ZERO blocks, ZERO smooth cones!)."""
    cols = [C_FOLIAGE_DARK, (0.15, 0.26, 0.17), C_FOLIAGE_MID, (0.12, 0.22, 0.14)]
    trunk_h = height * 0.84
    b.add_cyl(W(cx, y0, cz), W(cx, y0 + trunk_h, cz), max(0.18, radius * 0.11), max(0.05, radius * 0.025),
              segs=7, color=C_BARK, mat_id=MAT_WOOD_M)
    base_y = y0 + height * 0.15
    top_y = y0 + height * 0.88
    for ti in range(tiers):
        u = ti / float(max(1, tiers - 1))
        ty = base_y + (top_y - base_y) * u
        r_out = radius * ((1.0 - 0.76 * u) ** 0.92)
        r_in  = r_out * 0.42
        h_w   = (height / float(tiers)) * (1.55 - 0.25 * u)
        droop = r_out * (0.28 - 0.10 * u)
        col   = cols[(ti + seed) % len(cols)]
        ox = 0.08 * radius * math.cos(ti * 1.9 + seed)
        oz = 0.08 * radius * math.sin(ti * 1.9 + seed)
        _add_star_bough_whorl(b, cx + ox, ty, cz + oz, r_out, r_in, h_w, droop, branches_per_tier, ti * 0.52 + seed * 0.8, seed + ti * 3, col)


def _add_atrium_pine_tree(m, cx, cz, y0=3.66):
    """Iconic MW2 Terminal Sculptural Airy Multi-Trunk Indoor Ornamental Pine + Stone Bench Planter + Overhead Lighting Ring!"""
    m.col(cx - 2.10, cx + 2.10, y0, y0 + 0.92, cz - 2.00, cz + 2.00, COL_CONC, label="atrium_planter")
    m.col(cx - 0.52, cx + 0.52, y0 + 0.92, y0 + 5.20, cz - 0.52, cz + 0.52, COL_WOOD, label="atrium_tree_trunk")
    if m.spec_only:
        return
    # Stepped architectural warm-limestone planter + cantilevered timber seating bench rim + corner uplights
    m.b.add_box(W(cx, y0 + 0.42, cz), (1.92, 0.42, 1.82), C_CREAM_WALL, MAT_CONC, bevel=0.03)
    m.b.add_box(W(cx, y0 + 0.88, cz), (2.06, 0.06, 1.96), C_CONC_EXT, MAT_CONC, bevel=0.02)
    # Warm slatted oak bench ledges on all 4 sides of the planter (MW2 Atrium lounge focal point!)
    for (bx_o, bz_o, sx_b, sz_b) in [(0.0, -2.02, 1.72, 0.24), (0.0, 2.02, 1.72, 0.24),
                                      (-2.12, 0.0, 0.24, 1.62), (2.12, 0.0, 0.24, 1.62)]:
        m.b.add_box(W(cx + bx_o, y0 + 0.48, cz + bz_o), (sx_b, 0.04, sz_b), C_OAK_LIGHT, MAT_WOOD_M, bevel=0.01)
    m.b.add_box(W(cx, y0 + 0.84, cz), (1.68, 0.08, 1.58), (0.20, 0.15, 0.11), MAT_SAND)
    for bi, (ox, oz) in enumerate([(-1.12, -1.02), (1.12, -1.02), (-1.12, 1.02), (1.12, 1.02)]):
        _add_organic_bush(m.b, cx + ox, y0 + 0.86, cz + oz, radius=0.46, height=0.52, seed=bi + 1)
        m.b.add_cyl(W(cx + ox * 0.85, y0 + 0.88, cz + oz * 0.85), W(cx + ox * 0.85, y0 + 0.96, cz + oz * 0.85),
                    0.09, 0.07, segs=8, color=(0.94, 0.88, 0.70), mat_id=MAT_EMISS)  # Subtle planter uplights
    # Open airy sculptural multi-stem ornamental Scots pine: visible warm-bark forked trunks + 7 staggered airy bough clouds!
    c_bark_hi = (0.38, 0.26, 0.18)
    c_pine_cols = [(0.16, 0.30, 0.18), (0.21, 0.35, 0.21), (0.14, 0.26, 0.16), (0.24, 0.38, 0.22)]
    # Main trunk rising gracefully with slight natural curve
    m.b.add_cyl(W(cx, y0 + 0.72, cz), W(cx + 0.12, y0 + 3.45, cz - 0.08), 0.23, 0.17, segs=10, color=c_bark_hi, mat_id=MAT_WOOD_M)
    m.b.add_cyl(W(cx + 0.12, y0 + 3.45, cz - 0.08), W(cx - 0.08, y0 + 6.80, cz + 0.14), 0.17, 0.11, segs=10, color=c_bark_hi, mat_id=MAT_WOOD_M)
    m.b.add_cyl(W(cx - 0.08, y0 + 6.80, cz + 0.14), W(cx + 0.05, y0 + 9.20, cz - 0.04), 0.11, 0.05, segs=8, color=c_bark_hi, mat_id=MAT_WOOD_M)
    # 6 sculptural spreading secondary bough limbs reaching outward so light filters cleanly through the crown!
    boughs = [
        ((0.06, 2.75, -0.04), (-1.45, 3.85, -1.05), 1.45, 0.95, 11),
        ((0.10, 3.20, -0.06), ( 1.55, 4.30, -0.95), 1.52, 0.98, 23),
        ((0.08, 3.65, -0.02), ( 0.95, 4.75,  1.42), 1.48, 0.95, 37),
        ((0.02, 4.45,  0.04), (-1.35, 5.55,  1.15), 1.42, 0.92, 49),
        ((-0.04, 5.45, 0.10), ( 1.20, 6.60,  0.35), 1.38, 0.90, 61),
        ((-0.06, 6.20, 0.12), (-0.95, 7.35, -0.85), 1.32, 0.88, 73),
    ]
    for bi, (p0, p1, rad_c, h_c, sd_b) in enumerate(boughs):
        m.b.add_cyl(W(cx + p0[0], y0 + p0[1], cz + p0[2]),
                    W(cx + p1[0], y0 + p1[1], cz + p1[2]), 0.11, 0.05, segs=8, color=c_bark_hi, mat_id=MAT_WOOD_M)
        _add_star_bough_whorl(m.b, cx + p1[0], y0 + p1[1] + 0.12, cz + p1[2],
                              rad_c, rad_c * 0.44, h_c, 0.22, 7, bi * 0.9, sd_b, c_pine_cols[bi % len(c_pine_cols)])
        _add_star_bough_whorl(m.b, cx + p1[0] * 0.72, y0 + p1[1] + 0.56, cz + p1[2] * 0.72,
                              rad_c * 0.76, rad_c * 0.36, h_c * 0.78, 0.16, 6, bi * 1.3 + 0.5, sd_b + 5, c_pine_cols[(bi + 1) % len(c_pine_cols)])
    # Crown top airy umbrella whorl reaching up into the curved skylight
    _add_star_bough_whorl(m.b, cx + 0.04, y0 + 8.35, cz - 0.04, 1.55, 0.62, 1.10, 0.18, 7, 0.4, 91, c_pine_cols[1])
    _add_star_bough_whorl(m.b, cx + 0.05, y0 + 9.10, cz - 0.04, 0.95, 0.36, 0.85, 0.12, 6, 1.1, 97, c_pine_cols[3])
    # Suspended architectural circular dark-steel lighting truss ring framing the Atrium canopy!
    truss_y = y0 + 7.55
    truss_r = 3.85
    n_tr = 16
    for ti in range(n_tr):
        a0 = (ti / float(n_tr)) * 2.0 * math.pi
        a1 = ((ti + 1) / float(n_tr)) * 2.0 * math.pi
        m.b.add_cyl(W(cx + truss_r * math.cos(a0), truss_y, cz + truss_r * math.sin(a0)),
                    W(cx + truss_r * math.cos(a1), truss_y, cz + truss_r * math.sin(a1)),
                    0.075, 0.075, segs=8, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        if ti % 4 == 0:
            # Suspension rod up to Atrium dome ceiling + warm spotlight fixture
            m.b.add_cyl(W(cx + truss_r * math.cos(a0), truss_y, cz + truss_r * math.sin(a0)),
                        W(cx + truss_r * math.cos(a0), y0 + 11.4, cz + truss_r * math.sin(a0)),
                        0.03, 0.03, segs=6, color=C_CLAD_DARK, mat_id=MAT_STEEL)
            m.b.add_box(W(cx + (truss_r - 0.18) * math.cos(a0), truss_y - 0.12, cz + (truss_r - 0.18) * math.sin(a0)),
                        (0.14, 0.07, 0.14), (0.94, 0.88, 0.72), MAT_EMISS)


def _add_xray_bay(m, cx, cz, y0=3.66, label="xray"):
    """Detailed MW2 Security X-Ray baggage conveyor scanner (rollers, lead flaps, CRT, trays) + Metal Detector Arch."""
    m.col(cx - 2.05, cx + 2.05, y0, y0 + 1.28, cz - 0.39, cz + 0.39, COL_STEEL, label=label)
    # Solid metal detector side pillars (center walkthrough opening 0.96m remains 100% passable!)
    az_c = cz + (1.35 if cz in (-3.55, 7.00) else -1.35)
    ax_c = cx - 0.85
    m.col(ax_c - 0.34, ax_c + 0.34, y0, y0 + 2.38, az_c - 0.64, az_c - 0.48, COL_STEEL, label=f"{label}_md_n")
    m.col(ax_c - 0.34, ax_c + 0.34, y0, y0 + 2.38, az_c + 0.48, az_c + 0.64, COL_STEEL, label=f"{label}_md_s")
    if m.spec_only:
        return
    c_body = (0.76, 0.78, 0.80)
    c_dark = (0.20, 0.22, 0.25)
    c_belt = (0.14, 0.15, 0.17)
    c_chr  = (0.72, 0.75, 0.78)
    # Conveyor frame, dark rubber belt, stainless entrance/exit roller bars & legs
    m.b.add_box(W(cx, y0 + 0.72, cz), (2.04, 0.08, 0.38), c_dark, MAT_STEEL, bevel=0.01)
    m.b.add_box(W(cx, y0 + 0.78, cz), (1.35, 0.03, 0.33), c_belt, MAT_POLYMER)
    for rx in (-1.90, -1.72, -1.54, -1.36, 1.36, 1.54, 1.72, 1.90):
        m.b.add_cyl(W(cx + rx, y0 + 0.79, cz - 0.32), W(cx + rx, y0 + 0.79, cz + 0.32), 0.025, 0.025, segs=8, color=c_chr, mat_id=MAT_STEEL)
    # Grey plastic TSA security trays & carry-on bag resting on conveyor rollers
    m.b.add_box(W(cx - 1.62, y0 + 0.86, cz), (0.24, 0.05, 0.22), (0.56, 0.58, 0.60), MAT_POLYMER, bevel=0.01)
    m.b.add_box(W(cx + 1.55, y0 + 0.94, cz), (0.26, 0.14, 0.20), (0.20, 0.24, 0.30), MAT_POLYMER, bevel=0.02)
    for lx in (-1.85, -0.75, 0.75, 1.85):
        for lz in (-0.32, 0.32):
            m.b.add_box(W(cx + lx, y0 + 0.36, cz + lz), (0.04, 0.36, 0.04), c_dark, MAT_STEEL)
    # Central lead-lined X-ray scanner tunnel housing + warning strip
    m.b.add_box(W(cx, y0 + 1.15, cz), (0.72, 0.42, 0.42), c_body, MAT_STRUCT, bevel=0.025)
    m.b.add_box(W(cx, y0 + 1.50, cz), (0.73, 0.04, 0.43), (0.82, 0.66, 0.16), MAT_HAZARD)
    # Segmented dark lead rubber entrance/exit strip curtains
    for sx in (-0.73, 0.73):
        for sz_f in (-0.22, -0.07, 0.07, 0.22):
            m.b.add_box(W(cx + sx, y0 + 1.06, cz + sz_f), (0.018, 0.25, 0.06), (0.10, 0.11, 0.13), MAT_POLYMER)
    # Operator X-ray CRT monitor with crisp false-color X-RAY SCAN screens facing BOTH South & West approach!
    m.b.add_box(W(cx + 0.25, y0 + 1.72, cz + 0.10), (0.26, 0.24, 0.26), c_dark, MAT_POLYMER)
    _add_sign_panel(m.b, cx + 0.25, y0 + 1.72, cz + 0.375, 0.44, 0.34, ( 0.0, 1.0), UV_XRAY_SCAN, mat_id=MAT_SCREEN, boost=0.80)
    _add_sign_panel(m.b, cx - 0.025, y0 + 1.72, cz + 0.10, 0.44, 0.34, (-1.0, 0.0), UV_XRAY_SCAN, mat_id=MAT_SCREEN, boost=0.80)
    m.b.add_box(W(cx - 0.28, y0 + 1.60, cz + 0.26), (0.22, 0.03, 0.14), (0.16, 0.17, 0.19), MAT_POLYMER)
    # Metal detector arch standing just beside the X-ray lane (walkthrough gap 1.15m!)
    az = cz + (1.35 if cz in (-3.55, 7.00) else -1.35)
    ax = cx - 0.85
    m.b.add_box(W(ax, y0 + 1.12, az - 0.56), (0.34, 1.12, 0.08), c_body, MAT_STRUCT, bevel=0.015)
    m.b.add_box(W(ax, y0 + 1.12, az + 0.56), (0.34, 1.12, 0.08), c_body, MAT_STRUCT, bevel=0.015)
    m.b.add_box(W(ax, y0 + 2.28, az), (0.36, 0.12, 0.64), c_body, MAT_STRUCT, bevel=0.015)
    m.b.add_box(W(ax + 0.37, y0 + 2.28, az), (0.015, 0.045, 0.44), (0.22, 0.86, 0.34), MAT_EMISS)
    m.b.add_box(W(ax - 0.37, y0 + 2.28, az), (0.015, 0.045, 0.44), (0.22, 0.86, 0.34), MAT_EMISS)
    # Chrome retractable queue stanchions flanking entrance WITH taut navy queue belts guiding into arch!
    for qz in (az - 0.85, az + 0.85):
        m.b.add_cyl(W(ax - 1.55, y0, qz), W(ax - 1.55, y0 + 0.92, qz), 0.03, 0.03, segs=8, color=c_chr, mat_id=MAT_STEEL)
        m.b.add_cyl(W(ax - 1.55, y0, qz), W(ax - 1.55, y0 + 0.04, qz), 0.15, 0.14, segs=10, color=c_dark, mat_id=MAT_STEEL)
        m.b.add_box(W(ax - 0.82, y0 + 0.82, 0.5 * (qz + (az - 0.56 if qz < az else az + 0.56))), (0.72, 0.035, 0.014), (0.14, 0.22, 0.38), MAT_CLOTH)


def _add_payphone_bank(m, x0, x1, z, y0=0.0, face='N'):
    """Iconic MW2 Lower Lounge recessed white 4-bay payphone booth with curved blue awning & detailed handsets."""
    cx = 0.5 * (x0 + x1)
    L = x1 - x0
    sgn = -1.0 if face == 'N' else 1.0
    dz = 0.48 * sgn
    m.col(x0, x1, y0, y0 + 2.38, min(z, z + dz), max(z, z + dz), COL_STEEL, label="payphone_bank")
    if m.spec_only:
        return
    zc = z + 0.5 * dz
    # Lower dark slate cabinet, writing shelf counter & crisp recessed white back panel
    m.b.add_box(W(cx, y0 + 0.44, zc), (0.5 * L, 0.44, 0.24), C_CLAD_DARK, MAT_STRUCT, bevel=0.015)
    m.b.add_box(W(cx, y0 + 0.90, zc + 0.05 * sgn), (0.5 * L + 0.02, 0.035, 0.28), (0.78, 0.79, 0.78), MAT_ARCH)
    m.b.add_box(W(cx, y0 + 1.50, z + 0.05 * sgn), (0.5 * L, 0.62, 0.05), (0.88, 0.89, 0.88), MAT_ARCH)
    # Curved translucent sky-blue rounded overhead awning canopy + soft recessed under-booth light (restrained!)
    m.b.add_cyl(W(x0 - 0.04, y0 + 2.18, z + 0.14 * sgn), W(x1 + 0.04, y0 + 2.18, z + 0.14 * sgn),
                0.28, 0.28, segs=12, color=(0.24, 0.52, 0.78), mat_id=MAT_GLASS)
    m.b.add_box(W(cx, y0 + 2.16, zc + 0.08 * sgn), (0.5 * L + 0.06, 0.14, 0.26), (0.26, 0.54, 0.80), MAT_ARCH, bevel=0.04)
    m.b.add_box(W(cx, y0 + 2.00, zc + 0.04 * sgn), (0.5 * L - 0.10, 0.02, 0.18), (0.32, 0.72, 1.05), MAT_EMISS)
    # 4 Individual booths with white acoustic side dividers, steel phone boxes, keypads & vertical handsets
    n_bays = 4
    for i in range(n_bays + 1):
        px = x0 + i * (L / n_bays)
        m.b.add_box(W(px, y0 + 1.48, zc + 0.04 * sgn), (0.035, 0.58, 0.26), (0.86, 0.87, 0.88), MAT_ARCH, bevel=0.01)
    for i in range(n_bays):
        bx = x0 + (i + 0.5) * (L / n_bays)
        bz = z + 0.13 * sgn
        m.b.add_box(W(bx, y0 + 1.44, bz), (0.15, 0.27, 0.06), (0.24, 0.26, 0.28), MAT_STEEL, bevel=0.01)
        m.b.add_box(W(bx + 0.04, y0 + 1.48, bz + 0.06 * sgn), (0.07, 0.09, 0.02), (0.76, 0.78, 0.80), MAT_STEEL)  # Keypad
        m.b.add_box(W(bx - 0.08, y0 + 1.46, bz + 0.07 * sgn), (0.028, 0.16, 0.03), (0.12, 0.13, 0.15), MAT_POLYMER)  # Handset

def _add_planter_bench(m, cx, cz, L, Wd, y0=0.0, yaw=0.0, seats_side=1, label="planter_bench"):
    """Iconic MW2 Lower Lounge grooved stone planter box with ferns/shrubs & mounted 4-seat airport chair row."""
    hx, hz = 0.5 * L, 0.5 * Wd
    if abs(math.sin(yaw)) > 0.5:
        m.col(cx - hz, cx + hz, y0, y0 + 0.92, cz - hx, cz + hx, COL_CONC, label=label)
    else:
        m.col(cx - hx, cx + hx, y0, y0 + 0.92, cz - hz, cz + hz, COL_CONC, label=label)
    if m.spec_only:
        return
    # Concrete grooved planter body
    _add_rbox(m.b, cx, y0 + 0.42, cz, hx, 0.42, hz, (0.64, 0.63, 0.60), MAT_CONC, yaw=yaw, bevel=0.02)
    _add_rbox(m.b, cx, y0 + 0.84, cz, hx + 0.04, 0.04, hz + 0.04, (0.72, 0.70, 0.66), MAT_CONC, yaw=yaw, bevel=0.01)
    # Soil & lush green fern shrubs along top
    _add_rbox(m.b, cx, y0 + 0.82, cz, hx - 0.14, 0.04, hz - 0.14, (0.18, 0.14, 0.10), MAT_SAND, yaw=yaw)
    n_bush = max(3, int(L / 0.95))
    c_y, s_y = math.cos(yaw), math.sin(yaw)
    for i in range(n_bush):
        lx = -hx + 0.52 + i * ((L - 1.04) / max(1, n_bush - 1))
        lz = (0.14 if i % 2 == 0 else -0.14)
        wx = cx + lx * c_y - lz * s_y
        wz = cz + lx * s_y + lz * c_y
        _add_organic_bush(m.b, wx, y0 + 0.84, wz, radius=0.44 + (i % 2) * 0.08, height=0.58 + (i % 3) * 0.10, seed=i * 3 + 2)
    # Mounted 4-seat beige/steel waiting chair bench on the front face (Flight_Status_Room_Terminal_MW3.jpg!)
    if seats_side != 0:
        sz = seats_side * (hz + 0.30)
        p_beam = _lpt(cx, y0, cz, yaw, 0.0, 0.42, sz)
        m.b.add_box(p_beam, (hx * 0.82, 0.05, 0.05), C_CLAD_DARK, MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
        for si in range(5):
            slx = -hx * 0.68 + si * (hx * 1.36 / 4.0)
            p_seat = _lpt(cx, y0, cz, yaw, slx, 0.46, sz + seats_side * 0.06)
            p_back = _lpt(cx, y0, cz, yaw, slx, 0.72, sz - seats_side * 0.16)
            m.b.add_box(p_seat, (0.23, 0.04, 0.22), (0.76, 0.70, 0.58), MAT_ARCH, bevel=0.01, rot_xyz=(0.0, yaw, 0.0))
            m.b.add_box(p_back, (0.23, 0.24, 0.04), (0.76, 0.70, 0.58), MAT_ARCH, bevel=0.01, rot_xyz=(0.0, yaw, 0.0))

def _add_baggage_cart(b, cx, y0, cz, yaw):
    """Iconic MW2 white electric airport baggage golf cart / tug loaded with luggage."""
    # Chassis & white fiberglass body
    _add_rbox(b, cx, y0 + 0.32, cz, 1.48, 0.14, 0.72, (0.16, 0.17, 0.19), MAT_STEEL, yaw=yaw)
    _add_rbox(b, cx, y0 + 0.68, cz, 1.42, 0.24, 0.70, (0.86, 0.87, 0.85), MAT_ARCH, yaw=yaw, bevel=0.03)
    # Front windshield + black roof canopy on 4 struts
    p_ws = _lpt(cx, y0, cz, yaw, 0.72, 1.24, 0.0)
    b.add_box(p_ws, (0.04, 0.34, 0.62), (0.22, 0.32, 0.40), MAT_GLASS, rot_xyz=(0.0, yaw, 0.0))
    p_rf = _lpt(cx, y0, cz, yaw, 0.08, 1.72, 0.0)
    b.add_box(p_rf, (0.98, 0.05, 0.66), (0.88, 0.89, 0.87), MAT_ARCH, bevel=0.02, rot_xyz=(0.0, yaw, 0.0))
    for lx in (-0.75, 0.75):
        for lz in (-0.60, 0.60):
            p = _lpt(cx, y0, cz, yaw, lx, 1.28, lz)
            b.add_box(p, (0.03, 0.42, 0.03), (0.18, 0.19, 0.21), MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
    # Bench seat + stacked suitcases in rear cargo bed
    p_st = _lpt(cx, y0, cz, yaw, 0.22, 0.95, 0.0)
    b.add_box(p_st, (0.28, 0.10, 0.56), (0.22, 0.23, 0.26), MAT_CLOTH, rot_xyz=(0.0, yaw, 0.0))
    for i, (lx, lz, col) in enumerate([(-0.92, -0.24, (0.18, 0.22, 0.30)), (-0.88, 0.26, (0.34, 0.18, 0.16)), (-0.52, 0.0, (0.22, 0.26, 0.22))]):
        p = _lpt(cx, y0, cz, yaw, lx, 1.06 + (i == 2) * 0.12, lz)
        b.add_box(p, (0.28, 0.22, 0.20), col, MAT_POLYMER, bevel=0.02, rot_xyz=(0.0, yaw, 0.0))
    # 4 Wheels
    for wx in (-0.98, 0.98):
        for wz in (-0.68, 0.68):
            p0 = _lpt(cx, y0, cz, yaw, wx, 0.22, wz - 0.08)
            p1 = _lpt(cx, y0, cz, yaw, wx, 0.22, wz + 0.08)
            b.add_cyl(p0, p1, 0.22, 0.22, segs=10, color=(0.12, 0.13, 0.14), mat_id=MAT_POLYMER)


def _add_suitcase(b, cx, y0, cz, L, Wd, H, yaw, idx=0):
    """Detailed airport rolling suitcase with telescopic handle & side trim."""
    pal = [(0.16, 0.18, 0.22), (0.22, 0.28, 0.36), (0.32, 0.18, 0.16), (0.24, 0.27, 0.22), (0.14, 0.14, 0.16)]
    col = pal[idx % len(pal)]
    hx = max(0.16, min(0.45, 0.5 * L))
    hz = max(0.12, min(0.32, 0.5 * Wd))
    hy = max(0.12, min(0.40, 0.5 * H))
    _add_rbox(b, cx, y0 + hy + 0.03, cz, hx, hy, hz, col, MAT_POLYMER, yaw=yaw, bevel=0.025)
    # Telescopic metal handle if upright
    if hy > 0.24:
        for sx in (-0.07, 0.07):
            p = _lpt(cx, y0, cz, yaw, sx, y0 * 0 + 2 * hy + 0.18, 0.0)
            b.add_box(p, (0.015, 0.16, 0.015), (0.68, 0.70, 0.74), MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
        p_grip = _lpt(cx, y0, cz, yaw, 0.0, 2 * hy + 0.34, 0.0)
        b.add_box(p_grip, (0.10, 0.02, 0.02), (0.12, 0.12, 0.14), MAT_POLYMER, rot_xyz=(0.0, yaw, 0.0))

def _add_chair_row_prop(b, cx, y0, cz, L, Wd, yaw):
    """Sculpted 4-to-5 seat brushed-steel & charcoal leather airport waiting bench (continuous beam + grounded legs)."""
    hx, hz = 0.5 * L, 0.5 * Wd
    # Continuous brushed-steel horizontal support beam directly beneath ALL seats (exact matching yaw!)
    b.add_box(_lpt(cx, y0, cz, yaw, 0.0, 0.37, 0.02), (hx - 0.06, 0.055, 0.095), (0.44, 0.47, 0.50), MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
    b.add_box(_lpt(cx, y0, cz, yaw, 0.0, 0.54, -0.22), (hx - 0.10, 0.035, 0.035), (0.44, 0.47, 0.50), MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
    leg_xs = (-hx * 0.78, 0.0, hx * 0.78) if L >= 2.2 else (-hx * 0.72, hx * 0.72)
    for lx in leg_xs:
        p = _lpt(cx, y0, cz, yaw, lx, 0.19, 0.0)
        b.add_box(p, (0.055, 0.19, 0.27), (0.62, 0.65, 0.68), MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
        pf = _lpt(cx, y0, cz, yaw, lx, 0.018, 0.0)
        b.add_box(pf, (0.09, 0.018, 0.30), (0.28, 0.30, 0.33), MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
    n = max(3, min(6, int(round(L / 0.66))))
    for i in range(n):
        lx = -hx + 0.32 + i * ((L - 0.64) / max(1, n - 1))
        p_s = _lpt(cx, y0, cz, yaw, lx, 0.44, 0.04)
        p_b = _lpt(cx, y0, cz, yaw, lx, 0.74, -0.22)
        b.add_box(p_s, (0.26, 0.048, 0.24), (0.26, 0.29, 0.33), MAT_CLOTH, bevel=0.015, rot_xyz=(0.0, yaw, 0.0))
        b.add_box(p_b, (0.26, 0.26, 0.048), (0.26, 0.29, 0.33), MAT_CLOTH, bevel=0.015, rot_xyz=(0.0, yaw, 0.0))
    # Chrome armrests at ends
    for lx in (-hx + 0.05, hx - 0.05):
        p = _lpt(cx, y0, cz, yaw, lx, 0.60, 0.0)
        b.add_box(p, (0.03, 0.03, 0.24), (0.74, 0.76, 0.80), MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))

def _add_lounge_sofa(b, cx, y0, cz, L, Wd, yaw):
    """Iconic Center Store / Terminal white leather lounge sofa (Center_Store_Terminal_MW3.jpg)."""
    hx, hz = max(0.75, 0.5 * L), max(0.38, 0.5 * Wd)
    c_lth = (0.86, 0.85, 0.82)
    _add_rbox(b, cx, y0 + 0.24, cz, hx, 0.20, hz, c_lth, MAT_CLOTH, yaw=yaw, bevel=0.04)
    p_bk = _lpt(cx, y0, cz, yaw, 0.0, 0.62, -hz + 0.14)
    b.add_box(p_bk, (hx, 0.24, 0.14), c_lth, MAT_CLOTH, bevel=0.04, rot_xyz=(0.0, yaw, 0.0))
    for sx in (-1.0, 1.0):
        p_a = _lpt(cx, y0, cz, yaw, sx * (hx - 0.11), 0.48, 0.0)
        b.add_box(p_a, (0.11, 0.16, hz), c_lth, MAT_CLOTH, bevel=0.03, rot_xyz=(0.0, yaw, 0.0))

def _add_vending_machine(b, cx, y0, cz, L, Wd, H, yaw, idx=0):
    """Illuminated airport beverage vending machine (low wide CAD hits become sculpted lounge sofas — zero blue cubes!)."""
    if H < 1.65:
        _add_lounge_sofa(b, cx, y0, cz, L, Wd, yaw)
        return
    hx, hy, hz = 0.5 * L, 0.5 * H, 0.5 * Wd
    c_cab = (0.18, 0.24, 0.34) if idx % 2 == 0 else (0.48, 0.18, 0.16)
    _add_rbox(b, cx, y0 + hy, cz, hx, hy, hz, c_cab, MAT_STRUCT, yaw=yaw, bevel=0.02)
    # Restrained backlit drink display glass front + coin slot panel + lower retrieval chute
    p_gl = _lpt(cx, y0, cz, yaw, -hx * 0.12, hy + 0.18, hz + 0.015)
    c_em = (0.28, 0.64, 0.92) if idx % 2 == 0 else (0.88, 0.62, 0.34)
    b.add_box(p_gl, (hx * 0.56, hy * 0.56, 0.015), c_em, MAT_EMISS, rot_xyz=(0.0, yaw, 0.0))
    p_ch = _lpt(cx, y0, cz, yaw, 0.0, 0.36, hz + 0.018)
    b.add_box(p_ch, (hx * 0.68, 0.16, 0.02), (0.10, 0.11, 0.13), MAT_POLYMER, rot_xyz=(0.0, yaw, 0.0))

def _add_floodlight_pole(m, cx, cz, H=13.8, label="floodlight"):
    """13.8m tall galvanized airport apron floodlight mast on brick/concrete base plinth (Bare_Load_Screen_Terminal_MW2.jpg)."""
    m.col(cx - 0.42, cx + 0.42, 0.0, 2.20, cz - 0.42, cz + 0.42, COL_CONC, label=label)
    if m.spec_only:
        return
    # Brick-red/concrete protective base plinth
    m.b.add_box(W(cx, 0.70, cz), (0.42, 0.70, 0.42), (0.46, 0.34, 0.30), MAT_CONC, bevel=0.02)
    m.b.add_box(W(cx, 1.44, cz), (0.46, 0.06, 0.46), C_CONC_EXT, MAT_CONC)
    # Tapered galvanized steel mast
    m.b.add_cyl(W(cx, 1.48, cz), W(cx, H, cz), 0.18, 0.09, segs=10, color=(0.66, 0.69, 0.72), mat_id=MAT_STEEL)
    # Twin crossarms + 4 glowing halogen floodlight housings
    m.b.add_box(W(cx, H - 0.25, cz), (1.35, 0.08, 0.10), C_CLAD_DARK, MAT_STEEL)
    for sx in (-1.05, -0.40, 0.40, 1.05):
        m.b.add_box(W(cx + sx, H + 0.05, cz), (0.24, 0.16, 0.18), (0.24, 0.26, 0.29), MAT_STEEL)
        m.b.add_box(W(cx + sx, H - 0.02, cz + 0.18), (0.20, 0.12, 0.02), (2.10, 2.05, 1.85), MAT_EMISS)

def _add_apron_cage(m, cx, cz, L, Wd, H, yaw):
    """Iconic dark-green steel-mesh apron luggage storage cage (Bare_Load_Screen_Terminal_MW2.jpg)."""
    m.col(cx - 0.5 * L, cx + 0.5 * L, 0.0, H + 0.65, cz - 0.5 * Wd, cz + 0.5 * Wd, COL_STEEL, label="apron_cage")
    if m.spec_only:
        return
    hx, hz, hy = 0.5 * L, 0.5 * Wd, 0.5 * (H + 0.55)
    c_grn = (0.16, 0.32, 0.24)
    # Corner frame posts & roof canopy
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            p = _lpt(cx, 0.0, cz, yaw, sx * hx, hy, sz * hz)
            m.b.add_box(p, (0.045, hy, 0.045), c_grn, MAT_STEEL, rot_xyz=(0.0, yaw, 0.0))
    _add_rbox(m.b, cx, 2 * hy, cz, hx + 0.06, 0.05, hz + 0.06, c_grn, MAT_STRUCT, yaw=yaw)
    # Translucent mesh walls + luggage inside
    for sz in (-1.0, 1.0):
        p = _lpt(cx, 0.0, cz, yaw, 0.0, hy, sz * hz)
        m.b.add_box(p, (hx, hy - 0.08, 0.02), (0.22, 0.34, 0.28), MAT_GLASS, rot_xyz=(0.0, yaw, 0.0))
    for i in range(4):
        _add_suitcase(m.b, cx + (i - 1.5) * 0.55, 0.0, cz + (i % 2 - 0.5) * 0.4, 0.65, 0.35, 0.55, yaw + 0.3 * i, idx=i)


# ==============================================================================
#  HERO AIRCRAFT 1: HOLLOW WALKABLE BOEING 727 TRI-JET ("FLUGRUGER")
# ==============================================================================
def _build_boeing_727(m):
    """
    Exact 1:1 Hollow Walkable Boeing 727 Tri-Jet Airliner (FLUGRUGER) — V8.0 Masterpiece:
      - Separate exterior livery skin vs clean warm off-white interior cabin liner (ZERO maroon interior bleed!)
      - Real see-through framed oval cabin windows + sealed walk-in cockpit with eyebrow roof & side cheeks
      - Shortened aft tail cone & tucked Rear Ventral Tail Airstairs (X=50.4..56.8, cleanly inside east fence X=61.2!)
      - South boarding ramp shifted clear of starboard wing leading edge (ZERO handrail clipping!)
      - Weathered white/grey swept T-tail fin (NO maroon tail stripe), wing-root fillets & 4 underwing flap canoes!
    """
    PL = 4.00
    CZ = 14.72
    Z_N = CZ - 2.65   # 12.07
    Z_S = CZ + 2.65   # 17.37
    CEIL = 6.95

    # --- 1. WALKABLE CABIN FLOOR & COCKPIT COLLIDERS ---
    m.col(17.4, 50.8, PL - 0.25, PL, Z_N, Z_S, COL_STEEL, label="plane_cabin_floor")
    m.col(21.0, 23.6, 3.66, 3.84, 17.35, 18.05, COL_STEEL, label="plane_jb_step1")
    m.col(21.0, 23.6, 3.84, PL,   16.95, 17.40, COL_STEEL, label="plane_jb_step2")
    m.col(17.4, 51.2, CEIL, CEIL + 0.55, Z_N, Z_S, COL_STEEL, label="plane_cabin_roof")
    # Solid lower cockpit instrument console + 3 INDIVIDUAL BREAKABLE WINDSHIELD PANES (snipe cleanly out of cockpit!)
    m.col(16.2, 17.5, PL, PL + 1.12, Z_N + 0.4, Z_S - 0.4, COL_STEEL, label="plane_nose_console")
    m.col(17.34, 17.42, PL + 1.16, PL + 1.88, CZ - 0.96, CZ - 0.54, COL_GLASS, label="plane_cockpit_gl_l")
    m.col(17.34, 17.42, PL + 1.16, PL + 1.88, CZ - 0.49, CZ + 0.49, COL_GLASS, label="plane_cockpit_gl_c")
    m.col(17.34, 17.42, PL + 1.16, PL + 1.88, CZ + 0.54, CZ + 0.96, COL_GLASS, label="plane_cockpit_gl_r")
    # Solid cockpit pilot seats & center throttle pedestal
    m.col(18.35, 19.05, PL, PL + 1.24, CZ - 0.90, CZ - 0.34, COL_PROP, label="plane_pilot_l")
    m.col(18.35, 19.05, PL, PL + 1.24, CZ + 0.34, CZ + 0.90, COL_PROP, label="plane_pilot_r")
    m.col(17.85, 18.70, PL, PL + 0.85, CZ - 0.22, CZ + 0.22, COL_STEEL, label="plane_throttle_ped")
    # Solid Boeing 727 cabin seat banks (wide 1.8m center aisle & all 3 exit doorways 100% open!)
    m.col(24.6, 29.2, PL, PL + 1.20, Z_N + 0.12, Z_N + 1.42, COL_PROP, label="plane_seats_nw")
    m.col(37.0, 49.0, PL, PL + 1.20, Z_N + 0.12, Z_N + 1.42, COL_PROP, label="plane_seats_ne")
    m.col(24.6, 29.2, PL, PL + 1.20, Z_S - 1.42, Z_S - 0.12, COL_PROP, label="plane_seats_sw")
    m.col(37.0, 49.0, PL, PL + 1.20, Z_S - 1.42, Z_S - 0.12, COL_PROP, label="plane_seats_se")
    # North & South fuselage walls SPLIT into lower sill + upper crown + 16 BREAKABLE COL_GLASS CABIN WINDOW BAYS!
    # Shoot ANY 727 cabin window -> shatters open so you can shoot Police Car, Red Top, Lower Lounge & Apron!
    m.col(17.4, 19.6, PL, CEIL, Z_N - 0.22, Z_N + 0.08, COL_STEEL, label="plane_wall_n0")
    # Exact 1:1 per-window breakable COL_GLASS apertures + solid COL_STEEL fuselage piers matching visual x_stations!
    for seg_lbl, xa_w, xb_w, z_a, z_b, z_gl in [
        ("n1", 19.5, 29.8, Z_N - 0.22, Z_N + 0.08, Z_N - 0.04),
        ("n2", 32.6, 50.6, Z_N - 0.22, Z_N + 0.08, Z_N - 0.04),
        ("s1", 19.5, 21.0, Z_S - 0.08, Z_S + 0.22, Z_S + 0.04),
        ("s2", 23.6, 33.8, Z_S - 0.08, Z_S + 0.22, Z_S + 0.04),
        ("s3", 36.4, 50.6, Z_S - 0.08, Z_S + 0.22, Z_S + 0.04),
    ]:
        m.col(xa_w, xb_w, PL, PL + 1.16, z_a, z_b, COL_STEEL, label=f"plane_sill_{seg_lbl}")
        m.col(xa_w, xb_w, PL + 1.88, CEIL, z_a, z_b, COL_STEEL, label=f"plane_crown_{seg_lbl}")
    _x_st_col = [19.5, 21.0, 23.6, 26.8, 29.8, 32.6, 33.8, 36.4, 40.0, 43.6, 47.2, 50.6]
    for si_c in range(len(_x_st_col) - 1):
        xa_c, xb_c = _x_st_col[si_c], _x_st_col[si_c + 1]
        is_n_d = (abs(xa_c - 29.8) < 0.1 and abs(xb_c - 32.6) < 0.1)
        is_s_j = (abs(xa_c - 21.0) < 0.1 and abs(xb_c - 23.6) < 0.1)
        is_s_r = (abs(xa_c - 33.8) < 0.1 and abs(xb_c - 36.4) < 0.1)
        n_wc = max(1, int(round((xb_c - xa_c) / 0.92)))
        w_st = (xb_c - xa_c) / float(n_wc)
        pier_c = 0.25 * w_st
        for side_lbl, is_op, z_a, z_b, z_gl in [
            ("n", is_n_d, Z_N - 0.22, Z_N + 0.08, Z_N - 0.04),
            ("s", is_s_j or is_s_r, Z_S - 0.08, Z_S + 0.22, Z_S + 0.04),
        ]:
            if is_op:
                continue
            # Watertight solid left station pier + merged full internal piers + right station pier (ZERO gaps!)
            m.col(xa_c, xa_c + pier_c, PL + 1.16, PL + 1.88, z_a, z_b, COL_STEEL, label=f"plane_pier_{side_lbl}_{si_c}_0")
            for wi_c in range(n_wc):
                wx0 = xa_c + wi_c * w_st
                wx1 = wx0 + w_st
                if wi_c > 0:
                    m.col(wx0 - pier_c, wx0 + pier_c, PL + 1.16, PL + 1.88, z_a, z_b, COL_STEEL, label=f"plane_pier_{side_lbl}_{si_c}_{wi_c}")
                m.col(wx0 + pier_c, wx1 - pier_c, PL + 1.18, PL + 1.86, z_gl - 0.04, z_gl + 0.04, COL_GLASS, label=f"plane_win_{side_lbl}_{si_c}_{wi_c}")
            m.col(xb_c - pier_c, xb_c, PL + 1.16, PL + 1.88, z_a, z_b, COL_STEEL, label=f"plane_pier_{side_lbl}_{si_c}_end")
    m.col(17.4, 19.6, PL, CEIL, Z_S - 0.08, Z_S + 0.22, COL_STEEL, label="plane_wall_s0")
    # Solid under-fuselage belly + rear side engines (#1 & #3) + 8 stepped solid swept main wing colliders (zero walkthrough!)
    m.col(22.5, 41.0, 2.42, PL - 0.25, CZ - 2.25, CZ + 2.25, COL_STEEL, label="plane_belly_under")
    m.col(49.3, 56.5, 4.65, 6.45, CZ - 4.45, Z_N - 0.14, COL_STEEL, label="plane_eng_n")
    m.col(49.3, 56.5, 4.65, 6.45, Z_S + 0.14, CZ + 4.45, COL_STEEL, label="plane_eng_s")
    for w_sgn, w_lbl in [(-1.0, "n"), (1.0, "s")]:
        z_rt = Z_N if w_sgn < 0 else Z_S
        z_tp = -1.2 if w_sgn < 0 else 30.8
        for wi_s in range(4):
            t0 = wi_s / 4.0
            t1 = (wi_s + 1) / 4.0
            tm = 0.5 * (t0 + t1)
            wx_le = 37.8 + tm * (49.5 - 37.8)
            chord_w = 8.4 * (1.0 - tm) + 2.4 * tm
            wy_c = 3.65 + tm * (4.55 - 3.65)
            th_w = 0.5 * (0.84 * (1.0 - tm) + 0.22 * tm)
            za_w = z_rt + t0 * (z_tp - z_rt)
            zb_w = z_rt + t1 * (z_tp - z_rt)
            m.col(wx_le - 0.5 * chord_w, wx_le + 0.5 * chord_w, wy_c - th_w, wy_c + th_w,
                  min(za_w, zb_w), max(za_w, zb_w), COL_STEEL, label=f"plane_wing_{w_lbl}{wi_s}")
    # Rear bulkhead flanking open Rear Ventral Airstairs (Z=13.7..15.7 open!)
    m.col(50.4, 51.1, PL, CEIL, Z_N, 13.70, COL_STEEL, label="plane_rear_bulk_n")
    m.col(50.4, 51.1, PL, CEIL, 15.74, Z_S, COL_STEEL, label="plane_rear_bulk_s")
    # Landing gear struts solid
    m.col(21.2, 22.4, 0.0, 2.45, CZ - 0.55, CZ + 0.55, COL_STEEL, label="plane_nose_gear")
    m.col(41.5, 43.2, 0.0, 2.45, Z_N - 1.2, Z_N + 0.2, COL_STEEL, label="plane_main_gear_n")
    m.col(41.5, 43.2, 0.0, 2.45, Z_S - 0.2, Z_S + 1.2, COL_STEEL, label="plane_main_gear_s")

    # --- 2. NORTH-SIDE ORANGE INFLATABLE EMERGENCY SLIDE (X=29.8..32.6, Z=12.07 -> 4.30, Y=4.00 -> 0.00) ---
    slide_steps = 10
    z_top, z_bot = Z_N, 4.30
    for i in range(slide_steps):
        t0 = i / float(slide_steps)
        t1 = (i + 1) / float(slide_steps)
        sy1 = PL * (1.0 - t0)
        sy0 = max(0.0, PL * (1.0 - t1) - 0.15)
        za = z_top + (z_bot - z_top) * t0
        zb = z_top + (z_bot - z_top) * t1
        m.col(30.0, 32.4, sy0, sy1, min(za, zb), max(za, zb), COL_PROP, label=f"plane_slide_n{i}")

    # --- 3. SOUTH-SIDE DIAGONAL BOARDING RAMP (X=34.9 -> 29.6, Z=17.55 -> 23.2, Y=4.00 -> 0.00, clear of wing!) ---
    ramp_steps = 10
    rx0, rz0 = 34.9, Z_S + 0.18
    rx1, rz1 = 29.6, 23.2
    for i in range(ramp_steps):
        t0 = i / float(ramp_steps)
        t1 = (i + 1) / float(ramp_steps)
        tm = 0.5 * (t0 + t1)
        ry1 = PL * (1.0 - t0)
        ry0 = max(0.0, PL * (1.0 - t1) - 0.15)
        rx = rx0 + (rx1 - rx0) * tm
        rz = rz0 + (rz1 - rz0) * tm
        m.col(rx - 1.12, rx + 1.12, ry0, ry1, rz - 0.95, rz + 0.95, COL_PROP, label=f"plane_ramp_s{i}")

    # --- 4. REAR VENTRAL TAIL AIRSTAIRS (X=50.4 -> 56.8, Z=13.75..15.69, Y=4.00 -> 0.00, well inside X=61.2 fence!) ---
    m.stair(56.8, 50.4, 13.75, 15.69, 0.0, PL, steps=10,
            tread_col=(0.42, 0.44, 0.48), tread_mat=MAT_STEEL,
            rail_col=C_YELLOW_RAIL, axis='X', label="plane_tail_stairs", rails=True)

    if m.spec_only:
        return

    # Helper: smooth thick curved shell arc with independent outer skin & clean interior cabin liner!
    def _add_shell_arc(xa, xb, cy0, rz0, ry0, cy1, rz1, ry1, thick, deg0, deg1, segs, color, mat_id):
        bm = bmesh.new()
        r_out_a, r_in_a, r_out_b, r_in_b = [], [], [], []
        for k in range(segs + 1):
            a = math.radians(deg0 + (deg1 - deg0) * (k / float(segs)))
            ca, sa = math.cos(a), math.sin(a)
            r_out_a.append(bm.verts.new(W(xa, cy0 + ry0 * sa, CZ + rz0 * ca)))
            r_in_a.append( bm.verts.new(W(xa, cy0 + max(0.15, ry0 - thick) * sa, CZ + max(0.15, rz0 - thick) * ca)))
            r_out_b.append(bm.verts.new(W(xb, cy1 + ry1 * sa, CZ + rz1 * ca)))
            r_in_b.append( bm.verts.new(W(xb, cy1 + max(0.15, ry1 - thick) * sa, CZ + max(0.15, rz1 - thick) * ca)))
        for k in range(segs):
            bm.faces.new((r_out_a[k], r_out_b[k], r_out_b[k+1], r_out_a[k+1]))
            bm.faces.new((r_in_a[k+1], r_in_b[k+1], r_in_b[k], r_in_a[k]))
            bm.faces.new((r_out_a[k+1], r_in_a[k+1], r_in_a[k], r_out_a[k]))
            bm.faces.new((r_out_b[k], r_in_b[k], r_in_b[k+1], r_out_b[k+1]))
        bm.faces.new((r_out_a[0], r_in_a[0], r_in_b[0], r_out_b[0]))
        bm.faces.new((r_out_b[segs], r_in_b[segs], r_in_a[segs], r_out_a[segs]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m.b._finalize_bm(bm, color, mat_id, smooth_deg=44.0)

    CY_F = 5.02
    RZ_F = 2.76
    RY_F = 2.58
    C_CABIN_LINER = (0.85, 0.84, 0.80)  # Clean warm cream-white airliner interior wall liner!
    x_stations = [19.5, 21.0, 23.6, 26.8, 29.8, 32.6, 33.8, 36.4, 40.0, 43.6, 47.2, 50.6]
    for si in range(len(x_stations) - 1):
        xa, xb = x_stations[si], x_stations[si + 1]
        xm = 0.5 * (xa + xb)
        hx = 0.5 * (xb - xa)
        is_n_door = (abs(xa - 29.8) < 0.1 and abs(xb - 32.6) < 0.1)
        is_s_jb   = (abs(xa - 21.0) < 0.1 and abs(xb - 23.6) < 0.1)
        is_s_ramp = (abs(xa - 33.8) < 0.1 and abs(xb - 36.4) < 0.1)

        # 1) Smooth silver-grey lower belly arc + smooth white upper crown arch (14 radial segs)
        _add_shell_arc(xa, xb, CY_F, RZ_F, RY_F, CY_F, RZ_F, RY_F, 0.20, -158.0, -22.0, 10, C_PLANE_BELLY, MAT_STRUCT)
        _add_shell_arc(xa, xb, CY_F, RZ_F, RY_F, CY_F, RZ_F, RY_F, 0.10,   34.0, 146.0, 12, C_PLANE_WHITE, MAT_STRUCT)
        _add_shell_arc(xa, xb, CY_F, RZ_F - 0.11, RY_F - 0.11, CY_F, RZ_F - 0.11, RY_F - 0.11, 0.09, 34.0, 146.0, 12, C_CABIN_LINER, MAT_ARCH)
        # 2) Cabin dark carpeted floor + patterned navy aisle runner + seat tracks
        m.b.add_box(W(xm, PL - 0.05, CZ), (hx, 0.06, 2.56), (0.20, 0.23, 0.27), MAT_CLOTH)
        m.b.add_box(W(xm, PL + 0.008, CZ), (hx, 0.01, 0.68), (0.14, 0.19, 0.26), MAT_CLOTH)
        for tr_z in (CZ - 0.36, CZ + 0.36):
            m.b.add_box(W(xm, PL + 0.012, tr_z), (hx, 0.006, 0.025), (0.58, 0.60, 0.63), MAT_STEEL)
        # 3) Soft balanced recessed ceiling cove light + curved center ceiling valance
        m.b.add_box(W(xm, CEIL + 0.36, CZ), (hx - 0.08, 0.025, 0.18), (0.86, 0.89, 0.92), MAT_EMISS)

        # 4) Curved side fuselage walls WITH TRUE SEE-THROUGH WINDOW BELT & SEPARATE CLEAN INTERIOR LINER!
        for is_open, deg_lo, deg_w0, deg_w1, deg_hi, sgn in [
            (is_s_jb or is_s_ramp, -22.0,   6.0,  21.0,  34.0,  1.0),
            (is_n_door,            146.0, 159.0, 174.0, 202.0, -1.0),
        ]:
            if not is_open:
                # Below-window solid skin (outer white + inner cream liner)
                if sgn > 0:
                    _add_shell_arc(xa, xb, CY_F, RZ_F, RY_F, CY_F, RZ_F, RY_F, 0.10, deg_lo, deg_w0, 4, C_PLANE_WHITE, MAT_STRUCT)
                    _add_shell_arc(xa, xb, CY_F, RZ_F - 0.11, RY_F - 0.11, CY_F, RZ_F - 0.11, RY_F - 0.11, 0.09, deg_lo, deg_w0, 4, C_CABIN_LINER, MAT_ARCH)
                    # Above-window solid skin (outer white + inner cream liner)
                    _add_shell_arc(xa, xb, CY_F, RZ_F, RY_F, CY_F, RZ_F, RY_F, 0.10, deg_w1, deg_hi, 3, C_PLANE_WHITE, MAT_STRUCT)
                    _add_shell_arc(xa, xb, CY_F, RZ_F - 0.11, RY_F - 0.11, CY_F, RZ_F - 0.11, RY_F - 0.11, 0.09, deg_w1, deg_hi, 3, C_CABIN_LINER, MAT_ARCH)
                    # Thin exterior maroon cheatline band ONLY on the outer skin (deg 2..22, ZERO interior bleed!)
                    _add_shell_arc(xa, xb, CY_F, RZ_F + 0.015, RY_F + 0.015, CY_F, RZ_F + 0.015, RY_F + 0.015, 0.03, 1.0, 6.2, 2, C_PLANE_MAROON, MAT_ARCH)
                    _add_shell_arc(xa, xb, CY_F, RZ_F + 0.015, RY_F + 0.015, CY_F, RZ_F + 0.015, RY_F + 0.015, 0.03, 20.8, 24.5, 2, C_PLANE_MAROON, MAT_ARCH)
                else:
                    _add_shell_arc(xa, xb, CY_F, RZ_F, RY_F, CY_F, RZ_F, RY_F, 0.10, deg_w1, deg_hi, 4, C_PLANE_WHITE, MAT_STRUCT)
                    _add_shell_arc(xa, xb, CY_F, RZ_F - 0.11, RY_F - 0.11, CY_F, RZ_F - 0.11, RY_F - 0.11, 0.09, deg_w1, deg_hi, 4, C_CABIN_LINER, MAT_ARCH)
                    _add_shell_arc(xa, xb, CY_F, RZ_F, RY_F, CY_F, RZ_F, RY_F, 0.10, deg_lo, deg_w0, 3, C_PLANE_WHITE, MAT_STRUCT)
                    _add_shell_arc(xa, xb, CY_F, RZ_F - 0.11, RY_F - 0.11, CY_F, RZ_F - 0.11, RY_F - 0.11, 0.09, deg_lo, deg_w0, 3, C_CABIN_LINER, MAT_ARCH)
                    _add_shell_arc(xa, xb, CY_F, RZ_F + 0.015, RY_F + 0.015, CY_F, RZ_F + 0.015, RY_F + 0.015, 0.03, 173.8, 179.0, 2, C_PLANE_MAROON, MAT_ARCH)
                    _add_shell_arc(xa, xb, CY_F, RZ_F + 0.015, RY_F + 0.015, CY_F, RZ_F + 0.015, RY_F + 0.015, 0.03, 155.5, 159.2, 2, C_PLANE_MAROON, MAT_ARCH)

                # REAL SEE-THROUGH FRAMED CABIN WINDOWS (mullion pillars between transparent glass panes!)
                n_win = max(1, int(round((xb - xa) / 0.92)))
                win_step = (xb - xa) / float(n_win)
                for wi in range(n_win):
                    w_x0 = xa + wi * win_step
                    w_x1 = w_x0 + win_step
                    w_xm = 0.5 * (w_x0 + w_x1)
                    # Left/right solid window piers (outer maroon cheatline + inner clean cream cabin pillar!)
                    pier = 0.25 * win_step
                    for (px0, px1) in [(w_x0, w_x0 + pier), (w_x1 - pier, w_x1)]:
                        _add_shell_arc(px0, px1, CY_F, RZ_F + 0.01, RY_F + 0.01, CY_F, RZ_F + 0.01, RY_F + 0.01, 0.09, deg_w0, deg_w1, 2, C_PLANE_MAROON, MAT_ARCH)
                        _add_shell_arc(px0, px1, CY_F, RZ_F - 0.10, RY_F - 0.10, CY_F, RZ_F - 0.10, RY_F - 0.10, 0.10, deg_w0, deg_w1, 2, C_CABIN_LINER, MAT_ARCH)
                    # Dynamic COL_GLASS plane_win_* renders & shatters cleanly in the clear aperture (no static duplicate!)

                # Segmented molded overhead luggage bins inset cleanly inside curved outer crown (ZERO exterior poke!)
                m.b.add_box(W(xm, PL + 2.40, CZ + sgn * 1.64), (hx - 0.04, 0.22, 0.38), (0.84, 0.85, 0.83), MAT_ARCH, bevel=0.04)
                m.b.add_box(W(xm, PL + 2.20, CZ + sgn * 1.44), (hx - 0.05, 0.028, 0.045), (0.56, 0.58, 0.62), MAT_STEEL)
                m.b.add_box(W(xm, PL + 2.34, CZ + sgn * 1.28), (0.14, 0.03, 0.02), (0.34, 0.36, 0.39), MAT_STEEL)  # Bin latch
            else:
                # Framed aircraft exit doorway jambs, dark rubber gasket, glowing EXIT sign & swung-out plug door!
                m.b.add_box(W(xm, PL + 2.38, CZ + sgn * (RZ_F - 0.14)), (hx, 0.18, 0.16), C_CABIN_LINER, MAT_STRUCT)
                # Crisp illuminated bilingual EMERGENCY EXIT placards on BOTH interior AND exterior/jetbridge doorway header!
                _add_sign_panel(m.b, xm, PL + 2.38, CZ + sgn * (RZ_F - 0.24), 0.72, 0.20, (0.0, -sgn), UV_EMERG_EXIT, mat_id=MAT_SCREEN, boost=0.82)
                _add_sign_panel(m.b, xm, PL + 2.36, CZ + sgn * (RZ_F + 0.06), 0.86, 0.24, (0.0,  sgn), UV_EMERG_EXIT, mat_id=MAT_SCREEN, boost=0.82)
                for jx in (xa + 0.05, xb - 0.05):
                    m.b.add_box(W(jx, PL + 1.18, CZ + sgn * (RZ_F - 0.12)), (0.07, 1.18, 0.14), (0.16, 0.17, 0.19), MAT_POLYMER)
                m.b.add_box(W(xa - 0.14, PL + 1.15, CZ + sgn * (RZ_F + 0.34)), (0.10, 1.10, 0.44), C_PLANE_WHITE, MAT_STRUCT, bevel=0.02)

        # Crisp compact blue FLUGRUGER upper livery accent band ONLY forward of starboard doorway (zero severed stub aft!)
        if xa >= 23.5 and xb <= 30.0:
            _add_shell_arc(xa, xb, CY_F, RZ_F + 0.02, RY_F + 0.02, CY_F, RZ_F + 0.02, RY_F + 0.02, 0.025, 25.0, 29.0, 1, C_PLANE_BLUE, MAT_ARCH)
            _add_shell_arc(xa, xb, CY_F, RZ_F + 0.02, RY_F + 0.02, CY_F, RZ_F + 0.02, RY_F + 0.02, 0.025, 151.0, 155.0, 1, C_PLANE_BLUE, MAT_ARCH)
    # Crisp textured "FLUGRUGER" bold airline livery titles hugged tightly to curved forward fuselage skin!
    for (fx_l, f_sgn) in [(26.5, -1.0), (28.4, 1.0)]:
        y_lo_l, y_hi_l = CY_F + 0.96, CY_F + 1.66
        z_lo_l = CZ + f_sgn * 2.60
        z_hi_l = CZ + f_sgn * 2.26
        x_l0, x_l1 = fx_l - 2.95, fx_l + 2.95
        if f_sgn < 0:
            # Facing -Z (North): viewer right is -X, so bl=(x_l1,y_lo,z_lo), br=(x_l0,y_lo,z_lo), tr=(x_l0,y_hi,z_hi), tl=(x_l1,y_hi,z_hi)
            m.b.add_uv_quad(W(x_l1, y_lo_l, z_lo_l), W(x_l0, y_lo_l, z_lo_l), W(x_l0, y_hi_l, z_hi_l), W(x_l1, y_hi_l, z_hi_l),
                            UV_FLUGRUGER, mat_id=MAT_SIGN, boost=0.92)
        else:
            # Facing +Z (South): viewer right is +X, so bl=(x_l0,y_lo,z_lo), br=(x_l1,y_lo,z_lo), tr=(x_l1,y_hi,z_hi), tl=(x_l0,y_hi,z_hi)
            m.b.add_uv_quad(W(x_l0, y_lo_l, z_lo_l), W(x_l1, y_lo_l, z_lo_l), W(x_l1, y_hi_l, z_hi_l), W(x_l0, y_hi_l, z_hi_l),
                            UV_FLUGRUGER, mat_id=MAT_SIGN, boost=0.92)

    # Rear Cabin Bulkhead framing the open Rear Ventral Airstairs doorway (Z=13.70..15.74 OPEN!)
    m.b.add_box(W(50.55, PL + 1.38, CZ - 1.92), (0.10, 1.38, 0.72), C_CABIN_LINER, MAT_ARCH)
    m.b.add_box(W(50.55, PL + 1.38, CZ + 1.92), (0.10, 1.38, 0.72), C_CABIN_LINER, MAT_ARCH)
    m.b.add_box(W(50.55, PL + 2.52, CZ),        (0.10, 0.40, 1.25), C_CABIN_LINER, MAT_ARCH)
    _add_sign_panel(m.b, 50.43, PL + 2.34, CZ, 0.72, 0.20, (-1.0, 0.0), UV_EMERG_EXIT, mat_id=MAT_SCREEN, boost=0.82)

    # Sculpted 2-Seat Navy Airline Cabin Rows with White Headrest Cloths & Armrests (Plane_Seating_Terminal_MW3.jpg!)
    seat_xs = [25.2, 27.0, 28.6, 37.6, 39.4, 41.2, 43.0, 44.8, 46.6, 48.4]
    for sx in seat_xs:
        for sz_base, sgn in ((Z_N + 0.74, 1.0), (Z_S - 0.74, -1.0)):
            for pair in (-0.36, 0.36):
                sz = sz_base + pair
                m.b.add_box(W(sx, PL + 0.19, sz), (0.22, 0.18, 0.22), (0.18, 0.20, 0.22), MAT_STEEL)
                m.b.add_box(W(sx, PL + 0.42, sz), (0.31, 0.08, 0.28), (0.16, 0.22, 0.32), MAT_CLOTH, bevel=0.02)
                m.b.add_box(W(sx + 0.25, PL + 0.88, sz), (0.09, 0.45, 0.28), (0.17, 0.23, 0.34), MAT_CLOTH, bevel=0.025)
                m.b.add_box(W(sx + 0.21, PL + 1.15, sz), (0.04, 0.15, 0.24), (0.86, 0.87, 0.86), MAT_CLOTH, bevel=0.01)
                m.b.add_box(W(sx + 0.02, PL + 0.62, sz + 0.27), (0.24, 0.035, 0.035), (0.28, 0.30, 0.33), MAT_POLYMER)
                m.b.add_box(W(sx + 0.02, PL + 0.62, sz - 0.27), (0.24, 0.035, 0.035), (0.28, 0.30, 0.33), MAT_POLYMER)

    # --- SEALED HOLLOW WALK-IN COCKPIT (X = 16.5..19.5) — ZERO OPEN SKY GAPS AROUND WINDSHIELD! ---
    m.b.add_box(W(18.1, PL - 0.05, CZ), (1.45, 0.06, 2.20), (0.20, 0.22, 0.25), MAT_CLOTH)
    m.b.add_box(W(19.52, PL + 1.38, CZ - 1.92), (0.10, 1.38, 0.64), C_CABIN_LINER, MAT_ARCH)
    m.b.add_box(W(19.52, PL + 1.38, CZ + 1.92), (0.10, 1.38, 0.64), C_CABIN_LINER, MAT_ARCH)
    m.b.add_box(W(19.52, PL + 2.52, CZ),        (0.10, 0.38, 1.35), C_CABIN_LINER, MAT_ARCH)
    # Tightly sealed tapered outer hull: continuous full lower belly (-208..+28) + full upper brow (+44..+136) + sealed side cheeks!
    _add_shell_arc(17.10, 19.5, 4.90, 1.68, 1.60, CY_F, RZ_F, RY_F, 0.18, -208.0,  28.0, 16, C_PLANE_WHITE, MAT_STRUCT)
    _add_shell_arc(17.10, 19.5, 4.90, 1.68, 1.60, CY_F, RZ_F, RY_F, 0.18,   44.0, 136.0, 10, C_PLANE_WHITE, MAT_STRUCT)
    # Completely sealed left/right cockpit cheek walls from windshield edge (X=17.06..19.5) — ZERO sky light leaks!
    _add_shell_arc(17.06, 19.5, 4.90, 1.68, 1.60, CY_F, RZ_F, RY_F, 0.22,  16.0,  56.0, 6, C_PLANE_WHITE, MAT_STRUCT)
    _add_shell_arc(17.06, 19.5, 4.90, 1.68, 1.60, CY_F, RZ_F, RY_F, 0.22, 124.0, 164.0, 6, C_PLANE_WHITE, MAT_STRUCT)
    for cz_in in (-1.36, 1.36):
        m.b.add_box(W(17.58, PL + 1.48, CZ + cz_in), (0.48, 0.64, 0.14), (0.14, 0.16, 0.18), MAT_POLYMER)
    # Continuous dark cockpit brow & cheek surround framing the windshield cleanly from inside & outside!
    m.b.add_box(W(17.65, PL + 2.02, CZ), (0.68, 0.10, 1.38), (0.16, 0.18, 0.21), MAT_POLYMER, rot_xyz=(0.0, 0.0, 0.28))
    m.b.add_box(W(17.28, PL + 1.92, CZ), (0.28, 0.08, 1.24), C_CLAD_DARK, MAT_STEEL)
    m.b.add_box(W(17.28, PL + 1.12, CZ), (0.28, 0.08, 1.32), C_CLAD_DARK, MAT_STEEL)
    for cz_s in (-1.18, 1.18):
        m.b.add_box(W(17.34, PL + 1.52, CZ + cz_s), (0.26, 0.48, 0.22), C_PLANE_WHITE, MAT_STRUCT)
        m.b.add_box(W(17.42, PL + 1.52, CZ + cz_s * 0.88), (0.14, 0.44, 0.07), C_CLAD_DARK, MAT_STEEL)
    # Smooth 3-stage aerodynamic Boeing 727 tapered radome nose cone seated cleanly BELOW windshield sill (top=5.08 < PL+1.12=5.12!)
    # Gives 100% unobstructed forward sightline out of cockpit (18) AND sealed streamlined exterior nose cone (16)!
    m.b.add_cyl(W(17.32, 3.90, CZ), W(16.10, 3.84, CZ), 1.18, 0.86, segs=22, color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.b.add_cyl(W(16.10, 3.84, CZ), W(15.05, 3.80, CZ), 0.86, 0.44, segs=20, color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.b.add_cyl(W(15.05, 3.80, CZ), W(14.55, 3.78, CZ), 0.44, 0.16, segs=16, color=(0.24, 0.25, 0.27), mat_id=MAT_POLYMER)
    # Lower sculpted fairing collar sealing transition from nose belly (Y=3.4..5.08) up to fuselage chin
    m.b.add_cyl(W(17.30, 3.90, CZ), W(16.55, 3.86, CZ), 1.20, 1.00, segs=22, color=C_PLANE_MAROON, mat_id=MAT_STRUCT)
    # Clean 3-mullion cockpit window dividers aligned flush with breakable plane_cockpit_glass (ZERO duplicate floating brackets!)
    for mz_c in (-0.52, 0.0, 0.52):
        m.b.add_box(W(17.38, PL + 1.52, CZ + mz_c), (0.045, 0.40, 0.038), C_CLAD_DARK, MAT_STEEL)
    # Sculpted Dark Glareshield + Crisp Subtle Multi-Gauge Avionics + 3-Lever Throttle Quadrant + Yokes!
    m.b.add_box(W(17.42, PL + 0.76, CZ), (0.58, 0.40, 1.48), (0.14, 0.16, 0.18), MAT_POLYMER, bevel=0.025)
    m.b.add_box(W(17.78, PL + 1.12, CZ), (0.24, 0.05, 1.42), (0.11, 0.12, 0.14), MAT_POLYMER, bevel=0.015)  # Glareshield hood
    # Crisp Glass Cockpit MFD Avionics Panels (PFD artificial horizon + Radar HSI + 3-engine N1/EGT gauges!)
    m.b.add_box(W(17.98, PL + 0.88, CZ), (0.025, 0.22, 1.32), (0.06, 0.07, 0.09), MAT_STEEL)
    _add_sign_panel(m.b, 18.015, PL + 0.90, CZ - 0.48, 0.56, 0.30, (1.0, 0.0), UV_COCKPIT_MFD, mat_id=MAT_SCREEN, boost=0.76)
    _add_sign_panel(m.b, 18.015, PL + 0.90, CZ + 0.48, 0.56, 0.30, (1.0, 0.0), UV_COCKPIT_MFD, mat_id=MAT_SCREEN, boost=0.76)
    _add_sign_panel(m.b, 18.015, PL + 0.85, CZ,        0.36, 0.24, (1.0, 0.0), UV_COCKPIT_EICAS, mat_id=MAT_SCREEN, boost=0.76)
    m.b.add_box(W(18.26, PL + 0.42, CZ), (0.46, 0.34, 0.22), (0.18, 0.20, 0.22), MAT_STEEL)
    for t_oz in (-0.06, 0.0, 0.06):
        m.b.add_cyl(W(18.22, PL + 0.74, CZ + t_oz), W(18.14, PL + 0.86, CZ + t_oz), 0.011, 0.011, segs=6, color=(0.70, 0.72, 0.74), mat_id=MAT_STEEL)
        m.b.add_box(W(18.13, PL + 0.87, CZ + t_oz), (0.024, 0.020, 0.020), (0.10, 0.11, 0.12), MAT_POLYMER)
    for pz in (CZ - 0.62, CZ + 0.62):
        m.b.add_box(W(18.68, PL + 0.38, pz), (0.28, 0.08, 0.26), (0.24, 0.26, 0.29), MAT_CLOTH, bevel=0.02)
        m.b.add_box(W(18.92, PL + 0.86, pz), (0.08, 0.42, 0.26), (0.26, 0.28, 0.31), MAT_CLOTH, bevel=0.02)
        m.b.add_cyl(W(18.18, PL + 0.20, pz), W(18.18, PL + 0.82, pz), 0.035, 0.035, segs=8, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        m.b.add_box(W(18.18, PL + 0.84, pz), (0.03, 0.10, 0.18), (0.14, 0.15, 0.17), MAT_POLYMER)

    # Shortened Aerodynamic Aft Tail Cone (X = 50.6..60.8 — stays cleanly inside east fence X=61.2!)
    m.b.add_cyl(W(50.6, 5.18, CZ), W(55.8, 5.52, CZ), 2.62, 1.56, segs=22, color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.b.add_cyl(W(55.8, 5.52, CZ), W(60.8, 5.84, CZ), 1.56, 0.44, segs=18, color=C_PLANE_WHITE, mat_id=MAT_STRUCT)

    # Iconic Boeing 727 TRI-JET 3 Rear Engines (detailed chrome lip, dark fan face, exhaust cone, pylons + blended #2 S-duct!)
    for ez in (CZ - 3.60, CZ + 3.60):
        m.b.add_cyl(W(49.6, 5.55, ez), W(55.4, 5.55, ez), 0.92, 0.78, segs=18, color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
        m.b.add_cyl(W(49.3, 5.55, ez), W(49.7, 5.55, ez), 0.94, 0.84, segs=18, color=(0.74, 0.76, 0.80), mat_id=MAT_STEEL)  # Chrome intake lip
        m.b.add_cyl(W(49.7, 5.55, ez), W(50.1, 5.55, ez), 0.78, 0.78, segs=14, color=(0.12, 0.13, 0.15), mat_id=MAT_POLYMER)  # Dark fan disk
        m.b.add_cyl(W(49.5, 5.55, ez), W(49.9, 5.55, ez), 0.16, 0.05, segs=10, color=(0.70, 0.72, 0.75), mat_id=MAT_STEEL)  # Spinner cone
        m.b.add_cyl(W(55.4, 5.55, ez), W(56.6, 5.55, ez), 0.74, 0.54, segs=14, color=(0.24, 0.25, 0.27), mat_id=MAT_STEEL)
        m.b.add_box(W(52.5, 5.55, 0.5 * (ez + CZ + (2.0 if ez > CZ else -2.0))), (1.6, 0.26, 0.65), C_PLANE_BELLY, MAT_STRUCT)
    # Blended #2 dorsal S-duct intake fairing cleanly into tail fin base
    m.b.add_cyl(W(49.2, 7.95, CZ), W(56.4, 7.65, CZ), 0.88, 0.78, segs=18, color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.b.add_cyl(W(48.9, 7.95, CZ), W(49.3, 7.95, CZ), 0.90, 0.80, segs=18, color=(0.72, 0.74, 0.78), mat_id=MAT_STEEL)
    m.b.add_cyl(W(49.2, 7.95, CZ), W(49.5, 7.95, CZ), 0.74, 0.74, segs=14, color=(0.12, 0.13, 0.15), mat_id=MAT_POLYMER)

    # Wider, Sharper-Swept Weathered White/Grey T-Tail Vertical Fin (NO erroneous maroon tail stripe!) + High T-Stabilizer
    m.add_swept_fin(54.8, CZ, 7.1, 17.6, chord0=10.2, chord1=4.8, sweep=8.0,
                    thick0=0.62, thick1=0.22, axis='X', color_base=C_PLANE_WHITE, color_stripe=C_PLANE_BLUE, mat_id=MAT_STRUCT)
    m.add_swept_wing(58.4, CZ, 63.8, CZ - 6.8, 17.3, 17.1, chord_root=3.8, chord_tip=1.5,
                     thick_root=0.34, thick_tip=0.14, chord_axis='X', color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.add_swept_wing(58.4, CZ, 63.8, CZ + 6.8, 17.3, 17.1, chord_root=3.8, chord_tip=1.5,
                     thick_root=0.34, thick_tip=0.14, chord_axis='X', color=C_PLANE_WHITE, mat_id=MAT_STRUCT)

    # Thick Cambered Swept Main Wings (shifted cleanly aft of south ramp at root_x=37.8!) + Wing-Root Fillets + 4 Flap Canoes!
    m.add_swept_wing(37.8, Z_N, 49.5, -1.2, 3.65, 4.55, chord_root=8.4, chord_tip=2.4,
                     thick_root=0.84, thick_tip=0.22, chord_axis='X', color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.add_swept_wing(37.8, Z_S, 49.5, 30.8, 3.65, 4.55, chord_root=8.4, chord_tip=2.4,
                     thick_root=0.84, thick_tip=0.22, chord_axis='X', color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    # Aerodynamic wing-to-fuselage belly root fillets + 4 underwing flap-track fairing canoes
    for sgn in (-1.0, 1.0):
        m.b.add_box(W(38.0, 3.35, CZ + sgn * 2.45), (4.6, 0.52, 0.85), C_PLANE_BELLY, MAT_STRUCT, bevel=0.16)
        for t_c in (0.30, 0.62):
            cx_c = 37.8 + t_c * 11.7 + 2.0
            cz_c = (Z_N + t_c * (-1.2 - Z_N)) if sgn < 0 else (Z_S + t_c * (30.8 - Z_S))
            cy_c = 3.65 + t_c * 0.90 - 0.34
            m.b.add_cyl(W(cx_c - 1.35, cy_c, cz_c), W(cx_c + 1.45, cy_c, cz_c), 0.16, 0.08, segs=10, color=C_PLANE_BELLY, mat_id=MAT_STRUCT)

    # Tricycle Landing Gear Struts & Dual Rubber Tires touching tarmac Y=0.0
    for (gx, gz, rad) in [(21.8, CZ, 0.48), (42.3, Z_N - 0.5, 0.62), (42.3, Z_S + 0.5, 0.62)]:
        m.b.add_cyl(W(gx, 0.55, gz), W(gx, 3.15, gz), 0.16, 0.18, segs=10, color=(0.62, 0.65, 0.68), mat_id=MAT_STEEL)
        for sz in (-0.30, 0.30):
            m.b.add_cyl(W(gx, rad, gz + sz - 0.14), W(gx, rad, gz + sz + 0.14), rad, rad, segs=14, color=(0.12, 0.13, 0.14), mat_id=MAT_POLYMER)

    # --- VISUAL: NORTH-SIDE ORANGE INFLATABLE EMERGENCY SLIDE (Plane_Terminal_MW3.jpg!) ---
    dy_s, dz_s = -PL, z_bot - z_top
    L_slide = math.hypot(dy_s, dz_s)
    pitch_s = math.atan2(PL, abs(dz_s))
    cy_s, cz_s = 0.5 * PL, 0.5 * (z_top + z_bot)
    m.b.add_box(W(31.2, cy_s, cz_s), (0.88, 0.14, 0.5 * L_slide), C_SLIDE_CHUTE, MAT_POLYMER, rot_xyz=(pitch_s, 0.0, 0.0))
    for sx in (30.15, 32.25):
        m.b.add_cyl(W(sx, PL + 0.16, z_top), W(sx, 0.26, z_bot), 0.32, 0.32, segs=16, color=C_SLIDE_ORANGE, mat_id=MAT_POLYMER)
    m.b.add_cyl(W(30.0, 0.24, z_bot), W(32.4, 0.24, z_bot), 0.28, 0.28, segs=14, color=C_SLIDE_ORANGE, mat_id=MAT_POLYMER)
    m.b.add_cyl(W(30.0, PL + 0.12, z_top), W(32.4, PL + 0.12, z_top), 0.26, 0.26, segs=14, color=C_SLIDE_ORANGE, mat_id=MAT_POLYMER)

    # --- VISUAL: SOUTH-SIDE DIAGONAL BOARDING RAMP (clear of starboard wing leading edge!) ---
    rdx, rdz = rx1 - rx0, rz1 - rz0
    yaw_r = math.atan2(rdz, rdx)
    for i in range(14):
        t = (i + 0.5) / 14.0
        px = rx0 + rdx * t
        pz = rz0 + rdz * t
        py = PL * (1.0 - t)
        _add_rbox(m.b, px, py - 0.10, pz, 0.34, 0.10, 0.90, (0.44, 0.46, 0.49), MAT_STEEL, yaw=yaw_r)
    for side in (-0.92, 0.92):
        nx, nz = -math.sin(yaw_r) * side, math.cos(yaw_r) * side
        # Start handrails & stringers flush at t=0.16..0.98 with 4 vertical stanchions & mid-rail (ZERO top overhang!)
        t_top, t_bot = 0.16, 0.98
        tx0, tz0 = rx0 + rdx * t_top, rz0 + rdz * t_top
        tx1, tz1 = rx0 + rdx * t_bot, rz0 + rdz * t_bot
        ys0, ys1 = PL * (1.0 - t_top), PL * (1.0 - t_bot)
        m.b.add_cyl(W(tx0 + nx, ys0 + 0.88, tz0 + nz), W(tx1 + nx, ys1 + 0.88, tz1 + nz), 0.038, 0.038, segs=8, color=C_YELLOW_RAIL, mat_id=MAT_STEEL)
        m.b.add_cyl(W(tx0 + nx, ys0 + 0.44, tz0 + nz), W(tx1 + nx, ys1 + 0.44, tz1 + nz), 0.024, 0.024, segs=8, color=C_YELLOW_RAIL, mat_id=MAT_STEEL)
        m.b.add_cyl(W(tx0 + nx, ys0 - 0.08, tz0 + nz), W(tx1 + nx, ys1 - 0.02, tz1 + nz), 0.085, 0.085, segs=8, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        for tk_r in (t_top, 0.43, 0.70, t_bot):
            px_r, pz_r = rx0 + rdx * tk_r + nx, rz0 + rdz * tk_r + nz
            py_r = PL * (1.0 - tk_r)
            m.b.add_cyl(W(px_r, py_r - 0.08, pz_r), W(px_r, py_r + 0.88, pz_r), 0.028, 0.028, segs=8, color=C_CLAD_DARK, mat_id=MAT_STEEL)


# ==============================================================================
#  HERO AIRCRAFT 2: SMOOTH CONTINUOUS LOFTED BOEING 747-400 WIDEBODY (EXTERIOR!)
# ==============================================================================
def _build_boeing_747_exterior(m):
    """
    Smooth Continuous 26-Station Lofted Boeing 747-400 Widebody (ZERO double-cylinder step!):
      - Seamless blended upper-deck hump, recessed 6-pane dark cockpit windshield, forward L1 blue door,
        curved blue cheatline flush on fuselage, nose-to-tail cabin windows, pylon-mounted 4 turbofans!
    """
    if m.spec_only:
        return
    ext = m.ext
    CZ = -10.48
    CY = 5.45

    # Continuous lofted cross-section profile (x, r_side, y_bot, y_top, hump_blend)
    stations = [
        ( 56.6, 0.15, 4.78, 5.08, 0.00),
        ( 57.4, 0.95, 3.85, 5.85, 0.00),
        ( 58.8, 1.82, 3.00, 6.72, 0.05),
        ( 60.8, 2.58, 2.38, 7.62, 0.25),
        ( 63.0, 3.12, 2.12, 8.75, 0.65),
        ( 65.5, 3.38, 2.05, 10.15, 1.00),
        ( 70.0, 3.40, 2.05, 10.40, 1.00),
        ( 76.0, 3.40, 2.05, 10.40, 1.00),
        ( 82.0, 3.40, 2.05, 10.35, 0.95),
        ( 86.5, 3.40, 2.05, 9.75, 0.62),
        ( 90.5, 3.40, 2.05, 9.02, 0.20),
        ( 94.0, 3.40, 2.05, 8.85, 0.00),
        (104.0, 3.40, 2.05, 8.85, 0.00),
        (113.5, 3.35, 2.12, 8.85, 0.00),
        (119.5, 2.25, 3.45, 8.35, 0.00),
        (124.5, 1.05, 4.95, 7.55, 0.00),
        (127.0, 0.32, 5.85, 6.95, 0.00),
    ]
    n_ring = 24
    bm = bmesh.new()
    rings = []
    for (sx, rz, yb, yt, hump) in stations:
        ym = 0.5 * (yb + yt)
        ry_lo = max(0.10, CY - yb)
        ry_hi = max(0.10, yt - CY)
        ring = []
        for k in range(n_ring):
            ang = (k / float(n_ring)) * 2.0 * math.pi
            ca, sa = math.cos(ang), math.sin(ang)
            if sa >= 0.0:
                # Upper half narrows smoothly over the 747 upper-deck hump!
                w_scale = 1.0 - hump * 0.24 * (sa ** 1.4)
                py = CY + ry_hi * sa
                pz = CZ + rz * ca * w_scale
            else:
                py = CY + ry_lo * sa
                pz = CZ + rz * ca
            ring.append(bm.verts.new(W(sx, py, pz)))
        rings.append(ring)
    for si in range(len(rings) - 1):
        r0, r1 = rings[si], rings[si + 1]
        for k in range(n_ring):
            kn = (k + 1) % n_ring
            bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(tuple(rings[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ext._finalize_bm(bm, C_PLANE_WHITE, MAT_STRUCT, smooth_deg=48.0)

    # Smooth rounded white Boeing 747 nose radome + prominent flush 6-pane wraparound upper-deck cockpit windshield!
    ext.add_cyl(W(57.2, 4.92, CZ), W(56.55, 4.92, CZ), 0.78, 0.36, segs=18, color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    # Helper: evaluate exact lofted 747 hull point (sx, py, pz) at station X and ring angle (0=+Z, pi/2=+Y, pi=-Z)
    def _eval_747_pt(sx_q, ang_q, out_off=0.0):
        for si_q in range(len(stations) - 1):
            x0q, rz0q, yb0q, yt0q, h0q = stations[si_q]
            x1q, rz1q, yb1q, yt1q, h1q = stations[si_q + 1]
            if x0q - 1e-4 <= sx_q <= x1q + 1e-4:
                tq = max(0.0, min(1.0, (sx_q - x0q) / max(1e-5, x1q - x0q)))
                rzq = rz0q + (rz1q - rz0q) * tq
                ybq = yb0q + (yb1q - yb0q) * tq
                ytq = yt0q + (yt1q - yt0q) * tq
                hq  = h0q  + (h1q  - h0q)  * tq
                caq, saq = math.cos(ang_q), math.sin(ang_q)
                if saq >= 0.0:
                    ryq = max(0.10, ytq - CY)
                    wsq = 1.0 - hq * 0.24 * (saq ** 1.4)
                    pyq = CY + (ryq + out_off) * saq
                    pzq = CZ + (rzq * wsq + out_off) * caq
                else:
                    ryq = max(0.10, CY - ybq)
                    pyq = CY + (ryq + out_off) * saq
                    pzq = CZ + (rzq + out_off) * caq
                return (sx_q, pyq, pzq)
        return (sx_q, CY, CZ)

    # Helper: exact horizontal-section Z radius on the 747 upper-deck loft at any (sx, py)
    def _eval_747_side_z(sx_q, py_q, out_off=0.0):
        for si_q in range(len(stations) - 1):
            x0q, rz0q, yb0q, yt0q, h0q = stations[si_q]
            x1q, rz1q, yb1q, yt1q, h1q = stations[si_q + 1]
            if x0q - 1e-4 <= sx_q <= x1q + 1e-4:
                tq = max(0.0, min(1.0, (sx_q - x0q) / max(1e-5, x1q - x0q)))
                rzq = rz0q + (rz1q - rz0q) * tq
                ybq = yb0q + (yb1q - yb0q) * tq
                ytq = yt0q + (yt1q - yt0q) * tq
                hq  = h0q  + (h1q  - h0q)  * tq
                if py_q >= CY:
                    ryq = max(0.10, ytq - CY)
                    saq = max(0.0, min(0.985, (py_q - CY) / ryq))
                    caq = math.sqrt(max(0.0, 1.0 - saq * saq))
                    wsq = 1.0 - hq * 0.24 * (saq ** 1.4)
                    return rzq * caq * wsq + out_off
                else:
                    ryq = max(0.10, CY - ybq)
                    saq = max(0.0, min(0.985, (CY - py_q) / ryq))
                    caq = math.sqrt(max(0.0, 1.0 - saq * saq))
                    return rzq * caq + out_off
        return 1.2 + out_off

    # Iconic bold dark 6-pane wraparound Boeing 747 upper-deck flight-deck windshield (matte dark charcoal, zero sun washout!)
    # Sits right ahead of the wx=66..84 upper-deck cabin windows (Y=8.50) wrapping smoothly around the steep brow!
    bm_ws = bmesh.new()
    # Explicit verified (x0, x1, u0, u1) pairs along both Port (-Z) and Starboard (+Z) brow curves
    for sgn in (-1.0, 1.0):
        # Pane 0: Front Windshield, Pane 1: Corner Brow Window, Pane 2: Side Flight-Deck Window (ahead of wx=66!)
        pane_defs = [
            (62.25, 63.10, 0.05, 0.42),
            (63.22, 64.12, 0.46, 0.80),
            (64.26, 65.24, 0.84, 1.00),
        ]
        for (px0, px1, f0, f1) in pane_defs:
            def _brow_pt(px, frac, v, o):
                py_w = 8.12 + 0.62 * v  # Steep front/side brow matching upper-deck cabin windows (8.22..8.78)!
                sx_w = px + 0.52 * v * (1.0 - 0.65 * frac)
                rz_s = _eval_747_side_z(sx_w, py_w, out_off=o)
                pz_w = CZ + sgn * (rz_s * math.sin(frac * 0.5 * math.pi))
                return (sx_w - o * (1.0 - 0.65 * frac), py_w + o * 0.25 * (1.0 - frac), pz_w)
            corners = [(px0, f0, 0.0), (px1, f1, 0.0), (px1, f1, 1.0), (px0, f0, 1.0)]
            vo = [bm_ws.verts.new(W(*_brow_pt(cx_p, cf_p, cv_p, 0.14))) for (cx_p, cf_p, cv_p) in corners]
            vi = [bm_ws.verts.new(W(*_brow_pt(cx_p, cf_p, cv_p, -0.02))) for (cx_p, cf_p, cv_p) in corners]
            if sgn > 0:
                bm_ws.faces.new((vo[0], vo[1], vo[2], vo[3]))
                bm_ws.faces.new((vi[3], vi[2], vi[1], vi[0]))
            else:
                bm_ws.faces.new((vo[3], vo[2], vo[1], vo[0]))
                bm_ws.faces.new((vi[0], vi[1], vi[2], vi[3]))
            for ei in range(4):
                en = (ei + 1) % 4
                bm_ws.faces.new((vi[ei], vi[en], vo[en], vo[ei]))
    bmesh.ops.recalc_face_normals(bm_ws, faces=bm_ws.faces)
    ext._finalize_bm(bm_ws, (0.025, 0.038, 0.058), MAT_ARCH, smooth_deg=15.0)

    # Smooth conformal lofted blue cheatline ribbon (strictly horizontal band hugging every hull station, ZERO seam kink!)
    bm_ch = bmesh.new()
    ch_xs = [59.6, 60.8, 63.0, 65.5, 70.0, 82.0, 94.0, 104.0, 113.5]
    for sgn in (-1.0, 1.0):
        r_bot, r_mid, r_top = [], [], []
        for sx_c in ch_xs:
            tap = min(1.0, max(0.45, (sx_c - 58.6) / 6.0))
            yb_c = CY - 0.36 * tap
            ym_c = CY + 0.12 * tap
            yt_c = CY + 0.62 * tap
            r_bot.append(bm_ch.verts.new(W(sx_c, yb_c, CZ + sgn * _eval_747_side_z(sx_c, yb_c, out_off=0.045))))
            r_mid.append(bm_ch.verts.new(W(sx_c, ym_c, CZ + sgn * _eval_747_side_z(sx_c, ym_c, out_off=0.045))))
            r_top.append(bm_ch.verts.new(W(sx_c, yt_c, CZ + sgn * _eval_747_side_z(sx_c, yt_c, out_off=0.045))))
        for ci in range(len(ch_xs) - 1):
            if sgn > 0:
                bm_ch.faces.new((r_bot[ci], r_bot[ci + 1], r_mid[ci + 1], r_mid[ci]))
                bm_ch.faces.new((r_mid[ci], r_mid[ci + 1], r_top[ci + 1], r_top[ci]))
            else:
                bm_ch.faces.new((r_bot[ci + 1], r_bot[ci], r_mid[ci], r_mid[ci + 1]))
                bm_ch.faces.new((r_mid[ci + 1], r_mid[ci], r_top[ci], r_top[ci + 1]))
    bmesh.ops.recalc_face_normals(bm_ch, faces=bm_ch.faces)
    ext._finalize_bm(bm_ch, C_PLANE_BLUE, MAT_ARCH, smooth_deg=35.0)

    for sgn in (-1.0, 1.0):
        # Clean flush L1 passenger door frame at X=65.0
        ext.add_box(W(65.0, CY + 0.16, CZ + sgn * 3.37), (0.38, 0.72, 0.04), (0.14, 0.18, 0.26), MAT_STRUCT)
        # Lower-deck nose passenger windows wrapping around the tapered forward nose!
        for (nwx, nrz) in [(60.0, 2.36), (61.5, 2.78), (63.0, 3.12)]:
            ext.add_box(W(nwx, CY + 0.40, CZ + sgn * (nrz + 0.05)), (0.26, 0.30, 0.05), (0.10, 0.14, 0.18), MAT_POLYMER)
        for wx in range(66, 114, 2):
            ext.add_box(W(wx, CY + 0.42, CZ + sgn * 3.43), (0.28, 0.32, 0.04), (0.12, 0.16, 0.20), MAT_POLYMER)
        for wx in range(66, 85, 2):
            ext.add_box(W(wx, CY + 3.05, CZ + sgn * 2.75), (0.24, 0.28, 0.04), (0.12, 0.16, 0.20), MAT_POLYMER)

    # Towering 19.8m swept blue tail fin + horizontal stabilizers + 64m cambered swept wings
    _orig_b = m.b
    m.b = m.ext
    m.add_swept_fin(115.5, CZ, CY + 2.2, 20.0, chord0=12.5, chord1=4.8, sweep=8.8,
                    thick0=0.84, thick1=0.28, axis='X', color_base=C_PLANE_BLUE, color_stripe=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.add_swept_wing(116.5, CZ, 125.0, CZ - 11.2, CY + 1.1, CY + 1.8, chord_root=5.4, chord_tip=2.0,
                     thick_root=0.45, thick_tip=0.16, chord_axis='X', color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.add_swept_wing(116.5, CZ, 125.0, CZ + 11.2, CY + 1.1, CY + 1.8, chord_root=5.4, chord_tip=2.0,
                     thick_root=0.45, thick_tip=0.16, chord_axis='X', color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.add_swept_wing(81.0, CZ - 3.0, 106.0, CZ - 32.0, 4.1, 6.2, chord_root=13.5, chord_tip=3.2,
                     thick_root=1.22, thick_tip=0.28, chord_axis='X', color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.add_swept_wing(81.0, CZ + 3.0, 106.0, CZ + 32.0, 4.1, 6.2, chord_root=13.5, chord_tip=3.2,
                     thick_root=1.22, thick_tip=0.28, chord_axis='X', color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
    m.b = _orig_b

    # 4 Pylon-Mounted High-Bypass Turbofan Engines with chrome lips, dark fans & exhaust cores
    for (ex, ez, ey, wy) in [
        (85.5, CZ - 11.5, 2.7, 4.7), (94.0, CZ - 20.5, 3.3, 5.4),
        (85.5, CZ + 11.5, 2.7, 4.7), (94.0, CZ + 20.5, 3.3, 5.4),
    ]:
        ext.add_cyl(W(ex - 2.4, ey, ez), W(ex + 2.4, ey, ez), 1.52, 1.34, segs=18, color=C_PLANE_WHITE, mat_id=MAT_STRUCT)
        ext.add_cyl(W(ex - 2.6, ey, ez), W(ex - 2.2, ey, ez), 1.54, 1.42, segs=18, color=(0.74, 0.76, 0.80), mat_id=MAT_STEEL)
        # Deep black turbofan intake face + spinner cone proud of front cylinder cap so intakes NEVER read as flat grey discs!
        ext.add_cyl(W(ex - 2.65, ey, ez), W(ex - 2.57, ey, ez), 1.32, 1.32, segs=18, color=(0.05, 0.06, 0.08), mat_id=MAT_POLYMER)
        ext.add_cyl(W(ex - 2.74, ey, ez), W(ex - 2.62, ey, ez), 0.14, 0.34, segs=12, color=(0.24, 0.26, 0.30), mat_id=MAT_STEEL)
        ext.add_cyl(W(ex + 2.4, ey, ez), W(ex + 3.6, ey, ez), 0.86, 0.56, segs=14, color=(0.24, 0.25, 0.28), mat_id=MAT_STEEL)
        ext.add_box(W(ex + 0.8, 0.5 * (ey + wy), ez), (2.4, 0.5 * (wy - ey) + 0.2, 0.28), C_PLANE_BELLY, MAT_STRUCT)

    # Nose & main landing gear down to tarmac Y=0.0
    for (gx, gz) in [(63.5, CZ), (92.0, CZ - 4.2), (92.0, CZ + 4.2)]:
        ext.add_cyl(W(gx, 0.7, gz), W(gx, 3.2, gz), 0.28, 0.28, segs=10, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        ext.add_box(W(gx, 0.65, gz), (0.85, 0.65, 0.65), (0.12, 0.13, 0.14), MAT_POLYMER)


# ==============================================================================
#  360-DEGREE OUTER ZAKHAEV AIRPORT WORLD (m.ext — V8.0 ZERO-GAP HORIZON!)
# ==============================================================================
def _build_outer_airport_world(m, hx, hz):
    """
    Rich 360-degree Moscow / Zakhaev International Airport outer vista:
      - Smooth continuous lofted Boeing 747-400 parked east of Gate 7
      - Double-wave smooth concrete wavy control building (17-seg curved mid-floor & roof ribbons!)
      - Distant scaled ATC Tower with slanted observation glass, catwalk railing & radar dome
      - Diagonal X-braced lattice construction cranes
      - ZERO-GAP 360-degree Moscow Spruce Forest (260 dense multi-tier conifers across ALL sectors!)
    """
    if m.spec_only:
        return
    ext = m.ext

    # 1. Giant Parked Boeing 747-400 Widebody (immediately east of Gate 7!)
    _build_boeing_747_exterior(m)

    # 2. Seamless Exterior Airfield Terrain Skirt + Outer Tarmac, Perimeter Aprons & Dual Runways (r = 340m)
    m.add_exterior_terrain_skirt(hx, hz, outer_r=320.0, ridge_amp=1.4,
                                 color_fn=lambda co, n: (0.22, 0.26, 0.18) if math.hypot(co.x, co.y) > 118.0 else (0.36, 0.37, 0.36),
                                 mat_id=MAT_CONC)
    ext.add_box(W(0.0, -0.22, 0.0), (340.0, 0.14, 340.0), (0.36, 0.37, 0.36), MAT_CONC)
    # Surrounding Russian pine-forest terrain rings outside the tarmac apron
    ext.add_box(W(0.0, -0.06, -210.0), (340.0, 0.08, 120.0), (0.20, 0.24, 0.16), MAT_SAND)
    ext.add_box(W(0.0, -0.06,  210.0), (340.0, 0.08, 120.0), (0.20, 0.24, 0.16), MAT_SAND)
    ext.add_box(W(-215.0, -0.06, 0.0), (120.0, 0.08, 220.0), (0.20, 0.24, 0.16), MAT_SAND)
    ext.add_box(W( 245.0, -0.06, 0.0), (110.0, 0.08, 220.0), (0.20, 0.24, 0.16), MAT_SAND)
    # Active runways & taxiways
    m.add_ext_runway(170.0,  0.0, length=360.0, width=32.0, axis='Z', markings=True)
    m.add_ext_runway(10.0, -145.0, length=320.0, width=28.0, axis='X', markings=True)
    m.add_ext_taxiway(62.0, 15.0, 145.0, 15.0, width=14.0)
    m.add_ext_taxiway(62.0, -35.0, 145.0, -35.0, width=14.0)

    # 3. ICONIC DOUBLE-WAVE SMOOTH CONCRETE MODERN AIRPORT CONTROL / GATE BUILDING (SW/South!)
    wx, wz = 20.0, 66.0
    # Ground floor concrete plinth + dark mullioned glass walls
    ext.add_box(W(wx, 0.35, wz), (14.2, 0.35, 8.6), (0.64, 0.63, 0.59), MAT_CONC, bevel=0.06)
    ext.add_box(W(wx, 7.80, wz), (13.0, 7.10, 7.2), (0.16, 0.25, 0.31), MAT_GLASS)
    # Crisp vertical dark steel structural columns & intermediate mullions spanning full height
    for mx in (-13.2, -8.8, -4.4, 0.0, 4.4, 8.8, 13.2):
        for mz in (-7.6, 7.6):
            ext.add_box(W(wx + mx, 8.20, wz + mz), (0.34, 7.80, 0.34), C_CLAD_DARK, MAT_STRUCT)
    # TWO PARALLEL SMOOTHLY CURVED 17-SEGMENT DOUBLE-WAVE CONCRETE SLABS (Mid-Floor & Cantilevered Roof!)
    for (base_y, amp, thick, depth) in [(7.6, 0.95, 0.52, 9.2), (16.4, 1.25, 0.56, 10.2)]:
        bm_w = bmesh.new()
        n_w = 17
        rings_w = []
        for wi in range(n_w + 1):
            t = (wi / float(n_w)) * 2.0 - 1.0
            rx = wx + t * 15.2
            ry = base_y + amp * math.cos(t * math.pi * 1.5)
            # 4-corner cross section extruded smoothly along the wave curve
            r_pts = [
                bm_w.verts.new(W(rx, ry - thick, wz - depth)),
                bm_w.verts.new(W(rx, ry - thick, wz + depth)),
                bm_w.verts.new(W(rx, ry + thick, wz + depth)),
                bm_w.verts.new(W(rx, ry + thick, wz - depth)),
            ]
            rings_w.append(r_pts)
        for wi in range(n_w):
            a, b_r = rings_w[wi], rings_w[wi + 1]
            for k in range(4):
                kn = (k + 1) % 4
                bm_w.faces.new((a[k], a[kn], b_r[kn], b_r[k]))
        bm_w.faces.new(tuple(reversed(rings_w[0])))
        bm_w.faces.new(tuple(rings_w[-1]))
        bmesh.ops.recalc_face_normals(bm_w, faces=bm_w.faces)
        ext._finalize_bm(bm_w, (0.72, 0.70, 0.66), MAT_CONC, smooth_deg=36.0)
    # Connecting 1-story glass concourse wing extending east from the wavy building
    m.add_ext_terminal_wing(58.0, 74.0, length=56.0, depth=18.0, height=9.5, axis='X', glass_dir=-1.0, jetbridges=2)

    # 4. DISTANT SCALED AIR TRAFFIC CONTROL (ATC) TOWER (SE/East skyline — X=112, Z=66!)
    tx, tz = 112.0, 66.0
    ext.add_cyl(W(tx, 0.0, tz), W(tx, 33.0, tz), 4.2, 2.8, segs=8, color=(0.64, 0.63, 0.59), mat_id=MAT_CONC)
    ext.add_cyl(W(tx, 33.0, tz), W(tx, 36.2, tz), 3.2, 5.4, segs=12, color=C_CLAD_DARK, mat_id=MAT_STRUCT)
    # Catwalk balcony ring & slanted dark observation cab glass + vertical mullions
    ext.add_cyl(W(tx, 36.2, tz), W(tx, 36.9, tz), 6.2, 6.2, segs=12, color=(0.56, 0.56, 0.54), mat_id=MAT_CONC)
    ext.add_cyl(W(tx, 36.9, tz), W(tx, 41.6, tz), 5.2, 6.6, segs=12, color=(0.14, 0.24, 0.30), mat_id=MAT_GLASS)
    for mi in range(8):
        ma = (mi / 8.0) * 2.0 * math.pi
        ext.add_cyl(W(tx + 5.25 * math.cos(ma), 36.9, tz + 5.25 * math.sin(ma)),
                    W(tx + 6.62 * math.cos(ma), 41.6, tz + 6.62 * math.sin(ma)), 0.14, 0.14, segs=6, color=C_CLAD_DARK, mat_id=MAT_STEEL)
    ext.add_cyl(W(tx, 41.6, tz), W(tx, 43.2, tz), 7.2, 6.0, segs=12, color=(0.70, 0.70, 0.68), mat_id=MAT_CONC)
    ext.add_cyl(W(tx, 43.2, tz), W(tx, 46.8, tz), 2.0, 1.3, segs=12, color=(0.86, 0.87, 0.88), mat_id=MAT_ARCH)
    for ax_o in (-2.2, 0.0, 2.2):
        h_a = 51.5 if ax_o == 0.0 else 48.2
        ext.add_cyl(W(tx + ax_o, 43.2, tz), W(tx + ax_o, h_a, tz), 0.14, 0.05, segs=6, color=(0.78, 0.24, 0.20), mat_id=MAT_STEEL)
    ext.add_box(W(tx, 51.7, tz), (0.34, 0.34, 0.34), (1.35, 0.22, 0.18), MAT_EMISS)

    # 5. DISTANT CONCOURSE WINGS, HANGARS & PARKED AIRLINERS (North, West & Far East)
    m.add_ext_terminal_wing(-18.0, -82.0, length=94.0, depth=24.0, height=12.5, axis='X', glass_dir=1.0, jetbridges=3)
    m.add_ext_terminal_wing(-96.0, 6.0, length=88.0, depth=26.0, height=13.0, axis='Z', glass_dir=1.0, jetbridges=3)
    m.add_ext_hangar(82.0, -96.0, length=46.0, width=32.0, height=15.0, axis='X')
    m.add_ext_hangar(-92.0, -78.0, length=42.0, width=28.0, height=14.0, axis='Z')
    m.add_ext_hangar(145.0, -18.0, length=48.0, width=30.0, height=14.5, axis='Z')
    m.add_distant_plane(96.0, -56.0, base_y=0.0, yaw=0.32, scale=1.08,
                        body_col=C_PLANE_WHITE, tail_col=C_PLANE_BLUE, target_ext=True)
    m.add_distant_plane(128.0, 54.0, base_y=0.0, yaw=-2.65, scale=0.95,
                        body_col=C_PLANE_WHITE, tail_col=C_PLANE_MAROON, target_ext=True)

    # 6. TRUE DIAGONAL X-BRACED OPEN-TRUSS STEEL LATTICE CONSTRUCTION CRANES!
    c_crane = (0.72, 0.56, 0.22)
    for (crx, crz, crh, cryaw) in [(116.0, 86.0, 44.0, 0.6), (138.0, 28.0, 48.0, -0.8), (122.0, -82.0, 42.0, 1.2)]:
        c_j, s_j = math.cos(cryaw), math.sin(cryaw)
        # 4 corner steel mast chords + alternating diagonal X-bracing struts along mast!
        for cxo in (-0.88, 0.88):
            for czo in (-0.88, 0.88):
                ext.add_box(W(crx + cxo, 0.5 * crh, crz + czo), (0.14, 0.5 * crh, 0.14), c_crane, MAT_STEEL)
        bay_h = 4.0
        for by in range(0, int(crh - 4), int(bay_h)):
            y_lo, y_hi = float(by), float(by + bay_h)
            ext.add_box(W(crx, y_hi, crz), (0.94, 0.09, 0.94), c_crane, MAT_STEEL)
            # True diagonal X-bracing on front/back and left/right mast faces
            ext.add_cyl(W(crx - 0.86, y_lo, crz - 0.86), W(crx + 0.86, y_hi, crz - 0.86), 0.07, 0.07, segs=5, color=c_crane, mat_id=MAT_STEEL)
            ext.add_cyl(W(crx + 0.86, y_lo, crz + 0.86), W(crx - 0.86, y_hi, crz + 0.86), 0.07, 0.07, segs=5, color=c_crane, mat_id=MAT_STEEL)
            ext.add_cyl(W(crx - 0.86, y_lo, crz + 0.86), W(crx - 0.86, y_hi, crz - 0.86), 0.07, 0.07, segs=5, color=c_crane, mat_id=MAT_STEEL)
            ext.add_cyl(W(crx + 0.86, y_lo, crz - 0.86), W(crx + 0.86, y_hi, crz + 0.86), 0.07, 0.07, segs=5, color=c_crane, mat_id=MAT_STEEL)
        # Operator cab + counter-jib concrete counterweight blocks
        ext.add_box(W(crx + 1.5 * c_j, crh - 2.6, crz + 1.5 * s_j), (1.1, 1.2, 1.0), (0.20, 0.28, 0.34), MAT_GLASS, rot_xyz=(0.0, cryaw, 0.0))
        ext.add_box(W(crx - 8.5 * c_j, crh - 1.2, crz - 8.5 * s_j), (2.4, 1.4, 1.2), (0.52, 0.52, 0.50), MAT_CONC, rot_xyz=(0.0, cryaw, 0.0))
        # Open 3-chord steel lattice jib boom + diagonal jib truss struts!
        for jo_y, jo_w in [(-1.9, 0.72), (-0.4, 0.0)]:
            if jo_w > 0:
                for side in (-jo_w, jo_w):
                    nx, nz = -s_j * side, c_j * side
                    ext.add_box(W(crx + 10.5 * c_j + nx, crh + jo_y, crz + 10.5 * s_j + nz), (21.5, 0.13, 0.13), c_crane, MAT_STEEL, rot_xyz=(0.0, cryaw, 0.0))
            else:
                ext.add_box(W(crx + 10.5 * c_j, crh + jo_y, crz + 10.5 * s_j), (21.0, 0.13, 0.13), c_crane, MAT_STEEL, rot_xyz=(0.0, cryaw, 0.0))
        for jd in range(-8, 30, 4):
            d0, d1 = float(jd), float(jd + 4)
            for side in (-0.72, 0.72):
                nx, nz = -s_j * side, c_j * side
                ext.add_cyl(W(crx + d0 * c_j + nx, crh - 1.9, crz + d0 * s_j + nz),
                            W(crx + d1 * c_j, crh - 0.4, crz + d1 * s_j), 0.06, 0.06, segs=5, color=c_crane, mat_id=MAT_STEEL)
        # Top apex pyramid & guy cables + hook cable
        ext.add_cyl(W(crx, crh, crz), W(crx, crh + 5.8, crz), 0.22, 0.12, segs=6, color=c_crane, mat_id=MAT_STEEL)
        ext.add_cyl(W(crx, crh + 5.5, crz), W(crx + 26.0 * c_j, crh - 0.5, crz + 26.0 * s_j), 0.08, 0.08, segs=6, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        ext.add_cyl(W(crx, crh + 5.5, crz), W(crx - 10.0 * c_j, crh - 0.5, crz - 10.0 * s_j), 0.08, 0.08, segs=6, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        ext.add_cyl(W(crx + 22.0 * c_j, crh - 1.8, crz + 22.0 * s_j), W(crx + 22.0 * c_j, crh - 14.0, crz + 22.0 * s_j), 0.06, 0.06, segs=6, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        ext.add_box(W(crx, crh + 6.1, crz), (0.36, 0.36, 0.36), (1.35, 0.22, 0.18), MAT_EMISS)

    # 7. Exterior Apron Floodlight Towers & Ground Service Vehicles
    for (fx, fz, ax, az) in [(78.0, 38.0, 45.0, 10.0), (80.0, -34.0, 45.0, -15.0), (-48.0, 56.0, -25.0, 20.0)]:
        m.add_ext_floodlight_tower(fx, fz, height=22.0, aim_x=ax, aim_z=az)
    m.add_ext_ground_vehicle(72.0, 28.0, yaw=0.45, kind='tanker', target_ext=True)
    m.add_ext_ground_vehicle(68.0, -26.0, yaw=-0.30, kind='tug', target_ext=True)

    # 8. ZERO-GAP 360-DEGREE MOSCOW SPRUCE FOREST BELTS (260 dense conifers in 4 concentric rings — ZERO bare horizon!)
    for i in range(260):
        ang = (i / 260.0) * 2.0 * math.pi + ((i * 17 % 11) - 5) * 0.007
        band = i % 4
        # Push far-east trees past the 747 & active runway (r = 185..245m) so EVERY 360-deg sightline hits pine treeline!
        is_east = (abs(ang) < 0.38 or abs(ang - 2.0 * math.pi) < 0.38)
        r_base = 192.0 if is_east else 132.0
        r = r_base + band * 18.0 + (i * 29 % 19)
        px = r * math.cos(ang)
        pz = r * math.sin(ang)
        # Exclude ALL outer buildings, arched hangars, concourse wings & ATC tower so ZERO trees clip any roof!
        excl = [
            (82.0, -96.0, 34.0, 26.0), (-92.0, -78.0, 26.0, 32.0), (145.0, -18.0, 28.0, 34.0),
            (-18.0, -82.0, 56.0, 22.0), (-96.0, 6.0, 24.0, 54.0), (58.0, 74.0, 38.0, 20.0),
            (112.0, 66.0, 18.0, 18.0),
        ]
        if any(abs(px - ex) < rx and abs(pz - ez) < rz for (ex, ez, rx, rz) in excl):
            continue
        h_tree = 18.0 + (i * 19 % 16) + band * 3.5 + (6.0 if is_east else 0.0)
        rad_t = 5.0 + (i * 7 % 4) * 0.80
        _add_organic_conifer(ext, px, 0.0, pz, height=h_tree, radius=rad_t, seed=i, tiers=5, branches_per_tier=6)


def _add_clustered_crate_colliders(m, crates):
    """Build all 71 exact visual LD3 ULD crates AND emit compact merged AABB colliders per spatial stack."""
    # Group crates into spatial clusters (crates within 2.4m XZ and same vertical tier merge cleanly)
    used = [False] * len(crates)
    clusters = []
    for i, c in enumerate(crates):
        if used[i]:
            continue
        cx, y0, cz, L, Wd, H, yaw = c
        # BFS connected components of touching crates in the same horizontal band (max span <= 6.2m to keep gaps open!)
        stack = [i]
        used[i] = True
        comp = [c]
        bx0, bx1 = cx - 0.5 * L, cx + 0.5 * L
        bz0, bz1 = cz - 0.5 * Wd, cz + 0.5 * Wd
        while stack:
            cur = stack.pop()
            ccx, cy0, ccz, cL, cW, cH, cyaw = crates[cur]
            for j, o in enumerate(crates):
                if used[j]:
                    continue
                ocx, oy0, ocz, oL, oW, oH, oyaw = o
                # Only merge if touching (dist < 2.25m) AND merged footprint stays compact (<= 4.4m)
                if math.hypot(ocx - ccx, ocz - ccz) < 2.25:
                    nbx0 = min(bx0, ocx - 0.5 * oL)
                    nbx1 = max(bx1, ocx + 0.5 * oL)
                    nbz0 = min(bz0, ocz - 0.5 * oW)
                    nbz1 = max(bz1, ocz + 0.5 * oW)
                    if (nbx1 - nbx0) <= 4.35 and (nbz1 - nbz0) <= 4.35:
                        used[j] = True
                        stack.append(j)
                        comp.append(o)
                        bx0, bx1, bz0, bz1 = nbx0, nbx1, nbz0, nbz1
        clusters.append(comp)

    # Emit visual geometry for ALL 71 crates at exact CAD coordinates & yaws
    if not m.spec_only:
        for idx, (cx, y0, cz, L, Wd, H, yaw) in enumerate(crates):
            _add_uld_crate(m.b, cx, y0, cz, L, Wd, H, yaw, variant=idx)

    # Emit compact solid colliders per cluster (1 AABB per cluster, height = max top in cluster)
    for ci, comp in enumerate(clusters):
        x0 = min(c[0] - 0.5 * max(abs(c[3] * math.cos(c[6])), abs(c[4] * math.sin(c[6]))) for c in comp)
        x1 = max(c[0] + 0.5 * max(abs(c[3] * math.cos(c[6])), abs(c[4] * math.sin(c[6]))) for c in comp)
        z0 = min(c[2] - 0.5 * max(abs(c[3] * math.sin(c[6])), abs(c[4] * math.cos(c[6]))) for c in comp)
        z1 = max(c[2] + 0.5 * max(abs(c[3] * math.sin(c[6])), abs(c[4] * math.cos(c[6]))) for c in comp)
        y0 = min(c[1] for c in comp)
        if y0 < 2.2:
            y0 = 0.0  # Ground stacked apron crates solidly down to tarmac!
        y1 = max(c[1] + c[5] for c in comp)
        m.col(x0, x1, y0, y1, z0, z1, COL_STEEL, label=f"uld_cluster_{ci}")


# ==============================================================================
#  MASTER BUILDER: EXACT 1:1 MW2 TERMINAL V7 ("CONCOURSE")
# ==============================================================================
def build_concourse(spec_only=False):
    hx, hz = 62.0, 45.5
    m = MapBuilder("concourse", hx, hz, spec_only=spec_only)

    U    = 3.66    # Exact MW2 Upper Concourse floor (144 in)
    PL   = 4.00    # Boeing 727 cabin floor
    MR   = 6.70    # Red Top Roof deck (304 in)
    CEIL = 9.90    # Towering 6.24m Upper Concourse ceiling
    LCL  = 10.70   # Towering 10.7m Double-Height Lower Lounge skylight hall
    DOME = 15.80   # Towering 12.14m Atrium curved glass clerestory drum

    # ==========================================================================
    #  0. PLAYABLE GROUND TARMAC & INTERIOR FLOORS + PAINTED APRON MARKINGS
    # ==========================================================================
    def _ground_col(x, z):
        # Lower Lounge polished marble floor (X=14.9..46.0, Z=-39.5..-13.8)
        if 14.8 <= x <= 46.0 and -39.6 <= z <= -13.7:
            # Dark granite border strips around marble tile fields (Flight_Status_Room_Terminal_MW3.jpg!)
            if (21.5 <= x <= 23.2) or (31.5 <= x <= 33.2) or (-21.0 <= z <= -19.8):
                return (0.28, 0.30, 0.32)
            # Warm cream sunlit center field vs cool grey stone aisle
            return C_MARBLE_LT if (z > -26.5 and x > 22.0) else C_MARBLE_GRY
        # Apron & Gate 7 weathered airport tarmac concrete
        return (0.49, 0.50, 0.48)

    def _ground_mat(x, z):
        return MAT_CONC

    m.add_playable_floor_grid(hx, hz, _ground_col, _ground_mat, nx=48, nz=36)

    # Painted Apron Tarmac Markings (Bare_Load_Screen_Terminal_MW2.jpg, Plane_Terminal_MW3.jpg, Terminal_Promo1_CODO.jpg)
    if not m.spec_only:
        # Flush 2cm painted white diagonal-hatched cargo bays!
        hatch_bays = [
            (22.0, 32.0,  2.0,  9.5),   # North-center Apron ULD bay
            (43.0, 52.5, -11.5, -3.0),  # NE Apron ULD bay
            (41.5, 54.0,  6.5, 13.5),   # Plane North-wing bay
            (41.5, 56.0, 17.5, 28.5),   # Plane South-wing bay
            (18.0, 31.0, 22.5, 29.5),   # South Jetbridge / Ramp bay
            (54.0, 60.5, -6.5,  8.5),   # Fuel truck / Gate 5 bay
        ]
        for (x0, x1, z0, z1) in hatch_bays:
            # Perimeter white border frame
            m.b.add_box(W(0.5 * (x0 + x1), 0.012, z0), (0.5 * (x1 - x0), 0.012, 0.14), C_TARMAC_WHITE, MAT_ARCH)
            m.b.add_box(W(0.5 * (x0 + x1), 0.012, z1), (0.5 * (x1 - x0), 0.012, 0.14), C_TARMAC_WHITE, MAT_ARCH)
            m.b.add_box(W(x0, 0.012, 0.5 * (z0 + z1)), (0.14, 0.012, 0.5 * (z1 - z0)), C_TARMAC_WHITE, MAT_ARCH)
            m.b.add_box(W(x1, 0.012, 0.5 * (z0 + z1)), (0.14, 0.012, 0.5 * (z1 - z0)), C_TARMAC_WHITE, MAT_ARCH)
            # Crisp diagonal white hatch stripes inside each bay
            span_x, span_z = x1 - x0, z1 - z0
            n_st = max(4, int((span_x + span_z) / 1.6))
            for k in range(1, n_st):
                # Diagonal line x - x0 + z - z0 = d
                d = k * 1.55
                pts = []
                # Intersect with rectangle [0..span_x] x [0..span_z]
                if 0 <= d <= span_x: pts.append((x0 + d, z0))
                if 0 <= d - span_z <= span_x: pts.append((x0 + d - span_z, z1))
                if 0 < d < span_z: pts.append((x0, z0 + d))
                if 0 < d - span_x < span_z: pts.append((x1, z0 + d - span_x))
                if len(pts) >= 2:
                    (ax, az), (bx, bz) = pts[0], pts[1]
                    ln = math.hypot(bx - ax, bz - az)
                    if ln > 0.6:
                        yaw = math.atan2(bz - az, bx - ax)
                        _add_rbox(m.b, 0.5 * (ax + bx), 0.012, 0.5 * (az + bz), 0.5 * ln, 0.010, 0.14, C_TARMAC_WHITE, MAT_ARCH, yaw=yaw)

        # Yellow Gate 6 / Gate 5 safety parking boxes & aircraft nose lead-in taxi line
        for (yx0, yx1, yz0, yz1) in [(11.5, 19.5, 1.5, 8.5), (30.0, 39.5, -10.5, -4.5), (53.5, 60.0, -35.0, -25.0)]:
            m.b.add_box(W(0.5 * (yx0 + yx1), 0.015, yz0), (0.5 * (yx1 - yx0), 0.014, 0.10), C_TARMAC_YEL, MAT_ARCH)
            m.b.add_box(W(0.5 * (yx0 + yx1), 0.015, yz1), (0.5 * (yx1 - yx0), 0.014, 0.10), C_TARMAC_YEL, MAT_ARCH)
            m.b.add_box(W(yx0, 0.015, 0.5 * (yz0 + yz1)), (0.10, 0.014, 0.5 * (yz1 - yz0)), C_TARMAC_YEL, MAT_ARCH)
            m.b.add_box(W(yx1, 0.015, 0.5 * (yz0 + yz1)), (0.10, 0.014, 0.5 * (yz1 - yz0)), C_TARMAC_YEL, MAT_ARCH)
        # Aircraft nose centerline yellow taxi stripe under Plane & out to East tarmac
        m.b.add_box(W(38.0, 0.014, 14.72), (22.0, 0.012, 0.14), C_TARMAC_YEL, MAT_ARCH)
        # Red safety border stripe right along Glass Hallway / Apron curb
        m.b.add_box(W(8.2, 0.014, 6.0), (0.14, 0.012, 18.0), (0.74, 0.22, 0.18), MAT_ARCH)
    # ==========================================================================
    #  1. UPPER CONCOURSE STRUCTURAL FLOOR SLABS (Y = 0..3.66 solid base under interior)
    # ==========================================================================
    # Security + West Wing floor (X=-59.0..-33.8, Z=-11.5..+21.6)
    m.box(-59.0, -33.8, 0.0, U, -11.5, 21.7, C_TERRAZZO, MAT_CONC, COL_CONC, label="flr_security")
    # Atrium + Gift Shop + Burger Town + Bookstore + Glass Hallway main upper concourse deck
    m.box(-34.5,   6.5, 0.0, U, -40.5, 31.8, C_TERRAZZO, MAT_CONC, COL_CONC, label="flr_main_upper")
    # South Lobby & SW diagonal floor (X=-44.6..+6.55, Z=21.7..44.8)
    m.box(-44.6, -33.8, 0.0, U,  21.7, 31.8, C_TERRAZZO, MAT_CONC, COL_CONC, label="flr_giftshop_sw")
    m.box(-20.5,   6.55, 0.0, U, 31.8, 44.8, C_TERRAZZO, MAT_CONC, COL_CONC, label="flr_south_lobby")
    # Diagonal SW Atrium corner floor triangle (-33.8, 31.8) -> (-20.5, 44.8) -> (-20.5, 31.8)
    m.col(-33.8, -20.5, 0.0, U, 31.8, 44.8, COL_CONC, label="flr_sw_diag")
    if not m.spec_only:
        _add_poly_prism(m.b, [(-33.82, 31.81), (-20.48, 31.81), (-20.48, 44.81)], 0.0, U, C_TERRAZZO, MAT_CONC)
    # Upper Lounge balcony deck (X=6.5..10.2, Z=-39.5..-13.8)
    m.box(6.5, 10.2, 0.0, U, -39.5, -13.8, C_TERRAZZO, MAT_CONC, COL_CONC, label="flr_upper_lounge")
    # North Upper Mezzanine Balcony Overlook (X=10.2..38.0, Z=-39.5..-34.2) — overlooking Lower Lounge!
    m.box(10.2, 15.2, 0.0, U, -39.5, -31.1, C_TERRAZZO, MAT_CONC, COL_CONC, label="flr_lounge_nw_balc")
    m.box(10.2, 15.2, 0.0, U, -24.5, -13.8, C_TERRAZZO, MAT_CONC, COL_CONC, label="flr_lounge_sw_balc")

    # Zone-Specific Decorative Upper Floor Overlays (Zero Z-fighting: raised +0.014m!)
    if not m.spec_only:
        # A. BURGER TOWN ICONIC 2-ZONE LIGHT/DARK CHECKERED TILE PLAZA (Burger_Town_Area_Terminal_MW3.jpg!)
        bt_tile = 1.65
        for ix in range(18):
            tx0 = -30.0 + ix * bt_tile
            if tx0 >= -0.4: break
            for iz in range(11):
                tz0 = -37.8 + iz * bt_tile
                if tz0 >= -20.2: break
                dark = ((ix + iz) % 2 == 0)
                col_t = (0.38, 0.41, 0.42) if dark else (0.78, 0.80, 0.78)
                m.b.add_box(W(tx0 + 0.5 * bt_tile, U + 0.012, tz0 + 0.5 * bt_tile),
                            (0.5 * bt_tile - 0.01, 0.012, 0.5 * bt_tile - 0.01), col_t, MAT_CONC)
        # B. BOOKSTORE / CENTER STORE (traube) DARK CHARCOAL CARPET + LIGHT OAK ISLAND (Center_Store_Terminal_MW3.jpg!)
        m.b.add_box(W(-7.3, U + 0.014, -11.0), (7.8, 0.014, 9.0), C_CARPET_DARK, MAT_CLOTH)
        m.b.add_box(W(-7.8, U + 0.022, -11.0), (3.4, 0.010, 3.8), C_OAK_LIGHT, MAT_WOOD_M)
        # South Duty-Free Shop dark carpet
        m.b.add_box(W(-5.2, U + 0.014, 13.4), (5.6, 0.014, 5.7), (0.24, 0.25, 0.28), MAT_CLOTH)
    # ==========================================================================
    #  2. ZONE 1: SECURITY CHECKPOINT (West: X=-58.87..-33.72, Z=-9.39..+20.09)
    # ==========================================================================
    # Outer Security Perimeter Walls (exact slice_y4_0_upper.png!)
    m.box(-59.3, -58.87, U, CEIL, -11.5, 21.7, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="sec_w_wall")
    m.box(-59.3, -34.5,  U, CEIL, -11.9, -11.48, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="sec_n_wall")
    m.box(-59.3, -44.6,  U, CEIL,  21.4,  21.9, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="sec_s_wall")
    # Recessed North & South interior security alcoves
    m.box(-58.87, -55.31, U, CEIL, -11.48, -6.93, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="sec_nw_buttress")
    m.box(-46.12, -28.69, U, CEIL, -11.48, -6.93, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="sec_ne_buttress")
    m.box(-58.87, -50.74, U, CEIL,  17.67, 21.66, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="sec_sw_buttress")
    # Twin Concrete Security Portal Wall (X=-44.40..-42.90) with TWO wide open lanes: Z=[-4.49..+3.06] & Z=[+6.52..+15.00]
    m.box(-44.40, -42.90, U, CEIL, -6.93, -4.49, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="sec_portal_n")
    m.box(-44.40, -42.90, U, CEIL,  3.06,  6.52, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="sec_portal_mid")
    m.box(-44.40, -42.90, U, CEIL, 15.00, 17.67, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="sec_portal_s")
    # Portal overhead header lintels above the 2 open security lanes (Y = U+3.8..CEIL)
    m.box(-44.40, -42.90, U + 3.8, CEIL, -4.49, 15.00, C_CLAD_DARK, MAT_STRUCT)
    # 2 Twin BREAKABLE Glass Screening Partition Bays (EXACT CAD glass coords: X=-38.55..-32.85!)
    for (gz_a, gz_b, lbl) in [(-1.98, 0.80, "sec_glass_n"), (8.60, 11.37, "sec_glass_s")]:
        # Dynamic shatterable COL_GLASS panes (shoot or knife to shatter open!)
        m.col(-38.50, -35.75, U + 0.08, U + 2.60, gz_a - 0.04, gz_a + 0.04, COL_GLASS, label=f"{lbl}_a1")
        m.col(-35.65, -32.90, U + 0.08, U + 2.60, gz_a - 0.04, gz_a + 0.04, COL_GLASS, label=f"{lbl}_a2")
        m.col(-38.50, -35.75, U + 0.08, U + 2.60, gz_b - 0.04, gz_b + 0.04, COL_GLASS, label=f"{lbl}_b1")
        m.col(-35.65, -32.90, U + 0.08, U + 2.60, gz_b - 0.04, gz_b + 0.04, COL_GLASS, label=f"{lbl}_b2")
        m.col(-40.56, -40.48, U + 0.08, U + 2.60, gz_a + 0.05, gz_b - 0.05, COL_GLASS, label=f"{lbl}_w")
        if not m.spec_only:
            # Aluminum glass frame posts, top & base rails
            for gx in (-38.55, -35.7, -32.85):
                m.b.add_box(W(gx, U + 1.32, gz_a), (0.06, 1.32, 0.08), C_MULLION, MAT_STEEL)
                m.b.add_box(W(gx, U + 1.32, gz_b), (0.06, 1.32, 0.08), C_MULLION, MAT_STEEL)
            for gz in (gz_a, gz_b):
                m.b.add_box(W(-35.7, U + 2.64, gz), (2.90, 0.05, 0.08), C_MULLION, MAT_STEEL)
                m.b.add_box(W(-35.7, U + 0.05, gz), (2.90, 0.05, 0.08), C_MULLION, MAT_STEEL)
            m.b.add_box(W(-40.52, U + 2.64, 0.5 * (gz_a + gz_b)), (0.08, 0.05, 0.5 * (gz_b - gz_a)), C_MULLION, MAT_STEEL)
            m.b.add_box(W(-40.52, U + 0.05, 0.5 * (gz_a + gz_b)), (0.08, 0.05, 0.5 * (gz_b - gz_a)), C_MULLION, MAT_STEEL)
            for gz in (gz_a, gz_b):
                m.b.add_box(W(-40.52, U + 1.32, gz), (0.08, 1.32, 0.06), C_MULLION, MAT_STEEL)
    # 4 Exact CAD X-Ray Scanners + 4 Metal Detector Arches!
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["xray_scanner"]):
        _add_xray_bay(m, cx, cz, y0=U, label=f"xray_{i}")
    # Security Check-in Counter & Glowing Blue Monitor Bank along West wall
    m.box(-58.4, -56.2, U, U + 1.05, -4.5, 4.0, (0.34, 0.36, 0.40), MAT_STRUCT, COL_CONC, label="sec_desk_n")
    m.box(-58.4, -56.2, U, U + 1.05,  6.5, 15.0, (0.34, 0.36, 0.40), MAT_STRUCT, COL_CONC, label="sec_desk_s")
    if not m.spec_only:
        for sz in (-3.0, -0.5, 2.0, 8.0, 10.5, 13.0):
            m.b.add_box(W(-58.5, U + 3.05, sz), (0.08, 0.44, 0.72), (0.09, 0.10, 0.12), MAT_POLYMER)
            _add_sign_panel(m.b, -58.405, U + 3.05, sz, 1.32, 0.76, (1.0, 0.0), UV_CHECKIN_SCR, mat_id=MAT_SCREEN, boost=0.72)
        # Crisp bilingual SECURITY CHECK / ПУНКТ ПРОВЕРКИ БЕЗОПАСНОСТИ fascia banners flush on West & East faces of portal lintels!
        for sec_lz in (-0.72, 10.76):
            _add_sign_panel(m.b, -44.44, U + 4.46, sec_lz, 5.20, 1.08, (-1.0, 0.0), UV_SEC_BANNER, mat_id=MAT_SCREEN, boost=0.78, frame_col=(0.12, 0.14, 0.17))
            _add_sign_panel(m.b, -42.86, U + 4.46, sec_lz, 5.20, 1.08, ( 1.0, 0.0), UV_SEC_BANNER, mat_id=MAT_SCREEN, boost=0.78, frame_col=(0.12, 0.14, 0.17))
        # Framed Terminal Directory Map + Travel Wall Art in Security North & South walls!
        _add_sign_panel(m.b, -46.5, U + 2.35, -11.42, 2.35, 1.55, (0.0, 1.0), UV_TERM_MAP, mat_id=MAT_SCREEN, boost=0.68, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, -52.5, U + 2.40, -11.42, 1.55, 1.55, (0.0, 1.0), UV_PIC_ALPS, mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, -39.5, U + 2.40, -11.42, 1.55, 1.55, (0.0, 1.0), UV_PIC_JET,  mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, -51.5, U + 2.40,  21.34, 1.55, 1.55, (0.0,-1.0), UV_PIC_BASIL, mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
    # Security structural columns (exact CAD)
    _add_grooved_column(m, -34.5, -6.15, U, CEIL, w=1.55, label="sec_col_ne")
    _add_grooved_column(m, -34.5,  4.78, U, CEIL, w=1.55, label="sec_col_mid")

    # ==========================================================================
    #  3. ZONE 2: CENTRAL ATRIUM, INDOOR PINE TREE, CURVED GLASS DOME, GIFT SHOP & SOUTH LOBBY
    # ==========================================================================
    # Giant Indoor Pine Tree in Central Square Planter (X=-24.71..-20.87, Z=3.01..6.66)
    _add_atrium_pine_tree(m, -22.79, 4.84, y0=U)
    # KASIMIRA Luxury Boutique Glass Kiosk -> HOLLOW 4-SIDED BREAKABLE COL_GLASS + crisp KASIMIRA fascia & posters!
    m.box(-23.77, -21.34, U, U + 0.84, 15.11, 17.74, C_CLAD_DARK, MAT_STRUCT, COL_STEEL, label="kasimira_base")
    m.box(-23.85, -21.26, U + 2.74, U + 3.12, 15.03, 17.82, C_CLAD_DARK, MAT_STRUCT, COL_STEEL, label="kasimira_canopy")
    m.col(-23.70, -21.40, U + 0.86, U + 2.72, 15.10, 15.18, COL_GLASS, label="kasimira_gl_n")
    m.col(-23.70, -21.40, U + 0.86, U + 2.72, 17.66, 17.74, COL_GLASS, label="kasimira_gl_s")
    m.col(-23.78, -23.70, U + 0.86, U + 2.72, 15.18, 17.66, COL_GLASS, label="kasimira_gl_w")
    m.col(-21.40, -21.32, U + 0.86, U + 2.72, 15.18, 17.66, COL_GLASS, label="kasimira_gl_e")
    for idx_kp, (px, pz, ph) in enumerate([(-23.1, 15.9, 0.96), (-22.0, 16.9, 1.06), (-22.6, 16.4, 1.00)]):
        m.col(px - 0.23, px + 0.23, U + 0.84, U + ph + 0.24, pz - 0.23, pz + 0.23, COL_STEEL, label=f"kasimira_ped_{idx_kp}")
    if not m.spec_only:
        # Crisp KASIMIRA fascia headers on all 4 sides of the canopy!
        _add_sign_panel(m.b, -22.55, U + 2.93, 15.01, 2.38, 0.34, (0.0, -1.0), UV_KASIMIRA_HDR, mat_id=MAT_SCREEN, boost=0.72)
        _add_sign_panel(m.b, -22.55, U + 2.93, 17.84, 2.38, 0.34, (0.0,  1.0), UV_KASIMIRA_HDR, mat_id=MAT_SCREEN, boost=0.72)
        _add_sign_panel(m.b, -23.87, U + 2.93, 16.42, 2.58, 0.34, (-1.0, 0.0), UV_KASIMIRA_HDR, mat_id=MAT_SCREEN, boost=0.72)
        _add_sign_panel(m.b, -21.24, U + 2.93, 16.42, 2.58, 0.34, ( 1.0, 0.0), UV_KASIMIRA_HDR, mat_id=MAT_SCREEN, boost=0.72)
        for kx in (-23.74, -21.36):
            for kz in (15.14, 17.70):
                m.b.add_box(W(kx, U + 1.44, kz), (0.06, 1.44, 0.06), C_CLAD_DARK, MAT_STEEL)
        # Interior luxury display pedestals (all rising cleanly above U+0.84 counter, zero poster occlusion!) + opaque glossy amber flacons
        for (px, pz, ph) in [(-23.1, 15.9, 0.96), (-22.0, 16.9, 1.06), (-22.6, 16.4, 1.00)]:
            m.b.add_box(W(px, U + 0.5 * ph, pz), (0.22, 0.5 * ph, 0.22), (0.88, 0.86, 0.82), MAT_ARCH, bevel=0.01)
            m.b.add_box(W(px, U + ph + 0.08, pz), (0.11, 0.08, 0.07), (0.76, 0.48, 0.14), MAT_STEEL, bevel=0.015)
            m.b.add_cyl(W(px, U + ph + 0.16, pz), W(px, U + ph + 0.24, pz), 0.036, 0.036, segs=10, color=(0.88, 0.74, 0.32), mat_id=MAT_STEEL)
        # Uncropped KASIMIRA DUTY FREE perfume editorial poster centered cleanly BELOW kiosk canopy (U+1.04..U+2.64!)
        _add_sign_panel(m.b, -22.60, U + 1.84, 17.91, 1.68, 1.60, (0.0, -1.0), UV_KASIMIRA_AD, mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, -22.82, U + 2.55, 19.60, 1.95, 2.95, (0.0,  1.0), UV_OREL_WATCH,  mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
    # South Atrium Inverted-T Concrete Pillar (X=-25.00..-20.64, Z=17.97..19.54)
    m.box(-25.00, -20.64, U, CEIL, 17.97, 19.54, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="atrium_t_pillar")
    # Atrium Structural Grooved Columns (exact CAD)
    _add_grooved_column(m, -22.78, -10.12, U, CEIL, w=1.60, label="atrium_col_n")
    _add_grooved_column(m, -22.93,  30.09, U, CEIL, w=1.55, fids=True, label="atrium_col_s")

    # SW GIFT SHOP ALCOVE (X=-44.64..-31.99, Z=17.67..31.81) — glazed storefront, stocked shelves & warm downlights!
    m.box(-44.64, -43.06, U, CEIL, 17.67, 31.81, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="gift_w_wall")
    m.box(-44.64, -33.82, U, CEIL, 31.40, 31.90, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="gift_s_wall")
    # 2 Framed BREAKABLE Gift Shop North storefront windows (shoot or knife to open!)
    m.col(-42.75, -40.55, U + 0.08, U + 3.16, 17.68, 17.76, COL_GLASS, label="gift_n_glass_w")
    m.col(-40.45, -38.25, U + 0.08, U + 3.16, 17.68, 17.76, COL_GLASS, label="gift_n_glass_e")
    m.box(-35.31, -34.92, U, CEIL, 17.76, 24.12, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="gift_e_wall_n")
    m.box(-35.31, -34.92, U, CEIL, 26.20, 30.25, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="gift_e_wall_s")
    m.box(-43.06, -35.31, U, CEIL, 27.45, 27.95, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="gift_back_wall")
    m.box(-42.8, -41.1, U, U + 1.05, 20.9, 27.2, C_OAK_LIGHT, MAT_WOOD_M, COL_WOOD, label="gift_counter")
    m.col(-34.80, -33.50, U, U + 1.14, 25.60, 30.40, COL_WOOD, label="sw_checkin_desk")
    if not m.spec_only:
        # Glazed north storefront header fascia, dark steel mullions & stocked gift shelves
        m.b.add_box(W(-40.5, U + 3.45, 17.72), (2.5, 0.28, 0.16), C_CLAD_DARK, MAT_STRUCT)
        for gx in (-42.8, -40.5, -38.2):
            m.b.add_box(W(gx, U + 1.60, 17.72), (0.06, 1.60, 0.08), C_MULLION, MAT_STEEL)
        m.b.add_box(W(-39.1, U + 1.20, 27.18), (3.4, 1.20, 0.24), C_OAK_LIGHT, MAT_WOOD_M)
        for sy in (0.65, 1.25, 1.85):
            for bi in range(8):
                m.b.add_box(W(-42.0 + bi * 0.82, U + sy + 0.14, 27.02), (0.20, 0.14, 0.14),
                            [(0.64, 0.22, 0.20), (0.22, 0.42, 0.58), (0.78, 0.68, 0.30)][bi % 3], MAT_ARCH)
        m.b.add_box(W(-39.1, CEIL - 0.14, 22.8), (3.8, 0.06, 4.4), (0.86, 0.84, 0.80), MAT_ARCH)
        m.b.add_box(W(-39.1, CEIL - 0.22, 22.8), (2.2, 0.025, 0.18), (0.92, 0.84, 0.68), MAT_EMISS)
        # SW Atrium Check-In Counter, Illuminated Flight Screens & Retail Display Kiosk (Shot 07 fidelity!)
        m.b.add_box(W(-34.15, U + 0.54, 28.0), (0.62, 0.54, 2.35), C_OAK_LIGHT, MAT_WOOD_M, bevel=0.02)
        m.b.add_box(W(-34.15, U + 1.10, 28.0), (0.68, 0.04, 2.40), (0.84, 0.83, 0.80), MAT_ARCH)
        for cz_scr in (26.6, 28.0, 29.4):
            m.b.add_box(W(-34.55, U + 2.85, cz_scr), (0.06, 0.36, 0.54), (0.10, 0.12, 0.15), MAT_POLYMER)
            _add_sign_panel(m.b, -34.47, U + 2.85, cz_scr, 0.94, 0.60, (1.0, 0.0), UV_CHECKIN_SCR, mat_id=MAT_SCREEN, boost=0.72)
            m.b.add_box(W(-34.05, U + 1.24, cz_scr), (0.18, 0.13, 0.22), (0.12, 0.13, 0.15), MAT_POLYMER)
            m.b.add_box(W(-33.94, U + 1.38, cz_scr), (0.04, 0.09, 0.16), (0.18, 0.50, 0.72), MAT_EMISS)
        # Bold illuminated ОРЕЛ DUTY FREE / CHECK-IN fascia above SW check-in counter (visible in Shot 07!)
        _add_sign_panel(m.b, -34.46, U + 3.82, 28.0, 4.20, 0.64, (1.0, 0.0), UV_INFO_SIGN, mat_id=MAT_SCREEN, boost=0.78, frame_col=(0.12, 0.14, 0.17))
        _add_sign_panel(m.b, -34.46, U + 2.35, 32.8, 1.50, 2.30, (1.0, 0.0), UV_OREL_WATCH, mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        # Framed Gift Shop & South Lobby wall art gallery + Terminal Directory Map!
        _add_sign_panel(m.b, -39.1, U + 3.45, 17.61, 4.40, 0.52, (0.0, -1.0), UV_KASIMIRA_HDR, mat_id=MAT_SCREEN, boost=0.72)
        _add_sign_panel(m.b, -43.00, U + 2.35, 22.8, 2.40, 1.60, (1.0,  0.0), UV_MAG_WALL,   mat_id=MAT_SIGN, boost=0.88, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, -12.5, U + 2.50, 44.34, 2.35, 1.55, (0.0, -1.0), UV_TERM_MAP,   mat_id=MAT_SCREEN, boost=0.70, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,  -4.0, U + 2.50, 44.34, 1.75, 1.75, (0.0, -1.0), UV_PIC_WORLD,  mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,   1.8, U + 2.50, 44.34, 1.75, 1.75, (0.0, -1.0), UV_PIC_BASIL,  mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,   6.28, U + 2.60, 36.8, 1.95, 2.95, (-1.0, 0.0), UV_OREL_WATCH, mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,  -7.8, U + 2.55, 19.52, 2.20, 1.50, (0.0,  1.0), UV_MAG_WALL,   mat_id=MAT_SIGN, boost=0.88, frame_col=(0.14, 0.15, 0.17))
        # Overhead warm ceiling light rails in SW Diagonal Check-in Hall
        for (lx_sw, lz_sw) in [(-28.0, 27.0), (-26.5, 33.5), (-23.0, 38.5)]:
            m.b.add_box(W(lx_sw, CEIL - 0.08, lz_sw), (1.8, 0.04, 0.18), (0.90, 0.88, 0.84), MAT_EMISS)

    # ICONIC 45-DEGREE DIAGONAL SW GLASS CURTAIN FACADE (-33.82, 31.81) -> (-20.48, 44.81) WITH TOP TRANSOM HEADER!
    _add_diag_wall(m, -33.82, 31.81, -20.48, 44.81, U, U + 0.95, 0.50, C_CONC_EXT, MAT_CONC, COL_CONC, col_segs=24, label="sw_diag_curb")
    # 5 Individual 45-degree BREAKABLE COL_GLASS curtain panes between the SW diagonal steel mullions!
    for di_sw in range(5):
        t0_d = di_sw / 5.0
        t1_d = (di_sw + 1) / 5.0
        x0_d = -33.82 + 13.34 * t0_d
        x1_d = -33.82 + 13.34 * t1_d
        z0_d =  31.81 + 13.00 * t0_d
        z1_d =  31.81 + 13.00 * t1_d
        m.col(min(x0_d, x1_d) + 0.06, max(x0_d, x1_d) - 0.06, U + 0.96, CEIL - 0.16, min(z0_d, z1_d) + 0.06, max(z0_d, z1_d) - 0.06, COL_GLASS, label=f"sw_diag_glass_{di_sw}")
    if not m.spec_only:
        # Solid steel top fascia header + mid horizontal transom bar + structural vertical mullions (zero floating top!)
        _add_diag_wall(m, -33.82, 31.81, -20.48, 44.81, CEIL - 0.48, CEIL + 0.45, 0.62, C_CLAD_DARK, MAT_STRUCT)
        _add_diag_wall(m, -33.82, 31.81, -20.48, 44.81, U + 3.45, U + 3.68, 0.26, C_MULLION, MAT_STEEL)
        for t in (0.0, 0.20, 0.40, 0.60, 0.80, 1.0):
            mx = -33.82 + t * 13.34
            mz = 31.81 + t * 13.00
            m.b.add_box(W(mx, 0.5 * (U + CEIL), mz), (0.26, 0.5 * (CEIL - U), 0.26), C_CLAD_DARK, MAT_STRUCT)
    # SOUTH LOBBY / GATE WAITING HALL (X=-20.48..+6.55, Z=30.63..44.81)
    m.box(-20.48,   6.55, U, CEIL, 44.40, 44.90, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="slobby_s_wall")
    m.box(  6.35,   6.65, U, CEIL, 30.63, 44.81, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="slobby_e_wall")
    # Seal upper terminal wall above Gate 6 Jetbridge Vestibule (Z=17.42..26.58, Y=U+2.85..CEIL) so ZERO jagged cutout!
    m.box(  6.35,   6.65, U + 2.85, CEIL, 17.42, 26.58, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="slobby_vest_upper")
    # Sealed South Lobby East Window Bay (Z=26.53..30.63 — ZERO 0.66m gap! Grounded sill + 2 REAL BREAKABLE COL_GLASS panes!)
    m.box(  6.28,   6.62, U, U + 0.85, 26.53, 30.63, C_CONC_EXT, MAT_CONC, COL_CONC, label="slobby_e_sill")
    m.box(  6.35,   6.65, U + 3.45, CEIL, 26.53, 30.63, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="slobby_e_hdr")
    m.col(  6.44,   6.54, U + 0.88, U + 3.42, 26.62, 28.56, COL_GLASS, label="slobby_e_glass_n")
    m.col(  6.44,   6.54, U + 0.88, U + 3.42, 28.64, 30.56, COL_GLASS, label="slobby_e_glass_s")
    if not m.spec_only:
        for mz_sl in (26.58, 28.60, 30.60):
            m.b.add_box(W(6.48, U + 2.15, mz_sl), (0.14, 1.32, 0.08), C_MULLION, MAT_STEEL)
        m.b.add_box(W(6.48, U + 3.44, 28.58), (0.14, 0.08, 2.06), C_MULLION, MAT_STEEL)
        m.b.add_box(W(6.48, U + 0.88, 28.58), (0.14, 0.06, 2.06), C_MULLION, MAT_STEEL)
    # South Lobby north partitions flanking wide center doorway (X=-6.84..+3.65 open!)
    m.box(-10.97,  -6.84, U, CEIL, 30.50, 30.90, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="slobby_n_w")
    m.box(  3.65,   6.55, U, CEIL, 30.50, 30.90, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="slobby_n_e")
    m.box(-10.97, -10.56, U, CEIL, 30.63, 36.17, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="slobby_w_n")
    m.box(-10.97, -10.56, U, CEIL, 38.20, 42.84, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="slobby_w_s")
    # South Lobby center check-in desk (exact CAD: X=-3.25..-0.06, Z=33.17..34.24)
    m.box(-3.25, -0.06, U, U + 1.08, 33.17, 34.24, C_OAK_LIGHT, MAT_WOOD_M, COL_WOOD, label="slobby_desk")

    # ==========================================================================
    #  4. ZONE 3: BOOKSTORE / CENTER STORE ("traube") + MID-CUT + SOUTH DUTY-FREE
    #     (X = -15.2..+0.6, Z = -20.2..+19.3, Coffered Retail Ceiling Y = 8.10!)
    # ==========================================================================
    B_CEIL = 8.15
    # North Bookstore ("traube") Perimeter Walls with wide MW2 doorways (Center_Store_Terminal_MW3.jpg!)
    # North wall Z=-20.23 (open doorway X=-10.0..-6.0 into Burger Town!)
    m.box(-15.20, -10.00, U, CEIL, -20.35, -19.95, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bk_n_w")
    m.box( -6.00,  -3.17, U, CEIL, -20.35, -19.95, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bk_n_e")
    m.box(-10.00,  -6.00, U + 3.4, CEIL, -20.35, -19.95, C_CLAD_DARK, MAT_STRUCT)  # Door lintel
    # West wall X=-15.19 (open doorway Z=-11.34..-6.93 into Atrium!)
    m.box(-15.50, -15.10, U, CEIL, -20.23, -11.34, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bk_w_n")
    m.box(-15.50, -15.10, U, CEIL,  -6.93,  -1.93, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bk_w_s")
    # South wall of North Store Z=-1.93 (borders Central Mid-Cut!)
    m.box(-14.20,   0.45, U, CEIL,  -2.05,  -1.65, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bk_s_wall")
    # East wall X=+0.59 (open wide doorway Z=-9.63..-5.25 into Glass Hallway!)
    m.box(  0.35,   0.65, U, CEIL, -20.23,  -9.63, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bk_e_n")
    m.box(  0.35,   0.65, U, CEIL,  -5.25,  -1.65, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bk_e_s")
    # Center Store ("traube") Central Oak-Trimmed Cream Column + White-Panel Inlaid Oak L-Counter (Center_Store_Terminal_MW3.jpg!)
    _add_grooved_column(m, -7.8, -11.0, U, B_CEIL, w=1.35, label="bk_center_col")
    m.box(-10.4, -5.8, U, U + 1.06, -12.6, -11.7, C_OAK_LIGHT, MAT_WOOD_M, COL_WOOD, label="bk_checkout_n")
    m.box( -6.6, -5.8, U, U + 1.06, -12.6,  -9.2, C_OAK_LIGHT, MAT_WOOD_M, COL_WOOD, label="bk_checkout_e")
    # Solid colliders for Traube perimeter bookshelves, south credenza & corner potted ficus planters!
    m.col(-15.16, -14.56, U, U + 2.30, -19.4, -12.2, COL_WOOD, label="bk_shelf_w")
    m.col( -0.32,   0.26, U, U + 2.30, -19.0, -10.6, COL_WOOD, label="bk_shelf_e")
    m.col(-13.80,  -1.45, U, U + 1.05,  -2.80, -2.06, COL_WOOD, label="bk_credenza_s")
    m.col(-14.60, -13.80, U, U + 1.15,  -3.60, -2.80, COL_CONC, label="bk_ficus_w")
    m.col( -1.20,  -0.40, U, U + 1.15,  -3.60, -2.80, COL_CONC, label="bk_ficus_e")
    if not m.spec_only:
        # Warm blonde-oak column collar trims & crisp white-panel inlays on the L-shaped checkout counter!
        for sy_c in (0.28, 2.35, 3.85):
            m.b.add_box(W(-7.8, U + sy_c, -11.0), (0.72, 0.08, 0.72), C_OAK_LIGHT, MAT_WOOD_M)
        m.b.add_box(W(-8.1, U + 0.56, -12.64), (2.05, 0.36, 0.03), (0.88, 0.87, 0.84), MAT_ARCH)
        m.b.add_box(W(-5.76, U + 0.56, -10.9), (0.03, 0.36, 1.45), (0.88, 0.87, 0.84), MAT_ARCH)
        # Silver-white "traube" architectural frieze band + crisp "traube" grape-emblem store signage (Center_Store_MW3!)
        m.b.add_box(W(-7.3, U + 3.45, -19.88), (7.6, 0.34, 0.06), (0.84, 0.85, 0.87), MAT_ARCH)
        m.b.add_box(W(-7.3, U + 3.45,  -2.12), (7.4, 0.34, 0.06), (0.84, 0.85, 0.87), MAT_ARCH)
        _add_sign_panel(m.b, -7.3, U + 3.45, -19.80, 4.40, 0.64, (0.0,  1.0), UV_TRAUBE_SIGN, mat_id=MAT_SIGN, boost=0.92)
        _add_sign_panel(m.b, -7.3, U + 3.45, -20.02, 4.40, 0.64, (0.0, -1.0), UV_TRAUBE_SIGN, mat_id=MAT_SIGN, boost=0.92)
        _add_sign_panel(m.b, -7.3, U + 3.45,  -2.20, 4.40, 0.64, (0.0, -1.0), UV_TRAUBE_SIGN, mat_id=MAT_SIGN, boost=0.92)
        _add_sign_panel(m.b, -7.3, U + 3.45,  -1.98, 4.40, 0.64, (0.0,  1.0), UV_TRAUBE_SIGN, mat_id=MAT_SIGN, boost=0.92)
        # Magazine & book cover wall grids mounted above the West & East bookshelves!
        _add_sign_panel(m.b, -14.84, U + 2.86, -15.8, 2.80, 1.05, ( 1.0, 0.0), UV_MAG_WALL, mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,  -0.06, U + 2.86, -14.8, 2.80, 1.05, (-1.0, 0.0), UV_MAG_WALL, mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        # Framed monochrome fashion editorial portraits prominently mounted across Traube North, East & West walls!
        _add_sign_panel(m.b, -14.84, U + 2.05,  -6.8, 1.12, 1.72, ( 1.0, 0.0), UV_TRAUBE_P0, mat_id=MAT_SIGN, boost=0.92, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, -14.84, U + 2.05,  -4.8, 1.12, 1.72, ( 1.0, 0.0), UV_TRAUBE_P1, mat_id=MAT_SIGN, boost=0.92, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,  -0.06, U + 2.05,  -5.4, 1.12, 1.72, (-1.0, 0.0), UV_TRAUBE_P2, mat_id=MAT_SIGN, boost=0.92, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,  -0.06, U + 2.05, -10.2, 1.12, 1.72, (-1.0, 0.0), UV_TRAUBE_P0, mat_id=MAT_SIGN, boost=0.92, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,  -0.06, U + 2.05, -18.0, 1.12, 1.72, (-1.0, 0.0), UV_TRAUBE_P1, mat_id=MAT_SIGN, boost=0.92, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, -11.40, U + 2.05, -19.72, 1.12, 1.72, (0.0,  1.0), UV_TRAUBE_P0, mat_id=MAT_SIGN, boost=0.92, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,  -3.60, U + 2.05, -19.72, 1.12, 1.72, (0.0,  1.0), UV_TRAUBE_P2, mat_id=MAT_SIGN, boost=0.92, frame_col=(0.14, 0.15, 0.17))
        m.b.add_box(W(-10.6, U + 0.018, -5.6), (2.4, 0.008, 2.1), (0.48, 0.44, 0.38), MAT_CLOTH)
        # Dense realistic thin vertical book & magazine rows on West/East oak bookshelves (ZERO giant LEGO blocks!)
        book_cols = [(0.58, 0.20, 0.18), (0.20, 0.32, 0.48), (0.72, 0.58, 0.26), (0.24, 0.40, 0.28), (0.80, 0.78, 0.72), (0.34, 0.26, 0.22)]
        for (bx_w, bz_c, b_len, dir_x) in [(-14.88, -15.8, 3.6, 1.0), (-0.02, -14.8, 4.2, -1.0)]:
            m.b.add_box(W(bx_w, U + 1.15, bz_c), (0.26, 1.15, b_len), C_OAK_LIGHT, MAT_WOOD_M, bevel=0.02)
            for sy in (0.38, 0.78, 1.18, 1.58, 1.98):
                m.b.add_box(W(bx_w + dir_x * 0.18, U + sy, bz_c), (0.16, 0.025, b_len - 0.06), C_OAK_LIGHT, MAT_WOOD_M)
                n_bks = int(b_len * 7)
                for bi in range(n_bks):
                    tz = (bz_c - b_len + 0.18) + bi * ((2.0 * b_len - 0.36) / max(1, n_bks - 1))
                    bh = 0.11 + (bi % 3) * 0.02
                    m.b.add_box(W(bx_w + dir_x * 0.18, U + sy + bh + 0.01, tz), (0.09, bh, 0.032), book_cols[(bi * 3 + int(sy * 5)) % len(book_cols)], MAT_ARCH)
        # 3 POS cash register terminals + barcode readers along the L-counter
        for (rx, rz) in [(-9.5, -12.15), (-7.8, -12.15), (-6.2, -10.4)]:
            m.b.add_box(W(rx, U + 1.24, rz), (0.24, 0.17, 0.15), (0.15, 0.17, 0.19), MAT_POLYMER)
            m.b.add_box(W(rx, U + 1.26, rz + 0.08), (0.18, 0.11, 0.015), (0.22, 0.62, 0.84), MAT_EMISS)
    # Solid colliders for Bookstore freestanding magazine islands
    for idx_bs, (dx, dz) in enumerate([(-11.8, -6.8), (-3.8, -15.6)]):
        m.col(dx - 0.96, dx + 0.96, U, U + 0.95, dz - 0.56, dz + 0.56, COL_WOOD, label=f"bs_island_{idx_bs}")
    if not m.spec_only:
        # Freestanding low oak magazine/paperback islands with thin fanned magazine stacks (ZERO chunky domino blocks!)
        for (dx, dz) in [(-11.8, -6.8), (-3.8, -15.6)]:
            m.b.add_box(W(dx, U + 0.44, dz), (0.95, 0.42, 0.55), C_OAK_LIGHT, MAT_WOOD_M, bevel=0.02)
            m.b.add_box(W(dx, U + 0.88, dz), (0.98, 0.03, 0.58), (0.88, 0.87, 0.84), MAT_ARCH)
            for mi in range(5):
                mx = dx - 0.64 + mi * 0.32
                _add_rbox(m.b, mx, U + 0.924, dz - 0.16, 0.11, 0.014, 0.15, book_cols[mi % len(book_cols)], MAT_ARCH, yaw=((mi % 3) - 1) * 0.08)
                _add_rbox(m.b, mx + 0.01, U + 0.942, dz - 0.15, 0.10, 0.010, 0.14, (0.90, 0.89, 0.86), MAT_ARCH, yaw=(((mi + 1) % 3) - 1) * 0.09)
                _add_rbox(m.b, mx, U + 0.924, dz + 0.16, 0.11, 0.014, 0.15, book_cols[(mi + 2) % len(book_cols)], MAT_ARCH, yaw=(((mi + 2) % 3) - 1) * 0.07)
        # Crisp white-matted monochrome fashion editorial portraits + active flatscreen media TV along South wall!
        tr_uvs = [UV_TRAUBE_P0, UV_FIDS_WALL, UV_TRAUBE_P2]
        for pi, bx in enumerate((-12.4, -7.6, -2.8)):
            if pi == 1:
                # Center recessed dark flatscreen media TV showing live airport departures
                m.b.add_box(W(bx, U + 1.98, -2.16), (1.12, 0.66, 0.06), (0.10, 0.11, 0.13), MAT_POLYMER)
                _add_sign_panel(m.b, bx, U + 1.98, -2.23, 2.04, 1.16, (0.0, -1.0), UV_FIDS_WALL, mat_id=MAT_SCREEN, boost=0.72)
            else:
                # White-matted framed monochrome editorial fashion portrait
                m.b.add_box(W(bx, U + 1.98, -2.16), (0.82, 1.06, 0.04), (0.14, 0.15, 0.17), MAT_STRUCT)
                m.b.add_box(W(bx, U + 1.98, -2.19), (0.74, 0.98, 0.02), (0.92, 0.91, 0.89), MAT_ARCH)
                _add_sign_panel(m.b, bx, U + 1.98, -2.22, 1.24, 1.72, (0.0, -1.0), tr_uvs[pi], mat_id=MAT_SIGN, boost=0.92)
            # Neat oak credenza with dense thin vertical paperback spines (ZERO LEGO bricks!)
            m.b.add_box(W(bx, U + 0.48, -2.42), (1.35, 0.48, 0.34), C_OAK_LIGHT, MAT_WOOD_M)
            for bi in range(14):
                m.b.add_box(W(bx - 1.15 + bi * 0.17, U + 1.08, -2.42), (0.045, 0.12, 0.14), book_cols[(bi + pi) % len(book_cols)], MAT_ARCH)
        # Potted broad-leaf ficus plants flanking Bookstore corners
        for (fx, fz, sd) in [(-14.2, -3.2, 11), (-0.8, -3.2, 17)]:
            m.b.add_cyl(W(fx, U, fz), W(fx, U + 0.58, fz), 0.26, 0.32, segs=10, color=(0.56, 0.54, 0.50), mat_id=MAT_CONC)
            _add_organic_bush(m.b, fx, U + 0.56, fz, radius=0.46, height=0.76, seed=sd)
        # Bright coffered white ceiling + warm blonde-wood perimeter soffit + warm recessed downlights!
        m.b.add_box(W(-7.3, B_CEIL + 0.15, -11.0), (8.1, 0.15, 9.4), (0.88, 0.87, 0.84), MAT_ARCH)
        m.b.add_box(W(-7.3, B_CEIL - 0.18, -19.55), (7.9, 0.22, 0.65), C_OAK_LIGHT, MAT_WOOD_M)
        m.b.add_box(W(-7.3, B_CEIL - 0.18,  -2.45), (7.9, 0.22, 0.65), C_OAK_LIGHT, MAT_WOOD_M)
        for cz_b in (-17.0, -11.0, -5.0):
            m.b.add_box(W(-7.3, B_CEIL - 0.10, cz_b), (7.8, 0.12, 0.26), (0.84, 0.83, 0.80), MAT_ARCH)
            for dx_l in (-12.5, -7.5, -2.5):
                m.b.add_cyl(W(dx_l, B_CEIL - 0.16, cz_b + 0.65), W(dx_l, B_CEIL - 0.04, cz_b + 0.65), 0.16, 0.16, segs=10, color=(0.98, 0.90, 0.72), mat_id=MAT_EMISS)
    # South Duty-Free Shop (X=-10.95..+0.59, Z=7.49..19.29) — open mid-cut Z=-1.65..+7.49 stays 100% open!
    m.box(-14.20, -9.84, U, CEIL,  7.40,  7.70, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="df_n_w")
    m.box( -5.68,  0.59, U, CEIL,  7.40,  7.70, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="df_n_e")
    m.box(-10.95, -10.60, U, CEIL, 8.79, 17.97, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="df_w_wall")
    m.box(  0.35,   0.65, U, CEIL, 7.40, 13.95, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="df_e_wall")
    m.box(-15.42,   0.48, U, CEIL, 19.10, 19.45, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="df_s_wall")
    # Curved southern Duty-Free checkout counter (Z=19.4..22.5)
    m.box(-6.0, -1.0, U, U + 1.06, 19.45, 22.45, C_OAK_LIGHT, MAT_WOOD_M, COL_WOOD, label="df_s_counter")

    # ==========================================================================
    #  5. ZONE 4: BURGER TOWN (NW: X=-30.03..-0.29, Z=-39.38..-20.23, Skylight Plaza!)
    # ==========================================================================
    # Outer Burger Town Perimeter Walls (exact slice_y4_0_upper.png!)
    m.box(-30.40, -30.03, U, CEIL, -28.51, -11.34, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bt_w_wall")
    # Recessed Burger Town Kitchen behind service counter (open pass-through X=-25.40..-22.47, Y=U+1.10..U+2.58, Z=-33.30..-29.00!)
    m.box(-30.40, -25.40, U, CEIL, -35.20, -28.51, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bt_nw_notch")
    m.box(-25.40, -22.47, U, CEIL, -35.20, -33.30, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bt_kit_n_wall")
    m.box(-25.40, -22.47, U, CEIL, -29.00, -28.51, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bt_kit_s_wall")
    m.box(-25.40, -22.47, U + 2.58, CEIL, -33.30, -29.00, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bt_kit_hdr")
    m.box(-22.47, -12.31, U, CEIL, -37.90, -35.03, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bt_n_wall_w")
    m.box(-12.31,  -0.29, U, CEIL, -39.60, -37.70, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bt_n_wall_e")
    m.box( -0.45,  -0.15, U, CEIL, -39.60, -33.63, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bt_e_div_n")
    m.box( -0.45,  -0.15, U, CEIL, -22.04, -13.78, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="bt_e_div_s")
    # Burger Town NW Kitchen Counter & Pass-Through Wall (X=-27.54..-22.47)
    m.box(-27.80, -22.47, U, U + 1.08, -28.00, -27.15, (0.76, 0.22, 0.16), MAT_ARCH, COL_CONC, label="bt_counter_s")
    m.box(-23.00, -22.47, U, U + 1.08, -33.30, -29.00, (0.76, 0.22, 0.16), MAT_ARCH, COL_CONC, label="bt_counter_e")
    # 3 CAD Food Counter units & Diner Booths inside Burger Town (100% SOLID colliders!)
    for idx_fc, (fcx, fy0, fcz, fL, fW, fH, fyaw) in enumerate(PLACEMENTS["food_counter"]):
        _col_rbox(m, fcx, U, fcz, fL, fW, 1.12, fyaw, COL_STEEL, label=f"bt_food_cnt_{idx_fc}")
    for idx_tb, (tx_b, tz_b) in enumerate([(-19.5, -24.0), (-19.5, -32.2), (-15.5, -33.2)]):
        m.col(tx_b - 1.30, tx_b + 1.30, U, U + 0.96, tz_b - 0.82, tz_b + 0.82, COL_WOOD, label=f"bt_booth_{idx_tb}")
    if not m.spec_only:
        for (fcx, fy0, fcz, fL, fW, fH, fyaw) in PLACEMENTS["food_counter"]:
            _add_rbox(m.b, fcx, U + 0.55, fcz, 0.5 * fL, 0.55, 0.5 * fW, (0.78, 0.80, 0.82), MAT_STEEL, yaw=fyaw, bevel=0.02)
        # Authentic Burger Town red/cream service counter top, backlit red/yellow menu boards & dining booths!
        m.b.add_box(W(-25.13, U + 1.10, -27.58), (2.70, 0.04, 0.46), (0.88, 0.86, 0.80), MAT_ARCH)
        m.b.add_box(W(-22.74, U + 1.10, -31.15), (0.30, 0.04, 2.20), (0.88, 0.86, 0.80), MAT_ARCH)
        # Stainless interior kitchen back wall, prep counter, exhaust hood, heat-lamp & POS registers!
        m.b.add_box(W(-25.25, U + 1.35, -31.15), (0.12, 1.35, 2.15), (0.58, 0.60, 0.63), MAT_STEEL)
        m.b.add_box(W(-24.85, U + 0.52, -31.15), (0.42, 0.52, 2.05), (0.72, 0.74, 0.77), MAT_STEEL)
        m.b.add_box(W(-24.75, U + 2.22, -31.15), (0.52, 0.34, 1.85), (0.68, 0.70, 0.74), MAT_STEEL)  # Exhaust hood
        m.b.add_box(W(-23.85, U + 2.50, -31.15), (0.14, 0.04, 1.75), (0.98, 0.86, 0.62), MAT_EMISS)  # Warm kitchen lamp
        # 2 Black POS cash registers + stainless soda fountain dispenser on service counter!
        for rz_pos in (-32.10, -30.20):
            m.b.add_box(W(-22.74, U + 1.28, rz_pos), (0.18, 0.14, 0.22), (0.12, 0.13, 0.15), MAT_POLYMER, bevel=0.01)
            m.b.add_box(W(-22.68, U + 1.44, rz_pos), (0.04, 0.10, 0.16), (0.16, 0.44, 0.62), MAT_EMISS)
        m.b.add_box(W(-24.75, U + 1.42, -32.45), (0.28, 0.38, 0.36), (0.22, 0.24, 0.28), MAT_STEEL, bevel=0.01)
        # Crisp Iconic BURGER TOWN fascia + 3 illustrated backlit COMBO MEALS menu boards (Burger_Town_MW3!)
        m.b.add_box(W(-22.55, U + 3.35, -31.0), (0.28, 0.82, 3.85), (0.64, 0.14, 0.12), MAT_ARCH, bevel=0.02)
        # Giant BURGER TOWN banner across top of East service counter fascia
        _add_sign_panel(m.b, -22.24, U + 4.35, -31.0, 5.20, 1.38, (1.0, 0.0), UV_BT_SIGN, mat_id=MAT_SCREEN, boost=0.76, frame_col=(0.45, 0.10, 0.09))
        for (mz_b, mw_b, m_uv) in [(-32.02, 1.84, UV_BT_MENU_L), (-30.04, 1.62, UV_BT_MENU_R)]:
            m.b.add_box(W(-22.25, U + 3.06, mz_b), (0.04, 0.50, 0.5 * mw_b + 0.05), (0.12, 0.13, 0.15), MAT_STRUCT)
            _add_sign_panel(m.b, -22.20, U + 3.06, mz_b, mw_b, 0.92, (1.0, 0.0), m_uv, mat_id=MAT_SCREEN, boost=0.76)
        m.b.add_box(W(-25.20, U + 3.35, -27.30), (2.45, 0.82, 0.28), (0.64, 0.14, 0.12), MAT_ARCH, bevel=0.02)
        _add_sign_panel(m.b, -25.20, U + 3.35, -26.99, 4.65, 1.38, (0.0, 1.0), UV_BT_SIGN, mat_id=MAT_SCREEN, boost=0.78)
        # Framed aviation & travel wall posters in Burger Town dining plaza!
        _add_sign_panel(m.b, -17.4, U + 2.45, -34.96, 1.75, 1.75, (0.0, 1.0), UV_PIC_JET,   mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b,  -6.8, U + 2.45, -37.64, 1.75, 1.75, (0.0, 1.0), UV_PIC_ALPS,  mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, -29.96, U + 2.45, -21.5, 1.75, 1.75, (1.0, 0.0), UV_PIC_WORLD, mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        # Burger Town red diner booths & laminate dining tables — 100% GROUNDED plinth bases down to Y=U!
        for (tx_b, tz_b) in [(-19.5, -24.0), (-19.5, -32.2), (-15.5, -33.2)]:
            m.b.add_box(W(tx_b, U + 0.76, tz_b), (0.72, 0.04, 0.56), (0.86, 0.84, 0.78), MAT_ARCH, bevel=0.01)
            m.b.add_cyl(W(tx_b, U, tz_b), W(tx_b, U + 0.74, tz_b), 0.06, 0.06, segs=8, color=C_CLAD_DARK, mat_id=MAT_STEEL)
            m.b.add_box(W(tx_b, U + 0.02, tz_b), (0.30, 0.02, 0.30), C_CLAD_DARK, MAT_STEEL)
            for sgn_b in (-1.0, 1.0):
                # Solid grounded dark plinth base (Y=U..U+0.40) directly beneath every red diner booth!
                m.b.add_box(W(tx_b, U + 0.20, tz_b + sgn_b * 0.90), (0.68, 0.20, 0.24), (0.22, 0.16, 0.15), MAT_WOOD_M)
                m.b.add_box(W(tx_b, U + 0.44, tz_b + sgn_b * 0.86), (0.70, 0.06, 0.26), (0.66, 0.18, 0.16), MAT_CLOTH, bevel=0.02)
                m.b.add_box(W(tx_b, U + 0.74, tz_b + sgn_b * 1.08), (0.70, 0.32, 0.06), (0.66, 0.18, 0.16), MAT_CLOTH, bevel=0.02)
    # ICONIC BURGER TOWN "+"-SHAPED RAISED STONE PLANTER DIRECTLY UNDER THE SQUARE SKYLIGHT!
    # (oh_north_burger_lounge_gate7.png & Burger_Town_Area_Terminal_MW3.jpg!)
    m.box(-12.2, -7.8, U, U + 0.88, -29.6, -28.0, (0.64, 0.63, 0.60), MAT_CONC, COL_CONC, label="bt_plus_planter_x")
    m.box(-10.8, -9.2, U, U + 0.88, -31.0, -26.6, (0.64, 0.63, 0.60), MAT_CONC, COL_CONC, label="bt_plus_planter_z")
    if not m.spec_only:
        # Lush organic multi-frond shrubs sprouting from the "+" planter arms
        for idx_p, (px, pz) in enumerate([(-10.0, -28.8), (-11.35, -28.8), (-8.65, -28.8), (-10.0, -30.15), (-10.0, -27.45)]):
            _add_organic_bush(m.b, px, U + 0.86, pz, radius=0.58 if idx_p == 0 else 0.46, height=0.88 if idx_p == 0 else 0.68, seed=idx_p * 5 + 3)

    # Burger Town & Upper Lounge Iconic Grooved Cream Columns + Mounted Flight Status Boards (EXACT CAD!)
    _add_grooved_column(m, -15.75, -27.50, U, CEIL, w=1.65, fids=True, label="bt_col_w")
    _add_grooved_column(m,  -2.56, -27.50, U, CEIL, w=1.65, fids=True, label="bt_col_e")
    _add_grooved_column(m,   6.72, -27.50, U, CEIL, w=1.65, fids=True, label="ul_col_mid")
    if not m.spec_only:
        # Hanging crisp bilingual GATES 5-7 / A1 directional gantry sign positioned cleanly North of Traube soffit!
        m.b.add_box(W(-2.56, U + 4.35, -22.8), (3.45, 0.52, 0.14), (0.13, 0.15, 0.18), MAT_STRUCT)
        for sx_r in (-4.8, -0.3):
            m.b.add_cyl(W(sx_r, U + 4.86, -22.8), W(sx_r, CEIL, -22.8), 0.03, 0.03, segs=6, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        _add_sign_panel(m.b, -2.56, U + 4.35, -22.64, 6.70, 0.92, (0.0,  1.0), UV_GATES_DIR, mat_id=MAT_SCREEN, boost=0.76)
        _add_sign_panel(m.b, -2.56, U + 4.35, -22.96, 6.70, 0.92, (0.0, -1.0), UV_GATES_DIR, mat_id=MAT_SCREEN, boost=0.76)
    # ==========================================================================
    #  6. ZONE 5: UPPER LOUNGE & 3 PARALLEL BRUSHED-STAINLESS ESCALATORS
    #     (X = -0.29..+20.5, Z = -39.44..-13.78)
    # ==========================================================================
    # Upper Lounge North Wall
    m.box(-0.29, 16.71, U, LCL, -39.80, -39.35, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="ul_n_wall")
    # Upper Lounge T-Desk (low cover desk at X=4.2..7.8, Z=-29.5..-25.5, clear view of escalators!)
    m.box(4.2, 7.6, U, U + 1.05, -28.6, -26.4, (0.30, 0.33, 0.36), MAT_STRUCT, COL_CONC, label="ul_tdesk")
    # EXTENDED UPPER LOUNGE BALCONY OVERLOOK (pushed 5.0m EAST out to true slab edge X=15.12 + wraparound return rails!)
    # Smash ANY glass railing pane to drop straight into Lower Lounge!
    m.col(15.08, 15.16, U + 0.10, U + 1.14, -39.25, -35.25, COL_GLASS, label="ul_rail_n1")
    m.col(15.08, 15.16, U + 0.10, U + 1.14, -35.15, -31.18, COL_GLASS, label="ul_rail_n2")
    m.col(15.08, 15.16, U + 0.10, U + 1.14, -24.42, -19.35, COL_GLASS, label="ul_rail_s1")
    m.col(15.08, 15.16, U + 0.10, U + 1.14, -19.25, -14.20, COL_GLASS, label="ul_rail_s2")
    # Return breakable glass railings flanking the escalator stairwell along Z=-31.14 & Z=-24.46 (X=10.2..15.12!)
    m.col(10.22, 15.06, U + 0.10, U + 1.14, -31.18, -31.10, COL_GLASS, label="ul_rail_esc_n")
    m.col(10.22, 15.06, U + 0.10, U + 1.14, -24.50, -24.42, COL_GLASS, label="ul_rail_esc_s")
    if not m.spec_only:
        for (rz0, rz1) in [(-39.30, -31.14), (-24.46, -14.15)]:
            rmz = 0.5 * (rz0 + rz1)
            rhz = 0.5 * (rz1 - rz0)
            m.b.add_box(W(15.12, U + 1.18, rmz), (0.06, 0.04, rhz), (0.74, 0.76, 0.78), MAT_STEEL)
            m.b.add_box(W(15.12, U + 0.08, rmz), (0.08, 0.08, rhz), C_CLAD_DARK, MAT_STEEL)
            n_p = max(3, int(round((rz1 - rz0) / 1.8)))
            for pi in range(n_p + 1):
                pz = rz0 + pi * ((rz1 - rz0) / float(n_p))
                m.b.add_box(W(15.12, U + 0.60, pz), (0.045, 0.58, 0.045), (0.68, 0.70, 0.74), MAT_STEEL)
        # Return brushed-steel handrails & curb along escalator stairwell sides (X=10.2..15.12)
        for rz_ret in (-31.14, -24.46):
            m.b.add_box(W(12.66, U + 1.18, rz_ret), (2.46, 0.04, 0.06), (0.74, 0.76, 0.78), MAT_STEEL)
            m.b.add_box(W(12.66, U + 0.08, rz_ret), (2.46, 0.08, 0.08), C_CLAD_DARK, MAT_STEEL)
            for px_r in (10.24, 11.86, 13.48, 15.12):
                m.b.add_box(W(px_r, U + 0.60, rz_ret), (0.045, 0.58, 0.045), (0.68, 0.70, 0.74), MAT_STEEL)
    # 2 OUTER BRUSHED-STAINLESS ESCALATORS + WIDE CENTER WALKING STAIRCASE (Terminal_Promo2_CODO.jpg 1:1!)
    # Descending X=10.2 (Y=3.66) -> X=20.4 (Y=0.00), Z=[-31.08..-24.55]
    esc_steps = 10
    for i in range(esc_steps):
        t0 = i / float(esc_steps)
        t1 = (i + 1) / float(esc_steps)
        ex0 = 20.40 - (20.40 - 10.20) * t1
        ex1 = 20.40 - (20.40 - 10.20) * t0
        ey1 = U * t1
        ey0 = max(0.0, U * t0 - 0.15)
        m.col(ex0, ex1, ey0, ey1, -31.08, -24.55, COL_PROP, label=f"esc_step_{i}")
    # Solid stepped colliders along FULL length (X=10.2..20.4) of outer escalator balustrades AND inner lane dividers!
    for bi_e in range(5):
        t0 = bi_e / 5.0
        t1 = (bi_e + 1) / 5.0
        bx0 = 20.40 - 10.20 * t1
        bx1 = 20.40 - 10.20 * t0
        by_bot = max(0.0, U * t0 - 0.15)
        by_top = U * t1 + 1.04
        # Outer balustrades: cap top segment cleanly below U=3.66 where breakable ul_rail_esc_n/s guards the balcony!
        by_top_outer = min(by_top, U - 0.02) if bi_e >= 3 else by_top
        m.col(bx0, bx1, 0.0 if bi_e < 3 else by_bot, by_top_outer, -31.14, -30.98, COL_STEEL, label=f"esc_side_n{bi_e}")
        m.col(bx0, bx1, 0.0 if bi_e < 3 else by_bot, by_top_outer, -24.62, -24.46, COL_STEEL, label=f"esc_side_s{bi_e}")
        # Inner lane divider balustrades separating center staircase from North/South moving escalators
        m.col(bx0, bx1, by_bot, by_top, -29.06, -28.82, COL_STEEL, label=f"esc_mid_n{bi_e}")
        m.col(bx0, bx1, by_bot, by_top, -26.86, -26.60, COL_STEEL, label=f"esc_mid_s{bi_e}")
    if not m.spec_only:
        # Outer 2 brushed-stainless escalators + center concrete/terrazzo walking stairs with brushed handrails!
        lanes = [(-31.04, -29.02, True), (-28.86, -26.82, False), (-26.64, -24.60, True)]
        for (lz0, lz1, is_esc) in lanes:
            lmz = 0.5 * (lz0 + lz1)
            lw = 0.5 * (lz1 - lz0)
            for si in range(22):
                t = (si + 0.5) / 22.0
                sx = 20.40 - 10.20 * t
                sy = U * t
                if is_esc:
                    m.b.add_box(W(sx, sy - 0.11, lmz), (0.25, 0.11, lw - 0.08), (0.44, 0.46, 0.49), MAT_STEEL)
                    m.b.add_box(W(sx + 0.24, sy - 0.09, lmz), (0.025, 0.09, lw - 0.09), (0.20, 0.22, 0.25), MAT_STEEL)
                    m.b.add_box(W(sx + 0.22, sy + 0.008, lmz), (0.032, 0.010, lw - 0.12), C_YELLOW_RAIL, MAT_ARCH)
                else:
                    # Center terrazzo walking staircase with dark anti-slip nosing strips!
                    m.b.add_box(W(sx, sy - 0.12, lmz), (0.25, 0.12, lw - 0.06), C_TERRAZZO, MAT_CONC)
                    m.b.add_box(W(sx + 0.22, sy + 0.008, lmz), (0.030, 0.008, lw - 0.10), (0.22, 0.24, 0.26), MAT_STEEL)
            for sz_b in (lz0, lz1):
                ang_e = math.atan2(U, 10.20)
                L_e = math.hypot(10.20, U)
                m.b.add_box(W(15.30, 0.5 * U - 0.18, sz_b), (0.5 * L_e, 0.32, 0.08), (0.72, 0.75, 0.78), MAT_STEEL, rot_xyz=(0.0, 0.0, -ang_e))
                m.b.add_box(W(15.30, 0.5 * U + 0.56, sz_b), (0.5 * L_e, 0.46, 0.025), C_GLASS_TINT, MAT_GLASS, rot_xyz=(0.0, 0.0, -ang_e))
                m.b.add_box(W(15.30, 0.5 * U + 1.04, sz_b), (0.5 * L_e + 0.3, 0.045, 0.055), (0.10, 0.11, 0.13), MAT_POLYMER, rot_xyz=(0.0, 0.0, -ang_e))
    # ==========================================================================
    #  7. ZONE 6: LOWER LOUNGE (NE: X=14.94..45.96, Z=-39.44..-13.78, Y=0.0..10.70!)
    #     Matches Flight_Status_Room_Terminal_MW3.jpg & Terminal_Promo2_CODO.jpg 1:1!
    # ==========================================================================
    # Solid North & NW Walls (with elevated North Mezzanine Info/Shop facade!)
    m.box(16.71, 38.00, 0.0, LCL, -39.85, -39.44, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="ll_n_wall")
    m.box(37.95, 45.96, 0.0, LCL, -34.00, -33.55, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="ll_ne_step_wall")
    m.box(45.65, 46.10, 0.0, LCL, -33.60, -31.34, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="ll_e_pier_n")
    m.box(45.65, 46.10, 0.0, LCL, -23.29, -20.50, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="ll_e_pier_s")
    # Towering Floor-to-Ceiling EAST Glass Curtain Wall (X=45.71, Z=-31.34..-23.29 — ALL 9 PANES 100% BREAKABLE!)
    m.box(45.60, 45.84, 0.0, 0.90, -31.34, -23.29, C_CONC_EXT, MAT_CONC, COL_CONC, label="ll_e_curb")
    for idx_le, (za_l, zb_l) in enumerate([(-31.20, -28.66), (-28.54, -26.06), (-25.94, -23.40)]):
        m.col(45.68, 45.76, 0.94, 3.06, za_l, zb_l, COL_GLASS, label=f"ll_e_glass_{idx_le}")
        m.col(45.68, 45.76, 3.24, 6.72, za_l, zb_l, COL_GLASS, label=f"ll_e_glass_m{idx_le}")
        m.col(45.68, 45.76, 6.88, LCL - 0.26, za_l, zb_l, COL_GLASS, label=f"ll_e_glass_u{idx_le}")
    # Towering 45-DEGREE NE-SE GLASS CORNER WALL (38.33, -15.15) -> (45.70, -22.52) with SNACK BAR tucked inside!
    _add_diag_wall(m, 38.33, -15.15, 45.70, -22.52, 0.0, 0.90, 0.42, C_CONC_EXT, MAT_CONC, COL_CONC, col_segs=18, label="ll_diag_curb")
    # 9 Individual 45-degree BREAKABLE COL_GLASS panes (3 bays x 3 tiers) along the Lower Lounge diagonal corner!
    for di_l in range(3):
        t0_l = di_l / 3.0
        t1_l = (di_l + 1) / 3.0
        x0_l = 38.33 + 7.37 * t0_l
        x1_l = 38.33 + 7.37 * t1_l
        z0_l = -15.15 - 7.37 * t0_l
        z1_l = -15.15 - 7.37 * t1_l
        for ti_l, (ya_l, yb_l) in enumerate([(0.94, 3.06), (3.24, 6.72), (6.88, LCL - 0.26)]):
            m.col(min(x0_l, x1_l) + 0.06, max(x0_l, x1_l) - 0.06, ya_l, yb_l, min(z0_l, z1_l) + 0.06, max(z0_l, z1_l) - 0.06, COL_GLASS, label=f"ll_diag_gl_{di_l}_{ti_l}")
    # Towering Floor-to-Ceiling SOUTH Glass Curtain Wall (Z=-13.96, X=26.27..38.33 — ALL 11 PANES 100% BREAKABLE!)
    # WIDE OPEN DOUBLE SLIDING EXIT DOORS (X=29.08..33.39) + 3 lower + 4 mid + 4 upper BREAKABLE glass panes!
    m.col(26.40, 29.02, 0.04, 3.06, -14.00, -13.92, COL_GLASS, label="ll_s_glass_w0")
    m.col(33.45, 35.80, 0.04, 3.06, -14.00, -13.92, COL_GLASS, label="ll_s_glass_e0")
    m.col(35.90, 38.22, 0.04, 3.06, -14.00, -13.92, COL_GLASS, label="ll_s_glass_e1")
    for idx_ls, (xa_s, xb_s) in enumerate([(26.40, 29.02), (29.14, 33.33), (33.45, 35.80), (35.90, 38.22)]):
        m.col(xa_s, xb_s, 3.24, 6.72, -14.00, -13.92, COL_GLASS, label=f"ll_s_glass_m{idx_ls}")
        m.col(xa_s, xb_s, 6.88, LCL - 0.26, -14.00, -13.92, COL_GLASS, label=f"ll_s_glass_u{idx_ls}")
    # Solid South-West Wall (waist-high Y=7.62 parapet above Red Top Roof 6.70) + 4 BREAKABLE UPPER CLERESTORY WINDOWS!
    m.box(14.90, 26.27, 0.0, 7.62, -14.56, -13.78, (0.34, 0.36, 0.35), MAT_ARCH, COL_CONC, label="ll_sw_wall")
    for idx_cl, (xa_c, xb_c) in enumerate([(15.00, 16.44), (16.56, 19.74), (19.86, 23.04), (23.16, 26.15)]):
        m.col(xa_c, xb_c, 7.66, LCL - 0.26, -14.02, -13.94, COL_GLASS, label=f"ll_sw_clerestory_{idx_cl}")
    if not m.spec_only:
        # Bold dark-steel vertical mullions & horizontal transoms across Lower Lounge East, Diagonal & South glass walls!
        for mz in (-31.2, -28.6, -26.0, -23.4):
            m.b.add_box(W(45.72, 0.5 * LCL, mz), (0.16, 0.5 * LCL, 0.14), C_MULLION, MAT_STEEL)
        for ty in (3.15, 6.80, LCL - 0.18):
            m.b.add_box(W(45.72, ty, -27.32), (0.16, 0.11, 4.10), C_MULLION, MAT_STEEL)
            m.b.add_box(W(32.30, ty, -13.96), (6.05, 0.11, 0.16), C_MULLION, MAT_STEEL)
            _add_diag_wall(m, 38.33, -15.15, 45.70, -22.52, ty - 0.11, ty + 0.11, 0.20, C_MULLION, MAT_STEEL)
        for mx in (26.35, 29.08, 33.39, 35.85, 38.28):
            m.b.add_box(W(mx, 0.5 * LCL, -13.96), (0.14, 0.5 * LCL, 0.16), C_MULLION, MAT_STEEL)
        for t_d in (0.0, 0.33, 0.67, 1.0):
            m.b.add_box(W(38.33 + t_d * 7.37, 0.5 * LCL, -15.15 - t_d * 7.37), (0.16, 0.5 * LCL, 0.16), C_MULLION, MAT_STEEL)
        # Framed open double sliding glass tarmac exit doors + upper clerestory mullions
        m.b.add_box(W(31.24, 3.22, -13.96), (2.25, 0.16, 0.22), C_CLAD_DARK, MAT_STEEL)  # Automatic door motor header
        for clx in (16.5, 19.8, 23.1, 26.2):
            m.b.add_box(W(clx, 8.85, -13.98), (0.12, 1.85, 0.16), C_MULLION, MAT_STEEL)

    # 2 MASSIVE MARBLE-BASE GROOVED CREAM COLUMNS + DUAL BLACK FLIGHT STATUS BOARDS (EXACT CAD!)
    _add_grooved_column(m, 27.81, -30.45, 0.0, LCL, w=1.80, marble_base=True, fids=True, label="ll_col_n")
    _add_grooved_column(m, 27.81, -24.31, 0.0, LCL, w=1.80, marble_base=True, fids=True, label="ll_col_s")
    # Wall pilaster grooved column right beside the Departures Board (Flight_Status_Room_Terminal_MW3.jpg!)
    _add_grooved_column(m, 25.30, -15.10, 0.0, LCL, w=1.75, marble_base=True, fids=False, label="ll_col_sw")

    # 4 BLUE-LIT PAYPHONE BOOTHS + HUGE WALL "DEPARTURES" BOARD ABOVE THEM (Flight_Status_Room_Terminal_MW3.jpg!)
    _add_payphone_bank(m, 19.6, 24.2, -14.60, y0=0.0, face='N')
    if not m.spec_only:
        # Giant Crisp 2048x2048 "Departures / ВЫЛЕТ" FIDS Wall Board above payphones (Flight_Status_Room_MW3!)
        m.b.add_box(W(21.9, 4.50, -14.66), (2.38, 1.40, 0.10), (0.08, 0.09, 0.11), MAT_POLYMER, bevel=0.02)
        _add_sign_panel(m.b, 21.9, 4.50, -14.78, 4.56, 2.58, (0.0, -1.0), UV_FIDS_WALL, mat_id=MAT_SCREEN, boost=0.76)
        # 2 Crisp Double-Sided Hanging "FLY MOSCOW" Vertical Concourse Banners suspended from roof rods!
        for (bx, bz, nx_b, nz_b, byaw) in [(36.6, -15.65, 0.0, -1.0, 0.0), (43.80, -26.40, -1.0, 0.0, math.pi * 0.5)]:
            _add_rbox(m.b, bx, 8.98, bz, 0.88, 0.05, 0.05, C_CLAD_DARK, MAT_STEEL, yaw=byaw)
            m.b.add_cyl(W(bx, 8.98, bz), W(bx, LCL - 0.25, bz), 0.03, 0.03, segs=6, color=C_CLAD_DARK, mat_id=MAT_STEEL)
            _add_sign_panel(m.b, bx, 6.38, bz, 1.56, 5.05, (nx_b, nz_b), UV_FLY_MOSCOW, mat_id=MAT_SIGN, boost=0.90, double_sided=True)
        # Framed aviation & Moscow skyline art on Lower Lounge NE wall (X=38..45.5, Z=-33.5)
        _add_sign_panel(m.b, 41.8, 2.55, -33.48, 2.20, 1.55, (0.0,  1.0), UV_MOSCOW_ART, mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, 41.8, 5.55, -33.48, 2.30, 1.55, (0.0,  1.0), UV_TERM_MAP,   mat_id=MAT_SCREEN, boost=0.68, frame_col=(0.14, 0.15, 0.17))

    # ICONIC LOWER LOUNGE "ЛЕНИН" SNACK BAR IN THE 45-DEGREE CORNER (Flight_Status_Room_Terminal_MW3.jpg!)
    _add_diag_wall(m, 37.37, -17.63, 41.97, -22.23, 0.0, 1.08, 0.72, C_OAK_LIGHT, MAT_WOOD_M, COL_WOOD, col_segs=14, label="ll_snackbar")
    _add_diag_wall(m, 39.04, -16.56, 43.44, -20.96, 0.0, 2.75, 0.42, (0.24, 0.18, 0.13), MAT_WOOD_M, COL_WOOD, col_segs=14, label="ll_snack_back")
    for si_c in range(4):
        sx_c = 37.22 + si_c * 1.15
        sz_c = -18.28 - si_c * 1.15
        m.col(sx_c - 0.24, sx_c + 0.24, 0.0, 1.05, sz_c - 0.24, sz_c + 0.24, COL_STEEL, label=f"ll_barstool_{si_c}")
    if not m.spec_only:
        # Crisp backlit "★ ЛЕНИН ★ LOUNGE BAR" fascia + Moscow Sunset Art + live TV screen!
        _add_rbox(m.b, 41.2, 2.62, -18.8, 2.38, 0.32, 0.07, (0.16, 0.14, 0.13), MAT_STRUCT, yaw=-0.785)
        _add_sign_panel(m.b, 41.08, 2.62, -18.92, 4.40, 0.56, (-0.707, -0.707), UV_LENIN_BAR, mat_id=MAT_SCREEN, boost=0.78)
        # Steel-bracketed bar TV mounted cleanly above left side of ЛЕНИН bar (zero awkward overhang!)
        m.b.add_cyl(W(40.12, 2.86, -17.72), W(40.12, 3.26, -17.72), 0.045, 0.045, segs=8, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        _add_rbox(m.b, 40.12, 3.30, -17.72, 0.56, 0.34, 0.055, (0.10, 0.11, 0.13), MAT_POLYMER, yaw=-0.785)
        _add_sign_panel(m.b, 40.05, 3.30, -17.79, 1.04, 0.60, (-0.707, -0.707), UV_FIDS_WALL, mat_id=MAT_SCREEN, boost=0.72)
        # Varied tall/short colored glass liquor bottles in walnut shelf cubbies
        btl_cols = [(0.16, 0.44, 0.20), (0.64, 0.34, 0.12), (0.56, 0.14, 0.14), (0.82, 0.78, 0.64), (0.20, 0.30, 0.52)]
        for sy in (1.28, 1.78):
            _add_rbox(m.b, 41.00, sy, -19.00, 2.15, 0.03, 0.22, (0.34, 0.24, 0.16), MAT_WOOD_M, yaw=-0.785)
            for bi in range(11):
                u = (bi / 10.0) * 2.0 - 1.0
                btx = 40.98 + u * 1.52
                btz = -19.02 - u * 1.52
                bh = 0.24 + (bi % 3) * 0.055
                m.b.add_cyl(W(btx, sy + 0.03, btz), W(btx, sy + bh, btz), 0.042, 0.022, segs=8, color=btl_cols[bi % 5], mat_id=MAT_STEEL)
        # Upholstered back-rest barstools with footrest rings
        for si in range(4):
            sx = 37.22 + si * 1.15
            sz = -18.28 - si * 1.15
            m.b.add_cyl(W(sx, 0.0, sz), W(sx, 0.72, sz), 0.035, 0.035, segs=8, color=C_CLAD_DARK, mat_id=MAT_STEEL)
            m.b.add_cyl(W(sx, 0.24, sz), W(sx, 0.27, sz), 0.18, 0.18, segs=10, color=(0.68, 0.70, 0.74), mat_id=MAT_STEEL)
            _add_rbox(m.b, sx, 0.76, sz, 0.22, 0.05, 0.22, (0.44, 0.24, 0.18), MAT_CLOTH, yaw=-0.785, bevel=0.015)
            _add_rbox(m.b, sx - 0.14, 0.98, sz - 0.14, 0.20, 0.18, 0.04, (0.44, 0.24, 0.18), MAT_CLOTH, yaw=-0.785, bevel=0.015)
    # 2 ICONIC LOWER LOUNGE STONE PLANTER BENCHES WITH MOUNTED 5-SEAT CHAIR ROWS!
    _add_planter_bench(m, 33.4, -18.2, 5.2, 1.35, y0=0.0, yaw=0.0, seats_side=-1, label="ll_planter_s")
    _add_planter_bench(m, 37.5, -26.8, 4.8, 1.35, y0=0.0, yaw=math.pi * 0.5, seats_side=1, label="ll_planter_e")
    # Authentic Lower Lounge North Wall: 2-Story BREAKABLE Glass Duty-Free Gallery Above + SOLID INFORMATION Counter & Fern Planter Below!
    m.col(23.75, 30.65, 0.0, 1.12, -38.92, -37.98, COL_WOOD, label="ll_info_desk")
    m.col(31.60, 36.80, 0.0, 0.88, -39.02, -38.08, COL_CONC, label="ll_n_fern_planter")
    for idx_df, (xa_df, xb_df) in enumerate([(18.32, 21.10), (21.30, 24.10), (24.30, 27.10), (27.30, 30.10), (30.30, 33.10), (33.30, 36.10)]):
        m.col(xa_df, xb_df, 4.26, 7.52, -38.96, -38.88, COL_GLASS, label=f"ll_2f_df_gl_{idx_df}")
    if not m.spec_only:
        # 1F Recessed dark slate architectural surround + warm oak INFORMATION service counter desk
        m.b.add_box(W(27.2, 1.85, -39.15), (9.2, 1.85, 0.24), (0.28, 0.30, 0.33), MAT_STRUCT)
        m.b.add_box(W(27.2, 0.54, -38.45), (3.4, 0.54, 0.44), C_OAK_LIGHT, MAT_WOOD_M, bevel=0.02)
        m.b.add_box(W(27.2, 1.10, -38.45), (3.48, 0.04, 0.48), (0.86, 0.85, 0.82), MAT_ARCH)
        # Crisp backlit bilingual INFORMATION • ИНФОРМАЦИЯ header board above desk!
        m.b.add_box(W(27.2, 3.25, -38.88), (3.6, 0.36, 0.08), (0.12, 0.16, 0.22), MAT_STRUCT)
        _add_sign_panel(m.b, 27.2, 3.25, -38.79, 6.80, 0.62, (0.0, 1.0), UV_INFO_SIGN, mat_id=MAT_SCREEN, boost=0.78)
        # Concrete mezzanine slab fascia dividing 1F Information desk from 2F Framed Glass Duty-Free Gallery
        m.b.add_box(W(27.2, 3.92, -38.90), (9.6, 0.28, 0.56), C_CREAM_WALL, MAT_ARCH, bevel=0.02)
        # 2F Glazed Duty-Free Mezzanine Gallery backing + luxury art & watch ads visible behind breakable COL_GLASS!
        m.b.add_box(W(27.2, 5.95, -39.24), (9.2, 1.70, 0.14), (0.76, 0.72, 0.64), MAT_ARCH)
        # 4 Gallery Posters centered STRICTLY inside the 3.0m glass mullion bays (21.2..24.2, 24.2..27.2, 27.2..30.2, 30.2..33.2 — ZERO mullion slicing!)
        _add_sign_panel(m.b, 22.7, 5.95, -39.09, 2.30, 2.55, (0.0, 1.0), UV_KASIMIRA_AD, mat_id=MAT_SIGN, boost=0.88)
        _add_sign_panel(m.b, 25.7, 5.95, -39.09, 2.48, 2.15, (0.0, 1.0), UV_MOSCOW_ART,  mat_id=MAT_SIGN, boost=0.88)
        _add_sign_panel(m.b, 28.7, 5.95, -39.09, 2.15, 2.15, (0.0, 1.0), UV_PIC_JET,     mat_id=MAT_SIGN, boost=0.88)
        _add_sign_panel(m.b, 31.7, 5.95, -39.09, 2.10, 2.60, (0.0, 1.0), UV_OREL_WATCH,  mat_id=MAT_SIGN, boost=0.88)
        m.b.add_box(W(27.2, 7.68, -38.88), (9.5, 0.18, 0.32), C_CLAD_DARK, MAT_STRUCT)
        for mx_g in (18.2, 21.2, 24.2, 27.2, 30.2, 33.2, 36.2):
            m.b.add_box(W(mx_g, 5.95, -38.88), (0.10, 1.76, 0.12), C_MULLION, MAT_STEEL)
        # Long stone fern planter running along the base of the North Mezzanine wall (east of INFO desk)
        m.b.add_box(W(34.2, 0.42, -38.55), (2.6, 0.42, 0.46), (0.64, 0.63, 0.60), MAT_CONC, bevel=0.02)
        m.b.add_box(W(34.2, 0.80, -38.55), (2.4, 0.04, 0.34), (0.18, 0.14, 0.10), MAT_SAND)
        for fi, fx_p in enumerate((32.4, 33.6, 34.8, 36.0)):
            _add_organic_bush(m.b, fx_p, 0.82, -38.55, radius=0.42, height=0.58, seed=40 + fi)
        # Exposed steel skylight trusses framed cleanly into dark perimeter roof fascia headers (Y=10.70!)
        for bx in (20.0, 27.8, 35.6, 43.0):
            m.b.add_box(W(bx, LCL - 0.35, -26.8), (0.32, 0.40, 12.2), C_CLAD_DARK, MAT_STRUCT)
        for bz in (-38.8, -34.0, -26.8, -19.6, -14.2):
            m.b.add_box(W(30.6, LCL - 0.35, bz), (15.2, 0.40, 0.32), C_CLAD_DARK, MAT_STRUCT)
        m.b.add_box(W(45.6, LCL - 0.35, -26.8), (0.36, 0.44, 12.6), C_CLAD_DARK, MAT_STRUCT)
    # ==========================================================================
    #  8. ZONE 7: GLASS HALLWAY (X=+0.59..+6.44, Z=-13.78..+26.20, Floor Y=3.66, Ceil 9.90)
    # ==========================================================================
    # Continuous 30m East Glass Curtain Wall (X=6.38) WITH ICONIC BROKEN WINDOW JUMP-OUT BAY (Z=-13.0..-9.6)!
    # South of Broken Window (Z=-9.6..+17.42) is crystal-clear framed curtain glass
    m.box(6.24, 6.52, U, U + 0.85, -9.60, 17.42, C_CONC_EXT, MAT_CONC, COL_CONC, label="gh_e_curb")
    # 17 Individual Framed BREAKABLE Glass Hallway East Curtain Windows (ALL lower + upper transoms + broken header!)
    gh_bays = [(-9.52, -6.28), (-6.12, -2.88), (-2.72, 0.52), (0.68, 3.92), (4.08, 7.32), (7.48, 10.72), (10.88, 14.12), (14.28, 17.34)]
    for gi_h, (za_h, zb_h) in enumerate(gh_bays):
        m.col(6.34, 6.42, U + 0.88, U + 3.38, za_h, zb_h, COL_GLASS, label=f"gh_e_glass_{gi_h}")
        m.col(6.34, 6.42, U + 3.55, CEIL - 0.14, za_h, zb_h, COL_GLASS, label=f"gh_e_glass_hi_{gi_h}")
    # Broken Window Bay (Z=-13.3..-9.6): OPEN from Y=U..U+3.4 so players sprint/vault cleanly onto Red Top West Awning!
    # Upper transom above Broken Window is ALSO breakable COL_GLASS!
    m.col(6.34, 6.42, U + 3.55, CEIL - 0.14, -13.24, -9.66, COL_GLASS, label="gh_broken_header")
    if not m.spec_only:
        # Heavy dark steel structural mullions + horizontal mid transom along the Glass Hallway
        for mz in (-13.3, -9.6, -6.2, -2.8, 0.6, 4.0, 7.4, 10.8, 14.2, 17.4):
            m.b.add_box(W(6.38, 0.5 * (U + CEIL), mz), (0.16, 0.5 * (CEIL - U), 0.16), C_MULLION, MAT_STEEL)
        m.b.add_box(W(6.38, U + 3.45, 2.0), (0.14, 0.10, 15.6), C_MULLION, MAT_STEEL)
        # Thin translucent specular triangular broken glass shards clinging to window frame + scattered floor glass debris!
        def _add_glass_tri(x_g, p1_yz, p2_yz, p3_yz):
            bm_g = bmesh.new()
            v1 = bm_g.verts.new(W(x_g - 0.012, p1_yz[0], p1_yz[1]))
            v2 = bm_g.verts.new(W(x_g - 0.012, p2_yz[0], p2_yz[1]))
            v3 = bm_g.verts.new(W(x_g - 0.012, p3_yz[0], p3_yz[1]))
            v4 = bm_g.verts.new(W(x_g + 0.012, p1_yz[0], p1_yz[1]))
            v5 = bm_g.verts.new(W(x_g + 0.012, p2_yz[0], p2_yz[1]))
            v6 = bm_g.verts.new(W(x_g + 0.012, p3_yz[0], p3_yz[1]))
            bm_g.faces.new((v1, v2, v3))
            bm_g.faces.new((v6, v5, v4))
            for a, b_v, c_v, d_v in [(v1, v4, v5, v2), (v2, v5, v6, v3), (v3, v6, v4, v1)]:
                bm_g.faces.new((a, b_v, c_v, d_v))
            bmesh.ops.recalc_face_normals(bm_g, faces=bm_g.faces)
            m.b._finalize_bm(bm_g, (0.48, 0.68, 0.76), MAT_GLASS, smooth_deg=10.0)
        # Bottom sill & top header jagged triangular shards
        _add_glass_tri(6.38, (U + 0.02, -13.24), (U + 0.56, -13.24), (U + 0.02, -12.78))
        _add_glass_tri(6.38, (U + 0.02, -12.82), (U + 0.24, -12.52), (U + 0.02, -12.26))
        _add_glass_tri(6.38, (U + 0.02,  -9.66), (U + 0.48,  -9.66), (U + 0.02, -10.12))
        _add_glass_tri(6.38, (U + 3.44, -13.24), (U + 2.86, -13.24), (U + 3.44, -12.66))
        _add_glass_tri(6.38, (U + 3.44, -12.50), (U + 3.08, -11.95), (U + 3.44, -11.45))
        _add_glass_tri(6.38, (U + 3.44,  -9.66), (U + 2.94,  -9.66), (U + 3.44, -10.22))
        # Subtle sparkling broken glass triangles scattered on hallway floor & West Awning concrete
        for di, (dx_s, dz_s, yaw_s) in enumerate([
            (5.75, -12.4, 0.4), (5.92, -11.6, 1.2), (6.05, -10.4, 2.1), (5.55, -11.1, 0.9),
            (6.85, -12.1, 1.7), (7.10, -10.8, 0.3), (6.72, -10.1, 2.5),
        ]):
            _add_rbox(m.b, dx_s, U + 0.015, dz_s, 0.11 + (di % 2) * 0.05, 0.008, 0.07, (0.58, 0.76, 0.84), MAT_GLASS, yaw=yaw_s)
        # Crisp Glass Hallway GATE 6 JETBRIDGE header + directional hanging sign + framed aviation art on West wall!
        _add_sign_panel(m.b, 6.26, U + 3.45, 22.00, 3.60, 0.92, (-1.0, 0.0), UV_GATE6_SIGN, mat_id=MAT_SCREEN, boost=0.78, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, 3.50, U + 4.45,  4.00, 4.40, 0.72, (0.0, -1.0), UV_GATES_DIR,  mat_id=MAT_SCREEN, boost=0.76, double_sided=True)
        for sx_gh in (1.8, 5.2):
            m.b.add_cyl(W(sx_gh, U + 4.82, 4.00), W(sx_gh, CEIL, 4.00), 0.028, 0.028, segs=6, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        _add_sign_panel(m.b, 0.72, U + 2.40,  10.8, 1.65, 1.65, (1.0, 0.0), UV_PIC_JET,   mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, 0.72, U + 2.40,  -0.8, 1.65, 1.65, (1.0, 0.0), UV_PIC_ALPS,  mat_id=MAT_SIGN, boost=0.90, frame_col=(0.14, 0.15, 0.17))
    # ==========================================================================
    #  9. ZONE 8: RED TOP ("Maintenance Shed" — 2-STORY WALK-IN BUILDING + ROOFTOP TANK!)
    #     Matches Terminal_Promo1_CODO.jpg, Bare_Load_Screen_Terminal_MW2.jpg & all 3 CAD slices!
    # ==========================================================================
    # A. WEST AWNING / LOWER MAINTENANCE BAY (X=6.44..14.91, Z=-13.78..-3.22)
    # 1F enclosed grey concrete maintenance room (Y=0..U), top deck Y=U is walkable railed West Awning!
    m.box(6.44, 14.91, 0.0, U, -13.78, -3.22, C_CONC_EXT, MAT_CONC, COL_CONC, label="redtop_west_awning")
    if not m.spec_only:
        # Yellow tubular safety railings along South edge of West Awning (Z=-3.22, Terminal_Promo1_CODO.jpg!)
        m.b.add_box(W(10.6, U + 1.02, -3.32), (4.1, 0.04, 0.04), C_YELLOW_RAIL, MAT_STEEL)
        m.b.add_box(W(10.6, U + 0.54, -3.32), (4.1, 0.03, 0.03), C_YELLOW_RAIL, MAT_STEEL)
        for rx in (6.8, 8.6, 10.4, 12.2, 14.0):
            m.b.add_box(W(rx, U + 0.52, -3.32), (0.04, 0.52, 0.04), C_YELLOW_RAIL, MAT_STEEL)
    # 3 EFFORTLESSLY CLIMBABLE INDUSTRIAL HVAC / AC UNITS ON WEST AWNING!
    # Every single hop <= 0.86m (well below 1.05m max jump apex): U(3.66) -> 4.52 -> 5.38 -> 6.12 -> Red Top Roof(6.70)!
    m.box(13.00, 14.88, U,    4.52, -5.25, -3.45, (0.58, 0.60, 0.62), MAT_STRUCT, COL_STEEL, label="redtop_ac_step1")
    m.box(13.30, 14.90, U,    5.38, -6.85, -5.15, (0.52, 0.54, 0.56), MAT_STRUCT, COL_STEEL, label="redtop_ac_step2")
    m.box(13.55, 14.90, U,    6.12, -8.35, -6.75, (0.48, 0.50, 0.53), MAT_STRUCT, COL_STEEL, label="redtop_ac_step3")
    if not m.spec_only:
        for (ax, ay_top, az, ah) in [(13.00, 4.52, -4.35, 0.28), (13.30, 5.38, -6.00, 0.42), (13.55, 6.12, -7.55, 0.55)]:
            m.b.add_box(W(ax - 0.02, ay_top - ah - 0.14, az), (0.02, ah, 0.58), (0.18, 0.20, 0.22), MAT_STEEL)
    if not m.spec_only:
        # Louvred HVAC fan grilles, top circular fan shrouds & steel conduit piping on the 3 AC climb boxes
        for (ax_f, ay_f, az_f, top_y, gh, gw) in [
            (12.96, 4.10, -4.35, 4.52, 0.30, 0.62),
            (13.26, 4.95, -6.00, 5.38, 0.30, 0.58),
            (13.51, 5.75, -7.55, 6.12, 0.24, 0.52),
        ]:
            m.b.add_box(W(ax_f, ay_f, az_f), (0.04, gh, gw), (0.18, 0.20, 0.22), MAT_STEEL)
            for ly in (-0.16, 0.0, 0.16):
                m.b.add_box(W(ax_f - 0.02, ay_f + ly, az_f), (0.02, 0.025, gw - 0.06), (0.34, 0.36, 0.39), MAT_STEEL)
            # Top recessed circular exhaust fan ring (flush with walkable top)
            m.b.add_cyl(W(ax_f + 0.90, top_y, az_f), W(ax_f + 0.90, top_y + 0.04, az_f), 0.38, 0.38, segs=14, color=(0.24, 0.26, 0.29), mat_id=MAT_STEEL)
            m.b.add_cyl(W(ax_f + 0.90, top_y + 0.01, az_f), W(ax_f + 0.90, top_y + 0.045, az_f), 0.30, 0.30, segs=12, color=(0.12, 0.13, 0.15), mat_id=MAT_POLYMER)

    # B. MAIN 2-STORY RED TOP BUILDING (X=14.91..25.63, Z=-13.78..-3.22)
    # 1st Story solid concrete structure (Y=0..U) + East closed corrugated roll-up garage door (Bare_Load_Screen!)
    m.box(14.91, 25.63, 0.0, U, -13.78, -3.22, C_REDTOP_TRIM, MAT_CONC, COL_CONC, label="redtop_1f_solid")
    if not m.spec_only:
        # Iconic closed corrugated roll-up metal garage door on East 1F facade (X=25.66)
        m.b.add_box(W(25.68, 1.55, -8.5), (0.08, 1.55, 2.35), (0.44, 0.46, 0.48), MAT_STEEL)
        for gy in range(8):
            m.b.add_box(W(25.76, 0.25 + gy * 0.36, -8.5), (0.03, 0.05, 2.30), (0.28, 0.30, 0.32), MAT_STEEL)
        # Concrete curb & yellow-black hazard strip along 1F garage base
        m.b.add_box(W(25.75, 0.18, -12.0), (0.22, 0.18, 1.20), (0.80, 0.66, 0.18), MAT_HAZARD)
    # 2nd Story WALK-IN HOLLOW MAROON ROOM (Y=U..MR=6.70)
    # North wall (against Lower Lounge, Z=-13.78..-13.45)
    m.box(14.91, 25.63, U, MR, -13.78, -13.45, C_REDTOP_BRICK, MAT_CONC, COL_CONC, label="redtop_2f_n")
    # West wall (X=14.91..15.25) WITH OPEN DOORWAY onto West Awning (Z=-12.1..-10.2 OPEN!)
    m.box(14.91, 15.25, U, MR, -13.45, -12.10, C_REDTOP_BRICK, MAT_CONC, COL_CONC, label="redtop_2f_w1")
    m.box(14.91, 15.25, U, MR, -10.20,  -3.22, C_REDTOP_BRICK, MAT_CONC, COL_CONC, label="redtop_2f_w2")
    # East wall (X=25.30..25.63) WITH TWO SIDE-BY-SIDE BREAKABLE RECESSED 2F WINDOWS (Terminal_Promo4_CODO.jpg!)
    m.col(25.30, 25.63, U, U + 0.88, -13.45, -3.22, COL_CONC, label="redtop_2f_e_sill")
    m.col(25.30, 25.63, U + 2.28, MR, -13.45, -3.22, COL_CONC, label="redtop_2f_e_hdr")
    m.col(25.30, 25.63, U + 0.88, U + 2.28, -13.45, -11.40, COL_CONC, label="redtop_2f_e_p0")
    m.col(25.30, 25.63, U + 0.88, U + 2.28,  -9.00,  -7.80, COL_CONC, label="redtop_2f_e_p1")
    m.col(25.30, 25.63, U + 0.88, U + 2.28,  -5.40,  -3.22, COL_CONC, label="redtop_2f_e_p2")
    m.col(25.43, 25.51, U + 0.90, U + 2.26, -11.36,  -9.04, COL_GLASS, label="redtop_2f_e_win0")
    m.col(25.43, 25.51, U + 0.90, U + 2.26,  -7.76,  -5.44, COL_GLASS, label="redtop_2f_e_win1")
    if not m.spec_only:
        # Solid maroon brick lower sill (U..U+0.88) & upper header (U+2.28..MR) + 3 vertical piers framing TWO breakable windows!
        m.b.add_box(W(25.46, U + 0.44, -8.34), (0.17, 0.44, 5.12), C_REDTOP_BRICK, MAT_CONC)
        m.b.add_box(W(25.46, 0.5 * (U + 2.28 + MR), -8.34), (0.17, 0.5 * (MR - (U + 2.28)), 5.12), C_REDTOP_BRICK, MAT_CONC)
        for (za, zb) in [(-13.45, -11.40), (-9.00, -7.80), (-5.40, -3.22)]:
            m.b.add_box(W(25.46, U + 1.58, 0.5 * (za + zb)), (0.17, 0.72, 0.5 * (zb - za)), C_REDTOP_BRICK, MAT_CONC)
        # Dark-steel perimeter frames around the two dynamic breakable 2F East windows
        for wzc in (-10.20, -6.60):
            for dy in (-0.69, 0.0, 0.69):
                m.b.add_box(W(25.56, U + 1.58 + dy, wzc), (0.11, 0.055, 1.22), C_CLAD_DARK, MAT_STEEL)
            for dz in (-1.19, 0.0, 1.19):
                m.b.add_box(W(25.56, U + 1.58, wzc + dz), (0.11, 0.72, 0.055), C_CLAD_DARK, MAT_STEEL)
    # South wall (Z=-3.55..-3.22) WITH WIDE OPEN DOORWAY (X=19.80..22.40) & BREAKABLE RECESSED 2F WINDOW (X=16.4..19.0)!
    m.col(14.91, 19.80, U, U + 0.88, -3.55, -3.22, COL_CONC, label="redtop_2f_s_sill")
    m.col(14.91, 19.80, U + 2.28, MR, -3.55, -3.22, COL_CONC, label="redtop_2f_s_hdr")
    m.col(14.91, 16.40, U + 0.88, U + 2.28, -3.55, -3.22, COL_CONC, label="redtop_2f_s_p0")
    m.col(19.00, 19.80, U + 0.88, U + 2.28, -3.55, -3.22, COL_CONC, label="redtop_2f_s_p1")
    m.col(16.44, 18.96, U + 0.90, U + 2.26, -3.42, -3.34, COL_GLASS, label="redtop_2f_s_win")
    m.box(22.40, 25.63, U, MR, -3.55, -3.22, C_REDTOP_BRICK, MAT_CONC, COL_CONC, label="redtop_2f_s2")
    if not m.spec_only:
        # South wall brick surround with true breakable window opening at X=16.4..19.0, Y=U+0.88..U+2.28
        m.b.add_box(W(17.35, U + 0.44, -3.38), (2.45, 0.44, 0.17), C_REDTOP_BRICK, MAT_CONC)
        m.b.add_box(W(17.35, 0.5 * (U + 2.28 + MR), -3.38), (2.45, 0.5 * (MR - (U + 2.28)), 0.17), C_REDTOP_BRICK, MAT_CONC)
        m.b.add_box(W(15.65, U + 1.58, -3.38), (0.75, 0.72, 0.17), C_REDTOP_BRICK, MAT_CONC)
        m.b.add_box(W(19.40, U + 1.58, -3.38), (0.40, 0.72, 0.17), C_REDTOP_BRICK, MAT_CONC)
        for dy in (-0.69, 0.0, 0.69):
            m.b.add_box(W(17.70, U + 1.58 + dy, -3.28), (1.33, 0.055, 0.11), C_CLAD_DARK, MAT_STEEL)
        for dx in (-1.30, 0.0, 1.30):
            m.b.add_box(W(17.70 + dx, U + 1.58, -3.28), (0.055, 0.72, 0.11), C_CLAD_DARK, MAT_STEEL)
        # Framed steel headers & jambs on BOTH 2F Red Top doorways (South SE stairs & West Awning!)
        m.b.add_box(W(21.10, U + 2.52, -3.38), (1.32, 0.46, 0.18), C_REDTOP_BRICK, MAT_CONC)
        m.b.add_box(W(21.10, U + 2.18, -3.34), (1.34, 0.06, 0.22), C_CLAD_DARK, MAT_STEEL)
        m.b.add_box(W(15.08, U + 2.52, -11.15), (0.18, 0.46, 0.96), C_REDTOP_BRICK, MAT_CONC)
        m.b.add_box(W(15.08, U + 2.18, -11.15), (0.22, 0.06, 0.98), C_CLAD_DARK, MAT_STEEL)
        # Concrete roof fascia trim + dark drip-edge coping around Red Top Roof
        m.b.add_box(W(20.27, MR + 0.16, -3.18), (5.50, 0.18, 0.14), C_REDTOP_TRIM, MAT_CONC)
        m.b.add_box(W(25.68, MR + 0.16, -8.50), (0.14, 0.18, 5.40), C_REDTOP_TRIM, MAT_CONC)
        m.b.add_box(W(20.27, MR + 0.36, -3.16), (5.54, 0.04, 0.16), C_CLAD_DARK, MAT_STEEL)
        m.b.add_box(W(25.70, MR + 0.36, -8.50), (0.16, 0.04, 5.44), C_CLAD_DARK, MAT_STEEL)
        # Front-left rooftop industrial HVAC unit + pipe manifold (Terminal_Promo4_CODO.jpg!)
        m.b.add_box(W(16.6, MR + 0.56, -5.2), (0.95, 0.56, 0.78), (0.56, 0.58, 0.60), MAT_STRUCT, bevel=0.02)
        m.b.add_box(W(16.6, MR + 0.56, -4.40), (0.70, 0.34, 0.03), (0.18, 0.20, 0.22), MAT_STEEL)
        m.b.add_cyl(W(16.6, MR + 1.12, -5.2), W(16.6, MR + 1.24, -5.2), 0.36, 0.36, segs=12, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        # Second SE rooftop utility chiller box + safety rail along extended West Roof Catwalk!
        m.b.add_box(W(23.2, MR + 0.48, -5.1), (0.85, 0.48, 0.68), (0.52, 0.54, 0.56), MAT_STRUCT, bevel=0.02)
        m.b.add_box(W(23.2, MR + 0.48, -4.40), (0.62, 0.28, 0.03), (0.18, 0.20, 0.22), MAT_STEEL)
        m.b.add_box(W(10.65, MR + 0.52, -11.65), (4.15, 0.035, 0.035), C_CLAD_DARK, MAT_STEEL)
        m.b.add_box(W(10.65, MR + 1.00, -11.65), (4.15, 0.04, 0.04), C_YELLOW_RAIL, MAT_STEEL)
        for rx_c in (6.65, 8.65, 10.65, 12.65, 14.65):
            m.b.add_box(W(rx_c, MR + 0.52, -11.65), (0.04, 0.52, 0.04), C_CLAD_DARK, MAT_STEEL)
        # Missing safety guardrails around Red Top SE Stair Landing (West & South sides — fixes bare drop-off!)
        m.b.add_box(W(20.04, U + 1.00, -2.38), (0.04, 0.04, 0.84), C_CLAD_DARK, MAT_STEEL)
        m.b.add_box(W(20.04, U + 0.52, -2.38), (0.03, 0.03, 0.84), C_CLAD_DARK, MAT_STEEL)
        m.b.add_box(W(21.22, U + 1.00, -1.58), (1.20, 0.04, 0.04), C_CLAD_DARK, MAT_STEEL)
        m.b.add_box(W(21.22, U + 0.52, -1.58), (1.20, 0.03, 0.03), C_CLAD_DARK, MAT_STEEL)
        for (px_l, pz_l) in [(20.04, -3.18), (20.04, -1.58), (21.22, -1.58), (22.38, -1.58)]:
            m.b.add_box(W(px_l, U + 0.52, pz_l), (0.045, 0.52, 0.045), C_CLAD_DARK, MAT_STEEL)
    # Solid colliders for BOTH Red Top rooftop HVAC units + West Roof Catwalk guardrail + SE Stair Landing guardrails!
    m.col(15.65, 17.55, MR, MR + 1.14, -5.98, -4.42, COL_STEEL, label="redtop_hvac_w")
    m.col(22.35, 24.05, MR, MR + 0.96, -5.78, -4.42, COL_STEEL, label="redtop_hvac_e")
    m.col( 6.44, 14.84, MR, MR + 1.04, -11.72, -11.58, COL_STEEL, label="redtop_catwalk_rail")
    m.col(19.98, 20.12, U,  U  + 1.04, -3.22,  -1.52,  COL_STEEL, label="redtop_land_rail_w")
    m.col(20.00, 22.42, U,  U  + 1.04, -1.64,  -1.52,  COL_STEEL, label="redtop_land_rail_s")
    # Walkable Red Top Roof Deck (Y=MR-0.30..MR=6.70) + EXTENDED WEST OVERHANG CATWALK to Glass Hallway (X=6.44..14.80)!
    # Bottom at Y=6.42 leaves 2.76m headroom over West Awning Broken Window jump (100% clear!), while letting
    # players on Red Top Roof extend all the way West & snipe through breakable ll_sw_clerestory into Lower Lounge!
    m.box(14.80, 25.75, MR - 0.30, MR, -13.85, -3.12, (0.48, 0.49, 0.47), MAT_CONC, COL_CONC, label="redtop_roof_slab")
    m.box( 6.44, 14.84, MR - 0.28, MR, -13.85, -11.60, (0.48, 0.49, 0.47), MAT_CONC, COL_CONC, label="redtop_roof_west_ext")
    # C. SE EXTERIOR METAL STAIRCASE (Y=0.0 -> U=3.66 into Red Top 2F South Doorway! EXACT CAD!)
    # Landing outside South 2F doorway (X=20.0..22.5, Z=-3.22..-1.55, Y=U) + stairs down East to X=26.2!
    m.box(20.0, 22.4, U - 0.22, U, -3.22, -1.55, (0.42, 0.44, 0.47), MAT_STEEL, COL_STEEL, label="redtop_stair_land")
    m.stair(26.4, 22.4, -3.18, -1.58, 0.0, U, steps=9,
            tread_col=(0.44, 0.46, 0.49), tread_mat=MAT_STEEL,
            rail_col=C_CLAD_DARK, axis='X', label="redtop_se_stairs", rails=True)

    # D. ICONIC WEATHERED WHITE HORIZONTAL ROOFTOP STORAGE TANK ON STEEL I-BEAM CRADLES!
    m.col(18.6, 21.4, MR, 10.95, -12.7, -8.1, COL_STEEL, label="redtop_tank_body")
    if not m.spec_only:
        # 2 heavy precast concrete + steel saddle cradles flanking DANGER JET A-1 stencil cleanly (ZERO strap slicing text!)
        for tz in (-11.82, -8.98):
            m.b.add_box(W(20.0, MR + 0.68, tz), (1.38, 0.68, 0.24), C_CONC_EXT, MAT_CONC, bevel=0.02)
            m.b.add_cyl(W(20.0, 9.48, tz - 0.065), W(20.0, 9.48, tz + 0.065), 1.44, 1.44, segs=22, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        # Domed weathered off-white horizontal pressure tank barrel + rounded endcaps + top valve & piping manifold!
        m.b.add_cyl(W(20.0, 9.48, -12.35), W(20.0, 9.48, -8.45), 1.38, 1.38, segs=24, color=(0.82, 0.83, 0.80), mat_id=MAT_STRUCT)
        m.b.add_cyl(W(20.0, 9.48, -12.35), W(20.0, 9.48, -12.88), 1.38, 0.72, segs=18, color=(0.79, 0.80, 0.78), mat_id=MAT_STRUCT)
        m.b.add_cyl(W(20.0, 9.48,  -8.45), W(20.0, 9.48,  -7.92), 1.38, 0.72, segs=18, color=(0.79, 0.80, 0.78), mat_id=MAT_STRUCT)
        m.b.add_cyl(W(20.0, 10.82, -10.4), W(20.0, 11.28, -10.4), 0.30, 0.26, segs=12, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        m.b.add_cyl(W(20.0, 11.15, -10.4), W(20.0, 11.15, -8.8),  0.07, 0.07, segs=8,  color=(0.46, 0.48, 0.50), mat_id=MAT_STEEL)
        m.b.add_cyl(W(20.0, 11.15,  -8.8), W(20.0, MR,    -8.8),  0.07, 0.07, segs=8,  color=(0.46, 0.48, 0.50), mat_id=MAT_STEEL)
        # Crisp DANGER JET A-1 AVIATION FUEL stencils hugged cleanly between the two straps on East & West flanks!
        _add_sign_panel(m.b, 21.39, 9.48, -10.4, 2.24, 0.86, ( 1.0, 0.0), UV_DANGER_FUEL, mat_id=MAT_SIGN, boost=0.90)
        _add_sign_panel(m.b, 18.61, 9.48, -10.4, 2.24, 0.86, (-1.0, 0.0), UV_DANGER_FUEL, mat_id=MAT_SIGN, boost=0.90)

    # E. RED TOP HIGH CLIMB LADDER tucked cleanly near north corner Z=-12.78 (1.0m clear of Lower Lounge wall, 100% climbable!)
    m.ladder(25.72, -12.78, 0.0, MR, face='E', width=0.62, label="redtop_high_ladder")

    # ==========================================================================
    #  10. ZONE 9: JETBRIDGE & SOUTH JETBRIDGE EXTERIOR STAIRS (EXACT CAD!)
    #      Gate 6 Vestibule X=6.44..9.86 | Corridor X=9.59..21.06, Z=20.55..23.43 | Elbow X=21.06..23.67, Z=17.52..23.43
    # ==========================================================================
    JB_CEIL = U + 2.85
    # Gate 6 Vestibule connecting Glass Hallway to Jetbridge
    m.box(6.44,  9.86, U - 0.28, U, 17.42, 26.53, C_TERRAZZO, MAT_CONC, COL_CONC, label="jb_vest_flr")
    m.box(6.44,  9.86, JB_CEIL, JB_CEIL + 0.35, 17.42, 26.53, C_CLAD_DARK, MAT_STRUCT, COL_CONC, label="jb_vest_roof")
    m.box(6.44,  9.86, U, JB_CEIL, 17.32, 17.68, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="jb_vest_n")
    m.box(6.44,  9.86, U, JB_CEIL, 26.20, 26.58, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="jb_vest_s")
    m.box(9.55,  9.88, U, JB_CEIL, 17.68, 20.55, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="jb_vest_en")
    m.box(9.55,  9.88, U, JB_CEIL, 23.43, 26.20, C_CREAM_WALL, MAT_ARCH, COL_CONC, label="jb_vest_es")
    # Main Jetbridge Elevated Tunnel (X=9.59..23.67, Z=20.55..23.43) + Elbow North into Plane (X=21.06..23.67, Z=17.42..20.55)
    m.box( 9.59, 23.67, U - 0.26, U, 20.55, 23.43, (0.28, 0.30, 0.33), MAT_STEEL, COL_STEEL, label="jb_flr_main")
    m.box(21.06, 23.67, U - 0.26, U, 17.42, 20.55, (0.28, 0.30, 0.33), MAT_STEEL, COL_STEEL, label="jb_flr_elbow")
    m.box( 9.59, 23.67, JB_CEIL, JB_CEIL + 0.30, 20.55, 23.43, (0.66, 0.68, 0.70), MAT_STRUCT, COL_STEEL, label="jb_roof_main")
    m.box(21.06, 23.67, JB_CEIL, JB_CEIL + 0.30, 17.42, 20.55, (0.66, 0.68, 0.70), MAT_STRUCT, COL_STEEL, label="jb_roof_elbow")
    # Jetbridge Side Walls (North glass wall X=9.59..21.06; South wall WITH SEALED DOOR HEADER LINTEL over X=16.09..17.98!)
    m.box( 9.59, 21.06, U, U + 1.05, 20.42, 20.66, (0.76, 0.77, 0.78), MAT_STRUCT, COL_STEEL, label="jb_n_low")
    # 4 Individual Framed BREAKABLE Jetbridge North Windows (shoot out to snipe apron / Red Top / 727 cockpit!)
    for ji_g, (xa_j, xb_j) in enumerate([(9.68, 12.14), (12.26, 15.34), (15.46, 18.54), (18.66, 20.94)]):
        m.col(xa_j, xb_j, U + 1.08, JB_CEIL - 0.10, 20.50, 20.58, COL_GLASS, label=f"jb_n_glass_{ji_g}")
    m.box( 9.59, 16.09, U, JB_CEIL, 23.32, 23.56, (0.76, 0.77, 0.78), MAT_STRUCT, COL_STEEL, label="jb_s_w")
    m.box(17.98, 23.67, U, JB_CEIL, 23.32, 23.56, (0.76, 0.77, 0.78), MAT_STRUCT, COL_STEEL, label="jb_s_e")
    # Solid door header lintel closing the vertical gap above the South Jetbridge stairway door (ZERO open sky slot!)
    m.box(16.05, 18.02, U + 2.30, JB_CEIL, 23.32, 23.56, (0.76, 0.77, 0.78), MAT_STRUCT, COL_STEEL, label="jb_s_door_hdr")
    m.box(23.48, 23.74, U, JB_CEIL, 17.42, 23.56, (0.76, 0.77, 0.78), MAT_STRUCT, COL_STEEL, label="jb_elbow_e")
    m.box(20.94, 21.18, U, JB_CEIL, 17.42, 20.55, (0.76, 0.77, 0.78), MAT_STRUCT, COL_STEEL, label="jb_elbow_w")
    # Pure physics collider for hydraulic bogie column (so sculpted twin chrome pistons + axle yoke shine cleanly!)
    m.col(19.65, 20.35, 0.0, U - 0.26, 21.35, 22.65, COL_STEEL, label="jb_stilt_col")
    if not m.spec_only:
        # Crisp illuminated GATE 6 JETBRIDGE BOARDING & directional signage inside Jetbridge tunnel (Shot 20!)
        _add_sign_panel(m.b, 23.43, U + 1.85, 22.00, 1.95, 0.92, (-1.0, 0.0), UV_GATE6_SIGN, mat_id=MAT_SCREEN, boost=0.80, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, 13.00, U + 1.85, 23.28, 1.44, 0.56, ( 0.0,-1.0), UV_GATES_DIR,  mat_id=MAT_SCREEN, boost=0.76, frame_col=(0.14, 0.15, 0.17))
        _add_sign_panel(m.b, 19.40, U + 1.85, 23.28, 1.36, 0.88, ( 0.0,-1.0), UV_TERM_MAP,   mat_id=MAT_SCREEN, boost=0.72, frame_col=(0.14, 0.15, 0.17))
    if not m.spec_only:
        # HOLLOW 3-sided corrugated black rubber accordion docking canopy framing the OPEN Jetbridge -> 727 doorway!
        for bi in range(5):
            z_b = 17.18 + bi * 0.13
            ex = 0.06 if (bi % 2 == 1) else 0.0
            # Left & right vertical accordion posts (X=21.00 & X=23.72 — center X=21.18..23.54 100% OPEN!)
            m.b.add_box(W(21.00 - ex, U + 1.48, z_b), (0.14 + ex, 1.52, 0.055), (0.12, 0.13, 0.15), MAT_POLYMER)
            m.b.add_box(W(23.72 + ex, U + 1.48, z_b), (0.14 + ex, 1.52, 0.055), (0.12, 0.13, 0.15), MAT_POLYMER)
            # Top overhead accordion canopy header (above JB_CEIL — ZERO blockage of doorway sightline!)
            m.b.add_box(W(22.36, JB_CEIL + 0.12 + ex, z_b), (1.46 + ex, 0.14 + ex, 0.055), (0.12, 0.13, 0.15), MAT_POLYMER)
        # Yellow/black diagonal hazard safety stripe bands framing docking canopy & bogie clearance
        m.b.add_box(W(22.36, U + 2.96, 17.98), (1.38, 0.12, 0.06), (0.86, 0.68, 0.14), MAT_HAZARD)
        m.b.add_box(W(16.6, U - 0.12, 20.42), (7.0, 0.14, 0.04), (0.84, 0.66, 0.16), MAT_HAZARD)
        # Dark steel doorway frame around South Jetbridge stair exit (X=16.09..17.98)
        m.b.add_box(W(17.04, U + 2.28, 23.44), (0.98, 0.06, 0.16), C_CLAD_DARK, MAT_STEEL)
        for jx in (16.10, 17.96):
            m.b.add_box(W(jx, U + 1.15, 23.44), (0.06, 1.15, 0.16), C_CLAD_DARK, MAT_STEEL)
        # Exterior & interior corrugated steel structural ribs + North mullions + yellow floor safety strips!
        for mx in (10.6, 12.2, 13.8, 15.4, 18.6, 20.2, 22.0):
            m.b.add_box(W(mx, U + 1.45, 23.58), (0.07, 1.40, 0.05), (0.56, 0.58, 0.61), MAT_STEEL)  # Exterior S rib
            m.b.add_box(W(mx, U + 1.45, 23.30), (0.06, 1.40, 0.04), (0.58, 0.60, 0.63), MAT_STEEL)  # Interior S rib
            if mx < 20.8:
                m.b.add_box(W(mx, U + 1.95, 20.54), (0.07, 0.90, 0.10), C_CLAD_DARK, MAT_STEEL)
            m.b.add_box(W(mx, JB_CEIL - 0.06, 21.98), (0.08, 0.06, 1.38), C_CLAD_DARK, MAT_STEEL)
        # Interior yellow edge floor safety strips + stainless handrails + balanced overhead light strip
        m.b.add_box(W(16.6, U + 0.008, 20.78), (6.8, 0.008, 0.06), C_YELLOW_RAIL, MAT_ARCH)
        m.b.add_box(W(16.6, U + 0.008, 23.18), (6.8, 0.008, 0.06), C_YELLOW_RAIL, MAT_ARCH)
        m.b.add_box(W(15.3, U + 0.96, 20.70), (5.5, 0.03, 0.04), (0.74, 0.76, 0.78), MAT_STEEL)
        m.b.add_box(W(12.8, U + 0.96, 23.26), (3.1, 0.03, 0.04), (0.74, 0.76, 0.78), MAT_STEEL)
        m.b.add_box(W(15.5, JB_CEIL - 0.04, 21.98), (5.2, 0.025, 0.14), (0.86, 0.90, 0.94), MAT_EMISS)
        # Detailed twin-piston hydraulic bogie drive carriage under Jetbridge (chrome pistons, axle, hubs, hazard bumper)
        for wz in (21.55, 22.45):
            m.b.add_cyl(W(20.0, 0.55, wz), W(20.0, U - 0.14, wz), 0.14, 0.14, segs=12, color=(0.76, 0.78, 0.80), mat_id=MAT_STEEL)
        m.b.add_box(W(20.0, 0.48, 22.0), (0.34, 0.20, 0.95), C_CLAD_DARK, MAT_STEEL)
        m.b.add_box(W(20.0, 0.24, 22.0), (0.42, 0.08, 1.15), (0.82, 0.64, 0.16), MAT_HAZARD)
        for wz in (21.08, 22.92):
            m.b.add_cyl(W(20.0, 0.45, wz - 0.16), W(20.0, 0.45, wz + 0.16), 0.45, 0.45, segs=16, color=(0.12, 0.13, 0.14), mat_id=MAT_POLYMER)
            m.b.add_cyl(W(20.0, 0.45, wz - 0.17), W(20.0, 0.45, wz + 0.17), 0.22, 0.22, segs=12, color=(0.66, 0.68, 0.70), mat_id=MAT_STEEL)
    # SOUTH JETBRIDGE EXTERIOR STAIRS (EXACT CAD: X=11.72..18.24, Z=23.43..25.08, Y=0.0->U entering gap X=16.09..17.98!)
    m.box(16.05, 18.25, U - 0.22, U, 23.43, 25.10, (0.42, 0.44, 0.47), MAT_STEEL, COL_STEEL, label="jb_stair_land")
    m.stair(11.60, 16.05, 23.48, 25.06, 0.0, U, steps=10,
            tread_col=(0.44, 0.46, 0.49), tread_mat=MAT_STEEL,
            rail_col=C_YELLOW_RAIL, axis='X', label="jb_south_stairs", rails=True)
    if not m.spec_only:
        # Grounded steel support columns under jb_stair_land East corners + matching yellow landing guardrails (ZERO cantilever!)
        for (px_j, pz_j) in [(18.18, 23.52), (18.18, 25.02)]:
            m.b.add_cyl(W(px_j, 0.0, pz_j), W(px_j, U - 0.20, pz_j), 0.075, 0.075, segs=8, color=(0.20, 0.22, 0.25), mat_id=MAT_STEEL)
        for ry_j in (U + 0.94, U + 0.48):
            r_rad = 0.038 if ry_j > U + 0.7 else 0.026
            m.b.add_cyl(W(16.05, ry_j, 25.02), W(18.20, ry_j, 25.02), r_rad, r_rad, segs=6, color=C_YELLOW_RAIL, mat_id=MAT_STEEL)
            m.b.add_cyl(W(18.20, ry_j, 23.48), W(18.20, ry_j, 25.02), r_rad, r_rad, segs=6, color=C_YELLOW_RAIL, mat_id=MAT_STEEL)
        for (gx_j, gz_j) in [(16.05, 25.02), (17.12, 25.02), (18.20, 25.02), (18.20, 23.48)]:
            m.b.add_cyl(W(gx_j, U, gz_j), W(gx_j, U + 0.94, gz_j), 0.026, 0.026, segs=6, color=C_YELLOW_RAIL, mat_id=MAT_STEEL)

    # ==========================================================================
    #  11. HERO BOEING 727 TRI-JET ("FLUGRUGER") — HOLLOW WALKABLE + 3 EXITS!
    # ==========================================================================
    _build_boeing_727(m)

    # ==========================================================================
    #  12. TOWERING ROOFS, CURVED ATRIUM GLASS DOME & BURGER TOWN SQUARE SKYLIGHT
    # ==========================================================================
    # Solid interior roof shelter colliders (blocks Harrier / aerial streaks & seals interior rooms!)
    m.col(-59.3, -33.8, CEIL, CEIL + 0.50, -11.9,  21.9, COL_CONC, label="roof_col_sec")
    m.col(-34.0,   6.6, CEIL, CEIL + 0.50, -40.0,  44.8, COL_CONC, label="roof_col_main")
    m.col(  6.6,  15.2, LCL,  LCL + 0.50,  -40.0, -13.8, COL_CONC, label="roof_col_ul")
    m.col( 15.2,  46.0, LCL,  LCL + 0.50,  -40.0, -13.8, COL_CONC, label="roof_col_ll")
    m.col(-44.6, -33.8, CEIL, CEIL + 0.50,  21.9,  31.9, COL_CONC, label="roof_col_gift")
    if not m.spec_only:
        c_ceil = (0.78, 0.79, 0.78)
        c_roof = (0.42, 0.44, 0.46)
        # Security ceiling & roof (X=-59.3..-33.8, Z=-11.9..21.9)
        m.b.add_box(W(-46.5, CEIL + 0.25, 5.0), (12.8, 0.28, 16.9), c_roof, MAT_CONC)
        # Burger Town 100% SEALED roof WITH RECESSED SQUARE SKYLIGHT OVER THE "+" PLANTER (X=-13.8..-6.2, Z=-32.5..-25.0)!
        m.b.add_box(W(-22.1, CEIL + 0.25, -29.8), (8.4, 0.28, 10.2), c_roof, MAT_CONC)   # West of skylight
        m.b.add_box(W( -3.0, CEIL + 0.25, -29.8), (3.4, 0.28, 10.2), c_roof, MAT_CONC)   # East of skylight
        m.b.add_box(W(-10.0, CEIL + 0.25, -36.2), (4.0, 0.28,  3.8), c_roof, MAT_CONC)   # North of skylight
        m.b.add_box(W(-10.0, CEIL + 0.25, -22.4), (4.0, 0.28,  2.8), c_roof, MAT_CONC)   # South of skylight
        # Recessed skylight coffer frame & clear sky glass pane above Burger Town "+" planter!
        m.b.add_box(W(-10.0, CEIL + 0.95, -28.8), (3.9, 0.08, 3.8), C_GLASS_TINT, MAT_GLASS)
        for sx in (-13.8, -6.2):
            m.b.add_box(W(sx, CEIL + 0.55, -28.8), (0.24, 0.52, 3.9), C_CLAD_DARK, MAT_STRUCT)
        for sz in (-32.5, -25.0):
            m.b.add_box(W(-10.0, CEIL + 0.55, sz), (3.9, 0.52, 0.24), C_CLAD_DARK, MAT_STRUCT)
        # SEALED ATRIUM SURROUNDING ROOF DECK (covers ALL areas around the quarter-circle Atrium drum so ZERO sky leaks!)
        m.b.add_box(W(-24.8, CEIL + 0.25, -11.5), (9.8, 0.28,  8.8), c_roof, MAT_CONC)   # North Atrium (Z=-20.3..-2.7)
        m.b.add_box(W(-20.5, CEIL + 0.25,  30.8), (6.0, 0.28, 14.2), c_roof, MAT_CONC)   # South Atrium / Diagonal roof seal
        m.b.add_box(W(-39.2, CEIL + 0.25,  24.8), (5.6, 0.28,  7.4), c_roof, MAT_CONC)   # SW Gift Shop roof seal
        # Seal inner solid hub slab under Atrium dome center (R < R_in = 9.4 around (-33.5, 16.5)) so ZERO open sky gap inside R_in!
        hub_pts = [(-33.5, 16.5)] + [(-33.5 + 9.6 * math.cos(-0.5 * math.pi + (k / 10.0) * 0.5 * math.pi),
                                       16.5 + 9.6 * math.sin(-0.5 * math.pi + (k / 10.0) * 0.5 * math.pi)) for k in range(11)]
        _add_poly_prism(m.b, hub_pts, CEIL - 0.02, CEIL + 0.52, c_roof, MAT_CONC)
        # Seal outer spandrel deck outside the Atrium curved drum (ZERO sky crack between dome ring and flat roof!)
        m.b.add_box(W(-15.8, CEIL + 0.25, 23.0), (1.8, 0.28, 8.2), c_roof, MAT_CONC)
        # Fill the exact outer triangular spandrel corner between the quarter-circle drum (R=18.2) and corner (-15.0, -2.5)!
        spandrel_pts = [(-15.0, -2.5)] + [
            (-33.5 + 17.8 * math.cos(-0.5 * math.pi + (k / 10.0) * 0.5 * math.pi),
              16.5 + 17.8 * math.sin(-0.5 * math.pi + (k / 10.0) * 0.5 * math.pi))
            for k in range(11)
        ]
        _add_poly_prism(m.b, spandrel_pts, CEIL - 0.04, CEIL + 0.54, c_roof, MAT_CONC)
        # Seal SW Diagonal corner ceiling triangle ((-34.2, 31.5) -> (-20.2, 45.2) -> (-20.2, 31.5)) so ZERO sky wedge above window!
        _add_poly_prism(m.b, [(-34.4, 31.4), (-20.2, 45.3), (-20.2, 31.4)], CEIL - 0.04, CEIL + 0.54, c_roof, MAT_CONC)
        # Bookstore + Mid-Cut + Duty Free + South Lobby 100% sealed roof (covers Z=-20.5..+45.0 with ZERO north seam leak!)
        m.b.add_box(W(-7.5, CEIL + 0.25, 12.2), (8.2, 0.28, 32.8), c_roof, MAT_CONC)
        # Upper Lounge solid roof (X=0.0..15.2, Z=-40.0..-13.5, stepping cleanly to LCL!)
        m.b.add_box(W( 5.2, CEIL + 0.25, -26.8), (5.6, 0.28, 13.4), c_roof, MAT_CONC)
        m.b.add_box(W(12.6, LCL  + 0.25, -26.8), (2.8, 0.28, 13.4), c_roof, MAT_CONC)
        # GLASS HALLWAY ANGLED SHED-ROOF SKYLIGHT MONITORS + MAROON PARAPET TRIM (iconic MW2 exterior silhouette!)
        m.b.add_box(W( 3.5, CEIL + 0.25, 36.0), (3.4, 0.28, 9.2), c_roof, MAT_CONC)
        m.b.add_box(W( 6.42, CEIL + 0.56, 6.8), (0.18, 0.42, 20.6), C_REDTOP_BRICK, MAT_CONC)  # Signature maroon parapet fascia!
        m.b.add_box(W( 0.68, CEIL + 0.85, 6.8), (0.18, 0.72, 20.6), C_CLAD_DARK, MAT_STRUCT)
        # Angled shed-roof skylight bays stepping down west->east over Glass Hallway
        m.b.add_box(W( 3.55, CEIL + 0.92, 6.8), (3.05, 0.08, 20.5), C_GLASS_TINT, MAT_GLASS, rot_xyz=(0.0, 0.0, -0.18))
        for mz in range(-13, 28, 4):
            m.b.add_box(W(3.55, CEIL + 0.55, float(mz)), (3.05, 0.22, 0.16), C_CLAD_DARK, MAT_STRUCT, rot_xyz=(0.0, 0.0, -0.18))
        # Lower Lounge Towering Skylight Ceiling Frame (Y=LCL=10.70 — open glass roof bays!)
        m.b.add_box(W(31.0, LCL + 0.15, -26.8), (15.0, 0.06, 12.8), C_GLASS_TINT, MAT_GLASS)
        m.b.add_box(W(15.2, LCL + 0.35, -26.8), (1.4, 0.42, 13.0), c_roof, MAT_CONC)
        m.b.add_box(W(31.0, LCL + 0.35, -39.2), (15.4, 0.42, 1.0), c_roof, MAT_CONC)
        # TRUE QUARTER-CIRCLE CURVED ATRIUM GLASS CLERESTORY DOME (Y = 9.90 .. 15.80 above Giant Pine Tree!)
        # Center of quarter-circle arc at (-33.5, 16.5), radius R=18.5m, sweeping NE toward Bookstore/Burger Town!
        acx, acz = -33.5, 16.5
        R_out, R_in = 18.2, 9.4
        n_arc = 10
        for ai in range(n_arc):
            a0 = -0.5 * math.pi + (ai / float(n_arc)) * (0.5 * math.pi)
            a1 = -0.5 * math.pi + ((ai + 1) / float(n_arc)) * (0.5 * math.pi)
            am = 0.5 * (a0 + a1)
            # Outer curved drum glass wall (Y=CEIL..DOME) + solid ring collar curb + transom + steel mullion post!
            ox0, oz0 = acx + R_out * math.cos(a0), acz + R_out * math.sin(a0)
            ox1, oz1 = acx + R_out * math.cos(a1), acz + R_out * math.sin(a1)
            # Solid lower concrete/steel ring parapet collar at Y=CEIL so ZERO vertical mullions ever float!
            _add_diag_wall(m, ox0, oz0, ox1, oz1, CEIL - 0.42, CEIL + 0.45, 0.56, C_CLAD_DARK, MAT_STRUCT)
            # Mid-height & top horizontal dark steel transom rings around curved glass drum
            _add_diag_wall(m, ox0, oz0, ox1, oz1, CEIL + 2.75, CEIL + 3.05, 0.30, C_CLAD_DARK, MAT_STEEL)
            _add_diag_wall(m, ox0, oz0, ox1, oz1, DOME - 0.36, DOME + 0.14, 0.46, C_CLAD_DARK, MAT_STRUCT)
            _add_diag_wall(m, ox0, oz0, ox1, oz1, CEIL + 0.45, DOME - 0.36, 0.18, C_GLASS_TINT, MAT_GLASS)
            m.b.add_box(W(ox0, 0.5 * (CEIL + DOME), oz0), (0.28, 0.5 * (DOME - CEIL), 0.28), C_CLAD_DARK, MAT_STRUCT)
            # Inner hub collar ring + radial steel roof truss beam at Y=DOME!
            ix0, iz0 = acx + R_in * math.cos(a0), acz + R_in * math.sin(a0)
            ix1, iz1 = acx + R_in * math.cos(a1), acz + R_in * math.sin(a1)
            _add_diag_wall(m, ix0, iz0, ix1, iz1, DOME - 0.40, DOME + 0.15, 0.46, C_CLAD_DARK, MAT_STRUCT)
            imx, imz = acx + R_in * math.cos(am), acz + R_in * math.sin(am)
            omx, omz = acx + R_out * math.cos(am), acz + R_out * math.sin(am)
            m.b.add_cyl(W(imx, DOME - 0.15, imz), W(omx, DOME - 0.15, omz), 0.22, 0.22, segs=8, color=C_CLAD_DARK, mat_id=MAT_STRUCT)
            # Curved glass skylight dome panels overhead
            _add_poly_prism(m.b, [(ix0, iz0), (ox0, oz0), (ox1, oz1), (ix1, iz1)], DOME, DOME + 0.08, C_GLASS_TINT, MAT_GLASS)
        # Solid roof surround over SW Gift Shop & South Atrium + closing end-cap beams of the quarter-circle drum!
        m.b.add_box(W(-32.5, CEIL + 0.25, 25.0), (12.0, 0.28, 8.5), c_roof, MAT_CONC)
        # Authentic airport rooftop HVAC chillers, duct runs & exhaust stacks across flat upper roofs (adds skyline complexity!)
        for (hx_r, hz_r, h_sx, h_sz, h_sy) in [
            (-48.0,  -4.0, 2.4, 1.8, 1.35), (-48.0,   9.5, 2.2, 1.6, 1.20),
            (-24.0, -32.0, 2.6, 1.8, 1.40), ( -3.5, -33.0, 2.2, 1.7, 1.25),
            (  3.4,  28.5, 2.0, 1.6, 1.15), ( 22.0, -34.0, 2.4, 1.8, 1.30),
        ]:
            ry_base = LCL + 0.45 if hx_r > 14.0 else CEIL + 0.48
            m.b.add_box(W(hx_r, ry_base + 0.5 * h_sy, hz_r), (0.5 * h_sx, 0.5 * h_sy, 0.5 * h_sz), (0.54, 0.56, 0.58), MAT_STRUCT, bevel=0.04)
            m.b.add_box(W(hx_r, ry_base + 0.5 * h_sy, hz_r + 0.5 * h_sz + 0.02), (0.36 * h_sx, 0.32 * h_sy, 0.03), (0.20, 0.22, 0.25), MAT_STEEL)
            m.b.add_cyl(W(hx_r - 0.35, ry_base + h_sy, hz_r), W(hx_r - 0.35, ry_base + h_sy + 0.22, hz_r), 0.38, 0.38, segs=12, color=C_CLAD_DARK, mat_id=MAT_STEEL)
            m.b.add_cyl(W(hx_r + 0.35, ry_base + h_sy, hz_r), W(hx_r + 0.35, ry_base + h_sy + 0.22, hz_r), 0.38, 0.38, segs=12, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        m.b.add_box(W(acx + R_out, 0.5 * (CEIL + DOME), acz), (0.32, 0.5 * (DOME - CEIL), 0.32), C_CLAD_DARK, MAT_STRUCT)
        # Recessed overhead LED fluorescent ceiling light fixtures (excluding Atrium dome & Bookstore!)
        for lx in (-51.0, -39.0, -26.0, -18.0, -9.0, 3.2):
            for lz in (-32.0, -20.0, -6.0, 6.0, 18.0, 32.0):
                if (lx < -34.0 and (lz < -10.0 or lz > 18.0)):
                    continue
                if (lx > -16.0 and lx < 1.0 and lz > -20.0 and lz < -2.0):
                    continue  # Bookstore has its own B_CEIL lighting
                if math.hypot(lx - acx, lz - acz) < R_out + 3.0:
                    continue  # Never float an LED bar inside or near the Atrium glass dome!
                if (-15.0 < lx < -5.0 and -33.5 < lz < -24.0):
                    continue  # Never float an LED bar inside the Burger Town skylight!
                m.b.add_box(W(lx, CEIL - 0.08, lz), (1.8, 0.04, 0.18), (0.88, 0.90, 0.94), MAT_EMISS)
    # ==========================================================================
    #  13. ALL 280+ EXACT 1:1 CAD PROP PLACEMENTS (ZERO FLOATING, ZERO GUESSING!)
    # ==========================================================================
    # A. All 71 LD3 ULD Cargo Containers + Smart Merged Cluster Colliders
    _add_clustered_crate_colliders(m, PLACEMENTS["crate"])

    # B. Police Cruiser (exact CAD: X=34.18, Z=-7.08)
    pc = PLACEMENTS["police_car"][0]
    _add_police_cruiser(m, pc[0], pc[2], yaw=pc[6], y0=0.0, label="police_cruiser")

    # C. Orange-Tanked AvGas Fuel Truck (exact CAD: X=58.25, Z=-0.81..3.38)
    fc, ft = PLACEMENTS["fuel_cab"][0], PLACEMENTS["fuel_tank"][0]
    _add_fuel_truck(m, cx=0.5 * (fc[0] + ft[0]), cz_cab=fc[2], cz_tank=ft[2], y0=0.0)

    # D. 3 Tall 13.8m Apron Floodlight Poles (exact CAD)
    for i, (fx, fy0, fz, fL, fW, fH, fyaw) in enumerate(PLACEMENTS["floodlight"]):
        _add_floodlight_pole(m, fx, fz, H=fH, label=f"floodlight_{i}")

    # E. Apron Green Steel-Mesh Luggage Cage (exact CAD)
    ac = PLACEMENTS["apron_cage"][0]
    _add_apron_cage(m, ac[0], ac[2], ac[3], ac[4], ac[5], ac[6])

    # F. All 4 Concrete Jersey Barriers (exact CAD + colliders)
    for i, (bx, by0, bz, bL, bW, bH, byaw) in enumerate(PLACEMENTS["barrier"]):
        ax = 'X' if abs(math.cos(byaw)) > 0.5 else 'Z'
        m.jersey(bx, bz, length=bL, axis=ax, y0=by0, height=bH, label=f"jersey_{i}")

    # G. 100% SOLID PHYSICAL PROPS (ALL Chair Rows, Lounge Sofas, Baggage Golf Carts, Trolleys, Vending, Bins, Barrels & Barricades!)
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["chair_row"]):
        _col_rbox(m, cx, y0, cz, L, Wd, min(1.02, max(0.86, H)), yaw, COL_STEEL, label=f"chair_row_{i}")
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["sofa"]):
        _col_rbox(m, cx, y0, cz, L, Wd, min(0.92, max(0.80, H)), yaw, COL_PROP, label=f"sofa_{i}")
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["luggage_carrier"]):
        _col_rbox(m, cx, y0, cz, L, Wd, 1.48, yaw, COL_STEEL, label=f"golf_cart_{i}")
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["luggage_cart"]):
        _col_rbox(m, cx, y0, cz, L, Wd, 1.05, yaw, COL_STEEL, label=f"luggage_cart_{i}")
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["vending"]):
        v_h = 0.88 if (H < 1.65 and L > 1.80) else min(2.35, max(1.80, H))
        _col_rbox(m, cx, y0, cz, L, Wd, v_h, yaw, COL_STEEL, label=f"vending_{i}")
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["bin"]):
        m.col(cx - 0.30, cx + 0.30, y0, y0 + 0.92, cz - 0.30, cz + 0.30, COL_CONC, label=f"bin_{i}")
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["barrel"]):
        m.col(cx - 0.32, cx + 0.32, y0, y0 + 0.92, cz - 0.32, cz + 0.32, COL_STEEL, label=f"barrel_{i}")
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["stool"]):
        m.col(cx - 0.24, cx + 0.24, y0, y0 + 0.78, cz - 0.24, cz + 0.24, COL_STEEL, label=f"stool_{i}")
    # Standalone apron safety barricades (skip ones already completely enclosed inside a crate stack collider)
    for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["barricade"]):
        enclosed = False
        for (ex0, ex1, ey0, ey1, ez0, ez1, emat) in m.colliders:
            if emat != COL_LADDER and ey0 <= y0 + 0.1 and ey1 >= y0 + 0.85 and ex0 <= cx - 0.25 and ex1 >= cx + 0.25 and ez0 <= cz - 0.25 and ez1 >= cz + 0.25:
                enclosed = True
                break
        if not enclosed:
            _col_rbox(m, cx, y0, cz, L, max(0.34, Wd), 0.92, yaw, COL_CONC, label=f"barricade_{i}")

    # 32 extra realistic abandoned rolling suitcases & travel bags scattered across concourses, security & apron!
    extra_bags = [
        # Security Checkpoint
        (-52.0, U, 4.2, 0.62, 0.30, 0.56, 0.4), (-50.5, U, 5.1, 0.54, 0.28, 0.44, 1.2),
        (-47.2, U, -2.2, 0.68, 0.34, 0.52, -0.5), (-46.5, U, 12.6, 0.58, 0.30, 0.62, 0.8),
        (-39.5, U, 4.8, 0.64, 0.32, 0.48, 2.1), (-37.2, U, 12.0, 0.56, 0.28, 0.58, -1.1),
        # Atrium & SW Gift Shop
        (-26.8, U, 2.2, 0.66, 0.32, 0.60, 0.3), (-25.9, U, 1.6, 0.52, 0.28, 0.36, 1.4),
        (-18.6, U, 8.4, 0.62, 0.30, 0.54, -0.7), (-27.4, U, 12.5, 0.68, 0.34, 0.58, 0.9),
        (-30.2, U, 27.5, 0.60, 0.30, 0.52, 0.6), (-24.5, U, 31.2, 0.64, 0.32, 0.46, -0.4),
        # Burger Town & Upper Lounge
        (-16.5, U, -25.2, 0.62, 0.30, 0.56, 0.2), (-13.8, U, -24.5, 0.56, 0.28, 0.44, 1.6),
        ( -4.2, U, -23.0, 0.64, 0.32, 0.58, -0.8), (  2.2, U, -26.4, 0.60, 0.30, 0.52, 0.5),
        (  5.4, U, -19.2, 0.66, 0.32, 0.48, 1.9), (  7.8, U, -32.6, 0.58, 0.28, 0.60, -0.3),
        # Lower Lounge (by columns, payphones, snack bar & tarmac doors)
        ( 22.8, 0.0, -21.5, 0.64, 0.32, 0.58, 0.7), ( 24.5, 0.0, -16.8, 0.56, 0.28, 0.42, 2.2),
        ( 30.6, 0.0, -29.8, 0.66, 0.34, 0.62, -0.6), ( 31.4, 0.0, -30.5, 0.50, 0.26, 0.38, 1.1),
        ( 35.8, 0.0, -22.2, 0.62, 0.30, 0.54, 0.4), ( 39.2, 0.0, -29.4, 0.68, 0.32, 0.56, -1.3),
        ( 28.4, 0.0, -16.0, 0.58, 0.30, 0.48, 0.9), ( 35.2, 0.0, -15.4, 0.64, 0.32, 0.60, -0.2),
        # Glass Hallway & Apron
        (  1.6, U,  -6.4, 0.62, 0.30, 0.54, 0.3), (  4.8, U,  10.2, 0.58, 0.28, 0.46, 1.5),
        ( 29.4, 0.0,  -4.8, 0.66, 0.34, 0.58, -0.9), ( 38.6, 0.0,   1.2, 0.62, 0.30, 0.52, 0.6),
        ( 44.2, 0.0,  10.4, 0.64, 0.32, 0.56, 1.8), ( 24.5, 0.0,  22.8, 0.58, 0.30, 0.48, -0.5),
    ]
    # 100% SOLID COLLIDERS FOR ALL SUITCASES (auto-cluster pairs within 1.2m so every single bag is solid & steppable!)
    all_bags = list(PLACEMENTS["suitcase"]) + extra_bags
    bag_used = [False] * len(all_bags)
    bag_cid = 0
    for bi in range(len(all_bags)):
        if bag_used[bi]:
            continue
        bag_used[bi] = True
        grp = [all_bags[bi]]
        for bj in range(bi + 1, len(all_bags)):
            if not bag_used[bj]:
                if abs(all_bags[bj][1] - all_bags[bi][1]) < 0.25 and math.hypot(all_bags[bj][0] - all_bags[bi][0], all_bags[bj][2] - all_bags[bi][2]) < 1.25:
                    bag_used[bj] = True
                    grp.append(all_bags[bj])
        bx0 = min(g[0] - 0.5 * max(g[3], g[4]) for g in grp)
        bx1 = max(g[0] + 0.5 * max(g[3], g[4]) for g in grp)
        bz0 = min(g[2] - 0.5 * max(g[3], g[4]) for g in grp)
        bz1 = max(g[2] + 0.5 * max(g[3], g[4]) for g in grp)
        by0 = grp[0][1]
        by1 = max(g[1] + min(0.56, max(0.36, g[5])) for g in grp)
        m.col(bx0, bx1, by0, by1, bz0, bz1, COL_PROP, label=f"suitcase_grp_{bag_cid}")
        bag_cid += 1

    if not m.spec_only:
        for (cx, y0, cz, L, Wd, H, yaw) in PLACEMENTS["chair_row"]:
            _add_chair_row_prop(m.b, cx, y0, cz, L, Wd, yaw)
        for (cx, y0, cz, L, Wd, H, yaw) in PLACEMENTS["sofa"]:
            _add_lounge_sofa(m.b, cx, y0, cz, L, Wd, yaw)
        for (cx, y0, cz, L, Wd, H, yaw) in PLACEMENTS["luggage_carrier"]:
            _add_baggage_cart(m.b, cx, y0, cz, yaw)
        for (cx, y0, cz, L, Wd, H, yaw) in PLACEMENTS["luggage_cart"]:
            _add_baggage_cart(m.b, cx, y0, cz, yaw)
        for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["suitcase"]):
            _add_suitcase(m.b, cx, y0, cz, L, Wd, H, yaw, idx=i)
        for bi_e, (cx, y0, cz, L, Wd, H, yaw) in enumerate(extra_bags):
            _add_suitcase(m.b, cx, y0, cz, L, Wd, H, yaw, idx=bi_e + 11)
        for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["vending"]):
            _add_vending_machine(m.b, cx, y0, cz, L, Wd, H, yaw, idx=i)
        for (cx, y0, cz, L, Wd, H, yaw) in PLACEMENTS["bin"]:
            m.b.add_cyl(W(cx, y0, cz), W(cx, y0 + 0.85, cz), 0.26, 0.28, segs=10, color=(0.48, 0.50, 0.52), mat_id=MAT_CONC)
            m.b.add_cyl(W(cx, y0 + 0.85, cz), W(cx, y0 + 0.92, cz), 0.28, 0.20, segs=10, color=C_CLAD_DARK, mat_id=MAT_STEEL)
        for i, (cx, y0, cz, L, Wd, H, yaw) in enumerate(PLACEMENTS["barrel"]):
            col_dr = (0.64, 0.20, 0.16) if i % 2 == 0 else (0.24, 0.36, 0.48)
            m.b.add_cyl(W(cx, y0, cz), W(cx, y0 + 0.92, cz), 0.30, 0.30, segs=12, color=col_dr, mat_id=MAT_DRUM)
        for (cx, y0, cz, L, Wd, H, yaw) in PLACEMENTS["stool"]:
            m.b.add_cyl(W(cx, y0, cz), W(cx, y0 + 0.72, cz), 0.04, 0.04, segs=8, color=C_CLAD_DARK, mat_id=MAT_STEEL)
            m.b.add_cyl(W(cx, y0 + 0.72, cz), W(cx, y0 + 0.78, cz), 0.20, 0.20, segs=10, color=(0.56, 0.32, 0.20), mat_id=MAT_CLOTH)
        # Apron metal crowd/tarmac safety barricades (low visual guard rails around perimeter/crates)
        for (cx, y0, cz, L, Wd, H, yaw) in PLACEMENTS["barricade"]:
            _add_rbox(m.b, cx, y0 + 0.44, cz, 0.5 * L, 0.42, 0.14, (0.62, 0.60, 0.56), MAT_CONC, yaw=yaw, bevel=0.02)
            _add_rbox(m.b, cx, y0 + 0.88, cz, 0.5 * L, 0.06, 0.08, (0.82, 0.64, 0.16), MAT_HAZARD, yaw=yaw)

    # ==========================================================================
    #  14. CLOSED APRON & GATE 7 PERIMETER WALLS + 45-DEGREE SE CHAINLINK FENCE
    # ==========================================================================
    # Gate 7 North & East Walls (X=45.96..60.8, Z=-39.0..-13.8)
    m.box(45.96, 60.80, 0.0, 4.4, -39.20, -38.75, C_CONC_EXT, MAT_CONC, COL_CONC, label="gate7_n_wall")
    m.box(59.40, 59.95, 0.0, 4.4, -38.80, -21.50, C_CONC_EXT, MAT_CONC, COL_CONC, label="gate7_e_wall")
    # East Apron Perimeter Fence (X=61.2, Z=-21.5..+21.5)
    m.chainlink_perimeter(61.15, 61.55, -21.5, 21.5, curb_h=0.55, total_h=4.4, post_step=4.5, label="apron_e_fence")
    # South Apron Perimeter Fence (Z=30.4, X=6.55..51.2)
    m.chainlink_perimeter(6.55, 51.2, 30.25, 30.65, curb_h=0.55, total_h=4.4, post_step=4.5, label="apron_s_fence")
    # Closed 45-DEGREE SE PERIMETER FENCE (61.3, 21.5) -> (51.2, 30.45) (matches slice_y1_2_lower.png!)
    _add_diag_wall(m, 61.30, 21.50, 51.20, 30.45, 0.0, 0.55, 0.35, C_CONC_EXT, MAT_CONC, COL_CONC, col_segs=24, label="apron_se_curb")
    _add_diag_wall(m, 61.30, 21.50, 51.20, 30.45, 0.55, 4.40, 0.14, (0.34, 0.37, 0.40), MAT_GLASS, COL_STEEL, col_segs=24, label="apron_se_fence")

    # ==========================================================================
    #  15. RICH 360-DEGREE OUTER ZAKHAEV AIRPORT WORLD (m.ext)
    # ==========================================================================
    _build_outer_airport_world(m, hx, hz)

    # ==========================================================================
    #  16. AUTHENTIC MW2 SPAWNS, DOMINATION FLAGS & 60-WAYPOINT NAVGRAPH
    # ==========================================================================
    # Team SW (Task Force 141 — 8 distinct Security & SW Gift Shop spawns: all x < -38.5, y = 3.66!)
    spawns_sw = [
        (-52.5, U,   8.5),  # 1 Security South-West
        (-52.5, U,  -1.5),  # 2 Security North-West
        (-48.5, U,   1.0),  # 3 Security North Lane
        (-48.5, U,  11.5),  # 4 Security South Lane
        (-46.5, U,  15.5),  # 5 Security South-East
        (-53.5, U,   3.5),  # 6 Security Center-West
        (-49.5, U,  -4.5),  # 7 Security North Alcove
        (-39.0, U,  23.5),  # 8 SW Gift Shop
    ]
    # Team NE (Spetsnaz — 8 distinct Gate 7, East Apron & SE Tarmac spawns: all x > 42.0, y = 0.0!)
    spawns_ne = [
        ( 51.5, 0.0, -32.0),  # 1 Gate 7 North
        ( 51.5, 0.0, -24.5),  # 2 Gate 7 South
        ( 54.5, 0.0, -14.0),  # 3 East Apron North (by Boeing 747 nose)
        ( 53.5, 0.0,   4.5),  # 4 East Apron Mid (by Fuel Truck)
        ( 47.5, 0.0,  26.5),  # 5 SE Tarmac South
        ( 43.0, 0.0, -27.5),  # 6 Lower Lounge Far East
        ( 51.0, 0.0, -35.5),  # 7 Gate 7 Far North
        ( 43.5, 0.0,  26.5),  # 8 SE Tarmac Mid-South
    ]
    start_spawn = (-49.5, U, 1.0, 1.5708)  # Clean unobstructed Security spawn looking straight through checkpoint into Atrium!

    dom_flags = [
        (-31.5, U,   24.5),  # Flag A: Gift Shop / South Atrium
        ( 30.0, 0.0,  2.5),  # Flag B: Mid-Apron (between Red Top & Plane North Slide!)
        ( 31.5, 0.0, -27.0), # Flag C: Lower Lounge Center (between Marble Columns!)
    ]

    # 60-Waypoint Connected Navgraph (exact real MW2 routes!)
    wps = [
        # 0..7: Security & Atrium
        (-52.5, U,   -1.0),  # 0 Security NW
        (-52.5, U,   10.0),  # 1 Security SW
        (-43.6, U,   -1.0),  # 2 Security North Portal
        (-43.6, U,   10.5),  # 3 Security South Portal
        (-36.0, U,   -4.0),  # 4 Screening North Lane
        (-36.0, U,    5.5),  # 5 Screening Mid
        (-36.0, U,   13.5),  # 6 Screening South Lane
        (-28.0, U,   -4.0),  # 7 Atrium North-West
        # 8..16: Atrium, Gift Shop & South Lobby
        (-28.0, U,    5.0),  # 8 Atrium West (beside Giant Pine Tree)
        (-18.5, U,    5.0),  # 9 Atrium East (beside Giant Pine Tree)
        (-28.0, U,   15.0),  # 10 Atrium South-West
        (-38.0, U,   23.5),  # 11 SW Gift Shop Interior
        (-28.0, U,   26.5),  # 12 South Atrium Diagonal
        (-16.5, U,   26.5),  # 13 South Atrium East
        ( -5.0, U,   36.0),  # 14 South Lobby Center
        (  3.5, U,   28.0),  # 15 South Lobby / Glass Hallway South
        (-18.0, U,  -12.0),  # 16 Atrium -> Burger Town Corridor
        # 17..23: Bookstore ("traube"), Mid-Cut & Duty-Free
        (-11.5, U,  -15.5),  # 17 Bookstore NW
        ( -8.0, U,  -19.5),  # 18 Bookstore North Doorway -> Burger Town
        ( -3.5, U,   -8.0),  # 19 Bookstore East Doorway -> Glass Hallway
        (-11.5, U,    2.5),  # 20 Central Mid-Cut West
        ( -3.5, U,    2.5),  # 21 Central Mid-Cut East
        ( -5.5, U,   13.5),  # 22 South Duty-Free Center
        ( 58.2, 3.05, 2.3),  # 23 Fuel Tanker Roof / Ladder Top (Y=3.05!)
        # 24..30: Burger Town & Upper Lounge
        (-24.0, U,  -23.5),  # 24 Burger Town Kitchen Front
        (-17.4, U,  -31.0),  # 25 Burger Town NW Plaza
        (-10.0, U,  -34.0),  # 26 Burger Town North of "+" Planter
        ( -4.5, U,  -25.0),  # 27 Burger Town East
        (  3.5, U,  -32.0),  # 28 Upper Lounge North
        (  3.5, U,  -20.0),  # 29 Upper Lounge South
        (  9.5, U,  -27.8),  # 30 Escalators Top Landing (Y=3.66)
        # 31..35: Glass Hallway
        (  3.5, U,  -11.5),  # 31 Glass Hallway Broken Window!
        (  3.5, U,   -2.5),  # 32 Glass Hallway North-Mid
        (  3.5, U,    7.0),  # 33 Glass Hallway Mid
        (  3.5, U,   16.5),  # 34 Glass Hallway South-Mid
        (  8.0, U,   22.0),  # 35 Gate 6 Jetbridge Vestibule
        # 36..41: Lower Lounge & Gate 7 (Y=0.0)
        ( 21.0, 0.0, -27.8), # 36 Escalators Bottom Landing (Y=0.0)
        ( 32.6, 0.0, -31.8), # 37 Lower Lounge North
        ( 32.0, 0.0, -24.5), # 38 Lower Lounge Center (Marble Columns)
        ( 31.2, 0.0, -14.8), # 39 Lower Lounge South Sliding Exit Doors
        ( 40.5, 0.0, -26.5), # 40 Lower Lounge East (by Snack Bar)
        ( 51.5, 0.0, -28.0), # 41 Gate 7 Corridor
        # 42..46: Red Top 2F, Awning & Roof (Y=3.66 / 6.70)
        ( 10.5, U,   -9.5),  # 42 Red Top West Awning
        ( 13.8, 4.8, -4.5),  # 43 Red Top AC Unit Step
        ( 20.0, U,   -8.5),  # 44 Red Top 2F Walk-In Room
        ( 21.2, U,   -2.3),  # 45 Red Top SE Stairs Top Landing
        ( 24.4, MR, -12.2),  # 46 Red Top Roof Deck / High Ladder Top (Y=6.70!)
        # 47..53: Jetbridge & Boeing 727 Cabin + Exits
        ( 17.0, U,   22.0),  # 47 Jetbridge Mid (Top of South Jetbridge Stairs)
        ( 22.3, PL,  14.7),  # 48 Boeing 727 Forward Cabin / Cockpit Entry
        ( 31.2, PL,  14.7),  # 49 Boeing 727 Mid Cabin (NORTH ORANGE SLIDE!)
        ( 35.3, PL,  14.7),  # 50 Boeing 727 Mid-Rear Cabin (SOUTH DIAGONAL RAMP!)
        ( 49.6, PL,  14.7),  # 51 Boeing 727 Rear Ventral Airstair Top
        ( 57.6, 0.0, 14.7),  # 52 Boeing 727 Rear Ventral Airstair Bottom
        ( 10.5, 0.0, 24.3),  # 53 South Jetbridge Stairs Bottom
        # 54..59: Exterior Apron, Fuel Truck & South Tarmac (Y=0.0)
        ( 26.8, 0.0, -12.2), # 54 Red Top High Ladder Bottom / Apron NW
        ( 31.2, 0.0,  2.5),  # 55 North Orange Slide Bottom / Mid-Apron Flag B
        ( 42.0, 0.0, -8.5),  # 56 East-Central Apron (by Police Car)
        ( 54.0, 0.0, -14.0), # 57 East Apron North (Gate 7 / Boeing 747 Nose)
        ( 55.8, 0.0,  2.3),  # 58 East Apron Mid (Fuel Ladder Bottom)
        ( 29.0, 0.0, 25.5),  # 59 South Diagonal Ramp Bottom / South Tarmac
    ]
    assert len(wps) == 60, f"Expected 60 WPs, got {len(wps)}"

    nav_edges = [
        (0, 1), (0, 2), (1, 3), (2, 4), (2, 5), (3, 5), (3, 6),
        (4, 7), (5, 7), (5, 8), (6, 8), (6, 10),
        (7, 8), (7, 16), (8, 9), (8, 10), (9, 20), (9, 13), (9, 16),
        (10, 11), (10, 12), (11, 12), (12, 13), (13, 14), (13, 15), (14, 15), (22, 15), (15, 35),
        (16, 17), (16, 24), (17, 18), (17, 19), (18, 26), (18, 27), (19, 31), (19, 32),
        (20, 21), (21, 32), (21, 33), (22, 34), (23, 58), (23, 57),
        (24, 25), (25, 26), (26, 27), (27, 28), (27, 29), (28, 29), (28, 30), (29, 30), (29, 31),
        (31, 32), (32, 33), (33, 34), (34, 35), (31, 42),
        (30, 36), (36, 37), (36, 38), (37, 38), (37, 40), (38, 39), (38, 40), (40, 41), (41, 57),
        (42, 43), (42, 44), (43, 46), (44, 45), (45, 54), (46, 54),
        (35, 47), (47, 48), (47, 53), (48, 49), (49, 50), (50, 51), (51, 52),
        (49, 55), (50, 59),
        (39, 54), (39, 56), (54, 55), (54, 56), (55, 56), (55, 58), (56, 57), (56, 58),
        (57, 58), (58, 52), (52, 59), (59, 53), (53, 55),
    ]

    power_positions = [
        [20.5, MR,  -5.2, "Red Top Maintenance Roof"],
        [20.2, PL,  14.7, "Boeing 727 Cockpit Sniper Perch"],
        [ 3.5,  U, -11.5, "Glass Hallway Broken Window"],
        [-24.0, U, -23.5, "Burger Town Counter"],
        [ 9.5,  U, -27.8, "Upper Lounge Escalator Balcony"],
        [58.2, 3.05, 3.4, "East Apron Fuel Tanker Catwalk"],
    ]

    spec = {
        "name": "concourse",
        "bounds": [-hx, hx, -hz, hz],
        "arena_hx": hx,
        "arena_hz": hz,
        "floor_y": 0.0,
        "uav_sonar_range": 62.0,
        "radar_range": 50.0,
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
    print(f"[concourse] EXACT 1:1 MW2 Terminal V7 spec: {len(spec['colliders'])} colliders, {len(spec['waypoints'])} WPs, {len(spec['nav_edges'])} edges, hx={spec['arena_hx']}, hz={spec['arena_hz']}")

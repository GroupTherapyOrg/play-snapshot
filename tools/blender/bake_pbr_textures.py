"""
bake_pbr_textures.py - Clean-room 1024x1024 tileable photorealistic PBR texture generator
for SNAPSHOT (play.snapshot.show). Outputs 11 material layers into static/assets/textures/:
  0: Desert Sand & Dry Gravel (wind ripples, gravel pebbles, warm ochre-tan variation, dry cracks)
  1: Weathered Cast Concrete (formwork seams, tie-rod recesses, fine aggregate pitting, warm dust)
  2: Corrugated Rusted Steel Container (trapezoidal ribs, chipped paint, pitted iron-oxide rust)
  3: Chipped Industrial Hazard Enamel (45-deg weathered warning stripes, scratched bare steel, grime)
  4: Structural Industrial Steel (rolled steel plates, staggered seams, flush rivet lines, light patina)
  5: Parkerized Brushed Gunmetal (directional machined steel grain, matte phosphate patina)
  6: Tactical Desert Ripstop Camo Fabric (micro-weave fabric normal + arid camo breakup for uniforms)
  7: Brushed Brass & Optic Hardware (fine anisotropic brushed metallic finish)
  8: Weathered Industrial Timber & Rough-Sawn Planks (wood grain, plank seams, nail heads, splinters)
  9: Smooth Painted & Pitted Industrial Steel (oil drums & refinery pipes: stamped ribs, weld seams, rust)
 10: Matte Micro-Stippled Tactical Polymer & Anodized Aluminum (MAT_POLYMER = 16, zero cloth weave!)

Each layer writes (RGBA preserved for shader microAO and metallic channels, adaptive PNG + zlib-9):
  layer_N_alb.png : RGB = linear-friendly albedo detail multiplier/base, A = baked micro-AO
  layer_N_nrm.png : RG  = tangent-space normal XY (0..1 -> -1..1), B = roughness, A = metallic
"""

import os
import struct
import zlib
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "static", "assets", "textures"))
os.makedirs(OUT_DIR, exist_ok=True)

SIZE = 1024


def _paeth_predictor(a, b, c):
    """Vectorized PNG Paeth predictor on int16 arrays."""
    p = a + b - c
    pa = np.abs(p - a)
    pb = np.abs(p - b)
    pc = np.abs(p - c)
    return np.where((pa <= pb) & (pa <= pc), a, np.where(pb <= pc, b, c))


def write_png_rgba(path, rgba_u8):
    """
    Lossless pure-NumPy + zlib-9 RGBA PNG writer with optimal adaptive per-scanline filtering
    (evaluates PNG filter types 0=None, 1=Sub, 2=Up, 3=Average, 4=Paeth per row).
    Preserves all 4 RGBA channels required by world_pbr.wgsl (alb.a=microAO, nrm.a=metallic)
    while dramatically reducing disk footprint vs unfiltered PNGs.
    """
    h, w, c = rgba_u8.shape
    assert c == 4
    rows = rgba_u8.reshape(h, w * 4).astype(np.int16)
    zero_row = np.zeros((1, w * 4), dtype=np.int16)
    up_rows = np.vstack([zero_row, rows[:-1]])

    left = np.zeros_like(rows)
    left[:, 4:] = rows[:, :-4]

    up_left = np.zeros_like(rows)
    up_left[:, 4:] = up_rows[:, :-4]

    # Compute all 5 candidate filtered scanline arrays (mod 256)
    f0 = rows & 0xFF
    f1 = (rows - left) & 0xFF
    f2 = (rows - up_rows) & 0xFF
    f3 = (rows - ((left + up_rows) >> 1)) & 0xFF
    f4 = (rows - _paeth_predictor(left, up_rows, up_left)) & 0xFF

    candidates = [f0, f1, f2, f3, f4]
    # Standard PNG minimum-sum-of-abs-signed-bytes heuristic per scanline
    scores = np.stack([
        np.sum(np.minimum(cand, 256 - cand), axis=1)
        for cand in candidates
    ], axis=0)
    best_idx = np.argmin(scores, axis=0)

    out_buf = bytearray(h * (1 + w * 4))
    stride = 1 + w * 4
    cands_u8 = [cand.astype(np.uint8) for cand in candidates]
    for y in range(h):
        fi = int(best_idx[y])
        off = y * stride
        out_buf[off] = fi
        out_buf[off + 1:off + stride] = cands_u8[fi][y].tobytes()

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    comp = zlib.compressobj(level=9, method=zlib.DEFLATED, wbits=15, memLevel=9, strategy=zlib.Z_DEFAULT_STRATEGY)
    idat = comp.compress(bytes(out_buf)) + comp.flush()
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    return len(png)


def tile_value_noise(freq_x, seed, freq_y=None):
    """Exact seamless periodic 2D value noise (supports anisotropic freq_x != freq_y)."""
    if freq_y is None:
        freq_y = freq_x
    rng = np.random.default_rng(seed)
    grid = rng.random((freq_y, freq_x), dtype=np.float32)

    tx = np.linspace(0.0, freq_x, SIZE, endpoint=False, dtype=np.float32)
    gx = np.floor(tx).astype(np.int32)
    fx = tx - gx
    sx = fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
    gx0 = gx % freq_x
    gx1 = (gx + 1) % freq_x

    ty = np.linspace(0.0, freq_y, SIZE, endpoint=False, dtype=np.float32)
    gy = np.floor(ty).astype(np.int32)
    fy = ty - gy
    sy = (fy * fy * fy * (fy * (fy * 6.0 - 15.0) + 10.0))[:, None]
    gy0 = (gy % freq_y)[:, None]
    gy1 = ((gy + 1) % freq_y)[:, None]

    c00 = grid[gy0, gx0[None, :]]
    c10 = grid[gy0, gx1[None, :]]
    c01 = grid[gy1, gx0[None, :]]
    c11 = grid[gy1, gx1[None, :]]
    return (c00 * (1.0 - sx) + c10 * sx) * (1.0 - sy) + (c01 * (1.0 - sx) + c11 * sx) * sy


def tile_fbm(base_freq, octaves, seed, persistence=0.52, base_freq_y=None):
    out = np.zeros((SIZE, SIZE), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    fx = base_freq
    fy = base_freq if base_freq_y is None else base_freq_y
    for o in range(octaves):
        out += tile_value_noise(fx, seed + o * 97, freq_y=fy) * amp
        norm += amp
        amp *= persistence
        fx = min(SIZE, fx * 2)
        fy = min(SIZE, fy * 2)
    return out / norm


def tile_voronoi_edge(cells, seed):
    """Seamless periodic Voronoi F2 - F1 distance-to-edge and F1 distance-to-center."""
    rng = np.random.default_rng(seed)
    px = rng.random((cells, cells), dtype=np.float32)
    py = rng.random((cells, cells), dtype=np.float32)
    u = np.linspace(0.0, cells, SIZE, endpoint=False, dtype=np.float32)
    gx = np.floor(u).astype(np.int32)
    fx = u - gx
    gy = gx[:, None]
    fy = fx[:, None]
    gx_r = gx[None, :]
    fx_r = fx[None, :]
    d1 = np.full((SIZE, SIZE), 1e9, dtype=np.float32)
    d2 = np.full((SIZE, SIZE), 1e9, dtype=np.float32)
    for oy in (-1, 0, 1):
        ny = (gy + oy) % cells
        for ox in (-1, 0, 1):
            nx = (gx_r + ox) % cells
            dx = (ox + px[ny, nx]) - fx_r
            dy = (oy + py[ny, nx]) - fy
            dist = np.sqrt(dx * dx + dy * dy)
            mask = dist < d1
            d2 = np.where(mask, d1, np.minimum(d2, dist))
            d1 = np.where(mask, dist, d1)
    return np.clip(d2 - d1, 0.0, 1.0), np.clip(d1, 0.0, 1.0)


def height_to_normal(h, strength=3.0):
    """Periodic Sobel heightfield -> tangent-space normal XY in [0..1] (0.5 = flat)."""
    dx = (
        np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)
        + 0.5 * (np.roll(np.roll(h, -1, axis=1), -1, axis=0) - np.roll(np.roll(h, 1, axis=1), -1, axis=0))
        + 0.5 * (np.roll(np.roll(h, -1, axis=1),  1, axis=0) - np.roll(np.roll(h, 1, axis=1),  1, axis=0))
    ) * (strength * 0.5)
    dy = (
        np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)
        + 0.5 * (np.roll(np.roll(h, -1, axis=0), -1, axis=1) - np.roll(np.roll(h, 1, axis=0), -1, axis=1))
        + 0.5 * (np.roll(np.roll(h, -1, axis=0),  1, axis=1) - np.roll(np.roll(h, 1, axis=0),  1, axis=1))
    ) * (strength * 0.5)
    nz = np.ones_like(h)
    inv = 1.0 / np.sqrt(dx * dx + dy * dy + nz * nz + 1e-8)
    nx = (-dx * inv) * 0.5 + 0.5
    ny = (-dy * inv) * 0.5 + 0.5
    return np.clip(nx, 0.0, 1.0), np.clip(ny, 0.0, 1.0)


def save_layer(idx, name, r, g, b, ao, height, strength, rough, metal):
    nx, ny = height_to_normal(height, strength)
    def u8(arr):
        return np.clip(np.round(arr * 255.0), 0, 255).astype(np.uint8)

    alb = np.stack([u8(r), u8(g), u8(b), u8(ao)], axis=-1)
    nrm = np.stack([u8(nx), u8(ny), u8(rough), u8(metal)], axis=-1)
    sz_a = write_png_rgba(os.path.join(OUT_DIR, f"layer_{idx}_alb.png"), alb)
    sz_n = write_png_rgba(os.path.join(OUT_DIR, f"layer_{idx}_nrm.png"), nrm)
    print(f"[PBR Bake] Layer {idx:2d} ({name}): alb={sz_a/1024:.1f} KB, nrm={sz_n/1024:.1f} KB")
    return sz_a + sz_n


def main():
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    U, V = np.meshgrid(u, u)
    total_bytes = 0

    # -------------------------------------------------------------------------
    # LAYER 0: Rich Desert Sand, Wind Ripples, Dry Gravel/Pebbles & Warm Ochre-Tan Variation
    # -------------------------------------------------------------------------
    n_macro = tile_fbm(4, 5, 101)
    n_mid   = tile_fbm(12, 4, 107)
    n_fine  = tile_fbm(32, 4, 109)
    n_grit  = tile_value_noise(128, 117)
    warp = (n_macro - 0.5) * 1.45 + (n_mid - 0.5) * 0.45
    phase = (U * 6.0 + V * 2.0) * 2.0 * np.pi + warp * 2.4
    ripple = 0.5 + 0.36 * np.sin(phase) + 0.14 * np.sin(phase * 2.0 - 0.6)
    _, peb_d1 = tile_voronoi_edge(26, 127)
    _, grav_d1 = tile_voronoi_edge(52, 139)
    trough_mask = np.clip(1.0 - ripple * 1.15, 0.0, 1.0)
    pebbles = np.clip(1.0 - peb_d1 * 4.4, 0.0, 1.0) ** 1.7 * (0.35 + 0.65 * trough_mask) * (n_mid > 0.38)
    gravel  = np.clip(1.0 - grav_d1 * 3.8, 0.0, 1.0) ** 1.6 * (n_fine > 0.42)

    clay_e, _ = tile_voronoi_edge(10, 149)
    cracks = np.clip((0.055 - clay_e) / 0.055, 0.0, 1.0) * np.clip((n_macro - 0.35) * 2.2, 0.0, 1.0)
    h0 = ripple * 0.34 + n_macro * 0.22 + n_fine * 0.16 + n_grit * 0.08 + pebbles * 0.44 + gravel * 0.24 - cracks * 0.32
    ochre_t = np.clip(n_macro * 0.65 + n_mid * 0.35, 0.0, 1.0)
    sand_base = 0.78 + ripple * 0.11 + (n_fine - 0.5) * 0.13 + (n_grit - 0.5) * 0.07 - cracks * 0.18
    # Gritty desaturated MW2 khaki-ochre hardpan (NEVER lemon-yellow!)
    r0 = np.clip(sand_base * (0.94 + 0.05 * ochre_t) * (1.0 - pebbles * 0.18 - gravel * 0.10), 0.0, 0.98)
    g0 = np.clip(sand_base * (0.86 + 0.03 * ochre_t) * (1.0 - pebbles * 0.17 - gravel * 0.09), 0.0, 0.98)
    b0 = np.clip(sand_base * (0.74 - 0.02 * ochre_t) * (1.0 - pebbles * 0.14 - gravel * 0.08), 0.0, 0.98)
    ao0 = np.clip(0.86 + ripple * 0.10 - pebbles * 0.20 - cracks * 0.34, 0.36, 1.0)
    rough0 = np.clip(0.90 - pebbles * 0.16 + (1.0 - n_grit) * 0.06, 0.72, 0.98)
    metal0 = np.zeros_like(h0, dtype=np.float32)
    total_bytes += save_layer(0, "Desert Hardpan, Sand & Gravel", r0, g0, b0, ao0, h0, 6.4, rough0, metal0)

    # -------------------------------------------------------------------------
    # LAYER 1: Weathered Cast Concrete (clean formwork seams, fine aggregate pitting,
    # subtle warm dust weathering; ZERO diagonal Voronoi crack tiling!)
    # -------------------------------------------------------------------------
    c_macro  = tile_fbm(4, 4, 201)
    c_damp   = tile_fbm(3, 4, 207)
    c_agg    = tile_fbm(24, 4, 211)
    c_pit_n  = tile_value_noise(128, 223)
    c_micro  = tile_fbm(48, 3, 227)
    # Fine isolated aggregate air-void pitting (tiny round pores, never cobweb lines)
    pits = np.clip((0.24 - c_pit_n) * 6.0, 0.0, 1.0) * np.clip((c_agg - 0.36) * 2.2, 0.0, 1.0)
    # Subtle formwork wood-board transfer grain running horizontally along cast lifts
    form_grain = tile_fbm(6, 3, 239, base_freq_y=48)

    # Architectural cast-concrete formwork seams: 2 horizontal pour joints + staggered vertical panel joints
    row_id = np.floor(V * 2.0).astype(np.int32) % 2
    v_joint_p = np.abs(((V * 2.0) % 1.0) - 0.5)
    h_seam = np.clip((v_joint_p - 0.486) / 0.014, 0.0, 1.0)
    u_stag = (U + row_id * 0.5) % 1.0
    u_joint_p = np.abs(((u_stag * 2.0) % 1.0) - 0.5)
    v_seam = np.clip((u_joint_p - 0.488) / 0.012, 0.0, 1.0)
    seam = np.maximum(h_seam, v_seam)
    # Subtle localized bevel wear along formwork seams (organic, not repeating triangles)
    spall = np.clip((np.maximum(v_joint_p, u_joint_p) - 0.460) / 0.032, 0.0, 1.0) * np.clip((c_agg - 0.58) * 3.8, 0.0, 1.0)

    # Restrained recessed formwork tie-rod plugs (2 per panel, subtle scale)
    tx = ((u_stag * 4.0) % 1.0) - 0.5
    ty = ((V * 4.0) % 1.0) - 0.5
    tie_r = np.sqrt(tx * tx + ty * ty)
    tie_hole = np.clip(1.0 - tie_r / 0.034, 0.0, 1.0)

    # Gentle vertical rainwater runoff + warm desert dust settled on porous surface
    streak = tile_fbm(12, 3, 241)
    streak_v = np.mean(streak, axis=0, keepdims=True) * 0.45 + streak * 0.55
    streaks = np.clip((streak_v - 0.52) * 2.2, 0.0, 1.0)
    damp_stain = np.clip((c_damp - 0.48) * 2.0, 0.0, 1.0) * (0.55 + 0.45 * c_macro)
    warm_dust = np.clip((c_macro * 0.60 + c_agg * 0.40 - 0.46) * 1.8, 0.0, 1.0) * 0.20

    # Slight panel-to-panel pour tone shift so cast blocks feel genuine
    panel_id = (row_id * 2 + np.floor(u_stag * 2.0).astype(np.int32)) % 4
    panel_tone = np.array([0.97, 1.03, 0.99, 0.95], dtype=np.float32)[panel_id]

    h1 = (
        c_macro * 0.22 + c_agg * 0.28 + c_micro * 0.14 + form_grain * 0.10
        - pits * 0.38 - seam * 0.46 - spall * 0.24 - tie_hole * 0.44
    )
    base1 = panel_tone * (0.84 + (c_macro - 0.5) * 0.16 + (c_agg - 0.5) * 0.14 + (form_grain - 0.5) * 0.06) * (
        1.0 - seam * 0.34 - spall * 0.18 - tie_hole * 0.32 - pits * 0.20 - damp_stain * 0.16
    )
    r1 = base1 * (1.0 - streaks * 0.22) * (1.0 - warm_dust) + 0.76 * warm_dust
    g1 = base1 * (1.0 - streaks * 0.25) * (1.0 - warm_dust) + 0.68 * warm_dust
    b1 = base1 * (1.0 - streaks * 0.28) * (1.0 - warm_dust) + 0.56 * warm_dust
    ao1 = np.clip(0.88 - seam * 0.46 - spall * 0.28 - tie_hole * 0.42 - pits * 0.28 - streaks * 0.18, 0.26, 1.0)
    rough1 = np.clip(0.85 + pits * 0.09 + seam * 0.06 - damp_stain * 0.12 + warm_dust * 0.08, 0.66, 0.96)
    metal1 = np.full_like(h1, 0.01)
    total_bytes += save_layer(1, "Weathered Cast Concrete", r1, g1, b1, ao1, h1, 5.8, rough1, metal1)

    # -------------------------------------------------------------------------
    # LAYER 2: Corrugated Rusted Steel Shipping Container (for shipping containers only)
    # -------------------------------------------------------------------------
    rib_p = (U * 10.0) % 1.0
    rib = np.clip(np.minimum(rib_p * 6.0, (1.0 - rib_p) * 6.0) - 0.4, 0.0, 1.0)
    rust_n = tile_fbm(6, 5, 307)
    rust_fine = tile_fbm(32, 4, 313)
    edge_wear = np.abs(np.roll(rib, 2, axis=1) - np.roll(rib, -2, axis=1))
    rust_drip_n = tile_fbm(24, 3, 319, base_freq_y=4)
    rust_streak = np.clip((rust_drip_n - 0.46) * 2.8, 0.0, 1.0) * np.clip(0.45 + 0.55 * np.mean(rust_n, axis=0, keepdims=True), 0.0, 1.0)
    rust_mask = np.clip((rust_n * 0.65 + rust_fine * 0.35 + edge_wear * 0.42 + rust_streak * 0.32 - 0.52) * 5.6, 0.0, 1.0)
    weld_h = np.clip((np.abs(((V * 2.0) % 1.0) - 0.5) - 0.488) / 0.012, 0.0, 1.0)
    h2 = rib * 0.68 + rust_fine * 0.28 * rust_mask + (1.0 - rust_mask) * 0.08 - weld_h * 0.30
    paint_mod = 0.82 + rib * 0.18 + (rust_n - 0.5) * 0.16 - weld_h * 0.28 - rust_streak * 0.16
    r2 = paint_mod * (1.0 - rust_mask * 0.38) + rust_mask * 0.40
    g2 = paint_mod * (1.0 - rust_mask * 0.72) + rust_mask * 0.14
    b2 = paint_mod * (1.0 - rust_mask * 0.86) + rust_mask * 0.05
    ao2 = np.clip(0.74 + rib * 0.22 - weld_h * 0.34 - rust_mask * 0.22, 0.24, 1.0)
    rough2 = np.clip(0.38 + rust_mask * 0.54 + (rust_fine - 0.5) * 0.12, 0.24, 0.96)
    metal2 = np.clip(0.64 * (1.0 - rust_mask * 0.84), 0.05, 0.78)
    total_bytes += save_layer(2, "Corrugated Rusted Steel", r2, g2, b2, ao2, h2, 7.8, rough2, metal2)

    # -------------------------------------------------------------------------
    # LAYER 3: Chipped Industrial Hazard Enamel (authentic weathered yellow/black caution stripes)
    # -------------------------------------------------------------------------
    diag = ((U * 4.0 + V * 4.0) % 1.0)
    is_black = (diag > 0.5).astype(np.float32)
    scratches = tile_fbm(12, 4, 401)
    fine_chip = tile_fbm(32, 3, 409)
    scratch_mask = np.clip((scratches * 0.75 + fine_chip * 0.25 - 0.61) * 5.2, 0.0, 1.0)
    grime = tile_fbm(6, 4, 419)
    grime_v = np.mean(grime, axis=0, keepdims=True) * 0.45 + grime * 0.55
    h3 = (1.0 - scratch_mask) * 0.26 + scratches * 0.28 + fine_chip * 0.10
    r3 = np.where(is_black > 0.5, 0.09, 0.72) * (0.72 + grime_v * 0.28)
    g3 = np.where(is_black > 0.5, 0.09, 0.52) * (0.72 + grime_v * 0.28)
    b3 = np.where(is_black > 0.5, 0.10, 0.13) * (0.72 + grime_v * 0.28)
    r3 = r3 * (1.0 - scratch_mask * 0.68) + 0.46 * scratch_mask * 0.68
    g3 = g3 * (1.0 - scratch_mask * 0.68) + 0.45 * scratch_mask * 0.68
    b3 = b3 * (1.0 - scratch_mask * 0.68) + 0.44 * scratch_mask * 0.68
    ao3 = np.clip(0.84 + grime * 0.14 - scratch_mask * 0.18, 0.38, 1.0)
    rough3 = np.clip(0.52 - scratch_mask * 0.22 + (1.0 - grime) * 0.18, 0.24, 0.84)
    metal3 = np.clip(0.18 + scratch_mask * 0.64, 0.12, 0.86)
    total_bytes += save_layer(3, "Chipped Hazard Enamel", r3, g3, b3, ao3, h3, 3.8, rough3, metal3)

    # -------------------------------------------------------------------------
    # LAYER 4: Structural Rolled Industrial Steel Plates (staggered bolted plates,
    # subtle rivet lines, mill-scale brushing, light weathered patina; ZERO dimpled checker!)
    # -------------------------------------------------------------------------
    s_row = np.floor(V * 3.0).astype(np.int32) % 3
    s_u_off = np.array([0.0, 0.5, 0.25], dtype=np.float32)[s_row]
    u_st = (U + s_u_off) % 1.0
    px = np.abs(((u_st * 2.0) % 1.0) - 0.5)
    py = np.abs(((V * 3.0) % 1.0) - 0.5)
    p_seam_x = np.clip((px - 0.488) / 0.012, 0.0, 1.0)
    p_seam_y = np.clip((py - 0.484) / 0.016, 0.0, 1.0)
    p_seam = np.maximum(p_seam_x, p_seam_y)

    # Subtle flush structural rivet lines neatly spaced along horizontal & vertical plate seams
    rivet = np.zeros((SIZE, SIZE), dtype=np.float32)
    # Horizontal border rivets (near py = 0.445)
    rv_u = ((u_st * 16.0) % 1.0) - 0.5
    rv_v_top = (py - 0.445) * 5.5
    riv_h = np.clip(1.0 - np.sqrt((rv_u * 2.6) ** 2 + (rv_v_top * 3.8) ** 2) / 0.32, 0.0, 1.0)
    # Vertical border rivets (near px = 0.455)
    rv_v = ((V * 18.0) % 1.0) - 0.5
    rv_u_side = (px - 0.455) * 6.0
    riv_v = np.clip(1.0 - np.sqrt((rv_u_side * 3.8) ** 2 + (rv_v * 2.6) ** 2) / 0.32, 0.0, 1.0)
    rivet = np.maximum(riv_h, riv_v) * (1.0 - p_seam)

    # Subtle per-plate tonal variation + mill-rolled directional grain + light weathered oxide patina
    plate_id = (s_row * 2 + np.floor(u_st * 2.0).astype(np.int32)) % 6
    plate_tone = np.array([0.94, 1.03, 0.98, 0.91, 1.05, 0.96], dtype=np.float32)[plate_id]
    mill_scale = tile_fbm(6, 4, 503)
    brush_s = tile_fbm(8, 3, 541, base_freq_y=64)
    patina_n = tile_fbm(5, 4, 521)
    patina_m = np.clip((patina_n - 0.56) * 2.6, 0.0, 1.0) * 0.24
    seam_dust = np.clip((np.maximum(px, py) - 0.44) / 0.06, 0.0, 1.0) * 0.22

    h4 = mill_scale * 0.20 + brush_s * 0.14 + rivet * 0.32 - p_seam * 0.52 - patina_m * 0.12
    s4 = plate_tone * (0.80 + (mill_scale - 0.5) * 0.18 + (brush_s - 0.5) * 0.10 + rivet * 0.08) * (1.0 - p_seam * 0.42)
    r4 = s4 * (1.0 - patina_m * 0.45 - seam_dust * 0.30) + 0.50 * patina_m * 0.45 + 0.62 * seam_dust * 0.30
    g4 = s4 * 1.01 * (1.0 - patina_m * 0.62 - seam_dust * 0.35) + 0.36 * patina_m * 0.62 + 0.54 * seam_dust * 0.35
    b4 = s4 * 1.03 * (1.0 - patina_m * 0.72 - seam_dust * 0.40) + 0.24 * patina_m * 0.72 + 0.42 * seam_dust * 0.40
    ao4 = np.clip(0.88 + rivet * 0.04 - p_seam * 0.46 - seam_dust * 0.18, 0.32, 1.0)
    rough4 = np.clip(0.42 + (1.0 - mill_scale) * 0.20 + patina_m * 0.36 + seam_dust * 0.28, 0.30, 0.84)
    metal4 = np.clip(0.76 - patina_m * 0.48 - seam_dust * 0.42 - (1.0 - mill_scale) * 0.10, 0.26, 0.86)
    total_bytes += save_layer(4, "Structural Industrial Steel", r4, g4, b4, ao4, h4, 3.0, rough4, metal4)

    # -------------------------------------------------------------------------
    # LAYER 5: Parkerized Brushed Gunmetal & Machined Weapon Aluminum
    # -------------------------------------------------------------------------
    brush = tile_fbm(8, 4, 601, base_freq_y=128) * 0.68 + tile_value_noise(256, 607) * 0.32
    patina = tile_fbm(6, 4, 613)
    oil_sheen = tile_fbm(4, 3, 619)
    h5 = brush * 0.56 + patina * 0.44
    g5 = 0.84 + (brush - 0.5) * 0.20 + (patina - 0.5) * 0.18
    ao5 = np.clip(0.90 + (patina - 0.5) * 0.18, 0.62, 1.0)
    rough5 = np.clip(0.22 + (1.0 - patina) * 0.24 + (oil_sheen - 0.5) * 0.14 + (brush - 0.5) * 0.08, 0.14, 0.58)
    metal5 = np.full_like(h5, 0.89)
    total_bytes += save_layer(5, "Parkerized Brushed Gunmetal", g5, g5 * 1.01, g5 * 1.03, ao5, h5, 2.8, rough5, metal5)

    # -------------------------------------------------------------------------
    # LAYER 6: Tactical Ripstop Nomex & Arid Digital Camo Fabric
    # -------------------------------------------------------------------------
    weave = 0.5 + 0.24 * np.sin(U * 160.0 * 2.0 * np.pi) + 0.24 * np.sin(V * 160.0 * 2.0 * np.pi)
    rip_grid = ((np.abs(((U * 28.0) % 1.0) - 0.5) > 0.465) | (np.abs(((V * 28.0) % 1.0) - 0.5) > 0.465)).astype(np.float32)
    # Crisp arid digital micro-camo cells + organic cloth crease
    u_pix = np.floor(U * 32.0) / 32.0
    v_pix = np.floor(V * 32.0) / 32.0
    camo_a = tile_fbm(5, 4, 701)
    camo_b = tile_fbm(10, 3, 709)
    pix_hash = np.sin(u_pix * 127.1 + v_pix * 311.7) * 43758.5453
    pix_n = pix_hash - np.floor(pix_hash)
    camo_mix = camo_a * 0.68 + pix_n * 0.32
    blotch = np.where(camo_mix > 0.64, 0.74, np.where(camo_mix < 0.34, 1.12, 0.96))
    h6 = weave * 0.46 + rip_grid * 0.30 + camo_b * 0.20
    f6 = blotch * (0.93 + weave * 0.09 - rip_grid * 0.06)
    ao6 = np.clip(0.86 + weave * 0.10 - rip_grid * 0.09, 0.60, 1.0)
    rough6 = np.clip(0.86 + (1.0 - weave) * 0.10, 0.74, 0.97)
    metal6 = np.full_like(h6, 0.02)
    total_bytes += save_layer(6, "Tactical Ripstop Arid Camo", f6 * 1.02, f6 * 0.98, f6 * 0.91, ao6, h6, 3.2, rough6, metal6)

    # -------------------------------------------------------------------------
    # LAYER 7: Brushed Brass & Optic Hardware
    # -------------------------------------------------------------------------
    br_s = tile_fbm(6, 3, 809, base_freq_y=64) * 0.74 + tile_value_noise(128, 811) * 0.26
    h7 = br_s
    c7 = 0.90 + (br_s - 0.5) * 0.18
    ao7 = np.full_like(h7, 0.95)
    rough7 = np.clip(0.18 + (1.0 - br_s) * 0.15, 0.12, 0.38)
    metal7 = np.full_like(h7, 0.94)
    total_bytes += save_layer(7, "Brushed Brass & Optic Hardware", c7, c7 * 0.98, c7 * 0.95, ao7, h7, 1.5, rough7, metal7)

    # -------------------------------------------------------------------------
    # LAYER 8: Weathered Industrial Timber & Rough-Sawn Wooden Planks (MAT_WOOD = 14)
    # -------------------------------------------------------------------------
    n_planks = 6
    plank_id = np.floor(V * n_planks).astype(np.int32) % n_planks
    pv = (V * n_planks) % 1.0
    w_edge_n = tile_fbm(16, 3, 907)
    h_seam = np.clip((np.abs(pv - 0.5) - (0.455 - 0.015 * w_edge_n)) / 0.045, 0.0, 1.0)
    butt_offsets = np.array([0.18, 0.62, 0.35, 0.81, 0.09, 0.48], dtype=np.float32)
    pu_shifted = (U + butt_offsets[plank_id]) % 1.0
    v_seam = np.clip((0.014 - np.minimum(pu_shifted, 1.0 - pu_shifted)) / 0.014, 0.0, 1.0)
    plank_seam = np.maximum(h_seam, v_seam)

    plank_tones = np.array([0.92, 1.06, 0.87, 1.01, 0.95, 1.08], dtype=np.float32)
    p_tone = plank_tones[plank_id]
    grain_warp = tile_fbm(4, 4, 919, base_freq_y=8)
    grain_rings = 0.5 + 0.5 * np.sin((V * 36.0 + plank_id * 1.7 + grain_warp * 5.8) * 2.0 * np.pi)
    fibers = tile_fbm(8, 4, 929, base_freq_y=96)
    splinters = np.clip((tile_fbm(16, 3, 937, base_freq_y=128) - 0.66) * 4.5, 0.0, 1.0)
    sun_bleach = tile_fbm(4, 4, 947)

    nail_mask = np.zeros((SIZE, SIZE), dtype=np.float32)
    for nu_off in (0.042, 1.0 - 0.042):
        du_n = np.minimum(np.abs(pu_shifted - nu_off), 1.0 - np.abs(pu_shifted - nu_off))
        for nv_off in (0.26, 0.74):
            dv_n = (pv - nv_off) / float(n_planks)
            dist_n = np.sqrt(du_n * du_n + dv_n * dv_n)
            nail_mask = np.maximum(nail_mask, np.clip(1.0 - dist_n / 0.011, 0.0, 1.0))

    h8 = (
        grain_rings * 0.24 + fibers * 0.34 - splinters * 0.28
        - plank_seam * 0.72 - nail_mask * 0.35
    )
    wood_val = p_tone * (0.78 + grain_rings * 0.14 + (fibers - 0.5) * 0.18 + (sun_bleach - 0.5) * 0.14)
    wood_val *= (1.0 - plank_seam * 0.58 - splinters * 0.22)
    r8 = wood_val * 1.04 * (1.0 - nail_mask * 0.62) + nail_mask * 0.18
    g8 = wood_val * 0.97 * (1.0 - nail_mask * 0.68) + nail_mask * 0.14
    b8 = wood_val * 0.85 * (1.0 - nail_mask * 0.72) + nail_mask * 0.12
    ao8 = np.clip(0.88 - plank_seam * 0.56 - splinters * 0.22 - nail_mask * 0.32, 0.20, 1.0)
    rough8 = np.clip(0.80 + (1.0 - grain_rings) * 0.08 + splinters * 0.06 + plank_seam * 0.06, 0.78, 0.92)
    metal8 = np.zeros_like(h8, dtype=np.float32)
    total_bytes += save_layer(8, "Weathered Industrial Timber", r8, g8, b8, ao8, h8, 5.0, rough8, metal8)

    # -------------------------------------------------------------------------
    # LAYER 9: Smooth Painted & Pitted Industrial Steel for Oil Drums & Refinery Pipes (MAT_DRUM = 15)
    # -------------------------------------------------------------------------
    rib_v1 = np.exp(-(((V - 0.30) / 0.022) ** 2))
    rib_v2 = np.exp(-(((V - 0.70) / 0.022) ** 2))
    h_rib = np.clip(rib_v1 + rib_v2, 0.0, 1.0)
    v_wrap = np.minimum(V, 1.0 - V)
    weld_bead = np.exp(-((v_wrap / 0.012) ** 2)) * (0.75 + 0.25 * tile_fbm(32, 2, 1009))

    enamel_n = tile_fbm(16, 4, 1019)
    pit_macro = tile_fbm(5, 5, 1031)
    pit_fine = tile_fbm(32, 4, 1039)
    drip_src = tile_fbm(24, 3, 1051, base_freq_y=4)
    below_r1 = np.clip((V - 0.30) / 0.16, 0.0, 1.0) * np.clip(1.0 - (V - 0.30) / 0.28, 0.0, 1.0) * (V > 0.30)
    below_r2 = np.clip((V - 0.70) / 0.16, 0.0, 1.0) * np.clip(1.0 - (V - 0.70) / 0.28, 0.0, 1.0) * (V > 0.70)
    rust_drip = np.clip((below_r1 + below_r2) * (drip_src * 2.2 - 0.55), 0.0, 1.0)
    chip_mask = np.clip((pit_macro * 0.65 + pit_fine * 0.35 + h_rib * 0.28 - 0.64) * 5.5, 0.0, 1.0)
    rust_pit = np.clip((pit_macro * 0.72 + pit_fine * 0.28 - 0.58) * 4.5 + rust_drip * 0.85, 0.0, 1.0)
    oil_grime = np.clip((tile_fbm(6, 4, 1063) - 0.50) * 2.4, 0.0, 1.0) * (0.45 + 0.55 * (below_r1 + below_r2))

    h9 = (
        h_rib * 0.42 + weld_bead * 0.28 + enamel_n * 0.09
        - chip_mask * 0.16 - rust_pit * 0.24 * pit_fine
    )
    paint9 = 0.88 + h_rib * 0.12 + (enamel_n - 0.5) * 0.10 - oil_grime * 0.34
    r9 = paint9 * (1.0 - rust_pit * 0.42 - chip_mask * 0.25) + rust_pit * 0.36 + chip_mask * 0.12
    g9 = paint9 * (1.0 - rust_pit * 0.70 - chip_mask * 0.25) + rust_pit * 0.14 + chip_mask * 0.12
    b9 = paint9 * (1.0 - rust_pit * 0.82 - chip_mask * 0.22) + rust_pit * 0.06 + chip_mask * 0.13
    ao9 = np.clip(0.86 + h_rib * 0.08 - weld_bead * 0.18 - rust_pit * 0.20 - oil_grime * 0.26, 0.26, 1.0)
    rough9 = np.clip(0.40 + rust_pit * 0.46 + oil_grime * 0.22 - chip_mask * 0.14 + (enamel_n - 0.5) * 0.08, 0.26, 0.94)
    metal9 = np.clip(0.56 + chip_mask * 0.26 - rust_pit * 0.44 - oil_grime * 0.30, 0.10, 0.84)
    total_bytes += save_layer(9, "Smooth Painted Oil Drum & Pipe Steel", r9, g9, b9, ao9, h9, 4.2, rough9, metal9)

    # -------------------------------------------------------------------------
    # LAYER 10: Matte Micro-Stippled Tactical Polymer & Anodized Aluminum (MAT_POLYMER = 16)
    # Fine bead-blasted polymer stipple grain + subtle handling sheen; ZERO cloth waffle weave!
    # -------------------------------------------------------------------------
    stip_hi  = tile_value_noise(128, 1103)
    stip_mid = tile_fbm(32, 3, 1117)
    sheen_lo = tile_fbm(6, 3, 1129)
    micro_scuff = np.clip((tile_fbm(16, 3, 1151, base_freq_y=48) - 0.62) * 3.0, 0.0, 1.0)

    # Very subtle bead-blasted stipple relief (keeps firearm receivers/stocks crisp and sleek)
    h10 = stip_hi * 0.34 + stip_mid * 0.36 + sheen_lo * 0.20 - micro_scuff * 0.10
    p10 = 0.90 + (stip_mid - 0.5) * 0.06 + (sheen_lo - 0.5) * 0.08 + micro_scuff * 0.04
    r10 = p10 * 1.00
    g10 = p10 * 1.00
    b10 = p10 * 1.01
    ao10 = np.clip(0.92 + (stip_mid - 0.5) * 0.08, 0.78, 1.0)
    rough10 = np.clip(0.58 + (1.0 - sheen_lo) * 0.14 - micro_scuff * 0.12 + (stip_hi - 0.5) * 0.06, 0.42, 0.78)
    metal10 = np.clip(0.08 + micro_scuff * 0.12, 0.05, 0.24)
    total_bytes += save_layer(10, "Matte Tactical Polymer & Anodized Aluminum", r10, g10, b10, ao10, h10, 2.2, rough10, metal10)

    print(f"[PBR Bake] All 11 1024x1024 photoreal PBR texture layers saved to {OUT_DIR} (total {total_bytes/1024/1024:.2f} MB)")


if __name__ == "__main__":
    main()

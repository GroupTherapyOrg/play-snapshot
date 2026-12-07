"""
bake_pbr_textures.py - Clean-room 512x512 tileable photorealistic PBR texture generator
for SNAPSHOT (play.snapshot.show). Outputs 10 material layers into static/assets/textures/:
  0: Desert Sand & Dry Gravel (wind ripples, gravel pebbles, warm ochre-tan variation, dry cracks)
  1: Weathered Poured Concrete (damp ground stains, hairline cracks, spalled edges, formwork, tie-holes)
  2: Corrugated Rusted Steel Container (trapezoidal ribs, chipped paint, pitted iron-oxide rust)
  3: Chipped Industrial Hazard Enamel (45-deg weathered warning stripes, scratched bare steel, grime)
  4: Galvanized Refinery Steel & Fine Industrial Diamond-Plate (toned-down spangle, fine tread, welds)
  5: Parkerized Brushed Gunmetal (directional machined steel grain, matte phosphate patina)
  6: Tactical Desert Ripstop Camo & Matte Polymer (micro-weave fabric normal + arid camo breakup)
  7: Brushed Brass & Optic Hardware (fine anisotropic brushed metallic finish)
  8: Weathered Industrial Timber & Rough-Sawn Planks (wood grain, plank seams, nail heads, splinters)
  9: Smooth Painted & Pitted Industrial Steel (oil drums & refinery pipes: stamped ribs, weld seams, rust)

Each layer writes:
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

SIZE = 512


def write_png_rgba(path, rgba_u8):
    """Fast pure-Python + zlib RGBA PNG writer (zero external dependencies beyond numpy)."""
    h, w, c = rgba_u8.shape
    assert c == 4
    raw = b"".join(b"\x00" + rgba_u8[y].tobytes() for y in range(h))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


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
    alb = np.stack([
        np.clip(r * 255.0, 0, 255),
        np.clip(g * 255.0, 0, 255),
        np.clip(b * 255.0, 0, 255),
        np.clip(ao * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    nrm = np.stack([
        np.clip(nx * 255.0, 0, 255),
        np.clip(ny * 255.0, 0, 255),
        np.clip(rough * 255.0, 0, 255),
        np.clip(metal * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    write_png_rgba(os.path.join(OUT_DIR, f"layer_{idx}_alb.png"), alb)
    write_png_rgba(os.path.join(OUT_DIR, f"layer_{idx}_nrm.png"), nrm)
    print(f"[PBR Bake] Layer {idx} ({name}): 512x512 Albedo+AO & Normal+Rough+Metal baked")


def main():
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    U, V = np.meshgrid(u, u)

    # -------------------------------------------------------------------------
    # LAYER 0: Rich Desert Sand, Wind Ripples, Dry Gravel/Pebbles & Warm Ochre-Tan Variation
    # -------------------------------------------------------------------------
    n_macro = tile_fbm(4, 5, 101)
    n_mid   = tile_fbm(12, 4, 107)
    n_fine  = tile_fbm(32, 4, 109)
    n_grit  = tile_value_noise(256, 117)
    # Asymmetric wind-sculpted desert sand ripples (steep lee face, gentle windward slope)
    warp = (n_macro - 0.5) * 1.45 + (n_mid - 0.5) * 0.45
    phase = (U * 6.0 + V * 2.0) * 2.0 * np.pi + warp * 2.4
    ripple = 0.5 + 0.36 * np.sin(phase) + 0.14 * np.sin(phase * 2.0 - 0.6)
    # Dual-scale dry desert pebbles & gravel patches (accumulated in ripple troughs)
    _, peb_d1 = tile_voronoi_edge(26, 127)
    _, grav_d1 = tile_voronoi_edge(52, 139)
    trough_mask = np.clip(1.0 - ripple * 1.15, 0.0, 1.0)
    pebbles = np.clip(1.0 - peb_d1 * 4.4, 0.0, 1.0) ** 1.7 * (0.35 + 0.65 * trough_mask) * (n_mid > 0.38)
    gravel  = np.clip(1.0 - grav_d1 * 3.8, 0.0, 1.0) ** 1.6 * (n_fine > 0.42)
    # Subtle baked alkali mud cracks in flat dry silt depressions
    crack_e, _ = tile_voronoi_edge(8, 149)
    crack = np.clip(1.0 - crack_e * 34.0, 0.0, 1.0) * np.clip((0.46 - n_macro) * 4.5, 0.0, 1.0)

    h0 = ripple * 0.38 + n_macro * 0.22 + n_fine * 0.14 + n_grit * 0.06 + pebbles * 0.36 + gravel * 0.18 - crack * 0.28
    # Warm ochre-tan mineral variation + darker gray-brown desert gravel stones
    ochre_t = np.clip(n_macro * 0.65 + n_mid * 0.35, 0.0, 1.0)
    sand_base = 0.78 + ripple * 0.14 + (n_fine - 0.5) * 0.12 + (n_grit - 0.5) * 0.06
    r0 = sand_base * (0.98 + 0.08 * ochre_t) * (1.0 - pebbles * 0.22 - gravel * 0.12 - crack * 0.34)
    g0 = sand_base * (0.91 + 0.04 * ochre_t) * (1.0 - pebbles * 0.20 - gravel * 0.12 - crack * 0.36)
    b0 = sand_base * (0.79 - 0.03 * ochre_t) * (1.0 - pebbles * 0.14 - gravel * 0.10 - crack * 0.34)
    ao0 = np.clip(0.84 + ripple * 0.14 - pebbles * 0.20 - crack * 0.42, 0.32, 1.0)
    rough0 = np.clip(0.88 - pebbles * 0.14 + (1.0 - n_grit) * 0.08, 0.72, 0.98)
    metal0 = np.zeros_like(h0, dtype=np.float32)
    save_layer(0, "Desert Sand & Dry Gravel", r0, g0, b0, ao0, h0, 5.4, rough0, metal0)

    # -------------------------------------------------------------------------
    # LAYER 1: Weathered Poured Concrete (damp stains, spalled edges, cracks, tie-holes, runoff)
    # -------------------------------------------------------------------------
    c_macro = tile_fbm(4, 5, 201)
    c_damp  = tile_fbm(3, 4, 207)
    c_stucco = tile_fbm(24, 4, 211)
    c_pores = tile_value_noise(128, 223)
    c_edge, _ = tile_voronoi_edge(6, 229)
    c_edge2, _ = tile_voronoi_edge(14, 233)
    # Primary & branching weathered cracks
    hairline = np.clip(1.0 - c_edge * 34.0, 0.0, 1.0) * (c_macro > 0.42)
    micro_crk = np.clip(1.0 - c_edge2 * 44.0, 0.0, 1.0) * (c_stucco > 0.56) * 0.65
    cracks = np.clip(hairline + micro_crk, 0.0, 1.0)
    # Formwork horizontal & vertical pour joints (2x2 concrete panels) + spalled edge chipping!
    sx = np.abs(((U * 2.0) % 1.0) - 0.5)
    sy = np.abs(((V * 2.0) % 1.0) - 0.5)
    edge_dist = np.maximum(sx, sy)
    seam = np.clip((edge_dist - 0.484) / 0.016, 0.0, 1.0)
    spall = np.clip((edge_dist - 0.445) / 0.045, 0.0, 1.0) * np.clip((c_stucco - 0.56) * 4.5, 0.0, 1.0)
    # Recessed concrete formwork tie-rod dimples + rust drip ring below each tie-hole
    tx = ((U * 4.0) % 1.0) - 0.5
    ty = ((V * 4.0) % 1.0) - 0.5
    tie_r = np.sqrt(tx * tx + ty * ty)
    tie_hole = np.clip(1.0 - tie_r / 0.058, 0.0, 1.0)
    tie_drip = np.clip(1.0 - np.abs(tx) / 0.045, 0.0, 1.0) * np.clip((ty + 0.02) / 0.24, 0.0, 1.0) * np.clip(1.0 - (ty + 0.02) / 0.34, 0.0, 1.0) * (ty > -0.02)
    # Vertical rain/rust weathering streaks + dark damp ground mottling
    streak = tile_fbm(16, 3, 241)
    streak_v = np.mean(streak, axis=0, keepdims=True) * 0.52 + streak * 0.48
    streaks = np.clip((streak_v - 0.49) * 2.8, 0.0, 1.0)
    damp_stain = np.clip((c_damp - 0.46) * 2.6, 0.0, 1.0) * (0.55 + 0.45 * c_macro)

    h1 = (
        c_macro * 0.26 + c_stucco * 0.40 + c_pores * 0.16
        - seam * 0.52 - spall * 0.42 - tie_hole * 0.62 - cracks * 0.42
    )
    base1 = (0.80 + c_macro * 0.22 + (c_stucco - 0.5) * 0.18) * (
        1.0 - seam * 0.38 - spall * 0.26 - tie_hole * 0.44 - cracks * 0.34 - damp_stain * 0.22
    )
    r1 = base1 * (1.0 - streaks * 0.14) + tie_drip * 0.07
    g1 = base1 * (1.0 - streaks * 0.21 - tie_drip * 0.08)
    b1 = base1 * (1.0 - streaks * 0.28 - tie_drip * 0.16)
    ao1 = np.clip(0.88 - seam * 0.46 - spall * 0.28 - tie_hole * 0.54 - cracks * 0.42 - streaks * 0.16 - damp_stain * 0.10, 0.22, 1.0)
    rough1 = np.clip(0.88 - c_pores * 0.10 - damp_stain * 0.14 + seam * 0.08 + spall * 0.08, 0.62, 0.97)
    metal1 = np.full_like(h1, 0.02)
    save_layer(1, "Weathered Poured Concrete", r1, g1, b1, ao1, h1, 5.8, rough1, metal1)

    # -------------------------------------------------------------------------
    # LAYER 2: Corrugated Rusted Steel Shipping Container (for shipping containers only)
    # -------------------------------------------------------------------------
    rib_p = (U * 10.0) % 1.0
    rib = np.clip(np.minimum(rib_p * 6.0, (1.0 - rib_p) * 6.0) - 0.4, 0.0, 1.0)
    rust_n = tile_fbm(6, 5, 307)
    rust_fine = tile_fbm(32, 4, 313)
    edge_wear = np.abs(np.roll(rib, 2, axis=1) - np.roll(rib, -2, axis=1))
    rust_mask = np.clip((rust_n * 0.70 + rust_fine * 0.30 + edge_wear * 0.36 - 0.54) * 5.2, 0.0, 1.0)
    weld_h = np.clip((np.abs(((V * 2.0) % 1.0) - 0.5) - 0.488) / 0.012, 0.0, 1.0)
    h2 = rib * 0.68 + rust_fine * 0.24 * rust_mask + (1.0 - rust_mask) * 0.08 - weld_h * 0.28
    paint_mod = 0.86 + rib * 0.18 + (rust_n - 0.5) * 0.14 - weld_h * 0.25
    r2 = paint_mod * (1.0 - rust_mask * 0.36) + rust_mask * 0.42
    g2 = paint_mod * (1.0 - rust_mask * 0.68) + rust_mask * 0.15
    b2 = paint_mod * (1.0 - rust_mask * 0.82) + rust_mask * 0.06
    ao2 = np.clip(0.75 + rib * 0.22 - weld_h * 0.32 - rust_mask * 0.18, 0.28, 1.0)
    rough2 = np.clip(0.44 + rust_mask * 0.46 + (rust_fine - 0.5) * 0.10, 0.30, 0.96)
    metal2 = np.clip(0.58 * (1.0 - rust_mask * 0.80), 0.06, 0.72)
    save_layer(2, "Corrugated Rusted Steel", r2, g2, b2, ao2, h2, 7.2, rough2, metal2)

    # -------------------------------------------------------------------------
    # LAYER 3: Chipped Industrial Hazard Enamel (authentic weathered yellow/black caution stripes)
    # -------------------------------------------------------------------------
    diag = ((U * 4.0 + V * 4.0) % 1.0)
    is_black = (diag > 0.5).astype(np.float32)
    scratches = tile_fbm(12, 5, 401)
    fine_chip = tile_fbm(32, 3, 409)
    scratch_mask = np.clip((scratches * 0.75 + fine_chip * 0.25 - 0.61) * 5.2, 0.0, 1.0)
    grime = tile_fbm(6, 4, 419)
    grime_v = np.mean(grime, axis=0, keepdims=True) * 0.45 + grime * 0.55
    h3 = (1.0 - scratch_mask) * 0.28 + scratches * 0.32 + fine_chip * 0.12
    # Slightly weathered industrial safety ochre-yellow (authentic oil-field paint, not toy neon)
    r3 = np.where(is_black > 0.5, 0.10, 0.86) * (0.76 + grime_v * 0.28)
    g3 = np.where(is_black > 0.5, 0.10, 0.63) * (0.76 + grime_v * 0.28)
    b3 = np.where(is_black > 0.5, 0.11, 0.10) * (0.76 + grime_v * 0.28)
    r3 = r3 * (1.0 - scratch_mask * 0.68) + 0.46 * scratch_mask * 0.68
    g3 = g3 * (1.0 - scratch_mask * 0.68) + 0.45 * scratch_mask * 0.68
    b3 = b3 * (1.0 - scratch_mask * 0.68) + 0.44 * scratch_mask * 0.68
    ao3 = np.clip(0.84 + grime * 0.14 - scratch_mask * 0.18, 0.38, 1.0)
    rough3 = np.clip(0.52 - scratch_mask * 0.22 + (1.0 - grime) * 0.18, 0.24, 0.84)
    metal3 = np.clip(0.18 + scratch_mask * 0.64, 0.12, 0.86)
    save_layer(3, "Chipped Hazard Enamel", r3, g3, b3, ao3, h3, 4.2, rough3, metal3)

    # -------------------------------------------------------------------------
    # LAYER 4: Toned-Down Galvanized Refinery Steel & Finer Industrial Diamond-Plate
    # (Higher-frequency subtle tread + brushed zinc spangle; eliminates polka-dot specular noise!)
    # -------------------------------------------------------------------------
    du = (U * 32.0) % 1.0 - 0.5
    dv = (V * 32.0) % 1.0 - 0.5
    checker = ((np.floor(U * 32.0) + np.floor(V * 32.0)) % 2.0) > 0.5
    tread_a = np.clip(1.0 - (np.abs(du) * 5.6 + np.abs(dv) * 2.2), 0.0, 1.0)
    tread_b = np.clip(1.0 - (np.abs(dv) * 5.6 + np.abs(du) * 2.2), 0.0, 1.0)
    tread = np.where(checker, tread_a, tread_b)
    # Subtle welded plate borders (2x2 panels) + restrained flush bolts
    px = np.abs(((U * 2.0) % 1.0) - 0.5)
    py = np.abs(((V * 2.0) % 1.0) - 0.5)
    p_seam = np.clip((np.maximum(px, py) - 0.486) / 0.014, 0.0, 1.0)
    rv_x = np.abs(((U * 12.0) % 1.0) - 0.5)
    rv_y = np.abs(((V * 12.0) % 1.0) - 0.5)
    on_border = (np.maximum(px, py) > 0.435) & (np.maximum(px, py) < 0.472)
    rivet = np.where(on_border, np.clip(1.0 - np.sqrt(rv_x * rv_x + rv_y * rv_y) / 0.13, 0.0, 1.0), 0.0)
    zinc = tile_fbm(8, 5, 503)
    dust = tile_fbm(4, 4, 521)
    brush_s = tile_fbm(8, 3, 541, base_freq_y=64)
    # Restrained height relief so normals look crisp and grounded without sparkling noise
    h4 = tread * 0.16 + rivet * 0.28 + zinc * 0.24 + brush_s * 0.14 - p_seam * 0.48
    s4 = (0.76 + zinc * 0.22 + (brush_s - 0.5) * 0.10 + tread * 0.06 + rivet * 0.10) * (1.0 - p_seam * 0.38)
    dust_m = np.clip((dust - 0.52) * 2.0, 0.0, 1.0) * 0.18
    r4 = s4 * (1.0 - dust_m) + 0.66 * dust_m
    g4 = s4 * 1.005 * (1.0 - dust_m) + 0.58 * dust_m
    b4 = s4 * 1.02 * (1.0 - dust_m) + 0.46 * dust_m
    ao4 = np.clip(0.86 + tread * 0.06 - p_seam * 0.45 - dust_m * 0.12, 0.32, 1.0)
    rough4 = np.clip(0.46 + (1.0 - zinc) * 0.22 + dust_m * 0.28 - tread * 0.05, 0.34, 0.82)
    metal4 = np.clip(0.72 - (1.0 - zinc) * 0.14 - dust_m * 0.45, 0.32, 0.84)
    save_layer(4, "Galvanized Refinery Steel", r4, g4, b4, ao4, h4, 3.2, rough4, metal4)

    # -------------------------------------------------------------------------
    # LAYER 5: Parkerized Brushed Gunmetal & Machined Weapon Aluminum
    # -------------------------------------------------------------------------
    brush = tile_fbm(8, 4, 601, base_freq_y=96) * 0.70 + tile_value_noise(256, 607) * 0.30
    patina = tile_fbm(6, 4, 613)
    h5 = brush * 0.52 + patina * 0.48
    g5 = 0.86 + (brush - 0.5) * 0.16 + (patina - 0.5) * 0.16
    ao5 = np.clip(0.90 + (patina - 0.5) * 0.16, 0.65, 1.0)
    rough5 = np.clip(0.24 + (1.0 - patina) * 0.20 + (brush - 0.5) * 0.08, 0.16, 0.54)
    metal5 = np.full_like(h5, 0.87)
    save_layer(5, "Parkerized Brushed Gunmetal", g5, g5 * 1.01, g5 * 1.03, ao5, h5, 2.2, rough5, metal5)

    # -------------------------------------------------------------------------
    # LAYER 6: Tactical Ripstop Desert Camo Fabric & Matte Polymer
    # -------------------------------------------------------------------------
    weave = 0.5 + 0.25 * np.sin(U * 128.0 * 2.0 * np.pi) + 0.25 * np.sin(V * 128.0 * 2.0 * np.pi)
    rip_grid = ((np.abs(((U * 24.0) % 1.0) - 0.5) > 0.45) | (np.abs(((V * 24.0) % 1.0) - 0.5) > 0.45)).astype(np.float32)
    camo_a = tile_fbm(4, 4, 701)
    camo_b = tile_fbm(8, 3, 709)
    blotch = np.where(camo_a > 0.60, 0.76, np.where(camo_b < 0.36, 1.15, 0.98))
    h6 = weave * 0.45 + rip_grid * 0.35 + camo_b * 0.20
    f6 = blotch * (0.94 + weave * 0.08 - rip_grid * 0.05)
    ao6 = np.clip(0.88 + weave * 0.10 - rip_grid * 0.08, 0.65, 1.0)
    rough6 = np.clip(0.84 + (1.0 - weave) * 0.10, 0.74, 0.96)
    metal6 = np.full_like(h6, 0.02)
    save_layer(6, "Tactical Ripstop Camo", f6 * 1.01, f6 * 0.99, f6 * 0.94, ao6, h6, 2.8, rough6, metal6)

    # -------------------------------------------------------------------------
    # LAYER 7: Brushed Brass & Optic Hardware
    # -------------------------------------------------------------------------
    br_s = tile_fbm(6, 3, 809, base_freq_y=64) * 0.72 + tile_value_noise(128, 811) * 0.28
    h7 = br_s
    c7 = 0.90 + (br_s - 0.5) * 0.20
    ao7 = np.full_like(h7, 0.95)
    rough7 = np.clip(0.18 + (1.0 - br_s) * 0.15, 0.12, 0.38)
    metal7 = np.full_like(h7, 0.94)
    save_layer(7, "Brushed Brass & Optic Hardware", c7, c7 * 0.98, c7 * 0.95, ao7, h7, 1.6, rough7, metal7)

    # -------------------------------------------------------------------------
    # LAYER 8: Weathered Industrial Timber & Rough-Sawn Wooden Planks (MAT_WOOD = 14)
    # Distinct wood grain, plank seams, staggered butt joints, recessed nail heads, splinters!
    # -------------------------------------------------------------------------
    n_planks = 6
    plank_id = np.floor(V * n_planks).astype(np.int32) % n_planks
    pv = (V * n_planks) % 1.0
    # Horizontal plank seams with slight rough-sawn waviness
    w_edge_n = tile_fbm(16, 3, 907)
    h_seam = np.clip((np.abs(pv - 0.5) - (0.455 - 0.015 * w_edge_n)) / 0.045, 0.0, 1.0)
    # Staggered vertical butt joints per plank row (tiles cleanly in U and V!)
    butt_offsets = np.array([0.18, 0.62, 0.35, 0.81, 0.09, 0.48], dtype=np.float32)
    pu_shifted = (U + butt_offsets[plank_id]) % 1.0
    v_seam = np.clip((0.014 - np.minimum(pu_shifted, 1.0 - pu_shifted)) / 0.014, 0.0, 1.0)
    plank_seam = np.maximum(h_seam, v_seam)

    # Per-plank brightness/tint offset so adjacent planks read unmistakably as separate boards
    plank_tones = np.array([0.92, 1.06, 0.87, 1.01, 0.95, 1.08], dtype=np.float32)
    p_tone = plank_tones[plank_id]
    # Anisotropic domain-warped wood grain rings + fine longitudinal splinters/fibers
    grain_warp = tile_fbm(4, 4, 919, base_freq_y=8)
    grain_rings = 0.5 + 0.5 * np.sin((V * 36.0 + plank_id * 1.7 + grain_warp * 5.8) * 2.0 * np.pi)
    fibers = tile_fbm(8, 4, 929, base_freq_y=96)
    splinters = np.clip((tile_fbm(16, 3, 937, base_freq_y=128) - 0.66) * 4.5, 0.0, 1.0)
    sun_bleach = tile_fbm(4, 4, 947)

    # Recessed rusted steel nail heads paired on either side of each vertical butt joint!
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
    # Warm desaturated sun-bleached lumber multiplier (works cleanly over warm brown vertex colors)
    wood_val = p_tone * (0.78 + grain_rings * 0.14 + (fibers - 0.5) * 0.18 + (sun_bleach - 0.5) * 0.14)
    wood_val *= (1.0 - plank_seam * 0.58 - splinters * 0.22)
    r8 = wood_val * 1.04 * (1.0 - nail_mask * 0.62) + nail_mask * 0.18
    g8 = wood_val * 0.97 * (1.0 - nail_mask * 0.68) + nail_mask * 0.14
    b8 = wood_val * 0.85 * (1.0 - nail_mask * 0.72) + nail_mask * 0.12
    ao8 = np.clip(0.88 - plank_seam * 0.56 - splinters * 0.22 - nail_mask * 0.32, 0.20, 1.0)
    rough8 = np.clip(0.80 + (1.0 - grain_rings) * 0.08 + splinters * 0.06 + plank_seam * 0.06, 0.78, 0.92)
    metal8 = np.zeros_like(h8, dtype=np.float32)
    save_layer(8, "Weathered Industrial Timber", r8, g8, b8, ao8, h8, 5.2, rough8, metal8)

    # -------------------------------------------------------------------------
    # LAYER 9: Smooth Painted & Pitted Industrial Steel for Oil Drums & Refinery Pipes (MAT_DRUM = 15)
    # Horizontal stamped barrel ribs & circumferential weld seams, chipped primer, rust streaks, grime!
    # ZERO vertical corrugated container ribs!
    # -------------------------------------------------------------------------
    # Horizontal stamped barrel ribs / circumferential welded pipe beads (2 crisp bands per tile along V)
    rib_v1 = np.exp(-(((V - 0.30) / 0.022) ** 2))
    rib_v2 = np.exp(-(((V - 0.70) / 0.022) ** 2))
    h_rib = np.clip(rib_v1 + rib_v2, 0.0, 1.0)
    # Subtle circumferential weld bead near V=0.0/1.0
    v_wrap = np.minimum(V, 1.0 - V)
    weld_bead = np.exp(-((v_wrap / 0.012) ** 2)) * (0.75 + 0.25 * tile_fbm(32, 2, 1009))

    # Smooth industrial enamel orange-peel micro-texture + localized chipped primer & rust pitting
    enamel_n = tile_fbm(16, 4, 1019)
    pit_macro = tile_fbm(5, 5, 1031)
    pit_fine = tile_fbm(32, 4, 1039)
    # Rust streaks running vertically downward from stamped ribs and weld seams!
    drip_src = tile_fbm(24, 3, 1051, base_freq_y=4)
    below_r1 = np.clip((V - 0.30) / 0.16, 0.0, 1.0) * np.clip(1.0 - (V - 0.30) / 0.28, 0.0, 1.0) * (V > 0.30)
    below_r2 = np.clip((V - 0.70) / 0.16, 0.0, 1.0) * np.clip(1.0 - (V - 0.70) / 0.28, 0.0, 1.0) * (V > 0.70)
    rust_drip = np.clip((below_r1 + below_r2) * (drip_src * 2.2 - 0.55), 0.0, 1.0)
    # Chipped paint exposing dark bare steel/primer along rib crests & random scuffs
    chip_mask = np.clip((pit_macro * 0.65 + pit_fine * 0.35 + h_rib * 0.28 - 0.64) * 5.5, 0.0, 1.0)
    rust_pit = np.clip((pit_macro * 0.72 + pit_fine * 0.28 - 0.58) * 4.5 + rust_drip * 0.85, 0.0, 1.0)
    oil_grime = np.clip((tile_fbm(6, 4, 1063) - 0.50) * 2.4, 0.0, 1.0) * (0.45 + 0.55 * (below_r1 + below_r2))

    h9 = (
        h_rib * 0.42 + weld_bead * 0.28 + enamel_n * 0.09
        - chip_mask * 0.16 - rust_pit * 0.24 * pit_fine
    )
    # Clean satin painted metal base (multiplies cleanly with drum red/blue/olive or rusty pipe vertex color)
    paint9 = 0.88 + h_rib * 0.12 + (enamel_n - 0.5) * 0.10 - oil_grime * 0.34
    # Blend chipped grey-primer/bare metal and iron-oxide rust streaks
    r9 = paint9 * (1.0 - rust_pit * 0.42 - chip_mask * 0.25) + rust_pit * 0.36 + chip_mask * 0.12
    g9 = paint9 * (1.0 - rust_pit * 0.70 - chip_mask * 0.25) + rust_pit * 0.14 + chip_mask * 0.12
    b9 = paint9 * (1.0 - rust_pit * 0.82 - chip_mask * 0.22) + rust_pit * 0.06 + chip_mask * 0.13
    ao9 = np.clip(0.86 + h_rib * 0.08 - weld_bead * 0.18 - rust_pit * 0.20 - oil_grime * 0.26, 0.26, 1.0)
    rough9 = np.clip(0.40 + rust_pit * 0.46 + oil_grime * 0.22 - chip_mask * 0.14 + (enamel_n - 0.5) * 0.08, 0.26, 0.94)
    metal9 = np.clip(0.56 + chip_mask * 0.26 - rust_pit * 0.44 - oil_grime * 0.30, 0.10, 0.84)
    save_layer(9, "Smooth Painted Oil Drum & Pipe Steel", r9, g9, b9, ao9, h9, 4.4, rough9, metal9)

    print(f"[PBR Bake] All 10 512x512 photoreal PBR texture layers saved to {OUT_DIR}")


if __name__ == "__main__":
    main()

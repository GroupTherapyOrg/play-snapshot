"""
bake_pbr_textures.py — Clean-room 512x512 tileable photorealistic PBR texture generator
for SNAPSHOT (play.snapshot.show). Outputs 8 material layers into static/assets/textures/:
  0: Desert Sand & Oil-Stained Gravel (wind ripples, pebbles, dry cracks, grit)
  1: Weathered Poured Concrete (formwork panels, tie-holes, stucco pores, cracks, runoff stains)
  2: Corrugated Rusted Steel Container (trapezoidal ribs, chipped paint, pitted iron-oxide rust)
  3: Chipped Industrial Hazard Enamel (45-deg warning stripes, scratched bare steel, grime)
  4: Galvanized Refinery Steel & Diamond-Plate Grating (3D diamond tread, weld seams, rivets)
  5: Parkerized Brushed Gunmetal (directional machined steel grain, subtle oil sheen)
  6: Tactical Desert Ripstop Camo & Polymer (micro-weave fabric normal + arid camo breakup)
  7: Brushed Brass / Weathered Timber & Hardware (fine fibrous grain + metallic specular)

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


def tile_value_noise(freq, seed):
    """Exact seamless periodic 2D value noise via bilinear + quintic smoothstep."""
    rng = np.random.default_rng(seed)
    grid = rng.random((freq, freq), dtype=np.float32)
    t = np.linspace(0.0, freq, SIZE, endpoint=False, dtype=np.float32)
    gx = np.floor(t).astype(np.int32)
    fx = t - gx
    sx = fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
    gx0 = gx % freq
    gx1 = (gx + 1) % freq
    gy0 = gx0[:, None]
    gy1 = gx1[:, None]
    sy = sx[:, None]
    c00 = grid[gy0, gx0[None, :]]
    c10 = grid[gy0, gx1[None, :]]
    c01 = grid[gy1, gx0[None, :]]
    c11 = grid[gy1, gx1[None, :]]
    return (c00 * (1.0 - sx) + c10 * sx) * (1.0 - sy) + (c01 * (1.0 - sx) + c11 * sx) * sy


def tile_fbm(base_freq, octaves, seed, persistence=0.52):
    out = np.zeros((SIZE, SIZE), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    freq = base_freq
    for o in range(octaves):
        out += tile_value_noise(freq, seed + o * 97) * amp
        norm += amp
        amp *= persistence
        freq = min(SIZE, freq * 2)
    return out / norm


def tile_voronoi_edge(cells, seed):
    """Seamless periodic Voronoi F2 - F1 distance-to-edge (crisp cracks, pebbles, rust cells!)."""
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
    print(f"[PBR Bake] Layer {idx} ({name}): 512x512 Albedo+AO & Normal+Rough+Metal baked!")


def main():
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    U, V = np.meshgrid(u, u)

    # LAYER 0: Sun-baked desert sand, wind-blown ripples, scattered gravel pebbles & dry alkali cracks
    n_macro = tile_fbm(4, 5, 101)
    n_fine  = tile_fbm(32, 4, 109)
    n_grit  = tile_value_noise(256, 117)
    warp    = tile_fbm(4, 3, 123) * 0.22
    ripple  = 0.5 + 0.5 * np.sin((U * 8.0 + V * 2.0 + warp) * 2.0 * np.pi)
    ripple  = ripple ** 1.4
    cracks_e, pebbles_d = tile_voronoi_edge(16, 131)
    pebble  = np.clip(1.0 - pebbles_d * 2.4, 0.0, 1.0) * (n_fine > 0.56)
    crack   = np.clip(1.0 - cracks_e * 26.0, 0.0, 1.0) * np.clip((0.52 - n_macro) * 3.0, 0.0, 1.0)
    h0 = ripple * 0.36 + n_macro * 0.34 + n_fine * 0.20 + n_grit * 0.10 + pebble * 0.35 - crack * 0.30
    tone = 0.78 + n_macro * 0.28 + (n_grit - 0.5) * 0.14 - crack * 0.24 - pebble * 0.10
    ao0  = np.clip(0.84 + ripple * 0.14 - crack * 0.35 - pebble * 0.12, 0.35, 1.0)
    rough0 = np.clip(0.88 - pebble * 0.18 + (n_fine - 0.5) * 0.12, 0.55, 0.98)
    metal0 = np.full_like(h0, 0.02)
    save_layer(0, "Desert Sand & Gravel", tone * 1.02, tone * 0.96, tone * 0.86, ao0, h0, 4.8, rough0, metal0)

    # LAYER 1: Weathered poured concrete (formwork joints, tie-rod holes, stucco pores, runoff streaks, hairline cracks)
    c_macro = tile_fbm(4, 5, 201)
    c_stucco = tile_fbm(24, 4, 211)
    c_pores = tile_value_noise(128, 223)
    c_edge, _ = tile_voronoi_edge(6, 229)
    hairline = np.clip(1.0 - c_edge * 42.0, 0.0, 1.0) * (c_macro > 0.48)
    # Formwork horizontal & vertical panel seams (2x2 concrete pours per tile)
    sx = np.abs(((U * 2.0) % 1.0) - 0.5)
    sy = np.abs(((V * 2.0) % 1.0) - 0.5)
    seam = np.clip((np.maximum(sx, sy) - 0.486) / 0.014, 0.0, 1.0)
    # Recessed concrete formwork tie-rod dimples
    tx = ((U * 4.0) % 1.0) - 0.5
    ty = ((V * 4.0) % 1.0) - 0.5
    tie_hole = np.clip(1.0 - np.sqrt(tx * tx + ty * ty) / 0.055, 0.0, 1.0)
    # Vertical rain/rust weathering streaks
    streak = tile_fbm(16, 3, 241)
    streak_v = np.mean(streak, axis=0, keepdims=True) * 0.45 + streak * 0.55
    streaks = np.clip((streak_v - 0.52) * 2.4, 0.0, 1.0) * (1.0 - V * 0.4)
    h1 = c_macro * 0.30 + c_stucco * 0.42 + c_pores * 0.18 - seam * 0.48 - tie_hole * 0.55 - hairline * 0.36
    base1 = (0.84 + c_macro * 0.24 + (c_stucco - 0.5) * 0.14) * (1.0 - seam * 0.34 - tie_hole * 0.38 - hairline * 0.28)
    r1 = base1 * (1.0 - streaks * 0.12)
    g1 = base1 * (1.0 - streaks * 0.18)
    b1 = base1 * (1.0 - streaks * 0.24)
    ao1 = np.clip(0.92 - seam * 0.45 - tie_hole * 0.50 - hairline * 0.35 - streaks * 0.15, 0.25, 1.0)
    rough1 = np.clip(0.86 - c_pores * 0.12 + seam * 0.10, 0.62, 0.96)
    metal1 = np.full_like(h1, 0.03)
    save_layer(1, "Weathered Concrete", r1, g1, b1, ao1, h1, 5.2, rough1, metal1)

    # LAYER 2: Corrugated Rusted Steel Shipping Container (sharp trapezoidal ribs + chipped enamel + iron oxide rust!)
    rib_p = (U * 10.0) % 1.0
    # Crisp trapezoidal metal profile: flat valley -> steep wall -> flat crest -> steep wall
    rib = np.clip(np.minimum(rib_p * 6.0, (1.0 - rib_p) * 6.0) - 0.4, 0.0, 1.0)
    rust_n = tile_fbm(6, 5, 307)
    rust_fine = tile_fbm(32, 4, 313)
    edge_wear = np.abs(np.roll(rib, 2, axis=1) - np.roll(rib, -2, axis=1))
    rust_mask = np.clip((rust_n * 0.72 + rust_fine * 0.28 + edge_wear * 0.32 - 0.56) * 5.2, 0.0, 1.0)
    weld_h = np.clip((np.abs(((V * 2.0) % 1.0) - 0.5) - 0.488) / 0.012, 0.0, 1.0)
    h2 = rib * 0.68 + rust_fine * 0.22 * rust_mask + (1.0 - rust_mask) * 0.08 - weld_h * 0.28
    # Albedo modulates vertex container color (red/blue/olive); rust overrides toward gritty dark burnt-orange oxide
    paint_mod = 0.88 + rib * 0.18 + (rust_n - 0.5) * 0.14 - weld_h * 0.25
    r2 = paint_mod * (1.0 - rust_mask * 0.35) + rust_mask * 0.42
    g2 = paint_mod * (1.0 - rust_mask * 0.68) + rust_mask * 0.16
    b2 = paint_mod * (1.0 - rust_mask * 0.82) + rust_mask * 0.07
    ao2 = np.clip(0.76 + rib * 0.22 - weld_h * 0.30 - rust_mask * 0.16, 0.30, 1.0)
    rough2 = np.clip(0.42 + rust_mask * 0.48 + (rust_fine - 0.5) * 0.10, 0.28, 0.96)
    metal2 = np.clip(0.62 * (1.0 - rust_mask * 0.78), 0.08, 0.75)
    save_layer(2, "Corrugated Rusted Steel", r2, g2, b2, ao2, h2, 7.5, rough2, metal2)

    # LAYER 3: Worn Industrial Hazard Enamel (45-deg crisp stripes + scratched bare steel + oil grime)
    diag = ((U * 4.0 + V * 4.0) % 1.0)
    is_black = (diag > 0.5).astype(np.float32)
    scratches = tile_fbm(12, 5, 401)
    scratch_mask = np.clip((scratches - 0.64) * 5.0, 0.0, 1.0)
    grime = tile_fbm(6, 4, 419)
    h3 = (1.0 - scratch_mask) * 0.25 + scratches * 0.35
    r3 = np.where(is_black > 0.5, 0.11, 0.94) * (0.82 + grime * 0.24)
    g3 = np.where(is_black > 0.5, 0.11, 0.70) * (0.82 + grime * 0.24)
    b3 = np.where(is_black > 0.5, 0.12, 0.12) * (0.82 + grime * 0.24)
    r3 = r3 * (1.0 - scratch_mask * 0.7) + 0.55 * scratch_mask * 0.7
    g3 = g3 * (1.0 - scratch_mask * 0.7) + 0.56 * scratch_mask * 0.7
    b3 = b3 * (1.0 - scratch_mask * 0.7) + 0.58 * scratch_mask * 0.7
    ao3 = np.clip(0.86 + grime * 0.14 - scratch_mask * 0.15, 0.4, 1.0)
    rough3 = np.clip(0.46 - scratch_mask * 0.24 + (1.0 - grime) * 0.14, 0.18, 0.75)
    metal3 = np.clip(0.22 + scratch_mask * 0.68, 0.15, 0.92)
    save_layer(3, "Worn Hazard Enamel", r3, g3, b3, ao3, h3, 4.0, rough3, metal3)

    # LAYER 4: Galvanized Refinery Steel & Raised Diamond-Plate Catwalk Grating (rivets + weld seams!)
    # Alternating perpendicular raised diamond treads (classic industrial steel deck!)
    du = (U * 16.0) % 1.0 - 0.5
    dv = (V * 16.0) % 1.0 - 0.5
    checker = ((np.floor(U * 16.0) + np.floor(V * 16.0)) % 2.0) > 0.5
    tread_a = np.clip(1.0 - (np.abs(du) * 5.2 + np.abs(dv) * 2.1), 0.0, 1.0)
    tread_b = np.clip(1.0 - (np.abs(dv) * 5.2 + np.abs(du) * 2.1), 0.0, 1.0)
    tread = np.where(checker, tread_a, tread_b)
    # Steel plate borders + corner rivets (2x2 steel plates)
    px = np.abs(((U * 2.0) % 1.0) - 0.5)
    py = np.abs(((V * 2.0) % 1.0) - 0.5)
    p_seam = np.clip((np.maximum(px, py) - 0.484) / 0.016, 0.0, 1.0)
    rv_x = np.abs(((U * 8.0) % 1.0) - 0.5)
    rv_y = np.abs(((V * 8.0) % 1.0) - 0.5)
    on_border = (np.maximum(px, py) > 0.40) & (np.maximum(px, py) < 0.47)
    rivet = np.where(on_border, np.clip(1.0 - np.sqrt(rv_x * rv_x + rv_y * rv_y) / 0.16, 0.0, 1.0), 0.0)
    zinc = tile_fbm(8, 5, 503)
    h4 = tread * 0.42 + rivet * 0.50 + zinc * 0.16 - p_seam * 0.55
    s4 = (0.76 + zinc * 0.34 + tread * 0.14 + rivet * 0.18) * (1.0 - p_seam * 0.42)
    ao4 = np.clip(0.84 + tread * 0.12 - p_seam * 0.48, 0.30, 1.0)
    rough4 = np.clip(0.36 + (1.0 - zinc) * 0.24 - tread * 0.10, 0.18, 0.72)
    metal4 = np.clip(0.78 + tread * 0.12 - (1.0 - zinc) * 0.14, 0.50, 0.94)
    save_layer(4, "Galvanized Diamond-Plate Steel", s4, s4 * 1.01, s4 * 1.03, ao4, h4, 6.2, rough4, metal4)

    # LAYER 5: Parkerized Brushed Gunmetal & Machined Weapon Aluminum
    brush_u = tile_fbm(64, 3, 601)
    # Stretch noise horizontally for authentic CNC brushed-metal grain!
    brush = 0.65 * np.mean(brush_u.reshape(SIZE, 64, 8), axis=2).repeat(8, axis=1) + 0.35 * tile_value_noise(256, 607)
    patina = tile_fbm(6, 4, 613)
    h5 = brush * 0.55 + patina * 0.45
    g5 = 0.86 + (brush - 0.5) * 0.18 + (patina - 0.5) * 0.16
    ao5 = np.clip(0.90 + (patina - 0.5) * 0.16, 0.65, 1.0)
    rough5 = np.clip(0.24 + (1.0 - patina) * 0.18 + (brush - 0.5) * 0.08, 0.14, 0.52)
    metal5 = np.full_like(h5, 0.88)
    save_layer(5, "Parkerized Brushed Gunmetal", g5, g5 * 1.01, g5 * 1.03, ao5, h5, 2.2, rough5, metal5)

    # LAYER 6: Tactical Ripstop Desert Camo Fabric & Knurled Polymer
    # Fine ripstop micro-grid weave + organic desert camo blotches
    weave = 0.5 + 0.25 * np.sin(U * 128.0 * 2.0 * np.pi) + 0.25 * np.sin(V * 128.0 * 2.0 * np.pi)
    rip_grid = ((np.abs(((U * 24.0) % 1.0) - 0.5) > 0.45) | (np.abs(((V * 24.0) % 1.0) - 0.5) > 0.45)).astype(np.float32)
    camo_a = tile_fbm(4, 4, 701)
    camo_b = tile_fbm(8, 3, 709)
    blotch = np.where(camo_a > 0.60, 0.76, np.where(camo_b < 0.36, 1.16, 0.98))
    h6 = weave * 0.45 + rip_grid * 0.35 + camo_b * 0.20
    f6 = blotch * (0.94 + weave * 0.08 - rip_grid * 0.05)
    ao6 = np.clip(0.88 + weave * 0.10 - rip_grid * 0.08, 0.65, 1.0)
    rough6 = np.clip(0.84 + (1.0 - weave) * 0.10, 0.72, 0.96)
    metal6 = np.full_like(h6, 0.03)
    save_layer(6, "Tactical Ripstop Camo", f6 * 1.01, f6 * 0.99, f6 * 0.94, ao6, h6, 2.8, rough6, metal6)

    # LAYER 7: Brushed Brass / Chrome Hardware
    br = tile_fbm(32, 3, 809)
    br_s = 0.7 * np.mean(br.reshape(SIZE, 32, 16), axis=2).repeat(16, axis=1) + 0.3 * tile_value_noise(128, 811)
    h7 = br_s
    c7 = 0.90 + (br_s - 0.5) * 0.22
    ao7 = np.full_like(h7, 0.95)
    rough7 = np.clip(0.18 + (1.0 - br_s) * 0.14, 0.10, 0.38)
    metal7 = np.full_like(h7, 0.94)
    save_layer(7, "Brushed Brass & Chrome", c7, c7 * 0.98, c7 * 0.95, ao7, h7, 1.6, rough7, metal7)

    print(f"[PBR Bake] All 8 512x512 photoreal PBR texture layers saved to {OUT_DIR}")


if __name__ == "__main__":
    main()

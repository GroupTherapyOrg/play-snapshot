// post_bloom.wgsl - 120 FPS Single-Pass Post-Process for 4x Hardware MSAA HDR:
// 4-Level Dual-Kawase Bloom Pyramid, Edge-Clamped 4-Tap CAS (0.075), ACES Filmic Tone Map,
// Subtle Filmic Color Grade, Vignette, Stun Flash Overlay, and Damage Crimson Pulse.
//
// Bind Group 0 Layout:
//   Bloom pyramid (fs_bloom_prefilter, fs_bloom_down, fs_bloom_up) & fs_post fallback:
//     @binding(0) srcTex   : texture_2d<f32>
//     @binding(1) postSamp : sampler
//   Final combine pass (fs_post_combine):
//     @binding(0) srcTex   : texture_2d<f32> (4x MSAA resolved HDR texture)
//     @binding(1) postSamp : sampler         (linear clamp-to-edge)
//     @binding(2) bloomTex : texture_2d<f32> (4-level Dual-Kawase bloom mip 0)
//     @binding(3) postUni  : uniform PostUniforms (32 bytes = 8 x f32, 16-byte aligned):
//                            stunFlash, damage, mapTheme (0/1/2), bloomAmt,
//                            sunU, sunV (projected screen-space sun coords), sunVis (0..1), timeSec

struct PostUniforms {
  stunFlash : f32,
  damage    : f32,
  mapTheme  : f32,
  bloomAmt  : f32,
  sunU      : f32,
  sunV      : f32,
  sunVis    : f32,
  timeSec   : f32,
};

@group(0) @binding(0) var srcTex   : texture_2d<f32>;
@group(0) @binding(1) var postSamp : sampler;
@group(0) @binding(2) var bloomTex : texture_2d<f32>;
@group(0) @binding(3) var<uniform> postUni : PostUniforms;

struct PostOut {
  @builtin(position) pos : vec4<f32>,
  @location(0) uv : vec2<f32>,
};

fn fullscreenTri(vid : u32) -> PostOut {
  var p = array<vec2<f32>, 3>(
    vec2<f32>(-1.0, -1.0),
    vec2<f32>( 3.0, -1.0),
    vec2<f32>(-1.0,  3.0)
  );
  var out : PostOut;
  out.pos = vec4<f32>(p[vid], 0.0, 1.0);
  out.uv  = vec2<f32>(p[vid].x * 0.5 + 0.5, 0.5 - p[vid].y * 0.5);
  return out;
}

@vertex
fn vs_post(@builtin(vertex_index) vid : u32) -> PostOut {
  return fullscreenTri(vid);
}

@vertex
fn vs_quad(@builtin(vertex_index) vid : u32) -> PostOut {
  return fullscreenTri(vid);
}

fn lumaHDR(c : vec3<f32>) -> f32 {
  return dot(max(c, vec3<f32>(0.0)), vec3<f32>(0.2126, 0.7152, 0.0722));
}

fn lumaSRGB(c : vec3<f32>) -> f32 {
  return dot(c, vec3<f32>(0.299, 0.587, 0.114));
}

fn postHash21(p : vec2<f32>) -> f32 {
  var q = fract(p * vec2<f32>(123.34, 456.21));
  q += dot(q, q + 45.32);
  return fract(q.x * q.y);
}

fn postNoise(p : vec2<f32>) -> f32 {
  let i = floor(p);
  let f = fract(p);
  let u2 = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(postHash21(i), postHash21(i + vec2<f32>(1.0, 0.0)), u2.x),
    mix(postHash21(i + vec2<f32>(0.0, 1.0)), postHash21(i + vec2<f32>(1.0, 1.0)), u2.x),
    u2.y
  );
}

fn postIGN(p : vec2<f32>) -> f32 {
  return fract(52.9829189 * fract(dot(p, vec2<f32>(0.06711056, 0.00583715))));
}

fn bloomPrefilterTap(c : vec3<f32>) -> vec3<f32> {
  let clean = min(max(c, vec3<f32>(0.0)), vec3<f32>(10.0));
  let lum = lumaHDR(clean);
  let knee = smoothstep(1.16, 2.25, lum);
  return clean * knee;
}

fn karisWeight(c : vec3<f32>) -> f32 {
  return 1.0 / (1.0 + lumaHDR(c));
}

// ---- BLOOM PASS A (MIP 0): KARIS-WEIGHTED SOFT-KNEE PREFILTER DOWNSAMPLE ----
@fragment
fn fs_bloom_prefilter(inp : PostOut) -> @location(0) vec4<f32> {
  let dims = vec2<f32>(textureDimensions(srcTex));
  let px = 1.0 / max(dims, vec2<f32>(1.0));
  let uv = inp.uv;

  let c0 = bloomPrefilterTap(textureSampleLevel(srcTex, postSamp, uv, 0.0).rgb);
  let c1 = bloomPrefilterTap(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(-px.x, -px.y), 0.0).rgb);
  let c2 = bloomPrefilterTap(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( px.x, -px.y), 0.0).rgb);
  let c3 = bloomPrefilterTap(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(-px.x,  px.y), 0.0).rgb);
  let c4 = bloomPrefilterTap(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( px.x,  px.y), 0.0).rgb);

  let w0 = karisWeight(c0) * 0.5;
  let w1 = karisWeight(c1) * 0.125;
  let w2 = karisWeight(c2) * 0.125;
  let w3 = karisWeight(c3) * 0.125;
  let w4 = karisWeight(c4) * 0.125;
  let wSum = max(w0 + w1 + w2 + w3 + w4, 0.0001);

  let outCol = (c0 * w0 + c1 * w1 + c2 * w2 + c3 * w3 + c4 * w4) / wSum;
  return vec4<f32>(outCol, 1.0);
}

// ---- BLOOM PASS B (MIPS 1..3): 5-TAP DUAL-KAWASE DOWNSAMPLE ----
@fragment
fn fs_bloom_down(inp : PostOut) -> @location(0) vec4<f32> {
  let dims = vec2<f32>(textureDimensions(srcTex));
  let hp = 0.5 / max(dims, vec2<f32>(1.0));
  let uv = inp.uv;

  var sum = textureSampleLevel(srcTex, postSamp, uv, 0.0).rgb * 4.0;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(-hp.x * 2.0, -hp.y * 2.0), 0.0).rgb;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( hp.x * 2.0, -hp.y * 2.0), 0.0).rgb;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(-hp.x * 2.0,  hp.y * 2.0), 0.0).rgb;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( hp.x * 2.0,  hp.y * 2.0), 0.0).rgb;

  return vec4<f32>(sum * 0.125, 1.0);
}

// ---- BLOOM PASS C (UPSAMPLE PYRAMID): 8-TAP DUAL-KAWASE TENT FILTER ----
@fragment
fn fs_bloom_up(inp : PostOut) -> @location(0) vec4<f32> {
  let dims = vec2<f32>(textureDimensions(srcTex));
  let px = 1.0 / max(dims, vec2<f32>(1.0));
  let uv = inp.uv;

  var sum = vec3<f32>(0.0);
  // 4 cardinal taps (weight 2 each) + 4 diagonal taps (weight 1 each) = 12 total
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(-px.x,  0.0), 0.0).rgb * 2.0;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( px.x,  0.0), 0.0).rgb * 2.0;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( 0.0, -px.y), 0.0).rgb * 2.0;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( 0.0,  px.y), 0.0).rgb * 2.0;

  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(-px.x, -px.y), 0.0).rgb;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( px.x, -px.y), 0.0).rgb;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(-px.x,  px.y), 0.0).rgb;
  sum += textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( px.x,  px.y), 0.0).rgb;

  return vec4<f32>(sum * (1.0 / 12.0), 1.0);
}

// ---- ACES FILMIC TONE MAPPING + LINEAR->sRGB ENCODING ----
fn tonemapACES(hdr : vec3<f32>) -> vec3<f32> {
  var col = max(hdr, vec3<f32>(0.0)) * 1.08;
  col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
  return pow(clamp(col, vec3<f32>(0.0), vec3<f32>(1.0)), vec3<f32>(1.0 / 2.2));
}

// ---- LIGHTWEIGHT 4-TAP CONTRAST-ADAPTIVE SHARPEN (0.075 STRENGTH, EDGE-CLAMPED) ----
fn applyCAS4(uv : vec2<f32>, px : vec2<f32>) -> vec3<f32> {
  let hdrM = max(textureSampleLevel(srcTex, postSamp, uv, 0.0).rgb, vec3<f32>(0.0));
  let hdrN = max(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( 0.0, -px.y), 0.0).rgb, vec3<f32>(0.0));
  let hdrS = max(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( 0.0,  px.y), 0.0).rgb, vec3<f32>(0.0));
  let hdrW = max(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(-px.x,  0.0), 0.0).rgb, vec3<f32>(0.0));
  let hdrE = max(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( px.x,  0.0), 0.0).rgb, vec3<f32>(0.0));

  let mn = min(hdrM, min(min(hdrN, hdrS), min(hdrW, hdrE)));
  let mx = max(hdrM, max(max(hdrN, hdrS), max(hdrW, hdrE)));
  let lRange = lumaHDR(mx - mn);
  let lMax = max(lumaHDR(mx), 0.001);

  // Gate sharpening down on steep silhouette edges and bright HDR highlights for zero haloing
  let edgeGate = 1.0 - smoothstep(0.18, 0.62, lRange / (1.0 + lMax));
  let hdrGate  = 1.0 - smoothstep(1.20, 2.40, lMax);
  let avg4 = (hdrN + hdrS + hdrW + hdrE) * 0.25;
  return clamp(hdrM + (hdrM - avg4) * (0.075 * edgeGate * hdrGate), mn, mx);
}

// ---- FINAL COMBINE: 4x MSAA HDR + 4-TAP CAS (0.075) + BLOOM + ACES + GRADE + VFX ----
@fragment
fn fs_post_combine(inp : PostOut) -> @location(0) vec4<f32> {
  let dims = vec2<f32>(textureDimensions(srcTex));
  let px = 1.0 / max(dims, vec2<f32>(1.0));
  let uv = inp.uv;

  // Step 1: Crisp edge-clamped 4-tap CAS on resolved MSAA HDR + bloom + lightweight 8-tap radial atmospheric sun veil
  let sharpHdr = applyCAS4(uv, px);
  let blm = max(textureSampleLevel(bloomTex, postSamp, uv, 0.0).rgb, vec3<f32>(0.0));
  let bloomAmt = select(postUni.bloomAmt, 0.22, postUni.bloomAmt <= 0.0);
  var shaft = vec3<f32>(0.0);
  let sunVis = clamp(postUni.sunVis, 0.0, 1.0);
  if (sunVis > 0.01) {
    let sunPivot = vec2<f32>(postUni.sunU, postUni.sunV);
    let rayVec = sunPivot - uv;
    let jit = postIGN(inp.pos.xy);
    var wAcc = 0.0;
    for (var i = 0; i < 8; i++) {
      let fi = (f32(i) + jit) * 0.125;
      let wt = (1.0 - fi * 0.78);
      let suv = clamp(uv + rayVec * (fi * 0.48), vec2<f32>(0.01), vec2<f32>(0.99));
      shaft += max(textureSampleLevel(bloomTex, postSamp, suv, 0.0).rgb, vec3<f32>(0.0)) * wt;
      wAcc += wt;
    }
    shaft = (shaft / max(wAcc, 0.001)) * sunVis;
  }

  // Step 2: Single ACES Filmic tonemap + Linear->sRGB
  var col = tonemapACES(sharpHdr + blm * bloomAmt + shaft * 0.16);

  // Step 3: Authentic MW2 filmic grade (slightly desaturated gritty khaki/slate contrast, ZERO toy yellow!)
  let theme = i32(floor(clamp(postUni.mapTheme, 0.0, 2.0) + 0.5));
  let lum0 = lumaSRGB(col);
  var shadowTint = vec3<f32>(0.95, 0.97, 1.03);
  var hiTint     = vec3<f32>(1.015, 0.995, 0.955);
  var satMul     = 0.90;
  if (theme == 1) {
    shadowTint = vec3<f32>(0.96, 0.99, 1.04);
    hiTint     = vec3<f32>(0.99, 1.00, 1.02);
    satMul     = 0.95;
  } else if (theme == 2) {
    shadowTint = vec3<f32>(0.94, 0.95, 1.03);
    hiTint     = vec3<f32>(1.04, 0.97, 0.90);
    satMul     = 0.92;
  }
  col *= mix(shadowTint, hiTint, smoothstep(0.08, 0.72, lum0));
  // Subtle filmic S-curve micro-contrast & gritty desaturation
  let lum1 = lumaSRGB(col);
  col = clamp(mix(vec3<f32>(lum1), col, satMul), vec3<f32>(0.0), vec3<f32>(1.0));
  col = clamp(col * (0.97 + 0.07 * smoothstep(0.12, 0.85, lum1)), vec3<f32>(0.0), vec3<f32>(1.0));

  // Step 4: Subtle atmospheric optical vignette + tiny anti-banding film grain
  let vc = uv * 2.0 - 1.0;
  let r2 = dot(vc, vc);
  let vig = clamp(1.0 - r2 * 0.11, 0.80, 1.0);
  col *= vig;
  let grain = (fract(sin(dot(inp.pos.xy, vec2<f32>(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.011;
  col = clamp(col + vec3<f32>(grain), vec3<f32>(0.0), vec3<f32>(1.0));

  // Step 5: Authentic MW2 perimeter-anchored arterial crimson jelly spatter (ZERO mid-sky floating blobs!)
  if (postUni.damage >= 0.01) {
    let dmg = clamp(postUni.damage, 0.0, 1.0);
    let aspV = vec2<f32>(vc.x * (dims.x / max(dims.y, 1.0)), vc.y);
    let edgeDist = max(abs(vc.x), abs(vc.y));
    let radDist = length(vc * vec2<f32>(0.92, 1.04));
    let nCoarse = postNoise(aspV * 3.4 + vec2<f32>(2.7, 5.1));
    let nMed    = postNoise(aspV * 8.6 + vec2<f32>(11.3, 3.8));
    let nFine   = postNoise(aspV * 19.5 + vec2<f32>(4.9, 17.2));
    let spNoise = nCoarse * 0.52 + nMed * 0.33 + nFine * 0.15;
    // Strictly anchored to outer screen border (radDist > 0.72, center 100% clear for gunplay!)
    let borderMask = smoothstep(0.72, 1.24, radDist + (spNoise - 0.48) * 0.32);
    let fineSplat  = smoothstep(0.66, 0.84, nMed * 0.65 + nFine * 0.35) * smoothstep(0.74, 1.02, max(radDist, edgeDist));
    let rawBlood   = clamp((borderMask * 0.88 + fineSplat * 0.55) * dmg, 0.0, 1.0);
    let meniscus   = smoothstep(0.14, 0.34, rawBlood) * (1.0 - smoothstep(0.36, 0.62, rawBlood));
    // Venous peripheral desaturation + rich dark arterial crimson jelly filter + wet meniscus rim
    let dLum = lumaSRGB(col);
    let desat = mix(col, vec3<f32>(dLum * 0.72), rawBlood * 0.68);
    let bloodFilter = mix(vec3<f32>(1.0), vec3<f32>(0.56, 0.016, 0.014), rawBlood * 0.90);
    col = desat * bloodFilter * (1.0 - meniscus * 0.28);
  }

  // Step 6: Stun / flashbang white concussion overlay
  let stun = clamp(postUni.stunFlash, 0.0, 1.0);
  if (stun > 0.001) {
    let flashCol = vec3<f32>(0.98, 0.97, 0.94);
    col = mix(col, flashCol, smoothstep(0.0, 1.0, stun) * 0.92);
  }

  return vec4<f32>(clamp(col, vec3<f32>(0.0), vec3<f32>(1.0)), 1.0);
}

// ---- SINGLE-PASS FALLBACK ENTRY POINT (2-BINDING COMPATIBLE) ----
@fragment
fn fs_post(inp : PostOut) -> @location(0) vec4<f32> {
  let dims = vec2<f32>(textureDimensions(srcTex));
  let px = 1.0 / max(dims, vec2<f32>(1.0));
  let uv = inp.uv;

  var col = tonemapACES(applyCAS4(uv, px));
  let vc = uv * 2.0 - 1.0;
  col *= clamp(1.0 - dot(vc, vc) * 0.085, 0.84, 1.0);
  return vec4<f32>(clamp(col, vec3<f32>(0.0), vec3<f32>(1.0)), 1.0);
}

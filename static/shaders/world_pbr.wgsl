// world_pbr.wgsl - WebGPU Linear HDR 11-Layer Tri-Planar PBR, 12-Tap Vogel Sun Shadows,
// 3-Theme Atmospheric Skybox (Oil Yard / Concourse / Boneyard), Indexed .snapmesh,
// Viewmodel Micro-Detail Shading, and Soft Dust Wisps.

// Frame Uniform Buffer Layout (256 bytes = 64 x f32, 16-byte aligned):
//   floats  0..15 (uni_buf[ 1..16]): viewProj      (mat4x4<f32>)
//   floats 16..31 (uni_buf[17..32]): invViewProj   (mat4x4<f32>)
//   floats 32..47 (uni_buf[33..48]): lightViewProj (mat4x4<f32>)
//   floats 48..51 (uni_buf[49..52]): camPos        (xyz = eye world pos, w = timeSec)
//   floats 52..55 (uni_buf[53..56]): sunDir        (xyz = normalized sun dir,
//                                                   w   = mapTheme: 0=Oil Yard, 1=Concourse, 2=Boneyard)
//   floats 56..59 (uni_buf[57..60]): fogColor      (rgb = sRGB fog/horizon tint,
//                                                   w   = stunFlash 0.0..1.0 reserved slot)
//   floats 60..63 (uni_buf[61..64]): muzzleLight   (xyz = muzzle world pos, w = intensity)
struct Uniforms {
  viewProj      : mat4x4<f32>,
  invViewProj   : mat4x4<f32>,
  lightViewProj : mat4x4<f32>,
  camPos        : vec4<f32>,
  sunDir        : vec4<f32>,
  fogColor      : vec4<f32>,
  muzzleLight   : vec4<f32>,
};

@group(0) @binding(0) var<uniform> u : Uniforms;
@group(0) @binding(1) var shadowMap : texture_depth_2d;
@group(0) @binding(2) var shadowSamp : sampler_comparison;
@group(0) @binding(3) var texAlb : texture_2d_array<f32>;   // 11 layers (0..10)
@group(0) @binding(4) var texNrm : texture_2d_array<f32>;   // 11 layers (0..10)
@group(0) @binding(5) var pbrSamp : sampler;

struct VSIn {
  @location(0) pos     : vec3<f32>,
  @location(1) norm    : vec3<f32>,
  @location(2) iPosYaw : vec4<f32>,
  @location(3) iSclPit : vec4<f32>,
  @location(4) iColMat : vec4<f32>,
};

struct VSOut {
  @builtin(position) clipPos : vec4<f32>,
  @location(0) worldPos  : vec3<f32>,
  @location(1) worldNorm : vec3<f32>,
  @location(2) color     : vec3<f32>,
  @location(3) matId     : f32,
  @location(4) localPos  : vec3<f32>,
  @location(5) hitFlash  : f32,
};

fn instTransform(
  pos : vec3<f32>,
  norm : vec3<f32>,
  iPosYaw : vec4<f32>,
  iSclPit : vec4<f32>
) -> array<vec3<f32>, 2> {
  let s = pos * iSclPit.xyz;
  let pitch = iSclPit.w;
  let yaw = iPosYaw.w;
  let cp = cos(pitch); let sp = sin(pitch);
  let cy = cos(yaw);   let sy = sin(yaw);
  let p1 = vec3<f32>(s.x, s.y * cp - s.z * sp, s.y * sp + s.z * cp);
  let p2 = vec3<f32>(p1.x * cy + p1.z * sy, p1.y, -p1.x * sy + p1.z * cy);
  let n1 = vec3<f32>(norm.x, norm.y * cp - norm.z * sp, norm.y * sp + norm.z * cp);
  let n2 = vec3<f32>(n1.x * cy + n1.z * sy, n1.y, -n1.x * sy + n1.z * cy);
  return array<vec3<f32>, 2>(p2 + iPosYaw.xyz, normalize(n2));
}

fn getMapTheme() -> i32 {
  return i32(floor(clamp(u.sunDir.w, 0.0, 2.0) + 0.5));
}

// ---- PASS 1: 2048x2048 DIRECTIONAL SUN SHADOW MAP ----
@vertex
fn vs_shadow(inp : VSIn) -> @builtin(position) vec4<f32> {
  let xf = instTransform(inp.pos, inp.norm, inp.iPosYaw, inp.iSclPit);
  return u.lightViewProj * vec4<f32>(xf[0], 1.0);
}

// ---- FAST 2-OCTAVE VALUE NOISE HELPERS (120 FPS ALU BUDGET) ----
fn hash21(p : vec2<f32>) -> f32 {
  var q = fract(p * vec2<f32>(123.34, 456.21));
  q += dot(q, q + 45.32);
  return fract(q.x * q.y);
}

fn vnoise2(p : vec2<f32>) -> f32 {
  let i = floor(p);
  let f = fract(p);
  let u2 = f * f * (3.0 - 2.0 * f);
  let a = hash21(i);
  let b = hash21(i + vec2<f32>(1.0, 0.0));
  let c = hash21(i + vec2<f32>(0.0, 1.0));
  let d = hash21(i + vec2<f32>(1.0, 1.0));
  return mix(mix(a, b, u2.x), mix(c, d, u2.x), u2.y);
}

fn fbm2_fast(p : vec2<f32>) -> f32 {
  let n0 = vnoise2(p);
  let n1 = vnoise2(p * 2.03 + vec2<f32>(17.3, 9.1));
  return n0 * 0.6666667 + n1 * 0.3333333;
}

// ---- PASS 2A: 3-THEME VIBRANT HDR SKYBOX + CIRRUS CLOUDS + MIE SUN HALO ----
struct SkyOut {
  @builtin(position) pos : vec4<f32>,
  @location(0) ndc : vec2<f32>,
};

@vertex
fn vs_sky(@builtin(vertex_index) vid : u32) -> SkyOut {
  var p = array<vec2<f32>, 3>(
    vec2<f32>(-1.0, -1.0),
    vec2<f32>( 3.0, -1.0),
    vec2<f32>(-1.0,  3.0)
  );
  var out : SkyOut;
  out.pos = vec4<f32>(p[vid], 0.9999, 1.0);
  out.ndc = p[vid];
  return out;
}

@fragment
fn fs_sky(inp : SkyOut) -> @location(0) vec4<f32> {
  let nearP = u.invViewProj * vec4<f32>(inp.ndc, 0.0, 1.0);
  let farP  = u.invViewProj * vec4<f32>(inp.ndc, 1.0, 1.0);
  let dir = normalize(farP.xyz / farP.w - nearP.xyz / nearP.w);
  let L = normalize(u.sunDir.xyz);
  let up = clamp(dir.y, -0.35, 1.0);
  let upPos = max(up, 0.0);
  let tSec = u.camPos.w;
  let theme = getMapTheme();

  // Theme-specific HDR sky dome palettes
  // Theme 0: Oil Yard / Rust (cerulean-slate zenith -> golden desert haze -> dusty ochre horizon)
  var zenith    = vec3<f32>(0.13, 0.34, 0.64);
  var upperSky  = vec3<f32>(0.38, 0.56, 0.72);
  var midBand   = vec3<f32>(0.84, 0.67, 0.45);
  var horizon   = vec3<f32>(1.06, 0.80, 0.49);
  var ground    = vec3<f32>(0.48, 0.35, 0.21);
  var cloudBase = vec3<f32>(0.86, 0.78, 0.66);
  var cloudLit  = vec3<f32>(1.78, 1.46, 1.04);
  var veilTint  = vec3<f32>(1.15, 0.82, 0.44);
  var haloTint  = vec3<f32>(1.42, 1.08, 0.64);
  var diskTint  = vec3<f32>(2.15, 1.82, 1.28);
  var cloudOpac = 0.52;

  if (theme == 1) {
    // Theme 1: Concourse / Terminal (crisp sunlit blue airport daylight sky + bright high clouds)
    zenith    = vec3<f32>(0.09, 0.32, 0.80);
    upperSky  = vec3<f32>(0.28, 0.58, 0.92);
    midBand   = vec3<f32>(0.68, 0.84, 0.98);
    horizon   = vec3<f32>(0.96, 0.97, 1.02);
    ground    = vec3<f32>(0.30, 0.34, 0.40);
    cloudBase = vec3<f32>(0.94, 0.97, 1.02);
    cloudLit  = vec3<f32>(1.72, 1.70, 1.64);
    veilTint  = vec3<f32>(0.85, 0.92, 1.05);
    haloTint  = vec3<f32>(1.38, 1.32, 1.18);
    diskTint  = vec3<f32>(2.25, 2.15, 1.92);
    cloudOpac = 0.58;
  } else if (theme == 2) {
    // Theme 2: Boneyard / Scrapyard (late-afternoon golden-hour amber sky + dramatic backlit clouds)
    zenith    = vec3<f32>(0.14, 0.24, 0.54);
    upperSky  = vec3<f32>(0.50, 0.41, 0.52);
    midBand   = vec3<f32>(0.98, 0.60, 0.30);
    horizon   = vec3<f32>(1.24, 0.74, 0.34);
    ground    = vec3<f32>(0.44, 0.26, 0.14);
    cloudBase = vec3<f32>(0.58, 0.42, 0.40);
    cloudLit  = vec3<f32>(2.05, 1.24, 0.58);
    veilTint  = vec3<f32>(1.32, 0.72, 0.30);
    haloTint  = vec3<f32>(1.65, 1.02, 0.46);
    diskTint  = vec3<f32>(2.35, 1.62, 0.92);
    cloudOpac = 0.64;
  }

  var col = mix(horizon, midBand, smoothstep(0.0, 0.13, upPos));
  col = mix(col, upperSky, smoothstep(0.10, 0.36, upPos));
  col = mix(col, zenith, smoothstep(0.30, 0.88, upPos));
  if (up < 0.0) {
    col = mix(horizon, ground, smoothstep(0.0, -0.24, up));
  }

  // Subtle horizon atmospheric haze shimmer
  let hdir = normalize(vec2<f32>(dir.x, dir.z) + vec2<f32>(0.0001));
  let hazeBand = exp(-abs(dir.y - 0.014) * 15.0);
  let hazeNoise = fbm2_fast(hdir * 4.5 + vec2<f32>(tSec * 0.035, -tSec * 0.012));
  col = mix(col, horizon * (0.94 + 0.14 * hazeNoise), hazeBand * select(0.30, 0.18, theme == 1));

  // Layered wispy high-altitude cirrus clouds with Mie backlit edge glow
  let sunCos = max(dot(dir, L), 0.0);
  if (dir.y > 0.035) {
    let cuv1 = dir.xz / (dir.y + 0.17) * 0.95 + vec2<f32>(tSec * 0.0052, -tSec * 0.0016);
    let cuv2 = dir.xz / (dir.y + 0.24) * 1.65 + vec2<f32>(-tSec * 0.0031, tSec * 0.0024);
    let streak1 = fbm2_fast(vec2<f32>(cuv1.x * 2.5, cuv1.y * 0.85));
    let streak2 = fbm2_fast(vec2<f32>(cuv2.x * 1.6, cuv2.y * 2.1) + vec2<f32>(4.2, 1.7));
    let clMain  = smoothstep(0.42, 0.78, streak1 * 0.66 + streak2 * 0.34);
    let clWisp  = smoothstep(0.50, 0.84, streak2) * 0.45;
    let cl = clamp(clMain + clWisp * (1.0 - clMain), 0.0, 1.0);
    let cFade = smoothstep(0.035, 0.20, dir.y) * (1.0 - smoothstep(0.60, 0.96, dir.y));
    let sunBack = pow(sunCos, 3.0) * 0.75 + pow(sunCos, 16.0) * 0.65;
    let cloudCol = mix(cloudBase, cloudLit, clamp(sunBack, 0.0, 1.0));
    col = mix(col, cloudCol, cl * cFade * cloudOpac);
  }

  // Crisp backlit sun disc + soft Mie forward-scattering halo
  let wideVeil = pow(sunCos, 3.0) * 0.26;
  let mieHalo  = pow(sunCos, 22.0) * 0.68 + pow(sunCos, 96.0) * 0.92;
  let sunDisk  = smoothstep(0.9986, 0.99955, sunCos) * 4.6;
  col += veilTint * wideVeil
       + haloTint * mieHalo
       + diskTint * sunDisk;

  // Distant horizon silhouette: hazy desert mesas for Oil Yard & Boneyard, clean low ridge for Concourse
  let m1 = fbm2_fast(hdir * 2.8 + vec2<f32>(4.0, 1.2));
  let m2 = fbm2_fast(hdir * 6.0 + vec2<f32>(9.1, 2.6));
  if (theme != 1) {
    let mesaH = 0.018 + clamp(m1 - 0.36, 0.0, 0.44) * 0.15 + clamp(m2 - 0.50, 0.0, 0.25) * 0.045;
    if (dir.y < mesaH && dir.y > -0.15) {
      let ridge = smoothstep(mesaH, mesaH - 0.007, dir.y);
      let mesaTop  = select(vec3<f32>(0.78, 0.61, 0.42), vec3<f32>(0.68, 0.44, 0.28), theme == 2);
      let mesaBase = select(vec3<f32>(0.54, 0.41, 0.28), vec3<f32>(0.42, 0.26, 0.17), theme == 2);
      let mesaCol  = mix(mesaTop, mesaBase, smoothstep(mesaH, -0.02, dir.y));
      col = mix(col, mesaCol, ridge * 0.72);
    }
  } else {
    let ridgeH = 0.008 + clamp(m1 - 0.48, 0.0, 0.30) * 0.04;
    if (dir.y < ridgeH && dir.y > -0.10) {
      let ridge = smoothstep(ridgeH, ridgeH - 0.005, dir.y);
      let cityCol = mix(vec3<f32>(0.62, 0.70, 0.80), vec3<f32>(0.42, 0.48, 0.56), smoothstep(ridgeH, -0.02, dir.y));
      col = mix(col, cityCol, ridge * 0.52);
    }
  }

  return vec4<f32>(col, 1.0);
}

// ---- PASS 2B / 2C: 11-LAYER TRI-PLANAR PBR + 4-TAP ROTATED VOGEL SHADOWS ----
@vertex
fn vs_main(inp : VSIn) -> VSOut {
  var out : VSOut;
  let xf = instTransform(inp.pos, inp.norm, inp.iPosYaw, inp.iSclPit);
  out.clipPos   = u.viewProj * vec4<f32>(xf[0], 1.0);
  out.worldPos  = xf[0];
  out.worldNorm = xf[1];
  out.color     = inp.iColMat.rgb;
  out.matId     = inp.iColMat.w;
  out.localPos  = inp.pos;
  out.hitFlash  = 0.0;
  return out;
}

fn ign(p : vec2<f32>) -> f32 {
  return fract(52.9829189 * fract(dot(p, vec2<f32>(0.06711056, 0.00583715))));
}

fn sampleShadowVogel(wp : vec3<f32>, N : vec3<f32>, ndl : f32, fragXY : vec2<f32>) -> f32 {
  // Calibrated for 48m / 2048px shadow frustum (0.02344m/texel):
  // Tightly grounded cast shadows with zero peter-panning and zero acne.
  let normalOff = N * (0.024 + 0.034 * (1.0 - ndl));
  let lp = u.lightViewProj * vec4<f32>(wp + normalOff, 1.0);
  let ndc = lp.xyz / lp.w;
  let uv = vec2<f32>(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
  let z = ndc.z;

  // Smooth fade near shadow frustum edges so inner shadows blend cleanly into 230m dunes
  let edgeX = smoothstep(0.005, 0.065, uv.x) * smoothstep(0.005, 0.065, 1.0 - uv.x);
  let edgeY = smoothstep(0.005, 0.065, uv.y) * smoothstep(0.005, 0.065, 1.0 - uv.y);
  let edgeZ = select(0.0, 1.0, z >= 0.0 && z <= 1.0);
  let fade  = edgeX * edgeY * edgeZ;

  let rotAng = ign(fragXY) * 6.2831853;
  let radius = 1.25 / 2048.0;
  let bias = 0.00046 + 0.00068 * (1.0 - ndl);
  var vis = 0.0;
  for (var i = 0; i < 4; i++) {
    let fi = f32(i);
    let r = sqrt((fi + 0.5) * 0.25) * radius;
    let th = fi * 2.3999632 + rotAng;
    let off = vec2<f32>(cos(th), sin(th)) * r;
    vis += textureSampleCompareLevel(
      shadowMap,
      shadowSamp,
      clamp(uv + off, vec2<f32>(0.0), vec2<f32>(1.0)),
      z - bias
    );
  }
  return mix(1.0, vis * 0.25, fade);
}

struct PBRSample {
  albedo    : vec3<f32>,
  microAO   : f32,
  worldNorm : vec3<f32>,
  roughness : f32,
  metallic  : f32,
};

fn sampleTriplanarPBR(
  p : vec3<f32>,
  dp_dx : vec3<f32>,
  dp_dy : vec3<f32>,
  N : vec3<f32>,
  layer : i32,
  scale : f32,
  normStrength : f32
) -> PBRSample {
  var bw = pow(abs(N), vec3<f32>(8.0));
  bw = bw / (bw.x + bw.y + bw.z + 0.0001);

  // Dominant-axis threshold skipping: axis-aligned floors & walls sample 1 axis (2 taps) instead of 3 (6 taps)
  var alb = vec4<f32>(0.0);
  var rm  = vec2<f32>(0.0);
  var wN  = vec3<f32>(0.0);
  var wSum = 0.0;

  if (bw.x > 0.12) {
    let uvX = p.zy * scale;
    let dxX = dp_dx.zy * scale;
    let dyX = dp_dy.zy * scale;
    let aX = textureSampleGrad(texAlb, pbrSamp, uvX, layer, dxX, dyX);
    let nX = textureSampleGrad(texNrm, pbrSamp, uvX, layer, dxX, dyX);
    let tX = (nX.xy * 2.0 - 1.0) * normStrength;
    alb += aX * bw.x;
    rm  += nX.zw * bw.x;
    wN  += vec3<f32>(N.x, N.y + tX.y, N.z + tX.x) * bw.x;
    wSum += bw.x;
  }
  if (bw.y > 0.12) {
    let uvY = p.xz * scale;
    let dxY = dp_dx.xz * scale;
    let dyY = dp_dy.xz * scale;
    let aY = textureSampleGrad(texAlb, pbrSamp, uvY, layer, dxY, dyY);
    let nY = textureSampleGrad(texNrm, pbrSamp, uvY, layer, dxY, dyY);
    let tY = (nY.xy * 2.0 - 1.0) * normStrength;
    alb += aY * bw.y;
    rm  += nY.zw * bw.y;
    wN  += vec3<f32>(N.x + tY.x, N.y, N.z + tY.y) * bw.y;
    wSum += bw.y;
  }
  if (bw.z > 0.12) {
    let uvZ = p.xy * scale;
    let dxZ = dp_dx.xy * scale;
    let dyZ = dp_dy.xy * scale;
    let aZ = textureSampleGrad(texAlb, pbrSamp, uvZ, layer, dxZ, dyZ);
    let nZ = textureSampleGrad(texNrm, pbrSamp, uvZ, layer, dxZ, dyZ);
    let tZ = (nZ.xy * 2.0 - 1.0) * normStrength;
    alb += aZ * bw.z;
    rm  += nZ.zw * bw.z;
    wN  += vec3<f32>(N.x + tZ.x, N.y + tZ.y, N.z) * bw.z;
    wSum += bw.z;
  }

  let invW = 1.0 / max(wSum, 0.0001);
  alb *= invW;
  rm  *= invW;
  let blendedN = normalize(wN);

  var out : PBRSample;
  out.albedo = alb.rgb;
  out.microAO = alb.a;
  out.worldNorm = blendedN;
  out.roughness = clamp(rm.x, 0.08, 0.98);
  out.metallic  = clamp(rm.y, 0.0, 0.98);
  return out;
}

fn sampleSandStochasticPBR(
  p : vec3<f32>,
  dp_dx : vec3<f32>,
  dp_dy : vec3<f32>,
  N : vec3<f32>,
  normStrength : f32
) -> PBRSample {
  var bw = pow(abs(N), vec3<f32>(8.0));
  bw = bw / (bw.x + bw.y + bw.z + 0.0001);

  let layer0 : i32 = 0;

  var alb = vec4<f32>(0.0);
  var rm  = vec2<f32>(0.0);
  var wN  = vec3<f32>(0.0);
  var wSum = 0.0;

  // Optimized 2-tap blended offset on XZ ground (4 samples instead of 8 on flat terrain, zero tiling repetition)
  if (bw.y > 0.12) {
    let uv1 = p.xz * 0.24;
    let dx1 = dp_dx.xz * 0.24;
    let dy1 = dp_dy.xz * 0.24;

    let rot37  = mat2x2<f32>(0.7986, -0.6018, 0.6018, 0.7986);
    let rot37T = mat2x2<f32>(0.7986,  0.6018, -0.6018, 0.7986);
    let uv2 = (rot37 * p.xz) * 0.13 + vec2<f32>(3.7, 1.9);
    let dx2 = (rot37 * dp_dx.xz) * 0.13;
    let dy2 = (rot37 * dp_dy.xz) * 0.13;

    let w = smoothstep(0.25, 0.75, fbm2_fast(p.xz * 0.09));

    let aY1 = textureSampleGrad(texAlb, pbrSamp, uv1, layer0, dx1, dy1);
    let aY2 = textureSampleGrad(texAlb, pbrSamp, uv2, layer0, dx2, dy2);
    let nY1 = textureSampleGrad(texNrm, pbrSamp, uv1, layer0, dx1, dy1);

    let aY  = mix(aY1, aY2, w);
    let rmY = nY1.zw;
    let tY  = (nY1.xy * 2.0 - 1.0) * normStrength;

    alb += aY * bw.y;
    rm  += rmY * bw.y;
    wN  += vec3<f32>(N.x + tY.x, N.y, N.z + tY.y) * bw.y;
    wSum += bw.y;
  }

  // Side tri-planar axes skipped completely on flat ground; active only on steep rocky mesa cliffs
  if (bw.x > 0.12) {
    let uvX = p.zy * 0.24;
    let dxX = dp_dx.zy * 0.24;
    let dyX = dp_dy.zy * 0.24;
    let aX = textureSampleGrad(texAlb, pbrSamp, uvX, layer0, dxX, dyX);
    let nX = textureSampleGrad(texNrm, pbrSamp, uvX, layer0, dxX, dyX);
    let tX = (nX.xy * 2.0 - 1.0) * normStrength;
    alb += aX * bw.x;
    rm  += nX.zw * bw.x;
    wN  += vec3<f32>(N.x, N.y + tX.y, N.z + tX.x) * bw.x;
    wSum += bw.x;
  }
  if (bw.z > 0.12) {
    let uvZ = p.xy * 0.24;
    let dxZ = dp_dx.xy * 0.24;
    let dyZ = dp_dy.xy * 0.24;
    let aZ = textureSampleGrad(texAlb, pbrSamp, uvZ, layer0, dxZ, dyZ);
    let nZ = textureSampleGrad(texNrm, pbrSamp, uvZ, layer0, dxZ, dyZ);
    let tZ = (nZ.xy * 2.0 - 1.0) * normStrength;
    alb += aZ * bw.z;
    rm  += nZ.zw * bw.z;
    wN  += vec3<f32>(N.x + tZ.x, N.y + tZ.y, N.z) * bw.z;
    wSum += bw.z;
  }

  let invW = 1.0 / max(wSum, 0.0001);
  alb *= invW;
  rm  *= invW;
  let blendedN = normalize(wN);

  var out : PBRSample;
  out.albedo = alb.rgb;
  out.microAO = alb.a;
  out.worldNorm = blendedN;
  out.roughness = clamp(rm.x, 0.08, 0.98);
  out.metallic  = clamp(rm.y, 0.0, 0.98);
  return out;
}

fn shadePBR(inp : VSOut, useShadow : bool) -> vec4<f32> {
  // Compute derivatives in uniform control flow before any branch
  let wp = inp.worldPos;
  let lp = inp.localPos;
  let dwp_dx = dpdx(wp); let dwp_dy = dpdy(wp);
  let dlp_dx = dpdx(lp); let dlp_dy = dpdy(lp);

  // Emissive material (tracers, muzzle flash, red-dot optic, nav strobes: crisp, non-blown glow)
  if (inp.matId >= 19.5) {
    return vec4<f32>(pow(max(inp.color, vec3<f32>(0.0)), vec3<f32>(1.9)) * 2.25, 1.0);
  }

  let Ngeom = normalize(inp.worldNorm);
  let L = normalize(u.sunDir.xyz);
  let V = normalize(u.camPos.xyz - wp);
  let m = i32(inp.matId + 0.5);
  let theme = getMapTheme();

  // Convert vertex sRGB color (includes Blender BVH baked contact AO) to linear space
  let vLin = pow(max(inp.color, vec3<f32>(0.001)), vec3<f32>(2.2));

  // Map SnapSim/Blender material ID -> 11-layer 512x512 PBR texture array (layers 0..10)
  var layer = 1;
  var uvScale = 0.45;
  var normStr = 0.72;
  var useLocal = false;
  if (m == 1) { layer = 0; uvScale = 0.24; normStr = 0.85; }
  else if (m == 2) { layer = 1; uvScale = 0.38; normStr = 0.78; }
  else if (m == 3 || m == 6 || m == 8) { layer = 2; uvScale = 0.48; normStr = 0.75; }
  else if (m == 4) { layer = 3; uvScale = 0.72; normStr = 0.58; }
  else if (m == 5) { layer = 4; uvScale = 0.55; normStr = 0.75; }
  else if (m == 10) { layer = 5; uvScale = 2.60; normStr = 0.55; useLocal = true; }
  else if (m == 11) { layer = 6; uvScale = 2.80; normStr = 0.78; useLocal = true; }
  else if (m == 12 || m == 13) { layer = 7; uvScale = 2.20; normStr = 0.30; useLocal = true; }
  else if (m == 14) { layer = 8; uvScale = 1.85; normStr = 0.72; }
  else if (m == 15) { layer = 9; uvScale = 0.55; normStr = 0.65; }
  else if (m == 16) { layer = 10; uvScale = 14.0; normStr = 0.62; useLocal = true; }
  else if (m == 17) { layer = 10; uvScale = 6.0; normStr = 0.22; }
  else if (m == 18) { layer = 5; uvScale = 1.25; normStr = 0.34; }
  else if (m == 19) { layer = 6; uvScale = 3.20; normStr = 0.68; useLocal = true; }

  // Tighten viewmodel micro-detail scale (2.8x finer for metal/fabric/brass; polymer stays 14.0)
  if (!useShadow && m != 16) {
    uvScale *= 2.8;
    normStr *= 0.88;
  }

  let sampleP  = select(wp, lp, useLocal);
  let sampleDx = select(dwp_dx, dlp_dx, useLocal);
  let sampleDy = select(dwp_dy, dlp_dy, useLocal);
  var pbr : PBRSample;
  if (m == 1) {
    pbr = sampleSandStochasticPBR(sampleP, sampleDx, sampleDy, Ngeom, normStr);
  } else {
    pbr = sampleTriplanarPBR(sampleP, sampleDx, sampleDy, Ngeom, layer, uvScale, normStr);
  }

  // Combine vertex-baked color & BVH AO with 512x512 linear PBR micro-detail albedo
  let texLin = pow(max(pbr.albedo, vec3<f32>(0.01)), vec3<f32>(2.2));
  var base = vLin * (texLin * 2.15);
  var roughness = pbr.roughness;
  var metallic = pbr.metallic;
  var N = pbr.worldNorm;

  // Material-specific physical refinements
  if (m == 4) {
    base = texLin * (0.45 + 0.65 * vLin);
  } else if (m == 1) {
    let macroSand = fbm2_fast(wp.xz * 0.085 + vec2<f32>(1.3, 4.7));
    base *= (0.86 + 0.28 * macroSand);
    roughness = clamp(roughness * 0.96, 0.68, 0.96);
    metallic = 0.0;
  } else if (m == 2) {
    let dustTop = smoothstep(0.68, 0.96, Ngeom.y) * select(0.22, 0.04, theme == 1);
    base = mix(base, vec3<f32>(0.44, 0.34, 0.22), dustTop);
    metallic = 0.0;
    // Polished airport terrazzo floor & mezzanine inside Concourse terminal (N.y > 0.85, terrazzo tint)
    if (theme == 1 && useShadow && Ngeom.y > 0.85 && wp.x < 2.25 && inp.color.r > 0.46) {
      roughness = clamp(0.25 + (roughness - 0.5) * 0.14, 0.23, 0.32);
      N = normalize(mix(Ngeom, N, 0.22));
    }
  } else if (m == 3 || m == 6 || m == 8) {
    let rustPatch = smoothstep(0.50, 0.76, fbm2_fast(wp.xz * 0.45 + vec2<f32>(wp.y * 0.7, 2.1)));
    base = mix(base, vec3<f32>(0.24, 0.085, 0.035), rustPatch * 0.45);
    roughness = mix(0.46, 0.86, rustPatch);
    metallic = mix(0.48, 0.14, rustPatch);
  } else if (m == 10) {
    base = vLin * (0.68 + 0.75 * texLin);
    metallic = 0.84;
    roughness = clamp(roughness * 0.70, 0.17, 0.40);
  } else if (m == 11) {
    base = vLin * (0.72 + 0.68 * texLin);
    metallic = 0.02;
    roughness = clamp(0.76 + (roughness - 0.5) * 0.3, 0.65, 0.94);
  } else if (m == 12) {
    // MAT_STEEL / Brushed chrome & stainless steel: prevent chalk-white blowout on Desert Eagle slide
    base = clamp(vLin * (0.58 + 0.52 * texLin), vec3<f32>(0.05), vec3<f32>(0.76));
    metallic = 0.92;
    roughness = clamp(0.20 + (roughness - 0.5) * 0.22, 0.14, 0.34);
  } else if (m == 13) {
    base = mix(vec3<f32>(0.015, 0.026, 0.038), vLin * 0.36, 0.32);
    metallic = 0.14;
    roughness = 0.06;
    N = Ngeom;
  } else if (m == 14) {
    // MAT_WOOD: sun-bleached desert timber pallets, cable reels & crate slats
    let bleach = smoothstep(0.55, 0.95, Ngeom.y) * 0.18;
    base = mix(base * vec3<f32>(1.04, 0.98, 0.88), vec3<f32>(0.46, 0.37, 0.25), bleach);
    metallic = 0.0;
    roughness = clamp(0.74 + (roughness - 0.5) * 0.28, 0.62, 0.92);
  } else if (m == 15) {
    // MAT_DRUM: smooth painted/rusted industrial oil drums & storage tanks
    let rustDrum = smoothstep(0.48, 0.78, fbm2_fast(wp.xz * 0.62 + vec2<f32>(wp.y * 1.1, 3.7)));
    base = mix(base, vec3<f32>(0.22, 0.08, 0.03), rustDrum * 0.38);
    roughness = mix(0.36, 0.78, rustDrum);
    metallic = mix(0.52, 0.22, rustDrum);
  } else if (m == 16) {
    // MAT_POLYMER (layer_10): matte micro-stippled tactical polymer & anodized weapon receiver
    base = vLin * (0.74 + 0.60 * texLin);
    roughness = clamp(0.42 + (roughness - 0.5) * 0.32, 0.42, 0.58);
    metallic = 0.0;
  } else if (m == 17) {
    // MAT_ARCH (layer_10): clean modern architectural painted metal & laminate (zero rust/pitting)
    base = vLin * (0.78 + 0.28 * texLin);
    roughness = clamp(0.41 + (roughness - 0.62) * 0.28, 0.36, 0.46);
    metallic = 0.14;
  } else if (m == 18) {
    // MAT_STRUCT (layer_5): clean oxidized structural steel I-beams & weathered aircraft aluminum (zero rivets / zero blood-red rust)
    let oilStreak = smoothstep(0.58, 0.84, fbm2_fast(vec2<f32>(wp.x * 1.35 + wp.z * 1.35, wp.y * 0.32)));
    let panelVar = 0.90 + 0.18 * fbm2_fast(wp.xz * 0.48 + vec2<f32>(wp.y * 0.75, 2.3));
    base = clamp(vLin * (0.64 + 0.54 * texLin) * panelVar, vec3<f32>(0.03), vec3<f32>(0.80));
    base = mix(base, base * vec3<f32>(0.54, 0.52, 0.50), oilStreak * 0.26);
    metallic = 0.74;
    roughness = clamp(0.32 + (roughness - 0.5) * 0.24 + oilStreak * 0.15, 0.20, 0.56);
  } else if (m == 19) {
    // MAT_PATCH (layer_6): sculpted Velcro operator team accent strips (matte ripstop cloth)
    base = vLin * (0.78 + 0.52 * texLin);
    metallic = 0.0;
    roughness = clamp(0.80 + (roughness - 0.5) * 0.22, 0.70, 0.94);
  }

  // Grounded non-emissive hit feedback on shot operators (eliminates HDR white-ghost bloom)
  if (inp.hitFlash > 0.001) {
    base = mix(base, vec3<f32>(0.45, 0.08, 0.06), inp.hitFlash * 0.28);
  }

  let H = normalize(L + V);
  let ndl = max(dot(N, L), 0.0);
  let ndv = max(dot(N, V), 0.001);
  let ndh = max(dot(N, H), 0.0);
  let hdv = max(dot(H, V), 0.0);

  // Cook-Torrance GGX PBR BRDF (dielectric F0 = 0.04 for polymer/non-metals)
  let F0 = mix(vec3<f32>(0.04), base, metallic);
  let F  = F0 + (1.0 - F0) * pow(1.0 - hdv, 5.0);
  let a  = max(roughness * roughness, 0.025);
  let a2 = a * a;
  let denom = (ndh * ndh * (a2 - 1.0) + 1.0);
  let D  = a2 / (3.14159265 * denom * denom + 0.0001);
  let k  = ((roughness + 1.0) * (roughness + 1.0)) * 0.125;
  let G  = (ndv / (ndv * (1.0 - k) + k)) * (ndl / (ndl * (1.0 - k) + k));
  let spec = (D * G * F) / (4.0 * ndv * ndl + 0.001);
  let kD = (vec3<f32>(1.0) - F) * (1.0 - metallic);

  var shadow = 1.0;
  if (useShadow) {
    shadow = sampleShadowVogel(wp, Ngeom, max(dot(Ngeom, L), 0.0), inp.clipPos.xy);
  }

  // Bold sunlit directional radiance vs rich cool-ochre shadow fill (4.5x-6x daylight contrast)
  var sunCol  = vec3<f32>(1.0, 0.90, 0.72) * 3.85;
  var skyCol  = vec3<f32>(0.34, 0.48, 0.68);
  var sandCol = vec3<f32>(0.48, 0.34, 0.20);
  var worldEnvScale = 0.34;
  if (theme == 1) {
    sunCol  = vec3<f32>(1.0, 0.96, 0.89) * 3.10;
    skyCol  = vec3<f32>(0.38, 0.56, 0.82);
    sandCol = vec3<f32>(0.36, 0.37, 0.40);
    worldEnvScale = 0.42;
  } else if (theme == 2) {
    sunCol  = vec3<f32>(1.0, 0.80, 0.56) * 3.95;
    skyCol  = vec3<f32>(0.32, 0.42, 0.64);
    sandCol = vec3<f32>(0.54, 0.33, 0.17);
    worldEnvScale = 0.32;
  }

  let direct = (kD * base / 3.14159265 + spec) * sunCol * ndl * shadow;

  // Hemisphere IBL (cool sky fill + warm ground bounce) balanced for crisp cast shadows
  let hemi = N.y * 0.5 + 0.5;
  let envScale = select(0.52, worldEnvScale, useShadow);
  let envDiff = mix(sandCol, skyCol, hemi) * envScale * (1.0 - metallic * 0.72);
  // 4-band procedural cubemap IBL (warm dark ground, bright horizon band, mid-sky, deep zenith)
  // plus sharp anisotropic sun specular so chrome, gunmetal, glass & terrazzo pop with contrast
  let R = reflect(-V, N);
  var iblGround  = vec3<f32>(0.22, 0.15, 0.09);
  var iblHorizon = vec3<f32>(1.10, 0.84, 0.54);
  var iblMidSky  = vec3<f32>(0.42, 0.60, 0.84);
  var iblZenith  = vec3<f32>(0.13, 0.34, 0.66);
  if (theme == 1) {
    iblGround  = vec3<f32>(0.20, 0.22, 0.26);
    iblHorizon = vec3<f32>(0.96, 0.99, 1.05);
    iblMidSky  = vec3<f32>(0.36, 0.64, 0.96);
    iblZenith  = vec3<f32>(0.10, 0.32, 0.82);
  } else if (theme == 2) {
    iblGround  = vec3<f32>(0.24, 0.14, 0.07);
    iblHorizon = vec3<f32>(1.24, 0.76, 0.36);
    iblMidSky  = vec3<f32>(0.54, 0.44, 0.56);
    iblZenith  = vec3<f32>(0.14, 0.24, 0.54);
  }
  let rBlur = roughness * 0.36;
  var envCube = mix(iblGround, iblHorizon, smoothstep(-0.26 - rBlur, 0.04 + rBlur, R.y));
  envCube = mix(envCube, iblMidSky, smoothstep(0.05, 0.34 + rBlur * 0.8, R.y));
  envCube = mix(envCube, iblZenith, smoothstep(0.30, 0.84 + rBlur * 0.4, R.y));
  let rAz = normalize(vec2<f32>(R.x, R.z) + vec2<f32>(0.0001));
  let lAz = normalize(vec2<f32>(L.x, L.z) + vec2<f32>(0.0001));
  let azWrap = 0.80 + 0.36 * max(dot(rAz, lAz), 0.0);
  let rSunSharp = pow(max(dot(R, L), 0.0), mix(92.0, 8.0, roughness)) * (1.0 - roughness * 0.85) * 1.65;
  let rAnisoDir = normalize(vec3<f32>(R.x, R.y * 0.64, R.z));
  let rSunAniso = pow(max(dot(rAnisoDir, L), 0.0), mix(26.0, 4.0, roughness)) * (1.0 - roughness) * 0.52;
  let envSpecCol = envCube * azWrap + (sunCol * 0.36) * (rSunSharp + rSunAniso) * shadow;
  let envSpec = envSpecCol * F * (1.0 - roughness * 0.72) * select(0.92, 0.76, useShadow);

  // Subtle texture micro-AO (world BVH contact AO is baked in vertex colors)
  let microAO = mix(0.76, 1.04, pbr.microAO);
  let rimStr = select(0.16, 0.055, useShadow && m < 10);
  let rim = pow(1.0 - ndv, 3.2) * (0.28 + 0.72 * max(dot(Ngeom, L), 0.0)) * rimStr;
  var col = (base * envDiff + envSpec) * microAO + direct + (sunCol * 0.28) * rim * (0.30 + 0.70 * shadow);

  // Subtle anodized metallic edge sheen on tactical polymer (MAT_POLYMER)
  if (m == 16) {
    let polyRim = pow(1.0 - ndv, 3.8) * (0.25 + 0.75 * max(dot(N, L), 0.0));
    col += mix(skyCol, sunCol * 0.35, shadow) * polyRim * 0.14;
  }

  // First-person viewmodel polish: top-down directional AO + subtle warm ground bounce
  if (!useShadow) {
    let vmTopAO = mix(0.78, 1.06, Ngeom.y * 0.5 + 0.5);
    let vmGroundBounce = sandCol * max(-N.y * 0.6 + 0.4, 0.0) * (0.14 + 0.14 * metallic);
    col = col * vmTopAO + base * vmGroundBounce;
  }

  // Dynamic Muzzle Flash Point Light
  if (u.muzzleLight.w > 0.01) {
    let mVec = u.muzzleLight.xyz - wp;
    let mDist = length(mVec);
    let mAtten = u.muzzleLight.w / (1.0 + mDist * mDist * 0.38);
    let mNdl = max(dot(N, mVec / max(mDist, 0.001)), 0.0);
    col += (kD * base + F * 0.55) * vec3<f32>(3.8, 2.0, 0.65) * mNdl * mAtten;
  }

  // Height-aware atmospheric perspective matching exterior horizon
  if (useShadow) {
    let dist = length(u.camPos.xyz - wp);
    let heightAtten = exp(-max(wp.y, 0.0) * 0.042);
    let fogT = clamp((dist - 22.0) / 112.0, 0.0, 0.64) * (0.48 + 0.52 * heightAtten);
    let sunScatter = pow(max(dot(-V, L), 0.0), 3.5) * 0.32;
    let scatterTint = select(
      select(vec3<f32>(0.42, 0.28, 0.13), vec3<f32>(0.24, 0.28, 0.34), theme == 1),
      vec3<f32>(0.52, 0.28, 0.11),
      theme == 2
    );
    let fogLin = pow(u.fogColor.rgb, vec3<f32>(2.2)) + scatterTint * sunScatter;
    col = mix(col, fogLin, fogT);
  }

  return vec4<f32>(col, 1.0);
}

@fragment
fn fs_main(inp : VSOut) -> @location(0) vec4<f32> {
  return shadePBR(inp, true);
}

@fragment
fn fs_viewmodel(inp : VSOut) -> @location(0) vec4<f32> {
  return shadePBR(inp, false);
}

// ---- BLENDER .snapmesh INDEXED MESH PIPELINE ----
struct MeshUniforms {
  modelMat  : mat4x4<f32>,
  tintFlash : vec4<f32>,
};
@group(1) @binding(0) var<uniform> mUni : MeshUniforms;

struct MeshVSIn {
  @location(0) pos    : vec3<f32>,
  @location(1) norm   : vec3<f32>,
  @location(2) colMat : vec4<f32>,
};

@vertex
fn vs_mesh_shadow(inp : MeshVSIn) -> @builtin(position) vec4<f32> {
  let wp4 = mUni.modelMat * vec4<f32>(inp.pos, 1.0);
  return u.lightViewProj * wp4;
}

@vertex
fn vs_mesh(inp : MeshVSIn) -> VSOut {
  var out : VSOut;
  let wp4 = mUni.modelMat * vec4<f32>(inp.pos, 1.0);
  let wn  = normalize((mUni.modelMat * vec4<f32>(inp.norm, 0.0)).xyz);
  let fl  = clamp(mUni.tintFlash.w, 0.0, 1.0);
  out.clipPos   = u.viewProj * wp4;
  out.worldPos  = wp4.xyz;
  out.worldNorm = wn;
  var vCol      = inp.colMat.rgb;
  let mPatchId  = i32(inp.colMat.w + 0.5);
  let tSum      = mUni.tintFlash.r + mUni.tintFlash.g + mUni.tintFlash.b;
  if (mPatchId == 19 && tSum > 0.05) {
    vCol = mUni.tintFlash.rgb;
  }
  out.color     = vCol;
  out.matId     = inp.colMat.w;
  out.localPos  = inp.pos;
  out.hitFlash  = fl;
  return out;
}

// ---- SOFT ALPHA-BLENDED DESERT DUST WISP PIPELINE ----
// Instance buffer layout (stride 32 bytes = 8 floats):
//   @location(0) wPosScale = (x, y, z, scale)
//   @location(1) wAlphaCol = (alpha, r, g, b)
struct WispIn {
  @location(0) wPosScale : vec4<f32>,
  @location(1) wAlphaCol : vec4<f32>,
};

struct WispOut {
  @builtin(position) clipPos : vec4<f32>,
  @location(0) uv       : vec2<f32>,
  @location(1) color    : vec3<f32>,
  @location(2) alpha    : f32,
  @location(3) worldPos : vec3<f32>,
};

@vertex
fn vs_wisp(@builtin(vertex_index) vid : u32, inp : WispIn) -> WispOut {
  var corners = array<vec2<f32>, 6>(
    vec2<f32>(-1.0, -1.0),
    vec2<f32>( 1.0, -1.0),
    vec2<f32>( 1.0,  1.0),
    vec2<f32>(-1.0, -1.0),
    vec2<f32>( 1.0,  1.0),
    vec2<f32>(-1.0,  1.0)
  );
  let q = corners[vid];
  let center = inp.wPosScale.xyz;
  let sc = inp.wPosScale.w;

  let toCamRaw = u.camPos.xyz - center;
  let dist = max(length(toCamRaw), 0.001);
  let toCam = toCamRaw / dist;
  let refUp = select(vec3<f32>(0.0, 1.0, 0.0), vec3<f32>(1.0, 0.0, 0.0), abs(toCam.y) > 0.96);
  let right = normalize(cross(refUp, toCam));
  let up = cross(toCam, right);

  // Horizontal elongated desert haze ribbon
  let wp = center + right * (q.x * sc * 1.45) + up * (q.y * sc * 0.62);

  var out : WispOut;
  out.clipPos = u.viewProj * vec4<f32>(wp, 1.0);
  out.uv = q;
  out.color = inp.wAlphaCol.yzw;
  out.alpha = inp.wAlphaCol.x;
  out.worldPos = wp;
  return out;
}

@fragment
fn fs_wisp(inp : WispOut) -> @location(0) vec4<f32> {
  let r2 = dot(inp.uv, inp.uv);
  if (r2 >= 1.0) {
    discard;
  }
  let radial = pow(1.0 - r2, 2.2);
  let tSec = u.camPos.w;
  let wispNoise = 0.62 + 0.38 * fbm2_fast(inp.uv * 1.85 + vec2<f32>(tSec * 0.16, inp.worldPos.x * 0.12));

  let dist = length(u.camPos.xyz - inp.worldPos);
  let nearFade = smoothstep(1.8, 5.8, dist);
  let farFade  = 1.0 - smoothstep(26.0, 48.0, dist);

  let L = normalize(u.sunDir.xyz);
  let V = normalize(inp.worldPos - u.camPos.xyz);
  let forwardScatter = 1.0 + pow(max(dot(V, L), 0.0), 3.0) * 0.45;

  let colLin = pow(max(inp.color, vec3<f32>(0.01)), vec3<f32>(2.2)) * (0.95 * forwardScatter);
  let finalAlpha = clamp(inp.alpha * radial * wispNoise * nearFade * farFade, 0.0, 0.24);
  if (finalAlpha < 0.002) {
    discard;
  }
  return vec4<f32>(colLin, finalAlpha);
}

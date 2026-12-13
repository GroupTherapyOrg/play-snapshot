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
@group(0) @binding(6) var texAtlas : texture_2d<f32>;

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
  @location(6) localNorm : vec3<f32>,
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
  if (i32(inp.iColMat.w + 0.5) == 13) {
    return vec4<f32>(2.0, 2.0, 2.0, 1.0);
  }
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

fn fbm4_cloud(p : vec2<f32>) -> f32 {
  var q = p;
  var acc = 0.0;
  var amp = 0.52;
  let m = mat2x2<f32>(0.80, -0.60, 0.60, 0.80);
  for (var i = 0; i < 4; i++) {
    acc += vnoise2(q) * amp;
    q = m * q * 2.07 + vec2<f32>(13.1, 7.7);
    amp *= 0.50;
  }
  return acc;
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
  // Theme 0: Oil Yard / Rust (gritty desaturated MW2 khaki-ochre sandstorm haze, NEVER lemon-yellow!)
  var zenith    = vec3<f32>(0.22, 0.33, 0.44);
  var upperSky  = vec3<f32>(0.46, 0.49, 0.48);
  var midBand   = vec3<f32>(0.68, 0.57, 0.43);
  var horizon   = vec3<f32>(0.78, 0.65, 0.48);
  var ground    = vec3<f32>(0.36, 0.28, 0.19);
  var cloudBase = vec3<f32>(0.44, 0.38, 0.32);
  var cloudLit  = vec3<f32>(1.72, 1.42, 1.04);
  var veilTint  = vec3<f32>(0.96, 0.76, 0.48);
  var haloTint  = vec3<f32>(1.36, 1.08, 0.70);
  var diskTint  = vec3<f32>(2.25, 1.92, 1.38);
  var cloudOpac = 0.80;

  if (theme == 1) {
    // Theme 1: Concourse / Terminal (authentic MW2 brooding overcast Moscow silver-slate storm sky + cool mist!)
    zenith    = vec3<f32>(0.24, 0.30, 0.38);
    upperSky  = vec3<f32>(0.36, 0.42, 0.50);
    midBand   = vec3<f32>(0.54, 0.59, 0.64);
    horizon   = vec3<f32>(0.69, 0.72, 0.75);
    ground    = vec3<f32>(0.24, 0.27, 0.30);
    cloudBase = vec3<f32>(0.42, 0.46, 0.52);
    cloudLit  = vec3<f32>(1.14, 1.16, 1.18);
    veilTint  = vec3<f32>(0.68, 0.72, 0.76);
    haloTint  = vec3<f32>(0.96, 0.96, 0.94);
    diskTint  = vec3<f32>(1.35, 1.32, 1.26);
    cloudOpac = 0.84;
  } else if (theme == 2) {
    // Theme 2: Boneyard / Scrapyard (moody gunmetal cloud decks backlit by scorching amber desert dusk)
    zenith    = vec3<f32>(0.11, 0.16, 0.31);
    upperSky  = vec3<f32>(0.34, 0.28, 0.34);
    midBand   = vec3<f32>(0.74, 0.46, 0.27);
    horizon   = vec3<f32>(0.94, 0.56, 0.30);
    ground    = vec3<f32>(0.32, 0.20, 0.12);
    cloudBase = vec3<f32>(0.18, 0.16, 0.20);
    cloudLit  = vec3<f32>(2.32, 1.24, 0.48);
    veilTint  = vec3<f32>(1.18, 0.64, 0.28);
    haloTint  = vec3<f32>(1.58, 0.92, 0.42);
    diskTint  = vec3<f32>(2.35, 1.52, 0.84);
    cloudOpac = 0.88;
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

  // 4-octave domain-warped backlit storm/dust cloud deck reaching low toward horizon (dir.y > 0.025)
  let sunCos = max(dot(dir, L), 0.0);
  if (dir.y > 0.018) {
    let cuv1 = dir.xz / (dir.y + 0.14) * 0.82 + vec2<f32>(tSec * 0.0046, -tSec * 0.0014);
    let warp = vec2<f32>(
      fbm2_fast(cuv1 * 1.15 + vec2<f32>(2.4, 5.1)),
      fbm2_fast(cuv1 * 1.15 + vec2<f32>(8.7, 1.9))
    ) - vec2<f32>(0.5);
    let d1 = fbm4_cloud(vec2<f32>(cuv1.x * 1.55, cuv1.y * 0.92) + warp * 0.85);
    let d2 = fbm4_cloud(cuv1 * 2.10 - warp * 0.45 + vec2<f32>(6.3, 3.1));
    let clRaw = d1 * 0.66 + d2 * 0.34;
    let cl = smoothstep(0.42, 0.62, clRaw);
    let thickness = smoothstep(0.47, 0.68, clRaw);
    let cFade = smoothstep(0.018, 0.11, dir.y) * (1.0 - smoothstep(0.74, 0.99, dir.y));
    let sunBack = pow(sunCos, 2.6) * 0.82 + pow(sunCos, 12.0) * 0.78;
    let bellyDark = cloudBase * select(0.48, 0.70, theme == 1);
    let cloudShade = mix(cloudBase, bellyDark, thickness * 0.82);
    let silverRim = (1.0 - thickness * 0.62) * clamp(sunBack, 0.0, 1.0);
    let topLit = (1.0 - thickness * 0.55) * 0.36;
    let cloudCol = mix(cloudShade, cloudLit, clamp(silverRim * 0.95 + sunBack * 0.36 + topLit, 0.0, 1.0));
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
    // Multi-layered Southwest red-rock desert mesas + distant terraced buttes
    let mesaFarH = 0.026 + clamp(m1 - 0.30, 0.0, 0.50) * 0.19 + clamp(m2 - 0.46, 0.0, 0.30) * 0.06;
    if (dir.y < mesaFarH && dir.y > -0.15) {
      let ridgeF = smoothstep(mesaFarH, mesaFarH - 0.006, dir.y);
      let mesaFarCol = select(vec3<f32>(0.66, 0.52, 0.38), vec3<f32>(0.54, 0.33, 0.23), theme == 2);
      col = mix(col, mix(horizon * 0.88, mesaFarCol, smoothstep(mesaFarH, -0.03, dir.y)), ridgeF * 0.62);
    }
    let mesaNearH = 0.012 + floor(clamp(m2 - 0.38, 0.0, 0.40) * 5.0) * 0.014;
    if (dir.y < mesaNearH && dir.y > -0.15) {
      let ridgeN = smoothstep(mesaNearH, mesaNearH - 0.004, dir.y);
      let mesaNearCol = select(vec3<f32>(0.46, 0.35, 0.24), vec3<f32>(0.36, 0.21, 0.14), theme == 2);
      col = mix(col, mesaNearCol, ridgeN * 0.58);
    }
  } else {
    // Concourse distant snow-capped alpine range + layered metropolitan airport skyline
    let mtnH = 0.024 + clamp(m1 - 0.30, 0.0, 0.46) * 0.16 + clamp(m2 - 0.48, 0.0, 0.28) * 0.05;
    if (dir.y < mtnH && dir.y > -0.10) {
      let ridgeM = smoothstep(mtnH, mtnH - 0.005, dir.y);
      let snowCap = smoothstep(mtnH - 0.014, mtnH - 0.003, dir.y);
      let mtnCol = mix(vec3<f32>(0.42, 0.52, 0.65), vec3<f32>(0.82, 0.87, 0.94), snowCap * 0.65);
      col = mix(col, mtnCol, ridgeM * 0.65);
    }
    // Crisp distant downtown skyline towers along horizon
    let azCell = floor((atan2(dir.z, dir.x) + 3.14159) * 28.0);
    let bRand = hash21(vec2<f32>(azCell, 7.3));
    let bCluster = smoothstep(0.35, 0.72, fbm2_fast(hdir * 3.5 + vec2<f32>(1.7, 5.2)));
    let towerH = 0.006 + bCluster * pow(bRand, 2.2) * 0.048;
    if (dir.y < towerH && dir.y > -0.06) {
      let maskT = smoothstep(towerH, towerH - 0.0025, dir.y);
      let skyColT = mix(vec3<f32>(0.32, 0.39, 0.48), vec3<f32>(0.22, 0.27, 0.34), smoothstep(towerH, -0.02, dir.y));
      col = mix(col, skyColT, maskT * 0.68);
    }
  }

  return vec4<f32>(col, 1.0);
}

// ---- PASS 2B / 2C: 11-LAYER TRI-PLANAR PBR + 12-TAP ROTATED VOGEL SHADOWS ----
@vertex
fn vs_main(inp : VSIn) -> VSOut {
  var out : VSOut;
  if (i32(inp.iColMat.w + 0.5) == 13) {
    out.clipPos = vec4<f32>(2.0, 2.0, 2.0, 1.0);
    return out;
  }
  let xf = instTransform(inp.pos, inp.norm, inp.iPosYaw, inp.iSclPit);
  out.clipPos   = u.viewProj * vec4<f32>(xf[0], 1.0);
  out.worldPos  = xf[0];
  out.worldNorm = xf[1];
  out.color     = inp.iColMat.rgb;
  out.matId     = inp.iColMat.w;
  out.localPos  = inp.pos;
  out.hitFlash  = 0.0;
  out.localNorm = normalize(inp.norm);
  return out;
}

@vertex
fn vs_inst_glass(inp : VSIn) -> VSOut {
  var out : VSOut;
  if (i32(inp.iColMat.w + 0.5) != 13) {
    out.clipPos = vec4<f32>(2.0, 2.0, 2.0, 1.0);
    return out;
  }
  let xf = instTransform(inp.pos, inp.norm, inp.iPosYaw, inp.iSclPit);
  out.clipPos   = u.viewProj * vec4<f32>(xf[0], 1.0);
  out.worldPos  = xf[0];
  out.worldNorm = xf[1];
  out.color     = inp.iColMat.rgb;
  out.matId     = 13.0;
  out.localPos  = inp.pos;
  out.hitFlash  = 0.0;
  out.localNorm = normalize(inp.norm);
  return out;
}

fn ign(p : vec2<f32>) -> f32 {
  return fract(52.9829189 * fract(dot(p, vec2<f32>(0.06711056, 0.00583715))));
}

fn sampleShadowVogel(wp : vec3<f32>, N : vec3<f32>, ndl : f32, fragXY : vec2<f32>) -> f32 {
  // 12-tap rotated Vogel disk PCF calibrated for 48m / 2048px shadow map (silky penumbra + tight contact!)
  let normalOff = N * (0.0095 + 0.019 * (1.0 - ndl));
  let lp = u.lightViewProj * vec4<f32>(wp + normalOff, 1.0);
  let ndc = lp.xyz / lp.w;
  let uv = vec2<f32>(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
  let z = ndc.z;

  let edgeX = smoothstep(0.01, 0.09, uv.x) * smoothstep(0.01, 0.09, 1.0 - uv.x);
  let edgeY = smoothstep(0.01, 0.09, uv.y) * smoothstep(0.01, 0.09, 1.0 - uv.y);
  let edgeZ = select(0.0, 1.0, z >= 0.0 && z <= 1.0);
  let fade  = edgeX * edgeY * edgeZ;

  let rotAng = ign(fragXY) * 6.2831853;
  let radius = 1.65 / 2048.0;
  let bias = 0.00017 + 0.00028 * (1.0 - ndl);
  var vis = 0.0;
  for (var i = 0; i < 12; i++) {
    let fi = f32(i);
    let r = sqrt((fi + 0.5) * (1.0 / 12.0)) * radius;
    let th = fi * 2.3999632 + rotAng;
    let off = vec2<f32>(cos(th), sin(th)) * r;
    vis += textureSampleCompareLevel(
      shadowMap,
      shadowSamp,
      clamp(uv + off, vec2<f32>(0.0), vec2<f32>(1.0)),
      z - bias
    );
  }
  return mix(1.0, vis * (1.0 / 12.0), fade);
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
    let nY2 = textureSampleGrad(texNrm, pbrSamp, uv2, layer0, dx2, dy2);

    var aY  = mix(aY1, aY2, w);
    let rmY = mix(nY1.zw, nY2.zw, w);
    let tY1 = (nY1.xy * 2.0 - 1.0) * normStrength;
    let tY2 = (rot37T * (nY2.xy * 2.0 - 1.0)) * normStrength;
    var tY  = mix(tY1, tY2, w);

    // Crisp foreground micro-grit & pebble normal/albedo perturbation (auto-skipped on distant dunes via derivatives)
    let pxFoot = max(length(dp_dx.xz), length(dp_dy.xz));
    let gritFade = 1.0 - smoothstep(0.005, 0.095, pxFoot);
    if (gritFade > 0.01) {
      let fineFade = 1.0 - smoothstep(0.004, 0.036, pxFoot);
      let gP  = p.xz * 1.9;
      let g0  = vnoise2(gP) * 0.58 + vnoise2(gP * 2.45 + vec2<f32>(5.3, 2.1)) * 0.42;
      let gx  = vnoise2(gP + vec2<f32>(0.16, 0.0)) * 0.58 + vnoise2((gP + vec2<f32>(0.16, 0.0)) * 2.45 + vec2<f32>(5.3, 2.1)) * 0.42;
      let gz  = vnoise2(gP + vec2<f32>(0.0, 0.16)) * 0.58 + vnoise2((gP + vec2<f32>(0.0, 0.16)) * 2.45 + vec2<f32>(5.3, 2.1)) * 0.42;

      // High-frequency desert sand grain & pebble micro-octaves (ZERO extra texture taps)
      let mP1 = p.xz * 11.0 + vec2<f32>(13.7, 8.9);
      let m10 = vnoise2(mP1);
      let m1x = vnoise2(mP1 + vec2<f32>(0.18, 0.0));
      let m1z = vnoise2(mP1 + vec2<f32>(0.0, 0.18));

      let mP2 = p.xz * 27.0 + vec2<f32>(4.1, 19.3);
      let m20 = vnoise2(mP2);
      let m2x = vnoise2(mP2 + vec2<f32>(0.22, 0.0));
      let m2z = vnoise2(mP2 + vec2<f32>(0.0, 0.22));

      let microNrm = vec2<f32>(m10 - m1x, m10 - m1z) * (0.56 * gritFade)
                   + vec2<f32>(m20 - m2x, m20 - m2z) * (0.42 * fineFade);
      tY += vec2<f32>(g0 - gx, g0 - gz) * (0.40 * gritFade) + microNrm;

      // Tactile 8-10% desert pebble/grit albedo speckle in close-to-mid foreground
      let grainSpeckle = ((m10 - 0.5) * 0.095 + (m20 - 0.5) * 0.075 * fineFade) * gritFade;
      aY = vec4<f32>(aY.rgb * (1.0 + (g0 - 0.5) * 0.11 * gritFade + grainSpeckle), aY.a);
    }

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
  let duv_dx = dpdx(inp.color.xy); let duv_dy = dpdy(inp.color.xy);

  // High-resolution 2048x2048 Terminal Signage, Wall Art, FIDS, Retail & Livery Atlas (MAT_SIGN=22, MAT_SCREEN=23)
  if (inp.matId >= 21.5) {
    let atlasUV = clamp(inp.color.xy, vec2<f32>(0.0005), vec2<f32>(0.9995));
    let sRGB = textureSampleGrad(texAtlas, pbrSamp, atlasUV, duv_dx, duv_dy).rgb;
    let linCol = pow(max(sRGB, vec3<f32>(0.002)), vec3<f32>(2.15));
    let Nsign = normalize(inp.worldNorm);
    let Vsign = normalize(u.camPos.xyz - wp);
    let Lsign = normalize(u.sunDir.xyz);
    let ndvS = max(dot(Nsign, Vsign), 0.02);
    let fresS = pow(1.0 - ndvS, 4.0);
    if (inp.matId >= 22.5) {
      // MAT_SCREEN (23): crisp backlit FIDS, Burger Town menus, X-ray & cockpit glass MFD displays (controlled radiance so text stays razor-sharp!)
      let boost = 0.72 + 0.58 * clamp(inp.color.b, 0.0, 1.0);
      let glassGlint = vec3<f32>(0.22, 0.28, 0.34) * (0.08 + 0.35 * fresS);
      return vec4<f32>(linCol * boost + glassGlint, 1.0);
    } else {
      // MAT_SIGN (22): lit PBR satin wall posters, framed art, signage, FLUGRUGER livery & LD3 shipping stencils
      let ndlS = max(dot(Nsign, Lsign), 0.0);
      var shS = 1.0;
      if (useShadow) {
        shS = sampleShadowVogel(wp, Nsign, ndlS, inp.clipPos.xy);
      }
      let hemi = mix(vec3<f32>(0.34, 0.36, 0.40), vec3<f32>(0.68, 0.72, 0.78), Nsign.y * 0.5 + 0.5);
      let sunTint = vec3<f32>(1.15, 1.10, 1.02) * ndlS * shS;
      let Hsign = normalize(Lsign + Vsign);
      let specS = pow(max(dot(Nsign, Hsign), 0.0), 36.0) * 0.16 * shS + fresS * 0.08;
      let outSign = linCol * (hemi + sunTint) + vec3<f32>(specS);
      return vec4<f32>(outSign, 1.0);
    }
  }

  // Emissive material (tracers, crimson EOTech, emerald UMP reflex, Deagle tritium dots, nav strobes)
  if (inp.matId >= 19.5) {
    if (!useShadow && inp.localPos.y > 0.064) {
      let Vopt = normalize(u.camPos.xyz - wp);
      let Nopt = normalize(inp.worldNorm);
      let align = smoothstep(0.35, 0.92, abs(dot(Vopt, Nopt)));
      if (inp.color.r > inp.color.g * 1.5) {
        let retGlow = vec3<f32>(2.85, 0.12, 0.06) * mix(0.32, 1.0, align);
        return vec4<f32>(retGlow, 1.0);
      } else if (inp.color.g > inp.color.r * 1.5) {
        if (abs(inp.localPos.z) < 0.045) {
          let retGlow = vec3<f32>(0.15, 2.85, 0.72) * mix(0.34, 1.0, align);
          return vec4<f32>(retGlow, 1.0);
        } else {
          return vec4<f32>(0.16, 2.15, 0.48, 1.0);
        }
      }
    }
    return vec4<f32>(pow(max(inp.color, vec3<f32>(0.0)), vec3<f32>(1.9)) * 2.25, 1.0);
  }

  let Ngeom = normalize(inp.worldNorm);
  let L = normalize(u.sunDir.xyz);
  let V = normalize(u.camPos.xyz - wp);
  let m = i32(inp.matId + 0.5);
  let theme = getMapTheme();

  // Convert vertex sRGB color (includes Blender BVH baked contact AO) to linear space
  let vLin = pow(max(inp.color, vec3<f32>(0.001)), vec3<f32>(2.2));

  // Map SnapSim/Blender material ID -> 11-layer 1024x1024 PBR texture array (layers 0..10)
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
  else if (m == 17) { layer = 5; uvScale = 0.45; normStr = 0.14; }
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

  // Combine vertex-baked color & BVH AO with 1024x1024 linear PBR micro-detail albedo
  let texLin = pow(max(pbr.albedo, vec3<f32>(0.01)), vec3<f32>(2.2));
  var base = vLin * (texLin * 2.15);
  var roughness = pbr.roughness;
  var metallic = pbr.metallic;
  var N = pbr.worldNorm;

  // Material-specific physical refinements
  var isConcourseFloor = false;
  if (m == 4) {
    base = texLin * (0.45 + 0.65 * vLin);
  } else if (m == 1) {
    let macroSand = fbm2_fast(wp.xz * 0.085 + vec2<f32>(1.3, 4.7));
    base *= (0.86 + 0.28 * macroSand);
    roughness = clamp(roughness * 0.96, 0.68, 0.96);
    metallic = 0.0;
  } else if (m == 2) {
    let dustTop = smoothstep(0.68, 0.96, Ngeom.y) * select(0.24, 0.03, theme == 1);
    base = mix(base, vec3<f32>(0.44, 0.34, 0.22), dustTop);
    // Subtle lower-wall grime & ground-contact weathering on vertical concrete walls
    if (useShadow && abs(Ngeom.y) < 0.35) {
      let baseGrime = (1.0 - smoothstep(0.0, 0.85, wp.y)) * 0.22;
      base *= (1.0 - baseGrime);
    }
    metallic = 0.0;
    // Concourse (MW2 Terminal) rooftop membrane vs interior polished marble/terrazzo vs exterior airport tarmac
    let inTermUpperFloor = (wp.y > 2.6 && wp.y < 4.8 && ((wp.x < 6.55) || (wp.x < 10.6 && wp.z < -13.6)));
    let inTermLowerLounge = (wp.y < 1.2 && wp.x >= 14.5 && wp.x < 46.0 && wp.z < -13.6 && wp.z > -41.0);
    if (theme == 1 && useShadow && Ngeom.y > 0.85 && wp.y >= 6.55) {
      // Commercial single-ply TPO/EPDM roof membrane: clean subtle roll seams, low-contrast weathering
      let rollU = abs(fract(wp.x / 2.6) - 0.5);
      let rollSeam = smoothstep(0.484, 0.497, rollU);
      let roofDust = fbm2_fast(wp.xz * 0.08 + vec2<f32>(2.1, 6.3));
      base = vLin * (0.88 + 0.16 * roofDust) * (1.0 - rollSeam * 0.16);
      roughness = clamp(0.66 + roofDust * 0.16, 0.58, 0.86);
      N = normalize(mix(Ngeom, N, 0.16));
    } else if (theme == 1 && useShadow && Ngeom.y > 0.85 && (inTermUpperFloor || inTermLowerLounge) && inp.color.r > 0.34) {
      isConcourseFloor = true;
      let tileSz = select(1.20, 0.90, inTermLowerLounge);
      let tileU = abs(fract(wp.x / tileSz) - 0.5);
      let tileV = abs(fract(wp.z / tileSz) - 0.5);
      let tileEdge = smoothstep(0.478, 0.497, max(tileU, tileV));
      let tileId = floor(wp.xz / tileSz);
      let tileVar = (hash21(tileId) - 0.5) * 0.045;
      let vein = smoothstep(0.56, 0.86, fbm2_fast(wp.xz * 1.65 + vec2<f32>(tileVar * 14.0, 3.2))) * 0.075;
      let aggA = vnoise2(wp.xz * 22.0);
      let chipDark = smoothstep(0.74, 0.90, aggA) * 0.05;
      let scuff = fbm2_fast(wp.xz * 0.35 + vec2<f32>(3.1, 7.4));
      let inWarmTravertine = inTermLowerLounge && (wp.x > 21.8 && wp.x < 40.5 && wp.z > -32.2 && wp.z < -16.2);
      let zoneTint = select(vec3<f32>(1.0, 1.0, 1.0), vec3<f32>(1.09, 1.04, 0.94), inWarmTravertine);
      base = clamp(vLin * zoneTint * (0.95 + 0.06 * texLin) * (1.0 + tileVar * 0.65 - vein - chipDark * 0.45), vec3<f32>(0.02), vec3<f32>(0.90));
      base = mix(base, vec3<f32>(0.30, 0.30, 0.29), tileEdge * 0.38);
      roughness = clamp(0.28 + scuff * 0.10 + tileEdge * 0.28, 0.24, 0.58);
      metallic = tileEdge * 0.14;
      N = normalize(mix(Ngeom, N, 0.025));
    } else if (theme == 1 && useShadow && Ngeom.y > 0.85 && !(inTermUpperFloor || inTermLowerLounge)) {
      // Concourse exterior weathered airport tarmac: 4m expansion joints, tar seams, subtle tire skids
      let slabU = abs(fract(wp.x * 0.25) - 0.5);
      let slabV = abs(fract(wp.z * 0.25) - 0.5);
      let tarSeam = smoothstep(0.486, 0.498, max(slabU, slabV));
      let slabId = floor(wp.xz * 0.25);
      let slabTone = 0.92 + hash21(slabId) * 0.14;
      let grime = fbm2_fast(wp.xz * 0.14 + vec2<f32>(5.2, 1.9));
      let skid = smoothstep(0.60, 0.85, fbm2_fast(vec2<f32>(wp.x * 0.42, wp.z * 0.10)));
      base = vLin * (0.80 + 0.32 * texLin) * slabTone * (0.88 + 0.20 * grime) * (1.0 - tarSeam * 0.45 - skid * 0.14);
      roughness = clamp(0.68 + grime * 0.20 - tarSeam * 0.22, 0.44, 0.92);
      N = normalize(mix(Ngeom, N, 0.35));
    } else if (theme == 1 && useShadow && abs(Ngeom.y) < 0.35) {
      // Cleaner precast architectural concrete for Terminal exterior walls (no blotchy cow-spots!)
      let wU = abs(fract((wp.x + wp.z) / 2.4) - 0.5);
      let wV = abs(fract(wp.y / 1.4) - 0.5);
      let wSeam = smoothstep(0.485, 0.498, max(wU, wV));
      base = vLin * (0.84 + 0.24 * texLin) * (1.0 - wSeam * 0.18);
      roughness = clamp(0.56 + (roughness - 0.5) * 0.18, 0.46, 0.78);
      N = normalize(mix(Ngeom, N, 0.28));
    }
  } else if (m == 3 || m == 6 || m == 8) {
    // Heavily rusted corrugated steel: dry, flaky matte iron oxide (roughness 0.62..0.92)
    let rustPatch = smoothstep(0.44, 0.74, fbm2_fast(wp.xz * 0.45 + vec2<f32>(wp.y * 0.7, 2.1)));
    let rustAmt = select(0.42, 0.14, m == 8);
    base = mix(base, vec3<f32>(0.24, 0.085, 0.035), rustPatch * rustAmt);
    roughness = clamp(mix(0.64, 0.92, rustPatch), 0.62, 0.92);
    metallic = mix(0.30, 0.06, rustPatch);
  } else if (m == 10) {
    base = vLin * (0.68 + 0.75 * texLin);
    metallic = 0.84;
    roughness = clamp(roughness * 0.70, 0.18, 0.42);
    if (!useShadow) {
      let bGun = vnoise2(vec2<f32>(lp.z * 90.0, (lp.x + lp.y) * 520.0)) - 0.5;
      roughness = clamp(roughness + bGun * 0.08, 0.18, 0.44);
      N = normalize(N + vec3<f32>(0.0, bGun * 0.05, bGun * 0.02));
    }
  } else if (m == 11) {
    base = vLin * (0.70 + 0.72 * texLin);
    // Subtle multi-tone MultiCam / arid tactical pattern breakup on mid-tone uniform cloth (keeps dark gloves crisp matte charcoal!)
    let clothLuma = dot(inp.color, vec3<f32>(0.333));
    if (clothLuma > 0.24) {
      let cp = select(wp.xz * 2.2 + vec2<f32>(wp.y * 2.8, 1.7), lp.xz * 6.5 + vec2<f32>(lp.y * 7.2, 1.7), useLocal);
      let cMacro = fbm2_fast(cp);
      let cMicro = vnoise2(cp * 2.7 + vec2<f32>(9.3, 4.1));
      let blotchDark = smoothstep(0.58, 0.74, cMacro);
      let blotchLite = smoothstep(0.62, 0.78, cMicro) * (1.0 - blotchDark);
      base = mix(base, base * vec3<f32>(0.68, 0.66, 0.56), blotchDark * 0.42);
      base = mix(base, base * vec3<f32>(1.24, 1.18, 1.04), blotchLite * 0.32);
    }
    metallic = 0.02;
    roughness = clamp(0.78 + (roughness - 0.5) * 0.28, 0.66, 0.95);
  } else if (m == 12) {
    // MAT_STEEL / Brushed satin stainless steel: smooth interpolated localNorm end-cap mask, full metallic range up to 0.86!
    let endCapZ = select(abs(Ngeom.z), abs(normalize(inp.localNorm).z), !useShadow);
    let sideMask = smoothstep(0.18, 0.72, 1.0 - endCapZ);
    let brushU = select(wp.z * 26.0, lp.z * 115.0, !useShadow);
    let brushV = select((wp.x + wp.y) * 165.0, (lp.x + lp.y) * 640.0, !useShadow);
    let bCoarse = vnoise2(vec2<f32>(brushU, brushV));
    let bFine   = vnoise2(vec2<f32>(brushU * 0.42, brushV * 2.15) + vec2<f32>(7.3, 2.9));
    let brushVal = ((bCoarse * 0.62 + bFine * 0.38) - 0.5) * sideMask;
    base = clamp(vLin * (0.64 + 0.52 * texLin) * (1.0 + brushVal * 0.18), vec3<f32>(0.05), vec3<f32>(0.86));
    metallic = 0.93;
    roughness = clamp(0.21 + (roughness - 0.5) * 0.18 + brushVal * 0.11, 0.14, 0.38);
    if (!useShadow) {
      N = normalize(mix(Ngeom, N, 0.45 + 0.55 * sideMask) + vec3<f32>(0.0, brushVal * 0.026, brushVal * 0.012));
    }
  } else if (m == 13) {
    base = mix(vec3<f32>(0.018, 0.042, 0.068), vLin * 0.42, 0.35);
    metallic = 0.24;
    roughness = 0.055;
    N = Ngeom;
    if (useShadow && theme == 1 && abs(Ngeom.y) < 0.4) {
      let mU = abs(fract((wp.x + wp.z) * 0.45) - 0.5);
      let mV = abs(fract(wp.y * 0.55) - 0.5);
      let mullion = smoothstep(0.468, 0.492, max(mU, mV));
      base = mix(base, vec3<f32>(0.06, 0.07, 0.09), mullion * 0.85);
      roughness = mix(0.055, 0.42, mullion);
    }
  } else if (m == 14) {
    if (theme == 1) {
      // Sleek architectural walnut / mahogany millwork & retail laminate (no masonry brick pattern!)
      let grain = fbm2_fast(vec2<f32>((wp.x + wp.z) * 1.4, wp.y * 14.0));
      let fine = vnoise2(vec2<f32>((wp.x + wp.z) * 4.5, wp.y * 38.0));
      base = clamp(vLin * (0.90 + 0.14 * grain + 0.06 * fine), vec3<f32>(0.02), vec3<f32>(0.78));
      metallic = 0.02;
      roughness = clamp(0.42 + grain * 0.14, 0.36, 0.62);
      N = normalize(mix(Ngeom, N, 0.04));
    } else {
      // MAT_WOOD: sun-bleached desert timber pallets, cable reels & crate slats
      let bleach = smoothstep(0.55, 0.95, Ngeom.y) * 0.18;
      base = mix(base * vec3<f32>(1.04, 0.98, 0.88), vec3<f32>(0.46, 0.37, 0.25), bleach);
      metallic = 0.0;
      roughness = clamp(0.74 + (roughness - 0.5) * 0.28, 0.62, 0.92);
    }
  } else if (m == 15) {
    // MAT_DRUM: dry weathered & rusted industrial steel pipes, drums & silos (matte flaky rust, zero wet lacquer)
    let rustDrum = smoothstep(0.42, 0.76, fbm2_fast(wp.xz * 0.62 + vec2<f32>(wp.y * 1.1, 3.7)));
    let isRustTint = smoothstep(0.05, 0.18, inp.color.r - inp.color.b);
    let effRust = clamp(max(rustDrum, isRustTint * 0.78), 0.0, 1.0);
    base = mix(base, vec3<f32>(0.22, 0.08, 0.03), rustDrum * 0.38);
    roughness = clamp(mix(0.62, 0.92, effRust), 0.62, 0.92);
    metallic = mix(0.32, 0.06, effRust);
  } else if (m == 16) {
    // MAT_POLYMER (layer_10): matte micro-stippled tactical polymer & anodized weapon receiver
    base = vLin * (0.74 + 0.60 * texLin);
    roughness = clamp(0.42 + (roughness - 0.5) * 0.32, 0.42, 0.58);
    metallic = 0.0;
  } else if (m == 17) {
    // MAT_ARCH: sleek modern airport composite aluminum/plaster wall panels (clean satin, crisp hairline reveal seams, zero blotchy camo!)
    let pCoordX = wp.x + wp.z;
    let pRow = floor(wp.y / 1.40);
    let pCol = floor((pCoordX + pRow * 0.5) / 2.40);
    let pU = abs(fract((pCoordX + pRow * 0.5) / 2.40) - 0.5);
    let pV = abs(fract(wp.y / 1.40) - 0.5);
    let seam = smoothstep(0.484, 0.497, max(pU, pV));
    let pTone = 0.96 + hash21(vec2<f32>(pCol, pRow)) * 0.07;
    let wallWear = fbm2_fast(vec2<f32>(pCoordX * 0.18, wp.y * 0.35));
    let baseScuff = (1.0 - smoothstep(0.0, 0.40, wp.y)) * 0.08;
    base = vLin * (0.90 + 0.14 * texLin) * pTone * (0.95 + 0.08 * wallWear) * (1.0 - seam * 0.22 - baseScuff);
    roughness = clamp(0.34 + (roughness - 0.5) * 0.12 + wallWear * 0.08 + seam * 0.18, 0.26, 0.62);
    metallic = select(0.14, 0.06, Ngeom.y > 0.7);
    N = normalize(mix(Ngeom, N, 0.05));
  } else if (m == 18) {
    // MAT_STRUCT (layer_5): weathered oxidized aerospace aluminum & structural steel with riveted panel grid & oil grime
    let oilStreak = smoothstep(0.52, 0.82, fbm2_fast(vec2<f32>(wp.x * 1.35 + wp.z * 1.35, wp.y * 0.32)));
    let panelVar = 0.88 + 0.20 * fbm2_fast(wp.xz * 0.48 + vec2<f32>(wp.y * 0.75, 2.3));
    let rowY = floor(wp.y * 0.85);
    let stag = (rowY - floor(rowY * 0.5) * 2.0) * 0.5;
    let gx = abs(fract(wp.x * 0.46 + stag) - 0.5);
    let gy = abs(fract(wp.y * 0.85) - 0.5);
    let gz = abs(fract(wp.z * 0.46 + stag) - 0.5);
    let panelSeam = smoothstep(0.484, 0.497, max(gx, max(gy, gz)));
    let panelCell = hash21(vec2<f32>(floor(wp.x * 0.46 + wp.z * 0.46 + stag), rowY));
    let rivetDot  = smoothstep(0.462, 0.478, max(gx, gz)) * smoothstep(0.75, 0.94, sin((wp.x + wp.z) * 44.0) * sin(wp.y * 44.0));
    let maxAlb = select(0.76, 0.66, theme == 2);
    base = clamp(vLin * (0.62 + 0.50 * texLin) * panelVar * (0.93 + panelCell * 0.14), vec3<f32>(0.03), vec3<f32>(maxAlb));
    base = mix(base, base * vec3<f32>(0.48, 0.46, 0.44), oilStreak * 0.34);
    base *= (1.0 - panelSeam * 0.24 - rivetDot * 0.08);
    if (theme == 2) {
      // Oxidized desert aerospace aluminum under golden-hour sun: matte-satin 0.38..0.58, zero blown specular bar
      metallic = 0.60;
      roughness = clamp(0.44 + (roughness - 0.5) * 0.20 + oilStreak * 0.14 + panelSeam * 0.08, 0.38, 0.58);
    } else {
      if (theme == 1) {
        metallic = 0.42;
        roughness = clamp(0.38 + (roughness - 0.5) * 0.14 + oilStreak * 0.10 + panelSeam * 0.06, 0.30, 0.56);
        N = normalize(mix(Ngeom, N, 0.08));
      } else {
        metallic = 0.66;
        roughness = clamp(0.36 + (roughness - 0.5) * 0.22 + oilStreak * 0.14 + panelSeam * 0.06, 0.28, 0.56);
      }
    }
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

  // World-space surface grounding: base dust/dirt skirt on walls & props (y < 1.15m) + macro hardpan & oil slicks
  if (useShadow) {
    if (m == 1 && theme != 1) {
      let macroVar = fbm2_fast(wp.xz * 0.13 + vec2<f32>(3.1, 1.7));
      let trackVar = fbm2_fast(wp.xz * 0.48 + vec2<f32>(-2.4, 5.2));
      // Tight localized refinery oil stains right under central derrick (< 3.8m) + warm desert sand
      let oilDist = length(wp.xz);
      let oilPatch = select(0.0, smoothstep(4.2, 1.4, oilDist) * smoothstep(0.64, 0.84, trackVar), theme == 0);
      let warmSand = select(vec3<f32>(1.06, 1.01, 0.94), vec3<f32>(1.0, 1.0, 1.0), theme == 2);
      base *= warmSand * (0.86 + 0.28 * macroVar);
      base = mix(base, base * vec3<f32>(0.38, 0.34, 0.30), oilPatch * 0.62);
      roughness = mix(roughness, 0.42, oilPatch * 0.65);
    } else if (m != 1 && wp.y < 1.15 && wp.y > -0.15) {
      let skirtN = fbm2_fast(vec2<f32>(wp.x + wp.z, wp.y * 2.2) * 0.85);
      let skirtH = 1.0 - smoothstep(0.02, 0.88 + skirtN * 0.35, max(wp.y, 0.0));
      let contactDark = 1.0 - smoothstep(0.0, 0.32, max(wp.y, 0.0));
      let dustTint = select(vec3<f32>(0.34, 0.26, 0.17), vec3<f32>(0.24, 0.25, 0.28), theme == 1);
      base = mix(base, dustTint, skirtH * 0.34);
      base *= (1.0 - contactDark * 0.26);
      roughness = clamp(roughness + skirtH * 0.16, 0.15, 0.98);
    }
  }

  let H = normalize(L + V);
  let ndl = max(dot(N, L), 0.0);
  let ndv = max(dot(N, V), 0.001);
  let ndh = max(dot(N, H), 0.0);
  let hdv = max(dot(H, V), 0.0);

  // Cook-Torrance GGX PBR BRDF (dielectric F0 = 0.04; glossy terrazzo boost = 0.075)
  var F0 = mix(vec3<f32>(0.04), base, metallic);
  if (isConcourseFloor) {
    F0 = mix(F0, vec3<f32>(0.075), 0.92);
  }
  let F  = F0 + (1.0 - F0) * pow(1.0 - hdv, 5.0);
  let a  = max(roughness * roughness, 0.025);
  let a2 = a * a;
  let denom = (ndh * ndh * (a2 - 1.0) + 1.0);
  let D  = a2 / (3.14159265 * denom * denom + 0.0001);
  let k  = ((roughness + 1.0) * (roughness + 1.0)) * 0.125;
  let G  = (ndv / (ndv * (1.0 - k) + k)) * (ndl / (ndl * (1.0 - k) + k));
  var spec = (D * G * F) / (4.0 * ndv * ndl + 0.001);
  // Soft-compress peak direct sun specular on oxidized aircraft aluminum (prevents blinding white bar in Boneyard)
  if (m == 18) {
    let comp = select(0.48, 1.15, theme == 2);
    spec = spec / (vec3<f32>(1.0) + spec * comp);
  }
  let kD = (vec3<f32>(1.0) - F) * (1.0 - metallic);

  var shadow = 1.0;
  if (useShadow) {
    shadow = sampleShadowVogel(wp, Ngeom, max(dot(Ngeom, L), 0.0), inp.clipPos.xy);
  } else {
    let vmSh = sampleShadowVogel(u.camPos.xyz + vec3<f32>(0.0, -0.18, 0.0), L, 1.0, inp.clipPos.xy);
    shadow = mix(0.30, 1.0, vmSh);
  }

  // High-contrast MW2 sunlit radiance vs cool desaturated slate shadow fill (punchy 7x daylight contrast!)
  var sunCol  = vec3<f32>(1.0, 0.88, 0.70) * 4.55;
  var skyCol  = vec3<f32>(0.26, 0.36, 0.48);
  var sandCol = vec3<f32>(0.36, 0.26, 0.16);
  var worldEnvScale = 0.22;
  if (theme == 1) {
    sunCol  = vec3<f32>(1.0, 0.96, 0.90) * 3.65;
    skyCol  = vec3<f32>(0.34, 0.48, 0.70);
    sandCol = vec3<f32>(0.30, 0.32, 0.36);
    worldEnvScale = 0.30;
  } else if (theme == 2) {
    sunCol  = vec3<f32>(1.0, 0.76, 0.50) * 4.70;
    skyCol  = vec3<f32>(0.24, 0.30, 0.46);
    sandCol = vec3<f32>(0.42, 0.25, 0.14);
    worldEnvScale = 0.20;
  }

  var sandGlint = vec3<f32>(0.0);
  if (useShadow && m == 1 && theme != 1 && shadow > 0.25) {
    let distG = length(u.camPos.xyz - wp);
    if (distG < 16.0) {
      let gCoord = wp.xz * 140.0;
      let cell = floor(gCoord);
      let fracC = fract(gCoord) - vec2<f32>(0.5);
      let rCell = dot(fracC, fracC);
      let seed1 = hash21(cell);
      let seed2 = hash21(cell + vec2<f32>(37.2, 91.7));
      let grainN = normalize(vec3<f32>((seed1 - 0.5) * 0.65, 1.0, (seed2 - 0.5) * 0.65));
      let ndhG = max(dot(grainN, H), 0.0);
      let grainSpec = pow(ndhG, 64.0) * smoothstep(0.24, 0.02, rCell) * smoothstep(0.72, 0.96, seed1);
      let pxFoot = length(dwp_dx) + length(dwp_dy);
      let glintAA = 1.0 / (1.0 + pxFoot * 12.0);
      let glintFade = (1.0 - smoothstep(4.5, 16.0, distG)) * glintAA;
      sandGlint = sunCol * grainSpec * glintFade * 0.34 * ndl * shadow;
    }
  }
  let direct = (kD * base / 3.14159265 + spec) * sunCol * ndl * shadow + sandGlint;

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
  if (!useShadow && metallic > 0.7) {
    // Realistic metallic IBL reflections with warm desert/sky tint + crisp Fresnel horizon contrast
    let envLuma = dot(envCube, vec3<f32>(0.2126, 0.7152, 0.0722));
    envCube = mix(vec3<f32>(envLuma), envCube, 0.58);
    let horizonDip = 1.0 - 0.52 * (1.0 - smoothstep(0.015, 0.085, abs(R.y)));
    let zenithLift = 0.90 + 0.38 * smoothstep(0.10, 0.45, R.y);
    envCube *= horizonDip * zenithLift;
  }
  let rAz = normalize(vec2<f32>(R.x, R.z) + vec2<f32>(0.0001));
  let lAz = normalize(vec2<f32>(L.x, L.z) + vec2<f32>(0.0001));
  let azWrap = 0.80 + 0.36 * max(dot(rAz, lAz), 0.0);
  var rSunSharp = pow(max(dot(R, L), 0.0), mix(92.0, 8.0, roughness)) * (1.0 - roughness * 0.85) * 1.65;
  let rAnisoDir = normalize(vec3<f32>(R.x, R.y * 0.64, R.z));
  var rSunAniso = pow(max(dot(rAnisoDir, L), 0.0), mix(26.0, 4.0, roughness)) * (1.0 - roughness) * 0.52;
  if (m == 18) {
    let sunDamp = select(0.55, 0.30, theme == 2);
    rSunSharp *= sunDamp;
    rSunAniso *= sunDamp;
  } else if (!useShadow && metallic > 0.7) {
    rSunSharp *= 0.95;
  }
  var envSpecCol = envCube * azWrap + (sunCol * 0.36) * (rSunSharp + rSunAniso) * shadow;
  if (isConcourseFloor && R.y > 0.02) {
    // Analytic overhead skylight bays & linear ceiling LED strip specular reflections on polished terrazzo
    let tCeil = (8.4 - wp.y) / max(R.y, 0.045);
    let hitXZ = wp.xz + R.xz * tCeil;
    let underMezz = (1.0 - smoothstep(-16.2, -14.8, wp.z)) * select(0.0, 1.0, wp.y < 1.8);
    let bayPhase = abs(fract((hitXZ.y + 4.0) * 0.125) - 0.5);
    let skyX = smoothstep(-36.5, -34.0, hitXZ.x) * (1.0 - smoothstep(-3.5, -1.8, hitXZ.x));
    let skyBay = skyX * smoothstep(0.06, 0.16, bayPhase) * (1.0 - underMezz);
    let dLedX = min(min(abs(hitXZ.x + 36.0), abs(hitXZ.x + 20.0)), abs(hitXZ.x + 4.0));
    let dLedZ = bayPhase * 8.0;
    let ledStrip = (1.0 - smoothstep(0.95, 1.70, dLedX)) * exp(-dLedZ * dLedZ * 1.40) * (1.0 - underMezz * 0.65);
    let grazingFade = smoothstep(0.02, 0.14, R.y) * (0.55 + 0.45 * (1.0 - ndv));
    envSpecCol += (vec3<f32>(0.95, 1.15, 1.42) * skyBay * 0.75 + vec3<f32>(2.10, 2.00, 1.82) * ledStrip * 1.25) * grazingFade;
  }
  let floorReflGain = select(select(0.92, 0.76, useShadow), 1.18, isConcourseFloor);
  let envSpec = envSpecCol * F * (1.0 - roughness * 0.72) * floorReflGain;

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

  // Crisp sunlit atmospheric perspective (starts at 24m so arena + 260m outer world stay vibrant and clear!)
  if (useShadow) {
    let dist = length(u.camPos.xyz - wp);
    let heightAtten = exp(-max(wp.y, 0.0) * 0.045);
    let fogDens = select(select(0.0046, 0.0014, theme == 1), 0.0040, theme == 2);
    let expFog = 1.0 - exp(-max(dist - 28.0, 0.0) * fogDens);
    let fogCap = select(0.68, 0.44, theme == 1);
    let fogT = clamp(expFog * (0.48 + 0.52 * heightAtten), 0.0, fogCap);
    let sunScatter = pow(max(dot(-V, L), 0.0), 3.2) * 0.36;
    let scatterTint = select(
      select(vec3<f32>(0.36, 0.26, 0.14), vec3<f32>(0.22, 0.26, 0.32), theme == 1),
      vec3<f32>(0.48, 0.25, 0.11),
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
  // Architectural glass (MAT_GLASS = 13) lets sunlight stream through skylights & windows
  if (abs(inp.colMat.w - 13.0) < 0.5) {
    return vec4<f32>(0.0, 0.0, 2.0, 1.0);
  }
  let wp4 = mUni.modelMat * vec4<f32>(inp.pos, 1.0);
  return u.lightViewProj * wp4;
}

fn meshVertexCommon(inp : MeshVSIn) -> VSOut {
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
  out.localNorm = normalize(inp.norm);
  return out;
}

@vertex
fn vs_mesh(inp : MeshVSIn) -> VSOut {
  return meshVertexCommon(inp);
}

@vertex
fn vs_mesh_world(inp : MeshVSIn) -> VSOut {
  var out = meshVertexCommon(inp);
  // Skip MAT_GLASS (13) in opaque pass; rendered transparently in meshGlass pass
  if (abs(inp.colMat.w - 13.0) < 0.5) {
    out.clipPos = vec4<f32>(0.0, 0.0, 2.0, 1.0);
  }
  return out;
}

@vertex
fn vs_mesh_glass(inp : MeshVSIn) -> VSOut {
  var out = meshVertexCommon(inp);
  if (abs(inp.colMat.w - 13.0) >= 0.5) {
    out.clipPos = vec4<f32>(0.0, 0.0, 2.0, 1.0);
  }
  return out;
}

@fragment
fn fs_glass(inp : VSOut) -> @location(0) vec4<f32> {
  let wp = inp.worldPos;
  let V  = normalize(u.camPos.xyz - wp);
  var N  = normalize(inp.worldNorm);
  if (dot(N, V) < 0.0) { N = -N; }
  let L  = normalize(u.sunDir.xyz);
  let theme = i32(u.sunDir.w + 0.5);

  let ndv = clamp(dot(N, V), 0.0, 1.0);
  let fresnel = pow(1.0 - ndv, 2.8);

  let R = reflect(-V, N);
  let skyZenith = select(
    select(vec3<f32>(0.36, 0.52, 0.78), vec3<f32>(0.46, 0.52, 0.58), theme == 1),
    vec3<f32>(0.50, 0.56, 0.68),
    theme == 2
  );
  let skyHoriz = select(
    select(vec3<f32>(0.82, 0.74, 0.60), vec3<f32>(0.78, 0.84, 0.90), theme == 1),
    vec3<f32>(0.84, 0.72, 0.58),
    theme == 2
  );
  let envRefl = mix(skyHoriz * 0.72, skyZenith * 1.15, clamp(R.y * 0.75 + 0.25, 0.0, 1.0));

  let H = normalize(V + L);
  let ndh = max(dot(N, H), 0.0);
  let sunSpec = pow(ndh, 110.0) * 1.65 + pow(ndh, 18.0) * 0.14;
  let sunCol = select(
    select(vec3<f32>(1.18, 1.05, 0.88), vec3<f32>(1.10, 1.08, 1.02), theme == 1),
    vec3<f32>(1.20, 0.98, 0.78),
    theme == 2
  );

  // Architectural glass tint: clear sky-cyan for curtain walls/skylights, dark-tinted for cockpit/vehicle glass
  let glassTint = pow(clamp(inp.color, vec3<f32>(0.03), vec3<f32>(1.0)), vec3<f32>(2.2));
  let isTinted = 1.0 - smoothstep(0.18, 0.45, dot(inp.color, vec3<f32>(0.333)));
  // Subtle architectural diagonal sky-reflection band + micro-seam sheen so even head-on panes read clearly as glass
  let diagBand = smoothstep(0.62, 0.96, sin((wp.x + wp.z) * 0.55 + wp.y * 0.85) * 0.5 + 0.5) * 0.055;
  let paneSeam = 0.0;
  var col = mix(glassTint * mix(0.46, 0.20, isTinted), envRefl * 0.54, mix(0.24, 0.18, isTinted) + 0.28 * fresnel)
          + sunCol * sunSpec + vec3<f32>(diagBand);

  // Atmospheric distance fog matching opaque shadePBR
  let dist = length(u.camPos.xyz - wp);
  let heightAtten = exp(-max(wp.y, 0.0) * 0.045);
  let fogDens = select(select(0.0046, 0.0014, theme == 1), 0.0040, theme == 2);
  let expFog = 1.0 - exp(-max(dist - 28.0, 0.0) * fogDens);
  let fogCap = select(0.68, 0.44, theme == 1);
  let fogT = clamp(expFog * (0.48 + 0.52 * heightAtten), 0.0, fogCap);
  let fogLin = pow(u.fogColor.rgb, vec3<f32>(2.2));
  col = mix(col, fogLin, fogT);

  // Crystal-clear architectural plate glass head-on (~6% clear / ~14% dark-tinted) & crisp non-milky grazing sheen!
  let baseAlpha = mix(0.05, 0.13, isTinted);
  let grazeAlpha = mix(0.14, 0.24, isTinted);
  let alpha = clamp(mix(baseAlpha, grazeAlpha, fresnel) + sunSpec * 0.20 + paneSeam + diagBand * 0.30, 0.04, 0.34);
  return vec4<f32>(col, alpha);
}

// ---- 21-BONE GPU LINEAR BLEND SKINNING PIPELINE (SNPM v2, 48-byte vertices) ----
@group(1) @binding(1) var<storage, read> skinBones : array<mat4x4<f32>>;

struct SkinVSIn {
  @location(0) pos    : vec3<f32>,
  @location(1) norm   : vec3<f32>,
  @location(2) colMat : vec4<f32>,
  @location(3) bIdx   : vec4<u32>,
  @location(4) bWt    : vec4<f32>,
};

fn computeSkinMat(bIdx : vec4<u32>, bWt : vec4<f32>, base : u32) -> mat4x4<f32> {
  let wSum = max(bWt.x + bWt.y + bWt.z + bWt.w, 0.0001);
  let w = bWt / wSum;
  return skinBones[base + bIdx.x] * w.x
       + skinBones[base + bIdx.y] * w.y
       + skinBones[base + bIdx.z] * w.z
       + skinBones[base + bIdx.w] * w.w;
}

@vertex
fn vs_skinned_shadow(inp : SkinVSIn) -> @builtin(position) vec4<f32> {
  let base = u32(max(mUni.modelMat[0].x, 0.0) + 0.5);
  let sm   = computeSkinMat(inp.bIdx, inp.bWt, base);
  let wp4  = sm * vec4<f32>(inp.pos, 1.0);
  return u.lightViewProj * wp4;
}

@vertex
fn vs_skinned(inp : SkinVSIn) -> VSOut {
  var out : VSOut;
  let base = u32(max(mUni.modelMat[0].x, 0.0) + 0.5);
  let sm   = computeSkinMat(inp.bIdx, inp.bWt, base);
  let wp4  = sm * vec4<f32>(inp.pos, 1.0);
  let wnRaw = (sm * vec4<f32>(inp.norm, 0.0)).xyz;
  let wn   = normalize(wnRaw + vec3<f32>(0.0, 0.00001, 0.0));
  let fl   = clamp(mUni.tintFlash.w, 0.0, 1.0);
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
  out.localNorm = normalize(inp.norm);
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

  // Mode 1 (alpha > 1.5, muzzle flash), Mode 3 (1.05 < alpha <= 1.5, sunlit dust motes) & Mode 2 (alpha < 0.0, puffs): square billboard
  // Mode 0 (0.0 < alpha <= 1.05, ambient desert haze / flare smoke): horizontal elongated ribbon (1.45 x 0.62)
  let isSquare = (inp.wAlphaCol.x > 1.05) || (inp.wAlphaCol.x < 0.0);
  let sx = select(sc * 1.45, sc, isSquare);
  let sy = select(sc * 0.62, sc, isSquare);
  let wp = center + right * (q.x * sx) + up * (q.y * sy);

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

  // Mode 1: Asymmetric 3-Prong A2 Birdcage Gas-Jet Flash / Directional Sniper Scope Glint (alpha > 1.5)
  if (inp.alpha > 1.5) {
    let fxInt = clamp(inp.alpha - 2.0, 0.0, 1.0);
    let r = sqrt(r2);
    let isGlint = (inp.color.b > 0.85);
    if (isGlint) {
      // Crisp cold-white sniper lens glint star
      let ax = exp(-abs(inp.uv.y) * 28.0) * (1.0 - r);
      let ay = exp(-abs(inp.uv.x) * 28.0) * (1.0 - r);
      let coreG = exp(-r2 * 38.0);
      let colG = vec3<f32>(4.2, 4.6, 5.4);
      let aG = clamp((coreG + (ax + ay) * 0.75) * fxInt, 0.0, 0.96);
      if (aG < 0.005) { discard; }
      return vec4<f32>(colG, aG);
    }
    let jit = fract(u.camPos.w * 29.7) * 6.28318;
    let ang = atan2(inp.uv.y, inp.uv.x) + jit;
    // Asymmetric 3-prong gas jets escaping A2 flash hider ports (open center preserves ADS sightline!)
    let jet3 = pow(max(cos(ang * 3.0), 0.0), 5.0);
    let jet2 = pow(max(cos(ang * 2.0 + 1.15), 0.0), 7.0) * 0.65;
    let jets = max(jet3, jet2);
    let jetLen = 0.22 + 0.76 * jets;
    let flame = pow(max(1.0 - r / jetLen, 0.0), 2.2) * (0.28 + 0.72 * jets);
    // Open-center HDR muzzle flash crown (vivid 6.2x gas-jet petals, translucent center preserves ADS EOTech!)
    let openRing = smoothstep(0.06, 0.22, r) * exp(-abs(r - 0.24) * 10.5);
    let crownSpark = exp(-r2 * 64.0) * 0.42 + openRing * 0.88;
    let softGlow = pow(1.0 - r2, 4.2) * 0.20;
    let baseCol = pow(max(inp.color, vec3<f32>(0.02)), vec3<f32>(2.0));
    let colLin = mix(baseCol * 2.8, vec3<f32>(6.2, 3.8, 1.4), clamp(crownSpark * 1.15 + jets * 0.65, 0.0, 1.0));
    let finalAlpha = clamp((crownSpark + flame * 0.84 + softGlow) * fxInt, 0.0, 0.88);
    if (finalAlpha < 0.005) {
      discard;
    }
    return vec4<f32>(colLin, finalAlpha);
  }

  // Mode 3: Crisp Sunlit Airborne Desert Dust Motes (1.05 < alpha <= 1.5, circular, forward-scatter glint)
  if (inp.alpha > 1.05 && inp.alpha <= 1.5) {
    let opM = clamp((inp.alpha - 1.05) * 2.5, 0.0, 1.0);
    let distM = length(u.camPos.xyz - inp.worldPos);
    let nearM = smoothstep(0.65, 1.6, distM);
    let farM  = 1.0 - smoothstep(10.0, 18.0, distM);
    let coreM = exp(-r2 * 4.5) * (1.0 - r2);
    let L = normalize(u.sunDir.xyz);
    let V = normalize(inp.worldPos - u.camPos.xyz);
    let fwdScat = 1.15 + pow(max(dot(V, L), 0.0), 4.0) * 1.45;
    let colLin = pow(max(inp.color, vec3<f32>(0.01)), vec3<f32>(2.2)) * fwdScat;
    let aM = clamp(opM * coreM * nearM * farM * 0.72, 0.0, 0.65);
    if (aM < 0.004) {
      discard;
    }
    return vec4<f32>(colLin, aM);
  }

  // Mode 2: Soft Volumetric Blood Mist / Gunsmoke / Concrete Dust Impact Puff (alpha < 0.0, skips nearFade)
  if (inp.alpha < 0.0) {
    let op = clamp(-inp.alpha, 0.0, 1.0);
    let dist = length(u.camPos.xyz - inp.worldPos);
    let farFade = 1.0 - smoothstep(52.0, 96.0, dist);
    let n = fbm2_fast(inp.uv * 2.4 + vec2<f32>(inp.worldPos.x * 1.7 + inp.worldPos.z * 1.1, inp.worldPos.y * 1.9));
    let cloud = pow(1.0 - r2, 1.75) * smoothstep(0.18, 0.88, n + (1.0 - r2) * 0.45);
    let colLin = pow(max(inp.color, vec3<f32>(0.01)), vec3<f32>(2.2)) * (0.85 + 0.25 * n);
    let finalAlpha = clamp(op * cloud * 1.45 * farFade, 0.0, 0.82);
    if (finalAlpha < 0.004) {
      discard;
    }
    return vec4<f32>(colLin, finalAlpha);
  }

  // Mode 0: Ambient Desert Haze / Oil Yard Flare Smoke Wisps (unchanged)
  let radial = pow(1.0 - r2, 2.2);
  let tSec = u.camPos.w;
  let wispNoise = 0.62 + 0.38 * fbm2_fast(inp.uv * 1.85 + vec2<f32>(tSec * 0.16, inp.worldPos.x * 0.12));

  let dist = length(u.camPos.xyz - inp.worldPos);
  let nearFade = smoothstep(1.8, 5.8, dist);
  let farFade  = 1.0 - smoothstep(55.0, 125.0, dist);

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

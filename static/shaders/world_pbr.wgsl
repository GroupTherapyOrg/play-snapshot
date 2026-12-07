// world_pbr.wgsl - WebGPU Linear HDR 10-Layer Tri-Planar PBR, Shadow Map,
// Golden-Ochre MW2 Desert Skybox, Indexed .snapmesh, and Soft Dust Wisps.

struct Uniforms {
  viewProj      : mat4x4<f32>,
  invViewProj   : mat4x4<f32>,
  lightViewProj : mat4x4<f32>,
  camPos        : vec4<f32>,  // xyz = eye, w = timeSec
  sunDir        : vec4<f32>,  // xyz = normalized sun dir, w = shadowBias
  fogColor      : vec4<f32>,  // rgb = fog/horizon color, w = 1.0
  muzzleLight   : vec4<f32>,  // xyz = muzzle world pos, w = intensity
};

@group(0) @binding(0) var<uniform> u : Uniforms;
@group(0) @binding(1) var shadowMap : texture_depth_2d;
@group(0) @binding(2) var shadowSamp : sampler_comparison;
@group(0) @binding(3) var texAlb : texture_2d_array<f32>;
@group(0) @binding(4) var texNrm : texture_2d_array<f32>;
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
  @location(0) worldPos : vec3<f32>,
  @location(1) worldNorm: vec3<f32>,
  @location(2) color    : vec3<f32>,
  @location(3) matId    : f32,
  @location(4) localPos : vec3<f32>,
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

// ---- PASS 1: 2048x2048 DIRECTIONAL SUN SHADOW MAP ----
@vertex
fn vs_shadow(inp : VSIn) -> @builtin(position) vec4<f32> {
  let xf = instTransform(inp.pos, inp.norm, inp.iPosYaw, inp.iSclPit);
  return u.lightViewProj * vec4<f32>(xf[0], 1.0);
}

// ---- NOISE HELPERS ----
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

fn fbm2(p_in : vec2<f32>) -> f32 {
  var p = p_in;
  var v = 0.0;
  var a = 0.5;
  for (var i = 0; i < 4; i++) {
    v += a * vnoise2(p);
    p = p * 2.03 + vec2<f32>(17.3, 9.1);
    a *= 0.5;
  }
  return v;
}

// ---- PASS 2A: GOLDEN-OCHRE DUSTY MW2 DESERT SKYBOX + SUN CORONA + HEAT HAZE ----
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
  let tSec = u.camPos.w;

  // Golden-ochre dusty desert atmosphere: warm sand-gold horizon -> pale dusty desert sky-blue zenith
  let zenith   = vec3<f32>(0.18, 0.34, 0.54);
  let upperSky = vec3<f32>(0.42, 0.50, 0.54);
  let midOchre = vec3<f32>(0.72, 0.60, 0.44);
  let horizon  = vec3<f32>(0.94, 0.74, 0.48);
  let ground   = vec3<f32>(0.46, 0.34, 0.21);

  let upPos = max(up, 0.0);
  var col = mix(horizon, midOchre, smoothstep(0.0, 0.14, upPos));
  col = mix(col, upperSky, smoothstep(0.11, 0.34, upPos));
  col = mix(col, zenith, smoothstep(0.28, 0.86, upPos));
  if (up < 0.0) {
    col = mix(horizon, ground, smoothstep(0.0, -0.24, up));
  }

  // Subtle shimmering desert heat-haze veil near the mesa horizon
  let hazeBand = exp(-abs(dir.y - 0.015) * 14.0);
  let hdir = normalize(vec2<f32>(dir.x, dir.z) + vec2<f32>(0.0001));
  let hazeNoise = fbm2(hdir * 5.0 + vec2<f32>(tSec * 0.04, -tSec * 0.015));
  let hazeTint = vec3<f32>(0.92, 0.72, 0.46);
  col = mix(col, hazeTint * (0.92 + 0.16 * hazeNoise), hazeBand * 0.32);

  // Soft wispy high-altitude desert cirrus streaks
  if (dir.y > 0.04) {
    let cuv = dir.xz / (dir.y + 0.18) * 1.05 + vec2<f32>(tSec * 0.0055, -tSec * 0.0018);
    let streak = fbm2(vec2<f32>(cuv.x * 2.4, cuv.y * 0.95));
    let detail = fbm2(cuv * 3.1 + vec2<f32>(4.2, 1.7));
    let cl = smoothstep(0.46, 0.80, streak * 0.68 + detail * 0.32);
    let cFade = smoothstep(0.04, 0.22, dir.y) * (1.0 - smoothstep(0.54, 0.94, dir.y));
    let sunBack = pow(max(dot(dir, L), 0.0), 3.0);
    let cloudCol = mix(vec3<f32>(0.78, 0.69, 0.56), vec3<f32>(1.55, 1.28, 0.92), sunBack);
    col = mix(col, cloudCol, cl * cFade * 0.42);
  }

  // Golden sun disk + wide warm dusty Mie scattering corona
  let sunCos = max(dot(dir, L), 0.0);
  let wideVeil = pow(sunCos, 3.0) * 0.24;
  let corona   = pow(sunCos, 24.0) * 0.72 + pow(sunCos, 96.0) * 0.85;
  let disk     = smoothstep(0.9986, 0.99955, sunCos) * 4.4;
  col += vec3<f32>(1.05, 0.76, 0.42) * wideVeil
       + vec3<f32>(1.28, 0.96, 0.58) * corona
       + vec3<f32>(1.90, 1.58, 1.12) * disk;

  // Far hazy desert mesas blending into the 230m sculpted exterior dunes
  let m1 = fbm2(hdir * 2.8 + vec2<f32>(4.0, 1.2));
  let m2 = fbm2(hdir * 6.2 + vec2<f32>(9.1, 2.6));
  let mesaH = 0.018 + clamp(m1 - 0.35, 0.0, 0.44) * 0.16 + clamp(m2 - 0.48, 0.0, 0.25) * 0.05;
  if (dir.y < mesaH && dir.y > -0.15) {
    let ridge = smoothstep(mesaH, mesaH - 0.007, dir.y);
    let mesaTop = vec3<f32>(0.76, 0.60, 0.42);
    let mesaBase = vec3<f32>(0.54, 0.42, 0.29);
    let mesaCol = mix(mesaTop, mesaBase, smoothstep(mesaH, -0.02, dir.y));
    col = mix(col, mesaCol, ridge * 0.74);
  }

  return vec4<f32>(col, 1.0);
}

// ---- PASS 2B / 2C: 10-LAYER TRI-PLANAR PBR + 16-TAP VOGEL SHADOWS ----
@vertex
fn vs_main(inp : VSIn) -> VSOut {
  var out : VSOut;
  let xf = instTransform(inp.pos, inp.norm, inp.iPosYaw, inp.iSclPit);
  out.clipPos = u.viewProj * vec4<f32>(xf[0], 1.0);
  out.worldPos = xf[0];
  out.worldNorm = xf[1];
  out.color = inp.iColMat.rgb;
  out.matId = inp.iColMat.w;
  out.localPos = inp.pos;
  return out;
}

fn ign(p : vec2<f32>) -> f32 {
  return fract(52.9829189 * fract(dot(p, vec2<f32>(0.06711056, 0.00583715))));
}

fn sampleShadowVogel(wp : vec3<f32>, N : vec3<f32>, ndl : f32, fragXY : vec2<f32>) -> f32 {
  let normalOff = N * (0.010 + (1.0 - ndl) * 0.016);
  let lp = u.lightViewProj * vec4<f32>(wp + normalOff, 1.0);
  let ndc = lp.xyz / lp.w;
  let uv = vec2<f32>(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
  let z = ndc.z;

  // Smooth fade near shadow frustum edges so inner shadows blend cleanly into 230m dunes
  let edgeX = smoothstep(0.005, 0.065, uv.x) * smoothstep(0.005, 0.065, 1.0 - uv.x);
  let edgeY = smoothstep(0.005, 0.065, uv.y) * smoothstep(0.005, 0.065, 1.0 - uv.y);
  let edgeZ = select(0.0, 1.0, z >= 0.0 && z <= 1.0);
  let fade  = edgeX * edgeY * edgeZ;

  let texel = 1.0 / 2048.0;
  let rotAng = ign(fragXY) * 6.2831853;
  let radius = 1.85 * texel;
  let bias = max(0.00020, u.sunDir.w * 0.45);
  var vis = 0.0;
  for (var i = 0; i < 16; i++) {
    let fi = f32(i);
    let r = sqrt((fi + 0.5) / 16.0) * radius;
    let th = fi * 2.3999632 + rotAng;
    let off = vec2<f32>(cos(th), sin(th)) * r;
    vis += textureSampleCompareLevel(
      shadowMap,
      shadowSamp,
      clamp(uv + off, vec2<f32>(0.0), vec2<f32>(1.0)),
      z - bias
    );
  }
  return mix(1.0, vis * 0.0625, fade);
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
  var bw = pow(abs(N), vec3<f32>(5.0));
  bw = bw / (bw.x + bw.y + bw.z + 0.0001);

  let uvX = p.zy * scale; let dxX = dp_dx.zy * scale; let dyX = dp_dy.zy * scale;
  let uvY = p.xz * scale; let dxY = dp_dx.xz * scale; let dyY = dp_dy.xz * scale;
  let uvZ = p.xy * scale; let dxZ = dp_dx.xy * scale; let dyZ = dp_dy.xy * scale;

  let aX = textureSampleGrad(texAlb, pbrSamp, uvX, layer, dxX, dyX);
  let aY = textureSampleGrad(texAlb, pbrSamp, uvY, layer, dxY, dyY);
  let aZ = textureSampleGrad(texAlb, pbrSamp, uvZ, layer, dxZ, dyZ);

  let nX = textureSampleGrad(texNrm, pbrSamp, uvX, layer, dxX, dyX);
  let nY = textureSampleGrad(texNrm, pbrSamp, uvY, layer, dxY, dyY);
  let nZ = textureSampleGrad(texNrm, pbrSamp, uvZ, layer, dxZ, dyZ);

  let alb = aX * bw.x + aY * bw.y + aZ * bw.z;
  let rm  = nX.zw * bw.x + nY.zw * bw.y + nZ.zw * bw.z;

  // Whiteout tangent-to-world normal blending across all 3 tri-planar axes
  let tX = (nX.xy * 2.0 - 1.0) * normStrength;
  let tY = (nY.xy * 2.0 - 1.0) * normStrength;
  let tZ = (nZ.xy * 2.0 - 1.0) * normStrength;

  let wNX = vec3<f32>(N.x, N.y + tX.y, N.z + tX.x);
  let wNY = vec3<f32>(N.x + tY.x, N.y, N.z + tY.y);
  let wNZ = vec3<f32>(N.x + tZ.x, N.y + tZ.y, N.z);
  let blendedN = normalize(wNX * bw.x + wNY * bw.y + wNZ * bw.z);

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

  // Emissive material (tracers, muzzle flash, red-dot optic, nav strobes)
  if (inp.matId >= 19.5) {
    return vec4<f32>(pow(max(inp.color, vec3<f32>(0.0)), vec3<f32>(1.8)) * 2.8, 1.0);
  }

  let Ngeom = normalize(inp.worldNorm);
  let L = normalize(u.sunDir.xyz);
  let V = normalize(u.camPos.xyz - wp);
  let m = i32(inp.matId + 0.5);

  // Convert vertex sRGB color (includes Blender BVH baked contact AO) to linear space
  let vLin = pow(max(inp.color, vec3<f32>(0.001)), vec3<f32>(2.2));

  // Map SnapSim/Blender material ID -> 10-layer 512x512 PBR texture array (layers 0..9)
  var layer = 1;
  var uvScale = 0.45;
  var normStr = 0.72;
  var useLocal = false;
  if (m == 1) { layer = 0; uvScale = 0.30; normStr = 0.85; }
  else if (m == 2) { layer = 1; uvScale = 0.38; normStr = 0.78; }
  else if (m == 3 || m == 6 || m == 8) { layer = 2; uvScale = 0.48; normStr = 0.75; }
  else if (m == 4) { layer = 3; uvScale = 0.72; normStr = 0.58; }
  else if (m == 5) { layer = 4; uvScale = 0.55; normStr = 0.75; }
  else if (m == 10) { layer = 5; uvScale = 2.60; normStr = 0.55; useLocal = true; }
  else if (m == 11) { layer = 6; uvScale = 2.80; normStr = 0.78; useLocal = true; }
  else if (m == 12 || m == 13) { layer = 7; uvScale = 2.20; normStr = 0.30; useLocal = true; }
  else if (m == 14) { layer = 8; uvScale = 0.68; normStr = 0.72; }
  else if (m == 15) { layer = 9; uvScale = 0.55; normStr = 0.65; }

  let sampleP  = select(wp, lp, useLocal);
  let sampleDx = select(dwp_dx, dlp_dx, useLocal);
  let sampleDy = select(dwp_dy, dlp_dy, useLocal);
  let pbr = sampleTriplanarPBR(sampleP, sampleDx, sampleDy, Ngeom, layer, uvScale, normStr);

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
    let macroSand = fbm2(wp.xz * 0.085 + vec2<f32>(1.3, 4.7));
    base *= (0.85 + 0.30 * macroSand);
    roughness = clamp(roughness * 0.96, 0.68, 0.96);
    metallic = 0.0;
  } else if (m == 2) {
    let dustTop = smoothstep(0.68, 0.96, Ngeom.y) * 0.22;
    base = mix(base, vec3<f32>(0.44, 0.34, 0.22), dustTop);
    metallic = 0.0;
  } else if (m == 3 || m == 6 || m == 8) {
    let rustPatch = smoothstep(0.50, 0.76, fbm2(wp.xz * 0.45 + vec2<f32>(wp.y * 0.7, 2.1)));
    base = mix(base, vec3<f32>(0.24, 0.085, 0.035), rustPatch * 0.45);
    roughness = mix(0.46, 0.86, rustPatch);
    metallic = mix(0.48, 0.14, rustPatch);
  } else if (m == 10) {
    base = vLin * (0.68 + 0.75 * texLin);
    metallic = 0.82;
    roughness = clamp(roughness * 0.72, 0.18, 0.42);
  } else if (m == 11) {
    base = vLin * (0.72 + 0.68 * texLin);
    metallic = 0.02;
    roughness = clamp(0.76 + (roughness - 0.5) * 0.3, 0.65, 0.94);
  } else if (m == 12) {
    metallic = 0.94;
    roughness = 0.20;
  } else if (m == 13) {
    base = vec3<f32>(0.015, 0.024, 0.032);
    metallic = 0.12;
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
    let rustDrum = smoothstep(0.48, 0.78, fbm2(wp.xz * 0.62 + vec2<f32>(wp.y * 1.1, 3.7)));
    base = mix(base, vec3<f32>(0.22, 0.08, 0.03), rustDrum * 0.38);
    roughness = mix(0.36, 0.78, rustDrum);
    metallic = mix(0.52, 0.22, rustDrum);
  }

  let H = normalize(L + V);
  let ndl = max(dot(N, L), 0.0);
  let ndv = max(dot(N, V), 0.001);
  let ndh = max(dot(N, H), 0.0);
  let hdv = max(dot(H, V), 0.0);

  // Cook-Torrance GGX PBR BRDF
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

  // Warm sunlit desert direct radiance in linear HDR
  let sunCol = vec3<f32>(3.85, 3.25, 2.48);
  let direct = (kD * base / 3.14159265 + spec) * sunCol * ndl * shadow;

  // Multi-bounce Desert Hemisphere IBL (dusty sky dome + warm ochre sand bounce)
  let hemi = N.y * 0.5 + 0.5;
  let skyCol  = vec3<f32>(0.36, 0.48, 0.64);
  let sandCol = vec3<f32>(0.52, 0.36, 0.21);
  let envDiff = mix(sandCol, skyCol, hemi) * 0.58 * (1.0 - metallic * 0.72);
  let R = reflect(-V, N);
  let rHemi = smoothstep(-0.25, 0.55, R.y);
  let rSun = pow(max(dot(R, L), 0.0), mix(42.0, 4.0, roughness)) * (1.0 - roughness) * 1.4;
  let envSpecCol = mix(sandCol * 0.85, skyCol * 1.42, rHemi) + vec3<f32>(1.25, 0.98, 0.68) * rSun * shadow;
  let envSpec = envSpecCol * F * (1.0 - roughness * 0.75) * 0.72;

  // Subtle texture micro-AO only (true BVH contact AO is baked directly in Blender vertex colors)
  let microAO = mix(0.74, 1.04, pbr.microAO);
  let rim = pow(1.0 - ndv, 3.2) * (0.28 + 0.72 * max(dot(Ngeom, L), 0.0)) * select(0.14, 0.06, useShadow && m < 10);
  var col = (base * envDiff + envSpec) * microAO + direct + vec3<f32>(0.98, 0.82, 0.58) * rim * (0.35 + 0.65 * shadow);

  // Dynamic Muzzle Flash Point Light
  if (u.muzzleLight.w > 0.01) {
    let mVec = u.muzzleLight.xyz - wp;
    let mDist = length(mVec);
    let mAtten = u.muzzleLight.w / (1.0 + mDist * mDist * 0.38);
    let mNdl = max(dot(N, mVec / max(mDist, 0.001)), 0.0);
    col += (kD * base + F * 0.55) * vec3<f32>(3.8, 2.0, 0.65) * mNdl * mAtten;
  }

  // Height-aware golden-ochre desert atmospheric perspective matching 230m exterior mesas
  if (useShadow) {
    let dist = length(u.camPos.xyz - wp);
    let heightAtten = exp(-max(wp.y, 0.0) * 0.042);
    let fogT = clamp((dist - 20.0) / 108.0, 0.0, 0.68) * (0.48 + 0.52 * heightAtten);
    let sunScatter = pow(max(dot(-V, L), 0.0), 3.5) * 0.34;
    let fogLin = pow(u.fogColor.rgb, vec3<f32>(2.2)) + vec3<f32>(0.42, 0.28, 0.13) * sunScatter;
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
  out.color     = mix(inp.colMat.rgb, vec3<f32>(1.0, 0.92, 0.82), fl);
  out.matId     = select(inp.colMat.w, 20.0, fl > 0.5);
  out.localPos  = inp.pos;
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
  let wispNoise = 0.62 + 0.38 * fbm2(inp.uv * 1.85 + vec2<f32>(tSec * 0.16, inp.worldPos.x * 0.12));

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

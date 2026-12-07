// post_bloom.wgsl - Multi-Pass 4-Level Dual-Kawase HDR Bloom Pyramid,
// Edge-Gated Gentle Unsharp Mask (0.09), ACES Filmic Tone Map, Linear->sRGB,
// and FXAA 3.11 Edge Anti-Aliasing.

@group(0) @binding(0) var srcTex   : texture_2d<f32>;
@group(0) @binding(1) var postSamp : sampler;
@group(0) @binding(2) var bloomTex : texture_2d<f32>;

struct PostOut {
  @builtin(position) pos : vec4<f32>,
  @location(0) uv : vec2<f32>,
};

@vertex
fn vs_post(@builtin(vertex_index) vid : u32) -> PostOut {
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

fn lumaHDR(c : vec3<f32>) -> f32 {
  return dot(max(c, vec3<f32>(0.0)), vec3<f32>(0.2126, 0.7152, 0.0722));
}

fn lumaSRGB(c : vec3<f32>) -> f32 {
  return dot(c, vec3<f32>(0.299, 0.587, 0.114));
}

fn bloomPrefilterTap(c : vec3<f32>) -> vec3<f32> {
  let clean = min(max(c, vec3<f32>(0.0)), vec3<f32>(12.0));
  let lum = lumaHDR(clean);
  let knee = smoothstep(0.95, 1.95, lum);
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
  var col = max(hdr, vec3<f32>(0.0)) * 1.06;
  col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
  return pow(clamp(col, vec3<f32>(0.0), vec3<f32>(1.0)), vec3<f32>(1.0 / 2.2));
}

fn sampleTonemappedWithBloom(uv : vec2<f32>, bloomScale : f32) -> vec3<f32> {
  let hdr = textureSampleLevel(srcTex, postSamp, uv, 0.0).rgb;
  let blm = textureSampleLevel(bloomTex, postSamp, uv, 0.0).rgb;
  return tonemapACES(hdr + blm * bloomScale);
}

// ---- FINAL COMBINE: PYRAMID BLOOM + EDGE-GATED UNSHARP (0.09) + FXAA 3.11 + ACES ----
@fragment
fn fs_post_combine(inp : PostOut) -> @location(0) vec4<f32> {
  let dims = vec2<f32>(textureDimensions(srcTex));
  let px = 1.0 / max(dims, vec2<f32>(1.0));
  let uv = inp.uv;
  let bloomAmt = 0.28;

  // Sample 3x3 perceptual neighborhood in tone-mapped sRGB space for FXAA 3.11 + edge gating
  let rgbM  = sampleTonemappedWithBloom(uv, bloomAmt);
  let rgbN  = sampleTonemappedWithBloom(uv + vec2<f32>( 0.0,  -px.y), bloomAmt);
  let rgbS  = sampleTonemappedWithBloom(uv + vec2<f32>( 0.0,   px.y), bloomAmt);
  let rgbW  = sampleTonemappedWithBloom(uv + vec2<f32>(-px.x,  0.0), bloomAmt);
  let rgbE  = sampleTonemappedWithBloom(uv + vec2<f32>( px.x,  0.0), bloomAmt);

  let lumaM = lumaSRGB(rgbM);
  let lumaN = lumaSRGB(rgbN);
  let lumaS = lumaSRGB(rgbS);
  let lumaW = lumaSRGB(rgbW);
  let lumaE = lumaSRGB(rgbE);

  let lumaMin = min(lumaM, min(min(lumaN, lumaS), min(lumaW, lumaE)));
  let lumaMax = max(lumaM, max(max(lumaN, lumaS), max(lumaW, lumaE)));
  let lumaRange = lumaMax - lumaMin;

  // Edge-gated gentle unsharp mask (0.09): suppressed to 0 on high-contrast silhouette edges
  let blur4 = (rgbN + rgbS + rgbW + rgbE) * 0.25;
  let sharpGate = 1.0 - smoothstep(0.08, 0.26, lumaRange);
  let sharpenedM = clamp(rgbM + (rgbM - blur4) * (0.09 * sharpGate), vec3<f32>(0.0), vec3<f32>(1.0));

  var finalCol = sharpenedM;

  // FXAA 3.11 edge detection & tangent search (skip low-contrast flat regions)
  if (lumaRange >= max(0.0312, lumaMax * 0.125)) {
    let lumaNW = lumaSRGB(sampleTonemappedWithBloom(uv + vec2<f32>(-px.x, -px.y), bloomAmt));
    let lumaNE = lumaSRGB(sampleTonemappedWithBloom(uv + vec2<f32>( px.x, -px.y), bloomAmt));
    let lumaSW = lumaSRGB(sampleTonemappedWithBloom(uv + vec2<f32>(-px.x,  px.y), bloomAmt));
    let lumaSE = lumaSRGB(sampleTonemappedWithBloom(uv + vec2<f32>( px.x,  px.y), bloomAmt));

    let lumaNS = lumaN + lumaS;
    let lumaWE = lumaW + lumaE;
    let lumaNWSW = lumaNW + lumaSW;
    let lumaNENE = lumaNE + lumaNW;
    let lumaSESE = lumaSE + lumaNE;
    let lumaSWSW = lumaSW + lumaSE;

    let edgeHorz = abs(lumaNWSW - 2.0 * lumaW) + abs(lumaNS - 2.0 * lumaM) * 2.0 + abs(lumaSESE - 2.0 * lumaE);
    let edgeVert = abs(lumaNENE - 2.0 * lumaN) + abs(lumaWE - 2.0 * lumaM) * 2.0 + abs(lumaSWSW - 2.0 * lumaS);
    let isHorz = edgeHorz >= edgeVert;

    let luma1 = select(lumaW, lumaN, isHorz);
    let luma2 = select(lumaE, lumaS, isHorz);
    let grad1 = abs(luma1 - lumaM);
    let grad2 = abs(luma2 - lumaM);
    let is1Steepest = grad1 >= grad2;
    let gradScaled = 0.25 * max(grad1, grad2);

    var stepLen = select(px.x, px.y, isHorz);
    var lumaLocalAvg = 0.0;
    if (is1Steepest) {
      stepLen = -stepLen;
      lumaLocalAvg = 0.5 * (luma1 + lumaM);
    } else {
      lumaLocalAvg = 0.5 * (luma2 + lumaM);
    }

    var curUV = uv;
    if (isHorz) {
      curUV.y += stepLen * 0.5;
    } else {
      curUV.x += stepLen * 0.5;
    }

    let edgeStep = select(vec2<f32>(0.0, px.y), vec2<f32>(px.x, 0.0), isHorz);
    var uv1 = curUV - edgeStep;
    var uv2 = curUV + edgeStep;
    var lumaEnd1 = lumaSRGB(sampleTonemappedWithBloom(uv1, bloomAmt)) - lumaLocalAvg;
    var lumaEnd2 = lumaSRGB(sampleTonemappedWithBloom(uv2, bloomAmt)) - lumaLocalAvg;
    var reached1 = abs(lumaEnd1) >= gradScaled;
    var reached2 = abs(lumaEnd2) >= gradScaled;
    var reachedBoth = reached1 && reached2;

    if (!reached1) { uv1 -= edgeStep; }
    if (!reached2) { uv2 += edgeStep; }

    var steps = array<f32, 5>(1.5, 2.0, 2.0, 4.0, 8.0);
    if (!reachedBoth) {
      for (var i = 0; i < 5; i++) {
        if (!reached1) {
          lumaEnd1 = lumaSRGB(sampleTonemappedWithBloom(uv1, bloomAmt)) - lumaLocalAvg;
          reached1 = abs(lumaEnd1) >= gradScaled;
        }
        if (!reached2) {
          lumaEnd2 = lumaSRGB(sampleTonemappedWithBloom(uv2, bloomAmt)) - lumaLocalAvg;
          reached2 = abs(lumaEnd2) >= gradScaled;
        }
        reachedBoth = reached1 && reached2;
        if (reachedBoth) { break; }
        if (!reached1) { uv1 -= edgeStep * steps[i]; }
        if (!reached2) { uv2 += edgeStep * steps[i]; }
      }
    }

    let dist1 = select(uv.y - uv1.y, uv.x - uv1.x, isHorz);
    let dist2 = select(uv2.y - uv.y, uv2.x - uv.x, isHorz);
    let isDir1 = dist1 < dist2;
    let distFinal = min(dist1, dist2);
    let edgeLen = max(dist1 + dist2, 0.0001);
    let pixelOffset = -distFinal / edgeLen + 0.5;

    let isLumaMSmaller = lumaM < lumaLocalAvg;
    let endLuma = select(lumaEnd2, lumaEnd1, isDir1);
    let correctVar = (endLuma < 0.0) != isLumaMSmaller;
    var finalOff = select(0.0, pixelOffset, correctVar);

    // Sub-pixel aliasing blend (0.75 strength)
    let lumaAvg = (1.0 / 12.0) * (2.0 * (lumaNS + lumaWE) + lumaNWSW + lumaSESE);
    let sub1 = clamp(abs(lumaAvg - lumaM) / lumaRange, 0.0, 1.0);
    let sub2 = (-2.0 * sub1 + 3.0) * sub1 * sub1;
    let subOff = sub2 * sub2 * 0.75;
    finalOff = max(finalOff, subOff);

    var aaUV = uv;
    if (isHorz) {
      aaUV.y += finalOff * stepLen;
    } else {
      aaUV.x += finalOff * stepLen;
    }
    finalCol = sampleTonemappedWithBloom(aaUV, bloomAmt);
  }

  // Subtle cinema optical vignette
  let vc = uv * 2.0 - 1.0;
  let vig = clamp(1.0 - dot(vc, vc) * 0.095, 0.82, 1.0);
  finalCol *= vig;

  return vec4<f32>(clamp(finalCol, vec3<f32>(0.0), vec3<f32>(1.0)), 1.0);
}

// ---- SINGLE-PASS FALLBACK ENTRY POINT (2-BINDING COMPATIBLE) ----
@fragment
fn fs_post(inp : PostOut) -> @location(0) vec4<f32> {
  let dims = vec2<f32>(textureDimensions(srcTex));
  let px = 1.0 / max(dims, vec2<f32>(1.0));
  let uv = inp.uv;

  let cM = tonemapACES(textureSampleLevel(srcTex, postSamp, uv, 0.0).rgb);
  let cN = tonemapACES(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(0.0, -px.y), 0.0).rgb);
  let cS = tonemapACES(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(0.0,  px.y), 0.0).rgb);
  let cW = tonemapACES(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>(-px.x, 0.0), 0.0).rgb);
  let cE = tonemapACES(textureSampleLevel(srcTex, postSamp, uv + vec2<f32>( px.x, 0.0), 0.0).rgb);

  let lMax = max(lumaSRGB(cM), max(max(lumaSRGB(cN), lumaSRGB(cS)), max(lumaSRGB(cW), lumaSRGB(cE))));
  let lMin = min(lumaSRGB(cM), min(min(lumaSRGB(cN), lumaSRGB(cS)), min(lumaSRGB(cW), lumaSRGB(cE))));
  let gate = 1.0 - smoothstep(0.08, 0.26, lMax - lMin);
  var col = clamp(cM + (cM - (cN + cS + cW + cE) * 0.25) * (0.09 * gate), vec3<f32>(0.0), vec3<f32>(1.0));

  let vc = uv * 2.0 - 1.0;
  col *= clamp(1.0 - dot(vc, vc) * 0.095, 0.82, 1.0);
  return vec4<f32>(col, 1.0);
}

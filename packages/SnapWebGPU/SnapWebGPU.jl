# SnapWebGPU.jl - Owned WebGPU (WGSL) + WebGL2 Fallback + Gamepad + WebAudio HostExtension
# Bridges compiled Julia WasmGC SnapSim <-> browser WebGPU 3D renderer, input & HUD.

function _snap_phase2_exprs(analysis, _sig_idx, _island_mod)
    if !occursin("data-snap-arena", analysis.html)
        return (Expr[], Expr[])
    end

    p2 = Expr[
        quote
            # Zero-JSON typed host imports for map, frame telemetry, bots & tracers
            @noinline _sh_push_brush(
                idx::Int32,
                cx::Float64, cy::Float64, cz::Float64,
                hx::Float64, hy::Float64, hz::Float64,
                mat::Int32,
            )::Cvoid = ccall(
                (:push_brush, "snap_host"),
                Cvoid,
                (Int32, Float64, Float64, Float64, Float64, Float64, Float64, Int32),
                idx, cx, cy, cz, hx, hy, hz, mat,
            )

            @noinline _sh_set_frame(
                mode::Int32,
                px::Float64, py::Float64, pz::Float64,
                yaw::Float64, pitch::Float64, eye_h::Float64,
                weapon::Int32, ads::Float64, recoil_p::Float64, recoil_k::Float64,
                bob::Float64, sprinting::Int32, muzzle::Float64,
                hp::Float64, hurt::Float64, hurt_dir::Float64, respawn_t::Float64,
            )::Cvoid = ccall(
                (:set_frame, "snap_host"),
                Cvoid,
                (Int32, Float64, Float64, Float64, Float64, Float64, Float64, Int32, Float64, Float64, Float64, Float64, Int32, Float64, Float64, Float64, Float64, Float64),
                mode, px, py, pz, yaw, pitch, eye_h, weapon, ads, recoil_p, recoil_k, bob, sprinting, muzzle, hp, hurt, hurt_dir, respawn_t,
            )

            @noinline _sh_set_hud(
                mag::Int32, res::Int32, reload_frac::Float64,
                hit_t::Float64, hit_kind::Int32,
                kills::Int32, deaths::Int32, score::Int32, streak::Int32, best_streak::Int32,
                uav_ready::Int32, uav_t::Float64, strike_ready::Int32,
                ev_shot::Int32, ev_hit::Int32, ev_reload::Int32, ev_hurt::Int32,
                ev_streak::Int32, ev_kill_bot::Int32, ev_died::Int32, ev_step::Int32,
            )::Cvoid = ccall(
                (:set_hud, "snap_host"),
                Cvoid,
                (Int32, Int32, Float64, Float64, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Float64, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32),
                mag, res, reload_frac, hit_t, hit_kind, kills, deaths, score, streak, best_streak, uav_ready, uav_t, strike_ready,
                ev_shot, ev_hit, ev_reload, ev_hurt, ev_streak, ev_kill_bot, ev_died, ev_step,
            )

            @noinline _sh_set_bot(
                idx::Int32, alive::Int32,
                x::Float64, y::Float64, z::Float64,
                yaw::Float64, hp::Float64, anim::Float64, flash::Float64,
                kills::Int32, deaths::Int32,
            )::Cvoid = ccall(
                (:set_bot, "snap_host"),
                Cvoid,
                (Int32, Int32, Float64, Float64, Float64, Float64, Float64, Float64, Float64, Int32, Int32),
                idx, alive, x, y, z, yaw, hp, anim, flash, kills, deaths,
            )

            @noinline _sh_set_tracer(
                idx::Int32, kind::Int32, ttl::Float64,
                x0::Float64, y0::Float64, z0::Float64,
                x1::Float64, y1::Float64, z1::Float64,
            )::Cvoid = ccall(
                (:set_tracer, "snap_host"),
                Cvoid,
                (Int32, Int32, Float64, Float64, Float64, Float64, Float64, Float64, Float64),
                idx, kind, ttl, x0, y0, z0, x1, y1, z1,
            )

            const _SNAP_STATE = Main.create_empty_snap_state()

            Base.@ccallable "snap_init_map" function _snap_init_map()::Int32
                @noinline
                st = _SNAP_STATE
                Main.ensure_snap_buffers!(st)
                n = st.brush_count
                i = Int32(1)
                while i <= n
                    @inbounds _sh_push_brush(
                        i - Int32(1),
                        st.b_cx[i], st.b_cy[i], st.b_cz[i],
                        st.b_hx[i], st.b_hy[i], st.b_hz[i],
                        st.b_mat[i],
                    )
                    i += Int32(1)
                end
                return n
            end

            Base.@ccallable "snap_start_match" function _snap_start_match(weapon_id::Int32)::Int32
                @noinline
                st = _SNAP_STATE
                Main.snap_start_match!(st, weapon_id)
                return Int32(1)
            end

            Base.@ccallable "snap_set_mode" function _snap_set_mode(mode::Int32)::Int32
                @noinline
                st = _SNAP_STATE
                Main.ensure_snap_buffers!(st)
                st.mode = mode
                return mode
            end

            Base.@ccallable "snap_tick" function _snap_tick(
                dt::Float64,
                move_f::Float64,
                move_r::Float64,
                look_dyaw::Float64,
                look_dpitch::Float64,
                btn_jump::Int32,
                btn_crouch::Int32,
                btn_sprint::Int32,
                btn_fire::Int32,
                btn_ads::Int32,
                btn_reload::Int32,
                req_weapon::Int32,
                req_streak::Int32,
                aim_assist::Float64,
            )::Int32
                @noinline
                st = _SNAP_STATE
                Main.ensure_snap_buffers!(st)
                dy = look_dyaw
                dp = look_dpitch
                if aim_assist > 0.0 && st.mode == Int32(1)
                    ay, ap = Main.snap_aim_assist_pull(st, aim_assist)
                    dy += ay
                    dp += ap
                end
                Main.snap_tick!(
                    st, dt, move_f, move_r, dy, dp,
                    btn_jump, btn_crouch, btn_sprint, btn_fire, btn_ads, btn_reload,
                    req_weapon, req_streak,
                )

                _sh_set_frame(
                    st.mode,
                    st.px, st.py, st.pz,
                    st.yaw, st.pitch, st.eye_h,
                    st.weapon, st.ads, st.recoil_pitch, st.recoil_kick,
                    st.bob_phase, st.sprinting, st.muzzle_flash,
                    st.hp, st.hurt_flash, st.hurt_dir, st.respawn_timer,
                )

                widx = Int(st.weapon) + 1
                @inbounds mag = st.ammo_mag[widx]
                @inbounds res = st.ammo_res[widx]
                rfrac = st.reload_timer > 0.0 && st.reload_dur > 0.0 ? (1.0 - st.reload_timer / st.reload_dur) : 0.0
                _sh_set_hud(
                    mag, res, rfrac,
                    st.hit_timer, st.hit_kind,
                    st.kills, st.deaths, st.score, st.streak, st.best_streak,
                    st.uav_ready, st.uav_timer, st.strike_ready,
                    st.ev_shot, st.ev_hit, st.ev_reload, st.ev_hurt,
                    st.ev_streak, st.ev_kill_bot, st.ev_player_died, st.ev_footstep,
                )

                b = Int32(1)
                while b <= Main.SNAP_NUM_BOTS
                    @inbounds _sh_set_bot(
                        b - Int32(1), st.bot_alive[b],
                        st.bot_x[b], st.bot_y[b], st.bot_z[b],
                        st.bot_yaw[b], st.bot_hp[b], st.bot_anim[b], st.bot_hit_flash[b],
                        st.bot_kills[b], st.bot_deaths[b],
                    )
                    b += Int32(1)
                end

                t = Int32(1)
                while t <= Main.SNAP_MAX_TRACERS
                    @inbounds _sh_set_tracer(
                        t - Int32(1), st.tr_kind[t], st.tr_ttl[t],
                        st.tr_x0[t], st.tr_y0[t], st.tr_z0[t],
                        st.tr_x1[t], st.tr_y1[t], st.tr_z1[t],
                    )
                    t += Int32(1)
                end

                return st.mode
            end
        end,
    ]

    keep = Expr[
        :(_snap_init_map()),
        :(_snap_start_match(Int32(0))),
        :(_snap_set_mode(Int32(0))),
        :(_snap_tick(0.016, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), 0.0)),
    ]

    return (p2, keep)
end

function _snap_runtime_js()::String
    return raw"""
(function(){
window.__tw_ext = window.__tw_ext || {};

const BOT_NAMES = ['GHOST-01', 'VIPER-02', 'APEX-03', 'RECON-04', 'TITAN-05', 'ECHO-06'];
const WEAP_NAMES = ['M4-09 CARBINE', 'INT-338 BOLT', 'UMP-45 COMPACT'];
const WEAP_TAGS  = ['ASSAULT RIFLE • 5.56', 'BOLT SNIPER • .338', 'SUBMACHINE • .45'];

// Unit cube geometry (36 vertices: pos3 + norm3)
function buildUnitCubeVerts(){
  const faces = [
    // +Z
    { n:[0,0,1],  v:[[-1,-1,1],[1,-1,1],[1,1,1], [-1,-1,1],[1,1,1],[-1,1,1]] },
    // -Z
    { n:[0,0,-1], v:[[1,-1,-1],[-1,-1,-1],[-1,1,-1], [1,-1,-1],[-1,1,-1],[1,1,-1]] },
    // +X
    { n:[1,0,0],  v:[[1,-1,1],[1,-1,-1],[1,1,-1], [1,-1,1],[1,1,-1],[1,1,1]] },
    // -X
    { n:[-1,0,0], v:[[-1,-1,-1],[-1,-1,1],[-1,1,1], [-1,-1,-1],[-1,1,1],[-1,1,-1]] },
    // +Y
    { n:[0,1,0],  v:[[-1,1,1],[1,1,1],[1,1,-1], [-1,1,1],[1,1,-1],[-1,1,-1]] },
    // -Y
    { n:[0,-1,0], v:[[-1,-1,-1],[1,-1,-1],[1,-1,1], [-1,-1,-1],[1,-1,1],[-1,-1,1]] },
  ];
  const out = new Float32Array(36 * 6);
  let k = 0;
  for (let f = 0; f < faces.length; f++){
    const fc = faces[f];
    for (let i = 0; i < 6; i++){
      out[k++] = fc.v[i][0];
      out[k++] = fc.v[i][1];
      out[k++] = fc.v[i][2];
      out[k++] = fc.n[0];
      out[k++] = fc.n[1];
      out[k++] = fc.n[2];
    }
  }
  return out;
}

// Column-major 4x4 matrix math (WebGPU clip-space z in [0, 1] or WebGL2 z in [-1, 1])
function mat4Perspective(fovRad, aspect, near, far, zeroToOne){
  const f = 1.0 / Math.tan(fovRad * 0.5);
  const m = new Float32Array(16);
  m[0] = f / aspect;
  m[5] = f;
  m[11] = -1;
  if (zeroToOne){
    m[10] = far / (near - far);
    m[14] = (far * near) / (near - far);
  } else {
    m[10] = (far + near) / (near - far);
    m[14] = (2 * far * near) / (near - far);
  }
  return m;
}

function mat4LookAt(ex, ey, ez, tx, ty, tz){
  let zx = ex - tx, zy = ey - ty, zz = ez - tz;
  let zl = Math.hypot(zx, zy, zz) || 1;
  zx /= zl; zy /= zl; zz /= zl;
  // right = cross(up(0,1,0), z)
  let xx = zz, xy = 0, xz = -zx;
  let xl = Math.hypot(xx, xy, xz) || 1;
  xx /= xl; xz /= xl;
  // up = cross(z, x)
  const yx = zy * xz - zz * xy;
  const yy = zz * xx - zx * xz;
  const yz = zx * xy - zy * xx;
  const m = new Float32Array(16);
  m[0]=xx; m[1]=yx; m[2]=zx; m[3]=0;
  m[4]=xy; m[5]=yy; m[6]=zy; m[7]=0;
  m[8]=xz; m[9]=yz; m[10]=zz; m[11]=0;
  m[12]=-(xx*ex + xy*ey + xz*ez);
  m[13]=-(yx*ex + yy*ey + yz*ez);
  m[14]=-(zx*ex + zy*ey + zz*ez);
  m[15]=1;
  return m;
}

function mat4Mul(a, b){
  const out = new Float32Array(16);
  for (let c = 0; c < 4; c++){
    const b0=b[c*4], b1=b[c*4+1], b2=b[c*4+2], b3=b[c*4+3];
    out[c*4]   = a[0]*b0 + a[4]*b1 + a[8]*b2  + a[12]*b3;
    out[c*4+1] = a[1]*b0 + a[5]*b1 + a[9]*b2  + a[13]*b3;
    out[c*4+2] = a[2]*b0 + a[6]*b1 + a[10]*b2 + a[14]*b3;
    out[c*4+3] = a[3]*b0 + a[7]*b1 + a[11]*b2 + a[15]*b3;
  }
  return out;
}

// Instance buffer layout: 12 floats per box (48 bytes)
// [0..3]: pos.xyz, yaw
// [4..7]: scale.xyz, pitch
// [8..11]: color.rgb, matId (matId >= 20 -> unlit emissive!)
const MAX_INSTANCES = 512;

const WGSL_SHADER = `
struct Uniforms {
  viewProj : mat4x4<f32>,
  camPos   : vec4<f32>,
  sunDir   : vec4<f32>,
  fogColor : vec4<f32>,
};
@group(0) @binding(0) var<uniform> u : Uniforms;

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
};

@vertex
fn vs_main(inp : VSIn) -> VSOut {
  var out : VSOut;
  let s = inp.pos * inp.iSclPit.xyz;
  let pitch = inp.iSclPit.w;
  let yaw = inp.iPosYaw.w;
  let cp = cos(pitch); let sp = sin(pitch);
  let cy = cos(yaw);   let sy = sin(yaw);

  // Pitch around X, then Yaw around Y (matches SnapSim yaw convention)
  let p1 = vec3<f32>(s.x, s.y * cp - s.z * sp, s.y * sp + s.z * cp);
  let p2 = vec3<f32>(p1.x * cy + p1.z * sy, p1.y, -p1.x * sy + p1.z * cy);

  let n1 = vec3<f32>(inp.norm.x, inp.norm.y * cp - inp.norm.z * sp, inp.norm.y * sp + inp.norm.z * cp);
  let n2 = vec3<f32>(n1.x * cy + n1.z * sy, n1.y, -n1.x * sy + n1.z * cy);

  let wp = p2 + inp.iPosYaw.xyz;
  out.clipPos = u.viewProj * vec4<f32>(wp, 1.0);
  out.worldPos = wp;
  out.worldNorm = normalize(n2);
  out.color = inp.iColMat.rgb;
  out.matId = inp.iColMat.w;
  return out;
}

@fragment
fn fs_main(inp : VSOut) -> @location(0) vec4<f32> {
  if (inp.matId >= 19.5) {
    return vec4<f32>(inp.color, 1.0);
  }
  let N = normalize(inp.worldNorm);
  let L = normalize(u.sunDir.xyz);
  let V = normalize(u.camPos.xyz - inp.worldPos);
  let H = normalize(L + V);

  // Procedural crisp industrial surface detail
  var base = inp.color;
  let wp = inp.worldPos;
  let m = i32(inp.matId + 0.5);
  if (m == 1) {
    // Desert tarmac + subtle tactical grid & sand grain
    let gx = abs(fract(wp.x * 0.25) - 0.5);
    let gz = abs(fract(wp.z * 0.25) - 0.5);
    let seam = smoothstep(0.47, 0.495, max(gx, gz));
    let grain = sin(wp.x * 3.7 + wp.z * 2.9) * cos(wp.z * 4.3 - wp.x * 2.1) * 0.04;
    base = base * (1.0 + grain - seam * 0.14);
  } else if (m == 2) {
    // Poured concrete panels
    let py = abs(fract(wp.y * 0.65) - 0.5);
    let px = abs(fract((wp.x + wp.z) * 0.35) - 0.5);
    let line = smoothstep(0.46, 0.495, max(py, px));
    base = base * (1.0 - line * 0.16);
  } else if (m == 3 || m == 6) {
    // Corrugated steel shipping container ribs
    let rib = sin((wp.x + wp.z) * 14.0) * 0.09;
    base = base * (1.0 + rib);
  } else if (m == 4) {
    // Diagonal hazard stripe trim
    let stripe = fract((wp.x + wp.z + wp.y) * 1.4);
    if (stripe > 0.5) {
      base = vec3<f32>(0.10, 0.11, 0.12);
    }
  } else if (m == 5) {
    // Structural gunmetal steel paneling
    let g = abs(fract(wp.y * 1.2) - 0.5);
    base = base * (0.94 + smoothstep(0.42, 0.49, g) * 0.12);
  }

  let ndl = max(dot(N, L), 0.0);
  let hemi = N.y * 0.5 + 0.5;
  let skyAmb = vec3<f32>(0.42, 0.52, 0.66);
  let gndAmb = vec3<f32>(0.36, 0.28, 0.21);
  let ambient = mix(gndAmb, skyAmb, hemi) * 0.58;
  let sunCol = vec3<f32>(1.18, 1.07, 0.92);
  let specPow = select(16.0, 48.0, m == 5 || m == 10);
  let specStr = select(0.08, 0.32, m == 5 || m == 10);
  let spec = pow(max(dot(N, H), 0.0), specPow) * specStr;

  // Crisp subtle edge AO near ground
  let groundAO = clamp(0.76 + wp.y * 0.22, 0.76, 1.0);
  var col = (base * (ambient + sunCol * ndl) + vec3<f32>(spec)) * groundAO;

  // Warm arid horizon distance fog
  let dist = length(u.camPos.xyz - wp);
  let fogT = clamp((dist - 16.0) / 56.0, 0.0, 0.72);
  col = mix(col, u.fogColor.rgb, fogT);

  // ACES-inspired subtle filmic tone map
  col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
  return vec4<f32>(col, 1.0);
}
`;

const GL_VS = `#version 300 es
precision highp float;
layout(location=0) in vec3 aPos;
layout(location=1) in vec3 aNorm;
layout(location=2) in vec4 iPosYaw;
layout(location=3) in vec4 iSclPit;
layout(location=4) in vec4 iColMat;
uniform mat4 uViewProj;
out vec3 vWorldPos;
out vec3 vWorldNorm;
out vec3 vColor;
out float vMatId;
void main(){
  vec3 s = aPos * iSclPit.xyz;
  float pitch = iSclPit.w; float yaw = iPosYaw.w;
  float cp = cos(pitch), sp = sin(pitch);
  float cy = cos(yaw),   sy = sin(yaw);
  vec3 p1 = vec3(s.x, s.y*cp - s.z*sp, s.y*sp + s.z*cp);
  vec3 p2 = vec3(p1.x*cy + p1.z*sy, p1.y, -p1.x*sy + p1.z*cy);
  vec3 n1 = vec3(aNorm.x, aNorm.y*cp - aNorm.z*sp, aNorm.y*sp + aNorm.z*cp);
  vec3 n2 = vec3(n1.x*cy + n1.z*sy, n1.y, -n1.x*sy + n1.z*cy);
  vec3 wp = p2 + iPosYaw.xyz;
  gl_Position = uViewProj * vec4(wp, 1.0);
  vWorldPos = wp;
  vWorldNorm = normalize(n2);
  vColor = iColMat.rgb;
  vMatId = iColMat.w;
}
`;

const GL_FS = `#version 300 es
precision highp float;
in vec3 vWorldPos;
in vec3 vWorldNorm;
in vec3 vColor;
in float vMatId;
uniform vec3 uCamPos;
uniform vec3 uSunDir;
uniform vec3 uFogColor;
out vec4 fragColor;
void main(){
  if (vMatId >= 19.5){ fragColor = vec4(vColor, 1.0); return; }
  vec3 N = normalize(vWorldNorm);
  vec3 L = normalize(uSunDir);
  vec3 V = normalize(uCamPos - vWorldPos);
  vec3 H = normalize(L + V);
  vec3 base = vColor;
  vec3 wp = vWorldPos;
  int m = int(vMatId + 0.5);
  if (m == 1){
    float gx = abs(fract(wp.x * 0.25) - 0.5);
    float gz = abs(fract(wp.z * 0.25) - 0.5);
    float seam = smoothstep(0.47, 0.495, max(gx, gz));
    base *= (1.0 - seam * 0.14);
  } else if (m == 2){
    float py = abs(fract(wp.y * 0.65) - 0.5);
    float px = abs(fract((wp.x + wp.z) * 0.35) - 0.5);
    base *= (1.0 - smoothstep(0.46, 0.495, max(py, px)) * 0.16);
  } else if (m == 3 || m == 6){
    base *= (1.0 + sin((wp.x + wp.z) * 14.0) * 0.09);
  } else if (m == 4){
    if (fract((wp.x + wp.z + wp.y) * 1.4) > 0.5) base = vec3(0.10, 0.11, 0.12);
  }
  float ndl = max(dot(N, L), 0.0);
  float hemi = N.y * 0.5 + 0.5;
  vec3 ambient = mix(vec3(0.36,0.28,0.21), vec3(0.42,0.52,0.66), hemi) * 0.58;
  float spec = pow(max(dot(N, H), 0.0), (m==5||m==10)?48.0:16.0) * ((m==5||m==10)?0.32:0.08);
  float groundAO = clamp(0.76 + wp.y * 0.22, 0.76, 1.0);
  vec3 col = (base * (ambient + vec3(1.18,1.07,0.92)*ndl) + vec3(spec)) * groundAO;
  float dist = length(uCamPos - wp);
  float fogT = clamp((dist - 16.0) / 56.0, 0.0, 0.72);
  col = mix(col, uFogColor, fogT);
  col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
  fragColor = vec4(col, 1.0);
}
`;

// Clean-room Procedural Web Audio Synthesizer (zero copyrighted samples)
function createSnapAudio(){
  let ctx = null;
  let noiseBuf = null;

  function ensure(){
    if (!ctx){
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return null;
      ctx = new AC();
      const len = ctx.sampleRate * 0.6;
      noiseBuf = ctx.createBuffer(1, len, ctx.sampleRate);
      const data = noiseBuf.getChannelData(0);
      for (let i = 0; i < len; i++) data[i] = Math.random() * 2 - 1;
    }
    if (ctx.state === 'suspended') ctx.resume().catch(()=>{});
    return ctx;
  }

  function playShot(weapId){
    const c = ensure(); if (!c) return;
    const t = c.currentTime;
    // Punchy noise crack
    const src = c.createBufferSource();
    src.buffer = noiseBuf;
    const flt = c.createBiquadFilter();
    flt.type = 'bandpass';
    flt.frequency.setValueAtTime(weapId === 1 ? 780 : (weapId === 2 ? 1450 : 1120), t);
    flt.Q.setValueAtTime(weapId === 1 ? 0.65 : 0.9, t);
    const g = c.createGain();
    const dur = weapId === 1 ? 0.28 : (weapId === 2 ? 0.095 : 0.125);
    g.gain.setValueAtTime(weapId === 1 ? 0.44 : 0.26, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    src.connect(flt).connect(g).connect(c.destination);
    src.start(t); src.stop(t + dur + 0.02);

    // Low-end mechanical thump
    const osc = c.createOscillator();
    osc.type = weapId === 1 ? 'sawtooth' : 'triangle';
    osc.frequency.setValueAtTime(weapId === 1 ? 155 : (weapId === 2 ? 210 : 180), t);
    osc.frequency.exponentialRampToValueAtTime(34, t + (weapId === 1 ? 0.16 : 0.07));
    const og = c.createGain();
    og.gain.setValueAtTime(weapId === 1 ? 0.40 : 0.24, t);
    og.gain.exponentialRampToValueAtTime(0.001, t + (weapId === 1 ? 0.18 : 0.08));
    osc.connect(og).connect(c.destination);
    osc.start(t); osc.stop(t + 0.2);

    // Sniper bolt metallic click after shot
    if (weapId === 1){
      const b = c.createOscillator();
      b.type = 'square';
      b.frequency.setValueAtTime(620, t + 0.34);
      b.frequency.exponentialRampToValueAtTime(290, t + 0.45);
      const bg = c.createGain();
      bg.gain.setValueAtTime(0.0001, t);
      bg.gain.setValueAtTime(0.06, t + 0.34);
      bg.gain.exponentialRampToValueAtTime(0.001, t + 0.48);
      b.connect(bg).connect(c.destination);
      b.start(t + 0.33); b.stop(t + 0.5);
    }
  }

  function playHitmarker(kind){
    const c = ensure(); if (!c) return;
    const t = c.currentTime;
    // Crisp iconic short transient tick
    const src = c.createBufferSource();
    src.buffer = noiseBuf;
    const hp = c.createBiquadFilter();
    hp.type = 'bandpass';
    hp.frequency.setValueAtTime(kind >= 2 ? 4200 : 3200, t);
    hp.Q.setValueAtTime(2.6, t);
    const g = c.createGain();
    g.gain.setValueAtTime(0.36, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.042);
    src.connect(hp).connect(g).connect(c.destination);
    src.start(t); src.stop(t + 0.05);

    if (kind === 2 || kind === 4){
      // Headshot metallic dink!
      const o = c.createOscillator();
      o.type = 'sine';
      o.frequency.setValueAtTime(2150, t);
      o.frequency.exponentialRampToValueAtTime(1480, t + 0.085);
      const og = c.createGain();
      og.gain.setValueAtTime(0.18, t);
      og.gain.exponentialRampToValueAtTime(0.001, t + 0.095);
      o.connect(og).connect(c.destination);
      o.start(t); o.stop(t + 0.1);
    }
  }

  function playReload(){
    const c = ensure(); if (!c) return;
    const t = c.currentTime;
    [0.05, 0.55, 1.05].forEach((off, idx)=>{
      const o = c.createOscillator();
      o.type = 'triangle';
      o.frequency.setValueAtTime(idx === 2 ? 540 : 340, t + off);
      o.frequency.exponentialRampToValueAtTime(140, t + off + 0.06);
      const g = c.createGain();
      g.gain.setValueAtTime(0.10, t + off);
      g.gain.exponentialRampToValueAtTime(0.001, t + off + 0.07);
      o.connect(g).connect(c.destination);
      o.start(t + off); o.stop(t + off + 0.08);
    });
  }

  function playHurt(){
    const c = ensure(); if (!c) return;
    const t = c.currentTime;
    const o = c.createOscillator();
    o.type = 'sine';
    o.frequency.setValueAtTime(115, t);
    o.frequency.exponentialRampToValueAtTime(42, t + 0.14);
    const g = c.createGain();
    g.gain.setValueAtTime(0.28, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.16);
    o.connect(g).connect(c.destination);
    o.start(t); o.stop(t + 0.17);
  }

  function playStep(){
    const c = ensure(); if (!c) return;
    const t = c.currentTime;
    const src = c.createBufferSource();
    src.buffer = noiseBuf;
    const lp = c.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.setValueAtTime(420, t);
    const g = c.createGain();
    g.gain.setValueAtTime(0.055, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.055);
    src.connect(lp).connect(g).connect(c.destination);
    src.start(t); src.stop(t + 0.065);
  }

  function playStreak(kind){
    const c = ensure(); if (!c) return;
    const t = c.currentTime;
    const notes = kind === 4 ? [523, 659, 784, 1046] : [440, 554, 659];
    notes.forEach((hz, i)=>{
      const o = c.createOscillator();
      o.type = 'triangle';
      o.frequency.setValueAtTime(hz, t + i * 0.075);
      const g = c.createGain();
      g.gain.setValueAtTime(0.12, t + i * 0.075);
      g.gain.exponentialRampToValueAtTime(0.001, t + i * 0.075 + 0.22);
      o.connect(g).connect(c.destination);
      o.start(t + i * 0.075); o.stop(t + i * 0.075 + 0.24);
    });
  }

  return { ensure, playShot, playHitmarker, playReload, playHurt, playStep, playStreak };
}

// Material palette for YARD-09 clean-room industrial desert arena
function matColor(m){
  switch (m){
    case 1: return [0.54, 0.47, 0.37]; // Arid concrete/sand tarmac
    case 2: return [0.64, 0.62, 0.58]; // Poured weathered concrete
    case 3: return [0.66, 0.28, 0.16]; // Rust-orange shipping container
    case 4: return [0.85, 0.66, 0.16]; // Hazard yellow-ochre trim
    case 5: return [0.22, 0.26, 0.30]; // Structural gunmetal steel
    case 6: return [0.30, 0.37, 0.27]; // Tactical olive container/crates
    default: return [0.55, 0.55, 0.55];
  }
}

window.__tw_ext.SnapEngine = function(el, io){
  const canvas = el.querySelector('[data-snap-canvas]');
  const radarCanvas = el.querySelector('[data-snap-radar]');
  const radarCtx = radarCanvas ? radarCanvas.getContext('2d') : null;

  const brushes = [];
  const bots = Array.from({length: 6}, ()=>({
    alive:0, x:0, y:0, z:0, yaw:0, hp:100, anim:0, flash:0, kills:0, deaths:0
  }));
  const tracers = Array.from({length: 20}, ()=>({
    kind:0, ttl:0, x0:0, y0:0, z0:0, x1:0, y1:0, z1:0
  }));

  const frameState = {
    mode:0, px:0, py:0, pz:18, yaw:0, pitch:0, eyeH:1.62,
    weapon:0, ads:0, recoilP:0, recoilK:0, bob:0, sprinting:0, muzzle:0,
    hp:100, hurt:0, hurtDir:0, respawnT:0
  };
  const hudState = {
    mag:30, res:120, reloadFrac:0, hitT:0, hitKind:0,
    kills:0, deaths:0, score:0, streak:0, bestStreak:0,
    uavReady:0, uavT:0, strikeReady:0,
    evShot:0, evHit:0, evReload:0, evHurt:0, evStreak:0, evKillBot:-1, evDied:0, evStep:0
  };

  let wasmEx = null;
  let audio = createSnapAudio();
  let destroyed = false;
  let rafId = 0;
  let lastTs = 0;

  // Settings & player preferences
  const prefs = {
    fov: 82,
    mouseSens: 0.0022,
    padSens: 3.1,
    aimAssist: 0.08,
    selectedWeapon: 0,
    callsign: 'OPERATOR-09',
  };

  // Input state
  const keys = Object.create(null);
  let mouseFire = false;
  let mouseAds = false;
  let pendingMouseDx = 0;
  let pendingMouseDy = 0;
  let pendingWeapon = -1;
  let pendingStreak = 0;
  let pointerLocked = false;
  let gamepadConnected = false;
  let gamepadName = '';
  let prevPadY = false;
  let prevPadStart = false;
  let prevPadA = false;
  let prevPadDpadR = false;
  let prevPadDpadU = false;
  let showScoreboard = false;

  // Renderer state (WebGPU primary + automatic WebGL2 fallback)
  let gpuBackend = 'INIT';
  let gpuDevice = null;
  let gpuCtx = null;
  let gpuFormat = 'bgra8unorm';
  let gpuPipeline = null;
  let gpuUniformBuf = null;
  let gpuBindGroup = null;
  let gpuVtxBuf = null;
  let gpuInstBuf = null;
  let gpuDepthTex = null;
  let gpuDepthW = 0, gpuDepthH = 0;

  let gl = null;
  let glProg = null;
  let glVao = null;
  let glInstBuf = null;
  let glLocVP = null, glLocCam = null, glLocSun = null, glLocFog = null;

  const instData = new Float32Array(MAX_INSTANCES * 12);
  let instCount = 0;

  function pushInst(x, y, z, yaw, sx, sy, sz, pitch, r, g, b, mat){
    if (instCount >= MAX_INSTANCES) return;
    let o = instCount * 12;
    instData[o++] = x; instData[o++] = y; instData[o++] = z; instData[o++] = yaw;
    instData[o++] = sx; instData[o++] = sy; instData[o++] = sz; instData[o++] = pitch;
    instData[o++] = r; instData[o++] = g; instData[o++] = b; instData[o++] = mat;
    instCount++;
  }

  function pushSegment(x0, y0, z0, x1, y1, z1, thick, r, g, b){
    const dx = x1 - x0, dy = y1 - y0, dz = z1 - z0;
    const len = Math.hypot(dx, dy, dz);
    if (len < 0.02) return;
    const mx = (x0 + x1) * 0.5, my = (y0 + y1) * 0.5, mz = (z0 + z1) * 0.5;
    const yaw = Math.atan2(dx, dz);
    const horiz = Math.hypot(dx, dz);
    const pitch = -Math.atan2(dy, horiz);
    pushInst(mx, my, mz, yaw, thick, thick, len * 0.5, pitch, r, g, b, 20.0);
  }

  // Transform a local weapon-space point into world coordinates attached to the camera
  function pushWeaponPart(camX, camY, camZ, yaw, pitch, lx, ly, lz, sx, sy, sz, r, g, b, mat){
    // Camera right, up, forward vectors
    const cp = Math.cos(pitch), sp = Math.sin(pitch);
    const cy = Math.cos(yaw),   syw = Math.sin(yaw);
    const fx = syw * cp, fy = sp, fz = -cy * cp;
    const rx = cy, ry = 0, rz = syw;
    // up = cross(right, forward)? Check: cross((1,0,0), (0,0,-1)) = (0,1,0)!
    const ux = ry * fz - rz * fy;
    const uy = rz * fx - rx * fz;
    const uz = rx * fy - ry * fx;

    const wx = camX + rx * lx + ux * ly + fx * lz;
    const wy = camY + ry * lx + uy * ly + fy * lz;
    const wz = camZ + rz * lx + uz * ly + fz * lz;
    // Notice our vertex shader rotates (x,y,z) by pitch around X then yaw around Y,
    // where forward is -Z! So passing (-yaw, pitch) aligns local -Z with camera forward!
    pushInst(wx, wy, wz, -yaw, sx, sy, sz, pitch, r, g, b, mat);
  }

  async function initRenderer(){
    if (!canvas) return;
    const cubeVerts = buildUnitCubeVerts();
    // Try WebGPU first
    if (navigator.gpu){
      try {
        const adapter = await navigator.gpu.requestAdapter({ powerPreference: 'high-performance' });
        if (adapter){
          const device = await adapter.requestDevice();
          const ctx = canvas.getContext('webgpu');
          if (ctx){
            const format = navigator.gpu.getPreferredCanvasFormat();
            ctx.configure({ device, format, alphaMode: 'opaque' });
            const module = device.createShaderModule({ code: WGSL_SHADER });
            const pipeline = device.createRenderPipeline({
              layout: 'auto',
              vertex: {
                module,
                entryPoint: 'vs_main',
                buffers: [
                  {
                    arrayStride: 24,
                    stepMode: 'vertex',
                    attributes: [
                      { shaderLocation: 0, offset: 0, format: 'float32x3' },
                      { shaderLocation: 1, offset: 12, format: 'float32x3' },
                    ],
                  },
                  {
                    arrayStride: 48,
                    stepMode: 'instance',
                    attributes: [
                      { shaderLocation: 2, offset: 0, format: 'float32x4' },
                      { shaderLocation: 3, offset: 16, format: 'float32x4' },
                      { shaderLocation: 4, offset: 32, format: 'float32x4' },
                    ],
                  },
                ],
              },
              fragment: {
                module,
                entryPoint: 'fs_main',
                targets: [{ format }],
              },
              primitive: { topology: 'triangle-list', cullMode: 'back' },
              depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' },
            });
            const uBuf = device.createBuffer({ size: 128, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST });
            const vBuf = device.createBuffer({ size: cubeVerts.byteLength, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
            device.queue.writeBuffer(vBuf, 0, cubeVerts);
            const iBuf = device.createBuffer({ size: instData.byteLength, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
            const bg = device.createBindGroup({
              layout: pipeline.getBindGroupLayout(0),
              entries: [{ binding: 0, resource: { buffer: uBuf } }],
            });

            gpuDevice = device; gpuCtx = ctx; gpuFormat = format;
            gpuPipeline = pipeline; gpuUniformBuf = uBuf; gpuVtxBuf = vBuf; gpuInstBuf = iBuf; gpuBindGroup = bg;
            gpuBackend = 'WebGPU';
            updateBackendBadge();
            return;
          }
        }
      } catch (err) {
        console.warn('[SnapWebGPU] WebGPU unavailable, falling back to WebGL2:', err);
      }
    }

    // Automatic WebGL2 fallback (identical shader & instancing)
    gl = canvas.getContext('webgl2', { antialias: true, alpha: false, powerPreference: 'high-performance' });
    if (!gl){ gpuBackend = 'NO-GPU'; updateBackendBadge(); return; }

    function compile(type, src){
      const sh = gl.createShader(type);
      gl.shaderSource(sh, src);
      gl.compileShader(sh);
      if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(sh));
      return sh;
    }
    glProg = gl.createProgram();
    gl.attachShader(glProg, compile(gl.VERTEX_SHADER, GL_VS));
    gl.attachShader(glProg, compile(gl.FRAGMENT_SHADER, GL_FS));
    gl.linkProgram(glProg);
    glLocVP  = gl.getUniformLocation(glProg, 'uViewProj');
    glLocCam = gl.getUniformLocation(glProg, 'uCamPos');
    glLocSun = gl.getUniformLocation(glProg, 'uSunDir');
    glLocFog = gl.getUniformLocation(glProg, 'uFogColor');

    glVao = gl.createVertexArray();
    gl.bindVertexArray(glVao);

    const vbo = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, vbo);
    gl.bufferData(gl.ARRAY_BUFFER, cubeVerts, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 24, 0);
    gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 3, gl.FLOAT, false, 24, 12);

    glInstBuf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, glInstBuf);
    gl.bufferData(gl.ARRAY_BUFFER, instData.byteLength, gl.DYNAMIC_DRAW);
    gl.enableVertexAttribArray(2); gl.vertexAttribPointer(2, 4, gl.FLOAT, false, 48, 0);  gl.vertexAttribDivisor(2, 1);
    gl.enableVertexAttribArray(3); gl.vertexAttribPointer(3, 4, gl.FLOAT, false, 48, 16); gl.vertexAttribDivisor(3, 1);
    gl.enableVertexAttribArray(4); gl.vertexAttribPointer(4, 4, gl.FLOAT, false, 48, 32); gl.vertexAttribDivisor(4, 1);

    gl.bindVertexArray(null);
    gl.enable(gl.DEPTH_TEST);
    gl.enable(gl.CULL_FACE);
    gpuBackend = 'WebGL2';
    updateBackendBadge();
  }

  function resizeCanvas(){
    if (!canvas) return;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.max(320, Math.floor(canvas.clientWidth * dpr));
    const h = Math.max(200, Math.floor(canvas.clientHeight * dpr));
    if (canvas.width !== w || canvas.height !== h){
      canvas.width = w;
      canvas.height = h;
    }
    if (gpuDevice && (gpuDepthW !== w || gpuDepthH !== h)){
      if (gpuDepthTex) gpuDepthTex.destroy();
      gpuDepthTex = gpuDevice.createTexture({
        size: [w, h],
        format: 'depth24plus',
        usage: GPUTextureUsage.RENDER_ATTACHMENT,
      });
      gpuDepthW = w; gpuDepthH = h;
    }
  }

  function buildSceneInstances(){
    instCount = 0;

    // 1. All YARD-09 arena brushes pushed from Julia WasmGC
    for (let i = 0; i < brushes.length; i++){
      const b = brushes[i];
      const c = matColor(b.mat);
      pushInst(b.cx, b.cy, b.cz, 0, b.hx, b.hy, b.hz, 0, c[0], c[1], c[2], b.mat);
    }

    // 2. Articulated 3D bots
    for (let i = 0; i < bots.length; i++){
      const bt = bots[i];
      if (!bt.alive) continue;
      const swing = Math.sin(bt.anim) * 0.24;
      const cy = Math.cos(bt.yaw), sy = Math.sin(bt.yaw);
      const rx = cy, rz = sy;
      const fx = sy, fz = -cy;
      const hitF = bt.flash > 0 ? 1.0 : 0.0;
      const torsoR = hitF ? 1.0 : 0.72, torsoG = hitF ? 0.92 : 0.19, torsoB = hitF ? 0.85 : 0.17;
      const gearR  = hitF ? 1.0 : 0.16, gearG  = hitF ? 0.92 : 0.18, gearB  = hitF ? 0.85 : 0.20;
      const mat = hitF ? 20.0 : 5.0;

      // Legs (animated stride)
      pushInst(bt.x - rx*0.14 + fx*swing, bt.y + 0.36, bt.z - rz*0.14 + fz*swing, -bt.yaw, 0.11, 0.36, 0.12, 0, gearR, gearG, gearB, mat);
      pushInst(bt.x + rx*0.14 - fx*swing, bt.y + 0.36, bt.z + rz*0.14 - fz*swing, -bt.yaw, 0.11, 0.36, 0.12, 0, gearR, gearG, gearB, mat);
      // Armored chest rig + torso
      pushInst(bt.x, bt.y + 1.02, bt.z, -bt.yaw, 0.27, 0.34, 0.17, 0, torsoR, torsoG, torsoB, mat);
      // Shoulder pads / arms
      pushInst(bt.x - rx*0.34, bt.y + 1.04, bt.z - rz*0.34, -bt.yaw, 0.09, 0.28, 0.10, 0, gearR, gearG, gearB, mat);
      pushInst(bt.x + rx*0.34, bt.y + 1.04, bt.z + rz*0.34, -bt.yaw, 0.09, 0.28, 0.10, 0, gearR, gearG, gearB, mat);
      // Tactical helmet
      pushInst(bt.x, bt.y + 1.58, bt.z, -bt.yaw, 0.19, 0.20, 0.20, 0, hitF ? 1.0 : 0.22, hitF ? 0.95 : 0.24, hitF ? 0.9 : 0.26, mat);
      // Glowing hostile visor strip (high readability at range!)
      pushInst(bt.x + fx*0.19, bt.y + 1.59, bt.z + fz*0.19, -bt.yaw, 0.14, 0.05, 0.04, 0, 1.0, 0.28, 0.16, 20.0);
      // Bot rifle
      pushInst(bt.x + rx*0.26 + fx*0.32, bt.y + 1.12, bt.z + rz*0.26 + fz*0.32, -bt.yaw, 0.05, 0.06, 0.38, 0, 0.12, 0.13, 0.15, 5.0);
    }

    // 3. 3D Bullet Tracers & Orbital Precision Strike Beams
    for (let i = 0; i < tracers.length; i++){
      const tr = tracers[i];
      if (tr.ttl <= 0 || tr.kind <= 0) continue;
      if (tr.kind === 1){
        pushSegment(tr.x0, tr.y0, tr.z0, tr.x1, tr.y1, tr.z1, 0.018, 1.0, 0.88, 0.45);
      } else if (tr.kind === 2){
        pushSegment(tr.x0, tr.y0, tr.z0, tr.x1, tr.y1, tr.z1, 0.022, 1.0, 0.26, 0.18);
      } else if (tr.kind === 3){
        pushSegment(tr.x0, tr.y0, tr.z0, tr.x1, tr.y1, tr.z1, 0.22, 0.35, 0.85, 1.0);
      }
    }

    // 4. First-person 3D Weapon Viewmodel (hidden during full sniper scope overlay)
    const hideForScope = (frameState.weapon === 1 && frameState.ads > 0.82);
    if (frameState.mode === 1 && frameState.respawnT <= 0 && !hideForScope){
      const ads = frameState.ads;
      const effPitch = Math.max(-1.48, Math.min(1.48, frameState.pitch + frameState.recoilP * 0.6));
      const camX = frameState.px;
      const camY = frameState.py + frameState.eyeH + Math.sin(frameState.bob * 2.0) * 0.022 * (1.0 - ads * 0.8);
      const camZ = frameState.pz;

      const bobX = Math.cos(frameState.bob) * 0.016 * (1.0 - ads * 0.85);
      const bobY = Math.abs(Math.sin(frameState.bob)) * -0.014 * (1.0 - ads * 0.85);
      const sprintDrop = frameState.sprinting ? -0.065 : 0.0;
      const kickZ = -frameState.recoilK * 0.055;

      const ox = (0.21 * (1.0 - ads)) + bobX;
      const oy = (-0.19 * (1.0 - ads) + (-0.095) * ads) + bobY + sprintDrop;
      const oz = (0.44 * (1.0 - ads) + 0.34 * ads) + kickZ;

      const w = frameState.weapon;
      if (w === 0){
        // M4-09 Carbine (receiver, quad rail, barrel, mag, holographic red-dot sight)
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy, oz, 0.036, 0.044, 0.19, 0.16, 0.18, 0.20, 10.0);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy + 0.008, oz + 0.25, 0.020, 0.020, 0.16, 0.10, 0.11, 0.12, 10.0);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy - 0.085, oz + 0.04, 0.022, 0.065, 0.032, 0.22, 0.21, 0.19, 5.0);
        // Holographic sight housing + glowing reticle dot
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy + 0.064, oz - 0.03, 0.034, 0.012, 0.045, 0.12, 0.13, 0.14, 10.0);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox - 0.028, oy + 0.092, oz - 0.03, 0.006, 0.024, 0.040, 0.12, 0.13, 0.14, 10.0);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox + 0.028, oy + 0.092, oz - 0.03, 0.006, 0.024, 0.040, 0.12, 0.13, 0.14, 10.0);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy + 0.092, oz - 0.03, 0.0045, 0.0045, 0.0045, 1.0, 0.18, 0.12, 20.0);
      } else if (w === 1){
        // INT-338 Bolt Sniper (desert tan chassis, heavy long fluted barrel, scope)
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy, oz + 0.04, 0.038, 0.045, 0.24, 0.48, 0.43, 0.34, 5.0);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy + 0.012, oz + 0.40, 0.018, 0.018, 0.26, 0.11, 0.12, 0.13, 10.0);
        // Scope tube
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy + 0.078, oz + 0.04, 0.026, 0.026, 0.16, 0.10, 0.11, 0.12, 10.0);
      } else {
        // UMP-45 Compact SMG (blocky polymer receiver, long stick mag, amber reflex)
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy, oz - 0.02, 0.038, 0.048, 0.16, 0.19, 0.20, 0.22, 10.0);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy + 0.004, oz + 0.18, 0.022, 0.022, 0.08, 0.10, 0.11, 0.12, 10.0);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy - 0.10, oz + 0.03, 0.018, 0.085, 0.024, 0.13, 0.14, 0.15, 5.0);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy + 0.075, oz - 0.04, 0.005, 0.005, 0.005, 0.25, 0.95, 0.55, 20.0);
      }

      // Muzzle flash burst
      if (frameState.muzzle > 0){
        const mz = w === 1 ? oz + 0.66 : (w === 2 ? oz + 0.29 : oz + 0.43);
        pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox, oy + 0.01, mz, 0.055, 0.055, 0.055, 1.0, 0.85, 0.38, 20.0);
      }
    }
  }

  function renderFrame(){
    resizeCanvas();
    buildSceneInstances();
    const w = canvas.width, h = canvas.height;
    const aspect = w / Math.max(1, h);

    const ads = frameState.ads;
    const baseFov = prefs.fov;
    const targetFov = frameState.weapon === 1 ? 24 : (frameState.weapon === 2 ? 66 : 58);
    const fovDeg = baseFov + (targetFov - baseFov) * ads;
    const fovRad = fovDeg * Math.PI / 180;

    const effPitch = Math.max(-1.48, Math.min(1.48, frameState.pitch + frameState.recoilP));
    const camX = frameState.px;
    const camY = frameState.py + frameState.eyeH + (frameState.mode === 1 ? Math.sin(frameState.bob * 2.0) * 0.024 * (1.0 - ads * 0.8) : 0);
    const camZ = frameState.pz;

    const cp = Math.cos(effPitch), sp = Math.sin(effPitch);
    const dx = Math.sin(frameState.yaw) * cp;
    const dy = sp;
    const dz = -Math.cos(frameState.yaw) * cp;

    const view = mat4LookAt(camX, camY, camZ, camX + dx, camY + dy, camZ + dz);
    const fogR = 0.72, fogG = 0.65, fogB = 0.54; // Warm dusty desert sky horizon

    if (gpuDevice && gpuCtx && gpuPipeline && gpuDepthTex){
      const proj = mat4Perspective(fovRad, aspect, 0.08, 160.0, true);
      const vp = mat4Mul(proj, view);
      const uni = new Float32Array(28);
      uni.set(vp, 0);
      uni[16] = camX; uni[17] = camY; uni[18] = camZ; uni[19] = 1.0;
      uni[20] = 0.55; uni[21] = 0.82; uni[22] = 0.42; uni[23] = 0.0;
      uni[24] = fogR; uni[25] = fogG; uni[26] = fogB; uni[27] = 1.0;

      gpuDevice.queue.writeBuffer(gpuUniformBuf, 0, uni);
      gpuDevice.queue.writeBuffer(gpuInstBuf, 0, instData.subarray(0, instCount * 12));

      const enc = gpuDevice.createCommandEncoder();
      const pass = enc.beginRenderPass({
        colorAttachments: [{
          view: gpuCtx.getCurrentTexture().createView(),
          loadOp: 'clear',
          storeOp: 'store',
          clearValue: { r: fogR, g: fogG, b: fogB, a: 1.0 },
        }],
        depthStencilAttachment: {
          view: gpuDepthTex.createView(),
          depthClearValue: 1.0,
          depthLoadOp: 'clear',
          depthStoreOp: 'store',
        },
      });
      pass.setPipeline(gpuPipeline);
      pass.setBindGroup(0, gpuBindGroup);
      pass.setVertexBuffer(0, gpuVtxBuf);
      pass.setVertexBuffer(1, gpuInstBuf);
      pass.draw(36, instCount, 0, 0);
      pass.end();
      gpuDevice.queue.submit([enc.finish()]);
    } else if (gl && glProg){
      const proj = mat4Perspective(fovRad, aspect, 0.08, 160.0, false);
      const vp = mat4Mul(proj, view);
      gl.viewport(0, 0, w, h);
      gl.clearColor(fogR, fogG, fogB, 1.0);
      gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
      gl.useProgram(glProg);
      gl.uniformMatrix4fv(glLocVP, false, vp);
      gl.uniform3f(glLocCam, camX, camY, camZ);
      gl.uniform3f(glLocSun, 0.55, 0.82, 0.42);
      gl.uniform3f(glLocFog, fogR, fogG, fogB);
      gl.bindVertexArray(glVao);
      gl.bindBuffer(gl.ARRAY_BUFFER, glInstBuf);
      gl.bufferSubData(gl.ARRAY_BUFFER, 0, instData.subarray(0, instCount * 12));
      gl.drawArraysInstanced(gl.TRIANGLES, 0, 36, instCount);
      gl.bindVertexArray(null);
    }
  }

  function renderRadar(){
    if (!radarCtx || !radarCanvas) return;
    const W = radarCanvas.width, H = radarCanvas.height;
    const cx = W * 0.5, cy = H * 0.5;
    const scale = W / 48.0; // Arena is 44m wide
    radarCtx.clearRect(0, 0, W, H);

    // Dark tactical grid background
    radarCtx.fillStyle = 'rgba(10, 14, 18, 0.82)';
    radarCtx.fillRect(0, 0, W, H);

    // Draw map brushes footprint
    radarCtx.fillStyle = 'rgba(155, 170, 185, 0.28)';
    for (let i = 1; i < brushes.length; i++){
      const b = brushes[i];
      if (b.cy > 4.2) continue;
      const rx = cx + (b.cx - b.hx) * scale;
      const ry = cy + (b.cz - b.hz) * scale;
      radarCtx.fillRect(rx, ry, b.hx * 2 * scale, b.hz * 2 * scale);
    }

    // UAV sweep ring
    if (hudState.uavT > 0){
      const sweep = ((performance.now() * 0.0012) % 1) * (W * 0.55);
      radarCtx.strokeStyle = 'rgba(74, 222, 128, 0.45)';
      radarCtx.lineWidth = 1.5;
      radarCtx.beginPath();
      radarCtx.arc(cx, cy, sweep, 0, Math.PI * 2);
      radarCtx.stroke();
    }

    // Draw bots (always visible during UAV, or close-range radar pulse)
    for (let i = 0; i < bots.length; i++){
      const bt = bots[i];
      if (!bt.alive) continue;
      const dist = Math.hypot(bt.x - frameState.px, bt.z - frameState.pz);
      if (hudState.uavT > 0 || dist < 13.5){
        const bx = cx + bt.x * scale;
        const by = cy + bt.z * scale;
        radarCtx.fillStyle = '#ff3b30';
        radarCtx.beginPath();
        radarCtx.arc(bx, by, hudState.uavT > 0 ? 4.0 : 3.2, 0, Math.PI * 2);
        radarCtx.fill();
      }
    }

    // Draw player directional arrow
    const px = cx + frameState.px * scale;
    const py = cy + frameState.pz * scale;
    radarCtx.save();
    radarCtx.translate(px, py);
    radarCtx.rotate(frameState.yaw);
    radarCtx.fillStyle = '#38ef7d';
    radarCtx.beginPath();
    radarCtx.moveTo(0, -6);
    radarCtx.lineTo(4.5, 4.5);
    radarCtx.lineTo(0, 2.2);
    radarCtx.lineTo(-4.5, 4.5);
    radarCtx.closePath();
    radarCtx.fill();
    radarCtx.restore();
  }

  // DOM helpers
  const q = (sel)=> el.querySelector(sel);
  let fpsAccum = 0, fpsFrames = 0, fpsDisplay = 60, lastSimMs = 0.0;
  let killfeedItems = [];
  let popupText = '', popupTimer = 0;

  function pushKillfeed(text, isHeadshot){
    killfeedItems.unshift({ text, isHeadshot, ts: performance.now() });
    if (killfeedItems.length > 5) killfeedItems.pop();
    const kf = q('[data-snap-killfeed]');
    if (!kf) return;
    kf.innerHTML = killfeedItems.map(it =>
      `<div class="kf-row ${it.isHeadshot ? 'kf-hs' : ''}">${it.text}</div>`
    ).join('');
  }

  function showPopup(text){
    popupText = text;
    popupTimer = 1.4;
    const pop = q('[data-snap-popup]');
    if (pop){
      pop.textContent = text;
      pop.classList.add('is-active');
    }
  }

  function rumbleGamepad(weak, strong, ms){
    try {
      const pads = navigator.getGamepads ? navigator.getGamepads() : [];
      for (let i = 0; i < pads.length; i++){
        const p = pads[i];
        if (p && p.vibrationActuator && p.vibrationActuator.playEffect){
          p.vibrationActuator.playEffect('dual-rumble', {
            startDelay: 0, duration: ms, weakMagnitude: weak, strongMagnitude: strong
          }).catch(()=>{});
          break;
        }
      }
    } catch (_e){}
  }

  function updateBackendBadge(){
    const b = q('[data-snap-backend]');
    if (b) b.textContent = `${gpuBackend} • WasmGC`;
  }

  function syncOverlayVisibility(){
    const lobby = q('[data-snap-lobby]');
    const hud = q('[data-snap-hud]');
    const victory = q('[data-snap-victory]');
    const pauseEl = q('[data-snap-pause]');
    if (lobby) lobby.classList.toggle('is-hidden', frameState.mode !== 0);
    if (hud) hud.classList.toggle('is-hidden', frameState.mode !== 1);
    if (victory) victory.classList.toggle('is-hidden', frameState.mode !== 2);
    if (pauseEl){
      const paused = (frameState.mode === 1 && !pointerLocked && !gamepadConnected);
      pauseEl.classList.toggle('is-hidden', !paused);
    }
  }

  function updateHUD(dt){
    syncOverlayVisibility();

    // Update perf badge
    const perfEl = q('[data-snap-perf]');
    if (perfEl){
      perfEl.textContent = `${fpsDisplay} FPS • ${lastSimMs.toFixed(2)}ms Julia`;
    }

    const padBadge = q('[data-snap-pad-badge]');
    if (padBadge){
      padBadge.textContent = gamepadConnected ? `CONTROLLER: ${gamepadName.slice(0, 18)}` : 'KBM + CONTROLLER READY';
      padBadge.classList.toggle('is-pad', gamepadConnected);
    }

    if (frameState.mode === 2){
      const vs = q('[data-snap-victory-stats]');
      if (vs){
        const kd = hudState.deaths > 0 ? (hudState.kills / hudState.deaths).toFixed(2) : hudState.kills.toFixed(2);
        vs.textContent = `${hudState.kills} KILLS • ${hudState.deaths} DEATHS • ${kd} K/D • BEST STREAK ${hudState.bestStreak} • SCORE ${hudState.score}`;
      }
      return;
    }
    if (frameState.mode !== 1) return;

    // Ammo & Weapon
    const wName = q('[data-snap-weap-name]');
    const wTag  = q('[data-snap-weap-tag]');
    const magEl = q('[data-snap-mag]');
    const resEl = q('[data-snap-res]');
    if (wName) wName.textContent = WEAP_NAMES[frameState.weapon] || WEAP_NAMES[0];
    if (wTag)  wTag.textContent  = WEAP_TAGS[frameState.weapon] || WEAP_TAGS[0];
    if (magEl){
      magEl.textContent = String(hudState.mag);
      magEl.classList.toggle('is-low', hudState.mag <= 5);
    }
    if (resEl) resEl.textContent = `/ ${hudState.res}`;

    // Reload bar
    const relBar = q('[data-snap-reload-bar]');
    const relFill = q('[data-snap-reload-fill]');
    if (relBar && relFill){
      const reloading = hudState.reloadFrac > 0.001 && hudState.reloadFrac < 0.999;
      relBar.classList.toggle('is-active', reloading);
      if (reloading) relFill.style.width = `${Math.round(hudState.reloadFrac * 100)}%`;
    }

    // Score & Streak
    const kEl = q('[data-snap-kills]');
    const sEl = q('[data-snap-score]');
    const stEl = q('[data-snap-streak]');
    if (kEl) kEl.textContent = `${hudState.kills} / 30`;
    if (sEl) sEl.textContent = String(hudState.score);
    if (stEl) stEl.textContent = `${hudState.streak} STREAK`;

    // Killstreak pills
    const uavPill = q('[data-snap-uav-pill]');
    const strPill = q('[data-snap-strike-pill]');
    if (uavPill){
      uavPill.classList.toggle('is-ready', hudState.uavReady === 1);
      uavPill.classList.toggle('is-active', hudState.uavT > 0);
      uavPill.textContent = hudState.uavT > 0 ? `[4] UAV ACTIVE ${Math.ceil(hudState.uavT)}s` : (hudState.uavReady ? '[4] UAV READY' : '3 KILLS • UAV');
    }
    if (strPill){
      strPill.classList.toggle('is-ready', hudState.strikeReady === 1);
      strPill.textContent = hudState.strikeReady ? '[5] ORBITAL READY' : '5 KILLS • STRIKE';
    }

    // Crosshair spread & sniper scope
    const xhair = q('[data-snap-crosshair]');
    const scope = q('[data-snap-scope]');
    const scoped = (frameState.weapon === 1 && frameState.ads > 0.82);
    if (scope) scope.classList.toggle('is-active', scoped);
    if (xhair){
      xhair.style.opacity = scoped ? '0' : String(Math.max(0.18, 1.0 - frameState.ads * 0.72));
      const gap = Math.round(7 + (1.0 - frameState.ads) * 10 + frameState.recoilK * 14 + (frameState.sprinting ? 9 : 0));
      xhair.style.setProperty('--xh-gap', `${gap}px`);
    }

    // Hitmarker X
    const hm = q('[data-snap-hitmarker]');
    if (hm){
      hm.classList.toggle('is-active', hudState.hitT > 0);
      hm.classList.toggle('is-kill', hudState.hitKind >= 3);
      hm.classList.toggle('is-head', hudState.hitKind === 2 || hudState.hitKind === 4);
    }

    // Blood / damage vignette & respawn banner
    const vig = q('[data-snap-vignette]');
    if (vig){
      const lowHp = Math.max(0, (70 - frameState.hp) / 70) * 0.65;
      const alpha = Math.min(0.88, Math.max(lowHp, frameState.hurt * 1.1));
      vig.style.opacity = alpha.toFixed(3);
    }
    const resp = q('[data-snap-respawn]');
    if (resp){
      resp.classList.toggle('is-active', frameState.respawnT > 0);
      if (frameState.respawnT > 0) resp.textContent = `ELIMINATED — REDEPLOYING IN ${frameState.respawnT.toFixed(1)}s`;
    }

    // Score popup decay
    if (popupTimer > 0){
      popupTimer -= dt;
      if (popupTimer <= 0){
        const pop = q('[data-snap-popup]');
        if (pop) pop.classList.remove('is-active');
      }
    }

    // Scoreboard (Tab)
    const sb = q('[data-snap-scoreboard]');
    if (sb){
      sb.classList.toggle('is-active', showScoreboard);
      if (showScoreboard){
        const tbody = q('[data-snap-sb-body]');
        if (tbody){
          const rows = [{ name: prefs.callsign + ' (YOU)', k: hudState.kills, d: hudState.deaths, s: hudState.score, self: true }];
          for (let i = 0; i < bots.length; i++){
            rows.push({ name: BOT_NAMES[i], k: bots[i].kills, d: bots[i].deaths, s: bots[i].kills * 100, self: false });
          }
          rows.sort((a,b)=> b.s - a.s);
          tbody.innerHTML = rows.map(r =>
            `<tr class="${r.self ? 'sb-self' : ''}"><td>${r.name}</td><td>${r.k}</td><td>${r.d}</td><td>${r.s}</td></tr>`
          ).join('');
        }
      }
    }

    // Fire procedural audio + haptics + killfeed events from Julia tick
    if (hudState.evShot > 0){
      audio.playShot(hudState.evShot - 1);
      rumbleGamepad(0.25, hudState.evShot === 2 ? 0.65 : 0.25, 75);
    }
    if (hudState.evHit > 0){
      audio.playHitmarker(hudState.evHit);
      if (hudState.evHit >= 3 && hudState.evKillBot >= 0){
        const bname = BOT_NAMES[hudState.evKillBot] || 'BOT';
        const hs = (hudState.evHit === 4);
        pushKillfeed(`${prefs.callsign} ${hs ? '⌖' : '▸'} ${bname}`, hs);
        showPopup(hs ? '+150 HEADSHOT' : '+100 ELIMINATION');
      }
    }
    if (hudState.evReload > 0) audio.playReload();
    if (hudState.evHurt > 0){ audio.playHurt(); rumbleGamepad(0.55, 0.45, 110); }
    if (hudState.evStep > 0) audio.playStep();
    if (hudState.evStreak > 0){
      audio.playStreak(hudState.evStreak);
      if (hudState.evStreak === 1) showPopup('UAV RECON READY — PRESS [4]');
      else if (hudState.evStreak === 2) showPopup('UAV ONLINE — HOSTILES REVEALED');
      else if (hudState.evStreak === 3) showPopup('ORBITAL STRIKE READY — PRESS [5]');
      else if (hudState.evStreak === 4) showPopup('ORBITAL PRECISION STRIKE INBOUND');
    }
    if (hudState.evDied > 0){
      pushKillfeed(`HOSTILE ▸ ${prefs.callsign}`, false);
    }

    renderRadar();
  }

  function pollGamepad(dt){
    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    let pad = null;
    for (let i = 0; i < pads.length; i++){
      if (pads[i] && pads[i].connected){ pad = pads[i]; break; }
    }
    if (!pad){
      gamepadConnected = false;
      return { mf:0, mr:0, dy:0, dp:0, jump:0, crouch:0, sprint:0, fire:0, ads:0, reload:0, usingPad:false };
    }
    gamepadConnected = true;
    gamepadName = pad.id || 'GAMEPAD';

    // Deadzone + classic 2009 exponential response curve
    const dz = 0.14;
    const axisCurve = (v)=>{
      const av = Math.abs(v);
      if (av < dz) return 0;
      const n = (av - dz) / (1 - dz);
      return Math.sign(v) * (0.35 * n + 0.65 * n * n);
    };

    const lx = axisCurve(pad.axes[0] || 0);
    const ly = axisCurve(pad.axes[1] || 0);
    const rx = axisCurve(pad.axes[2] || 0);
    const ry = axisCurve(pad.axes[3] || 0);

    const b = pad.buttons || [];
    const pressed = (idx)=> !!(b[idx] && (b[idx].pressed || b[idx].value > 0.35));

    const padA = pressed(0);
    const padB = pressed(1);
    const padX = pressed(2);
    const padY = pressed(3);
    const padLT = pressed(6);
    const padRT = pressed(7);
    const padStart = pressed(9);
    const padL3 = pressed(10);
    const padDpadU = pressed(12);
    const padDpadR = pressed(15);

    if (frameState.mode !== 1 && (padA && !prevPadA || padStart && !prevPadStart)){
      deployMatch();
    }
    if (frameState.mode === 1){
      if (padY && !prevPadY) pendingWeapon = (frameState.weapon + 1) % 3;
      if (padDpadR && !prevPadDpadR) pendingStreak = 1;
      if (padDpadU && !prevPadDpadU) pendingStreak = 2;
    }
    prevPadA = padA; prevPadY = padY; prevPadStart = padStart;
    prevPadDpadR = padDpadR; prevPadDpadU = padDpadU;

    const adsSensScale = padLT ? (frameState.weapon === 1 ? 0.35 : 0.62) : 1.0;
    return {
      mf: -ly,
      mr: lx,
      dy: rx * prefs.padSens * adsSensScale * dt,
      dp: -ry * prefs.padSens * 0.78 * adsSensScale * dt,
      jump: padA ? 1 : 0,
      crouch: padB ? 1 : 0,
      sprint: padL3 ? 1 : 0,
      fire: padRT ? 1 : 0,
      ads: padLT ? 1 : 0,
      reload: padX ? 1 : 0,
      usingPad: true,
    };
  }

  function deployMatch(){
    audio.ensure();
    if (wasmEx && wasmEx.snap_start_match){
      wasmEx.snap_start_match(prefs.selectedWeapon);
    }
    killfeedItems = [];
    const kf = q('[data-snap-killfeed]');
    if (kf) kf.innerHTML = '';
    if (canvas && canvas.requestPointerLock && !gamepadConnected){
      try { canvas.requestPointerLock(); } catch (_e){}
    }
  }

  function frame(ts){
    if (destroyed) return;
    if (!lastTs) lastTs = ts;
    const dt = Math.min(0.05, Math.max(0.001, (ts - lastTs) / 1000));
    lastTs = ts;

    fpsAccum += dt; fpsFrames++;
    if (fpsAccum >= 0.4){
      fpsDisplay = Math.round(fpsFrames / fpsAccum);
      fpsAccum = 0; fpsFrames = 0;
    }

    const gp = pollGamepad(dt);
    let mf = gp.mf, mr = gp.mr;
    if (keys['KeyW'] || keys['ArrowUp'])    mf += 1;
    if (keys['KeyS'] || keys['ArrowDown'])  mf -= 1;
    if (keys['KeyD'] || keys['ArrowRight']) mr += 1;
    if (keys['KeyA'] || keys['ArrowLeft'])  mr -= 1;

    const adsScale = mouseAds ? (frameState.weapon === 1 ? 0.35 : 0.65) : 1.0;
    const dyaw = pendingMouseDx * prefs.mouseSens * adsScale + gp.dy;
    const dpitch = -pendingMouseDy * prefs.mouseSens * adsScale + gp.dp;
    pendingMouseDx = 0; pendingMouseDy = 0;

    const activeInput = (frameState.mode === 1 && (pointerLocked || gp.usingPad));
    const btnJump   = activeInput ? ((keys['Space'] || gp.jump) ? 1 : 0) : 0;
    const btnCrouch = activeInput ? ((keys['KeyC'] || keys['ControlLeft'] || gp.crouch) ? 1 : 0) : 0;
    const btnSprint = activeInput ? ((keys['ShiftLeft'] || keys['ShiftRight'] || gp.sprint) ? 1 : 0) : 0;
    const btnFire   = activeInput ? ((mouseFire || gp.fire) ? 1 : 0) : 0;
    const btnAds    = activeInput ? ((mouseAds || gp.ads) ? 1 : 0) : 0;
    const btnReload = activeInput ? ((keys['KeyR'] || gp.reload) ? 1 : 0) : 0;
    const rw = activeInput ? pendingWeapon : -1;
    const rs = activeInput ? pendingStreak : 0;
    pendingWeapon = -1; pendingStreak = 0;

    const aimAssist = (activeInput && gp.usingPad) ? prefs.aimAssist : 0.0;

    if (wasmEx && wasmEx.snap_tick){
      const t0 = performance.now();
      wasmEx.snap_tick(
        dt,
        activeInput ? mf : 0.0,
        activeInput ? mr : 0.0,
        activeInput ? dyaw : 0.0,
        activeInput ? dpitch : 0.0,
        btnJump, btnCrouch, btnSprint, btnFire, btnAds, btnReload, rw, rs, aimAssist
      );
      lastSimMs = performance.now() - t0;
    }

    renderFrame();
    updateHUD(dt);
    rafId = window.requestAnimationFrame(frame);
  }

  io._snapMount = function(ex){
    wasmEx = ex;
    if (wasmEx.snap_init_map){
      wasmEx.snap_init_map();
    }
    initRenderer();

    // Bind lobby/HUD controls
    const deployBtn = q('[data-snap-deploy]');
    const redeployBtn = q('[data-snap-redeploy]');
    const resumeBtn = q('[data-snap-resume]');
    const menuBtn = q('[data-snap-menu]');
    const fovInput = q('[data-snap-fov]');
    const fovVal = q('[data-snap-fov-val]');
    const sensInput = q('[data-snap-sens]');
    const sensVal = q('[data-snap-sens-val]');
    const weapBtns = el.querySelectorAll('[data-snap-loadout]');

    const onDeploy = (ev)=>{ ev.preventDefault(); deployMatch(); };
    const onResume = (ev)=>{
      ev.preventDefault();
      audio.ensure();
      if (canvas && canvas.requestPointerLock) try { canvas.requestPointerLock(); } catch(_e){}
    };
    const onMenu = (ev)=>{
      ev.preventDefault();
      if (document.pointerLockElement) document.exitPointerLock();
      if (wasmEx && wasmEx.snap_set_mode) wasmEx.snap_set_mode(0);
    };
    if (deployBtn) deployBtn.addEventListener('click', onDeploy);
    if (redeployBtn) redeployBtn.addEventListener('click', onDeploy);
    if (resumeBtn) resumeBtn.addEventListener('click', onResume);
    if (menuBtn) menuBtn.addEventListener('click', onMenu);

    weapBtns.forEach(btn => {
      btn.addEventListener('click', ()=>{
        const wid = parseInt(btn.getAttribute('data-snap-loadout') || '0', 10);
        prefs.selectedWeapon = wid;
        weapBtns.forEach(b => b.classList.toggle('is-selected', b === btn));
      });
    });

    if (fovInput){
      fovInput.addEventListener('input', ()=>{
        prefs.fov = parseInt(fovInput.value, 10) || 82;
        if (fovVal) fovVal.textContent = `${prefs.fov}°`;
      });
    }
    if (sensInput){
      sensInput.addEventListener('input', ()=>{
        const v = parseFloat(sensInput.value) || 2.2;
        prefs.mouseSens = v * 0.001;
        if (sensVal) sensVal.textContent = v.toFixed(1);
      });
    }

    const onKeyDown = (ev)=>{
      if (ev.target && (ev.target.tagName === 'INPUT' || ev.target.tagName === 'TEXTAREA')) return;
      keys[ev.code] = true;
      if (ev.code === 'Tab'){ ev.preventDefault(); showScoreboard = true; }
      if (frameState.mode === 1){
        if (ev.code === 'Digit1') pendingWeapon = 0;
        else if (ev.code === 'Digit2') pendingWeapon = 1;
        else if (ev.code === 'Digit3') pendingWeapon = 2;
        else if (ev.code === 'Digit4') pendingStreak = 1;
        else if (ev.code === 'Digit5') pendingStreak = 2;
      }
    };
    const onKeyUp = (ev)=>{
      keys[ev.code] = false;
      if (ev.code === 'Tab') showScoreboard = false;
    };
    const onMouseMove = (ev)=>{
      if (pointerLocked){
        pendingMouseDx += ev.movementX || 0;
        pendingMouseDy += ev.movementY || 0;
      }
    };
    const onMouseDown = (ev)=>{
      if (frameState.mode !== 1) return;
      if (!pointerLocked){
        if (ev.target === canvas && canvas.requestPointerLock){
          audio.ensure();
          try { canvas.requestPointerLock(); } catch(_e){}
        }
        return;
      }
      if (ev.button === 0) mouseFire = true;
      if (ev.button === 2) mouseAds = true;
    };
    const onMouseUp = (ev)=>{
      if (ev.button === 0) mouseFire = false;
      if (ev.button === 2) mouseAds = false;
    };
    const onWheel = (ev)=>{
      if (frameState.mode === 1 && pointerLocked){
        pendingWeapon = (frameState.weapon + (ev.deltaY > 0 ? 1 : 2)) % 3;
      }
    };
    const onContext = (ev)=>{ if (frameState.mode === 1) ev.preventDefault(); };
    const onLockChange = ()=>{
      pointerLocked = (document.pointerLockElement === canvas);
      if (!pointerLocked){ mouseFire = false; mouseAds = false; }
      syncOverlayVisibility();
    };

    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('keyup', onKeyUp);
    window.addEventListener('mousemove', onMouseMove);
    window.addEventListener('mousedown', onMouseDown);
    window.addEventListener('mouseup', onMouseUp);
    window.addEventListener('wheel', onWheel, { passive: true });
    window.addEventListener('contextmenu', onContext);
    document.addEventListener('pointerlockchange', onLockChange);

    rafId = window.requestAnimationFrame(frame);

    return function cleanup(){
      destroyed = true;
      if (rafId) window.cancelAnimationFrame(rafId);
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('keyup', onKeyUp);
      window.removeEventListener('mousemove', onMouseMove);
      window.removeEventListener('mousedown', onMouseDown);
      window.removeEventListener('mouseup', onMouseUp);
      window.removeEventListener('wheel', onWheel);
      window.removeEventListener('contextmenu', onContext);
      document.removeEventListener('pointerlockchange', onLockChange);
      if (gpuDepthTex) try { gpuDepthTex.destroy(); } catch(_e){}
    };
  };

  return {
    snap_host: {
      push_brush: function(idx, cx, cy, cz, hx, hy, hz, mat){
        brushes[idx] = { cx, cy, cz, hx, hy, hz, mat };
      },
      set_frame: function(mode, px, py, pz, yaw, pitch, eyeH, weapon, ads, recoilP, recoilK, bob, sprinting, muzzle, hp, hurt, hurtDir, respawnT){
        frameState.mode = mode;
        frameState.px = px; frameState.py = py; frameState.pz = pz;
        frameState.yaw = yaw; frameState.pitch = pitch; frameState.eyeH = eyeH;
        frameState.weapon = weapon; frameState.ads = ads;
        frameState.recoilP = recoilP; frameState.recoilK = recoilK;
        frameState.bob = bob; frameState.sprinting = sprinting; frameState.muzzle = muzzle;
        frameState.hp = hp; frameState.hurt = hurt; frameState.hurtDir = hurtDir; frameState.respawnT = respawnT;
      },
      set_hud: function(mag, res, reloadFrac, hitT, hitKind, kills, deaths, score, streak, bestStreak, uavReady, uavT, strikeReady, evShot, evHit, evReload, evHurt, evStreak, evKillBot, evDied, evStep){
        hudState.mag = mag; hudState.res = res; hudState.reloadFrac = reloadFrac;
        hudState.hitT = hitT; hudState.hitKind = hitKind;
        hudState.kills = kills; hudState.deaths = deaths; hudState.score = score;
        hudState.streak = streak; hudState.bestStreak = bestStreak;
        hudState.uavReady = uavReady; hudState.uavT = uavT; hudState.strikeReady = strikeReady;
        hudState.evShot = evShot; hudState.evHit = evHit; hudState.evReload = evReload;
        hudState.evHurt = evHurt; hudState.evStreak = evStreak;
        hudState.evKillBot = evKillBot; hudState.evDied = evDied; hudState.evStep = evStep;
      },
      set_bot: function(idx, alive, x, y, z, yaw, hp, anim, flash, kills, deaths){
        const bt = bots[idx];
        if (!bt) return;
        bt.alive = alive; bt.x = x; bt.y = y; bt.z = z;
        bt.yaw = yaw; bt.hp = hp; bt.anim = anim; bt.flash = flash;
        bt.kills = kills; bt.deaths = deaths;
      },
      set_tracer: function(idx, kind, ttl, x0, y0, z0, x1, y1, z1){
        const tr = tracers[idx];
        if (!tr) return;
        tr.kind = kind; tr.ttl = ttl;
        tr.x0 = x0; tr.y0 = y0; tr.z0 = z0;
        tr.x1 = x1; tr.y1 = y1; tr.z1 = z1;
      },
    }
  };
};
})();
"""
end

function _snap_hydrate_js(_analysis, _sig_idx, component_name)::Vector{String}
    if component_name != "PlayArena"
        return String[]
    end
    return String[
        "if(_io&&typeof _io._snapMount==='function'){island._therapyUnsubs.push(_io._snapMount(ex));}",
    ]
end

function register_snap_host_extension!()
    Therapy.register_host_extension!(Therapy.HostExtension(
        name = "SnapEngine",
        host_modules = ["snap_host"],
        runtime_js = _snap_runtime_js,
        phase2_exprs = _snap_phase2_exprs,
        hydrate_js = _snap_hydrate_js,
    ))
end

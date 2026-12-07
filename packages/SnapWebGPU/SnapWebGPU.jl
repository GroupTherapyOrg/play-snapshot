# SnapWebGPU.jl - Owned WebGPU (WGSL) + WebGL2 + Xbox 360 MW2 UX/HUD + Gamepad + WebAudio HostExtension

function _snap_phase2_exprs(analysis, _sig_idx, _island_mod)
    if !occursin("data-snap-arena", analysis.html)
        return (Expr[], Expr[])
    end

    p2 = Expr[
        quote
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
                bob::Float64, sprinting::Int32, stance::Int32, muzzle::Float64,
                hp::Float64, hurt::Float64, hurt_dir::Float64, respawn_t::Float64,
                match_t::Float64,
            )::Cvoid = ccall(
                (:set_frame, "snap_host"),
                Cvoid,
                (Int32, Float64, Float64, Float64, Float64, Float64, Float64, Int32, Float64, Float64, Float64, Float64, Int32, Int32, Float64, Float64, Float64, Float64, Float64, Float64),
                mode, px, py, pz, yaw, pitch, eye_h, weapon, ads, recoil_p, recoil_k, bob, sprinting, stance, muzzle, hp, hurt, hurt_dir, respawn_t, match_t,
            )

            @noinline _sh_set_hud(
                mag::Int32, mag_cap::Int32, res::Int32, reload_frac::Float64,
                hit_t::Float64, hit_kind::Int32,
                kills::Int32, deaths::Int32, score::Int32, streak::Int32, best_streak::Int32,
                uav_ready::Int32, uav_t::Float64, strike_ready::Int32,
                ev_shot::Int32, ev_hit::Int32, ev_reload::Int32, ev_hurt::Int32,
                ev_streak::Int32, ev_kill_bot::Int32, ev_died::Int32, ev_step::Int32, ev_medal::Int32,
            )::Cvoid = ccall(
                (:set_hud, "snap_host"),
                Cvoid,
                (Int32, Int32, Int32, Float64, Float64, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Float64, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32),
                mag, mag_cap, res, reload_frac, hit_t, hit_kind, kills, deaths, score, streak, best_streak, uav_ready, uav_t, strike_ready,
                ev_shot, ev_hit, ev_reload, ev_hurt, ev_streak, ev_kill_bot, ev_died, ev_step, ev_medal,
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

            Base.@ccallable "snap_set_loadout" function _snap_set_loadout(
                weapon_id::Int32, perk1::Int32, perk2::Int32, perk3::Int32,
            )::Int32
                @noinline
                st = _SNAP_STATE
                Main.snap_set_loadout!(st, weapon_id, perk1, perk2, perk3)
                return weapon_id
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
                btn_stance::Int32,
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
                    btn_jump, btn_stance, btn_sprint, btn_fire, btn_ads, btn_reload,
                    req_weapon, req_streak,
                )

                _sh_set_frame(
                    st.mode,
                    st.px, st.py, st.pz,
                    st.yaw, st.pitch, st.eye_h,
                    st.weapon, st.ads, st.recoil_pitch, st.recoil_kick,
                    st.bob_phase, st.sprinting, st.stance, st.muzzle_flash,
                    st.hp, st.hurt_flash, st.hurt_dir, st.respawn_timer,
                    st.match_time,
                )

                widx = Int(st.weapon) + 1
                @inbounds mag = st.ammo_mag[widx]
                @inbounds res = st.ammo_res[widx]
                mcap = Main.weap_mag_cap(st.weapon)
                rfrac = st.reload_timer > 0.0 && st.reload_dur > 0.0 ? (1.0 - st.reload_timer / st.reload_dur) : 0.0
                _sh_set_hud(
                    mag, mcap, res, rfrac,
                    st.hit_timer, st.hit_kind,
                    st.kills, st.deaths, st.score, st.streak, st.best_streak,
                    st.uav_ready, st.uav_timer, st.strike_ready,
                    st.ev_shot, st.ev_hit, st.ev_reload, st.ev_hurt,
                    st.ev_streak, st.ev_kill_bot, st.ev_player_died, st.ev_footstep, st.ev_medal,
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
        :(_snap_set_loadout(Int32(0), Int32(0), Int32(0), Int32(0))),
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

// Exact IW4 cg_fov = 65 (4:3 horizontal) -> vertical FOV = 50.534 deg (Hor+ 80.17 deg on 16:9)
const IW4_VFOV_DEFAULT = 2 * Math.atan(Math.tan(65 * Math.PI / 360) * 0.75) * 180 / Math.PI;
const IW4_VFOV_ADS_AR  = 39.5;
const IW4_VFOV_ADS_SMG = 42.5;
const IW4_VFOV_SCOPE   = 2 * Math.atan(Math.tan(15 * Math.PI / 360) * 0.75) * 180 / Math.PI; // Exact Marvel4 15 deg Hor+ sniper scope

// Exact MW2 1-10 Look Sensitivity Scale (Default = 2 Medium)
const MW2_SENS_LABELS = [
  '', '1 (Low)', '2 (Medium)', '3', '4 (High)', '5', '6', '7', '8 (Very High)', '9', '10 (Insane)'
];

const BOT_PROFILES = [
  { tag:'IW4X', name:'GHOST-01', rank:70, prestige:10, title:'JOINED THE CLUB', motto:'PRECISION SNIPER' },
  { tag:'SNAP', name:'VIPER-02', rank:64, prestige:4,  title:'HEADHUNTER',      motto:'FLANK SPECIALIST' },
  { tag:'SNAP',   name:'APEX-03',  rank:70, prestige:9,  title:'THE DESTROYER',   motto:'CQB BREACHER' },
  { tag:'WASM', name:'RECON-04', rank:52, prestige:2,  title:'SILENT STRIKE',   motto:'MID-TOWER WATCH' },
  { tag:'GPU',  name:'TITAN-05', rank:70, prestige:7,  title:'UNSTOPPABLE',     motto:'HEAVY ASSAULT' },
  { tag:'JL',   name:'ECHO-06',  rank:45, prestige:1,  title:'HIGH COMMAND',    motto:'TACTICAL SUPPORT' },
];

const WEAPON_SPECS = [
  {
    id:0, name:'M4 CARBINE', fullName:'M4 CARBINE', cls:'ASSAULT RIFLE',
    desc:'Fully automatic, all purpose carbine. 857 RPM • 30–20 dmg • 0.25s base ADS.',
    stats:{ acc:78, dmg:52, rng:74, rof:82, mob:76 },
  },
  {
    id:1, name:'INTERCEPTOR', fullName:'INTERCEPTOR .408', cls:'SNIPER RIFLE',
    desc:'Bolt-action .408 precision rifle. 1-shot chest/head (1.5x) • 267ms ADS w/ Sleight of Hand Pro.',
    stats:{ acc:94, dmg:96, rng:98, rof:24, mob:70 },
  },
  {
    id:2, name:'UMP-45', fullName:'UMP-45 COMPACT', cls:'SUBMACHINE GUN',
    desc:'Heavy .45 submachine gun. 3-shot kill at any range • 100% movement mobility.',
    stats:{ acc:70, dmg:68, rng:58, rof:68, mob:94 },
  },
];

const PERK1_LIST = [
  { id:0, name:'SLEIGHT OF HAND PRO', desc:'50% faster reloading and +50% faster Aim Down Sights (267ms quickscope).' },
  { id:1, name:'MARATHON',            desc:'Unlimited sprint stamina across all 3 lanes.' },
];
const PERK2_LIST = [
  { id:0, name:'STOPPING POWER', desc:'Increased bullet damage (1.4x multiplier).' },
  { id:1, name:'LIGHTWEIGHT',    desc:'Move 7% faster in all stances.' },
];
const PERK3_LIST = [
  { id:0, name:'STEADY AIM', desc:'Increased hip-fire accuracy (0.65x spread).' },
  { id:1, name:'NINJA',      desc:'Silent footsteps while moving and sprinting.' },
];

const MEDAL_LABELS = [
  '', 'FIRST BLOOD  +100', 'HEADSHOT  +100', 'DOUBLE KILL  +100', 'MULTI KILL  +200', 'QUICKSCOPE  +150'
];

function buildUnitCubeVerts(){
  const faces = [
    { n:[0,0,1],  v:[[-1,-1,1],[1,-1,1],[1,1,1], [-1,-1,1],[1,1,1],[-1,1,1]] },
    { n:[0,0,-1], v:[[1,-1,-1],[-1,-1,-1],[-1,1,-1], [1,-1,-1],[-1,1,-1],[1,1,-1]] },
    { n:[1,0,0],  v:[[1,-1,1],[1,-1,-1],[1,1,-1], [1,-1,1],[1,1,-1],[1,1,1]] },
    { n:[-1,0,0], v:[[-1,-1,-1],[-1,-1,1],[-1,1,1], [-1,-1,-1],[-1,1,1],[-1,1,-1]] },
    { n:[0,1,0],  v:[[-1,1,1],[1,1,1],[1,1,-1], [-1,1,1],[1,1,-1],[-1,1,-1]] },
    { n:[0,-1,0], v:[[-1,-1,-1],[1,-1,-1],[1,-1,1], [-1,-1,-1],[1,-1,1],[-1,-1,1]] },
  ];
  const out = new Float32Array(36 * 6);
  let k = 0;
  for (let f = 0; f < faces.length; f++){
    const fc = faces[f];
    for (let i = 0; i < 6; i++){
      out[k++]=fc.v[i][0]; out[k++]=fc.v[i][1]; out[k++]=fc.v[i][2];
      out[k++]=fc.n[0];    out[k++]=fc.n[1];    out[k++]=fc.n[2];
    }
  }
  return out;
}

function mat4Perspective(vFovRad, aspect, near, far, zeroToOne){
  const f = 1.0 / Math.tan(vFovRad * 0.5);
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
  let xx = zz, xy = 0, xz = -zx;
  let xl = Math.hypot(xx, xy, xz) || 1;
  xx /= xl; xz /= xl;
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

function mat4Ortho(l, r, b, t, n, f){
  const m = new Float32Array(16);
  m[0] = 2 / (r - l);
  m[5] = 2 / (t - b);
  m[10] = 1 / (n - f);
  m[12] = (l + r) / (l - r);
  m[13] = (b + t) / (b - t);
  m[14] = n / (n - f);
  m[15] = 1;
  return m;
}

function mat4Invert(a){
  const out = new Float32Array(16);
  const a00=a[0],a01=a[1],a02=a[2],a03=a[3],a10=a[4],a11=a[5],a12=a[6],a13=a[7];
  const a20=a[8],a21=a[9],a22=a[10],a23=a[11],a30=a[12],a31=a[13],a32=a[14],a33=a[15];
  const b00=a00*a11-a01*a10, b01=a00*a12-a02*a10, b02=a00*a13-a03*a10;
  const b03=a01*a12-a02*a11, b04=a01*a13-a03*a11, b05=a02*a13-a03*a12;
  const b06=a20*a31-a21*a30, b07=a20*a32-a22*a30, b08=a20*a33-a23*a30;
  const b09=a21*a32-a22*a31, b10=a21*a33-a23*a31, b11=a22*a33-a23*a32;
  let det = b00*b11 - b01*b10 + b02*b09 + b03*b08 - b04*b07 + b05*b06;
  if (!det) return out;
  det = 1.0 / det;
  out[0]=(a11*b11-a12*b10+a13*b09)*det; out[1]=(a02*b10-a01*b11-a03*b09)*det;
  out[2]=(a31*b05-a32*b04+a33*b03)*det; out[3]=(a22*b04-a21*b05-a23*b03)*det;
  out[4]=(a12*b08-a10*b11-a13*b07)*det; out[5]=(a00*b11-a02*b08+a03*b07)*det;
  out[6]=(a32*b02-a30*b05-a33*b01)*det; out[7]=(a20*b05-a22*b02+a23*b01)*det;
  out[8]=(a10*b10-a11*b08+a13*b06)*det; out[9]=(a01*b08-a00*b10-a03*b06)*det;
  out[10]=(a30*b04-a31*b02+a33*b00)*det; out[11]=(a21*b02-a20*b04-a23*b00)*det;
  out[12]=(a11*b07-a10*b09-a12*b06)*det; out[13]=(a00*b09-a01*b07+a02*b06)*det;
  out[14]=(a31*b01-a30*b03-a32*b00)*det; out[15]=(a20*b03-a21*b01+a22*b00)*det;
  return out;
}

function mat4FromCamBasis(cx, cy, cz, rx, ry, rz, ux, uy, uz, bx, by, bz){
  const m = new Float32Array(16);
  m[0]=rx; m[1]=ry; m[2]=rz; m[3]=0;
  m[4]=ux; m[5]=uy; m[6]=uz; m[7]=0;
  m[8]=bx; m[9]=by; m[10]=bz; m[11]=0;
  m[12]=cx; m[13]=cy; m[14]=cz; m[15]=1;
  return m;
}

function mat4LocalEuler(tx, ty, tz, rx, ry, rz){
  const cx=Math.cos(rx), sx=Math.sin(rx);
  const cy=Math.cos(ry), sy=Math.sin(ry);
  const cz=Math.cos(rz), sz=Math.sin(rz);
  // R = Ry * Rx * Rz (column-major)
  const m = new Float32Array(16);
  m[0] = cy*cz + sy*sx*sz;
  m[1] = cx*sz;
  m[2] = -sy*cz + cy*sx*sz;
  m[3] = 0;
  m[4] = -cy*sz + sy*sx*cz;
  m[5] = cx*cz;
  m[6] = sy*sz + cy*sx*cz;
  m[7] = 0;
  m[8] = sy*cx;
  m[9] = -sx;
  m[10] = cy*cx;
  m[11] = 0;
  m[12] = tx; m[13] = ty; m[14] = tz; m[15] = 1;
  return m;
}

const MAX_INSTANCES = 1024;
const MAX_VM_INSTANCES = 160;
const SHADOW_SIZE = 2048;

const WGSL_SHADER = `
struct Uniforms {
  viewProj      : mat4x4<f32>,
  invViewProj   : mat4x4<f32>,
  lightViewProj : mat4x4<f32>,
  camPos        : vec4<f32>,  // xyz = eye, w = timeSec
  sunDir        : vec4<f32>,  // xyz = normalized sun dir, w = shadowBias
  fogColor      : vec4<f32>,  // rgb = fog/horizon color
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

fn instTransform(pos : vec3<f32>, norm : vec3<f32>, iPosYaw : vec4<f32>, iSclPit : vec4<f32>) -> array<vec3<f32>, 2> {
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

// ---- PASS 2A: PROCEDURAL LINEAR HDR DESERT SKYBOX + SUN + MIE SCATTERING ----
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

@fragment
fn fs_sky(inp : SkyOut) -> @location(0) vec4<f32> {
  let nearP = u.invViewProj * vec4<f32>(inp.ndc, 0.0, 1.0);
  let farP  = u.invViewProj * vec4<f32>(inp.ndc, 1.0, 1.0);
  let dir = normalize(farP.xyz / farP.w - nearP.xyz / nearP.w);
  let L = normalize(u.sunDir.xyz);
  let up = clamp(dir.y, -0.3, 1.0);

  // Linear HDR sunlit arid desert sky: deep azure zenith -> warm sunlit sand haze horizon
  let zenith  = vec3<f32>(0.10, 0.24, 0.48);
  let midSky  = vec3<f32>(0.36, 0.45, 0.52);
  let horizon = vec3<f32>(0.82, 0.66, 0.46);
  let ground  = vec3<f32>(0.38, 0.30, 0.20);

  var col = mix(horizon, midSky, smoothstep(0.0, 0.24, max(up, 0.0)));
  col = mix(col, zenith, smoothstep(0.18, 0.82, max(up, 0.0)));
  if (up < 0.0) { col = mix(horizon, ground, smoothstep(0.0, -0.22, up)); }

  // High altitude sunlit desert cirrus clouds
  if (dir.y > 0.03) {
    let cuv = dir.xz / (dir.y + 0.16) * 1.15 + vec2<f32>(u.camPos.w * 0.006, -u.camPos.w * 0.002);
    let cl = smoothstep(0.48, 0.78, fbm2(cuv * 1.9));
    let cFade = smoothstep(0.03, 0.20, dir.y) * (1.0 - smoothstep(0.55, 0.95, dir.y));
    let sunLit = mix(vec3<f32>(0.68, 0.62, 0.54), vec3<f32>(1.45, 1.24, 0.96), pow(max(dot(dir, L), 0.0), 2.5));
    col = mix(col, sunLit, cl * cFade * 0.46);
  }

  // Blazing linear HDR desert sun disk + Mie atmospheric scattering halo (blooms in PASS 4!)
  let sunCos = max(dot(dir, L), 0.0);
  let mie = pow(sunCos, 5.0) * 0.28 + pow(sunCos, 36.0) * 0.75;
  let disk = smoothstep(0.9985, 0.9995, sunCos) * 4.2;
  col += vec3<f32>(1.15, 0.88, 0.58) * mie + vec3<f32>(1.8, 1.55, 1.15) * disk;

  // Far hazy mountain range behind our 3D Blender desert mesas
  let hdir = normalize(vec2<f32>(dir.x, dir.z) + vec2<f32>(0.0001));
  let m1 = fbm2(hdir * 2.8 + vec2<f32>(4.0, 1.2));
  let mesaH = 0.022 + clamp(m1 - 0.34, 0.0, 0.45) * 0.19;
  if (dir.y < mesaH && dir.y > -0.15) {
    let ridge = smoothstep(mesaH, mesaH - 0.006, dir.y);
    let mesaCol = mix(vec3<f32>(0.62, 0.50, 0.37), vec3<f32>(0.42, 0.33, 0.24), smoothstep(mesaH, 0.0, dir.y));
    col = mix(col, mesaCol, ridge * 0.78);
  }

  return vec4<f32>(col, 1.0);
}

// ---- PASS 2B / 2C: UNITY-HDRP PBR + 512x512 TRI-PLANAR NORMAL MAPS + 16-TAP VOGEL SHADOWS ----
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
  let normalOff = N * (0.042 + (1.0 - ndl) * 0.055);
  let lp = u.lightViewProj * vec4<f32>(wp + normalOff, 1.0);
  let ndc = lp.xyz / lp.w;
  let uv = vec2<f32>(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
  let z = ndc.z;
  let inBounds = uv.x >= 0.002 && uv.x <= 0.998 && uv.y >= 0.002 && uv.y <= 0.998 && z >= 0.0 && z <= 1.0;
  let texel = 1.0 / 2048.0;
  let rotAng = ign(fragXY) * 6.2831853;
  let radius = 2.6 * texel;
  var vis = 0.0;
  for (var i = 0; i < 16; i++) {
    let fi = f32(i);
    let r = sqrt((fi + 0.5) / 16.0) * radius;
    let th = fi * 2.3999632 + rotAng;
    let off = vec2<f32>(cos(th), sin(th)) * r;
    vis += textureSampleCompareLevel(shadowMap, shadowSamp, clamp(uv + off, vec2<f32>(0.0), vec2<f32>(1.0)), z - 0.00075);
  }
  return select(1.0, vis * 0.0625, inBounds);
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
  out.roughness = clamp(rm.x, 0.06, 0.98);
  out.metallic = clamp(rm.y, 0.0, 1.0);
  return out;
}

fn shadePBR(inp : VSOut, useShadow : bool) -> vec4<f32> {
  // Compute screen-space derivatives in uniform control flow BEFORE any branch!
  let wp = inp.worldPos;
  let lp = inp.localPos;
  let dwp_dx = dpdx(wp);
  let dwp_dy = dpdy(wp);
  let dlp_dx = dpdx(lp);
  let dlp_dy = dpdy(lp);

  if (inp.matId >= 19.5) {
    // True linear HDR emissive (triggers optical bloom in PASS 4!)
    return vec4<f32>(pow(max(inp.color, vec3<f32>(0.0)), vec3<f32>(1.8)) * 2.8, 1.0);
  }

  let Ngeom = normalize(inp.worldNorm);
  let L = normalize(u.sunDir.xyz);
  let V = normalize(u.camPos.xyz - wp);
  let m = i32(inp.matId + 0.5);

  // Convert vertex sRGB color to linear radiance space
  let vLin = pow(max(inp.color, vec3<f32>(0.001)), vec3<f32>(2.2));

  // Map SnapSim/Blender material ID -> 512x512 baked PBR texture array layer & world scale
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

  let sampleP  = select(wp, lp, useLocal);
  let sampleDx = select(dwp_dx, dlp_dx, useLocal);
  let sampleDy = select(dwp_dy, dlp_dy, useLocal);
  let pbr = sampleTriplanarPBR(sampleP, sampleDx, sampleDy, Ngeom, layer, uvScale, normStr);

  // Combine vertex-baked weathering color with 512x512 linear PBR micro-detail albedo!
  let texLin = pow(max(pbr.albedo, vec3<f32>(0.01)), vec3<f32>(2.2));
  var base = vLin * (texLin * 2.15);
  var roughness = pbr.roughness;
  var metallic = pbr.metallic;
  var N = pbr.worldNorm;

  // Material-specific physical refinements
  if (m == 4) {
    // Hazard stripes use texture RGB directly blended with vertex AO
    base = texLin * (0.45 + 0.65 * vLin);
  } else if (m == 1) {
    // Extra macro desert sand dunes & fine sparkling quartz micro-roughness
    let macroSand = fbm2(wp.xz * 0.085 + vec2<f32>(1.3, 4.7));
    base *= (0.84 + 0.32 * macroSand);
    roughness = clamp(roughness * 0.96, 0.68, 0.96);
    metallic = 0.0;
  } else if (m == 2) {
    // Subtle dust accumulation on top concrete faces + base grime
    let dustTop = smoothstep(0.68, 0.96, Ngeom.y) * 0.22;
    base = mix(base, vec3<f32>(0.42, 0.33, 0.21), dustTop);
    metallic = 0.0;
  } else if (m == 3 || m == 6 || m == 8) {
    // Corrugated painted containers & rusted oil pipes: weathered satin metal + pitted rust
    let rustPatch = smoothstep(0.50, 0.76, fbm2(wp.xz * 0.45 + vec2<f32>(wp.y * 0.7, 2.1)));
    base = mix(base, vec3<f32>(0.24, 0.085, 0.035), rustPatch * 0.45);
    roughness = mix(0.46, 0.86, rustPatch);
    metallic = mix(0.48, 0.14, rustPatch);
  } else if (m == 10) {
    // Parkerized brushed weapon steel
    base = vLin * (0.68 + 0.75 * texLin);
    metallic = 0.82;
    roughness = clamp(roughness * 0.72, 0.18, 0.42);
  } else if (m == 11) {
    // Ripstop tactical fabric & matte polymer
    base = vLin * (0.72 + 0.68 * texLin);
    metallic = 0.02;
    roughness = clamp(0.76 + (roughness - 0.5) * 0.3, 0.65, 0.94);
  } else if (m == 12) {
    // Brushed brass / chrome accents
    metallic = 0.94;
    roughness = 0.20;
  } else if (m == 13) {
    // Smoked ballistic goggle lens / armored observation glass (mirror-like Fresnel specular!)
    base = vec3<f32>(0.015, 0.024, 0.032);
    metallic = 0.12;
    roughness = 0.06;
    N = Ngeom;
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

  // Blazing high-noon desert sunlight in true linear HDR!
  let sunCol = vec3<f32>(3.85, 3.30, 2.55);
  let direct = (kD * base / 3.14159265 + spec) * sunCol * ndl * shadow;

  // Multi-bounce Desert Hemisphere IBL (crisp azure sky dome + hot sunlit sand bounce + skybox specular!)
  let hemi = N.y * 0.5 + 0.5;
  let skyCol  = vec3<f32>(0.34, 0.48, 0.68);
  let sandCol = vec3<f32>(0.48, 0.34, 0.20);
  let envDiff = mix(sandCol, skyCol, hemi) * 0.58 * (1.0 - metallic * 0.72);
  let R = reflect(-V, N);
  let rHemi = smoothstep(-0.25, 0.55, R.y);
  let rSun = pow(max(dot(R, L), 0.0), mix(42.0, 4.0, roughness)) * (1.0 - roughness) * 1.4;
  let envSpecCol = mix(sandCol * 0.85, skyCol * 1.45, rHemi) + vec3<f32>(1.2, 0.98, 0.72) * rSun * shadow;
  let envSpec = envSpecCol * F * (1.0 - roughness * 0.75) * 0.72;

  // Micro-AO from 512x512 texture + smooth ground contact AO
  let microAO = mix(0.68, 1.05, pbr.microAO);
  let groundAO = select(1.0, clamp(0.76 + wp.y * 0.16, 0.76, 1.0), useShadow);
  // Subtle sunlit grazing rim light for crisp operator & rifle silhouette pop
  let rim = pow(1.0 - ndv, 3.2) * (0.28 + 0.72 * max(dot(Ngeom, L), 0.0)) * select(0.14, 0.06, useShadow && m < 10);
  var col = (base * envDiff + envSpec) * (microAO * groundAO) + direct + vec3<f32>(0.95, 0.82, 0.62) * rim * (0.35 + 0.65 * shadow);

  // Dynamic Muzzle Flash Point Light
  if (u.muzzleLight.w > 0.01) {
    let mVec = u.muzzleLight.xyz - wp;
    let mDist = length(mVec);
    let mAtten = u.muzzleLight.w / (1.0 + mDist * mDist * 0.38);
    let mNdl = max(dot(N, mVec / max(mDist, 0.001)), 0.0);
    col += (kD * base + F * 0.55) * vec3<f32>(3.8, 2.0, 0.65) * mNdl * mAtten;
  }

  // Height-aware arid desert atmospheric perspective (keeps mid-range crystal clear, blends distant mesas softly!)
  if (useShadow) {
    let dist = length(u.camPos.xyz - wp);
    let heightAtten = exp(-max(wp.y, 0.0) * 0.045);
    let fogT = clamp((dist - 18.0) / 96.0, 0.0, 0.64) * (0.50 + 0.50 * heightAtten);
    let sunScatter = pow(max(dot(-V, L), 0.0), 4.0) * 0.32;
    let fogLin = pow(u.fogColor.rgb, vec3<f32>(2.2)) + vec3<f32>(0.36, 0.25, 0.12) * sunScatter;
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

// ---- BLENDER .snapmesh INDEXED MESH PIPELINE (Weapons, Operators, Architectural Oil-Yard!) ----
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

// ---- PASS 4: FULL-SCREEN HDR BLOOM + UNSHARP-MASK SHARPENING + ACES + LINEAR->sRGB GAMMA ----
@group(0) @binding(0) var hdrTex : texture_2d<f32>;
@group(0) @binding(1) var postSamp : sampler;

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

fn bloomTap(uv : vec2<f32>) -> vec3<f32> {
  let c = textureSampleLevel(hdrTex, postSamp, uv, 0.0).rgb;
  let lum = dot(c, vec3<f32>(0.2126, 0.7152, 0.0722));
  let knee = smoothstep(0.95, 1.85, lum);
  return c * knee;
}

@fragment
fn fs_post(inp : PostOut) -> @location(0) vec4<f32> {
  let dims = vec2<f32>(textureDimensions(hdrTex));
  let px = 1.0 / max(dims, vec2<f32>(1.0));
  let uv = inp.uv;

  let center = textureSampleLevel(hdrTex, postSamp, uv, 0.0).rgb;
  // Subtle micro-contrast unsharp mask (brings out 512x512 concrete pores, corrugated ribs & rifle rails!)
  let nU = textureSampleLevel(hdrTex, postSamp, uv + vec2<f32>(0.0, -px.y), 0.0).rgb;
  let nD = textureSampleLevel(hdrTex, postSamp, uv + vec2<f32>(0.0,  px.y), 0.0).rgb;
  let nL = textureSampleLevel(hdrTex, postSamp, uv + vec2<f32>(-px.x, 0.0), 0.0).rgb;
  let nR = textureSampleLevel(hdrTex, postSamp, uv + vec2<f32>( px.x, 0.0), 0.0).rgb;
  let blur4 = (nU + nD + nL + nR) * 0.25;
  var col = max(vec3<f32>(0.0), center + (center - blur4) * 0.24);

  // Dual-ring optical HDR bloom (sun halo, emissive flares, tracers, specular steel glints!)
  var blm = vec3<f32>(0.0);
  for (var i = 0; i < 6; i++) {
    let a = f32(i) * 1.0471976;
    let d1 = vec2<f32>(cos(a), sin(a)) * px * 3.0;
    let d2 = vec2<f32>(cos(a + 0.5236), sin(a + 0.5236)) * px * 7.5;
    blm += bloomTap(uv + d1) * 0.11 + bloomTap(uv + d2) * 0.075;
  }
  col += blm * 0.34;

  // Exposure + ACES Filmic Tone Mapping
  col *= 1.08;
  col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);

  // Subtle cinema optical vignette
  let vc = uv * 2.0 - 1.0;
  let vig = 1.0 - dot(vc, vc) * 0.11;
  col *= clamp(vig, 0.80, 1.0);

  // Proper Linear -> sRGB Gamma Encoding (eliminates dark/muddy crushed shadows!)
  col = pow(clamp(col, vec3<f32>(0.0), vec3<f32>(1.0)), vec3<f32>(1.0 / 2.2));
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
out vec3 vWorldPos; out vec3 vWorldNorm; out vec3 vColor; out float vMatId;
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
  vWorldPos = wp; vWorldNorm = normalize(n2); vColor = iColMat.rgb; vMatId = iColMat.w;
}
`;

const GL_FS = `#version 300 es
precision highp float;
in vec3 vWorldPos; in vec3 vWorldNorm; in vec3 vColor; in float vMatId;
uniform vec3 uCamPos; uniform vec3 uSunDir; uniform vec3 uFogColor;
out vec4 fragColor;
void main(){
  if (vMatId >= 19.5){ fragColor = vec4(vColor, 1.0); return; }
  vec3 N = normalize(vWorldNorm); vec3 L = normalize(uSunDir);
  vec3 V = normalize(uCamPos - vWorldPos); vec3 H = normalize(L + V);
  vec3 base = vColor; vec3 wp = vWorldPos; int m = int(vMatId + 0.5);
  if (m == 1){
    float gx = abs(fract(wp.x * 0.25) - 0.5); float gz = abs(fract(wp.z * 0.25) - 0.5);
    base *= (1.0 - smoothstep(0.47, 0.495, max(gx, gz)) * 0.14);
  } else if (m == 2){
    float py = abs(fract(wp.y * 0.65) - 0.5); float px = abs(fract((wp.x + wp.z) * 0.35) - 0.5);
    base *= (1.0 - smoothstep(0.46, 0.495, max(py, px)) * 0.16);
  } else if (m == 3 || m == 6 || m == 8){ base *= (1.0 + sin((wp.x + wp.z) * 14.0) * 0.09); }
  else if (m == 4){ if (fract((wp.x + wp.z + wp.y) * 1.4) > 0.5) base = vec3(0.10, 0.11, 0.12); }
  float ndl = max(dot(N, L), 0.0);
  float hemi = N.y * 0.5 + 0.5;
  vec3 ambient = mix(vec3(0.38,0.31,0.24), vec3(0.44,0.52,0.60), hemi) * 0.62;
  float spec = pow(max(dot(N, H), 0.0), (m==5||m==10)?48.0:16.0) * ((m==5||m==10)?0.30:0.08);
  vec3 col = (base * (ambient + vec3(1.16,1.07,0.92)*ndl) + vec3(spec)) * clamp(0.76 + wp.y*0.22, 0.76, 1.0);
  col = mix(col, uFogColor, clamp((length(uCamPos - wp) - 16.0) / 56.0, 0.0, 0.72));
  col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
  fragColor = vec4(col, 1.0);
}
`;

// Clean-Room Procedural Web Audio (weapons, hitmarkers, MW2-style UI clicks, countdown beeps & medal riffs)
function createSnapAudio(){
  let ctx = null, noiseBuf = null, masterVol = 1.0;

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

  function setVolume(v){ masterVol = Math.max(0, Math.min(1, v)); }

  function playUiHover(){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    const o = c.createOscillator();
    o.type = 'triangle';
    o.frequency.setValueAtTime(520, t);
    o.frequency.exponentialRampToValueAtTime(240, t + 0.025);
    const g = c.createGain();
    g.gain.setValueAtTime(0.08 * masterVol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.03);
    o.connect(g).connect(c.destination);
    o.start(t); o.stop(t + 0.035);
  }

  function playUiSelect(){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    const o = c.createOscillator();
    o.type = 'sawtooth';
    o.frequency.setValueAtTime(260, t);
    o.frequency.exponentialRampToValueAtTime(95, t + 0.07);
    const f = c.createBiquadFilter(); f.type = 'lowpass'; f.frequency.setValueAtTime(900, t);
    const g = c.createGain();
    g.gain.setValueAtTime(0.16 * masterVol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.08);
    o.connect(f).connect(g).connect(c.destination);
    o.start(t); o.stop(t + 0.09);
  }

  function playCountdownBeep(finalBeep){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    const o = c.createOscillator();
    o.type = 'sine';
    o.frequency.setValueAtTime(finalBeep ? 1046 : 660, t);
    const g = c.createGain();
    g.gain.setValueAtTime(0.14 * masterVol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + (finalBeep ? 0.22 : 0.09));
    o.connect(g).connect(c.destination);
    o.start(t); o.stop(t + 0.24);
  }

  function playMedalRiff(){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    [220, 277.18, 329.63, 440].forEach((hz, i)=>{
      const o = c.createOscillator();
      o.type = 'sawtooth';
      o.frequency.setValueAtTime(hz, t + i * 0.055);
      const flt = c.createBiquadFilter(); flt.type = 'lowpass'; flt.frequency.setValueAtTime(1900, t + i * 0.055);
      const g = c.createGain();
      g.gain.setValueAtTime(0.085 * masterVol, t + i * 0.055);
      g.gain.exponentialRampToValueAtTime(0.001, t + i * 0.055 + 0.32);
      o.connect(flt).connect(g).connect(c.destination);
      o.start(t + i * 0.055); o.stop(t + i * 0.055 + 0.34);
    });
  }

  function playShot(weapId){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    const src = c.createBufferSource(); src.buffer = noiseBuf;
    const flt = c.createBiquadFilter(); flt.type = 'bandpass';
    flt.frequency.setValueAtTime(weapId === 1 ? 760 : (weapId === 2 ? 1400 : 1120), t);
    flt.Q.setValueAtTime(weapId === 1 ? 0.65 : 0.9, t);
    const g = c.createGain();
    const dur = weapId === 1 ? 0.28 : (weapId === 2 ? 0.095 : 0.125);
    g.gain.setValueAtTime((weapId === 1 ? 0.44 : 0.26) * masterVol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    src.connect(flt).connect(g).connect(c.destination);
    src.start(t); src.stop(t + dur + 0.02);

    const osc = c.createOscillator();
    osc.type = weapId === 1 ? 'sawtooth' : 'triangle';
    osc.frequency.setValueAtTime(weapId === 1 ? 150 : (weapId === 2 ? 210 : 180), t);
    osc.frequency.exponentialRampToValueAtTime(34, t + (weapId === 1 ? 0.16 : 0.07));
    const og = c.createGain();
    og.gain.setValueAtTime((weapId === 1 ? 0.40 : 0.24) * masterVol, t);
    og.gain.exponentialRampToValueAtTime(0.001, t + (weapId === 1 ? 0.18 : 0.08));
    osc.connect(og).connect(c.destination);
    osc.start(t); osc.stop(t + 0.2);

    if (weapId === 1){
      const b = c.createOscillator(); b.type = 'square';
      b.frequency.setValueAtTime(620, t + 0.34);
      b.frequency.exponentialRampToValueAtTime(290, t + 0.45);
      const bg = c.createGain();
      bg.gain.setValueAtTime(0.0001, t);
      bg.gain.setValueAtTime(0.06 * masterVol, t + 0.34);
      bg.gain.exponentialRampToValueAtTime(0.001, t + 0.48);
      b.connect(bg).connect(c.destination);
      b.start(t + 0.33); b.stop(t + 0.5);
    }
  }

  function playHitmarker(kind){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    const src = c.createBufferSource(); src.buffer = noiseBuf;
    const hp = c.createBiquadFilter(); hp.type = 'bandpass';
    hp.frequency.setValueAtTime(kind >= 2 ? 4200 : 3200, t); hp.Q.setValueAtTime(2.6, t);
    const g = c.createGain();
    g.gain.setValueAtTime(0.38 * masterVol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.042);
    src.connect(hp).connect(g).connect(c.destination);
    src.start(t); src.stop(t + 0.05);

    if (kind === 2 || kind === 4){
      const o = c.createOscillator(); o.type = 'sine';
      o.frequency.setValueAtTime(2200, t); o.frequency.exponentialRampToValueAtTime(1500, t + 0.085);
      const og = c.createGain();
      og.gain.setValueAtTime(0.20 * masterVol, t);
      og.gain.exponentialRampToValueAtTime(0.001, t + 0.095);
      o.connect(og).connect(c.destination);
      o.start(t); o.stop(t + 0.1);
    }
  }

  function playReload(){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    [0.05, 0.45, 0.85].forEach((off, idx)=>{
      const o = c.createOscillator(); o.type = 'triangle';
      o.frequency.setValueAtTime(idx === 2 ? 540 : 340, t + off);
      o.frequency.exponentialRampToValueAtTime(140, t + off + 0.06);
      const g = c.createGain();
      g.gain.setValueAtTime(0.10 * masterVol, t + off);
      g.gain.exponentialRampToValueAtTime(0.001, t + off + 0.07);
      o.connect(g).connect(c.destination);
      o.start(t + off); o.stop(t + off + 0.08);
    });
  }

  function playHurt(){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    const o = c.createOscillator(); o.type = 'sine';
    o.frequency.setValueAtTime(115, t); o.frequency.exponentialRampToValueAtTime(42, t + 0.14);
    const g = c.createGain();
    g.gain.setValueAtTime(0.28 * masterVol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.16);
    o.connect(g).connect(c.destination);
    o.start(t); o.stop(t + 0.17);
  }

  function playStep(){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    const src = c.createBufferSource(); src.buffer = noiseBuf;
    const lp = c.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.setValueAtTime(420, t);
    const g = c.createGain();
    g.gain.setValueAtTime(0.05 * masterVol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.055);
    src.connect(lp).connect(g).connect(c.destination);
    src.start(t); src.stop(t + 0.065);
  }

  function playStreak(kind){
    const c = ensure(); if (!c || masterVol <= 0.01) return;
    const t = c.currentTime;
    const notes = kind === 4 ? [523, 659, 784, 1046] : [440, 554, 659];
    notes.forEach((hz, i)=>{
      const o = c.createOscillator(); o.type = 'triangle';
      o.frequency.setValueAtTime(hz, t + i * 0.075);
      const g = c.createGain();
      g.gain.setValueAtTime(0.12 * masterVol, t + i * 0.075);
      g.gain.exponentialRampToValueAtTime(0.001, t + i * 0.075 + 0.22);
      o.connect(g).connect(c.destination);
      o.start(t + i * 0.075); o.stop(t + i * 0.075 + 0.24);
    });
  }

  return { ensure, setVolume, playUiHover, playUiSelect, playCountdownBeep, playMedalRiff, playShot, playHitmarker, playReload, playHurt, playStep, playStreak };
}

function matColor(m){
  switch (m){
    case 1: return [0.58, 0.52, 0.42]; // Warm arid desert rock/asphalt
    case 2: return [0.66, 0.64, 0.60]; // Weathered poured concrete
    case 3: return [0.65, 0.29, 0.17]; // Rust shipping container
    case 4: return [0.85, 0.66, 0.16]; // Hazard yellow trim
    case 5: return [0.22, 0.26, 0.30]; // Structural gunmetal steel
    case 6: return [0.31, 0.38, 0.28]; // Tactical olive container/crates
    case 8: return [0.22, 0.38, 0.52]; // Weathered industrial blue container
    default: return [0.55, 0.55, 0.55];
  }
}

window.__tw_ext.SnapEngine = function(el, io){
  const canvas = el.querySelector('[data-snap-canvas]');
  const radarCanvas = el.querySelector('[data-snap-radar]');
  const radarCtx = radarCanvas ? radarCanvas.getContext('2d') : null;
  const q = (sel)=> el.querySelector(sel);
  const qa = (sel)=> el.querySelectorAll(sel);

  const brushes = [];
  const bots = Array.from({length: 6}, ()=>({
    alive:0, x:0, y:0, z:0, yaw:0, hp:100, anim:0, flash:0, kills:0, deaths:0
  }));
  const tracers = Array.from({length: 20}, ()=>({
    kind:0, ttl:0, x0:0, y0:0, z0:0, x1:0, y1:0, z1:0
  }));

  const frameState = {
    mode:0, px:0, py:0, pz:18, yaw:0, pitch:0, eyeH:1.524,
    weapon:0, ads:0, recoilP:0, recoilK:0, bob:0, sprinting:0, stance:0, muzzle:0,
    hp:100, hurt:0, hurtDir:0, respawnT:0, matchT:600
  };
  const hudState = {
    mag:30, magCap:30, res:60, reloadFrac:0, hitT:0, hitKind:0,
    kills:0, deaths:0, score:0, streak:0, bestStreak:0,
    uavReady:0, uavT:0, strikeReady:0,
    evShot:0, evHit:0, evReload:0, evHurt:0, evStreak:0, evKillBot:-1, evDied:0, evStep:0, evMedal:0
  };

  let wasmEx = null;
  let audio = createSnapAudio();
  let destroyed = false;
  let rafId = 0;
  let lastTs = 0;

  // Strictly MW2 Xbox 360 Default Options (NO non-MW2 options!)
  const mw2Opts = {
    sensitivity: 2,         // MW2 Xbox 360 default: 2 (Medium) out of 1..10
    buttonLayout: 'DEFAULT', // DEFAULT | TACTICAL
    lookInversion: false,   // DISABLED (default)
    vibration: true,        // ENABLED (default)
    volume: 10,             // 10 (default)
  };

  // Custom Class 1 (defaults to classic MW2 quickscope/assault setup)
  const loadout = {
    weapon: 0, // 0=M4-09, 1=INT-338, 2=UMP-45
    perk1: 0,  // 0=Sleight of Hand Pro, 1=Marathon
    perk2: 0,  // 0=Stopping Power, 1=Lightweight
    perk3: 0,  // 0=Steady Aim, 1=Ninja
  };

  // Authentic Xbox 360 Screen State Machine:
  // 'TITLE' | 'MAIN' | 'LOBBY' | 'CLASS' | 'OPTIONS' | 'CHOOSE_CLASS' | 'PLAYING' | 'VICTORY'
  let uiScreen = 'TITLE';
  let prevUiBeforeSub = 'MAIN';
  let lobbyCountdown = 10.0;
  let lobbyLastSec = 10;
  let voteCast = false;

  // Input state
  const keys = Object.create(null);
  let curStance = 0; // 0=Stand, 1=Crouch, 2=Prone
  let bHoldTime = 0;
  let bHeldPrev = false;
  let mouseFire = false, mouseAds = false;
  let pendingMouseDx = 0, pendingMouseDy = 0;
  let pendingWeapon = -1, pendingStreak = 0;
  let pointerLocked = false;
  let gamepadConnected = false, gamepadName = '';
  let prevPadA = false, prevPadB = false, prevPadY = false, prevPadStart = false;
  let prevPadDpadR = false, prevPadDpadU = false;
  let showScoreboard = false;

  // Renderer state (Milestone 2: Shadow-Mapped PBR + Skybox + Dedicated Viewmodel Pass + VFX Particles)
  let gpuBackend = 'INIT';
  let gpuDevice = null, gpuCtx = null, gpuPipeline = null, gpuShadowPipeline = null;
  let gpuSkyPipeline = null, gpuVmPipeline = null, gpuMeshVmPipeline = null, gpuUniformBuf = null;
  let gpuMeshWorldPipeline = null, gpuMeshShadowPipeline = null;
  let gpuMeshUniformBuf = null, gpuMeshBindGroup = null;
  const MAX_MESH_SLOTS = 24;
  const MESH_SLOT_STRIDE = 256;
  const meshUniScratch = new Float32Array((MAX_MESH_SLOTS * MESH_SLOT_STRIDE) / 4);
  const worldMeshDraws = [];
  const weaponMeshes = [null, null, null];
  const worldMeshes = { oilyard: null, opTorso: null, opLeg: null };
  let vmSwayX = 0, vmSwayY = 0, sniperBoltT = 0;
  let scopeBreathRem = 3.5, scopeHoldBreath = false;
  let strikeJetT = 0.0, strikeBlastDone = 0;
  let gpuBindGroup = null, gpuShadowBindGroup = null, gpuVtxBuf = null;
  let gpuInstBuf = null, gpuVmInstBuf = null, gpuDepthTex = null, gpuShadowTex = null;
  let gpuHdrTex = null, gpuPostPipeline = null, gpuPostBgl = null, gpuPostBindGroup = null, gpuPostSamp = null;
  let gpuDepthW = 0, gpuDepthH = 0;
  let gl = null, glProg = null, glVao = null, glInstBuf = null;
  let glLocVP = null, glLocCam = null, glLocSun = null, glLocFog = null;

  const instData = new Float32Array(MAX_INSTANCES * 12);
  let instCount = 0;
  let shadowCastCount = 0;
  const vmInstData = new Float32Array(MAX_VM_INSTANCES * 12);
  let vmInstCount = 0;

  // Client-side Combat VFX Particle Pool (brass casings, impact dust, steel sparks, sunlit desert dust)
  const MAX_PARTICLES = 140;
  const particles = [];
  const desertMotes = Array.from({length: 36}, (_, i) => ({
    x: ((i * 73.1 % 40) - 20),
    y: 0.6 + ((i * 19.7) % 6.5),
    z: ((i * 41.3 % 40) - 20),
    vx: 0.35 + (i % 5) * 0.08,
    phase: i * 1.13
  }));

  function spawnShellCasing(){
    const yaw = frameState.yaw, pitch = frameState.pitch;
    const cp = Math.cos(pitch), sp = Math.sin(pitch);
    const cy = Math.cos(yaw), syw = Math.sin(yaw);
    const fx = syw * cp, fy = sp, fz = -cy * cp;
    const rx = cy, ry = 0, rz = syw;
    const ux = ry * fz - rz * fy, uy = rz * fx - rx * fz, uz = rx * fy - ry * fx;
    const ox = frameState.px + rx * 0.24 + ux * -0.10 + fx * 0.42;
    const oy = frameState.py + frameState.eyeH + ry * 0.24 + uy * -0.10 + fy * 0.42;
    const oz = frameState.pz + rz * 0.24 + uz * -0.10 + fz * 0.42;
    if (particles.length >= MAX_PARTICLES) particles.shift();
    particles.push({
      kind: 'brass',
      x: ox, y: oy, z: oz,
      vx: rx * (1.8 + Math.random() * 0.8) + fx * 0.3,
      vy: 1.5 + Math.random() * 0.7,
      vz: rz * (1.8 + Math.random() * 0.8) + fz * 0.3,
      yaw: Math.random() * 6.28, pitch: Math.random() * 6.28,
      sy: 0.008, sx: 0.008, sz: 0.024,
      ttl: 1.15, maxTtl: 1.15,
      r: 0.92, g: 0.74, b: 0.30, mat: 12.0
    });
  }

  function spawnImpactBurst(ix, iy, iz, isHitBot){
    const count = isHitBot ? 6 : 8;
    for (let k = 0; k < count; k++){
      if (particles.length >= MAX_PARTICLES) particles.shift();
      const ang = Math.random() * 6.28;
      const spd = (isHitBot ? 1.8 : 2.8) * (0.4 + Math.random() * 0.8);
      const isSpark = !isHitBot && k < 4;
      particles.push({
        kind: isSpark ? 'spark' : 'dust',
        x: ix, y: iy, z: iz,
        vx: Math.cos(ang) * spd,
        vy: isSpark ? (1.2 + Math.random() * 2.4) : (0.5 + Math.random() * 1.4),
        vz: Math.sin(ang) * spd,
        yaw: ang, pitch: Math.random() * 3.14,
        sx: isSpark ? 0.018 : (0.07 + Math.random() * 0.07),
        sy: isSpark ? 0.018 : (0.07 + Math.random() * 0.07),
        sz: isSpark ? 0.065 : (0.07 + Math.random() * 0.07),
        ttl: isSpark ? 0.24 : 0.55,
        maxTtl: isSpark ? 0.24 : 0.55,
        r: isSpark ? 1.0 : (isHitBot ? 0.58 : 0.76),
        g: isSpark ? 0.76 : (isHitBot ? 0.10 : 0.67),
        b: isSpark ? 0.25 : (isHitBot ? 0.08 : 0.52),
        mat: isSpark ? 20.0 : 1.0
      });
    }
  }

  function updateParticles(dt){
    for (let i = particles.length - 1; i >= 0; i--){
      const p = particles[i];
      p.ttl -= dt;
      if (p.ttl <= 0){ particles.splice(i, 1); continue; }
      if (p.kind === 'brass'){
        p.vy -= 14.0 * dt;
        p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
        if (p.y < 0.02){ p.y = 0.02; p.vy = Math.abs(p.vy) * 0.35; p.vx *= 0.65; p.vz *= 0.65; }
        p.yaw += 14.0 * dt; p.pitch += 11.0 * dt;
      } else if (p.kind === 'spark'){
        p.vy -= 11.0 * dt;
        p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
      } else {
        p.vy += 0.35 * dt;
        p.vx *= (1.0 - 2.6 * dt); p.vz *= (1.0 - 2.6 * dt);
        p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
        p.sx += 0.16 * dt; p.sy += 0.16 * dt; p.sz += 0.16 * dt;
      }
    }
  }

  function pushInst(x, y, z, yaw, sx, sy, sz, pitch, r, g, b, mat){
    if (instCount >= MAX_INSTANCES) return;
    let o = instCount * 12;
    instData[o++]=x; instData[o++]=y; instData[o++]=z; instData[o++]=yaw;
    instData[o++]=sx; instData[o++]=sy; instData[o++]=sz; instData[o++]=pitch;
    instData[o++]=r; instData[o++]=g; instData[o++]=b; instData[o++]=mat;
    instCount++;
  }

  function pushVmInst(x, y, z, yaw, sx, sy, sz, pitch, r, g, b, mat){
    if (vmInstCount >= MAX_VM_INSTANCES) return;
    let o = vmInstCount * 12;
    vmInstData[o++]=x; vmInstData[o++]=y; vmInstData[o++]=z; vmInstData[o++]=yaw;
    vmInstData[o++]=sx; vmInstData[o++]=sy; vmInstData[o++]=sz; vmInstData[o++]=pitch;
    vmInstData[o++]=r; vmInstData[o++]=g; vmInstData[o++]=b; vmInstData[o++]=mat;
    vmInstCount++;
  }

  function pushSegment(x0, y0, z0, x1, y1, z1, thick, r, g, b){
    const dx = x1 - x0, dy = y1 - y0, dz = z1 - z0;
    const len = Math.hypot(dx, dy, dz);
    if (len < 0.02) return;
    pushInst(
      (x0+x1)*0.5, (y0+y1)*0.5, (z0+z1)*0.5,
      Math.atan2(dx, dz),
      thick, thick, len * 0.5,
      -Math.atan2(dy, Math.hypot(dx, dz)),
      r, g, b, 20.0
    );
  }

  function pushWeaponPart(camX, camY, camZ, yaw, pitch, lx, ly, lz, sx, sy, sz, r, g, b, mat, addPitch){
    const cp = Math.cos(pitch), sp = Math.sin(pitch);
    const cy = Math.cos(yaw),   syw = Math.sin(yaw);
    const fx = syw * cp, fy = sp, fz = -cy * cp;
    const rx = cy, ry = 0, rz = syw;
    const ux = ry * fz - rz * fy;
    const uy = rz * fx - rx * fz;
    const uz = rx * fy - ry * fx;
    pushVmInst(
      camX + rx*lx + ux*ly + fx*lz,
      camY + ry*lx + uy*ly + fy*lz,
      camZ + rz*lx + uz*ly + fz*lz,
      -yaw, sx, sy, sz, pitch + (addPitch || 0), r, g, b, mat
    );
  }

  async function initRenderer(){
    if (!canvas) return;
    const cubeVerts = buildUnitCubeVerts();
    if (navigator.gpu){
      try {
        const adapter = await navigator.gpu.requestAdapter({ powerPreference: 'high-performance' });
        if (adapter){
          const device = await adapter.requestDevice();
          window.__snapGpuErrors = [];
          device.addEventListener('uncapturederror', (ev)=>{
            const msg = ev.error ? ev.error.message : String(ev);
            if (window.__snapGpuErrors.length < 10) window.__snapGpuErrors.push(msg);
            console.error('[SnapWebGPU]', msg);
          });
          const ctx = canvas.getContext('webgpu');
          if (ctx){
            const format = navigator.gpu.getPreferredCanvasFormat();
            ctx.configure({ device, format, alphaMode: 'opaque' });
            const module = device.createShaderModule({ code: WGSL_SHADER });
            if (module.getCompilationInfo){
              const info = await module.getCompilationInfo();
              for (const m of info.messages){
                if (m.type === 'error'){
                  window.__snapGpuErrors.push(`WGSL L${m.lineNum}: ${m.message}`);
                  console.error('[SnapWebGPU WGSL]', m.lineNum, m.message);
                }
              }
            }

            const instBuffersLayout = [
              { arrayStride: 24, stepMode: 'vertex', attributes: [
                { shaderLocation: 0, offset: 0, format: 'float32x3' },
                { shaderLocation: 1, offset: 12, format: 'float32x3' },
              ]},
              { arrayStride: 48, stepMode: 'instance', attributes: [
                { shaderLocation: 2, offset: 0, format: 'float32x4' },
                { shaderLocation: 3, offset: 16, format: 'float32x4' },
                { shaderLocation: 4, offset: 32, format: 'float32x4' },
              ]},
            ];

            // Explicit bind group layouts so shadow/sky/world/viewmodel share cleanly
            const shadowBgl = device.createBindGroupLayout({
              entries: [
                { binding: 0, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
              ],
            });
            const hdrFormat = 'rgba16float';
            const mainBgl = device.createBindGroupLayout({
              entries: [
                { binding: 0, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
                { binding: 1, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'depth' } },
                { binding: 2, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'comparison' } },
                { binding: 3, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float', viewDimension: '2d-array' } },
                { binding: 4, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float', viewDimension: '2d-array' } },
                { binding: 5, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'filtering' } },
              ],
            });
            const postBgl = device.createBindGroupLayout({
              entries: [
                { binding: 0, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float' } },
                { binding: 1, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'filtering' } },
              ],
            });

            const shadowPipeline = device.createRenderPipeline({
              layout: device.createPipelineLayout({ bindGroupLayouts: [shadowBgl] }),
              vertex: { module, entryPoint: 'vs_shadow', buffers: instBuffersLayout },
              primitive: { topology: 'triangle-list', cullMode: 'back' },
              depthStencil: {
                format: 'depth32float', depthWriteEnabled: true, depthCompare: 'less',
                depthBias: 2, depthBiasSlopeScale: 2.0,
              },
            });

            const skyPipeline = device.createRenderPipeline({
              layout: device.createPipelineLayout({ bindGroupLayouts: [shadowBgl] }),
              vertex: { module, entryPoint: 'vs_sky' },
              fragment: { module, entryPoint: 'fs_sky', targets: [{ format: hdrFormat }] },
              primitive: { topology: 'triangle-list', cullMode: 'none' },
              depthStencil: { format: 'depth24plus', depthWriteEnabled: false, depthCompare: 'less-equal' },
            });

            const pipeline = device.createRenderPipeline({
              layout: device.createPipelineLayout({ bindGroupLayouts: [mainBgl] }),
              vertex: { module, entryPoint: 'vs_main', buffers: instBuffersLayout },
              fragment: { module, entryPoint: 'fs_main', targets: [{ format: hdrFormat }] },
              primitive: { topology: 'triangle-list', cullMode: 'back' },
              depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' },
            });

            const vmPipeline = device.createRenderPipeline({
              layout: device.createPipelineLayout({ bindGroupLayouts: [mainBgl] }),
              vertex: { module, entryPoint: 'vs_main', buffers: instBuffersLayout },
              fragment: { module, entryPoint: 'fs_viewmodel', targets: [{ format: hdrFormat }] },
              primitive: { topology: 'triangle-list', cullMode: 'back' },
              depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' },
            });

            const postPipeline = device.createRenderPipeline({
              layout: device.createPipelineLayout({ bindGroupLayouts: [postBgl] }),
              vertex: { module, entryPoint: 'vs_post' },
              fragment: { module, entryPoint: 'fs_post', targets: [{ format }] },
              primitive: { topology: 'triangle-list', cullMode: 'none' },
            });

            const uBuf = device.createBuffer({ size: 256, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST });
            const vBuf = device.createBuffer({ size: cubeVerts.byteLength, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
            device.queue.writeBuffer(vBuf, 0, cubeVerts);
            const iBuf = device.createBuffer({ size: instData.byteLength, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
            const vmBuf = device.createBuffer({ size: vmInstData.byteLength, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });

            const shadowTex = device.createTexture({
              size: [SHADOW_SIZE, SHADOW_SIZE],
              format: 'depth32float',
              usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
            });
            const shadowSamp = device.createSampler({
              compare: 'less', magFilter: 'linear', minFilter: 'linear',
            });

            // 8-Layer 512x512 Photorealistic PBR Texture Arrays (5 Mip Levels + 16x Anisotropic Filtering!)
            const PBR_SIZE = 512, PBR_LAYERS = 8, PBR_MIPS = 5;
            const pbrAlbTex = device.createTexture({
              size: [PBR_SIZE, PBR_SIZE, PBR_LAYERS],
              mipLevelCount: PBR_MIPS,
              format: 'rgba8unorm',
              usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.RENDER_ATTACHMENT,
            });
            const pbrNrmTex = device.createTexture({
              size: [PBR_SIZE, PBR_SIZE, PBR_LAYERS],
              mipLevelCount: PBR_MIPS,
              format: 'rgba8unorm',
              usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.RENDER_ATTACHMENT,
            });
            const pbrSamp = device.createSampler({
              addressModeU: 'repeat', addressModeV: 'repeat',
              magFilter: 'linear', minFilter: 'linear', mipmapFilter: 'linear',
              maxAnisotropy: 16,
            });
            const postSamp = device.createSampler({
              addressModeU: 'clamp-to-edge', addressModeV: 'clamp-to-edge',
              magFilter: 'linear', minFilter: 'linear',
            });

            // Upload instant neutral fallback texels across all mips so Frame 0 renders cleanly before PNGs arrive
            for (let mip = 0; mip < PBR_MIPS; mip++){
              const ms = PBR_SIZE >> mip;
              const albInit = new Uint8Array(ms * ms * 4);
              const nrmInit = new Uint8Array(ms * ms * 4);
              for (let p = 0; p < ms * ms * 4; p += 4){
                albInit[p] = 178; albInit[p+1] = 178; albInit[p+2] = 178; albInit[p+3] = 255;
                nrmInit[p] = 128; nrmInit[p+1] = 128; nrmInit[p+2] = 190; nrmInit[p+3] = 12;
              }
              for (let ly = 0; ly < PBR_LAYERS; ly++){
                device.queue.writeTexture({ texture: pbrAlbTex, mipLevel: mip, origin: [0,0,ly] }, albInit, { bytesPerRow: ms * 4, rowsPerImage: ms }, [ms, ms, 1]);
                device.queue.writeTexture({ texture: pbrNrmTex, mipLevel: mip, origin: [0,0,ly] }, nrmInit, { bytesPerRow: ms * 4, rowsPerImage: ms }, [ms, ms, 1]);
              }
            }

            // Stream all 16 baked 512x512 PBR PNGs in parallel + generate smooth 5-level mip chain!
            const loadPbrLayer = async (tex, layerIdx, url)=>{
              try {
                const resp = await fetch(url);
                if (!resp.ok) return;
                const blob = await resp.blob();
                const bmp = await createImageBitmap(blob);
                for (let mip = 0; mip < PBR_MIPS; mip++){
                  const ms = PBR_SIZE >> mip;
                  const c2 = document.createElement('canvas');
                  c2.width = ms; c2.height = ms;
                  const ctx2 = c2.getContext('2d');
                  ctx2.imageSmoothingEnabled = true;
                  ctx2.imageSmoothingQuality = 'high';
                  ctx2.drawImage(bmp, 0, 0, ms, ms);
                  const imgData = ctx2.getImageData(0, 0, ms, ms).data;
                  device.queue.writeTexture(
                    { texture: tex, mipLevel: mip, origin: [0, 0, layerIdx] },
                    imgData,
                    { bytesPerRow: ms * 4, rowsPerImage: ms },
                    [ms, ms, 1]
                  );
                }
                bmp.close();
                window.__snapTexturesLoaded = (window.__snapTexturesLoaded || 0) + 1;
              } catch (e) { console.warn('[SnapPBR] tex load error:', url, e); }
            };
            for (let ly = 0; ly < PBR_LAYERS; ly++){
              loadPbrLayer(pbrAlbTex, ly, `/assets/textures/layer_${ly}_alb.png`);
              loadPbrLayer(pbrNrmTex, ly, `/assets/textures/layer_${ly}_nrm.png`);
            }

            const shadowBg = device.createBindGroup({
              layout: shadowBgl,
              entries: [{ binding: 0, resource: { buffer: uBuf } }],
            });
            const bg = device.createBindGroup({
              layout: mainBgl,
              entries: [
                { binding: 0, resource: { buffer: uBuf } },
                { binding: 1, resource: shadowTex.createView() },
                { binding: 2, resource: shadowSamp },
                { binding: 3, resource: pbrAlbTex.createView({ dimension: '2d-array' }) },
                { binding: 4, resource: pbrNrmTex.createView({ dimension: '2d-array' }) },
                { binding: 5, resource: pbrSamp },
              ],
            });

            // Blender .snapmesh indexed pipelines (Weapons, Organic Operators & Full Architectural Oil-Yard)
            const meshBgl = device.createBindGroupLayout({
              entries: [
                { binding: 0, visibility: GPUShaderStage.VERTEX, buffer: { type: 'uniform', hasDynamicOffset: true, minBindingSize: 80 } },
              ],
            });
            const meshVtxBuffers = [{
              arrayStride: 40, stepMode: 'vertex',
              attributes: [
                { shaderLocation: 0, offset: 0,  format: 'float32x3' },
                { shaderLocation: 1, offset: 12, format: 'float32x3' },
                { shaderLocation: 2, offset: 24, format: 'float32x4' },
              ],
            }];
            const meshShadowPipeline = device.createRenderPipeline({
              layout: device.createPipelineLayout({ bindGroupLayouts: [shadowBgl, meshBgl] }),
              vertex: { module, entryPoint: 'vs_mesh_shadow', buffers: meshVtxBuffers },
              primitive: { topology: 'triangle-list', cullMode: 'back' },
              depthStencil: {
                format: 'depth32float', depthWriteEnabled: true, depthCompare: 'less',
                depthBias: 2, depthBiasSlopeScale: 2.0,
              },
            });
            const meshWorldPipeline = device.createRenderPipeline({
              layout: device.createPipelineLayout({ bindGroupLayouts: [mainBgl, meshBgl] }),
              vertex: { module, entryPoint: 'vs_mesh', buffers: meshVtxBuffers },
              fragment: { module, entryPoint: 'fs_main', targets: [{ format: hdrFormat }] },
              primitive: { topology: 'triangle-list', cullMode: 'back' },
              depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' },
            });
            const meshVmPipeline = device.createRenderPipeline({
              layout: device.createPipelineLayout({ bindGroupLayouts: [mainBgl, meshBgl] }),
              vertex: { module, entryPoint: 'vs_mesh', buffers: meshVtxBuffers },
              fragment: { module, entryPoint: 'fs_viewmodel', targets: [{ format: hdrFormat }] },
              primitive: { topology: 'triangle-list', cullMode: 'back' },
              depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' },
            });
            const mUBuf = device.createBuffer({ size: MAX_MESH_SLOTS * MESH_SLOT_STRIDE, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST });
            const mBg = device.createBindGroup({
              layout: meshBgl,
              entries: [{ binding: 0, resource: { buffer: mUBuf, offset: 0, size: 80 } }],
            });

            gpuDevice = device; gpuCtx = ctx; gpuPipeline = pipeline;
            gpuShadowPipeline = shadowPipeline; gpuSkyPipeline = skyPipeline; gpuVmPipeline = vmPipeline;
            gpuMeshShadowPipeline = meshShadowPipeline; gpuMeshWorldPipeline = meshWorldPipeline;
            gpuMeshVmPipeline = meshVmPipeline; gpuMeshUniformBuf = mUBuf; gpuMeshBindGroup = mBg;
            gpuPostPipeline = postPipeline; gpuPostBgl = postBgl; gpuPostSamp = postSamp;
            gpuUniformBuf = uBuf; gpuVtxBuf = vBuf; gpuInstBuf = iBuf; gpuVmInstBuf = vmBuf;
            gpuShadowTex = shadowTex; gpuBindGroup = bg; gpuShadowBindGroup = shadowBg;
            gpuBackend = 'WebGPU';
            const b = q('[data-snap-backend]'); if (b) b.textContent = 'WebGPU HDR • WasmGC';

            // Async load all 6 headless-Blender .snapmesh binary assets (weapons + operators + oilyard landmarks)
            const loadSnapMesh = async (url, onLoaded)=>{
              try {
                const resp = await fetch(url);
                if (!resp.ok) return;
                const ab = await resp.arrayBuffer();
                const dv = new DataView(ab);
                if (dv.getUint8(0)!==83 || dv.getUint8(1)!==78 || dv.getUint8(2)!==80 || dv.getUint8(3)!==77) return;
                const vcount = dv.getUint32(8, true);
                const icount = dv.getUint32(12, true);
                const vByteLen = vcount * 40;
                const iByteLen = icount * 4;
                const vData = new Uint8Array(ab, 16, vByteLen);
                const iData = new Uint8Array(ab, 16 + vByteLen, iByteLen);
                const vb = device.createBuffer({ size: vByteLen, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
                const ib = device.createBuffer({ size: iByteLen, usage: GPUBufferUsage.INDEX | GPUBufferUsage.COPY_DST });
                device.queue.writeBuffer(vb, 0, vData);
                device.queue.writeBuffer(ib, 0, iData);
                onLoaded({ vb, ib, icount, vcount });
                window.__snapMeshesLoaded = (window.__snapMeshesLoaded || 0) + 1;
              } catch (e) { console.warn('[SnapMesh] load error:', url, e); }
            };
            loadSnapMesh('/assets/meshes/m4_carbine.snapmesh',       m => { weaponMeshes[0] = m; });
            loadSnapMesh('/assets/meshes/interceptor_408.snapmesh',  m => { weaponMeshes[1] = m; });
            loadSnapMesh('/assets/meshes/ump45_smg.snapmesh',        m => { weaponMeshes[2] = m; });
            loadSnapMesh('/assets/meshes/oilyard_props.snapmesh',    m => { worldMeshes.oilyard = m; });
            loadSnapMesh('/assets/meshes/operator_torso.snapmesh',   m => { worldMeshes.opTorso = m; });
            loadSnapMesh('/assets/meshes/operator_leg.snapmesh',     m => { worldMeshes.opLeg   = m; });
            return;
          }
        }
      } catch (err) {
        console.warn('[SnapWebGPU] Falling back to WebGL2:', err);
      }
    }

    gl = canvas.getContext('webgl2', { antialias: true, alpha: false, powerPreference: 'high-performance' });
    if (!gl){ gpuBackend = 'NO-GPU'; return; }
    function compile(type, src){
      const sh = gl.createShader(type); gl.shaderSource(sh, src); gl.compileShader(sh);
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
    glVao = gl.createVertexArray(); gl.bindVertexArray(glVao);
    const vbo = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, vbo);
    gl.bufferData(gl.ARRAY_BUFFER, cubeVerts, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 24, 0);
    gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 3, gl.FLOAT, false, 24, 12);
    glInstBuf = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, glInstBuf);
    gl.bufferData(gl.ARRAY_BUFFER, instData.byteLength, gl.DYNAMIC_DRAW);
    gl.enableVertexAttribArray(2); gl.vertexAttribPointer(2, 4, gl.FLOAT, false, 48, 0);  gl.vertexAttribDivisor(2, 1);
    gl.enableVertexAttribArray(3); gl.vertexAttribPointer(3, 4, gl.FLOAT, false, 48, 16); gl.vertexAttribDivisor(3, 1);
    gl.enableVertexAttribArray(4); gl.vertexAttribPointer(4, 4, gl.FLOAT, false, 48, 32); gl.vertexAttribDivisor(4, 1);
    gl.bindVertexArray(null);
    gl.enable(gl.DEPTH_TEST); gl.enable(gl.CULL_FACE);
    gpuBackend = 'WebGL2';
    const b = q('[data-snap-backend]'); if (b) b.textContent = 'WebGL2 • WasmGC';
  }

  function resizeCanvas(){
    if (!canvas) return;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.max(320, Math.floor(canvas.clientWidth * dpr));
    const h = Math.max(200, Math.floor(canvas.clientHeight * dpr));
    if (canvas.width !== w || canvas.height !== h){ canvas.width = w; canvas.height = h; }
    if (gpuDevice && (gpuDepthW !== w || gpuDepthH !== h)){
      if (gpuDepthTex) gpuDepthTex.destroy();
      if (gpuHdrTex) gpuHdrTex.destroy();
      gpuDepthTex = gpuDevice.createTexture({ size: [w, h], format: 'depth24plus', usage: GPUTextureUsage.RENDER_ATTACHMENT });
      gpuHdrTex = gpuDevice.createTexture({
        size: [w, h],
        format: 'rgba16float',
        usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
      });
      if (gpuPostBgl && gpuPostSamp){
        gpuPostBindGroup = gpuDevice.createBindGroup({
          layout: gpuPostBgl,
          entries: [
            { binding: 0, resource: gpuHdrTex.createView() },
            { binding: 1, resource: gpuPostSamp },
          ],
        });
      }
      gpuDepthW = w; gpuDepthH = h;
    }
  }

  let muzzleLightPos = [0, 0, 0, 0];

  function writeMeshSlot(slot, mat16, flashAmt){
    const base = (slot * MESH_SLOT_STRIDE) / 4;
    meshUniScratch.set(mat16, base);
    meshUniScratch[base + 16] = 0;
    meshUniScratch[base + 17] = 0;
    meshUniScratch[base + 18] = 0;
    meshUniScratch[base + 19] = flashAmt || 0;
  }

  const IDENTITY_MAT4 = new Float32Array([1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1]);

  function buildSceneInstances(timeSec){
    instCount = 0;
    vmInstCount = 0;
    worldMeshDraws.length = 0;
    muzzleLightPos[3] = 0;

    const hasWorldProps = !!(gpuDevice && gpuMeshWorldPipeline && worldMeshes.oilyard);
    const hasBlenderBots = !!(gpuDevice && gpuMeshWorldPipeline && worldMeshes.opTorso && worldMeshes.opLeg);

    if (hasWorldProps){
      writeMeshSlot(0, IDENTITY_MAT4, 0.0);
      worldMeshDraws.push({ slot: 0, mesh: worldMeshes.oilyard });
    }

    // 1. World geometry brushes (fallback only while 80k-tri Blender architectural world streams in!)
    if (!hasWorldProps){
      for (let i = 0; i < brushes.length; i++){
        const b = brushes[i];
        if (b.mat === 7 || b.mat === 9) continue;
        const c = matColor(b.mat);
        pushInst(b.cx, b.cy, b.cz, 0, b.hx, b.hy, b.hz, 0, c[0], c[1], c[2], b.mat);
      }
    }

    // 2. Detailed Articulated Tactical Operators (Blender .snapmesh shadow casters, or cube fallback while streaming)
    let nextMeshSlot = 1;
    for (let i = 0; i < bots.length; i++){
      const bt = bots[i];
      if (!bt.alive) continue;
      const hitF = bt.flash > 0 ? 1.0 : 0.0;
      if (hasBlenderBots && nextMeshSlot + 2 < MAX_MESH_SLOTS - 1){
        const cy = Math.cos(bt.yaw), sy = Math.sin(bt.yaw);
        const rx = cy, rz = sy;
        const bobY = Math.abs(Math.sin(bt.anim)) * 0.028;
        const legAng = Math.sin(bt.anim) * 0.52;
        const sTorso = nextMeshSlot++;
        const sLegL  = nextMeshSlot++;
        const sLegR  = nextMeshSlot++;
        writeMeshSlot(sTorso, mat4LocalEuler(bt.x, bt.y + 0.72 + bobY, bt.z, 0, -bt.yaw, 0), hitF);
        writeMeshSlot(sLegL,  mat4LocalEuler(bt.x - rx*0.125, bt.y + 0.72, bt.z - rz*0.125,  legAng, -bt.yaw, 0), hitF);
        writeMeshSlot(sLegR,  mat4LocalEuler(bt.x + rx*0.125, bt.y + 0.72, bt.z + rz*0.125, -legAng, -bt.yaw, 0), hitF);
        worldMeshDraws.push({ slot: sTorso, mesh: worldMeshes.opTorso });
        worldMeshDraws.push({ slot: sLegL,  mesh: worldMeshes.opLeg });
        worldMeshDraws.push({ slot: sLegR,  mesh: worldMeshes.opLeg });
        continue;
      }
      const swing = Math.sin(bt.anim) * 0.24;
      const cy = Math.cos(bt.yaw), sy = Math.sin(bt.yaw);
      const rx = cy, rz = sy, fx = sy, fz = -cy;
      const matCloth = hitF ? 20.0 : 11.0;
      const matGear  = hitF ? 20.0 : 5.0;
      const tanR = hitF ? 1.0 : 0.56, tanG = hitF ? 0.92 : 0.49, tanB = hitF ? 0.85 : 0.37;
      const vestR = hitF ? 1.0 : 0.36, vestG = hitF ? 0.88 : 0.20, vestB = hitF ? 0.80 : 0.16;
      const darkR = hitF ? 1.0 : 0.16, darkG = hitF ? 0.90 : 0.17, darkB = hitF ? 0.84 : 0.18;

      // Combat boots + trousers + kneepads
      pushInst(bt.x - rx*0.13 + fx*swing, bt.y + 0.10, bt.z - rz*0.13 + fz*swing, -bt.yaw, 0.09, 0.10, 0.14, 0, darkR, darkG, darkB, matCloth);
      pushInst(bt.x + rx*0.13 - fx*swing, bt.y + 0.10, bt.z + rz*0.13 - fz*swing, -bt.yaw, 0.09, 0.10, 0.14, 0, darkR, darkG, darkB, matCloth);
      pushInst(bt.x - rx*0.13 + fx*swing*0.7, bt.y + 0.44, bt.z - rz*0.13 + fz*swing*0.7, -bt.yaw, 0.10, 0.28, 0.11, 0, tanR, tanG, tanB, matCloth);
      pushInst(bt.x + rx*0.13 - fx*swing*0.7, bt.y + 0.44, bt.z + rz*0.13 - fz*swing*0.7, -bt.yaw, 0.10, 0.28, 0.11, 0, tanR, tanG, tanB, matCloth);
      // Torso + tactical ballistic plate carrier + mag pouches
      pushInst(bt.x, bt.y + 1.02, bt.z, -bt.yaw, 0.25, 0.33, 0.16, 0, tanR, tanG, tanB, matCloth);
      pushInst(bt.x, bt.y + 1.04, bt.z, -bt.yaw, 0.27, 0.24, 0.19, 0, vestR, vestG, vestB, matCloth);
      pushInst(bt.x + fx*0.19, bt.y + 0.94, bt.z + fz*0.19, -bt.yaw, 0.18, 0.07, 0.04, 0, darkR, darkG, darkB, matGear);
      // Shoulders + arms gripping rifle
      pushInst(bt.x - rx*0.33, bt.y + 1.14, bt.z - rz*0.33, -bt.yaw, 0.10, 0.14, 0.11, 0, tanR, tanG, tanB, matCloth);
      pushInst(bt.x + rx*0.33, bt.y + 1.14, bt.z + rz*0.33, -bt.yaw, 0.10, 0.14, 0.11, 0, tanR, tanG, tanB, matCloth);
      pushInst(bt.x + rx*0.24 + fx*0.20, bt.y + 1.02, bt.z + rz*0.24 + fz*0.20, -bt.yaw, 0.07, 0.07, 0.22, 0, darkR, darkG, darkB, matCloth);
      // MICH tactical helmet + balaclava + amber-red ballistic goggles
      pushInst(bt.x, bt.y + 1.50, bt.z, -bt.yaw, 0.14, 0.14, 0.15, 0, darkR, darkG, darkB, matCloth);
      pushInst(bt.x, bt.y + 1.60, bt.z, -bt.yaw, 0.18, 0.11, 0.19, 0, 0.25, 0.24, 0.21, matGear);
      pushInst(bt.x + fx*0.16, bt.y + 1.54, bt.z + fz*0.16, -bt.yaw, 0.12, 0.042, 0.035, 0, 1.0, 0.34, 0.14, 20.0);
      // 3rd-person assault rifle (receiver + barrel + magazine)
      pushInst(bt.x + rx*0.24 + fx*0.34, bt.y + 1.06, bt.z + rz*0.24 + fz*0.34, -bt.yaw, 0.035, 0.048, 0.24, 0, 0.14, 0.15, 0.17, 10.0);
      pushInst(bt.x + rx*0.24 + fx*0.64, bt.y + 1.07, bt.z + rz*0.24 + fz*0.64, -bt.yaw, 0.018, 0.018, 0.14, 0, 0.10, 0.11, 0.12, 10.0);
      pushInst(bt.x + rx*0.24 + fx*0.38, bt.y + 0.96, bt.z + rz*0.24 + fz*0.38, -bt.yaw, 0.022, 0.075, 0.032, 0, 0.18, 0.18, 0.17, 10.0);
    }

    // 2B. Visual Killstreaks: Orbiting UAV Recon Drone + Roaring Precision Airstrike Fighter Jet!
    if (hudState.uavT > 0){
      const ang = (timeSec || 0) * 0.42;
      const ux = Math.cos(ang) * 19.5, uy = 21.5, uz = Math.sin(ang) * 19.5;
      const uyaw = -ang;
      const cf = Math.cos(uyaw), sf = Math.sin(uyaw);
      // Fuselage + swept wings + V-tail + red/green wingtip nav strobes
      pushInst(ux, uy, uz, uyaw, 0.28, 0.22, 1.45, 0, 0.76, 0.78, 0.80, 5.0);
      pushInst(ux, uy + 0.04, uz, uyaw, 3.25, 0.06, 0.36, 0, 0.72, 0.74, 0.76, 5.0);
      pushInst(ux - sf*1.15, uy + 0.32, uz - cf*1.15, uyaw, 0.85, 0.24, 0.16, 0, 0.58, 0.60, 0.64, 5.0);
      const strobe = (Math.floor((timeSec || 0) * 5) % 2) === 0;
      if (strobe){
        pushInst(ux + cf*3.1, uy + 0.06, uz - sf*3.1, uyaw, 0.14, 0.14, 0.14, 0, 0.2, 1.0, 0.35, 20.0);
        pushInst(ux - cf*3.1, uy + 0.06, uz + sf*3.1, uyaw, 0.14, 0.14, 0.14, 0, 1.0, 0.22, 0.15, 20.0);
      }
    }
    if (strikeJetT > 0){
      const prog = 1.0 - (strikeJetT / 2.8); // 0 -> 1 across the yard
      const jx = -52.0 + prog * 104.0;
      const jz =  42.0 - prog * 84.0;
      const jy = 14.5 + Math.sin(prog * Math.PI) * -2.2;
      const jyaw = Math.atan2(104.0, -84.0);
      // Sleek swept-wing tactical strike jet + twin afterburner plumes!
      pushInst(jx, jy, jz, -jyaw, 0.52, 0.38, 3.10, 0, 0.36, 0.38, 0.42, 5.0);
      pushInst(jx, jy - 0.04, jz, -jyaw, 3.60, 0.09, 1.05, 0, 0.32, 0.34, 0.38, 5.0);
      pushInst(jx - Math.sin(jyaw)*2.4, jy + 0.75, jz + Math.cos(jyaw)*2.4, -jyaw, 0.95, 0.72, 0.45, 0, 0.28, 0.30, 0.34, 5.0);
      pushInst(jx - Math.sin(jyaw)*3.4, jy - 0.04, jz + Math.cos(jyaw)*3.4, -jyaw, 0.36, 0.36, 1.25, 0, 1.0, 0.65, 0.18, 20.0);
    }

    // Mark shadow-caster cutoff before tracers & particles
    shadowCastCount = instCount;

    // 3. Tracers (emissive non-shadow-casters)
    for (let i = 0; i < tracers.length; i++){
      const tr = tracers[i];
      if (tr.ttl <= 0 || tr.kind <= 0) continue;
      if (tr.kind === 1) pushSegment(tr.x0, tr.y0, tr.z0, tr.x1, tr.y1, tr.z1, 0.016, 1.0, 0.90, 0.48);
      else if (tr.kind === 2) pushSegment(tr.x0, tr.y0, tr.z0, tr.x1, tr.y1, tr.z1, 0.020, 1.0, 0.28, 0.18);
      else if (tr.kind === 3) pushSegment(tr.x0, tr.y0, tr.z0, tr.x1, tr.y1, tr.z1, 0.22, 0.35, 0.85, 1.0);
    }

    // 4. Combat Particles (brass casings, impact dust, steel sparks) + sunlit desert dust motes
    for (let i = 0; i < particles.length; i++){
      const p = particles[i];
      const fade = Math.max(0.1, p.ttl / p.maxTtl);
      pushInst(p.x, p.y, p.z, p.yaw, p.sx * (p.kind==='dust' ? 1.0 : fade), p.sy * (p.kind==='dust' ? 1.0 : fade), p.sz, p.pitch, p.r, p.g, p.b, p.mat);
    }
    for (let i = 0; i < desertMotes.length; i++){
      const dm = desertMotes[i];
      const mx = ((dm.x + timeSec * dm.vx + 22) % 44) - 22;
      const my = dm.y + Math.sin(timeSec * 0.9 + dm.phase) * 0.25;
      pushInst(mx, my, dm.z, timeSec * 0.5, 0.008, 0.008, 0.008, 0, 0.82, 0.72, 0.54, 1.0);
    }

    // 5. High-Detail Multi-Part First-Person Viewmodel + Tactical Gloved Hands (dedicated depth-cleared pass!)
    const hideForScope = (frameState.weapon === 1 && frameState.ads > 0.82);
    if (frameState.mode === 1 && frameState.respawnT <= 0 && !hideForScope){
      const hasBlenderMesh = !!(gpuDevice && gpuMeshVmPipeline && weaponMeshes[frameState.weapon]);
      const ads = frameState.ads;
      const effPitch = Math.max(-1.483, Math.min(1.483, frameState.pitch + frameState.recoilP * 0.6));
      const camX = frameState.px;
      const camY = frameState.py + frameState.eyeH + Math.sin(frameState.bob * 2.0) * 0.022 * (1.0 - ads * 0.8);
      const camZ = frameState.pz;
      const bobX = Math.cos(frameState.bob) * 0.015 * (1.0 - ads * 0.85);
      const bobY = Math.abs(Math.sin(frameState.bob)) * -0.012 * (1.0 - ads * 0.85);
      const sprintDrop = frameState.sprinting ? -0.075 : 0.0;
      const sprintYaw  = frameState.sprinting ? 0.08 : 0.0;
      const reloadDrop = hudState.reloadFrac > 0 ? Math.sin(hudState.reloadFrac * Math.PI) * -0.14 : 0.0;
      const kickZ = -frameState.recoilK * 0.055;
      const ox = (0.20 * (1.0 - ads)) + bobX - sprintYaw;
      const oy = (-0.175 * (1.0 - ads) + (-0.088) * ads) + bobY + sprintDrop + reloadDrop;
      const oz = (0.42 * (1.0 - ads) + 0.31 * ads) + kickZ;
      const w = frameState.weapon;
      const addP = (frameState.sprinting ? -0.16 : 0.0) + (hudState.reloadFrac > 0 ? -0.25 * Math.sin(hudState.reloadFrac * Math.PI) : 0.0);
      const P = (lx, ly, lz, sx, sy, sz, r, g, b, mat) => pushWeaponPart(camX, camY, camZ, frameState.yaw, effPitch, ox+lx, oy+ly, oz+lz, sx, sy, sz, r, g, b, mat, addP);

      if (!hasBlenderMesh){
      // Fallback cube viewmodel while .snapmesh streams
      P( 0.012, -0.095, -0.08, 0.036, 0.044, 0.055, 0.19, 0.18, 0.16, 11.0); // Right glove on pistol grip
      P( 0.040, -0.165, -0.20, 0.044, 0.046, 0.115, 0.44, 0.39, 0.30, 11.0); // Right sleeve
      P(-0.020, -0.042,  0.17, 0.038, 0.032, 0.052, 0.19, 0.18, 0.16, 11.0); // Left support glove
      P(-0.095, -0.135,  0.04, 0.044, 0.044, 0.135, 0.44, 0.39, 0.30, 11.0); // Left sleeve

      if (w === 0){
        // M4 CARBINE: Upper/lower receiver + quad-rail RIS + fluted barrel + flash hider + curved mag + beveled Reflex Red-Dot
        P( 0.000,  0.004,  0.00, 0.028, 0.036, 0.145, 0.17, 0.18, 0.20, 10.0); // Upper receiver
        P( 0.000, -0.022, -0.01, 0.025, 0.022, 0.115, 0.15, 0.16, 0.18, 10.0); // Lower receiver
        P( 0.000,  0.006,  0.22, 0.029, 0.030, 0.125, 0.24, 0.22, 0.19, 11.0); // Tan RIS quad-rail handguard
        P( 0.000,  0.038,  0.08, 0.016, 0.006, 0.220, 0.22, 0.23, 0.25, 10.0); // Top Picatinny rail
        P( 0.000,  0.008,  0.40, 0.012, 0.012, 0.135, 0.12, 0.13, 0.15, 10.0); // Free-float barrel
        P( 0.000,  0.008,  0.54, 0.016, 0.016, 0.026, 0.10, 0.11, 0.12, 10.0); // Birdcage flash hider
        P( 0.000,  0.042,  0.34, 0.005, 0.024, 0.008, 0.13, 0.14, 0.15, 10.0); // A2 front sight post
        P( 0.000, -0.088,  0.04, 0.019, 0.068, 0.030, 0.21, 0.20, 0.18, 10.0); // STANAG 30-rd magazine
        P( 0.000, -0.072, -0.08, 0.018, 0.052, 0.024, 0.14, 0.14, 0.14, 11.0); // Pistol grip
        P( 0.000, -0.002, -0.22, 0.022, 0.040, 0.100, 0.18, 0.18, 0.17, 11.0); // Collapsible Crane stock
        P( 0.028,  0.008,  0.02, 0.005, 0.012, 0.038, 0.28, 0.29, 0.31, 12.0); // Ejection port bolt carrier
        // Beveled Red-Dot Reflex Sight (aligned to screen center during ADS!)
        P( 0.000,  0.054, -0.02, 0.026, 0.010, 0.042, 0.13, 0.14, 0.15, 10.0); // Optic base mount
        P(-0.024,  0.082, -0.02, 0.005, 0.024, 0.034, 0.13, 0.14, 0.15, 10.0); // Left hood wall
        P( 0.024,  0.082, -0.02, 0.005, 0.024, 0.034, 0.13, 0.14, 0.15, 10.0); // Right hood wall
        P( 0.000,  0.105, -0.02, 0.026, 0.005, 0.034, 0.13, 0.14, 0.15, 10.0); // Top hood arch
        P( 0.000,  0.084, -0.02, 0.0032,0.0032,0.0032, 1.0, 0.16, 0.10, 20.0); // Crisp glowing red dot
      } else if (w === 1){
        // INTERCEPTOR .408: Tan monolithic chassis + long fluted barrel + slotted brake + bolt handle + variable sniper scope
        P( 0.000,  0.004,  0.03, 0.032, 0.038, 0.200, 0.54, 0.47, 0.35, 11.0); // Desert tan monolithic receiver
        P( 0.000,  0.040,  0.08, 0.018, 0.007, 0.180, 0.16, 0.17, 0.19, 10.0); // Top scope rail
        P( 0.000,  0.012,  0.42, 0.015, 0.015, 0.250, 0.13, 0.14, 0.16, 10.0); // Free-floating fluted barrel
        P( 0.000,  0.012,  0.69, 0.024, 0.020, 0.045, 0.10, 0.11, 0.12, 10.0); // Slotted muzzle brake
        P( 0.036,  0.014, -0.04, 0.024, 0.008, 0.008, 0.34, 0.35, 0.37, 10.0); // Bolt handle
        P( 0.056,  0.010, -0.04, 0.011, 0.011, 0.011, 0.14, 0.15, 0.16, 10.0); // Bolt knob
        P( 0.000, -0.068,  0.05, 0.022, 0.052, 0.042, 0.16, 0.17, 0.18, 10.0); // .408 box magazine
        P( 0.000,  0.078,  0.04, 0.024, 0.024, 0.175, 0.11, 0.12, 0.13, 10.0); // Main scope tube
        P( 0.000,  0.078,  0.22, 0.032, 0.032, 0.042, 0.10, 0.11, 0.12, 10.0); // Objective bell
        P( 0.000,  0.108,  0.04, 0.011, 0.012, 0.011, 0.22, 0.23, 0.25, 10.0); // Elevation turret
        P( 0.030,  0.078,  0.04, 0.010, 0.010, 0.010, 0.22, 0.23, 0.25, 10.0); // Windage turret
        P(-0.024, -0.032,  0.24, 0.008, 0.008, 0.110, 0.15, 0.16, 0.17, 10.0); // Folded bipod left
        P( 0.024, -0.032,  0.24, 0.008, 0.008, 0.110, 0.15, 0.16, 0.17, 10.0); // Folded bipod right
      } else {
        // UMP-45 SMG: Angular polymer receiver + shrouded barrel + long straight .45 mag + crisp iron sights
        P( 0.000,  0.006, -0.01, 0.030, 0.044, 0.155, 0.16, 0.17, 0.19, 11.0); // Polymer receiver
        P( 0.000,  0.002,  0.18, 0.018, 0.018, 0.075, 0.10, 0.11, 0.12, 10.0); // Shrouded .45 barrel
        P( 0.000, -0.098,  0.04, 0.016, 0.088, 0.022, 0.13, 0.14, 0.15, 11.0); // Straight .45 magazine
        P( 0.000,  0.056, -0.04, 0.022, 0.012, 0.115, 0.18, 0.19, 0.21, 10.0); // Top rail
        P(-0.016,  0.074, -0.07, 0.004, 0.014, 0.012, 0.14, 0.15, 0.16, 10.0); // Rear aperture left
        P( 0.016,  0.074, -0.07, 0.004, 0.014, 0.012, 0.14, 0.15, 0.16, 10.0); // Rear aperture right
        P( 0.000,  0.074,  0.14, 0.0035,0.015, 0.006, 0.25, 0.96, 0.52, 20.0); // Tritium green front sight
      }

      }
      if (frameState.muzzle > 0){
        const mz = w === 1 ? 0.74 : (w === 2 ? 0.27 : 0.58);
        const mScale = 0.045 + Math.random() * 0.035;
        P(0, 0.01, mz, mScale, mScale * 0.55, mScale * 1.4, 1.0, 0.88, 0.42, 20.0);
        P(0, 0.01, mz, mScale * 0.55, mScale, mScale * 1.1, 1.0, 0.72, 0.22, 20.0);
        // Dynamic world-space point light position at muzzle!
        const cp = Math.cos(effPitch), sp = Math.sin(effPitch);
        const cy = Math.cos(frameState.yaw), syw = Math.sin(frameState.yaw);
        muzzleLightPos[0] = camX + syw * cp * (oz + mz) + cy * ox;
        muzzleLightPos[1] = camY + sp * (oz + mz) + oy;
        muzzleLightPos[2] = camZ - cy * cp * (oz + mz) + syw * ox;
        muzzleLightPos[3] = 3.2 * frameState.muzzle * 16.0;
      }
    }
  }

  function renderFrame(timeSec){
    resizeCanvas();
    buildSceneInstances(timeSec || 0);
    const w = canvas.width, h = canvas.height;
    const aspect = w / Math.max(1, h);

    // Literal IW4 cg_fov = 65 (4:3 Hor+ -> 50.534 deg vertical FOV)
    const ads = frameState.ads;
    const targetVFov = frameState.weapon === 1 ? IW4_VFOV_SCOPE : (frameState.weapon === 2 ? IW4_VFOV_ADS_SMG : IW4_VFOV_ADS_AR);
    const vFovDeg = IW4_VFOV_DEFAULT + (targetVFov - IW4_VFOV_DEFAULT) * ads;
    const vFovRad = vFovDeg * Math.PI / 180;

    // Authentic IW4 Sniper Scope Figure-8 Breathing Sway (steadied by Hold Breath [Shift / L3]!)
    let swayYaw = 0, swayPit = 0;
    if (frameState.mode === 1 && frameState.weapon === 1 && ads > 0.70){
      const breathMult = (scopeHoldBreath && scopeBreathRem > 0.05) ? 0.06 : 1.0;
      const tS = timeSec || 0;
      swayYaw = Math.sin(tS * 1.45) * 0.0046 * ads * breathMult;
      swayPit = Math.sin(tS * 2.90) * 0.0032 * ads * breathMult;
    }
    const effYaw   = frameState.yaw + swayYaw;
    const effPitch = Math.max(-1.483, Math.min(1.483, frameState.pitch + frameState.recoilP + swayPit));
    const camX = frameState.px;
    const camY = frameState.py + frameState.eyeH + (frameState.mode === 1 ? Math.sin(frameState.bob * 2.0) * 0.022 * (1.0 - ads * 0.8) : 0);
    const camZ = frameState.pz;
    const cp = Math.cos(effPitch), sp = Math.sin(effPitch);
    const dx = Math.sin(effYaw) * cp, dy = sp, dz = -Math.cos(effYaw) * cp;
    const view = mat4LookAt(camX, camY, camZ, camX + dx, camY + dy, camZ + dz);

    // Warm 2009 desert sun & dust haze
    const sunX = 0.54, sunY = 0.77, sunZ = 0.34;
    const fogR = 0.78, fogG = 0.68, fogB = 0.53;

    if (gpuDevice && gpuCtx && gpuPipeline && gpuDepthTex && gpuShadowTex){
      const proj = mat4Perspective(vFovRad, aspect, 0.06, 320.0, true);
      const vp = mat4Mul(proj, view);
      const invVP = mat4Invert(vp);

      // Directional sun orthographic shadow frustum covering full 40x40m yard + 16.5m refinery smokestack!
      const lightView = mat4LookAt(sunX * 48.0, sunY * 48.0, sunZ * 48.0, 0, 2.5, 0);
      const lightProj = mat4Ortho(-32.0, 32.0, -32.0, 32.0, 4.0, 108.0);
      const lightVP = mat4Mul(lightProj, lightView);

      const uni = new Float32Array(64);
      uni.set(vp, 0);
      uni.set(invVP, 16);
      uni.set(lightVP, 32);
      uni[48]=camX; uni[49]=camY; uni[50]=camZ; uni[51]=(timeSec || 0);
      uni[52]=sunX; uni[53]=sunY; uni[54]=sunZ; uni[55]=0.0006;
      uni[56]=fogR; uni[57]=fogG; uni[58]=fogB; uni[59]=1.0;
      uni[60]=muzzleLightPos[0]; uni[61]=muzzleLightPos[1]; uni[62]=muzzleLightPos[2]; uni[63]=Math.min(4.5, muzzleLightPos[3]);

      gpuDevice.queue.writeBuffer(gpuUniformBuf, 0, uni);
      if (instCount > 0) gpuDevice.queue.writeBuffer(gpuInstBuf, 0, instData.subarray(0, instCount * 12));
      if (vmInstCount > 0) gpuDevice.queue.writeBuffer(gpuVmInstBuf, 0, vmInstData.subarray(0, vmInstCount * 12));

      const enc = gpuDevice.createCommandEncoder();

      // Precompute first-person viewmodel transform into reserved dynamic slot (MAX_MESH_SLOTS - 1) BEFORE single queue upload!
      const VM_MESH_SLOT = MAX_MESH_SLOTS - 1;
      const activeWMesh = weaponMeshes[frameState.weapon];
      const hideScopeMesh = (frameState.weapon === 1 && frameState.ads > 0.78);
      const drawBlenderVm = !!(gpuMeshVmPipeline && activeWMesh && frameState.mode === 1 && frameState.respawnT <= 0 && !hideScopeMesh);
      if (drawBlenderVm){
        const fX = dx, fY = dy, fZ = dz;
        const rX = Math.cos(effYaw), rY = 0, rZ = Math.sin(effYaw);
        const uX = rY * fZ - rZ * fY;
        const uY = rZ * fX - rX * fZ;
        const uZ = rX * fY - rY * fX;
        const camBasis = mat4FromCamBasis(camX, camY, camZ, rX, rY, rZ, uX, uY, uZ, -fX, -fY, -fZ);

        const wId = frameState.weapon;
        const sightY = (wId === 0) ? 0.086 : (wId === 1 ? 0.084 : 0.070);
        const hipX = (wId === 1) ? 0.19 : 0.175;
        const hipY = (wId === 1) ? -0.175 : -0.165;
        const hipZ = (wId === 1) ? 0.34 : 0.33;
        const adsZ = (wId === 0) ? 0.24 : (wId === 1 ? 0.28 : 0.24);

        const adsE = ads * ads * (3.0 - 2.0 * ads);
        const bobAmt = (1.0 - adsE * 0.88);
        const bobX = Math.cos(frameState.bob) * 0.012 * bobAmt;
        const bobY = Math.abs(Math.sin(frameState.bob)) * -0.010 * bobAmt;
        const sprT = frameState.sprinting ? (1.0 - adsE) : 0.0;
        const relSin = hudState.reloadFrac > 0 ? Math.sin(hudState.reloadFrac * Math.PI) : 0.0;
        const boltSin = (wId === 1 && sniperBoltT > 0) ? Math.sin(Math.min(1.0, sniperBoltT / 0.55) * Math.PI) : 0.0;
        const kickZ = frameState.recoilK * 0.048;

        const lx = hipX * (1.0 - adsE) + bobX + vmSwayX * (1.0 - adsE * 0.75) - sprT * 0.095;
        const ly = hipY * (1.0 - adsE) + (-sightY) * adsE + bobY + vmSwayY * (1.0 - adsE * 0.75) - sprT * 0.068 - relSin * 0.13;
        const lz = -(hipZ * (1.0 - adsE) + adsZ * adsE - kickZ);

        const rotX = frameState.recoilK * 0.075 - sprT * 0.18 - relSin * 0.38 + boltSin * 0.16;
        const rotY = sprT * 0.48 - vmSwayX * 1.4 - relSin * 0.22;
        const rotZ = -sprT * 0.24 + relSin * 0.42 + boltSin * 0.34;

        const localM = mat4LocalEuler(lx, ly, lz, rotX, rotY, rotZ);
        writeMeshSlot(VM_MESH_SLOT, mat4Mul(camBasis, localM), 0.0);
      }

      if (worldMeshDraws.length > 0 || drawBlenderVm){
        gpuDevice.queue.writeBuffer(gpuMeshUniformBuf, 0, meshUniScratch);
      }

      // PASS 1: 2048x2048 Directional Sun Shadow Map (Brushes + Blender Oil-Yard Props + Articulated Bots!)
      if (shadowCastCount > 0 || worldMeshDraws.length > 0){
        const sPass = enc.beginRenderPass({
          colorAttachments: [],
          depthStencilAttachment: {
            view: gpuShadowTex.createView(),
            depthClearValue: 1.0, depthLoadOp: 'clear', depthStoreOp: 'store',
          },
        });
        if (shadowCastCount > 0){
          sPass.setPipeline(gpuShadowPipeline);
          sPass.setBindGroup(0, gpuShadowBindGroup);
          sPass.setVertexBuffer(0, gpuVtxBuf);
          sPass.setVertexBuffer(1, gpuInstBuf);
          sPass.draw(36, shadowCastCount, 0, 0);
        }
        if (worldMeshDraws.length > 0 && gpuMeshShadowPipeline){
          sPass.setPipeline(gpuMeshShadowPipeline);
          sPass.setBindGroup(0, gpuShadowBindGroup);
          for (let d = 0; d < worldMeshDraws.length; d++){
            const dr = worldMeshDraws[d];
            sPass.setBindGroup(1, gpuMeshBindGroup, [dr.slot * MESH_SLOT_STRIDE]);
            sPass.setVertexBuffer(0, dr.mesh.vb);
            sPass.setIndexBuffer(dr.mesh.ib, 'uint32');
            sPass.drawIndexed(dr.mesh.icount, 1, 0, 0, 0);
          }
        }
        sPass.end();
      }

      // PASS 2: Linear HDR Desert Skybox + Shadow-Mapped PBR World -> rgba16float HDR Target
      const swapView  = gpuCtx.getCurrentTexture().createView();
      const colorView = gpuHdrTex ? gpuHdrTex.createView() : swapView;
      const depthView = gpuDepthTex.createView();
      const pass = enc.beginRenderPass({
        colorAttachments: [{ view: colorView, loadOp: 'clear', storeOp: 'store', clearValue: { r: fogR, g: fogG, b: fogB, a: 1.0 } }],
        depthStencilAttachment: { view: depthView, depthClearValue: 1.0, depthLoadOp: 'clear', depthStoreOp: 'store' },
      });
      pass.setPipeline(gpuSkyPipeline);
      pass.setBindGroup(0, gpuShadowBindGroup);
      pass.draw(3, 1, 0, 0);

      if (instCount > 0){
        pass.setPipeline(gpuPipeline);
        pass.setBindGroup(0, gpuBindGroup);
        pass.setVertexBuffer(0, gpuVtxBuf);
        pass.setVertexBuffer(1, gpuInstBuf);
        pass.draw(36, instCount, 0, 0);
      }
      if (worldMeshDraws.length > 0 && gpuMeshWorldPipeline){
        pass.setPipeline(gpuMeshWorldPipeline);
        pass.setBindGroup(0, gpuBindGroup);
        for (let d = 0; d < worldMeshDraws.length; d++){
          const dr = worldMeshDraws[d];
          pass.setBindGroup(1, gpuMeshBindGroup, [dr.slot * MESH_SLOT_STRIDE]);
          pass.setVertexBuffer(0, dr.mesh.vb);
          pass.setIndexBuffer(dr.mesh.ib, 'uint32');
          pass.drawIndexed(dr.mesh.icount, 1, 0, 0, 0);
        }
      }
      pass.end();

      // PASS 3: Depth-Cleared First-Person Viewmodel (Blender .snapmesh PBR + zero wall clipping!)
      if (drawBlenderVm || vmInstCount > 0){
        const vmPass = enc.beginRenderPass({
          colorAttachments: [{ view: colorView, loadOp: 'load', storeOp: 'store' }],
          depthStencilAttachment: { view: depthView, depthClearValue: 1.0, depthLoadOp: 'clear', depthStoreOp: 'store' },
        });
        if (drawBlenderVm){
          vmPass.setPipeline(gpuMeshVmPipeline);
          vmPass.setBindGroup(0, gpuBindGroup);
          vmPass.setBindGroup(1, gpuMeshBindGroup, [VM_MESH_SLOT * MESH_SLOT_STRIDE]);
          vmPass.setVertexBuffer(0, activeWMesh.vb);
          vmPass.setIndexBuffer(activeWMesh.ib, 'uint32');
          vmPass.drawIndexed(activeWMesh.icount, 1, 0, 0, 0);
        }
        if (vmInstCount > 0){
          vmPass.setPipeline(gpuVmPipeline);
          vmPass.setBindGroup(0, gpuBindGroup);
          vmPass.setVertexBuffer(0, gpuVtxBuf);
          vmPass.setVertexBuffer(1, gpuVmInstBuf);
          vmPass.draw(36, vmInstCount, 0, 0);
        }
        vmPass.end();
      }

      // PASS 4: Full-Screen HDR Bloom + Unsharp-Mask Sharpening + ACES + Linear->sRGB Gamma!
      if (gpuPostPipeline && gpuPostBindGroup){
        const postPass = enc.beginRenderPass({
          colorAttachments: [{ view: swapView, loadOp: 'clear', storeOp: 'store', clearValue: { r: 0, g: 0, b: 0, a: 1 } }],
        });
        postPass.setPipeline(gpuPostPipeline);
        postPass.setBindGroup(0, gpuPostBindGroup);
        postPass.draw(3, 1, 0, 0);
        postPass.end();
      }

      gpuDevice.queue.submit([enc.finish()]);
    } else if (gl && glProg){
      const proj = mat4Perspective(vFovRad, aspect, 0.08, 160.0, false);
      const vp = mat4Mul(proj, view);
      gl.viewport(0, 0, w, h); gl.clearColor(fogR, fogG, fogB, 1.0);
      gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
      gl.useProgram(glProg);
      gl.uniformMatrix4fv(glLocVP, false, vp);
      gl.uniform3f(glLocCam, camX, camY, camZ);
      gl.uniform3f(glLocSun, sunX, sunY, sunZ);
      gl.uniform3f(glLocFog, fogR, fogG, fogB);
      gl.bindVertexArray(glVao);
      gl.bindBuffer(gl.ARRAY_BUFFER, glInstBuf);
      gl.bufferSubData(gl.ARRAY_BUFFER, 0, instData.subarray(0, instCount * 12));
      gl.drawArraysInstanced(gl.TRIANGLES, 0, 36, instCount);
      if (vmInstCount > 0){
        gl.clear(gl.DEPTH_BUFFER_BIT);
        gl.bufferSubData(gl.ARRAY_BUFFER, 0, vmInstData.subarray(0, vmInstCount * 12));
        gl.drawArraysInstanced(gl.TRIANGLES, 0, 36, vmInstCount);
      }
      gl.bindVertexArray(null);
    }
  }

  // Authentic MW2 rotating player-centric tactical UAV radar (player fixed center facing UP!)
  function renderRadar(){
    if (!radarCtx || !radarCanvas) return;
    const W = radarCanvas.width, H = radarCanvas.height;
    const cx = W * 0.5, cy = H * 0.5;
    const scale = W / 36.0;
    radarCtx.clearRect(0, 0, W, H);
    radarCtx.fillStyle = 'rgba(26, 23, 19, 0.62)';
    radarCtx.fillRect(0, 0, W, H);

    // Subtle tactical grid & scanlines
    radarCtx.fillStyle = 'rgba(242, 236, 225, 0.05)';
    for (let y = 0; y < H; y += 5) radarCtx.fillRect(0, y, W, 1);

    // Rotate & translate world geometry around player position & look yaw (-yaw aligns forward to -Y UP!)
    radarCtx.save();
    radarCtx.translate(cx, cy);
    radarCtx.rotate(-frameState.yaw);
    radarCtx.translate(-frameState.px * scale, -frameState.pz * scale);

    // Compound perimeter outline
    radarCtx.strokeStyle = 'rgba(242, 236, 225, 0.45)';
    radarCtx.lineWidth = 1.2;
    radarCtx.strokeRect(-20.2 * scale, -20.2 * scale, 40.4 * scale, 40.4 * scale);

    // Map architecture silhouettes
    radarCtx.fillStyle = 'rgba(242, 236, 225, 0.24)';
    radarCtx.strokeStyle = 'rgba(242, 236, 225, 0.42)';
    radarCtx.lineWidth = 0.9;
    for (let i = 1; i < brushes.length; i++){
      const b = brushes[i];
      if (b.cy > 4.2 || b.mat === 7) continue;
      const rx = (b.cx - b.hx) * scale;
      const ry = (b.cz - b.hz) * scale;
      const rw = b.hx * 2 * scale, rh = b.hz * 2 * scale;
      radarCtx.fillRect(rx, ry, rw, rh);
      radarCtx.strokeRect(rx, ry, rw, rh);
    }

    // Hostile red dots (rotated cleanly into player-forward frame!)
    for (let i = 0; i < bots.length; i++){
      const bt = bots[i];
      if (!bt.alive) continue;
      const dist = Math.hypot(bt.x - frameState.px, bt.z - frameState.pz);
      if (hudState.uavT > 0 || dist < 14.5){
        const bx = bt.x * scale, by = bt.z * scale;
        radarCtx.fillStyle = 'rgba(255, 68, 58, 0.34)';
        radarCtx.beginPath(); radarCtx.arc(bx, by, 6.2, 0, Math.PI * 2); radarCtx.fill();
        radarCtx.fillStyle = '#ff443a';
        radarCtx.beginPath(); radarCtx.arc(bx, by, 3.0, 0, Math.PI * 2); radarCtx.fill();
      }
    }
    radarCtx.restore();

    // Active UAV radar sweep pulse line
    if (hudState.uavT > 0){
      const sweep = ((performance.now() * 0.0011) % 1) * W;
      radarCtx.fillStyle = 'rgba(207, 159, 86, 0.28)';
      radarCtx.fillRect(sweep - 2.5, 0, 5, H);
    }

    // Rotating North compass pip on rim
    const nAng = -frameState.yaw - Math.PI * 0.5;
    const nx = cx + Math.cos(nAng) * (W * 0.43);
    const ny = cy + Math.sin(nAng) * (H * 0.43);
    radarCtx.fillStyle = 'rgba(207, 159, 86, 0.92)';
    radarCtx.font = '700 9px "JetBrains Mono", monospace';
    radarCtx.textAlign = 'center';
    radarCtx.textBaseline = 'middle';
    radarCtx.fillText('N', Math.max(8, Math.min(W - 8, nx)), Math.max(9, Math.min(H - 9, ny)));

    // Iconic MW2 yellow player chevron — ALWAYS fixed dead-center pointing straight UP!
    radarCtx.save();
    radarCtx.translate(cx, cy);
    radarCtx.fillStyle = '#f6d365';
    radarCtx.strokeStyle = '#141210';
    radarCtx.lineWidth = 1.4;
    radarCtx.beginPath();
    radarCtx.moveTo(0, -7);
    radarCtx.lineTo(5.2, 5);
    radarCtx.lineTo(0, 2.2);
    radarCtx.lineTo(-5.2, 5);
    radarCtx.closePath();
    radarCtx.fill();
    radarCtx.stroke();
    radarCtx.restore();
  }

  // Screen & Class UI helpers
  function setScreen(next){
    uiScreen = next;
    const screens = ['TITLE', 'MAIN', 'LOBBY', 'CLASS', 'OPTIONS', 'CHOOSE_CLASS', 'PLAYING', 'VICTORY'];
    screens.forEach(s => {
      const node = q(`[data-screen="${s}"]`);
      if (node) node.classList.toggle('is-hidden', s !== next);
    });
    const hud = q('[data-snap-hud]');
    if (hud) hud.classList.toggle('is-hidden', next !== 'PLAYING');
    const menuBg = q('[data-mw2-backdrop]');
    if (menuBg) menuBg.classList.toggle('is-hidden', next === 'PLAYING');

    if (next === 'LOBBY'){
      lobbyCountdown = 10.0;
      lobbyLastSec = 10;
      renderLobbyRoster();
    } else if (next === 'CLASS'){
      renderClassPreview();
    } else if (next === 'OPTIONS'){
      renderOptionsUI();
    }
    syncPauseOverlay();
  }

  function syncLoadoutToWasm(){
    if (wasmEx && wasmEx.snap_set_loadout){
      wasmEx.snap_set_loadout(loadout.weapon, loadout.perk1, loadout.perk2, loadout.perk3);
    }
  }

  function renderClassPreview(){
    const w = WEAPON_SPECS[loadout.weapon] || WEAPON_SPECS[0];
    const p1 = PERK1_LIST[loadout.perk1] || PERK1_LIST[0];
    const p2 = PERK2_LIST[loadout.perk2] || PERK2_LIST[0];
    const p3 = PERK3_LIST[loadout.perk3] || PERK3_LIST[0];

    const setT = (sel, txt)=>{ const n = q(sel); if (n) n.textContent = txt; };
    setT('[data-cac-weap-name]', w.fullName);
    setT('[data-cac-weap-cls]', w.cls);
    setT('[data-cac-weap-desc]', w.desc);
    setT('[data-cac-p1-name]', p1.name);
    setT('[data-cac-p1-desc]', p1.desc);
    setT('[data-cac-p2-name]', p2.name);
    setT('[data-cac-p2-desc]', p2.desc);
    setT('[data-cac-p3-name]', p3.name);
    setT('[data-cac-p3-desc]', p3.desc);

    const setBar = (sel, val)=>{ const n = q(sel); if (n) n.style.width = `${Math.min(100, val)}%`; };
    setBar('[data-stat-acc]', w.stats.acc + (loadout.perk3 === 0 ? 8 : 0));
    setBar('[data-stat-dmg]', w.stats.dmg + (loadout.perk2 === 0 ? 18 : 0));
    setBar('[data-stat-rng]', w.stats.rng);
    setBar('[data-stat-rof]', w.stats.rof);
    setBar('[data-stat-mob]', w.stats.mob + (loadout.perk2 === 1 ? 6 : 0));

    qa('[data-cac-weapon]').forEach(btn => {
      btn.classList.toggle('is-active', parseInt(btn.getAttribute('data-cac-weapon'), 10) === loadout.weapon);
    });
    qa('[data-cac-p1]').forEach(btn => {
      btn.classList.toggle('is-active', parseInt(btn.getAttribute('data-cac-p1'), 10) === loadout.perk1);
    });
    qa('[data-cac-p2]').forEach(btn => {
      btn.classList.toggle('is-active', parseInt(btn.getAttribute('data-cac-p2'), 10) === loadout.perk2);
    });
    qa('[data-cac-p3]').forEach(btn => {
      btn.classList.toggle('is-active', parseInt(btn.getAttribute('data-cac-p3'), 10) === loadout.perk3);
    });
    syncLoadoutToWasm();
  }

  function renderOptionsUI(){
    const setT = (sel, txt)=>{ const n = q(sel); if (n) n.textContent = txt; };
    setT('[data-opt-sens-val]', MW2_SENS_LABELS[mw2Opts.sensitivity] || '2 (Medium)');
    setT('[data-opt-layout-val]', mw2Opts.buttonLayout);
    setT('[data-opt-invert-val]', mw2Opts.lookInversion ? 'ENABLED' : 'DISABLED');
    setT('[data-opt-vib-val]', mw2Opts.vibration ? 'ENABLED' : 'DISABLED');
    setT('[data-opt-vol-val]', `${mw2Opts.volume * 10}%`);
  }

  function renderCallingCard(p){
    const setT = (sel, txt)=>{ const n = q(sel); if (n) n.textContent = txt; };
    setT('[data-cc-title]', p.title);
    setT('[data-cc-tag]', `[${p.tag}] ${p.name}`);
    setT('[data-cc-rank]', `LV ${p.rank} • PRESTIGE ${p.prestige}`);
  }

  function renderLobbyRoster(){
    const list = q('[data-lobby-roster]');
    if (!list) return;
    const all = [
      { tag:'SNAP', name:'OPERATOR', rank:70, prestige:10, title:'JOINED THE CLUB', motto:'HOST • LOCAL', self:true },
      ...BOT_PROFILES
    ];
    list.innerHTML = all.map((p, idx) => `
      <div class="roster-row ${p.self ? 'is-self' : ''}" data-roster-idx="${idx}">
        <span class="r-rank"><span class="r-star">★</span>${p.rank}</span>
        <span class="r-name"><span class="r-tag">[${p.tag}]</span> ${p.name}</span>
        <span class="r-ping" title="4-Bar Host Connection"><i></i><i></i><i></i><i></i></span>
      </div>
    `).join('');
    renderCallingCard(all[0]);
    list.querySelectorAll('[data-roster-idx]').forEach(row => {
      row.addEventListener('mouseenter', ()=>{
        audio.playUiHover();
        const i = parseInt(row.getAttribute('data-roster-idx'), 10);
        if (all[i]) renderCallingCard(all[i]);
      });
    });
  }

  function syncPauseOverlay(){
    const pauseEl = q('[data-snap-pause]');
    if (!pauseEl) return;
    const paused = (uiScreen === 'PLAYING' && frameState.mode === 1 && !pointerLocked && !gamepadConnected);
    pauseEl.classList.toggle('is-hidden', !paused);
  }

  function launchIntoMatch(weapOverride){
    if (typeof weapOverride === 'number') loadout.weapon = weapOverride;
    syncLoadoutToWasm();
    curStance = 0;
    killfeedItems = [];
    const kf = q('[data-snap-killfeed]'); if (kf) kf.innerHTML = '';
    if (wasmEx && wasmEx.snap_start_match) wasmEx.snap_start_match(loadout.weapon);
    setScreen('PLAYING');
    if (canvas && canvas.requestPointerLock && !gamepadConnected){
      try { canvas.requestPointerLock(); } catch(_e){}
    }
  }

  let fpsAccum = 0, fpsFrames = 0, fpsDisplay = 60, lastSimMs = 0.0;
  let killfeedItems = [];
  let popupTimer = 0, medalTimer = 0;

  function pushKillfeed(text, isHeadshot){
    killfeedItems.unshift({ text, isHeadshot });
    if (killfeedItems.length > 4) killfeedItems.pop();
    const kf = q('[data-snap-killfeed]');
    if (!kf) return;
    kf.innerHTML = killfeedItems.map(it => `<div class="kf-row ${it.isHeadshot ? 'kf-hs' : ''}">${it.text}</div>`).join('');
  }

  function showScorePopup(text){
    popupTimer = 1.25;
    const pop = q('[data-snap-popup]');
    if (pop){ pop.textContent = text; pop.classList.add('is-active'); }
  }

  function showMedalBanner(text){
    medalTimer = 2.0;
    const m = q('[data-snap-medal]');
    if (m){ m.textContent = text; m.classList.add('is-active'); }
  }

  function rumbleGamepad(weak, strong, ms){
    if (!mw2Opts.vibration) return;
    try {
      const pads = navigator.getGamepads ? navigator.getGamepads() : [];
      for (let i = 0; i < pads.length; i++){
        const p = pads[i];
        if (p && p.vibrationActuator && p.vibrationActuator.playEffect){
          p.vibrationActuator.playEffect('dual-rumble', { startDelay:0, duration:ms, weakMagnitude:weak, strongMagnitude:strong }).catch(()=>{});
          break;
        }
      }
    } catch(_e){}
  }

  function updateHUD(dt){
    const perfEl = q('[data-snap-perf]');
    if (perfEl) perfEl.textContent = `${fpsDisplay} FPS • ${lastSimMs.toFixed(2)}ms Julia`;

    // Live Lobby 10-second MW2 Countdown with authentic 5-4-3-2-1 beeps!
    if (uiScreen === 'LOBBY'){
      lobbyCountdown -= dt;
      const sec = Math.max(0, Math.ceil(lobbyCountdown));
      if (sec !== lobbyLastSec){
        lobbyLastSec = sec;
        if (sec <= 5 && sec >= 1) audio.playCountdownBeep(false);
        else if (sec === 0) audio.playCountdownBeep(true);
      }
      const cdEl = q('[data-lobby-countdown]');
      if (cdEl) cdEl.textContent = `MATCH STARTING IN 0:${String(sec).padStart(2, '0')}`;
      if (lobbyCountdown <= 0){
        setScreen('CHOOSE_CLASS');
      }
    }

    if (frameState.mode === 2 && uiScreen === 'PLAYING'){
      if (document.pointerLockElement) document.exitPointerLock();
      setScreen('VICTORY');
      const vs = q('[data-snap-victory-stats]');
      if (vs){
        const kd = hudState.deaths > 0 ? (hudState.kills / hudState.deaths).toFixed(2) : hudState.kills.toFixed(2);
        vs.textContent = `${hudState.kills} KILLS • ${hudState.deaths} DEATHS • ${kd} K/D • BEST STREAK ${hudState.bestStreak} • SCORE ${hudState.score}`;
      }
      return;
    }

    syncPauseOverlay();
    if (uiScreen !== 'PLAYING' || frameState.mode !== 1) return;

    // Top-left match timer & MW2 slanted score bars
    const mins = Math.floor(frameState.matchT / 60);
    const secs = Math.floor(frameState.matchT % 60);
    const timerEl = q('[data-hud-timer]');
    if (timerEl) timerEl.textContent = `${mins}:${String(secs).padStart(2, '0')}`;

    let topBotKills = 0;
    for (let i = 0; i < bots.length; i++){ if (bots[i].kills > topBotKills) topBotKills = bots[i].kills; }
    const statusEl = q('[data-hud-status]');
    if (statusEl){
      if (hudState.kills > topBotKills){ statusEl.textContent = 'WINNING'; statusEl.className = 'mw2-status is-win'; }
      else if (hudState.kills < topBotKills){ statusEl.textContent = 'LOSING'; statusEl.className = 'mw2-status is-lose'; }
      else { statusEl.textContent = 'TIED'; statusEl.className = 'mw2-status is-tie'; }
    }
    const myK = q('[data-hud-my-k]'); if (myK) myK.textContent = String(hudState.kills);
    const enK = q('[data-hud-en-k]'); if (enK) enK.textContent = String(topBotKills);
    const myBar = q('[data-hud-my-bar]'); if (myBar) myBar.style.width = `${Math.min(100, (hudState.kills / 30) * 100)}%`;
    const enBar = q('[data-hud-en-bar]'); if (enBar) enBar.style.width = `${Math.min(100, (topBotKills / 30) * 100)}%`;

    // Bottom-right MW2 individual vertical bullet ticks + reserve ammo!
    const wSpec = WEAPON_SPECS[frameState.weapon] || WEAPON_SPECS[0];
    const wn = q('[data-snap-weap-name]'); if (wn) wn.textContent = wSpec.name;
    const resEl = q('[data-snap-res]'); if (resEl) resEl.textContent = String(hudState.res);
    const ticksEl = q('[data-ammo-ticks]');
    if (ticksEl){
      const cap = Math.max(1, hudState.magCap);
      const cur = Math.max(0, hudState.mag);
      if (ticksEl.dataset.lastKey !== `${cur}/${cap}`){
        ticksEl.dataset.lastKey = `${cur}/${cap}`;
        let html = '';
        for (let i = 0; i < cap; i++){
          const filled = i < cur;
          const low = cur <= Math.max(2, Math.floor(cap * 0.2));
          html += `<span class="ammo-tick ${filled ? (low ? 'is-low' : 'is-on') : 'is-off'}"></span>`;
        }
        ticksEl.innerHTML = html;
      }
    }

    const stanceEl = q('[data-hud-stance]');
    if (stanceEl){
      stanceEl.textContent = frameState.stance === 2 ? 'PRONE' : (frameState.stance === 1 ? 'CROUCH' : 'STAND');
    }

    const relBar = q('[data-snap-reload-bar]'), relFill = q('[data-snap-reload-fill]');
    if (relBar && relFill){
      const reloading = hudState.reloadFrac > 0.001 && hudState.reloadFrac < 0.999;
      relBar.classList.toggle('is-active', reloading);
      if (reloading) relFill.style.width = `${Math.round(hudState.reloadFrac * 100)}%`;
    }

    const uavEl = q('[data-snap-uav-pill]');
    if (uavEl){
      uavEl.classList.toggle('is-ready', hudState.uavReady === 1);
      uavEl.classList.toggle('is-active', hudState.uavT > 0);
      uavEl.textContent = hudState.uavT > 0 ? `UAV ${Math.ceil(hudState.uavT)}s` : (hudState.uavReady ? '[4] UAV READY' : '3 • UAV');
    }
    const strEl = q('[data-snap-strike-pill]');
    if (strEl){
      strEl.classList.toggle('is-ready', hudState.strikeReady === 1);
      strEl.textContent = hudState.strikeReady ? '[5] PRECISION STRIKE' : '5 • STRIKE';
    }

    // Crosshair & Sniper Scope
    const xhair = q('[data-snap-crosshair]'), scope = q('[data-snap-scope]');
    const scoped = (frameState.weapon === 1 && frameState.ads > 0.82);
    if (scope) scope.classList.toggle('is-active', scoped);
    if (xhair){
      xhair.style.opacity = scoped ? '0' : String(Math.max(0.0, 1.0 - frameState.ads * 1.15));
      const stanceShrink = frameState.stance === 2 ? -4 : (frameState.stance === 1 ? -2 : 0);
      const gap = Math.max(5, Math.round(9 + (1.0 - frameState.ads) * 9 + frameState.recoilK * 14 + (frameState.sprinting ? 10 : 0) + stanceShrink));
      xhair.style.setProperty('--xh-gap', `${gap}px`);
    }

    // Hitmarker X
    const hm = q('[data-snap-hitmarker]');
    if (hm){
      hm.classList.toggle('is-active', hudState.hitT > 0);
      hm.classList.toggle('is-kill', hudState.hitKind >= 3);
      hm.classList.toggle('is-head', hudState.hitKind === 2 || hudState.hitKind === 4);
    }

    // Authentic MW2 Blood Splatter Edge Overlay
    const vig = q('[data-snap-vignette]');
    if (vig){
      const lowHp = Math.max(0, (75 - frameState.hp) / 75) * 0.78;
      vig.style.opacity = Math.min(0.92, Math.max(lowHp, frameState.hurt * 1.15)).toFixed(3);
    }

    const resp = q('[data-snap-respawn]');
    if (resp){
      resp.classList.toggle('is-active', frameState.respawnT > 0);
      if (frameState.respawnT > 0) resp.textContent = `KILLED IN ACTION — RESPAWNING ${frameState.respawnT.toFixed(1)}s`;
    }

    if (popupTimer > 0){
      popupTimer -= dt;
      if (popupTimer <= 0){ const p = q('[data-snap-popup]'); if (p) p.classList.remove('is-active'); }
    }
    if (medalTimer > 0){
      medalTimer -= dt;
      if (medalTimer <= 0){ const m = q('[data-snap-medal]'); if (m) m.classList.remove('is-active'); }
    }

    // Scoreboard (Tab / Back)
    const sb = q('[data-snap-scoreboard]');
    if (sb){
      sb.classList.toggle('is-active', showScoreboard);
      if (showScoreboard){
        const tbody = q('[data-snap-sb-body]');
        if (tbody){
          const rows = [{ name:'[SNAP] OPERATOR', k:hudState.kills, d:hudState.deaths, s:hudState.score, self:true }];
          for (let i = 0; i < bots.length; i++){
            rows.push({ name:`[${BOT_PROFILES[i].tag}] ${BOT_PROFILES[i].name}`, k:bots[i].kills, d:bots[i].deaths, s:bots[i].kills * 50, self:false });
          }
          rows.sort((a,b)=> b.s - a.s);
          tbody.innerHTML = rows.map(r => `<tr class="${r.self?'sb-self':''}"><td>${r.name}</td><td>${r.s}</td><td>${r.k}</td><td>${r.d}</td></tr>`).join('');
        }
      }
    }

    // Trigger Procedural Audio + Haptics + Killfeed + Medals
    if (hudState.evShot > 0){
      audio.playShot(hudState.evShot - 1);
      rumbleGamepad(0.25, hudState.evShot === 2 ? 0.65 : 0.25, 75);
      spawnShellCasing();
      if (hudState.evShot === 2) sniperBoltT = 0.55;
      for (let ti = 0; ti < tracers.length; ti++){
        const tr = tracers[ti];
        if (tr.kind === 1 && tr.ttl > 0.06){
          spawnImpactBurst(tr.x1, tr.y1, tr.z1, hudState.evHit > 0);
          break;
        }
      }
    }
    if (hudState.evHit > 0){
      audio.playHitmarker(hudState.evHit);
      if (hudState.evHit >= 3 && hudState.evKillBot >= 0){
        const bp = BOT_PROFILES[hudState.evKillBot];
        const hs = (hudState.evHit === 4);
        pushKillfeed(`OPERATOR ${hs ? '⌖' : '▸'} ${bp ? bp.name : 'BOT'}`, hs);
        showScorePopup(hs ? '+100' : '+50');
      }
    }
    if (hudState.evMedal > 0){
      audio.playMedalRiff();
      showMedalBanner(MEDAL_LABELS[hudState.evMedal] || 'ELIMINATION');
    }
    if (hudState.evReload > 0) audio.playReload();
    if (hudState.evHurt > 0){ audio.playHurt(); rumbleGamepad(0.55, 0.45, 110); }
    if (hudState.evStep > 0) audio.playStep();
    if (hudState.evStreak > 0){
      audio.playStreak(hudState.evStreak);
      if (hudState.evStreak === 1) showMedalBanner('UAV READY — PRESS [4]');
      else if (hudState.evStreak === 2) showMedalBanner('UAV ONLINE');
      else if (hudState.evStreak === 3) showMedalBanner('PRECISION AIRSTRIKE READY — [5]');
      else if (hudState.evStreak === 4){ showMedalBanner('PRECISION AIRSTRIKE INBOUND'); strikeJetT = 2.8; strikeBlastDone = 0; }
    }
    if (hudState.evDied > 0) pushKillfeed('HOSTILE ▸ OPERATOR', false);

    renderRadar();
  }

  function pollGamepad(dt){
    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    let pad = null;
    for (let i = 0; i < pads.length; i++){ if (pads[i] && pads[i].connected){ pad = pads[i]; break; } }
    if (!pad){
      if (gamepadConnected){ gamepadConnected = false; document.body.classList.remove('has-gamepad'); }
      return { mf:0, mr:0, dy:0, dp:0, jump:0, sprint:0, fire:0, ads:0, reload:0, usingPad:false };
    }
    if (!gamepadConnected){ gamepadConnected = true; document.body.classList.add('has-gamepad'); }
    gamepadName = pad.id || 'XBOX 360 CONTROLLER';

    const dz = 0.14;
    const axisCurve = (v)=>{
      const av = Math.abs(v);
      if (av < dz) return 0;
      const n = (av - dz) / (1 - dz);
      return Math.sign(v) * (0.32 * n + 0.68 * n * n);
    };
    const lx = axisCurve(pad.axes[0] || 0);
    const ly = axisCurve(pad.axes[1] || 0);
    const rx = axisCurve(pad.axes[2] || 0);
    const ry = axisCurve(pad.axes[3] || 0);

    const b = pad.buttons || [];
    const pressed = (idx)=> !!(b[idx] && (b[idx].pressed || b[idx].value > 0.35));
    const padA = pressed(0), padB = pressed(1), padX = pressed(2), padY = pressed(3);
    const padLT = pressed(6), padRT = pressed(7), padBack = pressed(8), padStart = pressed(9);
    const padL3 = pressed(10), padR3 = pressed(11), padDpadU = pressed(12), padDpadR = pressed(15);

    // Menu A/Start/B controller navigation
    if (uiScreen === 'TITLE' && ((padA && !prevPadA) || (padStart && !prevPadStart))){
      audio.playUiSelect(); setScreen('MAIN');
    } else if (uiScreen === 'MAIN' && (padA && !prevPadA)){
      audio.playUiSelect(); setScreen('LOBBY');
    } else if (uiScreen === 'LOBBY' && (padA && !prevPadA)){
      audio.playUiSelect(); setScreen('CHOOSE_CLASS');
    } else if (uiScreen === 'CHOOSE_CLASS' && (padA && !prevPadA)){
      audio.playUiSelect(); launchIntoMatch();
    } else if ((uiScreen === 'LOBBY' || uiScreen === 'CLASS' || uiScreen === 'OPTIONS') && (padB && !prevPadB)){
      audio.playUiSelect();
      setScreen(uiScreen === 'LOBBY' ? 'MAIN' : prevUiBeforeSub);
    }

    // Tactical button layout swaps Crouch/Prone from B to R3 (exact MW2 Tactical!)
    const stanceBtn = (mw2Opts.buttonLayout === 'TACTICAL') ? padR3 : padB;
    if (uiScreen === 'PLAYING'){
      showScoreboard = padBack || !!keys['Tab'];
      if (stanceBtn){
        bHoldTime += dt;
        if (bHoldTime >= 0.32 && curStance !== 2) curStance = 2; // Hold -> Prone!
      } else if (bHeldPrev){
        if (bHoldTime < 0.32) curStance = (curStance === 0 ? 1 : 0); // Tap -> Crouch / Stand
        bHoldTime = 0;
      }
      bHeldPrev = stanceBtn;
      if (padA && !prevPadA && curStance !== 0) curStance = 0;
      if (padY && !prevPadY) pendingWeapon = (frameState.weapon + 1) % 3;
      if (padDpadR && !prevPadDpadR) pendingStreak = 1;
      if (padDpadU && !prevPadDpadU) pendingStreak = 2;
    }

    prevPadA = padA; prevPadB = padB; prevPadY = padY; prevPadStart = padStart;
    prevPadDpadR = padDpadR; prevPadDpadU = padDpadU;

    // Exact MW2 1..10 sensitivity curve for controller
    const padSpeed = 1.35 + (mw2Opts.sensitivity - 1) * 0.42;
    const adsScale = padLT ? (frameState.weapon === 1 ? 0.35 : 0.60) : 1.0;
    const inv = mw2Opts.lookInversion ? -1 : 1;
    return {
      mf: -ly, mr: lx,
      dy: rx * padSpeed * adsScale * dt,
      dp: -ry * padSpeed * 0.78 * adsScale * dt * inv,
      jump: padA ? 1 : 0, sprint: padL3 ? 1 : 0,
      fire: padRT ? 1 : 0, ads: padLT ? 1 : 0, reload: padX ? 1 : 0,
      usingPad: true,
    };
  }

  function frame(ts){
    if (destroyed) return;
    if (!lastTs) lastTs = ts;
    const dt = Math.min(0.05, Math.max(0.001, (ts - lastTs) / 1000));
    lastTs = ts;

    fpsAccum += dt; fpsFrames++;
    if (fpsAccum >= 0.4){ fpsDisplay = Math.round(fpsFrames / fpsAccum); fpsAccum = 0; fpsFrames = 0; }

    const gp = pollGamepad(dt);
    let mf = gp.mf, mr = gp.mr;
    if (keys['KeyW'] || keys['ArrowUp'])    mf += 1;
    if (keys['KeyS'] || keys['ArrowDown'])  mf -= 1;
    if (keys['KeyD'] || keys['ArrowRight']) mr += 1;
    if (keys['KeyA'] || keys['ArrowLeft'])  mr -= 1;

    // Mouse sensitivity scaled by MW2 1..10 setting (default 2 = crisp 0.0020)
    const mouseScale = 0.0011 + (mw2Opts.sensitivity - 1) * 0.00045;
    const adsScale = mouseAds ? (frameState.weapon === 1 ? 0.35 : 0.62) : 1.0;
    const inv = mw2Opts.lookInversion ? -1 : 1;
    const dyaw = pendingMouseDx * mouseScale * adsScale + gp.dy;
    const dpitch = (-pendingMouseDy * mouseScale * adsScale * inv) + gp.dp;
    pendingMouseDx = 0; pendingMouseDy = 0;

    const activeInput = (uiScreen === 'PLAYING' && frameState.mode === 1 && (pointerLocked || gp.usingPad));
    const btnJump   = activeInput ? ((keys['Space'] || gp.jump) ? 1 : 0) : 0;
    const btnSprint = activeInput ? ((keys['ShiftLeft'] || keys['ShiftRight'] || gp.sprint) ? 1 : 0) : 0;
    const btnFire   = activeInput ? ((mouseFire || gp.fire) ? 1 : 0) : 0;
    const btnAds    = activeInput ? ((mouseAds || gp.ads) ? 1 : 0) : 0;
    const btnReload = activeInput ? ((keys['KeyR'] || gp.reload) ? 1 : 0) : 0;
    if (btnJump || btnSprint) curStance = 0;
    const rw = activeInput ? pendingWeapon : -1;
    const rs = activeInput ? pendingStreak : 0;
    pendingWeapon = -1; pendingStreak = 0;

    const aimAssist = (activeInput && gp.usingPad) ? 0.085 : 0.0;

    if (wasmEx && wasmEx.snap_tick){
      const t0 = performance.now();
      wasmEx.snap_tick(
        dt,
        activeInput ? mf : 0.0,
        activeInput ? mr : 0.0,
        activeInput ? dyaw : 0.0,
        activeInput ? dpitch : 0.0,
        btnJump, curStance, btnSprint, btnFire, btnAds, btnReload, rw, rs, aimAssist
      );
      lastSimMs = performance.now() - t0;
    }

    // Authentic IW4 Sniper Hold Breath stamina (Shift / L3 while scoped!)
    scopeHoldBreath = !!(activeInput && frameState.weapon === 1 && frameState.ads > 0.70 && btnSprint);
    if (scopeHoldBreath){
      scopeBreathRem = Math.max(0.0, scopeBreathRem - dt);
    } else {
      scopeBreathRem = Math.min(3.5, scopeBreathRem + dt * 0.75);
    }

    // Smooth 2009 MW2 weapon sway inertia (using actual per-frame look delta!) & sniper bolt-action cycle timer
    vmSwayX += (Math.max(-0.028, Math.min(0.028, -dyaw * 0.36)) - vmSwayX) * Math.min(1.0, dt * 11.0);
    vmSwayY += (Math.max(-0.022, Math.min(0.022, -dpitch * 0.32)) - vmSwayY) * Math.min(1.0, dt * 11.0);
    if (sniperBoltT > 0) sniperBoltT = Math.max(0, sniperBoltT - dt);
    if (strikeJetT > 0){
      strikeJetT = Math.max(0, strikeJetT - dt);
      const prog = 1.0 - (strikeJetT / 2.8);
      if (prog > 0.35 && strikeBlastDone < 4 && Math.floor((prog - 0.35) * 10) >= strikeBlastDone){
        strikeBlastDone++;
        const bx = -12 + strikeBlastDone * 6.5, bz = 10 - strikeBlastDone * 5.5;
        spawnImpactBurst(bx, 0.3, bz, false);
        spawnImpactBurst(bx + 1.4, 0.5, bz - 1.2, false);
      }
    }
    updateParticles(dt);
    renderFrame(ts * 0.001);
    updateHUD(dt);
    rafId = window.requestAnimationFrame(frame);
  }

  io._snapMount = function(ex){
    wasmEx = ex;
    if (wasmEx.snap_init_map) wasmEx.snap_init_map();
    syncLoadoutToWasm();
    initRenderer();
    setScreen('TITLE');

    // Strictly SINGLE active item per menu list (eliminates duplicate active bars / A badges!)
    const setActiveItem = (btn)=>{
      const list = btn && btn.closest('.mw2-menu-list');
      if (!list) return;
      list.querySelectorAll('.mw2-item.is-active').forEach(el => el.classList.remove('is-active'));
      btn.classList.add('is-active');
    };
    qa('.mw2-item').forEach(btn => {
      btn.addEventListener('mouseenter', ()=>{ setActiveItem(btn); audio.playUiHover(); });
      btn.addEventListener('focus',      ()=>{ setActiveItem(btn); });
    });
    qa('.cac-choice, .opt-row').forEach(btn => {
      btn.addEventListener('mouseenter', ()=> audio.playUiHover());
    });
    // Keyboard ArrowUp / ArrowDown / Enter / Escape menu navigation
    window.addEventListener('keydown', (ev)=>{
      if (uiScreen === 'PLAYING') return;
      if (uiScreen === 'TITLE' && (ev.code === 'Enter' || ev.code === 'Space')){
        ev.preventDefault(); audio.ensure(); audio.playUiSelect(); setScreen('MAIN'); return;
      }
      const scr = q(`[data-screen="${uiScreen}"]`);
      if (!scr) return;
      const items = Array.from(scr.querySelectorAll('.mw2-menu-list .mw2-item'));
      if (!items.length) return;
      let idx = items.findIndex(el => el.classList.contains('is-active'));
      if (idx < 0) idx = 0;
      if (ev.code === 'ArrowDown' || ev.code === 'KeyS'){
        ev.preventDefault();
        setActiveItem(items[(idx + 1) % items.length]);
        audio.playUiHover();
      } else if (ev.code === 'ArrowUp' || ev.code === 'KeyW'){
        ev.preventDefault();
        setActiveItem(items[(idx - 1 + items.length) % items.length]);
        audio.playUiHover();
      } else if (ev.code === 'Enter' || ev.code === 'Space'){
        ev.preventDefault();
        items[idx].click();
      }
    });

    // Title Screen -> Main Menu
    const titleEl = q('[data-screen="TITLE"]');
    if (titleEl){
      titleEl.addEventListener('click', ()=>{
        audio.ensure(); audio.playUiSelect(); setScreen('MAIN');
      });
    }

    // Main Menu Actions
    const bindClick = (sel, fn)=>{ const n = q(sel); if (n) n.addEventListener('click', (ev)=>{ ev.preventDefault(); audio.ensure(); audio.playUiSelect(); fn(); }); };
    bindClick('[data-act="play-online"]',  ()=>{
      const lt = q('[data-lobby-title]'); if (lt) lt.textContent = 'FREE-FOR-ALL';
      setScreen('LOBBY');
    });
    bindClick('[data-act="private-match"]',()=>{
      const lt = q('[data-lobby-title]'); if (lt) lt.textContent = 'PRIVATE MATCH • FREE-FOR-ALL';
      setScreen('LOBBY');
    });
    bindClick('[data-act="main-cac"]',     ()=>{ prevUiBeforeSub = 'MAIN'; setScreen('CLASS'); });
    bindClick('[data-act="main-options"]', ()=>{ prevUiBeforeSub = 'MAIN'; setScreen('OPTIONS'); });
    bindClick('[data-act="back-title"]',   ()=> setScreen('TITLE'));

    // Lobby Actions
    bindClick('[data-act="lobby-start"]',  ()=> setScreen('CHOOSE_CLASS'));
    bindClick('[data-act="lobby-cac"]',    ()=>{ prevUiBeforeSub = 'LOBBY'; setScreen('CLASS'); });
    bindClick('[data-act="lobby-vote"]',   ()=>{
      voteCast = !voteCast;
      const vn = q('[data-act="lobby-vote"] .mi-txt');
      if (vn) vn.textContent = voteCast ? 'VOTE CAST (1/4)' : 'VOTE TO SKIP';
    });
    bindClick('[data-act="lobby-options"]',()=>{ prevUiBeforeSub = 'LOBBY'; setScreen('OPTIONS'); });
    bindClick('[data-act="lobby-leave"]',  ()=> setScreen('MAIN'));

    // Create-a-Class Actions
    qa('[data-cac-weapon]').forEach(btn => {
      btn.addEventListener('click', ()=>{
        audio.playUiSelect();
        loadout.weapon = parseInt(btn.getAttribute('data-cac-weapon'), 10);
        renderClassPreview();
      });
    });
    qa('[data-cac-p1]').forEach(btn => {
      btn.addEventListener('click', ()=>{
        audio.playUiSelect();
        loadout.perk1 = parseInt(btn.getAttribute('data-cac-p1'), 10);
        renderClassPreview();
      });
    });
    qa('[data-cac-p2]').forEach(btn => {
      btn.addEventListener('click', ()=>{
        audio.playUiSelect();
        loadout.perk2 = parseInt(btn.getAttribute('data-cac-p2'), 10);
        renderClassPreview();
      });
    });
    qa('[data-cac-p3]').forEach(btn => {
      btn.addEventListener('click', ()=>{
        audio.playUiSelect();
        loadout.perk3 = parseInt(btn.getAttribute('data-cac-p3'), 10);
        renderClassPreview();
      });
    });
    bindClick('[data-act="cac-back"]', ()=> setScreen(prevUiBeforeSub));

    // Strictly MW2 Xbox 360 Options Actions
    bindClick('[data-opt="sens"]', ()=>{
      mw2Opts.sensitivity = (mw2Opts.sensitivity % 10) + 1;
      renderOptionsUI();
    });
    bindClick('[data-opt="layout"]', ()=>{
      mw2Opts.buttonLayout = mw2Opts.buttonLayout === 'DEFAULT' ? 'TACTICAL' : 'DEFAULT';
      renderOptionsUI();
    });
    bindClick('[data-opt="invert"]', ()=>{
      mw2Opts.lookInversion = !mw2Opts.lookInversion;
      renderOptionsUI();
    });
    bindClick('[data-opt="vib"]', ()=>{
      mw2Opts.vibration = !mw2Opts.vibration;
      renderOptionsUI();
    });
    bindClick('[data-opt="vol"]', ()=>{
      mw2Opts.volume = mw2Opts.volume <= 0 ? 10 : mw2Opts.volume - 2;
      audio.setVolume(mw2Opts.volume / 10);
      renderOptionsUI();
    });
    bindClick('[data-act="opt-back"]', ()=> setScreen(prevUiBeforeSub));

    // Choose Class on Spawn
    bindClick('[data-spawn-class="custom"]', ()=> launchIntoMatch(loadout.weapon));
    bindClick('[data-spawn-class="assault"]',()=> launchIntoMatch(0));
    bindClick('[data-spawn-class="sniper"]', ()=>{ loadout.perk1 = 0; launchIntoMatch(1); });
    bindClick('[data-spawn-class="smg"]',    ()=> launchIntoMatch(2));
    bindClick('[data-act="choose-back"]',    ()=> setScreen('LOBBY'));

    // Pause / Victory Actions
    bindClick('[data-snap-resume]', ()=>{
      if (canvas && canvas.requestPointerLock) try { canvas.requestPointerLock(); } catch(_e){}
    });
    bindClick('[data-snap-change-class]', ()=>{
      if (document.pointerLockElement) document.exitPointerLock();
      setScreen('CHOOSE_CLASS');
    });
    bindClick('[data-snap-menu]', ()=>{
      if (document.pointerLockElement) document.exitPointerLock();
      if (wasmEx && wasmEx.snap_set_mode) wasmEx.snap_set_mode(0);
      setScreen('LOBBY');
    });
    bindClick('[data-snap-redeploy]', ()=> setScreen('LOBBY'));

    const onKeyDown = (ev)=>{
      keys[ev.code] = true;
      if (uiScreen === 'TITLE' && (ev.code === 'Enter' || ev.code === 'Space')){
        ev.preventDefault(); audio.ensure(); audio.playUiSelect(); setScreen('MAIN'); return;
      }
      if (ev.code === 'Escape' && (uiScreen === 'CLASS' || uiScreen === 'OPTIONS')){
        audio.playUiSelect(); setScreen(prevUiBeforeSub); return;
      }
      if (ev.code === 'Tab'){ ev.preventDefault(); showScoreboard = true; }
      if (uiScreen === 'PLAYING' && frameState.mode === 1){
        if (ev.code === 'KeyC') curStance = (curStance === 1 ? 0 : 1);
        else if (ev.code === 'KeyZ' || ev.code === 'ControlLeft') curStance = (curStance === 2 ? 0 : 2);
        else if (ev.code === 'Digit1') pendingWeapon = 0;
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
      if (pointerLocked){ pendingMouseDx += ev.movementX || 0; pendingMouseDy += ev.movementY || 0; }
    };
    const onMouseDown = (ev)=>{
      if (uiScreen !== 'PLAYING' || frameState.mode !== 1) return;
      if (!pointerLocked){
        if (ev.target === canvas && canvas.requestPointerLock){
          audio.ensure(); try { canvas.requestPointerLock(); } catch(_e){}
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
      if (uiScreen === 'PLAYING' && pointerLocked){
        pendingWeapon = (frameState.weapon + (ev.deltaY > 0 ? 1 : 2)) % 3;
      }
    };
    const onContext = (ev)=>{ if (uiScreen === 'PLAYING') ev.preventDefault(); };
    const onLockChange = ()=>{
      pointerLocked = (document.pointerLockElement === canvas);
      if (!pointerLocked){ mouseFire = false; mouseAds = false; }
      syncPauseOverlay();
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
      if (gpuShadowTex) try { gpuShadowTex.destroy(); } catch(_e){}
    };
  };

  return {
    snap_host: {
      push_brush: function(idx, cx, cy, cz, hx, hy, hz, mat){
        brushes[idx] = { cx, cy, cz, hx, hy, hz, mat };
      },
      set_frame: function(mode, px, py, pz, yaw, pitch, eyeH, weapon, ads, recoilP, recoilK, bob, sprinting, stance, muzzle, hp, hurt, hurtDir, respawnT, matchT){
        frameState.mode=mode; frameState.px=px; frameState.py=py; frameState.pz=pz;
        frameState.yaw=yaw; frameState.pitch=pitch; frameState.eyeH=eyeH;
        frameState.weapon=weapon; frameState.ads=ads; frameState.recoilP=recoilP; frameState.recoilK=recoilK;
        frameState.bob=bob; frameState.sprinting=sprinting; frameState.stance=stance; frameState.muzzle=muzzle;
        frameState.hp=hp; frameState.hurt=hurt; frameState.hurtDir=hurtDir; frameState.respawnT=respawnT;
        frameState.matchT=matchT;
      },
      set_hud: function(mag, magCap, res, reloadFrac, hitT, hitKind, kills, deaths, score, streak, bestStreak, uavReady, uavT, strikeReady, evShot, evHit, evReload, evHurt, evStreak, evKillBot, evDied, evStep, evMedal){
        hudState.mag=mag; hudState.magCap=magCap; hudState.res=res; hudState.reloadFrac=reloadFrac;
        hudState.hitT=hitT; hudState.hitKind=hitKind;
        hudState.kills=kills; hudState.deaths=deaths; hudState.score=score;
        hudState.streak=streak; hudState.bestStreak=bestStreak;
        hudState.uavReady=uavReady; hudState.uavT=uavT; hudState.strikeReady=strikeReady;
        hudState.evShot=evShot; hudState.evHit=evHit; hudState.evReload=evReload; hudState.evHurt=evHurt;
        hudState.evStreak=evStreak; hudState.evKillBot=evKillBot; hudState.evDied=evDied; hudState.evStep=evStep;
        hudState.evMedal=evMedal;
      },
      set_bot: function(idx, alive, x, y, z, yaw, hp, anim, flash, kills, deaths){
        const bt = bots[idx]; if (!bt) return;
        bt.alive=alive; bt.x=x; bt.y=y; bt.z=z; bt.yaw=yaw; bt.hp=hp; bt.anim=anim; bt.flash=flash; bt.kills=kills; bt.deaths=deaths;
      },
      set_tracer: function(idx, kind, ttl, x0, y0, z0, x1, y1, z1){
        const tr = tracers[idx]; if (!tr) return;
        tr.kind=kind; tr.ttl=ttl; tr.x0=x0; tr.y0=y0; tr.z0=z0; tr.x1=x1; tr.y1=y1; tr.z1=z1;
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

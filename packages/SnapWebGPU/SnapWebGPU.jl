# SnapWebGPU.jl - Pure-Julia WasmGC Zero-Copy Linear Memory Bridge + Thin Browser WebGPU/Audio/Input FFI
# ALL physics, gunplay, AI, 4x4 matrix math, camera springs, particles, killstreak kinematics,
# bot/viewmodel transforms, GPU buffer packing, radar projection, and menu/options/pause/scoreboard
# state execute in compiled Julia Wasm (SnapSim.jl + SnapEngine.jl).
# JavaScript in _snap_runtime_js() is strictly the irreducible browser API FFI shim.

function _snap_phase2_exprs(analysis, _sig_idx, _island_mod)
    if !occursin("data-snap-arena", analysis.html)
        return (Expr[], Expr[])
    end

    p2 = Expr[
        quote
            const _MEM_HEADER_OFF    = Int32(0)
            const _MEM_UI_OFF        = Int32(256)
            const _MEM_UNI_OFF       = Int32(512)
            const _MEM_MESH_UNI_OFF  = Int32(768)
            const _MEM_MESH_META_OFF = Int32(17152)
            const _MEM_INST_OFF      = Int32(17920)
            const _MEM_WISP_OFF      = Int32(67072)
            const _MEM_VM_INST_OFF   = Int32(69120)
            const _MEM_RADAR_OFF     = Int32(76800)
            const _MEM_BRUSH_OFF     = Int32(77568)
            const _MEM_TOTAL_BYTES   = Int32(98304)

            const _SNAP_STATE  = Main.create_empty_snap_state()
            const _SNAP_RENDER = Main.create_snap_render_state()
            const _SNAP_UI     = Main.create_snap_ui_state()

            @inline function _lm_i32!(base::Int32, idx::Int32, val::Int32)::Nothing
                Main.WasmTarget.linear_mem_store_i32!(base + idx * Int32(4), val)
                return nothing
            end

            @inline function _lm_f32!(base::Int32, idx::Int32, val::Float32)::Nothing
                Main.WasmTarget.linear_mem_store_f32!(base + idx * Int32(4), val)
                return nothing
            end

            function _snap_pack_ui!(ui::Main.SnapUIState, st::Main.SnapSimState)::Nothing
                b = _MEM_UI_OFF
                _lm_i32!(b, Int32(0),  ui.screen)
                _lm_i32!(b, Int32(1),  ui.prev_screen)
                _lm_i32!(b, Int32(2),  ui.paused)
                _lm_i32!(b, Int32(3),  ui.had_pointer_lock)
                _lm_i32!(b, Int32(4),  ui.scoreboard_open)
                _lm_i32!(b, Int32(5),  ui.weapon)
                _lm_i32!(b, Int32(6),  ui.perk1)
                _lm_i32!(b, Int32(7),  ui.perk2)
                _lm_i32!(b, Int32(8),  ui.perk3)
                _lm_i32!(b, Int32(9),  ui.sensitivity)
                _lm_i32!(b, Int32(10), ui.button_layout)
                _lm_i32!(b, Int32(11), ui.look_inversion)
                _lm_i32!(b, Int32(12), ui.vibration)
                _lm_i32!(b, Int32(13), ui.volume)
                _lm_i32!(b, Int32(14), ui.focused_opt)
                _lm_i32!(b, Int32(15), ui.selected_roster)
                _lm_i32!(b, Int32(16), ui.stat_dmg)
                _lm_i32!(b, Int32(17), ui.stat_rng)
                _lm_i32!(b, Int32(18), ui.stat_acc)
                _lm_i32!(b, Int32(19), ui.stat_mob)
                _lm_i32!(b, Int32(20), ui.stat_rof)
                _lm_i32!(b, Int32(21), ui.bonus_dmg)
                _lm_i32!(b, Int32(22), ui.bonus_rng)
                _lm_i32!(b, Int32(23), ui.bonus_acc)
                _lm_i32!(b, Int32(24), ui.bonus_mob)
                _lm_i32!(b, Int32(25), ui.bonus_rof)
                i = Int32(1)
                while i <= Int32(7)
                    @inbounds _lm_i32!(b, Int32(25) + i, ui.sb_order[i])
                    i += Int32(1)
                end
                k = Int32(1)
                while k <= Main.SNAP_NUM_BOTS
                    @inbounds _lm_i32!(b, Int32(32) + k, st.bot_kills[k])
                    @inbounds _lm_i32!(b, Int32(38) + k, st.bot_deaths[k])
                    k += Int32(1)
                end
                return nothing
            end

            Base.@ccallable "snap_init_map" function _snap_init_map()::Int32
                @noinline
                Main.WasmTarget.linear_mem_ensure!(_MEM_TOTAL_BYTES)
                st = _SNAP_STATE
                ui = _SNAP_UI
                Main.ensure_snap_buffers!(st)
                Main.snap_set_loadout!(st, ui.weapon, ui.perk1, ui.perk2, ui.perk3)
                Main.snap_ui_sort_scoreboard!(ui, st)
                _snap_pack_ui!(ui, st)

                # Pack radar-visible architecture brushes directly into linear memory (exclude floor, ladders, high canopy, non-radar mat 9)
                n = st.brush_count
                rc = Int32(0)
                i = Int32(2)
                while i <= n && rc < Int32(256)
                    @inbounds cy = st.b_cy[i]
                    @inbounds mat = st.b_mat[i]
                    if cy <= 4.2 && mat != Int32(7) && mat != Int32(9)
                        base = rc * Int32(5)
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base,            Float32(st.b_cx[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(1), Float32(st.b_cz[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(2), Float32(st.b_hx[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(3), Float32(st.b_hz[i]))
                        @inbounds _lm_f32!(_MEM_BRUSH_OFF, base + Int32(4), Float32(mat))
                        rc += Int32(1)
                    end
                    i += Int32(1)
                end
                return rc
            end

            Base.@ccallable "snap_ui_action" function _snap_ui_action(act_id::Int32, arg::Int32)::Int32
                @noinline
                Main.WasmTarget.linear_mem_ensure!(_MEM_TOTAL_BYTES)
                st = _SNAP_STATE
                ui = _SNAP_UI
                Main.ensure_snap_buffers!(st)
                scr = Main.snap_ui_action!(ui, st, act_id, arg)
                Main.snap_ui_sort_scoreboard!(ui, st)
                _snap_pack_ui!(ui, st)
                _lm_i32!(_MEM_HEADER_OFF, Int32(38), ui.screen)
                _lm_i32!(_MEM_HEADER_OFF, Int32(39), ui.paused)
                return scr
            end

            Base.@ccallable "snap_frame_tick" function _snap_frame_tick(
                dt::Float64,
                time_sec::Float64,
                aspect::Float64,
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
                strafe_in::Float64,
                has_oilyard::Int32,
                has_exterior::Int32,
                has_op::Int32,
                has_vm_mesh::Int32,
            )::Int32
                @noinline
                Main.WasmTarget.linear_mem_ensure!(_MEM_TOTAL_BYTES)
                st = _SNAP_STATE
                rs = _SNAP_RENDER
                ui = _SNAP_UI
                Main.ensure_snap_buffers!(st)

                # Gate physics simulation strictly when paused (fixes Round 0 P0 pause bug)
                if ui.paused == Int32(0)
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
                    if st.ev_shot > Int32(0)
                        Main.snap_spawn_casing!(rs, st.px, st.py + st.eye_h, st.pz, st.yaw, st.pitch, st.weapon)
                        if st.ev_shot == Int32(2)
                            rs.sniper_bolt_t = 0.55
                        end
                        # Spawn impact burst at freshest player tracer endpoint
                        ti = Int32(1)
                        while ti <= Main.SNAP_MAX_TRACERS
                            @inbounds if st.tr_kind[ti] == Int32(1) && st.tr_ttl[ti] > 0.06
                                @inbounds Main.snap_spawn_impact!(rs, st.tr_x1[ti], st.tr_y1[ti], st.tr_z1[ti], st.ev_hit > Int32(0) ? Int32(1) : Int32(0))
                                break
                            end
                            ti += Int32(1)
                        end
                    end
                    if st.ev_strike_impact > Int32(0)
                        Main.snap_spawn_impact!(rs, st.strike_x, 0.35, st.strike_z, Int32(0))
                        Main.snap_spawn_impact!(rs, st.strike_x + 1.6, 0.45, st.strike_z - 1.2, Int32(0))
                    end
                    if st.mode == Int32(2) && ui.screen == Main.UI_PLAYING
                        Main.snap_ui_action!(ui, st, Main.UI_ACT_SYNC_MATCH_END, Int32(0))
                    end
                else
                    # Clear one-shot events while paused so audio/FX never replay
                    st.ev_shot = Int32(0); st.ev_hit = Int32(0); st.ev_reload = Int32(0)
                    st.ev_hurt = Int32(0); st.ev_streak = Int32(0); st.ev_kill_bot = Int32(-1)
                    st.ev_player_died = Int32(0); st.ev_footstep = Int32(0); st.ev_medal = Int32(0)
                    st.ev_bot_shot = Int32(0); st.bot_kill_killer = Int32(0); st.bot_kill_victim = Int32(0)
                    st.ev_strike_launch = Int32(0); st.ev_strike_impact = Int32(0)
                end

                # Pure-Julia 3D rendering matrices, camera springs, particles, bot/viewmodel transforms, GPU buffers
                sim_dt = ui.paused == Int32(0) ? dt : 0.0
                Main.snap_build_render_frame!(
                    rs, st, sim_dt, time_sec, Float32(aspect),
                    look_dyaw, look_dpitch, strafe_in,
                    has_oilyard, has_exterior, has_op, has_vm_mesh,
                )
                Main.snap_compute_radar!(rs, st)
                Main.snap_ui_sort_scoreboard!(ui, st)

                # Compute top bot kills + spatialized bot gunfire stereo pan & gain in pure Julia
                top_bk = Int32(0)
                b = Int32(1)
                while b <= Main.SNAP_NUM_BOTS
                    @inbounds bk = st.bot_kills[b]
                    if bk > top_bk
                        top_bk = bk
                    end
                    b += Int32(1)
                end
                bot_pan = Float32(0.0)
                bot_gain = Float32(0.0)
                bs = st.ev_bot_shot
                if bs >= Int32(1) && bs <= Main.SNAP_NUM_BOTS
                    @inbounds dx = st.bot_x[bs] - st.px
                    @inbounds dyb = st.bot_y[bs] - st.py
                    @inbounds dz = st.bot_z[bs] - st.pz
                    dist = sqrt(dx * dx + dyb * dyb + dz * dz)
                    if dist > 0.01
                        rx = cos(st.yaw)
                        rz = sin(st.yaw)
                        pan = (dx * rx + dz * rz) / dist
                        bot_pan = Main.snap_clamp32(Float32(pan), Float32(-1.0), Float32(1.0))
                        bot_gain = Main.snap_clamp32(Float32(1.0 / (1.0 + dist * dist * 0.0085)), Float32(0.04), Float32(0.85))
                    end
                end

                # Pack header (i32[0..39] + f32[40..60])
                widx = Int(st.weapon) + 1
                @inbounds mag = st.ammo_mag[widx]
                @inbounds res = st.ammo_res[widx]
                mcap = Main.weap_mag_cap(st.weapon)
                rfrac = (st.reload_timer > 0.0 && st.reload_dur > 0.0) ? Float32(1.0 - st.reload_timer / st.reload_dur) : Float32(0.0)

                h = _MEM_HEADER_OFF
                _lm_i32!(h, Int32(0),  st.mode)
                _lm_i32!(h, Int32(1),  st.weapon)
                _lm_i32!(h, Int32(2),  st.stance)
                _lm_i32!(h, Int32(3),  st.sprinting)
                _lm_i32!(h, Int32(4),  mag)
                _lm_i32!(h, Int32(5),  mcap)
                _lm_i32!(h, Int32(6),  res)
                _lm_i32!(h, Int32(7),  st.hit_kind)
                _lm_i32!(h, Int32(8),  st.kills)
                _lm_i32!(h, Int32(9),  st.deaths)
                _lm_i32!(h, Int32(10), st.score)
                _lm_i32!(h, Int32(11), st.streak)
                _lm_i32!(h, Int32(12), st.best_streak)
                _lm_i32!(h, Int32(13), st.uav_ready)
                _lm_i32!(h, Int32(14), st.strike_ready)
                _lm_i32!(h, Int32(15), st.ev_shot)
                _lm_i32!(h, Int32(16), st.ev_hit)
                _lm_i32!(h, Int32(17), st.ev_reload)
                _lm_i32!(h, Int32(18), st.ev_hurt)
                _lm_i32!(h, Int32(19), st.ev_streak)
                _lm_i32!(h, Int32(20), st.ev_kill_bot)
                _lm_i32!(h, Int32(21), st.ev_player_died)
                _lm_i32!(h, Int32(22), st.ev_footstep)
                _lm_i32!(h, Int32(23), st.ev_medal)
                _lm_i32!(h, Int32(24), st.ev_bot_shot)
                _lm_i32!(h, Int32(25), st.bot_kill_killer)
                _lm_i32!(h, Int32(26), st.bot_kill_victim)
                _lm_i32!(h, Int32(27), st.ev_strike_launch)
                _lm_i32!(h, Int32(28), st.ev_strike_impact)
                _lm_i32!(h, Int32(29), rs.mesh_draw_count)
                _lm_i32!(h, Int32(30), rs.vm_draw_active)
                _lm_i32!(h, Int32(31), rs.vm_draw_weapon)
                _lm_i32!(h, Int32(32), rs.inst_count)
                _lm_i32!(h, Int32(33), rs.shadow_cast_count)
                _lm_i32!(h, Int32(34), rs.wisp_count)
                _lm_i32!(h, Int32(35), rs.vm_inst_count)
                _lm_i32!(h, Int32(36), rs.radar_blip_count)
                _lm_i32!(h, Int32(37), top_bk)
                _lm_i32!(h, Int32(38), ui.screen)
                _lm_i32!(h, Int32(39), ui.paused)

                _lm_f32!(h, Int32(40), Float32(st.ads))
                _lm_f32!(h, Int32(41), Float32(st.recoil_kick))
                _lm_f32!(h, Int32(42), Float32(st.hp))
                _lm_f32!(h, Int32(43), Float32(st.hurt_flash))
                _lm_f32!(h, Int32(44), Float32(st.respawn_timer))
                _lm_f32!(h, Int32(45), Float32(st.match_time))
                _lm_f32!(h, Int32(46), rfrac)
                _lm_f32!(h, Int32(47), Float32(st.hit_timer))
                _lm_f32!(h, Int32(48), Float32(st.uav_timer))
                _lm_f32!(h, Int32(49), Float32(st.breath_timer))
                _lm_f32!(h, Int32(50), rs.radar_north_x)
                _lm_f32!(h, Int32(51), rs.radar_north_y)
                _lm_f32!(h, Int32(52), rs.radar_sweep_x)
                _lm_f32!(h, Int32(53), rs.radar_hurt_deg)
                _lm_f32!(h, Int32(54), rs.radar_hurt_alpha)
                _lm_f32!(h, Int32(55), Float32(st.px))
                _lm_f32!(h, Int32(56), Float32(st.py))
                _lm_f32!(h, Int32(57), Float32(st.pz))
                _lm_f32!(h, Int32(58), Float32(st.yaw))
                _lm_f32!(h, Int32(59), bot_pan)
                _lm_f32!(h, Int32(60), bot_gain)

                _snap_pack_ui!(ui, st)

                # Bulk zero-ccall staging copies directly into Wasm linear memory
                Main.WasmTarget.linear_mem_copy_f32!(_MEM_UNI_OFF, rs.uni_buf, Int32(64))
                Main.WasmTarget.linear_mem_copy_f32!(_MEM_MESH_UNI_OFF, rs.mesh_uni_buf, Int32(4096))
                md = Int32(1)
                while md <= rs.mesh_draw_count
                    base = (md - Int32(1)) * Int32(3)
                    @inbounds _lm_i32!(_MEM_MESH_META_OFF, base,            rs.mesh_draw_slot[md])
                    @inbounds _lm_i32!(_MEM_MESH_META_OFF, base + Int32(1), rs.mesh_draw_kind[md])
                    @inbounds _lm_i32!(_MEM_MESH_META_OFF, base + Int32(2), rs.mesh_draw_shadow[md])
                    md += Int32(1)
                end
                if rs.inst_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_INST_OFF, rs.inst_buf, rs.inst_count * Int32(12))
                end
                if rs.wisp_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_WISP_OFF, rs.wisp_buf, rs.wisp_count * Int32(8))
                end
                if rs.vm_inst_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_VM_INST_OFF, rs.vm_inst_buf, rs.vm_inst_count * Int32(12))
                end
                if rs.radar_blip_count > Int32(0)
                    Main.WasmTarget.linear_mem_copy_f32!(_MEM_RADAR_OFF, rs.radar_blip_buf, rs.radar_blip_count * Int32(6))
                end

                return st.mode
            end
        end,
    ]

    keep = Expr[
        :(_snap_init_map()),
        :(_snap_ui_action(Int32(1), Int32(0))),
        :(_snap_frame_tick(0.016, 0.0, 1.6, 0.0, 0.0, 0.0, 0.0, Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(0), Int32(-1), Int32(0), 0.0, 0.0, Int32(0), Int32(0), Int32(0), Int32(0))),
    ]

    return (p2, keep)
end

function _snap_runtime_js()::String
    return raw"""
(function(){
// Thin irreducible browser API FFI shim ONLY: WebGPU buffer/draw calls, WebAudio primitives,
// raw input forwarding, Canvas2D radar blitter, and DOM patching from Julia Wasm linear memory.
// ZERO game logic, ZERO matrix math, ZERO physics, ZERO particles, ZERO menu state machines in JS.
window.__tw_ext = window.__tw_ext || {};
window.__snapGpuErrors = window.__snapGpuErrors || [];

const MEM_HDR = 0, MEM_UI = 64, MEM_UNI = 128, MEM_MESH_UNI = 192, MEM_MESH_META = 4288;
const MEM_INST = 4480, MEM_WISP = 16768, MEM_VM_INST = 17280, MEM_RADAR = 19200, MEM_BRUSH = 19392;
const SHADOW_SIZE = 2048, PBR_LAYERS = 10, PBR_SIZE = 512, PBR_MIPS = 5, VM_SLOT = 63;

const SCREEN_NAMES = ['TITLE','MAIN','LOBBY','CLASS','OPTIONS','CHOOSE_CLASS','PLAYING','VICTORY'];
const OPT_KEYS = ['sens','layout','invert','vib','vol'];
const SENS_LABELS = ['','1 (Low)','2 (Medium)','3','4 (High)','5','6','7','8 (Very High)','9','10 (Insane)'];
const MEDAL_LABELS = ['','FIRST BLOOD','HEADSHOT','DOUBLE KILL','MULTI KILL','QUICKSCOPE'];
const ROSTER = [
  { tag:'TF141', name:'OPERATOR', rank:70, title:'JOINED THE CLUB', motto:'SQUAD LEADER', self:true },
  { tag:'TF141', name:'GHOST-01', rank:70, title:'DEAD SILENCE',    motto:'OVERWATCH' },
  { tag:'RGR',   name:'VIPER-02', rank:64, title:'HEADHUNTER',      motto:'FLANKER' },
  { tag:'SOG',   name:'APEX-03',  rank:70, title:'THE DESTROYER',   motto:'POINTMAN' },
  { tag:'TF141', name:'RECON-04', rank:52, title:'SILENT STRIKE',   motto:'MID-TOWER' },
  { tag:'RGR',   name:'TITAN-05', rank:70, title:'UNSTOPPABLE',     motto:'HEAVY ASSAULT' },
  { tag:'SOG',   name:'ECHO-06',  rank:45, title:'HIGH COMMAND',    motto:'SUPPORT' },
];
const WEAPON_COPY = [
  { name:'M4 CARBINE',  full:'M4 CARBINE',       cls:'ASSAULT RIFLE',  desc:'Balanced automatic carbine with clean irons and crisp mid-range control.' },
  { name:'INTERCEPTOR', full:'INTERCEPTOR .408', cls:'SNIPER RIFLE',   desc:'Bolt-action precision rifle with high-velocity stopping power and clear optics.' },
  { name:'UMP-45',      full:'UMP-45 COMPACT',   cls:'SUBMACHINE GUN', desc:'Compact heavy-caliber submachine gun built for fast flanks and tight corners.' },
];
const PERK_COPY = [
  [['SLEIGHT OF HAND PRO','Faster reloading and quicker aim down sights.'],['MARATHON','Unlimited sprint stamina across the arena.']],
  [['STOPPING POWER','Increased bullet damage across every weapon.'],['LIGHTWEIGHT','Faster movement speed and agile traversal.']],
  [['STEADY AIM','Tighter hip-fire accuracy on the move.'],['NINJA','Quiet footsteps for stealth flanks.']],
];

function buildUnitCubeVerts(){
  const F = [
    [-1,-1, 1, 0,0, 1],[ 1,-1, 1, 0,0, 1],[ 1, 1, 1, 0,0, 1],[-1,-1, 1, 0,0, 1],[ 1, 1, 1, 0,0, 1],[-1, 1, 1, 0,0, 1],
    [ 1,-1,-1, 0,0,-1],[-1,-1,-1, 0,0,-1],[-1, 1,-1, 0,0,-1],[ 1,-1,-1, 0,0,-1],[-1, 1,-1, 0,0,-1],[ 1, 1,-1, 0,0,-1],
    [-1, 1, 1, 0, 1,0],[ 1, 1, 1, 0, 1,0],[ 1, 1,-1, 0, 1,0],[-1, 1, 1, 0, 1,0],[ 1, 1,-1, 0, 1,0],[-1, 1,-1, 0, 1,0],
    [-1,-1,-1, 0,-1,0],[ 1,-1,-1, 0,-1,0],[ 1,-1, 1, 0,-1,0],[-1,-1,-1, 0,-1,0],[ 1,-1, 1, 0,-1,0],[-1,-1, 1, 0,-1,0],
    [ 1,-1, 1, 1,0, 0],[ 1,-1,-1, 1,0, 0],[ 1, 1,-1, 1,0, 0],[ 1,-1, 1, 1,0, 0],[ 1, 1,-1, 1,0, 0],[ 1, 1, 1, 1,0, 0],
    [-1,-1,-1,-1,0, 0],[-1,-1, 1,-1,0, 0],[-1, 1, 1,-1,0, 0],[-1,-1,-1,-1,0, 0],[-1, 1, 1,-1,0, 0],[-1, 1,-1,-1,0, 0],
  ];
  const out = new Float32Array(F.length * 6);
  for (let i = 0; i < F.length; i++) out.set(F[i], i * 6);
  return out;
}

function createAudio(){
  let ctx = null, nBuf = null, vol = 0.8;
  function ensure(){
    if (!ctx){
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return null;
      ctx = new AC();
      nBuf = ctx.createBuffer(1, ctx.sampleRate * 0.4, ctx.sampleRate);
      const d = nBuf.getChannelData(0);
      for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    }
    if (ctx.state === 'suspended') ctx.resume().catch(()=>{});
    return ctx;
  }
  function outNode(c, pan){
    if (pan && c.createStereoPanner){ const p = c.createStereoPanner(); p.pan.value = pan; p.connect(c.destination); return p; }
    return c.destination;
  }
  function tone(f0, f1, dur, gain, type, delay, pan){
    const c = ensure(); if (!c || vol <= 0.001) return;
    const t = c.currentTime + (delay || 0), o = c.createOscillator(), g = c.createGain();
    o.type = type || 'triangle'; o.frequency.setValueAtTime(f0, t);
    if (f1 && f1 !== f0) o.frequency.exponentialRampToValueAtTime(f1, t + dur);
    g.gain.setValueAtTime(gain * vol, t); g.gain.exponentialRampToValueAtTime(0.0008, t + dur);
    o.connect(g); g.connect(outNode(c, pan)); o.start(t); o.stop(t + dur + 0.01);
  }
  function burst(freq, q, dur, gain, pan){
    const c = ensure(); if (!c || !nBuf || vol <= 0.001) return;
    const t = c.currentTime, s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain();
    s.buffer = nBuf; f.type = 'bandpass'; f.frequency.setValueAtTime(freq, t); f.Q.value = q;
    g.gain.setValueAtTime(gain * vol, t); g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    s.connect(f); f.connect(g); g.connect(outNode(c, pan)); s.start(t); s.stop(t + dur + 0.02);
  }
  return {
    ensure,
    setVol(v){ vol = Math.max(0, Math.min(1, v)); },
    hover(){ tone(640, 520, 0.032, 0.035, 'triangle'); },
    select(){ tone(520, 920, 0.075, 0.055, 'triangle'); },
    shot(w, pan, scale){
      const sc = scale == null ? 1.0 : scale;
      if (w === 1){ burst(980, 0.85, 0.28, 0.42 * sc, pan); tone(145, 36, 0.24, 0.34 * sc, 'sawtooth', 0, pan); }
      else if (w === 2){ burst(1850, 1.1, 0.11, 0.22 * sc, pan); tone(180, 58, 0.09, 0.18 * sc, 'triangle', 0, pan); }
      else { burst(1420, 0.9, 0.14, 0.28 * sc, pan); tone(165, 48, 0.11, 0.22 * sc, 'sawtooth', 0, pan); }
    },
    hit(kind){
      tone(kind === 2 || kind === 4 ? 1950 : 1220, kind >= 3 ? 880 : 620, 0.048, 0.16, 'square');
      if (kind >= 3) tone(1520, 2100, 0.065, 0.11, 'triangle', 0.03);
    },
    reload(){ tone(420, 620, 0.06, 0.08, 'square'); tone(740, 520, 0.07, 0.07, 'triangle', 0.16); },
    hurt(){ tone(140, 42, 0.16, 0.22, 'sawtooth'); burst(520, 0.8, 0.12, 0.14); },
    step(){ burst(360, 1.4, 0.045, 0.045); },
    medal(){ tone(330, 330, 0.14, 0.11, 'sawtooth', 0); tone(440, 440, 0.16, 0.11, 'sawtooth', 0.12); tone(660, 660, 0.26, 0.12, 'sawtooth', 0.24); },
    streak(k){
      if (k === 4){ burst(420, 0.6, 0.38, 0.32); tone(120, 48, 0.35, 0.26, 'sawtooth'); }
      else { tone(780, 1180, 0.10, 0.10, 'triangle'); tone(1180, 1560, 0.12, 0.09, 'triangle', 0.10); }
    },
    blast(){ burst(240, 0.55, 0.38, 0.38); tone(92, 28, 0.36, 0.32, 'sawtooth'); },
  };
}

window.__tw_ext.snap_webgpu = function(el, io){
  const q = sel => el.querySelector(sel);
  const qa = sel => Array.from(el.querySelectorAll(sel));
  const audio = createAudio();
  const keys = Object.create(null);

  let wasmEx = null, rafId = 0, destroyed = false, lastTs = 0, radarBrushCount = 0;
  let pointerLocked = false, mouseFire = false, mouseAds = false, curStance = 0;
  let pendingDx = 0, pendingDy = 0, pendingWeapon = -1, pendingStreak = 0;
  let lastScreen = -1, lastPaused = -1, lastUiKey = '', lastAmmoKey = '', killfeed = [];
  let popupT = 0, medalT = 0, fpsAccum = 0, fpsFrames = 0, fpsDisp = 60, simMsAvg = 0.0;
  let gamepadConnected = false, prevPadBtns = {};

  // WebGPU handles (populated asynchronously in initGPU)
  let gpu = null;
  const meshes = { oilyard: null, exterior: null, opTorso: null, opLeg: null, weap: [null, null, null] };

  function liveCanvas(){ return el.querySelector('[data-snap-canvas]'); }
  function safeRequestLock(){
    const c = liveCanvas();
    if (!c || !c.requestPointerLock || gamepadConnected) return;
    try { const r = c.requestPointerLock(); if (r && typeof r.catch === 'function') r.catch(()=>{}); } catch(_e){}
  }

  async function initGPU(){
    const canvas = liveCanvas();
    if (!canvas || !navigator.gpu) return;
    try {
      const adapter = await navigator.gpu.requestAdapter({ powerPreference: 'high-performance' });
      if (!adapter) return;
      const device = await adapter.requestDevice();
      device.addEventListener('uncapturederror', ev => {
        const msg = ev.error ? ev.error.message : String(ev);
        window.__snapGpuErrors.push(msg);
        console.warn('[SnapWebGPU]', msg);
      });
      const ctx = canvas.getContext('webgpu');
      if (!ctx) return;
      const swapFmt = navigator.gpu.getPreferredCanvasFormat();
      const hdrFmt = 'rgba16float';
      ctx.configure({ device, format: swapFmt, alphaMode: 'opaque' });

      const [worldSrc, postSrc, mipSrc] = await Promise.all([
        fetch('/shaders/world_pbr.wgsl').then(r => r.text()),
        fetch('/shaders/post_bloom.wgsl').then(r => r.text()),
        fetch('/shaders/mipmap.wgsl').then(r => r.text()),
      ]);
      const worldMod = device.createShaderModule({ code: worldSrc });
      const postMod  = device.createShaderModule({ code: postSrc });
      const mipMod   = device.createShaderModule({ code: mipSrc });

      const shadowBgl = device.createBindGroupLayout({ entries: [
        { binding: 0, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
      ]});
      const mainBgl = device.createBindGroupLayout({ entries: [
        { binding: 0, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
        { binding: 1, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'depth' } },
        { binding: 2, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'comparison' } },
        { binding: 3, visibility: GPUShaderStage.FRAGMENT, texture: { viewDimension: '2d-array' } },
        { binding: 4, visibility: GPUShaderStage.FRAGMENT, texture: { viewDimension: '2d-array' } },
        { binding: 5, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'filtering' } },
      ]});
      const meshBgl = device.createBindGroupLayout({ entries: [
        { binding: 0, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'uniform', hasDynamicOffset: true } },
      ]});
      const mipBgl = device.createBindGroupLayout({ entries: [
        { binding: 0, visibility: GPUShaderStage.FRAGMENT, texture: {} },
        { binding: 1, visibility: GPUShaderStage.FRAGMENT, sampler: {} },
      ]});
      const combineBgl = device.createBindGroupLayout({ entries: [
        { binding: 0, visibility: GPUShaderStage.FRAGMENT, texture: {} },
        { binding: 1, visibility: GPUShaderStage.FRAGMENT, sampler: {} },
        { binding: 2, visibility: GPUShaderStage.FRAGMENT, texture: {} },
      ]});

      const cubeVtx = [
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
      const meshVtx = [{ arrayStride: 40, stepMode: 'vertex', attributes: [
        { shaderLocation: 0, offset: 0, format: 'float32x3' },
        { shaderLocation: 1, offset: 12, format: 'float32x3' },
        { shaderLocation: 2, offset: 24, format: 'float32x4' },
      ]}];
      const wispVtx = [{ arrayStride: 32, stepMode: 'instance', attributes: [
        { shaderLocation: 0, offset: 0, format: 'float32x4' },
        { shaderLocation: 1, offset: 16, format: 'float32x4' },
      ]}];

      const worldLayout = device.createPipelineLayout({ bindGroupLayouts: [mainBgl] });
      const meshLayout  = device.createPipelineLayout({ bindGroupLayouts: [mainBgl, meshBgl] });
      const shLayout    = device.createPipelineLayout({ bindGroupLayouts: [shadowBgl] });
      const shMeshLay   = device.createPipelineLayout({ bindGroupLayouts: [shadowBgl, meshBgl] });
      const bloomLayout = device.createPipelineLayout({ bindGroupLayouts: [mipBgl] });

      const pipes = {
        shadow: device.createRenderPipeline({
          layout: shLayout, vertex: { module: worldMod, entryPoint: 'vs_shadow', buffers: cubeVtx },
          primitive: { topology: 'triangle-list', cullMode: 'back' },
          depthStencil: { format: 'depth32float', depthWriteEnabled: true, depthCompare: 'less', depthBias: 1, depthBiasSlopeScale: 1.0 },
        }),
        meshShadow: device.createRenderPipeline({
          layout: shMeshLay, vertex: { module: worldMod, entryPoint: 'vs_mesh_shadow', buffers: meshVtx },
          primitive: { topology: 'triangle-list', cullMode: 'back' },
          depthStencil: { format: 'depth32float', depthWriteEnabled: true, depthCompare: 'less', depthBias: 1, depthBiasSlopeScale: 1.0 },
        }),
        sky: device.createRenderPipeline({
          layout: shLayout, vertex: { module: worldMod, entryPoint: 'vs_sky' },
          fragment: { module: worldMod, entryPoint: 'fs_sky', targets: [{ format: hdrFmt }] },
          primitive: { topology: 'triangle-list', cullMode: 'none' },
          depthStencil: { format: 'depth24plus', depthWriteEnabled: false, depthCompare: 'always' },
        }),
        world: device.createRenderPipeline({
          layout: worldLayout, vertex: { module: worldMod, entryPoint: 'vs_main', buffers: cubeVtx },
          fragment: { module: worldMod, entryPoint: 'fs_main', targets: [{ format: hdrFmt }] },
          primitive: { topology: 'triangle-list', cullMode: 'back' },
          depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' },
        }),
        meshWorld: device.createRenderPipeline({
          layout: meshLayout, vertex: { module: worldMod, entryPoint: 'vs_mesh', buffers: meshVtx },
          fragment: { module: worldMod, entryPoint: 'fs_main', targets: [{ format: hdrFmt }] },
          primitive: { topology: 'triangle-list', cullMode: 'back' },
          depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' },
        }),
        wisp: device.createRenderPipeline({
          layout: shLayout, vertex: { module: worldMod, entryPoint: 'vs_wisp', buffers: wispVtx },
          fragment: { module: worldMod, entryPoint: 'fs_wisp', targets: [{
            format: hdrFmt,
            blend: {
              color: { srcFactor: 'src-alpha', dstFactor: 'one-minus-src-alpha', operation: 'add' },
              alpha: { srcFactor: 'one', dstFactor: 'one-minus-src-alpha', operation: 'add' },
            },
          }]},
          primitive: { topology: 'triangle-list', cullMode: 'none' },
          depthStencil: { format: 'depth24plus', depthWriteEnabled: false, depthCompare: 'less' },
        }),
        vm: device.createRenderPipeline({
          layout: worldLayout, vertex: { module: worldMod, entryPoint: 'vs_main', buffers: cubeVtx },
          fragment: { module: worldMod, entryPoint: 'fs_viewmodel', targets: [{ format: hdrFmt }] },
          primitive: { topology: 'triangle-list', cullMode: 'back' },
          depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' },
        }),
        meshVm: device.createRenderPipeline({
          layout: meshLayout, vertex: { module: worldMod, entryPoint: 'vs_mesh', buffers: meshVtx },
          fragment: { module: worldMod, entryPoint: 'fs_viewmodel', targets: [{ format: hdrFmt }] },
          primitive: { topology: 'triangle-list', cullMode: 'back' },
          depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' },
        }),
        mip: device.createRenderPipeline({
          layout: bloomLayout, vertex: { module: mipMod, entryPoint: 'vs_mip' },
          fragment: { module: mipMod, entryPoint: 'fs_mip', targets: [{ format: 'rgba8unorm' }] },
          primitive: { topology: 'triangle-list' },
        }),
        bloomPre: device.createRenderPipeline({
          layout: bloomLayout, vertex: { module: postMod, entryPoint: 'vs_post' },
          fragment: { module: postMod, entryPoint: 'fs_bloom_prefilter', targets: [{ format: hdrFmt }] },
          primitive: { topology: 'triangle-list' },
        }),
        bloomDown: device.createRenderPipeline({
          layout: bloomLayout, vertex: { module: postMod, entryPoint: 'vs_post' },
          fragment: { module: postMod, entryPoint: 'fs_bloom_down', targets: [{ format: hdrFmt }] },
          primitive: { topology: 'triangle-list' },
        }),
        bloomUp: device.createRenderPipeline({
          layout: bloomLayout, vertex: { module: postMod, entryPoint: 'vs_post' },
          fragment: { module: postMod, entryPoint: 'fs_bloom_up', targets: [{
            format: hdrFmt,
            blend: { color: { srcFactor: 'one', dstFactor: 'one', operation: 'add' }, alpha: { srcFactor: 'one', dstFactor: 'one', operation: 'add' } },
          }]},
          primitive: { topology: 'triangle-list' },
        }),
        combine: device.createRenderPipeline({
          layout: device.createPipelineLayout({ bindGroupLayouts: [combineBgl] }),
          vertex: { module: postMod, entryPoint: 'vs_post' },
          fragment: { module: postMod, entryPoint: 'fs_post_combine', targets: [{ format: swapFmt }] },
          primitive: { topology: 'triangle-list' },
        }),
      };

      const cubeData = buildUnitCubeVerts();
      const vtxBuf = device.createBuffer({ size: cubeData.byteLength, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
      device.queue.writeBuffer(vtxBuf, 0, cubeData);
      const uniBuf     = device.createBuffer({ size: 256, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST });
      const meshUniBuf = device.createBuffer({ size: 64 * 256, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST });
      const instBuf    = device.createBuffer({ size: 1024 * 48, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
      const wispBuf    = device.createBuffer({ size: 64 * 32, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
      const vmInstBuf  = device.createBuffer({ size: 160 * 48, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });

      const shadowTex = device.createTexture({ size: [SHADOW_SIZE, SHADOW_SIZE], format: 'depth32float', usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING });
      const pbrAlbTex = device.createTexture({ size: [PBR_SIZE, PBR_SIZE, PBR_LAYERS], mipLevelCount: PBR_MIPS, format: 'rgba8unorm', usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.RENDER_ATTACHMENT });
      const pbrNrmTex = device.createTexture({ size: [PBR_SIZE, PBR_SIZE, PBR_LAYERS], mipLevelCount: PBR_MIPS, format: 'rgba8unorm', usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.RENDER_ATTACHMENT });
      const shadowSamp = device.createSampler({ compare: 'less-equal', magFilter: 'linear', minFilter: 'linear' });
      const pbrSamp = device.createSampler({ addressModeU: 'repeat', addressModeV: 'repeat', magFilter: 'linear', minFilter: 'linear', mipmapFilter: 'linear', maxAnisotropy: 16 });
      const linSamp = device.createSampler({ addressModeU: 'clamp-to-edge', addressModeV: 'clamp-to-edge', magFilter: 'linear', minFilter: 'linear' });

      // Neutral mip0 fallback + GPU mipgen
      const fAlb = new Uint8Array(PBR_SIZE * PBR_SIZE * 4);
      const fNrm = new Uint8Array(PBR_SIZE * PBR_SIZE * 4);
      for (let i = 0; i < fAlb.length; i += 4){ fAlb[i]=178; fAlb[i+1]=178; fAlb[i+2]=178; fAlb[i+3]=255; fNrm[i]=128; fNrm[i+1]=128; fNrm[i+2]=190; fNrm[i+3]=12; }
      const genLayerMips = (tex, ly) => {
        const enc = device.createCommandEncoder();
        for (let m = 1; m < PBR_MIPS; m++){
          const bg = device.createBindGroup({ layout: mipBgl, entries: [
            { binding: 0, resource: tex.createView({ dimension: '2d', baseArrayLayer: ly, arrayLayerCount: 1, baseMipLevel: m - 1, mipLevelCount: 1 }) },
            { binding: 1, resource: linSamp },
          ]});
          const p = enc.beginRenderPass({ colorAttachments: [{
            view: tex.createView({ dimension: '2d', baseArrayLayer: ly, arrayLayerCount: 1, baseMipLevel: m, mipLevelCount: 1 }),
            loadOp: 'clear', storeOp: 'store', clearValue: { r: 0, g: 0, b: 0, a: 1 },
          }]});
          p.setPipeline(pipes.mip); p.setBindGroup(0, bg); p.draw(3); p.end();
        }
        device.queue.submit([enc.finish()]);
      };
      for (let ly = 0; ly < PBR_LAYERS; ly++){
        device.queue.writeTexture({ texture: pbrAlbTex, mipLevel: 0, origin: [0,0,ly] }, fAlb, { bytesPerRow: PBR_SIZE * 4 }, [PBR_SIZE, PBR_SIZE, 1]);
        device.queue.writeTexture({ texture: pbrNrmTex, mipLevel: 0, origin: [0,0,ly] }, fNrm, { bytesPerRow: PBR_SIZE * 4 }, [PBR_SIZE, PBR_SIZE, 1]);
        genLayerMips(pbrAlbTex, ly); genLayerMips(pbrNrmTex, ly);
      }

      const loadPbr = async (tex, ly, url) => {
        try {
          const r = await fetch(url); if (!r.ok) return;
          const bmp = await createImageBitmap(await r.blob());
          device.queue.copyExternalImageToTexture({ source: bmp }, { texture: tex, mipLevel: 0, origin: [0, 0, ly] }, [PBR_SIZE, PBR_SIZE]);
          bmp.close();
          genLayerMips(tex, ly);
          window.__snapTexturesLoaded = (window.__snapTexturesLoaded || 0) + 1;
        } catch(e){ console.warn('[SnapPBR]', url, e); }
      };
      for (let ly = 0; ly < PBR_LAYERS; ly++){
        loadPbr(pbrAlbTex, ly, `/assets/textures/layer_${ly}_alb.png`);
        loadPbr(pbrNrmTex, ly, `/assets/textures/layer_${ly}_nrm.png`);
      }

      const loadMesh = async (url, cb) => {
        try {
          const r = await fetch(url); if (!r.ok) return;
          const ab = await r.arrayBuffer();
          const dv = new DataView(ab);
          if (dv.getUint8(0)!==83 || dv.getUint8(1)!==78 || dv.getUint8(2)!==80 || dv.getUint8(3)!==77) return;
          const vc = dv.getUint32(8, true), ic = dv.getUint32(12, true);
          const vb = device.createBuffer({ size: vc * 40, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST });
          const ib = device.createBuffer({ size: ic * 4, usage: GPUBufferUsage.INDEX | GPUBufferUsage.COPY_DST });
          device.queue.writeBuffer(vb, 0, new Uint8Array(ab, 16, vc * 40));
          device.queue.writeBuffer(ib, 0, new Uint8Array(ab, 16 + vc * 40, ic * 4));
          cb({ vb, ib, ic });
          window.__snapMeshesLoaded = (window.__snapMeshesLoaded || 0) + 1;
        } catch(e){ console.warn('[SnapMesh]', url, e); }
      };
      loadMesh('/assets/meshes/m4_carbine.snapmesh',       m => { meshes.weap[0] = m; });
      loadMesh('/assets/meshes/interceptor_408.snapmesh',  m => { meshes.weap[1] = m; });
      loadMesh('/assets/meshes/ump45_smg.snapmesh',        m => { meshes.weap[2] = m; });
      loadMesh('/assets/meshes/oilyard_props.snapmesh',    m => { meshes.oilyard = m; });
      loadMesh('/assets/meshes/oilyard_exterior.snapmesh', m => { meshes.exterior = m; });
      loadMesh('/assets/meshes/operator_torso.snapmesh',   m => { meshes.opTorso = m; });
      loadMesh('/assets/meshes/operator_leg.snapmesh',     m => { meshes.opLeg = m; });

      gpu = {
        device, ctx, pipes, vtxBuf, uniBuf, meshUniBuf, instBuf, wispBuf, vmInstBuf, shadowTex, linSamp, mipBgl, combineBgl,
        shadowBg: device.createBindGroup({ layout: shadowBgl, entries: [{ binding: 0, resource: { buffer: uniBuf } }] }),
        mainBg: device.createBindGroup({ layout: mainBgl, entries: [
          { binding: 0, resource: { buffer: uniBuf } },
          { binding: 1, resource: shadowTex.createView() },
          { binding: 2, resource: shadowSamp },
          { binding: 3, resource: pbrAlbTex.createView({ dimension: '2d-array' }) },
          { binding: 4, resource: pbrNrmTex.createView({ dimension: '2d-array' }) },
          { binding: 5, resource: pbrSamp },
        ]}),
        meshBg: device.createBindGroup({ layout: meshBgl, entries: [{ binding: 0, resource: { buffer: meshUniBuf, offset: 0, size: 80 } }] }),
        w: 0, h: 0, depthTex: null, hdrTex: null, bloomTex: [], bloomDownBg: [], bloomUpBg: [], combineBg: null,
      };
      const b = q('[data-snap-backend]'); if (b) b.textContent = 'WebGPU HDR • Pure-Julia WasmGC';
    } catch(e){ window.__snapGpuErrors.push(String(e)); console.warn('[SnapWebGPU]', e); }
  }

  function ensureTargets(){
    const canvas = liveCanvas();
    if (!canvas || !gpu) return false;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.max(320, Math.floor(canvas.clientWidth * dpr));
    const h = Math.max(200, Math.floor(canvas.clientHeight * dpr));
    if (canvas.width !== w || canvas.height !== h){ canvas.width = w; canvas.height = h; }
    if (gpu.w === w && gpu.h === h) return true;
    if (gpu.depthTex) gpu.depthTex.destroy();
    if (gpu.hdrTex) gpu.hdrTex.destroy();
    gpu.bloomTex.forEach(t => t.destroy());
    gpu.depthTex = gpu.device.createTexture({ size: [w, h], format: 'depth24plus', usage: GPUTextureUsage.RENDER_ATTACHMENT });
    gpu.hdrTex   = gpu.device.createTexture({ size: [w, h], format: 'rgba16float', usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING });
    gpu.bloomTex = [];
    for (let i = 0; i < 4; i++){
      gpu.bloomTex.push(gpu.device.createTexture({
        size: [Math.max(1, w >> (i + 1)), Math.max(1, h >> (i + 1))],
        format: 'rgba16float', usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
      }));
    }
    gpu.bloomDownBg = [
      gpu.device.createBindGroup({ layout: gpu.mipBgl, entries: [{ binding: 0, resource: gpu.hdrTex.createView() }, { binding: 1, resource: gpu.linSamp }] }),
      gpu.device.createBindGroup({ layout: gpu.mipBgl, entries: [{ binding: 0, resource: gpu.bloomTex[0].createView() }, { binding: 1, resource: gpu.linSamp }] }),
      gpu.device.createBindGroup({ layout: gpu.mipBgl, entries: [{ binding: 0, resource: gpu.bloomTex[1].createView() }, { binding: 1, resource: gpu.linSamp }] }),
      gpu.device.createBindGroup({ layout: gpu.mipBgl, entries: [{ binding: 0, resource: gpu.bloomTex[2].createView() }, { binding: 1, resource: gpu.linSamp }] }),
    ];
    gpu.bloomUpBg = [
      gpu.device.createBindGroup({ layout: gpu.mipBgl, entries: [{ binding: 0, resource: gpu.bloomTex[3].createView() }, { binding: 1, resource: gpu.linSamp }] }),
      gpu.device.createBindGroup({ layout: gpu.mipBgl, entries: [{ binding: 0, resource: gpu.bloomTex[2].createView() }, { binding: 1, resource: gpu.linSamp }] }),
      gpu.device.createBindGroup({ layout: gpu.mipBgl, entries: [{ binding: 0, resource: gpu.bloomTex[1].createView() }, { binding: 1, resource: gpu.linSamp }] }),
    ];
    gpu.combineBg = gpu.device.createBindGroup({ layout: gpu.combineBgl, entries: [
      { binding: 0, resource: gpu.hdrTex.createView() },
      { binding: 1, resource: gpu.linSamp },
      { binding: 2, resource: gpu.bloomTex[0].createView() },
    ]});
    gpu.w = w; gpu.h = h;
    return true;
  }

  function renderGPU(i32, f32){
    if (!ensureTargets()) return;
    const mdCount = i32[MEM_HDR + 29], vmActive = i32[MEM_HDR + 30], vmWeap = i32[MEM_HDR + 31];
    const instCount = i32[MEM_HDR + 32], shCast = i32[MEM_HDR + 33], wispCount = i32[MEM_HDR + 34], vmInstCount = i32[MEM_HDR + 35];

    // Zero-copy uploads straight from Julia Wasm linear memory
    gpu.device.queue.writeBuffer(gpu.uniBuf, 0, f32, MEM_UNI, 64);
    gpu.device.queue.writeBuffer(gpu.meshUniBuf, 0, f32, MEM_MESH_UNI, 4096);
    if (instCount > 0)   gpu.device.queue.writeBuffer(gpu.instBuf, 0, f32, MEM_INST, instCount * 12);
    if (wispCount > 0)   gpu.device.queue.writeBuffer(gpu.wispBuf, 0, f32, MEM_WISP, wispCount * 8);
    if (vmInstCount > 0) gpu.device.queue.writeBuffer(gpu.vmInstBuf, 0, f32, MEM_VM_INST, vmInstCount * 12);

    const meshByKind = [meshes.oilyard, meshes.exterior, meshes.opTorso, meshes.opLeg];
    const enc = gpu.device.createCommandEncoder();

    // PASS 1: Tight Inner-Arena Shadow Map (skips 230m exterior dunes where shadow == 0)
    const sp = enc.beginRenderPass({ colorAttachments: [], depthStencilAttachment: {
      view: gpu.shadowTex.createView(), depthClearValue: 1.0, depthLoadOp: 'clear', depthStoreOp: 'store',
    }});
    if (shCast > 0){
      sp.setPipeline(gpu.pipes.shadow); sp.setBindGroup(0, gpu.shadowBg);
      sp.setVertexBuffer(0, gpu.vtxBuf); sp.setVertexBuffer(1, gpu.instBuf);
      sp.draw(36, shCast);
    }
    if (mdCount > 0){
      sp.setPipeline(gpu.pipes.meshShadow); sp.setBindGroup(0, gpu.shadowBg);
      for (let d = 0; d < mdCount; d++){
        const base = MEM_MESH_META + d * 3;
        if (i32[base + 2] === 0) continue;
        const m = meshByKind[i32[base + 1]]; if (!m) continue;
        sp.setBindGroup(1, gpu.meshBg, [i32[base] * 256]);
        sp.setVertexBuffer(0, m.vb); sp.setIndexBuffer(m.ib, 'uint32'); sp.drawIndexed(m.ic);
      }
    }
    sp.end();

    // PASS 2: HDR Skybox + PBR World + Alpha Dust Wisps
    const hdrView = gpu.hdrTex.createView(), depthView = gpu.depthTex.createView();
    const wp = enc.beginRenderPass({
      colorAttachments: [{ view: hdrView, loadOp: 'clear', storeOp: 'store', clearValue: { r: 0.78, g: 0.68, b: 0.53, a: 1 } }],
      depthStencilAttachment: { view: depthView, depthClearValue: 1.0, depthLoadOp: 'clear', depthStoreOp: 'store' },
    });
    wp.setPipeline(gpu.pipes.sky); wp.setBindGroup(0, gpu.shadowBg); wp.draw(3);
    if (instCount > 0){
      wp.setPipeline(gpu.pipes.world); wp.setBindGroup(0, gpu.mainBg);
      wp.setVertexBuffer(0, gpu.vtxBuf); wp.setVertexBuffer(1, gpu.instBuf); wp.draw(36, instCount);
    }
    if (mdCount > 0){
      wp.setPipeline(gpu.pipes.meshWorld); wp.setBindGroup(0, gpu.mainBg);
      for (let d = 0; d < mdCount; d++){
        const base = MEM_MESH_META + d * 3, m = meshByKind[i32[base + 1]]; if (!m) continue;
        wp.setBindGroup(1, gpu.meshBg, [i32[base] * 256]);
        wp.setVertexBuffer(0, m.vb); wp.setIndexBuffer(m.ib, 'uint32'); wp.drawIndexed(m.ic);
      }
    }
    if (wispCount > 0){
      wp.setPipeline(gpu.pipes.wisp); wp.setBindGroup(0, gpu.shadowBg);
      wp.setVertexBuffer(0, gpu.wispBuf); wp.draw(6, wispCount);
    }
    wp.end();

    // PASS 3: Depth-Cleared Viewmodel
    const activeWMesh = vmActive ? meshes.weap[vmWeap] : null;
    if (activeWMesh || vmInstCount > 0){
      const vp = enc.beginRenderPass({
        colorAttachments: [{ view: hdrView, loadOp: 'load', storeOp: 'store' }],
        depthStencilAttachment: { view: depthView, depthClearValue: 1.0, depthLoadOp: 'clear', depthStoreOp: 'store' },
      });
      if (activeWMesh){
        vp.setPipeline(gpu.pipes.meshVm); vp.setBindGroup(0, gpu.mainBg); vp.setBindGroup(1, gpu.meshBg, [VM_SLOT * 256]);
        vp.setVertexBuffer(0, activeWMesh.vb); vp.setIndexBuffer(activeWMesh.ib, 'uint32'); vp.drawIndexed(activeWMesh.ic);
      }
      if (vmInstCount > 0){
        vp.setPipeline(gpu.pipes.vm); vp.setBindGroup(0, gpu.mainBg);
        vp.setVertexBuffer(0, gpu.vtxBuf); vp.setVertexBuffer(1, gpu.vmInstBuf); vp.draw(36, vmInstCount);
      }
      vp.end();
    }

    // PASS 4: 4-Level Dual-Kawase Bloom Pyramid + FXAA 3.11 + Edge-Gated Unsharp + ACES
    for (let i = 0; i < 4; i++){
      const bp = enc.beginRenderPass({ colorAttachments: [{ view: gpu.bloomTex[i].createView(), loadOp: 'clear', storeOp: 'store', clearValue: { r: 0, g: 0, b: 0, a: 1 } }] });
      bp.setPipeline(i === 0 ? gpu.pipes.bloomPre : gpu.pipes.bloomDown);
      bp.setBindGroup(0, gpu.bloomDownBg[i]); bp.draw(3); bp.end();
    }
    for (let i = 0; i < 3; i++){
      const bp = enc.beginRenderPass({ colorAttachments: [{ view: gpu.bloomTex[2 - i].createView(), loadOp: 'load', storeOp: 'store' }] });
      bp.setPipeline(gpu.pipes.bloomUp); bp.setBindGroup(0, gpu.bloomUpBg[i]); bp.draw(3); bp.end();
    }
    const pp = enc.beginRenderPass({ colorAttachments: [{ view: gpu.ctx.getCurrentTexture().createView(), loadOp: 'clear', storeOp: 'store', clearValue: { r: 0, g: 0, b: 0, a: 1 } }] });
    pp.setPipeline(gpu.pipes.combine); pp.setBindGroup(0, gpu.combineBg); pp.draw(3); pp.end();
    gpu.device.queue.submit([enc.finish()]);
  }

  function blitRadar(i32, f32){
    const rc = q('[data-snap-radar]'); if (!rc) return;
    const ctx = rc.getContext('2d'); if (!ctx) return;
    const W = rc.width, H = rc.height, cx = W * 0.5, cy = H * 0.5, scale = W / 36.0;
    const px = f32[MEM_HDR + 55], pz = f32[MEM_HDR + 57], yaw = f32[MEM_HDR + 58];

    ctx.clearRect(0, 0, W, H);
    ctx.fillStyle = 'rgba(26, 23, 19, 0.66)'; ctx.fillRect(0, 0, W, H);
    ctx.fillStyle = 'rgba(242, 236, 225, 0.04)';
    for (let y = 0; y < H; y += 5) ctx.fillRect(0, y, W, 1);

    ctx.save();
    ctx.translate(cx, cy); ctx.rotate(-yaw); ctx.translate(-px * scale, -pz * scale);
    ctx.strokeStyle = 'rgba(242, 236, 225, 0.44)'; ctx.lineWidth = 1.1;
    ctx.strokeRect(-20.2 * scale, -20.2 * scale, 40.4 * scale, 40.4 * scale);
    ctx.fillStyle = 'rgba(242, 236, 225, 0.22)'; ctx.strokeStyle = 'rgba(242, 236, 225, 0.40)'; ctx.lineWidth = 0.85;
    for (let i = 0; i < radarBrushCount; i++){
      const o = MEM_BRUSH + i * 5;
      const rx = (f32[o] - f32[o + 2]) * scale, ry = (f32[o + 1] - f32[o + 3]) * scale;
      ctx.fillRect(rx, ry, f32[o + 2] * 2 * scale, f32[o + 3] * 2 * scale);
      ctx.strokeRect(rx, ry, f32[o + 2] * 2 * scale, f32[o + 3] * 2 * scale);
    }
    ctx.restore();

    // Draw Julia-projected blips (authentic fire-pings + periodic UAV snapshots + elevation triangles)
    const nBlips = i32[MEM_HDR + 36];
    for (let i = 0; i < nBlips; i++){
      const o = MEM_RADAR + i * 6;
      const bx = cx + f32[o] * cx, by = cy + f32[o + 1] * cy, alpha = f32[o + 2], elev = f32[o + 3];
      ctx.save(); ctx.globalAlpha = Math.max(0.12, Math.min(1.0, alpha));
      ctx.fillStyle = 'rgba(255, 68, 58, 0.32)';
      ctx.beginPath(); ctx.arc(bx, by, 5.6, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#ff443a';
      ctx.beginPath();
      if (elev > 0.5){ ctx.moveTo(bx, by - 4.2); ctx.lineTo(bx + 3.8, by + 3.0); ctx.lineTo(bx - 3.8, by + 3.0); }
      else if (elev < -0.5){ ctx.moveTo(bx, by + 4.2); ctx.lineTo(bx + 3.8, by - 3.0); ctx.lineTo(bx - 3.8, by - 3.0); }
      else { ctx.arc(bx, by, 3.0, 0, Math.PI * 2); }
      ctx.closePath(); ctx.fill(); ctx.restore();
    }

    const sweepX = f32[MEM_HDR + 52];
    if (sweepX >= 0){ ctx.fillStyle = 'rgba(207, 159, 86, 0.28)'; ctx.fillRect(sweepX * W - 2, 0, 4, H); }
    const nx = cx + f32[MEM_HDR + 50] * cx, ny = cy + f32[MEM_HDR + 51] * cy;
    ctx.fillStyle = 'rgba(207, 159, 86, 0.92)'; ctx.font = '700 9px "JetBrains Mono", monospace';
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.fillText('N', Math.max(8, Math.min(W - 8, nx)), Math.max(9, Math.min(H - 9, ny)));

    ctx.save(); ctx.translate(cx, cy);
    ctx.fillStyle = '#f6d365'; ctx.strokeStyle = '#141210'; ctx.lineWidth = 1.3;
    ctx.beginPath(); ctx.moveTo(0, -6.5); ctx.lineTo(5, 4.8); ctx.lineTo(0, 2); ctx.lineTo(-5, 4.8); ctx.closePath();
    ctx.fill(); ctx.stroke(); ctx.restore();
  }

  function pushKillfeed(text, isHs){
    killfeed.unshift({ text, isHs });
    if (killfeed.length > 4) killfeed.pop();
    const kf = q('[data-snap-killfeed]');
    if (kf) kf.innerHTML = killfeed.map(it => `<div class="kf-row ${it.isHs ? 'kf-hs' : ''}">${it.text}</div>`).join('');
  }
  function showPopup(txt){ const p = q('[data-snap-popup]'); if (p){ p.textContent = txt; p.classList.add('is-active'); popupT = 1.05; } }
  function showMedal(txt){ const m = q('[data-snap-medal]'); if (m){ m.textContent = txt; m.classList.add('is-active'); medalT = 2.2; } }

  function syncUI(i32){
    const scr = i32[MEM_UI + 0], paused = i32[MEM_UI + 2];
    const w = i32[MEM_UI + 5], p1 = i32[MEM_UI + 6], p2 = i32[MEM_UI + 7], p3 = i32[MEM_UI + 8];
    const sens = i32[MEM_UI + 9], lay = i32[MEM_UI + 10], inv = i32[MEM_UI + 11], vib = i32[MEM_UI + 12], vol = i32[MEM_UI + 13];
    const focOpt = i32[MEM_UI + 14], selR = i32[MEM_UI + 15];

    if (scr !== lastScreen || paused !== lastPaused){
      lastScreen = scr; lastPaused = paused;
      const scrName = SCREEN_NAMES[scr] || 'TITLE';
      qa('[data-screen]').forEach(s => s.classList.toggle('is-hidden', s.getAttribute('data-screen') !== scrName));
      const hud = q('[data-snap-hud]'); if (hud) hud.classList.toggle('is-hidden', scr !== 6 || paused !== 0);
      const pauseEl = q('[data-snap-pause]'); if (pauseEl) pauseEl.classList.toggle('is-hidden', scr !== 6 || paused === 0);
      const bd = q('[data-mw2-backdrop]'); if (bd) bd.classList.toggle('is-active', scr !== 0 && scr !== 6);
      el.classList.toggle('screen-play', scr === 6 && paused === 0);
      el.classList.toggle('is-paused', paused !== 0);
      document.body.classList.toggle('screen-play', scr === 6 && paused === 0);
      document.body.classList.toggle('is-paused', paused !== 0);
      if (scr === 2){
        const list = q('[data-lobby-roster]');
        if (list && !list.dataset.built){
          list.dataset.built = '1';
          list.innerHTML = ROSTER.map((p, idx) => `<div class="roster-row ${p.self ? 'is-self' : ''}" data-roster-idx="${idx}"><span class="r-rank">${p.rank}</span><span class="r-name"><span class="r-tag">[${p.tag}]</span> ${p.name}</span><span class="r-ping"><i></i><i></i><i></i><i></i></span></div>`).join('');
          list.querySelectorAll('[data-roster-idx]').forEach(row => row.addEventListener('mouseenter', ()=>{
            audio.hover(); act(20, parseInt(row.getAttribute('data-roster-idx'), 10));
          }));
        }
      }
    }

    const uiKey = `${w},${p1},${p2},${p3},${sens},${lay},${inv},${vib},${vol},${focOpt},${selR}`;
    if (uiKey !== lastUiKey){
      lastUiKey = uiKey;
      audio.setVol(vol / 10);
      const wc = WEAPON_COPY[w] || WEAPON_COPY[0];
      const setT = (s, v) => { const n = q(s); if (n) n.textContent = v; };
      const setW = (s, v) => { const n = q(s); if (n) n.style.width = `${v}%`; };
      setT('[data-cac-weap-name]', wc.full); setT('[data-cac-weap-cls]', wc.cls); setT('[data-cac-weap-desc]', wc.desc);
      setW('[data-stat-dmg]', i32[MEM_UI+16]); setW('[data-stat-rng]', i32[MEM_UI+17]); setW('[data-stat-acc]', i32[MEM_UI+18]); setW('[data-stat-mob]', i32[MEM_UI+19]); setW('[data-stat-rof]', i32[MEM_UI+20]);
      setW('[data-stat-dmg-bonus]', i32[MEM_UI+21]); setW('[data-stat-rng-bonus]', i32[MEM_UI+22]); setW('[data-stat-acc-bonus]', i32[MEM_UI+23]); setW('[data-stat-mob-bonus]', i32[MEM_UI+24]); setW('[data-stat-rof-bonus]', i32[MEM_UI+25]);
      setT('[data-cac-p1-name]', PERK_COPY[0][p1][0]); setT('[data-cac-p1-desc]', PERK_COPY[0][p1][1]);
      setT('[data-cac-p2-name]', PERK_COPY[1][p2][0]); setT('[data-cac-p2-desc]', PERK_COPY[1][p2][1]);
      setT('[data-cac-p3-name]', PERK_COPY[2][p3][0]); setT('[data-cac-p3-desc]', PERK_COPY[2][p3][1]);
      qa('[data-cac-weapon]').forEach(b => b.classList.toggle('is-active', parseInt(b.getAttribute('data-cac-weapon'),10) === w));
      qa('[data-cac-p1]').forEach(b => b.classList.toggle('is-active', parseInt(b.getAttribute('data-cac-p1'),10) === p1));
      qa('[data-cac-p2]').forEach(b => b.classList.toggle('is-active', parseInt(b.getAttribute('data-cac-p2'),10) === p2));
      qa('[data-cac-p3]').forEach(b => b.classList.toggle('is-active', parseInt(b.getAttribute('data-cac-p3'),10) === p3));

      setT('[data-opt-sens-val]', SENS_LABELS[sens] || String(sens));
      setT('[data-opt-layout-val]', lay === 1 ? 'TACTICAL' : 'DEFAULT');
      setT('[data-opt-invert-val]', inv === 1 ? 'ENABLED' : 'DISABLED');
      setT('[data-opt-vib-val]', vib === 1 ? 'ENABLED' : 'DISABLED');
      setT('[data-opt-vol-val]', `${vol * 10}%`);
      const optRows = qa('.opt-row');
      optRows.forEach((r, idx) => r.classList.toggle('is-active', idx === focOpt));
      const curRow = optRows[focOpt];
      if (curRow){
        setT('#opt-desc-title', curRow.getAttribute('data-opt-title') || '');
        setT('#opt-desc-body', curRow.getAttribute('data-opt-desc') || '');
      }

      const rp = ROSTER[selR] || ROSTER[0];
      setT('[data-cc-title]', rp.title); setT('[data-cc-tag]', `[${rp.tag}] ${rp.name}`); setT('[data-cc-rank]', `LV ${rp.rank} · ${rp.motto}`);
    }
  }

  function syncHUD(i32, f32, dt){
    const perf = q('[data-snap-perf]');
    if (perf) perf.textContent = `${fpsDisp} FPS • ${simMsAvg.toFixed(2)}ms Julia`;
    syncUI(i32);

    const scr = i32[MEM_UI + 0], paused = i32[MEM_UI + 2];
    if (scr === 7){
      const vs = q('[data-snap-victory-stats]');
      const k = i32[MEM_HDR + 8], d = i32[MEM_HDR + 9];
      if (vs) vs.textContent = `${k} KILLS · ${d} DEATHS · ${(k / Math.max(1, d)).toFixed(2)} K/D · BEST STREAK ${i32[MEM_HDR+12]} · SCORE ${i32[MEM_HDR+10]}`;
      return;
    }
    if (scr !== 6 || paused !== 0) return;

    // Sync stance back from Julia sim (auto-stand on sprint/jump)
    curStance = i32[MEM_HDR + 2];

    const matchT = f32[MEM_HDR + 45], ads = f32[MEM_HDR + 40], rk = f32[MEM_HDR + 41];
    const hp = f32[MEM_HDR + 42], hurt = f32[MEM_HDR + 43], respT = f32[MEM_HDR + 44], rfrac = f32[MEM_HDR + 46];
    const hitT = f32[MEM_HDR + 47], uavT = f32[MEM_HDR + 48], breathT = f32[MEM_HDR + 49];
    const weap = i32[MEM_HDR + 1], sprint = i32[MEM_HDR + 3], mag = i32[MEM_HDR + 4], mcap = i32[MEM_HDR + 5], res = i32[MEM_HDR + 6];
    const kills = i32[MEM_HDR + 8], topBk = i32[MEM_HDR + 37];

    const setT = (s, v) => { const n = q(s); if (n) n.textContent = v; };
    setT('[data-hud-timer]', `${Math.floor(matchT / 60)}:${String(Math.floor(matchT % 60)).padStart(2, '0')}`);
    const stEl = q('[data-hud-status]');
    if (stEl){
      stEl.textContent = kills > topBk ? 'WINNING' : (kills < topBk ? 'LOSING' : 'TIED');
      stEl.className = 'mw2-status ' + (kills > topBk ? 'is-win' : (kills < topBk ? 'is-lose' : 'is-tie'));
    }
    setT('[data-hud-my-k]', String(kills)); setT('[data-hud-en-k]', String(topBk));
    const mb = q('[data-hud-my-bar]'); if (mb) mb.style.width = `${Math.min(100, (kills / 30) * 100)}%`;
    const eb = q('[data-hud-en-bar]'); if (eb) eb.style.width = `${Math.min(100, (topBk / 30) * 100)}%`;

    setT('[data-snap-weap-name]', (WEAPON_COPY[weap] || WEAPON_COPY[0]).name);
    setT('[data-snap-res]', String(res));
    setT('[data-hud-stance]', curStance === 2 ? 'PRONE' : (curStance === 1 ? 'CROUCH' : 'STAND'));

    const ak = `${mag}/${mcap}`;
    if (ak !== lastAmmoKey){
      lastAmmoKey = ak;
      const tk = q('[data-ammo-ticks]');
      if (tk){
        const low = mag <= Math.max(2, Math.floor(mcap * 0.2));
        let h = '';
        for (let i = 0; i < mcap; i++) h += `<span class="ammo-tick ${i < mag ? (low ? 'is-low' : 'is-on') : 'is-off'}"></span>`;
        tk.innerHTML = h;
      }
    }

    const rb = q('[data-snap-reload-bar]'), rf = q('[data-snap-reload-fill]');
    if (rb && rf){ const on = rfrac > 0.001 && rfrac < 0.999; rb.classList.toggle('is-active', on); if (on) rf.style.width = `${Math.round(rfrac * 100)}%`; }

    const uavEl = q('[data-snap-uav-pill]');
    if (uavEl){
      uavEl.classList.toggle('is-ready', i32[MEM_HDR + 13] === 1);
      uavEl.classList.toggle('is-active', uavT > 0);
      uavEl.textContent = uavT > 0 ? `UAV ${Math.ceil(uavT)}s` : (i32[MEM_HDR + 13] ? '[4] UAV READY' : '3 · UAV');
    }
    const strEl = q('[data-snap-strike-pill]');
    if (strEl){
      strEl.classList.toggle('is-ready', i32[MEM_HDR + 14] === 1);
      strEl.textContent = i32[MEM_HDR + 14] ? '[5] PRECISION STRIKE' : '4 · STRIKE';
    }

    const scoped = (weap === 1 && ads > 0.82);
    const scEl = q('[data-snap-scope]'); if (scEl) scEl.classList.toggle('is-active', scoped);
    const bhEl = q('#hud-breath-hint');
    if (bhEl) bhEl.classList.toggle('is-holding', scoped && !!(keys['ShiftLeft'] || keys['ShiftRight']) && breathT > 0.05);
    const xh = q('[data-snap-crosshair]');
    if (xh){
      xh.style.opacity = scoped ? '0' : String(Math.max(0, 1 - ads * 1.15));
      const gap = Math.max(5, Math.round(9 + (1 - ads) * 9 + rk * 14 + (sprint ? 10 : 0) - curStance * 2));
      xh.style.setProperty('--xh-gap', `${gap}px`);
    }
    const hm = q('[data-snap-hitmarker]');
    if (hm){
      const hk = i32[MEM_HDR + 7];
      hm.classList.toggle('is-active', hitT > 0);
      hm.classList.toggle('is-kill', hk >= 3);
      hm.classList.toggle('is-head', hk === 2 || hk === 4);
    }
    const vig = q('[data-snap-vignette]');
    if (vig) vig.style.opacity = Math.min(0.92, Math.max(Math.max(0, (75 - hp) / 75) * 0.78, hurt * 1.15)).toFixed(3);
    const arc = q('#hud-hurt-arc');
    if (arc){
      const ha = f32[MEM_HDR + 54];
      arc.classList.toggle('is-active', ha > 0.02);
      arc.style.setProperty('--hurt-deg', `${f32[MEM_HDR + 53].toFixed(1)}deg`);
      arc.style.opacity = ha.toFixed(3);
    }
    const rsp = q('[data-snap-respawn]');
    if (rsp){ rsp.classList.toggle('is-active', respT > 0); if (respT > 0) rsp.textContent = `KILLED IN ACTION · RESPAWNING ${respT.toFixed(1)}s`; }

    if (popupT > 0){ popupT -= dt; if (popupT <= 0){ const p = q('[data-snap-popup]'); if (p) p.classList.remove('is-active'); } }
    if (medalT > 0){ medalT -= dt; if (medalT <= 0){ const m = q('[data-snap-medal]'); if (m) m.classList.remove('is-active'); } }

    const sb = q('[data-snap-scoreboard]');
    if (sb){
      const open = i32[MEM_UI + 4] === 1;
      sb.classList.toggle('is-active', open);
      if (open){
        const tb = q('[data-snap-sb-body]');
        if (tb){
          let html = '';
          for (let r = 0; r < 7; r++){
            const id = i32[MEM_UI + 26 + r], isSelf = (id === 0);
            const prof = ROSTER[id] || ROSTER[0];
            const k = isSelf ? kills : i32[MEM_UI + 32 + id], d = isSelf ? i32[MEM_HDR + 9] : i32[MEM_UI + 38 + id];
            const s = isSelf ? i32[MEM_HDR + 10] : k * 50;
            html += `<tr class="${isSelf ? 'sb-self' : ''}"><td>[${prof.tag}] ${prof.name}</td><td>${s}</td><td>${k}</td><td>${d}</td></tr>`;
          }
          tb.innerHTML = html;
        }
      }
    }

    // One-shot audio + killfeed events dispatched from Julia sim
    if (i32[MEM_HDR + 15] > 0) audio.shot(i32[MEM_HDR + 15] - 1, 0, 1.0);
    if (i32[MEM_HDR + 24] > 0) audio.shot(0, f32[MEM_HDR + 59], f32[MEM_HDR + 60]);
    if (i32[MEM_HDR + 16] > 0){
      audio.hit(i32[MEM_HDR + 16]);
      if (i32[MEM_HDR + 16] >= 3 && i32[MEM_HDR + 20] >= 0){
        const p = ROSTER[i32[MEM_HDR + 20] + 1], hs = i32[MEM_HDR + 16] === 4;
        pushKillfeed(`OPERATOR ${hs ? '⌖' : '▸'} ${p ? p.name : 'HOSTILE'}`, hs);
        showPopup(hs ? '+100' : '+50');
      }
    }
    if (i32[MEM_HDR + 25] > 0 && i32[MEM_HDR + 26] > 0){
      const kp = ROSTER[i32[MEM_HDR + 25]], vp = ROSTER[i32[MEM_HDR + 26]];
      pushKillfeed(`${kp ? kp.name : 'BOT'} ▸ ${vp ? vp.name : 'BOT'}`, false);
    }
    if (i32[MEM_HDR + 23] > 0){ audio.medal(); showMedal(MEDAL_LABELS[i32[MEM_HDR + 23]] || 'ELIMINATION'); }
    if (i32[MEM_HDR + 17] > 0) audio.reload();
    if (i32[MEM_HDR + 18] > 0) audio.hurt();
    if (i32[MEM_HDR + 22] > 0) audio.step();
    if (i32[MEM_HDR + 19] > 0){
      const sk = i32[MEM_HDR + 19]; audio.streak(sk);
      if (sk === 1) showMedal('UAV READY [4]');
      else if (sk === 2) showMedal('UAV ONLINE');
      else if (sk === 3) showMedal('PRECISION AIRSTRIKE READY [5]');
      else if (sk === 4) showMedal('PRECISION AIRSTRIKE INBOUND');
    }
    if (i32[MEM_HDR + 28] > 0) audio.blast();
    if (i32[MEM_HDR + 21] > 0) pushKillfeed('HOSTILE ▸ OPERATOR', false);

    blitRadar(i32, f32);
  }

  function pollPad(dt, sens, inv){
    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    let p = null; for (let i = 0; i < pads.length; i++){ if (pads[i] && pads[i].connected){ p = pads[i]; break; } }
    gamepadConnected = !!p;
    if (!p) return { on:false, mf:0, mr:0, dy:0, dp:0, j:0, sp:0, f:0, a:0, r:0 };
    const dz = v => Math.abs(v) < 0.14 ? 0 : (v - Math.sign(v) * 0.14) / 0.86;
    const edge = idx => { const cur = !!(p.buttons[idx] && p.buttons[idx].pressed), prev = !!prevPadBtns[idx]; prevPadBtns[idx] = cur; return cur && !prev; };
    const spd = 1.15 + (sens - 1) * 0.34;
    if (edge(9)) act(14, 0);
    if (edge(3)) pendingWeapon = (lastScreen === 6 ? ((new Int32Array(wasmEx.memory.buffer)[MEM_HDR+1] + 1) % 3) : -1);
    return {
      on: true, mf: -dz(p.axes[1] || 0), mr: dz(p.axes[0] || 0),
      dy: dz(p.axes[2] || 0) * spd * dt, dp: -dz(p.axes[3] || 0) * spd * dt * (inv ? -1 : 1),
      j: p.buttons[0] && p.buttons[0].pressed ? 1 : 0, sp: p.buttons[10] && p.buttons[10].pressed ? 1 : 0,
      f: p.buttons[7] && p.buttons[7].value > 0.25 ? 1 : 0, a: p.buttons[6] && p.buttons[6].value > 0.25 ? 1 : 0,
      r: p.buttons[2] && p.buttons[2].pressed ? 1 : 0,
    };
  }

  function act(id, arg){
    if (!wasmEx || !wasmEx.snap_ui_action) return;
    wasmEx.snap_ui_action(id, arg || 0);
    if (wasmEx.memory) syncUI(new Int32Array(wasmEx.memory.buffer));
  }

  function frame(ts){
    if (destroyed) return;
    if (!lastTs) lastTs = ts;
    const dt = Math.min(0.05, Math.max(0.001, (ts - lastTs) / 1000));
    lastTs = ts;
    fpsAccum += dt; fpsFrames++;
    if (fpsAccum >= 0.4){ fpsDisp = Math.round(fpsFrames / fpsAccum); fpsAccum = 0; fpsFrames = 0; }

    if (wasmEx && wasmEx.snap_frame_tick && wasmEx.memory){
      const memPre = new Int32Array(wasmEx.memory.buffer);
      const scr = memPre[MEM_UI + 0], paused = memPre[MEM_UI + 2];
      const sens = memPre[MEM_UI + 9] || 2, inv = memPre[MEM_UI + 11] === 1;
      const gp = pollPad(dt, sens, inv);

      let mf = gp.mf, mr = gp.mr;
      if (keys['KeyW'] || keys['ArrowUp']) mf += 1;
      if (keys['KeyS'] || keys['ArrowDown']) mf -= 1;
      if (keys['KeyD'] || keys['ArrowRight']) mr += 1;
      if (keys['KeyA'] || keys['ArrowLeft']) mr -= 1;

      const mScale = (0.0011 + (sens - 1) * 0.00045) * (mouseAds ? 0.55 : 1.0);
      const dy = pendingDx * mScale + gp.dy, dp = (-pendingDy * mScale * (inv ? -1 : 1)) + gp.dp;
      pendingDx = 0; pendingDy = 0;

      const live = (scr === 6 && paused === 0);
      const bJ = live && (keys['Space'] || gp.j) ? 1 : 0;
      const bS = live && (keys['ShiftLeft'] || keys['ShiftRight'] || gp.sp) ? 1 : 0;
      const bF = live && (mouseFire || gp.f) ? 1 : 0;
      const bA = live && (mouseAds || gp.a) ? 1 : 0;
      const bR = live && (keys['KeyR'] || gp.r) ? 1 : 0;
      if (bJ || bS) curStance = 0;
      const rw = live ? pendingWeapon : -1, rs = live ? pendingStreak : 0;
      pendingWeapon = -1; pendingStreak = 0;

      const c = liveCanvas();
      const aspect = c ? Math.max(0.5, c.clientWidth / Math.max(1, c.clientHeight)) : 1.6;
      const curW = memPre[MEM_HDR + 1];

      const t0 = performance.now();
      wasmEx.snap_frame_tick(
        dt, ts * 0.001, aspect,
        live ? mf : 0, live ? mr : 0, live ? dy : 0, live ? dp : 0,
        bJ, curStance, bS, bF, bA, bR, rw, rs,
        (live && gp.on) ? 0.085 : 0,
        live ? Math.max(-1, Math.min(1, mr)) : 0,
        meshes.oilyard ? 1 : 0, meshes.exterior ? 1 : 0,
        (meshes.opTorso && meshes.opLeg) ? 1 : 0,
        meshes.weap[curW] ? 1 : 0
      );
      const dtMs = performance.now() - t0;
      simMsAvg = simMsAvg === 0 ? dtMs : (simMsAvg * 0.9 + dtMs * 0.1);

      const i32 = new Int32Array(wasmEx.memory.buffer);
      const f32 = new Float32Array(wasmEx.memory.buffer);
      renderGPU(i32, f32);
      syncHUD(i32, f32, dt);
    }
    rafId = window.requestAnimationFrame(frame);
  }

  io._snapMount = function(ex){
    wasmEx = ex;
    if (wasmEx.snap_init_map) radarBrushCount = wasmEx.snap_init_map();
    initGPU();
    act(1, 0); // UI_TITLE

    const onClick = (sel, fn) => { const n = q(sel); if (n) n.addEventListener('click', e => { audio.ensure(); audio.select(); fn(e); }); };
    const setActive = btn => { const l = btn && btn.closest('.mw2-menu-list'); if (!l) return; l.querySelectorAll('.mw2-item.is-active').forEach(x => x.classList.remove('is-active')); btn.classList.add('is-active'); };
    qa('.mw2-item').forEach(b => { b.addEventListener('mouseenter', ()=>{ setActive(b); audio.hover(); }); b.addEventListener('focus', ()=> setActive(b)); });

    onClick('[data-screen="TITLE"]', () => act(1, 1));
    onClick('[data-act="play-online"]', () => act(1, 2));
    onClick('[data-act="private-match"]', () => act(1, 2));
    onClick('[data-act="main-cac"]', () => act(3, 0));
    onClick('[data-act="main-options"]', () => act(4, 0));
    onClick('[data-act="back-title"]', () => act(1, 0));
    onClick('[data-act="lobby-start"]', () => act(1, 5));
    onClick('[data-act="lobby-cac"]', () => act(3, 0));
    onClick('[data-act="lobby-options"]', () => act(4, 0));
    onClick('[data-act="lobby-leave"]', () => act(1, 1));
    onClick('[data-act="cac-back"]', () => act(2, 0));
    onClick('[data-act="opt-back"]', () => act(2, 0));
    onClick('[data-act="choose-back"]', () => act(1, 2));

    qa('[data-cac-weapon]').forEach(b => b.addEventListener('click', ()=>{ audio.select(); act(5, parseInt(b.getAttribute('data-cac-weapon'),10)); }));
    qa('[data-cac-p1]').forEach(b => b.addEventListener('click', ()=>{ audio.select(); act(6, parseInt(b.getAttribute('data-cac-p1'),10)); }));
    qa('[data-cac-p2]').forEach(b => b.addEventListener('click', ()=>{ audio.select(); act(7, parseInt(b.getAttribute('data-cac-p2'),10)); }));
    qa('[data-cac-p3]').forEach(b => b.addEventListener('click', ()=>{ audio.select(); act(8, parseInt(b.getAttribute('data-cac-p3'),10)); }));

    qa('.opt-row').forEach((row, idx) => {
      row.addEventListener('mouseenter', ()=>{ audio.hover(); act(11, idx); });
      row.addEventListener('click', ()=>{ audio.select(); act(11, idx); act(9, idx); });
    });
    qa('[data-opt-step]').forEach(btn => btn.addEventListener('click', e => {
      e.stopPropagation(); audio.select();
      const idx = OPT_KEYS.indexOf(btn.getAttribute('data-opt-target'));
      if (idx >= 0){ act(11, idx); act(btn.getAttribute('data-opt-step') === 'prev' ? 10 : 9, idx); }
    }));

    const launch = (id, arg) => { killfeed = []; const kf = q('[data-snap-killfeed]'); if (kf) kf.innerHTML = ''; curStance = 0; act(id, arg); safeRequestLock(); };
    onClick('[data-spawn-class="custom"]',  () => launch(12, -1));
    onClick('[data-spawn-class="assault"]', () => launch(12, 0));
    onClick('[data-spawn-class="sniper"]',  () => launch(13, 0));
    onClick('[data-spawn-class="smg"]',     () => launch(12, 2));

    onClick('[data-snap-resume]', () => { act(15, 0); safeRequestLock(); });
    onClick('[data-action="pause-options"]', () => { if (document.pointerLockElement) document.exitPointerLock(); act(19, 0); });
    onClick('[data-snap-change-class]', () => { if (document.pointerLockElement) document.exitPointerLock(); act(17, 0); });
    onClick('[data-snap-menu]', () => { if (document.pointerLockElement) document.exitPointerLock(); act(18, 0); });
    onClick('[data-snap-redeploy]', () => act(1, 2));

    const onKeyDown = ev => {
      keys[ev.code] = true;
      if (lastScreen === 0 && (ev.code === 'Enter' || ev.code === 'Space')){ ev.preventDefault(); audio.ensure(); audio.select(); act(1, 1); return; }
      if (ev.code === 'Escape' && (lastScreen === 3 || lastScreen === 4)){ audio.select(); act(2, 0); return; }
      if (lastScreen === 4 && (ev.code === 'ArrowLeft' || ev.code === 'ArrowRight')){
        ev.preventDefault(); audio.select();
        const foc = wasmEx.memory ? new Int32Array(wasmEx.memory.buffer)[MEM_UI + 14] : 0;
        act(ev.code === 'ArrowLeft' ? 10 : 9, foc); return;
      }
      if (lastScreen === 4 && (ev.code === 'ArrowUp' || ev.code === 'ArrowDown')){
        ev.preventDefault(); audio.hover();
        const foc = wasmEx.memory ? new Int32Array(wasmEx.memory.buffer)[MEM_UI + 14] : 0;
        act(11, (foc + (ev.code === 'ArrowDown' ? 1 : 4)) % 5); return;
      }
      if (lastScreen !== 6 && (ev.code === 'ArrowDown' || ev.code === 'ArrowUp' || ev.code === 'Enter' || ev.code === 'Space')){
        const scr = q(`[data-screen="${SCREEN_NAMES[lastScreen]}"]`);
        const items = scr ? Array.from(scr.querySelectorAll('.mw2-menu-list .mw2-item')) : [];
        if (items.length){
          let i = items.findIndex(x => x.classList.contains('is-active')); if (i < 0) i = 0;
          if (ev.code === 'ArrowDown'){ ev.preventDefault(); setActive(items[(i + 1) % items.length]); audio.hover(); }
          else if (ev.code === 'ArrowUp'){ ev.preventDefault(); setActive(items[(i - 1 + items.length) % items.length]); audio.hover(); }
          else { ev.preventDefault(); items[i].click(); }
          return;
        }
      }
      if (ev.code === 'Tab'){ ev.preventDefault(); act(21, 1); }
      if (lastScreen === 6){
        if (ev.code === 'KeyP' || (ev.code === 'Escape' && !pointerLocked)){ ev.preventDefault(); act(14, 0); return; }
        if (lastPaused === 0){
          if (ev.code === 'KeyC') curStance = curStance === 1 ? 0 : 1;
          else if (ev.code === 'KeyZ' || ev.code === 'ControlLeft') curStance = curStance === 2 ? 0 : 2;
          else if (ev.code === 'Digit1') pendingWeapon = 0;
          else if (ev.code === 'Digit2') pendingWeapon = 1;
          else if (ev.code === 'Digit3') pendingWeapon = 2;
          else if (ev.code === 'Digit4') pendingStreak = 1;
          else if (ev.code === 'Digit5') pendingStreak = 2;
        }
      }
    };
    const onKeyUp = ev => { keys[ev.code] = false; if (ev.code === 'Tab') act(21, 0); };
    const onMouseMove = ev => { if (pointerLocked){ pendingDx += ev.movementX || 0; pendingDy += ev.movementY || 0; } };
    const onMouseDown = ev => {
      if (lastScreen !== 6 || lastPaused !== 0) return;
      if (!pointerLocked && ev.target === liveCanvas()){ audio.ensure(); safeRequestLock(); }
      if (ev.button === 0) mouseFire = true;
      if (ev.button === 2) mouseAds = true;
    };
    const onMouseUp = ev => { if (ev.button === 0) mouseFire = false; if (ev.button === 2) mouseAds = false; };
    const onWheel = ev => {
      if (lastScreen === 6 && lastPaused === 0 && wasmEx.memory){
        const w = new Int32Array(wasmEx.memory.buffer)[MEM_HDR + 1];
        pendingWeapon = (w + (ev.deltaY > 0 ? 1 : 2)) % 3;
      }
    };
    const onContext = ev => { if (lastScreen === 6) ev.preventDefault(); };
    const onLockChange = () => {
      pointerLocked = (document.pointerLockElement === liveCanvas());
      if (!pointerLocked){ mouseFire = false; mouseAds = false; }
      act(16, pointerLocked ? 1 : 0);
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
      destroyed = true; if (rafId) window.cancelAnimationFrame(rafId);
      window.removeEventListener('keydown', onKeyDown); window.removeEventListener('keyup', onKeyUp);
      window.removeEventListener('mousemove', onMouseMove); window.removeEventListener('mousedown', onMouseDown);
      window.removeEventListener('mouseup', onMouseUp); window.removeEventListener('wheel', onWheel);
      window.removeEventListener('contextmenu', onContext); document.removeEventListener('pointerlockchange', onLockChange);
    };
  };
  return {};
};
})();
"""
end

function _snap_hydrate_js(_analysis, _sig_idx, component_name)::Vector{String}
    if component_name == "PlayArena"
        return ["if(_io._snapMount){_io._snapMount(ex);}"]
    end
    return String[]
end

function register_snap_host_extension!()
    Therapy.register_host_extension!(Therapy.HostExtension(
        name = "snap_webgpu",
        host_modules = ["snap_host"],
        runtime_js = _snap_runtime_js,
        phase2_exprs = _snap_phase2_exprs,
        hydrate_js = _snap_hydrate_js,
        watch_files = [
            joinpath(@__DIR__, "SnapWebGPU.jl"),
            joinpath(@__DIR__, "..", "SnapSim", "SnapSim.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapEngine.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapMath.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapScene.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapRadar.jl"),
            joinpath(@__DIR__, "..", "SnapEngine", "SnapUI.jl"),
        ],
    ))
end

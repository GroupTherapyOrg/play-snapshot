(function () {
  'use strict';

  const SESSION_KEY = 'snap_operator_session_v1';
  const FALLBACK_KEY = 'snap_recollect_local_v1';

  const RANK_TITLES = [
    [1, 'PRIVATE'],
    [4, 'PRIVATE FIRST CLASS'],
    [8, 'LANCE CORPORAL'],
    [12, 'CORPORAL'],
    [16, 'SERGEANT'],
    [22, 'STAFF SERGEANT'],
    [28, 'MASTER SERGEANT'],
    [35, 'SECOND LIEUTENANT'],
    [42, 'FIRST LIEUTENANT'],
    [50, 'CAPTAIN'],
    [58, 'MAJOR'],
    [64, 'COLONEL'],
    [70, 'COMMANDER'],
  ];

  function toNum(v, fallback) {
    const n = Number(v);
    return Number.isFinite(n) ? n : (fallback || 0);
  }

  function rankFromXp(xpRaw) {
    const xp = Math.max(0, toNum(xpRaw, 0));
    const level = Math.min(70, 1 + Math.floor(Math.sqrt(xp / 120)));
    let title = RANK_TITLES[0][1];
    for (let i = 0; i < RANK_TITLES.length; i++) {
      if (level >= RANK_TITLES[i][0]) title = RANK_TITLES[i][1];
    }
    const curFloor = level <= 1 ? 0 : (level - 1) * (level - 1) * 120;
    const nextFloor = level >= 70 ? curFloor : level * level * 120;
    const pct = level >= 70 ? 100 : Math.max(0, Math.min(100, Math.round(((xp - curFloor) / Math.max(1, nextFloor - curFloor)) * 100)));
    return { level, title, xp, pct };
  }

  function formatKd(kills, deaths) {
    const k = toNum(kills, 0);
    const d = toNum(deaths, 0);
    if (d <= 0) return k > 0 ? k.toFixed(2) : '0.00';
    return (k / d).toFixed(2);
  }

  function sanitizeEmail(raw) {
    return String(raw || '').trim().toLowerCase();
  }

  function isValidEmail(email) {
    return /^[a-z0-9._%+\-]+@[a-z0-9.\-]+\.[a-z]{2,24}$/.test(email) && email.length <= 120;
  }

  function sanitizeGamertag(raw) {
    return String(raw || '').trim().toUpperCase().replace(/\s+/g, '_').replace(/[^A-Z0-9_\-]/g, '').slice(0, 16);
  }

  function sanitizeClan(raw) {
    const s = String(raw || '').trim().toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 5);
    return s.length >= 2 ? s : 'TF141';
  }

  function makeGuestTag() {
    const n = 1000 + Math.floor(Math.random() * 9000);
    return 'GUEST-' + n;
  }

  function normalizeProfile(row) {
    if (!row || typeof row !== 'object') return null;
    return {
      id: String(row.id || ''),
      email: String(row.email || ''),
      gamertag: String(row.gamertag || 'OPERATOR'),
      clan_tag: sanitizeClan(row.clan_tag || 'TF141'),
      rank_xp: toNum(row.rank_xp, 0),
      kills: toNum(row.kills, 0),
      deaths: toNum(row.deaths, 0),
      wins: toNum(row.wins, 0),
      matches_played: toNum(row.matches_played, 0),
      best_streak: toNum(row.best_streak, 0),
      loadout_json: String(row.loadout_json || '[0,0,0,0,0]'),
      options_json: String(row.options_json || '[2,0,0,1,8,0]'),
      created_at: toNum(row.created_at, Date.now()),
      last_seen_at: toNum(row.last_seen_at, Date.now()),
    };
  }

  function normalizeMatch(row) {
    if (!row || typeof row !== 'object') return null;
    return {
      id: String(row.id || ''),
      operator_id: String(row.operator_id || ''),
      gamertag: String(row.gamertag || ''),
      map_name: String(row.map_name || 'CONCOURSE'),
      mode_name: String(row.mode_name || 'FREE-FOR-ALL'),
      kills: toNum(row.kills, 0),
      deaths: toNum(row.deaths, 0),
      score: toNum(row.score, 0),
      won: Boolean(row.won && row.won !== '0' && row.won !== 0),
      played_at: toNum(row.played_at, Date.now()),
    };
  }

  // Local browser mirror used only if no Recollect/Recall HTTP endpoint responds
  function loadFallbackDb() {
    try {
      const parsed = JSON.parse(localStorage.getItem(FALLBACK_KEY) || 'null');
      if (parsed && Array.isArray(parsed.profiles) && Array.isArray(parsed.matches)) {
        return parsed;
      }
    } catch {}
    return { version: 1, profiles: [], matches: [] };
  }

  function saveFallbackDb(db) {
    try {
      localStorage.setItem(FALLBACK_KEY, JSON.stringify(db));
    } catch {}
  }

  function execFallbackRpc(kind, udfPath, args, kwargs) {
    const db = loadFallbackDb();
    const a = Array.isArray(args) ? args : [];
    const kw = kwargs && typeof kwargs === 'object' ? kwargs : {};

    if (kind === 'query') {
      if (udfPath === 'lookup_operator_by_email') {
        const email = sanitizeEmail(a[0]);
        const hit = db.profiles.find(p => p.email === email);
        return { ok: true, ts: db.version, result: hit ? [hit] : [] };
      }
      if (udfPath === 'check_gamertag') {
        const gt = sanitizeGamertag(a[0]);
        const hit = db.profiles.find(p => p.gamertag === gt);
        return { ok: true, ts: db.version, result: hit ? [hit] : [] };
      }
      if (udfPath === 'get_operator_profile') {
        const id = String(a[0] || '');
        const hit = db.profiles.find(p => p.id === id);
        return { ok: true, ts: db.version, result: hit ? [hit] : [] };
      }
      if (udfPath === 'list_leaderboard') {
        const sorted = db.profiles.slice().sort((x, y) => (y.rank_xp - x.rank_xp) || (y.kills - x.kills)).slice(0, 12);
        return { ok: true, ts: db.version, result: sorted };
      }
      if (udfPath === 'list_recent_matches') {
        const oid = String(a[0] || '');
        const rows = db.matches.filter(m => m.operator_id === oid).sort((x, y) => y.played_at - x.played_at).slice(0, 10);
        return { ok: true, ts: db.version, result: rows };
      }
    }

    if (kind === 'mutation') {
      if (udfPath === 'register_operator') {
        const email = sanitizeEmail(a[0]);
        const gt = sanitizeGamertag(a[1]);
        const clan = sanitizeClan(kw.clan_tag || a[2] || 'TF141');
        if (!isValidEmail(email)) throw { code: 'invalid_email', message: 'Enter a valid email address.' };
        if (gt.length < 2) throw { code: 'invalid_gamertag', message: 'Gamertag must be 2 to 16 letters, digits, _ or -.' };
        if (gt.startsWith('GUEST-')) throw { code: 'reserved_gamertag', message: 'GUEST- prefix is reserved for guest sessions.' };
        if (db.profiles.some(p => p.email === email)) throw { code: 'email_taken', message: 'That email is already registered. Switch to Sign In.' };
        if (db.profiles.some(p => p.gamertag === gt)) throw { code: 'gamertag_taken', message: 'Gamertag is already taken. Pick another callsign.' };
        const now = Date.now();
        const row = {
          id: 'LOC_' + now.toString(36).toUpperCase() + '_' + Math.floor(Math.random() * 1e6).toString(36).toUpperCase(),
          email,
          gamertag: gt,
          clan_tag: clan,
          rank_xp: 0,
          kills: 0,
          deaths: 0,
          wins: 0,
          matches_played: 0,
          best_streak: 0,
          loadout_json: '[0,0,0,0,0]',
          options_json: '[2,0,0,1,8,0]',
          created_at: now,
          last_seen_at: now,
        };
        db.profiles.push(row);
        db.version += 1;
        saveFallbackDb(db);
        return { ok: true, ts: db.version, result: row };
      }
      if (udfPath === 'sign_in_operator') {
        const email = sanitizeEmail(a[0]);
        if (!isValidEmail(email)) throw { code: 'invalid_email', message: 'Enter a valid email address.' };
        const row = db.profiles.find(p => p.email === email);
        if (!row) throw { code: 'not_found', message: 'No operator found for that email. Create a gamertag first.' };
        row.last_seen_at = Date.now();
        db.version += 1;
        saveFallbackDb(db);
        return { ok: true, ts: db.version, result: row };
      }
      if (udfPath === 'update_operator_identity') {
        const id = String(a[0] || '');
        const gt = sanitizeGamertag(a[1]);
        const clan = sanitizeClan(kw.clan_tag || 'TF141');
        const row = db.profiles.find(p => p.id === id);
        if (!row) throw { code: 'not_found', message: 'Operator profile not found.' };
        if (gt !== row.gamertag && db.profiles.some(p => p.gamertag === gt)) {
          throw { code: 'gamertag_taken', message: 'Gamertag is already taken.' };
        }
        row.gamertag = gt;
        row.clan_tag = clan;
        row.last_seen_at = Date.now();
        db.version += 1;
        saveFallbackDb(db);
        return { ok: true, ts: db.version, result: row };
      }
      if (udfPath === 'save_operator_prefs') {
        const id = String(a[0] || '');
        const row = db.profiles.find(p => p.id === id);
        if (!row) throw { code: 'not_found', message: 'Operator profile not found.' };
        row.loadout_json = String(a[1] || row.loadout_json);
        row.options_json = String(a[2] || row.options_json);
        row.last_seen_at = Date.now();
        db.version += 1;
        saveFallbackDb(db);
        return { ok: true, ts: db.version, result: row };
      }
      if (udfPath === 'record_match_result') {
        const id = String(a[0] || '');
        const row = db.profiles.find(p => p.id === id);
        if (!row) throw { code: 'not_found', message: 'Operator profile not found.' };
        const k = Math.max(0, Math.min(500, toNum(a[3], 0)));
        const d = Math.max(0, Math.min(500, toNum(a[4], 0)));
        const sc = Math.max(0, Math.min(100000, toNum(a[5], 0)));
        const won = Boolean(a[6]);
        const streak = Math.max(0, Math.min(500, toNum(a[7], 0)));
        const now = Date.now();
        db.matches.unshift({
          id: 'MR_' + now.toString(36).toUpperCase(),
          operator_id: row.id,
          gamertag: row.gamertag,
          map_name: String(a[1] || 'CONCOURSE'),
          mode_name: String(a[2] || 'FREE-FOR-ALL'),
          kills: k,
          deaths: d,
          score: sc,
          won,
          played_at: now,
        });
        db.matches = db.matches.slice(0, 60);
        const xpGain = k * 100 + (won ? 500 : 150) + Math.min(streak, 25) * 40;
        row.rank_xp += xpGain;
        row.kills += k;
        row.deaths += d;
        row.wins += won ? 1 : 0;
        row.matches_played += 1;
        row.best_streak = Math.max(row.best_streak, streak);
        row.last_seen_at = now;
        db.version += 1;
        saveFallbackDb(db);
        return { ok: true, ts: db.version, result: row };
      }
    }
    throw { code: 'unknown_function', message: 'Unknown RPC: ' + udfPath };
  }

  const state = {
    endpointBase: null,
    mode: 'connecting', // 'live' | 'local' | 'connecting'
    engineName: 'Recollect.jl SQLite',
    commitVersion: 0,
    ws: null,
    sessionMode: 'none', // 'none' | 'account' | 'guest'
    profile: null,
    guestTag: '',
    leaderboard: [],
    recentMatches: [],
    activeTab: 'signin', // 'signin' | 'register'
    authOpen: false,
    lbTab: 'leaders', // 'leaders' | 'history'
    callbacks: {},
    prefsTimer: null,
    emailLookupTimer: null,
    tagCheckTimer: null,
    lastAarText: '',
  };

  function el(sel) {
    return document.querySelector(sel);
  }

  function setText(node, val) {
    if (node && node.textContent !== String(val)) {
      node.textContent = String(val);
    }
  }

  function loadStoredSession() {
    try {
      const raw = localStorage.getItem(SESSION_KEY);
      if (!raw) return null;
      const obj = JSON.parse(raw);
      return obj && typeof obj === 'object' ? obj : null;
    } catch {
      return null;
    }
  }

  function saveStoredSession(obj) {
    try {
      if (!obj) {
        localStorage.removeItem(SESSION_KEY);
      } else {
        localStorage.setItem(SESSION_KEY, JSON.stringify(obj));
      }
    } catch {}
  }

  async function probeEndpoint() {
    const candidates = ['/_recollect', '/_recall'];
    for (let i = 0; i < candidates.length; i++) {
      const base = candidates[i];
      try {
        const res = await fetch(base + '/status', { cache: 'no-store' });
        if (!res.ok) continue;
        const data = await res.json();
        if (data && (data.ok === true || typeof data.commit_version === 'number' || typeof data.schema_sha256 === 'string')) {
          state.endpointBase = base;
          state.mode = 'live';
          state.commitVersion = toNum(data.commit_version, 0);
          state.engineName = base === '/_recall' ? 'Cloudflare SQLite DO' : String(data.engine || 'SQLiteBackend');
          return true;
        }
      } catch {}
    }
    state.endpointBase = null;
    state.mode = 'local';
    state.engineName = 'Local Cache';
    return false;
  }

  async function rpc(kind, udfPath, args, kwargs) {
    if (state.mode === 'connecting') {
      await probeEndpoint();
    }
    if (state.mode === 'live' && state.endpointBase) {
      try {
        const res = await fetch(state.endpointBase + '/rpc', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            kind,
            udfPath,
            args: Array.isArray(args) ? args : [],
            kwargs: kwargs && typeof kwargs === 'object' ? kwargs : {},
          }),
        });
        const data = await res.json().catch(() => ({}));
        if (res.status === 501 || res.status === 503 || res.status === 404) {
          if (data.errorCode === 'not_implemented' || data.errorCode === 'no_bundle' || data.errorCode === 'not_found') {
            state.mode = 'local';
            state.engineName = 'Local Cache';
            renderSyncStatus();
            return execFallbackRpc(kind, udfPath, args, kwargs);
          }
        }
        if (!res.ok || data.ok === false) {
          throw {
            code: String(data.errorCode || 'rpc_error'),
            message: String(data.errorMessage || data.error || 'Request failed.'),
          };
        }
        if (typeof data.ts === 'number') {
          state.commitVersion = data.ts;
          renderSyncStatus();
        }
        return data;
      } catch (err) {
        if (err && err.code) throw err;
        state.mode = 'local';
        state.engineName = 'Local Cache';
        renderSyncStatus();
        return execFallbackRpc(kind, udfPath, args, kwargs);
      }
    }
    return execFallbackRpc(kind, udfPath, args, kwargs);
  }

  function connectSyncWs() {
    if (state.mode !== 'live' || !state.endpointBase || state.ws) return;
    try {
      const proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
      const ws = new WebSocket(proto + '//' + location.host + state.endpointBase + '/ws');
      state.ws = ws;
      ws.addEventListener('open', () => {
        try {
          ws.send(JSON.stringify({
            type: 'ModifyQuerySet',
            modifications: [
              { type: 'Add', queryId: 1, udfPath: 'list_leaderboard', args: [], kwargs: {} },
            ],
          }));
        } catch {}
      });
      ws.addEventListener('message', ev => {
        try {
          const msg = JSON.parse(ev.data);
          if (msg && msg.type === 'Transition' && Array.isArray(msg.modifications)) {
            if (typeof msg.endVersion === 'number') {
              state.commitVersion = msg.endVersion;
              renderSyncStatus();
            }
            for (let i = 0; i < msg.modifications.length; i++) {
              const mod = msg.modifications[i];
              if (mod.queryId === 1 && mod.type === 'QueryUpdated' && Array.isArray(mod.value)) {
                state.leaderboard = mod.value.map(normalizeProfile).filter(Boolean);
                renderLeaderboard();
              }
            }
          }
        } catch {}
      });
      ws.addEventListener('close', () => {
        state.ws = null;
      });
      ws.addEventListener('error', () => {
        try { ws.close(); } catch {}
      });
    } catch {}
  }

  function activeCallsign() {
    if (state.sessionMode === 'account' && state.profile) {
      return state.profile.gamertag;
    }
    if (state.sessionMode === 'guest' && state.guestTag) {
      return state.guestTag;
    }
    return 'OPERATOR';
  }

  function activeClanTag() {
    if (state.sessionMode === 'account' && state.profile) {
      return state.profile.clan_tag || 'TF141';
    }
    return 'GUEST';
  }

  function activeRank() {
    if (state.sessionMode === 'account' && state.profile) {
      return rankFromXp(state.profile.rank_xp);
    }
    return { level: 1, title: 'GUEST OPERATOR', xp: 0, pct: 0 };
  }

  function notifyHostProfileChanged(applySavedPrefs) {
    const cs = activeCallsign();
    try { localStorage.setItem('snap_callsign', cs); } catch {}
    if (typeof state.callbacks.onIdentity === 'function') {
      state.callbacks.onIdentity({
        mode: state.sessionMode,
        callsign: cs,
        clanTag: activeClanTag(),
        rank: activeRank(),
        profile: state.profile,
        applySavedPrefs: Boolean(applySavedPrefs),
      });
    }
  }

  function renderSyncStatus() {
    const pills = document.querySelectorAll('[data-rc-sync-pill]');
    const isLive = state.mode === 'live';
    const verTxt = state.commitVersion > 0 ? (' v' + state.commitVersion) : '';
    const label = isLive
      ? ('RECOLLECT SQLITE' + verTxt)
      : (state.mode === 'connecting' ? 'CONNECTING SQLITE...' : 'LOCAL BROWSER CACHE');
    for (let i = 0; i < pills.length; i++) {
      const p = pills[i];
      p.classList.toggle('is-live', isLive);
      p.classList.toggle('is-local', !isLive && state.mode !== 'connecting');
      const txt = p.querySelector('[data-rc-sync-txt]');
      if (txt) setText(txt, label);
    }
    const engNode = el('[data-rc-engine-meta]');
    if (engNode) {
      setText(engNode, isLive ? (state.endpointBase === '/_recall' ? 'SQLite DO' : 'SQLite WAL') : 'Local Cache');
    }
  }

  function renderTitleGate() {
    const returningBox = el('[data-rc-returning]');
    const authBox = el('[data-rc-auth-box]');
    const hasSession = state.sessionMode === 'account' || state.sessionMode === 'guest';
    const showReturning = hasSession && !state.authOpen;

    if (returningBox) returningBox.classList.toggle('is-hidden', !showReturning);
    if (authBox) authBox.classList.toggle('is-hidden', showReturning);

    if (showReturning) {
      const rk = activeRank();
      const tagStr = state.sessionMode === 'account' ? ('[' + activeClanTag() + '] ' + activeCallsign()) : activeCallsign();
      setText(el('[data-rc-ret-tag]'), tagStr);
      if (state.sessionMode === 'account' && state.profile) {
        const kd = formatKd(state.profile.kills, state.profile.deaths);
        setText(el('[data-rc-ret-sub]'), state.profile.email + '  •  LV ' + rk.level + '  •  ' + state.profile.kills + ' KILLS (' + kd + ' K/D)');
      } else {
        setText(el('[data-rc-ret-sub]'), 'Guest session  •  Progress is not saved to SQLite');
      }
    }

    const tabSign = el('[data-rc-tab="signin"]');
    const tabReg = el('[data-rc-tab="register"]');
    const formSign = el('[data-rc-form="signin"]');
    const formReg = el('[data-rc-form="register"]');
    if (tabSign) tabSign.classList.toggle('is-active', state.activeTab === 'signin');
    if (tabReg) tabReg.classList.toggle('is-active', state.activeTab === 'register');
    if (formSign) formSign.classList.toggle('is-hidden', state.activeTab !== 'signin');
    if (formReg) formReg.classList.toggle('is-hidden', state.activeTab !== 'register');
  }

  function renderProfileCard() {
    const rk = activeRank();
    const isAcct = state.sessionMode === 'account' && state.profile;
    const cs = activeCallsign();
    const clan = activeClanTag();

    setText(el('[data-rc-card-tag]'), isAcct ? ('[' + clan + '] ' + cs) : cs);
    setText(el('[data-rc-card-email]'), isAcct ? state.profile.email : 'GUEST SESSION (UNSAVED)');
    setText(el('[data-rc-card-rank]'), 'LV ' + rk.level + ' • ' + rk.title);
    setText(el('[data-rc-stat-kills]'), isAcct ? state.profile.kills : 0);
    setText(el('[data-rc-stat-kd]'), isAcct ? formatKd(state.profile.kills, state.profile.deaths) : '0.00');
    setText(el('[data-rc-stat-wins]'), isAcct ? state.profile.wins : 0);
    setText(el('[data-rc-stat-matches]'), isAcct ? state.profile.matches_played : 0);

    const xpFill = el('[data-rc-xp-fill]');
    if (xpFill) xpFill.style.width = rk.pct + '%';

    const upgradeBtn = el('[data-rc-act="upgrade-guest"]');
    const switchBtn = el('[data-rc-act="switch-account"]');
    if (upgradeBtn) upgradeBtn.classList.toggle('is-hidden', Boolean(isAcct));
    if (switchBtn) setText(switchBtn, isAcct ? 'SWITCH ACCOUNT' : 'SIGN IN');

    // Sync Lobby calling card too
    setText(el('[data-cc-tag]'), isAcct ? ('[' + clan + '] ' + cs) : cs);
    setText(el('[data-cc-rank]'), 'LV ' + rk.level + ' • ' + rk.title);

    // Keep AAR notice updated
    const aarNotice = el('[data-rc-aar-sync]');
    if (aarNotice) {
      if (state.lastAarText) {
        setText(aarNotice, state.lastAarText);
        aarNotice.classList.remove('is-hidden');
      } else {
        aarNotice.classList.add('is-hidden');
      }
    }
  }

  function renderLeaderboard() {
    const list = el('[data-rc-lb-rows]');
    if (!list) return;

    const btnL = el('[data-rc-lbtab="leaders"]');
    const btnH = el('[data-rc-lbtab="history"]');
    if (btnL) btnL.classList.toggle('is-active', state.lbTab === 'leaders');
    if (btnH) btnH.classList.toggle('is-active', state.lbTab === 'history');

    const frag = document.createDocumentFragment();
    if (state.lbTab === 'history') {
      if (state.sessionMode !== 'account' || !state.profile) {
        const empty = document.createElement('div');
        empty.className = 'rc-lb-empty';
        empty.textContent = 'Sign in or create a gamertag to log your match history in Recollect SQLite.';
        frag.appendChild(empty);
      } else if (!state.recentMatches.length) {
        const empty = document.createElement('div');
        empty.className = 'rc-lb-empty';
        empty.textContent = 'No completed matches recorded yet. Finish a match to write your first row.';
        frag.appendChild(empty);
      } else {
        for (let i = 0; i < state.recentMatches.length; i++) {
          const m = state.recentMatches[i];
          const row = document.createElement('div');
          row.className = 'rc-lb-row' + (m.won ? ' is-win' : '');
          const c1 = document.createElement('span');
          c1.className = 'rc-lb-rank';
          c1.textContent = m.won ? 'WIN' : 'END';
          const c2 = document.createElement('span');
          c2.className = 'rc-lb-name';
          c2.textContent = m.map_name + ' • ' + m.mode_name;
          const c3 = document.createElement('span');
          c3.className = 'rc-lb-stat';
          c3.textContent = m.kills + '/' + m.deaths;
          const c4 = document.createElement('span');
          c4.className = 'rc-lb-xp';
          c4.textContent = m.score + ' PT';
          row.append(c1, c2, c3, c4);
          frag.appendChild(row);
        }
      }
      list.replaceChildren(frag);
      return;
    }

    if (!state.leaderboard.length) {
      const empty = document.createElement('div');
      empty.className = 'rc-lb-empty';
      empty.textContent = 'No operators in SQLite yet. Create a gamertag to claim #1.';
      frag.appendChild(empty);
      list.replaceChildren(frag);
      return;
    }

    const selfId = state.profile ? state.profile.id : '';
    const count = Math.min(state.leaderboard.length, 8);
    for (let i = 0; i < count; i++) {
      const op = state.leaderboard[i];
      const rk = rankFromXp(op.rank_xp);
      const row = document.createElement('div');
      row.className = 'rc-lb-row' + (selfId && op.id === selfId ? ' is-self' : '');

      const c1 = document.createElement('span');
      c1.className = 'rc-lb-rank';
      c1.textContent = '#' + (i + 1);

      const c2 = document.createElement('span');
      c2.className = 'rc-lb-name';
      c2.textContent = '[' + op.clan_tag + '] ' + op.gamertag;

      const c3 = document.createElement('span');
      c3.className = 'rc-lb-stat';
      c3.textContent = op.kills + 'K • ' + formatKd(op.kills, op.deaths);

      const c4 = document.createElement('span');
      c4.className = 'rc-lb-xp';
      c4.textContent = 'LV ' + rk.level;

      row.append(c1, c2, c3, c4);
      frag.appendChild(row);
    }
    list.replaceChildren(frag);
  }

  function setAuthMessage(msg, kind) {
    const node = el('[data-rc-auth-msg]');
    if (!node) return;
    setText(node, msg || '');
    node.classList.toggle('is-hidden', !msg);
    node.classList.toggle('is-err', kind === 'err');
    node.classList.toggle('is-ok', kind === 'ok');
  }

  function setSignInPreview(profile, email) {
    const box = el('[data-rc-signin-preview]');
    if (!box) return;
    if (!profile) {
      box.classList.add('is-hidden');
      return;
    }
    const rk = rankFromXp(profile.rank_xp);
    setText(box, 'FOUND: [' + profile.clan_tag + '] ' + profile.gamertag + '  •  LV ' + rk.level + '  •  ' + profile.kills + ' KILLS (' + formatKd(profile.kills, profile.deaths) + ' K/D)');
    box.classList.remove('is-hidden');
  }

  function setTagHint(msg, kind) {
    const node = el('[data-rc-tag-hint]');
    if (!node) return;
    setText(node, msg || '');
    node.classList.toggle('is-ok', kind === 'ok');
    node.classList.toggle('is-err', kind === 'err');
  }

  async function refreshLeaderboard() {
    try {
      const res = await rpc('query', 'list_leaderboard', [], {});
      if (Array.isArray(res.result)) {
        state.leaderboard = res.result.map(normalizeProfile).filter(Boolean);
        renderLeaderboard();
      }
    } catch {}
  }

  async function refreshRecentMatches() {
    if (state.sessionMode !== 'account' || !state.profile) {
      state.recentMatches = [];
      renderLeaderboard();
      return;
    }
    try {
      const res = await rpc('query', 'list_recent_matches', [state.profile.id], {});
      if (Array.isArray(res.result)) {
        state.recentMatches = res.result.map(normalizeMatch).filter(Boolean);
        renderLeaderboard();
      }
    } catch {}
  }

  function applySignedInProfile(rawProfile, enterMain) {
    const prof = normalizeProfile(rawProfile);
    if (!prof) return;
    state.sessionMode = 'account';
    state.profile = prof;
    state.authOpen = false;
    saveStoredSession({
      mode: 'account',
      id: prof.id,
      email: prof.email,
      gamertag: prof.gamertag,
      clan_tag: prof.clan_tag,
    });
    renderTitleGate();
    renderProfileCard();
    notifyHostProfileChanged(true);
    refreshLeaderboard();
    refreshRecentMatches();
    if (enterMain && typeof state.callbacks.onEnterMain === 'function') {
      state.callbacks.onEnterMain();
    }
  }

  function enterAsGuest(enterMain) {
    const existing = loadStoredSession();
    const tag = (existing && existing.mode === 'guest' && existing.gamertag) ? existing.gamertag : makeGuestTag();
    state.sessionMode = 'guest';
    state.profile = null;
    state.guestTag = tag;
    state.authOpen = false;
    saveStoredSession({ mode: 'guest', gamertag: tag });
    renderTitleGate();
    renderProfileCard();
    notifyHostProfileChanged(false);
    refreshLeaderboard();
    if (enterMain && typeof state.callbacks.onEnterMain === 'function') {
      state.callbacks.onEnterMain();
    }
  }

  function openAccountGate(preferredTab) {
    state.authOpen = true;
    if (preferredTab) state.activeTab = preferredTab;
    setAuthMessage('', '');
    renderTitleGate();
    if (typeof state.callbacks.onShowTitle === 'function') {
      state.callbacks.onShowTitle();
    }
    setTimeout(() => {
      const target = state.activeTab === 'register' ? el('[data-rc-reg-email]') : el('[data-rc-signin-email]');
      if (target) target.focus();
    }, 30);
  }

  function signOut() {
    state.sessionMode = 'none';
    state.profile = null;
    state.guestTag = '';
    state.recentMatches = [];
    state.authOpen = true;
    state.activeTab = 'signin';
    saveStoredSession(null);
    setSignInPreview(null);
    setAuthMessage('Signed out. Sign in with another email, create a gamertag, or continue as guest.', 'ok');
    renderTitleGate();
    renderProfileCard();
    renderLeaderboard();
    if (typeof state.callbacks.onShowTitle === 'function') {
      state.callbacks.onShowTitle();
    }
  }

  async function handleSignInSubmit(ev) {
    ev.preventDefault();
    const emailIn = el('[data-rc-signin-email]');
    const email = sanitizeEmail(emailIn ? emailIn.value : '');
    if (!isValidEmail(email)) {
      setAuthMessage('Enter a valid email address to sign in.', 'err');
      if (emailIn) emailIn.focus();
      return;
    }
    setAuthMessage('Checking Recollect SQLite...', '');
    try {
      const res = await rpc('mutation', 'sign_in_operator', [email], {});
      setAuthMessage('', '');
      applySignedInProfile(res.result, true);
    } catch (err) {
      if (err && err.code === 'not_found') {
        // Smooth handoff to Create Gamertag with email pre-filled
        state.activeTab = 'register';
        renderTitleGate();
        const regEmail = el('[data-rc-reg-email]');
        const regTag = el('[data-rc-reg-tag]');
        if (regEmail) regEmail.value = email;
        setAuthMessage('No account for ' + email + ' yet. Pick a gamertag below to register.', '');
        if (regTag) regTag.focus();
        return;
      }
      setAuthMessage((err && err.message) || 'Sign in failed.', 'err');
    }
  }

  async function handleRegisterSubmit(ev) {
    ev.preventDefault();
    const emailIn = el('[data-rc-reg-email]');
    const tagIn = el('[data-rc-reg-tag]');
    const clanIn = el('[data-rc-reg-clan]');
    const email = sanitizeEmail(emailIn ? emailIn.value : '');
    const gt = sanitizeGamertag(tagIn ? tagIn.value : '');
    const clan = sanitizeClan(clanIn ? clanIn.value : 'TF141');

    if (!isValidEmail(email)) {
      setAuthMessage('Enter a valid email address.', 'err');
      if (emailIn) emailIn.focus();
      return;
    }
    if (gt.length < 2) {
      setAuthMessage('Gamertag must be 2 to 16 letters, numbers, _ or -.', 'err');
      if (tagIn) tagIn.focus();
      return;
    }
    setAuthMessage('Creating operator in Recollect SQLite...', '');
    try {
      const res = await rpc('mutation', 'register_operator', [email, gt], { clan_tag: clan });
      setAuthMessage('', '');
      applySignedInProfile(res.result, true);
    } catch (err) {
      if (err && err.code === 'email_taken') {
        state.activeTab = 'signin';
        renderTitleGate();
        const sIn = el('[data-rc-signin-email]');
        if (sIn) sIn.value = email;
        setAuthMessage('That email already has an operator. Click Sign In to resume.', 'err');
        return;
      }
      setAuthMessage((err && err.message) || 'Registration failed.', 'err');
    }
  }

  function wireDomEvents() {
    const signForm = el('[data-rc-form="signin"]');
    const regForm = el('[data-rc-form="register"]');
    if (signForm) signForm.addEventListener('submit', handleSignInSubmit);
    if (regForm) regForm.addEventListener('submit', handleRegisterSubmit);

    const signEmail = el('[data-rc-signin-email]');
    if (signEmail) {
      const lookup = () => {
        clearTimeout(state.emailLookupTimer);
        const val = sanitizeEmail(signEmail.value);
        if (!isValidEmail(val)) {
          setSignInPreview(null);
          return;
        }
        state.emailLookupTimer = setTimeout(async () => {
          try {
            const res = await rpc('query', 'lookup_operator_by_email', [val], {});
            const found = Array.isArray(res.result) && res.result.length ? normalizeProfile(res.result[0]) : null;
            setSignInPreview(found, val);
          } catch {
            setSignInPreview(null);
          }
        }, 220);
      };
      signEmail.addEventListener('input', lookup);
      signEmail.addEventListener('change', lookup);
    }

    const regTag = el('[data-rc-reg-tag]');
    if (regTag) {
      regTag.addEventListener('input', () => {
        clearTimeout(state.tagCheckTimer);
        const clean = sanitizeGamertag(regTag.value);
        if (!clean) {
          setTagHint('2 to 16 chars (A-Z, 0-9, _ -)', '');
          return;
        }
        if (clean.length < 2) {
          setTagHint('Too short (min 2 chars)', 'err');
          return;
        }
        if (clean.startsWith('GUEST-')) {
          setTagHint('GUEST- prefix is reserved', 'err');
          return;
        }
        state.tagCheckTimer = setTimeout(async () => {
          try {
            const res = await rpc('query', 'check_gamertag', [clean], {});
            const taken = Array.isArray(res.result) && res.result.length > 0;
            setTagHint(taken ? (clean + ' is taken') : (clean + ' is available'), taken ? 'err' : 'ok');
          } catch {
            setTagHint('Ready', 'ok');
          }
        }, 200);
      });
    }

    document.addEventListener('click', ev => {
      const tab = ev.target && ev.target.closest ? ev.target.closest('[data-rc-tab]') : null;
      if (tab) {
        ev.stopPropagation();
        state.activeTab = tab.getAttribute('data-rc-tab') || 'signin';
        setAuthMessage('', '');
        renderTitleGate();
        return;
      }

      const lbt = ev.target && ev.target.closest ? ev.target.closest('[data-rc-lbtab]') : null;
      if (lbt) {
        ev.stopPropagation();
        state.lbTab = lbt.getAttribute('data-rc-lbtab') || 'leaders';
        renderLeaderboard();
        return;
      }

      const act = ev.target && ev.target.closest ? ev.target.closest('[data-rc-act]') : null;
      if (!act) return;
      ev.stopPropagation();
      const name = act.getAttribute('data-rc-act');
      if (name === 'continue-guest') {
        enterAsGuest(true);
      } else if (name === 'enter-arena') {
        if (typeof state.callbacks.onEnterMain === 'function') {
          state.callbacks.onEnterMain();
        }
      } else if (name === 'switch-account') {
        if (state.sessionMode === 'account') {
          signOut();
        } else {
          openAccountGate('signin');
        }
      } else if (name === 'upgrade-guest') {
        openAccountGate('register');
      } else if (name === 'refresh-lb') {
        refreshLeaderboard();
        refreshRecentMatches();
      }
    });
  }

  function savePrefs(loadoutArr, optsArr) {
    if (state.sessionMode !== 'account' || !state.profile) return;
    clearTimeout(state.prefsTimer);
    const oid = state.profile.id;
    const lJson = JSON.stringify(loadoutArr || [0, 0, 0, 0, 0]);
    const oJson = JSON.stringify(optsArr || [2, 0, 0, 1, 8, 0]);
    state.prefsTimer = setTimeout(async () => {
      try {
        const res = await rpc('mutation', 'save_operator_prefs', [oid, lJson, oJson], {});
        if (res && res.result) {
          state.profile = normalizeProfile(res.result);
        }
      } catch {}
    }, 450);
  }

  async function recordMatch(info) {
    if (state.sessionMode !== 'account' || !state.profile) {
      state.lastAarText = 'GUEST SESSION  •  SIGN IN TO SAVE MATCH STATS & XP TO RECOLLECT SQLITE';
      renderProfileCard();
      return null;
    }
    const prevXp = state.profile.rank_xp;
    try {
      const res = await rpc('mutation', 'record_match_result', [
        state.profile.id,
        String(info.mapName || 'CONCOURSE'),
        String(info.modeName || 'FREE-FOR-ALL'),
        Math.max(0, Math.round(toNum(info.kills, 0))),
        Math.max(0, Math.round(toNum(info.deaths, 0))),
        Math.max(0, Math.round(toNum(info.score, 0))),
        Boolean(info.won),
        Math.max(0, Math.round(toNum(info.bestStreak, 0))),
      ], {});
      if (res && res.result) {
        state.profile = normalizeProfile(res.result);
        const xpDelta = Math.max(0, state.profile.rank_xp - prevXp);
        const rk = rankFromXp(state.profile.rank_xp);
        const dst = state.mode === 'live' ? 'RECOLLECT SQLITE' : 'LOCAL PROFILE';
        state.lastAarText = '+' + xpDelta + ' XP SAVED TO ' + dst + '  •  LV ' + rk.level + ' (' + state.profile.kills + ' CAREER KILLS)';
        renderProfileCard();
        notifyHostProfileChanged(false);
        refreshLeaderboard();
        refreshRecentMatches();
        return state.profile;
      }
    } catch {
      state.lastAarText = 'UNABLE TO SYNC MATCH RESULT';
      renderProfileCard();
    }
    return null;
  }

  async function init(callbacks) {
    state.callbacks = callbacks || {};
    wireDomEvents();
    renderSyncStatus();

    const stored = loadStoredSession();
    await probeEndpoint();
    renderSyncStatus();
    connectSyncWs();

    if (stored && stored.mode === 'account' && (stored.id || stored.email)) {
      try {
        let found = null;
        if (stored.id) {
          const r1 = await rpc('query', 'get_operator_profile', [stored.id], {});
          if (Array.isArray(r1.result) && r1.result.length) found = r1.result[0];
        }
        if (!found && stored.email) {
          const r2 = await rpc('query', 'lookup_operator_by_email', [stored.email], {});
          if (Array.isArray(r2.result) && r2.result.length) found = r2.result[0];
        }
        if (found) {
          applySignedInProfile(found, false);
          return;
        }
      } catch {}
      // Stored session email no longer exists (e.g. fresh DB): prefill sign-in input
      const sIn = el('[data-rc-signin-email]');
      if (sIn && stored.email) sIn.value = stored.email;
    } else if (stored && stored.mode === 'guest' && stored.gamertag) {
      state.sessionMode = 'guest';
      state.guestTag = stored.gamertag;
      state.authOpen = false;
      notifyHostProfileChanged(false);
    }

    renderTitleGate();
    renderProfileCard();
    refreshLeaderboard();
  }

  window.SnapRecollect = {
    init,
    savePrefs,
    recordMatch,
    signOut,
    openAccountGate,
    refreshLeaderboard,
    getState: () => ({
      mode: state.mode,
      sessionMode: state.sessionMode,
      callsign: activeCallsign(),
      clanTag: activeClanTag(),
      profile: state.profile,
      commitVersion: state.commitVersion,
      leaderboardCount: state.leaderboard.length,
    }),
  };
})();

# PlayArena.jl - Authentic 2009 Xbox 360 MW2-feel UI/UX flow + WebGPU 3D viewport & HUD

function _mw2_item(action::String, label::String; active::Bool=false, badge::String="A")
    Button(
        :type => "button",
        :class => active ? "mw2-item is-active" : "mw2-item",
        Symbol("data-act") => action,
        Span(:class => "mi-txt", label),
        Span(:class => "mi-chev", "▸"),
        Span(:class => "mi-badge", badge),
    )
end

@island function PlayArena()
    ready, set_ready = create_signal(Int32(3))

    Div(
        :class => "snap-stage",
        Symbol("data-snap-arena") => "1",
        Symbol("data-snap-build") => "m6-hyperreal-v1",

        # Full-viewport WebGPU / WebGL2 3D Arena Canvas
        Canvas(
            :class => "snap-canvas",
            Symbol("data-snap-canvas") => "1",
        ),

        # Iconic 2009 smoky charcoal + warm golden-amber bottom-left menu backdrop
        Div(:class => "mw2-backdrop", Symbol("data-mw2-backdrop") => "1"),

        # Subtle top-right Xbox 360 version & engine status (matches 1.0.557.0 placement!)
        Div(
            :class => "mw2-version-bar",
            Span(:class => "ver-perf", Symbol("data-snap-perf") => "1", "120 FPS"),
            Span(:class => "sr-only", Symbol("data-snap-backend") => "1", "WebGPU HDR • WasmGC"),
        ),

        # =====================================================================
        # SCREEN 0: TITLE SCREEN (PRESS START)
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-title-screen",
            Symbol("data-screen") => "TITLE",
            Div(
                :class => "title-center",
                                Div(
                    :class => "snap-brand-lockup is-large",
                    RawHtml("""<svg class="snap-svg-mark" viewBox="0 0 100 100" fill="none" aria-hidden="true"><g transform="translate(-3 0)"><rect x="18" y="15" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="28" y="25" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="38" y="35" width="50" height="50" rx="9" fill="#9a8fcf" stroke="#1c1814" stroke-width="5"/><circle cx="63" cy="60" r="9" fill="#FBF8F1"/></g></svg>"""),
                    RawHtml("""<span class="snap-wordmark" aria-label="play.snapshot"><span class="wm-play">play<span class="wm-dot">.</span></span><span class="wm-snap">snap</span><span class="wm-shot">sh<svg class="wm-reticle" viewBox="0 0 28 28" fill="none" aria-hidden="true"><circle cx="14" cy="14" r="8.2" stroke="currentColor" stroke-width="2.6"/><line x1="14" y1="1.5" x2="14" y2="6.2" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/><line x1="14" y1="21.8" x2="14" y2="26.5" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/><line x1="1.5" y1="14" x2="6.2" y2="14" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/><line x1="21.8" y1="14" x2="26.5" y2="14" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/><circle cx="14" cy="14" r="2.2" fill="#cf9f56"/></svg>t</span></span>"""),
                ),
                Div(:class => "press-start", "PRESS START  /  CLICK TO ENTER"),
            ),
            Div(:class => "mw2-esrb", "Pure-Julia WasmGC + WebGPU • play.snapshot.show"),
        ),

        # =====================================================================
        # SCREEN 1: XBOX 360 MULTIPLAYER MAIN MENU
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-main-screen is-hidden",
            Symbol("data-screen") => "MAIN",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-menu-spacer"),
                Div(
                    :class => "mw2-menu-list",
                    _mw2_item("play-online", "PLAY ONLINE"; active=true),
                    _mw2_item("private-match", "PRIVATE MATCH"),
                    _mw2_item("main-cac", "CREATE A CLASS"),
                    Div(:class => "mw2-hr"),
                    _mw2_item("main-options", "OPTIONS"),
                    _mw2_item("back-title", "MAIN MENU"),
                ),
                Div(:class => "mw2-esrb-left", "Pure-Julia WasmGC • WebGPU HDR • 120 FPS"),
            ),
            Div(
                :class => "mw2-main-right",
                Div(
                    :class => "snap-brand-lockup",
                    RawHtml("""<svg class="snap-svg-mark" viewBox="0 0 100 100" fill="none" aria-hidden="true"><g transform="translate(-3 0)"><rect x="18" y="15" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="28" y="25" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="38" y="35" width="50" height="50" rx="9" fill="#9a8fcf" stroke="#1c1814" stroke-width="5"/><circle cx="63" cy="60" r="9" fill="#FBF8F1"/></g></svg>"""),
                    RawHtml("""<span class="snap-wordmark" aria-label="play.snapshot"><span class="wm-play">play<span class="wm-dot">.</span></span><span class="wm-snap">snap</span><span class="wm-shot">sh<svg class="wm-reticle" viewBox="0 0 28 28" fill="none" aria-hidden="true"><circle cx="14" cy="14" r="8.2" stroke="currentColor" stroke-width="2.6"/><line x1="14" y1="1.5" x2="14" y2="6.2" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/><line x1="14" y1="21.8" x2="14" y2="26.5" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/><line x1="1.5" y1="14" x2="6.2" y2="14" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/><line x1="21.8" y1="14" x2="26.5" y2="14" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/><circle cx="14" cy="14" r="2.2" fill="#cf9f56"/></svg>t</span></span>"""),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 2: XBOX 360 PRE-GAME MULTIPLAYER LOBBY
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-lobby-screen is-hidden",
            Symbol("data-screen") => "LOBBY",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", Symbol("data-lobby-title") => "1", "FREE-FOR-ALL"),
                Div(:class => "mw2-lobby-status", Symbol("data-lobby-countdown") => "1", "MATCH STARTING IN 0:10"),
                Div(
                    :class => "mw2-menu-list is-compact",
                    _mw2_item("lobby-start", "START MATCH"; active=true),
                    _mw2_item("lobby-cac", "CREATE A CLASS"),
                    _mw2_item("lobby-vote", "VOTE TO SKIP"),
                    Div(:class => "mw2-hr"),
                    _mw2_item("lobby-options", "OPTIONS"),
                    _mw2_item("lobby-leave", "LEAVE LOBBY"),
                ),
                Div(
                    :class => "mw2-map-card",
                    Div(:class => "map-thumb",
                        Div(:class => "map-grid-lines"),
                        Div(:class => "map-badge", "DESERT OIL YARD"),
                    ),
                    Div(
                        :class => "map-caption",
                        Span(:class => "map-name", "OIL YARD"),
                        Span(:class => "map-mode", "FREE-FOR-ALL"),
                    ),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(:type => "button", :class => "mw2-back-btn", Symbol("data-act") => "lobby-leave",
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),
            Div(
                :class => "mw2-lobby-right",
                Div(
                    :class => "roster-header",
                    Span("7 PLAYERS (8 MAX)"),
                    Span(:class => "rh-sub", "1 player(s) in OPERATOR's party."),
                ),
                Div(:class => "roster-list", Symbol("data-lobby-roster") => "1"),
                Div(
                    :class => "calling-card",
                    Div(:class => "cc-emblem", "★"),
                    Div(
                        :class => "cc-body",
                        Div(:class => "cc-title", Symbol("data-cc-title") => "1", "JOINED THE CLUB"),
                        Div(:class => "cc-meta",
                            Span(:class => "cc-tag", Symbol("data-cc-tag") => "1", "[SNAP] OPERATOR"),
                            Span(:class => "cc-rank", Symbol("data-cc-rank") => "1", "LV 70 • PRESTIGE 10"),
                        ),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 3: XBOX 360 CREATE A CLASS (FROSTED BAND + 5 MINT STAT BARS)
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-cac-screen is-hidden",
            Symbol("data-screen") => "CLASS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "CREATE A CLASS"),
                Div(:class => "mw2-sub-bar", "PRIMARY WEAPON"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-weapon") => "0", Span("M4 CARBINE"), Span(:class => "mi-slash", "//")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-weapon") => "1", Span("INTERCEPTOR"), Span(:class => "mi-slash", "//")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-weapon") => "2", Span("UMP-45"), Span(:class => "mi-slash", "//")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 1"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-p1") => "0", Span("SLEIGHT OF HAND PRO"), Span(:class => "mi-slash", "//")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-p1") => "1", Span("MARATHON"), Span(:class => "mi-slash", "//")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 2"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-p2") => "0", Span("STOPPING POWER"), Span(:class => "mi-slash", "//")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-p2") => "1", Span("LIGHTWEIGHT"), Span(:class => "mi-slash", "//")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 3"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-p3") => "0", Span("STEADY AIM"), Span(:class => "mi-slash", "//")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-p3") => "1", Span("NINJA"), Span(:class => "mi-slash", "//")),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(:type => "button", :class => "mw2-back-btn", Symbol("data-act") => "cac-back",
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),

            # Iconic full-width frosted slate inspection band (matches xbox360_primary_weapons.jpg!)
            Div(
                :class => "mw2-cac-right",
                Div(:class => "cac-party-note", "CUSTOM CLASS 1 • IW4 EXACT STATS"),
                Div(
                    :class => "mw2-frosted-band",
                    Div(
                        :class => "band-left",
                        Div(:class => "band-wname", Symbol("data-cac-weap-name") => "1", "M4 CARBINE"),
                        Div(:class => "band-wcls", Symbol("data-cac-weap-cls") => "1", "ASSAULT RIFLE"),
                        P(:class => "band-wdesc", Symbol("data-cac-weap-desc") => "1", "Fully automatic, all purpose carbine."),
                    ),
                    Div(
                        :class => "band-stats",
                        Div(:class => "stat-row", Span("Accuracy"), Div(:class => "stat-track", Div(:class => "stat-fill", Symbol("data-stat-acc") => "1"))),
                        Div(:class => "stat-row", Span("Damage"),   Div(:class => "stat-track", Div(:class => "stat-fill", Symbol("data-stat-dmg") => "1"))),
                        Div(:class => "stat-row", Span("Range"),    Div(:class => "stat-track", Div(:class => "stat-fill", Symbol("data-stat-rng") => "1"))),
                        Div(:class => "stat-row", Span("Fire Rate"),Div(:class => "stat-track", Div(:class => "stat-fill", Symbol("data-stat-rof") => "1"))),
                        Div(:class => "stat-row", Span("Mobility"), Div(:class => "stat-track", Div(:class => "stat-fill", Symbol("data-stat-mob") => "1"))),
                    ),
                ),
                Div(
                    :class => "cac-perk-summary",
                    Div(:class => "perk-card p1",
                        Div(:class => "pk-icon", "P1"),
                        Div(Div(:class => "pk-name", Symbol("data-cac-p1-name") => "1", "SLEIGHT OF HAND PRO"), Div(:class => "pk-desc", Symbol("data-cac-p1-desc") => "1", "2x faster reload & ADS.")),
                    ),
                    Div(:class => "perk-card p2",
                        Div(:class => "pk-icon", "P2"),
                        Div(Div(:class => "pk-name", Symbol("data-cac-p2-name") => "1", "STOPPING POWER"), Div(:class => "pk-desc", Symbol("data-cac-p2-desc") => "1", "1.4x bullet damage.")),
                    ),
                    Div(:class => "perk-card p3",
                        Div(:class => "pk-icon", "P3"),
                        Div(Div(:class => "pk-name", Symbol("data-cac-p3-name") => "1", "STEADY AIM"), Div(:class => "pk-desc", Symbol("data-cac-p3-desc") => "1", "Tighter hip-fire accuracy.")),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 4: OPTIONS (STRICTLY MW2 XBOX 360 OPTIONS ONLY — NO EXTRAS)
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-opt-screen is-hidden",
            Symbol("data-screen") => "OPTIONS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "OPTIONS"),
                Div(
                    :class => "opt-list",
                    Button(:type => "button", :class => "opt-row", Symbol("data-opt") => "sens",
                        Span(:class => "opt-k", "LOOK SENSITIVITY"), Span(:class => "opt-v", Symbol("data-opt-sens-val") => "1", "2 (Medium)")),
                    Button(:type => "button", :class => "opt-row", Symbol("data-opt") => "layout",
                        Span(:class => "opt-k", "BUTTON LAYOUT"), Span(:class => "opt-v", Symbol("data-opt-layout-val") => "1", "DEFAULT")),
                    Button(:type => "button", :class => "opt-row", Symbol("data-opt") => "invert",
                        Span(:class => "opt-k", "LOOK INVERSION"), Span(:class => "opt-v", Symbol("data-opt-invert-val") => "1", "DISABLED")),
                    Button(:type => "button", :class => "opt-row", Symbol("data-opt") => "vib",
                        Span(:class => "opt-k", "CONTROLLER VIBRATION"), Span(:class => "opt-v", Symbol("data-opt-vib-val") => "1", "ENABLED")),
                    Button(:type => "button", :class => "opt-row", Symbol("data-opt") => "vol",
                        Span(:class => "opt-k", "SOUND VOLUME"), Span(:class => "opt-v", Symbol("data-opt-vol-val") => "1", "100%")),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(:type => "button", :class => "mw2-back-btn", Symbol("data-act") => "opt-back",
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),
            Div(
                :class => "mw2-opt-right",
                Div(:class => "mw2-frosted-band is-compact",
                    Div(:class => "opt-note-title", "XBOX 360 / IW4 DEFAULT CONFIGURATION"),
                    P(:class => "opt-note-body", "FOV is locked to literal IW4 default (cg_fov 65, Hor+ 16:9). Gravity 800 u/s², Jump 39 u, Walk 190 u/s, Sprint 285 u/s, Eye Heights 60/40/11 u (Stand/Crouch/Prone). Click any option to cycle."),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 5: IN-MATCH CHOOSE CLASS (ON SPAWN)
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-choose-screen is-hidden",
            Symbol("data-screen") => "CHOOSE_CLASS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "CHOOSE CLASS"),
                Div(:class => "mw2-sub-bar", "OIL YARD • FREE-FOR-ALL"),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-spawn-class") => "custom",
                        Span(:class => "mi-txt", "CUSTOM CLASS 1"), Span(:class => "mi-chev", "▸"), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "assault",
                        Span(:class => "mi-txt", "FIRST RECON (M4)"), Span(:class => "mi-chev", "▸"), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "sniper",
                        Span(:class => "mi-txt", "OVERWATCH (SNIPER)"), Span(:class => "mi-chev", "▸"), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "smg",
                        Span(:class => "mi-txt", "BREACHER (UMP-45)"), Span(:class => "mi-chev", "▸"), Span(:class => "mi-badge", "A")),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(:type => "button", :class => "mw2-back-btn", Symbol("data-act") => "choose-back",
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 6: AUTHENTIC XBOX 360 MW2 IN-GAME HUD
        # =====================================================================
        Div(
            :class => "snap-hud is-hidden",
            Symbol("data-snap-hud") => "1",

            # Authentic MW2 blood splatter edge damage overlay
            Div(:class => "hud-vignette", Symbol("data-snap-vignette") => "1"),

            # Sniper scope overlay (full ADS)
            Div(
                :class => "hud-scope",
                Symbol("data-snap-scope") => "1",
                Div(:class => "scope-ring"),
                Div(:class => "scope-h"),
                Div(:class => "scope-v"),
                Div(:class => "scope-dot"),
                Div(:class => "scope-breath", "HOLD [SHIFT] / [L3] TO STEADY"),
            ),

            # Classic thin white black-outlined IW4 4-tick crosshair
            Div(
                :class => "hud-crosshair",
                Symbol("data-snap-crosshair") => "1",
                Span(:class => "xh-t"), Span(:class => "xh-b"),
                Span(:class => "xh-l"), Span(:class => "xh-r"),
            ),

            # Iconic X Hitmarker
            Div(
                :class => "hud-hitmarker",
                Symbol("data-snap-hitmarker") => "1",
                Span(:class => "hm-1"), Span(:class => "hm-2"),
                Span(:class => "hm-3"), Span(:class => "hm-4"),
            ),

            # Bold yellow MW2 +50 / +100 popup & top-center Medal Banner
            Div(:class => "hud-medal", Symbol("data-snap-medal") => "1", "FIRST BLOOD +100"),
            Div(:class => "hud-popup", Symbol("data-snap-popup") => "1", "+50"),
            Div(:class => "hud-respawn", Symbol("data-snap-respawn") => "1", "KILLED IN ACTION"),

            # TOP-LEFT: Translucent Frosted MW2 Minimap
            Div(
                :class => "mw2-radar-wrap",
                Canvas(:class => "mw2-radar", :width => "156", :height => "156", Symbol("data-snap-radar") => "1"),
            ),

            # BOTTOM-LEFT: Killfeed + Authentic MW2 Crest/Timer + Slanted Green/Red Score Bars
            Div(
                :class => "mw2-bl-hud",
                Div(:class => "hud-killfeed", Symbol("data-snap-killfeed") => "1"),
                Div(:class => "mw2-status is-tie", Symbol("data-hud-status") => "1", "TIED"),
                Div(
                    :class => "mw2-score-cluster",
                    Div(
                        :class => "mw2-crest",
                        Span(:class => "crest-ico", "★"),
                        Span(:class => "crest-timer", Symbol("data-hud-timer") => "1", "10:00"),
                    ),
                    Div(
                        :class => "mw2-bars",
                        Div(:class => "mw2-bar-row",
                            Span(:class => "bar-chev", "▸"),
                            Span(:class => "bar-num", Symbol("data-hud-my-k") => "1", "0"),
                            Div(:class => "bar-track", Div(:class => "bar-fill is-my", Symbol("data-hud-my-bar") => "1")),
                        ),
                        Div(:class => "mw2-bar-row",
                            Span(:class => "bar-chev is-empty", " "),
                            Span(:class => "bar-num", Symbol("data-hud-en-k") => "1", "0"),
                            Div(:class => "bar-track", Div(:class => "bar-fill is-en", Symbol("data-hud-en-bar") => "1")),
                        ),
                    ),
                ),
            ),

            # BOTTOM-RIGHT: Authentic MW2 Magazine Bullet Ticks + Reserve + D-Pad Killstreak Ring
            Div(
                :class => "mw2-br-hud",
                Div(
                    :class => "mw2-streak-stack",
                    Div(:class => "streak-pill", Symbol("data-snap-uav-pill") => "1", "3 • UAV"),
                    Div(:class => "streak-pill", Symbol("data-snap-strike-pill") => "1", "5 • STRIKE"),
                ),
                Div(:class => "reload-bar", Symbol("data-snap-reload-bar") => "1", Div(:class => "reload-fill", Symbol("data-snap-reload-fill") => "1")),
                Div(
                    :class => "mw2-ammo-cluster",
                    Div(
                        :class => "mw2-ammo-left",
                        Div(:class => "mw2-ammo-top",
                            Div(:class => "ammo-ticks", Symbol("data-ammo-ticks") => "1"),
                            Span(:class => "mw2-res-num", Symbol("data-snap-res") => "1", "60"),
                        ),
                        Div(:class => "mw2-ammo-sub",
                            Span(:class => "mw2-weap-lbl", Symbol("data-snap-weap-name") => "1", "M4 CARBINE"),
                            Span(:class => "mw2-stance-lbl", Symbol("data-hud-stance") => "1", "STAND"),
                        ),
                    ),
                    Div(:class => "mw2-dpad-ring", Span(:class => "dpad-cross", "+")),
                ),
            ),

            # TAB / BACK Scoreboard
            Div(
                :class => "hud-scoreboard",
                Symbol("data-snap-scoreboard") => "1",
                Div(:class => "sb-title", "FREE-FOR-ALL  //  OIL YARD  (SCORE LIMIT 30)"),
                Table(
                    :class => "sb-table",
                    Thead(Tr(Th("PLAYER"), Th("SCORE"), Th("KILLS"), Th("DEATHS"))),
                    Tbody(Symbol("data-snap-sb-body") => "1"),
                ),
            ),
        ),

        # PAUSE MENU (authentic Xbox 360 left-column pause!)
        Div(
            :class => "mw2-screen snap-pause is-hidden",
            Symbol("data-snap-pause") => "1",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "PAUSED"),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-snap-resume") => "1",
                        Span(:class => "mi-txt", "RESUME GAME"), Span(:class => "mi-chev", "▸"), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-snap-change-class") => "1",
                        Span(:class => "mi-txt", "CHOOSE CLASS"), Span(:class => "mi-chev", "▸"), Span(:class => "mi-badge", "A")),
                    Div(:class => "mw2-hr"),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-snap-menu") => "1",
                        Span(:class => "mi-txt", "END GAME"), Span(:class => "mi-chev", "▸"), Span(:class => "mi-badge", "A")),
                ),
            ),
        ),

        # VICTORY SCREEN
        Div(
            :class => "mw2-screen snap-victory is-hidden",
            Symbol("data-screen") => "VICTORY",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "VICTORY"),
                Div(:class => "mw2-sub-bar", "FREE-FOR-ALL • OIL YARD"),
                P(:class => "victory-stats", Symbol("data-snap-victory-stats") => "1", "30 KILLS"),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-snap-redeploy") => "1",
                        Span(:class => "mi-txt", "RETURN TO LOBBY"), Span(:class => "mi-chev", "▸"), Span(:class => "mi-badge", "A")),
                ),
            ),
        ),

        Span(:class => "sr-only", ready),
    )
end

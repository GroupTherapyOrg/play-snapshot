# PlayArena.jl - Minimalist snapshot.show x 2009 Arena UI/UX flow + WebGPU 3D viewport & HUD

const _SVG_CHEV_RIGHT = """<svg class="ico-chev" viewBox="0 0 12 12" fill="none" aria-hidden="true"><path d="M3.5 2L8.5 6L3.5 10" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>"""

const _SVG_PRESTIGE_CREST = """<svg class="ico-crest" viewBox="0 0 28 28" fill="none" aria-hidden="true"><polygon points="14,2.5 17.3,9.6 25,10.6 19.3,15.9 20.8,23.5 14,19.7 7.2,23.5 8.7,15.9 3,10.6 10.7,9.6" stroke="currentColor" stroke-width="1.6" fill="currentColor" fill-opacity="0.22" stroke-linejoin="round"/><circle cx="14" cy="14" r="2.3" fill="currentColor"/></svg>"""

const _SVG_DPAD_CROSS = """<svg class="ico-dpad" viewBox="0 0 28 28" fill="none" aria-hidden="true"><path d="M11 4H17V11H24V17H17V24H11V17H4V11H11V4Z" stroke="currentColor" stroke-width="1.6" fill="currentColor" fill-opacity="0.14" stroke-linejoin="round"/><circle cx="14" cy="14" r="1.8" fill="currentColor" fill-opacity="0.65"/></svg>"""

const _SVG_PERK_1 = """<svg class="ico-perk" viewBox="0 0 20 20" fill="none" aria-hidden="true"><path d="M11.5 2.5L4.5 11H10L8.5 17.5L15.5 9H10L11.5 2.5Z" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round" fill="currentColor" fill-opacity="0.18"/></svg>"""

const _SVG_PERK_2 = """<svg class="ico-perk" viewBox="0 0 20 20" fill="none" aria-hidden="true"><path d="M4 13.5L10 7.5L16 13.5" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/><path d="M6.5 9L10 5.5L13.5 9" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" opacity="0.72"/></svg>"""

const _SVG_PERK_3 = """<svg class="ico-perk" viewBox="0 0 20 20" fill="none" aria-hidden="true"><circle cx="10" cy="10" r="5.5" stroke="currentColor" stroke-width="1.5"/><line x1="10" y1="2.5" x2="10" y2="5.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/><line x1="10" y1="14.5" x2="10" y2="17.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/><line x1="2.5" y1="10" x2="5.5" y2="10" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/><line x1="14.5" y1="10" x2="17.5" y2="10" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/><circle cx="10" cy="10" r="1.4" fill="currentColor"/></svg>"""

const _SVG_UAV_ICO = """<svg class="streak-ico" viewBox="0 0 16 16" fill="none" aria-hidden="true"><circle cx="8" cy="8" r="5.5" stroke="currentColor" stroke-width="1.3" opacity="0.7"/><path d="M8 8L12 4.5" stroke="currentColor" stroke-width="1.4" stroke-linecap="round"/><circle cx="8" cy="8" r="1.5" fill="currentColor"/></svg>"""

const _SVG_STRIKE_ICO = """<svg class="streak-ico" viewBox="0 0 16 16" fill="none" aria-hidden="true"><path d="M8 2.2V13.8M2.2 8H13.8" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" opacity="0.75"/><circle cx="8" cy="8" r="3.6" stroke="currentColor" stroke-width="1.3"/></svg>"""

const _SVG_HURT_ARC = """<svg class="hurt-arc-svg" viewBox="0 0 180 180" fill="none" aria-hidden="true"><path d="M54 22 A76 76 0 0 1 126 22" stroke="currentColor" stroke-width="5.5" stroke-linecap="round"/><path d="M64 28 A68 68 0 0 1 116 28" stroke="currentColor" stroke-width="2" stroke-linecap="round" opacity="0.5"/></svg>"""

const _SVG_OILYARD_BLUEPRINT = """<svg class="map-blueprint-svg" viewBox="0 0 260 124" fill="none" role="img" aria-label="Oil Yard tactical overhead blueprint">
  <defs>
    <pattern id="oy-grid" width="12" height="12" patternUnits="userSpaceOnUse">
      <path d="M 12 0 L 0 0 0 12" stroke="#f2ece1" stroke-opacity="0.06" stroke-width="0.7"/>
    </pattern>
  </defs>
  <rect width="260" height="124" fill="#17130f"/>
  <rect width="260" height="124" fill="url(#oy-grid)"/>

  <!-- Subtle outer tactical framing ticks -->
  <path d="M12 16V10H18M248 16V10H242M12 108V114H18M248 108V114H242" stroke="#cf9f56" stroke-opacity="0.38" stroke-width="1"/>
  <line x1="78" y1="63" x2="66" y2="63" stroke="#f2ece1" stroke-opacity="0.18" stroke-width="0.8"/>
  <line x1="182" y1="63" x2="194" y2="63" stroke="#f2ece1" stroke-opacity="0.18" stroke-width="0.8"/>

  <!-- Compound perimeter walls (40.4m x 40.4m mapped to 104x104 centered at 130,63) -->
  <rect x="78" y="11" width="104" height="104" fill="#231d17" fill-opacity="0.72" stroke="#f2ece1" stroke-opacity="0.58" stroke-width="1.4"/>
  <rect x="80.5" y="13.5" width="99" height="99" stroke="#cf9f56" stroke-opacity="0.18" stroke-width="0.7"/>

  <!-- NW Oil Derrick & sloped corner pipe -->
  <rect x="84.2" y="18.2" width="15.4" height="13.4" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.5" stroke-width="0.9"/>
  <rect x="89.5" y="30.6" width="3.7" height="13.4" fill="#cf9f56" fill-opacity="0.28" stroke="#cf9f56" stroke-opacity="0.75" stroke-width="0.8"/>

  <!-- Elevated North Pipeline + Tower connector bridge -->
  <rect x="93.2" y="28.4" width="71.0" height="3.4" fill="#cf9f56" fill-opacity="0.30" stroke="#cf9f56" stroke-opacity="0.82" stroke-width="0.8"/>
  <rect x="128.4" y="31.5" width="3.2" height="23.2" fill="#cf9f56" fill-opacity="0.26" stroke="#cf9f56" stroke-opacity="0.75" stroke-width="0.8"/>

  <!-- West Blue Containers (North solid + South hollow walk-through) -->
  <rect x="89.7" y="45.8" width="7.5" height="16.0" fill="#7b91cf" fill-opacity="0.30" stroke="#9a8fcf" stroke-opacity="0.82" stroke-width="0.9"/>
  <rect x="89.6" y="66.1" width="7.7" height="16.5" fill="#7b91cf" fill-opacity="0.14" stroke="#9a8fcf" stroke-opacity="0.82" stroke-width="0.9" stroke-dasharray="2.4 1.6"/>
  <line x1="93.4" y1="67.5" x2="93.4" y2="81.2" stroke="#f2ece1" stroke-opacity="0.28" stroke-width="0.7" stroke-dasharray="1.6 1.6"/>

  <!-- SW Loading Dock & barriers -->
  <rect x="85.7" y="97.6" width="18.5" height="7.0" fill="#66ad7b" fill-opacity="0.24" stroke="#66ad7b" stroke-opacity="0.72" stroke-width="0.9"/>
  <rect x="83.6" y="88.1" width="6.2" height="4.4" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.4" stroke-width="0.8"/>

  <!-- South Generators, Control Room & Maintenance -->
  <rect x="110.7" y="85.8" width="10.8" height="7.0" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.52" stroke-width="0.9"/>
  <rect x="124.9" y="87.8" width="11.3" height="9.0" fill="#463c30" stroke="#f2ece1" stroke-opacity="0.65" stroke-width="1"/>
  <rect x="140.5" y="85.8" width="7.7" height="4.9" fill="#66ad7b" fill-opacity="0.22" stroke="#66ad7b" stroke-opacity="0.65" stroke-width="0.8"/>
  <rect x="143.5" y="73.5" width="4.9" height="5.7" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="0.8"/>

  <!-- SE Fuel Depot: twin cylindrical oil silos + tanker truck -->
  <circle cx="167.6" cy="100.3" r="4.1" fill="#3a3228" stroke="#cf9f56" stroke-opacity="0.85" stroke-width="1"/>
  <circle cx="167.6" cy="100.3" r="1.4" fill="#cf9f56" fill-opacity="0.55"/>
  <circle cx="167.6" cy="90.3" r="4.1" fill="#3a3228" stroke="#cf9f56" stroke-opacity="0.85" stroke-width="1"/>
  <circle cx="167.6" cy="90.3" r="1.4" fill="#cf9f56" fill-opacity="0.55"/>
  <rect x="149.7" y="96.5" width="13.1" height="5.0" rx="1.2" fill="#d57f7f" fill-opacity="0.22" stroke="#d57f7f" stroke-opacity="0.78" stroke-width="0.9"/>

  <!-- East Red Container & NE Comms L-Shack & Front Gate barriers -->
  <rect x="163.8" y="58.4" width="7.5" height="18.5" fill="#d57f7f" fill-opacity="0.28" stroke="#d57f7f" stroke-opacity="0.85" stroke-width="0.9"/>
  <rect x="157.5" y="38.4" width="11.8" height="9.0" fill="#463c30" stroke="#f2ece1" stroke-opacity="0.65" stroke-width="1"/>
  <rect x="164.5" y="22.4" width="9.3" height="2.8" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="0.8"/>
  <rect x="144.2" y="40.2" width="6.7" height="3.3" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.4" stroke-width="0.8"/>
  <rect x="109.7" y="40.1" width="5.7" height="5.7" fill="#66ad7b" fill-opacity="0.22" stroke="#66ad7b" stroke-opacity="0.6" stroke-width="0.8"/>

  <!-- West Exhaust Pipe Ramp into Central Tower -->
  <rect x="107.3" y="60.8" width="14.6" height="4.4" fill="#cf9f56" fill-opacity="0.26" stroke="#cf9f56" stroke-opacity="0.78" stroke-width="0.8"/>

  <!-- Central 3-Tier Refinery Tower -->
  <rect x="121.4" y="54.4" width="17.2" height="17.2" fill="#cf9f56" fill-opacity="0.20" stroke="#cf9f56" stroke-width="1.2"/>
  <rect x="124.2" y="57.2" width="11.6" height="11.6" fill="#1c1814" fill-opacity="0.65" stroke="#f2ece1" stroke-opacity="0.78" stroke-width="0.9"/>
  <line x1="124.2" y1="57.2" x2="135.8" y2="68.8" stroke="#cf9f56" stroke-opacity="0.35" stroke-width="0.7"/>
  <line x1="135.8" y1="57.2" x2="124.2" y2="68.8" stroke="#cf9f56" stroke-opacity="0.35" stroke-width="0.7"/>
  <circle cx="130" cy="63" r="1.7" fill="#cf9f56"/>
  <!-- South & East ladder markers -->
  <line x1="128.4" y1="72.4" x2="131.6" y2="72.4" stroke="#66ad7b" stroke-width="1.4"/>
  <line x1="139.4" y1="65.5" x2="139.4" y2="68.7" stroke="#66ad7b" stroke-width="1.4"/>

  <!-- North Compass Indicator -->
  <g transform="translate(226 26)">
    <polygon points="0,-10 3.8,-2.5 0,-4.4 -3.8,-2.5" fill="#cf9f56"/>
    <text x="0" y="9" text-anchor="middle" fill="#cf9f56" font-family="JetBrains Mono, monospace" font-size="9" font-weight="700" letter-spacing="0.06em">N</text>
  </g>

  <!-- Subtle Architectural Scale Bar -->
  <g transform="translate(18 106)">
    <line x1="0" y1="0" x2="26" y2="0" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <line x1="0" y1="-2.5" x2="0" y2="2.5" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <line x1="26" y1="-2.5" x2="26" y2="2.5" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <text x="13" y="-4" text-anchor="middle" fill="#f2ece1" fill-opacity="0.52" font-family="JetBrains Mono, monospace" font-size="7" letter-spacing="0.08em">10M</text>
  </g>
</svg>"""

function _snap_brand_lockup(; large::Bool=false)
    Div(
        :class => large ? "snap-brand-lockup is-large" : "snap-brand-lockup",
        RawHtml("""<svg class="snap-svg-mark" viewBox="0 0 100 100" fill="none" aria-hidden="true"><g transform="translate(-3 0)"><rect x="18" y="15" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="28" y="25" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="38" y="35" width="50" height="50" rx="9" fill="#9a8fcf" stroke="#1c1814" stroke-width="5"/><circle cx="63" cy="60" r="9" fill="#FBF8F1"/></g></svg>"""),
        RawHtml("""<span class="snap-wordmark" aria-label="play.snapshot"><span class="wm-play">play<span class="wm-dot">.</span></span><span class="wm-snap">snap</span><span class="wm-shot">sh<svg class="wm-reticle" viewBox="0 0 28 28" fill="none" aria-hidden="true"><circle cx="14" cy="14" r="7.5" stroke="currentColor" stroke-width="3.0"/><line x1="14" y1="2.2" x2="14" y2="6.6" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><line x1="14" y1="21.4" x2="14" y2="25.8" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><line x1="2.2" y1="14" x2="6.6" y2="14" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><line x1="21.4" y1="14" x2="25.8" y2="14" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><circle cx="14" cy="14" r="2.0" fill="#cf9f56"/></svg>t</span></span>"""),
    )
end

function _mw2_item(action::String, label::String; active::Bool=false, badge::String="A")
    Button(
        :type => "button",
        :class => active ? "mw2-item is-active" : "mw2-item",
        Symbol("data-act") => action,
        Span(:class => "mi-txt", label),
        Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)),
        Span(:class => "mi-badge", badge),
    )
end

function _opt_row(opt_key::String, label::String, val_attr::String, default_val::String, desc::String; active::Bool=false)
    Div(
        :class => active ? "opt-row is-active" : "opt-row",
        :role => "button",
        :tabindex => "0",
        Symbol("data-opt") => opt_key,
        Symbol("data-opt-title") => label,
        Symbol("data-opt-desc") => desc,
        Span(:class => "opt-k", label),
        Span(
            :class => "opt-ctrl",
            Button(
                :type => "button",
                :class => "opt-step opt-prev",
                Symbol("data-opt-step") => "prev",
                Symbol("data-opt-target") => opt_key,
                Symbol("aria-label") => "Previous " * label,
                "‹",
            ),
            Span(:class => "opt-v", Symbol(val_attr) => "1", default_val),
            Button(
                :type => "button",
                :class => "opt-step opt-next",
                Symbol("data-opt-step") => "next",
                Symbol("data-opt-target") => opt_key,
                Symbol("aria-label") => "Next " * label,
                "›",
            ),
        ),
    )
end

function _cac_stat_row(label::String, stat_attr::String, bonus_attr::String)
    Div(
        :class => "stat-row",
        Span(:class => "stat-lbl", label),
        Div(
            :class => "stat-track",
            Div(:class => "stat-fill", Symbol(stat_attr) => "1"),
            Div(:class => "stat-bonus", Symbol(bonus_attr) => "1"),
        ),
    )
end

@island function PlayArena()
    ready, set_ready = create_signal(Int32(4))

    Div(
        :class => "snap-stage",
        Symbol("data-snap-arena") => "1",
        Symbol("data-snap-build") => "m6-fluid-v2",

        # Full-viewport WebGPU / WebGL2 3D Arena Canvas
        Canvas(
            :class => "snap-canvas",
            Symbol("data-snap-canvas") => "1",
        ),

        # Warm charcoal menu backdrop over live sunlit Oil-Yard flythrough
        Div(:class => "mw2-backdrop", Symbol("data-mw2-backdrop") => "1"),

        # Gameplay-only perf readout (hidden on Title and all Menu screens)
        Div(
            :class => "mw2-version-bar snap-perf-pill",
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
                _snap_brand_lockup(; large=true),
                Div(:class => "press-start", "PRESS START  /  CLICK TO ENTER"),
            ),
            Div(:class => "mw2-esrb", "play.snapshot.show"),
        ),

        # =====================================================================
        # SCREEN 1: MULTIPLAYER MAIN MENU
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-main-screen is-hidden",
            Symbol("data-screen") => "MAIN",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-menu-spacer"),
                Div(:class => "mw2-col-header mw2-main-header", "MULTIPLAYER"),
                Div(
                    :class => "mw2-menu-list",
                    _mw2_item("play-online", "PLAY ONLINE"; active=true),
                    _mw2_item("private-match", "PRIVATE MATCH"),
                    _mw2_item("main-cac", "CREATE A CLASS"),
                    Div(:class => "mw2-hr"),
                    _mw2_item("main-options", "OPTIONS"),
                    _mw2_item("back-title", "TITLE SCREEN"),
                ),
                Div(:class => "mw2-esrb-left", "play.snapshot.show"),
            ),
            Div(
                :class => "mw2-main-right",
                _snap_brand_lockup(),
            ),
        ),

        # =====================================================================
        # SCREEN 2: PRE-GAME MULTIPLAYER LOBBY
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
                    Div(
                        :class => "map-thumb",
                        RawHtml(_SVG_OILYARD_BLUEPRINT),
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
                    Span(:class => "rh-sub", "1 player in party"),
                ),
                Div(:class => "roster-list", Symbol("data-lobby-roster") => "1"),
                Div(
                    :class => "calling-card",
                    Div(:class => "cc-emblem", RawHtml(_SVG_PRESTIGE_CREST)),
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
        # SCREEN 3: CREATE A CLASS (FROSTED INSPECTION BAND + COMPACT PERK STRIP)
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
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-weapon") => "0", Span("M4 CARBINE")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-weapon") => "1", Span("INTERCEPTOR")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-weapon") => "2", Span("UMP-45")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 1"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-p1") => "0", Span("SLEIGHT OF HAND PRO")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-p1") => "1", Span("MARATHON")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 2"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-p2") => "0", Span("STOPPING POWER")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-p2") => "1", Span("LIGHTWEIGHT")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 3"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-p3") => "0", Span("STEADY AIM")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-p3") => "1", Span("NINJA")),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(:type => "button", :class => "mw2-back-btn", Symbol("data-act") => "cac-back",
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),

            Div(
                :class => "mw2-cac-right",
                Div(:class => "cac-party-note", "CUSTOM CLASS 1"),
                Div(
                    :class => "mw2-frosted-band",
                    Div(
                        :class => "band-left",
                        Div(:class => "band-wname", Symbol("data-cac-weap-name") => "1", "M4 CARBINE"),
                        Div(:class => "band-wcls", Symbol("data-cac-weap-cls") => "1", "ASSAULT RIFLE"),
                        P(:class => "band-wdesc", Symbol("data-cac-weap-desc") => "1", "Fully automatic, all-purpose carbine built for steady mid-range control."),
                    ),
                    Div(
                        :class => "band-stats",
                        _cac_stat_row("DAMAGE", "data-stat-dmg", "data-stat-dmg-bonus"),
                        _cac_stat_row("RANGE", "data-stat-rng", "data-stat-rng-bonus"),
                        _cac_stat_row("ACCURACY", "data-stat-acc", "data-stat-acc-bonus"),
                        _cac_stat_row("MOBILITY", "data-stat-mob", "data-stat-mob-bonus"),
                        _cac_stat_row("FIRE RATE", "data-stat-rof", "data-stat-rof-bonus"),
                    ),
                    Div(
                        :class => "cac-perk-strip",
                        Div(
                            :class => "perk-slot p1",
                            Div(:class => "pk-icon", RawHtml(_SVG_PERK_1)),
                            Div(
                                :class => "pk-copy",
                                Div(:class => "pk-slot-lbl", "PERK 1"),
                                Div(:class => "pk-name", Symbol("data-cac-p1-name") => "1", "SLEIGHT OF HAND PRO"),
                                Div(:class => "pk-desc", Symbol("data-cac-p1-desc") => "1", "Faster reloading and quicker aim down sights."),
                            ),
                        ),
                        Div(
                            :class => "perk-slot p2",
                            Div(:class => "pk-icon", RawHtml(_SVG_PERK_2)),
                            Div(
                                :class => "pk-copy",
                                Div(:class => "pk-slot-lbl", "PERK 2"),
                                Div(:class => "pk-name", Symbol("data-cac-p2-name") => "1", "STOPPING POWER"),
                                Div(:class => "pk-desc", Symbol("data-cac-p2-desc") => "1", "Increased bullet damage across every weapon."),
                            ),
                        ),
                        Div(
                            :class => "perk-slot p3",
                            Div(:class => "pk-icon", RawHtml(_SVG_PERK_3)),
                            Div(
                                :class => "pk-copy",
                                Div(:class => "pk-slot-lbl", "PERK 3"),
                                Div(:class => "pk-name", Symbol("data-cac-p3-name") => "1", "STEADY AIM"),
                                Div(:class => "pk-desc", Symbol("data-cac-p3-desc") => "1", "Tighter hip-fire accuracy on the move."),
                            ),
                        ),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 4: OPTIONS
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-opt-screen is-hidden",
            Symbol("data-screen") => "OPTIONS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "OPTIONS"),
                Div(
                    :class => "opt-list",
                    _opt_row("sens", "LOOK SENSITIVITY", "data-opt-sens-val", "2 (Medium)",
                        "Adjusts camera turn speed for mouse and controller stick aim. Higher values allow faster snap turns in close quarters."; active=true),
                    _opt_row("layout", "BUTTON LAYOUT", "data-opt-layout-val", "DEFAULT",
                        "Switches crouch and melee bindings between Default and Tactical setups. Tactical maps crouch and prone to the right stick."),
                    _opt_row("invert", "LOOK INVERSION", "data-opt-invert-val", "DISABLED",
                        "Reverses vertical pitch input when aiming up or down. Enable if you prefer flight-style camera controls."),
                    _opt_row("vib", "CONTROLLER VIBRATION", "data-opt-vib-val", "ENABLED",
                        "Toggles tactile gamepad rumble on weapon fire, reloads, and incoming hits."),
                    _opt_row("vol", "SOUND VOLUME", "data-opt-vol-val", "100%",
                        "Controls master audio volume for gunfire, footsteps, killstreak callouts, and interface feedback."),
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
                Div(
                    :class => "mw2-frosted-band is-compact opt-desc-card",
                    Div(:class => "opt-desc-eyebrow", "SETTING"),
                    Div(:id => "opt-desc-title", :class => "opt-note-title", "LOOK SENSITIVITY"),
                    P(:id => "opt-desc-body", :class => "opt-note-body", "Adjusts camera turn speed for mouse and controller stick aim. Higher values allow faster snap turns in close quarters."),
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
                        Span(:class => "mi-txt", "CUSTOM CLASS 1"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "assault",
                        Span(:class => "mi-txt", "FIRST RECON (M4)"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "sniper",
                        Span(:class => "mi-txt", "OVERWATCH (SNIPER)"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "smg",
                        Span(:class => "mi-txt", "BREACHER (UMP-45)"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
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
        # SCREEN 6: MINIMALIST SNAPSHOT.SHOW x CLASSIC MW2 IN-GAME HUD
        # =====================================================================
        Div(
            :class => "snap-hud is-hidden",
            Symbol("data-snap-hud") => "1",

            # Damage edge vignette overlay
            Div(:class => "hud-vignette", Symbol("data-snap-vignette") => "1"),

            # Directional Damage Indicator centered around crosshair
            Div(
                :id => "hud-hurt-arc",
                :class => "hud-hurt-arc",
                Symbol("data-snap-hurt-arc") => "1",
                RawHtml(_SVG_HURT_ARC),
            ),

            # Sniper scope overlay (full ADS)
            Div(
                :class => "hud-scope",
                Symbol("data-snap-scope") => "1",
                Div(:class => "scope-ring"),
                Div(:class => "scope-h"),
                Div(:class => "scope-v"),
                Div(:class => "scope-dot"),
                Div(
                    :id => "hud-breath-hint",
                    :class => "scope-breath",
                    Symbol("data-snap-breath-hint") => "1",
                    Span(:class => "breath-key", "SHIFT"),
                    Span(:class => "breath-txt", "HOLD BREATH"),
                ),
            ),

            # Classic thin white black-outlined 4-tick crosshair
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

            # Score popup & Medal Banner
            Div(:class => "hud-medal", Symbol("data-snap-medal") => "1", "FIRST BLOOD +100"),
            Div(:class => "hud-popup", Symbol("data-snap-popup") => "1", "+50"),
            Div(:class => "hud-respawn", Symbol("data-snap-respawn") => "1", "KILLED IN ACTION"),

            # TOP-LEFT: Framed Tactical Minimap
            Div(
                :class => "mw2-radar-wrap",
                Canvas(:class => "mw2-radar", :width => "156", :height => "156", Symbol("data-snap-radar") => "1"),
            ),

            # BOTTOM-LEFT: Killfeed + Crest/Timer + Slanted Score Bars
            Div(
                :class => "mw2-bl-hud",
                Div(:class => "hud-killfeed", Symbol("data-snap-killfeed") => "1"),
                Div(:class => "mw2-status is-tie", Symbol("data-hud-status") => "1", "TIED"),
                Div(
                    :class => "mw2-score-cluster",
                    Div(
                        :class => "mw2-crest",
                        Span(:class => "crest-ico", RawHtml(_SVG_PRESTIGE_CREST)),
                        Span(:class => "crest-timer", Symbol("data-hud-timer") => "1", "10:00"),
                    ),
                    Div(
                        :class => "mw2-bars",
                        Div(:class => "mw2-bar-row",
                            Span(:class => "bar-chev", RawHtml(_SVG_CHEV_RIGHT)),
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

            # BOTTOM-RIGHT: Magazine Bullet Ticks + Reserve + D-Pad Killstreak Ring
            Div(
                :class => "mw2-br-hud",
                Div(
                    :class => "mw2-streak-stack",
                    Div(
                        :class => "streak-row",
                        RawHtml(_SVG_UAV_ICO),
                        Div(:class => "streak-pill", Symbol("data-snap-uav-pill") => "1", "3 • UAV"),
                    ),
                    Div(
                        :class => "streak-row",
                        RawHtml(_SVG_STRIKE_ICO),
                        Div(:class => "streak-pill", Symbol("data-snap-strike-pill") => "1", "5 • STRIKE"),
                    ),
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
                    Div(:class => "mw2-dpad-ring", RawHtml(_SVG_DPAD_CROSS)),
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

        # =====================================================================
        # PAUSE MENU (left-column pause with mid-match Options access)
        # =====================================================================
        Div(
            :class => "mw2-screen snap-pause is-hidden",
            Symbol("data-snap-pause") => "1",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "PAUSED"),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-snap-resume") => "1",
                        Span(:class => "mi-txt", "RESUME GAME"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-snap-change-class") => "1",
                        Span(:class => "mi-txt", "CHOOSE CLASS"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-action") => "pause-options", Symbol("data-act") => "pause-options",
                        Span(:class => "mi-txt", "OPTIONS"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Div(:class => "mw2-hr"),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-snap-menu") => "1",
                        Span(:class => "mi-txt", "END GAME"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                ),
            ),
        ),

        # =====================================================================
        # VICTORY SCREEN
        # =====================================================================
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
                        Span(:class => "mi-txt", "RETURN TO LOBBY"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                ),
            ),
        ),

        Span(:class => "sr-only", ready),
    )
end

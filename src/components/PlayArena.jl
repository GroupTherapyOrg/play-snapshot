# PlayArena.jl - Therapy.jl @island hosting the WasmGC SnapSim + WebGPU 3D viewport & tactical HUD

@island function PlayArena()
    ready, set_ready = create_signal(Int32(1))

    Div(
        :class => "snap-stage",
        Symbol("data-snap-arena") => "1",

        # Full-viewport WebGPU / WebGL2 3D Arena Canvas
        Canvas(
            :class => "snap-canvas",
            Symbol("data-snap-canvas") => "1",
        ),

        # Persistent top-right engine telemetry pill (WebGPU + WasmGC + FPS)
        Div(
            :class => "snap-telemetry",
            Span(:class => "tel-dot"),
            Span(:class => "tel-backend", Symbol("data-snap-backend") => "1", "WebGPU • WasmGC"),
            Span(:class => "tel-sep", "|"),
            Span(:class => "tel-perf", Symbol("data-snap-perf") => "1", "60 FPS • 0.00ms Julia"),
        ),

        # LOBBY / DEPLOY OVERLAY (floats cleanly over live rotating 3D arena)
        Div(
            :class => "snap-lobby",
            Symbol("data-snap-lobby") => "1",
            Div(
                :class => "lobby-card",
                Div(
                    :class => "lobby-kicker",
                    Span(:class => "kicker-tag", "PLAY.SNAPSHOT.SHOW"),
                    Span(:class => "kicker-badge", Symbol("data-snap-pad-badge") => "1", "KBM + CONTROLLER READY"),
                ),
                H1(:class => "lobby-title", "ARENA 09 // YARD"),
                P(:class => "lobby-sub", "Pure Julia WasmGC physics, hitreg & IW4x-style bots • Owned WebGPU 3D renderer • 100% clean-room stack."),

                Div(
                    :class => "loadout-label",
                    "SELECT PRIMARY LOADOUT",
                ),
                Div(
                    :class => "loadout-grid",
                    Button(
                        :class => "loadout-btn is-selected",
                        :type => "button",
                        Symbol("data-snap-loadout") => "0",
                        Span(:class => "lb-key", "1"),
                        Span(:class => "lb-name", "M4-09 CARBINE"),
                        Span(:class => "lb-meta", "5.56 AUTO • 170ms ADS • HOLO"),
                    ),
                    Button(
                        :class => "loadout-btn",
                        :type => "button",
                        Symbol("data-snap-loadout") => "1",
                        Span(:class => "lb-key", "2"),
                        Span(:class => "lb-name", "INT-338 BOLT"),
                        Span(:class => "lb-meta", "QUICKSCOPE • 1-SHOT TORSO/HEAD"),
                    ),
                    Button(
                        :class => "loadout-btn",
                        :type => "button",
                        Symbol("data-snap-loadout") => "2",
                        Span(:class => "lb-key", "3"),
                        Span(:class => "lb-name", "UMP-45 COMPACT"),
                        Span(:class => "lb-meta", ".45 SMG • 130ms ADS • CQB"),
                    ),
                ),

                Div(
                    :class => "lobby-tuning",
                    Div(
                        :class => "tune-row",
                        Span(:class => "tune-lbl", "FIELD OF VIEW"),
                        Input(:type => "range", :min => "65", :max => "110", :value => "82", :class => "tune-slider", Symbol("data-snap-fov") => "1"),
                        Span(:class => "tune-val", Symbol("data-snap-fov-val") => "1", "82°"),
                    ),
                    Div(
                        :class => "tune-row",
                        Span(:class => "tune-lbl", "MOUSE SENS"),
                        Input(:type => "range", :min => "0.5", :max => "6.0", :step => "0.1", :value => "2.2", :class => "tune-slider", Symbol("data-snap-sens") => "1"),
                        Span(:class => "tune-val", Symbol("data-snap-sens-val") => "1", "2.2"),
                    ),
                ),

                Div(
                    :class => "lobby-actions",
                    Button(
                        :class => "deploy-btn",
                        :type => "button",
                        Symbol("data-snap-deploy") => "1",
                        "DEPLOY — FREE-FOR-ALL (VS 6 BOTS)",
                    ),
                ),

                Div(
                    :class => "controls-strip",
                    Span("WASD Move"),
                    Span("SHIFT Sprint"),
                    Span("SPACE Jump"),
                    Span("C Crouch"),
                    Span("LMB Fire"),
                    Span("RMB ADS"),
                    Span("1/2/3 Weapons"),
                    Span("4 UAV • 5 Strike"),
                    Span("Xbox / DualSense Supported"),
                ),
            ),
        ),

        # ACTIVE IN-MATCH TACTICAL HUD
        Div(
            :class => "snap-hud is-hidden",
            Symbol("data-snap-hud") => "1",

            # Damage blood vignette
            Div(:class => "hud-vignette", Symbol("data-snap-vignette") => "1"),

            # Sniper scope full-screen reticle (INT-338 ADS)
            Div(
                :class => "hud-scope",
                Symbol("data-snap-scope") => "1",
                Div(:class => "scope-ring"),
                Div(:class => "scope-h"),
                Div(:class => "scope-v"),
                Div(:class => "scope-dot"),
            ),

            # Dynamic hip/ADS crosshair
            Div(
                :class => "hud-crosshair",
                Symbol("data-snap-crosshair") => "1",
                Span(:class => "xh-t"),
                Span(:class => "xh-b"),
                Span(:class => "xh-l"),
                Span(:class => "xh-r"),
                Span(:class => "xh-c"),
            ),

            # Iconic X Hitmarker
            Div(
                :class => "hud-hitmarker",
                Symbol("data-snap-hitmarker") => "1",
                Span(:class => "hm-1"),
                Span(:class => "hm-2"),
                Span(:class => "hm-3"),
                Span(:class => "hm-4"),
            ),

            # Center kill/streak popup
            Div(:class => "hud-popup", Symbol("data-snap-popup") => "1", "+100 ELIMINATION"),

            # Respawn banner
            Div(:class => "hud-respawn", Symbol("data-snap-respawn") => "1", "REDEPLOYING..."),

            # Top-left: Tactical Radar Minimap + Match Score
            Div(
                :class => "hud-top-left",
                Div(
                    :class => "radar-frame",
                    Canvas(:class => "radar-canvas", :width => "152", :height => "152", Symbol("data-snap-radar") => "1"),
                    Div(:class => "radar-label", "YARD-09 • RADAR"),
                ),
                Div(
                    :class => "match-pill",
                    Div(:class => "mp-row", Span(:class => "mp-k", "KILLS"), Span(:class => "mp-v", Symbol("data-snap-kills") => "1", "0 / 30")),
                    Div(:class => "mp-row", Span(:class => "mp-k", "SCORE"), Span(:class => "mp-v", Symbol("data-snap-score") => "1", "0")),
                    Div(:class => "mp-row", Span(:class => "mp-k", "STREAK"), Span(:class => "mp-v accent", Symbol("data-snap-streak") => "1", "0 STREAK")),
                ),
            ),

            # Bottom-left: Killfeed
            Div(:class => "hud-killfeed", Symbol("data-snap-killfeed") => "1"),

            # Bottom-right: Killstreaks + Weapon / Ammo / Reload bar
            Div(
                :class => "hud-bottom-right",
                Div(
                    :class => "streak-bar",
                    Div(:class => "streak-pill", Symbol("data-snap-uav-pill") => "1", "3 KILLS • UAV"),
                    Div(:class => "streak-pill", Symbol("data-snap-strike-pill") => "1", "5 KILLS • STRIKE"),
                ),
                Div(
                    :class => "reload-bar",
                    Symbol("data-snap-reload-bar") => "1",
                    Div(:class => "reload-fill", Symbol("data-snap-reload-fill") => "1"),
                ),
                Div(
                    :class => "weapon-panel",
                    Div(
                        :class => "wp-info",
                        Div(:class => "wp-name", Symbol("data-snap-weap-name") => "1", "M4-09 CARBINE"),
                        Div(:class => "wp-tag", Symbol("data-snap-weap-tag") => "1", "ASSAULT RIFLE • 5.56"),
                    ),
                    Div(
                        :class => "wp-ammo",
                        Span(:class => "ammo-mag", Symbol("data-snap-mag") => "1", "30"),
                        Span(:class => "ammo-res", Symbol("data-snap-res") => "1", "/ 120"),
                    ),
                ),
            ),

            # TAB Scoreboard overlay
            Div(
                :class => "hud-scoreboard",
                Symbol("data-snap-scoreboard") => "1",
                Div(:class => "sb-title", "ARENA 09 // FREE-FOR-ALL — FIRST TO 30"),
                Table(
                    :class => "sb-table",
                    Thead(Tr(Th("CALLSIGN"), Th("K"), Th("D"), Th("SCORE"))),
                    Tbody(Symbol("data-snap-sb-body") => "1"),
                ),
            ),
        ),

        # PAUSE / CLICK-TO-RESUME OVERLAY (when pointer lock released)
        Div(
            :class => "snap-pause is-hidden",
            Symbol("data-snap-pause") => "1",
            Div(
                :class => "pause-card",
                H2(:class => "pause-title", "PAUSED // ARENA 09"),
                P(:class => "pause-hint", "Click Resume to lock cursor, or press any button on an Xbox / DualSense controller."),
                Div(
                    :class => "pause-actions",
                    Button(:class => "deploy-btn", :type => "button", Symbol("data-snap-resume") => "1", "RESUME MATCH"),
                    Button(:class => "ghost-btn", :type => "button", Symbol("data-snap-menu") => "1", "RETURN TO LOBBY"),
                ),
            ),
        ),

        # VICTORY OVERLAY
        Div(
            :class => "snap-victory is-hidden",
            Symbol("data-snap-victory") => "1",
            Div(
                :class => "pause-card",
                Div(:class => "kicker-tag", "MATCH COMPLETE"),
                H2(:class => "pause-title", "VICTORY // YARD-09"),
                P(:class => "victory-stats", Symbol("data-snap-victory-stats") => "1", "30 KILLS"),
                Div(
                    :class => "pause-actions",
                    Button(:class => "deploy-btn", :type => "button", Symbol("data-snap-redeploy") => "1", "PLAY AGAIN"),
                ),
            ),
        ),

        # Keep Therapy signal wired cleanly
        Span(:class => "sr-only", () -> string(ready())),
    )
end

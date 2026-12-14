#!/usr/bin/env julia
# play.snapshot.show - Pure-Julia WasmGC + WebGPU Clean-Room 2009 Arena FPS

if !haskey(ENV, "JULIA_PROJECT")
    using Pkg
    Pkg.activate(@__DIR__)
end

cd(@__DIR__)

using Therapy
using WasmTarget
using Recollect
using SQLite

include("packages/SnapMath/SnapMath.jl")
include("packages/SnapSim/SnapSim.jl")
include("packages/SnapEngine/SnapEngine.jl")
include("packages/SnapWebGPU/SnapWebGPU.jl")
register_snap_host_extension!()

include("src/Multiplayer.jl")
include("src/Mailer.jl")
include("src/ProfileDB.jl")

# Load local gitignored .env.local secrets (e.g. RESEND_API_KEY, EMAIL_FROM) when running locally
let env_local = joinpath(@__DIR__, ".env.local")
    if isfile(env_local)
        for raw_line in eachline(env_local)
            line = strip(raw_line)
            (isempty(line) || startswith(line, '#')) && continue
            eq = findfirst('=', line)
            eq === nothing && continue
            k = String(strip(line[1:(eq - 1)]))
            v = String(strip(line[(eq + 1):end]))
            if length(v) >= 2 && ((startswith(v, '"') && endswith(v, '"')) || (startswith(v, '\'') && endswith(v, '\'')))
                v = v[2:(end - 1)]
            end
            !isempty(k) && !haskey(ENV, k) && (ENV[k] = v)
        end
    end
end

const IS_BUILD_CMD = !isempty(ARGS) && ARGS[1] == "build"
init_multiplayer!(; start_ticker = !isempty(ARGS) && (ARGS[1] == "dev" || ARGS[1] == "run"))

const BASE_PATH = String(rstrip(get(ENV, "SNAPSHOT_BASE_PATH", ""), '/'))
const ASSET_PREFIX = isempty(BASE_PATH) ? "" : BASE_PATH

function _parse_query_params(target::AbstractString)::Dict{String, String}
    out = Dict{String, String}()
    idx = findfirst('?', target)
    idx === nothing && return out
    q = target[(idx + 1):end]
    for pair in split(q, '&'; keepempty = false)
        kv = split(pair, '='; limit = 2)
        k = String(kv[1])
        v = length(kv) == 2 ? String(kv[2]) : ""
        out[k] = v
    end
    return out
end

function _handle_dev_outbox(req, _params)
    if !isempty(strip(get(ENV, "RESEND_API_KEY", "")))
        return Therapy.json_response(
            Dict("ok" => false, "error" => "Dev outbox is disabled when live email delivery is configured.");
            status = 404,
            headers = ["Cache-Control" => "no-store"],
        )
    end
    qp = _parse_query_params(String(req.target))
    msg_id = get(qp, "id", "")
    fmt = get(qp, "format", "json")
    if !isempty(msg_id)
        item = dev_outbox_get(msg_id)
        if item === nothing
            return Therapy.json_response(
                Dict("ok" => false, "error" => "Message not found");
                status = 404,
                headers = ["Cache-Control" => "no-store"],
            )
        end
        if fmt == "html"
            return Therapy.HTTP.Response(
                200,
                ["Content-Type" => "text/html; charset=utf-8", "Cache-Control" => "no-store"],
                String(get(item, "html", "")),
            )
        end
        return Therapy.json_response(
            Dict("ok" => true, "message" => item);
            headers = ["Cache-Control" => "no-store"],
        )
    end
    return Therapy.json_response(
        Dict("ok" => true, "status" => mailer_status(), "messages" => dev_outbox_list());
        headers = ["Cache-Control" => "no-store"],
    )
end

const HEAD_EXTRA = """<meta name="description" content="play.snapshot.show - Browser arena FPS powered by pure Julia WasmGC simulation, Therapy.jl reactive UI, Recollect.jl SQLite profiles, and WebGPU HDR rendering.">
    <meta name="theme-color" content="#1c1814">
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
    <link rel="manifest" href="$(ASSET_PREFIX)/manifest.json">
    <link rel="icon" type="image/svg+xml" href="$(ASSET_PREFIX)/icon.svg">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Bricolage+Grotesque:opsz,wght@12..96,600..800&family=Inter:wght@400;500;600;700&family=Rajdhani:wght@500;600;700&family=JetBrains+Mono:wght@400;600;700&display=swap" rel="stylesheet">
    <link rel="stylesheet" href="$(ASSET_PREFIX)/styles.css">
    <script src="$(ASSET_PREFIX)/recollect-client.js"></script>
    <script>(function(){document.documentElement.setAttribute('data-theme','dark');})();</script>"""

app = App(
    routes_dir = "src/routes",
    components_dir = "src/components",
    output_dir = "dist",
    base_path = BASE_PATH,
    title = "play.snapshot",
    layout = :Layout,
    tailwind = false,
    dark_mode = false,
    prism_languages = String[],
    head_extra = HEAD_EXTRA,
    api_routes = [
        "/api/rooms" => Dict(
            "GET" => (req, params) -> Therapy.json_response(
                mp_rooms_summary();
                headers = ["Cache-Control" => "no-store"],
            ),
        ),
        "/api/email/status" => Dict(
            "GET" => (req, params) -> Therapy.json_response(
                mailer_status();
                headers = ["Cache-Control" => "no-store"],
            ),
        ),
        "/api/dev/outbox" => Dict(
            "GET" => _handle_dev_outbox,
        ),
    ],
)

if !IS_BUILD_CMD
    recollect_app = init_profile_db!(; db_path = get(ENV, "SNAP_PROFILE_DB", joinpath(@__DIR__, "data", "play_snapshot.sqlite")))
    Recollect.mount!(app, recollect_app; dev_mode = get(ENV, "SNAP_DEV_MODE", "0") == "1")
end

Therapy.dynamicfiles(app, "static", "")

Therapy.run(app)

if IS_BUILD_CMD
    bundle_path = write_recollect_edge_bundle!("dist")
    @info "Recollect.jl edge bundle emitted" path=bundle_path
end

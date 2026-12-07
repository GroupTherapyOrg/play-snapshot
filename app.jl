#!/usr/bin/env julia
# play.snapshot.show - Pure-Julia WasmGC + WebGPU Clean-Room Arcade FPS
#
# Usage:
#   julia --project=. app.jl dev --port 8080      # Live HMR development server
#   julia --project=. app.jl build                # Build standalone static site to dist/
#   julia --project=. app.jl preview --port 4175  # Preview built dist/ locally

if !haskey(ENV, "JULIA_PROJECT")
    using Pkg
    Pkg.activate(@__DIR__)
end

cd(@__DIR__)

using Therapy

# Load owned full-stack engine packages
include("packages/SnapMath/SnapMath.jl")
include("packages/SnapSim/SnapSim.jl")
include("packages/SnapWebGPU/SnapWebGPU.jl")
register_snap_host_extension!()

const BASE_PATH = String(rstrip(get(ENV, "SNAPSHOT_BASE_PATH", ""), '/'))
const ASSET_PREFIX = isempty(BASE_PATH) ? "" : BASE_PATH

const HEAD_EXTRA = """<meta name="description" content="play.snapshot.show — Classic 2009-feel browser arena FPS powered by pure Julia WasmGC simulation and WebGPU rendering.">
    <meta name="theme-color" content="#080A0D">
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
    <link rel="manifest" href="$(ASSET_PREFIX)/manifest.json">
    <link rel="icon" type="image/svg+xml" href="$(ASSET_PREFIX)/icon.svg">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Chakra+Petch:wght@500;600;700&family=Inter:wght@400;500;600;700&family=JetBrains+Mono:wght@400;500;600;700&display=swap" rel="stylesheet">
    <link rel="stylesheet" href="$(ASSET_PREFIX)/styles.css">
    <script>(function(){document.documentElement.setAttribute('data-theme','dark');})();</script>"""

app = App(
    routes_dir = "src/routes",
    components_dir = "src/components",
    output_dir = "dist",
    base_path = BASE_PATH,
    title = "play.snapshot.show — ARENA 09",
    layout = :Layout,
    tailwind = false,
    dark_mode = false,
    prism_languages = String[],
    head_extra = HEAD_EXTRA,
)

# Serve static styles, icons, manifest, and clean-room generated assets
Therapy.dynamicfiles(app, "static", "")

Therapy.run(app)

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. test/runtests.jl
julia --project=. app.jl build

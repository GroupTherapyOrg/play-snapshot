# ProfileDB.jl - Recollect.jl + SQLite Operator Profiles, Loadouts & Match Ledger
#
# Defines strongly typed Recollect @table schemas, STRICT SQLite DDL migrations,
# and @query / @mutation RPC handlers for play.snapshot.show. Runs locally against
# SQLite.jl (WAL mode) and compiles a declarative recollect.bundle.json manifest
# for Cloudflare SQLite Durable Object deployment on snapshot.show.

using Recollect
using SQLite
using JSON

@table struct OperatorProfile
    id::Id{OperatorProfile}
    email::String
    gamertag::String
    clan_tag::String = "TF141"
    rank_xp::Int64 = Int64(0)
    kills::Int64 = Int64(0)
    deaths::Int64 = Int64(0)
    wins::Int64 = Int64(0)
    matches_played::Int64 = Int64(0)
    best_streak::Int64 = Int64(0)
    loadout_json::String = "[0,0,0,0,0]"
    options_json::String = "[2,0,0,1,8,0]"
    created_at::EpochMs = now_utc_ms()
    last_seen_at::EpochMs = now_utc_ms()

    @unique by_email (email)
    @unique by_gamertag (gamertag)
    @index by_xp (rank_xp, kills)
end

@table struct MatchRecord
    id::Id{MatchRecord}
    operator_id::Id{OperatorProfile}
    gamertag::String
    map_name::String
    mode_name::String
    kills::Int64 = Int64(0)
    deaths::Int64 = Int64(0)
    score::Int64 = Int64(0)
    won::Bool = false
    played_at::EpochMs = now_utc_ms()

    @index by_operator (operator_id, played_at)
    @index by_played (played_at)
end

const PROFILE_SCHEMA = Recollect.Schema(OperatorProfile, MatchRecord)

const _EMAIL_RE = r"^[a-z0-9._%+\-]+@[a-z0-9.\-]+\.[a-z]{2,24}$"
const _GAMERTAG_RE = r"^[A-Z0-9][A-Z0-9_\-]{1,15}$"
const _CLAN_RE = r"^[A-Z0-9]{2,5}$"

function _normalize_email(raw::AbstractString)::String
    s = lowercase(strip(String(raw)))
    require(!isempty(s) && ncodeunits(s) <= 120 && occursin(_EMAIL_RE, s),
        :invalid_email, "Enter a valid email address.")
    return s
end

function _normalize_gamertag(raw::AbstractString)::String
    s = uppercase(strip(String(raw)))
    s = replace(s, r"\s+" => "_")
    require(length(s) >= 2 && length(s) <= 16 && occursin(_GAMERTAG_RE, s),
        :invalid_gamertag, "Gamertag must be 2 to 16 letters, digits, _ or -.")
    require(!startswith(s, "GUEST-"),
        :reserved_gamertag, "GUEST- prefix is reserved for guest sessions.")
    return s
end

function _normalize_clan_tag(raw::AbstractString)::String
    s = uppercase(replace(strip(String(raw)), r"[^A-Za-z0-9]" => ""))
    isempty(s) && return "TF141"
    length(s) > 5 && (s = s[1:5])
    length(s) < 2 && return "TF141"
    occursin(_CLAN_RE, s) || return "TF141"
    return s
end

function _sanitize_json_blob(raw::AbstractString, fallback::String, max_bytes::Int)::String
    s = strip(String(raw))
    (isempty(s) || ncodeunits(s) > max_bytes) && return fallback
    try
        JSON.parse(s)
        return s
    catch
        return fallback
    end
end

function _sanitize_label(raw::AbstractString, fallback::String, max_len::Int)::String
    s = uppercase(replace(strip(String(raw)), r"[^A-Za-z0-9 _\-/]" => ""))
    isempty(s) && return fallback
    return length(s) > max_len ? s[1:max_len] : s
end

@query auth = :public function lookup_operator_by_email(
    ctx::QueryCtx,
    email::String,
)::Vector{OperatorProfile}
    clean = lowercase(strip(email))
    (isempty(clean) || ncodeunits(clean) > 120 || !occursin(_EMAIL_RE, clean)) && return OperatorProfile[]
    return query(ctx, OperatorProfile, :by_email; eq = (clean,), limit = 1)
end

@query auth = :public function check_gamertag(
    ctx::QueryCtx,
    gamertag::String,
)::Vector{OperatorProfile}
    clean = uppercase(replace(strip(gamertag), r"\s+" => "_"))
    (length(clean) < 2 || length(clean) > 16) && return OperatorProfile[]
    return query(ctx, OperatorProfile, :by_gamertag; eq = (clean,), limit = 1)
end

@query auth = :public function get_operator_profile(
    ctx::QueryCtx,
    operator_id::Id{OperatorProfile},
)::Vector{OperatorProfile}
    row = Base.get(ctx, OperatorProfile, operator_id)
    return row === nothing ? OperatorProfile[] : OperatorProfile[row]
end

@query auth = :public function list_leaderboard(
    ctx::QueryCtx,
)::Vector{OperatorProfile}
    return query(ctx, OperatorProfile, :by_xp; order = :desc, limit = 12)
end

@query auth = :public function list_recent_matches(
    ctx::QueryCtx,
    operator_id::Id{OperatorProfile},
)::Vector{MatchRecord}
    return query(ctx, MatchRecord, :by_operator; eq = (operator_id,), order = :desc, limit = 10)
end

@mutation auth = :public function register_operator(
    ctx::MutationCtx,
    email::String,
    gamertag::String;
    clan_tag::String = "TF141",
)::OperatorProfile
    clean_email = _normalize_email(email)
    clean_tag = _normalize_gamertag(gamertag)
    clean_clan = _normalize_clan_tag(clan_tag)

    existing_email = query(ctx, OperatorProfile, :by_email; eq = (clean_email,), limit = 1)
    require(isempty(existing_email), :email_taken, "That email is already registered. Switch to Sign In.")

    existing_tag = query(ctx, OperatorProfile, :by_gamertag; eq = (clean_tag,), limit = 1)
    require(isempty(existing_tag), :gamertag_taken, "Gamertag is already taken. Pick another callsign.")

    now_ms = now_utc_ms()
    return insert!(
        ctx,
        OperatorProfile;
        email = clean_email,
        gamertag = clean_tag,
        clan_tag = clean_clan,
        created_at = now_ms,
        last_seen_at = now_ms,
    )
end

@mutation auth = :public function sign_in_operator(
    ctx::MutationCtx,
    email::String,
)::OperatorProfile
    clean_email = _normalize_email(email)
    found = query(ctx, OperatorProfile, :by_email; eq = (clean_email,), limit = 1)
    require(!isempty(found), :not_found, "No operator found for that email. Create a gamertag first.")
    op = found[1]
    return patch!(ctx, op; last_seen_at = now_utc_ms())
end

@mutation auth = :public function update_operator_identity(
    ctx::MutationCtx,
    operator_id::Id{OperatorProfile},
    gamertag::String;
    clan_tag::String = "TF141",
)::OperatorProfile
    op = Base.get(ctx, OperatorProfile, operator_id)
    require(op !== nothing, :not_found, "Operator profile not found.")
    clean_tag = _normalize_gamertag(gamertag)
    clean_clan = _normalize_clan_tag(clan_tag)

    if clean_tag != op.gamertag
        taken = query(ctx, OperatorProfile, :by_gamertag; eq = (clean_tag,), limit = 1)
        require(isempty(taken), :gamertag_taken, "Gamertag is already taken.")
    end
    return patch!(ctx, op; gamertag = clean_tag, clan_tag = clean_clan, last_seen_at = now_utc_ms())
end

@mutation auth = :public function save_operator_prefs(
    ctx::MutationCtx,
    operator_id::Id{OperatorProfile},
    loadout_json::String,
    options_json::String,
)::OperatorProfile
    op = Base.get(ctx, OperatorProfile, operator_id)
    require(op !== nothing, :not_found, "Operator profile not found.")
    clean_loadout = _sanitize_json_blob(loadout_json, op.loadout_json, 512)
    clean_options = _sanitize_json_blob(options_json, op.options_json, 512)
    return patch!(ctx, op; loadout_json = clean_loadout, options_json = clean_options, last_seen_at = now_utc_ms())
end

@mutation auth = :public function record_match_result(
    ctx::MutationCtx,
    operator_id::Id{OperatorProfile},
    map_name::String,
    mode_name::String,
    kills::Int64,
    deaths::Int64,
    score::Int64,
    won::Bool,
    best_streak::Int64,
)::OperatorProfile
    op = Base.get(ctx, OperatorProfile, operator_id)
    require(op !== nothing, :not_found, "Operator profile not found.")

    k = clamp(kills, Int64(0), Int64(500))
    d = clamp(deaths, Int64(0), Int64(500))
    sc = clamp(score, Int64(0), Int64(100_000))
    st = clamp(best_streak, Int64(0), Int64(500))
    clean_map = _sanitize_label(map_name, "TERMINAL", 32)
    clean_mode = _sanitize_label(mode_name, "FREE-FOR-ALL", 32)
    now_ms = now_utc_ms()

    insert!(
        ctx,
        MatchRecord;
        operator_id = op.id,
        gamertag = op.gamertag,
        map_name = clean_map,
        mode_name = clean_mode,
        kills = k,
        deaths = d,
        score = sc,
        won = won,
        played_at = now_ms,
    )

    xp_gain = k * Int64(100) + (won ? Int64(500) : Int64(150)) + min(st, Int64(25)) * Int64(40)
    return patch!(
        ctx,
        op;
        rank_xp = op.rank_xp + xp_gain,
        kills = op.kills + k,
        deaths = op.deaths + d,
        wins = op.wins + (won ? Int64(1) : Int64(0)),
        matches_played = op.matches_played + Int64(1),
        best_streak = max(op.best_streak, st),
        last_seen_at = now_ms,
    )
end

const PROFILE_RECOLLECT_APP = Ref{Union{Nothing, Recollect.RecollectApp}}(nothing)

function init_profile_db!(; db_path::AbstractString = joinpath(@__DIR__, "..", "data", "play_snapshot.sqlite"))
    mkpath(dirname(String(db_path)))
    backend = Recollect.sqlite_backend(String(db_path), PROFILE_SCHEMA)
    rapp = Recollect.RecollectApp(backend, PROFILE_SCHEMA; target = :edge)
    PROFILE_RECOLLECT_APP[] = rapp
    return rapp
end

function write_recollect_edge_bundle!(out_dir::AbstractString)
    v = Recollect.verify(PROFILE_SCHEMA; target = :edge)
    v["ok"] || error("Recollect schema verification failed: $(JSON.json(v["diagnostics"]))")
    mp = Recollect.plan(PROFILE_SCHEMA)
    mkpath(out_dir)

    fn_specs = Dict{String, Any}[
        Dict{String, Any}(
            "name" => "lookup_operator_by_email",
            "kind" => "query",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
        Dict{String, Any}(
            "name" => "check_gamertag",
            "kind" => "query",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
        Dict{String, Any}(
            "name" => "get_operator_profile",
            "kind" => "query",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
        Dict{String, Any}(
            "name" => "list_leaderboard",
            "kind" => "query",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
            "plan" => Dict{String, Any}(
                "table" => "operator_profile",
                "index" => "by_xp",
                "eq" => Any[],
                "order" => "desc",
                "limit" => 12,
            ),
        ),
        Dict{String, Any}(
            "name" => "list_recent_matches",
            "kind" => "query",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
        Dict{String, Any}(
            "name" => "register_operator",
            "kind" => "mutation",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
        Dict{String, Any}(
            "name" => "sign_in_operator",
            "kind" => "mutation",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
        Dict{String, Any}(
            "name" => "update_operator_identity",
            "kind" => "mutation",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
        Dict{String, Any}(
            "name" => "save_operator_prefs",
            "kind" => "mutation",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
        Dict{String, Any}(
            "name" => "record_match_result",
            "kind" => "mutation",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
    ]

    bundle = Dict{String, Any}(
        "format_version" => 1,
        "schema" => Recollect.schema_to_dict(PROFILE_SCHEMA),
        "schema_sha256" => Recollect.schema_sha256(PROFILE_SCHEMA),
        "migration" => Dict{String, Any}(
            "from_sha256" => mp.from_sha256,
            "to_sha256" => mp.to_sha256,
            "safety" => String(mp.safety),
            "ops" => [
                Dict{String, Any}(
                    "kind" => String(o.kind),
                    "safety" => String(o.safety),
                    "table" => o.table,
                    "payload" => o.payload,
                )
                for o in mp.ops
            ],
        ),
        "functions" => fn_specs,
    )

    out_path = joinpath(out_dir, "recollect.bundle.json")
    write(out_path, JSON.json(bundle))
    return out_path
end

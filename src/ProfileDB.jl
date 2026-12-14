# src/ProfileDB.jl
# Recollect.jl + SQLite operator profile, email verification, and match history schema.
# Local dev runs against WAL SQLite via Recollect.sqlite_backend; production builds emit
# dist/recollect.bundle.json for Snapshot.jl edge SQLite Durable Object hosting.

using Recollect
using SQLite
using JSON

@isdefined(send_verification_email) || include(joinpath(@__DIR__, "Mailer.jl"))

@table struct OperatorProfile
    id::Id{OperatorProfile}
    email::String
    gamertag::String
    clan_tag::String = "TF141"
    email_verified::Bool = false
    rank_xp::Int64 = 0
    kills::Int64 = 0
    deaths::Int64 = 0
    wins::Int64 = 0
    matches_played::Int64 = 0
    best_streak::Int64 = 0
    loadout_json::String = "[0,0,0,0,0]"
    options_json::String = "[2,0,0,1,8,0]"
    created_at::EpochMs
    last_seen_at::EpochMs

    @index by_email (email)
    @index by_gamertag (gamertag)
    @index by_xp (rank_xp)
end

@table struct MatchRecord
    id::Id{MatchRecord}
    operator_id::Id{OperatorProfile}
    gamertag::String
    map_name::String
    mode_name::String
    kills::Int64 = 0
    deaths::Int64 = 0
    score::Int64 = 0
    won::Bool = false
    played_at::EpochMs

    @index by_operator (operator_id, played_at)
end

@table struct EmailChallenge
    id::Id{EmailChallenge}
    email::String
    purpose::String
    code_hash::String
    gamertag_pending::String = ""
    clan_pending::String = "TF141"
    attempts::Int64 = 0
    expires_at::EpochMs
    consumed::Bool = false
    created_at::EpochMs

    @index by_email (email, created_at)
end

const PROFILE_SCHEMA = Recollect.Schema(OperatorProfile, MatchRecord, EmailChallenge)

const _EMAIL_RE = r"^[^\s@]+@[^\s@]+\.[^\s@]{2,}$"
const _GAMERTAG_RE = r"^[A-Z0-9][A-Z0-9_\-]{1,15}$"
const _CLAN_RE = r"^[A-Z0-9]{2,5}$"
const _OTP_EXPIRY_MS = Int64(10 * 60 * 1000)
const _OTP_MAX_ATTEMPTS = Int64(5)
const _OTP_COOLDOWN_MS_REF = Ref{Int64}(15_000)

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

function _normalize_purpose(raw::AbstractString)::String
    p = lowercase(strip(String(raw)))
    require(p == "register" || p == "signin",
        :invalid_purpose, "Verification purpose must be register or signin.")
    return p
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

const _MATCH_COOLDOWN_MS_REF = Ref{Int64}(15_000)

function _public_profile_dto(op::OperatorProfile)::Dict{String, Any}
    return Dict{String, Any}(
        "gamertag" => op.gamertag,
        "clan_tag" => op.clan_tag,
        "email_verified" => op.email_verified,
        "rank_xp" => op.rank_xp,
        "kills" => op.kills,
        "deaths" => op.deaths,
        "wins" => op.wins,
        "matches_played" => op.matches_played,
        "best_streak" => op.best_streak,
        "created_at" => op.created_at.ms,
        "last_seen_at" => op.last_seen_at.ms,
    )
end

function _require_operator_owner(ctx, target_id::Id{OperatorProfile})
    auth = ctx.auth
    auth === nothing && throw(RecollectError(:unauthenticated, "Sign in with email verification to modify your operator profile."; status = 401))
    if !auth.is_owner && auth.uid != target_id.val
        throw(RecollectError(:forbidden, "You can only access or modify your own operator profile."; status = 403))
    end
    return auth
end

@query auth = :public function lookup_operator_by_email(
    ctx::QueryCtx,
    email::String,
)::Vector{Dict{String, Any}}
    clean = lowercase(strip(email))
    (isempty(clean) || ncodeunits(clean) > 120 || !occursin(_EMAIL_RE, clean)) && return Dict{String, Any}[]
    rows = query(ctx, OperatorProfile, :by_email; eq = (clean,), limit = 1)
    return [_public_profile_dto(r) for r in rows]
end

@query auth = :public function check_gamertag(
    ctx::QueryCtx,
    gamertag::String,
)::Vector{Dict{String, Any}}
    clean = uppercase(replace(strip(gamertag), r"\s+" => "_"))
    (length(clean) < 2 || length(clean) > 16) && return Dict{String, Any}[]
    rows = query(ctx, OperatorProfile, :by_gamertag; eq = (clean,), limit = 1)
    return [_public_profile_dto(r) for r in rows]
end

@query auth = :public function get_current_operator(
    ctx::QueryCtx,
)::Union{Nothing, OperatorProfile}
    auth = ctx.auth
    (auth === nothing || isempty(auth.uid)) && return nothing
    return Base.get(ctx, OperatorProfile, Id{OperatorProfile}(auth.uid))
end

@query auth = :public function get_operator_profile(
    ctx::QueryCtx,
    operator_id::Id{OperatorProfile},
)::Vector{OperatorProfile}
    _require_operator_owner(ctx, operator_id)
    row = Base.get(ctx, OperatorProfile, operator_id)
    return row === nothing ? OperatorProfile[] : OperatorProfile[row]
end

@query auth = :public function list_leaderboard(
    ctx::QueryCtx,
)::Vector{Dict{String, Any}}
    rows = query(ctx, OperatorProfile, :by_xp; order = :desc, limit = 12)
    return [_public_profile_dto(r) for r in rows]
end

@query auth = :public function list_recent_matches(
    ctx::QueryCtx,
    operator_id::Id{OperatorProfile},
)::Vector{MatchRecord}
    _require_operator_owner(ctx, operator_id)
    return query(ctx, MatchRecord, :by_operator; eq = (operator_id,), order = :desc, limit = 10)
end

@mutation auth = :internal function _create_email_challenge(
    ctx::MutationCtx,
    email::String,
    purpose::String,
    code_hash::String;
    gamertag::String = "",
    clan_tag::String = "TF141",
)::EmailChallenge
    clean_email = _normalize_email(email)
    clean_purpose = _normalize_purpose(purpose)
    clean_tag = ""
    clean_clan = "TF141"

    if clean_purpose == "register"
        clean_tag = _normalize_gamertag(gamertag)
        clean_clan = _normalize_clan_tag(clan_tag)
        existing_email = query(ctx, OperatorProfile, :by_email; eq = (clean_email,), limit = 1)
        require(isempty(existing_email), :email_taken, "That email is already registered. Switch to Sign In.")
        existing_tag = query(ctx, OperatorProfile, :by_gamertag; eq = (clean_tag,), limit = 1)
        require(isempty(existing_tag), :gamertag_taken, "Gamertag is already taken. Pick another callsign.")
    else
        existing_email = query(ctx, OperatorProfile, :by_email; eq = (clean_email,), limit = 1)
        require(!isempty(existing_email), :not_found, "No operator found for that email. Create a gamertag first.")
        clean_tag = existing_email[1].gamertag
        clean_clan = existing_email[1].clan_tag
    end

    now_ms = now_utc_ms()
    cooldown = _OTP_COOLDOWN_MS_REF[]
    if cooldown > 0
        recent = query(ctx, EmailChallenge, :by_email; eq = (clean_email,), order = :desc, limit = 1)
        if !isempty(recent) && !recent[1].consumed
            elapsed = now_ms.ms - recent[1].created_at.ms
            if elapsed >= 0 && elapsed < cooldown
                wait_sec = Int(cld(cooldown - elapsed, 1000))
                throw(RecollectError(:rate_limited, "Code already sent. Wait $(wait_sec)s before requesting another."; status = 429))
            end
        end
    end

    return insert!(
        ctx,
        EmailChallenge;
        email = clean_email,
        purpose = clean_purpose,
        code_hash = code_hash,
        gamertag_pending = clean_tag,
        clan_pending = clean_clan,
        attempts = Int64(0),
        expires_at = EpochMs(now_ms.ms + _OTP_EXPIRY_MS),
        consumed = false,
        created_at = now_ms,
    )
end

@mutation auth = :internal function _complete_email_challenge(
    ctx::MutationCtx,
    email::String,
    purpose::String,
    digits::String,
)::Dict{String, Any}
    clean_email = _normalize_email(email)
    clean_purpose = _normalize_purpose(purpose)
    now_ms = now_utc_ms()

    recent = query(ctx, EmailChallenge, :by_email; eq = (clean_email,), order = :desc, limit = 6)
    ch = nothing
    for row in recent
        if row.purpose == clean_purpose && !row.consumed
            ch = row
            break
        end
    end
    require(ch !== nothing, :no_challenge, "No active verification code found. Request a new code.")

    if now_ms.ms > ch.expires_at.ms
        patch!(ctx, ch; consumed = true)
        return Dict{String, Any}(
            "verified" => false,
            "error_code" => "code_expired",
            "error_message" => "Verification code expired. Request a new code.",
        )
    end

    if ch.attempts >= _OTP_MAX_ATTEMPTS
        patch!(ctx, ch; consumed = true)
        return Dict{String, Any}(
            "verified" => false,
            "error_code" => "too_many_attempts",
            "error_message" => "Too many incorrect attempts. Request a new code.",
        )
    end

    if !verify_otp_code(ch.code_hash, clean_email, clean_purpose, digits)
        next_attempts = ch.attempts + Int64(1)
        remaining = max(Int64(0), _OTP_MAX_ATTEMPTS - next_attempts)
        patch!(ctx, ch; attempts = next_attempts, consumed = remaining == 0)
        return Dict{String, Any}(
            "verified" => false,
            "error_code" => remaining == 0 ? "too_many_attempts" : "invalid_code",
            "error_message" => remaining == 0 ?
                "Too many incorrect attempts. Request a new code." :
                "Incorrect verification code. $(remaining) attempt(s) left.",
            "remaining_attempts" => remaining,
        )
    end

    patch!(ctx, ch; consumed = true)

    if clean_purpose == "register"
        existing_email = query(ctx, OperatorProfile, :by_email; eq = (clean_email,), limit = 1)
        require(isempty(existing_email), :email_taken, "That email is already registered. Switch to Sign In.")
        existing_tag = query(ctx, OperatorProfile, :by_gamertag; eq = (ch.gamertag_pending,), limit = 1)
        require(isempty(existing_tag), :gamertag_taken, "Gamertag was claimed while verifying. Pick another callsign.")

        op = insert!(
            ctx,
            OperatorProfile;
            email = clean_email,
            gamertag = ch.gamertag_pending,
            clan_tag = ch.clan_pending,
            email_verified = true,
            created_at = now_ms,
            last_seen_at = now_ms,
        )
        return Dict{String, Any}(
            "verified" => true,
            "is_new" => true,
            "profile" => op,
        )
    end

    found = query(ctx, OperatorProfile, :by_email; eq = (clean_email,), limit = 1)
    require(!isempty(found), :not_found, "No operator found for that email. Create a gamertag first.")
    op = patch!(ctx, found[1]; email_verified = true, last_seen_at = now_ms)
    return Dict{String, Any}(
        "verified" => true,
        "is_new" => false,
        "profile" => op,
    )
end

@action auth = :public function request_email_code(
    ctx::ActionCtx,
    email::String,
    purpose::String;
    gamertag::String = "",
    clan_tag::String = "TF141",
)::Dict{String, Any}
    clean_email = _normalize_email(email)
    clean_purpose = _normalize_purpose(purpose)
    code = generate_otp_code()
    code_hash = hash_otp_code(clean_email, clean_purpose, code)

    ch = run_mutation(
        ctx,
        _create_email_challenge,
        clean_email,
        clean_purpose,
        code_hash;
        gamertag = gamertag,
        clan_tag = clan_tag,
    )

    delivery = send_verification_email(
        to = clean_email,
        code = code,
        purpose = clean_purpose,
        gamertag = ch.gamertag_pending,
        clan_tag = ch.clan_pending,
    )
    if !Bool(get(delivery, "ok", false))
        err_msg = String(get(delivery, "error", "Failed to send verification email."))
        throw(RecollectError(:email_send_failed, "Unable to send verification email: $err_msg"; status = 502))
    end

    out = Dict{String, Any}(
        "email" => clean_email,
        "purpose" => clean_purpose,
        "gamertag" => ch.gamertag_pending,
        "clan_tag" => ch.clan_pending,
        "expires_in_sec" => Int(_OTP_EXPIRY_MS ÷ 1000),
        "delivery" => String(get(delivery, "delivery", "sent")),
        "provider" => String(get(delivery, "provider", "resend")),
        "from" => String(get(delivery, "from", "")),
        "message_id" => String(get(delivery, "message_id", "")),
    )
    if out["delivery"] == "dev_outbox"
        out["dev_code"] = code
        out["outbox_url"] = String(get(delivery, "outbox_url", "/api/dev/outbox"))
    end
    return out
end

@action auth = :public function verify_and_complete_auth(
    ctx::ActionCtx,
    email::String,
    code::String,
    purpose::String,
)::Dict{String, Any}
    clean_email = _normalize_email(email)
    clean_purpose = _normalize_purpose(purpose)
    digits = replace(strip(String(code)), r"[^0-9]" => "")
    require(length(digits) == 6, :invalid_code, "Enter the 6-digit verification code from your email.")

    res = run_mutation(ctx, _complete_email_challenge, clean_email, clean_purpose, digits)

    if !Bool(get(res, "verified", false))
        ec = Symbol(String(get(res, "error_code", "invalid_code")))
        em = String(get(res, "error_message", "Invalid verification code."))
        throw(RecollectError(ec, em; status = 400))
    end

    profile = res["profile"]::OperatorProfile
    is_new = Bool(get(res, "is_new", false))
    welcome_delivery = "skipped"
    welcome_message_id = ""
    welcome_outbox_url = ""
    welcome_error = ""

    if is_new
        w = send_welcome_email(
            to = profile.email,
            gamertag = profile.gamertag,
            clan_tag = profile.clan_tag,
        )
        if Bool(get(w, "ok", false))
            welcome_delivery = String(get(w, "delivery", "sent"))
            welcome_message_id = String(get(w, "message_id", ""))
            welcome_outbox_url = String(get(w, "outbox_url", ""))
        else
            welcome_delivery = "failed"
            welcome_error = String(get(w, "error", "Welcome email failed."))
        end
    end

    out = Dict{String, Any}(
        "profile" => profile,
        "is_new" => is_new,
        "welcome_delivery" => welcome_delivery,
        "welcome_message_id" => welcome_message_id,
    )
    !isempty(welcome_outbox_url) && (out["welcome_outbox_url"] = welcome_outbox_url)
    !isempty(welcome_error) && (out["welcome_error"] = welcome_error)
    return out
end

@mutation auth = :public function register_operator(
    ctx::MutationCtx,
    email::String,
    gamertag::String;
    clan_tag::String = "TF141",
)::OperatorProfile
    throw(RecollectError(:otp_required, "Email verification is required to create an operator profile."; status = 403))
end

@mutation auth = :public function sign_in_operator(
    ctx::MutationCtx,
    email::String,
)::OperatorProfile
    throw(RecollectError(:otp_required, "Email verification is required to sign in."; status = 403))
end

@mutation auth = :public function update_operator_identity(
    ctx::MutationCtx,
    operator_id::Id{OperatorProfile},
    gamertag::String;
    clan_tag::String = "TF141",
)::OperatorProfile
    _require_operator_owner(ctx, operator_id)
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
    _require_operator_owner(ctx, operator_id)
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
    _require_operator_owner(ctx, operator_id)
    op = Base.get(ctx, OperatorProfile, operator_id)
    require(op !== nothing, :not_found, "Operator profile not found.")

    now_ms = now_utc_ms()
    cooldown = _MATCH_COOLDOWN_MS_REF[]
    recent = query(ctx, MatchRecord, :by_operator; eq = (operator_id,), order = :desc, limit = 60)
    if cooldown > 0 && !isempty(recent)
        elapsed = now_ms.ms - recent[1].played_at.ms
        if elapsed >= 0 && elapsed < cooldown
            throw(RecollectError(:rate_limited, "Match already recorded recently."; status = 429))
        end
    end

    k = clamp(kills, Int64(0), Int64(100))
    d = clamp(deaths, Int64(0), Int64(100))
    sc = clamp(score, Int64(0), Int64(25_000))
    st = clamp(best_streak, Int64(0), Int64(50))
    clean_map = _sanitize_label(map_name, "CONCOURSE", 32)
    clean_mode = _sanitize_label(mode_name, "FREE-FOR-ALL", 32)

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

    if length(recent) >= 50
        for old_m in recent[50:end]
            delete!(ctx, old_m)
        end
    end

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
            "name" => "get_current_operator",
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
            "name" => "request_email_code",
            "kind" => "action",
            "auth" => "public",
            "mode" => "play_snapshot_profiles",
        ),
        Dict{String, Any}(
            "name" => "verify_and_complete_auth",
            "kind" => "action",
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

# src/Mailer.jl
# Transactional email delivery for play.snapshot.show operator onboarding and sign-in.
# Sends live emails through Resend (POST https://api.resend.com/emails) whenever
# RESEND_API_KEY is configured in the environment. When running locally without
# RESEND_API_KEY, stores rendered emails in a local dev outbox exposed at
# GET /api/dev/outbox and marks delivery honestly as "dev_outbox".

using Downloads
using JSON
using Random
using SHA
using Dates

const _RESEND_ENDPOINT = "https://api.resend.com/emails"
const _DEFAULT_EMAIL_FROM = "play.snapshot <ops@mail.snapshot.show>"
const _DEFAULT_PUBLIC_APP_URL = "https://play.snapshot.show"

const _DEV_OUTBOX_LOCK = ReentrantLock()
const _DEV_OUTBOX = Dict{String, Any}[]
const _DEV_OUTBOX_MAX = 50

# Optional test transport hook: (url, headers, payload_json) -> (status::Int, body::String)
const _MAILER_TRANSPORT = Ref{Any}(nothing)

function _html_escape(s::AbstractString)::String
    out = replace(String(s), "&" => "&amp;")
    out = replace(out, "<" => "&lt;")
    out = replace(out, ">" => "&gt;")
    out = replace(out, "\"" => "&quot;")
    out = replace(out, "'" => "&#39;")
    return out
end

function _resend_api_key()::String
    return String(strip(get(ENV, "RESEND_API_KEY", "")))
end

function _email_from()::String
    v = String(strip(get(ENV, "EMAIL_FROM", "")))
    return isempty(v) ? _DEFAULT_EMAIL_FROM : v
end

function _public_app_url()::String
    v = strip(get(ENV, "PUBLIC_APP_URL", get(ENV, "SNAP_APP_URL", "")))
    return isempty(v) ? _DEFAULT_PUBLIC_APP_URL : String(rstrip(v, '/'))
end

function mailer_is_configured()::Bool
    return !isempty(_resend_api_key()) || _MAILER_TRANSPORT[] !== nothing
end

function mailer_status()::Dict{String, Any}
    live = !isempty(_resend_api_key())
    return Dict{String, Any}(
        "configured" => live,
        "provider" => live ? "resend" : "dev_outbox",
        "from" => _email_from(),
        "outbox_count" => lock(_DEV_OUTBOX_LOCK) do
            length(_DEV_OUTBOX)
        end,
    )
end

function dev_outbox_list()::Vector{Dict{String, Any}}
    return lock(_DEV_OUTBOX_LOCK) do
        return reverse(copy(_DEV_OUTBOX))
    end
end

function dev_outbox_get(id::AbstractString)::Union{Nothing, Dict{String, Any}}
    target = String(id)
    return lock(_DEV_OUTBOX_LOCK) do
        for item in _DEV_OUTBOX
            if get(item, "id", "") == target
                return item
            end
        end
        return nothing
    end
end

function dev_outbox_clear!()
    lock(_DEV_OUTBOX_LOCK) do
        empty!(_DEV_OUTBOX)
    end
    return nothing
end

function _record_dev_outbox!(entry::Dict{String, Any})
    lock(_DEV_OUTBOX_LOCK) do
        push!(_DEV_OUTBOX, entry)
        while length(_DEV_OUTBOX) > _DEV_OUTBOX_MAX
            popfirst!(_DEV_OUTBOX)
        end
    end
    return entry
end

function generate_otp_code()::String
    rng = Random.RandomDevice()
    n = rand(rng, 0:999999)
    return lpad(string(n), 6, '0')
end

function _otp_pepper()::String
    p = strip(get(ENV, "OTP_PEPPER", ""))
    !isempty(p) && return String(p)
    return String(strip(get(ENV, "SESSION_SECRET", "")))
end

function generate_otp_salt()::String
    rng = Random.RandomDevice()
    return bytes2hex(rand(rng, UInt8, 16))
end

function hash_otp_code(
    email::AbstractString,
    purpose::AbstractString,
    code::AbstractString;
    secret::AbstractString = _otp_pepper(),
    salt::AbstractString = "",
)::String
    clean_email = lowercase(strip(String(email)))
    clean_purpose = lowercase(strip(String(purpose)))
    clean_code = strip(String(code))
    sec = String(secret)
    if !isempty(sec)
        s = isempty(salt) ? generate_otp_salt() : String(salt)
        msg = "play.snapshot:v2:" * s * ":" * clean_email * ":" * clean_purpose * ":" * clean_code
        mac = SHA.hmac_sha256(Vector{UInt8}(codeunits(sec)), Vector{UInt8}(codeunits(msg)))
        return "v2:" * s * ":" * bytes2hex(mac)
    end
    material = "play.snapshot:v1:" * clean_email * ":" * clean_purpose * ":" * clean_code
    return bytes2hex(SHA.sha256(material))
end

function verify_otp_code(
    stored_hash::AbstractString,
    email::AbstractString,
    purpose::AbstractString,
    code::AbstractString;
    secret::AbstractString = _otp_pepper(),
)::Bool
    stored = String(stored_hash)
    isempty(stored) && return false
    if startswith(stored, "v2:")
        parts = split(stored, ':')
        (length(parts) == 3 && !isempty(parts[2]) && !isempty(parts[3])) || return false
        isempty(secret) && return false
        expected = hash_otp_code(email, purpose, code; secret = secret, salt = parts[2])
        return constant_time_equal(stored, expected)
    end
    expected_v1 = hash_otp_code(email, purpose, code; secret = "")
    return constant_time_equal(stored, expected_v1)
end

function constant_time_equal(a::AbstractString, b::AbstractString)::Bool
    ba = codeunits(String(a))
    bb = codeunits(String(b))
    length(ba) == length(bb) || return false
    diff = UInt8(0)
    @inbounds for i in eachindex(ba)
        diff |= xor(ba[i], bb[i])
    end
    return diff == UInt8(0)
end

function _render_email_shell(;
    kicker::String,
    title::String,
    body_html::String,
    footer_note::String,
)::String
    app_url = _html_escape(_public_app_url())
    return """<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>$(_html_escape(title))</title>
</head>
<body style="margin:0;padding:0;background-color:#13110e;color:#f3efe7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Inter,Helvetica,Arial,sans-serif;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background-color:#13110e;padding:32px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:520px;background-color:#1c1814;border:1px solid #352d24;border-radius:8px;overflow:hidden;">
          <tr>
            <td style="padding:22px 28px 18px 28px;border-bottom:1px solid #2e271f;">
              <div style="font-size:11px;letter-spacing:0.16em;text-transform:uppercase;color:#d6a954;font-weight:700;">$(_html_escape(kicker))</div>
              <div style="margin-top:6px;font-size:20px;font-weight:700;color:#f7f3eb;letter-spacing:-0.01em;">$(_html_escape(title))</div>
            </td>
          </tr>
          <tr>
            <td style="padding:24px 28px;font-size:15px;line-height:1.6;color:#d9d2c5;">
              $body_html
            </td>
          </tr>
          <tr>
            <td style="padding:16px 28px 22px 28px;border-top:1px solid #2e271f;font-size:12px;line-height:1.5;color:#938a7c;">
              $(_html_escape(footer_note))<br>
              <a href="$app_url" style="color:#d6a954;text-decoration:none;">$(_html_escape(replace(_public_app_url(), r"^https?://" => "")))</a>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>"""
end

function build_verification_email(;
    to::AbstractString,
    code::AbstractString,
    purpose::AbstractString,
    gamertag::AbstractString = "",
    clan_tag::AbstractString = "TF141",
)::Tuple{String, String, String}
    clean_code = strip(String(code))
    spaced_code = length(clean_code) == 6 ? (clean_code[1:3] * " " * clean_code[4:6]) : clean_code
    is_reg = lowercase(strip(String(purpose))) == "register"
    tag_label = isempty(strip(String(gamertag))) ? "" : "[$(strip(String(clan_tag)))] $(strip(String(gamertag)))"

    subject = is_reg ?
        "Your play.snapshot verification code: $clean_code" :
        "Your play.snapshot sign-in code: $clean_code"

    intro_text = if is_reg && !isempty(tag_label)
        "Enter this 6-digit code to verify your email and claim the operator callsign $tag_label on play.snapshot.show."
    elseif is_reg
        "Enter this 6-digit code to verify your email and finish setting up your play.snapshot.show operator profile."
    else
        "Enter this 6-digit code to sign in to your play.snapshot.show operator profile."
    end

    text = """$intro_text

Verification code: $clean_code

This code expires in 10 minutes. If you did not request this email, you can safely ignore it.

play.snapshot.show
"""

    body_html = """<p style="margin:0 0 18px 0;">$(_html_escape(intro_text))</p>
<div style="margin:20px 0;padding:18px 20px;background-color:#120f0c;border:1px solid #443829;border-radius:6px;text-align:center;">
  <div style="font-size:11px;letter-spacing:0.14em;text-transform:uppercase;color:#a59a89;margin-bottom:8px;">6-Digit Verification Code</div>
  <div style="font-family:'JetBrains Mono',ui-monospace,SFMono-Regular,Menlo,monospace;font-size:32px;font-weight:700;letter-spacing:0.18em;color:#f5d07a;">$(_html_escape(spaced_code))</div>
</div>
<p style="margin:0;font-size:13px;color:#a59a89;">This code expires in 10 minutes. Enter it on the sign-in screen to continue.</p>"""

    html = _render_email_shell(
        kicker = is_reg ? "OPERATOR VERIFICATION" : "OPERATOR SIGN-IN",
        title = is_reg ? "Verify your gamertag" : "Confirm your sign-in",
        body_html = body_html,
        footer_note = "If you did not request this code, ignore this message.",
    )
    return (subject, text, html)
end

function build_welcome_email(;
    to::AbstractString,
    gamertag::AbstractString,
    clan_tag::AbstractString = "TF141",
)::Tuple{String, String, String}
    clean_tag = uppercase(strip(String(gamertag)))
    clean_clan = uppercase(strip(String(clan_tag)))
    callsign = "[$clean_clan] $clean_tag"
    app_url = _public_app_url()

    subject = "Welcome to play.snapshot, $callsign"
    text = """Your operator profile is ready on play.snapshot.show.

Callsign: $callsign
Verified email: $(lowercase(strip(String(to))))
Storage: Recollect.jl SQLite

Your gamertag, loadouts, rank XP, and match history are now saved to your operator dossier. Return any time and sign in with this email to pick up where you left off.

Play now: $app_url

play.snapshot.show runs on WasmTarget.jl, Therapy.jl, Recollect.jl, and Snapshot.jl.
"""

    body_html = """<p style="margin:0 0 16px 0;">Your email is verified and your operator callsign is active on <strong>play.snapshot.show</strong>.</p>
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="margin:18px 0;background-color:#120f0c;border:1px solid #352d24;border-radius:6px;">
  <tr>
    <td style="padding:14px 18px;border-bottom:1px solid #262018;font-size:12px;color:#938a7c;text-transform:uppercase;letter-spacing:0.1em;">Callsign</td>
    <td style="padding:14px 18px;border-bottom:1px solid #262018;font-size:15px;font-weight:700;color:#f5d07a;text-align:right;font-family:'JetBrains Mono',ui-monospace,monospace;">$(_html_escape(callsign))</td>
  </tr>
  <tr>
    <td style="padding:14px 18px;border-bottom:1px solid #262018;font-size:12px;color:#938a7c;text-transform:uppercase;letter-spacing:0.1em;">Verified Email</td>
    <td style="padding:14px 18px;border-bottom:1px solid #262018;font-size:14px;color:#f3efe7;text-align:right;">$(_html_escape(lowercase(strip(String(to)))))</td>
  </tr>
  <tr>
    <td style="padding:14px 18px;font-size:12px;color:#938a7c;text-transform:uppercase;letter-spacing:0.1em;">Persistence</td>
    <td style="padding:14px 18px;font-size:14px;color:#b8d4a0;text-align:right;">Recollect.jl SQLite</td>
  </tr>
</table>
<p style="margin:0 0 20px 0;">Your loadouts, rank XP, and match history are tied to this profile. Sign in with this email from any browser to sync your dossier.</p>
<div style="margin:22px 0 8px 0;">
  <a href="$(_html_escape(app_url))" style="display:inline-block;padding:11px 22px;background-color:#d6a954;color:#17130e;font-weight:700;font-size:13px;letter-spacing:0.08em;text-transform:uppercase;text-decoration:none;border-radius:4px;">Launch Arena</a>
</div>"""

    html = _render_email_shell(
        kicker = "OPERATOR PROFILE ACTIVE",
        title = "Welcome, $callsign",
        body_html = body_html,
        footer_note = "Powered by WasmTarget.jl, Therapy.jl, Recollect.jl, and Snapshot.jl.",
    )
    return (subject, text, html)
end

function _send_via_resend(;
    to::String,
    from::String,
    subject::String,
    text::String,
    html::String,
    api_key::String,
)::Dict{String, Any}
    payload = JSON.json(Dict{String, Any}(
        "from" => from,
        "to" => String[to],
        "subject" => subject,
        "text" => text,
        "html" => html,
    ))
    headers = Pair{String, String}[
        "Authorization" => "Bearer " * api_key,
        "Content-Type" => "application/json",
        "User-Agent" => "play-snapshot/1.0",
    ]

    status = 0
    resp_body = ""
    if _MAILER_TRANSPORT[] !== nothing
        status, resp_body = _MAILER_TRANSPORT[](_RESEND_ENDPOINT, headers, payload)
    else
        out = IOBuffer()
        resp = Downloads.request(
            _RESEND_ENDPOINT;
            method = "POST",
            headers = headers,
            input = IOBuffer(payload),
            output = out,
            timeout = 10.0,
            throw = false,
        )
        if resp isa Downloads.RequestError
            return Dict{String, Any}(
                "ok" => false,
                "provider" => "resend",
                "status" => 502,
                "error" => "Email provider network error: " * String(resp.message),
            )
        end
        status = Int(resp.status)
        resp_body = String(take!(out))
    end

    parsed = nothing
    try
        parsed = JSON.parse(resp_body)
    catch
    end

    if status >= 200 && status < 300
        msg_id = parsed isa AbstractDict ? String(get(parsed, "id", "")) : ""
        return Dict{String, Any}(
            "ok" => true,
            "delivery" => "sent",
            "provider" => "resend",
            "from" => from,
            "message_id" => msg_id,
        )
    end

    err_detail = if parsed isa AbstractDict
        String(get(parsed, "message", get(parsed, "error", "Resend HTTP $status")))
    else
        "Resend HTTP $status"
    end
    return Dict{String, Any}(
        "ok" => false,
        "delivery" => "failed",
        "provider" => "resend",
        "status" => status,
        "error" => err_detail,
    )
end

function deliver_email(;
    kind::String,
    to::AbstractString,
    subject::String,
    text::String,
    html::String,
    code::AbstractString = "",
)::Dict{String, Any}
    clean_to = lowercase(strip(String(to)))
    from = _email_from()
    api_key = _resend_api_key()

    if !isempty(api_key) || _MAILER_TRANSPORT[] !== nothing
        return _send_via_resend(
            to = clean_to,
            from = from,
            subject = subject,
            text = text,
            html = html,
            api_key = isempty(api_key) ? "test_transport" : api_key,
        )
    end

    msg_id = "dev_" * bytes2hex(rand(Random.RandomDevice(), UInt8, 8))
    entry = Dict{String, Any}(
        "id" => msg_id,
        "kind" => kind,
        "to" => clean_to,
        "from" => from,
        "subject" => subject,
        "text" => text,
        "html" => html,
        "code" => String(code),
        "created_at" => string(Dates.now(Dates.UTC)) * "Z",
    )
    _record_dev_outbox!(entry)
    if get(ENV, "SNAP_QUIET_MAILER", "") != "1"
        @info "Local dev outbox captured email (set RESEND_API_KEY to send live)" kind=kind to=clean_to subject=subject id=msg_id
    end
    return Dict{String, Any}(
        "ok" => true,
        "delivery" => "dev_outbox",
        "provider" => "dev_outbox",
        "from" => from,
        "message_id" => msg_id,
        "outbox_url" => "/api/dev/outbox?id=" * msg_id * "&format=html",
    )
end

function send_verification_email(;
    to::AbstractString,
    code::AbstractString,
    purpose::AbstractString,
    gamertag::AbstractString = "",
    clan_tag::AbstractString = "TF141",
)::Dict{String, Any}
    subject, text, html = build_verification_email(
        to = to,
        code = code,
        purpose = purpose,
        gamertag = gamertag,
        clan_tag = clan_tag,
    )
    return deliver_email(
        kind = "verification_" * lowercase(strip(String(purpose))),
        to = to,
        subject = subject,
        text = text,
        html = html,
        code = strip(String(code)),
    )
end

function send_welcome_email(;
    to::AbstractString,
    gamertag::AbstractString,
    clan_tag::AbstractString = "TF141",
)::Dict{String, Any}
    subject, text, html = build_welcome_email(
        to = to,
        gamertag = gamertag,
        clan_tag = clan_tag,
    )
    return deliver_email(
        kind = "welcome",
        to = to,
        subject = subject,
        text = text,
        html = html,
    )
end

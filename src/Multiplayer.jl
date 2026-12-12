# Multiplayer.jl - Thread-safe binary WebSocket room server for play.snapshot
#
# Built on Therapy.jl's managed /ws WebSocket endpoint:
# - Control plane: JSON channel_message frames on channel "mp" (auto-subscribed
#   on WebSocket connect) or "room:<CODE>".
# - Data plane: Compact little-endian RFC 6455 binary frames via on_ws_binary
#   and broadcast_channel_binary:
#     C->S 0x01 (32 bytes): Player pose update
#     S->C 0x10 (4 + 32*N bytes): Room snapshot
#     C->S 0x02 (12 bytes): Hit claim (server-authoritative HP/kill validation)
#     S->C 0x11 (12 bytes): Authoritative damage/kill event

const MP_CONTROL_CHANNEL = "mp"
const MP_MAX_PLAYERS     = Int32(8)
const MP_MAP_COUNT       = Int32(3) # 0=Oil Yard, 1=Concourse, 2=Boneyard
const MP_MODE_COUNT      = Int32(4) # 0=FFA, 1=TDM, 2=Domination, 3=1v1
const MP_LOBBY_COUNTDOWN = 10.0

# Default ~30Hz snapshot throttle per room (bypassed immediately on state change)
const MP_SNAPSHOT_MIN_INTERVAL_NS = UInt64(33_000_000)

# Unambiguous uppercase alphanumeric alphabet for auto-generated 4-char room codes
const MP_ROOM_CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

# Binary packet type opcodes
const PKT_C2S_POSE     = UInt8(0x01) # 32 bytes
const PKT_C2S_HIT      = UInt8(0x02) # 12 bytes
const PKT_S2C_SNAPSHOT = UInt8(0x10) # 4 + 32*count bytes
const PKT_S2C_HIT_EV   = UInt8(0x11) # 12 bytes

# Player pose flag bits (UInt8)
const MP_FLAG_FIRING = UInt8(0x01) # bit 0
const MP_FLAG_ADS    = UInt8(0x02) # bit 1
const MP_FLAG_CROUCH = UInt8(0x04) # bit 2
const MP_FLAG_PRONE  = UInt8(0x08) # bit 3
const MP_FLAG_DEAD   = UInt8(0x10) # bit 4

# Hit claim / damage event flag bits (UInt8)
const MP_HIT_HEADSHOT = UInt8(0x01) # bit 0
const MP_HIT_WALLBANG = UInt8(0x02) # bit 1
const MP_HIT_KILLED   = UInt8(0x04) # bit 2 (S->C 0x11)

# Grace window (ns) after authoritative PvP damage during which stale C->S 0x01
# pose frames cannot overwrite the reduced server HP upward.
const MP_DAMAGE_AUTHORITY_WINDOW_NS = UInt64(500_000_000)

# Server-side PvP hit-claim sanity bounds (max 3D engagement distance + rolling 1.0s burst cap)
const MP_MAX_HIT_RANGE_M     = 180.0f0
const MP_HIT_RATE_WINDOW_SEC = 1.0
const MP_MAX_HITS_PER_WINDOW = Int32(24)

mutable struct MPPlayer
    conn_id::String
    slot::Int32
    callsign::String
    team::Int32 # 1 = Team A, 2 = Team B
    kills::Int32
    deaths::Int32
    alive::Bool
    x::Float32
    y::Float32
    z::Float32
    yaw::Float32
    pitch::Float32
    hp::Float32
    weap::UInt8
    flags::UInt8
    last_damage_ns::UInt64
    last_hit_ts::Float64
    hit_burst_count::Int32
end

function MPPlayer(
    conn_id::String, slot::Int32, callsign::String, team::Int32,
    kills::Int32, deaths::Int32, alive::Bool,
    x::Float32, y::Float32, z::Float32, yaw::Float32, pitch::Float32,
    hp::Float32, weap::UInt8, flags::UInt8, last_damage_ns::UInt64,
)
    return MPPlayer(
        conn_id, slot, callsign, team, kills, deaths, alive,
        x, y, z, yaw, pitch, hp, weap, flags, last_damage_ns,
        0.0, Int32(0),
    )
end

mutable struct MPRoom
    room_id::String
    is_private::Bool
    host_conn_id::String
    map_id::Int32
    mode_id::Int32
    score_limit::Int32
    bot_count::Int32
    state::Symbol # :lobby or :playing
    countdown::Float64
    countdown_started_at::Float64
    vote_skips::Set{String}
    players::Dict{String, MPPlayer}   # conn_id => MPPlayer
    slot_to_conn::Dict{Int32, String} # slot (1..8) => conn_id
    last_snapshot_ns::UInt64
end

# Global thread-safe registries (all state mutations guarded by _MP_LOCK).
# Socket I/O and Therapy._WS_LOCK calls always happen OUTSIDE _MP_LOCK.
const _MP_LOCK           = ReentrantLock()
const MP_ROOMS           = Dict{String, MPRoom}()
const MP_CONN_ROOM       = Dict{String, String}()
const MP_INITIALIZED     = Ref{Bool}(false)
const MP_TICKER_RUNNING  = Ref{Bool}(false)
const MP_ASYNC_BROADCAST = Ref{Bool}(false)
const MP_SNAPSHOT_MIN_NS = Ref{UInt64}(MP_SNAPSHOT_MIN_INTERVAL_NS)

# -----------------------------------------------------------------------------
# Internal helpers
# -----------------------------------------------------------------------------

@inline function _mp_room_channel(room_id::AbstractString)::String
    return "room:" * String(room_id)
end

@inline function _mp_default_score_limit(mode_id::Int32)::Int32
    if mode_id == Int32(1) # TDM
        return Int32(50)
    elseif mode_id == Int32(2) # Domination
        return Int32(100)
    elseif mode_id == Int32(3) # 1v1
        return Int32(15)
    end
    return Int32(30) # FFA
end

@inline function _mp_is_hostile(mode_id::Int32, team_a::Int32, team_b::Int32)::Bool
    if mode_id == Int32(0) || mode_id == Int32(3)
        return true
    end
    return team_a != team_b
end

function _mp_opt_int32(d::AbstractDict, key::String)::Union{Int32, Nothing}
    haskey(d, key) || return nothing
    v = d[key]
    v === nothing && return nothing
    if v isa Integer
        return Int32(v)
    elseif v isa AbstractFloat && isfinite(v)
        return Int32(round(Int, v))
    elseif v isa AbstractString
        parsed = tryparse(Int32, strip(String(v)))
        return parsed
    end
    return nothing
end

function _mp_opt_bool(d::AbstractDict, key::String, default::Bool = false)::Bool
    haskey(d, key) || return default
    v = d[key]
    v isa Bool && return v
    if v isa Integer
        return v != 0
    elseif v isa AbstractString
        s = lowercase(strip(String(v)))
        return s == "true" || s == "1" || s == "yes"
    end
    return default
end

function _mp_sanitize_callsign(raw)::String
    raw === nothing && return "OPERATOR"
    s = uppercase(strip(String(raw)))
    buf = IOBuffer()
    n = 0
    for c in s
        code = UInt32(c)
        if 0x20 <= code <= 0x7e
            write(buf, c)
            n += 1
            n >= 16 && break
        end
    end
    out = strip(String(take!(buf)))
    return isempty(out) ? "OPERATOR" : String(out)
end

function _mp_generate_code_locked()::String
    chars = MP_ROOM_CODE_ALPHABET
    nchars = length(chars)
    for _ in 1:128
        code = String([chars[rand(1:nchars)] for _ in 1:4])
        if code != "PUBLIC" && !haskey(MP_ROOMS, code)
            return code
        end
    end
    # Fallback using monotonic nanosecond mix if random loop collided
    seed = time_ns()
    code = String([chars[Int((seed >> (5 * (i - 1))) % UInt64(nchars)) + 1] for i in 1:4])
    return haskey(MP_ROOMS, code) ? "P" * code[2:4] : code
end

function _mp_sanitize_room_code_locked(raw, is_private::Bool)::String
    clean = ""
    if raw !== nothing
        s = uppercase(strip(String(raw)))
        buf = IOBuffer()
        for c in s
            if ('A' <= c <= 'Z') || ('0' <= c <= '9') || c == '-'
                write(buf, c)
            end
        end
        clean = strip(String(take!(buf)), '-')
    end
    if !is_private && (isempty(clean) || clean == "PUBLIC")
        return "PUBLIC"
    end
    if is_private && (isempty(clean) || clean == "PUBLIC" || clean == "AUTO" || clean == "NEW")
        return _mp_generate_code_locked()
    end
    if clean == "PUBLIC"
        return "PUBLIC"
    end
    return length(clean) > 12 ? clean[1:12] : clean
end

function _mp_pick_slot_locked(room::MPRoom)::Int32
    for s in Int32(1):MP_MAX_PLAYERS
        if !haskey(room.slot_to_conn, s)
            return s
        end
    end
    return Int32(0)
end

function _mp_pick_team_locked(room::MPRoom)::Int32
    cnt_a = 0
    cnt_b = 0
    for p in values(room.players)
        if p.team == Int32(1)
            cnt_a += 1
        else
            cnt_b += 1
        end
    end
    return cnt_a <= cnt_b ? Int32(1) : Int32(2)
end

function _mp_host_slot_locked(room::MPRoom)::Int32
    host = get(room.players, room.host_conn_id, nothing)
    return host === nothing ? Int32(0) : host.slot
end

function _mp_sorted_players_locked(room::MPRoom)::Vector{MPPlayer}
    plist = collect(values(room.players))
    sort!(plist; by = p -> p.slot)
    return plist
end

function _mp_players_json_locked(room::MPRoom)::Vector{Dict{String, Any}}
    plist = _mp_sorted_players_locked(room)
    out = Vector{Dict{String, Any}}(undef, length(plist))
    for (i, p) in enumerate(plist)
        out[i] = Dict{String, Any}(
            "slot" => Int(p.slot),
            "callsign" => p.callsign,
            "team" => Int(p.team),
            "kills" => Int(p.kills),
            "deaths" => Int(p.deaths),
            "alive" => p.alive,
            "isHost" => (p.conn_id == room.host_conn_id),
        )
    end
    return out
end

function _mp_room_info_dict_locked(room::MPRoom)::Dict{String, Any}
    n_players = length(room.players)
    vote_needed = cld(max(1, n_players), 2)
    return Dict{String, Any}(
        "type" => "room_info",
        "room" => room.room_id,
        "isPrivate" => room.is_private,
        "mapId" => Int(room.map_id),
        "modeId" => Int(room.mode_id),
        "scoreLimit" => Int(room.score_limit),
        "bots" => Int(room.bot_count),
        "state" => String(room.state),
        "countdown" => round(room.countdown; digits = 1),
        "hostSlot" => Int(_mp_host_slot_locked(room)),
        "voteSkips" => length(room.vote_skips),
        "voteNeeded" => vote_needed,
        "players" => _mp_players_json_locked(room),
    )
end

function _mp_joined_dict_locked(room::MPRoom, player::MPPlayer)::Dict{String, Any}
    n_players = length(room.players)
    vote_needed = cld(max(1, n_players), 2)
    return Dict{String, Any}(
        "type" => "joined",
        "room" => room.room_id,
        "isPrivate" => room.is_private,
        "slot" => Int(player.slot),
        "team" => Int(player.team),
        "mapId" => Int(room.map_id),
        "modeId" => Int(room.mode_id),
        "scoreLimit" => Int(room.score_limit),
        "bots" => Int(room.bot_count),
        "state" => String(room.state),
        "countdown" => round(room.countdown; digits = 1),
        "isHost" => (player.conn_id == room.host_conn_id),
        "hostSlot" => Int(_mp_host_slot_locked(room)),
        "voteSkips" => length(room.vote_skips),
        "voteNeeded" => vote_needed,
        "players" => _mp_players_json_locked(room),
    )
end

function _mp_match_start_dict_locked(room::MPRoom)::Dict{String, Any}
    return Dict{String, Any}(
        "type" => "match_start",
        "room" => room.room_id,
        "mapId" => Int(room.map_id),
        "modeId" => Int(room.mode_id),
        "scoreLimit" => Int(room.score_limit),
        "bots" => Int(room.bot_count),
    )
end

function _mp_reset_room_for_match_locked!(room::MPRoom)
    room.state = :playing
    room.countdown = 0.0
    empty!(room.vote_skips)
    for p in values(room.players)
        p.kills = Int32(0)
        p.deaths = Int32(0)
        p.hp = 100.0f0
        p.alive = true
        p.flags &= ~MP_FLAG_DEAD
        p.last_damage_ns = UInt64(0)
        p.last_hit_ts = 0.0
        p.hit_burst_count = Int32(0)
    end
    return nothing
end

function _mp_remove_player_locked!(conn_id::String)
    room_id = pop!(MP_CONN_ROOM, conn_id, nothing)
    room_id === nothing && return (nothing, nothing)

    room = get(MP_ROOMS, room_id, nothing)
    room === nothing && return (room_id, nothing)

    player = pop!(room.players, conn_id, nothing)
    if player !== nothing
        delete!(room.slot_to_conn, player.slot)
    end
    delete!(room.vote_skips, conn_id)

    if isempty(room.players)
        delete!(MP_ROOMS, room_id)
        return (room_id, nothing)
    end

    # Promote lowest-slot remaining player if host left
    if room.host_conn_id == conn_id || !haskey(room.players, room.host_conn_id)
        plist = _mp_sorted_players_locked(room)
        room.host_conn_id = plist[1].conn_id
    end

    return (room_id, _mp_room_info_dict_locked(room))
end

# -----------------------------------------------------------------------------
# Compact little-endian binary codec
# -----------------------------------------------------------------------------

@inline function _mp_write_u16_le!(buf::Vector{UInt8}, pos::Int, v::UInt16)
    @inbounds buf[pos]     = UInt8(v & 0x00ff)
    @inbounds buf[pos + 1] = UInt8((v >> 8) & 0x00ff)
    return nothing
end

@inline function _mp_write_i16_le!(buf::Vector{UInt8}, pos::Int, v::Int16)
    return _mp_write_u16_le!(buf, pos, reinterpret(UInt16, v))
end

@inline function _mp_write_u32_le!(buf::Vector{UInt8}, pos::Int, v::UInt32)
    @inbounds buf[pos]     = UInt8(v & 0x000000ff)
    @inbounds buf[pos + 1] = UInt8((v >> 8) & 0x000000ff)
    @inbounds buf[pos + 2] = UInt8((v >> 16) & 0x000000ff)
    @inbounds buf[pos + 3] = UInt8((v >> 24) & 0x000000ff)
    return nothing
end

@inline function _mp_write_f32_le!(buf::Vector{UInt8}, pos::Int, v::Float32)
    return _mp_write_u32_le!(buf, pos, reinterpret(UInt32, v))
end

@inline function _mp_read_u16_le(buf::AbstractVector{UInt8}, pos::Int)::UInt16
    @inbounds return UInt16(buf[pos]) | (UInt16(buf[pos + 1]) << 8)
end

@inline function _mp_read_i16_le(buf::AbstractVector{UInt8}, pos::Int)::Int16
    return reinterpret(Int16, _mp_read_u16_le(buf, pos))
end

@inline function _mp_read_u32_le(buf::AbstractVector{UInt8}, pos::Int)::UInt32
    @inbounds return UInt32(buf[pos]) |
                     (UInt32(buf[pos + 1]) << 8) |
                     (UInt32(buf[pos + 2]) << 16) |
                     (UInt32(buf[pos + 3]) << 24)
end

@inline function _mp_read_f32_le(buf::AbstractVector{UInt8}, pos::Int)::Float32
    return reinterpret(Float32, _mp_read_u32_le(buf, pos))
end

"""
    encode_pose_packet(slot, weap, flags, x, y, z, yaw, pitch, hp, kills, deaths) -> Vector{UInt8}

Encode a C->S 0x01 Player Pose Update packet (32 bytes, little-endian):
  0:      0x01
  1:      slot::UInt8
  2:      weap::UInt8
  3:      flags::UInt8 (bit0=fire, bit1=ads, bit2=crouch, bit3=prone, bit4=dead)
  4..7:   x::Float32
  8..11:  y::Float32
  12..15: z::Float32
  16..19: yaw::Float32
  20..23: pitch::Float32
  24..27: hp::Float32
  28..29: kills::Int16
  30..31: deaths::Int16
"""
function encode_pose_packet(
    slot::Integer,
    weap::Integer,
    flags::Integer,
    x::Real,
    y::Real,
    z::Real,
    yaw::Real,
    pitch::Real,
    hp::Real,
    kills::Integer = 0,
    deaths::Integer = 0,
)::Vector{UInt8}
    buf = Vector{UInt8}(undef, 32)
    @inbounds begin
        buf[1] = PKT_C2S_POSE
        buf[2] = UInt8(slot)
        buf[3] = UInt8(weap)
        buf[4] = UInt8(flags)
    end
    _mp_write_f32_le!(buf, 5, Float32(x))
    _mp_write_f32_le!(buf, 9, Float32(y))
    _mp_write_f32_le!(buf, 13, Float32(z))
    _mp_write_f32_le!(buf, 17, Float32(yaw))
    _mp_write_f32_le!(buf, 21, Float32(pitch))
    _mp_write_f32_le!(buf, 25, Float32(hp))
    _mp_write_i16_le!(buf, 29, Int16(clamp(kills, typemin(Int16), typemax(Int16))))
    _mp_write_i16_le!(buf, 31, Int16(clamp(deaths, typemin(Int16), typemax(Int16))))
    return buf
end

function decode_pose_packet(data::AbstractVector{UInt8})
    length(data) >= 32 || throw(ArgumentError("Pose packet requires >= 32 bytes, got $(length(data))"))
    @inbounds pkt_type = data[1]
    pkt_type == PKT_C2S_POSE || throw(ArgumentError("Expected 0x01 pose packet, got 0x$(string(pkt_type; base=16, pad=2))"))
    @inbounds return (
        type = pkt_type,
        slot = data[2],
        weap = data[3],
        flags = data[4],
        x = _mp_read_f32_le(data, 5),
        y = _mp_read_f32_le(data, 9),
        z = _mp_read_f32_le(data, 13),
        yaw = _mp_read_f32_le(data, 17),
        pitch = _mp_read_f32_le(data, 21),
        hp = _mp_read_f32_le(data, 25),
        kills = _mp_read_i16_le(data, 29),
        deaths = _mp_read_i16_le(data, 31),
    )
end

"""
    encode_snapshot_packet(room::MPRoom) -> Vector{UInt8}

Encode an S->C 0x10 Room Snapshot packet (4 + 32*count bytes, little-endian):
  Header (4 bytes): [0x10, count::UInt8, map_id::UInt8, mode_id::UInt8]
  Per player (32 bytes, sorted by slot ascending):
    +0:      slot::UInt8
    +1:      team::UInt8
    +2:      weap::UInt8
    +3:      flags::UInt8
    +4..+7:  x::Float32
    +8..+11: y::Float32
    +12..+15: z::Float32
    +16..+19: yaw::Float32
    +20..+23: pitch::Float32
    +24..+27: hp::Float32
    +28..+29: kills::Int16
    +30..+31: deaths::Int16
"""
function encode_snapshot_packet(room::MPRoom)::Vector{UInt8}
    plist = _mp_sorted_players_locked(room)
    n = min(length(plist), Int(MP_MAX_PLAYERS))
    buf = Vector{UInt8}(undef, 4 + n * 32)
    @inbounds begin
        buf[1] = PKT_S2C_SNAPSHOT
        buf[2] = UInt8(n)
        buf[3] = UInt8(clamp(room.map_id, Int32(0), Int32(255)))
        buf[4] = UInt8(clamp(room.mode_id, Int32(0), Int32(255)))
    end
    for i in 1:n
        p = plist[i]
        off = 5 + (i - 1) * 32
        @inbounds begin
            buf[off]     = UInt8(clamp(p.slot, Int32(0), Int32(255)))
            buf[off + 1] = UInt8(clamp(p.team, Int32(0), Int32(255)))
            buf[off + 2] = p.weap
            buf[off + 3] = p.flags
        end
        _mp_write_f32_le!(buf, off + 4, p.x)
        _mp_write_f32_le!(buf, off + 8, p.y)
        _mp_write_f32_le!(buf, off + 12, p.z)
        _mp_write_f32_le!(buf, off + 16, p.yaw)
        _mp_write_f32_le!(buf, off + 20, p.pitch)
        _mp_write_f32_le!(buf, off + 24, p.hp)
        _mp_write_i16_le!(buf, off + 28, Int16(clamp(p.kills, typemin(Int16), typemax(Int16))))
        _mp_write_i16_le!(buf, off + 30, Int16(clamp(p.deaths, typemin(Int16), typemax(Int16))))
    end
    return buf
end

function decode_snapshot_packet(data::AbstractVector{UInt8})
    length(data) >= 4 || throw(ArgumentError("Snapshot packet requires >= 4 bytes, got $(length(data))"))
    @inbounds begin
        pkt_type = data[1]
        count = Int(data[2])
        map_id = data[3]
        mode_id = data[4]
    end
    pkt_type == PKT_S2C_SNAPSHOT || throw(ArgumentError("Expected 0x10 snapshot packet, got 0x$(string(pkt_type; base=16, pad=2))"))
    expected = 4 + count * 32
    length(data) >= expected || throw(ArgumentError("Snapshot packet truncated: expected $expected bytes, got $(length(data))"))

    players = Vector{NamedTuple}(undef, count)
    for i in 1:count
        off = 5 + (i - 1) * 32
        @inbounds players[i] = (
            slot = data[off],
            team = data[off + 1],
            weap = data[off + 2],
            flags = data[off + 3],
            x = _mp_read_f32_le(data, off + 4),
            y = _mp_read_f32_le(data, off + 8),
            z = _mp_read_f32_le(data, off + 12),
            yaw = _mp_read_f32_le(data, off + 16),
            pitch = _mp_read_f32_le(data, off + 20),
            hp = _mp_read_f32_le(data, off + 24),
            kills = _mp_read_i16_le(data, off + 28),
            deaths = _mp_read_i16_le(data, off + 30),
        )
    end
    return (
        type = pkt_type,
        count = UInt8(count),
        map_id = map_id,
        mode_id = mode_id,
        players = players,
    )
end

"""
    encode_hit_claim_packet(shooter_slot, target_slot, flags, dmg, weap) -> Vector{UInt8}

Encode a C->S 0x02 Hit Claim packet (12 bytes, little-endian):
  0:    0x02
  1:    shooter_slot::UInt8
  2:    target_slot::UInt8
  3:    flags::UInt8 (bit0=headshot, bit1=wallbang)
  4..7: dmg::Float32
  8:    weap::UInt8
  9..11: 0x00, 0x00, 0x00
"""
function encode_hit_claim_packet(
    shooter_slot::Integer,
    target_slot::Integer,
    flags::Integer,
    dmg::Real,
    weap::Integer,
)::Vector{UInt8}
    buf = zeros(UInt8, 12)
    @inbounds begin
        buf[1] = PKT_C2S_HIT
        buf[2] = UInt8(shooter_slot)
        buf[3] = UInt8(target_slot)
        buf[4] = UInt8(flags)
    end
    _mp_write_f32_le!(buf, 5, Float32(dmg))
    @inbounds buf[9] = UInt8(weap)
    return buf
end

function decode_hit_claim_packet(data::AbstractVector{UInt8})
    length(data) >= 12 || throw(ArgumentError("Hit claim packet requires >= 12 bytes, got $(length(data))"))
    @inbounds pkt_type = data[1]
    pkt_type == PKT_C2S_HIT || throw(ArgumentError("Expected 0x02 hit claim packet, got 0x$(string(pkt_type; base=16, pad=2))"))
    @inbounds return (
        type = pkt_type,
        shooter_slot = data[2],
        target_slot = data[3],
        flags = data[4],
        dmg = _mp_read_f32_le(data, 5),
        weap = data[9],
    )
end

"""
    encode_hit_event_packet(shooter_slot, target_slot, flags, dmg, new_hp, weap, shooter_kills, target_deaths) -> Vector{UInt8}

Encode an S->C 0x11 Damage/Kill Event packet (12 bytes, little-endian):
  0:    0x11
  1:    shooter_slot::UInt8
  2:    target_slot::UInt8
  3:    flags::UInt8 (bit0=headshot, bit1=wallbang, bit2=killed)
  4..7: dmg::Float32
  8:    new_hp::UInt8
  9:    weap::UInt8
  10:   shooter_kills::UInt8
  11:   target_deaths::UInt8
"""
function encode_hit_event_packet(
    shooter_slot::Integer,
    target_slot::Integer,
    flags::Integer,
    dmg::Real,
    new_hp::Integer,
    weap::Integer,
    shooter_kills::Integer,
    target_deaths::Integer,
)::Vector{UInt8}
    buf = Vector{UInt8}(undef, 12)
    @inbounds begin
        buf[1] = PKT_S2C_HIT_EV
        buf[2] = UInt8(shooter_slot)
        buf[3] = UInt8(target_slot)
        buf[4] = UInt8(flags)
    end
    _mp_write_f32_le!(buf, 5, Float32(dmg))
    @inbounds begin
        buf[9]  = UInt8(clamp(new_hp, 0, 255))
        buf[10] = UInt8(clamp(weap, 0, 255))
        buf[11] = UInt8(clamp(shooter_kills, 0, 255))
        buf[12] = UInt8(clamp(target_deaths, 0, 255))
    end
    return buf
end

function decode_hit_event_packet(data::AbstractVector{UInt8})
    length(data) >= 12 || throw(ArgumentError("Hit event packet requires >= 12 bytes, got $(length(data))"))
    @inbounds pkt_type = data[1]
    pkt_type == PKT_S2C_HIT_EV || throw(ArgumentError("Expected 0x11 hit event packet, got 0x$(string(pkt_type; base=16, pad=2))"))
    @inbounds return (
        type = pkt_type,
        shooter_slot = data[2],
        target_slot = data[3],
        flags = data[4],
        dmg = _mp_read_f32_le(data, 5),
        new_hp = data[9],
        weap = data[10],
        shooter_kills = data[11],
        target_deaths = data[12],
    )
end

# -----------------------------------------------------------------------------
# JSON Control Message Handlers
# -----------------------------------------------------------------------------

function mp_handle_join!(conn::Therapy.WSConnection, payload::AbstractDict)
    is_private = _mp_opt_bool(payload, "isPrivate", false)
    raw_room = get(payload, "room", nothing)
    callsign = _mp_sanitize_callsign(get(payload, "callsign", "OPERATOR"))

    old_room_id = nothing
    old_room_info = nothing
    room_id = ""
    joined_msg = nothing
    room_info_msg = nothing
    err_msg = nothing

    lock(_MP_LOCK) do
        # If already in a room, leave it cleanly first (unless re-joining same code)
        existing_room_id = get(MP_CONN_ROOM, conn.id, nothing)
        target_code = _mp_sanitize_room_code_locked(raw_room, is_private)

        if existing_room_id !== nothing && existing_room_id == target_code
            room = get(MP_ROOMS, existing_room_id, nothing)
            if room !== nothing && haskey(room.players, conn.id)
                player = room.players[conn.id]
                player.callsign = callsign
                room_id = room.room_id
                joined_msg = _mp_joined_dict_locked(room, player)
                room_info_msg = _mp_room_info_dict_locked(room)
                return nothing
            end
        end

        if existing_room_id !== nothing
            old_room_id, old_room_info = _mp_remove_player_locked!(conn.id)
        end

        # Auto-overflow Public rooms when full (PUBLIC -> PUBLIC-2, PUBLIC-3, ...)
        if !is_private && target_code == "PUBLIC"
            cand = "PUBLIC"
            overflow_idx = 2
            while true
                r_chk = get(MP_ROOMS, cand, nothing)
                if r_chk === nothing || length(r_chk.players) < Int(MP_MAX_PLAYERS)
                    target_code = cand
                    break
                end
                cand = "PUBLIC-" * string(overflow_idx)
                overflow_idx += 1
            end
        end

        room = get(MP_ROOMS, target_code, nothing)
        if room === nothing
            init_mode = Int32(0)
            room_is_priv = is_private || !startswith(target_code, "PUBLIC")
            init_bots = room_is_priv ? Int32(0) : (init_mode == Int32(3) ? Int32(1) : Int32(6))
            room = MPRoom(
                target_code,
                room_is_priv,
                conn.id,
                Int32(0),
                init_mode,
                _mp_default_score_limit(init_mode),
                init_bots,
                :lobby,
                MP_LOBBY_COUNTDOWN,
                time(),
                Set{String}(),
                Dict{String, MPPlayer}(),
                Dict{Int32, String}(),
                UInt64(0),
            )
            MP_ROOMS[target_code] = room
        end

        slot = _mp_pick_slot_locked(room)
        if slot == Int32(0)
            err_msg = "Room $(room.room_id) is full (max $(Int(MP_MAX_PLAYERS)) players)"
            return nothing
        end

        team = _mp_pick_team_locked(room)
        player = MPPlayer(
            conn.id,
            slot,
            callsign,
            team,
            Int32(0),
            Int32(0),
            true,
            0.0f0,
            0.0f0,
            0.0f0,
            0.0f0,
            0.0f0,
            100.0f0,
            UInt8(0),
            UInt8(0),
            UInt64(0),
            0.0,
            Int32(0),
        )
        room.players[conn.id] = player
        room.slot_to_conn[slot] = conn.id
        MP_CONN_ROOM[conn.id] = room.room_id

        room_id = room.room_id
        joined_msg = _mp_joined_dict_locked(room, player)
        room_info_msg = _mp_room_info_dict_locked(room)
        return nothing
    end

    # Perform all Therapy channel/socket I/O outside _MP_LOCK
    if old_room_id !== nothing
        Therapy.unsubscribe(conn, _mp_room_channel(old_room_id))
        if old_room_info !== nothing
            Therapy.broadcast_channel(_mp_room_channel(old_room_id), old_room_info; async = MP_ASYNC_BROADCAST[])
        end
    end

    if err_msg !== nothing
        Therapy.send_ws_message(conn, Dict("type" => "error", "message" => err_msg))
        return nothing
    end

    ch = _mp_room_channel(room_id)
    sub_ok = Therapy.subscribe(conn, ch)
    if !sub_ok && conn.socket !== nothing
        # Socket closed mid-join; clean up immediately so no ghost slot remains
        mp_handle_disconnect!(conn)
        return nothing
    end

    if joined_msg !== nothing
        Therapy.send_ws_message(conn, joined_msg)
    end
    if room_info_msg !== nothing
        Therapy.broadcast_channel(ch, room_info_msg; async = MP_ASYNC_BROADCAST[])
    end
    return joined_msg
end

function mp_handle_vote_skip!(conn::Therapy.WSConnection)
    room_id = nothing
    room_info_msg = nothing

    lock(_MP_LOCK) do
        rid = get(MP_CONN_ROOM, conn.id, nothing)
        rid === nothing && return nothing
        room = get(MP_ROOMS, rid, nothing)
        room === nothing && return nothing
        haskey(room.players, conn.id) || return nothing

        if conn.id in room.vote_skips
            delete!(room.vote_skips, conn.id)
        else
            push!(room.vote_skips, conn.id)
        end

        if length(room.vote_skips) * 2 >= max(1, length(room.players))
            room.map_id = Int32((room.map_id + Int32(1)) % MP_MAP_COUNT)
            empty!(room.vote_skips)
            room.countdown = MP_LOBBY_COUNTDOWN
            room.countdown_started_at = time()
        end

        room_id = room.room_id
        room_info_msg = _mp_room_info_dict_locked(room)
        return nothing
    end

    if room_id !== nothing && room_info_msg !== nothing
        Therapy.broadcast_channel(_mp_room_channel(room_id), room_info_msg; async = MP_ASYNC_BROADCAST[])
    end
    return room_info_msg
end

function mp_handle_set_rules!(conn::Therapy.WSConnection, payload::AbstractDict)
    room_id = nothing
    room_info_msg = nothing
    err_msg = nothing

    lock(_MP_LOCK) do
        rid = get(MP_CONN_ROOM, conn.id, nothing)
        if rid === nothing
            err_msg = "Not in a room"
            return nothing
        end
        room = get(MP_ROOMS, rid, nothing)
        if room === nothing
            err_msg = "Room not found"
            return nothing
        end
        if room.host_conn_id != conn.id
            err_msg = "Only the room host can update match rules"
            return nothing
        end

        new_map = _mp_opt_int32(payload, "mapId")
        new_mode = _mp_opt_int32(payload, "modeId")
        new_limit = _mp_opt_int32(payload, "scoreLimit")
        new_bots = _mp_opt_int32(payload, "bots")

        if new_map !== nothing
            clamped_map = clamp(new_map, Int32(0), MP_MAP_COUNT - Int32(1))
            if clamped_map != room.map_id
                room.map_id = clamped_map
                empty!(room.vote_skips)
            end
        end

        mode_changed = false
        if new_mode !== nothing
            clamped_mode = clamp(new_mode, Int32(0), MP_MODE_COUNT - Int32(1))
            if clamped_mode != room.mode_id
                room.mode_id = clamped_mode
                mode_changed = true
            end
        end

        if new_limit !== nothing
            room.score_limit = clamp(new_limit, Int32(5), Int32(500))
        elseif mode_changed
            room.score_limit = _mp_default_score_limit(room.mode_id)
        end
        if new_bots !== nothing
            room.bot_count = clamp(new_bots, Int32(0), Int32(6))
        elseif mode_changed && !room.is_private
            room.bot_count = room.mode_id == Int32(3) ? Int32(1) : Int32(6)
        end

        room_id = room.room_id
        room_info_msg = _mp_room_info_dict_locked(room)
        return nothing
    end

    if err_msg !== nothing
        Therapy.send_ws_message(conn, Dict("type" => "error", "message" => err_msg))
        return nothing
    end

    if room_id !== nothing && room_info_msg !== nothing
        Therapy.broadcast_channel(_mp_room_channel(room_id), room_info_msg; async = MP_ASYNC_BROADCAST[])
    end
    return room_info_msg
end

function mp_handle_start_match!(conn::Therapy.WSConnection)
    room_id = nothing
    start_msg = nothing
    room_info_msg = nothing
    err_msg = nothing

    lock(_MP_LOCK) do
        rid = get(MP_CONN_ROOM, conn.id, nothing)
        if rid === nothing
            err_msg = "Not in a room"
            return nothing
        end
        room = get(MP_ROOMS, rid, nothing)
        if room === nothing
            err_msg = "Room not found"
            return nothing
        end
        if room.host_conn_id != conn.id
            err_msg = "Only the room host can force-start a match"
            return nothing
        end
        if !room.is_private && room.state == :playing
            # Match is already live; do not wipe active public match for players inside!
            room_id = room.room_id
            room_info_msg = _mp_room_info_dict_locked(room)
            return nothing
        end

        _mp_reset_room_for_match_locked!(room)
        room_id = room.room_id
        start_msg = _mp_match_start_dict_locked(room)
        room_info_msg = _mp_room_info_dict_locked(room)
        return nothing
    end

    if err_msg !== nothing
        Therapy.send_ws_message(conn, Dict("type" => "error", "message" => err_msg))
        return nothing
    end

    if room_id !== nothing
        ch = _mp_room_channel(room_id)
        if start_msg !== nothing
            Therapy.broadcast_channel(ch, start_msg; async = MP_ASYNC_BROADCAST[])
        end
        if room_info_msg !== nothing
            Therapy.broadcast_channel(ch, room_info_msg; async = MP_ASYNC_BROADCAST[])
        end
    end
    return start_msg
end

function mp_handle_return_lobby!(conn::Therapy.WSConnection; rotate_map::Bool = false)
    room_id = nothing
    room_info_msg = nothing

    lock(_MP_LOCK) do
        rid = get(MP_CONN_ROOM, conn.id, nothing)
        rid === nothing && return nothing
        room = get(MP_ROOMS, rid, nothing)
        room === nothing && return nothing
        haskey(room.players, conn.id) || return nothing

        # Individual return_lobby mid-match only resets if Private host or sole player (match_end with rotate_map always cycles)
        if !rotate_map && room.state == :playing
            can_reset = (room.is_private && room.host_conn_id == conn.id) || length(room.players) <= 1
            can_reset || return nothing
        end

        if room.state == :playing
            room.state = :lobby
            if rotate_map && !room.is_private
                room.map_id = Int32((room.map_id + Int32(1)) % MP_MAP_COUNT)
            end
            empty!(room.vote_skips)
            room.countdown = MP_LOBBY_COUNTDOWN
            room.countdown_started_at = time()
            for p in values(room.players)
                p.kills = Int32(0)
                p.deaths = Int32(0)
                p.hp = 100.0f0
                p.alive = true
            end
        end
        room_id = room.room_id
        room_info_msg = _mp_room_info_dict_locked(room)
        return nothing
    end

    if room_id !== nothing && room_info_msg !== nothing
        Therapy.broadcast_channel(_mp_room_channel(room_id), room_info_msg; async = MP_ASYNC_BROADCAST[])
    end
    return room_info_msg
end

function mp_handle_set_callsign!(conn::Therapy.WSConnection, payload::AbstractDict)
    raw_cs = string(get(payload, "callsign", ""))
    cs = _mp_sanitize_callsign(raw_cs)
    room_id = nothing
    room_info_msg = nothing

    lock(_MP_LOCK) do
        rid = get(MP_CONN_ROOM, conn.id, nothing)
        rid === nothing && return nothing
        room = get(MP_ROOMS, rid, nothing)
        room === nothing && return nothing
        p = get(room.players, conn.id, nothing)
        p === nothing && return nothing
        p.callsign = cs
        room_id = room.room_id
        room_info_msg = _mp_room_info_dict_locked(room)
        return nothing
    end

    if room_id !== nothing && room_info_msg !== nothing
        Therapy.broadcast_channel(_mp_room_channel(room_id), room_info_msg; async = MP_ASYNC_BROADCAST[])
    end
    return room_info_msg
end

function mp_handle_leave!(conn::Therapy.WSConnection)
    room_id, room_info_msg = lock(_MP_LOCK) do
        _mp_remove_player_locked!(conn.id)
    end

    if room_id !== nothing
        ch = _mp_room_channel(room_id)
        Therapy.unsubscribe(conn, ch)
        if room_info_msg !== nothing
            Therapy.broadcast_channel(ch, room_info_msg; async = MP_ASYNC_BROADCAST[])
        end
    end
    return room_info_msg
end

function mp_handle_disconnect!(conn::Therapy.WSConnection)
    room_id, room_info_msg = lock(_MP_LOCK) do
        _mp_remove_player_locked!(conn.id)
    end

    if room_id !== nothing
        ch = _mp_room_channel(room_id)
        Therapy.unsubscribe(conn, ch)
        if room_info_msg !== nothing
            Therapy.broadcast_channel(ch, room_info_msg; async = MP_ASYNC_BROADCAST[])
        end
    end
    return room_info_msg
end

# -----------------------------------------------------------------------------
# High-Frequency Binary Packet Handlers
# -----------------------------------------------------------------------------

function mp_handle_pose!(conn::Therapy.WSConnection, data::AbstractVector{UInt8})
    length(data) >= 32 || return nothing
    @inbounds data[1] == PKT_C2S_POSE || return nothing

    pkt = decode_pose_packet(data)
    if !(isfinite(pkt.x) && isfinite(pkt.y) && isfinite(pkt.z) &&
         isfinite(pkt.yaw) && isfinite(pkt.pitch) && isfinite(pkt.hp))
        return nothing
    end

    room_id = nothing
    snap_pkt = nothing
    now_ns = time_ns()

    lock(_MP_LOCK) do
        rid = get(MP_CONN_ROOM, conn.id, nothing)
        rid === nothing && return nothing
        room = get(MP_ROOMS, rid, nothing)
        room === nothing && return nothing
        player = get(room.players, conn.id, nothing)
        player === nothing && return nothing

        # Reject spoofed slot updates (allow slot==0 wildcard or sender's own slot)
        if pkt.slot != UInt8(0) && pkt.slot != UInt8(player.slot)
            return nothing
        end

        old_weap   = player.weap
        old_flags  = player.flags
        old_alive  = player.alive
        old_kills  = player.kills
        old_deaths = player.deaths
        old_hp     = player.hp

        player.x     = pkt.x
        player.y     = pkt.y
        player.z     = pkt.z
        player.yaw   = pkt.yaw
        player.pitch = pkt.pitch
        player.weap  = pkt.weap

        pkt_dead = (pkt.flags & MP_FLAG_DEAD) != UInt8(0)
        clamped_hp = clamp(pkt.hp, 0.0f0, 100.0f0)

        if !player.alive
            # Respawn transition once client sends alive pose with restored HP
            if !pkt_dead && clamped_hp >= 99.0f0
                player.alive = true
                player.hp = 100.0f0
                player.flags = pkt.flags & ~MP_FLAG_DEAD
                player.last_damage_ns = UInt64(0)
            else
                player.hp = 0.0f0
                player.flags = pkt.flags | MP_FLAG_DEAD
            end
        else
            if pkt_dead || clamped_hp <= 0.0f0
                player.alive = false
                player.hp = 0.0f0
                player.flags = pkt.flags | MP_FLAG_DEAD
            else
                player.flags = pkt.flags & ~MP_FLAG_DEAD
                if player.last_damage_ns == UInt64(0) || (now_ns - player.last_damage_ns) > MP_DAMAGE_AUTHORITY_WINDOW_NS
                    player.hp = clamped_hp
                else
                    player.hp = min(player.hp, clamped_hp)
                end
            end
        end

        # Preserve authoritative PvP kills/deaths while still syncing local bot kills
        if pkt.kills > Int16(0)
            player.kills = max(player.kills, Int32(pkt.kills))
        end
        if pkt.deaths > Int16(0)
            player.deaths = max(player.deaths, Int32(pkt.deaths))
        end

        state_changed =
            (old_weap != player.weap) ||
            (old_flags != player.flags) ||
            (old_alive != player.alive) ||
            (old_kills != player.kills) ||
            (old_deaths != player.deaths) ||
            (abs(old_hp - player.hp) >= 1.0f0)

        min_interval = MP_SNAPSHOT_MIN_NS[]
        if state_changed || room.last_snapshot_ns == UInt64(0) || (now_ns - room.last_snapshot_ns >= min_interval)
            room.last_snapshot_ns = now_ns
            room_id = room.room_id
            snap_pkt = encode_snapshot_packet(room)
        end
        return nothing
    end

    if room_id !== nothing && snap_pkt !== nothing
        Therapy.broadcast_channel_binary(_mp_room_channel(room_id), snap_pkt; async = MP_ASYNC_BROADCAST[])
    end
    return snap_pkt
end

@inline function _mp_max_weapon_dmg(weap::UInt8)::Float32
    if weap == 0x00
        return 60.0f0   # M4A1 Carbine max headshot damage (30 * 1.4 * 1.4 = 58.8 with Stopping Power)
    elseif weap == 0x02
        return 80.0f0   # UMP-45 max headshot damage (40 * 1.4 * 1.4 = 78.4 with Stopping Power)
    elseif weap == 0x01 || weap == 0x04
        return 150.0f0  # Bolt-Action Sniper / Tactical Knife melee
    elseif weap == 0x03
        return 100.0f0  # Desert Eagle .50 AE max headshot damage (50 * 1.4 * 1.4 = 98.0)
    elseif weap >= 0x05 && weap <= 0x08
        return 200.0f0  # Frag / Airstrike / Harrier / Fall
    end
    return 60.0f0
end

@inline function _mp_max_weapon_range_m(weap::UInt8)::Float32
    if weap == 0x04
        return 4.5f0    # Tactical Knife melee (includes Commando lunge + network latency margin)
    elseif weap == 0x05
        return 65.0f0   # Frag grenade throw + blast radius
    end
    return MP_MAX_HIT_RANGE_M
end

function mp_handle_hit_claim!(conn::Therapy.WSConnection, data::AbstractVector{UInt8})
    length(data) >= 12 || return nothing
    @inbounds data[1] == PKT_C2S_HIT || return nothing

    pkt = decode_hit_claim_packet(data)
    if !isfinite(pkt.dmg) || pkt.dmg <= 0.0f0
        return nothing
    end

    room_id = nothing
    ev_pkt = nothing
    snap_pkt = nothing
    now_ns = time_ns()

    lock(_MP_LOCK) do
        rid = get(MP_CONN_ROOM, conn.id, nothing)
        rid === nothing && return nothing
        room = get(MP_ROOMS, rid, nothing)
        room === nothing && return nothing

        shooter = get(room.players, conn.id, nothing)
        shooter === nothing && return nothing
        shooter.alive || return nothing
        pkt.shooter_slot == UInt8(shooter.slot) || return nothing
        pkt.target_slot != pkt.shooter_slot || return nothing

        target_conn_id = get(room.slot_to_conn, Int32(pkt.target_slot), nothing)
        target_conn_id === nothing && return nothing
        target = get(room.players, target_conn_id, nothing)
        target === nothing && return nothing
        (target.alive && target.hp > 0.0f0) || return nothing

        # Validate hostility (no friendly fire in TDM/Domination)
        _mp_is_hostile(room.mode_id, shooter.team, target.team) || return nothing

        # Validate 3D Euclidean range between stored shooter and target poses (per-weapon cap)
        dx = shooter.x - target.x
        dy = shooter.y - target.y
        dz = shooter.z - target.z
        dist2 = dx * dx + dy * dy + dz * dz
        max_rng = _mp_max_weapon_range_m(pkt.weap)
        if !isfinite(dist2) || dist2 > max_rng * max_rng
            return nothing
        end

        # Validate rolling 1.0s fire-rate burst window (up to 24 hit claims/s per shooter)
        now_ts = Float64(now_ns) * 1.0e-9
        if shooter.last_hit_ts <= 0.0 || (now_ts - shooter.last_hit_ts) >= MP_HIT_RATE_WINDOW_SEC
            shooter.last_hit_ts = now_ts
            shooter.hit_burst_count = Int32(1)
        else
            if shooter.hit_burst_count >= MP_MAX_HITS_PER_WINDOW
                return nothing
            end
            shooter.hit_burst_count += Int32(1)
        end

        dmg = min(pkt.dmg, _mp_max_weapon_dmg(pkt.weap))
        target.hp = max(0.0f0, target.hp - dmg)
        target.last_damage_ns = now_ns

        killed = target.hp <= 0.0f0
        ev_flags = (pkt.flags & (MP_HIT_HEADSHOT | MP_HIT_WALLBANG)) | (killed ? MP_HIT_KILLED : UInt8(0))

        if killed
            target.alive = false
            target.flags |= MP_FLAG_DEAD
            shooter.kills += Int32(1)
            target.deaths += Int32(1)
        end

        new_hp_u8 = UInt8(clamp(round(Int, target.hp), 0, 100))
        shooter_kills_u8 = UInt8(clamp(shooter.kills, 0, 255))
        target_deaths_u8 = UInt8(clamp(target.deaths, 0, 255))

        room_id = room.room_id
        ev_pkt = encode_hit_event_packet(
            UInt8(shooter.slot),
            UInt8(target.slot),
            ev_flags,
            dmg,
            new_hp_u8,
            pkt.weap,
            shooter_kills_u8,
            target_deaths_u8,
        )

        if killed
            room.last_snapshot_ns = now_ns
            snap_pkt = encode_snapshot_packet(room)
        end
        return nothing
    end

    if room_id !== nothing && ev_pkt !== nothing
        ch = _mp_room_channel(room_id)
        Therapy.broadcast_channel_binary(ch, ev_pkt; async = MP_ASYNC_BROADCAST[])
        if snap_pkt !== nothing
            Therapy.broadcast_channel_binary(ch, snap_pkt; async = MP_ASYNC_BROADCAST[])
        end
    end
    return ev_pkt
end

function mp_handle_binary!(conn::Therapy.WSConnection, data::AbstractVector{UInt8})
    isempty(data) && return nothing
    @inbounds opcode = data[1]
    if opcode == PKT_C2S_POSE
        return mp_handle_pose!(conn, data)
    elseif opcode == PKT_C2S_HIT
        return mp_handle_hit_claim!(conn, data)
    end
    return nothing
end

# -----------------------------------------------------------------------------
# Lobby Countdown Ticker & Introspection API
# -----------------------------------------------------------------------------

function mp_tick_lobbies!(dt::Float64)
    dt <= 0.0 && return 0
    outbound = Tuple{String, Union{Dict{String, Any}, Nothing}, Dict{String, Any}}[]

    lock(_MP_LOCK) do
        for room in values(MP_ROOMS)
            if room.state == :lobby && !room.is_private && !isempty(room.players)
                room.countdown = max(0.0, room.countdown - dt)
                if room.countdown <= 0.0
                    _mp_reset_room_for_match_locked!(room)
                    push!(outbound, (room.room_id, _mp_match_start_dict_locked(room), _mp_room_info_dict_locked(room)))
                else
                    push!(outbound, (room.room_id, nothing, _mp_room_info_dict_locked(room)))
                end
            end
        end
    end

    for (rid, start_msg, info_msg) in outbound
        ch = _mp_room_channel(rid)
        if start_msg !== nothing
            Therapy.broadcast_channel(ch, start_msg; async = MP_ASYNC_BROADCAST[])
        end
        Therapy.broadcast_channel(ch, info_msg; async = MP_ASYNC_BROADCAST[])
    end
    return length(outbound)
end

function mp_rooms_summary()::Dict{String, Any}
    rooms_list, total_players = lock(_MP_LOCK) do
        rlist = Dict{String, Any}[]
        tp = 0
        for r in values(MP_ROOMS)
            np = length(r.players)
            tp += np
            push!(rlist, Dict{String, Any}(
                "room" => r.room_id,
                "isPrivate" => r.is_private,
                "players" => np,
                "maxPlayers" => Int(MP_MAX_PLAYERS),
                "mapId" => Int(r.map_id),
                "modeId" => Int(r.mode_id),
                "scoreLimit" => Int(r.score_limit),
                "state" => String(r.state),
                "countdown" => round(r.countdown; digits = 1),
            ))
        end
        sort!(rlist; by = d -> d["room"])
        (rlist, tp)
    end

    return Dict{String, Any}(
        "status" => "ok",
        "wsEndpoint" => "/ws",
        "controlChannel" => MP_CONTROL_CHANNEL,
        "activeRooms" => length(rooms_list),
        "activePlayers" => total_players,
        "wsConnections" => Therapy.ws_connection_count(),
        "rooms" => rooms_list,
    )
end

# -----------------------------------------------------------------------------
# Therapy.jl WebSocket Callback Registration
# -----------------------------------------------------------------------------

function _mp_extract_command(msg::AbstractDict)
    raw_data = get(msg, "data", nothing)
    if raw_data isa AbstractDict
        cmd = get(raw_data, "type", get(raw_data, "op", get(msg, "op", nothing)))
        return (cmd === nothing ? "" : String(cmd), raw_data)
    end
    cmd = get(msg, "op", get(msg, "cmd", get(msg, "action", nothing)))
    return (cmd === nothing ? "" : String(cmd), msg)
end

function _mp_on_connect(conn::Therapy.WSConnection)
    Therapy.subscribe(conn, MP_CONTROL_CHANNEL)
    return nothing
end

function _mp_on_disconnect(conn::Therapy.WSConnection)
    mp_handle_disconnect!(conn)
    return nothing
end

function _mp_on_channel_message(channel::String, conn::Therapy.WSConnection, msg::AbstractDict)
    if channel != MP_CONTROL_CHANNEL && !startswith(channel, "room:")
        return nothing
    end
    cmd, payload = _mp_extract_command(msg)
    if cmd == "join"
        mp_handle_join!(conn, payload)
    elseif cmd == "vote_skip"
        mp_handle_vote_skip!(conn)
    elseif cmd == "set_rules"
        mp_handle_set_rules!(conn, payload)
    elseif cmd == "start_match"
        mp_handle_start_match!(conn)
    elseif cmd == "match_end"
        mp_handle_return_lobby!(conn; rotate_map = true)
    elseif cmd == "return_lobby"
        mp_handle_return_lobby!(conn; rotate_map = false)
    elseif cmd == "set_callsign"
        mp_handle_set_callsign!(conn, payload)
    elseif cmd == "leave" || cmd == "disconnect"
        mp_handle_leave!(conn)
    end
    return nothing
end

function _mp_on_ws_binary(conn::Therapy.WSConnection, data::Vector{UInt8})
    mp_handle_binary!(conn, data)
    return nothing
end

function init_multiplayer!(; start_ticker::Bool = true)
    should_register = lock(_MP_LOCK) do
        if MP_INITIALIZED[]
            return false
        end
        MP_INITIALIZED[] = true
        return true
    end

    if should_register
        Therapy.on_ws_connect(_mp_on_connect)
        Therapy.on_ws_disconnect(_mp_on_disconnect)
        Therapy.on_channel_message(_mp_on_channel_message)
        Therapy.on_ws_binary(_mp_on_ws_binary)
    end

    if start_ticker
        should_spawn = lock(_MP_LOCK) do
            if MP_TICKER_RUNNING[]
                return false
            end
            MP_TICKER_RUNNING[] = true
            return true
        end
        if should_spawn
            @async begin
                while MP_TICKER_RUNNING[]
                    try
                        sleep(1.0)
                        MP_TICKER_RUNNING[] || break
                        mp_tick_lobbies!(1.0)
                    catch e
                        if !(e isa InterruptException)
                            @warn "Multiplayer lobby ticker error" exception = e
                        end
                    end
                end
            end
        end
    end
    return nothing
end

function reset_multiplayer!()
    lock(_MP_LOCK) do
        empty!(MP_ROOMS)
        empty!(MP_CONN_ROOM)
    end
    return nothing
end

function shutdown_multiplayer!()
    was_init = lock(_MP_LOCK) do
        MP_TICKER_RUNNING[] = false
        prev = MP_INITIALIZED[]
        MP_INITIALIZED[] = false
        empty!(MP_ROOMS)
        empty!(MP_CONN_ROOM)
        return prev
    end

    if was_init
        Therapy.off_ws_connect(_mp_on_connect)
        Therapy.off_ws_disconnect(_mp_on_disconnect)
        Therapy.off_channel_message(_mp_on_channel_message)
        Therapy.off_ws_binary(_mp_on_ws_binary)
    end
    return nothing
end

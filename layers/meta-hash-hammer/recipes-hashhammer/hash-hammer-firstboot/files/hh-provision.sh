# shellcheck shell=sh
# Hash Hammer OS provisioning helpers, sourced by hh-firstboot and
# hh-influx-retention.
#
# Ported from the main repo's scripts/stage2.sh (v0.3.1-124-g64a304a): the
# admin-token mint (apiv3_ token, fresh timestamped name, non-expiring,
# mode 0600), stamp_miner_name (hh-<first 6 hex of machine-id>) and the
# InfluxDB retention helpers. Only stage2's dependency-free sed paths are
# kept: the image has no jq. Keep the two in sync when stage2 changes.
#
# Every path is overridable from the environment so the scripts can be
# exercised off-target against a scratch directory.

HH_ETC="${HH_ETC:-/etc/hash-hammer}"
HH_CONFIG="${HH_CONFIG:-$HH_ETC/hh_config.json}"
HH_TOKEN_FILE="${HH_TOKEN_FILE:-$HH_ETC/hh-admin-token.json}"
HH_STATE_DIR="${HH_STATE_DIR:-/var/lib/hash-hammer}"
HH_MACHINE_ID_FILE="${HH_MACHINE_ID_FILE:-/etc/machine-id}"
HH_HOSTNAME_FILE="${HH_HOSTNAME_FILE:-/etc/hostname}"
HH_KERNEL_HOSTNAME="${HH_KERNEL_HOSTNAME:-/proc/sys/kernel/hostname}"
INFLUX_BIN="${INFLUX_BIN:-/opt/hash-hammer/bin/influxdb3}"
INFLUX_HOST="${INFLUX_HOST:-http://127.0.0.1:8181}"

# Fixed application ID for systemd-id128 --app-specific: the miner UUID is
# derived from, but does not reveal, /etc/machine-id (it is broadcast over
# mDNS and sent to the pool). Never change it: that would rotate every
# unit's miner_uuid.
HH_UUID_APP_ID="c7252fc326e14f498cc5ebeb8c19a195"

# Hostnames the image ships with (base-files writes ${MACHINE}); anything
# else was chosen by an operator and is left alone.
HH_DEFAULT_HOSTNAMES="hash-hammer localhost"

# --- small JSON helpers for the pretty-printed one-key-per-line configs ---

# Print the first string value of key $1 in file $2 ("" if absent).
json_get_str() {
    sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$2" 2>/dev/null \
        | head -n1
}

# Replace the string value of key $1 with $2 in file $3, atomically (temp
# file in the same directory + rename). $2 must not contain / & \ or ".
json_set_str() {
    _f="$3"
    _tmp=$(mktemp "$(dirname "$_f")/.hh-cfg.XXXXXX") || return 1
    if sed 's/"'"$1"'"[[:space:]]*:[[:space:]]*"[^"]*"/"'"$1"'": "'"$2"'"/' "$_f" > "$_tmp" \
        && grep -q "\"$1\": \"$2\"" "$_tmp"; then
        chmod 644 "$_tmp" && mv -f "$_tmp" "$_f"
        return $?
    fi
    rm -f "$_tmp"
    return 1
}

# First 6 hex chars of the machine-id (stage2's naming), random as fallback.
machine_id6() {
    _id=$(cut -c1-6 "$HH_MACHINE_ID_FILE" 2>/dev/null | tr -cd 'a-f0-9')
    [ "${#_id}" -eq 6 ] || _id=$(head -c3 /dev/urandom | od -An -tx1 | tr -cd 'a-f0-9')
    echo "$_id"
}

# --- miner identity ---

# True if a miner_name is unset or a known generic factory placeholder.
miner_name_placeholder() {
    case "$1" in
        ""|"Hash Hammer"|"Hash Hammer 4x70") return 0 ;;
        *) return 1 ;;
    esac
}

# Stamp miner_name = hh-<6 hex of machine-id> unless an operator set one.
stamp_miner_name() {
    _cfg="$1"
    [ -f "$_cfg" ] || { echo "  WARN: $_cfg missing, miner_name not stamped" >&2; return 1; }
    _cur=$(json_get_str miner_name "$_cfg")
    if ! miner_name_placeholder "$_cur"; then
        echo "  miner_name already set (${_cur})"
        return 0
    fi
    _name="hh-$(machine_id6)"
    json_set_str miner_name "$_name" "$_cfg" || return 1
    echo "  Set miner_name to ${_name}"
}

# A stable UUID derived from machine-id (app-specific hash, RFC 4122 form).
derive_miner_uuid() {
    if command -v systemd-id128 >/dev/null 2>&1; then
        _u=$(systemd-id128 machine-id --app-specific="$HH_UUID_APP_ID" --uuid 2>/dev/null) || _u=""
        case "$_u" in
            ????????-????-????-????-????????????) echo "$_u"; return 0 ;;
        esac
    fi
    # Fallback (no systemd-id128): hash machine-id + app ID and format it.
    _h=$( { cat "$HH_MACHINE_ID_FILE"; echo "$HH_UUID_APP_ID"; } 2>/dev/null \
        | sha256sum | cut -c1-32)
    [ "${#_h}" -eq 32 ] || return 1
    echo "$_h" | sed 's/^\(........\)\(....\)\(....\)\(....\)\(............\)$/\1-\2-\3-\4-\5/'
}

# Stamp miner_uuid when it is empty (the shipped default). Never rotates an
# existing UUID: fleet tooling and InfluxDB series are keyed by it.
stamp_miner_uuid() {
    _cfg="$1"
    [ -f "$_cfg" ] || { echo "  WARN: $_cfg missing, miner_uuid not stamped" >&2; return 1; }
    _cur=$(json_get_str miner_uuid "$_cfg")
    if [ -n "$_cur" ]; then
        echo "  miner_uuid already set (${_cur})"
        return 0
    fi
    _uuid=$(derive_miner_uuid) || { echo "  WARN: could not derive a miner_uuid" >&2; return 1; }
    json_set_str miner_uuid "$_uuid" "$_cfg" || return 1
    echo "  Set miner_uuid to ${_uuid}"
}

# Give the unit a per-device hostname (hh-<6 hex>) so a fleet does not share
# one DHCP/mDNS name, unless an operator already changed it from the image
# default. Runs before network-pre.target, so the first DHCP lease already
# carries it.
stamp_hostname() {
    _want="hh-$(machine_id6)"
    _cur=$(tr -d '[:space:]' < "$HH_HOSTNAME_FILE" 2>/dev/null)
    _is_default=0
    for _d in $HH_DEFAULT_HOSTNAMES ""; do
        [ "$_cur" = "$_d" ] && _is_default=1
    done
    if [ "$_is_default" != 1 ]; then
        echo "  hostname already set (${_cur})"
        return 0
    fi
    _tmp=$(mktemp "$(dirname "$HH_HOSTNAME_FILE")/.hh-hostname.XXXXXX") || return 1
    echo "$_want" > "$_tmp" && chmod 644 "$_tmp" && mv -f "$_tmp" "$HH_HOSTNAME_FILE" || return 1
    echo "$_want" > "$HH_KERNEL_HOSTNAME" 2>/dev/null || true
    echo "  Set hostname to ${_want}"
}

# --- InfluxDB admin token (see stage2.sh for the influxdb3 semantics) ---
#
# File shape: { "token": "apiv3_...", "name": "...", "expiry_millis": null }.
# influxdb3 registers the file's token at startup unless a token with the
# same name already exists in its catalog, so every mint uses a fresh name.

HH_TOKEN_REMINT_WINDOW_MS=5184000000   # re-mint within 60 days of expiry

token_value() {
    [ -f "$1" ] || return 0
    json_get_str token "$1"
}

token_expiry_millis() {
    [ -f "$1" ] || return 0
    sed -n 's/.*"expiry_millis"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$1" 2>/dev/null \
        | head -n1
}

# Prints the reason and returns 0 when a token must be minted.
token_needs_mint() {
    _tf="$1"; _now="$2"
    if [ ! -f "$_tf" ]; then echo "missing"; return 0; fi
    _tok=$(token_value "$_tf")
    case "$_tok" in
        REPLACE_ME_WITH_OPERATOR_GENERATED_TOKEN) echo "placeholder"; return 0 ;;
        apiv3_?*) ;;
        *) echo "invalid"; return 0 ;;
    esac
    _exp=$(token_expiry_millis "$_tf")
    [ -n "$_exp" ] || return 1
    [ "${#_exp}" -le 18 ] || return 1
    if [ "$_exp" -lt $((_now + HH_TOKEN_REMINT_WINDOW_MS)) ] 2>/dev/null; then
        echo "expiring"; return 0
    fi
    return 1
}

# Atomically write a fresh, non-expiring admin token to $1 (mode 0600); a
# previous file is kept as $1.prev (0600).
write_admin_token() {
    _tf="$1"
    _dir=$(dirname "$_tf")
    _tok="apiv3_$(head -c 48 /dev/urandom | base64 | tr -d '/+=\n' | head -c 64)"
    [ "${#_tok}" -gt 40 ] || return 1
    _name="HH_ADMIN_$(date -u +%Y%m%dT%H%M%SZ)"
    if [ -f "$_tf" ]; then
        cp -p "$_tf" "$_tf.prev" 2>/dev/null && chmod 600 "$_tf.prev" 2>/dev/null || true
    fi
    _tmp=$(mktemp "$_dir/.hh-admin-token.XXXXXX") || return 1
    chmod 600 "$_tmp"
    cat > "$_tmp" <<JSON
{
    "token": "${_tok}",
    "name": "${_name}",
    "expiry_millis": null
}
JSON
    mv -f "$_tmp" "$_tf" && chmod 600 "$_tf"
}

# Mint when missing / placeholder / invalid / expiring; always enforce 0600.
ensure_admin_token() {
    _tf="$1"
    if _why=$(token_needs_mint "$_tf" "$(($(date +%s) * 1000))"); then
        write_admin_token "$_tf" || { echo "  ERROR: could not write $_tf" >&2; return 1; }
        echo "  Minted InfluxDB admin token (${_why}) -> $_tf (0600)"
    else
        echo "  InfluxDB admin token present and not expiring, kept"
    fi
    chmod 600 "$_tf"
}

# --- InfluxDB retention ---

# databases[current_database].db_name, defaulting to "hash-hammer".
config_db_name() {
    _n=$(json_get_str db_name "$1")
    echo "${_n:-hash-hammer}"
}

# The token travels in the environment, never in argv (visible in ps). The
# official InfluxDB program needs its own Python library to start at all.
influx_cli() {
    LD_LIBRARY_PATH=/opt/hash-hammer/python/lib INFLUXDB3_AUTH_TOKEN="$INFLUX_TOKEN" "$INFLUX_BIN" "$@"
}

influx_wait_ready() {
    _i=0
    while [ "$_i" -lt "$1" ]; do
        _why=$(influx_cli show databases --host "$INFLUX_HOST" --format csv 2>&1 >/dev/null) && return 0
        _i=$((_i + 1))
        sleep 1
    done
    echo "  InfluxDB says: $_why" >&2
    return 1
}

# Create database $1 with retention $2, or set $2 on the existing database.
influx_apply_retention() {
    _db="$1"; _ret="$2"
    if _out=$(influx_cli create database --host "$INFLUX_HOST" --retention-period "$_ret" "$_db" 2>&1); then
        echo "  Created database '$_db' (retention $_ret)"
        return 0
    fi
    if _out2=$(influx_cli update database --host "$INFLUX_HOST" --database "$_db" --retention-period "$_ret" 2>&1); then
        echo "  Database '$_db' exists, retention set to $_ret"
        return 0
    fi
    echo "  WARN: could not set retention on '$_db':" >&2
    echo "    create: $_out" >&2
    echo "    update: $_out2" >&2
    return 1
}

#!/bin/sh
set -eu
cd "$(dirname "$0")"
fail() { printf '%s\n' "$*" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || fail 'Run with sudo.'
command -v systemd-run >/dev/null && command -v openssl >/dev/null || fail 'Install systemd and openssl.'
exec 8>/run/encore-deploy.lock
flock -n 8 || fail "Another install is in progress."
sha256sum --check --strict --quiet SHA256SUMS
command -v dotnet >/dev/null && dotnet --list-runtimes |
    awk '$1 == "Microsoft.NETCore.App" && $2 ~ /^10\./ {core=1}
         $1 == "Microsoft.AspNetCore.App" && $2 ~ /^10\./ {web=1}
         END {exit !(web && core)}' ||
    fail 'Install the system runtime first: sudo apt install aspnetcore-runtime-10.0'

config=/etc/encore
dest=/opt/encore
unit=/etc/systemd/system/encore.service
install -d -m 0755 "$config" /opt
work=$(mktemp -d /opt/encore-install.XXXXXXXX)
draining=
cleanup() {
    if [ -n "$draining" ]; then
        rmdir /run/encore/drain 2>/dev/null || true
        rm -f /run/encore/drained
    fi
    if [ -d "$work/old" ]; then
        echo "An unfinished update kept your previous installation at $work/old" >&2
        return
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 1' INT TERM
key=private.key
source=bundle
if [ "${1:-}" = --git ]; then shift; fi
if [ "$#" -gt 0 ] || [ ! -f private.key ]; then
    source=checkout
    key=
    case "${1:-}" in
        --key) key=$2 ;;
        --new-identity) source=generate ;;
        '') ;;
        *) fail "Unknown install option." ;;
    esac
fi
verify_pair() {
    openssl x509 -in "$1" -checkend 0 -noout >/dev/null || fail "Expired or invalid server certificate."
    openssl x509 -in "$1" -pubkey -noout > "$work/cert.pub"
    openssl pkey -in "$2" -passin pass: -pubout > "$work/key.pub"
    cmp -s "$work/cert.pub" "$work/key.pub" || fail "Server certificate and key do not match."
}
if [ -e "$config/server.crt" ] || [ -e "$config/private.key" ]; then
    [ -f "$config/server.crt" ] && [ -f "$config/private.key" ] || fail "Incomplete identity in $config. Restore the missing file."
    [ "$source" != generate ] || fail "An identity is already installed. Omit --new-identity."
    if [ -n "$key" ]; then
        cmp -s server.crt "$config/server.crt" && cmp -s "$key" "$config/private.key" || fail 'The installed identity differs. To retain it, omit --key and update from Git.'
    fi
    verify_pair "$config/server.crt" "$config/private.key"
else
    cert=server.crt
    if [ "$source" = generate ]; then
        key="$work/private.key"
        cert="$work/server.crt"
        openssl genrsa -traditional -out "$key" 3072
        openssl req -new -x509 -days 365 -sha256 -key "$key" -out "$cert" -subj /CN=tour.test \
            -addext "subjectAltName=DNS:tour.test" -addext "extendedKeyUsage=serverAuth"
    fi
    [ -n "$key" ] && [ -f "$key" ] || fail 'Missing private key. Use --key or --new-identity for the first install.'
    verify_pair "$cert" "$key"
    install -m 0600 "$key" "$config/private.key"
    install -m 0644 "$cert" "$config/server.crt"
    if [ "$source" = generate ]; then rm -f "$key"; fi
fi
chmod 0600 "$config/private.key"
if [ ! -f "$config/server.json" ]; then install -m 0644 server.json "$config/"; fi
rm -f "$work/cert.pub" "$work/key.pub"

# Preflight in a transient unprivileged service without binding the live port.
stage=$work/next
install -d -m 0755 "$stage"
install -m 0755 start.sh "$stage/"
cp -R app "$stage/"
chmod -R a+rX "$stage/app"
chmod 0711 "$work"
if ! systemd-run --quiet --pipe --wait --collect --property=DynamicUser=yes \
    --property="LoadCredential=private.key:$config/private.key" \
    --property=ProtectHome=yes --property=ProtectSystem=strict --property=PrivateTmp=yes \
    --property="WorkingDirectory=$stage" --setenv=HOME=/tmp "$stage/start.sh" --check > "$work/check.log" 2>&1; then
    cat "$work/check.log" >&2
    fail "Server preflight failed."
fi
cat "$work/check.log"
grep -q '^CHECK port=' "$work/check.log" || fail 'Server preflight did not finish.'
if [ -d "$dest" ]; then
    [ -f "$dest/start.sh" ] && { [ -d "$dest/game" ] || [ -f "$dest/app/EncoreServer.dll" ]; } || fail "$dest is not an Encore installation."
fi
if [ -e "$unit" ]; then cp -p "$unit" "$work/old.service"; fi

ready() {
    instance=$(systemctl show -p InvocationID --value encore.service)
    for seconds in $(seq 1 60); do
        systemctl is-active --quiet encore.service || return 1
        line=$(journalctl --no-pager -o cat "_SYSTEMD_INVOCATION_ID=$instance" | grep '^READY port=' || true)
        if [ -n "$line" ]; then
            printf '%s\n' "$line" "Settings at $config/server.json"
            if ! cmp -s server.crt "$config/server.crt"; then
                echo "Custom certificate. Copy $config/server.crt to each client as data/tour.crt."
            fi
            return 0
        fi
        sleep 1
    done
    return 1
}

# A live .NET host keeps serving old seats (including reconnects) while it drains.
if [ -f "$dest/app/EncoreServer.dll" ] && systemctl is-active --quiet encore.service &&
    grep -qx 'RuntimeDirectory=encore' "$unit"; then
    echo "Waiting for matches to finish. Cancel this install to resume matchmaking."
    rm -f /run/encore/drained
    mkdir -p /run/encore/drain
    draining=yes
    for seconds in $(seq 1 "${ENCORE_DRAIN_SECONDS:-2100}"); do
        [ ! -f /run/encore/drained ] || break
        systemctl is-active --quiet encore.service || fail "Server stopped during upgrade."
        sleep 1
    done
    [ -f /run/encore/drained ] || fail "Matches still active or server did not acknowledge. Previous version kept."
fi

# Save the previous installation until systemd confirms the new instance.
if [ -d "$dest" ]; then mv -T "$dest" "$work/old"; fi
if mv -T "$stage" "$dest" &&
    install -m 0644 encore.service "$unit" &&
    systemctl daemon-reload &&
    systemctl enable encore.service &&
    systemctl restart encore.service && ready; then
    if [ -d "$work/old" ]; then
        for file in app godot GodotSharp start.sh game Legal; do rm -rf -- "$work/old/$file"; done
        if ! rmdir "$work/old"; then
            echo "Kept additional files in $work/old." >&2
            trap - EXIT
        fi
    fi
    exit 0
fi
journalctl -u encore.service -n 25 --no-pager >&2 || true
systemctl stop encore.service || true
if [ -d "$work/old" ]; then
    if [ -d "$dest" ]; then mv -T "$dest" "$work/failed"; fi
    mv -T "$work/old" "$dest"
    if [ -f "$work/old.service" ]; then cp -p "$work/old.service" "$unit"; fi
    systemctl daemon-reload
    systemctl reset-failed encore.service || true
    systemctl restart encore.service
    fail "Update failed. Previous installation restored."
fi
fail "The match server did not become ready. Check the journal before retrying."

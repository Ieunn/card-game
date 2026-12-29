#!/bin/sh
set -eu
cd "$(dirname "$0")"
fail() { printf '%s\n' "$*" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || fail 'Run with sudo.'
command -v systemd-run >/dev/null && command -v dotnet >/dev/null || fail 'Install systemd and ASP.NET Core 10.'
exec 8>/run/encore-deploy.lock
flock -n 8 || fail "Another install is in progress."
sha256sum --check --strict --quiet SHA256SUMS
config=/etc/encore
dest=/opt/encore
unit=/etc/systemd/system/encore.service
install -d -m 0755 /opt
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
# Keep a new identity in staging until the service itself has loaded it successfully.
settings=$config
if [ -f "$config/server.json" ]; then
    [ "$#" -eq 0 ] || fail "Omit identity options for an upgrade."
else
    [ ! -e "$config/private.key" ] && [ ! -e "$config/server.crt" ] || fail "An identity already exists in $config."
    settings=$work/settings
    install -d -m 0755 "$settings"
    install -m 0644 server.json "$settings/"
    case "${1:-}" in
        --new-identity)
            dotnet app/EncoreServer.dll --config server.json --new-identity server.crt "$settings" ;;
        --key)
            install -m 0600 "$2" "$settings/private.key"
            install -m 0644 server.crt "$settings/" ;;
        *) fail "Use --key PATH or --new-identity for the first installation." ;;
    esac
fi

# Preflight in a transient unprivileged service without binding the live port.
stage=$work/next
install -d -m 0755 "$stage"
install -m 0755 start.sh "$stage/"
cp -R app "$stage/"
chmod -R a+rX "$stage/app"
chmod 0711 "$work"
if ! systemd-run --quiet --pipe --wait --collect --property=DynamicUser=yes \
    --property="LoadCredential=private.key:$settings/private.key" \
    --property=ProtectHome=yes --property=ProtectSystem=strict --property=PrivateTmp=yes \
    --property="WorkingDirectory=$stage" --setenv=HOME=/tmp \
    dotnet "$stage/app/EncoreServer.dll" --config "$settings/server.json" --check > "$work/check.log" 2>&1; then
    cat "$work/check.log" >&2
    fail "Server preflight failed."
fi
cat "$work/check.log"
grep -q '^CHECK port=' "$work/check.log" || fail 'Server preflight did not finish.'
if [ -d "$dest" ]; then
    [ -f "$dest/start.sh" ] && [ -f "$dest/app/EncoreServer.dll" ] || fail "$dest is not an Encore installation."
fi
if [ "$settings" != "$config" ]; then
    install -d -m 0755 "$config"
    install -m 0600 "$settings/private.key" "$config/"
    install -m 0644 "$settings/server.crt" "$settings/server.json" "$config/"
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
if [ -d "$dest" ] && systemctl is-active --quiet encore.service; then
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
        rm -rf -- "$work/old/app" "$work/old/start.sh"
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

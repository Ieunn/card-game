#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ "$(id -u)" -ne 0 ]; then echo 'Run with sudo.' >&2; exit 1; fi
if [ "$(uname -m)" != x86_64 ]; then echo 'This server bundle requires x86_64.' >&2; exit 1; fi
sha256sum --check --quiet SHA256SUMS
./godot --headless --version
if [ -f /etc/encore/server.crt ] && ! cmp -s server.crt /etc/encore/server.crt; then
    echo 'This host already has another identity. Keep that certificate or migrate it separately.' >&2
    exit 1
fi
install -d -m 0755 /opt/encore /etc/encore
if ! cmp -s godot /opt/encore/godot; then
    install -m 0755 godot /opt/encore/godot.new
    mv -f /opt/encore/godot.new /opt/encore/godot
fi
install -m 0755 start.sh /opt/encore/
cp -R game /opt/encore/
chmod -R a+rX /opt/encore/game
install -m 0644 server.crt /etc/encore/
install -m 0600 private.key /etc/encore/
if [ ! -f /etc/encore/server.json ]; then install -m 0644 server.json /etc/encore/; fi
install -m 0644 encore.service /etc/systemd/system/encore.service
systemctl daemon-reload
systemctl enable encore.service
systemctl restart encore.service
instance=$(systemctl show -p InvocationID --value encore.service)
for seconds in $(seq 1 60); do
    systemctl is-active --quiet encore.service || break
    line=$(journalctl --no-pager -o cat "_SYSTEMD_INVOCATION_ID=$instance" | grep '^READY port=' || true)
    if [ -n "$line" ]; then
        printf '%s\n' "$line" "Settings at /etc/encore/server.json"
        exit 0
    fi
    sleep 1
done
journalctl -u encore.service -n 25 --no-pager >&2
echo "The match server did not become ready." >&2
exit 1

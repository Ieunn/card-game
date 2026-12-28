#!/bin/sh
set -eu
cd /opt/encore
exec ./godot --headless --audio-driver Dummy --no-header --path ./game \
    --script res://server/main.gd -- --config /etc/encore/server.json

#!/bin/sh
set -eu
cd "$(dirname "$0")"
exec ./godot --headless --audio-driver Dummy --no-header --path ./game \
    --script res://server/main.gd -- --config /etc/encore/server.json "$@"

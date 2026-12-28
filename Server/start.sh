#!/bin/sh
set -eu
cd "$(dirname "$0")"
exec dotnet ./app/EncoreServer.dll --config /etc/encore/server.json "$@"

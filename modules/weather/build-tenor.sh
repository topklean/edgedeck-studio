#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

SDK="${TENOR_SDK:-tenor}"
TENORC="$SDK/bin/tenorc"
OUT="modules/weather/bin/weather_worker"

if [[ ! -x "$TENORC" ]]; then
    echo "tenorc not found or not executable at: $TENORC" >&2
    exit 1
fi

mkdir -p "$(dirname "$OUT")"
if [[ ! -w "${TMPDIR:-/tmp}" ]]; then
    export TMPDIR=".tenor-tmp"
    mkdir -p "$TMPDIR"
    trap 'rm -rf "$TMPDIR"' EXIT
fi
"$TENORC" --target-cpu=x86-64 --opt-level=2 -o "$OUT" "modules/weather/tenor"
chmod +x "$OUT"
ls -lh "$OUT"

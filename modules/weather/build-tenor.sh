#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SDK="${TENOR_SDK:-$ROOT/tenor-sdk-2026-12-44}"
TENORC="$SDK/bin/tenorc"
OUT="$ROOT/modules/weather/bin/weather_worker"

if [[ ! -x "$TENORC" ]]; then
    echo "tenorc not found or not executable at: $TENORC" >&2
    exit 1
fi

mkdir -p "$(dirname "$OUT")"
if [[ ! -w "${TMPDIR:-/tmp}" ]]; then
    export TMPDIR="$ROOT/.tenor-tmp"
    mkdir -p "$TMPDIR"
    trap 'rm -rf "$TMPDIR"' EXIT
fi
"$TENORC" --target-cpu=x86-64 --opt-level=2 -o "$OUT" "$ROOT/modules/weather/tenor"
chmod +x "$OUT"
ls -lh "$OUT"

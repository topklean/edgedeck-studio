#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

SDK="${TENOR_SDK:-tenor}"
TENORC="$SDK/bin/tenorc"
OUT="core/bin/file_browser_worker"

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
"$TENORC" --fast -o "$OUT" "core/tenor"
chmod +x "$OUT"
ls -lh "$OUT"

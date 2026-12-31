#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

SDK="${TENOR_SDK:-tenor}"
TENORC="$SDK/bin/tenorc"
WEB_LIB="$SDK/lib/tenor-web.folio"
COMPILER_LIB="$SDK/lib/tenor-compiler.folio"
OUT="core/bin/edgedeck-core"
MODE="--fast"

if [[ "${1:-}" == "--release" ]]; then
    MODE="--opt-level 3 --compress"
fi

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

# shellcheck disable=SC2086
"$TENORC" $MODE \
    --library "$WEB_LIB" \
    --library "$COMPILER_LIB" \
    -o "$OUT" \
    "core/edgedeck-core/src"

chmod +x "$OUT"
ls -lh "$OUT"

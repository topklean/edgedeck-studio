#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

SDK="${TENOR_SDK:-tenor}"
TENORC="$SDK/bin/tenorc"
WEB_LIB="$SDK/lib/tenor-web.folio"
COMPILER_LIB="$SDK/lib/tenor-compiler.folio"
OUT="core/bin/edgedeck-core"
MODE="--fast"
MODE_LABEL="fast (debug)"

if [[ "${1:-}" == "--release" ]]; then
    MODE="--opt-level 3 --compress"
    MODE_LABEL="release (-O3 + compress)"
fi

if [[ ! -x "$TENORC" ]]; then
    echo "[edgedeck-core] ERROR: tenorc not found or not executable at: $TENORC" >&2
    exit 1
fi

SRC_COUNT=$(find core/edgedeck-core/src -maxdepth 1 -name '*.tenor' | wc -l | tr -d ' ')
echo "[edgedeck-core] [1/3] Configuration: mode=$MODE_LABEL | sources=${SRC_COUNT} fichiers .tenor | sdk=$SDK"

mkdir -p "$(dirname "$OUT")"
if [[ ! -w "${TMPDIR:-/tmp}" ]]; then
    export TMPDIR=".tenor-tmp"
    mkdir -p "$TMPDIR"
    trap 'rm -rf "$TMPDIR"' EXIT
fi

echo "[edgedeck-core] [2/3] Compilation Tenor -> $OUT (peut prendre quelques secondes en --release)..."
T_START=$(date +%s)
# shellcheck disable=SC2086
"$TENORC" $MODE \
    --library "$WEB_LIB" \
    --library "$COMPILER_LIB" \
    -o "$OUT" \
    "core/edgedeck-core/src"
T_END=$(date +%s)
echo "[edgedeck-core]       Compilation terminée en $((T_END - T_START))s."

chmod +x "$OUT"
STDLIB_COPIED=0
for candidate in "$SDK/bin/tenor-stdlib.folio" "$SDK/lib/tenor-stdlib.folio"; do
    if [[ -f "$candidate" ]]; then
        cp -f "$candidate" "$(dirname "$OUT")/tenor-stdlib.folio"
        echo "[edgedeck-core] [3/3] Copie stdlib: $candidate -> $(dirname "$OUT")/tenor-stdlib.folio"
        STDLIB_COPIED=1
        break
    fi
done
if [[ "$STDLIB_COPIED" -eq 0 ]]; then
    echo "[edgedeck-core] [3/3] ATTENTION: tenor-stdlib.folio introuvable dans $SDK" >&2
fi

ls -lh "$OUT" "$(dirname "$OUT")/tenor-stdlib.folio" 2>/dev/null || ls -lh "$OUT"
echo "[edgedeck-core] OK: binaire prêt ($OUT)"

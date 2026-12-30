#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

SDK="${TENOR_SDK:-tenor}"
TENORC="$SDK/bin/tenorc"

if [[ ! -x "$TENORC" ]]; then
    echo "tenorc not found or not executable at: $TENORC" >&2
    exit 1
fi

mkdir -p "core/bin"
if [[ ! -w "${TMPDIR:-/tmp}" ]]; then
    export TMPDIR=".tenor-tmp"
    mkdir -p "$TMPDIR"
    trap 'rm -rf "$TMPDIR"' EXIT
fi

build_worker() {
    local src="$1"
    local out="$2"
    "$TENORC" --fast -o "$out" "$src"
    chmod +x "$out"
    ls -lh "$out"
}

build_worker "core/tenor" "core/bin/file_browser_worker"
build_worker "core/tenor-macro" "core/bin/macro_worker"

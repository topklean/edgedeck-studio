#!/usr/bin/env bash
# Strict automated gate; run all available stages even if one fails/skips.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
printf 'EdgeDeck Studio %s - gate QA\n' "$(cat VERSION)"
offline=0; qt=0
./scripts/test.sh || offline=$?
if command -v python3 >/dev/null; then
    python3 scripts/test-qml.py all "$@" || qt=$?
else
    echo 'SKIP Qt: python3 absent'; qt=77
fi
status() { case "$1" in 0) echo PASS;; 77) echo SKIP;; *) echo FAIL;; esac; }
printf '\nBilan QA : hors interface=%s (%s), Qt/Quickshell=%s (%s)\n' "$(status "$offline")" "$offline" "$(status "$qt")" "$qt"
if [[ $offline != 0 && $offline != 77 || $qt != 0 && $qt != 77 ]]; then echo 'QA: FAIL'; exit 1; fi
if [[ $offline == 77 || $qt == 77 ]]; then echo 'QA: SKIP (validation partielle)'; exit 77; fi
echo 'QA: PASS (recette materielle distincte)'

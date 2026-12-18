#!/usr/bin/env bash
# PASS=0, FAIL=1, SKIP=77. Missing optional tools do not stop other checks.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
export PYTHONDONTWRITEBYTECODE=1
printf 'EdgeDeck Studio %s - tests hors interface graphique\n' "$(cat VERSION)"
failed=0; skipped=0
stage() {
    local label=$1 rc=0; shift
    printf '\n--- %s ---\n' "$label"
    "$@" || rc=$?
    case $rc in
        0) printf '%s: PASS\n' "$label";;
        77) printf '%s: SKIP\n' "$label"; skipped=1;;
        *) printf '%s: FAIL (code %s)\n' "$label" "$rc"; failed=1;;
    esac
}
python_tests() {
    if ! command -v python3 >/dev/null; then echo 'SKIP: python3 absent'; return 77; fi
    python3 --version || return 1
    python3 -m unittest discover -s tests -p 'test_*.py'
}
js_tests() {
    if ! command -v node >/dev/null; then echo 'SKIP: Node.js absent; suites JavaScript non executees (facultatif sur le poste)'; return 77; fi
    node --version || return 1
    local test rc=0
    for test in tests/test_*.js; do
        printf '\n%s\n' "$test"
        node "$test" || rc=1
    done
    return "$rc"
}
bash_checks() {
    local script rc=0
    for script in launch.sh studio.sh overview.sh scripts/*.sh scripts/dev-plugin scripts/test-contracts; do bash -n "$script" || rc=1; done
    return "$rc"
}
data_checks() {
    if ! command -v python3 >/dev/null; then echo 'SKIP: python3 absent'; return 77; fi
    python3 - <<'PY'
import ast, json, pathlib, xml.etree.ElementTree as ET
root = pathlib.Path('.')
for p in list(root.glob('backend/*.py')) + list(root.glob('scripts/*.py')) + [root / "scripts/create-plugin", root / "scripts/test-plugin"]:
    ast.parse(p.read_text(encoding='utf-8'), filename=str(p))
for p in root.glob('backend/*.json'):
    json.loads(p.read_text(encoding='utf-8'))
svgs = list(root.rglob('*.svg'))
for p in svgs:
    ET.parse(p)
print(f'Python AST, JSON backend et {len(svgs)} SVG : OK')
PY
}
stage Python python_tests
stage JavaScript js_tests
stage Bash bash_checks
stage 'AST / JSON / SVG' data_checks
printf '\nTests hors interface: '
if ((failed)); then echo FAIL; exit 1; fi
if ((skipped)); then echo 'SKIP (validation partielle)'; exit 77; fi
echo 'PASS (QML/Wayland et materiel reel non couverts)'

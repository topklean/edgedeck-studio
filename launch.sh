#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
export EDGE_OUTPUT="${EDGE_OUTPUT:-DP-3}"
export EDGE_STUDIO_OUTPUT="${EDGE_STUDIO_OUTPUT:-DP-1}"
export EDGE_VIDEOS="${EDGE_VIDEOS:-$HOME/Videos/EdgeDeck}"
export EDGE_STUDIO_CONFIG="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
mkdir -p -- "$EDGE_VIDEOS" "$EDGE_STUDIO_CONFIG" "${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck"
if [[ ! -e "$EDGE_STUDIO_CONFIG/dashboard.json" ]]; then
  (umask 077; set -o noclobber; printf '%s\n' '{"schemaVersion":1,"themeIndex":0,"currentPage":"page-1","pages":[{"pid":"page-1","name":"Page 1"}],"widgets":[]}' > "$EDGE_STUDIO_CONFIG/dashboard.json")
fi
command -v quickshell >/dev/null || { echo 'Quickshell manquant.' >&2; exit 1; }
python3 -c 'import PySide6.QtWidgets' >/dev/null 2>&1 || echo 'Tray PySide6 manquante : installer pyside6; Studio sera ouvert en secours.' >&2
export QT_QUICK_CONTROLS_STYLE="${QT_QUICK_CONTROLS_STYLE:-Basic}"
# FFmpeg writes directly to stderr, outside Qt logging rules.
if sed -uE -f "$PWD/scripts/hls-console.sed" </dev/null 2>/dev/null; then
    exec 2> >(sed -uE -f "$PWD/scripts/hls-console.sed" >&2)
fi
exec quickshell -p "$PWD/shell.qml"

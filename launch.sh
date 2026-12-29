#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

usage() {
  cat <<'EOF'
Usage: ./launch.sh [OPTIONS] [-- QUICKSHELL_ARGS...]

Options de logs :
  -l, --log-level LEVEL   Niveau de verbosité : quiet | error (défaut) | warn | info | debug
  -q, --quiet             Alias pour --log-level quiet
  -v, --verbose           Alias pour --log-level info
  -vv, --debug            Alias pour --log-level debug
  -h, --help              Afficher cette aide

Variable d'environnement équivalente : EDGE_LOG_LEVEL (défaut : error)
EOF
}

LOG_LEVEL="${EDGE_LOG_LEVEL:-error}"
EXTRA_QS_ARGS=()

while (($# > 0)); do
  case "$1" in
    -l|--log-level)
      (($# >= 2)) || { echo "Erreur : $1 attend un niveau (quiet|error|warn|info|debug)." >&2; exit 2; }
      LOG_LEVEL="$2"
      shift 2
      ;;
    --log-level=*)
      LOG_LEVEL="${1#*=}"
      shift
      ;;
    -q|--quiet)
      LOG_LEVEL="quiet"
      shift
      ;;
    -v|--verbose)
      LOG_LEVEL="info"
      shift
      ;;
    -vv|--debug)
      LOG_LEVEL="debug"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      EXTRA_QS_ARGS+=("$@")
      break
      ;;
    *)
      EXTRA_QS_ARGS+=("$1")
      shift
      ;;
  esac
done

QS_LOG_ARGS=()
case "${LOG_LEVEL,,}" in
  quiet|none|off)
    LOG_RULES="*.debug=false;*.info=false;*.warning=false;*.critical=false"
    ;;
  error|err)
    LOG_RULES="*.debug=false;*.info=false;*.warning=false"
    ;;
  warn|warning)
    LOG_RULES="*.debug=false;*.info=false"
    ;;
  info)
    LOG_RULES="*.debug=false"
    QS_LOG_ARGS+=(-v)
    ;;
  debug|trace)
    LOG_RULES=""
    QS_LOG_ARGS+=(-vv)
    ;;
  *)
    echo "Niveau de log inconnu : '$LOG_LEVEL' (attendu : quiet|error|warn|info|debug)." >&2
    exit 2
    ;;
esac

if [[ -n "$LOG_RULES" ]]; then
  export QT_LOGGING_RULES="${QT_LOGGING_RULES:+${QT_LOGGING_RULES};}${LOG_RULES}"
  QS_LOG_ARGS+=(--log-rules "$LOG_RULES")
fi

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
exec quickshell "${QS_LOG_ARGS[@]}" -p "$PWD/shell.qml" "${EXTRA_QS_ARGS[@]}"

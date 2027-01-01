#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

usage() {
  cat <<'EOF'
Usage: ./launch.sh [OPTIONS] [-- EXTRA_ARGS...]

Options :
  -l, --log-level LEVEL   Niveau de verbosité : quiet | error (défaut) | warn | info | debug
  -q, --quiet             Alias pour --log-level quiet
  -v, --verbose           Alias pour --log-level info
  -vv, --debug            Alias pour --log-level debug
  --tray, --no-studio     Démarrer dans le tray sans ouvrir Studio (économise ~250–350 Mo RAM)
  --quickshell            Forcer le repli historique Quickshell au lieu de edgedeck-desktop
  -h, --help              Afficher cette aide

Variables d'environnement utiles :
  EDGE_LOG_LEVEL          Niveau de log (défaut : error)
  EDGE_STUDIO_OPEN        1 = ouvrir Studio au démarrage, 0 = tray seul
  EDGE_FORCE_QUICKSHELL   1 = forcer Quickshell
  MALLOC_ARENA_MAX        Nombre d'arènes glibc (défaut : 2)
EOF
}

LOG_LEVEL="${EDGE_LOG_LEVEL:-error}"
FORCE_QUICKSHELL="${EDGE_FORCE_QUICKSHELL:-0}"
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
    --tray|--no-studio)
      export EDGE_STUDIO_OPEN="0"
      shift
      ;;
    --quickshell)
      FORCE_QUICKSHELL="1"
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
export MALLOC_ARENA_MAX="${MALLOC_ARENA_MAX:-2}"
export QT_QUICK_CONTROLS_STYLE="${QT_QUICK_CONTROLS_STYLE:-Basic}"
export EDGEDECK_ROOT="$PWD"

mkdir -p -- "$EDGE_VIDEOS" "$EDGE_STUDIO_CONFIG" "${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck"
if [[ ! -e "$EDGE_STUDIO_CONFIG/dashboard.json" ]]; then
  (umask 077; set -o noclobber; printf '%s\n' '{"schemaVersion":1,"themeIndex":0,"currentPage":"page-1","pages":[{"pid":"page-1","name":"Page 1"}],"widgets":[]}' > "$EDGE_STUDIO_CONFIG/dashboard.json")
fi

# FFmpeg writes directly to stderr, outside Qt logging rules.
if sed -uE -f "$PWD/scripts/hls-console.sed" </dev/null 2>/dev/null; then
    exec 2> >(sed -uE -f "$PWD/scripts/hls-console.sed" >&2)
fi

NATIVE_BIN="$PWD/desktop/build/edgedeck-desktop"
if [[ "$FORCE_QUICKSHELL" != "1" && -x "$NATIVE_BIN" ]]; then
  exec "$NATIVE_BIN" "${EXTRA_QS_ARGS[@]}"
fi

if [[ "$FORCE_QUICKSHELL" != "1" ]]; then
  echo "Info : binaire natif absent ($NATIVE_BIN) — lancer './scripts/build-all.sh' pour le compiler. Repli sur Quickshell." >&2
fi
command -v quickshell >/dev/null || { echo 'Ni edgedeck-desktop ni quickshell trouvés. Compiler avec ./scripts/build-all.sh.' >&2; exit 1; }
python3 -c 'import PySide6.QtWidgets' >/dev/null 2>&1 || echo 'Tray PySide6 manquante : installer pyside6; Studio sera ouvert en secours.' >&2
exec quickshell "${QS_LOG_ARGS[@]}" -p "$PWD/shell.qml" "${EXTRA_QS_ARGS[@]}"

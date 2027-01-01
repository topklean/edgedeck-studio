#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

usage() {
  cat <<'EOF'
Usage: ./scripts/build-all.sh [OPTIONS]

Compile en une seule commande les deux binaires natifs d'EdgeDeck Studio :
  1. core/bin/edgedeck-core         (daemon Tenor)
  2. desktop/build/edgedeck-desktop (hôte natif Qt 6 / C++)

Options :
  --fast          Compile edgedeck-core en mode rapide (--fast, par défaut)
  --release       Compile edgedeck-core avec optimisations (-O3 + compress)
  --core-only     Compile uniquement edgedeck-core
  --desktop-only  Compile uniquement edgedeck-desktop
  --clean         Nettoie desktop/build avant configuration CMake
  -h, --help      Afficher cette aide

Variables utiles :
  TENOR_SDK       Chemin vers le SDK Tenor (auto-détecté : ./tenor ou ../tenor)
  CMAKE_BUILD_TYPE  Type de build CMake (défaut : Release)
EOF
}

CORE_MODE="--fast"
BUILD_CORE=1
BUILD_DESKTOP=1
CLEAN_DESKTOP=0

while (($# > 0)); do
  case "$1" in
    --fast)
      CORE_MODE="--fast"
      shift
      ;;
    --release)
      CORE_MODE="--release"
      shift
      ;;
    --core-only)
      BUILD_DESKTOP=0
      shift
      ;;
    --desktop-only)
      BUILD_CORE=0
      shift
      ;;
    --clean)
      CLEAN_DESKTOP=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Option inconnue : '$1' (utiliser --help)." >&2
      exit 2
      ;;
  esac
done

T0=$(date +%s)

if [[ "$BUILD_CORE" -eq 1 ]]; then
  if [[ -z "${TENOR_SDK:-}" ]]; then
    if [[ -x "$PWD/tenor/bin/tenorc" ]]; then
      export TENOR_SDK="$PWD/tenor"
    elif [[ -x "$PWD/../../tenor/bin/tenorc" ]]; then
      export TENOR_SDK="$(cd "$PWD/../../tenor" && pwd)"
    elif [[ -x "$PWD/../tenor/bin/tenorc" ]]; then
      export TENOR_SDK="$(cd "$PWD/../tenor" && pwd)"
    fi
  fi
  echo "=== [1/2] Build edgedeck-core ($CORE_MODE) ==="
  if [[ "$CORE_MODE" == "--release" ]]; then
    ./core/edgedeck-core/build.sh --release
  else
    ./core/edgedeck-core/build.sh
  fi
fi

if [[ "$BUILD_DESKTOP" -eq 1 ]]; then
  echo "=== [2/2] Build edgedeck-desktop (CMake ${CMAKE_BUILD_TYPE:-Release}) ==="
  if [[ "$CLEAN_DESKTOP" -eq 1 ]]; then
    rm -rf desktop/build
  fi
  cmake -S desktop -B desktop/build -DCMAKE_BUILD_TYPE="${CMAKE_BUILD_TYPE:-Release}"
  cmake --build desktop/build -j"$(nproc 2>/dev/null || echo 4)"
fi

T1=$(date +%s)
echo ""
echo "=== Résumé build-all ($((T1 - T0))s) ==="
[[ -x core/bin/edgedeck-core ]] && ls -lh core/bin/edgedeck-core
[[ -x desktop/build/edgedeck-desktop ]] && ls -lh desktop/build/edgedeck-desktop
echo "Lancement : ./launch.sh (ou ./launch.sh --tray pour démarrer sans ouvrir Studio)"

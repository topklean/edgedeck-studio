#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
exec quickshell -p "$PWD/shell.qml" ipc call edgedeck overview

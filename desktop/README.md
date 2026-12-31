# Hôte Desktop natif Qt 6 (sans Quickshell) — Jalon 5

Wrapper C++17 minimal multiplateforme (**Linux, Windows, macOS**) qui démarre `core/bin/edgedeck-core` et charge l'interface Qt 6 / QML sans Quickshell.

```bash
cmake -S desktop -B desktop/build -DCMAKE_BUILD_TYPE=Release
cmake --build desktop/build -j
EDGEDECK_ROOT="$PWD" ./desktop/build/edgedeck-desktop
```

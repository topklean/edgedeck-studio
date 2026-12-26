# Guide de développement — EdgeDeck Studio

> Version compacte. Guide complet archivé : [backup intégral](history/v0.6.10-full-2026-12-26/docs/DEVELOPMENT.md).

## Démarrage & lancement
```bash
./launch.sh          # Lance Deck + Studio (Quickshell sur shell.qml)
./studio.sh          # Ouvre/bascule la fenêtre Studio via IPC
./overview.sh        # Bascule la Vue d’ensemble via IPC
```
- **Prérequis** : Arch Linux, Wayland/Niri, Qt 6 / Quickshell, Python 3, PipeWire ; optionnels : `node` (suites JS), `ffmpeg` (waveforms musique), `streamlink` (Twitch), `zenity`/`kdialog` (sélecteurs locaux).

## Cycle de travail & tests
```bash
./scripts/test-module.sh studio        # Tests ciblés rapides (core|studio|twitch|audio|drawer|monitoring|media|navigation|system|design)
./scripts/test.sh                      # Suite complète hors-GUI (Python, JS, bash -n, AST/JSON/SVG)
./scripts/test-plugin devices --static # Validation extension M03
python3 scripts/test-qml.py lint       # Gate QML (puis components, smoke séparément)
```

## Pièges Qt 6 / Quickshell connus
- `font.pixelSize` exige strictement un **entier** (`int`), jamais un flottant.
- Dans `ScrollView`, déclarer `parent`, `x`, `y`, `height: availableHeight`, `z: 5` sur les `ScrollBar.vertical` personnalisés.
- `FileView.reload()` est asynchrone : toujours appeler `waitForJob()` avant `text()` lors d’un changement de `path`.
- Dans `Process` one-shot JSON : consommer dès `SplitParser.onRead` + fallback `Qt.callLater` dans `onExited`.
- Ne jamais redéclarer une `required property` du même nom dans un sous-type QML (shadowing).
- Ne jamais nommer un rôle `ListModel` directement `icon` sur un `Button` (conflit avec `AbstractButton.icon`).

# EdgeDeck Studio — v0.6.10

Dashboard tactile Arch Linux/Niri/Wayland/Quickshell, 2560 × 720, canvas logique 1280 × 360. Studio sur autre écran. Qt 6/QML/JS et Python.

## Architecture
`shell.qml` assemble ; `core` porte store, catalogue et orchestration ; `widgets` et `pages` portent les vues ; `modules` contient les services spécialisés ; `design` fournit tokens et composants ; `studio` configure ; `backend` collecte. `DashboardStore` est l’autorité persistante (schéma 1). `Layout.js` reste la façade.

## Index des modules
- [core](core/MODULE_CONTEXT.md) : Store, catalogue, géométrie, suppression, Undo/Redo et orchestration des collecteurs.
- [backend](backend/MODULE_CONTEXT.md) : Workers Python, transport, OBS WebSocket v5, multi-comptes Twitch et export JSON.
- [studio](studio/MODULE_CONTEXT.md) : Fenêtre de configuration, aperçus passifs, inspecteur Option B et barre d’état.
- [design](design/MODULE_CONTEXT.md) : Tokens, clipping arrondi/capsule (`EdgeRoundedClip`), composants visuels et thèmes.
- [audio](modules/audio/MODULE_CONTEXT.md) : PipeWire, mixeur, routage et [Waveform](modules/audio/waveform/MODULE_CONTEXT.md).
- [drawer](modules/drawer/MODULE_CONTEXT.md) : Tiroir global et commandes audio.
- [monitoring](modules/monitoring/MODULE_CONTEXT.md) : Métriques système, couleurs 3 zones et simulation éphémère.
- [system](modules/system/MODULE_CONTEXT.md) : Collecte système et intégration du poste.
- [media](modules/media/MODULE_CONTEXT.md) : Lecteurs locaux, MPRIS et sorties audio.
- [navigation](modules/navigation/MODULE_CONTEXT.md) : Swipe, Overview et arbitrage des gestes.
- [twitch](modules/twitch/MODULE_CONTEXT.md) : Multi-comptes, favoris affiliés par compte, lecture unique et chat.
- [devices](plugins/devices/MODULE_CONTEXT.md) : Onglet M03, singleton `qs.plugins.devices.runtime`, EDID/DDC/CI et commandes réversibles 20 s.

## État et frontières

- Référence `0.6.10` (`main`), lots 0–16 clos, lot 17 reporté, qualification `0.7.0` ouverte : [état](DEV_STATE.md), [reprise](docs/REPRISE.md), [roadmap](docs/ROADMAP.md).
- [Architecture modulaire](docs/ARCHITECTURE_TARGET.md), [contrats M01–M06](docs/contracts/modular-boundaries.md), [registre API 1](plugins/README.md), [guide extensions](docs/EXTENSION_DEVELOPMENT.md), [Lab](lab/README.md).
- Reprise ciblée (lot 15) uniquement pour une extension au périmètre local démontré ; sinon régime global.

## Références ciblées

- [AGENTS](AGENTS.md) · [développement](docs/DEVELOPMENT.md) · [release](docs/RELEASE.md) · [guide doc](docs/DOCS_GUIDE.md).
- [Fonctionnalités et catalogue](docs/FUNCTIONALITIES.md) · [Design System](docs/DESIGN_SYSTEM.md) · [contrats](docs/contracts/INDEX.md) · [QA](docs/QA.md) · [preuves](docs/VALIDATION.txt).
- [Archives v0.6.10](docs/history/v0.6.10/README.md) · [Archives modularisation 0.6.9](docs/history/modularisation-0.6.9/README.md) : consultation ciblée uniquement, jamais comme état courant.

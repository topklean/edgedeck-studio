# EdgeDeck Studio — Index projet (`0.7.6`)

Dashboard tactile Arch Linux / Niri / Wayland / Quickshell (`2560×720`, canvas logique `1280×360`, grille `64×18`) + Studio sur écran secondaire. Stack : Qt 6 / QML / JS + Python.

## Architecture rapide
`shell.qml` assemble ; `core` porte store (`DashboardStore`, schéma 1), façade (`Layout.js`), profils (`ProfileManager`) et collecteurs ; `widgets`/`pages` portent les vues ; `modules` porte les services ; `design` porte tokens/composants ; `studio` configure ; `backend` exécute les workers Python isolés.

## Modules (`MODULE_CONTEXT.md`)
- [core](core/MODULE_CONTEXT.md) — Store schéma 1, catalogue (131 kinds), géométrie, Undo/Redo, profils, multi-Deck (`DeckCanvas`, `DeckSecondaryStore`), i18n (`I18n`), collecteurs.
- [backend](backend/MODULE_CONTEXT.md) — Workers Python isolés, i18n (`i18n.py`, `tray.py`), profils/transfert, thèmes d’icônes, Twitch multi-comptes, OBS WS v5, musique, export.
- [studio](studio/MODULE_CONTEXT.md) — Fenêtre config, profils H2/T1, icônes de pages, catalogue A+C, inspecteur Option B, aperçus passifs.
- [design](design/MODULE_CONTEXT.md) — Tokens, `EdgeRoundedClip`, composants tactiles et thèmes.
- [audio](modules/audio/MODULE_CONTEXT.md) — PipeWire, mixeur, routage, [Waveform](modules/audio/waveform/MODULE_CONTEXT.md).
- [drawer](modules/drawer/MODULE_CONTEXT.md) · [monitoring](modules/monitoring/MODULE_CONTEXT.md) · [system](modules/system/MODULE_CONTEXT.md) · [media](modules/media/MODULE_CONTEXT.md) · [music](modules/music/MODULE_CONTEXT.md) · [navigation](modules/navigation/MODULE_CONTEXT.md).
- [twitch](modules/twitch/MODULE_CONTEXT.md) — Multi-comptes, favoris affiliés, lecteur unique, chat.
- [devices](plugins/devices/MODULE_CONTEXT.md) — Extension M03, EDID/DDC/CI, commandes réversibles 20 s.

## Références à la demande
- Règles & état : [AGENTS](AGENTS.md) · [DEV_STATE](DEV_STATE.md) · [REPRISE](docs/REPRISE.md) · [ROADMAP](docs/ROADMAP.md) · [TECH_DEBT](docs/TECH_DEBT.md).
- Specs & design : [FUNCTIONALITIES](docs/FUNCTIONALITIES.md) · [DESIGN_SYSTEM](docs/DESIGN_SYSTEM.md) · [ARCHITECTURE](docs/ARCHITECTURE.md) · [ARCHITECTURE_TARGET](docs/ARCHITECTURE_TARGET.md).
- Contrats : [INDEX](docs/contracts/INDEX.md) · [dashboard-schema](docs/contracts/dashboard-schema.md) · [modular-boundaries](docs/contracts/modular-boundaries.md).
- Dev / QA / Release : [DEVELOPMENT](docs/DEVELOPMENT.md) · [QA](docs/QA.md) · [RELEASE](docs/RELEASE.md) · [plugins/README](plugins/README.md) · [EXTENSION_DEVELOPMENT](docs/EXTENSION_DEVELOPMENT.md).
- Archives (hors lecture courante) : [backup intégral 0.6.10](docs/history/v0.6.10-full-2026-12-26/README.md).
- Idées (hors lecture courante, uniquement sur demande explicite) : [IDEAS](docs/IDEAS.md).

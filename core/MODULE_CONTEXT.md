# Module `core`

## Points d’entrée
`DashboardStore.qml`, `ProfileManager.qml`, `FileBrowserService.qml`, `FileBrowserOverlay.qml`, `core/tenor/FileBrowserWorker.tenor`, `core/tenor-macro/MacroWorker.tenor`, `core/edgedeck-core/`, `core/MacroRegistry.js`, `core/build-tenor.sh`, `Layout.js`, `LayoutCatalog.js`, `LayoutOptions.js`, `LayoutGeometry.js`, `LayoutValidation.js`, `LayoutPersistence.js`, `DashboardRequirements.qml`, `DashboardCollectors.qml`, `Deletion.js`, `UndoHistory.js`, `CanvasDrag.js`, `TwitchAccount.qml`, `ObsAccount.qml`, `ObsMacroRunner.qml`, `plugin_registry.py`, `DeckTarget.js`.

## État & invariants
- **Store & profils** : `DashboardStore` autorité persistante schéma 1 (`FileView` atomique, `reloadFromPath` avec `waitForJob()`, `flushToDisk()`, Undo/Redo 10 étapes conservé par chemin `_historyByPath`, `setPageIcon`, `musicLibraryRevision`). `ProfileManager` orchestre `backend/profiles.py` (migration M1, bascule B1, inspection, transfert T1).
- **M04 & opaques** : `LayoutPersistence.js` préserve les données opaques (`preservedJson`) ; `pluginSetting`/`setPluginSetting` isolés par `(wid, kind)` (utilisés par `audio_waveform`, OBS, `group_frame`, `music_player`).
- **Catalogue & collecteurs** : `131` kinds natifs, grille `64×18`, `backdrop: true` (`group_frame`), `single: true` (`favorites`, `twitch`), `DashboardCollectors` (3 `Process` : monitoring, Twitch, OBS + `restartProfileCollectors()`).

## Validation
`./scripts/test-module.sh core` · archive : [backup 0.6.10](../docs/history/v0.6.10-full-2026-12-26/core/MODULE_CONTEXT.md).

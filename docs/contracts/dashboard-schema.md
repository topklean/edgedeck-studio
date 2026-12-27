# Contrat Dashboard — Schéma 1

> Version compacte. Version longue archivée : [backup intégral](../history/v0.6.10-full-2026-12-26/docs/contracts/dashboard-schema.md).

## Structure canonique (`dashboard.json`)
- **Références exécutables** : `core/Layout.js` (`validate`, `globalOptions`, `readDashboard`, `dashboardSnapshot`) et `core/DashboardStore.qml` (`snapshot`, `load`, `save`, setters).
- **Racine** : `{ schemaVersion: 1, themeIndex, globalSettings, currentPage, pages: [{pid, name, icon}], widgets: [{wid, pid, kind, gx, gy, gw, gh, ...}] }`.
- **Limites** : grille `64 × 18` (canvas logique `1280 × 360`), max `32` pages, `128` widgets ; IDs stables ; sauvegarde atomique via `FileView` (suspendue sur JSON illisible).
- **Clés facultatives compatibles schéma 1 (zéro migration destructive)** :
  - `canvasCols` (entier `12..96`, défaut `64`) et `canvasRows` (entier `12..96`, défaut `18`, omis si défaut `64 × 18`) : espace logique `canvasCols*20 × canvasRows*20` ajusté à la résolution de l’écran du profil.
  - `pages[].icon` (`^[a-z0-9][a-z0-9_-]{0,63}$`, défaut `""`) et `globalSettings.pageIconTheme` (défaut `"builtin"`).
  - `globalSettings.confirmDeletion` (bool, défaut `true`), `sliderHandleStyle` (inclut `soft-b`).
  - `widgets[].audioDeviceId` (`""`, `hex:...` ou `text:...` sur `favorites`/`video`/`music_player`).
  - `widgets[].twitchAccountId` (`^[0-9]{1,32}$` sur les 9 widgets Twitch).
  - `drawerAudioSelection` (`""` = auto, `"[]"` = vide explicite) ; `audioOrderJson` et `drawerAudioOrder` indépendants.

## Paramètres locaux M04 (`pluginSettings`)
- Enveloppe facultative par `wid/kind` : `{"version": 1, "values": { ... }}` (scalaires JSON uniquement : chaîne, booléen, nombre fini sûr ; aucun secret).
- Accès unique via `DashboardStore.pluginSetting(wid, contract, key)` et `setPluginSetting(wid, contract, key, value)` avec règles JS pures locales. Un `kind` n’accède jamais aux clés d’un autre `kind`.
- **Frontière de persistance** (`core/LayoutPersistence.js`) : `readDashboard` sépare le modèle canonique des champs inconnus/opaques (`preservedJson`) ; `dashboardSnapshot` les réassemble par `pid` et `(wid, kind)`. Les données opaques ne deviennent jamais des rôles `ListModel`.
- **Waveform & MusicPlayer** : `audio_waveform` conserve `waveformPrefs` opaque en fallback de M04 ; `music_player` utilise M04 `MusicPlayer.contract`.

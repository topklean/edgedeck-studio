# Architecture technique — EdgeDeck Studio (`0.6.10`)

> Version compacte. Version illustrée complète archivée : [backup intégral](history/v0.6.10-full-2026-12-26/docs/ARCHITECTURE.md). Galerie des schémas SVG : [docs/images/architecture/README.md](images/architecture/README.md).

## Vue d’ensemble
Application hybride **Qt 6 / QML / Quickshell** (UI tactile + Studio) et **Python 3** (workers isolés JSON-lines sur `stdout`).

```
shell.qml (ShellRoot : services uniques + PanelWindow Deck + StudioWindow)
 ├── core/       DashboardStore (schéma 1), ProfileManager, Layout*.js, UndoHistory, Collectors, Obs/TwitchAccount
 ├── modules/    Services métier : audio (PipeWire, Waveform), twitch (lecteur unique, favoris), media, monitoring, drawer, navigation
 ├── widgets/    Vues Deck (WidgetHost, AudioMixer, MusicPlayer*, Obs*, Monitor*, GroupFrame…) + pages/FavoritesPage
 ├── studio/     StudioWindow, StudioHeader (profils H2), StudioPages, StudioPageList, StudioCanvasCatalog, Inspecteurs, GlobalSettings
 ├── design/     Tokens.js, EdgeRoundedClip, composants visuels partagés
 ├── backend/    Workers Python isolés (profile_paths.py, profiles.py, profile_transfer.py, icon_themes.py, music_library.py, monitoring.py, collector.py, chat*.py, twitch*.py, favorites*.py, obs_*.py)
 └── plugins/    Extensions API 1 (devices/ : onglet M03, EDID/DDC/CI)
```

## Invariants d’architecture
1. **Propriétaires uniques dans `shell.qml`** : 1 seul `ProfileManager`, 1 `DashboardStore`, 1 `AudioService` (`PwObjectTracker`), 1 `AudioRoutingService` (`MediaDevices`), 1 `MediaService`, 1 `TwitchAccount`, 1 `ObsAccount`, 1 `TwitchFavoritesService`, 1 `DashboardCollectors` (3 `Process`), 1 `ObsMacroRunner`, 1 lecteur Twitch (`FavoritesPage`).
2. **Passivité stricte de Studio** : aucun aperçu dans `StudioCanvasCatalog` ou `GlobalSettings` ne crée de `MediaPlayer`, `Process`, capture PipeWire ou worker réseau.
3. **Isolation par profil** : `backend/profile_paths.py` résout en lecture seule `<studio_root>/profiles/<active>/` et `<active>/accounts/` (`0700`, secrets `0600`), avec repli transparent sur les dossiers historiques en l’absence de `profiles.json`.
4. **Persistance atomique schéma 1** : `DashboardStore` via `FileView` (`atomicWrites: true`), conservation des données opaques et M04 `pluginSettings` via `core/LayoutPersistence.js`.
5. **Protocole backend** : workers Python indépendants (jamais d’imports croisés entre workers), JSON-lines stricts via `backend/backend_protocol.py`, aucun secret dans logs, stdout ou `dashboard.json`.

## Schémas clés
Voir la galerie complète [docs/images/architecture/README.md](images/architecture/README.md) (notamment `35-shell` à `42-modele`, `46-twitch-relais` à `51-studio-controles`, `34-backend-frontieres`).

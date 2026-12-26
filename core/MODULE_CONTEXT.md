# Module core

## Responsabilité
Store persistant, catalogue, géométrie, suppression vérifiée, historique Undo/Redo, persistance M04 et orchestration des collecteurs.

## Points d’entrée
`DashboardStore.qml`, `Layout.js`, `LayoutCatalog.js`, `LayoutOptions.js`, `LayoutGeometry.js`, `LayoutValidation.js`, `LayoutPersistence.js`, `DashboardRequirements.qml`, `DashboardCollectors.qml`, `Deletion.js`, `UndoHistory.js`, `CanvasDrag.js`, `TwitchAccount.qml`, `ObsAccount.qml`, `ObsMacroRunner.qml`, `plugin_registry.py`, `DeckTarget.js`.

## État courant et invariants

- **Façade et schéma 1** : `Layout.js` stable ; `DashboardStore` autorité persistante unique (sauvegarde atomique via `FileView`, `saveState` temps réel `pending`/`saving`/`saved`/`error`, historique Undo/Redo borné à 10 étapes réconcilié sur place sans recréer les widgets). Échec fail-closed sur `kind` inconnu.
- **Persistance M04 et données opaques** : [LayoutPersistence.js](LayoutPersistence.js) sépare rôles canoniques et données opaques (`readDashboard`/`dashboardSnapshot`). `DashboardStore.pluginSetting`/`setPluginSetting` ciblent un `wid` et le contrat de son `kind` (utilisé par `audio_waveform`, `obs_scene`, `obs_source*`, `obs_filter*`, `obs_macro`, `group_frame`, `music_player`), sans jamais exposer les données opaques aux vues. `musicLibraryRevision` / `notifyMusicLibraryChanged()` synchronisent en mémoire la bibliothèque musicale entre Deck et Studio. Voir [contrat schéma 1](../docs/contracts/dashboard-schema.md).
- **Catalogue et options** : grille 64 × 18 (pas `0.5` / `1` / `2`, placement libre `0.05`), couche arrière-plan `backdrop: true` (`group_frame`), `titleVAlign`, options monitoring 3 zones (`MonitorZones.js`), rôle schéma 1 `twitchAccountId` pour les 9 widgets Twitch (`isTwitchWidget`), préférences Twitch déléguées à [TwitchPreferences.js](../modules/twitch/TwitchPreferences.js).
- **Services et collecteurs** : `ShellRoot` expose `twitchAccount` (multi-comptes), `twitchFavorites` (service par compte `forAccount`), `obsAccount` et `DashboardCollectors` (3 `Process` : monitoring, Twitch `collector.py`, OBS `obs_stream.py`). Rejet JSON non objet et CPU invalide avant publication ; erreurs métier acceptées.
- **Registre & Deck** : `plugin_registry.py` produit le registre API 1 hors ligne ; `DeckTarget.js` (`resolveDeck`) reste pur hors shell.

## Validation et archives
`./scripts/test-module.sh core` ; suite complète avant livraison. Historique antérieur : [archive v0.6.10](../docs/history/v0.6.10/core/MODULE_CONTEXT.md) · [référence v0.6.6](../docs/history/v0.6.6/core/MODULE_CONTEXT.md).

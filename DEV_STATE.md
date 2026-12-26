# État de développement — v0.6.10

> Archive intégrale pré-compression (53 fichiers) : [docs/history/v0.6.10-full-2026-12-26/README.md](docs/history/v0.6.10-full-2026-12-26/README.md).

## Référence active
- **Dépôt** : `topklean/edgedeck-studio` · **`VERSION`** : `0.6.10` · **Tag historique** : `v0.6.9-modularisation.1` (`672ea6c`) · **Dérogations actives** : aucune.
- **`main`** : fusion `feat/config-profiles` (`--no-ff`, base `48ec533`, candidat `774426f`, `VERSION` `0.6.10`).
- **Branche candidate active** : aucune (`main` propre, prêt pour `feat/music-player-v2`).

## Dernier lot clos — Profils de configuration complets (Lots A + B) + compression doc (2026-12-26)
- **Branche** : `feat/config-profiles` fusionnée dans `main` (`--no-ff`, base `48ec533`, candidat `774426f`, `VERSION` `0.6.10`) sur accord explicite du mainteneur.
- **Lot A (`872eb0e`, correctifs `66a52ab`)** : profils autonomes sous `~/.config/edge-deck-studio/profiles/<id>/` (`profile.json`, `dashboard.json`, `studio.ini`, `playlists/`, `playlist-orders.json`, `accounts/` en `0700` avec secrets Twitch/OBS en `0600`) ; migration M1 non destructive au 1er lancement vers « Principal » ; routage de tous les backends Python via `backend/profile_paths.py` ; bascule à chaud B1 (`core/ProfileManager.qml`, `DashboardStore.reloadFromPath` avec `disk.waitForJob()`, `flushToDisk()`, historique Undo/Redo conservé par profil `_historyByPath`) ; sélecteur H2 dans `StudioHeader.qml` (remplace `EdgeDeck Studio`, compact `< 1050 px`) ; `StudioProfileDialog.qml` (création, clonage sélectif, renommage, suppression).
- **Lot B (`8b51947`)** : copie/déplacement transactionnel entre profils (`backend/profile_transfer.py`, `profiles.py inspect|transfer --stdin`, `StudioProfileTransferDialog.qml`, raccourcis T1 sur lignes de pages et barre inspecteur, rechargement auto `applyActiveProfileMutation`) pour pages complètes, widgets (placement libre `64×18`), comptes Twitch + favoris (`0600`), OBS (`0600`), playlists + ordre, et copie des réglages globaux.
- **Documentation (`774426f`)** : backup intégral dans `docs/history/v0.6.10-full-2026-12-26/` (53 fichiers) et compression des 31 documents techniques actifs (`-82,6 %` octets, 0 lien cassé).
- **Validation** : Python **PASS (`250/250`)**, JS périmètre **PASS** (`test_profiles_ui` `74`, `test_tab_geometry`, `test_page_icons`, `test_studio_minimal`, `test_studio_catalog`, `test_layout`, `test_global_settings`, `test_undo_history`, `test_studio_preferences`), AST/JSON/`238` SVG **PASS**, Quickshell offscreen E2E Lots A+B **PASS** (zéro `WARN scene`). Validation réelle sur machine cible conduite par le mainteneur avant accord de fusion ; aucun gate `0` automatisé déduit.
- **Retour arrière** : `git revert -m 1 <merge-sha>` (fichiers historiques préservés intacts par la migration M1).

## Acquis consolidés sur `main` (`48ec533`)
- **Socle & modularisation** : `DashboardStore` autorité schéma 1 (`LayoutPersistence.js` + M04 `pluginSettings`), registre plugins API 1 (`plugins/README.md`), M01–M06, lots 0–16 clos, lot 17 reporté.
- **Widgets & services** : 130 kinds natifs — Monitoring (couleurs 3 zones, simulation Deck), Audio (PipeWire, mixeur, jauges pondérées par volume, routage individuel, Waveform natif M04), Lecteur musique local (`music_player` multi-formats, playlists `.m3u/.m3u8/.pls/.xspf`, tiroir haut→bas, drag & drop ordonné, jaquettes, 7 waveforms, sync Deck↔Studio), Twitch (multi-comptes `0600`, favoris par compte, lecteur unique, chat agrandi), OBS WebSocket v5 (8 widgets), `group_frame`, Devices (extension M03).
- **Studio** : catalogue Option A+C (`SplitView`, rail 2 blocs `48 px`), rail Pages rétractable `48 px` sans flyout, bulles haute visibilité, icônes de pages éditables (`pages[].icon`, clic droit immédiat sur barre d’actions, dialogue sélecteur, thèmes d’icônes téléchargeables Openclipart CC0 + import local dans *Réglages globaux*), inspecteur Option B (`StudioFold` + accordéon), scrollbars fines auto-masquées `4–5 px`, export JSON, barre d’état avec zoom et statut sauvegarde.

## Dettes & points ouverts
1. **Qualification `0.7.0` machine cible** : `python3 scripts/test-qml.py lint|components|smoke` et `./scripts/test-release.sh`.
2. **Suites JS préexistantes en échec sur `main`** (hors lots récents) : `test_audio_persistence`, `test_audio_routing`, `test_canvas_drag`, `test_dashboard_collectors`, `test_deletion`, `test_layout_persistence`/`test_store_settings` (`EACCES /tmp` en sandbox), `test_module_architecture`, `test_studio_theme`, `test_twitch_chat_controller`.
3. **Warning Python 3.14 non bloquant** : 5 `SyntaxWarning` dans `plugins/devices/device_apply.py` (L193–202).
4. **Backlog cadré non engagé** : widget quota Google Cloud / Gemini API (Option A, ADC).

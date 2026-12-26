# État de développement — v0.6.10

> Archive intégrale pré-compression (53 fichiers) : [docs/history/v0.6.10-full-2026-12-26/README.md](docs/history/v0.6.10-full-2026-12-26/README.md).

## Référence active
- **Dépôt** : `topklean/edgedeck-studio` · **`VERSION`** : `0.6.10` · **Tag historique** : `v0.6.9-modularisation.1` (`672ea6c`) · **Dérogations actives** : aucune.
- **`main`** : `14af99c` (fusion `feat/config-profiles`, `VERSION` `0.6.10`).
- **Branche candidate active** : `feat/music-player-v2` (Vagues 1 + 2 + 3 complétées).

## Lot en cours — Lecteur musique V2 (`feat/music-player-v2`, Vagues 1 à 3)
- **Vague 1 (`e055731`, items 10 + 8)** : `backend/music_metadata.py` + `backend/music_library.py` — parseur Python pur multi-formats (MP3 ID3v2.2–2.4/ID3v1/MPEG-Xing, FLAC, WAV LIST/INFO, AIFF, OGG Vorbis, OPUS, M4A/MP4/ALAC/AAC + fallback `ffprobe`), détection dynamique ALAC lossless, cache disque `music-meta-cache.json` (`mtime_ns`+`size`), extraction & cache SHA-1 dédupliqué des pochettes embarquées (`APIC`, `METADATA_BLOCK_PICTURE`, `covr`) avec priorité embarquée → dossier (`coverSource`), `totalDuration`, `formatTrackBadge` / `formatTotalDuration`, recherche étendue.
- **Vague 2 (`8a1749a`, items 3 + 2 + 4 + 5)** : ajout explicite (`targetPlaylistPicker`) + lots (`add-tracks --stdin`) + anti-doublon (`skippedDuplicates`), Favoris 1-tap `♥` (`Favoris.m3u8` épinglée en tête), édition complète dans le tiroir (renommage inline, duplication toute source, export `.m3u8`/`.pls`/`.xspf`, durée totale), tri rapide réversible M04 (`sortMode`, 6 modes) sans altérer le drag & drop.
- **Vague 3 (items 1 + 12 + 11 + 6)** :
  - **File d’attente « À suivre » (1)** : `playQueue` + `activeQueuedTrack` (`enqueueNext`/`enqueueLast`/`moveQueueItem`/`removeFromQueue`/`shiftQueue`), bouton file par piste (clic gauche fin de file, clic droit jouer juste après), panneau `queuePanel` (jouer, monter/descendre, retirer, vider), consommation prioritaire dans `playNext`.
  - **Indicateur « À suivre : … » (12)** : `peekNextTrack` / `formatUpNext`, ligne discrète cliquable sous les temps (`upNextRow`) affichant la tête de file ou la piste suivante.
  - **Reprise de session (11)** : persistance throttled par profil (`music-state.json` via `save-state --stdin` / `load-state`, `resumeSession` M04 défaut `true`) restaurant playlist, piste en pause à la position exacte (`MusicPlayerEngine.loadAtPosition`), volume, mute, shuffle, repeat et file `queueTracks` hydratée.
  - **Vues intelligentes (6)** : historique local (`music-history.json`, `record-play`) alimentant `smart:recent` (*Récemment écoutés*), `smart:most_played` (*Les plus joués* avec compteur `×N`) et `smart:lossless` (*Lossless*, ALAC inclus).
- **Validation Vague 3** : Python **PASS (`257/257`)** dont `test_music_library.py` (16) et `test_music_metadata.py` (2) ; JS **PASS** (`test_music_player` `229`, `test_media` `68`) ; CLI `record-play`/`save-state`/`load-state`/`smart:*` **PASS** ; Quickshell offscreen compile `MusicPlayerWidget.qml` / `StudioMusicPlayerProperties.qml` **PASS** (`WAVE3_QML_COMPILE_OK`). Recette réelle machine cible : **SKIP**.
- **Suite prévue** : Vague 4 (`9` menu contextuel par piste `⋯` / appui long + `7` vue Albums / Dossiers par jaquettes).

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

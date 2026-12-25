# État de développement — référence 0.6.10

## Référence et reprise

- **Dépôt exclusif** : `topklean/edgedeck-studio` (`main` base `6d3627a` + fusion `feat/audio-meter-follow-volume`, `VERSION` `0.6.10`). Tag historique `v0.6.9-modularisation.1` (`672ea6c`) conservé ; aucun tag `0.6.10` ni livraison `0.7.0`.
- **Régime** : reprise ciblée lot 15 active uniquement pour une extension au périmètre local démontré ; toute modification partagée, incertaine ou hors contrat impose le **régime global**.
- **Dérogations** : **aucune dérogation active** (toutes les dérogations locales des lots clos ont expiré à leur fusion). Avant tout refactoring QML : gate préalable compatible `0` ou accord explicite limité.
- **Archives complètes** : [v0.6.10 (pré-compactage)](docs/history/v0.6.10/README.md) · [modularisation 0.6.9](docs/history/modularisation-0.6.9/README.md) · [fiche de reprise active](docs/REPRISE.md) · [roadmap](docs/ROADMAP.md) · [preuves](docs/VALIDATION.txt).

## Dernier lot clos — Jauges de son indexées sur le réglage de volume (2026-12-25)

- **Branche** : `feat/audio-meter-follow-volume` fusionnée dans `main` (`--no-ff`, base `6d3627a`, candidat applicatif `e62f4e5`, `VERSION` `0.6.10` conservée) sur accord explicite du mainteneur.
- **Périmètre livré** :
  - `core/Audio.js`, `widgets/AudioMixer.qml`, `modules/audio/waveform/AudioWaveformWidget.qml`, `studio/StudioAudioPreview.qml`, `tests/test_audio_peak_meter.js` : ajout de `scalePeaks(values, volume)` et d’un 7e paramètre optionnel `volume` (borné `[0, 1]`, rétrocompatible) sur `AudioLogic.peakValues(...)` pour que le niveau affiché par toutes les jauges de son (mixeur Deck, tiroir global, Waveform audio et aperçu Studio passif) suive en temps réel le réglage de volume de chaque piste.
- **Validation** (`e62f4e5`, Python 3.14.10, Node.js v26.15.1, Quickshell Qt 6.12.1 offscreen, Bash ; `qmllint`/`qmltestrunner` absents) :
  - `test_audio_peak_meter.js` **PASS (`4506` assertions)**, `test_waveform.js`, `test_audio_strip_design.js`, `test_audio_reorder.js`, `test_audio_gestures.js`, `test_drawer_audio_selection.js`, `test_drawer_clean.js`, `test_studio_minimal.js`, `test_design_system.js` **PASS**, Python **PASS (`232/232`)**.
  - Vérification runtime locale sous Quickshell Qt 6.12.1 offscreen (`EdgeStereoMeter` + `EdgeAudioMeter` : `14 → 7 → 0` segments pour `fader.level` `1.0 → 0.5 → 0.0`) et validation réelle sur machine cible PipeWire confirmée par le mainteneur avant accord de fusion ; aucun gate `0` automatisé déduit.
- **Retour arrière** : `git revert -m 1 <merge-sha>`, sans migration ni altération de `dashboard.json`.

## Lot précédent clos — Catalogue Studio (Option A + C), scrollbars auto-masquées, zoom en barre d’état et icône tray (2026-12-25)

- **Branche** : `style/catalog-rail-split` fusionnée dans `main` (`--no-ff`, base `9979caf`, candidat applicatif `4b51238`, `VERSION` `0.6.10` conservée) sur accord explicite du mainteneur.
- **Périmètre livré** :
  - **Catalogue de widgets Option A + Option C** (`studio/StudioCatalog.js`, `studio/StudioCanvasCatalog.qml`, `studio/StudioPreferences.qml`, `studio/StudioWindow.qml`) : rail gauche en 2 blocs (`Création & Deck` en tête puis `Monitoring` avec fusion visuelle `Synthèse` = `Système` + `Monitoring`, sans modifier `core/LayoutCatalog.js`), rail rétractable `48 px`, recherche multi-termes insensible aux accents avec compteurs dynamiques, cartes `52 px` / liste dense `34 px` (badges gabarit et présence `×N`/`Actif`), `SplitView` vertical redimensionnable avec repli du catalogue en bandeau `38 px`, cadre aperçu `64:18` uniforme à `8 px` sur les 4 côtés, préférences `studio.ini` (`catalogCollapsed`, `catalogRailCollapsed`, `catalogCompactMode`, `catalogCanvasRatio`).
  - **Scrollbars fines auto-masquées avec gouttière réservée** (`studio/{StudioPages,StudioPageList,StudioCanvasCatalog,StudioWidgetProperties,DrawerSettings}.qml`, `plugins/devices/DevicesView.qml`) : barres fines `4–5 px` sans chevauchement (colonnes Pages `224 px`, Inspecteur `332 px`, Contenu tiroir `362 px`, Rail `178/48 px`), fade-in `110 ms` au défilement/survol, fade-out `240 ms` après `450 ms` d’inactivité, intensité discrète (`muted` `0.30` / survol `0.50` / drag `accent` `0.68`).
  - **En-tête & barre d’état Studio** (`studio/StudioHeader.qml`, `studio/StudioWindow.qml`, `studio/icons/actions/minimize-tray.svg`, `AGENTS.md`) : facteur de zoom (`Zoom <N> %`, `statusZoomState`) déplacé dans la barre d’état inférieure (tous onglets), bouton texte tray remplacé par l’icône `minimize-tray.svg` (`30×30`, infobulle habillée), règle de commandes Git machine cible ajoutée dans `AGENTS.md` § 5.
- **Validation** (`4b51238`, Python 3.14.10, Node.js v26.15.1, Bash, Git ; `qmllint`/`qmltestrunner` absents) :
  - Python **PASS (`232/232`)** ; JS périmètre du lot **PASS** (`test_studio_catalog` `411` assertions, `test_tab_geometry` `3024` cas, `test_studio_minimal`, `test_studio_preferences`, `test_page_reorder`, `test_drawer_audio_selection`, `test_drawer_clean`, `test_devices`, `test_zoom_wheel`) ; `./scripts/test-plugin devices --static` **PASS** ; Bash et AST/JSON/`210` SVG **PASS**.
  - `./scripts/test.sh` global : **FAIL** uniquement sur les mêmes 10 suites JS préexistantes connues sur `main` (aucune nouvelle régression).
  - Validation visuelle/runtime sur machine cible conduite par le mainteneur (`./launch.sh`) avant accord de fusion ; aucun journal automatisé Qt/Quickshell communiqué, aucun PASS Qt ni gate `0` déduit.
- **Retour arrière** : `git revert -m 1 <merge-sha>`, sans migration ni altération de `dashboard.json`.

## Lot précédent clos — Multi-comptes Twitch, export JSON et barre d’état Studio (2026-12-25)

- **Branche** : `feature/twitch-multi-account` fusionnée dans `main` (`f7b722c`, `--no-ff`, base `fe0f69d`, candidat applicatif `d7b7e30`, `VERSION` `0.6.10` conservée) sur accord explicite du mainteneur.
- **Périmètre livré** :
  - **Multi-comptes Twitch & favoris affiliés** (`backend/{chat_auth,twitch_account,twitch_transport,favorites,native_favorites,followed_channels,favorite_profiles,chat,chat_send,collector}.py`, `core/TwitchAccount.qml`, `modules/twitch/*`, `shell.qml`, `widgets/{WidgetHost,TwitchFavoritesWidget}.qml`, `pages/FavoritesPage.qml`) : `twitch-accounts.json` (`chmod 600`, reprise non destructive de `chat-token.json`), favoris par compte `favorites-<user_id>.json` (copie non destructive de `favorites.json` vers le seul compte historique ; nouveaux comptes à vide), import des suivis, chat, envoi et collecte Helix `by_channel` isolés par compte.
  - **Sélection du compte Twitch par widget** (`core/{LayoutOptions,Layout,LayoutValidation}.js`, `core/DashboardStore.qml`, `studio/{StudioTwitchAccountProperties,StudioWidgetProperties,StudioCanvasCatalog}.qml`) : rôle schéma 1 facultatif `twitchAccountId` pour les 9 widgets Twitch (`favorites`, `twitch_favorites`, `twitch`, `chat`, `viewers`, `peak`, `average`, `duration`, `streamtitle`), sélection automatique par défaut si un seul compte est configuré.
  - **Studio (Comptes, export & barre d’état)** (`studio/{AccountSettings,StudioWindow,StudioPages,StudioPageList,StudioFavoriteProperties,StudioPropertyInput,GlobalSettings,DrawerSettings}.qml`, `core/UndoHistory.js`, `backend/export_dashboard.py`) : gestion des favoris déplacée par compte dans `Studio → Comptes → Twitch`, suppression du bandeau « Pages et widgets » et des boutons « Enregistrer » redondants (auto-sauvegarde conservée), bouton **« Exporter la configuration »** dans `Réglages globaux` (écriture atomique sans secrets), barre d’état séparée en bas de Studio (résolution `2560 × 720`, grille, aimant/placement libre, repli auto et statut d’enregistrement temps réel `À enregistrer` / `Enregistrement…` / `Enregistré`).
- **Validation** (`d7b7e30`, Python 3.14.10, Node.js v26.15.1, Bash, Git ; Qt6/Quickshell/Sway absents) :
  - Python **PASS (`232/232`)** ; JS périmètre du lot **PASS** ; Bash et AST/JSON/`209` SVG **PASS**.
  - Validation visuelle/runtime sur machine cible conduite par le mainteneur avant accord de fusion ; aucun journal automatisé Qt/Quickshell communiqué, aucun PASS Qt ni gate `0` déduit.
- **Retour arrière** : `git revert -m 1 f7b722c`, sans migration ni altération de `dashboard.json`, `chat-token.json` ou `favorites.json`.

## Acquis courants sur `main` (`0.6.10`)

- **Architecture & persistance** : store unique `DashboardStore` (schéma 1, `LayoutPersistence.js` données opaques + M04 `pluginSettings` par `wid`), registre API 1 hors ligne (`plugins/README.md`), hôtes M02/M03, services M05 partagés, design/backend M06 (`design/EdgeRoundedClip.qml`, `StudioPalette.js`, `StudioComboBox.qml`).
- **Modules & widgets** :
  - **Waveform** : natif (`audio_waveform`, 10 formes, M04, broker unique).
  - **Devices** : onglet M03, singleton `qs.plugins.devices.runtime`, lecture portable multi-backends/EDID/DDC/CI et commandes matérielles réversibles avec confirmation 20 s (aucun multi-Deck actif).
  - **Twitch** : multi-comptes, favoris affiliés par compte, lecteur historique unique, chat agrandi permanent bord à bord, préférences pures `TwitchPreferences.js`.
  - **OBS & Utilitaires** : connexion WebSocket v5 persistante unique (`obs.json` `chmod 600`), 8 widgets OBS (`obs_scene`, `obs_source*`, `obs_filter*`, `obs_macro` + `ObsMacroRunner`), état déconnecté désaturé + badge, cadre de regroupement arrière-plan (`group_frame`, bicouche `backdrop: true`), `titleVAlign`.
  - **Monitoring & Studio** : couleurs 3 zones (`0–70 / 70–90 / 90–100 %`), jauge semi-circulaire corrigée, simulation éphémère directe sur le Deck, drag & drop libre pages/canvas avec Undo/Redo 10 étapes, rail Pages rétractable `38 px`, inspecteur gauche/droite (Option B + barre d’icônes unifiée + accordéon), export JSON et barre d’état dédiée.

## Points ouverts et dettes connues

1. **Qualification `0.7.0` / machine cible** : exécution complète de `python3 scripts/test-qml.py lint|components|smoke` et `./scripts/test-release.sh` sur poste Qt6/Quickshell.
2. **10 suites JS préexistantes en échec sur `main`** (hors lot `twitch-multi-account`, à réaligner dans un lot dédié) : `test_audio_persistence`, `test_audio_routing`, `test_canvas_drag`, `test_dashboard_collectors`, `test_deletion`, `test_layout_persistence` / `test_store_settings` (`EACCES /tmp`), `test_module_architecture`, `test_studio_theme`, `test_twitch_chat_controller`.
3. **Warning Python 3.14 non bloquant** : 5 `SyntaxWarning: 'return' in a 'finally' block` (PEP 765) dans `plugins/devices/device_apply.py` (lignes 193–202).
4. **Backlog cadré (non engagé)** : widget quota Google Cloud / Gemini API (Option A, régime global, sur feu vert du mainteneur) ; lot 17 reporté.

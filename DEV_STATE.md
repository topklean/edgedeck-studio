# État de développement — v0.8.12

> Archives détaillées : [v0.8.1 (`0.6.10–0.8.1`)](docs/history/v0.8.1/DEV_STATE.md) · [v0.6.10 intégral (53 fichiers)](docs/history/v0.6.10-full-2026-12-26/README.md).

## Référence active
- **Dépôt** : `topklean/edgedeck-studio` · **`VERSION`** : `0.8.12` · **Dernier tag release** : `v0.7.4` (`cf559d0`) · **Dérogations actives** : aucune.
- **`main`** : release patch `0.8.12` — barre du haut refondue en boutons centrés + logo, cartes d'aperçu unifiées (Deck & Stream Deck), espacements `12 px`, grille Deck en pointillés activable/désactivable, et groupe Copier/Coller/Transférer déplacé dans la barre d'aperçu.

## Dernier lot livré — Refonte barre du haut, cartes d'aperçu & grille Deck (`0.8.12`)
- **Studio (`feat/studio-header-buttons` → `main`)** :
  - `studio/StudioHeader.qml` : logo + nom à gauche, sélecteur de profils, boutons de navigation centrés (transparents au repos, fade au survol), taille/rayon harmonisés sur tous les contrôles du haut.
  - `studio/StudioCanvasCatalog.qml`, `modules/streamdeck/StreamDeckPagesEditor.qml`, `studio/StudioPages.qml`, `studio/StudioWidgetProperties.qml`, `studio/StudioPreferences.qml`, `studio/StudioWindow.qml`, `i18n/fr.js`, `i18n/en.js` : cartes d'aperçu unifiées (Option 2), espacements `12 px`, grille en pointillés avec sommets lumineux et bouton visibilité `canvasGridVisible`, groupe Copier/Coller/Transférer dans la barre d'aperçu.
  - Validation : `tst_StudioTabs.qml` (`5/5`), `tst_StreamDeckView.qml` (`11/11`), `test_studio_catalog.js` (`431`), `test_profiles_ui.js` (`104`), `test_i18n.js` (`2 599` clés), `test_studio_page_reorder.py` (`3/3`), `qmllint` **PASS**.

## Lots précédents — `0.8.11`, `0.8.10`, `0.8.9`, `0.8.8`, `0.8.7`, `0.8.6`, `0.8.5`, `0.8.4`, `0.8.3` & `0.8.2`
- **`0.8.11`** : mise en avant douce au survol (Deck + Stream Deck), réorganisation drag & drop animée du bandeau haut des périphériques (`scale 1.0 → 0.90 → 1.0`, persistance `deviceBarOrderJson`), et niveau de logs configurable dans `launch.sh` (`error` par défaut, `-l|--log-level`).
- **`0.8.10`** : regroupement visuel des widgets OBS en 5 sous-catégories (Deck & Stream Deck, sans bouton supplémentaire dans la barre des catégories).
- **`0.8.9`** : respect de la confirmation de suppression globale (`confirmDeletion`) sur les pages et touches Stream Deck (`DeletionDialog.requestCustom`).
- **`0.8.8`** : fenêtre d’import de visuel périphérique agrandie (`860×640`, grille 3 colonnes) et respect du zoom global `win.uiScale` sur toutes les boîtes de dialogue Studio (`StudioDeviceArtworkDialog`, `StudioPageIconDialog`, confirmations).
- **`0.8.7`** : bandeau horizontal visuel des périphériques façon iCUE (`StudioDeviceBar.qml`), rendus produit réalistes des 5 Stream Deck, ratio réel des écrans Deck (`pixelWidth`/`pixelHeight`), recherche en ligne + URL + fichier local + détourage auto (`backend/device_artwork.py`), `docs/INSTALLATION.md` actualisé (`python-pillow`, `wtype`/`xdotool`, Stream Deck+), **`2 592` clés** EN/FR.
- **`0.8.6`** : unification complète Deck ↔ Stream Deck (vocabulaire *Widgets*, noms/catégories harmonisés, inspecteur simplifié + parité Apparence & rendu `PluginActionWidget`, traduction intégrale EN/FR, macros unifiées par profil `profiles/<id>/macros.json` + `StudioMacroEditor` + suivi live `STOP` & annulation).
- **`0.8.5`** : clic librairie Stream Deck non destructif (placement auto sur prochaine touche libre + toast discret centré en surimpression fade in/out), librairies Grille fixe `168 × 86 px` et Liste adaptative `240 px`/colonne.
- **`0.8.4`** : refonte apparence touches Stream Deck (suppression barre supérieure, couleurs de fond complètes inactif/actif + contraste auto, images de fond & icônes inactif/actif `.png`/`.jpg`/`.webp`/`.svg` via `pick_image.py --allow-svg`, masquage auto de l’icône par défaut sur image de fond, bouton icône « Masquer le titre », drag & drop sans saut).
- **`0.8.3`** : rendu **noir pur `#000000`** sur matériel physique des touches et zones de bande tactile non configurées (`set_key_image(key, None)` + canvas `(0, 0, 0)`) ; fiches exploratoires [wifi-lights.md](docs/ideas/wifi-lights.md), [camera-insta360.md](docs/ideas/camera-insta360.md) et [camera-canon-r6m2.md](docs/ideas/camera-canon-r6m2.md).
- **Elgato Stream Deck+ (`feat/streamdeck-plus-full` → `main` `2ba1439`)** :
  - Modèle `plus` (`4×2`, `120×120`, `8` touches, `4` molettes rotatives `D1–D4`, bande tactile `800×100`) dans `modules/streamdeck/StreamDeck.js`, `streamdeck_config.py`, `streamdeck_worker.py` (`set_dial_callback`, `set_touchscreen_callback`, `TileRenderer.render_touchstrip()` JPEG + cache SHA-1, support `MockDeck`) et `runtime/StreamDeckRuntime.qml` (`setDial`, `clearDial`, `triggerDialTurn`, `triggerDialPress`, `handleTouchEvent`, `set_touchstrip`).
  - **6 actions molette** : Volume audio PipeWire (`audio_volume`), Volume source OBS (`obs_input_volume`), Luminosité Stream Deck (`sd_brightness`), Pages Stream Deck (`sd_page_step`), Pages Deck (`deck_page_step`), Volume / piste musique (`music_volume_track`).
  - **Éditeur Studio (`StreamDeckPagesEditor.qml`, `StudioPages.qml`)** : aperçu du boîtier Stream Deck+ avec bande tactile 4 zones live, 4 boutons rotatifs interactifs (molette souris + double-clic) et inspecteur dédié de molette (`−` / `Appui` / `+`, paramètres, apparence).
- **Veille globale tous les Stream Deck & réveil groupé** :
  - Option `params.allDevices` sur `sd_sleep` : met en veille tous les Stream Deck connectés (`set_brightness: 0` + `clear`) et arme un **réveil groupé** (n’importe quelle touche, molette ou appui tactile sur n’importe quel Stream Deck réveille tous les appareils en veille sans déclencher l’action sous-jacente).
- **Documentation compactée** : snapshot `0.8.1` archivé sous `docs/history/v0.8.1/`, compaction de `DEV_STATE.md`, `CHANGELOG.md` et `docs/ROADMAP.md`, mise à jour de `docs/STREAM_DECK.md` et `modules/streamdeck/MODULE_CONTEXT.md`.
- **Validation réelle (`0.8.2`)** : `test_streamdeck.js` (`89`), `test_i18n.js` (`2 412` clés), `test_streamdeck.py` (`5/5`), `python3 scripts/test-qml.py lint` (`0` erreur), `qmltestrunner` offscreen (`tst_StreamDeckView.qml` `6/6`, `0` warning) **PASS** ; validation matérielle Stream Deck+ & XL conduite sur machine cible avant fusion.

## Lots récents — Série `0.8.x`
- **`0.8.1`** : parité animations drag & drop colonne `Pages` Stream Deck (`OutBack` `0.94`, fantôme complet, fond foncé nuancé) ; **20 actions standard** (14 `sd_*` + 6 `sys_*` via `streamdeck_sysaction.py` M06) ; **16 actions OBS WS v5** (`21` actions dans `plugins/obs_actions/plugin.json`) ; UX unifiée **1 widget = 1 action** dans le catalogue Deck + catégorie `OBS Studio` Stream Deck ; correctifs `PluginAction.js` M04 (`rules`) et `DeckCanvas`/`WidgetHost` (`store`).
- **`0.8.0`** : intégration Elgato Stream Deck Lot 1 MVP (`modules/streamdeck/`, Mini/MK.2/XL/Neo + virtuels, venv Arch auto-détecté, `profiles/<id>/streamdecks.json`, bus M05 partagé, Undo/Redo atomique en lot), socle plugins M07 (`actions[]`, `plugins/obs_actions/`, découverte opt-in utilisateur, widget Deck `plugin_action` `132` kinds), UX Studio unifiée (`StudioDragGrip`, `PageReorder.js`).

## Acquis consolidés (`0.6.10 – 0.7.6`)
- **Socle & profils** : `DashboardStore` autorité schéma 1 (`LayoutPersistence.js` + M04 `pluginSettings`), registre plugins API 1 M01–M07, profils autonomes isolés (`profiles/<id>/`, migration M1, bascule à chaud B1, clonage, transfert inter-profils, photo/icône profil), multi-Deck parallèle (`displays.json`, mode fenêtre `FloatingWindow` / plein écran `PanelWindow`, zoom harmonisé `75–200 %`, renommage inline, auto-masquage indicateurs `chromeAutoHide`).
- **Widgets & services (`132` kinds natifs)** : Monitoring (3 zones, simulation Deck), Audio (PipeWire, mixeur, jauges pondérées, routage individuel, Waveform natif M04), Lecteur musique local 50K+ SQLite (`music_player`, playlists, enrichissement en ligne opt-in strict sans écriture sur fichiers audio), Twitch (multi-comptes `0600`, favoris par compte, lecteur unique), OBS WS v5 (`9` widgets dont `obs_scene_grid` + `21` actions plugin), `group_frame`, `plugin_action`, `Devices` (M03) & `Stream Deck` (M05/M06).
- **Studio & i18n** : refonte UX indigo-violet (9 thèmes dont *Arctic Light*, contrastes WCAG), aperçus Studio en direct lecture seule + mode maximisé, 8 sabots interactifs, option *Hériter du design global* universelle, icônes de pages + thèmes CC0, multilangue intégral `system` / EN / FR (`2 412` clés, bascule à chaud Studio + Deck + tray + 16 backends Python).

## Dettes & points ouverts
1. **Qualification machine cible complète** : `python3 scripts/test-qml.py components|smoke` (`QtMultimedia` + Wayland) et `./scripts/test-release.sh`.
2. **Suite `./scripts/test.sh` préexistante** : `test_shell_contracts.py` (`streamDeckRuntime` dans `test_facade`), `test_audio_routing.js` (`5 !== 4`) et `test_store_settings.js` (`EACCES` `/tmp` en sandbox).
3. **Curseur `SplitView` sous Wayland** : piste `fix/splitview-drag-cursor-lock` non retenue (`QQuickSplitView`).
4. **Backlog cadré non engagé** : widget quota Google Cloud / Gemini API (Option A, ADC) ; pistes exploratoires [docs/IDEAS.md](docs/IDEAS.md) (Android Deck — Lot 17).

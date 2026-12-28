# Changelog — EdgeDeck Studio

> Historique complet des versions `0.1.x` à `0.6.10` sauvegardé dans [docs/history/v0.6.10-full-2026-12-26/CHANGELOG.md](docs/history/v0.6.10-full-2026-12-26/CHANGELOG.md).

## `0.8.1` (2026-12-28)

### Stream Deck — Parité animations drag & drop, 20 actions standard & 16 actions OBS WS v5
- **Animations drag & drop colonne `Pages` Stream Deck** (`modules/streamdeck/StreamDeckPagesEditor.qml`, `tests/test_page_reorder.js`, `tests/test_studio_page_reorder.py`) :
  - Parité exacte avec la colonne `Pages` du Deck (`StudioPageList.qml`) : rétrécissement au drag (`scale: 1.0 → 0.94`, `Easing.OutBack` `overshoot: 2.2`, `opacity → 0.55`), dépose avec rebond et solidification (`scale → 1.0`, `opacity → 1.0`), fantôme complet avec compteur de touches, carte d'origine sur fond foncé nuancé et annulation propre au repli/changement d'appareil.
- **20 actions standard Stream Deck & Système** (`modules/streamdeck/StreamDeck.js`, `streamdeck_config.py`, `streamdeck_sysaction.py`, `runtime/StreamDeckRuntime.qml`, `StreamDeckPagesEditor.qml`, `studio/StudioPages.qml`) :
  - **Catégorie `Stream Deck` (+14)** : Accueil (`sd_home`), Retour (`sd_back`), Dossier avec bouton Retour auto (`sd_folder`), Indicateur de page (`sd_page_indicator`), Changer de profil (`sd_profile`), Luminosité +/−/palier ou cycle (`sd_brightness_up/down/set`), Veille écran LCD avec réveil au 1er appui (`sd_sleep`), Multi-action (`sd_multi_action`), Multi-action bascule A/B (`sd_multi_switch`), Minuterie compte à rebours live (`sd_timer`), Horloge/Date live (`sd_clock`), Séparateur/Étiquette (`sd_separator`).
  - **Catégorie `Système` (+6, exécuteur Python M06 `streamdeck_sysaction.py`)** : Raccourci clavier (`sys_hotkey`), Bascule de raccourci (`sys_hotkey_switch`), Saisie de texte (`sys_text`), Ouvrir application/fichier (`sys_open`), Ouvrir site web (`sys_url`), Commande/script (`sys_command`).
- **16 actions OBS Studio WebSocket v5 & UX unifiée « 1 widget = 1 action »** (`backend/obs_stream.py`, `core/DashboardCollectors.qml`, `shell.qml`, `core/plugin_registry.py`, `plugins/obs_actions/plugin.json`, `widgets/PluginAction.js`, `widgets/WidgetHost.qml`, `core/DeckCanvas.qml`, `studio/StudioCanvasCatalog.qml`, `studio/StudioCatalog.js`, `studio/StudioWidgetProperties.qml`, `studio/StudioPluginActionProperties.qml`) :
  - Ajout de 16 commandes OBS WebSocket v5 (`toggle_stream`, `toggle_record`, `toggle_record_pause`, `toggle_replay_buffer`, `save_replay_buffer`, `toggle_virtualcam`, `toggle_studio_mode`, `trigger_transition`, `set_preview_scene`, `set_scene_collection`, `set_profile`, `toggle_input_mute`, `set_input_volume`, `media_action`, `save_screenshot`, `create_record_chapter`) + snapshot enrichi (`recording`, `recording_paused`, `replay_active`, `virtualcam_active`, `studio_mode`, `collections`, `profiles`, `inputs`) exposées dans `plugins/obs_actions/plugin.json` (`21` actions OBS ciblant `streamdeck` et `deck`).
  - Regroupement automatique de toutes les actions `obs_actions.*` sous la catégorie **`OBS Studio`** côté Stream Deck (la pilule `Plugins` n'apparaît que pour les plugins tiers hors catégories natives) et affichage direct dans la catégorie **OBS** de la bibliothèque de widgets du Deck avec pastille `×N` et inspecteur dédié sans menu caché.
  - Correctifs `PluginAction.js` (contrat M04 `rules` conforme à `LayoutPersistence.setting`) et `DeckCanvas.qml` / `WidgetHost.qml` (`store: canvasRoot.deckStore` transmis à `PluginActionWidget` sur le Deck).
- **Localisation** : **`2 397` clés** `en`/`fr` en parité stricte (`tests/test_i18n.js` **PASS**).

## `0.8.0` (2026-12-28)

### Intégration Elgato Stream Deck (Lot 1 MVP)
- **Worker Python HID + rendu d'icônes M06** (`modules/streamdeck/streamdeck_worker.py`, `modules/streamdeck/streamdeck_config.py`, `modules/streamdeck/StreamDeck.js`) :
  - Support des grilles LCD standard : **Mini (`3×2`)**, **Original / MK.2 (`5×3`)**, **XL (`8×4`)** et **Neo (`4×2`)**, ainsi que des boîtiers **virtuels** Studio sans matériel USB requis.
  - Détection automatique du venv dédié `~/.local/share/edge-deck-studio/streamdeck-venv` (ou `EDGE_STREAMDECK_PYTHON`), rendu Pillow + `rsvg-convert`, dégradation gracieuse si `hidapi`/`streamdeck`/`Pillow` ou la règle udev manquent.
  - Persistance atomique par profil dans `profiles/<id>/streamdecks.json` (cloné automatiquement avec le profil dans `backend/profiles.py`).
- **Bus d'actions & d'états M05 partagé** (`modules/streamdeck/runtime/StreamDeckRuntime.qml`, `shell.qml`) :
  - Zéro duplication de service : observe et pilote en direct les services uniques du Deck (**OBS** : scène avec retour PGM/PRV, source toggle, filtre toggle, macro ; **PipeWire Audio** : mute + retour ; **MusicService** : lecture/pause/suivant/précédent ; **EdgeDeck** : page cible, page préc./suiv., Overview, Studio ; **pages internes Stream Deck**).
  - Pile **Undo / Redo** (10 états) avec opérations en lot atomiques (`setKeysBatch`, `clearKeysBatch`) pour qu'une suppression, un collage ou une édition multi-touches ne crée qu'une seule entrée d'historique.

### Socle plugins unifié M07 (`actions[]`) & pont Deck `plugin_action`
- **Registre plugins M01/M07 étendu** (`core/plugin_registry.py`, `plugins/obs_actions/`) :
  - Validation passive hors ligne des contributions `actions[]` (`<pluginId>.<action>`, paramètres déclaratifs `params[]`, dispatch `serviceCommand` M05 ou `handler` M06) + découverte opt-in des plugins utilisateur dans `~/.local/share/edge-deck-studio/plugins/` (`--include-user` / `EDGE_USER_PLUGINS=1`).
  - Extension pilote `plugins/obs_actions/` API 1 (5 actions OBS déclaratives ciblant `streamdeck` et `deck`).
- **Widget Deck natif `plugin_action` (`132` kinds)** (`widgets/PluginAction.js`, `widgets/PluginActionWidget.qml`, `studio/StudioPluginActionProperties.qml`, `core/LayoutCatalog.js`, `docs/FUNCTIONALITIES.md`) :
  - Permet de placer n'importe quelle action de plugin M07 directement sur le Deck tactile (aperçu Studio strictement lecture seule, inspecteur de paramètres auto-généré).

### UX Studio unifiée & factorisation
- **Matériel intégré dans `Périphériques`** (`plugins/devices/DevicesView.qml`, `modules/streamdeck/StreamDeckDevicesSection.qml`, `StreamDeckHardwarePanel.qml`) : zéro onglet supplémentaire dans `StudioHeader`.
- **Éditeur `Pages et widgets` aligné sur le Deck** (`modules/streamdeck/StreamDeckPagesEditor.qml`, `studio/StudioPages.qml`, `studio/StudioWindow.qml`) :
  - Sélecteur d'appareil unifié, colonne Pages rétractable avec recherche, miniatures LCD, barre 5 icônes, barre rapide overlay (survol temporisé / clic droit exclusif), poignée 6 points factorisée (`studio/StudioDragGrip.qml`) et réordonnancement fluide partagé (`studio/PageReorder.js`).
  - Barre d'outils en pilules (titre inline, Undo/Redo/Suppr, Copier/Coller, Zoom Studio, Maximiser), sélection multiple (Ctrl/Shift/Ctrl+A/rectangle marquee), glisser-déposer fluide entre touches et depuis la bibliothèque d'actions catégorisée (vue cartes / liste dense / repliable), inspecteur déplaçable gauche/droite avec `StudioFold`.
  - Raccourcis clavier complets : `Ctrl+Z`, `Ctrl+Shift+Z`, `Ctrl+C`, `Ctrl+V`, `Ctrl+A`, `Suppr`/`Retour arrière`, `Échap`, flèches (navigation) et `Shift+Flèches` (échanger).
- **Documentation & i18n** : guide [docs/STREAM_DECK.md](docs/STREAM_DECK.md), section installation Stream Deck Arch Linux dans [docs/INSTALLATION.md](docs/INSTALLATION.md), **`2 332` clés** `en`/`fr` en parité stricte.

## `0.7.6` (2026-12-28)

### Studio — Animation drag & drop Pages, défilement catégories & correctif poignées
- **Drag & drop colonne `Pages`** (`studio/StudioPageList.qml`, `tests/test_page_reorder.js`, `tests/test_studio_page_reorder.py`) :
  - L’emplacement d’origine adopte désormais un fond foncé nuancé issu du thème (`StudioPalette.mix(panel, bg, 0.72)` en sombre, `mix(bg, border, 0.22–0.25)` sur *Arctic Light*) avec désaturation douce (`saturation: -0.75`, `brightness: -0.06/-0.05`, `opacity: 0.62`), sans jamais virer au noir.
  - Le fantôme déplacé (`pageDragGhost`, `opacity: 0.55`) affiche désormais une **copie complète transparente du bouton de page** (fond arrondi, bordure accent, poignée 6 points, miniature de layout `pageDragGhostThumb`, titre, compteur de widgets et icône `pageDragGhostIcon`).
- **Barre de défilement horizontale des catégories & drag à la main** (`studio/StudioCanvasCatalog.qml`, `tests/test_studio_catalog.js`) :
  - Ajout d’une barre de défilement horizontale discrète (`catalogPillsScrollBar`, `4 px`, centrée verticalement avec `6 px` au-dessus et `6 px` en dessous entre les boutons et le cadre des widgets), affichée uniquement en cas de débordement (`canScrollPills`), avec timeout de disparition (`1200 ms`) et animation fade-in (`130 ms`) / fade-out (`280 ms`).
  - Drag horizontal confié à un `DragHandler` natif Qt 6 (`catalogPillsDragHandler`) qui verrouille `Qt.ClosedHandCursor` même si le pointeur sort de la bande pendant le glisser, et affiche `Qt.OpenHandCursor` au survol des catégories défilables.
- **Correctif poignées de redimensionnement dans l’aperçu** (`studio/StudioCanvasCatalog.qml`, `tests/test_canvas_resize_handles.js`) :
  - `selectionHandlesLayer.selectedItem` retourne désormais un snapshot JS neuf `{ wid, gx, gy, gw, gh }` à chaque `win.store.revision` au lieu de la référence `ListModel.get(i)` réutilisée, corrigeant le bug où les 8 poignées restaient figées à l’ancienne position après un clic-glisser direct ou un redimensionnement.
  - Dans `hitResizeHandle()`, la zone de saisie intérieure est bornée proportionnellement (`inX`/`inY` ≤ `22 %`, max `6 px`) afin de préserver un centre dégagé pour le drag direct des petits widgets (`note`, boutons courts) tout en conservant `9 px` de marge extérieure.

## `0.7.5` (2026-12-28)

### Périphériques — Cartes agrandies, switch Deck en bas à droite & renommage inline
- **Cartes périphériques agrandies & switch Deck intégré** (`plugins/devices/DevicesView.qml`) :
  - Colonne gauche élargie (`320 px` par défaut, `280–380 px`) et cartes `screenCard` agrandies (`minimumHeight: 112 px`, marges `12 px`).
  - Switch compact `StudioSwitch` (`cardDeckSwitch_<output>`) déplacé dans le **coin inférieur droit** de chaque carte périphérique, avec retrait du doublon `deckModeSwitch` dans la colonne droite.
- **Renommage inline des périphériques par profil & propagation Studio / Deck** (`backend/profiles.py`, `core/ProfileManager.qml`, `shell.qml`, `plugins/devices/Devices.js`, `plugins/devices/DevicesView.qml`, `studio/StudioHeader.qml`, `studio/StudioPageList.qml`, `studio/StudioTabHost.qml`, `studio/StudioWindow.qml`) :
  - Icône crayon (`edit.svg`) à côté du nom de chaque périphérique ouvrant une édition inline (`Entrée` / `✓` valide, `Échap` / `×` annule, champ vide rétablit le nom natif) tout en conservant le connecteur technique en sous-titre.
  - Persistance du champ `label` (max `48` car.) dans `profiles/<id>/displays.json` via `set-display-label`, préservé sur toutes les mutations d’affichage et au clonage de profil.
  - Nom personnalisé propagé dans l’en-tête contextuel *Périphériques*, le sélecteur rapide `StudioHeader`, la colonne `Pages` (`StudioPageList`) et le titre des fenêtres `FloatingWindow`.
- **Documentation exploratoire** : ajout de `docs/IDEAS.md` (hors lecture courante), `docs/ideas/stream-deck.md` et `docs/ideas/android-deck.md`.
- **Traductions & tests** : `2 227` clés `en`/`fr` en parité stricte ; `tests/test_devices.js`, `tests/test_profiles.py` et `tests/qml/tst_DevicesView.qml` (`8/8` PASS) enrichis.

## `0.7.4` (2026-12-28)

### Studio — Aperçu en direct synchronisé avec le Deck & mode maximisé
- **Aperçus Studio en direct (lecture seule) synchronisés avec le Deck** (`AGENTS.md`, `StudioCanvasCatalog.qml`, `StudioPreferences.qml`, `StudioWindow.qml`, `AudioWaveformWidget.qml`, `StudioMediaMirrorPreview.qml`) :
  - Tous les widgets du canvas consomment les services uniques du Deck en lecture seule : **OBS** (vraies scènes, PGM/PRV, sources/filtres, statut live, macro), **Audio** (`AudioWaveformWidget` temps réel + `AudioMixer`), **Lecteur musique** (`MusicService` unique), **Horloge/Date/Métriques/Texte**, **Image locale**, **Média MPRIS**, **Chat Twitch**, **Favoris Twitch**, **Page Twitch** et **Page Système**.
  - **Miroir léger sans double lecteur** (`StudioMediaMirrorPreview.qml`) pour `favorites` (Twitch) et `video` (métadonnées/chaîne en direct sans instancier de second lecteur audio/vidéo).
  - **Interrupteur « Aperçu live »** (`canvasLivePreviewButton`, icône œil `eye.svg`, activé par défaut et persisté dans `studio.ini`) dans la barre d’outils du canvas.
- **Mode aperçu maximisé plein cadre** (`StudioWindow.qml`, `StudioPages.qml`, `StudioCanvasCatalog.qml`, `canvas-maximize.svg`, `canvas-restore.svg`) :
  - Bouton **Maximiser / Restaurer** en bout de barre d’icônes : masque la barre d’onglets, la barre d’état, `Pages`, `Propriétés` et `Bibliothèque de widgets` pour agrandir l’aperçu sur toute la fenêtre Studio (seule la barre d’icônes reste en haut ; sortie par clic ou `Échap`).
- **8 sabots de redimensionnement interactifs & curseurs Wayland restaurés** (`StudioCanvasCatalog.qml`, `StudioWindow.qml`) :
  - Les 8 poignées (4 coins + 4 côtés en pilules) sont centrées sur la bordure (hors `clip`), masquées pendant le déplacement, avec effet design au survol (agrandissement, inversion accent, halo lumineux), redimensionnement 8 directions avec ancrage du bord opposé et `HoverHandler` directionnel par sabot.
  - Remplacement du `MouseArea` plein écran `studioWheelCapture` (`z: 1000`) par un `WheelHandler` natif Qt 6 sur `studioRoot`, restaurant les curseurs natifs sur toute la fenêtre Studio.
- **Drag & drop colonne `Pages`** (`StudioPageList.qml`) : la carte d’origine reste visible à sa place, désaturée et assombrie sur fond légèrement plus sombre pendant le déplacement.
- **Traductions & tests** : `2 219` clés `en`/`fr` en parité stricte ; nouvelles suites `tests/test_studio_live_preview.js` et `tests/test_canvas_resize_handles.js`.

## `0.7.3` (2026-12-28)

### Périphériques — Zoom d’affichage Deck harmonisé
- **Harmonisation du zoom Deck pour tous les écrans (y compris XENEON EDGE)** (`core/LayoutGeometry.js`, `backend/profiles.py`, `core/ProfileManager.qml`, `shell.qml`, `plugins/devices/Devices.js`, `plugins/devices/DevicesView.qml`) :
  - **6 boutons prédéfinis** `75 %`, `100 %`, `125 %`, `150 %`, `175 %`, `200 %` (pas de `25 %`) + **curseur horizontal fin par pas de `5 %`** (`StudioSlider` + bouton *Appliquer*), sur base XENEON EDGE `100 % = 64×18` (`75 % = 85×24`, `200 % = 32×9`, `MIN_GRID = 9`).
  - Persistance par profil et par écran dans `displays.json`, recalcul atomique de la grille et non-régression couverte (`tests/test_devices.js`, `tests/qml/tst_DevicesView.qml`, `tests/test_profiles.py`).

### Studio — Onglet `Global`, organisation & listes déroulantes harmonisées
- **Onglet `Global` renommé et déplacé avant `Pages et widgets`** (`StudioHeader.qml`, `StudioWindow.qml`, `i18n/{en,fr}.js`), tout en conservant `Pages et widgets` comme onglet ouvert par défaut au lancement.
- **Listes déroulantes thématisées unifiées** : remplacement de tous les `ComboBox` natifs restants dans `GlobalSettings.qml`, `AppearanceSettings.qml`, `DrawerSettings.qml` par `StudioComboBox` et harmonisation de `StudioThemeSettings.qml` & `StudioAudioRoute.qml` (contraste, coche active, zoom respecté sur thèmes sombres et *Arctic Light*).
- **Navigation gauche en cartes détachées** dans `Global` (*Apparence* / *Comportement*), `Comptes` (*Plateformes* / *Outils*) et `Tiroir` (*Widget à afficher* / *Pistes audio du tiroir*).

### Profils — Thème, ratio d’interface, lisibilité & photo/icône par profil
- **Respect strict du thème actif et du ratio de zoom (`win.uiScale`)** sur toutes les fenêtres et menus de gestion de profils (`StudioHeader.qml`, `StudioProfileDialog.qml`, `StudioProfileTransferDialog.qml`, `StudioPageIconDialog.qml`) via propagation de `studioThemeScope` et mise à l’échelle `uiScale` identique à `zoomedUi`.
- **Correction du débordement des boutons dans l’onglet *Cloner*** (et *Nouveau*) : formulaires placés dans un `ScrollView` avec pied de page d’actions épinglé en bas ; lisibilité renforcée sur le bouton de profil, le menu déroulant et tous les dialogues.
- **Nouvelle icône de profil & photo/icône personnalisée par profil** (`studio/icons/actions/profile.svg`, `studio/StudioProfileAvatar.qml`, `backend/profiles.py`, `core/ProfileManager.qml`, `StudioHeader.qml`, `StudioProfileDialog.qml`) :
  - Silhouette utilisateur moderne par défaut, choix d’une **photo** (`.jpg` / `.jpeg` / `.png` / `.webp`, max 10 Mo, copiée atomiquement dans `<profil>/avatar.<ext>`, clonée avec le profil) ou d’une des **22 icônes** prédéfinies dans *Nouveau profil* et *Gérer les profils*, affichée dans la barre d’en-tête, le menu profils et les cartes de gestion.
  - Dictionnaires `i18n/en.js` et `i18n/fr.js` étendus à **`2 207` clés** en parité stricte.

## `0.7.2` (2026-12-28)

### UX & Interface Studio
- **Refonte visuelle & ergonomique de Studio** :
  - Nouvelle palette par défaut indigo-sombre + accent violet `#8552f5` (`onAccent: #ffffff`) compatible avec les 9 thèmes (dont *Arctic Light*) et contrastes WCAG vérifiés.
  - Panneaux arrondis (`radius: 12`), contrôles modernisés (`StudioButton`, `StudioSwitch` animé, `StudioSlider`, `StudioComboBox`, `StudioPropertyInput`, `StudioFold` en cartes encadrées).
  - En-tête Studio avec pastille temps réel **`✓ Sauvegardé`** et sélecteur rapide d’écran Deck en pilule (quand `> 1` écran actif).
  - Colonne `Pages` enrichie : recherche live, cartes avec vignette miniature passive de layout et compteur de widgets, pied de colonne avec `+ Nouvelle page`, `+ Exemple Monitoring` et switch rapide **`Boucler le swipe`** (`wrapPages`).
  - Canvas : barre d’outils unifiée en pilules (titre inline, Undo/Redo/Suppr, Aimant/Grille, contrôle de **Zoom `− 100 % +`**) et sélection à **8 poignées lumineuses**.
  - **Bibliothèque de widgets** : barre horizontale scrollable de pilules de catégories, recherche avec loupe et cartes de widgets verticales (icône, badge dimensions/présence, titre et sous-titre ; mode dense conservé).
  - Inspecteur **`Propriétés du widget`** : carte d’identité du widget sélectionné (`L × H` en direct) et grille `2×2` compacte pour `X / Y / L / H`.
  - Suppression des barres verticales d’accent dans les boutons/sections et de la ligne guide verticale dans `StudioFold`.
- **Option « Apparence et informations → Hériter du design global » universelle (131/131 widgets)** :
  - Présente sur tous les widgets (active sur les 97 widgets Monitoring & Synthèse ; grisée et cochée sur les 30 widgets carte suivant toujours le design global ; grisée et décochée sur les 4 widgets pleine page `system`, `favorites`, `twitch`, `video`) ainsi qu’en multi-sélection.
  - Dictionnaires `i18n/en.js` et `i18n/fr.js` étendus à **`2 191` clés** en parité stricte ; ajout du test de régression `tests/test_inherit_global_design.js`.

## `0.7.1` (2026-12-28)

### Améliorations & Localisation intégrale (zéro chaîne en dur)
- **Onglet `Périphériques` (`DevicesView.qml`, `Devices.js`) & `StudioHeader.qml`** :
  - Extraction et traduction EN/FR complète des encarts d’écrans (badges, statuts, résolutions, grille, pieds de diagnostic) et des propriétés de droite (modes d’affichage, sources, 10 réglages VCP DDC/CI, fiches techniques, retours d’action) avec réactivité en direct lors du changement de langue.
  - Localisation des infobulles, titres et compteurs de `StudioHeader.qml`.
- **Lot 1 — Composants UI QML & helpers JS purs** :
  - Extraction de toutes les chaînes résiduelles dans Studio (`StudioBehaviorPreview`, `GlobalSettings`, `StudioAudioPreview`, `AppearanceSettings`, `DrawerSettings`, `StudioFold`, `StudioCanvasCatalog`), le tiroir (`DashboardStore.overlayChoices`), le Deck/Chat/Widgets (`ChatGesture`, `TwitchChat`, `TwitchFavoriteDrawer`, `VirtualKeyboardOverlay`, `TwitchPage`, `ChatWidget`, `AudioMuteButton`, `AudioMixer`, `MediaButton`, `MediaWidget`, `EdgeStereoMeter`, `ObsSceneGridWidget`, `AudioWaveformWidget`, `WidgetHost`) et les helpers JS (`Audio.js`, `AudioRouting.js`, `Waveform.js`, `MusicPlayer.js`, `ObsMacro.js`, `ObsSceneGrid.js`, `PlaybackStats.js`).
- **Lot 2 — Services/contrôleurs QML & backends Python** :
  - Localisation des messages dynamiques (statuts, toasts, erreurs, retours d’opérations) dans tous les services/contrôleurs QML (`shell.qml`, `DashboardStore`, `DashboardCollectors`, `ObsAccount`, `ObsMacroRunner`, `ProfileManager`, `TwitchAccount`, `MusicService`, `StudioIconThemes`, `StudioWindow`, `StudioMusicPlayerProperties`, `ChatComposer`, `TwitchChatController`, `TwitchFavoritesState`, `TwitchPlaybackController`, `TwitchFavoritesWidget`).
  - `backend/i18n.py` lit automatiquement la langue configurée dans `app.ini` (`EDGE_LANG` > `app.ini` > locale système) ; localisation complète des 16 backends Python (`profiles.py`, `profile_transfer.py`, `obs_config.py`, `obs_stream.py`, `twitch_account.py`, `chat.py`, `chat_auth.py`, `chat_send.py`, `favorites.py`, `native_favorites.py`, `followed_channels.py`, `export_dashboard.py`, `pick_image.py`, `music_library.py`, `icon_themes.py`, `collector.py`) tout en préservant les données persistées (`"Principal"`, `'Non classés'`).
- **Dictionnaires & tests** :
  - `i18n/en.js` et `i18n/fr.js` étendus à **`2 177` clés** (`+685` clés) en parité stricte de clés et de `{placeholders}`.
  - Ajout de tests automatisés de non-régression EN/FR dans `tests/test_devices.js`, `tests/qml/tst_DevicesView.qml` (`test_live_i18n_en_fr`), `tests/test_i18n.js`, `tests/test_i18n.py` (détection `app.ini`, messages backends réels, zéro clé `tr()` manquante) et `tests/test_obs_stream.py`.

## `0.7.0` (2026-12-28)

### Nouvelles fonctionnalités
- **Prise en charge multilangue complète (i18n) — Système (auto), English (US) & Français** :
  - **Architecture source unique extensible** : dictionnaires partagés QML/Python (`i18n/languages.js`, `i18n/en.js`, `i18n/fr.js` — `1 492` clés en parité stricte), moteur pur `core/I18n.js`, service `core/I18n.qml` et lecteur Python `backend/i18n.py`.
  - **Détection automatique de la langue système par défaut** (`system` dans `~/.config/edge-deck-studio/app.ini`, ordre `EDGE_LANG` → `LC_ALL` → `LC_MESSAGES` → `LANG` → `Qt.locale().name`, repli `en`) + sélecteur de langue dans *Réglages globaux → Apparence* avec **bascule à chaud sans redémarrage** dans Studio, tous les écrans Deck et l’icône système (`backend/tray.py` via `stdin`).
  - **Couverture intégrale de l’interface** :
    - **Deck & widgets** : barre Overview / sorties d’urgence, tiroir global, boîte de suppression (`DeletionDialog`), formatage localisé horloge/date (`qtLocale` `en_US` / `fr_FR`), mixeur audio, contrôles MPRIS, pages Système/Vidéo/Twitch, widgets Monitoring (`MonitorWidget`, `MonitorSummary` et unités `GiB`/`MiB`/`MB/s`), widgets OBS (`obs_scene`, `obs_scene_grid`, `obs_source*`, `obs_filter*`, `obs_macro`, `stream_status`), Favoris Twitch (`TwitchFavoritesWidget`, `FavoritesPage`, barre flottante, chat, tiroir favoris) et Lecteur de musique (`MusicPlayerWidget`).
    - **Studio & extensions** : en-tête, barre d’état, colonne Pages, sélecteur d’écrans Deck, profils & transfert inter-profils, comptes Twitch/OBS, thèmes d’interface et d’icônes de pages (catégories et 24 icônes intégrées), tiroir, onglet `Périphériques` (`DevicesView`), inspecteur complet et tous les sous-inspecteurs (OBS + noms des icônes Stream Deck et étapes Macro, Monitoring, Waveform, Musique, Route audio, Favoris, Cadre de regroupement).
    - **Catalogue complet** : catégories (`All`/`Tout`, `Multimedia`, `Utilities`, `Overview`, `Storage`, `Network`, `Hardware`…), **100 % des `131` noms de widgets**, descriptions/styles/badges (`Back`, `Full`, `Active`), infobulles et **recherche bilingue** (anglais + français).
- **Registre de dette technique** : ajout de `docs/TECH_DEBT.md` (lu uniquement à la demande) pour suivre les éléments hors flux principal et refactorings différés.

### Changements
- **Nettoyage global du code mort (`chore/dead-code-cleanup`)** :
  - Purge de 40 fichiers (`-379` lignes nettes) : suppression des imports inutilisés (QML & Python), des 6 assets SVG orphelins `pages/icons/*/maximize.svg`, des fonctions/signaux/propriétés QML/JS/Python morts (`_is_within_root`, `find_group_key_for_track`, `_clean_tag`, `pairLabel`, `sortModeLabel`, `resetLetterJump`, `currentDeck`, `resetChoice`, `categoryEntries`, `interactionBusy`, `openBuiltInTrackPicker`, helpers obsolètes `MusicPlayer.js`/`PageReorder.js`/`UndoHistory.js`/`DashboardStore.qml`/`TwitchAccount.qml`).
- **Qualité & compatibilité Python 3.14 (`fix/qa-green-suite`)** :
  - Suppression des 5 `SyntaxWarning` (`return` dans `finally`) dans `plugins/devices/device_apply.py` en conservant strictement la sémantique de rollback.

### Corrections de bugs
- **Suite de tests automatisés `./scripts/test.sh` remise à 100 % `PASS`** :
  - Réalignement sans affaiblissement d’assertion des 9 suites JavaScript préexistantes (`test_audio_persistence`, `test_audio_routing`, `test_canvas_drag`, `test_dashboard_collectors`, `test_deletion`, `test_module_architecture`, `test_store_settings`, `test_studio_theme`, `test_twitch_chat_controller`) sur l’architecture actuelle (multi-comptes Twitch, multi-sélection, `DeckCanvas`, `StudioFold` Option B, `music_player` et `UndoHistory`).
  - Ajout de `tests/test_i18n.py`, `tests/test_i18n.js` et `tests/qml/tst_I18n.qml` vérifiant la parité stricte des `1 492` clés/placeholders, la couverture intégrale des `131` widgets et icônes, et la bascule de langue à chaud Qt 6.

## `0.6.11` (2026-12-27)

### Nouvelles fonctionnalités
- **Multi-Deck parallèle & profils multi-écrans** :
  - Activation indépendante de tout écran détecté (y compris non tactile) en mode Deck parallèle, stockée dans chaque profil (`profiles/<id>/displays.json` + `displays/<output>.json`), vide par défaut (`0 page / 0 widget`), sans migration destructive de l’écran principal (`dashboard.json`).
  - Mode **fenêtre** (`FloatingWindow`, défaut sur les écrans non-Edge, auto-OFF à la fermeture) et bascule **Plein écran ↔ Fenêtre** par écran ; sortie d’urgence `Studio` / `Fenêtre` ajoutée dans la barre d’Overview + raccourci clavier `Ctrl+Shift+S`.
  - Sélecteur d’écran Deck adaptatif en haut de la colonne `PAGES` (boutons ↔ `StudioComboBox` thématisé/zoomé, visible dès que `> 1` écran Deck est actif) et zoom d’affichage par écran non-Edge (`150 %` par défaut, paliers `25 %` de `100 %` à `200 %`, grille sur la résolution logique réelle jusqu’à `MAX_GRID = 256`).
  - Auto-masquage temporisé des indicateurs (`chromeAutoHide` + `chromeAutoHideSeconds`, `2 s` par défaut, `1–15 s`) pour les indicateurs de pages, le bouton Vue monde (`▦`) et les traits de tiroirs/slides, avec réveil passif au mouvement réel, au clic/tap et au changement de page.
- **Profils de configuration complets (Lots A & B)** :
  - Profils autonomes isolés (layout, `studio.ini`, comptes Twitch/OBS `0600`, favoris, playlists, bibliothèque musicale), migration M1 non destructive vers « Principal », bascule à chaud B1 avec historique Undo/Redo conservé par profil, sélecteur d’en-tête H2 et clonage sélectif.
  - Dialogue de transfert transactionnel copier/déplacer entre profils (pages, widgets, comptes, playlists, réglages globaux) avec raccourcis T1.
- **Widget OBS Matrice de scènes automatique (`obs_scene_grid`)** :
  - 9ᵉ widget OBS natif (`131` kinds natifs au total) affichant automatiquement les scènes de la collection active avec mise en avant **Programme** (`PGM`) et **Preview** Mode Studio (`PRV`), modes Grille (`Auto` / `1–6` colonnes) ou Liste, mode compact et filtrage de scènes.
- **Lecteur de musique local 50K+ (`music_player`)** :
  - Widget natif multi-formats lossy/lossless avec playlists standard (`.m3u`/`.m3u8`/`.pls`/`.xspf`), tiroir de playlists haut→bas, drag & drop ordonné, pochettes (embarquées, dossier courant, `Covers/`/`Scans/`/`Artwork/`, dossier parent), 7 waveforms modernes scrubbables, sync temps réel Deck↔Studio et routage audio individuel.
  - Bibliothèque V2 & service partagé unique par profil (`MusicService`, `music-library.json`, multi-dossiers et exclusions non destructives) : favoris 1-tap, ajout par lot anti-doublon, tri réversible, file « À suivre », reprise de session complète, vues intelligentes, menu contextuel par piste et vue Albums/Dossiers (Grille ou Liste + zoom `85–160 %`).
  - Index SQLite incrémental 50K+ (`music-index.sqlite`, profondeur 24, anti-boucle liens symboliques, fusion multi-disques), pagination QML, progression temps réel `--progress` avec indicateurs Deck (D3) / Studio (S1) + bouton Stop, navigation fluide L3 + rail `# A–Z` P3 + mémoire scroll M1 et retour direct vers l’album/dossier de la piste en cours.
  - Enrichissement en ligne **opt-in strict** (désactivé par défaut, zéro écriture sur les fichiers audio locaux) : MusicBrainz / Cover Art Archive, Deezer, iTunes, Discogs (token `0600`) et empreinte audio AcoustID / `fpcalc` (clé `0600`).
- **Icônes de pages & thèmes d’icônes** :
  - `pages[].icon` + `pageIconTheme`, icône affichée à droite du titre et sur le rail replié `48 px`, clic droit d’actions rapides, pack monochrome intégré (24 SVG), pack téléchargeable Openclipart Classic (24 SVG CC0) et import local dossier/ZIP dans *Réglages globaux → Thèmes d’icônes*.
- **Twitch multi-comptes** :
  - Gestion de plusieurs comptes Twitch (`0600`), favoris affiliés par compte et sélecteur de compte par widget Twitch.
- **Monitoring & Audio** :
  - Couleurs et transitions **3 zones** (`0–70 %` / `70–90 %` / `90–100 %`) configurables dans Studio avec simulation en direct sur le Deck.
  - Jauges de niveau audio indexées sur le réglage de volume.

### Changements
- **Onglet `Périphériques` (renommé depuis `Devices`)** :
  - Refonte en 2 colonnes : barre d’actions rapides SVG + cartes des écrans détectés cliquables en simple clic à gauche, réglages contextuels par sections délimitées à droite.
  - Auto-ajustement silencieux de la grille sur les écrans vides (`0 widget`), bouton *Ajuster la grille* réservé aux écrans contenant déjà des widgets ; masquage des sections *Affichage réel* et *Matériel* sur les écrans non-Edge.
  - Suppression de l’ancienne chaîne mono-cible `deckOutput`, du bandeau *Lancement / Sélectionner*, du bouton redondant *Écran ouvert dans Pages et widgets*, de la barre verticale interne de sélection et du bandeau supérieur de retour dans *Pages et widgets*.
- **Réglages globaux partagés** :
  - Les onglets *Réglages globaux*, *Tiroir*, thèmes et thèmes d’icônes pilotent désormais le profil entier (synchronisés vers tous les écrans Deck actifs), indépendamment de l’écran sélectionné dans *Pages et widgets*.
- **Ergonomie Studio** :
  - Catalogue widgets Option A+C (`SplitView` vertical + repli, rail 2 blocs `48 px`, mode compact), rail Pages replié `48 px` aligné sans flyout, inspecteur Option B (pilules, guide vertical, barre d’icônes unifiée + suppression en fin de barre).
  - Barre d’état inférieure consolidée (statut de sauvegarde en direct, résolution, zoom, indicateur d’indexation/enrichissement), export de configuration centralisé dans *Réglages globaux* (retrait des boutons d’enregistrement redondants et de l’en-tête *Pages et widgets*), barres de défilement fines (`4–5 px`) auto-masquées.
- **Lecteur de musique (Deck)** :
  - Suppression des anciens sélecteurs OS (importer/exporter/fichiers) et code mort côté Deck ; boutons de transport agrandis avec blocage du séparateur sur leur largeur minimale, jaquettes HD `mipmap: true` et bulle de format discrète collée après `Artiste · Album`.
- **Documentation** :
  - Archivage du snapshot intégral `0.6.10` dans `docs/history/v0.6.10-full-2026-12-26/` et compaction des documents techniques actifs.

### Corrections de bugs
- **Multi-Deck, Twitch & routage audio** :
  - Extraction de `core/DeckCanvas.qml` et pool persistant `core/DeckSecondaryStore.qml` : basculer d’écran dans Studio ou ajouter un widget sur un second écran ne déconnecte plus Twitch et ne crée plus de sortie audio stéréo parasite (`AudioRoutingService` agrège tous les stores avec signature stable).
  - Suppression du ratio fixe `1280×360` dans `widgets/WidgetHost.qml` : les widgets Twitch, Favoris, Vidéo et Système s’adaptent désormais aux dimensions réelles de l’écran/widget.
  - Fiabilisation du délai de masquage automatique (`chromeAutoHide`) : filtrage des faux signaux hover stationnaires lors des mises à jour de widgets, réveil sur ajout/suppression de page à index constant et sur activation des options d’affichage, `PointHandler` passif (`z: 190`) captant les clics sur widgets sans vol d’événements, protection de `globalSettings` lors d’un `undo`/`redo` sur écran secondaire.
  - Fusion des `Component.onCompleted` dupliqués dans `studio/StudioWindow.qml` et `core/DeckCanvas.qml`.
- **Lecteur de musique** :
  - Correction du Shuffle 50K+ SQLite (`query-random`), du shuffle par album/dossier, d’`upNextInfo` et de `defaultShuffle` Studio.
  - Saut rail `# A–Z` déplacé sans filtrer la liste ; champ de recherche maintenu visible même à `0` résultat.
  - Réouverture propre du flux audio au changement de route sans double chargement moteur, correction de la race condition lors de la suppression de playlist, skip des fichiers audio vides/illisibles et rendu distinct des 7 styles de waveform.
- **Profils, Monitoring & Studio** :
  - Synchronisation `FileView.waitForJob()` à la bascule de profil, flush avant clonage/rafraîchissement et compteurs live exacts.
  - Correction du rognage de la jauge semi-circulaire, de l’ombre source pendant le drag des pages, de la restauration du focus clavier après ajout/copie/collage, de `implicitWidth`/`implicitHeight` dans `StudioFold`, de l’ancrage des `ScrollBar` Qt 6, du cadre aperçu `8 px` et des tailles de police strictement entières.

## `0.6.10` (2026-12-24)
- Widgets OBS filtres/objets, cadre de regroupement (`group_frame`) et alignement du texte ; socle modulaire lots 0–16 (historique détaillé archivé dans `docs/history/v0.6.10-full-2026-12-26/CHANGELOG.md`).

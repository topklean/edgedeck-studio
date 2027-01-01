# Changelog — EdgeDeck Studio

> Historique détaillé archivé : [v0.6.10 – v0.7.6 (`docs/history/v0.8.1/CHANGELOG.md`)](docs/history/v0.8.1/CHANGELOG.md) · [v0.1.x – v0.6.10 (`docs/history/v0.6.10-full-2026-12-26/CHANGELOG.md`)](docs/history/v0.6.10-full-2026-12-26/CHANGELOG.md).

## `0.8.42` (2027-01-02)

### Correctif flèche de rétractation de l’inspecteur à l’initialisation & suite QA `./scripts/test.sh` 100 % verte
- **Synchronisation côté & rétractation de l’inspecteur (`studio/StudioPages.qml`, `tests/test_inspector_side_sync.js`)** :
  - Conservation des bindings réactifs `readonly property bool` sur `win.inspectorOnLeft`, `win.inspectorCollapsed` et `win.pageListCollapsed` (jamais cassés au premier clic).
  - Ajout de `syncInspectorSide()` appelé à l’init et sur `onInspectorOnLeftChanged`, plus resynchronisation de largeur sur `onInspectorCollapsedChanged` / `onPagesCollapsedChanged` lors du chargement asynchrone de `studio.ini` ou d’un changement de profil.
  - Transmission de la position physique réelle (`editorPage.inspectorMovedToLeft`) à `StudioWidgetProperties` pour que la flèche de rétractation pointe toujours dans le bon sens dès le premier rendu.
- **Grand nettoyage QA & Roadmap (`tests/test_*.{py,js}`, `docs/ROADMAP.md`, `DEV_STATE.md`)** :
  - Mise à niveau des 22 tests historiques désynchronisés (6 Python + 16 JS) avec les contrats actuels `v0.8.41+`, ramenant **`./scripts/test.sh` à 100 % PASS** (`326/326` tests Python + toutes les suites JS + Bash + AST/JSON/254 SVG).
  - Actualisation complète de `docs/ROADMAP.md` de `0.8.2` à `0.8.42`.
- **Validation** : `./scripts/test.sh` (`PASS`), `python3 scripts/test-qml.py lint` (`0` erreur) et `components` (`138` PASS, `0` FAIL, `2` SKIP) **PASS**.

## `0.8.41` (2027-01-02)

### Sélecteur de couleur visuel universel, Thèmes v2 & boîtes de dialogue déplaçables
- **Sélecteur de couleur visuel partagé (`studio/ColorPickerLogic.js`, `studio/StudioColorPickerPopup.qml`, `studio/StudioColorField.qml`)** :
  - Sélecteur HSV interactif natif Qt 6 (carré Saturation/Luminosité souris & tactile, barre de Teinte 0–360°, aperçu Avant/Après, pastilles rapides, saisie `#RRGGBB`, bouton reset optionnel), compatible thèmes sombres/clairs et zoom `win.uiScale`.
  - Déployé sur **les 7 écrans (25 champs de couleur)** : `StudioThemeEditorDialog.qml`, `MonitorProperties.qml`, `StudioGroupFrameProperties.qml`, `StudioMusicPlayerProperties.qml`, `StudioPluginActionProperties.qml`, `StreamDeckPagesEditor.qml` (touches & molette) et `StudioMacroNodeCanvas.qml` (cadres de macro).
- **Thèmes v2 (`core/ThemeSchema.js`, `core/DashboardStore.qml`, `core/DeckCanvas.qml`, `studio/StudioThemeSettings.qml`, `studio/StudioThemeEditorDialog.qml`)** :
  - Ajout optionnel dans le JSON des thèmes de : couleurs sémantiques (`success`, `warning`, `danger`, `live`), fond dégradé optionnel sur le Deck (`bgGradient`), et préréglage de style facultatif (`preset`) appliqué uniquement en mode opt-in (*« Appliquer aussi le style du thème »*).
- **Boîtes de dialogue centrées à l’ouverture & déplaçables (`studio/StudioDialogDragHandle.qml`, `core/DeletionDialog.qml`)** :
  - Composant partagé `StudioDialogDragHandle.qml` (centrage auto à chaque ouverture, drag multi-zoom borné dans la fenêtre, double-clic pour recentrer) déployé sur **les 13 boîtes de dialogue statiques** (`StudioColorPickerPopup`, `StudioThemeEditorDialog`, `StudioProfileDialog`, `StudioProfileTransferDialog`, `StudioPageIconDialog`, `StudioAppPickerDialog`, `StudioDeviceArtworkDialog`, `favoriteManager`, `resetDialog`, `resetGlobalsDialog`, `disconnectDialog`, `youtubeDisconnectDialog` + `core/DeletionDialog` autonome).
- **Validation** : `tests/test_draggable_dialogs.js` (`26`), `tests/test_color_picker.js` (`32`), `tests/test_themes.js` (`89`), `tests/test_layout.js` (`54 623`), `tests/test_studio_theme.js` (`544`), `tests/test_design_system.js` (`7 671`), `tests/test_extended_appearance.js` (`18 606`), `tests/test_studio_minimal.js` (`3 340`), `tests/test_profiles_ui.js` (`104`), `tests/test_streamdeck.js` (`158`), `tests/test_group_frame.py` (`4/4`), `tests/test_i18n.js` (EN/FR), `qmllint` et `qmltestrunner` (`138` PASS, `0` FAIL, `2` SKIP) **PASS** ; essai utilisateur sur machine cible validé.

## `0.8.40` (2027-01-01)

### Catalogue de 16 thèmes intégrés, détection clair/sombre par luminance & thèmes personnalisés JSON
- **8 nouveaux thèmes populaires intégrés (`core/LayoutCatalog.js`, `studio/StudioPalette.js`)** :
  - Ajout en fin de catalogue (indices historiques `0..7` strictement préservés) de **Dracula**, **Tokyo Night**, **One Dark Pro**, **Rosé Pine**, **Kanagawa** *(sombres)* et **Catppuccin Latte**, **Rosé Pine Dawn**, **GitHub Light** *(clairs)* — soit **16 thèmes Deck intégrés** et **17 choix Studio** (avec *Studio Minimal*), tous vérifiés WCAG (`≥ 4.5:1` texte/accent, `≥ 3.0:1` focus).
- **Détection automatique clair/sombre par luminance (`design/Tokens.js`, `core/ThemeSchema.js`)** :
  - Remplacement du test en dur `theme.name === "Arctic Light"` par `Tokens.isLightTheme()` (mode explicite ou luminance sRGB `> 0.45`), permettant la bascule automatique sur les icônes sombres pour tous les thèmes clairs intégrés et personnalisés.
- **Thèmes personnalisés JSON zéro-Python (`core/ThemeSchema.js`, `core/CustomThemesStore.qml`, `core/LayoutOptions.js`, `core/DashboardStore.qml`, `core/DeckSecondaryStore.qml`)** :
  - Stockage atomique dans `<configRoot>/themes.json` via `FileView`, format déclaratif JSON (`schemaVersion: 1`) validé et protégé contre l’écrasement des IDs intégrés, rétro-compatibilité schéma 1 (`themeIndex` + `globalSettings.themeId`) et propagation multi-écran.
- **Gestion & éditeur visuel dans Studio (`studio/StudioThemeSettings.qml`, `studio/StudioThemeEditorDialog.qml`, `studio/StudioTheme.qml`, `i18n/{en,fr}.js`)** :
  - Création/duplication, édition des 9 rôles de couleur avec aperçu temps réel et ratios de contraste WCAG, import/export `.json` via `FileBrowserService`, suppression confirmée (`confirmDeletion`) et localisation intégrale EN/FR (+50 clés).
- **Validation** : `tests/test_themes.js` (`81`), `tests/test_studio_theme.js` (`544` états / `17` palettes), `tests/test_layout.js` (mis à niveau `136` widgets natifs), `tests/test_design_system.js` (`7 665`), `tests/test_extended_appearance.js` (`18 606`), `tests/test_studio_minimal.js` (`3 340`), `tests/test_profiles_ui.js` (`104`), `tests/test_i18n.js`, `qmllint` et `qmltestrunner` (`138` PASS, `0` FAIL, `2` SKIP, `1 440` combinaisons dans `tst_StudioTheme.qml`) **PASS** ; recette visuelle sur machine cible validée par l’utilisateur.

## `0.8.39` (2027-01-01)

### Focus clavier Wayland `OnDemand` sur le Deck, reprise de session musicale & rigueur d'analyse
- **Clavier sur le Deck plein écran (`desktop/NativeLayerShell.cpp`, `shell.qml`)** :
  - Correction de l'inversion entre `WlrKeyboardFocus.OnDemand` (`1`) / `Exclusive` (`2`) et les constantes `zwlr_layer_shell_v1` dans `NativeLayerShell.cpp`, et passage du `PanelWindow` plein écran à `WlrKeyboardFocus.OnDemand`.
  - Rétablit la saisie clavier dans la barre de recherche du lecteur musical et le chat Twitch tout en conservant le Deck exclu de la vue d'ensemble Niri et l'ouverture des applications lancées sur l'écran principal.
- **Reprise de session du lecteur musical au démarrage (`core/MusicService.qml`, `core/edgedeck-core/src/MusicLibraryModule.tenor`, `desktop/NativeMusicLibrary.cpp`)** :
  - Horodatage systématique `updatedAt` à l'écriture de `music-state.json` côté QML, Tenor (`edgedeck-core`) et C++ (`NativeMusicLibrary`), lecture prioritaire dans `activeProfileDir()` et tolérance de lecture sur les sessions déjà présentes sur disque sans `updatedAt`.
  - Rétablit la restauration automatique du dernier morceau, de sa position et de la vue/album/répertoire actif au démarrage.
- **Gouvernance (`AGENTS.md`)** :
  - Ajout de la directive permanente exigeant des analyses vérifiées dans le code/protocoles/tests, l'évaluation du niveau de confiance (`0.0 – 1.0`) et l'analyse explicite des effets de bord pour chaque solution proposée.
- **Validation** : compilations `edgedeck-desktop` (C++/Qt6) et `edgedeck-core` (Tenor), `tests/test_music_player.js` (`401` assertions dont `+7` gardes de régression), `tests/test_i18n.js`, `qmllint` et `qmltestrunner` (`138` PASS, `0` FAIL, `2` SKIP) **PASS**.

## `0.8.38` (2027-01-01)

### Framework HAL Monitoring Multiplateforme (Linux, Windows, macOS, BSD, Android) & filtrage automatique par OS
- **Architecture `MonitorProvider` & 5 providers OS natifs Tenor (`core/edgedeck-core/src/`)** :
  - Interface commune `MonitorProvider.tenor` + contrat normalisé `MonitorHalTypes.tenor` (`buildCapabilitiesForOs` avec `supported`, `hardware_absent`, `target_required`, `unsupported_os`).
  - Implémentation des 5 providers : `LinuxMonitorProvider.tenor` (`linux-procfs-sysfs-v2`), `WindowsMonitorProvider.tenor` (`windows-cim-nvml-v1`), `MacMonitorProvider.tenor` (`macos-sysctl-iokit-v1`), `BsdMonitorProvider.tenor` (`bsd-sysctl-devstat-v1`) et `AndroidMonitorProvider.tenor` (`android-proc-dumpsys-v1`), routés automatiquement par `SystemHalModule.tenor` et `RpcRouter.tenor` (`hal.monitor.sample`, `hal.monitor.capabilities`).
- **Filtrage automatique par OS dans Studio (`core/DashboardCollectors.qml`, `shell.qml`, `studio/StudioCatalog.js`, `studio/StudioWidgetGalleryDialog.qml`, `studio/StudioCanvasCatalog.qml`, `studio/MonitorProperties.qml`, `i18n/{en,fr}.js`)** :
  - Récupération automatique de `hal.monitor.capabilities` au démarrage ; la galerie de widgets et le sélecteur de métrique de l’inspecteur masquent automatiquement les sondes `unsupported_os` selon la plateforme active et affichent un avertissement explicite si un profil importé contient une sonde incompatible.
- **Validation** : compilation Tenor `edgedeck-core` (`24` modules, `0` warning), test live multi-OS `scripts/test-monitor-live.py` validé sur machine Arch réelle (`lurk`, `71/94` sondes actives en `34,3 ms`, 5 providers OS vérifiés), `test_studio_catalog.js` (`721`), `test_i18n.js` (EN/FR), `test_streamdeck.js` (`158`), `qmllint` et `qmltestrunner` (`138` PASS, `0` FAIL, `2` SKIP audio offscreen) **PASS**.

## `0.8.37` (2027-01-01)

### Refonte Monitoring HAL v2 (94 sondes Linux multi-sources, processus temps réel, courbes vivantes) & Inspecteur homogène
- **Socle HAL Multiplateforme & correctifs critiques (`core/edgedeck-core/src/MonitorHalTypes.tenor`, `LinuxMonitorProvider.tenor`, `SystemHalModule.tenor`, `RpcRouter.tenor`, `core/DashboardCollectors.qml`, `shell.qml`)** :
  - Correction du gel définitif des sondes après le 1er échantillon dans `DashboardCollectors.qml`, ajout obligatoire du timestamp `stamp` sur 100 % des sondes (courbes `line`/`area` et `monitor_network` rétablies), correction des noms de champs top-level pour `system` (*Monitoring complet*) et cadence `1 s` (`coreHalTimer`).
  - Nouvel endpoint JSON-RPC `hal.monitor.capabilities` et séparation en 3 cadences (`FAST` 1 s / `MEDIUM` 5 s / `SLOW` 60–300 s, ~12–35 ms par échantillon).
- **Couverture complète des 94 sondes Linux & multi-sources réelles** :
  - **Processus temps réel rétablis** : `top_cpu` (delta CPU par PID) et `top_ram` (RSS Mio) + `process_count`.
  - **Multi-sources** : tous les cœurs (`cpu0..cpuN` + `cpu_cores`), `cpu_freq` par cœur, `cpu_iowait`, `psi_*`, tous les volumes montés (`disk*`), tous les disques physiques (`/proc/diskstats` : lecture, écriture, IOPS, latence, activité), toutes les interfaces réseau (`rx`/`tx`, totaux, erreurs, drops, `net_state`, `net_speed`, `local_ip`), multi-GPU NVIDIA groupé + AMD/Intel DRM, tous les capteurs `hwmon` (dédoublonnés par `hwmonN` pour multi-NVMe, typo `fan_rpm` corrigée), `zram*`, `wifi*`, `battery*`, `power_profile`, `systemd` (`service_state`, `services_failed`), `journal_errors`, `packages_updates`, `containers`, `vms` et sondes ciblées (`ping`, `jitter`, `packet_loss`, `dns_latency`).
- **Inspecteur de Monitoring homogène (`studio/MonitorProperties.qml`, `studio/StudioCatalog.js`, `widgets/MonitorSummary.qml`, `core/MonitorSummary.js`)** :
  - Typage par widget (`numeric`, `bars`, `table`, `status`, `text`, `summary`) : masquage des options hors-sujet (anneaux, zones, simulation 0–100, seuils) sur les tableaux, textes et états ; suppression des doublons (`Couleur #RRGGBB`, `Masquer le titre`), sélecteur d’interface réseau sur `monitor_network` et compteur de sources détectées.
- **Validation** : compilation Tenor `edgedeck-core` (`19` modules, `0` warning), script de test live 3 ticks `scripts/test-monitor-live.py` validé sur machine Arch réelle (**72 / 94 sondes actives en 34,6 ms**, RTX 4090 + 32 threads + multi-NVMe + `hwmon`), `test_studio_catalog.js` (`717`), `test_i18n.js` (EN/FR), `test_streamdeck.js` (`158`), `qmllint` et `qmltestrunner` (`138` PASS, `0` FAIL, `2` SKIP audio offscreen) **PASS**.

## `0.8.36` (2027-01-01)

### Galerie de widgets modale avec aperçus PNG, sondes Monitoring configurables, inspecteur rétractable à modales & padding intérieur des boutons
- **Galerie de widgets modale & canvas plein espace (`studio/StudioWidgetGalleryDialog.qml`, `studio/StudioCanvasCatalog.qml`, `studio/StudioCatalog.js`, `scripts/generate-widget-previews.py`, `studio/previews/*.png`)** :
  - Retrait du panneau bas permanent sous le canvas Deck au profit d’un espace de travail plein cadre, avec bouton **`+ Ajouter`** (`Ctrl+K`) et invitation centrée sur page vide.
  - Modale galerie agrandie (~88 % de la fenêtre Studio), centrée sur `Overlay.overlay`, zoomée selon `win.uiScale`, synchronisée en direct avec le thème Studio actif et **déplaçable par la barre du haut** (double-clic pour recentrer), avec ajout multiple via `Shift+clic`.
  - **6 catégories claires** ouvertes par défaut sur **Essentiels**, recherche instantanée dans les 180+ widgets/sondes, et **59 vignettes PNG (`440×200`)** générées sur le thème générique couvrant 100 % du catalogue.
  - **Consolidation des 94 sondes Monitoring en 7 « Sondes configurables »** (*CPU, GPU, RAM, Stockage, Réseau, Matériel, Linux*) avec sélecteurs **Famille** et **Métrique** directement dans l’inspecteur (`studio/MonitorProperties.qml`, `core/DashboardStore.qml::setWidgetKind`), et sauvegarde par profil du mode affiché (`galleryShowAllProbes` dans `studio.ini`).
- **Colonne Pages & Inspecteur rétractable (`studio/StudioPageList.qml`, `studio/StudioPages.qml`, `studio/StudioWidgetProperties.qml`, `studio/StudioPreferences.qml`, `studio/StudioWindow.qml`)** :
  - Remplacement des icônes de rétraction de la colonne *Pages* par les flèches standard (`arrow-left` / `arrow-right`).
  - Bouton flèche de rétraction sur l’inspecteur (`inspectorCollapsed` persisté dans `studio.ini`) : en mode rétracté (`48 px` animé), barre verticale d’icônes ouvrant une **modale de configuration dédiée par catégorie** (*Général*, *Position et dimensions*, *Configuration du widget*, *Apparence*) sans rouvrir l’inspecteur complet.
- **Padding intérieur configurable sur les boutons Deck (`widgets/StreamDeckPad.js`, `widgets/StreamDeckPadWidget.qml`, `studio/StudioStreamDeckPadProperties.qml`, `widgets/PluginAction.js`, `widgets/PluginActionWidget.qml`, `studio/StudioPluginActionProperties.qml`)** :
  - Curseur **`0–32 px`** sur le Stream Deck virtuel (`keyPadding`) et les boutons d’action individuels (`buttonPadding`) : la bordure reste fixe à l’extérieur avec un espace transparent laissant voir le fond de la page, tandis que la plaque intérieure (couleur de fond, image de fond, icône, badge, titre) se décale vers l’intérieur.
- **Localisation & validation** : EN/FR complets (`i18n/en.js`, `i18n/fr.js`), `test_studio_catalog.js` (`709` assertions dont vérification des PNG pour les 135 widgets), `test_i18n.js`, `test_streamdeck.js` (`158`), `qmllint` et `qmltestrunner` (`138` PASS, `0` FAIL, `2` SKIP audio offscreen) **PASS**.

## `0.8.35` (2027-01-01)

### Sélecteur d'applications `.desktop` natif, Stream Deck virtuel embarqué sur Deck (`streamdeck_pad`), Wayland `wlr-layer-shell` exclusif & lancement hors Deck sous Niri
- **Sélecteur d'applications installées & icônes couleur (`core/edgedeck-core/src/DesktopAppsModule.tenor`, `studio/StudioAppPickerDialog.qml`, `studio/StudioPluginActionProperties.qml`, `studio/StudioMacrosTab.qml`, `modules/streamdeck/StreamDeckPagesEditor.qml`)** :
  - Découverte native Tenor des fichiers `*.desktop` (`hal.apps.list`), dialogue grille filtrable dans Studio pour `Commande / script`, priorité aux icônes couleur multi-tailles (64×64 pour Stream Deck, adaptatif sur Deck) et préservation des SVG couleur de marque/application.
  - Modernisation des icônes flèches précédent/suivant dans l'interface.
- **Stream Deck virtuel sur page de Deck (`widgets/StreamDeckPadWidget.qml`, `studio/StudioStreamDeckPadProperties.qml`, `studio/StudioPageList.qml`, `studio/StudioCanvasCatalog.qml`, `modules/streamdeck/`)** :
  - Nouveau widget natif `streamdeck_pad` synchronisé en temps réel sur un Stream Deck virtuel, ratio strict `1:1` des touches avec grilles personnalisées jusqu'à `20×8` (`customCols`/`customRows` préservés dans `streamdeck_config.py`), copier/coller multi-touches sans écraser les cases occupées, et gestes tactiles swipe/tiroir compatibles sans déclenchement involontaire.
  - Sous-boutons repliables (`▾ X SD · Y widgets`) dans la liste des pages Deck, accès rapide Deck ↔ Stream Deck placé devant le titre, restauration fiabilisée des `pluginSettings` au démarrage (`DashboardStore.qml`) et affichage du nom personnalisé (`d.label`).
- **Wayland `wlr-layer-shell` natif & focus Niri hors Deck (`desktop/NativeLayerShell.h/.cpp`, `desktop/CMakeLists.txt`, `desktop/qml/Quickshell/PanelWindow.qml`, `shell.qml`, `core/edgedeck-core/src/StreamDeckModule.tenor`, `modules/streamdeck/streamdeck_sysaction.py`)** :
  - Intégration C++/Qt 6 native de `zwlr_layer_shell_v1` dans `edgedeck-desktop` : plein écran exclusif (`layer = TOP`, `exclusiveZone = -1`, `keyboardFocus = NONE`) ancré sur le `wl_output` exact de l'écran cible (validé sur Corsair Xeneon Edge `DP-3` sous Niri, isolé de la vue monde).
  - Bascule automatique du focus Niri (`niri msg action focus-monitor <écran hors Deck>`) avant le lancement d'une application/commande/URL depuis un écran Deck plein écran afin que les nouvelles fenêtres s'ouvrent sur l'écran principal.
- **Localisation & validation** : EN/FR complets (`i18n/en.js`, `i18n/fr.js`), compilation `edgedeck-desktop` (`EDGEDECK_HAS_WLR_LAYER_SHELL=1`) + `edgedeck-core` (`17` modules Tenor), `test_i18n`, `test_streamdeck.js` (`158`), `test_sysaction_niri_focus_non_deck_before_launch`, `qmllint`, `qmltestrunner` (`138` PASS, `0` FAIL, `2` SKIP audio offscreen) et validation matérielle réelle Niri + Corsair Xeneon Edge (`DP-3`) **PASS**.

## `0.8.34` (2027-01-01)

### Compte YouTube (OAuth 2.0), onglets Studio responsifs/configurables & Chat Twitch EventSub natif Tenor (historique, subs/raids/annonces, épinglage)
- **Compte YouTube Google OAuth 2.0 (`backend/youtube_auth.py`, `backend/youtube_account.py`, `core/YouTubeAccount.qml`, `studio/AccountSettings.qml`, `studio/icons/brands/youtube.svg`)** :
  - Gestion multi-comptes YouTube isolée par profil (`profiles/<id>/accounts/youtube-accounts.json`, mode `0600`) avec identifiants d'application partagés (`youtube-app.json`, mode `0600`), import 1 clic de `client_secret.json` via l'explorateur de fichiers natif, ouverture automatique du navigateur en 1 clic (Loopback + PKCE `S256`) + méthode alternative *Code appareil (`google.com/device`)*, et compteur `YouTube (N)` dans le sélecteur de profils (`backend/profiles.py`, `studio/StudioHeader.qml`).
- **Onglets supérieurs de Studio (`studio/StudioHeader.qml`, `studio/GlobalSettings.qml`, `studio/StudioPreferences.qml`, `studio/StudioWindow.qml`)** :
  - Largeur complète sans troncature des libellés en mode normal, bascule automatique en icônes compactes avec infobulle au survol en fenêtre réduite, et nouvelle option *Boutons d'onglets* (**Libellés** / **Icônes** / **Icônes et libellés**) dans *Global → Interface Studio* (persistée par profil dans `studio.ini`).
- **Chat Twitch EventSub natif Tenor (`core/edgedeck-core/src/TwitchChatModule.tenor`, `RpcRouter.tenor`, `EdgeDeckCore.tenor`, `modules/twitch/TwitchChatController.qml`, `modules/twitch/TwitchChat.qml`, `core/ChatMessageContent.qml`, `core/ChatGesture.qml`, `widgets/ChatWidget.qml`, `shell.qml`)** :
  - Migration de l'ancien IRC TLS 1.2 (incompatible Tenor) vers **Twitch EventSub WebSocket TLS 1.3** (`wss://eventsub.wss.twitch.tv/ws`), multi-canaux sur une seule session, refresh OAuth auto, `session_reconnect`, émotes & badges natifs (0 Python).
  - Préchargement de l'historique récent (30 derniers messages + `USERNOTICE`) dès l'ouverture d'une chaîne via `recent-messages.robotty.de`.
  - Souscription `channel.chat.notification` : affichage façon client Twitch des abonnements, resubs, sub gifts, raids, annonces `/announce` et dons (barre latérale colorée + en-tête système).
  - Bandeau fixe **Message épinglé** en haut du chat (repliable/fermable, épinglage auto des `/announce` + épinglage manuel par appui long sur n'importe quel message).
- **Localisation & validation** : EN/FR complets (`i18n/en.js`, `i18n/fr.js`), compilation Tenor `edgedeck-core` (`16` modules) + handshake EventSub live, `test_i18n`, `test_youtube_account` (`6/6`), `test_profiles` (`5/5`), `test_studio_preferences` (`41`), `test_twitch_chat_controller`, `test_edgedeck_core_poc` (`7/7`), `qmllint` et `qmltestrunner` (`137` PASS, `0` FAIL, `2` SKIP audio offscreen) **PASS**.

## `0.8.33` (2027-01-01)

### Refonte de l'onglet Périphériques, driver Stream Deck natif `hidapi-hidraw` asynchrone & Insta360 responsive
- **Refonte UX de l'onglet Périphériques (`plugins/devices/DevicesView.qml`, `studio/StudioDeviceCard.qml`, `studio/StudioSegmentedTab.qml`, `studio/StudioInlineRename.qml`, `studio/StudioResponsiveColumns.qml`)** :
  - Cartes unifiées de périphériques (Écrans, Stream Deck, Caméras) avec style commun `StudioDeviceCard`, sélection unique transversale, atténuation forte (50 %+) à la désactivation, switch d'activation/désactivation unifié (masquage Pages & Widgets + mise en veille matérielle Stream Deck/Caméra si non utilisée ailleurs), boutons **Scanner** par famille et confirmation via `DeletionDialog` à la suppression.
  - Renommage inline par icône crayon (`StudioInlineRename`) sur toutes les cartes et dans l'en-tête principal de chaque panneau de configuration, avec suppression des champs de nom et toggles redondants.
  - Sous-onglets compacts `StudioSegmentedTab` et réorganisation multi-colonnes responsive animée (`StudioResponsiveColumns`) des 3 onglets de la caméra Insta360 (`CameraHardwarePanel.qml`), avec regroupement des sensibilités PTZ dans la carte **PTZ**.
- **Driver HID Stream Deck natif (`desktop/NativeStreamDeckHid.cpp/.h`, `desktop/CMakeLists.txt`, `modules/streamdeck/`)** :
  - Bascule par défaut Linux sur `hidapi-hidraw` (`-DEDGEDECK_PREFER_LIBUSB=ON` en option), file d'écriture USB 100 % asynchrone sans blocage GUI, hotplug `/sys/bus/usb/devices` (`0fd9`) sans trafic USB parasite, lecture du serial firmware Gen2 (`0x06`, 32 octets), réconciliation/dédoublonnage pur `SD.reconcilePhysicalDevices()`, persistance fiabilisée de la luminosité dans `streamdecks.json` et extinction noire véritable (`blankDevice()`) à la désactivation.
- **Caméra Insta360 (`modules/camera/`)** :
  - Restauration de la détection en ligne (`hal.camera.list`), test vidéo Studio intégré et veille privacy conditionnelle (uniquement si la caméra n'est pas utilisée par une autre application).
- **Localisation & validation** : clés EN/FR complètes (`i18n/en.js`, `i18n/fr.js`), `test_i18n`, `test_camera` (`7/7`), `test_streamdeck` (`153`), `qmllint`, `qmltestrunner` (`137` PASS, `0` FAIL, `2` SKIP audio offscreen), smoke offscreen `edgedeck-desktop` et validation matérielle réelle (Stream Deck XL + Stream Deck+ + Insta360) **PASS**.

## `0.8.32` (2027-01-01)

### Optimisation RAM (`StudioWindow` paresseux), zéro warning QML & packaging natif
- **Mémoire & chargement paresseux de Studio** :
  - `shell.qml` : instanciation paresseuse de `StudioWindow` via `Instantiator { active: root.studioOpen }` + minuterie `studioMemoryTrimTimer` (400 ms) à la fermeture.
  - `desktop/QuickshellNative.h/.cpp` + `desktop/main.cpp` : nouvelle méthode `Quickshell.trimMemory()` (`trimComponentCache()`, `collectGarbage()`, `QPixmapCache::clear()`, `malloc_trim(0)`). Mesuré sur machine cible : **-183 Mo `VmRSS` / -147 Mo `RssAnon`** à la fermeture de Studio, sans fuite à la réouverture.
  - `sourceSize` bornés sur les images potentiellement haute résolution (`MusicBackdrop.qml`, `MusicPlayerWidget.qml`, `WidgetHost.qml`, `StudioCanvasCatalog.qml`, `PluginActionWidget.qml`, `Obs*Widget.qml`, `StudioProfileAvatar.qml`, `StudioDeviceArtworkDialog.qml`).
- **Packaging & scripts natifs** :
  - `scripts/build-all.sh` : script unifié pour compiler `edgedeck-core` + `edgedeck-desktop` (`--fast`, `--release`, `--core-only`, `--desktop-only`, `--clean`).
  - `launch.sh` : lancement natif par défaut via `desktop/build/edgedeck-desktop` avec `MALLOC_ARENA_MAX=2`, nouvelle option `--tray` / `--no-studio` (`EDGE_STUDIO_OPEN=0`) et repli `--quickshell`.
  - `studio/StudioWindow.qml` : découverte des plugins via `plugins.list` sur `edgedeck-core` en priorité (sans lancer `plugin_registry.py`).
  - Documentation mise à jour : `docs/INSTALLATION.md` et `docs/ROADMAP_TENOR.md`.
- **Propreté QML (0 warning au démarrage sur machine cible)** :
  - Correction de `MusicService.enabled` override, `Keys` sur `Popup`, binding loops `StudioWindow.globalStore` et `TwitchFavoritesService` (`resolvedFavorites`), `MouseArea` dans `ColumnLayout` (`MusicPlayerWidget`), `undefined` sur `QString` (`StudioCanvasCatalog`) et `Grid` `rows*columns` (`StreamDeckPagesEditor`).
- **Validation** : build C++ CMake Release, `qmllint`, `qmltestrunner` (`136/136` PASS, `2` SKIP audio), `test_i18n`, `test_streamdeck` (`140`), `test_music_player` (`393`), `test_twitch_chat_controller`, `test_edgedeck_core_poc` (`7/7`), `test_camera` (`15/15`) et recette matérielle réelle (0 warning, -183 Mo à la fermeture Studio) **PASS**.

## `0.8.31` (2027-01-01)

### Bascule complète zéro-Python au quotidien (Tenor Core 16 modules + C++/Qt 6 natif)
- **Daemon Tenor `edgedeck-core` étendu à 16 modules (`core/edgedeck-core/src/`)** :
  - **OBS WebSocket v5 natif complet** (`ObsWsClient.tenor`, `RpcRouter.tenor`, `core/DashboardCollectors.qml`) : abonnement `EventSubscription::All` (`2047`), résolution `profiles/<active>/accounts/obs.json`, toutes les 17 actions OBS, `scene_items`, `source_filters`, captures preview, poll stats/stream 2 s (`fps`, `bitrate_kbps`, `dropped_frames`, `duration_ms`), callbacks `obsCommandFinished` pour macros OBS — coupe `backend/obs_stream.py` (`EDGE_LEGACY_OBS=1` en repli).
  - **Chat Twitch IRC WebSocket natif** (`TwitchChatModule.tenor`, `shell.qml`, `TwitchChatController.qml`, `FavoritesPage.qml`, `WidgetHost.qml`) : `wss://irc-ws.chat.twitch.tv:443` — coupe les deux processus `backend/chat.py` (`EDGE_LEGACY_CHAT=1` en repli).
  - **Monitoring système & registres natifs** (`SystemHalModule.tenor`, `PluginRegistryModule.tenor`) : `load1/5/15`, `process_count`, `local_ip`, ventilateurs `hwmon`, découverte `plugins/<id>/plugin.json` — coupe `backend/monitoring.py` (`EDGE_LEGACY_MONITOR=1` en repli).
  - **Audio DSP SIMD & état musique** (`MusicDspModule.tenor`, `MusicLibraryModule.tenor`) : waveforms, ReplayGain LUFS/Peak et sauvegarde atomique `music-state.json` en Tenor SIMD + parseur binaire ID3v2.3/v2.4.
- **Hôte natif Qt 6 `edgedeck-desktop` (`desktop/`)** :
  - **Driver HID Stream Deck natif complet** (`NativeStreamDeckHid.h/.cpp`, `QuickshellNative.h`, `StreamDeckRuntime.qml`, `CMakeLists.txt`) : priorité `hidapi-libusb` (repli `hidapi-hidraw`), boucle non-bloquante 250 Hz avec cumul des crans de molettes et déverrouillage avant `emit`, rendu natif `QPainter`/`Qt6::Svg` des touches et du touchstrip 800×100 (cache SHA-1), lecture du serial firmware (`0x03, 0x06`), migration transparente des serials tronqués hérités de `python-elgato-streamdeck` (ex. Stream Deck+), filtre anti-faux-positifs (`HD60 X`) — coupe `modules/streamdeck/streamdeck_worker.py` (`EDGE_LEGACY_STREAMDECK=1` en repli).
  - **PipeWire volume réactif** (`desktop/qml/Quickshell/Services/Pipewire/Pipewire.qml`, `StreamDeckRuntime.qml`) : *leading-edge throttle* 0 ms au premier cran (40 Hz continu) + rafraîchissement immédiat du touchstrip sur les potentiomètres du Stream Deck+.
  - **Bibliothèque musicale SQLite native C++** (`NativeMusicLibrary.h/.cpp`, `libsqlite3`, `MusicBackendClient.qml`) : lecture asynchrone directe de `music-index.sqlite` (`list`, `load`, `query-tracks`, `query-groups`, `query-group-tracks`, `query-random`, `list-genres`, `record-play`, `save-state`), fonctions SQL `norm_sort_key`/`folder_basename`, cache miniatures `SHA-256[:24]` + génération native Qt 512 px — coupe `backend/music_worker.py` au quotidien (`EDGE_LEGACY_MUSIC=1` en repli).
  - **Caméra V4L2 native** (`modules/camera/runtime/CameraService.qml`) : interrogation `hal.camera.list` avant démarrage de `camera_worker.py` (lancé uniquement si une caméra Insta360 Link UVC XU est détectée, repli `EDGE_LEGACY_CAMERA=1`).
- **Validation** : `tenorc --emit-ll-only` (`16` modules), `qmllint`, `test_edgedeck_core_poc` (`7/7`), `test_i18n`, `test_streamdeck` (`140`), `test_camera` (`5/5`), `test_music_player` (`393`), `test_twitch_chat_controller` **PASS** ; recette matérielle réelle validée sur Arch Linux (Xeneon Edge `2560×720`, Stream Deck XL + Stream Deck+, OBS WS v5, bibliothèque musicale SQLite, **0 processus Python** au repos).

## `0.8.30` (2026-12-31)

### Web Deck PWA interactif 4 onglets (`/deck`), pilotage distant & correctifs Devices / Stream Deck
- **Web Deck PWA (`/deck`, `core/edgedeck-core/src/WebDeckModule.tenor`)** :
  - **4 onglets tactiles temps réel** via WebSocket JSON-RPC (`/ws`) : **🎛️ Deck** (navigation distante EdgeDeck `Précédente / Vue d'ensemble / Suivante / Studio`, accès direct aux pages du profil, macros tactiles, scènes OBS, profils), **🎚️ Audio** (mixeur PipeWire faders + mute), **🎵 Média** (contrôle MPRIS Précédent/Lecture-Pause/Suivant), **📊 Système** (barres live CPU/Temp, RAM, GPU/VRAM, Disque/Réseau + Plugin M07 & Bench SIMD).
  - **RPC `deck.command` & `core.webdeckInfo`** (`RpcRouter.tenor`, `SystemHalModule.tenor`, `shell.qml`) : pilotage direct du Xeneon Edge depuis le navigateur et détection des URLs LAN locales ; accès réseau local opt-in via `EDGE_WEBDECK_LAN=1` (`127.0.0.1` par défaut).
  - **Studio (`studio/GlobalSettings.qml`, EN/FR)** : bouton **Ouvrir /deck ↗** dans *Paramètres globaux → Général*.
- **Correctifs matériels** :
  - `desktop/NativeStreamDeckHid.cpp` : accepte tous les périphériques Elgato (`VID 0x0fd9`) quel que soit le PID.
  - `plugins/devices/device_probe.py` + `DeviceProbe.qml` : option `--skip-ddc` activée par défaut (réactivable via `EDGE_PROBE_DDC=1`) pour éviter les requêtes DDC/CI invasives lors du scan écrans.
- **Validation** : `bench.sh` (`26/26` PASS sur machine cible, `VmRSS 9,7 Mo`, WS `0,061 ms`, plugin `15 µs`), `test_edgedeck_core_poc`, `test_i18n`, `test_streamdeck` (`140`), `test_global_settings` (`347 425`), `test_device_probe` (`9/9`) et `test_devices` **PASS**.

## `0.8.29` (2026-12-31)

### Roadmap Tenor — Socle `edgedeck-core` (14 modules) & Hôte natif Qt 6 `edgedeck-desktop` sans Quickshell
- **Daemon unifié Tenor (`core/edgedeck-core/src/`)** :
  - **14 modules natifs** : `EdgeDeckCore`, `RpcRouter`, `WeatherModule`, `ObsWsClient`, `PluginSandbox`, `ProfileModule` (aligné `profiles.json`), `TwitchModule`, `FileBrowserModule`, `MacroModule`, `MusicDspModule` (AVX2 SIMD `vector<8, fp32>` 12 µs vs 171 µs scalaire = 14×), `MusicLibraryModule` (indexeur & recherche instantanée 50K+ pistes), `StreamDeckModule` (`sd.config.load/save`, `sd.sys.exec`, SVG LCD/touchstrip), `SystemHalModule` (`hal.monitor.sample` complet CPU/RAM/Swap/hwmon/GPU/VRAM/Réseau/Disque/TCP, PipeWire Audio `pactl`, MPRIS `playerctl`, Caméra V4L2/config) et `WebDeckModule` (PWA `/deck`).
  - **Pont QML Strangler Fig** (`core/CoreDaemonClient.qml` via `--stdio-bridge`, `WeatherService.qml`, `FileBrowserService.qml`, `StreamDeckRuntime.qml`, `CameraService.qml`, `DashboardCollectors.qml`).
  - **Mesures réelles sur machine cible (`bench.sh`, 24/24 CLI PASS)** : `VmRSS` **`9,6 Mo`** (`RssAnon 2,3 Mo`), latence WS médiane **`0,038–0,056 ms`**, plugin sandboxé **`7–25 µs`**, DSP SIMD **`12 µs`**.
- **Hôte natif Qt 6 `edgedeck-desktop` sans Quickshell (`desktop/`)** :
  - Chargement intégral de `shell.qml` sur Qt 6 pur (`QApplication`, `QSG_RENDER_LOOP=threaded`, ciblage écran `bindWindowToScreen`, fond opaque `PanelWindow`).
  - **Tray système natif** (`NativeSystemTray` `QSystemTrayIcon`, toujours visible même Studio ouvert, clic gauche bascule Studio, croix `×` masque dans le tray, coupe `backend/tray.py`).
  - **VU-mètres PipeWire temps réel** (`PipewirePeakMonitor` lié à `libpipewire-0.3`, calibration dBFS `-48..0 dB`, connect/disconnect différés de `260 ms` pour 0 freeze pendant les transitions).
  - **Driver HID Stream Deck natif** (`NativeStreamDeckHid` lié à `hidapi-hidraw` : énumération tous modèles Elgato + luminosité matérielle).
- **UX tactile & Lecteur musical** :
  - **Swipe par vélocité (flick)** (`core/Swipe.js`, `core/DeckCanvas.qml`) : déclenchement sur flick rapide (`≥ 420 px/s`, `≥ 36 px`), plafond distance `280 px` sur ultra-wide, courbe `OutQuint` adaptée à la vitesse, enchaînement interruptible, et sauvegarde différée `320 ms` dans `DashboardStore.qml` (zéro freeze au relâchement).
  - **Courbe de volume perceptuelle** (`v^2.2`) dans `widgets/MusicPlayerEngine.qml`.
  - **Lecteur musical Lot C** : barre **mini-lecteur persistante** en bas de la vue Bibliothèque (`widgets/MusicPlayerWidget.qml`, EN/FR).
- **Validation** : `tenorc --emit-ll-only` (14 modules), `test_edgedeck_core_poc`, `test_i18n`, `test_streamdeck` (140), `test_camera` (5/5), `test_swipe` (34 861), `test_global_settings` (347 425), `test_store_settings`, `test_macro_editor`, `test_file_browser`, et recette réelle sur machine cible **PASS**.

## `0.8.28` (2026-12-31)

### Roadmap Tenor — Jalon 0 POC Go/No-Go (`core/edgedeck-core/`) — **GO validé**
- **Daemon natif unifié `edgedeck-core` (`core/edgedeck-core/src/`)** :
  - `EdgeDeckCore.tenor` & `RpcRouter.tenor` : serveur HTTP + WebSocket JSON-RPC (`tenor-web.folio`, `GET /health`, `WS /ws`, mode CLI `--once`) et broadcast d'événements temps réel.
  - `WeatherModule.tenor` : module météo Open-Meteo intégré nativement (0 sous-processus).
  - `ObsWsClient.tenor` : client OBS WebSocket v5 natif (handshake SHA-256 + Base64, requêtes RPC et diffusion live des événements scènes/stream/record).
  - `PluginSandbox.tenor` + `plugins/hello_counter.tenor` : hôte plugins M07 sandboxé (`TenorScriptEngine`, cache bytecode disque `CompiledScript.loadSource`, budgets stricts `500 ms` / `8 Mo` / `500 000` ops).
  - Outillage `build.sh` (`--fast` / `--release --opt-level 3 --compress`, copie `tenor-stdlib.folio`) et `bench.sh`.
- **Mesures réelles Go/No-Go sur machine cible** : `RssAnon` **`2,36 Mo`** au repos (`3,70 Mo` après 102 appels WS), démarrage `< 1 ms`, latence WS médiane **`0,043 ms`** (min `0,028 ms`, p95 `0,111 ms`), exécution plugin sandboxé **`21–39 µs`** (`50` octets, `loadedFromCache: true`).
- **Validation** : `tests/test_edgedeck_core_poc.js` (`6` tests), `tenorc --fast --emit-ll-only` (`143,9 Mo` IR, 0 erreur) et `./core/edgedeck-core/bench.sh` sur machine cible **PASS**.

## `0.8.27` (2026-12-31)

### Éditeur de macros nodal — Lot B (Menu contextuel, Copier/Coller, Minimap, Groupes visuels)
- **Canvas nodal (`studio/StudioMacroNodeCanvas.qml`, `studio/StudioMacrosTab.qml`, `core/MacroRegistry.js`)** :
  - **Menu contextuel clic droit** sur le fond du canvas (*+ Pause (1 s) ici*, *+ Aller-retour OBS ici*, *+ Ouvrir le catalogue…*, *Coller ici*, *Grouper la sélection / Nouveau groupe ici*, *Tout sélectionner*, *Aligner*, *Centrer*) sans interférer avec le panoramique clic droit glissé.
  - **Copier / Coller (`Ctrl+C` / `Ctrl+V`)** de cartes avec préservation des liens internes, y compris entre macros ou entre État A et État B.
  - **Mini-carte (*Minimap*) interactive** (`184×116 px`, affichable/masquable via le bouton `Carte`) avec aperçu live des groupes, cartes et rectangle viewport, cliquable/glissable pour déplacer la caméra.
  - **Cadres visuels de regroupement (`graph.frames[]`)** : création via **`▢ Grouper`** ou clic droit, déplacement d'un groupe emmenant automatiquement les cartes à l'intérieur, renommage par double-clic, changement de couleur, redimensionnement et persistance rétro-compatible dans `macros.json`.
  - Ajout de `/.worktrees/` au `.gitignore` pour le workflow `git worktree`.
- **Localisation & validation** : EN/FR complets (`i18n/en.js`, `i18n/fr.js`), `tests/test_macro_editor.js` (`10` tests), `tests/test_streamdeck.js` (`140`), `tests/test_i18n.js` et `qmllint` **PASS**.

## `0.8.26` (2026-12-31)

### Éditeur de macros nodal 3 colonnes & backend natif Tenor (`StudioMacrosTab`, `StudioMacroNodeCanvas`, `MacroWorker.tenor`)
- **Backend natif Tenor (`core/tenor-macro/MacroWorker.tenor`, `core/build-tenor.sh`, `modules/streamdeck/runtime/StreamDeckRuntime.qml`)** :
  - Worker JSON-lines persistant compilé en `core/bin/macro_worker` (auto-compilé à la demande, fallback transparent JS/Python) assurant le chargement/sauvegarde atomique de `profiles/<id>/macros.json` et le séquenceur multi-thread natif avec temporisation interruptible par tranches de 50 ms (`ping`, `load`, `save`, `run`, `cancel` + événements live `macro_started` / `macro_step` / `macro_wait` / `macro_done`).
  - Vrai modèle de graphe rétro-compatible (`graph` / `graphB` : `nodes[]` + `edges[]`) dans `core/MacroRegistry.js` compilant automatiquement le chemin relié depuis `▶ Départ` vers `steps[]` tout en préservant les cartes non reliées et leurs positions `ui.x`/`ui.y`.
- **Nouvel onglet dédié `Macros` dans Studio (`studio/StudioMacrosTab.qml`, `studio/StudioMacroNodeCanvas.qml`, `studio/StudioHeader.qml`, `studio/StudioWindow.qml`)** :
  - **Colonne gauche (Bibliothèque)** : création `+ Séquence` / `+ Bascule A/B`, recherche, filtres de mode, pastilles couleur, compteur d'utilisation (`×N` sur touches Stream Deck et widgets Deck), duplication, confirmation avant suppression si utilisée, et badge moteur `Tenor`.
  - **Colonne centrale (Canvas nodal interactif & Test live)** : grille de points GPU tuilée + unique `Canvas` viewport-only pour tous les câbles Bézier cubiques fléchés (trait continu & pointillé fiables, zéro flèche fantôme), nœud fixe `▶ Départ` (`État A`/`État B`), clic partout sur une carte pour sélectionner, déplacement uniquement via la barre de titre (solo ou sélection multiple), sélection multiple par rectangle (clic gauche sur le fond) + `Ctrl+Clic`, bouton **`⛓ Relier (L)`** et raccourci `L`, coupure de lien par clic câble (`×` / `Suppr`) ou clic droit sur port, panoramique clic droit/milieu/`Espace`, zoom molette centré sur le curseur, boutons **▶ Tester / ■ Arrêter** avec surbrillance verte en temps réel, et raccourcis (`Suppr`, `Ctrl+A`, `Ctrl+D`, `L`, `F`, `Esc`).
  - **Colonne droite (Catalogue d'actions & Propriétés d'étape)** : catalogue catégorisé avec recherche instantanée, inspecteur complet d'étape, bouton **Parcourir…** relié au `FileBrowserService` Tenor (`sys_open` / `sys_command`), temporisation post-étape et note.
- **Rappels contextuels & conversion OBS (`studio/StudioMacroEditor.qml`, `studio/StudioObsMacroProperties.qml`, `studio/StudioPluginActionProperties.qml`, `modules/streamdeck/StreamDeckPagesEditor.qml`)** :
  - Bouton **« Ouvrir dans l'éditeur de macros ↗ »** depuis l'inspecteur des touches Stream Deck et widgets Deck `Macro` / `Macro bascule`.
  - Bouton **« Convertir en macro partagée ↗ »** sur les widgets `Macro OBS` hérités (conversion non destructive de toutes les étapes OBS).
- **Localisation & validation** : EN/FR complets (`i18n/en.js`, `i18n/fr.js`), `tests/test_macro_editor.js` (`9` tests), `tests/test_streamdeck.js` (`140`), `tests/test_i18n.js`, `scripts/test-qml.py lint` et `tenorc --fast --emit-ll-only core/tenor-macro` **PASS** ; règles permanentes `AGENTS.md` actualisées (`git worktree` + suivi orthographe).

## `0.8.25` (2026-12-30)

### Explorateur de fichiers / dossiers Core natif Tenor (`FileBrowserService` + `FileBrowserOverlay`)
- **Worker natif Tenor (`core/tenor/FileBrowserWorker.tenor`, `core/build-tenor.sh`)** :
  - Worker JSON-lines natif compilé vers `core/bin/file_browser_worker` (auto-compilé à la demande si absent), sans dépendance Python/zenity/kdialog, listant dossiers, fichiers, horodatages (`Files.getLastModifiedMillis`), raccourcis (`Accueil`, `Images`, `Musique`, `Téléchargements`, `Documents`, volumes `/run/media` & `/mnt`), fil d'Ariane et mémorisation du dernier répertoire par contexte (`file-browser-state.json`).
- **Service singleton & overlay Design System (`core/FileBrowserService.qml`, `core/FileBrowserOverlay.qml`, `shell.qml`, `core/DeckCanvas.qml`, `studio/StudioWindow.qml`)** :
  - Monté dans `DeckCanvas.qml` (`z: 130`, fonctionnel sur l'écran tactile plein écran `PanelWindow` `WlrLayer.Top`) et dans `StudioWindow.qml` via un `Popup` haute priorité (`Overlay.overlay`, `z: 10000`, toujours au premier plan au-dessus des dialogues modaux).
  - **3 modes d'affichage** (*Grille* miniatures, *Liste*, *Détails* triable par **Nom · Type · Taille · Modifié**), glisser-déposer de la boîte de dialogue (double-clic pour recentrer), historique **Précédent / Suivant**, **Parent**, **Rafraîchir**, saisie directe du chemin (`✎` / `Ctrl+L`), sélecteur de **filtre par type de fichier pré-sélectionné selon le contexte** (+ bascule `Tous les fichiers (*)`), et raccourcis clavier complets (`Esc`, `Entrée`, `Backspace`, `Alt+←/→`, `Ctrl+L`, `Ctrl+F`, `Ctrl+H`, `F5`).
- **Unification Deck & Studio (Lots 1 & 2)** :
  - Branché sur le sélecteur de jaquette locale du lecteur musical (`MusicCoverPicker`), tous les sélecteurs de `StudioMusicPlayerProperties` (dossiers, sous-dossiers masqués, playlists, pistes audio multiples, image de fond), `StudioObsAppearance`, `StreamDeckRuntime` (touches & `StudioDeviceArtworkDialog`) et `ProfileManager` (photo de profil).
  - Localisation intégrale EN / FR (`43` clés ajoutées dans `i18n/en.js` et `i18n/fr.js`).
- **Validation** : `tests/test_file_browser.js` (`22`), `tests/test_music_player.js` (`393`), `tests/test_streamdeck.js` (`140`), `tests/test_i18n.js`, `python3 scripts/test-qml.py lint`, et émission LLVM IR `tenorc --fast --emit-ll-only` **PASS** ; recette complète Deck + Studio validée sur machine cible.

## `0.8.24` (2026-12-30)

### Lecteur musical (`music_player`) — Correctifs résiduels, miniatures Qt6 natives & reprise de session
- **Jaquettes & miniatures (`backend/music_thumbs.py`, `backend/music_index.py`, `core/MusicService.qml`)** :
  - Génération des miniatures de jaquettes en **JPEG / PNG natifs Qt6** (au lieu de `.webp`, non décodé sans `qt6-imageformats`), rendant visibles toutes les jaquettes > 48 Ko dans les vues *Dossiers / Albums / Artistes / Pistes*.
  - Correction du crash silencieux sur `svc.currentTrack` (`readonly`) dans `applyAlbumCover()` : mise à jour de `activeQueuedTrack` / `activeTrackObj`, fermeture du sélecteur et rafraîchissement immédiat.
  - Priorité SQLite aux jaquettes manuelles (`cover_source = 'manual'`) dans `query_groups` et rafraîchissement systématique de `selectedGroupMeta.coverUrl`.
- **Reprise de session & navigation (`core/MusicService.qml`, `widgets/MusicPlayerWidget.qml`, `modules/music/`)** :
  - Restauration du contexte de lecture d'album / artiste / dossier (`_groupContextTracks`, `_groupContextIndex`, `selectedGroupMeta` au-delà de la page 0) et protection contre l'écrasement par `externalActivePlaylist` au démarrage.
  - **Lire maintenant** depuis `⋯` dans un album/artiste/dossier lance la piste dans son contexte de groupe (`playGroupTracks`).
  - Surlignage et clic Play/Pause dans *Pistes* basés sur le chemin réel (`modelData.path === host.currentTrack.path`) lors d'une lecture d'album, file « À suivre » ou shuffle indexé.
  - Recherche d'artiste accentué (`norm_sort_key`) dans `query_groups` / `query_group_tracks`, suppression de la superposition d'états vides, masquage du drag-reorder sur la bibliothèque indexée (`__folder__`) et filtres HD/Genre, pause du timer auto-fade pendant `coverPickerOpen`, et 5 clés i18n EN/FR ajoutées.
- **Validation** : `unittest` musique (`44` PASS, `1` SKIP), `tests/test_music_player.js` (`393` assertions), `tests/test_i18n.js`, `python3 scripts/test-qml.py lint` **PASS**.

## `0.8.23` (2026-12-30)

### Studio — Contrôle de zoom global permanent dans l'en-tête (`StudioHeader.qml`)
- **Zoom global accessible partout (`studio/StudioHeader.qml`, `studio/StudioCanvasCatalog.qml`)** :
  - Déplacement de la pilule de zoom **`− XXX % +`** de la barre locale de *Pages & widgets* vers la **barre d'en-tête globale Studio**, juste à gauche du badge de sauvegarde (`Enregistré` / `Saved`).
  - Désormais disponible en permanence quel que soit l'onglet actif (*Pages & widgets*, *Périphériques*, *Réglages globaux*, *Tiroir*, *Comptes*).
- **Validation** : `tests/test_studio_catalog.js` (`439`), `tests/test_studio_minimal.js` (`3339`), `tests/test_i18n.js`, `python3 scripts/test-qml.py lint` **PASS**.

## `0.8.22` (2026-12-30)

### Météo & prévisions (`weather`) — Worker natif Tenor, widget adaptatif & touche Stream Deck (`sd_weather`)
- **Worker natif Tenor M06 (`modules/weather/tenor/WeatherWorker.tenor`, `modules/weather/build-tenor.sh`, `modules/weather/WeatherService.qml`)** :
  - Premier worker natif compilé en **Tenor** (JSON-lines persistant + `--once`, ~3,1 Mo `RssAnon` et `0 %` CPU au repos), interrogeant **Open-Meteo** (zéro clé API, géocodage ville + prévisions actuelles/horaires/5 jours) avec cache disque par profil.
  - Service unique `WeatherService` dans `shell.qml` partagé par tous les périphériques du profil (Xeneon Edge, écrans secondaires, Stream Deck, Studio) sans duplication de processus.
  - Script de compilation relatif `modules/weather/build-tenor.sh` (`tenor/bin/tenorc --fast`).
- **Widget Deck `weather` (`widgets/WeatherWidget.qml`, `modules/weather/Weather.js`, `modules/weather/WeatherIconGlyph.qml`, `studio/StudioWeatherProperties.qml`)** :
  - Mises en page adaptatives **Compact**, **Panoramique Xeneon Edge** et **Vertical** (`height ≥ 360`), avec aperçu Studio passif lecture seule.
  - **2 styles de prévisions horaires configurables dans Studio** (`hourlyStyle`) : **Barres graduées** (repères 25/50/75 %, hauteur & couleur selon la température) ou **Barre dégradée continue** (`Canvas`, graduations centrées par heure), avec échelle de couleurs thermiques réelle (°C et °F).
  - Onglet **Jours** hybride : lignes horizontales avec barre de plage thermique `min° → max°` (hauteur standard) ou cartes compactes à températures empilées (bandeau plat).
  - Recherche de ville Open-Meteo, latitude/longitude, unités métrique/impérial, intervalle de rafraîchissement et teinte d'ambiance.
- **Touche Stream Deck `Météo en direct` (`sd_weather`, `modules/streamdeck/`, `studio/icons/pages/weather.svg`)** :
  - Affichage temps réel sur LCD (température, ville, badge `min°/max°`, teinte selon la météo), appui pour forcer l'actualisation, recherche de ville et coordonnées dans l'éditeur Stream Deck.
- **Documentation & localisation (`i18n/fr.js`, `i18n/en.js`, `docs/ROADMAP_TENOR.md`, `docs/FUNCTIONALITIES.md`)** :
  - Localisation intégrale EN/FR, catalogue porté à `135` kinds natifs, et nouvelle roadmap d'architecture Tenor & multiplateforme (`docs/ROADMAP_TENOR.md`).
- **Validation** : `tests/test_weather.js` (`57/57`), `tests/test_streamdeck.js` (`140`), `tests/test_i18n.js`, `python3 scripts/test-qml.py lint` **PASS** ; build natif Tenor & recette matérielle conduits sur machine cible avant fusion.

## `0.8.21` (2026-12-30)

### Caméra Insta360 (`camera_control`) — Panneau PTZ épuré & boutons carrés `55×55 px`
- **Simplification du widget `camera_control` (`widgets/CameraControlWidget.qml`)** :
  - Retrait des 4 boutons rapides redondants (*Suivi IA*, *Privacy*, *Mode / Normal*, *Cadrage / Buste*) du panneau PTZ (conservés en actions individuelles *Caméra* et dans *Périphériques → Caméras*).
  - Agrandissement de la croix directionnelle **Pan / Tilt / Centrage (`▲ ◀ ◎ ▶ ▼`)** et des boutons **Zoom (`−` / `+`)** en carrés stricts **`55×55 px`** (`1:1`) pour un meilleur confort tactile.
- **Validation** : `tests/test_camera.js` (`5/5`), `tests/test_i18n.js`, `python3 scripts/test-qml.py lint` **PASS** ; validation matérielle effectuée avant fusion.

## `0.8.20` (2026-12-30)

### Lecteur de musique (`music_player`) — 6 nouveaux fonds animés audio-réactifs & 3 palettes bonus
- **Nouveaux styles animés (`modules/music/MusicBackdrop.qml`, `widgets/MusicPlayer.js`)** : ajout de **6 styles audio-réactifs** (total `11`) : *Grille Synthwave* (`synthwave_grid`), *Vagues liquides* (`liquid_waves`), *Faisceaux de scène* (`stage_beams`), *Courbes fluides* (`flow_contours`), *Pluie néon (Lo-fi)* (`neon_rain`) et *Lucioles & braises* (`ember_drift`), compatibles avec la réactivité (`0–200 %`) et la vitesse (`20–300 %`).
- **3 nouvelles palettes (`modules/music/MusicBackdrop.qml`, `widgets/MusicPlayer.js`)** : *Cyberpunk (Néon)*, *Forêt émeraude* et *Ambre & Or* (total `7`, adaptées aux thèmes sombres et clair).
- **Menu rapide Fond d’écran & i18n (`modules/music/MusicBackdropQuickMenu.qml`, `i18n/fr.js`, `i18n/en.js`)** : carte élargie jusqu’à `460 px` avec défilement intégré sur `1280×360` et localisation complète EN/FR (`+9` clés).
- **Validation** : `tests/test_music_player.js` (`386`), `tests/test_i18n.js`, `python3 scripts/test-qml.py lint` **PASS** ; validation matérielle effectuée avant fusion.

## `0.8.19` (2026-12-30)

### Lecteur de musique (`music_player`) — Refonte UX Lots A & B (navigation, confort tactile & lisibilité)
- **Lot A — Nettoyage & cohérence de navigation (`widgets/MusicPlayerWidget.qml`, `modules/music/MusicPlaylistListContent.qml`, `modules/music/MusicPlaylistsSidebar.qml`, `modules/music/MusicPlaylistDrawer.qml`)** :
  - **Sélecteur de playlists unique selon la largeur** : colonne latérale uniquement sur écran large (`≥ 580 px`, bouton `↓` masqué et tiroir coulissant désactivé), tiroir uniquement sur écran étroit (`< 580 px`), avec composant partagé `MusicPlaylistListContent.qml` (correction des appels de création/suppression et ajout de *Dupliquer* dans la colonne latérale).
  - **Navigation retour clarifiée** : une seule flèche `←` en haut à gauche à l’intérieur d’un album/artiste/dossier pour remonter d’un niveau, et bouton pilule explicite **▶ Lecture** pour revenir à la vue *Lecture en cours* (suppression de l’ancienne seconde flèche `←`).
  - **Purge des doublons & harmonisation** : suppression de `miniNowPlayingPill` (`MusicTransportBar.qml`), du bouton grille redondant `nowPlayingLocateBtn` (`MusicNowPlayingView.qml`) et de la seconde barre d’indexation `headerIndexBar` ; actions par ligne alignées sur `cœur` + `⋯` entre *Pistes* et *Détail album* ; exclusion mutuelle centralisée (`closeAllOverlays`) et marges/rayons (`12 px`) unifiés sur tous les overlays.
- **Lot B — Confort tactile & lisibilité (`1280×360`) (`modules/music/MusicNowPlayingView.qml`, `modules/music/MusicTransportBar.qml`, `modules/music/MusicGroupDetailView.qml`, `modules/music/MusicIconGlyph.qml`, `studio/StudioMusicPlayerProperties.qml`, `widgets/MusicPlayer.js`)** :
  - **En-tête bibliothèque allégé & bandeau d’album fusionné** : retrait du zoom `− / +` de la barre permanente (conservé dans Studio), fusion de l’en-tête avec le bandeau de l’album ouvert (`~75–90 px` de hauteur utile regagnés), et déplacement du tri (`Ordre`) + bascule Grille/Liste dans la barre de recherche & filtres pour éliminer tout décalage des onglets supérieurs.
  - **Vue *Lecture en cours* & dock flottant** : titre à `opacity: 0.95` avec ombre douce, pilules translucides derrière les temps écoulé/total, 1er tap sur la pochette = réveil du chrome (2e tap = ouvrir l’album), option Studio **Retournement 3D de la jaquette (toutes les 30 s)** (`coverFlip3d`, EN/FR), poignée du dock élargie à `30×36 px` + bouton **Recentrer** 1-tap.
  - **Cibles tactiles & polices** : boutons relevés à `32–42 px`, croix d’effacement de recherche `30×30 px`, polices secondaires `≥ 11 px` et titres `≥ 13 px`, icône SVG `refresh` redessinée en deux arcs fléchés symétriques (style Lucide), localisation intégrale EN/FR (`i18n/en.js`, `i18n/fr.js`).
- **Validation** : `tests/test_music_player.js` (`381`), `tests/test_i18n.js`, `python3 scripts/test-qml.py lint` **PASS** ; validation matérielle conduite avant fusion.

## `0.8.18` (2026-12-30)

### Lecteur de musique (`music_player`) — Enrichissement de pochettes v2, rendu HD, dos de pochette 3D & sélecteur manuel/en ligne
- **Enrichissement de pochettes v2 (`backend/music_enrich.py`, `modules/music/StudioMusicEnrichSection.qml`)** :
  - Nettoyage automatique des titres/artistes (`CD1`, `Deluxe Edition`, `Remastered`, `OST`, `FLAC`, `Various Artists`), 2e passe souple sans guillemets et repli par titre de piste sur **MusicBrainz / Cover Art Archive**, **Deezer** et **iTunes**.
  - Nouvelle source publique gratuite **Wikipédia / Wikimedia** (`lookup_wikimedia`, filtrage SVG et images non carrées/`< 200 px`), activable dans Studio (`useWikimedia`, EN/FR).
- **Rendu HD des pochettes (`backend/music_thumbs.py`, `backend/music_index.py`, `modules/music/MusicNowPlayingView.qml`)** :
  - Miniatures de bibliothèque relevées à **`512 px` WebP Q90** (JPEG Q92 en repli) et utilisation de l’image originale HD (`coverFullUrl`, `768×768`) dans *Lecture en cours* avec ombre portée `MultiEffect` découplée sur une plaque dédiée (suppression du flou de re-rastérisation).
- **Dos de pochette sur retournement 3D & rafraîchissement léger (`backend/music_index.py`, `modules/music/MusicNowPlayingView.qml`)** :
  - Détection automatique des visuels verso (`back`, `rear`, `verso`, `backcover`, `inlay`, `tray`, etc.) dans le dossier de l’album, `Scans/`/`Covers/`/`Artwork/` et dossiers parents (colonne SQLite `back_cover_path`, migration douce) affichés au dos lors du retournement 3D.
  - Rafraîchissement léger par dossier lors de *Ré-indexer* pour détecter immédiatement les fichiers `cover.jpg` / `back.jpg` ajoutés manuellement sans relire les tags audio, tout en préservant les surcharges manuelles.
- **Sélecteur de pochette d’album (`modules/music/MusicCoverPicker.qml`, `backend/music_enrich.py`, `backend/music_pickers.py`, `backend/music_worker.py`, `core/MusicService.qml`)** :
  - Overlay paresseux accessible depuis l’en-tête d’un album ou le menu contextuel `⋯` d’une piste (**Changer la pochette…**) : images locales du répertoire, jusqu’à 8 propositions en ligne (Deezer/iTunes/MusicBrainz/Wikipédia), bouton **Fichier local…** (sélecteur système lancé via `Process` dédié non bloquant) et bouton **Réinitialiser**.
  - Localisation intégrale EN/FR (`+21` clés) et fiche d’idées futures [music-enrich-privacy-sources.md](docs/ideas/music-enrich-privacy-sources.md).
- **Validation** : `tests/test_music_index.py`, `tests/test_music_enrich.py`, `tests/test_music_worker.py` (`19 PASS, 1 SKIP` Pillow), `tests/test_music_player.js` (`375`), `tests/test_i18n.js`, `python3 scripts/test-qml.py lint` **PASS**.

## `0.8.17` (2026-12-30)

### Lecteur de musique (`music_player`) — Harmonisation du volume sonore (ReplayGain / EBU R128 LUFS)
- **Analyse lecture seule & cache SQLite (`backend/music_loudness.py`, `backend/music_worker.py`)** :
  - Lecture des tags existants `REPLAYGAIN_TRACK_GAIN` / `REPLAYGAIN_ALBUM_GAIN` / `REPLAYGAIN_TRACK_PEAK` / `R128_TRACK_GAIN` via `ffprobe`, et mesure EBU R128 (`ffmpeg ebur128`) en tâche de fond pour les pistes sans tag, mise en cache dans la table SQLite dédiée `track_loudness` (zéro écriture sur les fichiers audio).
  - Nouvelle commande RPC `analyze-loudness` dans `music_worker.py` + pré-analyse silencieuse de la piste suivante dans `core/MusicService.qml`.
- **Application fluide & protection anti-clipping (`widgets/MusicPlayer.js`, `widgets/MusicPlayerEngine.qml`, `shell.qml`)** :
  - Calcul pur `computeNormalizationGain()` avec plafond anti-saturation (`-0,5 dBFS`), clamp `[-18 dB, +6 dB]` et transition douce (`180 ms`) sur `gainFactor` sans altérer le curseur de volume utilisateur.
- **Configuration Studio & i18n (`studio/StudioMusicPlayerProperties.qml`, `i18n/fr.js`, `i18n/en.js`)** :
  - Switch **Harmoniser le volume (ReplayGain / LUFS)**, choix **Par piste / Par album** et curseur **Niveau cible (`-18` à `-11 LUFS`, défaut `-14 LUFS`)**, entièrement traduits EN/FR.
- **Validation** : `tests/test_music_loudness.py` (`3/3`), `tests/test_music_player.js` (`374`), `tests/test_i18n.js`, `python3 scripts/test-qml.py lint` **PASS**.

## `0.8.16` (2026-12-29)

### Caméra Insta360 (série Link / Link 2 / Link 2C) — Intégration complète Lots 1 & 2, V4L2/UVC XU, widgets Deck & Stream Deck+
- **Worker Python isolé M06 & persistance profil (`modules/camera/camera_worker.py`, `modules/camera/camera_config.py`, `backend/profiles.py`)** :
  - 100 % stdlib Python : découverte dynamique USB (`0x2e1a` : *Link* `0x4c01`, *Link 2* `0x4c04`, *Link 2C* `0x4c05`), sélection du nœud `VIDEO_CAPTURE` via `VIDIOC_QUERYCAP`, découverte dynamique des contrôles V4L2 et parsing binaire des descripteurs USB `VC_EXTENSION_UNIT` (`bUnitID`, `GUID`, `bmControls`).
  - Double couche sans ouverture de flux vidéo (`O_RDWR` sans `VIDIOC_STREAMON`) : **V4L2 natif** (Pan/Tilt/Zoom, Focus auto/manuel, Exposition auto/manuel/priorité, Gain, Netteté, Anti-scintillement `50/60 Hz`, Contre-jour, Balance des blancs auto/Température K, Luminosité, Contraste, Saturation, + Réinitialiser) et **UVC XU** avec **Read-Modify-Write** sur la structure 52 octets `0x02` (Suivi IA, Cadrage `0x03` avec gestion `ENOBUFS`, Mode Privacy `0x04`, Reconnaissance de gestes `0x05` masque `0x02/0x04/0x08`, Vitesse du Suivi IA `0x09`, Modes *Normal / DeskView / Whiteboard / Overhead*).
  - Arbitrage Tracking ↔ PTZ manuel, maintien en place à la désactivation du Suivi IA (identique au geste ✋), lissage coalescing (`40 ms`), pas Pan/Tilt configurables par profil (`0,75 %` clic / `0,50 %` maintenu par défaut), synchro live `1,5 s` des gestes physiques (✋/☝️/✌️) et des contrôles automatiques (`AF`/`AWB`/`AE`), détection d’occupation vidéo (`VIDIOC_REQBUFS 1→0`), et persistance atomique `profiles/<id>/cameras.json` clonée avec les profils.
- **Service singleton M05 & onglet `Périphériques` (`modules/camera/runtime/CameraService.qml`, `modules/camera/ui/CameraDevicesSection.qml`, `modules/camera/ui/CameraHardwarePanel.qml`, `plugins/devices/DevicesView.qml`)** :
  - Section **`CAMÉRAS`** dans `Périphériques` (aucun onglet ajouté dans `StudioHeader`) : détection auto, badge `Libre / Aperçu direct / Occupée / Hors ligne`, source OBS miroir optionnelle, délai d’auto-libération, pas Pan/Tilt clic/maintenu, contrôles rapides, reconnaissance de gestes (global + 3 sous-switches), carte Image/Exposition/Focus/WB V4L2, gestion des presets nommés (enregistrer, renommer inline, rappeler, mettre à jour, supprimer) et diagnostic V4L2/UVC XU repliable.
- **Widgets natifs Deck (`camera_control`, `camera_image`) & catégorie dédiée `Caméra` (`widgets/CameraControlWidget.qml`, `widgets/CameraImageWidget.qml`, `modules/camera/ui/CameraDirectPreview.qml`, `backend/obs_stream.py`, `core/LayoutCatalog.js`, `studio/StudioCatalog.js`)** :
  - **`Contrôle caméra` (`camera_control`)** : aperçu à la demande fermé par défaut (**Flux direct `QtMultimedia`** chargé paresseusement en `PreserveAspectFit` avec padding `6 px` + auto-libération changement de page/Overview/timeout, **Fallback Miroir OBS** `GetSourceScreenshot` ~5 FPS sans ouvrir `/dev/videoX`, aperçu Studio strictement passif), D-pad Pan/Tilt (tap + appui maintenu fluide), Centrer, Zoom, toggles Suivi IA / Privacy / Mode / Cadrage, onglet Image V4L2, barre Presets 1-tap (`+ Preset` + appui long pour écraser).
  - **`Image & Focus caméra` (`camera_image`)** : barre compacte `AF / AWB / AE / FPS Auto / Réinitialiser`, titre masquable, curseurs V4L2 sur 1 ligne à répartition verticale automatique + sélecteur Anti-scintillement `Off / 50 Hz / 60 Hz`.
- **Actions M07 & Molettes Stream Deck+ (`plugins/camera_actions/plugin.json`, `modules/streamdeck/StreamDeck.js`, `modules/streamdeck/runtime/StreamDeckRuntime.qml`)** :
  - **10 actions M07** (Deck & Stream Deck, catégorie **Caméra**) : Suivi IA ON/OFF, Vitesse Suivi IA (cycle), Cadrage Suivi IA (cycle), Mode Privacy ON/OFF, Reconnaissance de gestes ON/OFF, Rappeler preset, Enregistrer preset, Déplacer PTZ / Centrer, Changer de mode (cycle par défaut), Libérer l’aperçu.
  - **3 actions molette Stream Deck+** (`800×100`) : `camera_pan`, `camera_tilt`, `camera_zoom` (appui = Centrer ou Basculer Suivi IA).
- **Localisation intégrale EN / FR & règle permanente (`i18n/en.js`, `i18n/fr.js`, `AGENTS.md`)** :
  - Traduction complète EN/FR de tous les widgets, actions, options `select`, paramètres, panneaux et diagnostics caméra + correctif de localisation live sur `PluginActionWidget` et `resolveKeyVisual` + ajout de la règle permanente i18n dans `AGENTS.md`.
- **Validation** : `tests/test_camera.py` (`15/15`), `tests/test_camera.js` (`5/5`), `core/plugin_registry.py` (`0` erreur), `tests/test_i18n.js` (`134` widgets), `tests/test_streamdeck.js` (`139`), `tests/test_studio_catalog.js` (`437`), `tst_DevicesView.qml` (`8/8`), `tst_CameraControlWidget.qml` (`3/3`), `tst_CameraImageWidget.qml` (`3/3`), `python3 scripts/test-qml.py lint` **PASS** ; validation matérielle conduite sur **Insta360 Link** avant fusion.

## `0.8.15` (2026-12-29)

### Lecteur de musique (`music_player`) — Refonte complète de l’interface, fonds animés réactifs & bulles d’aide harmonisées
- **Nouvelle vue « Lecture en cours » plein cadre sans bordure (`modules/music/MusicNowPlayingView.qml`, `widgets/MusicPlayerWidget.qml`, `modules/music/MusicWaveformView.qml`)** :
  - Grande jaquette carrée arrondie centrée verticalement à gauche (avec retournement 3D fluide toutes les 30 s et repli note de musique) et **waveform sans cadre pleine hauteur** à droite en arrière-plan (`z: 1`) sous les textes et contrôles.
  - **Mode immersif fade-in / fade-out automatique (4 s)** : tous les éléments annexes (barre d’actions, titre adouci, temps, puce style, guide vertical de lecture) s’effacent en fondu doux après inactivité pour ne laisser que la jaquette et le waveform ; réapparition instantanée au moindre mouvement/tap ou changement de piste.
  - Zone de scrub dédiée autour du guide vertical (`±18 px`), et **3 styles de repère de lecture** configurables dans Studio (*Aiguille centrale fondue*, *Aiguille collée à l’onde*, *Barre complète*).
- **Barre de contrôle flottante déplaçable (`modules/music/MusicTransportBar.qml`, `core/MusicService.qml`, `backend/music_session.py`)** :
  - Barre effet verre compacte avec **sabot de déplacement** (glisser pour repositionner librement, transparence accrue pendant le drag, double-clic pour recentrer) et **sauvegarde asynchrone** dans `music-state.json` (zéro freeze du waveform au relâchement).
- **Moteur de fond d’écran multi-modes & 5 animations réactives (`modules/music/MusicBackdrop.qml`, `modules/music/MusicBackdropQuickMenu.qml`, `studio/StudioMusicPlayerProperties.qml`, `widgets/MusicPlayer.js`)** :
  - Modes **Jaquette floutée (auto avec crossfade GPU `MultiEffect`)**, **Couleur unie**, **Dégradé**, **Image personnelle** (`backend/pick_image.py`) et **Fond animé** (utilisable aussi en fond de secours automatique si aucune jaquette n’est disponible).
  - **5 animations audio-réactives** : *Aurore boréale fluide*, *Nébuleuse réactive*, *Ondes hi-fi (Sonar)*, *Bokeh & particules*, *Plasma doux*, avec 4 palettes, curseur **Réponse dynamique (`0–200 %`)** et curseur **Vitesse (`20–300 %`)** réglables en temps réel dans Studio et via le menu rapide sur le lecteur.
- **Refonte verre de la Bibliothèque & Playlists (`modules/music/MusicPlaylistsSidebar.qml`, `MusicTrackListView.qml`, `MusicGroupsGridView.qml`, `MusicGroupsListView.qml`, `MusicGroupDetailView.qml`, `MusicPlaylistDrawer.qml`)** :
  - Bibliothèque pleine hauteur (masquant la barre flottante) avec **colonne latérale verre des playlists** façon Spotify/Apple Music, **mini-carte « En cours de lecture »** en bas de la colonne latérale, retour automatique à la lecture au lancement d’une piste ou d’un album, barre segmentée **Pistes | Albums | Artistes | Dossiers** et cartes jaquettes en verre translucide.
- **Harmonisation globale des bulles d’aide (`design/EdgeToolTip.qml`, `modules/music/*`, `studio/*`, `modules/streamdeck/StreamDeckPagesEditor.qml`)** :
  - Composant Design System partagé `Design.EdgeToolTip` respectant le zoom global (`win.uiScale` / taille lisible `13–14 px`, marges proportionnelles, compatibilité thèmes sombres + *Arctic Light*), appliqué aux 36 bulles d’aide du lecteur, de Studio et de Stream Deck.
- **Validation** : `python3 scripts/test-qml.py lint` (`0` erreur), `tests/test_music_*.py` (`34 PASS, 1 SKIP` Pillow), `test_music_player.js` (`364`), `test_media.js` (`68`), `test_streamdeck.js` (`139`), `test_studio_catalog.js` (`431`), `test_i18n.js` **PASS**.

## `0.8.14` (2026-12-29)

### Lecteur de musique (`music_player`) — Optimisations de performance, vue Artistes & filtres rapides HD/Genre
- **Optimisations de performance (`backend/music_index.py`, `backend/music_thumbs.py`, `modules/music/MusicIconGlyph.qml`, `core/MusicService.qml`)** :
  - Pool persistant de connexions SQLite en lecture chaude (`cache_size=-16000`, `mmap_size=64 Mo`) dans le worker persistant `music_worker.py`.
  - Cache disque de miniatures de pochettes `320 px` WebP/JPEG via Pillow (`music_thumbs.py`, repli transparent si Pillow absent ou fichier léger).
  - Remplacement du rendu 2D `Canvas` de `MusicIconGlyph.qml` par des `Image` SVG mises en cache (`data:image/svg+xml`) encapsulées dans un `Item`.
  - Cache mémoire des waveforms (64 pistes) et pré-chargement silencieux du waveform de la piste suivante (`prefetchNextWaveform()`).
- **Nouvelle vue « Artistes » & filtres rapides `HD` / `Genre` (`backend/music_index.py`, `backend/music_worker.py`, `widgets/MusicPlayer.js`, `widgets/MusicPlayerWidget.qml`, `modules/music/MusicGenrePicker.qml`, `modules/music/MusicTrackContextMenu.qml`, `i18n/fr.js`, `i18n/en.js`)** :
  - Mode **Artistes** intégré au cycle **Pistes → Albums → Artistes → Dossiers** (regroupement SQLite par `album_artist`/`artist`, compteur d’albums, pagination, rail A–Z, vue détail, icône SVG `"artist"`, action contextuelle *« Voir l’artiste »* et choix Studio).
  - Pilule **HD** (filtrage Lossless / Hi-Res) et pilule **Genre** (sélecteur tactile paresseux `MusicGenrePicker.qml` alimenté par la commande RPC `list-genres`), combinables avec la recherche texte et réinitialisables en un tap.
- **Correctif Studio (`studio/StudioMusicPlayerProperties.qml`)** :
  - Découplage de `_rpcBusy` et `pickerProc.running` pour ne plus ignorer silencieusement l’ajout d’un dossier via *« + Ajouter un dossier… »* (ou le masquage d’un sous-dossier) lorsque le résultat arrive avant la sortie du processus sélecteur.
- **Validation** : `python3 scripts/test-qml.py lint` (`0` erreur), `tests/test_music_*.py` (`34 PASS, 1 SKIP` Pillow), `test_music_player.js` (`319`), `test_media.js` (`68`), `test_i18n.js` **PASS**.

## `0.8.13` (2026-12-29)

### Lecteur de musique (`music_player`) — Architecture modulaire `modules/music/`, worker RPC persistant & synchronisation temps réel
- **Worker Python persistant & découpage backend par domaine** (`backend/music_worker.py`, `backend/music_config.py`, `backend/music_session.py`, `backend/music_playlist_formats.py`, `backend/music_waveform.py`, `backend/music_pickers.py`, `backend/music_library.py`) :
  - Remplacement des `17` sous-processus Python courts (`13` dans `core/MusicService.qml` + `4` dans `studio/StudioMusicPlayerProperties.qml`) par un unique worker JSON-lines persistant (`music_worker.py`) piloté par `modules/music/MusicBackendClient.qml` (corrélation par `id` et filtrage `callLatest(tag)`).
  - Découpage des jobs longs streamés (`scan-index --progress`, `enrich-batch --progress`) dans `modules/music/MusicJobsController.qml` (`core/MusicService.qml` n’a plus aucun `Process` direct : `2 499 → 1 975` lignes).
  - `backend/music_library.py` réduit de `2 721 → 1 727` lignes (−37 %) en conservant toutes ses fonctions publiques comme façade rétrocompatible ; tests dédiés `tests/test_music_worker.py` ajoutés.
- **Découpage complet de l’interface & `Loader` paresseux** (`modules/music/*`, `widgets/MusicPlayerWidget.qml`, `studio/StudioMusicPlayerProperties.qml`) :
  - Extraction de 16 composants dédiés dans `modules/music/` : primitives (`MusicIconGlyph`, `MusicPlayerBtn`, `MusicMediaCtrlBtn`), barre de transport (`MusicTransportBar`), waveform (`MusicWaveformView`), vues listes/albums/détail (`MusicTrackListView`, `MusicGroupsGridView`, `MusicGroupsListView`, `MusicGroupDetailView`, `MusicAzRail`), overlays chargés à la demande via `Loader` (`MusicTrackContextMenu`, `MusicQueuePanel`, `MusicTargetPlaylistPicker`, `MusicPlaylistDrawer`) et section Studio (`StudioMusicEnrichSection`).
  - `widgets/MusicPlayerWidget.qml` réduit de `4 498 → 1 920` lignes (−57 %) et `studio/StudioMusicPlayerProperties.qml` de `1 282 → 886` lignes (−31 %).
- **Aperçu Studio en direct lecture seule & synchronisation temps réel** (`widgets/MusicPlayerWidget.qml`, `studio/StudioMusicPlayerProperties.qml`, `modules/music/*`) :
  - Propagation temps réel des réglages Studio (*Vue par défaut*, *Tri*, *largeur du séparateur*, *panneau playlist*, *style/mode waveform*) sur le Deck et l’aperçu Studio, animation live du waveform et miroir lecture seule des pistes/jaquettes/progression sans déclenchement d’actions.
- **Validation** : `python3 scripts/test-qml.py lint` (`0` erreur), `tests/test_music_*.py` (`31/31`), `test_music_player.js` (`308`), `test_media.js` (`68`), `test_i18n.js` **PASS**.

## `0.8.12` (2026-12-29)

### Studio — Barre du haut refondue, cartes d'aperçu unifiées, grille en pointillés & barre d'actions harmonisée
- **Refonte complète de la barre du haut (`studio/StudioHeader.qml`)** :
  - Icône du programme (`assets/tray.svg`) + libellé **EdgeDeck Studio** à gauche suivi du sélecteur de profils, anciens onglets transformés en **boutons centrés** (sans fond au repos, apparition du fond/bordure en fondu au survol), statut **Sauvegardé** + **Masquer dans le tray** à droite, et hauteur/rayon/police harmonisés (`controlHeight × uiScale`) sur tous les contrôles.
- **En-tête et aperçu unifiés en un seul cadre & espacements agrandis** (`studio/StudioCanvasCatalog.qml`, `modules/streamdeck/StreamDeckPagesEditor.qml`, `studio/StudioPages.qml`) :
  - L'en-tête (titre de page + outils) et la zone d'aperçu (sur fond sombre `colors.bg`) sont regroupés dans une seule carte `StudioSection` en parité Deck/Stream Deck (symétrique avec la *Bibliothèque de widgets*).
  - Espacement uniforme de `12 px` entre toutes les sections principales (*Pages* | *Aperçu/Widgets* | *Inspecteur*) et suppression du trait indicateur entre Aperçu et Widgets côté Deck.
- **Grille Deck en pointillés activable/désactivable & padding augmenté** (`studio/StudioCanvasCatalog.qml`, `studio/StudioPreferences.qml`, `studio/StudioWindow.qml`, `i18n/fr.js`, `i18n/en.js`) :
  - Grille en pointillés fins (`1 px`, espacement `5 px`) avec points de sommets légèrement plus lumineux, marge de `20 px` détachant l'écran Deck de son conteneur, et bouton d'icône grille activable/désactivable (visibilité seule, persistée par profil) sans modifier la logique d'aimant/pas.
- **Groupe Copier / Coller / Transférer déplacé dans la barre d'aperçu** (`studio/StudioCanvasCatalog.qml`, `studio/StudioWidgetProperties.qml`, `modules/streamdeck/StreamDeckPagesEditor.qml`) :
  - Les boutons *Copier*, *Coller* et *Copier / déplacer vers un autre profil* sont regroupés dans leur propre groupe de la barre d'icônes d'aperçu (Deck & Stream Deck) et retirés des inspecteurs.

## `0.8.11` (2026-12-29)

### Studio — Mise en avant au survol, réorganisation du bandeau périphériques & verbosité `launch.sh`
- **Mise en avant douce au survol sur les aperçus Deck et Stream Deck** (`studio/StudioCanvasCatalog.qml`, `modules/streamdeck/StreamDeckPagesEditor.qml`) :
  - Bordure d’accent atténuée (`1.5 px`) + léger voile lumineux en fondu (`110 ms`) au passage de la souris sur les widgets du canevas Deck, les touches LCD Stream Deck, les zones de bande tactile et les molettes rotatives Stream Deck+ (hors drag/redimensionnement, compatible thèmes sombres et *Arctic Light*).
- **Drag & drop animé sur le bandeau haut des périphériques** (`studio/StudioDeviceBar.qml`, `studio/StudioPages.qml`, `studio/StudioPreferences.qml`, `studio/StudioWindow.qml`, `tests/qml/tst_StreamDeckView.qml`) :
  - Réorganisation libre des périphériques par glisser-déposer horizontal avec **scale-in animé (`1.0 → 0.90 → 1.0`, `OutBack`)**, légère désaturation (`-0.28`), emplacement d’origine grisé, glissement fluide des autres cartes autour de l’emplacement cible, auto-défilement horizontal et persistance par profil (`deviceBarOrderJson` dans `studio.ini`).
- **Paramètre de verbosité des logs dans `launch.sh`** (`launch.sh`) :
  - Niveau par défaut abaissé à `error` (erreurs critiques uniquement) ; options `-l|--log-level <quiet|error|warn|info|debug>`, `-q|--quiet`, `-v|--verbose`, `-vv|--debug`, `-h|--help` et variable `EDGE_LOG_LEVEL`.

## `0.8.10` (2026-12-29)

### Deck & Stream Deck — Sous-catégories visuelles dans la catégorie OBS
- **Regroupement visuel en 5 sous-catégories OBS sans ajout de bouton dans la barre des catégories** (`studio/StudioCatalog.js`, `studio/StudioCanvasCatalog.qml`, `modules/streamdeck/StreamDeck.js`, `modules/streamdeck/StreamDeckPagesEditor.qml`, `i18n/fr.js`, `i18n/en.js`) :
  - En sélectionnant **OBS** (Grille ou Liste, côté Deck comme côté Stream Deck), les widgets sont affichés en 5 sous-sections empilées avec icône, titre discret, compteur et ligne de séparation : **Scènes & Mode Studio**, **Sources & Filtres**, **Direct, Capture & Replay**, **Audio & Média**, **Configuration & Outils**.
  - En vue **Tout**, la section OBS reste un bloc unique trié dans ce même ordre logique.
- **i18n & QA** : `2 597` clés `en`/`fr` en parité stricte ; `test_studio_catalog.js` (`431`), `test_streamdeck.js` (`139`), `test_i18n.js`, `tst_StreamDeckView.qml` (`10/10`) et `qmllint` **PASS**.

## `0.8.9` (2026-12-29)

### Stream Deck — Respect de la confirmation de suppression globale
- **Confirmation avant suppression sur les pages et touches Stream Deck** (`core/DeletionDialog.qml`, `studio/StudioWindow.qml`, `studio/StudioPages.qml`, `modules/streamdeck/StreamDeckPagesEditor.qml`, `tests/qml/tst_StreamDeckView.qml`) :
  - La suppression d’une page Stream Deck (en-tête ou barre rapide au survol) et la suppression d’une ou plusieurs touches (bouton *Supprimer*, clic droit ou touche `Suppr`) passent désormais par la boîte de confirmation globale (`store.globalSettings.confirmDeletion` et option *Ne plus demander*), en parité complète avec les écrans Deck.

## `0.8.8` (2026-12-29)

### Studio — Zoom global sur toutes les boîtes de dialogue & fenêtre visuel agrandie
- **Fenêtre d’import de visuel périphérique agrandie** (`studio/StudioDeviceArtworkDialog.qml`, `studio/StudioPages.qml`) : taille de base portée à `860×640` (multipliée par `win.uiScale`), grille 3 grandes cartes par ligne (`168 px` de haut, padding `8 px`), polices et champs agrandis (`13–17 px`, `36–38 px`).
- **Respect du zoom global `win.uiScale` sur toutes les boîtes de dialogue** (`studio/StudioPageIconDialog.qml`, `studio/StudioWindow.qml`, `studio/GlobalSettings.qml`, `studio/AccountSettings.qml`) : sélecteur d’icône de page, fenêtres de confirmation de réinitialisation et déconnexion Twitch suivent désormais le zoom de l’interface.

## `0.8.7` (2026-12-29)

### Studio — Bandeau visuel des périphériques (façon iCUE), ratio réel des écrans & visuels en ligne détourés
- **Bandeau horizontal visuel dans `Pages et widgets`** (`studio/StudioDeviceBar.qml`, `studio/StudioPages.qml`, `studio/StudioPageList.qml`, `modules/streamdeck/StreamDeckPagesEditor.qml`, `shell.qml`) :
  - Sélecteur unifié en cartes illustrées (`84×56 px` avec marge intérieure `6 px`, pastille d’état USB/Actif/Virtuel/Hors ligne, repliable en barre fine `36 px`), remplaçant l’ancien bloc texte `ÉCRANS DECK` de la colonne gauche (désormais dédiée à `PAGES`).
  - **Rendus produit réalistes par défaut** pour les 5 modèles Stream Deck (`studio/icons/devices/streamdeck-{xl,plus,mk2,mini,neo}.jpg`).
  - **Ratio hauteur/largeur réel** des écrans Deck d’après leur résolution (`pixelWidth × pixelHeight` exposés par `shell.qml` : barre tactile `2560×720`, 16:9, portrait vertical).
- **Recherche internet, téléchargement & détourage automatique des visuels** (`backend/device_artwork.py`, `studio/StudioDeviceArtworkDialog.qml`, `modules/streamdeck/runtime/StreamDeckRuntime.qml`) :
  - Fenêtre dédiée (clic droit ou bouton crayon au survol d’une carte) : recherche en ligne opt-in hybride (Web + Wikimedia + Openverse), URL directe, fichier local et réinitialisation.
  - **Suppression automatique du fond uni** (flood-fill depuis les bords + adoucissement des contours + auto-recadrage avec marge `6 %` via `Pillow`, activée par défaut via switch et sans perte des détails internes), noms de fichiers horodatés pour rechargement immédiat dans Qt Quick.
- **Documentation & QA** : `docs/INSTALLATION.md` mis à jour (`python-pillow`, `wtype`/`xdotool`, Stream Deck+) ; **`2 592` clés** `en`/`fr` en parité stricte ; `test_streamdeck.js` (`135`), `test_streamdeck.py` (`9/9`), `tst_StreamDeckView.qml` (`9/9`), `qmllint` **PASS**.

## `0.8.6` (2026-12-29)

### Deck & Stream Deck — Unification Widgets, inspecteurs identiques, i18n intégral & Macros partagées
- **Simplification & vocabulaire unifié « Widgets »** (`modules/streamdeck/StreamDeck.js`, `StreamDeckPagesEditor.qml`, `core/LayoutCatalog.js`, `plugins/obs_actions/plugin.json`, `core/plugin_registry.py`) :
  - Suppression des mentions techniques « Plugin » et des préfixes redondants (`OBS · `, `Système · `, `Deck · `, `Stream Deck · `) ; noms courts et catégories alignés entre Deck et Stream Deck (`OBS`, `Audio`, `Multimédia`, `Utilitaires`), badge `×N` uniquement si présent sur la page.
  - Inspecteur Stream Deck simplifié avec carte d’identité (`sdInspectorActionCard`), suppression de `sdActionCombo` et masquage automatique du fold *Paramètres* lorsqu’un widget n’en a aucun.
  - Suppression des 4 doublons OBS côté Deck (`source_show`, `source_hide`, `filter_enable`, `filter_disable` ciblés `["streamdeck"]`) et support du champ optionnel `description` dans `core/plugin_registry.py`.
- **Correctifs OBS & parité fonctionnelle Deck** (`StreamDeckRuntime.qml`, `StudioCanvasCatalog.qml`, `StudioPages.qml`, `StudioWidgetProperties.qml`, `StudioPluginActionProperties.qml`, `PluginAction.js`, `PluginActionWidget.qml`) :
  - Correction de `obsMacros()` (`w.label` + `ObsMacro.effective` + nom de page + rafraîchissement sur `store.revision`) et de `obsAllSources()` pour la liste des sources sur les filtres OBS sans `sceneName`.
  - Exposition des actions partagées sur le Deck (`Audio Mute`, `Navigation Deck`, `Profil`, `Veille écran`, `Minuterie`, 6 actions `Système`, `Macro`, `Macro bascule`) avec `slotKey` indépendant par widget (`widget:<wid>`).
  - Parité complète du rendu et de l’inspecteur **Apparence** sur les widgets bouton du Deck (retrait barre supérieure, fonds complets & images inactif/actif, icônes inactif/actif + picker natif `pickImageWithCallback`, « Masquer le titre »).
- **Macros unifiées par profil** (`core/MacroRegistry.js`, `studio/StudioMacroEditor.qml`, `streamdeck_config.py`, `StreamDeckRuntime.qml`) :
  - Registre partagé `profiles/<id>/macros.json` (`load-macros` / `save-macros` atomiques) avec protection anti-récursion, étapes multi-actions paramétrables + `Pause` + `Aller-retour source OBS`.
  - Éditeur unique `StudioMacroEditor` partagé Deck/Stream Deck (`+ Action`, `+ Pause`, résumé & durée totale, étapes numérotées, presets `0,5 s / 1 s / 2 s / 5 s`), suivi live d’exécution (`STOP` + chrono) et annulation au 2e clic.
  - Masquage des anciens doublons (`obs_macro`, `sd_multi_action`, `sd_multi_switch`) des bibliothèques de création (rétrocompatibilité préservée).
- **i18n intégral & QA** : traduction EN/FR complète des actions plugins, descriptions, paramètres, icônes et libellés runtime (**`2 570` clés** en parité stricte) ; `test_streamdeck.js` (`135`), `test_plugin_registry.py` + `test_plugin_commands.py` + `test_streamdeck.py` (`27/27`), `tst_StreamDeckView.qml` (`8/8`), `qmllint` **PASS**.

## `0.8.5` (2026-12-29)

### Stream Deck & Studio — Clic librairie non destructif, toast en surimpression & grilles/listes harmonisées
- **Protection anti-écrasement au clic dans la librairie Stream Deck** (`modules/streamdeck/StreamDeckPagesEditor.qml`, `tests/qml/tst_StreamDeckView.qml`) :
  - Un clic sur une action de la librairie n’écrase plus une touche déjà configurée : il place automatiquement l’action sur la **première touche libre** de la page (ou uniquement sur les touches vides d’une multi-sélection) ; le remplacement volontaire reste disponible par **drag & drop** ou via l’inspecteur.
  - **Toast discret centré en surimpression** sur l’aperçu du Stream Deck (fade in `160 ms` / fade out `280 ms`, timeout auto, texte blanc `14 px` DemiBold sur fond opaque contrasté) lorsqu’une action est redirigée vers une touche libre ou que la page est pleine.
- **Librairies Widgets & Actions : modes Grille & Liste harmonisés** (`studio/StudioCanvasCatalog.qml`, `modules/streamdeck/StreamDeckPagesEditor.qml`) :
  - **Mode Grille** : taille fixe standard **`168 × 86 px`** sans étirement (même dans une section de 1–2 éléments).
  - **Mode Liste** : colonnes adaptatives par pas de **`240 px`** avec largeur de colonne uniforme alignée entre toutes les sections.
- **i18n** : **`2 430` clés** `en`/`fr` en parité stricte.

## `0.8.4` (2026-12-29)

### Stream Deck — Nouveau design des touches, images inactif/actif & drag & drop fluide
- **Design complet des touches sans barre supérieure** (`modules/streamdeck/StreamDeck.js`, `streamdeck_config.py`, `streamdeck_worker.py`, `StreamDeckPagesEditor.qml`, `runtime/StreamDeckRuntime.qml`, `studio/StudioPages.qml`, `backend/pick_image.py`) :
  - Suppression de la barre d’accent supérieure dans Studio et sur le matériel physique.
  - **Couleurs de fond complètes** (`bgColor` inactif & `activeColor` actif) remplissant 100 % du bouton pour toutes les actions, avec pastilles + saisie `#RRGGBB` + contraste automatique du texte et des icônes SVG.
  - **Images de fond & icônes inactif/actif** (`bgImagePath`, `activeBgImagePath`, `activeIconPath`) via sélecteur natif étendu (`.png`, `.jpg`, `.jpeg`, `.webp`, `.svg`) : icône par défaut masquée automatiquement lorsqu’une image de fond est définie, préservation des couleurs d’origine des images raster, bandeau sombre dégradé pour la lisibilité du titre.
  - **Bouton icône simple « Masquer le titre »** (`hideLabel`) dans l’inspecteur.
- **Drag & drop sans saut** (`StreamDeckPagesEditor.qml`) : suppression du saut initial depuis la position précédente (`dragGhost`) et conservation du point de saisie exact sur les touches de la grille.
- **Tests & i18n** : `tests/test_streamdeck.js` (`99` assertions), `tests/test_streamdeck.py` (`7/7`), `tst_StreamDeckView.qml` (`6/6`), **`2 427` clés** `en`/`fr` en parité stricte.

## `0.8.3` (2026-12-29)

### Stream Deck — Touches & zones tactiles non configurées en noir pur
- **Rendu matériel noir pur (`#000000`)** (`modules/streamdeck/streamdeck_worker.py`, `tests/test_streamdeck.py`) :
  - Les touches non configurées (`actionType: "none"`, sans libellé, badge, icône ni couleur de fond personnalisée) envoient `set_key_image(key, None)` au matériel physique pour afficher du noir pur `#000000` au lieu du fond bleu-gris `#121520` (tout en conservant la grille lisible dans l’aperçu Studio).
  - La bande tactile `800×100` du **Stream Deck+** utilise un fond noir pur `(0, 0, 0)` et ne peint les zones et séparateurs qu’entre molettes configurées.

## `0.8.2` (2026-12-29)

### Stream Deck+ (support complet) & Veille multi-appareils
- **Support complet Elgato Stream Deck+** (`modules/streamdeck/StreamDeck.js`, `streamdeck_config.py`, `streamdeck_worker.py`, `runtime/StreamDeckRuntime.qml`, `StreamDeckPagesEditor.qml`, `studio/StudioPages.qml`, `tests/test_streamdeck.js`, `tests/test_streamdeck.py`) :
  - Ajout du modèle **`plus`** (`4×2` touches LCD `120×120`, **4 molettes rotatives** avec appui, **bande tactile LCD `800×100`** 4 zones avec rendu Pillow JPEG + cache SHA-1).
  - Gestion matérielle HID complète (`set_dial_callback` rotation/appui, `set_touchscreen_callback` tap/appui long/glissement gauche-droite, `set_touchstrip`) et support `MockDeck` E2E.
  - **6 actions de molette** : Volume audio PipeWire (`audio_volume`), Volume source OBS (`obs_input_volume`), Luminosité Stream Deck (`sd_brightness`), Pages Stream Deck (`sd_page_step`), Pages EdgeDeck (`deck_page_step`) et Volume / piste musique (`music_volume_track`).
  - Aperçu Studio du boîtier Stream Deck+ (bande tactile 4 zones en direct + 4 molettes interactives à la souris) et **inspecteur dédié de molette** (`−` / `Appui` / `+`, paramètres, apparence).
- **Veille globale tous les Stream Deck & réveil groupé** (`sd_sleep`) :
  - Nouveau switch **`Éteindre tous les Stream Deck`** (`params.allDevices`) : met en veille l’ensemble des Stream Deck connectés (`set_brightness: 0` + `clear`) et active un **réveil groupé** (tout appui sur une touche, molette ou bande tactile d’un Stream Deck réveille simultanément tous les appareils en veille sans déclencher l’action sous-jacente).
- **Documentation & i18n** :
  - Archivage `docs/history/v0.8.1/`, compaction de `DEV_STATE.md`, `CHANGELOG.md` et `docs/ROADMAP.md`, mise à jour de `docs/STREAM_DECK.md` et `modules/streamdeck/MODULE_CONTEXT.md`.
  - **`2 412` clés** `en`/`fr` en parité stricte (`tests/test_i18n.js` **PASS**).

## `0.8.1` (2026-12-28)

### Stream Deck — Parité animations drag & drop, 20 actions standard & 16 actions OBS WS v5
- **Animations drag & drop colonne `Pages` Stream Deck** (`StreamDeckPagesEditor.qml`) : parité exacte avec le Deck (`scale: 1.0 → 0.94`, `OutBack`, `opacity → 0.55`, dépose avec rebond, fantôme complet, carte d'origine sur fond foncé nuancé, annulation propre).
- **20 actions standard Stream Deck & Système** (`StreamDeck.js`, `streamdeck_config.py`, `streamdeck_sysaction.py`, `StreamDeckRuntime.qml`, `StreamDeckPagesEditor.qml`) :
  - **14 `sd_*`** : Accueil, Retour, Dossier (Retour auto), Indicateur de page, Profil, Luminosité `+`/`−`/palier-cycle, Veille LCD, Multi-action, Multi-action bascule A/B, Minuterie live, Horloge/Date live, Séparateur.
  - **6 `sys_*`** (M06 `streamdeck_sysaction.py`) : Raccourci, Bascule raccourci, Texte, Ouvrir app/fichier, URL, Commande/script.
- **16 actions OBS Studio WebSocket v5 & UX unifiée « 1 widget = 1 action »** (`backend/obs_stream.py`, `core/DashboardCollectors.qml`, `shell.qml`, `core/plugin_registry.py`, `plugins/obs_actions/plugin.json`, `widgets/PluginAction.js`, `widgets/WidgetHost.qml`, `core/DeckCanvas.qml`, `studio/StudioCanvasCatalog.qml`, `StudioWidgetProperties.qml`, `StudioPluginActionProperties.qml`) :
  - `21` actions OBS ciblant `streamdeck` et `deck`, regroupées sous `OBS Studio` côté Stream Deck et exposées directement dans la catégorie `OBS` du Deck (`×N` + inspecteur dédié) ; correctifs `PluginAction.js` (`rules`) et `DeckCanvas`/`WidgetHost` (`store`).
- **Localisation** : `2 397` clés `en`/`fr` en parité stricte.

## `0.8.0` (2026-12-28)

### Intégration Elgato Stream Deck (Lot 1 MVP) & Socle plugins M07
- **Worker HID + Pillow M06** (`modules/streamdeck/`) : modèles Mini `3×2`, Original/MK.2 `5×3`, XL `8×4`, Neo `4×2` + boîtiers virtuels, venv Arch auto-détecté (`~/.local/share/edge-deck-studio/streamdeck-venv`), persistance `profiles/<id>/streamdecks.json`, bus M05 partagé (OBS, PipeWire, MusicService, navigation), Undo/Redo atomique en lot.
- **Socle plugins M07 (`actions[]`) & widget Deck `plugin_action` (`132` kinds)** : `core/plugin_registry.py`, `plugins/obs_actions/`, découverte opt-in utilisateur (`EDGE_USER_PLUGINS=1`), `widgets/PluginAction*`.
- **UX Studio unifiée** : matériel dans `Périphériques`, édition dans `Pages et widgets` en parité Deck (`StudioDragGrip.qml`, `PageReorder.js`), `docs/STREAM_DECK.md`, section Arch/udev dans `docs/INSTALLATION.md`, `2 332` clés `en`/`fr`.

---
*Pour les versions antérieures (`0.7.6` → `0.6.10`), consulter [docs/history/v0.8.1/CHANGELOG.md](docs/history/v0.8.1/CHANGELOG.md).*

# Changelog — EdgeDeck Studio

## Widget Lecteur de musique local, playlists standard, tiroir et waveforms modernes (2026-12-26)

- Nouveau widget natif **`music_player` (« Lecteur de musique »)** dans la catégorie `Multimédia` (`32×12`, min `14×6`, `core/{LayoutCatalog,LayoutOptions,Layout}.js`, `core/DashboardStore.qml`, `modules/audio/AudioRouting.js`, `shell.qml`, `widgets/{WidgetHost,MusicPlayerWidget,MusicPlayerEngine}.qml`, `widgets/MusicPlayer.js`, `backend/music_library.py`, `studio/{StudioMusicPlayerProperties,StudioCanvasCatalog,StudioWidgetProperties}.qml`, `studio/StudioCatalog.js`) :
  - **Lecture multi-formats (lossy & lossless)** via `QtMultimedia` isolé (`MusicPlayerEngine.qml`) avec routage de sortie audio individuel (`audioDeviceId` + `StudioAudioRoute`, réouverture propre au changement de sortie), continuité hors page configurable, saut automatique des fichiers vides/corrompus et jaquettes de répertoire (`.jpg`, `.jpeg`, `.png`, `.webp`, `.bmp`, `.gif`, `.avif`, `.tiff`, `.jfif`, `.jxl`, `.heic`, `.svg`, `.ico`…).
  - **Playlists standard & ergonomie Deck** : support `.m3u`, `.m3u8`, `.pls`, `.xspf`, colonne playlist bord à bord sans arrondi (+10 %), tiroir haut→bas calqué sur Twitch (`ownsPlaylistEdge`) regroupant toute la gestion des playlists (création `.m3u8`, import, ajout de pistes intégré sans fenêtre externe, suppression confirmée), drag & drop des pistes avec ordre sauvegardé par playlist (`.m3u8` / `playlist-orders.json`), séparateur de colonnes Twitch ajustable (`splitRatio`), et **synchronisation temps réel Deck ↔ Studio** (`musicLibraryRevision`).
  - **Waveforms modernes & contrôles épurés** : 7 styles distincts (`capsule`, `soundwave`, `aurora`, `spectrum`, `bars`, `mirror`, `line`) actifs dans les 3 modes (`track`, `live`, `both`), scrub tactile/souris, extraction WAV native + FFmpeg avec cache disque, barre transport + volume unifiée, jeu d’icônes vectorielles minimalistes `IconGlyph` et aperçu Studio strictement passif. Clôture et fusion dans `main` sur accord explicite du mainteneur ; VERSION `0.6.10` conservée.

## Jauges de son indexées sur le réglage de volume (2026-12-25)

- Vumètres et Waveform (`core/Audio.js`, `widgets/AudioMixer.qml`, `modules/audio/waveform/AudioWaveformWidget.qml`, `studio/StudioAudioPreview.qml`, `tests/test_audio_peak_meter.js`) : ajout de `scalePeaks(values, volume)` et d’un 7e paramètre optionnel `volume` (borné `[0, 1]`, 100 % rétrocompatible) sur `AudioLogic.peakValues(...)` afin que le niveau affiché par toutes les jauges de son (mixeur Deck, tiroir supérieur, Waveform audio et aperçu Studio) suive en temps réel le réglage de volume de chaque piste (`fader.level` / `node.audio.volume` / `strip.fraction`). Clôture et fusion dans `main` sur accord explicite du mainteneur ; VERSION `0.6.10` conservée.

## Catalogue de widgets Studio (Option A + C), scrollbars fines auto-masquées, zoom en barre d’état et icône tray (2026-12-25)

- Catalogue de widgets (`studio/StudioCatalog.js`, `studio/StudioCanvasCatalog.qml`, `studio/StudioPreferences.qml`, `studio/StudioWindow.qml`) : remplacement du menu déroulant linéaire par un **rail de catégories en 2 blocs** (`Création & Deck` en tête puis `Monitoring` avec fusion visuelle `Synthèse` de `Système` + `Monitoring`, sans modifier `core/LayoutCatalog.js`), rétractable en rail icônes `48 px` (`catalogRailCollapsed`), recherche multi-termes insensible aux accents avec compteurs dynamiques, cartes enrichies (`52 px` : pastille icône, sous-titre contextuel style/unité, badge gabarit/présence `×N` ou `Actif`) + bascule **liste dense** (`34 px`, `catalogCompactMode`), **`SplitView` vertical redimensionnable** (`catalogCanvasRatio`) avec repli du catalogue en bandeau `38 px` (`catalogCollapsed`) et cadre aperçu `64:18` uniforme à **`8 px`** sur les 4 côtés.
- Barres de défilement fines et discrètes (`studio/{StudioPages,StudioPageList,StudioCanvasCatalog,StudioWidgetProperties,DrawerSettings}.qml`, `plugins/devices/DevicesView.qml`) : barres fines `4–5 px` ancrées dans une gouttière réservée sans chevauchement (largeurs de colonnes légèrement ajustées), **fade-in rapide (`110 ms`)** au défilement/survol et **fade-out doux (`240 ms`)** après `450 ms` d’inactivité, intensité adoucie (`muted` `0.30` / survol `0.50` / drag `accent` `0.68`) dans le thème actif.
- En-tête et barre d’état Studio (`studio/StudioHeader.qml`, `studio/StudioWindow.qml`, `studio/icons/actions/minimize-tray.svg`) : déplacement du facteur de zoom (`Zoom <N> %`, `statusZoomState`) dans la barre d’état inférieure (visible sur tous les onglets) et remplacement du bouton texte « Masquer dans la tray » par une icône dédiée `30×30` (`hideToTrayButton`) avec infobulle habillée. Clôture et fusion dans `main` sur accord explicite du mainteneur ; VERSION `0.6.10` conservée.

## Multi-comptes Twitch, favoris affiliés par compte, export JSON et barre d’état Studio (2026-12-25)

- Multi-comptes Twitch & favoris affiliés (`backend/{chat_auth,twitch_account,twitch_transport,favorites,native_favorites,followed_channels,favorite_profiles,chat,chat_send,collector}.py`, `core/TwitchAccount.qml`, `modules/twitch/{TwitchFavoritesState,TwitchFavoritesService,TwitchChatController,ChatComposer,TwitchSettings}.qml`, `shell.qml`, `widgets/{WidgetHost,TwitchFavoritesWidget}.qml`, `pages/FavoritesPage.qml`) : gestion de plusieurs comptes Twitch (`twitch-accounts.json` `chmod 600`, reprise non destructive de `chat-token.json`), favoris stockés par compte (`favorites-<user_id>.json`, copie non destructive de `favorites.json` pour le compte historique uniquement), import des suivis, chat, envoi et collecte Helix `by_channel` isolés par compte.
- Sélection du compte Twitch par widget (`core/{LayoutOptions,Layout,LayoutValidation}.js`, `core/DashboardStore.qml`, `studio/{StudioTwitchAccountProperties,StudioWidgetProperties,StudioCanvasCatalog}.qml`) : nouveau rôle schéma 1 facultatif `twitchAccountId` exposé dans l’inspecteur pour les 9 widgets Twitch (`favorites`, `twitch_favorites`, `twitch`, `chat`, `viewers`, `peak`, `average`, `duration`, `streamtitle`), avec sélection automatique par défaut lorsqu’un seul compte est configuré.
- Studio Comptes, export JSON et barre d’état (`studio/{AccountSettings,StudioWindow,StudioPages,StudioPageList,StudioFavoriteProperties,StudioPropertyInput,GlobalSettings,DrawerSettings}.qml`, `core/UndoHistory.js`, `backend/export_dashboard.py`) : gestion des favoris déplacée par compte dans `Studio → Comptes → Twitch`, retrait du bandeau « Pages et widgets » et des boutons « Enregistrer » redondants (auto-sauvegarde conservée), ajout du bouton **« Exporter la configuration »** dans `Réglages globaux` (sélecteur natif, écriture atomique sans secrets), et barre d’état visuelle séparée en bas de Studio affichant résolution (`2560 × 720`), grille, aimant/placement libre, repli auto et statut d’enregistrement temps réel (`À enregistrer`, `Enregistrement…`, `Enregistré`). Clôture et fusion dans `main` sur accord explicite du mainteneur ; VERSION `0.6.10` conservée.

## Inspecteur Studio : sections pilule + guide vertical, barre d’icônes unifiée et focus clavier (2026-12-25)

- Sections de l’inspecteur (`studio/StudioFold.qml`) : refonte visuelle (Option B) avec en-tête pilule (`StudioPalette.controlFill`, titre majuscules compactes, liseré vertical d’accent `3 px` à gauche quand ouvert, chevron pivotant à `90°`) et corps indenté longé par un guide vertical continu `2 px` (`foldVerticalGuide`).
- Barre d’icônes unifiée en haut de l’inspecteur (`studio/StudioWidgetProperties.qml`, `studio/StudioPreferences.qml`, `studio/StudioWindow.qml`, `studio/icons/actions/{copy,paste,expand-all,collapse-all,accordion}.svg`) : remplacement des anciens boutons texte Copier/Coller et Supprimer par une barre d’icônes cohérente (**Copier**, **Coller**, **Tout déplier**, **Tout replier**, **Repli automatique** en mode accordéon persisté `inspectorAutoCollapse` dans `studio.ini`, et **Supprimer** destructif en fin de barre gérant sélection simple et multiple).
- Focus clavier (`studio/StudioCanvasCatalog.qml`, `studio/StudioWindow.qml`) : restauration automatique du focus sur `StudioSelectionFocus` après ajout d’un widget depuis le catalogue (`addCatalogWidget`), copie ou collage afin que `Suppr`, flèches et raccourcis agissent immédiatement. Clôture et fusion dans `main` sur accord explicite du mainteneur ; VERSION `0.6.10` conservée.

## Drag des pages sans recouvrement, jauge semi-circulaire, simulation Deck et couleurs 3 zones (2026-12-25)

- Colonne Pages Studio (`studio/PageReorder.js`, `studio/StudioPageList.qml`) : l’emplacement source ombré (`pageOriginShadow`) reste vide pendant toute la durée du glisser-déposer (les boutons voisins sautent cet emplacement au lieu de le remplir), le marqueur vertical clignotant `pageOriginMarker` est supprimé et l’ombre source disparaît nettement dès la fin du drag.
- Jauge semi-circulaire (`widgets/MonitorWidget.qml`) : correction du calcul de rayon et de marges haut/bas pour que le sommet de l’arc et le pivot ne soient plus tronqués.
- Simulation en direct sur le Deck (`core/DashboardStore.qml`, `shell.qml`, `widgets/WidgetHost.qml`, `studio/MonitorProperties.qml`, `studio/StudioCanvasCatalog.qml`, `studio/StudioWindow.qml`) : la simulation Studio (`monitorSimulationPreview`, strictement éphémère en mémoire, jamais sérialisée) s’affiche aussi directement sur le widget du Deck et sur l’aperçu canvas, puis reprend les mesures réelles dès l’arrêt ou la fermeture.
- Transitions de couleurs sur 3 zones (`core/MonitorZones.js`, `core/LayoutOptions.js`, `shell.qml`, `widgets/MonitorWidget.qml`, `studio/MonitorProperties.qml`) : dégradé progressif sur 3 zones (**0–70 %**, **70–90 %**, **90–100 %**) pour les styles Anneau (`ring`), Jauge semi-circulaire (`gauge`), Barre (`bar`) et Courbe (`line`/`area`), avec configuration des 3 couleurs (`monitorColor`, `monitorWarnColor`, `monitorCriticalColor`, schéma 1 rétrocompatible) dans l’inspecteur Studio. Clôture et fusion dans `main` sur accord explicite du mainteneur ; VERSION `0.6.10` conservée.

## v0.6.10 — Widgets OBS filtres/objets, cadre de regroupement et alignement vertical du texte (2026-12-24)

- Widgets OBS filtres et déclinaisons d’objets (`backend/obs_stream.py`, `core/LayoutCatalog.js`, `core/DashboardCollectors.qml`, `widgets/ObsSourceWidget.qml`, `widgets/ObsFilterWidget.qml`, `studio/StudioObsSourceProperties.qml`, `studio/StudioObsFilterProperties.qml`) : découverte des sources filtrables (`GetInputList` + scènes/objets) et filtres (`GetSourceFilterList`, `source_filters`) et commandes `SetSourceFilterEnabled` (`set_source_filter` / `toggle_source_filter`) sur la connexion OBS WebSocket v5 persistante unique ; ajout des 5 nouveaux widgets OBS (`obs_source_show`, `obs_source_hide`, `obs_filter_show`, `obs_filter_hide`, `obs_filter_toggle`, 8 widgets OBS au total, `obs_source` conservé 100 % rétrocompatible), icônes `filter.svg` / `filter-off.svg` et inspecteurs Studio habillés `StudioComboBox`.
- Cadre de regroupement (`group_frame`, catégorie `Utilitaires`, `24×12`, min `6×4`, couche arrière-plan bicouche `backdrop: true` dans `core/LayoutGeometry.js`, `core/CanvasDrag.js`, `core/DashboardStore.qml`, `widgets/GroupFrame.js`, `widgets/GroupFrameWidget.qml`, `studio/StudioGroupFrameProperties.qml`, `shell.qml`) : permet la superposition libre des widgets normaux sans collision ni poussée parasite, priorité de sélection et z-order au premier plan, personnalisation couleur/opacité de fond, bordure et texte via M04.
- Inspecteur Studio et typographie (`core/LayoutOptions.js`, `core/LayoutValidation.js`, `studio/StudioWidgetProperties.qml`, `studio/StudioObsAppearance.qml`, `studio/icons/actions/align-{top,middle,bottom}.svg`, `widgets/{ObsSceneWidget,ObsSourceWidget,ObsFilterWidget,ObsMacroWidget,MetricWidget,WidgetHost}.qml`) : alignement vertical du texte (`titleVAlign` : `top` / `center` / `bottom`, rétrocompatible schéma 1) par 3 icônes au-dessus du champ « Titre / texte personnalisé » et remontée du switch « Afficher le titre » (`widgetShowTitleSwitch`) dans `Général` (retrait du doublon dans `StudioObsAppearance`).
- Correctifs QtTest composants (`studio/StudioSelectionFocus.qml`, `studio/StudioPageList.qml`, `tests/qml/tst_StudioPageCreation.qml`) : gardes défensives sur `StudioSelectionFocus` et accès `hoverDelayTimer`.
- Passage de `VERSION` de `0.6.9` à `0.6.10` sur accord explicite du mainteneur après fusion de `feature/obs-filters-sources` (regroupant les évolutions fusionnées dans `main` depuis `0.6.9` : Devices PR #19, Twitch, catalogue Streaming, suite OBS, Studio « Pages et widgets » et clipping arrondi/capsule). Validation isolée `./scripts/test.sh` SKIP (77 : 220 Python, Bash, AST/JSON/204 SVG PASS ; JS SKIP `node` absent) ; aucun journal JS/Qt/runtime de machine cible communiqué à cette livraison, la qualification `0.7.0` reste distincte.

## Studio « Pages et widgets » et clipping arrondi/capsule des widgets (2026-12-23)

- Liste des pages Studio (`studio/StudioPageList.qml`, `studio/PageReorder.js`, `core/DashboardStore.qml`) : barre d’icônes d’actions rapides en haut de liste (`Nouvelle`, `Dupliquer` avec clonage M04 `pluginSettings`, `Monter`, `Descendre`, `Supprimer`), édition inline du nom dans la liste et en haut du canvas (`studio/StudioCanvasCatalog.qml`), overlay d’actions en transparence au survol (délai `hoverActionsDelayMs` paramétrable en clé cachée `studio.ini`, `2000 ms` par défaut), poignée discrète + réordonnancement animé par glisser-déposer (écartement dynamique au seuil 50 %, emplacements vides ombrés origine/cible, carte flottante transparente sans bordure, scroll verrouillé si la liste tient sans débordement) et suppression des textes d’aide en bas de colonne et sous l’aperçu.
- Ergonomie de l’espace « Pages et widgets » (`studio/StudioPages.qml`, `studio/StudioWidgetProperties.qml`) : colonne Pages rétractable en rail compact `38 px` (icône minimaliste 3 traits, surbrillance et clic sur tout le rail, volet flottant au survol, séparateur 6 px figé lorsqu’elle est rétractée) et déplacement fluide gauche/droite de la colonne Inspecteur (`SplitView.moveItem` + FLIP), persistés dans `studio.ini` (`pageListCollapsed`, `inspectorOnLeft`).
- Barre de raccourcis au-dessus de l’aperçu et glisser-déposer canvas (`studio/StudioCanvasCatalog.qml`, `core/UndoHistory.js`, `core/CanvasDrag.js`, `core/LayoutGeometry.js`, `core/DashboardStore.qml`, `studio/GlobalSettings.qml`, `shell.qml`) : historique **Annuler / Refaire** 10 actions (`Ctrl+Z` / `Ctrl+Shift+Z`, réconciliation sur place sans recréer les widgets), suppression, aimant de magnétisation de grille (`canvasSnapToGrid`, placement libre `0,05` si désactivé), sélecteur de taille de carré de grille (`÷2` par défaut / `1×` / `×2`, également dans `Réglages globaux → Interface Studio`, rétrocompatible schéma 1), et drag & drop libre sur le canvas avec poussée automatique des widgets voisins, ombre cible sans contour, transparence 50 % du widget déplacé et animations linéaires fluides.
- Clipping arrondi/capsule (`design/EdgeRoundedClip.qml`, `widgets/*`, `modules/audio/waveform/AudioWaveformWidget.qml`, `studio/StudioObsAppearance.qml`) : masquage `MultiEffect` actif uniquement sur éléments visibles et arrondis (`radius > 0.5`) pour que les images (OBS, widget Image, Média, miniature Studio) et les contenus internes ne dépassent plus des formes `Original`, `Arrondi` ou `Capsule`. Clôture et fusion dans `main` sur accord explicite du mainteneur ; VERSION 0.6.9 conservée.

## Widgets OBS (`obs_source`, `obs_macro`, état déconnecté) et sélection multiple / copier-coller Studio (2026-12-23)

- Catégorie **`OBS`** : ajout du widget **`Afficher / masquer source`** (`obs_source`, `8×6`, min `4×4`, instances multiples) basculant la visibilité d’un objet de scène via `GetSceneItemList` / `SetSceneItemEnabled` sur la connexion OBS WebSocket v5 persistante unique (`backend/obs_stream.py`, `widgets/ObsSourceWidget.qml`, `studio/StudioObsSourceProperties.qml`).
- Catégorie **`OBS`** : ajout du widget **`Macro OBS`** (`obs_macro`, `8×6`, min `4×4`, instances multiples) avec séquenceur `core/ObsMacroRunner.qml` enchaînant changements de scène, actions source (`afficher` / `masquer` / `basculer`), action composée `source_pulse` (« Basculer objet · timer · basculer ») et temporisations (`0,5 / 2 / 5 / 7 / 10 s`, pas `±0,1 s`, saisie libre, compte à rebours et barre de progression, annulation au 2e appui).
- Personnalisation des widgets OBS (`obs_scene`, `obs_source`, `obs_macro`) : image locale `.jpg`/`.jpeg`/`.png` pleine tuile (sélecteur `backend/pick_image.py` mémorisant le dernier dossier dans `image-picker.json`) et bascule « Afficher le titre » persistés par `wid` via M04.
- État visuel OBS déconnecté sur le Deck : lorsque OBS WebSocket n’est pas connecté (`!preview && !obsConnected`), les quatre widgets OBS (`obs_scene`, `obs_source`, `obs_macro`, `stream_status`) sont grisés et intégralement désaturés (`MultiEffect saturation: -1.0`, `Tokens.obsDisconnectedOpacity` / `Tokens.obsDisconnectedStatusOpacity`) avec un badge neutre `ObsDisconnectedBadge` (`widgets/icons/obs/disconnected.svg`), tout en préservant les aperçus Studio passifs et en couleur.
- Studio : copier/coller simple et multiple (`Ctrl+C` / `Ctrl+V` + boutons, clonage M04 inclus), sélection multiple (`Ctrl+clic` toggle, `Shift+clic` plage, rectangle translucide à bords lumineux au clic gauche, `Ctrl+A`, `Échap`) et actions groupées (déplacement fluide unifié hors bornes avec glissement sur axe libre, flèches clavier `1c` / `Shift=4c`, pas `1c/2c/4c`, alignement, police commune, titre OBS en lot, apparence globale monitoring en lot et suppression multiple confirmée). Clôture et fusion dans `main` sur accord explicite du mainteneur ; VERSION 0.6.9 conservée.

## Catégorie OBS, widget « Scène OBS » par scène, connexion persistante et harmonisation Studio (2026-12-23)

- Nouvelle catégorie **`OBS`** et widget unitaire par scène **`Scène OBS`** (`obs_scene`, `8×6`, min `4×4`, instances multiples style Stream Deck) avec 12 icônes SVG Stream Deck (`widgets/icons/obs/`), inspecteur Studio M04 (`studio/StudioObsSceneProperties.qml`, `widgets/ObsScene.js`), aperçu Studio passif et garde-fou empêchant de réactiver une scène déjà active.
- Passage du client OBS WebSocket v5 (`backend/obs_stream.py`) sur **connexion persistante unique** maintenue dès qu'un compte OBS est configuré (commandes `set_scene`/`reconnect` sur la même socket via `stdin`, retrait de `obs_command.py`), avec switch **Reconnexion automatique**, **Tentatives de reconnexion** (`0–99`, `0` = illimité) et bouton **Reconnecter** dans `Studio → Comptes → OBS Studio` (`obs.json` en `chmod 600`).
- Harmonisation Studio : nouveau `studio/StudioComboBox.qml` appliqué aux menus déroulants de configuration des widgets (`MonitorProperties`, `StudioWidgetProperties`, `StudioFavoriteProperties`), menu déroulant des catégories du catalogue thématisé (`15 px`, icônes en préfixe, compteurs `(N)`), icônes officielles (Twitch, OBS, Arch Linux, systemd) et filigranes monochromes sur les cartes du catalogue (`studio/icons/brands/`, `studio/icons/categories/`).
- Tout nouveau widget ajouté sur une page (`addWidget` et `withMonitoringPreset`) hérite désormais par défaut de l'apparence globale (`monitorUseGlobalDesign: true`), sans migration implicite des `dashboard.json` existants. Clôture sur accord du mainteneur ; VERSION 0.6.9 conservée.

## Widget « État du stream » OBS WebSocket v5 (2026-12-22)

- Ajout du widget natif `stream_status` (« État du stream », catégorie `Streaming`) alimenté par OBS WebSocket v5 local (`backend/obs_config.py`, `backend/obs_stream.py`, `core/ObsAccount.qml`, `widgets/StreamStatusWidget.qml`) : état Connecté/Reconnexion/Déconnecté, débit réel (kbps) et FPS, aperçu Studio passif, collecteur activé uniquement si le widget est placé.
- Activation de l'onglet `Studio → Comptes → OBS Studio` pour la configuration locale (`obs.json` en mode `600`, mot de passe masqué optionnel, test de connexion explicite). Clôture sur accord du mainteneur ; VERSION 0.6.9 conservée.

## Catalogue Studio — séparation Twitch / Streaming (2026-12-22)

- Séparation des catégories du catalogue Studio : les 7 widgets liés au streaming de sa chaîne (`twitch`, `chat`, `viewers`, `peak`, `average`, `duration`, `streamtitle`) sont déplacés dans `Streaming` ; `favorites` (`Twitch`) et `twitch_favorites` (`Favoris Twitch · liste`) restent dans `Twitch`. Aucun changement de `kind`, schéma 1 ou QML. Clôture sur accord du mainteneur ; VERSION 0.6.9 conservée.

## Widget Twitch (`favorites`) — renommage et chat agrandi permanent (2026-12-22)

- Libellé catalogue de `kind: 'favorites'` renommé en `Twitch` (`kind` et schéma 1 conservés).
- Suppression de la bascule d'immersion (`immersive`, `setImmersion`, bouton d'immersion et `chatHeader`) : chat et vidéo restent en mode agrandi permanent, barre Twitch ajustée à 5 commandes (`Tokens.twitchToolbarLayout`).
- Bloc de saisie `ChatComposer` étendu bord à bord sur toute la largeur du panneau chat avec seul trait de séparation supérieur de 1 px et sans ligne d'aide/compteur en bas (`ChatComposerBar`). Clôture sur accord explicite du mainteneur ; VERSION 0.6.9 conservée.

## Consolidation documentaire post-refactorisation (2026-12-18)

- État actif compact, historique intégral et recettes détaillées archivés, sans changement applicatif ni de VERSION. Voir [état](DEV_STATE.md).

## Lot 16 — Migration historique ciblée, clôture (2026-12-18)

- Les normalisations des préférences Twitch appartiennent au module métier, conservant les façades Core et les données schéma 1. Pas de refactoring QML, changement fonctionnel ou migration de données. Validation globale et accord du mainteneur sur le candidat avec gate 77 ; aucun PASS natif individuel déduit. VERSION 0.6.9.

## Lot 15 — Qualification croisée, clôture (2026-12-18)

- Matrice de sortie des contrats et pilotes ; contrôles hors interface et création/rejet des modèles PASS, gate strict 77, Lab et FileView SKIP. Gate 0, FileView, Lab et recette réelle confirmés globalement par le mainteneur ; reprise ciblée activée sur périmètre démontré, aucune dérogation ni changement applicatif. VERSION 0.6.9.

## Lot 14 — Validation du parallèle, clôture sous dérogation limitée (2026-12-18)

- Régressions locales Waveform et Devices sur deux branches/worktrees isolés ; intégration dans les deux ordres, sans conflit et avec arbres identiques. Test commun de coexistence avec doubles JS/Qt ; aucun changement applicatif, aucun nouveau contrat ni activation de la reprise ciblée. Recette acceptée globalement, gate 77 et SKIP résiduels acceptés pour la PR #15 uniquement. VERSION 0.6.9.

## Lot 13 — Pilote Devices, clôture sous dérogation limitée (2026-12-18)

- Contribution Studio autonome M01/M03 : sorties natives, capacités M06, association du Deck principal en mémoire et diagnostic des préconditions d’écran multi-Deck. Aucun changement de sélection réelle, de schéma/persistance ou de l’hôte. Recette Devices acceptée globalement ; lint, composants et INI PASS rapportés sur le poste, gate 77, SKIP résiduels acceptés pour la PR #14 uniquement. VERSION 0.6.9 conservée.

## Lot 12 — Pilote Audio Waveform, clôture sous dérogation limitée (2026-12-18)

- Reprise des dix formes de la PR #1, regroupement local, paramètres M04 par instance et broker de crêtes partagé. Aperçu passif et source explicite conservée. Validation globale utilisateur et SKIP résiduels acceptés pour la PR #13 (gate 77) ; aucun PASS runtime individuel annoncé. VERSION 0.6.9.

## Lot 11 — Documentation et règles, clôture documentaire (2026-12-18)

- [Guide de reprise des extensions](docs/EXTENSION_DEVELOPMENT.md), périmètres local et partagé, dépendances publiques et [modèle de contexte local](docs/templates/PLUGIN_CONTEXT.md).
- Reprise ciblée inactive jusqu’à qualification des pilotes et activation explicite au lot 15. Aucun changement applicatif, ni nouvelle qualification runtime ou version.

## Lot 10 — Automatisation des extensions, clôture sous dérogation limitée (2026-12-18)

- [Commandes](plugins/README.md) de création, de développement et de validation, avec modèles de widget et d’onglet. Intégration aux suites core et globale.
- Correction du chemin des vues de contribution quand Qt omet le séparateur final du répertoire projet.

## Lot 9 — Lab générique, clôture sous dérogation limitée (2026-12-18)

- [Lab](lab/README.md) hors écran ou en fenêtre explicite pour une contribution M01, avec hôtes M02/M03, thèmes existants et données locales simulées. Montage réel non qualifié. Aucun changement de production.

## Lot 8 — préparation multi-device, clôture sous dérogation limitée (2026-12-18)

- [Contrat Deck et écran natif](docs/contracts/deck-target.md), tests de correspondance avec le shell et test Qt sur écran simulé. Aucun changement de sélection, de persistance ou de matériel.

## Lot 7 — services partagés, clôture sous dérogation limitée (2026-12-18)

- Les vues consultent les capacités du service et libèrent les références lors de son remplacement. Le shell demande la lecture à la page existante.
- Favoris partagés, refus des sélections absentes ou incohérentes, navigation après acceptation, conservation du cache sur réponse invalide et détachement des listes inactives. Contrôle du format des caches fournis aux contributions Deck et aperçu. Régressions multi-consommateurs et [recette M05](docs/QA.md).

## Lot 6 — paramètres M04, clôture sous dérogation limitée (2026-12-17)

- Ajout des fonctions JavaScript de conservation et de validation par instance et de la recette sur copie. DashboardStore restitue les données inconnues par identité et vérifie la cible après validation. Le lanceur FileView isolé utilise la racine du dépôt pour résoudre les imports Quickshell. Contrôle FileView réussi sur poste. Gate 77 et recette M04 non confirmée acceptés pour cette clôture.

## Lot 5 — Studio M03 sous dérogation limitée (2026-12-17)

- Sélection par ID. Les quatre panneaux natifs restent montés. Studio lit M01 à la première ouverture et charge chaque nouvelle page à sa première visite. Aucun changement de VERSION ou de données.

## Lot 4 — clôture sous dérogation limitée (2026-12-17)

- Résolution JavaScript des vues déclarées et projection isolée du contexte par instance, avec tests hors interface. Montage QML par registre injecté pour les contributions non natives hors tiroir. Gate 77 et recette Deck non confirmée, aucun nouveau type persistant.

## Lot 3 — registre hors ligne accepté par dérogation QA limitée (2026-12-16)

- Découverte des manifestes API 1, contrôle des vues, identités et dépendances, diagnostics déterministes et tests Core. Aucun chargement QML ni changement de schéma ou de VERSION.

## Documentation — lot 2, architecture modulaire (2026-12-16)

- Cartographie de la base 0.6.9, frontières Core/Deck/Studio/extensions/services, décisions, couplages et risques ; contrats M01–M06 avec critères vérifiables et distinction entre existant et cible.
- Livraison uniquement documentaire : VERSION 0.6.9, schéma, runtime, services, tests et ressources inchangés. Aucun registre, extraction QML, fusion Waveform ou nouvelle dérogation QA.

## v0.6.9 — clôture du lot 1 (2026-12-16)

- Organisation des favoris Twitch et réglages par instance, gestion globale explicite depuis Studio : recette R01–R10 acceptée globalement par le mainteneur.
- Stabilisation : choix de préférence sur l'index du signal, protection de la destruction des clients du service, régressions Qt et JS ; harnais Qt distinguant une cible qtchooser absente d'un vrai échec.
- Suite hors interface PASS ; lint, composants (75 PASS, 0 FAIL, 2 SKIP) et INI PASS rapportés sur le poste avant passage de VERSION. Gate 77 (smoke non exécuté) accepté par dérogation limitée au lot 1 ; pas de gate 0 ni de nouvelle qualification matérielle.
- VERSION 0.6.9 ; aucune migration, intégration Waveform ni modification du périmètre des lots suivants. La livraison 0.7.0 reste distincte.

## Historique antérieur

[Changelog intégral](docs/history/modularisation-0.6.9/CHANGELOG.md).

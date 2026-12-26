# Architecture — repères historiques jusqu’à v0.6.8-alpha.1

La cartographie vérifiée sur 0.6.9 (`722bcdb`), les couplages et la cible de modularisation sont dans [ARCHITECTURE_TARGET](ARCHITECTURE_TARGET.md) (lot 2). Les descriptions et schémas ci-dessous conservent leurs repères de version ; ne pas les assimiler à l’implémentation actuelle complète.

## v0.6.8-alpha.1 · Favoris mutualisés

ShellRoot expose `twitchFavorites` (TwitchFavoritesService). WidgetHost transmet cette unique instance à FavoritesPage, dont le contrôleur local conserve l'intention de lecture et les préférences par wid. TwitchFavoritesState est l'autorité en mémoire des listes/profils/sélection ; les deux workers historiques sont déplacés vers le service, sans duplication. Le backend transactionnel reste l'autorité persistante. Le timer profils est partagé, actif si au moins une instance Favoris est active. Une révision de liste invalide les réponses obsolètes.

Le lecteur, le relais, la sortie audio, le chat et la première image suivent `playbackChannel`, jamais directement la sélection globale. Le chargement et la suppression ne déclenchent aucun arrêt ou remplacement ; une sélection ou un ajout explicite ne change que le lecteur demandeur. Le chat utilise la sélection avant toute lecture ; sa réception et sa saisie partagent ensuite le canal du lecteur. Les anciens schémas ci-dessous décrivent leurs versions historiques. Aucun widget/collecteur ajouté, aucun travail alpha.2.

## v0.6.6 · Consolidation backend

Les collecteurs système historique et Monitoring partagent un module de lecture locale sans effet à l’import, avec leurs politiques de décodage historiques. Monitoring utilise désormais backend_protocol.emit. Les CLI, champs JSON, cadences, processus QML et politiques Twitch restent inchangés. Aucun changement de configuration.


## v0.6.5 · États visuels de Studio

StudioPalette résout la palette indépendante ou synchronisée. StudioControlBackground dessine les états sans gérer les événements. Le contrôle natif conserve ses dimensions, le focus et les interactions.

![51 — Contrôles Studio](images/architecture/51-studio-controles.svg)

## v0.6.4 · Fenêtre Studio

StudioWindow assemble StudioHeader et StudioZoomController. Le premier expose l’index des onglets et signale le clic sur Pages. Le second reçoit les événements de la fenêtre et les préférences existantes. La fenêtre conserve les dialogues et la gestion du focus.

![50 — Fenêtre Studio](images/architecture/50-studio.svg)

## v0.6.3.6 · Contrôleur du chat Twitch

TwitchChatController reçoit les états de page, de lecture et de compte. Il détient le modèle local et son processus chat.py. TwitchChat conserve le choix du modèle partagé pour la chaîne du compte. La saisie et l’envoi restent séparés de la réception.

![49 — Réception du chat](images/architecture/49-twitch-chat.svg)

## v0.6.3.5 · Contrôleur de lecture Twitch

FavoritesPage conserve la sortie audio routée et transmet la surface de TwitchPlayerView au lecteur unique de TwitchPlaybackController. Le contrôleur supervise le relais, le repli direct et les reprises. TwitchStats consulte le même lecteur.

![48 — Contrôleur de lecture](images/architecture/48-twitch-lecture.svg)

## v0.6.3.4 · Contrôleur des favoris Twitch

FavoritesPage expose les mêmes propriétés aux vues. Une instance de TwitchFavoritesController par page pilote les deux processus existants. La reprise attend les profils correspondant à la liste courante et choisit le dernier live disponible ou le premier en direct dans l’ordre enregistré.

![47 — Contrôleur Twitch](images/architecture/47-twitch-favoris.svg)

## v0.6.3.3 · Limites de déplacement des statistiques

Le déplacement des statistiques tient compte du zoom du dashboard et de celui du widget. Le panneau peut atteindre les quatre bords de la zone vidéo.

## v0.6.3.2 · Gestes Twitch

FavoritesPage superpose TwitchFavoriteDrawer au rectangle de TwitchChat, saisie comprise. Le masque du tiroir global exclut le haut du chat actif après conversion des coordonnées. Les 36 premières unités logiques détectent un glissement descendant. Un PointHandler passif ferme la grille lors d’un appui extérieur sans consommer le geste. Le panneau statistique convertit les dimensions du popup dans le repère du widget mis à l’échelle.

## v0.6.3.1 · Reprise et tiroir des favoris Twitch

TwitchChat fournit le rectangle disponible à TwitchFavoriteDrawer. La grille réutilise orderedChannels, ProfileAvatar et updateState. La poignée seule interprète les glissements verticaux. Le composant reste indépendant de son ancrage pour permettre ultérieurement un autre emplacement. Aucun réglage gauche ou centre dans cette version.

La première image valide mémorise le login dans audio.ini, groupe TwitchPlayback, clé wid. Le premier lancement utilise la sélection existante si aucune lecture n’a encore été mémorisée. Les états inconnus sont ignorés. Aucun changement de schéma du dashboard ni nouvel accès réseau.

## v0.6.3.0 · Prototype Twitch faible latence

![46 — Lecture Twitch](images/architecture/46-twitch-relais.svg)

Le processus de résolution existant exécute native_favorites.py relay au lieu de resolve pour Low et Ultra. Il ouvre un seul flux avec le profil Twitch faible latence de Streamlink, une distance de deux segments et la transmission progressive des segments. twitch_relay.py sert les octets MPEG-TS au MediaPlayer existant via HTTP local. Aucun lecteur MPV embarqué.

Le contrôleur invalide la génération avant l’arrêt du processus. Un changement de chaîne ou de qualité repart du profil choisi. Une erreur, une sortie du relais ou 15 s sans image après affectation de la source déclenchent un seul passage en HLS direct pour cette lecture. La résolution garde son délai de 35 s. Les reprises du lecteur direct restent bornées. Passer sur une autre page ne coupe pas le live.

## v0.6.2.5 · Attente de la première image

Pendant l’attente de la première image, waiting_video relève toutes les cinq secondes le statut Qt, le tampon, la position, les pistes, le compteur de signaux vidéo et les dimensions du récepteur. video_received clôt la mesure. Une taille connue ne garantit pas la réception d’une image. Les durées de démarrage ne mesurent pas la latence du direct.

## v0.6.2.4 · Diagnostic Twitch

TwitchPlayerView héberge TwitchStats.qml. PlaybackStats.js lit le MediaPlayer et la sortie déjà présents. Le compteur se déconnecte à la fermeture. Aucun second flux, proxy, appel réseau de diagnostic ou changement de schéma. Les chronomètres restent dans FavoritesPage.qml.

Avec ./launch.sh et sed compatible -uE, un filtre stderr commun retire les ouvertures HTTP(S) de segments HLS et masque les URL des diagnostics FFmpeg reconnus. Les erreurs et les lignes [EdgeDeck latency] restent visibles. Le lancement direct de Quickshell contourne le filtre. Ne jamais transmettre de journaux bruts ou de liens signés.

## v0.6.2.3 · Suppr après création

Après **+ Nouvelle page** ou **+ Exemple Monitoring**, la liste défile jusqu’à la nouvelle page et Suppr la cible immédiatement. Si la création échoue, le bouton garde le focus. StudioPageList.createPage compare les identifiants avant et après création synchrone puis appelle StudioWindow.restoreSelectionFocus uniquement en cas de changement.

## v0.6.2.2 · Focus et touche Suppr

StudioSelectionFocus est un élément frère des contrôles. Il prend le focus à l’entrée dans l’éditeur ou au clic sur son onglet. Il lit la sélection au moment de la frappe et appelle StudioWindow.deleteKey. Les contrôles de saisie ne lui transmettent pas les événements. Aucun raccourci global. Le dialogue et la préférence de confirmation restent inchangés.

## Palette de Studio · v0.6.2.1

StudioTheme.qml appartient à une seule fenêtre. StudioPreferences.qml lit les deux clés INI. StudioPalette.js est un résolveur sans état mutable partagé. Le contrôleur combine le catalogue du store et la palette historique. Les contrôles utilisent la palette de Studio, les aperçus utilisent le thème du store. Voir [contrat du module](../studio/MODULE_CONTEXT.md).

![43 — Palette de Studio avant le changement](images/architecture/43-themes-avant.svg)

![44 — Synchronisation et choix indépendant](images/architecture/44-themes-studio.svg)

![45 — Habillage et aperçus](images/architecture/45-themes-apercus.svg)

## Suppressions et modèle · v0.6.2

L’overlay Studio et celui du dashboard possèdent chacun une instance de DeletionDialog. Les contrôles gèrent les touches localement pour isoler les éditeurs de texte. La confirmation capture la cible et revérifie son identité. Le choix commun est enregistré par DashboardStore. La suppression d’un favori attend le résultat JSON du worker pour mémoriser le choix.

![41 — Gestion des suppressions](images/architecture/41-suppressions.svg)

![42 — Modèle du dashboard](images/architecture/42-modele.svg)

La façade conserve les options de tiroir et délègue ses autres opérations. LayoutCatalog fournit types et thèmes. LayoutGeometry utilise le catalogue. LayoutOptions utilise les bornes de géométrie. LayoutValidation compose ces trois modules et les presets. Le chargeur Node suit les directives .import et les tests Qt contrôlent le chargement réel. Voir [core](../core/MODULE_CONTEXT.md).

## Composition du shell

Le [contrat des deux composants](../core/MODULE_CONTEXT.md) distingue la décision d’activer une ressource de la supervision des processus. Les 23 propriétés historiques de la façade et les neuf signatures IPC restent accessibles ; alpha.1 ajoute uniquement l’alias `twitchFavorites` (24 propriétés). Le store, les fenêtres, les modèles et les lecteurs conservent leurs propriétaires.

### Référence v0.6.0

![35 — v0.6.0 · Architecture observée](images/architecture/35-shell.svg)

![36 — v0.6.0 · Activation des services](images/architecture/36-shell.svg)

![37 — v0.6.0 · Interactions tactiles conservées](images/architecture/37-shell.svg)

### Composition v0.6.1

![38 — v0.6.1 · Composition et façade](images/architecture/38-shell.svg)

![39 — Flux de collecte · Avant et après](images/architecture/39-shell.svg)

![40 — v0.6.1 · Persistance et données runtime](images/architecture/40-shell.svg)

## Frontières du backend Python

![Frontières du backend v0.6.0](images/architecture/34-backend-frontieres.svg)

Le lot v0.6.0 sépare la configuration et les primitives HTTP (`twitch_transport.py`), les jetons utilisateur et leurs opérations (`chat_auth.py`), l’émission JSON-lines (`backend_protocol.py`) des workers historiques. `collector.py` garde les boucles système/Twitch et son adaptateur `load_config()` ; `chat.py` garde EventSub, la déduplication et les verrous de durée de vie ; compte et envoi n’importent plus le worker EventSub. `favorite_profiles.py` et `configure_twitch.py` importent le transport directement. Les consommateurs QML ne changent pas. Les conventions HTTP de collecte et de chat gardent leurs timeouts et en-têtes existants. Pas de nouveau processus, fichier utilisateur ou dépendance. [Contexte backend](../backend/MODULE_CONTEXT.md) et [contrat](contracts/backend-protocol.md).
Les sept sabots existants conservent leurs identifiants, leurs formes et leur course ; retrait des contours/ombres noirs et rail pro dérivé du thème. Nouveau choix opt-in `soft-b` (Épuré — B), rail 14–18 px et poignée compacte. Le vumètre utilise les mesures individuelles de `PwNodePeakMonitor.peaks` et la carte capturée `channels`, avec un seul moniteur par piste visible. FL/FR : deux colonnes de 14 segments, MONO : une colonne M, AUX/surround/inconnu ou mesure incohérente : indisponible. Aucune duplication ni nouveau flux de capture ; garde de compatibilité historique conservée. Schéma 1, routage, volumes, mute et gestes inchangés. Qt/PipeWire réel à qualifier.

![Détail du vumètre stéréo](images/architecture/31-vumetre-stereo-detail.svg)

La v0.5.17.5 introduit `studio/StudioTrackCheckBox.qml`, habillage natif de CheckBox réservé à la liste de pistes de `DrawerSettings` : dimensions logiques, zoom du canvas, palette Studio, focus et interaction native. Le delegate conserve le même modèle et appelle exactement `AudioLogic.toggleSelection` puis `store.setGlobal`. Aucun changement de service, de sélection persistante, de mixeur ni de popup audio de production.

![Maquette de sélection des pistes du tiroir](images/architecture/29-selection-pistes-tiroir.svg)


La v0.5.17.4 ajoute le helper pur `ChatDraft.js` pour l’effacement tactile (indices UTF-16, paires et séquences emoji usuelles), sans modifier le worker ni le clavier physique. `ChatComposer.keyboardVisible` est relayé par TwitchChat et FavoritesPage au délégué actif du shell ; seule la visibilité de l’indicateur de page en dépend. La préférence de pagination reste inchangée. Le menu audio Studio, dans l’overlay de fenêtre hors canvas zoomé, reçoit explicitement `uiScale` ; ses dimensions et sa police suivent le zoom. Les mutations audio, le store et les services restent identiques. [Comparaison visuelle](images/architecture/27-selecteur-audio-comparaison.svg).


La v0.5.17.3 stabilise uniquement la géométrie interne de `VirtualKeyboardOverlay` : emplacements calculés à partir de la surface disponible, rangées persistantes et changement de libellé/valeur sans recréation. Le [schéma du clavier](images/architecture/26-chat-clavier-overlay.svg) reste valide, sans modification de l’apparence conceptuelle.

Ce document décrit les sources effectivement présentes ; la v0.5.13 extrait le service de découverte audio sans changer les consommateurs. La v0.5.13.1 corrige uniquement deux défauts Studio ; `StudioPreferences.qml` porte le même INI de préférences, sans modifier `DashboardStore`. La v0.5.14 ajoute un service de sélection Qt, séparé du catalogue PipeWire et piloté par IPC local. La v0.5.14.1 encode les IDs Qt binaires à la frontière IPC ; aucun changement de graphe externe. La v0.5.15 indexe les demandes de session par wid du modèle et ne crée aucun bus. La v0.5.16 ajoute les affectations persistantes au DashboardStore et le sélecteur dans l’inspecteur. La cible de refactoring est séparée dans [ROADMAP](ROADMAP.md).

## Extraction du service audio

![Catalogue PipeWire avant et après extraction](images/architecture/02-extraction-catalogue.svg)

## Affectations persistantes

![Studio et IPC : mutation du store, sélection Qt et sortie existante](images/architecture/18-persistence-studio.svg)

Le modèle DashboardStore est l'unique autorité des routes. `AudioRoutingService` dérive les demandes du modèle/révision et n'écrit pas de fichier. Aucun nouveau sink, aucune modification du graphe externe. Voir [galerie et historique](images/architecture/README.md).

## Configuration, lecteurs et mixeur (v0.5.17.2)

![Séparation des responsabilités](images/architecture/24-separation-studio-lecteur-mixeur.svg)

`RoutedAudioOutput` enregistre toujours le handle vivant par wid ; `AudioRoutingService` conserve les commandes, les protections et l’identité unique. L’import QtQml du correctif v0.5.17.1 reste présent. Depuis v0.5.17.2, aucun bouton ni popup Lecteurs : le mixeur et le tiroir pilotent les pistes PipeWire, les lecteurs leurs commandes habituelles, Studio la destination persistante. L’ancien [schéma v0.5.17](images/architecture/23-commandes-lecteurs-mixeur.svg) est historique. Pas de correspondance native devinée.

## Composition du chat Twitch

![Pied du chat et clavier au bas de la vidéo](images/architecture/26-chat-clavier-overlay.svg)

![Effacement tactile avant et après correction](images/architecture/28-effacement-unicode.svg)

`TwitchChat` réserve la hauteur du `ChatComposer` en pied de liste. `ChatComposerBar` expose le vrai champ au contrôleur ; `VirtualKeyboardOverlay` est visuellement parenté au canvas de la page, largeur `videoPaneWidth`, bas ancré, z 6,5 sous la barre Twitch (z 7). Fond translucide (60 % depuis v0.5.17.4), touches DeckButton au repos à 88 % d’alpha du fond, libellés lisibles ; le clavier ne crée ni fenêtre modale ni lecteur et ne change pas la géométrie de la vidéo. Un seul worker `chat_send.py` reste dans `ChatComposer`, sans modification de protocole. Les touches modifient seulement le champ, l’envoi reste explicite. Perte de disponibilité ferme le clavier ; changement de canal/compte réinitialise. La recette tactile est indispensable.

## Carte d'assemblage

```text
shell.qml                   ShellRoot, écrans, services, IPC, navigation
  modules/audio/AudioService.qml  catalogue PipeWire et tracker uniques
  modules/audio/AudioRoutingService.qml  catalogue Qt et routes dérivées du store par wid
    RoutedAudioOutput.qml   adaptateur pour Twitch Favoris et vidéo locale
  core/DashboardStore.qml   état et sauvegarde
    core/Layout.js         façade du modèle, modules Layout*.js
  widgets/WidgetHost.qml    montage et injection des services
    pages/FavoritesPage.qml  façade Twitch et sorties du lecteur unique
      modules/twitch/       vues, composeur, contrôles
        ChatComposerBar.qml / VirtualKeyboardOverlay.qml  vues passives, contrôleur unique
    pages/VideoPage.qml     lecteur vidéo local
    widgets/AudioMixer.qml  mixeur, core/Audio.js
    widgets/Media*.qml      core/MediaService.qml (MPRIS)
    widgets/Monitor*.qml    collecte partagée
  core/WidgetDrawer.qml     tiroir global
  studio/StudioWindow.qml   fenêtre de configuration et quatre onglets
    studio/StudioPreferences.qml  préférences zoom / modificateur dans studio.ini
    studio/StudioPages.qml  édition / catalogue / inspecteur
      StudioAudioRoute.qml  sélection de la sortie du widget
    studio/GlobalSettings.qml, AppearanceSettings.qml, DrawerSettings.qml
    studio/AccountSettings.qml, core/TwitchAccount.qml
backend/                   scripts Python lancés par Process
  twitch_transport.py       configuration et primitives HTTP
  chat_auth.py              autorité des jetons utilisateur
  backend_protocol.py       émission JSON-lines commune
core/                      navigation, chat, état, services partagés
design/                    tokens et décors ; composants/ressources historiques
```

## Responsabilités et frontières

| Domaine | Autorité actuelle | Contrat à préserver |
|---|---|---|
| Shell | `shell.qml` | Sélection d'écran, instances stables, navigation, workers partagés, `service` injecté ; pas de second lecteur pour aperçus |
| État | `DashboardStore.qml` + `Layout.js` | Validation et sauvegarde schéma 1, IDs stables, thème effectif ; [contrat](contracts/dashboard-schema.md) |
| Widgets | `WidgetHost.qml` | Loader, options, contexte et signaux ; [contrat](contracts/widget-interface.md) |
| Twitch | `FavoritesPage.qml`, `modules/twitch/`, `core/TwitchAccount.qml` | Contrôleurs favoris, lecture et chat, vues recevant `page`, un compte actif, lecture continue |
| Audio | `modules/audio/AudioService.qml`, `core/Audio.js`, `widgets/AudioMixer.qml` | Catalogue PipeWire partagé, garde MONO/FL-FR ; service Qt distinct et routes persistantes par wid ; [contexte](../modules/audio/MODULE_CONTEXT.md) |
| MPRIS | `core/MediaService.qml`, `core/Media.js` | Service externe commun ; aucune production de son par le widget de contrôle |
| Monitoring | `backend/monitoring.py`, `collector.py`, widgets monitoring | Collecte partagée, catalogue JS/JSON cohérent ; valeurs absentes explicites |
| Studio | `studio/` | StudioHeader, StudioZoomController, StudioPalette, StudioControlBackground et aperçus passifs |
| Design | `design/`, `core/Layout.js` | Tokens partagés, huit thèmes ; décors sans gestes |
| Backend | `backend/` | Processus locaux et JSON, OAuth privé ; [contrat](contracts/backend-protocol.md) |

## Couplages à réduire progressivement

`service: root` expose encore une surface large aux consommateurs ; le shell conserve les façades audio `audioNodes` et `audioKey(node)` mais ne suit plus directement PipeWire. Le catalogue est unique, indépendant du montage des fenêtres et widgets ; voir [contrat audio](contracts/audio-service.md). `Layout.js` délègue catalogue, validation et géométrie. Les vues Twitch dépendent largement de `page` ; les dépendances du backend ont été extraites en v0.6.0 ; le shell et le store restent à consolider. Les consommateurs du mixeur restent inchangés ; `WidgetHost` transmet explicitement `audioRouting` et `widgetId` aux deux lecteurs Qt. Extraire par responsabilité avec façades compatibles, après une validation QML réelle. Ne pas déplacer tous les fichiers d'un coup.

## Contextes et tests

| Domaine | Contexte | Test ciblé |
|---|---|---|
| Backend | [backend/MODULE_CONTEXT.md](../backend/MODULE_CONTEXT.md) | `python3 -m unittest discover -s tests -p test_backend_boundaries.py` |
| Design | [design/MODULE_CONTEXT.md](../design/MODULE_CONTEXT.md) | `./scripts/test-module.sh design` |
| Studio | [studio/MODULE_CONTEXT.md](../studio/MODULE_CONTEXT.md) | `./scripts/test-module.sh studio` |
| Twitch | [modules/twitch/MODULE_CONTEXT.md](../modules/twitch/MODULE_CONTEXT.md) | `./scripts/test-module.sh twitch` |
| Audio | [modules/audio/MODULE_CONTEXT.md](../modules/audio/MODULE_CONTEXT.md) | `./scripts/test-module.sh audio` |
| Drawer | [modules/drawer/MODULE_CONTEXT.md](../modules/drawer/MODULE_CONTEXT.md) | `./scripts/test-module.sh drawer` |
| Monitoring | [modules/monitoring/MODULE_CONTEXT.md](../modules/monitoring/MODULE_CONTEXT.md) | `./scripts/test-module.sh monitoring` |
| Media | [modules/media/MODULE_CONTEXT.md](../modules/media/MODULE_CONTEXT.md) | `./scripts/test-module.sh media` |
| Navigation | [modules/navigation/MODULE_CONTEXT.md](../modules/navigation/MODULE_CONTEXT.md) | `./scripts/test-module.sh navigation` |
| System | [modules/system/MODULE_CONTEXT.md](../modules/system/MODULE_CONTEXT.md) | `./scripts/test-module.sh system` |

La suite complète reste obligatoire. La v0.5.12 ajoute un outillage QA, corrigé en v0.5.12.1 et conservé en v0.5.13 : [validation Qt](qa/QML_VALIDATION.md). Les contextes conservent les détails historiques de leur périmètre ; les anciennes descriptions globales sont archivées [ici](history/v0.5.10/docs/ARCHITECTURE.md). Voir [règles de développement](../AGENTS.md).

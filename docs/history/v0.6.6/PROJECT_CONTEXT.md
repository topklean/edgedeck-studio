# PROJECT_CONTEXT — passation v0.6.6

## v0.6.6 · Consolidation backend

Les collecteurs système historique et Monitoring partagent un module de lecture locale sans effet à l’import, avec leurs politiques de décodage historiques. Monitoring utilise désormais backend_protocol.emit. Les CLI, champs JSON, cadences, processus QML et politiques Twitch restent inchangés. Aucun changement de configuration.

Recette v0.6.5 et v0.6.6 sur le poste non confirmée. Prochain lot : cycle de vie et performances v0.6.7.


## v0.6.5 · États visuels de Studio

La v0.6.4 est validée sur le poste. La v0.6.5 harmonise les contrôles de Studio. Vérifier les thèmes, la navigation clavier et les sélecteurs audio et de thème à différents niveaux de zoom. La consolidation des services reste proposée pour la suite.

## v0.6.4 · Fenêtre Studio

La v0.6.3.6 est validée sur le poste. La v0.6.4 sépare les onglets et le zoom de la fenêtre Studio. Vérifier les onglets à différentes tailles, le retour du focus, Suppr et le défilement sans modificateur. La suite de la feuille de route reste à confirmer.

## v0.6.3.6 · Contrôleur du chat Twitch

La v0.6.3.5 est validée sur le poste. Les contrôleurs des favoris, du lecteur et du chat sont séparés. Le shell conserve le chat du compte. Les gestes, les brouillons et l’envoi restent inchangés. Après recette, le lot proposé est Studio v0.6.4.

## v0.6.3.5 · Contrôleur de lecture Twitch

La v0.6.3.4 est validée sur le poste. La page conserve les gestes, le routage audio et le chat. Le contrôleur vidéo signale la première image à la page qui prévient le contrôleur des favoris. Prochaine étape proposée après validation — le chat.

## v0.6.3.4 · Contrôleur des favoris Twitch

La v0.6.3.3 est validée sur le poste. Cette étape isole les favoris. Vérifier la priorité du choix manuel et le changement de page pendant le chargement. La lecture et le chat restent dans la page.

## v0.6.3.3 · Limites de déplacement des statistiques

Le déplacement des statistiques tient compte du zoom du dashboard et de celui du widget. Le panneau peut atteindre les quatre bords de la zone vidéo. Le tiroir des favoris de la v0.6.3.2 est validé sur le poste et conservé.

## v0.6.3.2 · Gestes Twitch

Reprise vidéo automatique de la v0.6.3.1 confirmée sur le poste, comportement conservé.

Glisser vers le bas depuis le bord supérieur du chat pour afficher les avatars sur toute la zone de chat. Aucun bouton d’ouverture. La grille se ferme à la sélection ou au toucher extérieur. Le tiroir général reste accessible ailleurs sur le bord supérieur.

Les valeurs passent de 14 à 18 px, le titre de 18 à 23 px, les en-têtes de 15 à 19 px et la note de 13 à 17 px. Faire glisser le titre dans toute direction. Dans le tableau, commencer horizontalement pour déplacer le panneau ou verticalement pour faire défiler les lignes. Le déplacement reste borné à la vidéo.

## v0.6.3.1 · Reprise et tiroir des favoris Twitch

La v0.6.3.0 est validée par l’utilisateur sur son poste. Les quatre démarrages Low observés ont pris entre 0,947 et 1,540 s. Le rebranchement de l’écran avait rétabli le tactile. Cause inconnue.

Au lancement, chaque widget Twitch Favoris de la page active reprend son dernier live encore en ligne. Sinon il choisit le premier favori confirmé en direct dans l’ordre enregistré. Sans direct confirmé, il attend une sélection manuelle. Un changement de page ou une action manuelle annule la reprise en attente.

TwitchChat fournit le rectangle disponible à TwitchFavoriteDrawer. La grille réutilise orderedChannels, ProfileAvatar et updateState. La poignée seule interprète les glissements verticaux. Le composant reste indépendant de son ancrage pour permettre ultérieurement un autre emplacement. Aucun réglage gauche ou centre dans cette version.

## v0.6.3.0 · Prototype Twitch faible latence

Dans Studio, sélectionner **Low Latency** pour Twitch Favoris, puis relancer le flux. Low et Ultra confient les segments à Streamlink. Stable reprend le chemin HLS direct de la v0.6.2.5. Le lecteur Qt, le routage audio et les gestes sont conservés.

Le test externe MPV a démarré en 1 à 2 s avec environ une seconde de retard observée et une lecture fluide. La variante Qt reste à qualifier. Les nouvelles instructions AGENTS.md sont intégrées.

## v0.6.2.5 · Attente de la première image

Pendant l’attente de la première image, waiting_video relève toutes les cinq secondes le statut Qt, le tampon, la position, les pistes, le compteur de signaux vidéo et les dimensions du récepteur. video_received clôt la mesure. Une taille connue ne garantit pas la réception d’une image. Les durées de démarrage ne mesurent pas la latence du direct. Sur un essai Stable, 22,023 s entre PlayingState et la première image. Cause encore inconnue. Aucun changement de profil automatique.

## v0.6.2.4 · Diagnostic Twitch

Dans Twitch Favoris, touche la vidéo pour révéler les commandes. La roue crantée en bas à droite affiche un tableau translucide et défilable. Fermer, Échap ou un appui extérieur le referment. La lecture continue. Les valeurs sont actualisées chaque seconde pendant l’ouverture.

Recette à communiquer directement dans le chat. La mesure Twitch réelle reste à faire.

Les FPS reçues comptent les signaux du récepteur vidéo Qt. La seconde valeur est la cadence nominale. Le tampon est un pourcentage Qt. Le débit déclaré décrit la vidéo. Les dimensions de rendu précèdent le découpage du zoom. La fenêtre Qt et la zone vidéo sont mesurées en pixels logiques. L’identifiant local est le wid. La session de jeu Twitch, la latence diffuseur, les pertes, le débit réseau et la bande passante restent n/d faute de mesure fiable.

## v0.6.2.3 · Suppr après création

Après **+ Nouvelle page** ou **+ Exemple Monitoring**, la liste défile jusqu’à la nouvelle page et Suppr la cible immédiatement. Si la création échoue, le bouton garde le focus.

## v0.6.2.2 · Focus et touche Suppr

Dans **Pages et widgets**, Suppr cible le widget sélectionné ou, à défaut, la page courante dès l’ouverture de Studio et au retour sur cet onglet. La dernière page reste protégée. Les champs de texte conservent leur comportement habituel. Recette Wayland en attente.

- v0.6.2.1 · La palette fixe antérieure expliquait le comportement observé. StudioTheme fournit les couleurs par fenêtre et garde le dernier choix séparé. Contrôles hors écran réalisés, [recette sur poste](../../QA.md) en attente. Aucun retour complet sur les suppressions de la v0.6.2. La refactorisation du contrôleur Twitch reste un chantier distinct.

- v0.6.2 · La référence v0.6.1 a été observée sans doublon système/Twitch à un instant donné. La recette complète reste à confirmer. Le modèle expose toujours Layout.js. Préserver les [contrats de suppression](../../../core/MODULE_CONTEXT.md) et le choix global de l’utilisateur. Le backend, le graphe audio et les lecteurs restent inchangés. Consulter [la qualification](../../VALIDATION.txt) avant de poursuivre le chantier Twitch.

- v0.6.1 · [Contrat du shell](../../../core/MODULE_CONTEXT.md). Les collecteurs sont extraits, le chat et la navigation restent dans le shell. La qualification réelle des deux versions reste ouverte. Ne pas engager la consolidation de Layout.js avant validation du lot suivant.

- Retour utilisateur v0.5.17.6 : recette cochée 15/15 et accord explicite pour v0.6.0 ; aucun nouveau log Qt complet transmis. Le lot v0.6.0 extrait la configuration et le transport HTTP de `collector.py`/`chat.py`, l’autorité du jeton utilisateur de `chat.py` et l’émission JSON commune. `chat_auth.py` conserve les chemins et opérations OAuth, `twitch_transport.py` les deux conventions historiques (8 s pour chat, 10 s pour collecte/profils), `backend_protocol.py` le même JSON-lines. Compte et envoi n’importent plus EventSub ; chat ne dépend plus de la collecte. Verrous, permissions, scopes, CLI, messages, délais et reprises inchangés. Tests de frontière hors réseau et rotation fictive sous verrou ; [contexte](../../../backend/MODULE_CONTEXT.md). Aucune modification QML/JS, audio, configuration utilisateur ni dépendance. Qualification réelle du lot requise ; les travaux shell, Layout.js et contrôleurs restent à planifier séparément.
- v0.5.17.6 : Les sept sabots existants conservent leurs identifiants, leurs formes et leur course ; retrait des contours/ombres noirs et rail pro dérivé du thème. Nouveau choix opt-in `soft-b` (Épuré — B), rail 14–18 px et poignée compacte. Le vumètre utilise les mesures individuelles de `PwNodePeakMonitor.peaks` et la carte capturée `channels`, avec un seul moniteur par piste visible. FL/FR : deux colonnes de 14 segments, MONO : une colonne M, AUX/surround/inconnu ou mesure incohérente : indisponible. Aucune duplication ni nouveau flux de capture ; garde de compatibilité historique conservée. Schéma 1, routage, volumes, mute et gestes inchangés. Qt/PipeWire réel à qualifier. [Spécification visuelle](../../images/architecture/30-mixeur-design-a-b.svg). Aucun nouveau retour QA v0.5.17.5 fourni ; ne pas assimiler à une validation runtime.

- v0.5.17.5 : nouvelle case `StudioTrackCheckBox` utilisée uniquement dans la liste des pistes de `DrawerSettings`, géométrie logique et zoom existant. Retour Qt 6.12.1 v0.5.17.4 : 28 PASS/1 FAIL/2 SKIP (largeur popup, ligne 83), effacement Unicode et clavier validés en test ; sélecteur jugé bon visuellement. Test popup corrigé pour tenir compte de la fenêtre effective, sans changement du popup de production ni prétendre avoir reproduit la cause. [Maquette tiroir](../../images/architecture/29-selection-pistes-tiroir.svg).


- v0.5.17.4 : finitions UX autorisées avant reprise de la modularisation. Qt 6.12.1 v0.5.17.3 confirmé par VERSION : 27 PASS/0 FAIL/2 SKIP, Studio INI PASS, aucune boucle signalée. Le clavier virtuel scindait un emoji lors de l’effacement ; calcul explicite des bornes UTF-16 dans `modules/twitch/ChatDraft.js`, séquences courantes traitées, runtime à confirmer. Menu audio Studio zoomé, 44 px logiques, police identique au champ ; clavier 162 px, fond 60 %, touches 88 % au repos, états actifs, pagination masquée pendant clavier visible. Même store, routes, worker et thèmes. [Comparaison](../../images/architecture/27-selecteur-audio-comparaison.svg).


- v0.5.17.3 : correctif de régression clavier Qt (boucle de largeur et clic numérique incorrect). Géométrie explicite, trois rangées de dix emplacements stables, slots inutilisés masqués ; aucun changement des fonctions de composition, de la disposition ou de l’audio. Le journal utilisateur 26 PASS/1 FAIL/2 SKIP concerne les composants de v0.5.17.2, chemin v0.5.17 ; cause du clic supposée liée à la recréation/au placement des delegates, à confirmer. Qualification Qt réelle indispensable.

## Référence et état

- v0.5.17.2 : correction UX demandée avant les grands chantiers. Retrait du bouton Lecteurs (mixeur/tiroir) et du popup ; registre et routage audio identiques. Configuration dans Studio, sélecteur habillé StudioPalette. Chat Twitch : composition intégrée au pied du chat, clavier overlay sur la largeur vidéo, fond du thème à 82 %. Deux vues QML pures, même contrôleur et worker d’envoi, pas de changement OAuth/JSON. Qualification réelle nécessaire. Le retour précédent montre l’interface de v0.5.17.1 ouverte ; le journal Qt 19 PASS/2 SKIP concernait v0.5.17, pas un gate complet de v0.5.17.1. [Schéma UX](../../images/architecture/26-chat-clavier-overlay.svg).

- v0.4.11 : référence historique figée ; v0.5.1 : référence stable après Studio Minimal et garde PipeWire.
- v0.5.10 : dernier correctif fonctionnel, `Dialog.contentWidth` remplace l'affectation invalide de `Text.implicitWidth` dans Comptes. Le correctif de largeur a ensuite été consolidé en v0.5.12.1.
- v0.5.11 : documentation uniquement, base cumulative ; aucun changement QML/JS/Python/Bash, des tests ou ressources. Schéma 1, huit thèmes, quatre onglets, aucune dépendance nouvelle.
- v0.5.12 : outillage QA uniquement, aucune source de production modifiée. Gate `scripts/test-release.sh`, contrôles Qt réels prévus dans `scripts/test-qml.py` et test de composant Comptes. Voir [validation QML](../../qa/QML_VALIDATION.md). Outils absents dans l’environnement de livraison ; le gate est non validé, pas vert. La v0.5.13 reste conditionnée à la vérification réelle du démarrage sur Arch.
- Retour utilisateur v0.5.12 sur Arch : 98 tests Python 3.14 OK avec dix ResourceWarning, lint Qt 6 PASS avec avertissements après contournement du qmllint Qt 5, Qt Quick Test 6.12.1 : 4 entrées PASS et deux boucles de binding implicitWidth du Dialog ; smoke SKIP (sway/swaymsg absents).
- v0.5.12.1 : correction du lanceur (Node.js facultatif, priorité Qt 6, options détectées, bilan même en cas de FAIL/SKIP), Dialog.implicitWidth indépendant du Text, fermetures HTTP aux frontières consommant les exceptions. Aucun changement du shell, audio, schéma, OAuth ou fonctionnalités. Retour utilisateur v0.5.12.1 : Python, lint et Qt Quick Test PASS ; aucun ResourceWarning ni binding loop dans le bilan filtré ; JavaScript et smoke SKIP (Node.js, sway/swaymsg absents), code 77. Aucun PASS du smoke.
- v0.5.13 : extraction de la découverte et du suivi PipeWire dans `modules/audio/AudioService.qml` ; un seul tracker, façade `audioNodes`/`audioKey` inchangée. Aucun changement des widgets, du schéma ou du routage. Retour utilisateur : démarrage `Configuration Loaded`, trois écrans détectés, favoris chargés ; recette audio réelle toujours non confirmée. Avertissements QSettings, booléens du catalogue et divergence Qt/Quickshell signalés.
- v0.5.13.1 : correctif de l’URL locale de `studio.ini` et des booléens de catalogue ; mêmes clés, defaults, schéma 1, aucun changement audio. Quickshell officiel extra 0.3.2-1 compilé avec Qt 6.12.0, installé avec Qt 6.12.1 sur le poste ; aucun changement système par EdgeDeck. Nouvelle recette de persistance et tests Qt à exécuter sur Arch.

- Retour v0.5.13.1 : utilisateur confirme la poursuite ; recette audio/zoom et autres points cochés sauf absence d’avertissement QSettings. Pas de nouveau log QA transmis ; vérifier ce point séparément.
- v0.5.14 : prototype Qt par rôle Twitch Favoris / vidéo locale, `AudioRoutingService` partagé et `RoutedAudioOutput` ; contrôle IPC en session, sélection par ID Qt exact, fallback défaut signalé en cas de perte, restauration si même ID. Aucune persistance, bus, modification du mixeur ou dépendance. Recette réelle de deux flux requise.

- Retour v0.5.14 : Qt détecte le bus « 🎬 Media » mais sérialise son ID en `{}` ; `pactl move-sink-input` échoue avec Invalid argument sur le flux Quickshell (node.dont-reconnect=true, quatre canaux AUX). L’utilisateur a montré le graphe corrigé manuellement dans QPWGraph : source → medias → medias_headphones → écoute physique. Ce n’est pas un succès de la sélection native Qt. Respecter les bus externes et la séparation mixage/capture possible et écoute.
- v0.5.14.1 : ID Qt encodé sans perte (`hex:` pour ArrayBuffer, `text:` pour chaîne), sélection et diagnostics IPC cohérents. Pas de changement de routage externe ni persistance. Tests JS et Qt renforcés ; qualification réelle encore requise.
- v0.5.15 : demande utilisateur révisée : aucun null sink à créer, utiliser exclusivement les sorties existantes. Routage par `wid` en session et diagnostic `players`, commandes par rôle seulement si univoques, perte de cible explicite mise en silence applicative, mute volontaire distinct. Aucune persistance ni changement de graphe. Qt ne garantit pas de nom ou de canaux natifs personnalisables via AudioOutput.

- Retour utilisateur v0.5.15 : 14 destinations Qt sérialisées, `players` expose le wid Twitch. `pw-link -l` montre `quickshell:output_FL/FR` vers `medias:playback_FL/FR` sans lien direct de ces sorties à l’Audient. Les entrées monitor semblent correspondre aux vumètres. Qualification à deux lecteurs, écoute et hotplug encore à confirmer ; le patchbay actif reste une variable de recette.
- v0.5.16 : sélecteur de destination dans l’inspecteur Twitch Favoris et Vidéo, route par wid persistée dans `widgets[].audioDeviceId` du JSON schéma 1. Le store reste l’autorité, IPC et Studio empruntent la même mutation ; ID absent à la reconnexion conservé, mute de protection. Aucun bus créé. Galerie des illustrations reconstituées, statuts et liens relatifs : [architecture](../../images/architecture/README.md).

- Retour utilisateur v0.5.16 : les onze cases de la recette ont été cochées et l’utilisateur demande la suite. C’est une recette déclarative, aucun journal complet supplémentaire n’a été transmis.
- v0.5.17 : commandes logiques des lecteurs dans le mixeur et le tiroir, registre transitoire de véritables AudioOutput par wid, refus d’identité ambiguë, aucun rapprochement avec les nœuds natifs. Les faders PipeWire, clés, vumètres, gestes et routes persistantes restent inchangés. Le volume Twitch conserve le writer de préférences existant. Les schémas de la galerie sont désormais reproduits selon le dessin du chat, pas régénérés par Graphviz ; maquettes statiques approximatives, historique conservé. Runtime à qualifier.

- Retour utilisateur v0.5.17 : démarrage bloqué par `RoutedAudioOutput.qml:22: Non-existent attached object` ; absence d’import QtQml pour les gestionnaires Component. Le correctif v0.5.17.1 ajoute uniquement cet import en production, une garde Python et la détection QA du diagnostic. Les 23 SVG sont adaptés au fond noir (#0d0d0d), géométrie conservée ; maquettes toujours approximatives. Le démarrage et le cycle de vie réel restent à confirmer. Avertissement de compilation Qt/Quickshell distinct et inchangé.

## Objectif

Dashboard personnel tactile 2560 × 720 sur Arch Linux, Niri, Wayland, Noctalia, Quickshell ; canvas nominal 1280 × 360 logiques. Studio sur un autre écran. Technologies Qt 6/QML/JS et workers Python ; conserver ce socle. Le projet évolue par petites versions cumulatives.

## Où intervenir

Lire [architecture](../../ARCHITECTURE.md), [contrats](../../contracts/INDEX.md), puis le `MODULE_CONTEXT.md` concerné. Le shell assemble les services et le dashboard ; `DashboardStore` est la source de vérité persistante ; `Layout.js` définit catalogue, options, thèmes et géométrie. `WidgetHost` raccorde les widgets ; les dossiers `modules/` hors Twitch et Audio sont essentiellement des cartes de périmètre. Audio possède désormais son service ; mixeur et logique pure restent à leurs emplacements historiques. Studio et le Design System ont leurs propres contextes.

## Invariants bloquants

- Ne pas dupliquer le lecteur Twitch ou arrêter le live lors de la navigation, du tiroir ou de l'Overview. Vidéo locale : pause hors page. MPRIS commande des applications externes ; sélection de session, non persistée.
- Garder le compte Twitch unique, verrous compte/chat/refresh, contrôle d'identité avant envoi ; brouillon effacé au changement de compte, conservé en cas de refus. Aucun envoi automatique, aucune API privée. Déconnexion locale sans révocation distante ; configuration initiale via le mécanisme historique. OBS et YouTube : emplacements informatifs uniquement.
- Swipe suivant le doigt, seuil configurable, verrouillage des axes, trois doigts Overview, arbitrage pan/pinch/chat/split/faders. Préserver la priorité des gestes globaux et la désactivation volontaire de la barre Twitch ; temporisation 1500 ms hors ancrage.
- Studio : `contentHeight: availableHeight`, `MouseArea.onWheel` et modificateurs validés, zoom indépendant du canvas, scroll local, panneaux redimensionnables, saisie clavier stable. Aperçus passifs sans lecteurs ni commandes réelles.
- Audio : volume/mute indépendants, ordre par widget/tiroir, clés existantes, sélection explicite vide distincte d'Auto, huit sabots, largeur Auto ou 70–150, 14 segments par canal. Garde `AudioLogic.peakChannelsSupported` MONO ou FL/FR ; AUX/surround/inconnu sans capture, toujours contrôlables. Aucun second service pour le tiroir.
- Store : IDs `pid`/`wid` stables, sauvegarde atomique, suspendre la sauvegarde automatique sur JSON illisible ; conserver schéma 1 et les choix utilisateur. Voir [configuration](../../CONFIGURATION.md).
- Pas de secrets, données utilisateur, URL HLS signées ou logs privés dans les sources, tests ou livraisons. Ne pas modifier le système de l'utilisateur.

## Suite de la consolidation

Voir [roadmap](../../ROADMAP.md), seule référence pour les étapes futures. Besoin prioritaire : affecter chaque instance de lecteur (Twitch, vidéo, futur lecteur musical) aux sorties PipeWire existantes, sans créer ni administrer de bus. L’interface de sélection et les affectations persistantes sont livrées en v0.5.16 dans [audio](../../AUDIO_ROUTING.md), à qualifier réellement sur le poste. Le routage stéréo vers medias a été observé pour Twitch en v0.5.15. Pas d'anticipation d'OBS/YouTube.

## Validation

[QA](../../QA.md) décrit les recettes actuelles ; [VALIDATION](../../VALIDATION.txt) rapporte les tests réellement exécutés. Les tests Node et Python ne démontrent ni chargement QML ni rendu. Les limites et choix historiques détaillés sont conservés dans [l'ancienne passation](../v0.5.10/PROJECT_CONTEXT.md), non normative ; consulter le changelog pour le détail d'une évolution. Ne pas extrapoler les contrôles réellement rapportés à tout le runtime. La recette réelle v0.5.16 doit confirmer la persistance, deux destinations indépendantes et la négociation des canaux ; aucune preuve matérielle déduite des tests locaux.

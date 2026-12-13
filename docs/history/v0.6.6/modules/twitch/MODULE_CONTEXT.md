# Module Twitch Favoris — état v0.6.3.6

## v0.6.3.6 · Contrôleur du chat Twitch

TwitchChatController.qml gère la réception locale. Il réévalue le canal après 300 ms, désactive la réception locale pour le compte connecté et pendant un changement de compte, puis ignore les lignes obsolètes. Les insertions précèdent la suppression du message le plus ancien. La vue choisit entre le modèle du shell et chatMessages. Un échec permanent ne déclenche pas de boucle de relance.

## v0.6.3.5 · Contrôleur de lecture Twitch

TwitchPlaybackController.qml reçoit la chaîne, la qualité, le profil, le chemin du worker, le widget et ses sorties. Il possède le MediaPlayer, le processus de résolution, les délais et les mesures de démarrage. frameConfirmed déclenche la mémorisation par les favoris. TwitchStats conserve le compteur FPS actif uniquement à l’ouverture et demande les lignes au contrôleur via statistics().

## v0.6.3.4 · Contrôleur des favoris Twitch

TwitchFavoritesController.qml possède la sélection, les profils, le tri, la minuterie de 60 s et la préférence TwitchPlayback par widget. La page appelle initialize après restauration du dashboard, cancelResume au démarrage manuel et rememberPlayback à la première image. Elle traite playRequested, stopRequested et la confirmation de suppression. Les vues continuent à utiliser les alias de la page.

## v0.6.3.3 · Limites de déplacement des statistiques

Le déplacement des statistiques tient compte du zoom du dashboard et de celui du widget. Le panneau peut atteindre les quatre bords de la zone vidéo.

## v0.6.3.2 · Gestes Twitch

FavoritesPage superpose TwitchFavoriteDrawer au rectangle de TwitchChat, saisie comprise. Le masque du tiroir global exclut le haut du chat actif après conversion des coordonnées. Les 36 premières unités logiques détectent un glissement descendant. Un PointHandler passif ferme la grille lors d’un appui extérieur sans consommer le geste. Le panneau statistique convertit les dimensions du popup dans le repère du widget mis à l’échelle.

Les valeurs passent de 14 à 18 px, le titre de 18 à 23 px, les en-têtes de 15 à 19 px et la note de 13 à 17 px. Faire glisser le titre dans toute direction. Dans le tableau, commencer horizontalement pour déplacer le panneau ou verticalement pour faire défiler les lignes. Le déplacement reste borné à la vidéo.

## v0.6.3.1 · Reprise et tiroir des favoris Twitch

Au lancement, chaque widget Twitch Favoris de la page active reprend son dernier live encore en ligne. Sinon il choisit le premier favori confirmé en direct dans l’ordre enregistré. Sans direct confirmé, il attend une sélection manuelle. Un changement de page ou une action manuelle annule la reprise en attente.

La première image valide mémorise le login dans audio.ini, groupe TwitchPlayback, clé wid. Le premier lancement utilise la sélection existante si aucune lecture n’a encore été mémorisée. Les états inconnus sont ignorés. Aucun changement de schéma du dashboard ni nouvel accès réseau.

Pour déplacer les statistiques, faire glisser leur titre. Le corps reste défilable. Les gestes extérieurs restent disponibles, y compris le balayage de page. Fermer avec le bouton ou Échap. Les valeurs passent de 12 à 14 pixels logiques.

TwitchChat fournit le rectangle disponible à TwitchFavoriteDrawer. La grille réutilise orderedChannels, ProfileAvatar et updateState. La poignée seule interprète les glissements verticaux. Le composant reste indépendant de son ancrage pour permettre ultérieurement un autre emplacement. Aucun réglage gauche ou centre dans cette version.

## v0.6.3.0 · Prototype Twitch faible latence

Le processus de résolution existant exécute native_favorites.py relay au lieu de resolve pour Low et Ultra. Il ouvre un seul flux avec le profil Twitch faible latence de Streamlink, une distance de deux segments et la transmission progressive des segments. twitch_relay.py sert les octets MPEG-TS au MediaPlayer existant via HTTP local. Aucun lecteur MPV embarqué.

Le contrôleur invalide la génération avant l’arrêt du processus. Un changement de chaîne ou de qualité repart du profil choisi. Une erreur, une sortie du relais ou 15 s sans image après affectation de la source déclenchent un seul passage en HLS direct pour cette lecture. La résolution garde son délai de 35 s. Les reprises du lecteur direct restent bornées. Passer sur une autre page ne coupe pas le live.

Dans les statistiques vidéo, vérifier « Transport ». Streamlink · 2 segments indique le relais. HLS direct · repli indique un échec du relais. Le débit vers Qt mesure les octets transmis localement sur des intervalles d’au moins deux secondes. Il ne mesure pas la capacité réseau. Les journaux de chronométrage indiquent transport=streamlink, fallback ou direct.

## v0.6.2.5 · Attente de la première image

Pendant l’attente de la première image, waiting_video relève toutes les cinq secondes le statut Qt, le tampon, la position, les pistes, le compteur de signaux vidéo et les dimensions du récepteur. video_received clôt la mesure. Une taille connue ne garantit pas la réception d’une image. Les durées de démarrage ne mesurent pas la latence du direct.

## v0.6.2.4 · Diagnostic Twitch

TwitchPlayerView héberge TwitchStats.qml. PlaybackStats.js lit le MediaPlayer et la sortie déjà présents. Le compteur se déconnecte à la fermeture. Aucun second flux, proxy, appel réseau de diagnostic ou changement de schéma. Les chronomètres restent dans FavoritesPage.qml.

Les FPS reçues comptent les signaux du récepteur vidéo Qt. La seconde valeur est la cadence nominale. Le tampon est un pourcentage Qt. Le débit déclaré décrit la vidéo. Les dimensions de rendu précèdent le découpage du zoom. La fenêtre Qt et la zone vidéo sont mesurées en pixels logiques. L’identifiant local est le wid. La session de jeu Twitch, la latence diffuseur, les pertes, le débit réseau et la bande passante restent n/d faute de mesure fiable.

La recherche commence immédiatement si le résolveur est libre. Low Latency demande une analyse initiale de 1 Mio au premier essai et conserve la taille automatique aux reprises. Ultra conserve 512 Kio et Stable les réglages Qt par défaut. Le profil choisi dans Studio s’applique au prochain lancement du flux. Une analyse plus courte peut manquer des informations. En cas de coupures, comparer avec Stable. Aucun gain sur le direct ne peut être garanti.

**v0.6.2** · Le bouton Retirer et la ligne explicitement ciblée au clavier passent par requestFavoriteRemoval. Une chaîne en lecture ne suffit pas à armer Suppr. Le focus dans le chat ou le champ de saisie conserve l’édition de texte. Éviter les répétitions clavier. Le worker natif reçoit le login capturé. Le choix « Ne plus afficher » requiert une réponse positive sans le canal dans la liste retournée. Le chat, OAuth et le lecteur gardent leurs cycles de vie.

**v0.6.1** · Seules les statistiques changent de propriétaire QML. Le chat reste hors supervision périodique. Voir le [contrat des collecteurs](../../../../../core/MODULE_CONTEXT.md).

**v0.6.0** : frontières Python extraites sans modifier les workers, leurs paramètres ni leurs contrats. `backend/twitch_transport.py`, `backend/chat_auth.py` et `backend/backend_protocol.py` sont les services communs ; `collector.py` reste le point d’entrée système/Twitch, `chat.py` le point d’entrée EventSub. [Contexte backend](../../../../../backend/MODULE_CONTEXT.md).

**v0.5.17.4** : `ChatDraft.js` calcule les bornes UTF-16 pour supprimer en une action les emojis courants (et variantes) au curseur, conserve la suppression d’une sélection, sans toucher aux touches physiques. Le clavier conserve ses emplacements, 162 px max, fond 60 %, touches 88 % au repos, modes actifs en accent. `keyboardVisible` relayé vers le shell pour masquer l’indicateur pendant la saisie. Aucun changement des workers, verrous, envoi ni lecteur. Recette réelle requise. [Schéma de l’effacement](../../../../images/architecture/28-effacement-unicode.svg).


**v0.5.17.3** : géométrie explicite de l’overlay, sans dépendance de dimension à la police des réactions ; trois rangées stables et changement de mode sans recréation des touches. Aucun changement de `ChatComposer`, du worker, des fonctions d’édition, des thèmes ou du lecteur. Test Qt avec surveillance des warnings dès l’instanciation ; vérifier sur le poste.

**v0.5.17.2** : `ChatComposerBar` en pied du chat et `VirtualKeyboardOverlay` en bas de la vidéo (largeur de `videoPaneWidth`, alpha du fond 82 %). Vues sans Process, `ChatComposer` conserve l’unique worker d’envoi, identité et contrôles ; texte et reply restent liés au compte/canal. DeckButton et tokens, aucun dialogue modal de composition. [Schéma](../../../../images/architecture/26-chat-clavier-overlay.svg).

**v0.5.17.1** : import QtQml explicite dans `RoutedAudioOutput` pour corriger l’erreur de chargement `Non-existent attached object` signalée sur Arch. Contrats, cycle de vie, lecteurs et commandes inchangés ; démarrage à confirmer.

**v0.5.17** : Commandes Qt logiques par wid dans le mixeur/tiroir via le registre transitoire des véritables AudioOutput. Le writer Twitch préserve ses préférences ; le mute volontaire reste distinct du blocage. Pas de nœud PipeWire artificiel ni de nommage natif garanti. [Architecture](../../../../images/architecture/23-commandes-lecteurs-mixeur.svg). Runtime à qualifier.

**v0.5.16** : Route persistante par wid via le store et inspecteur ; aucune modification des lecteurs, du nom natif ou du contrôle MPRIS/Twitch. [Contrat audio](../../../../contracts/audio-service.md).

**v0.5.15** : Routage par widgetId ; la contrainte du widget unique reste. La barre et le démarrage de lecture écrivent userMuted, distinct du blocage de route, sans changer l’alias audioController ni le lecteur. Aucun changement du compte, du chat ou de la qualité.

**v0.5.14** : le lecteur Qt reçoit explicitement le service de routage et utilise `RoutedAudioOutput` pour le rôle `twitch`. Aucun nouveau lecteur, changement de volume, de gestes, de MPRIS/OAuth ou de persistance. Voir [prototype](../../../../AUDIO_ROUTING.md).

État v0.5.12.1 : les réponses HTTP en erreur sont fermées lorsqu’elles sont consommées (retry, statut, refus, badges) ; celles propagées restent sous la responsabilité du caller. Aucun changement de compte, verrous, scopes, retry, lecteur ou UI Twitch hors dialogue Comptes. Les repères de versions ci-dessous décrivent les évolutions historiques, non la version courante.

**v0.5.9 — Comptes et intégrations.** Base exclusive v0.5.8 ; v0.5.1 reste figée. Studio Minimal ajoute le quatrième onglet Comptes, navigation Twitch/YouTube puis OBS Studio/Autres outils ; seul Twitch est implémenté, les autres panneaux sont informatifs. `core/TwitchAccount.qml` est un service unique ; `backend/twitch_account.py` expose uniquement l’identité vérifiée via OAuth validate, les droits lecture/écriture et le code utilisateur temporaire. Réutilise `chat-token.json` existant, fichier 0600, et `twitch.json` sans migration ni modification du schéma 1. Connexion/changement via code d’appareil, annulation et actualisation ; déconnexion locale confirmée, sans révocation distante. Configuration initiale de l’application Twitch (si absente) reste `python3 backend/configure_twitch.py`. Les deux workers EventSub sont suspendus durant une mutation et reprennent après vérification ; le lecteur reste actif. Verrous compte, workers et refresh ; un envoi déjà commencé peut se terminer avant le changement, les nouveaux sont bloqués. Le composeur affiche le pseudo et exige l’identité vérifiée ; `chat_send.py` refuse un identifiant attendu différent du jeton. Brouillon/réponse effacés lors d’un changement de compte ; aucun envoi automatique. Aucun nouveau paquet. Tests OAuth simulés ; rendu QML, autorisation réelle et reconnexion Wayland à vérifier.

**v0.5.8** : Chat interactif Twitch Favoris : bouton Écrire un message en pied de chat, popup de saisie avec clavier AZERTY tactile (majuscules, chiffres, symboles), raccourcis emoji/emotes, appui long ou clic droit sur un message pour répondre/réagir/copier. Les réactions sont des réponses avec emoji/emote à confirmer, pas des réactions natives attachées au message. EventSub conserve le vrai message_id et le nom du parent ; envoi Helix via un worker ponctuel distinct, entrée JSON sur stdin, user_id issu du jeton, validation du login, limite 500 caractères et réponse is_sent. Aucun renvoi automatique, aucun écho local, brouillon conservé en cas de refus et effacé au changement de chaîne ; résultat obsolète ignoré. Le chat autonome et TwitchPage restent en lecture seule et affichent les réponses. L’autorisation historique lecture seule reste valide ; pour écrire, arrêter EdgeDeck puis lancer python3 backend/chat.py authorize --write et relancer EdgeDeck. Scopes user:read:chat + user:write:chat ; aucun scope de modération ni catalogue personnel d’emotes. Aucun paquet supplémentaire, schéma 1, lecteur unique inchangé. Runtime QML/Wayland et OAuth réel non validés.

**v0.5.7** : Barre Twitch ancrée à Y=0 au bord du widget (au lieu de 14 px avec une bande de 18 px et la barre à taille normale) ; espace sous barre réduit à 1 px. La bande globale conserve sa hauteur, sauf priorité tactile à la barre ancrée visible dans son empreinte : les 3 px supérieurs du canvas restent réservés aux gestes globaux, le reste de la bande hors barre est inchangé. Le bouton Overview se décale à gauche si son emplacement chevauche la barre. Nouveau booléen local `twitchToolbarEnabled` (true par défaut) dans Studio → Pages et widgets → Twitch Favoris → Inspecteur → Twitch View — Barre flottante. Désactivée, elle reste masquée même après tap ou modification, menus fermés et espace chat libéré ; le lecteur continue. Réactivation ou changement de contour, opacité, latence, thème effectif réaffiche la barre sur la page active, relance 1500 ms hors ancrage et conserve l’ancrage. Le curseur d’opacité transmet un aperçu temporaire au dashboard pendant le glissement, suspend le cooldown, sauvegarde au relâchement/au clavier et efface l’aperçu en quittant l’édition. Le reset local réactive la barre. Schéma 1, aucun nouveau paquet, pas de changement de lecteur, services ou Audio. Runtime QML/Wayland non validé. `DashboardStore.twitchToolbarPreview` est une valeur transitoire, non sérialisée ; `WidgetHost` transmet uniquement celle de son widget. `shell.qml` calcule les rectangles des barres ancrées actives et les transmet à `DrawerLogic.topGestureAllows/overviewButtonX`. Le `containmentMask` QtObject des deux MouseArea de la bande utilise ces rectangles ; les autres surfaces restent intactes.

**v0.5.6** : Le menu « … » se ferme au clic/tap hors de son panneau dans le widget Twitch : une MouseArea temporaire au-dessus de la barre et sous les menus consomme ce premier clic, sans déclencher le contrôle sous-jacent. Les gestes globaux prioritaires restent hors de cette couche. Le cooldown de 1500 ms reprend hors ancrage ; en ancrage, la barre reste visible. Studio → Pages et widgets → Twitch Favoris → Inspecteur → Twitch View — Barre flottante : contour extérieur et opacité du fond (0–100 %, défaut 90 %, pas 1 %, aperçu passif pendant le glissement, sauvegarde au relâchement/au clavier, reset local). L’opacité ne touche ni les boutons, ni les icônes, ni le contour ni le fondu d’automasquage. Migration du réglage global `twitchToolbarShowBorder` de v0.5.5 vers la propriété locale du widget existant ; une valeur locale explicite prévaut. La nouvelle propriété `twitchToolbarOpacity` et le contour sont normalisés et stockés par widget ; schéma 1 conservé. Aucun changement de lecteur, services, géométrie, ancrage, Audio ou dépendance. Runtime Qt/Wayland non validé.

**v0.5.5** : Barre Twitch ancrée remontée : seul le padding décoratif peut chevaucher la bande de gestes globale. La position Y est calculée à partir du bord inférieur de cette bande dans les coordonnées du widget, moins le padding responsive, avec un minimum de 1 px et un bornage au widget. Avec une bande de 18 px et la barre à taille normale, Y passe de 22 à 14 px ; l’écart sous la barre passe de 4 à 2 px (10 px récupérés au total). Hors ancrage, la position minimale et le cooldown de 1500 ms sont inchangés. Nouveau réglage global `twitchToolbarShowBorder` (true par défaut) dans Studio → Réglages globaux → Boutons, aperçu passif et reset de famille. Il masque uniquement le contour extérieur de la barre, en mode flottant et ancré, sans modifier le fond, les boutons, leur taille ni les gestes. Schéma 1, aucun nouveau paquet. La zone globale de gestes reste réservée ; le rendu tactile réel est à confirmer.

**v0.5.4** : Barre Twitch responsive : ancrée, elle reste entièrement dans le chat (marges de 8 px lorsque possible) et se recalcule au changement de split. Largeur maximale 472 px ; sélecteur visible si les éléments tiennent à leur taille normale (414 px utiles au minimum, dont 110 pour le sélecteur). Sinon, les six boutons et la poignée restent visibles dans une barre compacte de 300 px maximum. En dessous de 300 px utiles, boutons, poignée, marges, espacements et hauteur diminuent proportionnellement. Les menus gardent jusqu’à 340 px et se décalent vers la gauche si nécessaire ; le menu Réglages donne accès aux favoris lorsque le sélecteur est masqué. Hors ancrage, la barre reprend la largeur historique et le délai de 1500 ms (mode compact aussi si le widget lui-même est trop étroit). Aucun changement du lecteur, du store, du schéma, des services ni de Studio. Les boutons conservent leurs actions et identifiants. Le menu ouvert est fermé lors du passage en compact.

**v0.5.3** : Ancrage magnétique de la barre Twitch au relâchement de la poignée : position à 24 px au plus du bord supérieur autorisé et recouvrement d’au moins 60 % de la plus petite largeur (barre/chat). La barre se centre au-dessus du chat avec bornage au widget ; les six points prennent la couleur d’accent. `chatAnchored` mémorise l’intention pendant la vie du widget ; `toolbarPinned` est actif uniquement si le chat est visible. Le timer de 1500 ms est arrêté en ancrage ; tap vidéo ne masque pas la barre ancrée, mais ferme les menus. Déplacement hors zone ou masquage du chat réarme le délai ; réafficher le chat sans déplacement restaure l’ancrage. Changement de split suivi automatiquement ; page inactive et Overview masquent toujours la barre. Aucun changement de lecteur, services, Studio, Audio, schéma ou dépendance. Runtime tactile à confirmer.

**v0.5.2** : Barre Twitch déplaçable par poignée à six points (28 × 40 px), position temporaire par instance et bornée au widget sous la bande globale. Automasquage après 1500 ms libres, chat affiché ou masqué, fondu 180 ms et entrées désactivées dès le masquage. Tap vidéo pour afficher/masquer ; le premier tap ferme les menus ouverts. La minuterie est explicitement relancée après les interactions, arrêtée pendant les menus, boutons, volume, pan, pincement, split, swipe et déplacement. Les menus suivent la barre et s’ouvrent au-dessus si nécessaire. L’en-tête du chat ne réserve de place que lorsque la barre visible recouvre sa zone haute. Aucun changement de lecteur, services, API Twitch, Studio, Audio ou schéma 1. La position reste en mémoire uniquement durant la vie du widget.

**v0.4.3** : `EdgeCommandIcon` applique taille 75–125 % et teinte choisie sur les commandes/chevron, avec `Tokens.iconPath` pour variantes de traits fins/épais (12 SVG à contour, deux couleurs d’origine) ; play/stop pleins gardent leur silhouette. Le chemin continue à être résolu dans `pages/`, aucune nouvelle lecture ou action. Avatars et emotes inchangés.

## Périmètre et interfaces

`pages/FavoritesPage.qml` reste le point d'entrée de `WidgetHost` et la façade des vues. Propriétés publiques `theme`, `activePage`, `navigation`, `ownChatChannel`, `ownChatModel`, `ownChatStatus`, `latencyProfile` inchangées. État de lecture, favoris, timers, profil Helix, volume, modèles et workers ne sont pas dupliqués. Les cinq vues sont des enfants directs permanents (aucun Loader de lecteur). Leur propriété `page` reçoit la façade de la page. Ne pas s'appuyer sur des IDs internes d'un autre fichier. `page.iconSource()` reste dans `pages/` afin de résoudre les SVG existants.

| Demande | Fichier principal |
|---|---|
| Barre, boutons, géométrie et icônes | `TwitchToolbar.qml`, `DeckIconButton.qml` |
| Menu favoris, taille des lignes | `TwitchFavorites.qml`, `ProfileAvatar.qml` |
| Réglages, qualité, volume | `TwitchSettings.qml`, `DeckButton.qml` |
| Vidéo, pinch et surface de pan | `TwitchPlayerView.qml`, `../../core/VideoPan.js`, `../../core/VideoPanGesture.qml` |
| Réception et historique local | `TwitchChatController.qml` |
| Affichage et gestes du chat | `TwitchChat.qml`, `../../core/ChatMessageContent.qml`, `../../core/ChatGesture.qml` |
| Lecture HLS, reprise et mesures | `TwitchPlaybackController.qml` |
| Tri et profils | `TwitchFavoritesController.qml` |
| Split et auto-hide | `../../pages/FavoritesPage.qml` |
| Résolution, stockage, statut | `../../backend/native_favorites.py`, `favorites.py`, `favorite_profiles.py` |

## Invariants

- Un MediaPlayer, un AudioOutput, un VideoOutput, quatre workers Process (profils, état, résolution, chat) et un worker ponctuel d’envoi et un modèle local par instance existante. Pas de nouveau lecteur à l'Overview ; le live continue hors page. Profils de latence appliqués à la prochaine source. Volume persistant, mute temporaire.
- Tri d'affichage live/inconnu/offline stable, sélection par login, actualisation 60 s lorsque la page est active ; aucune erreur Helix assimilée à offline. Avatars désaturés et liste 36 px, sélecteur 40 px.
- Barre flottante max 472 × 48 px, boutons max 40 × 40 px, SVG 20 px, durée 180 ms, auto-hide 1500 ms avec ou sans chat hors ancrage explicite (v0.5.3) ; menus/gestes suspendent l'expiration. Chat masqué sans déconnexion, ancien split et zoom conservés. Une zone Pages reste disponible.
- Zoom 1×–4× (ou minimum cover plus élevé), axes débordants uniquement, clamp et ancrage focal. Conserver le geste Overview et le swipe horizontal sans débordement. Pas de nouvel appel Twitch/API, pas de secrets.
- Les trois chats partagent les mêmes composants ; ne pas corriger le chat Favoris isolément si la logique est commune.

Tests : `./scripts/test-module.sh twitch`, puis `./scripts/test.sh` pour livraison. Recette réelle : `docs/QA.md`. Les vues déplacées et les alias sont vérifiés statiquement, pas encore sous Qt/Wayland.

Depuis 0.4.1 : lire `design/MODULE_CONTEXT.md` (chemin depuis la racine) avant une modification visuelle. Les tokens communs et composants visuels sont utilisés progressivement ; ne pas modifier les variantes locales ni les contrôles/gestes par un changement graphique. La palette reste dans `core/Layout.js`. Exécuter également `./scripts/test-module.sh design`.

Depuis 0.4.2 : Les fonds des commandes `DeckButton`, `DeckIconButton` et du sélecteur utilisent la forme et le style globaux ; état, icônes, taille et lecteur restent inchangés.

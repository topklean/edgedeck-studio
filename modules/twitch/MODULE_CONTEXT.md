# Module twitch

## Responsabilité
Favoris, lecture, chat et compte Twitch.

## Points d’entrée
pages/FavoritesPage.qml, TwitchFavoritesController.qml, TwitchPlaybackController.qml, TwitchChatController.qml. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Lecteur unique et continu ; compte unique, verrous, contrôle identité ; 100 messages max, pas de relance infinie ni envoi automatique.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/twitch/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh twitch` ; suite complète avant livraison. Recette réelle si impact runtime.

## Préparation alpha.1 — état courant

`ShellRoot` possède un `TwitchFavoritesService` unique, transmis par `WidgetHost` à chaque `FavoritesPage`. `TwitchFavoritesState` contient l'unique projection des favoris, sélection persistée, profils, tri et état d'opération ; un worker état, un worker profils, un timer 60 s (au moins une page active). Aucune requête concurrente de même type ; réponses profils associées à la révision de la liste. La persistance et les identités restent sous l'autorité du backend verrouillé ; aucun changement CLI/schéma.

`TwitchFavoritesController` par widget conserve la reprise et `playbackChannel`, distinct de `selected`. Ajout/sélection réussi déclenche la lecture uniquement chez le demandeur ; les autres instances voient les données, sans changer de lecteur. Suppression/chargement ne modifient ni média ni canal actif, même sans favori. Le chat et sa saisie suivent le canal de lecture, avec repli sur la sélection avant toute lecture. Qualité, retries, pan et mémorisation de première image utilisent le canal de lecture. Stop reste accessible sans favori. Studio reste passif.

Tests hors interface PASS ; suite composants Qt (incluant le nouveau test multi-instance), lint et INI déclarés PASS par l’utilisateur ; smoke SKIP accepté sans Sway/swaymsg. Recette Twitch réelle non exécutée. VERSION 0.6.8-alpha.1 ; voir DEV_STATE.md et docs/QA.md. Les nombres de workers historiques de la référence v0.6.6 ne s'appliquent plus à ce lot.

## Reprise alpha.2 — partielle

Le compte existant expose `follows` ; compléter les autorisations dans Studio, puis lancer manuellement l’import dans les réglages Twitch. Le service favoris partagé réutilise le worker état (`import`, ID du compte vérifié) ; aucune activation du lecteur. `followed_channels.py` récupère toutes les pages avant `favorites.transact`, qui conserve ordre/groupes et exclusions. Le worker profils traite les lots de 100 sans collecteur supplémentaire. Qualification Qt/Quickshell et réelle restante.

## Reprise 0.6.8 — widget dédié partiel

`widgets/TwitchFavoritesWidget.qml` consomme le service unique et enregistre uniquement les listes actives ; aperçu Studio sans enregistrement ni chargement d'images. Le shell dirige les clics directs vers le `FavoritesPage` historique par `updateState("select", channel)`, sans second lecteur. Le worker profils enrichit la réponse existante de category/viewers. Aucun groupe ou tri configurable ajouté. Qt/recette réelle restant à qualifier.


0.6.9 : la projection native inclut groupes et lignes, en plus de channels/selected. Le service unique applique les opérations d’organisation JSON, sans nouveau worker. FavoriteView.js calcule les sections/tri/filtre sans mutation. Le widget dédié émet ses préférences locales, gère sélection et confirmation, profil minimal et drag manuel. Le lecteur historique n’est pas modifié.

Correctif visuel 0.6.9 : `TwitchFavoritesWidget` réutilise DeckButton et EdgeButtonFace pour les contrôles, thème effectif et overlay de la fenêtre pour les réglages (560 px max, 48 px champs/options). Pas de changement de logique métier. Tests statiques PASS ; suite composants Qt et recette globale acceptées ultérieurement (voir DEV_STATE).

Complément 0.6.9 : gestion explicite depuis Studio avec le widget en managementMode, chargement local si nécessaire et commandes transactionnelles existantes. Aucun client actif de profils ajouté, aucune lecture, aperçu canvas passif.

Clôture 0.6.9 : correctifs ciblés de libération des clients/demandeurs à la destruction ; recette R01–R10 acceptée globalement, gate 77 (dérogation limitée au lot 1). Aucun contrat, collecteur, lecteur ni stockage changé par la clôture.

Lot 2 (conception uniquement) : [frontière des services partagés](../../docs/contracts/modular-boundaries.md#m05--services-partag%C3%A9s-et-ressources). La lecture historique, les transactions globales et les préférences individuelles restent distinctes ; aucun changement de service, worker, compte ou stockage.

## Lot 7 — M05 clos sous dérogation limitée

`updateState` renvoie une acceptation booléenne jusqu’au shell. Le succès de la transaction puis la première image restent distincts. Pour select, le service contrôle la présence du login et sa concordance avec la réponse. Une liste désactivée appelle detach sans arrêter le worker commun. Le lecteur historique conserve son cycle hors page. Une réponse profils mal formée conserve la dernière projection avec statut inconnu. Voir [recette](../../docs/QA.md).

Le service fournit stateAvailable, canUpdate() et profilesReady() (révision et liste courantes). Le shell appelle requestLive(channel) sur la page du lecteur, qui vérifie disponibilité, appartenance et direct. Les contrôles utilisent canUpdateFavorites. Conserver stateWorker pour compatibilité historique uniquement. Un changement de service détache l’ancien demandeur et annule la reprise en attente sans changer playbackChannel. La liste active s’abonne au nouveau service. Le gestionnaire libère sa demande à la fermeture sans s’inscrire à la collecte.

## Lot 16 — politique historique de préférences

[TwitchPreferences.js](TwitchPreferences.js) porte les quatre règles pures (présentation des favoris, contour/opacité/activation de barre, profil de latence), sans service, compte, dépendance Core ou état mutable. Les consommateurs historiques restent derrière LayoutOptions/Layout ; aucun changement de signature, défaut, borne, schéma, wid ni de rôle de store. Le repli du contour global reste assuré à la lecture par le validateur Core pour le lecteur historique uniquement. Pas de nouveau manifeste : Twitch natif, reprise élargie pour l'interface Core/Studio. Régression `node tests/test_twitch_preferences.js`, modules core/twitch/studio et gate ; [recette](../../docs/QA.md#lot-16--migration-ciblée-des-préférences-twitch). Retour arrière par revert, sans migration.

## Évolution ciblée 0.6.9 — widget Twitch et chat agrandi permanent

Sur branche `feature/widget-twitch` (régime global, fusionnée dans `main` le 2026-12-22 sur accord du mainteneur) : libellé catalogue de `kind: 'favorites'` renommé en `Twitch` (`kind` inchangé, schéma 1 préservé). Suppression de la bascule d'immersion (`immersive`, `setImmersion`, `immersionButton`/`immersionControl`) dans `FavoritesPage.qml`, `TwitchToolbar.qml`, `TwitchPlayerView.qml` et `TwitchChat.qml` : le chat et la vidéo conservent en permanence l'état agrandi (`radius: 0`, `border.width: 0`, sans `chatHeader`, `minChatWidth` à 180, 5 commandes dans `Tokens.twitchToolbarLayout`). `ChatComposer` est déplacé en enfant direct de `chatPane` (`radius: 0`, trait de séparation haut 1 px uniquement et ligne d'aide/compteur retirée dans `ChatComposerBar`) afin que le bloc de saisie occupe toute la largeur du panneau chat bord à bord, boutons clavier et envoyer conservés. Validation isolée Python/Bash/AST/SVG PASS (`./scripts/test.sh` SKIP 77 sans `node`) ; aucun journal JS/Qt6 individuel communiqué.

## Évolution 0.6.10 — multi-comptes Twitch et favoris affiliés par compte (en cours sur `feature/twitch-multi-account`)

- Stockage multi-comptes privé `twitch-accounts.json` (`chmod 600`, reprise non destructive de `chat-token.json`), favoris affiliés par compte `favorites-<user_id>.json` (copie non destructive de `favorites.json` pour le compte historique uniquement ; nouveaux comptes initialisés à vide).
- `TwitchFavoritesService.forAccount(accountId)` crée paresseusement une instance par compte sur demande ; `chat.py --account`, `chat_send.py`, `followed_channels.py`, `favorite_profiles.py --account` et `collector.py` (`by_channel` en un lot Helix) isolent jetons, favoris, chat et statistiques par compte.
- Gestion des favoris déplacée dans `Studio → Comptes → Twitch` (par carte de compte) ; sélecteur **Compte Twitch** (`StudioTwitchAccountProperties.qml`, rôle schéma 1 facultatif `twitchAccountId`) ajouté sur tous les widgets Twitch (`favorites`, `twitch_favorites`, `twitch`, `chat`, `viewers`, `peak`, `average`, `duration`, `streamtitle`), avec sélection par défaut automatique lorsqu'un seul compte est configuré.

# Module twitch

## Responsabilité
Multi-comptes Twitch, favoris affiliés par compte, lecture vidéo unique, chat EventSub, envoi interactif et préférences pures.

## Points d’entrée
`pages/FavoritesPage.qml`, `widgets/TwitchFavoritesWidget.qml`, `TwitchFavoritesService.qml`, `TwitchFavoritesState.qml`, `TwitchFavoritesController.qml`, `TwitchPlaybackController.qml`, `TwitchChatController.qml`, `ChatComposer.qml`, `TwitchPreferences.js`, `FavoriteView.js`.

## État courant et invariants

- **Lecteur unique et continu** : un seul `FavoritesPage` (`kind: 'favorites'`, libellé `Twitch`, `single: true`). `TwitchFavoritesController` sépare `playbackChannel` de `selected` ; ajout/sélection déclenche la lecture uniquement chez le demandeur ; chargement/suppression/import n’interrompent jamais le lecteur. Chat et vidéo sont en état agrandi permanent (`radius: 0`, `border.width: 0`, `minChatWidth: 180`, 5 commandes dans `TwitchToolbar`, `ChatComposer` pleine largeur bord à bord).
- **Multi-comptes & favoris affiliés** :
  - `core/TwitchAccount.qml` expose `accounts` (stockage privé `twitch-accounts.json` `chmod 600`, reprise non destructive de `chat-token.json`) et `effectiveAccountId(requestedId)` (sélection automatique par défaut lorsqu’un seul compte est configuré).
  - `ShellRoot` possède un unique `TwitchFavoritesService`, qui instancie paresseusement des états par compte via `forAccount(accountId)` (`favorites-<user_id>.json`, copie non destructive de `favorites.json` pour le seul compte historique). Un worker état + un worker profils + un timer 60 s par compte actif ; réponses profils liées à la révision de la liste ; une réponse mal formée conserve le cache avec statut inconnu.
  - Les 9 widgets Twitch (`favorites`, `twitch_favorites`, `twitch`, `chat`, `viewers`, `peak`, `average`, `duration`, `streamtitle`) portent le rôle schéma 1 facultatif `twitchAccountId` (sélecteur dans `studio/StudioTwitchAccountProperties.qml`).
- **Organisation & gestion Studio** : groupes personnalisés, tri/filtre/recherche/drag/sélection multiple (`FavoriteView.js`), préférences persistantes par `wid` (`favoritePrefs`, police 12–32 px). Gestion globale déplacée par compte dans `Studio → Comptes → Twitch` (`managementMode: true`, aucun lecteur ni collecte de profils en Studio ; aperçus canvas 100 % passifs).
- **Chat & préférences pures** : 100 messages max, pas de relance infinie ni envoi automatique, vérifications d’identité `expected_user_id` sur `chat_send.py`, suspension des workers chat pendant une mutation de compte sans couper la vidéo. [TwitchPreferences.js](TwitchPreferences.js) porte les 4 règles pures derrière `LayoutOptions`/`Layout`.

## Validation et archives
`./scripts/test-module.sh twitch` ; suite complète avant livraison. Recette réelle si impact runtime. Historique antérieur : [archive v0.6.10](../../docs/history/v0.6.10/modules/twitch/MODULE_CONTEXT.md) · [référence v0.6.6](../../docs/history/v0.6.6/modules/twitch/MODULE_CONTEXT.md).

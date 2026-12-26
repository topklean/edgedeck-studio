# Module `twitch`

## Points d’entrée
`pages/FavoritesPage.qml`, `widgets/TwitchFavoritesWidget.qml`, `TwitchFavoritesService.qml`, `TwitchFavoritesState.qml`, `TwitchFavoritesController.qml`, `TwitchPlaybackController.qml`, `TwitchChatController.qml`, `ChatComposer.qml`, `TwitchPreferences.js`, `FavoriteView.js`.

## État & invariants
- **Lecteur unique** : un seul `FavoritesPage` (`kind: 'favorites'`, `single: true`) ; séparation `playbackChannel`/`selected` ; chat + vidéo agrandis permanents bord à bord ; zéro interruption de lecture lors des imports/suppressions.
- **Multi-comptes & favoris affiliés** : `TwitchAccount` (`twitch-accounts.json` `0600`) + `TwitchFavoritesService` unique dans `shell.qml` (`forAccount(id)` sur `favorites-<uid>.json`, `reloadAllForProfile()` au changement de profil) ; `twitchAccountId` sur les 9 widgets Twitch ; gestion déplacée dans `Studio → Comptes → Twitch` (aperçus Studio 100 % passifs).
- **Chat & préférences** : 100 messages max, `expected_user_id` sur `chat_send.py`, préférences pures dans `TwitchPreferences.js` et `FavoriteView.js`.

## Validation
`./scripts/test-module.sh twitch` · archive : [backup 0.6.10](../../docs/history/v0.6.10-full-2026-12-26/modules/twitch/MODULE_CONTEXT.md).

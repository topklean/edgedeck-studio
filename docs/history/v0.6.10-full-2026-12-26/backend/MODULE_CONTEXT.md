# Module backend

## Responsabilité
Workers Python isolés, transport HTTP/WebSocket, authentification locale privée, collecte système/Twitch/OBS et sélecteurs locaux.

## Points d’entrée
`profile_paths.py`, `profiles.py`, `profile_transfer.py`, `collector.py`, `monitoring.py`, `system_io.py`, `backend_protocol.py`, `twitch_transport.py`, `chat_auth.py`, `twitch_account.py`, `chat.py`, `chat_send.py`, `favorites.py`, `native_favorites.py`, `followed_channels.py`, `favorite_profiles.py`, `obs_config.py`, `obs_stream.py`, `pick_image.py`, `export_dashboard.py`, `music_library.py`, `icon_themes.py`, `icon_theme_catalog.json`.

## État courant et invariants

- **Protocole & isolation** : CLI et JSON-lines stricts (`backend_protocol.emit` refuse les flottants non finis) ; workers non importés comme services croisés ; verrous fichier et fichiers privés en mode `0600` (aucun secret dans logs, stdout ou `dashboard.json`).
- **Twitch multi-comptes et favoris par compte** :
  - `chat_auth.py` / `twitch_account.py` : stockage multi-comptes privé `twitch-accounts.json` (`chmod 600`, reprise non destructive de `chat-token.json`), opérations `status`, `add`, `authorize [user_id]`, `disconnect [user_id]`.
  - `favorites.py` / `native_favorites.py` / `followed_channels.py` / `favorite_profiles.py` : fichiers isolés `favorites-<user_id>.json` (`--account <user_id>`), recopie non destructive de `favorites.json` pour le seul compte historique, import Helix paginé atomique avec exclusions par ID, organisation transactionnelle (`organize()`) et profils par lots de 100.
  - `chat.py` / `chat_send.py` / `collector.py` : chat EventSub `--account <user_id>`, envoi ciblé par `expected_user_id`, collecte Helix groupée multi-comptes (`by_channel`).
- **OBS WebSocket v5** : `obs_config.py` (`obs.json` `chmod 600`, `auto_reconnect`, `reconnect_attempts` `0–99`) et `obs_stream.py` (connexion persistante unique, polling scènes/objets/filtres/stream + commandes `set_scene`, `set_scene_item`, `toggle_scene_item`, `set_source_filter`, `toggle_source_filter`, `reconnect` via `stdin`).
- **Sélecteurs locaux Studio** : `pick_image.py` (images `.jpg`/`.jpeg`/`.png`, mémoire dans `image-picker.json`) et `export_dashboard.py` (export JSON schéma 1 atomique via `stdin` sans secrets, mémoire dans `export-picker.json`).
- **Profils de configuration, migration & transfert (Lots A + B)** : `profile_paths.py` (résolveur lecture seule `studio_config_dir()` / `accounts_config_dir()` avec repli historique sans `profiles.json`), `profiles.py` (`init`, `list`, `switch`, `create`, `clone` sélectif, `rename`, `delete`, `inspect`, `transfer --stdin`) et `profile_transfer.py` (copie/déplacement transactionnel de pages complètes avec M04, widgets individuels avec placement libre `64×18`, comptes Twitch + favoris `0600`, OBS `0600`, playlists + ordre des pistes, copie des réglages globaux). Migration M1 non destructive au premier lancement vers `~/.config/edge-deck-studio/profiles/principal/` (`accounts/` en `0700`, secrets en `0600`, fichiers historiques intacts). Aucun secret émis sur stdout.
- **Thèmes d’icônes de pages** : `icon_themes.py` + `icon_theme_catalog.json` — catalogue des 24 clés sémantiques, thème intégré `builtin` (`studio/icons/pages/*.svg`), premier pack téléchargeable `openclipart-classic` (24 SVG CC0 sur `openclipart.org`, prévisualisation mise en cache dans `$XDG_CACHE_HOME/edgedeck-studio/icon-theme-previews`, installation atomique dans `$XDG_DATA_HOME/edgedeck-studio/icon-themes`), import local de dossiers/archives `.zip` SVG avec validation XML/sécurité stricte (rejet `<script>`, `<foreignObject>`, `<!ENTITY`, `on*`, `javascript:`, path traversal).

## Validation et archives
`./scripts/test-module.sh system` et `./scripts/test-module.sh twitch` ; suite complète avant livraison. Historique antérieur : [archive v0.6.10](../docs/history/v0.6.10/backend/MODULE_CONTEXT.md) · [référence v0.6.6](../docs/history/v0.6.6/backend/MODULE_CONTEXT.md).

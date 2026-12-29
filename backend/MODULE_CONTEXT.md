# Module `backend`

## Points d’entrée
`profile_paths.py`, `profiles.py`, `profile_transfer.py`, `icon_themes.py`, `icon_theme_catalog.json`, `music_worker.py`, `music_library.py`, `music_config.py`, `music_session.py`, `music_playlist_formats.py`, `music_waveform.py`, `music_pickers.py`, `music_thumbs.py`, `music_metadata.py`, `music_index.py`, `music_enrich.py`, `backend_protocol.py`, `monitoring.py`, `collector.py`, `system_io.py`, `twitch_transport.py`, `chat_auth.py`, `twitch_account.py`, `chat.py`, `chat_send.py`, `favorites.py`, `native_favorites.py`, `followed_channels.py`, `favorite_profiles.py`, `obs_config.py`, `obs_stream.py`, `pick_image.py`, `export_dashboard.py`, `tray.py`.

## État & invariants
- **Protocole & isolation** : CLI JSON-lines strict (`backend_protocol.emit`), aucun import croisé entre workers, écritures atomiques, fichiers privés `0600` (`accounts/` `0700`), zéro secret dans stdout/logs/`dashboard.json`.
- **Profils & transfert** : `profile_paths.py` (résolveur lecture seule avec repli historique), `profiles.py` (`init` migration M1 non destructive, `list`, `switch`, `create`, `clone`, `rename`, `delete`, `inspect`, `transfer --stdin`) et `profile_transfer.py` (copie/déplacement atomique pages, widgets grille `64×18`, Twitch/favoris, OBS, playlists, réglages).
- **Icônes de pages & musique** : `icon_themes.py` (pack `builtin` + Openclipart CC0 avec cache aperçu + import local dossier/ZIP + validation XML sécurisée) ; `music_metadata.py` + `music_index.py` + `music_enrich.py` + `music_library.py` (index SQLite WAL incrémental 500K pistes / profondeur 24 / anti-boucle symlinks, heuristiques multi-disques `CD1/Disc 2`, jaquettes embarquées + dossier + `Scans/` + dossier parent borné à la racine, requêtes SQL paginées `query-tracks`/`query-groups`/`query-group-tracks`, enrichissement Internet opt-in par album & empreinte AcoustID/`fpcalc` stocké uniquement en SQLite + cache jaquettes avec clés optionnelles en `accounts/music-enrich-secrets.json` `0600`, configuration bibliothèque partagée par profil `music-library.json`, playlists `.m3u`/`.m3u8`/`.pls`/`.xspf`, Favoris 1-tap, session `music-state.json`, historique `music-history.json`, waveforms WAV/FFmpeg).
- **Twitch & OBS** : multi-comptes `twitch-accounts.json` (`0600`), favoris `favorites-<uid>.json`, EventSub chat + Helix groupé ; OBS WebSocket v5 (`obs.json` `0600`, `obs_stream.py` connexion unique).

## Validation
`python3 -m unittest discover -s tests` · archive : [backup 0.6.10](../docs/history/v0.6.10-full-2026-12-26/backend/MODULE_CONTEXT.md).

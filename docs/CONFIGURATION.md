# Configuration & stockage local — EdgeDeck Studio

> Version compacte. Détail complet archivé : [backup intégral](history/v0.6.10-full-2026-12-26/docs/CONFIGURATION.md). Schéma 1 : [dashboard-schema.md](contracts/dashboard-schema.md).

## Arborescence sur disque
- **Racine profils** : `~/.config/edge-deck-studio/` (surcharge `EDGE_STUDIO_CONFIG`) :
  - `profiles.json` — index des profils et `activeProfileId`.
  - `profiles/<id>/profile.json` — métadonnées non secrètes (`id`, `name`, `description`).
  - `profiles/<id>/dashboard.json` — schéma 1 (pages, icônes, widgets, thèmes, `globalSettings`, M04).
  - `profiles/<id>/studio.ini` — préférences locales Studio (zoom, thème Studio, grille, aimant, colonnes/catalogue repliés, `hoverActionsDelayMs`).
  - `profiles/<id>/playlists/` & `playlist-orders.json` — playlists `.m3u8` gérées et ordre des pistes.
  - `profiles/<id>/accounts/` (`chmod 700`) — `twitch-accounts.json`, `twitch.json`, `favorites*.json`, `obs.json` (tous en `chmod 600`).
- **Ressources partagées inter-profils** :
  - `~/.local/share/edgedeck-studio/icon-themes/` — thèmes d’icônes de pages installés (Openclipart CC0, imports locaux).
  - `~/.cache/edgedeck-studio/` — caches aperçus d’icônes et waveforms audio.
- **Migration M1** : au 1er lancement sans `profiles.json`, la config historique (`~/.config/edge-deck-studio/*` + `~/.config/edge-deck/*`) est copiée non destructivement dans `profiles/principal/` ; les originaux restent intacts en sauvegarde.

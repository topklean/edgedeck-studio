# Changelog — EdgeDeck Studio

> Historique complet des versions `0.1.x` à `0.6.10` sauvegardé dans [docs/history/v0.6.10-full-2026-12-26/CHANGELOG.md](docs/history/v0.6.10-full-2026-12-26/CHANGELOG.md).

## `0.6.10` (actif — `main` `48ec533` + candidat `feat/config-profiles`)
- **Profils de configuration complets** (`feat/config-profiles`) : profils isolés (layout, `studio.ini`, comptes Twitch/OBS `0600`, favoris, playlists), migration M1 non destructive vers « Principal », bascule à chaud B1 avec Undo/Redo conservé par profil, sélecteur d’en-tête H2, clonage sélectif, transfert copier/déplacer d’éléments entre profils (dialogue dédié + raccourcis T1).
- **Icônes de pages & thèmes d’icônes** (`48ec533`) : `pages[].icon` + `pageIconTheme`, icône à droite du titre et sur rail replié `48 px`, clic droit immédiat sur la barre d’actions, pack monochrome intégré (24 SVG), pack téléchargeable Openclipart Classic (24 SVG CC0 avec prévisualisation), import local dossier/ZIP dans *Réglages globaux → Thèmes d’icônes*.
- **Lecteur de musique local** (`d60ba4f`) : `music_player` multi-formats lossy/lossless, playlists standard (`.m3u`/`.m3u8`/`.pls`/`.xspf`) avec tiroir haut→bas, drag & drop ordonné, jaquettes, 7 waveforms modernes scrubbables, sync Deck↔Studio, routage audio individuel.
- **Studio, OBS, Twitch & Audio** : suite OBS WS v5 (8 widgets), `group_frame`, multi-comptes Twitch + favoris par compte, catalogue A+C, inspecteur Option B, scrollbars fines auto-masquées `4–5 px`, jauges audio indexées sur le volume, export JSON, barre d’état avec zoom et statut sauvegarde.

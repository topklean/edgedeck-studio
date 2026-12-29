# Roadmap — EdgeDeck Studio

> Historique détaillé archivé : [v0.8.1](history/v0.8.1/DEV_STATE.md) · [v0.6.10-full](history/v0.6.10-full-2026-12-26/docs/ROADMAP.md) · [modularisation 0.6.9](history/modularisation-0.6.9/docs/ROADMAP.md).

## Jalons
- **0.6.8 – 0.6.11 (clos sur `main`)** : Twitch multi-comptes/favoris par compte, suite OBS WS v5 (`9` widgets dont `obs_scene_grid`), `group_frame`, refonte Studio (catalogue A+C, inspecteur B, rail Pages `48 px`, icônes de pages + thèmes CC0), jauges audio pondérées, lecteur musique local 50K+ SQLite & enrichissement opt-in, profils complets Lots A+B, multi-Deck parallèle & `Périphériques` 2 colonnes, modularisation lots 0–16.
- **0.7.0 – 0.7.6 (clos sur `main`)** : multilangue intégral `system`/EN/FR (Studio + Deck + tray + 16 backends Python), purge code mort (`-379` L), refonte UX Studio indigo-violet & *Hériter du design global* universel (131/131), zoom harmonisé `75–200 %` & avatars profils, aperçus Studio live lecture seule + mode maximisé + 8 sabots interactifs + `WheelHandler` natif, cartes `Périphériques` + renommage inline, drag & drop `Pages` avec fantôme complet & barre horizontale catégories.
- **0.8.0 – 0.8.2 (clos sur `main`)** :
  - `0.8.0` : Elgato Stream Deck Lot 1 MVP (Mini/MK.2/XL/Neo + virtuels, worker HID M06, bus M05 partagé, Undo/Redo en lot), socle plugins unifié M07 (`actions[]`, `plugins/obs_actions/`, découverte opt-in utilisateur, widget Deck `plugin_action` `132` kinds), UX `Pages et widgets` unifiée.
  - `0.8.1` : parité animations drag & drop `Pages` Stream Deck, 20 actions standard Stream Deck + Système (`streamdeck_sysaction.py`), 16 actions OBS WS v5 (`21` actions dans `obs_actions`), UX unifiée **1 widget = 1 action** dans le catalogue Deck + catégorie `OBS Studio` Stream Deck, correctifs `PluginAction.js` M04 et `WidgetHost` `deckStore`.
  - `0.8.2` : support complet **Elgato Stream Deck+** (`4×2` touches `120×120`, 4 molettes rotatives, bande tactile LCD `800×100` 4 zones, 6 actions molette), option **Éteindre tous les Stream Deck** (`sd_sleep` `allDevices`) + **réveil groupé**, documentation active compactée (`2 412` clés `en`/`fr`).
- **0.8.x (ouvert)** : qualification matérielle complète (`smoke` Wayland + `tst_AudioRouting.qml` avec `QtMultimedia`), suivi de [TECH_DEBT.md](TECH_DEBT.md) au fil de l’eau, et refonte UX du lecteur musical ci-dessous.
- **Lot 17 (reporté, non engagé)** : Android Wi-Fi/USB, IPC supplémentaire, renderers alternatifs, plugins tiers.

## Prochaines étapes — Refonte UX du lecteur musical (`music_player`)
- **Lot A — Nettoyage & cohérence de navigation** :
  - Un seul sélecteur de playlists selon la largeur : colonne latérale uniquement sur écran large (`≥ 580 px`, masquer le bouton `↓` et désactiver le tiroir coulissant), tiroir uniquement sur écran étroit (`< 580 px`), avec logique mutualisée entre [MusicPlaylistsSidebar.qml](../modules/music/MusicPlaylistsSidebar.qml) et [MusicPlaylistDrawer.qml](../modules/music/MusicPlaylistDrawer.qml).
  - Clarifier la navigation retour : dans un album/artiste/dossier, un seul bouton `←` en haut à gauche pour remonter d’un niveau ; bouton explicite « Lecture » (ou mini-carte) pour revenir à la vue Lecture en cours (plus jamais deux flèches `←` sur la même barre).
  - Purge des doublons et du code mort : retirer `miniNowPlayingPill` (masqué en Bibliothèque) dans [MusicTransportBar.qml](../modules/music/MusicTransportBar.qml), le bouton grille `22 px` redondant dans [MusicNowPlayingView.qml](../modules/music/MusicNowPlayingView.qml) et la seconde barre d’indexation (`headerIndexBar`) ; harmoniser les actions par ligne entre vue *Pistes* et *Détail album* (`cœur` + `⋯`) ; unifier l’exclusion mutuelle et les marges des overlays (file d’attente, menu piste, genre, playlist cible).
- **Lot B — Confort tactile & lisibilité (Xeneon Edge `1280×360`)** :
  - Rehausser les cibles tactiles à `32–40 px` minimum (poignée du dock flottant élargie à `28–32 px` + bouton « Recentrer » accessible sans double-clic, boutons sidebar/file d’attente/filtres/croix `×` de recherche) et relever les polices trop petites (`≥ 11 px` secondaire, `≥ 13 px` titres).
  - Alléger l’en-tête de la bibliothèque et regagner `~50–60 px` de hauteur utile : sortir le contrôle Zoom `− / +` de la barre permanente et fusionner l’en-tête de la bibliothèque avec le bandeau d’album lorsqu’un groupe est ouvert.
  - Améliorer la vue *Lecture en cours* : titre à `opacity: 0.95` avec ombre douce, pilule translucide derrière les temps écoulé/total, 1er tap sur la pochette = réveil du chrome (2e tap = ouvrir l’album), et option Studio pour activer/désactiver le retournement 3D 30 s.
- **Lot C — Mini-lecteur complet dans la Bibliothèque** :
  - Enrichir la mini-carte en bas de la colonne latérale (ou barre compacte en bas de la bibliothèque) avec **Précédent / Lecture-Pause / Suivant + accès Volume** pour piloter la lecture sans quitter la navigation.

## Contrat transversal Twitch (invariant)
- Multi-comptes privés (`twitch-accounts.json` `0600`), favoris isolés par compte (`favorites-<uid>.json`), sélection par widget (`twitchAccountId`, auto si 1 seul compte).
- Import Helix manuel paginé sans retrait auto ni désabonnement ; exclusions par ID persistantes ; groupes à 1 niveau (`Non classés` protégé) ; gestion déplacée dans `Studio → Comptes → Twitch`.
- Lecteur historique unique (zéro lecture auto à l’import ou dans Studio) ; conservation locale sur erreur API.

## Qualification
Aucune dérogation active. Avant tout refactoring QML structurel : gate compatible `0` ou accord explicite limité ; recette [QA](QA.md) et rollback obligatoires.

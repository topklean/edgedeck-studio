# Roadmap — EdgeDeck Studio

> Historique détaillé archivé : [v0.6.10-full](history/v0.6.10-full-2026-12-26/docs/ROADMAP.md) · [v0.6.10](history/v0.6.10/docs/ROADMAP.md) · [modularisation 0.6.9](history/modularisation-0.6.9/docs/ROADMAP.md).

## Jalons
- **0.6.8 – 0.6.11 (clos sur `main`)** : favoris Twitch partagés + multi-comptes/favoris par compte, suite OBS WS v5 (`9` widgets dont `obs_scene_grid`), `group_frame`, refonte Studio (catalogue A+C, inspecteur B, rail Pages `48 px`, icônes de pages + thèmes Openclipart CC0, export JSON, barre d’état), jauges audio pondérées par volume, lecteur musique local 50K+ SQLite & enrichissement opt-in (`music_player`), profils complets Lots A+B, multi-Deck parallèle & onglet `Périphériques` 2 colonnes, modularisation lots 0–16.
- **0.7.0 – 0.7.6 (clos sur `main`)** :
  - `0.7.0` : multilangue complet (`system` / EN / FR, bascule à chaud Studio + Deck + tray), purge globale du code mort (`-379` L), `./scripts/test.sh` 100 % **PASS**, registre [TECH_DEBT.md](TECH_DEBT.md).
  - `0.7.1` : localisation intégrale Périphériques, UI, services QML et 16 backends Python (`app.ini`).
  - `0.7.2` : refonte UX Studio (palette indigo-violet, panneaux/contrôles modernisés, bibliothèque horizontale, inspecteur enrichi) et option *Hériter du design global* universelle (131/131 widgets).
  - `0.7.3` : zoom Deck harmonisé tous écrans (`75–200 %`, 6 paliers + curseur `5 %`), onglet `Global` déplacé en 1re position, cartes de navigation détachées (`Global`/`Comptes`/`Tiroir`), `StudioComboBox` unifiés, fenêtres de profils alignées thème/zoom `uiScale` + correctif *Cloner*, nouvelle icône profil et photo/icône personnalisée par profil.
  - `0.7.4` : aperçus Studio en direct lecture seule synchronisés avec le Deck + interrupteur Aperçu live + miroir léger vidéo/Twitch, mode aperçu maximisé plein cadre, 8 sabots interactifs centrés sur bordure + `WheelHandler` natif restaurant tous les curseurs Studio, et carte d’origine désaturée/assombrie au drag dans `Pages` (`2 219` clés `en`/`fr`).
  - `0.7.5` : onglet `Périphériques` (cartes agrandies, switch *Mode Deck* déplacé en bas à droite de chaque carte, renommage inline persisté par profil dans `displays.json` et propagé dans Studio & `FloatingWindow`, `2 227` clés `en`/`fr`) + recueil exploratoire `docs/IDEAS.md`.
  - `0.7.6` : drag & drop colonne `Pages` (fond d’origine foncé nuancé non noir + bouton complet transparent ~55 %), barre de défilement horizontale fade-in/out centrée sous les catégories + `DragHandler` main verrouillée, et correctif synchronisation des 8 poignées après drag/resize (dont petits widgets `note`).
- **0.8.0 – 0.8.1 (clos sur `main`)** :
  - `0.8.0` : intégration Elgato Stream Deck (Lot 1 MVP : Mini/MK.2/XL/Neo + virtuels, worker HID M06, bus M05 partagé, Undo/Redo en lot), socle plugins unifié M07 (`actions[]`, `plugins/obs_actions/`, découverte opt-in utilisateur, widget Deck `plugin_action` `132` kinds), UX `Pages et widgets` unifiée (`StudioDragGrip`, `PageReorder.js`), `2 332` clés `en`/`fr`.
  - `0.8.1` : parité animations drag & drop `Pages` Stream Deck, 20 actions standard Stream Deck + Système (`streamdeck_sysaction.py`), 16 actions OBS WebSocket v5 (`21` actions dans `obs_actions`), UX unifiée **1 widget = 1 action** dans le catalogue Deck + catégorie `OBS Studio` Stream Deck, correctifs `PluginAction.js` M04 et `WidgetHost` `deckStore`, `2 397` clés `en`/`fr`.
- **0.7.x (ouvert)** : qualification matérielle complète (`smoke` Wayland + `tst_AudioRouting.qml` avec `QtMultimedia`), suivi de [TECH_DEBT.md](TECH_DEBT.md) au fil de l’eau.
- **Lot 17 (reporté, non engagé)** : Stream Deck, Android Wi-Fi/USB, IPC supplémentaire, renderers alternatifs, plugins tiers.

## Contrat transversal Twitch (invariant)
- Multi-comptes privés (`twitch-accounts.json` `0600`), favoris isolés par compte (`favorites-<uid>.json`), sélection par widget (`twitchAccountId`, auto si 1 seul compte).
- Import Helix manuel paginé sans retrait auto ni désabonnement ; exclusions par ID persistantes ; groupes à 1 niveau (`Non classés` protégé) ; gestion déplacée dans `Studio → Comptes → Twitch`.
- Lecteur historique unique (zéro lecture auto à l’import ou dans Studio) ; conservation locale sur erreur API.

## Qualification
Aucune dérogation active. Avant tout refactoring QML structurel : gate compatible `0` ou accord explicite limité ; recette [QA](QA.md) et rollback obligatoires.

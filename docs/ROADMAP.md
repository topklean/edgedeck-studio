# Roadmap — EdgeDeck Studio

> Historique détaillé archivé : [v0.6.10-full](history/v0.6.10-full-2026-12-26/docs/ROADMAP.md) · [v0.6.10](history/v0.6.10/docs/ROADMAP.md) · [modularisation 0.6.9](history/modularisation-0.6.9/docs/ROADMAP.md).

## Jalons
- **0.6.8 – 0.6.10 (clos sur `main`)** : favoris Twitch partagés + multi-comptes/favoris par compte, suite OBS WS v5 (8 widgets), `group_frame`, refonte Studio (catalogue A+C, inspecteur B, rail Pages `48 px`, icônes de pages + thèmes Openclipart CC0, export JSON, barre d’état), jauges audio pondérées par volume, lecteur musique local (`music_player`), modularisation lots 0–16 et Devices M03.
- **En cours (`feat/config-profiles`)** : profils de configuration complets (comptes inclus), migration M1, bascule à chaud B1, clonage sélectif, transfert copier/déplacer T1.
- **0.7.0 (ouvert)** : qualification complète machine cible (`qmllint`, `qmltestrunner`, `smoke`, `test-release.sh`), fusion des branches de maintenance et suivi de la dette technique ([TECH_DEBT.md](TECH_DEBT.md)).
- **Lot 17 (reporté, non engagé)** : Stream Deck, Android Wi-Fi/USB, IPC supplémentaire, renderers alternatifs, plugins tiers.

## Contrat transversal Twitch (invariant)
- Multi-comptes privés (`twitch-accounts.json` `0600`), favoris isolés par compte (`favorites-<uid>.json`), sélection par widget (`twitchAccountId`, auto si 1 seul compte).
- Import Helix manuel paginé sans retrait auto ni désabonnement ; exclusions par ID persistantes ; groupes à 1 niveau (`Non classés` protégé) ; gestion déplacée dans `Studio → Comptes → Twitch`.
- Lecteur historique unique (zéro lecture auto à l’import ou dans Studio) ; conservation locale sur erreur API.

## Qualification
Aucune dérogation active. Avant tout refactoring QML structurel : gate compatible `0` ou accord explicite limité ; recette [QA](QA.md) et rollback obligatoires.

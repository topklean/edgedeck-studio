# Fiche de reprise — EdgeDeck Studio (`0.6.11`)

> Synthèse de démarrage. Détails : [DEV_STATE.md](../DEV_STATE.md) · Changelog : [CHANGELOG.md](../CHANGELOG.md) · Backup intégral 0.6.10 : [docs/history/v0.6.10-full-2026-12-26/README.md](history/v0.6.10-full-2026-12-26/README.md).

## 1. État Git
- **Dépôt** : `https://github.com/topklean/edgedeck-studio` · **`VERSION`** : `0.6.11` · **Tag** : `v0.6.11` · **Dérogations** : aucune.
- **`main`** : release `0.6.11` (après fusion `feat/devices-tab-columns` `ad3e014`) · **Branche en cours** : aucune (`main` propre).

## 2. Derniers lots livrés (inclus dans `v0.6.11`)
| Branche | Statut | Contenu clé |
|---|---|---|
| `feat/config-profiles` | Clos (`14af99c`) | Profils isolés (comptes inclus), migration M1, bascule à chaud B1, Undo/Redo par profil, sélecteur H2, clonage sélectif, transfert copier/déplacer T1 |
| `feat/music-player-v2` & `50k` & `enrich-online` | Clos (`ab92dca`, `de0b6a6`, `12aade4`) | Lecteur musique 50K+ SQLite, service partagé par profil, vues Albums/Dossiers Grille/Liste + zoom `85–160 %`, enrichissement en ligne opt-in, navigation L3/P3/M1, Shuffle SQLite |
| `feat/obs-scene-grid` | Clos (`3f9ce71`) | Widget OBS `obs_scene_grid` (Matrice de scènes automatique PGM/PRV, `131` kinds natifs) |
| `feat/devices-tab-columns` | Clos (`ad3e014`) | Onglet `Périphériques` 2 colonnes, multi-Deck parallèle par profil, mode fenêtre par défaut non-Edge, zoom/grille par écran, pool stable sans déco Twitch ni perte audio, réglages globaux partagés, auto-masquage indicateurs (`2 s`) |

## 3. Pistes ouvertes (sur demande explicite)
- Qualification complète `0.7.0` (`test-qml.py lint|components|smoke` sur machine cible, nettoyage des suites JS préexistantes et des 5 `SyntaxWarning` de `device_apply.py`).
- Widget quota Google Cloud / Gemini API (Option A, ADC, non démarré).

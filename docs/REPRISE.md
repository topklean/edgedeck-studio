# Fiche de reprise — EdgeDeck Studio (`0.7.4`)

> Synthèse de démarrage. Détails : [DEV_STATE.md](../DEV_STATE.md) · Changelog : [CHANGELOG.md](../CHANGELOG.md) · Backup intégral 0.6.10 : [docs/history/v0.6.10-full-2026-12-26/README.md](history/v0.6.10-full-2026-12-26/README.md).

## 1. État Git
- **Dépôt** : `https://github.com/topklean/edgedeck-studio` · **`VERSION`** : `0.7.4` · **Tag** : `v0.7.4` · **Dérogations** : aucune.
- **`main`** : release `0.7.4` (après fusions `style/page-drag-origin-dim` `bf3b4fa` et `feat/studio-live-preview` `dcb37c1`) · **Branche en cours** : aucune (`main` propre).

## 2. Derniers lots livrés (inclus dans `v0.7.4`)
| Version / Branche | Statut | Contenu clé |
|---|---|---|
| `0.7.4` (`style/page-drag-origin-dim`, `feat/studio-live-preview`) | Clos (`bf3b4fa`, `dcb37c1`) | Aperçus Studio en direct lecture seule synchronisés avec le Deck + interrupteur Aperçu live + miroir léger vidéo/Twitch, mode aperçu maximisé plein cadre, 8 sabots interactifs centrés sur bordure + `WheelHandler` natif restaurant les curseurs, carte d’origine désaturée/assombrie au drag dans `Pages` (`2 219` clés `en`/`fr`) |
| `0.7.3` (`feat/devices-zoom-harmonize`, `feat/studio-global-tab-ux`) | Clos (`778326c`, `744613f`) | Zoom Deck harmonisé tous écrans (`75–200 %`, 6 paliers + curseur `5 %`), onglet `Global` en 1re position, cartes détachées (`Global`/`Comptes`/`Tiroir`), `StudioComboBox` unifiés, fenêtres profils alignées thème/zoom `uiScale` + correctif *Cloner*, icône utilisateur + photo/icône par profil |
| `0.7.2` (`ux/studio-redesign`) | Clos (`aae3226`) | Refonte UX Studio (indigo-violet, cartes Pages miniatures, bibliothèque horizontale, inspecteur 2×2), option *Hériter du design global* universelle (131/131 widgets), suppression des barres verticales d’accent |
| `0.7.0 – 0.7.1` (`feat/i18n`, `chore/dead-code-cleanup`, `fix/qa-green-suite`) | Clos (`5001e28`, `b165954`) | Multilangue intégral EN/FR (`app.ini`, bascule à chaud Studio + Deck + tray + 16 backends Python), purge code mort (`-379` L), QA 100 % PASS |
| `0.6.10 – 0.6.11` | Clos (`ad3e014`) | Profils isolés Lots A+B, Lecteur musique 50K+ SQLite & enrichissement opt-in, `obs_scene_grid` (`131` kinds natifs), multi-Deck parallèle & onglet `Périphériques` 2 colonnes |

## 3. Pistes ouvertes (sur demande explicite)
- Qualification complète `0.7.4` sur machine cible (`test-qml.py lint|components|smoke` et `./scripts/test-release.sh`).
- Widget quota Google Cloud / Gemini API (Option A, ADC, non démarré).

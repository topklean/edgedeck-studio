# Fiche de reprise — EdgeDeck Studio (`0.6.10`)

> Synthèse de démarrage. Détails : [DEV_STATE.md](../DEV_STATE.md) · Backup intégral : [docs/history/v0.6.10-full-2026-12-26/README.md](history/v0.6.10-full-2026-12-26/README.md).

## 1. État Git
- **Dépôt** : `https://github.com/topklean/edgedeck-studio` · **`VERSION`** : `0.6.10` · **Dérogations** : aucune.
- **`main`** : fusion `feat/config-profiles` (base `48ec533`, candidat `774426f`) · **Branche en cours** : aucune (`main` propre).

## 2. Derniers lots livrés
| Branche | Statut | Contenu clé |
|---|---|---|
| `feat/music-player-widget` | Clos (`d60ba4f`) | Widget `music_player` multi-formats, playlists `.m3u8`/tiroir, drag & drop, jaquettes, 7 waveforms, routage audio |
| `style/pages-collapsed-rail` | Clos (`3f5f3ce`) | Rail Pages `48 px` aligné catalogue (sans flyout), bulles haute visibilité |
| `feat/page-icons-themes` | Clos (`48ec533`) | `pages[].icon` + `pageIconTheme`, clic droit barre d’actions, pack intégré + Openclipart CC0 téléchargeable + import local |
| `feat/config-profiles` | Clos (`774426f`) | Profils isolés (comptes inclus), migration M1, bascule à chaud B1, Undo/Redo par profil, sélecteur H2, clonage sélectif, transfert copier/déplacer T1 + compression doc (`-82,6 %`) |

## 3. Validation courante (`8b51947`)
- Python `unittest` : **PASS (`250/250`)** · JS périmètre : **PASS** · AST/JSON/`238` SVG : **PASS** · Quickshell offscreen E2E : **PASS** (zéro `WARN scene`).
- `qmllint`/`qmltestrunner` absents dans le conteneur ; recette matérielle/visuelle sur machine cible : **SKIP** pour `feat/config-profiles`.

## 4. Pistes ouvertes (sur demande explicite)
- **Lecteur musique V2** (`feat/music-player-v2`) : Vague 1 (tags étendus + cache + pochettes embarquées) → Vague 2 (playlists/favoris/tri) → Vague 3 (file « À suivre » + reprise + vues intelligentes) → Vague 4 (menu piste + vue Albums).
- Qualification complète `0.7.0` (`test-qml.py lint|components|smoke`, `test-release.sh`, nettoyage des suites JS préexistantes et des 5 `SyntaxWarning` de `device_apply.py`).
- Widget quota Google Cloud / Gemini API (Option A, ADC, non démarré).

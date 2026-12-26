# Assurance qualité (QA) — EdgeDeck Studio

> Version compacte. Guide détaillé archivé : [backup intégral](history/v0.6.10-full-2026-12-26/docs/QA.md). Détail Qt/QML : [QML_VALIDATION.md](qa/QML_VALIDATION.md).

## Statuts & codes de sortie (stricts)
- **`PASS` (`0`)** : exécuté et réussi.
- **`FAIL` (`1`)** : exécuté et échoué.
- **`SKIP` (`77`)** : outil/environnement absent ou test non exécuté (ne vaut jamais `PASS`).
- **`TIMEOUT`** : délai dépassé.
- Toujours distinguer **défauts préexistants** vs **régressions** ; ne jamais affaiblir une assertion ; les tests statiques/offscreen ne remplacent pas la recette matérielle réelle (écran tactile, Wayland/Niri, PipeWire, OBS, Twitch).

## Commandes de validation
| Niveau | Commande | Couverture |
|---|---|---|
| Ciblé module | `./scripts/test-module.sh <core\|studio\|twitch\|audio\|drawer\|monitoring\|media\|navigation\|system\|design>` | Unitaires Python + JS du module |
| Suite hors-GUI | `./scripts/test.sh` | Python (`unittest`), JS (`node`), `bash -n`, AST/JSON/SVG |
| Plugin M01–M03 | `./scripts/test-plugin <id> --static` | Manifeste, frontières, tests du plugin |
| Gate QML/Qt | `python3 scripts/test-qml.py lint` · `components` · `smoke` *(1 sous-commande à la fois)* | `qmllint`, `qmltestrunner`, fumée Quickshell |
| Offscreen ciblé | `QT_QPA_PLATFORM=offscreen XDG_RUNTIME_DIR=<tmp> quickshell -p <harness.qml>` | Compilation QML + runtime logique sans Wayland |
| Release | `./scripts/test-release.sh` | Validation complète avant tag/release |

## Critères minimaux avant fusion dans `main`
1. Tests unitaires Python et JS du périmètre `PASS` + test de régression ajouté pour toute logique nouvelle.
2. Vérification compilation/runtime QML (gate `0` ou offscreen + recette visuelle/interactive réelle sur machine cible confirmée par le mainteneur).
3. Zéro secret/token dans diff, stdout ou `dashboard.json` ; `figma/` non suivi et intact ; `DEV_STATE.md` et `MODULE_CONTEXT.md` à jour.

# Dette technique & nettoyage — EdgeDeck Studio

> Document lu **uniquement à la demande** (conformément à [DOCS_GUIDE.md](DOCS_GUIDE.md)). Ne pas charger systématiquement en reprise courante.

## 1. Branches prêtes à fusionner dans `main` (v0.6.11)

| Statut | Branche | SHA | Contenu | Validation requise avant fusion |
|---|---|---|---|---|
| Prête (non fusionnée) | `chore/dead-code-cleanup` | `e447564` | Suppression du code mort vérifié (40 fichiers, `-379` L : imports inutilisés, 6 SVG `maximize.svg`, fonctions/signaux/propriétés QML/JS/Python morts, `currentDeck`/`resetChoice`, helpers morts musique/Studio/UndoHistory). | Rebase/merge avec `fix/qa-green-suite` et `feat/i18n` + `./scripts/test.sh` + essai `./launch.sh`. |
| Prête (non fusionnée) | `fix/qa-green-suite` | `8a41cd0` | Remise au vert 100 % de `./scripts/test.sh` (9 suites JS préexistantes réalignées sans affaiblir les assertions) + suppression des 5 `SyntaxWarning` Python 3.14 dans `plugins/devices/device_apply.py`. | `./scripts/test.sh` (`PASS`) + `python3 -W error::SyntaxWarning -m py_compile plugins/devices/device_apply.py`. |

## 2. Code mort & éléments hors flux principal restant à arbitrer

| Statut | Cible | Nature / Raison | Risque | Validation si supprimé |
|---|---|---|---|---|
| À arbitrer | `scripts/test-devices-runtime.py` + `devices-runtime-check.qml` | Harnais Devices runtime hors flux principal (`test.sh` / `test-plugin`), peut être volontaire pour recette manuelle. | Faible | Vérifier qu’aucune doc/script n’en dépend ; `./scripts/test-plugin devices`. |
| À arbitrer | `store-m04.qml` + `scripts/test-store.py` | Harnais historique M04 à la racine du dépôt ; à conserver uniquement s’il est encore appelé par une suite ou un outil de debug. | Faible | Vérifier références dans `scripts/`, `tests/` et `docs/` avant toute suppression. |
| À arbitrer | `backend/chat.py` (`SCOPE`, `WRITE_SCOPE`) | Conservés sur `chore/dead-code-cleanup` car ré-exportés et testés par `tests/test_chat_send.py`. | Faible | Laisser en place sauf refonte des exports OAuth chat. |
| À vérifier après fusions | Symboles orphelins post-fusions (`feat/i18n` + `chore/dead-code-cleanup`) | Nouvelles branches ayant évolué en parallèle depuis `f26d828` (`v0.6.11`) : refaire une passe d’audit rapide après la fusion des 3 branches dans `main`. | Faible | Passe grep imports/fonctions/SVG + `./scripts/test.sh` + `python3 scripts/test-qml.py lint`. |

## 3. Refactoring architecture différé *(au fil de l’eau uniquement)*

Ne traiter ces points **que** lorsqu’un lot fonctionnel retouche déjà le module concerné (zéro refonte gratuite) :

| Priorité | Cible | Constat | Action ciblée | Validation |
|---|---|---|---|---|
| Moyenne | `widgets/MusicPlayerWidget.qml` (~4 490 L) | Fichier monolithique regroupant lecteur, waveform, grille/liste albums, menu contextuel, file « À suivre » et tiroir playlists. | Extraire les sous-vues autonomes (tiroir playlists, file d’attente, menu piste) en composants QML dédiés. | `node tests/test_music_player.js` + `python3 scripts/test-qml.py lint` + essai Deck. |
| Moyenne | `studio/StudioCanvasCatalog.qml` (~2 450 L) | Mélange le canvas d’édition/drag-and-drop et le panneau catalogue latéral. | Séparer `StudioCanvas.qml` (grille/drag) et `StudioCatalogPanel.qml` (rail + cartes). | `node tests/test_studio_catalog.js` + `test_studio_minimal.js` + `qmltestrunner` + `qmllint`. |
| Basse | Props M04 répétitives (`DeckCanvas.qml`, `WidgetHost.qml`, `StudioCanvasCatalog.qml`) | Ajout d’une nouvelle prop `fooPrefs` à chaque nouveau widget M04 (`20+` tests `kind ===`). | Pour les futurs widgets M04, introduire une prop générique `pluginPrefsJson` via table `kind → contract` sans casser l’existant. | `tests/test_widget_contribution.js` + `test_layout.js` + `qmllint`. |
| Basse | Tests statiques par regex sur QML | Fragiles lors de refactorings internes propres (ex. extraction `DeckCanvas.qml`). | Pour les nouveaux lots, privilégier tests logique pure JS/Python + `tests/qml/tst_*.qml` (`qmltestrunner`) ; réserver les regex aux invariants de frontières/sécurité. | `./scripts/test.sh` + `python3 scripts/test-qml.py components`. |

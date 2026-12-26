# Validation Qt 6 / QML / Quickshell

> Version compacte. Guide détaillé archivé : [backup intégral](../history/v0.6.10-full-2026-12-26/docs/qa/QML_VALIDATION.md).

## Commandes (une sous-commande à la fois)
```bash
python3 scripts/test-qml.py lint        # qmllint sur l’arbre QML
python3 scripts/test-qml.py components  # qmltestrunner (tests composants Qt)
python3 scripts/test-qml.py smoke       # démarrage fumée Quickshell
```
- **Codes** : `0` = `PASS`, `1` = `FAIL`, `77` = `SKIP` (outil absent ou headless sans Wayland).
- **Règle** : avant tout refactoring QML structurel, obtenir un gate compatible `0` ou une dérogation utilisateur explicite consignée dans `DEV_STATE.md`.

## Vérification Quickshell offscreen (environnement sans Wayland)
Permet de valider la compilation `Component.Ready`, les liaisons Qt 6 (ex. `font.pixelSize` strictement entiers, `required property`, `FileView.waitForJob()`) et la logique runtime en isolant les répertoires :
```bash
QT_QPA_PLATFORM=offscreen XDG_RUNTIME_DIR=/tmp/qs-run XDG_CACHE_HOME=/tmp/qs-cache \
  timeout 12 quickshell -p <harness.qml>
```
*(Un offscreen `PASS` ne prouve pas la recette visuelle/tactile/PipeWire réelle sur machine cible.)*

# Contexte local — `streamdeck` (M05 / M06)

- **Identité** : module matériel `streamdeck` intégré à `Périphériques` et `Pages et widgets` (aucun onglet supplémentaire dans `StudioHeader`, les 5 onglets natifs restent intacts, aucun `kind` widget).
- **Intégration UX unifiée** :
  - **Onglet `Périphériques`** (`StreamDeckDevicesSection.qml` + `StreamDeckHardwarePanel.qml` dans `plugins/devices/DevicesView.qml`) : détection USB, création/suppression de decks virtuels, sélection matérielle, switch *Actif*, renommage, luminosité `0–100 %`, diagnostic `udev`/dépendances et raccourci *Configurer les touches →*.
  - **Onglet `Pages et widgets`** (`StreamDeckPagesEditor.qml` dans `studio/StudioPages.qml`, sélecteur unifié `StudioHeader`/`StudioPageList`/`shell.qml`) : les Stream Deck actifs (USB + virtuels) apparaissent dans la liste des appareils disponibles ; la sélection affiche les pages internes à gauche, le boîtier LCD interactif au centre et l’inspecteur de touche à droite.
- **Modèles supportés (Lot 1 MVP)** : grilles LCD standard **Mini (`3×2`)**, **Original / MK.2 (`5×3`)**, **XL (`8×4`)**, **Neo (`4×2`)**.
- **Bus d’actions M05 & worker M06** : `runtime/StreamDeckRuntime.qml`, `streamdeck_worker.py` (venv Arch auto-détecté `~/.local/share/edge-deck-studio/streamdeck-venv` + `MockDeck`), `streamdeck_config.py` (`profiles/<id>/streamdecks.json`). Guide : [docs/STREAM_DECK.md](../../docs/STREAM_DECK.md).
- **Validation** : `./scripts/test-plugin streamdeck --static` · `node tests/test_streamdeck.js` · `python3 -m unittest tests/test_streamdeck.py` · `qmltestrunner` (`tst_StreamDeckView.qml`, `tst_DevicesView.qml`).

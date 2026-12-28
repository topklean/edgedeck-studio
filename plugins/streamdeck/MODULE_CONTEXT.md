# Contexte local — `streamdeck` (M03 / M05 / M06)

- **Identité** : extension interne `streamdeck` `1.0.0`, API 1 ([plugin.json](plugin.json)), onglet `streamdeck` (libellé **`Stream Deck`**, ordre 20), aucun `kind` widget.
- **Modèles supportés (Lot 1 MVP)** : grilles LCD standard **Mini (`3×2`)**, **Original / MK.2 (`5×3`)**, **XL (`8×4`)**, **Neo (`4×2`)** + mode **aperçu virtuel Studio** hors matériel.
- **Points d’entrée** : `runtime/StreamDeckRuntime.qml` (singleton `qs.plugins.streamdeck.runtime`, démarré par `shell.qml`), `StudioPage.qml`, `StreamDeckView.qml`, `StreamDeck.js`, `streamdeck_worker.py` (worker HID JSON-lines M06 + `MockDeck` pour CI), `streamdeck_config.py` (persistance atomique `profiles/<id>/streamdecks.json`).
- **Bus d’actions M05 (zéro duplication)** : OBS (scène + feedback `PGM`/`PRV`, toggle source, toggle filtre, macro), Audio PipeWire (mute/unmute + feedback), Musique (`MusicService` play/pause/next/prev), Navigation Deck (page cible, préc./suiv., Overview, Studio) et pages internes Stream Deck.
- **Dégradation gracieuse & Arch Linux** : détection auto d’un venv optionnel `~/.local/share/edge-deck-studio/streamdeck-venv` (ou `EDGE_STREAMDECK_PYTHON`), fonctionnement complet du mode virtuel sans `hidapi`/`Pillow`/`python-elgato-streamdeck`, diagnostic `udev` clair sans modification système automatique. Guide : [docs/STREAM_DECK.md](../../docs/STREAM_DECK.md).
- **Validation** : `./scripts/test-plugin streamdeck --static` · `node tests/test_streamdeck.js` · `python3 -m unittest tests/test_streamdeck.py`.

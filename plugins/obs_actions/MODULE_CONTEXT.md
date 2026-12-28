# Contexte local — `obs_actions` (M01 / M05 / M07)

- **Identité** : extension pilote `obs_actions` `1.0.0`, API 1 ([plugin.json](plugin.json)), contribue 5 actions boutons Stream Deck (`actions[]` M07) sur le service unique M05 `obs` (zéro duplication de connexion WebSocket).
- **Actions fournies** : `obs_actions.source_show`, `obs_actions.source_hide`, `obs_actions.filter_enable`, `obs_actions.filter_disable`, `obs_actions.reconnect`.
- **Inspecteur déclaratif** : tous les champs sont générés automatiquement depuis `params[]` (`obs_scenes`, `obs_sources`, `obs_filters`) dans `StreamDeckPagesEditor.qml`.
- **Validation** : `./scripts/test-plugin obs_actions --static` · `python3 -m unittest tests/test_plugin_registry.py tests/test_streamdeck.py`.

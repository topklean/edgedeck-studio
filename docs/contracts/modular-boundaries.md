# Frontières modulaires M01–M06 (Contrat)

> Version compacte. Spécification exhaustive archivée : [backup intégral](../history/v0.6.10-full-2026-12-26/docs/contracts/modular-boundaries.md).

## Contrat par frontière
| ID | Autorité | Autorisé | Interdit |
|---|---|---|---|
| **M01** | `core/plugin_registry.py` | Déclarer `manifest.json` API 1 (`id`, `apiVersion: 1`, `capabilities`, `contributions`). | Exécuter du code tiers lors de la découverte ; modifier `core/LayoutCatalog.js` depuis un plugin. |
| **M02** | `WidgetHost.qml` | Rendre un widget dans sa cellule `gx/gy/gw/gh` avec contexte explicite et aperçu Studio passif. | Accéder à `root.`/`shell.qml` librement ; démarrer un lecteur/worker en mode aperçu. |
| **M03** | `StudioTabHost.qml` | Ajouter un onglet Studio chargé paresseusement (`Loader` actif seulement si sélectionné et fenêtre visible). | Créer des fenêtres globales ou altérer la palette/zoom Studio. |
| **M04** | `DashboardStore` + `LayoutPersistence.js` | Lire/écrire des scalaires validés dans `pluginSettings` (`version: 1`) pour son propre `wid/kind`. | Lire/écrire les réglages d’un autre `kind` ; stocker des secrets ; casser le round-trip opaque. |
| **M05** | Services `shell.qml` / `modules/*` | Consommer les façades exposées (audio, médias, Twitch, OBS) via signaux/méthodes bornées. | Instancier un second `PwObjectTracker`, `MediaDevices`, lecteur Twitch ou socket OBS. |
| **M06** | `design/` + `backend_protocol.py` | Utiliser `Tokens.js`, `StudioPalette.js`, `EdgeRoundedClip` et workers Python JSON-lines isolés. | Contrôles Qt non habillés ; flottants non finis dans JSON ; secrets sur stdout/logs ; imports croisés entre workers. |

## Tests de frontières
- `python3 -m unittest tests/test_plugin_registry.py tests/test_shell_contracts.py tests/test_backend_boundaries.py`
- `node tests/test_widget_contribution.js tests/test_layout_persistence.js tests/test_studio_tabs.js`
- `./scripts/test-plugin <id> --static`

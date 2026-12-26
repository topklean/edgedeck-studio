# Extensions EdgeDeck Studio — Registre API 1

> Version compacte. Guide complet archivé : [backup intégral](../docs/history/v0.6.10-full-2026-12-26/plugins/README.md).

## Contrat `manifest.json` (API 1)
Chaque extension réside dans `plugins/<id>/manifest.json` et est validée hors ligne par `core/plugin_registry.py` :
- Champs requis : `id` (`^[a-z0-9][a-z0-9_-]{1,31}$`), `name`, `version`, `apiVersion: 1`, `capabilities` (liste), `contributions` (`studioTabs` M03 et/ou `widgets` M02).
- Chemins strictement relatifs au dossier du plugin (aucun `..`, aucun symlink sortant).
- Un manifeste invalide est rejeté sans bloquer le chargement des autres extensions ni de Studio.

## Extensions présentes
- **`devices`** ([MODULE_CONTEXT.md](devices/MODULE_CONTEXT.md)) : onglet Studio M03 `Devices`, singleton `qs.plugins.devices.runtime`, détection multi-backends/EDID/DDC/CI et commandes matérielles réversibles (confirmation 20 s).

## Commandes
- Découverte : `python3 core/plugin_registry.py`
- Création : `./scripts/create-plugin <id>`
- Validation : `./scripts/test-plugin <id> --static` · `python3 -m unittest tests/test_plugin_registry.py`

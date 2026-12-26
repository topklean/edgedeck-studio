# Développement d’extensions (API 1)

> Version compacte. Guide long archivé : [backup intégral](history/v0.6.10-full-2026-12-26/docs/EXTENSION_DEVELOPMENT.md). Registre : [plugins/README.md](../plugins/README.md).

## Création et structure
```bash
./scripts/create-plugin <id>
./scripts/test-plugin <id> --static
```
Structure minimale sous `plugins/<id>/` :
- `manifest.json` (`apiVersion: 1`, `id`, `name`, `version`, `capabilities`, `contributions` M02/M03).
- `MODULE_CONTEXT.md` (périmètre local, contrat, commandes de test).
- Vues QML (`*View.qml`) + éventuel worker Python autonome (protocole `backend_protocol.py`).

## Règles impératives
1. **Isolation** : aucune modification hors `plugins/<id>/` en régime de reprise ciblée ; si une modification partagée est requise, basculer en **régime global**.
2. **Découverte passive** : `core/plugin_registry.py` ne lit que `manifest.json`, jamais de code exécuté au scan.
3. **Design System** : utiliser uniquement `StudioPalette.js` / `Tokens.js` / composants `studio/` ou `design/` ; `font.pixelSize` strictement entiers ; compatibilité thèmes sombres + *Arctic Light*.
4. **Persistance** : paramètres widget via M04 (`DashboardStore.pluginSetting`/`setPluginSetting`), jamais d’écriture directe dans `dashboard.json`, aucun secret dans la config partagée.
5. **Sécurité** : commandes système destructives ou matérielles soumises à confirmation temporisée réversible (modèle `plugins/devices/`).

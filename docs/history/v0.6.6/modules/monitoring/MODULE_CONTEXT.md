# Module Monitoring — état v0.5.11

**v0.6.1** · Les résumés et moniteurs partagent toujours monitoring.py. Voir le [contrat des collecteurs](../../../../../core/MODULE_CONTEXT.md).

**v0.6.0** : frontières Python extraites sans modifier les workers, leurs paramètres ni leurs contrats. `backend/twitch_transport.py`, `backend/chat_auth.py` et `backend/backend_protocol.py` sont les services communs ; `collector.py` reste le point d’entrée système/Twitch, `chat.py` le point d’entrée EventSub. [Contexte backend](../../../../../backend/MODULE_CONTEXT.md).

État documentaire v0.5.11 : implémentation identique à v0.5.10. Les repères de versions ci-dessous décrivent les évolutions historiques, non la version courante.

**v0.4.3** : `monitorUseGlobalDesign` (false par défaut) via propriétés locales du widget. Si vrai et hors tiroir : forme/fond/bordure globaux, sans écrasement des paramètres individuels ; en le désactivant retrouver ces derniers. Seuils, métriques, couleur de mesure et historique intacts. Barres de métriques simples suivent la forme de réglettes.

Collecte centralisée : `backend/monitoring.py`, `backend/collector.py`, `backend/monitor_catalog.json`. Présentation : `widgets/MonitorWidget.qml`, `widgets/MonitorSummary.qml`, `core/MonitorSummary.js`, `widgets/MetricWidget.qml`, `components/MetricCard.qml`. Catalogue/validation `core/Layout.js` ; options `studio/MonitorProperties.qml`, `studio/StudioWidgetProperties.qml`, aperçu `studio/StudioCanvasCatalog.qml`.

Invariants : conserver les deux registres cohérents, valeurs absentes explicites, unités et historiques existants ; aucune donnée fictive en production. Une collecte partagée, sondes réseau externes opt-in, SMART lecture seule sans sudo. Preset ajoute une page sans écraser les autres. Ne pas changer le schéma 1, le mode frameless du tiroir ou le comportement des aperçus.

Tests : `./scripts/test-module.sh monitoring`, puis tests complets. Voir QA pour capteurs matériels et sondes.

Depuis 0.4.1 : lire `design/MODULE_CONTEXT.md` (chemin depuis la racine) avant une modification visuelle. Les tokens communs et composants visuels sont utilisés progressivement ; ne pas modifier les variantes locales ni les contrôles/gestes par un changement graphique. La palette reste dans `core/Layout.js`. Exécuter également `./scripts/test-module.sh design`.

# Module Système — état v0.5.11

**v0.6.1** · metrics et cpuHistory restent accessibles via service. Voir le [contrat des collecteurs](../../../../../core/MODULE_CONTEXT.md).

**v0.6.0** : frontières Python extraites sans modifier les workers, leurs paramètres ni leurs contrats. `backend/twitch_transport.py`, `backend/chat_auth.py` et `backend/backend_protocol.py` sont les services communs ; `collector.py` reste le point d’entrée système/Twitch, `chat.py` le point d’entrée EventSub. [Contexte backend](../../../../../backend/MODULE_CONTEXT.md).

État documentaire v0.5.11 : implémentation identique à v0.5.10. Les repères de versions ci-dessous décrivent les évolutions historiques, non la version courante.

`pages/SystemPage.qml`, `widgets/MetricWidget.qml`, `components/MetricCard.qml`, services et collecteurs existants dans `shell.qml` et `backend/`. Les métriques avancées sont décrites dans `modules/monitoring/MODULE_CONTEXT.md`. Tray : `backend/tray.py`, `assets/tray.svg`, scripts `launch.sh`, `studio.sh`, `overview.sh`.

Invariants : ne pas modifier Niri/Noctalia, ni les permissions ou paquets du système sans demande. Sélection d'écrans et IPC conservés ; pas de seconde instance du dashboard. Pas de données simulées en production.

Tests : `./scripts/test-module.sh system`, puis tests complets et QA réelle.

Depuis 0.4.1 : lire `design/MODULE_CONTEXT.md` (chemin depuis la racine) avant une modification visuelle. Les tokens communs et composants visuels sont utilisés progressivement ; ne pas modifier les variantes locales ni les contrôles/gestes par un changement graphique. La palette reste dans `core/Layout.js`. Exécuter également `./scripts/test-module.sh design`.

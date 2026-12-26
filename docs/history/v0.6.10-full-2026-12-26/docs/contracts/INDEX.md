# Contrats

Les contrats [dashboard](dashboard-schema.md), [widget](widget-interface.md), [backend](backend-protocol.md) et [navigation tactile](touch-navigation.md) décrivent l'existant. Le [contrat audio](audio-service.md) distingue l'existant de la cible proposée, à valider avant implémentation. En cas de divergence, le code de la version courante est la référence pour le comportement actuel ; corriger le document, pas le code implicitement.

Les [frontières modulaires M01–M06](modular-boundaries.md) définies au lot 2 sont des contrats de conception pour les lots autorisés (pas des API disponibles). Ils précisent identité/registre, Deck, Studio, persistance, services et backend/design, avec critères de vérification ; les contrats actuels ci-dessus restent applicables jusqu’à qualification des évolutions.

Le [contrat du registre API 1](../../plugins/README.md) précise la mise en œuvre hors ligne de M01 au lot 3.

[Guide des extensions](../EXTENSION_DEVELOPMENT.md#3-dépendances-publiques--disponible-ou-non) : accès publics et limites actuelles M01–M06, sans nouvelle API ; reprise ciblée activée au lot 15 sous conditions.

Lot 8 — [Deck logique, écran et capacités](deck-target.md), projection en mémoire, lot clos sous dérogation limitée.

# Module monitoring

## Responsabilité
Métriques système et widgets.

## Points d’entrée
backend/monitoring.py, core/DashboardCollectors.qml. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Collecte partagée, valeurs absentes explicites, sondes opt-in, SMART lecture seule.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/monitoring/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh monitoring` ; suite complète avant livraison. Recette réelle si impact runtime.

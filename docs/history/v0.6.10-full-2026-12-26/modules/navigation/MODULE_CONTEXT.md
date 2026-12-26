# Module navigation

## Responsabilité
Swipe, Overview et arbitrage des gestes.

## Points d’entrée
core/Swipe.js, core/SwipeSurface.qml, core/Overview.js, shell.qml. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Suivre le doigt, axe dominant, wrap sans duplication, trois doigts ; conserver lecteurs et arbitrage des gestes.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/navigation/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh navigation` ; suite complète avant livraison. Recette réelle si impact runtime.

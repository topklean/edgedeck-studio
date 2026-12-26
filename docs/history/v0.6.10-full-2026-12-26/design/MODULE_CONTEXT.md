# Module design

## Responsabilité
Tokens, composants visuels et thèmes.

## Points d’entrée
Tokens.js, core/Layout.js, studio/StudioPalette.js. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Pas de mutation des palettes ; variantes et dimensions logiques préservées ; overrides locaux prioritaires, focus et contraste.

## Contrat détaillé
[Référence v0.6.6](../docs/history/v0.6.6/design/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh design` ; suite complète avant livraison. Recette réelle si impact runtime.

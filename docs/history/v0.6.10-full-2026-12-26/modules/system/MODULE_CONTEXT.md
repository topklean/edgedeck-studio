# Module system

## Responsabilité
Collecte système et intégration du poste.

## Points d’entrée
backend/collector.py, shell.qml. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Pas de données simulées ni modification système ; conserver sélection écrans et IPC.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/system/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh system` ; suite complète avant livraison. Recette réelle si impact runtime.

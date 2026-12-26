# Module drawer

## Responsabilité
Tiroir et commandes audio.

## Points d’entrée
core/DrawerGesture.qml, widgets/AudioMixer.qml. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Pas de second service audio ; préserver gestes, sélection explicite vide et mode frameless.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/drawer/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh drawer` ; suite complète avant livraison. Recette réelle si impact runtime.

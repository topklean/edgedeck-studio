# Module media

## Responsabilité
Lecteurs locaux, MPRIS et sorties audio.

## Points d’entrée
RoutedAudioOutput.qml, MediaService.qml, AudioRoutingService.qml. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Vidéo locale en pause hors page ; MPRIS externe ; routes par wid, mute de protection distinct.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/media/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh media` ; suite complète avant livraison. Recette réelle si impact runtime.

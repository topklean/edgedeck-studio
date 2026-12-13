# Module studio

## Responsabilité
Configuration, fenêtre et aperçus.

## Points d’entrée
StudioWindow.qml, StudioHeader.qml, StudioZoomController.qml, StudioPalette.js. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Palette indépendante par défaut ; aperçus store.theme passifs ; quatre onglets, scroll local, zoom 75–200 %, focus et édition clavier.

## Contrat détaillé
[Référence v0.6.6](../docs/history/v0.6.6/studio/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

Complément Waveform : `StudioWaveformProperties` utilise les boutons Studio et le catalogue audio commun ; aperçu statique identifié, sans capture ni activation de lecteur, préférences indépendantes par wid. Dix styles stationnaires et réglages de réactivité, densité, maintien des crêtes, halo et symétrie selon le mode.

## Validation
`./scripts/test-module.sh studio` ; suite complète avant livraison. Recette réelle si impact runtime.

Reprise 0.6.8 : aperçu passif du cache réel de `twitch_favorites` dans StudioCanvasCatalog, sans activation de worker, lecteur ou avatar distant.


0.6.9 : StudioCanvasCatalog transmet les préférences du widget à l’aperçu passif, toujours sans worker, lecture ni avatar distant.

Complément 0.6.9 : StudioFavoriteProperties expose les préférences par wid, dont police 12–32 px. StudioWindow héberge un gestionnaire explicitement ouvert, distinct du canvas, avec service commun, lecture interdite et sans inscription au collecteur de profils.

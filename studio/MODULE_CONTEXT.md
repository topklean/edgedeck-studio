# Module studio

## Responsabilité
Configuration, fenêtre et aperçus.

## Points d’entrée
StudioWindow.qml, StudioHeader.qml, StudioZoomController.qml, StudioPalette.js. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Palette indépendante par défaut ; aperçus store.theme passifs ; quatre onglets natifs, scroll local, zoom 75–200 %, focus et édition clavier.

## Contrat détaillé
[Référence v0.6.6](../docs/history/v0.6.6/studio/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh studio` ; suite complète avant livraison. Recette réelle si impact runtime.

Reprise 0.6.8 : aperçu passif du cache réel de `twitch_favorites` dans StudioCanvasCatalog, sans activation de worker, lecteur ou avatar distant.


0.6.9 : StudioCanvasCatalog transmet les préférences du widget à l’aperçu passif, toujours sans worker, lecture ni avatar distant.

Complément 0.6.9 : StudioFavoriteProperties expose les préférences par wid, dont police 12–32 px. StudioWindow héberge un gestionnaire explicitement ouvert, distinct du canvas, avec service commun, lecture interdite et sans inscription au collecteur de profils.

Clôture 0.6.9 : choix de préférence via l'index transmis par activated, pas l'index courant ; limites et isolation par wid testées. Qt/INI PASS rapportés, recette R01–R10 acceptée globalement ; gate 77 (dérogation limitée au lot 1, voir DEV_STATE).

Lot 2 (conception uniquement) : [frontière Studio et aperçus](../docs/contracts/modular-boundaries.md#m03--core--studio--contributions). Quatre onglets et cycle actuels préservés ; contexte borné, onglets par ID et contributions d’inspecteur restent à qualifier dans les lots dédiés.

## Lot 5 — M03 sous dérogation limitée

StudioWindow lance une fois le validateur M01 à la première ouverture. StudioTabs.js ordonne les déclarations acceptées. StudioHeader expose currentId, garde currentIndex pour compatibilité et défile horizontalement en cas de débordement. Les panneaux natifs restent instanciés. Le changement d’ID remet le viewport à zéro. Le retour sur Pages restaure le focus de sélection.

StudioTabHost charge la vue au premier accès visible et la conserve pendant la vie de la fenêtre. La page reçoit uniquement le [contexte Studio](../plugins/README.md). Aucun changement de l’inspecteur, des aperçus ou du store. Voir [recette M03](../docs/QA.md).

Lot 11 — [frontières publiques et périmètre de reprise](../docs/EXTENSION_DEVELOPMENT.md). Pour une contribution autonome, documenter son propre contexte local ; le cycle de fenêtre, le zoom, le focus et les capacités injectées restent des contrats partagés. Depuis le lot 15, les changements Studio partagés restent soumis à la reprise globale.

Lot 13 — [Devices](../plugins/devices/MODULE_CONTEXT.md) : onglet M03 découvert par manifeste sans modification de l’hôte ; lecture des écrans natifs, association simulée M06 et diagnostic d’écran multi-Deck. Aucun accès au store, aucune mutation de la sélection historique. Lot clos sous dérogation limitée (PR #14, gate 77, recette acceptée globalement).

Lot 12 — [Waveform](../modules/audio/waveform/MODULE_CONTEXT.md) : aperçu exemple statique, inspecteur local via M04, lot clos sous dérogation limitée (gate 77).

Lot 16 — les appels historiques LayoutOptions/Layout de l'inspecteur Twitch restent inchangés ; la normalisation pure relève du [module Twitch](../modules/twitch/MODULE_CONTEXT.md). Aucune modification de Studio ou de ses aperçus ; vérifier la compatibilité des préférences au gate et à la recette.

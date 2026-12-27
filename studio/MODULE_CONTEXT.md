# Module `studio`

## Points d’entrée
`StudioWindow.qml`, `StudioHeader.qml`, `StudioProfileDialog.qml`, `StudioProfileTransferDialog.qml`, `StudioPages.qml`, `StudioPageList.qml`, `StudioPageIconDialog.qml`, `StudioIconThemes.qml`, `StudioIconThemeSettings.qml`, `PageIconLogic.js`, `StudioCanvasCatalog.qml`, `StudioCatalog.js`, `StudioWidgetProperties.qml`, `StudioFold.qml`, `StudioComboBox.qml`, `StudioZoomController.qml`, `StudioPreferences.qml`, `StudioPalette.js`, `GlobalSettings.qml`, `AppearanceSettings.qml`, `DrawerSettings.qml`, `AccountSettings.qml`, `StudioTabHost.qml`.

## État & invariants
- **Profils (H2 / B1 / T1)** : sélecteur actif `studioProfileSelector` remplaçant le titre statique (compact `< 1050 px`), menu déroulant avec compteurs temps réel, bascule en 1 clic, `StudioProfileDialog` (créer, cloner sélectif, renommer, supprimer) et `StudioProfileTransferDialog` (copier/déplacer pages, widgets, comptes, playlists, réglages + raccourcis sur lignes de pages `pageRowTransfer_*` et inspecteur `transferWidgetButton`).
- **Pages & icônes** : liste `224–310 px` avec sélecteur d’écran Deck adaptatif en tête (visible dès `> 1` écran Deck actif : rangée de `StudioButton` basculant automatiquement en `StudioComboBox` thématisée/zoomée si la largeur manque, plus bouton `D1`/`D2` en rail `48 px`), icône à droite du titre, édition inline, clic droit ouvrant immédiatement la barre d’actions au survol (`page-icon.svg` → `StudioPageIconDialog`), drag & drop animé, rail rétractable `48 px` sans flyout avec icône de page (repli `page.svg`) et bulles haute visibilité partagées avec le rail catalogue. Gestionnaire unique `StudioIconThemes` + section *Réglages globaux → Thèmes d’icônes* (`builtin` + Openclipart CC0 + import dossier/ZIP).
- **Canvas, catalogue & inspecteur** : `SplitView` vertical (cadre `64:18` marge `8 px`, catalogue A+C repliable `38 px`, rail 2 blocs `48 px`, recherche sans accents, cartes/dense, prefs `studio.ini`), inspecteur gauche/droite Option B (`StudioFold` + accordéon), scrollbars fines `4–5 px` auto-masquées avec gouttière dédiée, export JSON, barre d’état (zoom + statut sauvegarde), onglets M03 paresseux (`StudioTabHost`).
- **Passivité** : aucun aperçu ne crée de `MediaPlayer`, `Process`, capture audio ou worker réseau.

## Validation
`./scripts/test-module.sh studio` · archive : [backup 0.6.10](../docs/history/v0.6.10-full-2026-12-26/studio/MODULE_CONTEXT.md).

# Module studio

## Responsabilité
Fenêtre de configuration sur écran secondaire, aperçus passifs du thème dashboard, inspecteurs de widgets, gestion des comptes et extensions M03.

## Points d’entrée
`StudioWindow.qml`, `StudioHeader.qml`, `StudioPages.qml`, `StudioPageList.qml`, `StudioCanvasCatalog.qml`, `StudioWidgetProperties.qml`, `StudioFold.qml`, `StudioComboBox.qml`, `StudioZoomController.qml`, `StudioPreferences.qml`, `StudioPalette.js`, `GlobalSettings.qml`, `DrawerSettings.qml`, `AccountSettings.qml`, `StudioTabHost.qml`.

## État courant et invariants

- **Navigation & M03** : quatre onglets natifs (`pages`, `global`, `drawer`, `accounts`) + contributions M03 découvertes une fois via `plugin_registry.py` (`StudioTabs.js`, `StudioTabHost.qml` chargement différé et contexte borné). Palette indépendante `StudioPalette.js`, zoom 75–200 % (`StudioZoomController`), scroll local, focus clavier (`StudioSelectionFocus` restauré après ajout/copie/collage).
- **Pages et widgets** : liste des pages (actions rapides, édition inline, actions de survol différées `hoverActionsDelayMs`, drag & drop animé conservant l’ombre source vide, rail rétractable `38 px` + volet flottant), inspecteur déplaçable gauche/droite, barre de raccourcis canvas (Undo/Redo 10 étapes, suppression, aimant, grille `÷2`/`1×`/`×2`), sélection multiple et drag & drop libre avec poussée en cascade.
- **Inspecteur** : sections `StudioFold` (Option B : en-tête pilule + liseré d’accent + guide vertical `2 px`), barre d’icônes unifiée (Copier, Coller, Tout déplier, Tout replier, Repli auto persisté `inspectorAutoCollapse`, Supprimer destructif en fin de barre), menus déroulants `StudioComboBox`, inspecteurs spécialisés (Monitoring 3 zones + simulation éphémère Deck, OBS scènes/objets/filtres/macros, `group_frame`, Waveform M04, `StudioTwitchAccountProperties` sur les 9 widgets Twitch, `StudioFavoriteProperties`).
- **Comptes, export & barre d’état** : `AccountSettings.qml` gère multi-comptes Twitch + gestionnaire explicite de favoris par compte (`studioFavoriteManager`, passif hors action utilisateur) et configuration OBS WebSocket v5 ; bouton **« Exporter la configuration »** dans `GlobalSettings.qml` (`export_dashboard.py`) ; barre d’état séparée en bas de `StudioWindow.qml` (message, résolution `2560 × 720`, grille, aimant, repli auto, statut d’enregistrement temps réel 3 états).
- **Passivité** : tous les aperçus du canvas utilisent `store.theme` sans jamais démarrer de lecteur, capture audio, worker réseau ou avatar distant.

## Validation et archives
`./scripts/test-module.sh studio` ; suite complète avant livraison. Historique antérieur : [archive v0.6.10](../docs/history/v0.6.10/studio/MODULE_CONTEXT.md) · [référence v0.6.6](../docs/history/v0.6.6/studio/MODULE_CONTEXT.md).

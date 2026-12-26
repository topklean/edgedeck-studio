# Contrat Interface Widget (M02)

> Version compacte. Version longue archivée : [backup intégral](../history/v0.6.10-full-2026-12-26/docs/contracts/widget-interface.md).

## Hôte & cycle de vie
- **`widgets/WidgetHost.qml`** instancie les widgets Deck dans leur cellule `(gx, gy, gw, gh)` sur la grille `64×18`.
- Chaque widget reçoit uniquement son contexte explicite (`theme`, `service`, `store`, propriétés du widget) et ne dépend pas d’accès globaux implicites.
- **Passivité Studio** : dans `StudioCanvasCatalog.qml`, l’aperçu d’un widget ne doit jamais créer de `MediaPlayer`, `Process`, capture audio, socket réseau ou flux distant.

## Contrats visuels & gestes
- Utiliser les tokens `design/Tokens.js` et composants `design/` (`EdgeSurface`, `EdgeRoundedClip`, `EdgeButtonFace`, `EdgeSlider*`), `font.pixelSize` strictement entiers, compatibilité thèmes sombres + *Arctic Light*.
- Tout geste interne (drag de fader, scroll chat, pan/pinch vidéo, tiroir playlists musique) doit arbitrer proprement avec le swipe inter-pages et le tiroir global dans `shell.qml`.
- Les widgets `single: true` (`favorites`, `twitch`) ne peuvent exister qu’en un seul exemplaire par profil ; `backdrop: true` (`group_frame`) se place sur la couche arrière-plan sans collision avec les widgets standard.

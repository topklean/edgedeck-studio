# Design System — EdgeDeck Studio

> Version compacte. Spécification complète archivée : [backup intégral](history/v0.6.10-full-2026-12-26/docs/DESIGN_SYSTEM.md).

## Sources de vérité
- **Deck** : `design/Tokens.js`, `design/EdgeSurface.qml`, `design/EdgeRoundedClip.qml`, `design/EdgeButtonFace.qml`, `design/EdgeSliderTrack.qml`, `design/EdgeSliderHandle.qml`, `design/EdgeStereoMeter.qml`, `design/EdgeCommandIcon.qml`.
- **Studio** : `studio/StudioPalette.js` (indépendant du thème Deck sauf option *Suivre le thème du dashboard*), `StudioControlBackground.qml`, `StudioButton.qml`, `StudioNavButton.qml`, `StudioSwitch.qml`, `StudioComboBox.qml`, `StudioSlider.qml`, `StudioFold.qml`, `StudioSection.qml`, `StudioColorPickerPopup.qml`, `StudioColorField.qml`, `StudioDialogDragHandle.qml`.

## Invariants UI
- **Aucun contrôle Qt natif non habillé** : tout bouton, switch, menu, tooltip ou scrollbar utilise les composants du Design System.
- **Thèmes** : compatibilité obligatoire avec tous les thèmes sombres et clairs (16 thèmes intégrés dont 4 clairs : *Arctic Light*, *Catppuccin Latte*, *Rosé Pine Dawn*, *GitHub Light*, plus thèmes personnalisés JSON `themes.json`). Détection automatique clair/sombre par luminance (`Tokens.isLightTheme` / `ThemeSchema.isLightTheme`), toujours passer par `editorColors.*` / `theme.*`, jamais de couleurs en dur.
- **Typographie** : `font.pixelSize` strictement entiers (`Math.round(...)` si dépendant du zoom).
- **Scrollbars Studio** : largeur `4–5 px`, gouttière dédiée (`8–10 px`, zéro chevauchement), fade-in `110 ms` / fade-out `240 ms` après `450 ms`, opacités discrètes (`0.30` / survol `0.50` / drag `accent` `0.68`).
- **Icônes SVG** : `viewBox="0 0 24 24"`, trait `#e2edf9` `stroke-width="1.8"` pour recoloration `MultiEffect` ; conserver les couleurs d’origine quand un pack d’icônes a `monochrome: false`.

# Design System — état actuel

## Thèmes Studio · v0.6.2.1

Une palette de fenêtre dérive les rôles graphiques à partir des couleurs du catalogue. Le calcul du texte accentué vise un contraste minimal de 4,5 sur les surfaces normales, sélectionnées et survolées, sans modifier l’accent des widgets. Les tests de contraste numérique n’évaluent ni l’opacité des états désactivés ni le rendu des polices. Le zoom du canvas et le zoom des menus dans l’overlay sont appliqués chacun une fois.

## Faders et mesure par canal v0.5.17.6

Les sept sabots existants conservent leurs identifiants, leurs formes et leur course ; retrait des contours/ombres noirs et rail pro dérivé du thème. Nouveau choix opt-in `soft-b` (Épuré — B), rail 14–18 px et poignée compacte. Le vumètre utilise les mesures individuelles de `PwNodePeakMonitor.peaks` et la carte capturée `channels`, avec un seul moniteur par piste visible. FL/FR : deux colonnes de 14 segments, MONO : une colonne M, AUX/surround/inconnu ou mesure incohérente : indisponible. Aucune duplication ni nouveau flux de capture ; garde de compatibilité historique conservée. Schéma 1, routage, volumes, mute et gestes inchangés. Qt/PipeWire réel à qualifier.

![Comparaison A/B](images/architecture/30-mixeur-design-a-b.svg)

![Détail du vumètre](images/architecture/31-vumetre-stereo-detail.svg)

![Reproduction statique approximative du prototype et du choix Studio](images/architecture/32-maquettes-mixeur-studio.svg)

La planche originale du chat est conservée [en historique](images/architecture/history/33-comparatif-six-designs.svg), sans remplacer la spécification validée. Les maquettes sont conceptuelles : couleurs de référence Nord, dimensions proportionnelles ; l’implémentation utilise des colonnes de 6 px espacées de 1 px et un espace fader/mètre de 1 px pour tenir dans la piste minimale de 70 px (48 + 13 + 1 + 8 marges). Les contrôles existants, y compris le mute, ne sont pas redessinés.

Les huit palettes sont définies dans `core/Layout.js` ; `DashboardStore.theme` transmet les options effectives. `design/Tokens.js`, `EdgeSurface`, `EdgeButtonFace`, `EdgeSliderTrack`, `EdgeSliderHandle`, `EdgeAudioMeter`, `EdgeCommandIcon` et `DrawerFlare` mutualisent les décors. Voir [contexte détaillé](../design/MODULE_CONTEXT.md).

Studio conserve `studio/StudioPalette.js` et ses contrôles dédiés ; les aperçus utilisent le thème du dashboard sans créer de lecteur ni moniteur ni modifier de volume réel. Les décorations ne possèdent pas de gestionnaire d'entrée : les gestes restent sous la responsabilité des contrôleurs. Préserver les pixels logiques, les variantes compactes, frameless, les huit sabots et les priorités locales monitoring. Ne pas imposer un nouveau thème ou modifier le design des autres widgets pendant une évolution ciblée. Tester `./scripts/test-module.sh design` et le périmètre concerné.

# Widgets — contrat actuel

`core/Layout.js` décrit les types et options ; `widgets/WidgetHost.qml` choisit le composant, transmet les services, thème, options et état d'activité. `DashboardStore` valide et persiste ; `studio/StudioWidgetProperties.qml` expose les options et `StudioCanvasCatalog` leurs aperçus. Les composants composites peuvent avoir une échelle locale ; les widgets restent identifiés par `wid`.

Le tiroir utilise un montage compatible et transmet `frameless` ; il ne possède pas un second service audio/MPRIS. Préserver les contrôles d'entrée et les signaux de navigation. `FavoritesPage.qml` expose les alias vers ses objets uniques et passe `page` explicitement à ses vues. Ne pas instancier un lecteur en plus pour une miniature, un Overview ou une animation. Préserver le contrat public pendant toute extraction.

Un registre plus déclaratif et des interfaces ciblées sont des propositions de refactoring, pas des API disponibles. Les deux pages Qt reçoivent explicitement `audioRouting` et `widgetId` ; le routage persistant par instance depuis v0.5.16 sont décrits dans le [contrat audio](audio-service.md).

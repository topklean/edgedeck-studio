# Widgets — contrat actuel

`core/Layout.js` décrit les types et options ; `widgets/WidgetHost.qml` choisit le composant, transmet les services, thème, options et état d'activité. `DashboardStore` valide et persiste ; `studio/StudioWidgetProperties.qml` expose les options et `StudioCanvasCatalog` leurs aperçus. Les composants composites peuvent avoir une échelle locale ; les widgets restent identifiés par `wid`.

Le tiroir utilise un montage compatible et transmet `frameless` ; il ne possède pas un second service audio/MPRIS. Préserver les contrôles d'entrée et les signaux de navigation. `FavoritesPage.qml` expose les alias vers ses objets uniques et passe `page` explicitement à ses vues. Ne pas instancier un lecteur en plus pour une miniature, un Overview ou une animation. Préserver le contrat public pendant toute extraction.

Un registre plus déclaratif et des interfaces ciblées sont des propositions de refactoring, pas des API disponibles. Les deux pages Qt reçoivent explicitement `audioRouting` et `widgetId` ; le routage persistant par instance depuis v0.5.16 sont décrits dans le [contrat audio](audio-service.md).

## Préparation M02 sur branche, sans intégration QML

[WidgetContribution.js](../../widgets/WidgetContribution.js) attend exclusivement le résultat validé du [registre M01](../../plugins/README.md). La validation physique des chemins et des collisions natives reste à la charge de M01. Le JSON utilisateur ne doit jamais fournir directement ce registre.

- `resolveWidget(registry, kind, surface)` retourne une définition avec chemin relatif à la racine du projet ou null. Les surfaces admises sont `deck` et `preview`. L’aperçu exige un fichier explicitement déclaré. Le tiroir reste exclu. Une résolution absente ou ambiguë ne doit déclencher aucun chargement.
- `widgetContext(definition, instance, theme, snapshots)` attend des valeurs JSON normalisées par l’hôte. Il copie kind, wid, thème, réglages locaux, activité et projections demandées. Seuls les caches publics metrics et stream sont pris en charge à ce stade. Une capacité manquante ou non prise en charge entraîne un retour null. Un aperçu est toujours inactif. Les objets QML, le store et les commandes restent hors contexte.
- Aucun raccordement de ces fonctions aux vues existantes. La future intégration devra garder les types natifs prioritaires, distinguer mise à jour des données et recréation de la vue, et vérifier les intentions côté hôte. Aucun kind amovible ajouté au schéma 1.

[Test JS](../../tests/test_widget_contribution.js) inclus dans `./scripts/test-module.sh core`. Le test de passage M01 vers M02 requiert Python 3 et Node et laisse les fichiers QML temporaires inertes.

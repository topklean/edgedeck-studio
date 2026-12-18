# Widgets — contrat actuel

`core/Layout.js` décrit les types et options ; `widgets/WidgetHost.qml` choisit le composant, transmet les services, thème, options et état d'activité. `DashboardStore` valide et persiste ; `studio/StudioWidgetProperties.qml` expose les options et `StudioCanvasCatalog` leurs aperçus. Les composants composites peuvent avoir une échelle locale ; les widgets restent identifiés par `wid`.

Le tiroir utilise un montage compatible et transmet `frameless` ; il ne possède pas un second service audio/MPRIS. Préserver les contrôles d'entrée et les signaux de navigation. `FavoritesPage.qml` expose les alias vers ses objets uniques et passe `page` explicitement à ses vues. Ne pas instancier un lecteur en plus pour une miniature, un Overview ou une animation. Préserver le contrat public pendant toute extraction.

Un registre plus déclaratif et des interfaces ciblées sont des propositions de refactoring, pas des API disponibles. Les deux pages Qt reçoivent explicitement `audioRouting` et `widgetId` ; le routage persistant par instance depuis v0.5.16 sont décrits dans le [contrat audio](audio-service.md).

## M02 sur branche — montage par injection

[WidgetContribution.js](../../widgets/WidgetContribution.js) attend exclusivement le résultat validé du [registre M01](../../plugins/README.md). La validation physique des chemins et des collisions natives reste à la charge de M01. Le JSON utilisateur ne doit jamais fournir directement ce registre.

- `resolveWidget(registry, kind, surface)` retourne une définition avec chemin relatif à la racine du projet ou null. Les surfaces admises sont `deck` et `preview`. L’aperçu exige un fichier explicitement déclaré. Le tiroir reste exclu. Une résolution absente ou ambiguë ne doit déclencher aucun chargement.
- `widgetContext(definition, instance, theme, snapshots)` attend des valeurs JSON normalisées par l’hôte. Il copie kind, wid, thème, réglages locaux, activité et projections demandées. Seuls les caches publics metrics et stream sont pris en charge à ce stade. Une capacité manquante ou non prise en charge entraîne un retour null. Un aperçu est toujours inactif. Les objets QML, le store et les commandes restent hors contexte.

[WidgetHost](../../widgets/WidgetHost.qml) conserve son chemin historique pour tout kind de Layout. Hors catalogue et hors tiroir, il instancie [ContributionHost](../../widgets/ContributionHost.qml). Le compositeur fournit contributionRegistry (sortie M01), contributionSettings et contributionSnapshots (JSON public), contributionNavigation (facultatif). Aucun balayage disque par instance. Le shell de production ne fournit encore aucun registre. Le schéma 1 refuse toujours les kinds inconnus. Le cas couvert est un montage en mémoire, sans sauvegarde.

La racine Item déclare `required property var widgetContext` et utilise ses dimensions locales. La vue reçoit une copie réactive et une seule intention `requestPage(delta)`. Seuls +1 et -1 passent au délégué (wid, delta), qui doit contrôler la page, les gestes et l’Overview et retourner true pour accepter. Absence de délégué, vue masquée, désactivée, remplacée ou passive entraînent un refus. Le Deck doit désactiver les interactions pendant l’Overview. Identité, fichier ou surface changés déclenchent un remontage. Les données, le thème et la géométrie seuls conservent la vue. Perte de capacité ou erreur de chargement affiche un tiret. Le QML local reste du code de confiance, sans isolation de sécurité. Racine du projet et registre sont réservés au compositeur.

Le [test JS](../../tests/test_widget_contribution.js) valide aussi le [manifeste de test](../../tests/fixtures/plugins/demo/plugin.json) par M01. Le [test Qt](../../tests/qml/tst_ContributionHost.qml) injecte les champs correspondants et charge la vue de cette fixture sans modifier shell.qml. Les accès spéciaux Twitch restent sur le chemin historique.

Lot 7 en qualification. Pour metrics et stream, widgetContext refuse aussi les valeurs scalaires et tableaux. Les objets JSON publics sont copiés par instance. Seul le producteur valide le contenu métier. Une demande de lecture du widget Favoris ne provoque la navigation que si updateState renvoie true. Ce retour ne garantit ni transaction réussie ni première image.

M05 sur branche. Pour une liste, le délégué du shell utilise uniquement requestLive(channel) du lecteur présent. La page contrôle le direct et délègue la sélection au service partagé. Les vues ne consultent plus les processus. Voir [cycle de vie](../../modules/twitch/MODULE_CONTEXT.md). Aucune de ces commandes n’est ajoutée aux projections JSON des extensions.

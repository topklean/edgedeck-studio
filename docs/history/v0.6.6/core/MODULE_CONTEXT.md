# Core · Contrat v0.6.2.1

**v0.6.2.1** · Le dashboard reste propriétaire de themeIndex. Le dialogue de suppression reçoit les couleurs de la fenêtre appelante. Les nouveaux rôles destructifs sont facultatifs, avec repli sur les couleurs historiques. Les deux préférences Studio ne font pas partie du snapshot.

## Modèle et suppressions

`Layout.js` expose les mêmes variables et fonctions. Les quatre scripts LayoutCatalog, LayoutGeometry, LayoutOptions et LayoutValidation séparent les données, le placement, la normalisation et la validation. Utiliser uniquement la façade depuis les consommateurs. Les imports restent acycliques.

`Deletion.js` capture la révision, le pid, le wid éventuel et la page courante. Une révision différente, une nouvelle cible, une page introuvable, la dernière page ou un store non prêt bloquent la suppression. Le store reste propriétaire des mutations. `deletePage()` accepte aussi un pid explicite pour l’Overview. Une sélection sur une autre page n’est pas supprimée.

`DeletionDialog.qml` gère une demande par fenêtre. Échap et Annuler abandonnent le choix. Les favoris sont identifiés par login et vérifiés à nouveau avant le worker. Le choix de désactiver la confirmation prend effet après retrait du modèle ou réponse positive du worker. Les confirmations sensibles sont exclues. Tester avec `node tests/test_deletion.js` et la [recette](../../../QA.md).

## Collecte héritée de la v0.6.1

Le shell instancie les deux objets une fois, hors de Variants. DashboardRequirements lit le store injecté. Les besoins portent sur toutes les pages. Chaque calcul lit revision pour suivre aussi les modifications à effectif constant.

| Sortie | Condition |
|---|---|
| needsSystem | system, isMonitor ou isSummary |
| needsMedia | media_previous, media_play, media_next, media_controls ou media_info |
| needsTwitch | twitch, viewers, peak, average, duration ou streamtitle |
| needsChat | twitch, chat ou favorites |

DashboardCollectors reçoit uniquement needsSystem et needsTwitch. Les changements pilotent sysProc et twitchProc. Au démarrage, le shell appelle checkCollectors(). Un seul timer vérifie ensuite toutes les 5 s les processus nécessaires qui ne tournent plus. Les commandes restent python3 -u avec monitoring.py ou collector.py twitch. Chaque SplitParser traite une ligne JSON. Une erreur de syntaxe produit un avertissement et conserve la dernière valeur. Une mesure CPU présente, y compris zéro, rejoint les 60 valeurs les plus récentes. L’arrêt ne vide pas les données.

Le shell expose metrics, stream et cpuHistory par alias et conserve needs(kinds), ses quatre indicateurs, l’horloge, le compte et le chat. Aucun accès aux jetons ou à la configuration persistante dans les deux objets. DashboardStore reste seul responsable de dashboard.json. Voir le [protocole](../../../contracts/backend-protocol.md).

Lancer `./scripts/test-module.sh core`, puis `./scripts/test.sh` et `./scripts/test-release.sh`. Le test Qt isolé couvre les besoins. Le premier démarrage réel et les changements de processus nécessitent Quickshell. Voir la [recette](../../../QA.md).

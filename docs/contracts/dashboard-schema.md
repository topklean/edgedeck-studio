# Dashboard — contrat actuel (schéma 1)

v0.6.10 · `pages[].icon` (chaîne facultative `^[a-z0-9][a-z0-9_-]{0,63}$`, défaut `""`) et `globalSettings.pageIconTheme` (chaîne facultative même motif, défaut `"builtin"`) sont ajoutés au schéma 1 sans migration. Les anciens `dashboard.json` sans ces clés restent valides et normalisés sur les défauts ; un thème désinstallé ou une clé manquante replie proprement sur le thème intégré `builtin` dans Studio.

v0.6.2 · `globalSettings.confirmDeletion` est un booléen facultatif du schéma 1. La valeur par défaut est true, y compris si la clé manque ou si son type est incorrect. Seul false désactive la confirmation des suppressions ordinaires. Dans Studio, ouvrir Réglages globaux → Interface Studio → Confirmer les suppressions. Le réglage s’applique aux pages, widgets et favoris. Il ne concerne ni la saisie de texte ni les confirmations de sécurité.

v0.5.17.6 : la valeur `soft-b` est ajoutée à l’énumération existante `sliderHandleStyle`, sans nouvelle clé ni migration. Les sept valeurs historiques et le défaut original restent valides. Une version antérieure peut normaliser B vers Original.

`core/Layout.js` (`validate`, `globalOptions`, définitions/options) et `core/DashboardStore.qml` (`snapshot`, `load`, `save`, setters) sont les références exécutables. JSON : `schemaVersion:1`, `themeIndex`, `globalSettings`, `currentPage`, `pages[{pid,name}]`, `widgets[{wid,pid,kind,gx,gy,gw,gh,...}]`. Les coordonnées sont en cellules ; grille 64 × 18, canvas nominal 1280 × 360. Maximum 32 pages, 128 widgets. Les identifiants sont stables ; une page neuve est vide. Champs et défauts détaillés : [configuration](../CONFIGURATION.md) et code.

Le store est l'autorité des mutations et des snapshots ; ne pas écrire le fichier depuis un inspecteur. Sauvegarde atomique via FileView ; suspendre la sauvegarde automatique sur JSON illisible, conserver l'original. Les aperçus temporaires (ex. opacité Twitch) ne sont pas sérialisés. `drawerAudioSelection`: chaîne vide = automatique ; tableau JSON vide = sélection explicite vide. `audioOrderJson` et `drawerAudioOrder` sont indépendants. Les clés des pistes absentes restent mémorisées.

v0.5.16 : rôle `audioDeviceId` facultatif, normalisé par `Layout.audioDeviceId`, vide par défaut pour ancien JSON et widgets non lecteurs. `DashboardStore.setAudioRoute(wid, id)` refuse un store non prêt, une instance non routable ou une valeur invalide ; une mutation effective incrémente `revision` et appelle la sauvegarde existante. `AudioRoutingService` valide en amont la présence du périphérique pour les nouvelles demandes. Une valeur sauvegardée bien formée mais absente du catalogue reste intacte. Aucune migration de schéma ; sauvegarder le JSON avant rollback.

Dette à traiter ultérieurement : comparer normalisation au chargement et au setter, uniformiser les gardes `ready`, conserver les valeurs valides existantes. Aucune migration ni nouveau rôle en v0.5.11. Une future extension compatible du schéma 1 doit être testée avec anciens layouts et valeurs manquantes.

## Lot 6 — paramètres locaux M04

Lot clos sous dérogation limitée, voir les [preuves de qualification](../VALIDATION.txt). Le format reste au schéma 1. Un widget peut porter un objet facultatif `pluginSettings`. L’exemple ci-dessous concerne uniquement la [fixture M04](../../tests/fixtures/dashboard-m04.json).

```json
{"version":1,"values":{"density":2,"compact":false}}
```

Le propriétaire est défini par le type du widget, la cible par son `wid`. Aucune clé ajoutée au chargement, aucun transfert des rôles historiques ni stockage de secrets. L’absence de clé renvoie `undefined` et le consommateur choisit son défaut local. Un type n’a pas accès aux paramètres d’un autre type. Les règles JavaScript locales de confiance sont fournies par le code appelant, jamais par le fichier. Exemple de contrat pour deux réglages de test :

```js
const contract = {
    kind: "twitch_favorites", version: 1,
    rules: {
        density: x => Number.isInteger(x) && x >= 1 && x <= 4 ? x : undefined,
        compact: x => typeof x === "boolean" ? x : undefined
    }
}
```

Les règles sont pures et idempotentes. Seuls une chaîne, un booléen ou un nombre fini dans la plage sûre sont admis. Une clé commence par une lettre ASCII et peut ensuite contenir lettres, chiffres et underscores. Une règle absente, une exception ou une valeur refusée ne produit pas de mutation. Une version différente, une enveloppe incompatible ou une valeur existante illisible restent opaques. Aucune activation d’extension, lecture de manifeste ou modification du catalogue par ce mécanisme.

### Accès par le store

Le code interne appelle `store.pluginSetting(wid, contract, key)` et `store.setPluginSetting(wid, contract, key, value)`. Par exemple, avec le contrat ci-dessus, `store.setPluginSetting("a", contract, "density", 3)` change seulement la densité de a. L’ajout d’une règle locale ne demande aucun rôle QML. Les clés existantes des widgets natifs gardent leurs setters historiques. Aucun inspecteur ou réglage visible supplémentaire dans ce lot.

La lecture indisponible renvoie `undefined`. Le setter renvoie false sur refus, notamment si la cible disparaît, change de type, si le store devient indisponible ou si la révision change pendant la validation. Une valeur normalisée identique renvoie true sans nouvelle écriture. Une mutation acceptée incrémente la révision et appelle la sauvegarde atomique habituelle. Le retour true indique l’acceptation en mémoire, une erreur de disque reste signalée par le statut du store.

### Frontière de persistance

`Layout.validate` fournit toujours la projection canonique des seuls rôles historiques. Pour un aller-retour, `Layout.readDashboard` sépare cette projection et les données supplémentaires du document dans une chaîne en mémoire. `Layout.dashboardSnapshot` les rejoint à une nouvelle projection par pid et par couple wid/kind, indépendamment de l’ordre. Les lignes supprimées sont omises. Les données supplémentaires ne deviennent jamais des rôles ListModel. Les champs inconnus de la racine, des réglages globaux, pages, widgets, de l’objet JSON valide de favoritePrefs et des paramètres locaux restent des données JSON. L’ancien réglage global twitchToolbarShowBorder reste traité par la normalisation historique.

La conservation est sémantique pour les documents JSON à clés uniques et nombres représentables en JavaScript. Espaces et ordre des propriétés ne sont pas contractuels. Les nombres non finis et entiers hors précision sûre dans les données opaques bloquent la lecture. Un kind inconnu reste refusé par la validation historique. Ne pas réinitialiser une configuration incompatible.

Avant tout essai ou retour à une version antérieure, arrêter le shell et sauvegarder le dashboard. Les anciennes versions peuvent supprimer les champs supplémentaires à la sauvegarde. Restaurer la copie compatible avant leur lancement et conserver séparément l’original.

## Lot 12 — compatibilité Waveform

Le kind natif audio_waveform conserve le champ historique waveformPrefs original dans les données opaques ; le modèle porte une copie de lecture seulement. Les nouvelles préférences scalaires validées utilisent M04 sous pluginSettings (version 1) par wid/kind et priment sur la valeur historique normalisée. En l’absence de préférence nouvelle, fallback historique, puis défaut local. Aucun nouveau champ historique ajouté à la sauvegarde, aucune migration automatique. Un retour vers un catalogue sans audio_waveform exige une copie compatible sans ce kind. Voir [contexte](../../modules/audio/waveform/MODULE_CONTEXT.md).

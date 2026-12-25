# Module core

## Responsabilité
Store, catalogue, géométrie, suppression et orchestration des collecteurs.

## Points d’entrée
DashboardStore.qml, Layout.js, DashboardRequirements.qml, DashboardCollectors.qml, Deletion.js. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Façade Layout.js stable ; store unique, IDs stables, suppression vérifiée par révision et cible ; deux processus hors fenêtres. Collecteurs : rejet JSON non objet et CPU invalide avant publication ; erreurs métier acceptées.

## Contrat détaillé
[Référence v0.6.6](../docs/history/v0.6.6/core/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh core` ; suite complète avant livraison. Recette réelle si impact runtime.

Préparation alpha.1 : la façade ShellRoot expose aussi `twitchFavorites`, unique service de favoris transmis aux widgets. Les autres services, collecteurs et signatures IPC restent inchangés. Voir le contexte Twitch et DEV_STATE.md.

Reprise 0.6.8 : nouveau type de catalogue `twitch_favorites`, non éligible au tiroir ; schéma 1, store et contraintes du lecteur historique inchangés.


0.6.9 : favoritePrefs, rôle scalaire JSON normalisé par LayoutOptions et DashboardStore, persisté par wid (mode, tri, recherche, filtre, replis). Les réglages sont indépendants des groupes/favoris globaux ; aucune migration du schéma.

Complément 0.6.9 : favoritePrefs.fontSize entier 12–32, défaut 14, normalisé et persisté par wid sans changement de schéma.

Lot 2 (conception uniquement) : [frontières Core/Deck/registre/persistance](../docs/contracts/modular-boundaries.md) et [cartographie des couplages](../docs/ARCHITECTURE_TARGET.md). Façades, rôles, schéma et ownership actuels conservés ; l’échec sur kind inconnu reste fail-closed, aucune nouvelle API ni migration.

Lot 3 — [plugin_registry.py](plugin_registry.py) produit le [registre API 1](../plugins/README.md) hors ligne. Lire les kinds dans LayoutCatalog.js sans exécution JS. La validation des manifestes et la résolution de dépendances restent isolées du store et des hôtes. Tests via la suite core.

Lot 6 — [LayoutPersistence.js](LayoutPersistence.js) derrière Layout.js. [Contrat M04](../docs/contracts/dashboard-schema.md) et [régression JS](../tests/test_layout_persistence.js). readDashboard et dashboardSnapshot séparent les rôles connus des données opaques. DashboardStore.pluginSetting et setPluginSetting ciblent un wid et le contrat de son kind. Voir [tests du store](../tests/test_store_settings.js) et [contrôle FileView](../scripts/test-store.py). Ne pas exposer les données opaques aux vues.

Lot 8 — [DeckTarget.js](DeckTarget.js) expose resolveDeck pour une sortie native. [Contrat](../docs/contracts/deck-target.md) testé hors shell, sans accès au store ni activation. Le shell conserve les objets natifs.

Lot 11 — [frontières publiques et périmètre de reprise](../docs/EXTENSION_DEVELOPMENT.md). Registre, catalogue, store et contrats partagés restent sous responsabilité Core ; aucune vue locale ne doit modifier ces fichiers implicitement. Depuis le lot 15, les changements Core partagés restent soumis à la reprise globale.

Lot 12 — kind audio_waveform natif ; lecture du champ historique waveformPrefs sans réécriture, mutations locales M04. Voir [contexte Waveform](../modules/audio/waveform/MODULE_CONTEXT.md).

Lot 16 — les quatre fonctions historiques de normalisation Twitch délèguent à [TwitchPreferences.js](../modules/twitch/TwitchPreferences.js) ; façades Layout/LayoutOptions, validation, store et schema 1 inchangés. Le Core garde l'autorité persistante ; les décisions locales sur préférences n'exigent plus de modifier LayoutOptions. Voir [recette](../docs/QA.md#lot-16--migration-ciblée-des-préférences-twitch).

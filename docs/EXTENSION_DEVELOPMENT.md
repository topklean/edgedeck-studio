# Développement et reprise d’une extension interne

Lot 11 — procédure documentaire. La version de référence reste 0.6.9. Les [règles racine](../AGENTS.md) prévalent ; les [contrats](contracts/INDEX.md) et le code courant déterminent les capacités disponibles. Ce guide n’autorise ni un nouveau pilote ni une modification de contrat.

## 1. Choisir le périmètre avant d’éditer

| Périmètre | Propriétaire et fichiers autorisés selon le lot | Lectures et validation |
|---|---|---|
| Extension locale | `plugins/<id>/` : déclaration, vues, logique, documentation et tests propres. Les tests intégrés existants peuvent être complétés si le lot le prévoit. | Contexte local, manifeste, contrats publics déclarés et scénarios fonctionnels concernés. Commandes ciblées puis intégration globale. |
| Socle partagé | Core, catalogue et registre, hôtes Deck/Studio, store, services, design, backend, Lab, outillage et tests communs. | Contextes de tous les producteurs et consommateurs concernés, usages directs/dynamiques, contrats et régressions transversales. Coordination explicite avant modification. |
| Mixte ou incertain | Toute modification locale qui exige une évolution publique, un kind persistant non supporté, une dépendance nouvelle ou une interaction avec le système. | Arrêter l’élargissement implicite ; identifier l’écart, les consommateurs, risques et qualification requise. Demander l’autorisation si hors lot. |

Un fichier situé dans une extension n’est pas nécessairement local : le manifeste a des identités et des dépendances globales, une API publique consommée ailleurs est partagée. Un import privé vers un autre module n’est pas une dépendance publique. Les exceptions historiques ne constituent pas une nouvelle API.

Exemples de décision (sans créer de contribution) :
- Ajuster le texte d’une vue existante sans service ni changement d’interface : local, vérifier la vue, les tests et les consommateurs ; les lectures globales restent requises à ce stade.
- Déclarer `audio` pour un onglet Studio : M01 peut reconnaître cette capacité, mais M03 ne l’injecte pas. Ne pas contourner l’hôte ; signaler le besoin partagé.
- Changer une signature du store ou un token public : transversal, identifier tous les consommateurs, coordonner le contrat et requalifier le socle selon les impacts.

## 2. Décrire le contexte local

Pour chaque extension durable, créer et maintenir manuellement `plugins/<id>/MODULE_CONTEXT.md` à partir du [modèle](templates/PLUGIN_CONTEXT.md). Les commandes du lot 10 ne le génèrent pas. Garder les détails locaux près des sources ; [PROJECT_CONTEXT](../PROJECT_CONTEXT.md) indexe le socle et le [point d’entrée des extensions](../plugins/README.md). Ne pas créer un contexte fictif pour un pilote absent.

Le manifeste reste l'autorité M01 des identités et dépendances déclarées ; le contexte décrit les usages réels, leurs limites, les contrats et leurs preuves (SHA, dates, résultats, réserves). Déclarer explicitement l’absence de dépendance. Pour une dépendance interextension, indiquer l’ID dans le manifeste, l’interface publique documentée du fournisseur, le sens des appels et le comportement en cas d’absence ; aucune dépendance circulaire ni import privé. Une déclaration validée ne prouve ni disponibilité runtime ni isolation de sécurité.

## 3. Dépendances publiques : disponible ou non

| Frontière | Autorisé par le contrat actuel | Limite à respecter / référence |
|---|---|---|
| M01 registre | Manifeste API 1, IDs, contributions, chemins, dépendances et demandes de services validés hors ligne. | Pas de découverte par exécution QML, pas de chargement automatique de widgets en production. [Registre](../plugins/README.md). |
| M02 Deck / aperçu | `widgetContext` injecté (wid, kind, thème, réglages, preview, active et copies JSON des projections metrics/stream), intention `requestPage(delta)` ±1 sous contrôle de l’hôte. | Montage en mémoire uniquement, aperçu explicite inactif, pas de tiroir, accès direct au root/store ni commande/service natif. Capacités manquantes refusées. [Widgets](contracts/widget-interface.md). |
| M03 Studio | `studioContext` : tabId, copie colors, windowVisible et active ; chargement à la demande. | Aucun service injecté ; une déclaration avec services est indisponible dans cet hôte. Pas de win global, de store ni de double zoom. [Onglets](../plugins/README.md#onglets-studio-m03-sous-dérogation-limitée). |
| M04 paramètres | Store unique, données versionnées par wid/kind et règles locales pures ; API interne `pluginSetting` / `setPluginSetting` pour code autorisé. | Pas d’accès direct au store par les contextes d’extension, ni câblage automatique settings/inspecteur. Kind inconnu toujours refusé : conserver l’original, ne pas réinitialiser. [Schéma 1](contracts/dashboard-schema.md). |
| M05 services | Projections et intentions explicitement fournies par les hôtes ; propriétaires et politique de vie par domaine. | Une capacité reconnue par M01 n’est pas nécessairement injectée ; aucune commande de compte, audio ou lecture ajoutée aux contextes. Ne jamais recréer un service. [M05](contracts/modular-boundaries.md#m05--services-partagés-et-ressources). |
| M06 design/backend | Tokens et composants communs, palette et thème fournis par l’hôte. Les workers existants restent derrière les services. | Pas de palette concurrente, de worker lancé par une vue, ni de secret. [Design](DESIGN_SYSTEM.md), [backend](contracts/backend-protocol.md). |
| Lot 8 cible Deck | Projection JS en mémoire, écran natif, capacité tactile inconnue. | Pas d’API Device injectée dans les contributions, pas de multi-Deck effectif. [Contrat](contracts/deck-target.md). |

Le Lab utilise les mêmes hôtes avec doubles metrics/stream ; ni compte ni matériel réel. La vue doit rester passive en aperçu et ne pas démarrer de lecteur, capture, collecte ou écriture. Si une capacité manque, documenter le refus et rester dans le périmètre, sans inventer d’API. Les signatures ci-dessus résument les contrats, ne les remplacent pas.

## 4. Procédure de reprise

**Régime actif (lot 11 et jusqu’à activation explicite au lot 15).**

1. Vérifier le dépôt exclusif, origin, tête distante, branche, état Git et diffs, protéger les modifications utilisateur. Lire intégralement AGENTS, DEV_STATE et ROADMAP ; vérifier VERSION, lot autorisé et référence acceptée. Une copie API doit vérifier SHA, tree et modes. Voir [Développement](DEVELOPMENT.md).
2. Utiliser PROJECT_CONTEXT pour sélectionner les contextes locaux, manifestes, contrats publics, IDs de FUNCTIONALITIES et tests. Pour une extension, relever également les dépendances directes/transitives et les usages entrants. Comparer les contrats au code ; noter les limites et toute divergence.
3. Définir les fichiers concernés et les interfaces consommées avant modification. En cas d’impact partagé ou de contrat incertain, élargir les lectures et la qualification à tous les propriétaires/consommateurs affectés. N’élargir le lot qu’avec autorisation.
4. Si développement parallèle autorisé, utiliser des branches/worktrees isolés dans le même dépôt. Chaque PR indique base, extension, chemins, contrats et changements partagés éventuels ; coordonner ces derniers, vérifier le diff concurrent et requalifier après intégration. Pas de changement silencieux du socle.
5. Contrôler la base, puis le candidat. Pour une extension existante, employer les [commandes du lot 10](../plugins/README.md#commandes-de-développement) (`test-plugin ID --static`, `test-plugin ID`, `test-contracts`), le Lab et les suites des modules concernés. Pour un refactoring QML, gate préalable 0 ou dérogation explicite strictement applicable. Avant livraison, suite globale et gate/recette adaptés selon [QA](QA.md) et [RELEASE](RELEASE.md). Consigner les résultats réels, les SKIP, le retour arrière et la provenance dans DEV_STATE et le contexte local. Un test local ou un montage ne remplace jamais le gate ni la recette.

**Régime futur (inactif).** Après qualification réelle des contrats, des pilotes Waveform et Devices et de leur coexistence (lots 12–15), le lot 15 doit consigner les preuves, décider explicitement l’activation et modifier AGENTS, le présent guide et DEV_STATE ensemble. Un lot clôturé sous dérogation, un pilote simplement créé ou un gate 77 ne constitue pas cette activation. Sans cette décision, appliquer le régime actif. Une fois activée uniquement, la reprise d’une extension dont le périmètre local est démontré pourra lire les règles racine, l’état global pertinent, le lot autorisé, VERSION, le manifeste, le contexte local et les contrats publics nécessaires, sans recharger systématiquement tout l’historique. Toute dépendance non documentée, impact partagé, divergence, incompatibilité ou preuve insuffisante impose la reprise élargie. Les contrôles Git, l’autorisation de périmètre et les exigences QA/livraison restent inchangés.

## 5. Sortie documentaire du lot 11

- Un nouveau développeur peut trouver le contexte local, identifier les propriétaires et dépendances publiques, distinguer disponibilité réelle et cible, décider si sa reprise est locale ou transversale.
- La procédure maintient le verrou du lot 15 et toutes les exigences de non-régression. Aucun pilote, manifeste, code, test, ressource ou VERSION n’est modifié.
- Contrôler liens/ancres, cohérence des règles, identité des blobs/modes non documentaires, diff et suite globale. Ne pas relancer Qt ou la recette matérielle pour cette seule livraison ; ne pas annoncer un nouveau PASS runtime ni reconduire une dérogation.

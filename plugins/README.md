# Registre des extensions internes · API 1

Depuis la racine du dépôt, exécuter `python3 core/plugin_registry.py`. La commande produit sur stdout un registre JSON en mémoire. Elle lit le catalogue et les manifestes, vérifie les fichiers référencés et laisse les sources QML inertes. Aucun catalogue généré à maintenir dans Git. La commande ne charge aucune vue et n’écrit pas le dashboard. Voir [M01](../docs/contracts/modular-boundaries.md) et [le validateur](../core/plugin_registry.py).

## Commandes de développement

Depuis la racine d’une copie de travail privée, en utilisateur non-root, essayer deux IDs libres. La création écrit dans le dépôt. Réserver ces commandes aux extensions internes de confiance.

```bash
./scripts/create-plugin widget mesure
./scripts/create-plugin tab panneau
./scripts/test-plugin mesure --static
./scripts/test-plugin panneau --static
./scripts/test-contracts
./scripts/test-plugin mesure
./scripts/test-plugin panneau
./scripts/dev-plugin widget mesure --show
./scripts/dev-plugin preview mesure --theme 7 --show
./scripts/dev-plugin tab panneau --theme 2 --show
```

- `create-plugin widget|tab ID` crée uniquement `plugins/ID/plugin.json` et une [vue modèle](../scripts/templates). L’ID sert aussi de kind ou d’ID d’onglet initial. Le widget réutilise sa vue passive pour l’aperçu. Aucun service demandé. La création refuse un dossier existant et retire ses propres fichiers en cas de rejet M01. Un onglet valide peut apparaître au prochain démarrage de Studio.
- `dev-plugin MODE CLÉ` reprend les options du [Lab](../lab/README.md). Utiliser le kind pour widget et preview, l’ID de l’onglet pour tab. Sans `--show`, le montage est hors écran.
- `test-plugin ID` cible le **dossier**. Avec `--static`, seul M01 est contrôlé, y compris les dépendances, collisions et fichiers déclarés. Sans cette option, chaque widget, aperçu déclaré et onglet est aussi monté séparément hors écran. Les réglages éventuels ne sont pas montés. Une autre extension rejetée sans lien avec la cible ne bloque pas ce test.
- `test-contracts` lance la suite core hors interface, y compris le registre complet, les contrats widget et Studio, le Lab et les commandes. Les tests de création utilisent des dossiers temporaires. Python 3 et Node.js sont nécessaires pour tout exécuter.

Codes de validation en fonctionnement normal : 0 succès sur le périmètre demandé, 1 échec prioritaire sur tout SKIP, 77 contrôle indisponible. Les erreurs de syntaxe des commandes renvoient 2. Un succès statique ne vérifie ni le chargement QML ni le rendu. Voir la [recette](../docs/QA.md).

## Contexte local et dépendances publiques

Chaque extension durable documente manuellement son périmètre dans `plugins/<id>/MODULE_CONTEXT.md` en suivant le [modèle](../docs/templates/PLUGIN_CONTEXT.md) et la [procédure de reprise](../docs/EXTENSION_DEVELOPMENT.md). Ne pas confondre dépendance déclarée et capacité injectée ; suivre les contrats disponibles, sans accès privé au socle ou aux autres extensions. Le lot 11 ne change ni les modèles générés ni le manifeste. La reprise ciblée est active depuis la clôture du lot 15 uniquement sur périmètre local démontré.

## Déclaration

Chaque sous-dossier direct de `plugins/` correspond à une extension interne et doit contenir `plugin.json` en UTF-8. Les fichiers ordinaires à la racine sont ignorés. Exemple fictif pour `plugins/demo/plugin.json`, avec deux fichiers réguliers voisins `View.qml` et `Panel.qml` à fournir pour valider la déclaration.

```json
{
  "id": "demo",
  "name": "Démonstration",
  "version": "1.0.0",
  "apiVersion": 1,
  "dependencies": [],
  "services": ["metrics"],
  "widgets": [
    {"kind": "demo_meter", "name": "Mesure", "category": "Divers",
     "view": "View.qml", "w": 12, "h": 6, "mw": 5, "mh": 3}
  ],
  "studioTabs": [
    {"id": "demo_panel", "title": "Démonstration", "order": 10, "view": "Panel.qml"}
  ]
}
```

- Les quatre premiers champs sont obligatoires. Version de contribution en trois groupes de chiffres décimaux. Compatibilité stricte avec l’entier `apiVersion` 1. Les quatre tableaux sont facultatifs et prennent par défaut la valeur vide. Au moins un widget ou onglet requis. Champs inconnus et clés JSON répétées refusés. Libellés imprimables et non blancs.
- ID d’extension identique au nom du dossier. Les IDs, kinds et références interextensions suivent `[a-z][a-z0-9_-]{0,63}`. Espaces distincts pour extensions, kinds et onglets. Les kinds de [LayoutCatalog.js](../core/LayoutCatalog.js) et les IDs logiques `pages`, `global`, `drawer`, `accounts` sont réservés dans leurs espaces respectifs. Ces noms d’onglets sont des réservations pour les quatre pages natives actuelles, sélectionnées par ID dans M03.
- Chaque widget exige les champs de l’exemple. Dimensions entières en cellules, minimum positif inférieur ou égal au défaut, limites 64 × 18. Champs facultatifs `single` booléen, `settings` et `preview` chemins QML. Pas d’éligibilité au tiroir accordée par la découverte. Pour les onglets, tous les champs de l’exemple sont obligatoires, ordre entier de 0 à 2147483647.
- Chaque chemin de vue est relatif au dossier du manifeste. Segments de lettres ASCII, chiffres, tirets ou underscores, séparés par un seul slash et suffixe final `.qml`. Fichier régulier existant requis. Liens symboliques interdits, même internes, y compris racine, dossier, manifeste et répertoires intermédiaires. Le contrôle porte sur les entrées déclarées, sans analyse des imports ni garantie d’isolation du code.
- `dependencies` contient des IDs d’extensions requises sans contrainte de version supplémentaire. `services` contient uniquement des capacités connues parmi `metrics`, `stream`, `chat`, `audio`, `audioRouting`, `media`, `twitchAccount`, `twitchFavorites`. Doublons interdits. Ces demandes ne déclenchent aucune activation.

## Résultat et erreurs

`discover(root)` reçoit un Path vers le dossier des extensions et renvoie un objet avec `apiVersion`, `plugins` et `errors`. Racine absente ou vide acceptée. Chaque entrée retenue contient le manifeste normalisé, chemins relatifs à son dossier. Les dépendances et services sont triés, les widgets classés par kind et les onglets de chaque manifeste par ordre puis ID. L’ordre des extensions respecte les dépendances par passages successifs sur les dossiers triés, avec disponibilité immédiate des entrées déjà acceptées pendant le passage. Aucune priorité implicite liée au disque.

Une erreur invalide le manifeste entier. Les collisions entre manifestes individuellement valides écartent tous les propriétaires concurrents avant résolution des dépendances. Un dossier qui usurpe un autre ID est rejeté dès le contrôle du nom. Les dépendants d’une entrée refusée sont écartés à leur tour. En l’absence de progression, le reliquat est cyclique ou dépend d’un cycle. Les contributions indépendantes valides restent visibles. Le diagnostic par dossier retient la première cause déterministe, sans recopier de contenu JSON brut.

| Code CLI | Signification |
|---|---|
| 0 | Registre valide, dictionnaire errors vide |
| 1 | Registre partiel, errors associe les dossiers rejetés à un motif, par exemple collision-kind:cpu, dependency:absent ou cycle-or-dependent |
| 2 | Erreur globale de lecture, racine ou catalogue incompatible, diagnostic sur stderr et aucun registre publié |

La lecture statique du catalogue historique dépend de sa présentation actuelle, un objet littéral par ligne avec kind en premier. Toute évolution de format doit être accompagnée d’une vérification de parité. Les [tests du registre](../tests/test_plugin_registry.py) exercent le dépôt et des dossiers temporaires. Utiliser `./scripts/test-module.sh core` puis la suite globale. La résolution des vues à l’exécution et la persistance de kinds amovibles restent soumises aux lots dédiés et à la protection des données de M04.

## Onglets Studio M03 sous dérogation limitée

Pour ajouter une page interne autonome, suivre [le manifeste de test](../tests/fixtures/plugins/panel/plugin.json) et [sa vue](../tests/fixtures/plugins/panel/Page.qml). Redémarrer le shell après ajout. Studio lit le registre une seule fois à sa première ouverture. Les onglets acceptés suivent les quatre natifs, par ordre croissant puis ID ASCII. Un registre absent laisse les natifs accessibles. Les contributions rejetées par M01 sont exclues.

La racine visuelle déclare `required property var studioContext`. Elle reçoit `tabId`, une copie de la palette `colors`, `windowVisible` et `active` (sélectionnée, visible et activée). Utiliser les dimensions locales, sans multiplier le zoom. Préserver la saisie lors du passage en arrière-plan et suspendre toute activité. Aucune commande métier à l’ouverture. Aucun accès à win, au store ou aux services par ce contrat. Les pages des extensions demandant des services, y compris le manifeste mixte donné plus haut, affichent « Onglet indisponible » sans instanciation. Même repli en cas d’erreur de chargement QML. Il s’agit de code interne de confiance, sans isolation de sécurité.

Le [pilote Devices](devices/MODULE_CONTEXT.md) est une contribution M03 déclarée sans service : lecture native passive, projection Deck/cible en mémoire, aucun changement de l’hôte ou de la configuration. Lot 13 clos sous dérogation limitée (gate 77, recette acceptée globalement) ; aucune activation de la reprise ciblée.

## Lab

Pour monter un widget, son aperçu ou un onglet en isolation, voir [le Lab](../lab/README.md). Le manifeste et les limites de services M02 et M03 restent identiques.

# Développement

Les règles permanentes sont dans [AGENTS.md](../AGENTS.md). Ce document détaille la méthode de travail ; la [livraison](RELEASE.md), la [recette](QA.md) et la [maintenance documentaire](DOCS_GUIDE.md) ont leurs propres guides.

## Reprise et lectures ciblées

1. Repartir du dépôt exclusif `https://github.com/topklean/edgedeck-studio.git`. Vérifier `origin`, branche, `git status --short`, `git diff`, `git diff --cached`, puis `git fetch origin` et `VERSION`. Préserver les correctifs locaux ; mise à jour fast-forward si possible, sinon analyser la divergence avant intégration. Avec une API GitHub, inspecter les références et le tree distants, vérifier le SHA de base et les modes. Les ZIP restent des artefacts historiques ou de release, pas une source concurrente.
2. Lire AGENTS intégralement, puis intégralement [DEV_STATE](../DEV_STATE.md) et [ROADMAP](ROADMAP.md) en reprise globale, ou leurs sections courantes et pertinentes pour une reprise locale démontrée. Utiliser [PROJECT_CONTEXT](../PROJECT_CONTEXT.md) pour trouver le contexte du module ; consulter les IDs concernés de [FUNCTIONALITIES](FUNCTIONALITIES.md), les interfaces et les [contrats](contracts/INDEX.md). Lire l'architecture, le README, le changelog et les notes historiques seulement selon le besoin.
3. Exécuter `./scripts/test.sh` avant changement lorsque possible ; distinguer les défauts préexistants. Avant refactoring QML, le gate préalable doit réussir (0) sur environnement compatible, sauf dérogation explicite applicable. Un SKIP ne valide pas ce prérequis. Les autres travaux réalisables restent permis.
4. Rechercher les symboles, appels, imports, usages dynamiques et assertions avant de modifier. Périmètre limité, patch réversible ; aucune modification non demandée, dépendance ou migration implicite. Ne pas régénérer les fichiers inchangés. Consulter les documentations officielles Qt/Quickshell/Twitch lorsque le changement dépend d'une API ou de sa compatibilité.
5. Préserver les contrats et ajouter une régression adaptée à tout changement fonctionnel. Justifier l'adaptation d'une assertion existante par un changement légitime de contrat ; ne pas affaiblir les garanties pour obtenir un PASS.
6. Exécuter les suites ciblées puis la suite globale ; qualifier Qt/Quickshell et la recette manuelle selon le périmètre. Reporter les résultats réels, la base et les limites dans DEV_STATE. Suivre [RELEASE](RELEASE.md) pour les commits, la publication Git et la clôture.

## Commandes exactes

Depuis la racine du projet (remplacer le module par celui concerné) :

```bash
git remote get-url origin
git status --short
git branch --show-current
git diff
git diff --cached
# Après vérification d'origin :
git fetch origin
cat VERSION
./scripts/test-module.sh twitch
./scripts/test-module.sh studio
./scripts/test-module.sh design
./scripts/test.sh
python3 scripts/test-qml.py lint
python3 scripts/test-qml.py components
python3 scripts/test-qml.py smoke
./scripts/test-release.sh
```

Modules acceptés par `test-module.sh` : `core`, `twitch`, `audio`, `drawer`, `studio`, `monitoring`, `media`, `navigation`, `system`, `design`, `all`. Les contrôles catalogue/assemblage partagés sont intégrés aux suites ciblées. `all` exécute la suite globale. Le gate exécute la suite globale et les trois contrôles Qt ; pas besoin de les doubler sur les mêmes sources sans raison.

Les tests hors interface utilisent Python 3 (`unittest`) et Node.js pour les suites JavaScript. Node.js est facultatif sur le poste : son absence produit SKIP (77) et n'interrompt pas les autres contrôles disponibles. Les suites Node restent à exécuter avant qualification. Prérequis, imports, HOME privé, persistance INI et codes de retour sont décrits dans [validation QML](qa/QML_VALIDATION.md). Aucun travail en arrière-plan promis ni installation de paquets sur le poste sans demande.

## Conventions techniques et graphiques

- Schéma 1, IDs, défauts et store : [contrat dashboard](contracts/dashboard-schema.md), `core/Layout.js`, `core/LayoutOptions.js`, `core/LayoutValidation.js` et `core/DashboardStore.qml`. Catalogue : `core/LayoutCatalog.js`. Les interfaces existantes restent des façades ; pas de duplication des services.
- Séparer vue pure, contrôleur et worker ; tester la vue sans OAuth ni envoi quand possible. Depuis v0.6.0, les tests `test_backend_boundaries.py` couvrent le découplage des imports, les CLI isolées, HTTP et les verrous. Le transport ne décide pas des reprises ; ne pas importer un worker pour obtenir une primitive partagée. Voir [contexte backend](../backend/MODULE_CONTEXT.md).
- Toute modification visuelle suit [DESIGN_SYSTEM](DESIGN_SYSTEM.md) et le [contexte design](../design/MODULE_CONTEXT.md). Réutiliser `DeckButton`, `EdgeSurface`, `EdgeButtonFace` et les tokens ; habillage Studio avec sa palette dédiée. Ne pas introduire de contrôles Qt génériques non habillés ; vérifier lisibilité, focus et interaction tactile avant livraison.
- Les règles historiques détaillées restent consultables par périmètre dans [AGENTS v0.6.6](history/v0.6.6/AGENTS.md). Les règles de reprise, livraison, périmètre et qualification courantes prévalent sur les anciennes. Ne pas réintroduire des choix remplacés.

## Extensions internes

Suivre la [procédure de reprise et les périmètres](EXTENSION_DEVELOPMENT.md), le [modèle de contexte local](templates/PLUGIN_CONTEXT.md) et les [exemples de création et de test](../plugins/README.md). La reprise ciblée est active depuis la clôture du lot 15 sur périmètre local démontré ; appliquer les lectures globales pour tout impact partagé, doute ou divergence. Lancer `./scripts/test-contracts` pour la suite core, puis le gate global pour la qualification. Les montages ciblés avec `test-plugin` sont distincts du gate.

## Lab de contributions

[Montage isolé](../lab/README.md) par kind ou ID. Pour un exemple hors écran, utiliser `python3 scripts/lab.py widget demo_meter --fixtures`. Les contrôles hors interface du lanceur font partie de la suite core.

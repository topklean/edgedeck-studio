# Développement

1. Vérifier l'archive et `VERSION`. Conserver une base intacte et une copie de travail ; lire `AGENTS.md`, `PROJECT_CONTEXT.md`, `CHANGELOG.md`, `README.md`, l'architecture et les contextes ciblés.
2. Exécuter `./scripts/test.sh` avant changement ; distinguer les échecs préexistants. Pas de modification non demandée, ni dépendance ou migration implicite.
3. Modifier un périmètre limité ; préserver les contrats et ajouter une régression adaptée à tout changement fonctionnel. Pour une livraison documentaire, vérifier les liens locaux, la préservation des archives et l'identité octet par octet du code et des tests.
4. Exécuter les suites ciblées et complètes ; valider QML/Quickshell si disponible, sinon préciser le blocage. Voir [QA](QA.md).
5. Actualiser VERSION, changelog, passation et documents concernés. Livrer ZIP cumulatif racine versionnée, patch différentiel et rapport ; vérifier le ZIP, l'application et l'inversion du patch et les permissions.

Les tests hors interface utilisent Python 3 et, pour les suites JavaScript, Node.js. Node.js est facultatif sur le poste : son absence produit SKIP (77) et n’interrompt pas Python, Bash, JSON/SVG ni les contrôles Qt. Le développement conserve les suites Node et doit les exécuter avant livraison. Le gate optionnel mais strict `./scripts/test-release.sh` inclut désormais les tests Qt et Quickshell ; les outils QA supplémentaires et les codes de retour sont décrits dans [validation QML](qa/QML_VALIDATION.md). Les chemins sources et contextes sont dans [ARCHITECTURE](ARCHITECTURE.md). Aucun travail en arrière-plan ni installation de paquets sur le poste sans demande.

Illustrations : voir [galerie et procédure de maintenance](images/architecture/README.md). Chaque schéma présenté doit être référencé en Markdown au bon endroit et versionné, avec son statut ; aucune dépendance Graphviz au runtime.

Préférence documentaire v0.5.17.1 : fond noir opaque #0d0d0d, texte clair et géométrie du chat préservée ; vérifier le contraste et ne pas changer les thèmes du runtime.

Depuis v0.5.17.2 : réutiliser `DeckButton`, `EdgeSurface`, `EdgeButtonFace` et les tokens ; habillage Studio avec sa palette dédiée. Ne pas introduire de contrôles Qt génériques non habillés ; vérifier lisibilité, focus et interaction tactile avant livraison. Séparer vue pure, contrôleur et worker ; tester la vue sans OAuth ni envoi quand possible.

Depuis v0.6.0 : les tests `test_backend_boundaries.py` couvrent le découplage des imports, les CLI isolées, HTTP et les verrous. Le transport ne décide pas des reprises ; ne pas importer un worker pour obtenir une primitive partagée. [Contexte backend](../backend/MODULE_CONTEXT.md).

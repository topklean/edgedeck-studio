# Guide de maintenance documentaire et illustrations

## Responsabilité des documents

- [AGENTS](../AGENTS.md) : règles permanentes et orientation ; [DEVELOPMENT](DEVELOPMENT.md) : méthode et commandes ; [RELEASE](RELEASE.md) : publication Git et release.
- [DEV_STATE](../DEV_STATE.md) : état réel, décisions, validations, blocages et reprise ; [ROADMAP](ROADMAP.md) : périmètre des lots ; [FUNCTIONALITIES](FUNCTIONALITIES.md) : contrat fonctionnel et catalogue, à maintenir pour tout changement fonctionnel.
- [PROJECT_CONTEXT](../PROJECT_CONTEXT.md) et contextes de modules : navigation technique ; [contrats](contracts/INDEX.md) : frontières et invariants ; [DESIGN_SYSTEM](DESIGN_SYSTEM.md) : contrat graphique.
- [QA](QA.md) : scénarios ; [VALIDATION](VALIDATION.txt) : preuves techniques du lot applicatif ; [CHANGELOG](../CHANGELOG.md) : historique ; [README](../README.md) : entrée utilisateur.

- [Guide des extensions](EXTENSION_DEVELOPMENT.md) : périmètres, dépendances publiques et reprise ; [modèle local](templates/PLUGIN_CONTEXT.md) à copier dans `plugins/<id>/MODULE_CONTEXT.md` pour chaque extension durable. Documenter les preuves et limites, sans annoncer une capacité ou une reprise ciblée avant qualification et activation au lot 15.

Ne pas dupliquer les longues procédures dans chaque document. Utiliser des liens relatifs vérifiés. Les sources actuelles font foi pour l'implémentation ; les documents historiques restent consultables, sans leur donner autorité sur les décisions plus récentes. Corriger les écarts documentaires sans modifier implicitement le code. Préserver les IDs fonctionnels, les résultats passés et les choix validés ; distinguer l'implémenté, le qualifié et le planifié.

## Maintenir le contexte actif compact

- Mettre à jour DEV_STATE avec l'état courant et les preuves pertinentes : remplacer les états intermédiaires devenus caducs après archivage, sans effacer décisions, SHA, codes, limites ou dérogations. Garder VALIDATION centré sur le dernier lot applicatif ; les résultats documentaires restent dans DEV_STATE.
- PROJECT_CONTEXT est un index, ROADMAP un périmètre et statut, QA une recette active et un index vers les scénarios détaillés, CHANGELOG un historique récent. Éviter les répétitions entre eux.
- Archiver les états clos avec provenance Git, conserver intégralement les preuves et scénarios, adapter les chemins et vérifier liens/ancres. Ne pas relire les archives sauf besoin ciblé ; elles ne remplacent ni les règles actuelles, ni les contrats. Une consolidation documentaire ne modifie ni la qualification, ni VERSION, ni tags/releases existants.
- [Archives 0.6.9](history/modularisation-0.6.9/README.md).

## Illustrations d'architecture

La [galerie et sa procédure de maintenance](images/architecture/README.md) détaillent le stockage et les conventions historiques. Toute illustration d'architecture présentée doit être référencée en Markdown à l'emplacement utile et intégrée à la galerie sous `docs/images/architecture/` dans la livraison concernée (au plus tard au prochain lot), avec son statut réel : proposition, implémentation, observation ou historique/abandonné.

- Reproduire les schémas du chat en SVG autonome, conserver géométrie, textes, positions et couleurs ; fond opaque #0d0d0d et texte clair/contrasté, y compris pour les illustrations historiques. Cette préférence documentaire ne modifie pas les thèmes du runtime.
- Signaler explicitement les approximations, polices/pictogrammes de substitution et maquettes statiques ; une reproduction n'est pas une capture pixel à pixel. N'affirmer une fidélité réelle que sur preuve appropriée ; les captures privées ne sont pas redistribuées.
- Ne pas régénérer les SVG à partir des DOT historiques, ni introduire de dépendance Graphviz au runtime. Le SVG autonome reste sa source éditable.
- Vérifier la lisibilité et le rendu des nouvelles illustrations, les liens relatifs et la correspondance avec le code et les décisions. Ne pas retoucher les illustrations existantes sans besoin.

## Vitrine publique et captures

`README.md` (anglais) et `README.fr.md` (français) présentent le produit : fonctionnalités actuelles, statut, aperçu, démarrage et navigation documentaire. Les deux versions restent synchronisées ; le détail d'utilisation appartient à [USER_GUIDE](USER_GUIDE.md), les versions à [CHANGELOG](../CHANGELOG.md), les validations à QA/DEV_STATE. Ne pas réintroduire un journal de développement dans le README. L'ancien README est [archivé](history/README_LEGACY.md).

Héberger les captures réelles dans [docs/images/screenshots](images/screenshots/README.md) et les mettre à jour lors des évolutions visuelles significatives. Distinguer capture, maquette et schéma ; ne pas créer de lien vers un fichier non acquis. Vérifier la lisibilité et la confidentialité avant publication (aucun secret ni donnée privée). Réutiliser l'identité visuelle existante plutôt que multiplier les logos.

# Guide de maintenance documentaire et illustrations

## Responsabilité des documents

- [AGENTS](../AGENTS.md) : règles permanentes et orientation ; [DEVELOPMENT](DEVELOPMENT.md) : méthode et commandes ; [RELEASE](RELEASE.md) : publication Git et release.
- [DEV_STATE](../DEV_STATE.md) : état réel, décisions, validations, blocages et reprise ; [ROADMAP](ROADMAP.md) : périmètre des lots ; [FUNCTIONALITIES](FUNCTIONALITIES.md) : contrat fonctionnel et catalogue, à maintenir pour tout changement fonctionnel.
- [PROJECT_CONTEXT](../PROJECT_CONTEXT.md) et contextes de modules : navigation technique ; [contrats](contracts/INDEX.md) : frontières et invariants ; [DESIGN_SYSTEM](DESIGN_SYSTEM.md) : contrat graphique.
- [QA](QA.md) : scénarios ; [VALIDATION](VALIDATION.txt) : preuves techniques du lot applicatif ; [CHANGELOG](../CHANGELOG.md) : historique ; [README](../README.md) : entrée utilisateur.

Ne pas dupliquer les longues procédures dans chaque document. Utiliser des liens relatifs vérifiés. Les sources actuelles font foi pour l'implémentation ; les documents historiques restent consultables, sans leur donner autorité sur les décisions plus récentes. Corriger les écarts documentaires sans modifier implicitement le code. Préserver les IDs fonctionnels, les résultats passés et les choix validés ; distinguer l'implémenté, le qualifié et le planifié.

## Illustrations d'architecture

La [galerie et sa procédure de maintenance](images/architecture/README.md) détaillent le stockage et les conventions historiques. Toute illustration d'architecture présentée doit être référencée en Markdown à l'emplacement utile et intégrée à la galerie sous `docs/images/architecture/` dans la livraison concernée (au plus tard au prochain lot), avec son statut réel : proposition, implémentation, observation ou historique/abandonné.

- Reproduire les schémas du chat en SVG autonome, conserver géométrie, textes, positions et couleurs ; fond opaque #0d0d0d et texte clair/contrasté, y compris pour les illustrations historiques. Cette préférence documentaire ne modifie pas les thèmes du runtime.
- Signaler explicitement les approximations, polices/pictogrammes de substitution et maquettes statiques ; une reproduction n'est pas une capture pixel à pixel. N'affirmer une fidélité réelle que sur preuve appropriée ; les captures privées ne sont pas redistribuées.
- Ne pas régénérer les SVG à partir des DOT historiques, ni introduire de dépendance Graphviz au runtime. Le SVG autonome reste sa source éditable.
- Vérifier la lisibilité et le rendu des nouvelles illustrations, les liens relatifs et la correspondance avec le code et les décisions. Ne pas retoucher les illustrations existantes sans besoin.

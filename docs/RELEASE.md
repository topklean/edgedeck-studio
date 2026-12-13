# Procédure de livraison Git et release

À lire pour une livraison, en complément des [règles permanentes](../AGENTS.md), de la [recette](QA.md) et de la [procédure Qt](qa/QML_VALIDATION.md). Ce document ne vaut pas autorisation de changer de lot ou d'installer des outils.

## 1. Identifier la base et la version

- Dépôt exclusif : `https://github.com/topklean/edgedeck-studio.git`. Noter le SHA de base, la branche, `VERSION`, le lot et les correctifs locaux intégrés. Vérifier `origin`, l’état de travail et la tête distante avant modification ; protéger les mises à jour concurrentes. GitHub fait foi, pas les anciennes archives.
- Examiner les critères du lot dans [ROADMAP](ROADMAP.md), les exigences dans [FUNCTIONALITIES](FUNCTIONALITIES.md) et les preuves dans [DEV_STATE](../DEV_STATE.md). Distinguer version acceptée, candidat partiel et qualification réelle.
- Ne modifier `VERSION` que pour la clôture du lot accepté, après satisfaction des critères et des dérogations explicitement applicables. Un lot partiel, un correctif non qualifié ou une livraison documentaire conserve la référence acceptée. Une dérogation ne transforme pas le code de retour du gate.
- Aucun lot suivant ne doit être anticipé. Conserver les changements locaux autorisés ; ne pas réutiliser une base plus ancienne par commodité.

## 2. Contrôles et preuves

Exécuter les commandes depuis la racine du projet. Les sorties et codes de retour doivent correspondre à l'état exact livré. Ne pas réutiliser les anciens chiffres comme résultats nouveaux.

```bash
cat VERSION
./scripts/test.sh
python3 scripts/test-qml.py lint
python3 scripts/test-qml.py components
python3 scripts/test-qml.py smoke
./scripts/test-release.sh
```

Le gate inclut la suite globale et les trois contrôles Qt ; inutile de les répéter s'ils viennent d'être exécutés sur les mêmes sources, sauf diagnostic ou vérification spécifique. Exécuter les tests ciblés avant le gate et la recette manuelle pertinente. Un changement de VERSION pour clôture appelle au minimum une nouvelle suite globale sur l'état versionné ; si le changement affecte le runtime, requalifier le périmètre affecté.

Pour une livraison documentaire sans changement applicatif, exécuter la suite globale et vérifier les liens locaux (y compris les nouveaux chemins et ancres), l'identité octet par octet des fichiers applicatifs, tests, scripts, ressources et VERSION, ainsi que leurs permissions. Il n'est pas nécessaire de relancer Qt/Quickshell ni la recette réelle pour une simple refonte documentaire : indiquer « non relancé » et conserver les résultats antérieurs avec leur provenance, sans créer de PASS runtime.

Consigner dans `DEV_STATE.md` les commandes, états PASS/FAIL/SKIP/TIMEOUT, codes et résultats disponibles, limites, corrections intermédiaires pertinentes et tests à poursuivre. `docs/VALIDATION.txt` décrit les résultats techniques du dernier lot applicatif ; si non relancé, ne pas réécrire ses chiffres comme s'il s'agissait d'une nouvelle exécution. Les résultats utilisateur doivent préciser le lot/source testé et les détails réellement communiqués. Le gate strict n'est PASS que si son retour réel est 0 ; la recette matérielle reste distincte.

## 3. Documents à mettre à jour

| Fichier | Action |
|---|---|
| `VERSION` | Modifier uniquement si clôture justifiée. |
| `README.md` | Présentation, usage et état de livraison si impact. |
| `CHANGELOG.md` | Ajouter une entrée factuelle, conserver l'historique. |
| `DEV_STATE.md` | Passation : base, périmètre, acquis, décisions, tests, blocages, reprise et rollback. |
| `PROJECT_CONTEXT.md` et `MODULE_CONTEXT.md` concernés | Actualiser si architecture, interface ou orientation technique change. |
| `docs/FUNCTIONALITIES.md` | IDs concernés, exigences, accès, paramètres, statut, recette et catalogue ; pas de statut inventé. |
| `docs/QA.md` et `docs/VALIDATION.txt` | Scénarios impactés et résultats réels du lot. |
| `docs/ROADMAP.md` | Ne modifier que le périmètre ou les décisions explicitement validés. |

## 4. Commits, branches et publication Git

- Respecter les branches, protections et règles CI existantes. Utiliser une branche de travail `feature/*`, `fix/*`, `docs/*` ou `release/*` si utile ; ne pas créer `develop` ni déplacer la branche par défaut sans nécessité. Un commit documentaire ciblé peut être publié directement sur la branche existante autorisée si elle n’est pas protégée ; pour les changements applicatifs, privilégier une branche et une PR, en respectant les règles de qualification.
- Commits atomiques et explicites (Conventional Commits : `feat:`, `fix:`, `refactor:`, `docs:`, `test:`, `chore:`, `release:`). Inclure uniquement les fichiers du périmètre ; contrôler le diff, les modes, l’absence de secrets, données privées et artefacts. Ne jamais utiliser un force push, modifier les protections ou contourner CI.
- Avant publication, vérifier la tête distante et les protections. En cas de divergence ou de rejet, inspecter et réconcilier sans écraser. Si API GitHub, créer les blobs/tree et le commit à partir de la base exacte puis mettre à jour le ref sans force avec le SHA attendu ; vérifier le tree final. Ne pas confondre création d’un commit et publication sur une branche.
- Exemple local (après vérification d’origin, choix de la branche et ajout ciblé des seuls fichiers concernés) :

```bash
git status --short
git diff --check
git diff --cached --check
git diff --cached --stat
git diff --cached
git commit -m "docs: actualiser les regles de developpement"
git push origin HEAD
```

- Relire le SHA et le diff distants, l’état de la PR et de la CI si disponible. Consigner le commit, la branche, les résultats effectifs et les blocages. Ne déclarer aucune CI réussie sans résultat. Les tags et releases stables sont réservés aux versions qualifiées ; un candidat peut rester en cours avec VERSION inchangé. Pas de suppression ni déplacement de tag sans accord.

## 5. ZIP facultatif de release et retour arrière

Les archives ZIP et patches ne sont plus requis pour le développement ou la passation. Sur demande ou pour une release, créer le ZIP depuis un commit identifié (par exemple `git archive` avec préfixe versionné), conserver les modes exécutables et vérifier contenu, intégrité, VERSION, racine unique et absence de données privées. Ne pas inclure `.git`, caches, logs, fichiers temporaires, réglages réels, tokens, `.env`, URLs signées ou données privées. Un candidat doit rester explicitement partiel ; ne pas publier comme stable.

Pour le ZIP demandé, vérifier `unzip -t`, `unzip -l`, `zipinfo -l` et l’empreinte sur le fichier final. Les chemins doivent être sûrs, sans doublons ni lien externe. Un patch éventuel indique sa base et ne remplace jamais le commit Git.

Pour le retour arrière, identifier le commit antérieur et préférer un `git revert` ciblé (sans réécriture). Pour une évolution applicative, tester sur copie de configuration ; préciser sauvegardes nécessaires, limites de compatibilité et restauration des données si applicable. Une livraison documentaire ne nécessite ni migration ni rollback des données utilisateur. Indiquer clairement les limites, décisions et résultats réels, et les références Git vérifiées.

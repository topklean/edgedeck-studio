# Règles permanentes de développement — EdgeDeck Studio

## 1. Reprise et périmètre (obligatoire)

- Répondre en français, avec concision. Source de vérité unique : `https://github.com/topklean/edgedeck-studio.git` (dépôt `topklean/edgedeck-studio`). Ne lire ni modifier un autre dépôt pour cette mission, ni créer de fork ou miroir. Les ZIP historiques ne sont plus une base de développement.
- Avant modification : vérifier l’URL `origin` (HTTPS ou SSH du seul dépôt autorisé), la branche, `git status --short`, les diffs et la tête distante (`git fetch origin`). Lire intégralement `AGENTS.md`, vérifier `VERSION` et identifier la dernière référence acceptée et le candidat. Lire intégralement `DEV_STATE.md` et `docs/ROADMAP.md` en reprise globale ; en reprise ciblée démontrée, lire leurs sections courantes et pertinentes selon § 2 bis.
- Préserver les modifications utilisateur, ne jamais les écraser. Si branche propre et seulement en retard, mise à jour par `git pull --ff-only` ; si divergence, analyser et intégrer sans réécriture ni fusion aveugle. Avec une API GitHub, vérifier les mêmes éléments distants et protéger la mise à jour par le SHA attendu. Si accès indisponible, signaler le blocage, sans prétendre avoir publié.
- La demande utilisateur définit le périmètre autorisé ; le code courant décrit l'existant, `docs/FUNCTIONALITIES.md` les exigences et `docs/ROADMAP.md` les lots. Signaler les divergences, ne pas corriger le code implicitement ni anticiper le lot suivant.

## 2. Lecture à la demande

- Utiliser `PROJECT_CONTEXT.md` comme index, puis lire le `MODULE_CONTEXT.md` du module touché et son contrat détaillé si applicable. Lire les sections et IDs concernés de `docs/FUNCTIONALITIES.md` avant de modifier une fonctionnalité.
- Contrats : `docs/contracts/INDEX.md` ; schéma 1 : `docs/contracts/dashboard-schema.md` ; catalogue : `core/LayoutCatalog.js` ; défauts/validation : `core/LayoutOptions.js`, `core/LayoutValidation.js` ; façade : `core/Layout.js` ; store : `core/DashboardStore.qml`.
- UI : `docs/DESIGN_SYSTEM.md`, `design/MODULE_CONTEXT.md`, `design/Tokens.js` et, pour Studio, `studio/StudioPalette.js`.
- Développement : `docs/DEVELOPMENT.md` ; tests : `docs/QA.md` et `docs/qa/QML_VALIDATION.md` ; preuves du dernier lot : `docs/VALIDATION.txt` et `DEV_STATE.md`.
- Livraison : lire `docs/RELEASE.md` ; illustrations : lire `docs/DOCS_GUIDE.md` et la galerie `docs/images/architecture/README.md`.
- Ne pas charger README, changelog, historique ou tous les modules systématiquement. Les lectures intégrales en régime global portent sur les documents actifs ; consulter les [archives de modularisation](docs/history/modularisation-0.6.9/README.md) seulement pour une décision, recette ou preuve pertinente, sans en déduire une dérogation active. Les règles détaillées antérieures restent applicables dans leur périmètre : `docs/history/v0.6.6/AGENTS.md` (sections utiles, sans réintroduire les choix remplacés ni imposer ses anciennes procédures de reprise).

## 2 bis. Modularisation et reprise ciblée

- Lire [l'architecture cible](docs/ARCHITECTURE_TARGET.md) pour les lots de modularisation. Elle ne remplace pas les contrats existants ni la qualification Twitch.
- Développements parallèles : isoler les changements par extension et branche/worktree si nécessaire ; coordonner tout changement de contrat partagé. Ne pas anticiper les adaptateurs matériels ni inventer de framework.
- Suivre la [procédure des extensions](docs/EXTENSION_DEVELOPMENT.md) : documenter le périmètre, les dépendances publiques et le contexte local `plugins/<id>/MODULE_CONTEXT.md` selon le modèle. Élargir l'analyse aux propriétaires et consommateurs pour tout impact partagé, doute ou divergence ; coordonner et obtenir une autorisation si hors lot.
- Reprise limitée au contexte local **active depuis la clôture du lot 15** (voir DEV_STATE). Uniquement pour une extension dont le périmètre local est démontré : règles racine intégrales, état global et lot pertinents, VERSION, manifeste, contexte local, contrats publics, IDs et usages/dépendances concernés ; pas de relecture systématique de l'historique. Toute dépendance non documentée, doute, divergence, incompatibilité, preuve insuffisante ou modification partagée impose la reprise globale et l'analyse des propriétaires/consommateurs. Waveform demeure natif et ne bénéficie pas automatiquement de ce régime. Les gates, recettes, exigences Git, autorisations et livraison ne sont jamais réduits ; aucune dérogation expirée n'est reconduite.

## 3. Autonomie et sécurité

- Autorisés d'office dans le seul dépôt : lecture, recherche, clone, fetch, comparaison/diff, édition ciblée, tests, nettoyage de ses artefacts, branches, commits, push sans force et pull requests ; fusion selon les protections et l'état de qualification. Respecter les branches existantes ; ne pas créer de stratégie de branches sans nécessité. Voir `docs/RELEASE.md`.
- Exécuter uniquement des commandes connues ou inspectées, arguments contrôlés ; ne jamais construire une commande shell depuis une chaîne non validée. Les tests utilisent des données isolées, pas le HOME réel ni des secrets.
- Confirmation nécessaire pour les actions destructives sur les données existantes, modifications système (Niri, Noctalia, PipeWire/bus audio, permissions système), installation de dépendances, accès/écriture au compte réel, nouvelle autorisation OAuth ou changement hors périmètre. Aucun lancement en root, aucun secret/log privé livré.
- Interdits sans accord explicite : force push, réécriture d’historique, suppression distante de branches/tags, modification des droits, protections ou secrets GitHub, contournement CI, publication stable non qualifiée. Accès Git limité au dépôt ; aucun token ou clé privée dans les sources, logs ou commits. Ne pas demander de confirmation intermédiaire pour un travail autorisé ; documenter les blocages réels.

## 4. Invariants et méthode

- Rechercher symboles, appels, imports et usages dynamiques avant modification. Patch minimal et réversible, sans régénérer les fichiers inchangés. Une responsabilité par extraction ; pas de nouveau framework ou dépendance sans accord.
- Préserver Qt/QML/Quickshell, Python, schéma 1, IDs, valeurs par défaut, façades et services uniques. DashboardStore reste l'autorité persistante ; aucune migration implicite. Ne pas dupliquer lecteur, collecteur ou worker.
- Préserver gestes tactiles, Overview, navigation, lecteur Twitch hors page, aperçus passifs et frontières des services. Pour les règles précises d'un module, consulter son contexte et le contrat correspondant.
- Toute surface interactive nouvelle ou modifiée reprend les tokens et composants graphiques existants : pas de contrôles Qt génériques non habillés, y compris les popups/options. Préserver focus, contraste, état désactivé, zoom, variantes compactes, gestes et personnalisation locale. Voir le Design System pour la recette.
- Pour les réglages persistants d'un widget, examiner leur exposition dans l'inspecteur Studio, en distinguant préférences individuelles et données globales. Garder les aperçus passifs ; une action explicite de gestion ne doit pas démarrer un lecteur ni une collecte superflue.
- Pour toute évolution fonctionnelle, maintenir les IDs, accès, paramètres, interactions, statut et recette de `docs/FUNCTIONALITIES.md` ; synchroniser son catalogue avec `core/LayoutCatalog.js`. Ne pas confondre implémentation, qualification et planification.

## 5. Commandes usuelles (depuis la racine)

Vérifier `VERSION`, `git remote get-url origin`, `git status --short`, branche, diffs et tête distante. Commandes de test : `./scripts/test-module.sh <module>`, `./scripts/test.sh`, `python3 scripts/test-qml.py lint|components|smoke` (une sous-commande à la fois), `./scripts/test-release.sh`.

Choisir les modules pertinents (liste complète dans `docs/DEVELOPMENT.md`). Pour la publication Git et les releases, suivre `docs/RELEASE.md`. Lorsqu'une branche est poussée pour essai sur la machine cible (déjà clonée sur `main`), toujours fournir les commandes Git prêtes à copier-coller (`git fetch origin`, bascule/mise à jour de la branche et retour sur `main`).

## 6. QA : aucune réussite fictive

- Tester la base puis le résultat quand possible ; distinguer les défauts préexistants. Ajouter une régression adaptée si la logique change. Ne pas supprimer, affaiblir ni neutraliser une assertion pour faire passer un test ; justifier les adaptations nécessaires aux contrats modifiés.
- Avant un refactoring QML, exécuter le gate préalable sur un environnement compatible et obtenir 0, sauf dérogation utilisateur explicite et limitée. Sans ce prérequis, ne pas entreprendre ce refactoring ; poursuivre les autres travaux réalisables. Ne pas assimiler correction ciblée et refonte structurelle.
- Suite globale pour toute livraison ; gate strict et recette ciblée pour une qualification applicative. Pour une livraison purement documentaire, vérifier aussi les liens, l'identité des fichiers non documentaires et le diff Git, sans revendiquer une nouvelle qualification runtime.
- PASS = exécuté et réussi ; FAIL = exécuté et échoué ; SKIP = non exécuté/indisponible ; TIMEOUT = délai dépassé. Gate : 0 PASS automatisé, 1 FAIL (timeout interne possible), 77 SKIP partiel. Les tests statiques et simulés ne prouvent pas le runtime ou la recette matérielle.
- Une dérogation est propre au lot, au contrôle et à la durée accordés ; la consigner dans `DEV_STATE.md`. Un SKIP accepté reste SKIP. Une acceptation globale utilisateur ne donne pas de PASS individuel non communiqué et ne valide pas les sources suivantes. Ne pas installer d'outils sur le poste sans accord.

## 7. Definition of Done

- [ ] Périmètre et contrats respectés ; changements ciblés et réversibles.
- [ ] Si impact UI : thème, dimensions, accessibilité tactile, interactions et cohérence Studio/Deck contrôlés ou qualification explicitement ouverte.
- [ ] Régressions adaptées, tests ciblés/globaux et gate selon périmètre ; résultats réels, provenance, limites et décisions consignés.
- [ ] `docs/FUNCTIONALITIES.md`, contextes et recette actualisés si impact ; `DEV_STATE.md` actualisé pour la reprise.
- [ ] `VERSION` cohérent avec la qualification, historique conservé ; pas d'incrément pour une livraison partielle ou purement documentaire.
- [ ] Si livraison : checklist `docs/RELEASE.md` appliquée, commit et publication Git vérifiés, références et retour arrière indiqués. Un contrôle requis non résolu interdit une clôture définitive.

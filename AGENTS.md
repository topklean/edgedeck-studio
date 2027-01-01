# Règles permanentes — EdgeDeck Studio

## 1. Reprise & périmètre
- Répondre en français, avec concision et clarté : toujours expliquer concrètement le résultat visible pour l'utilisateur (où trouver ce qui a changé dans l'interface, ce qui est remplacé ou retiré, et comment l'utiliser), sans jargon inutile. Dépôt exclusif : `https://github.com/topklean/edgedeck-studio.git` (`topklean/edgedeck-studio`). Aucun autre dépôt, fork ou miroir. Ne jamais commiter, indexer ni supprimer `figma/`.
- **Orthographe utilisateur** : toujours corriger avec bienveillance et concision les fautes d'orthographe ou de grammaire des messages de l'utilisateur (en petit bloc dédié à chaque réponse) pour l'aider à progresser.
- Avant modif : vérifier `origin`, branche, `git status --short`, diffs, `git fetch origin`, `VERSION`. Lire `AGENTS.md`, puis `DEV_STATE.md` et `docs/ROADMAP.md` (en reprise globale ; sections pertinentes en reprise ciblée § 2 bis).
- Préserver les modifs utilisateur. Mise à jour propre par `git pull --ff-only` ; si divergence, intégrer sans réécriture ni fusion aveugle. Si accès bloqué, signaler sans prétendre avoir publié.
- Périmètre = demande utilisateur. Signaler les divergences code/spec sans corriger implicitement ni anticiper un autre lot.

## 2. Lecture à la demande
- Index : `PROJECT_CONTEXT.md`, puis `MODULE_CONTEXT.md` du module touché et contrat associé (`docs/contracts/INDEX.md`). Lire les sections/IDs concernés de `docs/FUNCTIONALITIES.md` avant modif fonctionnelle.
- Clés : schéma 1 (`docs/contracts/dashboard-schema.md`), catalogue (`core/LayoutCatalog.js`), options/validation (`core/LayoutOptions.js`, `core/LayoutValidation.js`), façade (`core/Layout.js`), store (`core/DashboardStore.qml`).
- UI : `docs/DESIGN_SYSTEM.md`, `design/Tokens.js`, `studio/StudioPalette.js`. Dev/QA/Release/Docs : `docs/DEVELOPMENT.md`, `docs/QA.md`, `docs/qa/QML_VALIDATION.md`, `docs/RELEASE.md`, `docs/DOCS_GUIDE.md`, galerie `docs/images/architecture/README.md`.
- Ne jamais charger systématiquement `README`, `CHANGELOG` ni `docs/history/` (consulter les archives uniquement pour un besoin précis, sans en déduire une dérogation active).

## 2 bis. Modularisation & reprise ciblée
- Reprise ciblée (lot 15) active uniquement pour une extension au périmètre local démontré (`plugins/<id>/MODULE_CONTEXT.md`, manifeste, contrats publics). Toute modif partagée, doute ou divergence impose le régime global. Waveform reste natif.
- Voir `docs/ARCHITECTURE_TARGET.md` et `docs/EXTENSION_DEVELOPMENT.md` pour toute extension.

## 3. Autonomie & sécurité
- Autorisés d'office dans ce dépôt : lecture, recherche, fetch/diff, édition ciblée, tests isolés (jamais sur le `HOME` réel ni secrets), nettoyage artefacts temporaires, branches, commits, push sans force, PR.
- Confirmation requise : actions destructives sur données existantes, modifs système (Niri, Noctalia, PipeWire, permissions), installation de dépendances, accès compte réel / nouvel OAuth, hors périmètre. Jamais de root, jamais de secret/token/log privé dans sources, stdout ou commits.
- Interdits sans accord explicite : force push, réécriture d'historique, suppression distante de branches/tags, modif droits/secrets GitHub, contournement CI, publication stable non qualifiée.

## 4. Invariants & méthode
- **Rigueur d'analyse, confiance & effets de bord** : chaque analyse doit être poussée en profondeur et **vérifiée** (dans le code, les protocoles ou les tests réels — jamais une simple supposition). Pour chaque solution ou correctif proposé, toujours évaluer son niveau de confiance sur une échelle `0.0 – 1.0` (avec justification) et analyser explicitement les effets de bord possibles.
- Rechercher symboles/usages avant modif ; patch minimal et réversible, une responsabilité par extraction, aucun nouveau framework sans accord.
- Préserver Qt 6/QML/Quickshell, Python, schéma 1, IDs, défauts, façades et services uniques (`DashboardStore` autorité persistante, pas de migration destructive, pas de duplication de lecteur/collecteur/worker).
- Préserver gestes tactiles, Overview, navigation, lecteur Twitch hors page, aperçus Studio en direct lecture seule (synchronisés sur les services uniques du Deck, sans duplication de lecteur audio/vidéo ni déclenchement d’actions).
- UI : tokens et composants du Design System uniquement (aucun contrôle Qt générique non habillé), `font.pixelSize` strictement entiers, compatibilité thèmes sombres + clair, zoom et gestes.
- Localisation (i18n) : **toujours** penser à la prise en charge complète de la localisation (EN et FR) dès l’implémentation de tout nouveau widget, action, catégorie, paramètre, panneau Studio ou message utilisateur (`i18n/en.js` + `i18n/fr.js` synchronisés, aucune chaîne visible codée en dur sans clé `tr()`/`i18n.t()`, validé par `node tests/test_i18n.js`).
- Synchroniser `docs/FUNCTIONALITIES.md` avec `core/LayoutCatalog.js` sur toute évolution fonctionnelle.

## 5. Commandes usuelles
- Tests : `./scripts/test-module.sh <module>`, `./scripts/test.sh`, `python3 scripts/test-qml.py lint|components|smoke` (une sous-commande à la fois), `./scripts/test-release.sh`.
- **Worktrees Git** : à partir de maintenant, travailler systématiquement avec `git worktree` pour toute nouvelle branche (le répertoire principal reste sur `main`, chaque branche vit dans un worktree voisin ex. `../edge-<branche>`, nettoyé par `git worktree remove` après fusion).
- **Machine cible** : lorsqu'une branche est poussée pour essai (machine déjà clonée sur `main`), toujours fournir les commandes Git prêtes à copier-coller (`git fetch origin`, bascule/mise à jour de la branche, `./launch.sh`, et retour sur `main`).

## 6. QA : aucune réussite fictive
- Distinguer défauts préexistants vs régressions. Ajouter un test de régression si la logique change ; ne jamais affaiblir une assertion pour faire passer un test.
- Avant un refactoring QML structurel : gate préalable compatible = `0`, sauf dérogation utilisateur explicite et consignée dans `DEV_STATE.md`.
- Statuts stricts : `PASS` (exécuté réussi), `FAIL` (exécuté échoué), `SKIP` (indisponible/non exécuté), `TIMEOUT`. Gate : `0` PASS, `1` FAIL, `77` SKIP. Les tests statiques/offscreen ne prouvent pas la recette matérielle réelle.
- Livraison purement documentaire : vérifier liens, identité des fichiers non-doc et diff Git ; ne pas incrémenter `VERSION`.

## 7. Definition of Done
- [ ] Périmètre/contrats respectés ; patch minimal et réversible.
- [ ] Tests ciblés/globaux exécutés ; résultats réels (`PASS`/`FAIL`/`SKIP`) et limites consignés.
- [ ] Docs/contextes/`DEV_STATE.md` actualisés ; `VERSION` cohérent (inchangé si partiel ou doc-only).
- Si livraison : `docs/RELEASE.md` appliqué, push vérifié, SHA et retour arrière indiqués. Toute demande de fusion dans `main` implique automatiquement d'incrémenter le numéro de patch (`VERSION`) et de mettre à jour la documentation (`CHANGELOG.md`, `DEV_STATE.md`, docs/contextes concernés), sauf directive contraire.

# Stratégie de tests — v0.5.14.1

| Niveau | État | Critère |
|---|---|---|
| 1 — statique | Bash, AST Python, JSON, SVG, raccordement ; qmllint ajouté | Suite verte, diagnostics Qt sans désactivation de catégories |
| 2 — unitaire/simulation | Python et Node/vm, tests du lanceur QA | Régressions fonctionnelles et fixtures sans compte réel |
| 3 — composants Qt | Qt Quick Test du panneau Comptes et des préférences Studio | Instanciation réelle avec compte fictif et INI privé ; aucune autorisation |
| 4 — démarrage Quickshell | Smoke headless ajouté | Deux sorties virtuelles, chargement, IPC, arrêt propre et sauvegarde de fixture |
| 5 — matériel | Recette manuelle | Niri, tactile, PipeWire, OAuth, continuité vidéo |

Retour Arch v0.5.12 : niveaux Qt 1 et 3 exécutés (PASS avec avertissements), niveau 4 SKIP faute de Sway. Retour v0.5.12.1 : Python, lint et Qt Quick Test PASS, gate 77. En v0.5.13, le nouveau test audio simule les expressions du service, les changements de catalogue et le maintien des références ; le raccordement est vérifié statiquement. La v0.5.13.1 ajoute une simulation des expressions URL/booléen et un test Qt de persistance avec contrôle Python indépendant du fichier écrit. La v0.5.14 ajoute un test JS du résolveur et du câblage, et un test Qt des deux sorties sans source. Le test matériel distinct reste obligatoire. Les outils Qt et Quickshell sont absents de l’environnement de livraison ; le nouveau service doit être qualifié sur Arch. La v0.5.9 a démontré qu’une suite hors interface verte n’empêche pas une erreur QML bloquante. Voir [procédure](QML_VALIDATION.md) et [recette](../QA.md). Le gate strict n’accepte pas un SKIP comme succès. Pas de couverture complète des widgets, du rendu ni des gestes tactiles par ces nouveaux tests.

La v0.5.14.1 étend `tst_AudioRouting.qml` : conversion de vrais ArrayBuffer dans QML, contrôle des IDs catalogue et sélection si sorties accessibles. Sans sortie disponible, ce dernier contrôle reste ignoré ; la recette matérielle demeure distincte.

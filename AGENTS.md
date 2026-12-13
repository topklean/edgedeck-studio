# Règles de développement

- Répondre en français, concisément. Sources cumulatives et demandes utilisateur font foi. Vérifier VERSION et les éventuels correctifs locaux.
- Lire DEV_STATE.md et la section active de docs/ROADMAP.md. Lire le contexte du module concerné via PROJECT_CONTEXT.md ; consulter les contrats détaillés seulement selon le besoin. Ne pas charger README, changelog ou historique systématiquement.
- Rechercher les symboles et usages avant modification. Patch minimal, réversible ; ne pas régénérer les fichiers inchangés. Une responsabilité par extraction, aucun nouveau framework ou dépendance sans accord.
- Conserver Qt/QML/Quickshell, Python, schéma 1, IDs, defaults, façades et services uniques. Aucun secret, log privé, changement système, bus audio ou commande shell non validée.
- Préserver les gestes, le lecteur Twitch hors page, les aperçus passifs et les frontières des services. Pour une modification visuelle, lire design/MODULE_CONTEXT.md et Tokens.js.
- Les règles détaillées antérieures restent applicables dans leur périmètre : consulter le contrat détaillé lié par chaque contexte avant de modifier ce périmètre. [Règles détaillées v0.6.6](docs/history/v0.6.6/AGENTS.md) : consulter par section, pas intégralement par défaut. Les notes historiques ne prévalent pas sur les sources actuelles.
- Tester avant/après lorsque possible ; tests ciblés via scripts/test-module.sh, suite scripts/test.sh pour toute livraison. Ajouter un test de régression si logique modifiée. Avant refactoring QML, gate scripts/test-release.sh sur environnement compatible (0 PASS, 1 FAIL, 77 SKIP). Ne pas assimiler tests statiques et runtime réel.
- Illustrations : intégrer sous `docs/images/architecture/` ; conserver géométrie du chat, fond #0d0d0d, liens et galerie ; distinguer proposition et implémentation, signaler approximations.
- Référentiel fonctionnel permanent : `docs/FUNCTIONALITIES.md`. Pour toute évolution, consulter les IDs concernés et actualiser dans la même livraison les fonctionnalités ajoutées/modifiées/retirées, accès, paramètres, interactions, statut et recette ; maintenir le catalogue synchronisé avec `core/LayoutCatalog.js`. Ne pas confondre fonction implémentée, qualification et roadmap.
- Livraison cumulative : VERSION, README, CHANGELOG, contexte concerné, validation réelle ; ZIP versionné sans caches ni données privées, intégrité vérifiée. Indiquer limites, décisions et retour arrière. Ne pas anticiper la roadmap.

## Dérogation QA alpha.1 (utilisateur, 2026-12-13)

- Poursuivre les travaux réalisables sans Sway ni swaymsg ; smoke Quickshell **SKIP accepté**, jamais PASS. Cette dérogation est limitée à alpha.1 et au smoke. Les autres contrôles restent exigés pour la clôture ; une limitation de l’environnement de développement ne bloque pas les travaux réalisables mais interdit de déclarer les contrôles non exécutés PASS. Conserver le code 77 du gate strict si validation partielle ; ne pas demander d’installation supplémentaire sur le poste utilisateur.

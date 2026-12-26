# Procédure de livraison & Release

> Version compacte. Procédure complète archivée : [backup intégral](history/v0.6.10-full-2026-12-26/docs/RELEASE.md).

## Règles de version & branche
- `VERSION` reste inchangé pour les travaux partiels, correctifs doc-only ou branches d’essai ; ne l’incrémenter que sur livraison qualifiée approuvée par l’utilisateur.
- Dépôt exclusif : `topklean/edgedeck-studio`. Aucun force push, aucune réécriture d’historique, aucune suppression de branche/tag distant sans accord explicite.
- Jamais commiter, indexer ni supprimer `figma/`.

## Check-list avant fusion dans `main`
1. Tests ciblés (`./scripts/test-module.sh ...`) et/ou `./scripts/test.sh` exécutés ; résultats réels (`PASS`/`FAIL`/`SKIP`) consignés.
2. Recette réelle sur machine cible confirmée par le mainteneur (ou validation explicite de fusion).
3. `DEV_STATE.md`, `MODULE_CONTEXT.md` (et `CHANGELOG.md` / `docs/FUNCTIONALITIES.md` si évolution fonctionnelle) actualisés.
4. Fusion par `git merge --no-ff <branche>` sur `main` à jour (`git pull --ff-only origin main`), push vérifié (`git push origin main`), SHA de fusion et commande de retour arrière (`git revert -m 1 <sha>`) indiqués.
5. Pour une release taguée (`0.7.0`, etc.) : `./scripts/test-release.sh` doit passer avant création du tag.

# Guide documentaire — EdgeDeck Studio

> Version compacte. Guide détaillé archivé : [backup intégral](history/v0.6.10-full-2026-12-26/docs/DOCS_GUIDE.md).

## Règles de sobriété (économie de tokens)
- **Toujours lire à la demande** : `AGENTS.md` → `DEV_STATE.md` → `PROJECT_CONTEXT.md` → `MODULE_CONTEXT.md` du module touché → contrat concerné (`docs/contracts/INDEX.md`).
- **Ne jamais charger systématiquement** : `README*`, `CHANGELOG.md`, `docs/history/*`, `docs/IDEAS.md`, `docs/ideas/*` (uniquement sur demande explicite), `docs/VALIDATION.txt`.
- **Maintenance** :
  - Toute évolution fonctionnelle synchronise `docs/FUNCTIONALITIES.md` avec `core/LayoutCatalog.js`, le `MODULE_CONTEXT.md` touché et `DEV_STATE.md`.
  - Conserver les documents actifs concis (tableaux et invariants) ; archiver les journaux longs dans `docs/history/` avant tout compactage.
  - Ne jamais modifier `docs/images/architecture/README.md` sans vérifier `python3 -m unittest tests/test_architecture_images.py`.
  - Une livraison purement documentaire ne change pas `VERSION`.

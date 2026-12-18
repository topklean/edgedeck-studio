# Contexte local — modèle documentaire d’extension

Copier dans `plugins/<id>/MODULE_CONTEXT.md` lors d’un lot autorisé ; remplacer les indications, écrire « aucune » ou « non disponible » si applicable. Ce modèle n’est ni un manifeste ni une extension active. Les liens aux contrats doivent être relatifs au dossier de destination (par exemple `../../docs/contracts/INDEX.md`).

## Identité et responsabilité

- ID, version, API, manifeste, kinds et/ou IDs d’onglets.
- Fonction, IDs de FUNCTIONALITIES concernés, limites explicites, lot autorisé.
- Entrées publiques, fichiers locaux (vues, logique, tests) et propriétaires ; distinguer existant et objectif.

## Dépendances et contrats publics

| Fournisseur / ID (ou aucune) | Contrat public et référence | Consommé / fourni, données ou intention | Absence, refus et limite |
|---|---|---|---|
| À compléter | Lien vers le contrat et section | Signature, format, sens des appels | Comportement observable |

Vérifier la correspondance avec `dependencies` et `services` du manifeste ; noter les dépendants connus et les usages entrants. Pas de dépendance privée, circulaire, ou capacité supposée disponible.

## État, persistance et cycle de vie

- Identités, valeurs/défauts/validation, propriétaire de la persistance, version et refus (aucune écriture directe du dashboard).
- Activation, visibilité, aperçu passif, destruction, perte de service, unicité des ressources ; gestes, thème et dimensions si interface.
- Compatibilité, exceptions existantes, risques et seuil d’élargissement au socle.

## Développement et qualification

- Commandes exactes de montage et de test adaptées au manifeste : kind/ID d’onglet pour dev-plugin, ID du dossier pour test-plugin. Données simulées et aucun accès réel implicite.
- Régressions locales et transversales, critères positifs/négatifs, gate préalable si refactoring, suite globale et recette selon périmètre.
- État réel : SHA testé, environnement/date, PASS/FAIL/SKIP/TIMEOUT et codes, limites, dérogation éventuelle référencée dans DEV_STATE. Distinguer preuves statiques, montages et recette réelle.

## Reprise et rollback

- Branche/base, fichiers du périmètre, travaux restants autorisés, interfaces et consommateurs à coordonner si contrat partagé touché.
- Retour arrière par revert, sauvegarde/compatibilité des données si applicable.
- Reprise ciblée active depuis la clôture du lot 15 uniquement sur périmètre local démontré ; indiquer pourquoi, ou appliquer la reprise globale. Suivre AGENTS et docs/EXTENSION_DEVELOPMENT.md.
